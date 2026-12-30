'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');
const http = require('node:http');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'batch-787-test-secret-at-least-32-chars';

const redisServicePath = require.resolve('../src/services/redisService');
const tokenServicePath = require.resolve('../src/services/tokenService');
const realRedisService = require('../src/services/redisService');

function loadTokenServiceWithMockRedis(mockRedisClient) {
  const prevRedisEntry = require.cache[redisServicePath];
  const prevTokenEntry = require.cache[tokenServicePath];

  require.cache[redisServicePath] = {
    id: redisServicePath,
    filename: redisServicePath,
    loaded: true,
    exports: {
      ...realRedisService,
      getRedisClient: () => mockRedisClient,
      isRedisCircuitOpen: () => false,
      recordRedisFailure: () => {},
      recordRedisSuccess: () => {},
    },
  };
  delete require.cache[tokenServicePath];

  const TokenService = require('../src/services/tokenService');

  const restore = () => {
    if (prevRedisEntry) {
      require.cache[redisServicePath] = prevRedisEntry;
    } else {
      delete require.cache[redisServicePath];
    }
    if (prevTokenEntry) {
      require.cache[tokenServicePath] = prevTokenEntry;
    } else {
      delete require.cache[tokenServicePath];
    }
  };

  return { TokenService, restore };
}

test('TokenService.blacklistToken initiates Redis SET and DB INSERT concurrently and isolates failures', async () => {
  let active = 0;
  let maxActive = 0;
  let redisCalls = 0;
  let dbCalls = 0;

  const mockRedis = {
    isReady: true,
    set: async () => {
      redisCalls += 1;
      active += 1;
      maxActive = Math.max(maxActive, active);
      await new Promise((r) => setTimeout(r, 20));
      active -= 1;
      return 'OK';
    },
    del: async () => 1,
  };
  const mockDb = {
    query: async () => {
      dbCalls += 1;
      active += 1;
      maxActive = Math.max(maxActive, active);
      await new Promise((r) => setTimeout(r, 20));
      active -= 1;
      return { rows: [] };
    },
  };

  const { TokenService, restore } = loadTokenServiceWithMockRedis(mockRedis);
  try {
    const token = TokenService.generateToken('user-parallel-1');
    await TokenService.blacklistToken(token, mockDb);

    assert.equal(redisCalls, 1);
    assert.equal(dbCalls, 1);
    assert.ok(maxActive >= 2, `expected concurrent Redis+DB writes, got maxActive=${maxActive}`);

    // Redis failure does not prevent DB write
    let dbRanOnRedisErr = false;
    mockRedis.set = async () => {
      throw new Error('redis down');
    };
    const token2 = TokenService.generateToken('user-parallel-2');
    await TokenService.blacklistToken(token2, {
      query: async () => {
        dbRanOnRedisErr = true;
        return { rows: [] };
      },
    });
    assert.equal(dbRanOnRedisErr, true);

    // DB failure does not prevent Redis write
    let redisRanOnDbErr = false;
    mockRedis.set = async () => {
      redisRanOnDbErr = true;
      return 'OK';
    };
    const token3 = TokenService.generateToken('user-parallel-3');
    await TokenService.blacklistToken(token3, {
      query: async () => {
        throw new Error('db down');
      },
    });
    assert.equal(redisRanOnDbErr, true);
  } finally {
    restore();
  }
});

test('TokenService.revokeAllUserTokens initiates Redis SET and DB INSERT concurrently and isolates failures', async () => {
  let active = 0;
  let maxActive = 0;
  let redisCalls = 0;
  let dbCalls = 0;

  const mockRedis = {
    isReady: true,
    set: async () => {
      redisCalls += 1;
      active += 1;
      maxActive = Math.max(maxActive, active);
      await new Promise((r) => setTimeout(r, 20));
      active -= 1;
      return 'OK';
    },
    del: async () => 1,
  };
  const mockDb = {
    query: async () => {
      dbCalls += 1;
      active += 1;
      maxActive = Math.max(maxActive, active);
      await new Promise((r) => setTimeout(r, 20));
      active -= 1;
      return { rows: [] };
    },
  };

  const { TokenService, restore } = loadTokenServiceWithMockRedis(mockRedis);
  try {
    await TokenService.revokeAllUserTokens('user-revoke-1', mockDb);

    assert.equal(redisCalls, 1);
    assert.equal(dbCalls, 1);
    assert.ok(maxActive >= 2, `expected concurrent Redis+DB writes, got maxActive=${maxActive}`);

    // Redis failure still completes DB write
    let dbRanOnRedisErr = false;
    mockRedis.set = async () => {
      throw new Error('redis down');
    };
    await TokenService.revokeAllUserTokens('user-revoke-2', {
      query: async () => {
        dbRanOnRedisErr = true;
        return { rows: [] };
      },
    });
    assert.equal(dbRanOnRedisErr, true);

    // DB failure still completes Redis write
    let redisRanOnDbErr = false;
    mockRedis.set = async () => {
      redisRanOnDbErr = true;
      return 'OK';
    };
    await TokenService.revokeAllUserTokens('user-revoke-3', {
      query: async () => {
        throw new Error('db down');
      },
    });
    assert.equal(redisRanOnDbErr, true);
  } finally {
    restore();
  }
});

test('schedulePendingRevocationFlush pipelines queued keys in chunks of 100 via multi().exec() and retains failed chunks', async () => {
  const mockRedis = new EventEmitter();
  mockRedis.isReady = false;
  const flushedChunkSizes = [];
  const flushedKeys = new Set();
  let failSecondChunk = true;

  mockRedis.del = async () => 1;
  mockRedis.multi = () => {
    const ops = [];
    return {
      set(k, v, opts) {
        ops.push({ k, v, opts });
        return this;
      },
      async exec() {
        flushedChunkSizes.push(ops.length);
        if (failSecondChunk && flushedChunkSizes.length === 2) {
          throw new Error('transient pipeline error');
        }
        for (const op of ops) {
          flushedKeys.add(op.k);
        }
        return ops.map(() => 'OK');
      },
    };
  };

  const { TokenService, restore } = loadTokenServiceWithMockRedis(mockRedis);
  try {
    for (let i = 0; i < 125; i++) {
      await TokenService.revokeAllUserTokens(`queued-user-${i}`, null);
    }
    assert.equal(flushedKeys.size, 0);

    // Trigger first flush: chunk 1 (100) succeeds, chunk 2 (25) fails and is retained
    mockRedis.isReady = true;
    mockRedis.emit('ready');
    await new Promise((r) => setTimeout(r, 40));

    assert.deepEqual(flushedChunkSizes, [100, 25]);
    assert.equal(flushedKeys.size, 100);

    // Simulate reconnect failure + recovery; only the remaining 25 keys (+ 1 new) should flush
    failSecondChunk = false;
    mockRedis.isReady = false;
    await TokenService.revokeAllUserTokens('queued-user-125', null);

    mockRedis.isReady = true;
    mockRedis.emit('ready');
    await new Promise((r) => setTimeout(r, 40));

    assert.deepEqual(flushedChunkSizes, [100, 25, 26]);
    assert.equal(flushedKeys.size, 126);
  } finally {
    restore();
  }
});

test('schedulePendingRevocationFlush falls back to chunked Promise.all when multi() is absent', async () => {
  const mockRedis = new EventEmitter();
  mockRedis.isReady = false;
  const setKeys = [];
  let active = 0;
  let maxActive = 0;

  mockRedis.del = async () => 1;
  mockRedis.set = async (k) => {
    setKeys.push(k);
    active += 1;
    maxActive = Math.max(maxActive, active);
    await new Promise((r) => setTimeout(r, 15));
    active -= 1;
    return 'OK';
  };

  const { TokenService, restore } = loadTokenServiceWithMockRedis(mockRedis);
  try {
    for (let i = 0; i < 10; i++) {
      await TokenService.revokeAllUserTokens(`fallback-user-${i}`, null);
    }

    mockRedis.isReady = true;
    mockRedis.emit('ready');
    await new Promise((r) => setTimeout(r, 60));

    assert.equal(setKeys.length, 10);
    assert.ok(maxActive >= 2, `expected concurrent fallback SETs, got maxActive=${maxActive}`);
  } finally {
    restore();
  }
});

test('POST /api/v1/social/beacon runs stale DELETE and new INSERT concurrently', async () => {
  const { createApp } = require('../src/app');
  const TokenService = require('../src/services/tokenService');
  const { closeRedisClient } = require('../src/services/redisService');

  let active = 0;
  let maxActive = 0;
  const sqlOps = [];

  const mockPool = {
    query: async (sql) => {
      if (sql.includes('DELETE FROM public.live_beacons')) {
        sqlOps.push('DELETE');
        active += 1;
        maxActive = Math.max(maxActive, active);
        await new Promise((r) => setTimeout(r, 20));
        active -= 1;
        return { rows: [] };
      }
      if (sql.includes('INSERT INTO public.live_beacons')) {
        sqlOps.push('INSERT');
        active += 1;
        maxActive = Math.max(maxActive, active);
        await new Promise((r) => setTimeout(r, 20));
        active -= 1;
        return { rows: [{ token: 'mock-token' }] };
      }
      return { rows: [] };
    },
  };

  const app = createApp();
  app.set('db', mockPool);
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));

  try {
    const port = server.address().port;
    const token = TokenService.generateToken('beacon-parallel-user');
    const body = JSON.stringify({
      athleteName: 'Runner',
      activityType: 'Run',
      latitude: 50.08,
      longitude: 14.43,
    });

    const response = await new Promise((resolve, reject) => {
      const req = http.request(
        {
          hostname: '127.0.0.1',
          port,
          path: '/api/v1/social/beacon',
          method: 'POST',
          headers: {
            Authorization: `Bearer ${token}`,
            'Content-Type': 'application/json',
            'Content-Length': Buffer.byteLength(body),
            Connection: 'close',
          },
        },
        (res) => {
          let raw = '';
          res.on('data', (chunk) => {
            raw += chunk;
          });
          res.on('end', () => resolve({ status: res.statusCode, body: raw }));
        }
      );
      req.on('error', reject);
      req.write(body);
      req.end();
    });

    assert.equal(response.status, 200, response.body);
    assert.deepEqual(sqlOps.sort(), ['DELETE', 'INSERT']);
    assert.ok(maxActive >= 2, `expected concurrent DELETE+INSERT, got maxActive=${maxActive}`);
  } finally {
    if (typeof server.closeAllConnections === 'function') {
      server.closeAllConnections();
    }
    await new Promise((resolve) => server.close(resolve));
    const closeTimer = setTimeout(() => {}, 550);
    try {
      await closeRedisClient();
    } finally {
      clearTimeout(closeTimer);
    }
  }
});

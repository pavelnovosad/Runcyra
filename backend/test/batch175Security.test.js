'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');

const {
  MAX_STREAM_SECONDS,
  processActivityStreams,
  expandAndSerializeStreams,
} = require('../src/services/stravaStreamProcessor');
const rateLimiter = require('../src/middleware/rateLimiter');
const redisService = require('../src/services/redisService');
const TokenService = require('../src/services/tokenService');

test('Batch 175: stravaStreamProcessor enforces MAX_STREAM_SECONDS and never falls back to main thread', async () => {
  assert.equal(MAX_STREAM_SECONDS, 86400);

  await assert.rejects(
    () =>
      processActivityStreams(
        { time: { data: [0, MAX_STREAM_SECONDS + 1] } },
        { elapsed_time: MAX_STREAM_SECONDS + 1 }
      ),
    RangeError
  );

  assert.throws(
    () =>
      expandAndSerializeStreams(
        { time: { data: [0, MAX_STREAM_SECONDS + 5] } },
        { elapsed_time: MAX_STREAM_SECONDS + 5 }
      ),
    RangeError
  );

  // Worker timeout must reject cleanly instead of executing inline on the main thread
  await assert.rejects(
    () =>
      processActivityStreams(
        { time: { data: [0, 700] } },
        { elapsed_time: 700 },
        { workerTimeoutMs: 1 }
      ),
    /timed out|exited/
  );
});

test('Batch 175: rateLimiter ignores mismatched clientKey and revoked JWT does not attach victim buckets', async () => {
  const prevSecret = process.env.JWT_SECRET;
  const prevNodeEnv = process.env.NODE_ENV;
  process.env.JWT_SECRET = 'batch-175-test-secret-0123456789abcdef';
  process.env.NODE_ENV = 'production';

  const origGetRedisClient = redisService.getRedisClient;
  const origIsOpen = redisService.isRedisCircuitOpen;
  const origCanUseFastPipeline = TokenService.canUseFastPipeline;
  const origEvalRev = TokenService.evaluateCachedRevocation;
  const origVerifyToken = TokenService.verifyToken;
  const origHasInMemRev = TokenService.hasInMemoryRevocation;

  try {
    // 1. Downstream rateLimiter must ignore precomputed counts with mismatched clientKey
    const mismatchReq = {
      method: 'POST',
      path: '/api/v1/privacy/export',
      originalUrl: '/api/privacy/export',
      ip: '203.0.113.9',
      userId: undefined,
      _pipelinedRateLimits: {
        privacy: { current: 999, max: 5, windowMs: 3600000, clientKey: 'user:victim-123' },
      },
    };
    let nextCalled = false;
    let statusCode = null;
    const mismatchRes = {
      setHeader() {},
      status(code) {
        statusCode = code;
        return this;
      },
      json() {
        return this;
      },
    };
    redisService.isRedisCircuitOpen = () => true;
    const limiter = rateLimiter({ scope: 'privacy', max: 5, windowMs: 3600000 });
    await limiter(mismatchReq, mismatchRes, () => {
      nextCalled = true;
    });
    assert.equal(nextCalled, true);
    assert.equal(statusCode, null);

    // 2. Revoked JWT in pipelinedAuthAndLimit must NOT attach _pipelinedRateLimits and must decr victim buckets
    const decrKeys = [];
    const fakeRedis = {
      isReady: true,
      decr: async (k) => {
        decrKeys.push(k);
        return 0;
      },
      multi() {
        const ops = [];
        const chain = {
          mGet() {
            ops.push('mget');
            return chain;
          },
          incr(k) {
            ops.push(`incr:${k}`);
            return chain;
          },
          pExpire() {
            ops.push('pexpire');
            return chain;
          },
          async exec() {
            return [[null, null], 1, 1, 1, 1];
          },
        };
        return chain;
      },
    };

    redisService.getRedisClient = () => fakeRedis;
    redisService.isRedisCircuitOpen = () => false;
    TokenService.canUseFastPipeline = () => true;
    TokenService.evaluateCachedRevocation = () => ({ hit: true, revoked: true });
    TokenService.verifyToken = () => ({ userId: 'victim-123', iat: Math.floor(Date.now() / 1000) });
    TokenService.hasInMemoryRevocation = () => ({ revoked: false });

    const token = jwt.sign({ userId: 'victim-123' }, process.env.JWT_SECRET, {
      expiresIn: '1h',
    });
    const revReq = {
      method: 'GET',
      path: '/api/v1/privacy/export',
      originalUrl: '/api/privacy/export',
      ip: '203.0.113.10',
      headers: { authorization: `Bearer ${token}` },
      app: { get: () => null },
    };
    const revRes = {
      setHeader() {},
      status() {
        return this;
      },
      json() {
        return this;
      },
    };
    let revNextCalled = false;
    const pipeMw = rateLimiter.pipelinedAuthAndLimit({ max: 300, windowMs: 60000 });
    await pipeMw(revReq, revRes, () => {
      revNextCalled = true;
    });
    assert.equal(revNextCalled, true);
    assert.equal(revReq.userId, undefined);
    assert.equal(revReq._pipelinedRateLimits, undefined);
    assert.ok(decrKeys.some((k) => k.includes('user:victim-123')));
  } finally {
    redisService.getRedisClient = origGetRedisClient;
    redisService.isRedisCircuitOpen = origIsOpen;
    TokenService.canUseFastPipeline = origCanUseFastPipeline;
    TokenService.evaluateCachedRevocation = origEvalRev;
    TokenService.verifyToken = origVerifyToken;
    TokenService.hasInMemoryRevocation = origHasInMemRev;
    if (prevSecret === undefined) delete process.env.JWT_SECRET;
    else process.env.JWT_SECRET = prevSecret;
    if (prevNodeEnv === undefined) delete process.env.NODE_ENV;
    else process.env.NODE_ENV = prevNodeEnv;
  }
});

test('Batch 175: tokenService TTL <= 90s and schedules background refresh even on unhydrated replica', () => {
  assert.ok(TokenService.REVOCATION_SYNC_TTL_SECONDS <= 90);
  const fakeDb = { query: async () => ({ rows: [] }) };
  const fakeRedis = {
    isReady: true,
    multi() {
      const chain = {
        set() {
          return chain;
        },
        del() {
          return chain;
        },
        async exec() {
          return [];
        },
      };
      return chain;
    },
    set: async () => 'OK',
  };
  const scheduled = TokenService.maybeScheduleBackgroundRevocationRefresh(fakeDb, fakeRedis);
  assert.equal(typeof scheduled, 'boolean');
  assert.equal(scheduled, true);
});

test.after(async () => {
  await Promise.race([
    redisService.closeRedisClient(),
    new Promise((r) => {
      const t = setTimeout(r, 500);
      if (typeof t.unref === 'function') t.unref();
    }),
  ]);
});

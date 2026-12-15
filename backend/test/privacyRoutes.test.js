'use strict';

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long';

const assert = require('assert').strict;
const http = require('http');

const { createApp } = require('../src/app');
const TokenService = require('../src/services/tokenService');
const StravaService = require('../src/services/stravaService');

async function requestJson(baseUrl, method, path, token) {
  return new Promise((resolve, reject) => {
    const req = http.request(
      `${baseUrl}${path}`,
      {
        method,
        headers: {
          ...(token ? { Authorization: `Bearer ${token}` } : {}),
        },
      },
      (res) => {
        let raw = '';
        res.on('data', (chunk) => {
          raw += chunk;
        });
        res.on('end', () => {
          let json = null;
          try {
            json = raw ? JSON.parse(raw) : null;
          } catch (_) {}
          resolve({ status: res.statusCode, body: json });
        });
      }
    );
    req.on('error', reject);
    req.end();
  });
}

async function run() {
  const executedSql = [];
  const deauthorizedTokens = [];
  let released = false;
  let simulateNutritionError = false;
  let simulateProfileError = false;

  const originalDeauthorize = StravaService.deauthorize;
  StravaService.deauthorize = async (accessToken) => {
    deauthorizedTokens.push(accessToken);
  };

  const mockClient = {
    query: async (sql) => {
      executedSql.push(sql);
      return { rows: [] };
    },
    release: () => {
      released = true;
    },
  };

  const mockDb = {
    getClient: async () => mockClient,
    query: async (sql, params = []) => {
      const userId = params[0];
      if (sql.includes('SELECT access_token') && sql.includes('FROM strava_connections')) {
        return { rows: [{ access_token: 'strava-tok-user-a' }] };
      }
      if (sql.includes('FROM users')) {
        if (simulateProfileError) {
          const err = new Error('users connection failure');
          err.code = '08006';
          throw err;
        }
        return {
          rows: [{ id: userId, email: 'runner@example.com', created_at: '2026-01-01T00:00:00Z' }],
        };
      }
      if (sql.includes('FROM nutrition_analysis')) {
        if (simulateNutritionError) {
          const err = new Error('temporary read error');
          err.code = '57014';
          throw err;
        }
        return { rows: [{ id: 'na1', date: '2026-01-02', nutrition_score: 91 }] };
      }
      if (sql.includes('FROM chat_sessions')) {
        return { rows: [{ id: 'cs1', title: 'Marathon build' }] };
      }
      if (sql.includes('FROM user_metrics')) {
        return { rows: [{ id: 'um1', vo2max: 58.2 }] };
      }
      if (sql.includes('FROM user_achievements')) {
        return { rows: [{ id: 'ua1', badge_id: 'sub3_club' }] };
      }
      if (sql.includes('FROM live_beacons')) {
        return { rows: [{ token: 'b123', is_active: false }] };
      }
      if (sql.includes('FROM chat_messages')) {
        return { rows: [{ id: 'cm1', session_id: 'cs1', sender: 'user', message: 'Pace check?' }] };
      }
      if (sql.includes('FROM social_feed_comments')) {
        return {
          rows: [{ id: 'sc1', activity_id: 'sa1', author_name: 'Pavel', body: 'Nice run!' }],
        };
      }
      if (sql.includes('FROM social_feed_kudos')) {
        return { rows: [{ activity_id: 'sa1', created_at: '2026-01-03T10:00:00Z' }] };
      }
      if (sql.includes('FROM feature_usage')) {
        return {
          rows: [
            { id: 'fu1', feature_name: 'race_predictor', accessed_at: '2026-01-03T10:00:00Z' },
          ],
        };
      }
      if (sql.includes('FROM audit_logs')) {
        return { rows: [{ id: 'al1', action: 'login', ip_address: '127.0.0.1', details: {} }] };
      }
      return { rows: [] };
    },
  };

  const app = createApp(mockDb);
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  const baseUrl = `http://127.0.0.1:${addr.port}`;

  try {
    // Test 1: DELETE /api/privacy/me executes transactional deletion via db.getClient(),
    // includes audit_logs, triggers Strava deauthorize, and revokes ALL tokens for the user.
    const tokenA1 = TokenService.generateToken('user-gdpr-a');
    const tokenA2 = TokenService.generateToken('user-gdpr-a');

    const delRes = await requestJson(baseUrl, 'DELETE', '/api/v1/privacy/me', tokenA1);
    assert.equal(delRes.status, 200);
    assert.equal(delRes.body?.success, true);
    assert.equal(released, true, 'Expected db.getClient() client to be released');
    assert.ok(executedSql.includes('BEGIN'), 'Expected transactional BEGIN');
    assert.ok(executedSql.includes('COMMIT'), 'Expected transactional COMMIT');
    assert.ok(
      executedSql.some((s) => s.includes('DELETE FROM audit_logs WHERE user_id = $1')),
      'Expected audit_logs deletion during GDPR erasure'
    );
    assert.deepEqual(deauthorizedTokens, ['strava-tok-user-a']);

    // Test 2: Second concurrent JWT of the erased user is immediately rejected
    const revokedCheck = await requestJson(baseUrl, 'GET', '/api/v1/privacy/me', tokenA2);
    assert.equal(revokedCheck.status, 401);

    // Test 3: GET /api/v1/privacy/me exports extended tables & surfaces non-42P01 partialErrors
    const tokenB = TokenService.generateToken('user-gdpr-b');
    simulateNutritionError = true;
    const exportPartial = await requestJson(baseUrl, 'GET', '/api/v1/privacy/me', tokenB);
    assert.equal(exportPartial.status, 200);
    assert.equal(exportPartial.body?.profile?.id, 'user-gdpr-b');
    assert.equal(exportPartial.body?.userMetrics?.vo2max, 58.2);
    assert.equal(exportPartial.body?.chatSessions?.length, 1);
    assert.equal(exportPartial.body?.achievements?.length, 1);
    assert.equal(exportPartial.body?.liveBeacons?.length, 1);
    assert.equal(exportPartial.body?.chatMessages?.length, 1);
    assert.equal(exportPartial.body?.socialComments?.length, 1);
    assert.equal(exportPartial.body?.socialKudos?.length, 1);
    assert.equal(exportPartial.body?.featureUsage?.length, 1);
    assert.equal(exportPartial.body?.auditLogs?.length, 1);
    assert.deepEqual(exportPartial.body?.partialErrors, ['nutritionAnalysis']);

    // Test 4: Core profile query failure (non-42P01) returns HTTP 500 rather than silent null export
    simulateNutritionError = false;
    simulateProfileError = true;
    const tokenC = TokenService.generateToken('user-gdpr-c');
    const profileErrRes = await requestJson(baseUrl, 'GET', '/api/v1/privacy/me', tokenC);
    assert.equal(profileErrRes.status, 500);

    // Test 5: Durable PostgreSQL token_revocations check persists on Redis failure and enforces on Redis cache miss
    const redisService = require('../src/services/redisService');
    const redisClient = redisService.getRedisClient();
    const origSet = redisClient?.set;
    const origMGet = redisClient?.mGet;
    const origDel = redisClient?.del;
    const origMulti = redisClient?.multi;
    const persistedKeys = [];
    const trackingDb = {
      query: async (sql, params = []) => {
        if (sql.includes('INSERT INTO public.token_revocations')) {
          persistedKeys.push(params[0]);
          return { rows: [] };
        }
        if (sql.includes('FROM public.token_revocations')) {
          return {
            rows: [{ revocation_key: params[0], revoked_at: Math.floor(Date.now() / 1000) }],
          };
        }
        return { rows: [] };
      },
    };

    try {
      if (redisClient) {
        Object.defineProperty(redisClient, 'isReady', { get: () => true, configurable: true });
        redisClient.set = async () => {
          throw new Error('Simulated Redis timeout');
        };
        redisClient.mGet = async () => [null, null];
      }

      const failRedisTok = TokenService.generateToken('user-gdpr-redis-fail');
      await TokenService.blacklistToken(failRedisTok, trackingDb);
      assert.equal(
        persistedKeys.length,
        1,
        'blacklistToken must persist to PostgreSQL even when Redis set throws'
      );

      const restartToken = TokenService.generateToken('user-gdpr-restart');
      const decodedRestart = TokenService.verifyToken(restartToken);
      const dbBackedCheck = await TokenService.checkRevocation(
        restartToken,
        decodedRestart.userId,
        decodedRestart.iat,
        trackingDb
      );
      assert.equal(
        dbBackedCheck.revoked,
        true,
        'checkRevocation must enforce PostgreSQL revocation even when Redis mGet returns cache miss'
      );
      assert.equal(dbBackedCheck.reason, 'token');

      // Synced healthy Redis makes zero PostgreSQL queries after single-flight hydration
      redisService.resetRedisCircuit();
      if (redisClient) {
        redisClient.set = async () => 'OK';
        redisClient.del = async () => 1;
        redisClient.mGet = async (keys) =>
          keys.map((k) => (k === 'revocation_synced' ? '1' : null));
      }
      let dbQueriesAfterSync = 0;
      const cleanToken = TokenService.generateToken('user-gdpr-clean-redis');
      const cleanDecoded = TokenService.verifyToken(cleanToken);
      const hydrateDb = {
        query: async () => {
          dbQueriesAfterSync++;
          return { rows: [] };
        },
      };
      // First call clears redisNeedsRehydrate via _hydrateFromDbToRedis; second call executes 0 DB queries
      await TokenService.checkRevocation(
        cleanToken,
        cleanDecoded.userId,
        cleanDecoded.iat,
        hydrateDb
      );
      dbQueriesAfterSync = 0;
      const zeroDbCheck = await TokenService.checkRevocation(
        cleanToken,
        cleanDecoded.userId,
        cleanDecoded.iat,
        hydrateDb
      );
      assert.equal(zeroDbCheck.revoked, false);
      assert.equal(
        dbQueriesAfterSync,
        0,
        'Synced healthy Redis must short-circuit checkRevocation with 0 PostgreSQL queries'
      );

      // Test 6: Fail-closed when Redis is circuit-open and PostgreSQL revocation lookup fails (non-42P01)
      redisService.recordRedisFailure();
      const failingDb = {
        query: async () => {
          const err = new Error('connection refused');
          err.code = '08006';
          throw err;
        },
      };
      const outTok = TokenService.generateToken('user-fail-closed-1');
      const outDec = TokenService.verifyToken(outTok);
      const outageCheck = await TokenService.checkRevocation(
        outTok,
        outDec.userId,
        outDec.iat,
        failingDb
      );
      assert.equal(outageCheck.revoked, true);
      assert.equal(outageCheck.unavailable, true);

      const { authenticate } = require('../src/middleware/auth');
      let authStatus = 200;
      let nextCalled = false;
      await authenticate(
        { headers: { authorization: `Bearer ${outTok}` }, app: { get: () => failingDb } },
        {
          status: (code) => ({
            json: () => {
              authStatus = code;
            },
          }),
        },
        () => {
          nextCalled = true;
        }
      );
      assert.equal(authStatus, 503);
      assert.equal(nextCalled, false);

      // Test 7: Paginated hydration omits revocation_synced sentinel when capped before full drain
      redisService.resetRedisCircuit();
      const setCalls = [];
      const delCalls = [];
      if (redisClient) {
        redisClient.set = async (k, v) => {
          setCalls.push([k, v]);
          return 'OK';
        };
        redisClient.del = async (k) => {
          delCalls.push(k);
          return 1;
        };
        redisClient.multi = () => {
          const ops = [];
          return {
            set(k, v) {
              ops.push([k, v]);
              return this;
            },
            async exec() {
              setCalls.push(...ops);
              return ops.map(() => 'OK');
            },
          };
        };
      }
      const pagedRows = [
        { revocation_key: 'token:a1', revoked_at: 1000, expires_at: new Date(Date.now() + 60000) },
        { revocation_key: 'token:a2', revoked_at: 1000, expires_at: new Date(Date.now() + 60000) },
        { revocation_key: 'token:a3', revoked_at: 1000, expires_at: new Date(Date.now() + 60000) },
      ];
      const pagedDb = {
        query: async (sql, [cursor, limit]) => {
          assert(sql.includes('ORDER BY revocation_key ASC'));
          return {
            rows: pagedRows.filter((r) => r.revocation_key > cursor).slice(0, limit),
          };
        },
      };
      const capped = await TokenService._hydrateFromDbToRedis(pagedDb, redisClient, {
        batchSize: 2,
        maxPages: 1,
      });
      assert.equal(capped.drainedCompletely, false);
      assert.equal(
        setCalls.some(([k]) => k === 'revocation_synced'),
        false,
        'Truncated hydration must never set revocation_synced sentinel'
      );
      assert.equal(delCalls.includes('revocation_synced'), true);

      setCalls.length = 0;
      const fullDrain = await TokenService._hydrateFromDbToRedis(pagedDb, redisClient, {
        batchSize: 2,
        maxPages: 5,
      });
      assert.equal(fullDrain.drainedCompletely, true);
      assert.equal(
        setCalls.some(([k, v]) => k === 'revocation_synced' && v === '1'),
        true
      );

      // Test 8: Revocation writes & sentinel invalidation bypass read circuit breaker when redis.isReady
      redisService.recordRedisFailure();
      setCalls.length = 0;
      delCalls.length = 0;
      const openCircuitTok = TokenService.generateToken('user-open-circuit-write');
      await TokenService.blacklistToken(openCircuitTok, pagedDb);
      assert.equal(
        setCalls.some(([k]) => k === `blacklist:${openCircuitTok}`),
        true,
        'blacklistToken must still write to Redis even when read circuit breaker is open'
      );
      if (redisClient) {
        redisClient.set = async () => {
          throw new Error('set failed while circuit open');
        };
      }
      await TokenService.revokeAllUserTokens('user-open-circuit-clear', pagedDb);
      assert.equal(
        delCalls.includes('revocation_synced'),
        true,
        'Failed revocation write under open read circuit must still clear revocation_synced sentinel'
      );
    } finally {
      redisService.resetRedisCircuit();
      if (redisClient) {
        delete redisClient.isReady;
        if (origSet) redisClient.set = origSet;
        if (origMGet) redisClient.mGet = origMGet;
        if (origDel) redisClient.del = origDel;
        if (origMulti) redisClient.multi = origMulti;
      }
    }

    console.log('privacyRoutes.test.js: all 5 assertions passed.');
  } finally {
    StravaService.deauthorize = originalDeauthorize;
    await new Promise((resolve) => server.close(resolve));
  }
}

run()
  .then(() => {
    process.exit(0);
  })
  .catch((err) => {
    console.error(err);
    process.exit(1);
  });

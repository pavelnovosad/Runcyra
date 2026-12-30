'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'batch-796-test-secret-at-least-32-chars';

const rateLimiter = require('../src/middleware/rateLimiter');
const {
  resolveUserSubscriptionTier,
  clearSubscriptionCache,
} = require('../src/middleware/subscriptionGuard');
const gamificationController = require('../src/controllers/gamificationController');

test('resolveScopedRateLimitPolicy registers mapy-proxy for /api/v1/mapy and /api/mapy', () => {
  assert.deepEqual(rateLimiter.resolveScopedRateLimitPolicy('GET', '/api/v1/mapy/geocode'), {
    scope: 'mapy-proxy',
    max: 60,
    windowMs: 60000,
  });
  assert.deepEqual(rateLimiter.resolveScopedRateLimitPolicy('POST', '/api/mapy/route'), {
    scope: 'mapy-proxy',
    max: 60,
    windowMs: 60000,
  });
  assert.deepEqual(rateLimiter.resolveScopedRateLimitPolicy('GET', '/api/v1/mapy/elevation'), {
    scope: 'mapy-proxy',
    max: 60,
    windowMs: 60000,
  });
});

test('resolveUserSubscriptionTier coalesces concurrent cache misses and recovers after transient errors', async () => {
  clearSubscriptionCache();
  let queryCount = 0;
  let shouldFail = false;

  const mockPool = {
    query: async () => {
      queryCount += 1;
      await new Promise((r) => setTimeout(r, 25));
      if (shouldFail) {
        throw new Error('transient db failure');
      }
      return {
        rows: [
          {
            id: 'user-coalesce-1',
            subscription_tier: 'pro',
            estimated_vo2max: 55,
          },
        ],
      };
    },
  };
  const fakeApp = { get: (k) => (k === 'db' ? mockPool : undefined) };

  const req1 = { userId: 'user-coalesce-1', app: fakeApp };
  const req2 = { userId: 'user-coalesce-1', app: fakeApp };
  const [tier1, tier2] = await Promise.all([
    resolveUserSubscriptionTier(req1),
    resolveUserSubscriptionTier(req2),
  ]);

  assert.equal(queryCount, 1);
  assert.equal(tier1, 'pro');
  assert.equal(tier2, 'pro');
  assert.equal(req1.subscriptionTier, 'pro');
  assert.equal(req2.subscriptionTier, 'pro');
  assert.equal(req1.userProfile?.estimated_vo2max, 55);
  assert.equal(req2.userProfile?.estimated_vo2max, 55);

  // Transient error fails closed to 'free', does not cache, and retries cleanly
  clearSubscriptionCache();
  shouldFail = true;
  const errReq1 = { userId: 'user-coalesce-2', app: fakeApp };
  const errReq2 = { userId: 'user-coalesce-2', app: fakeApp };
  const [errTier1, errTier2] = await Promise.all([
    resolveUserSubscriptionTier(errReq1),
    resolveUserSubscriptionTier(errReq2),
  ]);
  assert.equal(queryCount, 2);
  assert.equal(errTier1, 'free');
  assert.equal(errTier2, 'free');
  assert.equal(errReq1.subscriptionTier, 'free');
  assert.equal(errReq2.subscriptionTier, 'free');

  shouldFail = false;
  const retryReq = { userId: 'user-coalesce-2', app: fakeApp };
  const retryTier = await resolveUserSubscriptionTier(retryReq);
  assert.equal(queryCount, 3);
  assert.equal(retryTier, 'pro');
});

test('gamificationController.checkUsageLimits executes tier lookup and usage count concurrently', async () => {
  clearSubscriptionCache();
  let active = 0;
  let maxActive = 0;
  const queries = [];

  const mockPool = {
    query: async (sql) => {
      queries.push(sql);
      active += 1;
      maxActive = Math.max(maxActive, active);
      await new Promise((r) => setTimeout(r, 25));
      active -= 1;
      if (sql.includes('FROM users')) {
        return { rows: [{ id: 'user-usage-1', subscription_tier: 'pro' }] };
      }
      if (sql.includes('FROM activities')) {
        return { rows: [{ activities_this_month: 7 }] };
      }
      return { rows: [] };
    },
  };

  let jsonPayload = null;
  const req = { userId: 'user-usage-1', app: { get: (k) => (k === 'db' ? mockPool : undefined) } };
  const res = {
    statusCode: 200,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      jsonPayload = payload;
      return this;
    },
  };

  await gamificationController.checkUsageLimits(req, res);

  assert.equal(res.statusCode, 200);
  assert.ok(jsonPayload, 'expected JSON limits response');
  assert.equal(queries.length, 2);
  assert.ok(maxActive >= 2, `expected concurrent tier + usage queries, got maxActive=${maxActive}`);
});

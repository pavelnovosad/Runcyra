'use strict';

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long';

const assert = require('assert').strict;
const EventEmitter = require('events');
const { dbClient } = require('../src/core/database/DatabaseClient');
const alerts = require('../src/utils/alerts');
const featureTracker = require('../src/core/middleware/featureTracker');
const performanceBudget = require('../src/core/middleware/performanceBudget');
const TokenService = require('../src/services/tokenService');
const { closeRedisClient } = require('../src/services/redisService');
const { authenticate, optionalAuth } = require('../src/middleware/auth');

function makeMockReq({ path = '/activities', baseUrl = '', method = 'GET', userId = null } = {}) {
  const store = new Map();
  return {
    path,
    baseUrl,
    method,
    userId,
    app: {
      get: (k) => store.get(k),
      set: (k, v) => store.set(k, v),
      _store: store,
    },
  };
}

function makeMockRes(statusCode = 200) {
  const res = new EventEmitter();
  res.statusCode = statusCode;
  res.headersSent = false;
  res._headers = {};
  res.setHeader = (k, v) => {
    res._headers[k] = v;
  };
  res.writeHead = () => res;
  return res;
}

async function runTests() {
  const origQuery = dbClient.query;
  const origRaiseAlert = alerts.raiseSystemAlert;
  const origIsBlacklisted = TokenService.isTokenBlacklisted;
  const origVerifyToken = TokenService.verifyToken;

  try {
    let dbWrites = 0;
    dbClient.query = async () => {
      dbWrites++;
      return { rows: [] };
    };

    featureTracker._resetForTesting();
    performanceBudget._resetForTesting();

    // 1. Arbitrary unknown paths collapse to 'other' instead of exhausting memory
    const appStore = new Map();
    const sharedApp = {
      get: (k) => appStore.get(k),
      set: (k, v) => appStore.set(k, v),
    };
    for (let i = 0; i < 50; i++) {
      const req = { path: `/random-flood-${i}/x`, method: 'GET', userId: null, app: sharedApp };
      const res = makeMockRes(404);
      let nextCalled = false;
      featureTracker(req, res, () => {
        nextCalled = true;
      });
      assert.equal(nextCalled, true);
      res.emit('finish');
    }
    const usageMap = appStore.get('memoryFeatureUsage');
    assert.deepEqual(Object.keys(usageMap), ['other']);
    assert.equal(usageMap.other, 50);
    assert.equal(dbWrites, 0, 'Unauthenticated/4xx/random paths must not write to PostgreSQL');

    // 2. Health check skips tracker and performanceBudget completely
    const healthReq = makeMockReq({ path: '/health', userId: 'u1' });
    const healthRes = makeMockRes(200);
    featureTracker(healthReq, healthRes, () => {});
    healthRes.emit('finish');
    assert.equal(dbWrites, 0, 'Health probes must not trigger DB writes');

    // 3. Authenticated 2xx request persists once per (userId, featureName) within 60s window
    for (let i = 0; i < 5; i++) {
      const req = makeMockReq({ path: '/activities', userId: 'athlete-1' });
      const res = makeMockRes(200);
      featureTracker(req, res, () => {});
      res.emit('finish');
    }
    assert.equal(
      dbWrites,
      1,
      'Repeated featureTracker DB writes must be throttled to 1 per 60s window'
    );

    // 4. performanceBudget skips health probes and throttles repeated latency alerts per route
    let alertCalls = 0;
    alerts.raiseSystemAlert = async () => {
      alertCalls++;
    };

    const realHrtime = process.hrtime;
    process.hrtime = (prev) => (prev ? [0, 120 * 1e6] : [100, 0]); // always 120ms (> 50ms budget)
    try {
      for (let i = 0; i < 5; i++) {
        const req = makeMockReq({ path: '/activities', method: 'GET' });
        const res = makeMockRes(200);
        performanceBudget(req, res, () => {});
        res.writeHead(200);
      }
      assert.equal(
        alertCalls,
        1,
        'Repeated slow-route latency alerts must be throttled to 1 per 60s'
      );
    } finally {
      process.hrtime = realHrtime;
    }

    // 5. optionalAuth + authenticate deduplicates JWT and blacklist checks
    let blacklistChecks = 0;
    let verifyChecks = 0;
    TokenService.isTokenBlacklisted = async () => {
      blacklistChecks++;
      return false;
    };
    TokenService.verifyToken = (tok) => {
      verifyChecks++;
      return tok === 'valid-tok' ? { userId: 'athlete-99' } : null;
    };
    const authReq = makeMockReq({ path: '/activities', userId: null });
    authReq.headers = { authorization: 'Bearer valid-tok' };
    const authRes = makeMockRes(200);
    authRes.status = (code) => {
      authRes.statusCode = code;
      return { json: () => authRes };
    };
    let next1 = false;
    let next2 = false;
    await optionalAuth(authReq, authRes, () => {
      next1 = true;
    });
    await authenticate(authReq, authRes, () => {
      next2 = true;
    });
    assert.equal(next1, true);
    assert.equal(next2, true);
    assert.equal(authReq.userId, 'athlete-99');
    assert.equal(blacklistChecks, 1, 'Blacklist must only be checked once per request');
    assert.equal(verifyChecks, 1, 'JWT signature must only be verified once per request');

    // 6. BedrockService aborts stalled upstream requests on timeoutMs
    const bedrockService = require('../src/services/ai/bedrockService');
    const origConfigured = bedrockService.isConfigured;
    const origClient = bedrockService.client;
    try {
      let receivedSignal = null;
      bedrockService.isConfigured = true;
      bedrockService.client = {
        send: (_cmd, opts) =>
          new Promise((_, reject) => {
            receivedSignal = opts?.abortSignal;
            opts?.abortSignal?.addEventListener(
              'abort',
              () => {
                const err = new Error('Request aborted');
                err.name = 'AbortError';
                reject(err);
              },
              { once: true }
            );
          }),
      };
      const result = await bedrockService.getCompletion('Test prompt', 'System', { timeoutMs: 30 });
      assert.equal(result, null, 'Timed-out Bedrock call must resolve cleanly to null fallback');
      assert.equal(receivedSignal?.aborted, true, 'Bedrock abortSignal must fire on timeout');

      // 6b. BedrockService defaults to EU Claude Haiku 4.5 inference profile and sends Anthropic Messages payload
      assert.equal(
        bedrockService.DEFAULT_BEDROCK_MODEL_ID,
        'eu.anthropic.claude-haiku-4-5-20251001-v1:0'
      );
      if (!process.env.AWS_BEDROCK_MODEL_ID) {
        assert.equal(bedrockService.modelId, 'eu.anthropic.claude-haiku-4-5-20251001-v1:0');
      }
      assert.equal(
        typeof bedrockService._formatHistoryBlock,
        'undefined',
        'Dead Llama/Titan _formatHistoryBlock must be removed'
      );
      let capturedInput = null;
      const origGuardrailId = process.env.AWS_BEDROCK_GUARDRAIL_ID;
      const origGuardrailVersion = process.env.AWS_BEDROCK_GUARDRAIL_VERSION;
      const origNodeEnv = process.env.NODE_ENV;
      try {
        process.env.AWS_BEDROCK_GUARDRAIL_ID = 'gr-test-123';
        process.env.AWS_BEDROCK_GUARDRAIL_VERSION = '1';
        bedrockService.client = {
          send: async (cmd) => {
            capturedInput = cmd.input;
            return {
              body: new TextEncoder().encode(
                JSON.stringify({ content: [{ text: '  Strong tempo effort.  ' }] })
              ),
            };
          },
        };
        const okText = await bedrockService.getCompletion('How was my run?', 'Coach system', {
          messages: [{ role: 'user', content: 'Hi' }],
        });
        assert.equal(okText, 'Strong tempo effort.');
        assert.equal(capturedInput.modelId, bedrockService.modelId);
        assert.equal(capturedInput.guardrailIdentifier, 'gr-test-123');
        assert.equal(capturedInput.guardrailVersion, '1');
        const parsedBody = JSON.parse(capturedInput.body);
        assert.equal(parsedBody.anthropic_version, 'bedrock-2023-05-31');
        assert.equal(parsedBody.system, 'Coach system');
        assert.equal(Array.isArray(parsedBody.messages), true);

        // Fail-closed in production when guardrail env vars are unset
        delete process.env.AWS_BEDROCK_GUARDRAIL_ID;
        delete process.env.AWS_BEDROCK_GUARDRAIL_VERSION;
        process.env.NODE_ENV = 'production';
        const unguarded = await bedrockService.getCompletion('Blocked prompt', 'Coach system');
        assert.equal(
          unguarded,
          null,
          'Production Bedrock call must fail closed without guardrails'
        );
      } finally {
        if (origGuardrailId === undefined) delete process.env.AWS_BEDROCK_GUARDRAIL_ID;
        else process.env.AWS_BEDROCK_GUARDRAIL_ID = origGuardrailId;
        if (origGuardrailVersion === undefined) delete process.env.AWS_BEDROCK_GUARDRAIL_VERSION;
        else process.env.AWS_BEDROCK_GUARDRAIL_VERSION = origGuardrailVersion;
        if (origNodeEnv === undefined) delete process.env.NODE_ENV;
        else process.env.NODE_ENV = origNodeEnv;
      }
    } finally {
      bedrockService.isConfigured = origConfigured;
      bedrockService.client = origClient;
    }

    // 7. sanitizeString strips scripts/HTML in linear O(n) time (ReDoS immunity)
    const { sanitizeString } = require('../src/middleware/validator');
    assert.equal(
      sanitizeString('  <script type="text/javascript">alert(1)</script><b>Hello</b> \x00 '),
      'Hello'
    );
    assert.equal(sanitizeString('5 < 10 and fast'), '5 < 10 and fast');
    const hugeScript = '<script>' + 'a<script>'.repeat(15000);
    const t0 = Date.now();
    const sanitizedHuge = sanitizeString(hugeScript);
    const elapsedMs = Date.now() - t0;
    assert.equal(sanitizedHuge, '');
    assert.ok(
      elapsedMs < 100,
      `sanitizeString took ${elapsedMs}ms on 100KB input (expected <100ms)`
    );

    const repeatOpenAngles = '<'.repeat(200000);
    const tOpen0 = Date.now();
    const sanitizedOpenAngles = sanitizeString(repeatOpenAngles);
    const elapsedOpenMs = Date.now() - tOpen0;
    assert.equal(sanitizedOpenAngles, repeatOpenAngles);
    assert.ok(
      elapsedOpenMs < 100,
      `sanitizeString took ${elapsedOpenMs}ms on 200KB unclosed '<' input (expected <100ms)`
    );

    // 8. handleWebhook verifies POST hub.verify_token and fails closed when STRAVA_WEBHOOK_SUBSCRIPTION_ID is unset
    const { handleWebhook } = require('../src/controllers/webhookController');
    const origSubId = process.env.STRAVA_WEBHOOK_SUBSCRIPTION_ID;
    const origVerifyTok = process.env.STRAVA_WEBHOOK_VERIFY_TOKEN;
    try {
      process.env.STRAVA_WEBHOOK_VERIFY_TOKEN = 'expected-verify-token';
      delete process.env.STRAVA_WEBHOOK_SUBSCRIPTION_ID;

      const challengeRes = makeMockRes(200);
      challengeRes.status = (code) => {
        challengeRes.statusCode = code;
        return {
          json: (body) => {
            challengeRes._body = body;
            return challengeRes;
          },
        };
      };
      await handleWebhook(
        { body: { hub: { mode: 'subscribe', challenge: 'evil-echo', verify_token: 'wrong' } } },
        challengeRes
      );
      assert.equal(
        challengeRes.statusCode,
        403,
        'POST hub.challenge without valid token must be rejected with 403'
      );

      const eventRes = makeMockRes(200);
      eventRes.status = (code) => {
        eventRes.statusCode = code;
        return {
          json: (body) => {
            eventRes._body = body;
            return eventRes;
          },
        };
      };
      await handleWebhook(
        { body: { owner_id: 1, object_id: 2, aspect_type: 'create', object_type: 'activity' } },
        eventRes
      );
      assert.equal(
        eventRes.statusCode,
        503,
        'POST webhook event must fail closed when subscription id env is unset'
      );
    } finally {
      if (origSubId === undefined) delete process.env.STRAVA_WEBHOOK_SUBSCRIPTION_ID;
      else process.env.STRAVA_WEBHOOK_SUBSCRIPTION_ID = origSubId;
      if (origVerifyTok === undefined) delete process.env.STRAVA_WEBHOOK_VERIFY_TOKEN;
      else process.env.STRAVA_WEBHOOK_VERIFY_TOKEN = origVerifyTok;
    }

    // -------------------------------------------------------------------------
    // 9. App Content-Type guard returns 415 for non-empty unsupported POST bodies
    // -------------------------------------------------------------------------
    {
      const http = require('http');
      const { createApp } = require('../src/app');
      const app = createApp();
      const server = http.createServer(app);
      await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
      const { port } = server.address();
      try {
        const sendReq = (headers, body) =>
          new Promise((resolve, reject) => {
            const req = http.request(
              { hostname: '127.0.0.1', port, path: '/api/v1/meets', method: 'POST', headers },
              (res) => {
                res.resume();
                res.on('end', () => resolve(res.statusCode));
              }
            );
            req.on('error', reject);
            if (body) req.write(body);
            req.end();
          });

        const unsupportedStatus = await sendReq(
          { 'Content-Type': 'text/plain', 'Content-Length': '11' },
          'hello=world'
        );
        assert.equal(unsupportedStatus, 415, 'Non-empty text/plain POST must return 415');

        const emptyPostStatus = await sendReq({ 'Content-Length': '0' });
        assert.notEqual(emptyPostStatus, 415, 'Empty POST body must not be rejected with 415');

        const jsonPostStatus = await sendReq(
          { 'Content-Type': 'application/json', 'Content-Length': '2' },
          '{}'
        );
        assert.notEqual(jsonPostStatus, 415, 'application/json POST must pass Content-Type guard');
      } finally {
        await new Promise((resolve) => server.close(resolve));
      }
    }

    console.log('middlewareHardening tests passed (9 test groups).');
  } finally {
    dbClient.query = origQuery;
    alerts.raiseSystemAlert = origRaiseAlert;
    TokenService.isTokenBlacklisted = origIsBlacklisted;
    TokenService.verifyToken = origVerifyToken;
    await closeRedisClient();
  }
}

runTests()
  .then(() => {
    process.exit(0);
  })
  .catch((err) => {
    console.error(err);
    process.exit(1);
  });

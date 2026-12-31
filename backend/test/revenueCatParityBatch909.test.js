const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

process.env.NODE_ENV = process.env.NODE_ENV || 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'batch909_test_jwt_secret_123456';

const { handleRevenueCatWebhook } = require('../src/controllers/webhookController');
const { overtrainingDetectionJob } = require('../src/jobs/scheduledJobs');

test('Batch 909 (21253964): Node RevenueCat webhook maps plus/pro/elite accurately without upgrading plus to pro', async () => {
  const prevSecret = process.env.REVENUECAT_WEBHOOK_SECRET;
  const prevNodeEnv = process.env.NODE_ENV;
  process.env.REVENUECAT_WEBHOOK_SECRET = 'test_rc_secret_909';
  process.env.NODE_ENV = 'production';

  try {
    const recorded = [];
    const mockDb = {
      query: async (_sql, params) => {
        recorded.push(params[0]);
        return { rows: [{ id: params[1], subscription_tier: params[0] }] };
      },
    };
    const app = { get: (k) => (k === 'db' ? mockDb : null) };
    const uuid = '11111111-1111-4111-8111-111111111111';

    for (const [ent, expected] of [
      ['plus_monthly', 'plus'],
      ['pro', 'pro'],
      ['elite_coaching', 'elite'],
    ]) {
      let statusCode = 0;
      let payload = null;
      await handleRevenueCatWebhook(
        {
          app,
          headers: { authorization: 'Bearer test_rc_secret_909' },
          body: {
            event: {
              id: `evt_${ent}`,
              type: 'INITIAL_PURCHASE',
              environment: 'PRODUCTION',
              app_user_id: uuid,
              entitlement_ids: [ent],
              event_timestamp_ms: Date.now(),
            },
          },
        },
        {
          status(code) {
            statusCode = code;
            return this;
          },
          json(body) {
            payload = body;
            return this;
          },
        }
      );
      assert.equal(statusCode, 200);
      assert.equal(payload.subscriptionTier, expected);
    }

    assert.deepEqual(recorded, ['plus', 'pro', 'elite']);
  } finally {
    if (prevSecret === undefined) delete process.env.REVENUECAT_WEBHOOK_SECRET;
    else process.env.REVENUECAT_WEBHOOK_SECRET = prevSecret;
    if (prevNodeEnv === undefined) delete process.env.NODE_ENV;
    else process.env.NODE_ENV = prevNodeEnv;
  }
});

test('Batch 909 (21253964): Lambda RevenueCat handler enforces local-dev sandbox gate and maps elite to tier 3', () => {
  const lambdaPath = path.resolve(
    __dirname,
    '../../infrastructure/aws-terraform/lambda/lambda_function.py'
  );
  const src = fs.readFileSync(lambdaPath, 'utf8');
  assert.match(src, /is_local_dev = runtime_env in \('local', 'dev', 'development', 'test'\)/);
  assert.match(src, /if is_elite:\s+tier_index = 3/);
  assert.match(src, /elif is_pro_ent:\s+tier_index = 2/);
  assert.match(src, /elif is_plus:\s+tier_index = 1/);
});

test('Batch 909 (52d256ca, 3e8e4c33): overtrainingDetectionJob writes redacted aggregate alert to system_alerts', async () => {
  let executedSql = '';
  await overtrainingDetectionJob({
    query: async (sql) => {
      executedSql = sql;
      return { rows: [{ id: 'a1' }] };
    },
  });
  assert.match(executedSql, /INSERT INTO system_alerts/);
  assert.doesNotMatch(executedSql, /INSERT INTO notifications/);
  assert.doesNotMatch(executedSql, /'user_id'/);
  assert.match(executedSql, /'flagged_count'/);
});

test('Batch 915 (GDPR Art. 17): privacy erasure deletes system_alerts scoped by details user_id', () => {
  const privacyPath = path.resolve(__dirname, '../src/routes/privacy.js');
  const src = fs.readFileSync(privacyPath, 'utf8');
  assert.match(src, /table:\s*'system_alerts'/);
  assert.match(src, /DELETE FROM system_alerts WHERE details->>'user_id' = \$1::text/);
});

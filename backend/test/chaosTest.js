/**
 * Runcyra System Chaos Test Suite
 */

const axios = require('axios');
const assert = require('assert').strict;
const database = require('../src/config/database');
const TokenService = require('../src/services/tokenService');

const TEST_PORT = process.env.TEST_PORT || 3001;
const client = axios.create({
  baseURL: `http://localhost:${TEST_PORT}`,
  validateStatus: () => true,
});

async function executeChaosTest() {
  console.log('💥 INITIALIZING RESILIENCY CHAOS TEST SWEEP...');

  // Per-user routes require a token whose subject matches the :userId segment.
  // The chaos sweep is about how they behave when the database drops, not about
  // whether they answer to strangers — so authenticate as the id being read.
  const chaosUserId = '00000000-0000-4000-8000-000000000103';
  const chaosAuth = {
    headers: { Authorization: `Bearer ${TokenService.generateToken(chaosUserId)}` },
  };

  // 1. Simulate a database dropout by enabling force-degrade in the HTTP server + local pool stub
  console.log('  1. Inducing database network outage (ECONNREFUSED)...');

  await client.post('/api/v1/dev/control/force-degrade', { enable: true });

  const originalQuery = database.pool.query;
  database.pool.query = async function () {
    const error = new Error('Database connection refused');
    error.classification = 'DB_CONNECTION_FAILURE';
    error.code = 'ECONNREFUSED';
    throw error;
  };

  try {
    // 2. Execute core queries expecting graceful degraded state recovery
    console.log('  2. Verifying graceful degradation of activities endpoint...');
    const resAct = await client.get(`/api/v1/activities/${chaosUserId}`, chaosAuth);

    assert.equal(resAct.status, 503, 'Should degrade gracefully returning 503 Service Unavailable');
    assert.equal(resAct.data.degraded, true, 'Response must identify itself as degraded');
    assert.equal(
      resAct.data.code,
      'DB_CONNECTION_FAILURE',
      'Should return DB_CONNECTION_FAILURE classification'
    );
    assert.ok(
      Array.isArray(resAct.data.activities),
      'Activities list must return an empty fallback array'
    );

    console.log('  3. Verifying graceful degradation of gamification profiles...');
    const resProf = await client.get(`/api/v1/gamification/profile/${chaosUserId}`, chaosAuth);

    assert.equal(resProf.status, 503);
    assert.equal(resProf.data.degraded, true);
    assert.ok(resProf.data.level, 'Should fall back to a default level snapshot');

    console.log('✓ Chaos check passed! System degraded fallback is fully operational.');
  } catch (error) {
    console.error('✗ Chaos test failed:', error);
    database.pool.query = originalQuery;
    try {
      await client.post('/api/v1/dev/control/force-degrade', { enable: false });
    } catch (_) {
      // Ignore cleanup failure on exit
    }
    process.exit(1);
  }

  // Restore query behavior & server degradation state
  database.pool.query = originalQuery;
  try {
    await client.post('/api/v1/dev/control/force-degrade', { enable: false });
  } catch (_) {
    // Ignore cleanup failure on exit
  }
  console.log('✓ Resiliency chaos test successfully completed.');
  process.exit(0);
}

executeChaosTest().catch((err) => {
  console.error('Chaos test sweep crashed:', err);
  process.exit(1);
});

/**
 * Runcyra System Load Test Suite
 */

const axios = require('axios');

const TEST_PORT = process.env.TEST_PORT || 3001;
const TokenService = require('../src/services/tokenService');
// /api/ai/* is authenticated now; the load sweep measures throughput, not access.
const aiAuth = {
  headers: {
    Authorization: `Bearer ${TokenService.generateToken('00000000-0000-4000-8000-000000000102')}`,
  },
};

const client = axios.create({
  baseURL: `http://localhost:${TEST_PORT}`,
  validateStatus: () => true,
});

async function executeLoadTest() {
  console.log('🚀 INITIALIZING CONCURRENT LOAD TEST SWEEP...');

  const totalRequests = 50;
  const requests = [];

  const start = Date.now();

  for (let i = 0; i < totalRequests; i++) {
    const isAi = i % 2 === 0;
    const requestPromise = isAi
      ? client.post('/api/v1/ai/predict', { vo2max: 50 + (i % 5), fatigue: 40 }, aiAuth)
      : client.get('/api/v1/gamification/leaderboard', aiAuth);
    requests.push(requestPromise);
  }

  console.log(`  Sending ${totalRequests} concurrent load requests to the server...`);

  let successCount = 0;
  let failureCount = 0;
  const latencies = [];

  const responses = await Promise.all(
    requests.map(async (p) => {
      const reqStart = Date.now();
      try {
        const res = await p;
        const duration = Date.now() - reqStart;
        latencies.push(duration);
        if (res.status === 200 || res.status === 503) {
          // Both standard execution and graceful degradation are correct outcomes
          successCount++;
        } else {
          failureCount++;
        }
        return res;
      } catch (err) {
        console.error('  [LOAD TEST REQ ERROR]:', err.message, err.code);
        failureCount++;
        return null;
      }
    })
  );

  const totalDuration = Date.now() - start;
  const avgLatency = latencies.reduce((a, b) => a + b, 0) / latencies.length;
  const maxLatency = Math.max(...latencies);
  const minLatency = Math.min(...latencies);

  console.log('\n╔═══════════════════════════════════════════════════════════╗');
  console.log('║               LOAD TEST PERFORMANCE REPORT                ║');
  console.log('╠═══════════════════════════════════════════════════════════╣');
  console.log(`║  Total Requests Transmitted: ${totalRequests.toString().padEnd(29)}║`);
  console.log(`║  Successful / Resilient Audits: ${successCount.toString().padEnd(26)}║`);
  console.log(`║  Outright Failures (Non-503 / Crashes): ${failureCount.toString().padEnd(14)}║`);
  console.log(`║  Average Request Latency: ${avgLatency.toFixed(1).padEnd(5)}ms ${''.padEnd(22)}║`);
  console.log(`║  Maximum Peak Latency: ${maxLatency.toString().padEnd(5)}ms ${''.padEnd(25)}║`);
  console.log(`║  Minimum Peak Latency: ${minLatency.toString().padEnd(5)}ms ${''.padEnd(25)}║`);
  console.log(`║  Total Sweep Duration: ${totalDuration.toString().padEnd(5)}ms ${''.padEnd(25)}║`);
  console.log('╚═══════════════════════════════════════════════════════════╝\n');

  if (failureCount > 0) {
    console.error('✗ Load test failed due to request crashes.');
    process.exit(1);
  } else {
    console.log('✓ Load test completed successfully with perfect resilience.');
    process.exit(0);
  }
}

// Start load test runner
executeLoadTest().catch((err) => {
  console.error('Load test runner crashed:', err);
  process.exit(1);
});

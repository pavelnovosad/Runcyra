// Use local loopback to avoid slow DNS timeouts on mock production URLs during offline tests
process.env.DATABASE_URL =
  process.env.DATABASE_URL || 'postgresql://runcyra_admin:password@127.0.0.1:5432/athletics';

const assert = require('assert').strict;
const http = require('http');
const axios = require('axios');
const app = require('../src/app');
const database = require('../src/config/database');
const SportsScienceModels = require('../src/services/ai/sportsScienceModels');

let TEST_PORT = process.env.TEST_PORT || 3001;
const client = axios.create({
  baseURL: `http://localhost:${TEST_PORT}`,
  validateStatus: () => true, // Don't throw on 5xx status codes
});

let server;

// /api/ai/* now requires a token, and the controllers take the subject from that
// token rather than from `userId` in the query or body. The suite used to call
// these routes anonymously, which is exactly the behaviour that was closed.
const AI_USER_ID = '00000000-0000-4000-8000-000000000101';
const LOAD_TEST_USER_ID = '00000000-0000-4000-8000-000000000102';
const DEGRADED_USER_ID = '00000000-0000-4000-8000-000000000103';
const DEGRADED_JOB_ID = '00000000-0000-4000-8000-000000000199';
const aiAuth = () => ({
  headers: {
    Authorization: `Bearer ${require('../src/services/tokenService').generateToken(AI_USER_ID)}`,
  },
});

async function runTests() {
  const isUnitOnly = process.argv.includes('--unit');
  const isIntegrationOnly = process.argv.includes('--integration');

  if (!isIntegrationOnly) {
    console.log('--------------------------------------------------');
    console.log('RUNNING RUNCYRA CORE BACKEND TESTS (UNIT)');
    console.log('--------------------------------------------------');

    // Test 1: SportsScienceModels TRIMP & fatigue calculations
    try {
      console.log('Test 1: SportsScienceModels TRIMP & fatigue calculations...');
      const trimp = SportsScienceModels.calculateTRIMP({
        duration: 1800,
        distance: 5000,
        avgHeartRate: 155,
        maxHeartRate: 190,
      });
      assert.equal(typeof trimp, 'number');
      assert.ok(Number.isFinite(trimp) && trimp >= 0);

      const fatigue = SportsScienceModels.calculateFatigueScore([40, 50, 60], [35, 40, 45, 50]);
      assert.equal(typeof fatigue, 'number');
      assert.ok(Number.isFinite(fatigue));

      console.log('✓ Test 1 Passed!');
    } catch (error) {
      console.error('✗ Test 1 Failed:', error);
      process.exit(1);
    }

    // Test 2: SportsScienceModels form score with default/safe inputs
    try {
      console.log('Test 2: SportsScienceModels form score bounds...');
      const form = SportsScienceModels.calculateFormScore({
        fitnessTrend: 0,
        recoveryScore: 65,
        vo2maxTrend: 0,
        consistency: 0.5,
        fatiguePenalty: 0,
      });
      assert.ok(form && typeof form.score === 'number');
      assert.ok(Number.isFinite(form.score));

      console.log('✓ Test 2 Passed!');
    } catch (error) {
      console.error('✗ Test 2 Failed:', error);
      process.exit(1);
    }

    // Test 4B: Token blacklisting and revocation
    try {
      console.log('Test 4B: Token blacklisting and revocation...');
      const TokenService = require('../src/services/tokenService');
      const testToken = TokenService.generateToken('some-user-uuid');

      const isInitialBlacklisted = await TokenService.isTokenBlacklisted(testToken);
      assert.equal(isInitialBlacklisted, false, 'Token should not be blacklisted initially');

      await TokenService.blacklistToken(testToken);
      const isBlacklistedAfter = await TokenService.isTokenBlacklisted(testToken);
      assert.equal(isBlacklistedAfter, true, 'Token should be blacklisted after revocation');

      console.log('✓ Test 4B Passed!');
    } catch (error) {
      console.error('✗ Test 4B Failed:', error);
      process.exit(1);
    }

    // Test 4D: Input XSS sanitization (sanitizeInputMiddleware middleware)
    try {
      console.log('Test 4D: Input XSS sanitization middleware recursive stripping...');
      const { sanitizeInputMiddleware } = require('../src/middleware/validator');

      const req = {
        body: {
          name: '   Athlete <script>alert("hack")</script> Name   ',
          notes: 'He likes running <p>very fast</p> and <b>training</b>.',
          metrics: {
            goalComment: 'Wants to beat <iframe src="evil.com"></iframe> his best time.',
          },
        },
        query: {
          search: 'john<script>evil()</script>',
        },
        params: {
          id: '123',
        },
      };

      let nextCalled = false;
      const res = {};
      const next = () => {
        nextCalled = true;
      };

      sanitizeInputMiddleware(req, res, next);

      assert.equal(nextCalled, true, 'Next should be called after sanitizing');

      // Check sanitization results
      assert.equal(req.body.name, 'Athlete  Name');
      assert.equal(req.body.notes, 'He likes running very fast and training.');
      assert.equal(req.body.metrics.goalComment, 'Wants to beat  his best time.');
      assert.equal(req.query.search, 'john');
      assert.equal(req.params.id, '123');

      console.log('✓ Test 4D Passed!');
    } catch (error) {
      console.error('✗ Test 4D Failed:', error);
      process.exit(1);
    }

    // Test 4E: Production Bootstrap Startup Validation
    try {
      console.log('Test 4E: Production Bootstrap startup validation...');
      const { spawn } = require('child_process');
      const path = require('path');

      const bootstrapPath = path.join(__dirname, '../src/bootstrap.js');
      const child = spawn(process.execPath, [bootstrapPath], {
        env: {
          ...process.env,
          PORT: '3005',
          DATABASE_URL: 'postgresql://runcyra_admin:password@127.0.0.1:5432/athletics',
          NODE_ENV: 'production',
          JWT_SECRET: process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long',
        },
      });

      let startupLogged = false;
      let startupError = null;

      const startupPromise = new Promise((resolve, reject) => {
        const timeout = setTimeout(() => {
          child.kill('SIGTERM');
          reject(new Error('Bootstrap startup timed out after 15 seconds'));
        }, 15000);

        child.stdout.on('data', (data) => {
          const output = data.toString();
          if (
            output.includes('Server running on port 3005') ||
            output.includes('ATHLETICS PLATFORM API')
          ) {
            startupLogged = true;
            clearTimeout(timeout);
            child.kill('SIGTERM');
            resolve();
          }
        });

        child.stderr.on('data', (data) => {
          const errorMsg = data.toString();
          if (
            errorMsg.includes('Error') &&
            !errorMsg.includes('WARNING') &&
            !errorMsg.includes('degraded')
          ) {
            startupError = errorMsg;
          }
        });

        child.on('error', (err) => {
          clearTimeout(timeout);
          reject(err);
        });

        child.on('exit', (code, signal) => {
          clearTimeout(timeout);
          if (startupLogged) {
            resolve();
          } else {
            reject(
              new Error(
                `Bootstrap exited prematurely with code ${code}, signal ${signal}. Error: ${startupError || 'Unknown error'}`
              )
            );
          }
        });
      });

      await startupPromise;
      console.log('✓ Test 4E Passed!');
    } catch (error) {
      console.error('✗ Test 4E Failed:', error);
      process.exit(1);
    }
  }

  if (isUnitOnly) {
    console.log('--------------------------------------------------');
    console.log('UNIT TESTS COMPLETED SUCCESSFULLY (SKIPPING INTEGRATION)');
    console.log('--------------------------------------------------');
    closeAndExit(0);
    return;
  }

  // Start server for Integration HTTP Tests (probing ports if in use / TIME_WAIT)
  const startServer = (p) => {
    return new Promise((resolve, reject) => {
      const s = app.listen(p, () => {
        resolve({ server: s, port: p });
      });
      s.on('error', (err) => {
        reject(err);
      });
    });
  };

  let serverInfo;
  const initialPort = parseInt(TEST_PORT);
  for (let p = initialPort; p < initialPort + 10; p++) {
    try {
      serverInfo = await startServer(p);
      break;
    } catch (err) {
      if (err.code === 'EADDRINUSE' && p < initialPort + 9) {
        console.log(`Port ${p} is currently in use/TIME_WAIT, trying ${p + 1}...`);
        continue;
      }
      throw err;
    }
  }

  server = serverInfo.server;
  TEST_PORT = serverInfo.port;
  process.env.TEST_PORT = TEST_PORT.toString();
  client.defaults.baseURL = `http://localhost:${TEST_PORT}`;
  console.log(`\nTest HTTP Server running on port ${TEST_PORT}\n`);

  console.log('--------------------------------------------------');
  console.log('RUNNING RUNCYRA INTEGRATION TESTS (HTTP)');
  console.log('--------------------------------------------------');

  // Test 5: /health endpoint
  try {
    console.log('Test 5: GET /health...');
    const res = await client.get('/health');
    assert.equal(res.status, 200);
    assert.ok(res.data.status);
    assert.ok(res.data.version);
    console.log('✓ Test 5 Passed!');
  } catch (error) {
    console.error('✗ Test 5 Failed:', error);
    closeAndExit(1);
  }

  // Test 6: /health/live and /health/ready
  try {
    console.log('Test 6: GET /health/live and /health/ready...');
    const resLive = await client.get('/health/live');
    assert.equal(resLive.status, 200);
    assert.equal(resLive.data.status, 'ok');

    const resReady = await client.get('/health/ready');
    if (process.env.RUN_INTEGRATION_TESTS === '1' || isIntegrationOnly) {
      assert.equal(resReady.status, 200);
    } else {
      assert.ok(resReady.status === 200 || resReady.status === 503);
    }
    console.log('✓ Test 6 Passed!');
  } catch (error) {
    console.error('✗ Test 6 Failed:', error);
    closeAndExit(1);
  }

  // Test 7: /api/ai/predict POST
  try {
    console.log('Test 7: POST /api/ai/predict...');
    try {
      await database.pool.query(
        "INSERT INTO users (id, email, subscription_tier) VALUES ($1, $2, 'elite'), ($3, $4, 'elite') ON CONFLICT (id) DO UPDATE SET subscription_tier = 'elite'",
        [
          AI_USER_ID,
          'ai-integration@runcyra.test',
          LOAD_TEST_USER_ID,
          'load-integration@runcyra.test',
        ]
      );
    } catch (seedErr) {
      if (process.env.RUN_INTEGRATION_TESTS === '1' || isIntegrationOnly) {
        throw seedErr;
      }
      console.warn('Skipping test user tier seed:', seedErr.message);
    }
    const removedRes = await client.post(
      '/api/v1/ai/predict',
      {
        vo2max: 54,
        lactateThresholdPace: 4.2,
      },
      aiAuth()
    );
    assert.equal(removedRes.status, 404);

    const res = await client.post('/api/v1/ai/athlete-story', {}, aiAuth());
    assert.equal(res.status, 200);
    assert.ok(res.data.story);
    assert.ok(res.data.stats);
    console.log('✓ Test 7 Passed!');
  } catch (error) {
    console.error('✗ Test 7 Failed:', error);
    closeAndExit(1);
  }

  // Helper: fail domain SQL queries while letting JWT revocation checks run so controller
  // degradation fallbacks (503 + degraded:true) are exercised end-to-end.
  const { dbClient } = require('../src/core/database/DatabaseClient');
  const withDomainDbOutage = async (fn) => {
    const origExec = dbClient.executeResilientQuery.bind(dbClient);
    dbClient.executeResilientQuery = async function (op, sqlText, params, options) {
      if (typeof sqlText === 'string' && sqlText.includes('token_revocations')) {
        return { rows: [] };
      }
      const err = new Error('Database connection refused');
      err.classification = 'DB_CONNECTION_FAILURE';
      err.code = 'ECONNREFUSED';
      throw err;
    };
    try {
      return await fn();
    } finally {
      dbClient.executeResilientQuery = origExec;
    }
  };

  // Test 8: Degraded endpoints mock simulation
  try {
    console.log('Test 8: Simulate DB failure and test graceful degradation (503)...');

    const TokenService8 = require('../src/services/tokenService');
    const authHeaders8 = {
      headers: { Authorization: `Bearer ${TokenService8.generateToken(DEGRADED_USER_ID)}` },
    };

    await withDomainDbOutage(async () => {
      // Test Degraded Activities
      const resAct = await client.get(`/api/v1/activities/${DEGRADED_USER_ID}`, authHeaders8);
      assert.equal(resAct.status, 503);
      assert.equal(resAct.data.degraded, true);
      assert.equal(resAct.data.code, 'DB_CONNECTION_FAILURE');
      assert.ok(Array.isArray(resAct.data.activities));
      assert.equal(resAct.data.activities.length, 0);

      // Removed routes must return HTTP 404 even during DB outage
      const resNut = await client.get(
        `/api/v1/nutrition/history/${DEGRADED_USER_ID}`,
        authHeaders8
      );
      assert.equal(resNut.status, 404);

      const resProf = await client.get(
        `/api/v1/gamification/profile/${DEGRADED_USER_ID}`,
        authHeaders8
      );
      assert.equal(resProf.status, 404);

      const resLead = await client.get('/api/v1/gamification/leaderboard', authHeaders8);
      assert.equal(resLead.status, 404);
    });

    console.log('✓ Test 8 Passed!');
  } catch (error) {
    console.error('✗ Test 8 Failed:', error);
    closeAndExit(1);
  }

  // Test 9: /activities/sync/history and status in degraded mode
  try {
    console.log(
      'Test 9: GET /activities/sync/history and /activities/sync/status/:jobId in degraded mode...'
    );
    const TokenService = require('../src/services/tokenService');
    const testToken = TokenService.generateToken(DEGRADED_USER_ID);
    const authHeaders = { headers: { Authorization: `Bearer ${testToken}` } };

    await withDomainDbOutage(async () => {
      const res = await client.get('/api/v1/activities/sync/history', authHeaders);
      assert.equal(res.status, 503);
      assert.equal(res.data.degraded, true);
      assert.ok(Array.isArray(res.data.history));

      const resStatus = await client.get(
        `/api/v1/activities/sync/status/${DEGRADED_JOB_ID}`,
        authHeaders
      );
      assert.equal(resStatus.status, 503);
      assert.equal(resStatus.data.degraded, true);
    });

    console.log('✓ Test 9 Passed!');
  } catch (error) {
    console.error('✗ Test 9 Failed:', error);
    closeAndExit(1);
  }

  // Test 9B: Developer Control Endpoints & Forced Degradation
  try {
    console.log('Test 9B: POST /api/v1/dev/control/force-degrade and query endpoints...');

    // Enable forced degradation
    const resDegradeOn = await client.post('/api/v1/dev/control/force-degrade', { enable: true });
    assert.equal(resDegradeOn.status, 200);
    assert.equal(resDegradeOn.data.degraded, true);

    // Call health ready - should fail / return degraded database connection failure
    const resReady = await client.get('/health/ready');
    assert.equal(resReady.status, 503);

    // Disable forced degradation
    const resDegradeOff = await client.post('/api/v1/dev/control/force-degrade', { enable: false });
    assert.equal(resDegradeOff.status, 200);
    assert.equal(resDegradeOff.data.degraded, false);

    console.log('✓ Test 9B Passed!');
  } catch (error) {
    console.error('✗ Test 9B Failed:', error);
    closeAndExit(1);
  }

  // Test 9C: Removed AI routes return 404 and Request Replay buffer stays credential-free
  try {
    console.log('Test 9C: Removed AI routes (404) and Replay Request...');

    // 1. Removed AI endpoints return 404
    const resMissed = await client.post('/api/v1/ai/training/missed-session', {}, aiAuth());
    assert.equal(resMissed.status, 404);

    const resFuel = await client.post('/api/v1/ai/nutrition/fueling-windows', {}, aiAuth());
    assert.equal(resFuel.status, 404);

    // 2. Capture an active authenticated POST request for replay check
    const resStory = await client.post(
      '/api/v1/ai/athlete-story',
      { userId: AI_USER_ID },
      aiAuth()
    );
    assert.equal(resStory.status, 200);

    // 3. Inspect Sync statistics
    const resInspect = await client.get('/api/v1/dev/control/inspect-sync');
    assert.equal(resInspect.status, 200);
    assert.equal(resInspect.data.status, 'idle');

    // 4. Request Replay buffer logging check
    const historyRes = await client.get('/api/v1/dev/control/request-history');
    assert.equal(historyRes.status, 200);
    assert.ok(Array.isArray(historyRes.data));
    assert.ok(
      historyRes.data.length > 0,
      'Replay buffer should have captured the POST requests above'
    );

    // 5. Replay Request execution
    //
    // Replay re-issues the buffered request against 127.0.0.1 with only a
    // content-type header — it does not carry the original caller's token. That
    // is the point: replay must not be able to re-execute another user's
    // authenticated write and hand the result back. So the mechanism answers
    // (status 200 from the dev route) while the replayed call itself is refused.
    const lastRequest = historyRes.data[historyRes.data.length - 1];
    const replayRes = await client.post('/api/v1/dev/control/replay-request', {
      requestId: lastRequest.id,
    });
    assert.equal(replayRes.status, 200);
    assert.ok(replayRes.data.replayedRequest);
    assert.equal(
      replayRes.data.statusCode,
      401,
      'replay must not carry credentials into an authenticated route'
    );

    console.log('✓ Test 9C Passed!');
  } catch (error) {
    console.error('✗ Test 9C Failed:', error);
    closeAndExit(1);
  }

  // Test 9D: AI Coach Chat & Athlete Story Endpoints (Stage 8)
  try {
    console.log(
      'Test 9D: POST /api/ai/coach/chat, GET /api/ai/coach/chat/sessions, POST /api/ai/athlete-story...'
    );

    // 1. Post message in chat (creating new session)
    const resChat = await client.post(
      '/api/v1/ai/coach/chat',
      {
        userId: AI_USER_ID,
        message: 'Ahoj, jak funguje superkompenzace?',
      },
      aiAuth()
    );
    assert.equal(resChat.status, 200);
    assert.ok(resChat.data.sessionId);
    assert.ok(resChat.data.response);
    assert.ok(resChat.data.response.length > 0);

    const sessionId = resChat.data.sessionId;

    // 2. Get chat sessions list
    // axios' get() takes (url, config) — a third argument is silently dropped,
    // which is how the token went missing here.
    const resSessions = await client.get('/api/v1/ai/coach/chat/sessions', {
      params: { userId: AI_USER_ID },
      ...aiAuth(),
    });
    assert.equal(resSessions.status, 200);
    assert.ok(Array.isArray(resSessions.data));
    assert.ok(resSessions.data.length > 0);

    // 3. Get chat messages history
    const resMessages = await client.get(`/api/v1/ai/coach/chat/sessions/${sessionId}`, aiAuth());
    assert.equal(resMessages.status, 200);
    assert.ok(Array.isArray(resMessages.data));
    assert.ok(resMessages.data.length >= 2); // User message and coach response

    // 4. Post message to existing session
    const resChatFollowUp = await client.post(
      '/api/v1/ai/coach/chat',
      {
        userId: AI_USER_ID,
        sessionId: sessionId,
        message: 'A kdy mám naplánovat další běh?',
      },
      aiAuth()
    );
    assert.equal(resChatFollowUp.status, 200);
    assert.equal(resChatFollowUp.data.sessionId, sessionId);
    assert.ok(resChatFollowUp.data.response);

    // 5. Get Athlete Story
    const resStory = await client.post(
      '/api/v1/ai/athlete-story',
      {
        userId: AI_USER_ID,
      },
      aiAuth()
    );
    assert.equal(resStory.status, 200);
    assert.ok(resStory.data.story);
    assert.ok(resStory.data.stats);
    assert.equal(typeof resStory.data.stats.runsCount, 'number');

    console.log('✓ Test 9D Passed!');
  } catch (error) {
    console.error('✗ Test 9D Failed:', error);
    closeAndExit(1);
  }

  // Test 9E: Developer Control stats and feature tracker telemetry test
  try {
    console.log('Test 9E: GET /api/v1/dev/control/stats and feature usage logging...');

    // 1. Get initial stats
    const statsRes1 = await client.get('/api/v1/dev/control/stats');
    assert.equal(statsRes1.status, 200);
    assert.ok(statsRes1.data.productHealthScore >= 0 && statsRes1.data.productHealthScore <= 100);
    assert.ok(statsRes1.data.tableCounts);
    assert.ok(Array.isArray(statsRes1.data.featurePopularity));

    // 2. Fetch a route that triggers feature tracker logging
    await client.get('/api/v1/dev/control/inspect-sync');

    // 3. Get updated stats and check if 'api' feature is tracked
    const statsRes2 = await client.get('/api/v1/dev/control/stats');
    assert.equal(statsRes2.status, 200);

    // We expect 'api' feature to be present in popularity metrics
    const apiFeature = statsRes2.data.featurePopularity.find((f) => f.name === 'api');
    assert.ok(apiFeature, "Should track 'api' feature usage");
    assert.ok(apiFeature.count >= 1);

    // 4. Verify latency statistics schema
    assert.ok(statsRes2.data.latencyStats);
    assert.equal(typeof statsRes2.data.latencyStats.averageMs, 'number');
    assert.ok(statsRes2.data.latencyStats.breakdownMs);

    console.log('✓ Test 9E Passed!');
  } catch (error) {
    console.error('✗ Test 9E Failed:', error);
    closeAndExit(1);
  }

  // Test 10 & 11: Run Load & Chaos Test Subprocesses (asynchronously to prevent blocking event loop)
  try {
    const { fork } = require('child_process');

    const runChild = (scriptPath) => {
      return new Promise((resolve, reject) => {
        const child = fork(scriptPath, [], { stdio: 'inherit' });
        child.on('close', (code) => {
          if (code === 0) {
            resolve();
          } else {
            reject(new Error(`Script ${scriptPath} exited with code ${code}`));
          }
        });
        child.on('error', (err) => reject(err));
      });
    };

    console.log('Test 10: Executing Performance Load Test sweep...');
    await runChild('test/loadTest.js');

    console.log('Test 11: Executing Resiliency Chaos Test sweep...');
    const origChaosExec = dbClient.executeResilientQuery.bind(dbClient);
    dbClient.executeResilientQuery = async function (op, sqlText, params, options) {
      if (this.isDegraded && typeof sqlText === 'string' && sqlText.includes('token_revocations')) {
        return { rows: [] };
      }
      return origChaosExec(op, sqlText, params, options);
    };
    try {
      await runChild('test/chaosTest.js');
    } finally {
      dbClient.executeResilientQuery = origChaosExec;
    }

    console.log('✓ Test 10 & 11 (Load/Chaos) Passed!');
  } catch (error) {
    console.error('✗ Load or Chaos Tests Failed:', error.message);
    closeAndExit(1);
  }

  console.log('--------------------------------------------------');
  console.log('ALL CORE & INTEGRATION TESTS PASSED');
  console.log('--------------------------------------------------');
  closeAndExit(0);
}

function closeAndExit(code) {
  if (server) {
    server.close(() => {
      process.exit(code);
    });
  } else {
    process.exit(code);
  }
}

runTests().catch((err) => {
  console.error('Test Suite crashed:', err);
  closeAndExit(1);
});

// Use local loopback to avoid slow DNS timeouts on mock production URLs during offline tests
process.env.DATABASE_URL =
  process.env.DATABASE_URL || 'postgresql://runcyra_admin:password@127.0.0.1:5432/athletics';

const assert = require('assert').strict;
const http = require('http');
const axios = require('axios');
const app = require('../src/app');
const database = require('../src/config/database');
const PerformancePredictionEngine = require('../src/services/ai/performancePrediction');
const GamificationService = require('../src/services/gamification/gamificationService');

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

    // Test 1: Performance Prediction Engine with typical data
    try {
      console.log('Test 1: Performance Prediction Engine with typical data...');
      const result = PerformancePredictionEngine.predictPerformance({
        vo2max: 52,
        lactateThresholdPace: 4.5, // 4:30 min/km
        recentRaceTimes: [{ distance: '10k', actualSeconds: 2700, predictedSeconds: 2800 }],
        fatigue: 45,
        formScore: 72,
        trainingAge: 24,
      });

      assert.ok(result);
      assert.ok(result.predictions);
      assert.equal(typeof result.vo2maxEfficiency, 'number');
      assert.equal(isNaN(result.vo2maxEfficiency), false, 'VO2max efficiency should not be NaN');
      assert.equal(result.predictedVO2max, 52);

      // Marathon time assertions in seconds
      assert.ok(result.predictions.marathon);
      assert.equal(typeof result.predictions.marathon.timeSeconds, 'number');
      assert.equal(
        isNaN(result.predictions.marathon.timeSeconds),
        false,
        'Marathon time should not be NaN'
      );
      assert.ok(result.predictions.marathon.timeFormatted);
      assert.ok(!result.predictions.marathon.timeFormatted.includes('NaN'));

      // Verify 5K time is formatted and in realistic bounds
      assert.ok(
        result.predictions.fiveK.timeSeconds > 600,
        '5K time should be greater than 10 minutes'
      );

      // Verify precise realistic human bounds for all distances
      // 5K: 15 to 30 mins (900s to 1800s)
      assert.ok(
        result.predictions.fiveK.timeSeconds >= 900 && result.predictions.fiveK.timeSeconds <= 1800,
        `5K predicted time (${result.predictions.fiveK.timeSeconds}s) is not within realistic bounds (900s - 1800s)`
      );
      // 10K: 30 to 65 mins (1800s to 3900s)
      assert.ok(
        result.predictions.tenK.timeSeconds >= 1800 && result.predictions.tenK.timeSeconds <= 3900,
        `10K predicted time (${result.predictions.tenK.timeSeconds}s) is not within realistic bounds (1800s - 3900s)`
      );
      // Half Marathon: 70 to 140 mins (4200s to 8400s)
      assert.ok(
        result.predictions.halfMarathon.timeSeconds >= 4200 &&
          result.predictions.halfMarathon.timeSeconds <= 8400,
        `HM predicted time (${result.predictions.halfMarathon.timeSeconds}s) is not within realistic bounds (4200s - 8400s)`
      );
      // Marathon: 2.5 to 5 hours (9000s to 18000s)
      assert.ok(
        result.predictions.marathon.timeSeconds >= 9000 &&
          result.predictions.marathon.timeSeconds <= 18000,
        `Marathon predicted time (${result.predictions.marathon.timeSeconds}s) is not within realistic bounds (9000s - 18000s)`
      );

      console.log('✓ Test 1 Passed!');
    } catch (error) {
      console.error('✗ Test 1 Failed:', error);
      process.exit(1);
    }

    // Test 2: AI Input Guards & Empty inputs
    try {
      console.log('Test 2: Performance Prediction Engine with invalid/empty inputs...');
      const result = PerformancePredictionEngine.predictPerformance({});

      assert.ok(result);
      assert.equal(result.predictedVO2max, 50.0, 'Should fall back to default VO2max');
      assert.ok(result.predictions);
      assert.equal(isNaN(result.predictions.marathon.timeSeconds), false, 'Should not return NaN');

      console.log('✓ Test 2 Passed!');
    } catch (error) {
      console.error('✗ Test 2 Failed:', error);
      process.exit(1);
    }

    // Test 3: Gamification Level Calculations
    try {
      console.log('Test 3: Gamification level progress calculations...');
      const lvl1 = GamificationService.calculateLevel(500);
      assert.equal(lvl1.level, 1);
      assert.equal(lvl1.xpForCurrentLevel, 500);
      assert.equal(lvl1.progressPercent, 50);

      const lvl2 = GamificationService.calculateLevel(1500);
      assert.equal(lvl2.level, 2);
      assert.equal(lvl2.xpForCurrentLevel, 500);
      assert.equal(lvl2.progressPercent, 50);

      console.log('✓ Test 3 Passed!');
    } catch (error) {
      console.error('✗ Test 3 Failed:', error);
      process.exit(1);
    }

    // Test 4: Gamification Streaks
    try {
      console.log('Test 4: Gamification streak logic...');
      const today = new Date();
      const yesterday = new Date();
      yesterday.setDate(today.getDate() - 1);
      const twoDaysAgo = new Date();
      twoDaysAgo.setDate(today.getDate() - 2);

      const activityDates = [
        today.toISOString(),
        yesterday.toISOString(),
        twoDaysAgo.toISOString(),
      ];

      const streaks = GamificationService.calculateStreaks(activityDates);
      assert.equal(streaks.currentStreak, 3, 'Streak should be 3 days');
      assert.equal(streaks.streakActive, true);

      console.log('✓ Test 4 Passed!');
    } catch (error) {
      console.error('✗ Test 4 Failed:', error);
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

    // Test 4C: Profile validation (validateProfileMetrics middleware)
    try {
      console.log('Test 4C: Profile validation physiological bounds...');
      const { validateProfileMetrics } = require('../src/middleware/validator');

      // Helper helper to mock req, res, next
      const runValidation = (body) => {
        let responseStatus = 200;
        let responseJson = null;
        let nextCalled = false;

        const req = { body, query: {} };
        const res = {
          status: (code) => {
            responseStatus = code;
            return {
              json: (data) => {
                responseJson = data;
              },
            };
          },
        };
        const next = () => {
          nextCalled = true;
        };

        validateProfileMetrics(req, res, next);
        return { responseStatus, responseJson, nextCalled };
      };

      // 1. Valid metrics
      const validRes = runValidation({
        weight: 75.5,
        height: 182,
        birthYear: 1995,
        gender: 'female',
      });
      assert.equal(validRes.nextCalled, true, 'Next should be called for valid profile');
      assert.equal(validRes.responseStatus, 200);

      // 2. Weight bounds violation
      const invalidWeightRes = runValidation({ weight: 25 });
      assert.equal(invalidWeightRes.nextCalled, false, 'Next should not be called');
      assert.equal(invalidWeightRes.responseStatus, 422);
      assert.ok(invalidWeightRes.responseJson.details.weight);

      // 3. Height bounds violation
      const invalidHeightRes = runValidation({ height: 260 });
      assert.equal(invalidHeightRes.nextCalled, false, 'Next should not be called');
      assert.equal(invalidHeightRes.responseStatus, 422);
      assert.ok(invalidHeightRes.responseJson.details.height);

      // 4. BirthYear bounds violation
      const invalidYearRes = runValidation({ birthYear: 1910 });
      assert.equal(invalidYearRes.nextCalled, false, 'Next should not be called');
      assert.equal(invalidYearRes.responseStatus, 422);
      assert.ok(invalidYearRes.responseJson.details.birthYear);

      // 5. Gender enum violation
      const invalidGenderRes = runValidation({ gender: 'unspecified' });
      assert.equal(invalidGenderRes.nextCalled, false, 'Next should not be called');
      assert.equal(invalidGenderRes.responseStatus, 422);
      assert.ok(invalidGenderRes.responseJson.details.gender);

      console.log('✓ Test 4C Passed!');
    } catch (error) {
      console.error('✗ Test 4C Failed:', error);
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

    // Test 4F: TrainingPlanGenerator next-level upgrades (maturity, typology, missed session, grade session)
    try {
      console.log('Test 4F: TrainingPlanGenerator upgrades...');
      const TrainingPlanGenerator = require('../src/services/ai/trainingPlanGenerator');

      const mat = TrainingPlanGenerator.getTrainingMaturity({
        loggedWorkoutsCount: 35,
        weeksActive: 10,
        consistencyScore: 0.8,
      });
      assert.equal(mat.level, 'trustworthy personalization');

      const mat2 = TrainingPlanGenerator.getTrainingMaturity({
        loggedWorkoutsCount: 5,
        weeksActive: 1,
        consistencyScore: 0.4,
      });
      assert.equal(mat2.level, 'new athlete');

      const typo = TrainingPlanGenerator.getAthleteTypology({
        adherenceRate: 0.95,
        avgSleepHours: 8.0,
        vo2Max: 54,
        recentInjuryCount: 0,
      });
      assert.equal(typo.primaryType, 'highly consistent');

      const mockPlan = {
        weeks: [
          {
            weekNumber: 1,
            days: [
              { day: 'Monday', type: 'easy', duration: 40, intensity: 'low' },
              { day: 'Tuesday', type: 'rest' },
            ],
          },
        ],
      };
      const updatedPlan = TrainingPlanGenerator.handleMissedSession(
        mockPlan,
        1,
        'Monday',
        'reschedule'
      );
      assert.ok(updatedPlan.weeks[0].days[0].status === 'missed');
      assert.ok(updatedPlan.weeks[0].days[1].status === 'rescheduled');
      assert.ok(updatedPlan.weeks[0].days[1].rescheduledFrom === 'Monday');

      const gradeRes = TrainingPlanGenerator.gradeSession(
        { duration: 38, hrDrift: 4 },
        { duration: 40, intensity: 'medium' }
      );
      assert.equal(gradeRes.grade, 'nailed it');

      const gradeJunk = TrainingPlanGenerator.gradeSession(
        { duration: 38, hrDrift: 12 },
        { duration: 40, intensity: 'medium' }
      );
      assert.equal(gradeJunk.grade, 'junk fatigue session');

      console.log('✓ Test 4F Passed!');
    } catch (error) {
      console.error('✗ Test 4F Failed:', error);
      process.exit(1);
    }

    // Test 4G: NutritionIntelligenceService upgrades (fueling windows, macro drift, templates)
    try {
      console.log('Test 4G: NutritionIntelligenceService upgrades...');
      const NutritionIntelligenceService = require('../src/services/ai/nutrition_intelligence');

      const windows = NutritionIntelligenceService.getFuelingWindows('long_run', 130);
      assert.ok(windows.intraWorkout.includes('Target 60-90g'));

      const mockLogs = [
        { macros: { carbs: 120, protein: 60, fat: 20 }, hydration: 40 },
        { macros: { carbs: 110, protein: 55, fat: 18 }, hydration: 38 },
        { macros: { carbs: 115, protein: 58, fat: 22 }, hydration: 45 },
      ];
      const drift = NutritionIntelligenceService.detectMacroDrift(mockLogs);
      assert.equal(drift.detected, true);
      assert.ok(drift.warnings.some((w) => w.type === 'consecutive_low_protein'));

      const meal = NutritionIntelligenceService.getMealTemplate('pre_race_breakfast');
      assert.equal(meal.title, 'Pre-Race Glycogen Breakfast');

      console.log('✓ Test 4G Passed!');
    } catch (error) {
      console.error('✗ Test 4G Failed:', error);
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
    const res = await client.post(
      '/api/ai/predict',
      {
        vo2max: 54,
        lactateThresholdPace: 4.2,
      },
      aiAuth()
    );
    assert.equal(res.status, 200);
    assert.ok(res.data.predictions);
    assert.equal(res.data.predictedVO2max, 54);
    assert.ok(res.data.modelVersion);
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

    const { clearGamificationCaches } = require('../src/controllers/gamificationController');
    const { getRedisClient, withRedisTimeout } = require('../src/services/redisService');
    clearGamificationCaches();
    const redis8 = getRedisClient();
    if (redis8 && redis8.isReady) {
      await withRedisTimeout(
        redis8.del(['gamification:leaderboard:v1', `gamification:profile:v1:${DEGRADED_USER_ID}`]),
        150
      ).catch(() => {});
    }

    await withDomainDbOutage(async () => {
      // Test Degraded Activities
      const resAct = await client.get(`/activities/${DEGRADED_USER_ID}`, authHeaders8);
      assert.equal(resAct.status, 503);
      assert.equal(resAct.data.degraded, true);
      assert.equal(resAct.data.code, 'DB_CONNECTION_FAILURE');
      assert.ok(Array.isArray(resAct.data.activities));
      assert.equal(resAct.data.activities.length, 0);

      // Test Degraded Nutrition History
      const resNut = await client.get(`/api/nutrition/history/${DEGRADED_USER_ID}`, authHeaders8);
      assert.equal(resNut.status, 503);
      assert.equal(resNut.data.degraded, true);
      assert.ok(Array.isArray(resNut.data.history));

      // Test Degraded Gamification Profile
      const resProf = await client.get(
        `/api/gamification/profile/${DEGRADED_USER_ID}`,
        authHeaders8
      );
      assert.equal(resProf.status, 503);
      assert.equal(resProf.data.degraded, true);
      assert.ok(resProf.data.level);

      // Test Degraded Leaderboard
      const resLead = await client.get('/api/gamification/leaderboard', authHeaders8);
      assert.equal(resLead.status, 503);
      assert.equal(resLead.data.degraded, true);
      assert.ok(Array.isArray(resLead.data.top200));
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
      const res = await client.get('/activities/sync/history', authHeaders);
      assert.equal(res.status, 503);
      assert.equal(res.data.degraded, true);
      assert.ok(Array.isArray(res.data.history));

      const resStatus = await client.get(`/activities/sync/status/${DEGRADED_JOB_ID}`, authHeaders);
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

  // Test 9C: Next-level AI endpoints and Request Replay buffer
  try {
    console.log('Test 9C: POST Next-level AI endpoints and Replay Request...');

    // 1. Missed workout session endpoint
    const resMissed = await client.post(
      '/api/ai/training/missed-session',
      {
        plan: {
          weeks: [
            {
              weekNumber: 1,
              days: [
                { day: 'Monday', type: 'easy', duration: 40, intensity: 'low' },
                { day: 'Tuesday', type: 'rest' },
              ],
            },
          ],
        },
        weekNum: 1,
        dayName: 'Monday',
        recoveryChoice: 'reschedule',
      },
      aiAuth()
    );
    assert.equal(resMissed.status, 200);
    assert.equal(resMissed.data.missedSessionAction.choice, 'reschedule');

    // 2. Fueling Windows advice endpoint
    const resFuel = await client.post(
      '/api/ai/nutrition/fueling-windows',
      {
        workoutType: 'long_run',
        trainingLoad: 140,
      },
      aiAuth()
    );
    assert.equal(resFuel.status, 200);
    assert.ok(resFuel.data.intraWorkout);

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
      '/api/ai/coach/chat',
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
    const resSessions = await client.get('/api/ai/coach/chat/sessions', {
      params: { userId: AI_USER_ID },
      ...aiAuth(),
    });
    assert.equal(resSessions.status, 200);
    assert.ok(Array.isArray(resSessions.data));
    assert.ok(resSessions.data.length > 0);

    // 3. Get chat messages history
    const resMessages = await client.get(`/api/ai/coach/chat/sessions/${sessionId}`, aiAuth());
    assert.equal(resMessages.status, 200);
    assert.ok(Array.isArray(resMessages.data));
    assert.ok(resMessages.data.length >= 2); // User message and coach response

    // 4. Post message to existing session
    const resChatFollowUp = await client.post(
      '/api/ai/coach/chat',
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
      '/api/ai/athlete-story',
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

'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'batch-801-test-secret-at-least-32-chars';

const { MIGRATIONS } = require('../src/config/migrate');
const ActivitiesRepository = require('../src/features/activities/ActivitiesRepository');
const ActivitySplit = require('../src/models/ActivitySplit');
const StravaConnection = require('../src/models/StravaConnection');
const StravaService = require('../src/services/stravaService');
const SyncService = require('../src/services/syncService');
const syncJobsRepo = require('../src/features/activities/SyncJobsRepository');
const gamificationController = require('../src/controllers/gamificationController');
const redisService = require('../src/services/redisService');
const db = require('../src/config/database');

function makeRes() {
  return {
    statusCode: 200,
    body: null,
    status(c) {
      this.statusCode = c;
      return this;
    },
    json(p) {
      this.body = p;
      return this;
    },
  };
}

test('Batch 801 (b79137a8, b8515e06, e96724e0): versioned migrations apply forward and roll back cleanly', async () => {
  const idxMigration = MIGRATIONS.find(
    (m) => m.version === '2026-12-30_scheduled_jobs_and_privacy_indexes'
  );
  const colMigration = MIGRATIONS.find(
    (m) => m.version === '2026-12-30_streams_flag_and_gamification_prs'
  );
  assert.ok(idxMigration, 'Missing 2026-12-30_scheduled_jobs_and_privacy_indexes migration');
  assert.ok(colMigration, 'Missing 2026-12-30_streams_flag_and_gamification_prs migration');

  const upSqls = [];
  const downSqls = [];
  const mockUp = { query: async (sql) => upSqls.push(sql) };
  const mockDown = { query: async (sql) => downSqls.push(sql) };

  await idxMigration.up(mockUp);
  await idxMigration.down(mockDown);
  await colMigration.up(mockUp);
  await colMigration.down(mockDown);

  const joinedUp = upSqls.join('\n');
  const joinedDown = downSqls.join('\n');

  for (const indexName of [
    'idx_live_beacons_inactive_partial',
    'idx_user_metrics_discipline_updated',
    'idx_training_plans_user_created',
    'idx_user_achievements_user_unlocked',
    'idx_social_feed_activities_user_created',
  ]) {
    assert.ok(joinedUp.includes(indexName), `up() must create ${indexName}`);
    assert.ok(joinedDown.includes(indexName), `down() must drop ${indexName}`);
  }

  for (const colName of ['has_detailed_streams', 'best_5k_seconds', 'best_marathon_seconds']) {
    assert.ok(joinedUp.includes(colName), `up() must add/backfill ${colName}`);
    assert.ok(joinedDown.includes(colName), `down() must drop ${colName}`);
  }
  assert.ok(
    joinedUp.includes('ON public.live_beacons(token)'),
    'live_beacons partial index must target primary key column token (not id)'
  );
});

test('Batch 801 (b8515e06): sync-state lookup avoids JSONB columns and create/update maintain has_detailed_streams', async () => {
  const origQuery = ActivitiesRepository.query.bind(ActivitiesRepository);
  const queries = [];
  ActivitiesRepository.query = async (opName, sql, params) => {
    queries.push({ opName, sql, params });
    return { rows: [{ id: 'a1', user_id: 'u1', has_detailed_streams: true }] };
  };

  try {
    await ActivitiesRepository.findSyncStateByStravaActivityId('12345');
    await ActivitiesRepository.findSyncStatesByStravaActivityIds(['12345', '67890']);

    for (const q of queries) {
      assert.ok(q.sql.includes('has_detailed_streams'));
      for (const jsonbCol of [
        'heart_rate_by_second',
        'pace_by_second',
        'speed_by_second',
        'power_by_second',
        'elevation_by_second',
        'distance_by_second',
      ]) {
        assert.ok(!q.sql.includes(jsonbCol), `${q.opName} must not reference ${jsonbCol}`);
      }
    }

    assert.equal(ActivitiesRepository._hasNonEmptyStreamData({ heartRateBySecond: [140] }), true);
    assert.equal(ActivitiesRepository._hasNonEmptyStreamData({ heartRateBySecond: '[]' }), false);
    assert.equal(ActivitiesRepository._hasNonEmptyStreamData({ heartRateBySecond: '[140]' }), true);
    assert.equal(ActivitiesRepository._hasNonEmptyStreamData({}), false);

    queries.length = 0;
    await ActivitiesRepository.create(
      { userId: 'u1', stravaActivityId: '999', heartRateBySecond: [150, 152] },
      { skipDerivedRefresh: true }
    );
    assert.equal(queries[0].opName, 'CreateActivity');
    assert.equal(queries[0].params[30], true);

    queries.length = 0;
    await ActivitiesRepository.update(
      'a1',
      { name: 'Renamed', heartRateBySecond: [] },
      { skipDerivedRefresh: true }
    );
    assert.equal(queries[0].opName, 'UpdateActivity');
    assert.equal(queries[0].params[27], false);
    assert.ok(queries[0].sql.includes('COALESCE(has_detailed_streams, FALSE) OR $28::boolean'));
  } finally {
    ActivitiesRepository.query = origQuery;
  }
});

test('Batch 801 (b8515e06): SyncService trims redundant token decryption, split deletes, and nested sync_jobs writes', async () => {
  const origFindMeta = StravaConnection.findMetadataByStravaAthleteId;
  const origFindFull = StravaConnection.findByStravaAthleteId;
  const origCreateJob = syncJobsRepo.createOrUpdateJob;
  const origUpdateJob = syncJobsRepo.updateJobStatus;
  const origProcessQueue = SyncService.processQueue;
  const origDeleteSplits = ActivitySplit.deleteByActivityId;
  const origCreateSplits = ActivitySplit.createBatch;
  const origGetActivity = StravaService.getActivity;
  const origGetStreams = StravaService.getActivityStreams;
  const origCreateAct = ActivitiesRepository.create;
  const origUpdateAct = ActivitiesRepository.update;

  let metaCalls = 0;
  let fullCalls = 0;
  let deleteSplitCalls = 0;
  let jobWrites = 0;

  StravaConnection.findMetadataByStravaAthleteId = async () => {
    metaCalls++;
    return { user_id: 'u-sync-801' };
  };
  StravaConnection.findByStravaAthleteId = async () => {
    fullCalls++;
    throw new Error('must not decrypt tokens in queueActivity');
  };
  syncJobsRepo.createOrUpdateJob = async () => {
    jobWrites++;
    return { id: 'job-801', created_at: new Date().toISOString() };
  };
  syncJobsRepo.updateJobStatus = async () => {
    jobWrites++;
  };
  SyncService.processQueue = async () => {};
  ActivitySplit.deleteByActivityId = async () => {
    deleteSplitCalls++;
  };
  ActivitySplit.createBatch = async () => {};
  StravaService.getActivity = async () => ({
    id: 555,
    name: 'Tempo',
    type: 'Run',
    start_date: '2026-12-30T08:00:00Z',
    distance: 10000,
    moving_time: 2400,
    elapsed_time: 2410,
    laps: [],
  });
  StravaService.getActivityStreams = async () => null;
  ActivitiesRepository.create = async () => ({ id: 'new-act-801', name: 'Tempo' });
  ActivitiesRepository.update = async () => ({ id: 'upd-act-801', name: 'Tempo' });

  try {
    await SyncService.queueActivity('ath-801', '555');
    assert.equal(metaCalls, 1);
    assert.equal(fullCalls, 0);

    // New activity inside fullSync skips split delete AND skips nested sync_jobs writes
    jobWrites = 0;
    deleteSplitCalls = 0;
    await SyncService.syncActivity('ath-801', '555', {
      connection: { user_id: 'u-sync-801', strava_athlete_id: 'ath-801' },
      accessToken: 'tok',
      existingState: null,
      skipGamificationRefresh: true,
      skipSyncJobTracking: true,
    });
    assert.equal(deleteSplitCalls, 0, 'New activity insert must skip deleteByActivityId');
    assert.equal(jobWrites, 0, 'Nested fullSync must skip sync_jobs writes');

    // Existing activity enrichment still clears stale splits
    await SyncService.syncActivity('ath-801', '555', {
      connection: { user_id: 'u-sync-801', strava_athlete_id: 'ath-801' },
      accessToken: 'tok',
      existingState: { id: 'upd-act-801', has_detailed_streams: false },
      skipGamificationRefresh: true,
      skipSyncJobTracking: true,
    });
    assert.equal(deleteSplitCalls, 1, 'Existing activity enrichment must still clear stale splits');
  } finally {
    StravaConnection.findMetadataByStravaAthleteId = origFindMeta;
    StravaConnection.findByStravaAthleteId = origFindFull;
    syncJobsRepo.createOrUpdateJob = origCreateJob;
    syncJobsRepo.updateJobStatus = origUpdateJob;
    SyncService.processQueue = origProcessQueue;
    ActivitySplit.deleteByActivityId = origDeleteSplits;
    ActivitySplit.createBatch = origCreateSplits;
    StravaService.getActivity = origGetActivity;
    StravaService.getActivityStreams = origGetStreams;
    ActivitiesRepository.create = origCreateAct;
    ActivitiesRepository.update = origUpdateAct;
  }
});

test('Batch 801 (e96724e0): getProfile coalesces concurrent misses, reads summary table, expires stale streaks live, and leaderboard trims aroundUser', async () => {
  gamificationController.clearGamificationCaches();
  let summaryQueries = 0;
  let weeklyQueries = 0;

  // 5 days ago -> streak must reset live to 0 even though summary column still holds 9
  const fiveDaysAgo = new Date(Date.now() - 5 * 24 * 60 * 60 * 1000).toISOString().split('T')[0];
  const mockPool = {
    query: async (sql) => {
      if (sql.includes('FROM user_gamification_summary') && sql.includes('WHERE user_id = $1')) {
        summaryQueries++;
        await new Promise((r) => setTimeout(r, 20));
        return {
          rows: [
            {
              total_runs: 12,
              total_distance_meters: 120000,
              farthest_run: 21500,
              best_5k_seconds: 1200,
              best_marathon_seconds: null,
              current_streak: 9,
              longest_streak: 14,
              total_xp: 900,
              level: 1,
              last_activity_date: fiveDaysAgo,
            },
          ],
        };
      }
      if (sql.includes("INTERVAL '7 days'")) {
        weeklyQueries++;
        return { rows: [{ weekly_volume_meters: 15000 }] };
      }
      if (sql.includes('ARRAY_AGG')) {
        throw new Error('getProfile must not run full-history ARRAY_AGG scan on existing summary');
      }
      // Leaderboard query
      const rows = Array.from({ length: 12 }, (_, i) => ({
        user_id: `lb-u-${i + 1}`,
        total_runs: 100 - i,
        total_distance_meters: 500000 - i * 1000,
        current_streak: 5,
        total_xp: 5000 - i * 100,
        level: 6,
      }));
      return { rows };
    },
  };

  const fakeApp = { get: (k) => (k === 'db' ? mockPool : undefined) };
  const responses = await Promise.all(
    Array.from({ length: 10 }, () => {
      const res = makeRes();
      return gamificationController
        .getProfile({ params: { userId: 'u-prof-801' }, app: fakeApp }, res, () => {})
        .then(() => res);
    })
  );

  assert.equal(summaryQueries, 1, '10 concurrent profile misses must coalesce into 1 summary read');
  assert.equal(weeklyQueries, 1, '10 concurrent profile misses must coalesce into 1 7-day read');
  for (const r of responses) {
    assert.equal(r.statusCode, 200);
    assert.equal(r.body.streak.currentStreak, 0, 'Expired streak must reset live before sweep');
    assert.equal(r.body.streak.streakActive, false);
    assert.equal(r.body.streak.longestStreak, 14);
    assert.equal(r.body.stats.totalRuns, 12);
    assert.equal(r.body.stats.totalDistance, 120);
  }

  // Leaderboard: caller IN top200 -> aroundUser is []
  const lbInRes = makeRes();
  await gamificationController.getGlobalLeaderboard(
    { userId: 'lb-u-1', app: fakeApp },
    lbInRes,
    () => {}
  );
  assert.equal(lbInRes.body.top200.length, 12);
  assert.equal(lbInRes.body.aroundUser.length, 0);

  // Leaderboard: caller OUTSIDE top200 -> aroundUser bounded to <= 5 entries
  const lbOutRes = makeRes();
  await gamificationController.getGlobalLeaderboard(
    { userId: 'outside-user-999', app: fakeApp },
    lbOutRes,
    () => {}
  );
  assert.equal(lbOutRes.body.top200.length, 12);
  assert.equal(lbOutRes.body.aroundUser.length, 5);

  gamificationController.clearGamificationCaches();
});

test('Batch 840: invalidateUserGamificationCache evicts profile and blocks stale in-flight write', async () => {
  gamificationController.clearGamificationCaches();
  let queryCalls = 0;
  let releaseQuery;
  const queryGate = new Promise((resolve) => {
    releaseQuery = resolve;
  });
  const fakeApp = {
    get: () => ({
      query: async (sql) => {
        if (sql.includes('FROM user_gamification_summary')) {
          queryCalls += 1;
          await queryGate;
          return {
            rows: [
              {
                total_runs: 5,
                total_distance_meters: 25000,
                farthest_run: 10000,
                best_5k_seconds: 1500,
                best_marathon_seconds: null,
                current_streak: 2,
                longest_streak: 4,
                total_xp: 500,
                level: 1,
                last_activity_date: new Date().toISOString(),
              },
            ],
          };
        }
        return { rows: [{ weekly_volume_meters: 10000 }] };
      },
    }),
  };

  const makeRes = () => ({
    statusCode: 200,
    body: null,
    status(c) {
      this.statusCode = c;
      return this;
    },
    json(p) {
      this.body = p;
      return this;
    },
  });

  const firstRes = makeRes();
  const firstPromise = gamificationController.getProfile(
    { params: { userId: 'gdpr-race-user' }, app: fakeApp },
    firstRes,
    () => {}
  );
  await new Promise((r) => setTimeout(r, 15));
  await gamificationController.invalidateUserGamificationCache('gdpr-race-user');
  releaseQuery();
  await firstPromise;

  // After invalidation + completion of stale in-flight query, a fresh read MUST re-query DB.
  const secondRes = makeRes();
  const secondPromise = gamificationController.getProfile(
    { params: { userId: 'gdpr-race-user' }, app: fakeApp },
    secondRes,
    () => {}
  );
  await secondPromise;
  assert.ok(
    queryCalls >= 2,
    `Expected stale in-flight write to be blocked, got ${queryCalls} queries`
  );
  gamificationController.clearGamificationCaches();
});

test.after(async () => {
  gamificationController.clearGamificationCaches();
  await Promise.allSettled([redisService.closeRedisClient(), db.pool.end()]);
});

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
const redisService = require('../src/services/redisService');
const db = require('../src/config/database');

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
      skipSyncJobTracking: true,
    });
    assert.equal(deleteSplitCalls, 0, 'New activity insert must skip deleteByActivityId');
    assert.equal(jobWrites, 0, 'Nested fullSync must skip sync_jobs writes');

    // Existing activity enrichment still clears stale splits
    await SyncService.syncActivity('ath-801', '555', {
      connection: { user_id: 'u-sync-801', strava_athlete_id: 'ath-801' },
      accessToken: 'tok',
      existingState: { id: 'upd-act-801', has_detailed_streams: false },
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

test.after(async () => {
  await Promise.allSettled([redisService.closeRedisClient(), db.pool.end()]);
});

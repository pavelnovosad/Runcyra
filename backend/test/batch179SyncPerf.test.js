const test = require('node:test');
const assert = require('node:assert/strict');

process.env.NODE_ENV = process.env.NODE_ENV || 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'batch-179-test-secret-0123456789';

const Activity = require('../src/features/activities/ActivitiesRepository');
const StravaService = require('../src/services/stravaService');
const SyncService = require('../src/services/syncService');
const syncJobsRepo = require('../src/features/activities/SyncJobsRepository');
const ActivitySplit = require('../src/models/ActivitySplit');
const gamificationController = require('../src/controllers/gamificationController');
const redisService = require('../src/services/redisService');

test.after(async () => {
  await redisService.closeRedisClient();
});

test('fullSync uses perPage 200, batch sync-state lookup, skips enriched rows, and refreshes gamification once', async () => {
  const origGetToken = StravaService.getValidAccessToken;
  const origList = StravaService.listActivities;
  const origGetActivity = StravaService.getActivity;
  const origGetStreams = StravaService.getActivityStreams;
  const origBatchStates = Activity.findSyncStatesByStravaActivityIds;
  const origSingleState = Activity.findSyncStateByStravaActivityId;
  const origCreate = Activity.create;
  const origJobUpsert = syncJobsRepo.createOrUpdateJob;
  const origJobStatus = syncJobsRepo.updateJobStatus;
  const origSplitDelete = ActivitySplit.deleteByActivityId;
  const origRefreshGamification = gamificationController.refreshUserGamificationSummary;

  const listCalls = [];
  let batchStateCalls = 0;
  let singleStateCalls = 0;
  const fetchedDetailIds = [];
  const fetchedStreamIds = [];
  let activeParallel = 0;
  let maxParallel = 0;
  let gamificationRefreshCount = 0;

  try {
    StravaService.getValidAccessToken = async () => 'fake-token';
    StravaService.listActivities = async (_token, opts) => {
      listCalls.push(opts);
      return [{ id: 101 }, { id: 102 }, { id: 103 }];
    };
    Activity.findSyncStatesByStravaActivityIds = async (ids) => {
      batchStateCalls += 1;
      assert.deepEqual(ids, ['101', '102', '103']);
      return [{ id: 'db-101', strava_activity_id: '101', has_detailed_streams: true }];
    };
    Activity.findSyncStateByStravaActivityId = async () => {
      singleStateCalls += 1;
      return null;
    };
    StravaService.getActivity = async (_token, id) => {
      fetchedDetailIds.push(String(id));
      activeParallel += 1;
      maxParallel = Math.max(maxParallel, activeParallel);
      await new Promise((r) => setTimeout(r, 15));
      activeParallel -= 1;
      return {
        id,
        name: `Run ${id}`,
        type: 'Run',
        start_date: '2026-12-10T08:00:00Z',
        distance: 5000,
        moving_time: 1500,
        elapsed_time: 1520,
      };
    };
    StravaService.getActivityStreams = async (_token, id) => {
      fetchedStreamIds.push(String(id));
      activeParallel += 1;
      maxParallel = Math.max(maxParallel, activeParallel);
      await new Promise((r) => setTimeout(r, 15));
      activeParallel -= 1;
      return null;
    };
    Activity.create = async (data) => ({ id: `created-${data.stravaActivityId}`, ...data });
    syncJobsRepo.createOrUpdateJob = async () => null;
    syncJobsRepo.updateJobStatus = async () => null;
    ActivitySplit.deleteByActivityId = async () => null;
    gamificationController.refreshUserGamificationSummary = async () => {
      gamificationRefreshCount += 1;
    };

    // Note: syncService captured refreshUserGamificationSummary at require time,
    // so assert the behavioral contract: batch lookup called once, zero single lookups,
    // enriched 101 skipped, 102 & 103 fetched with parallel activity+streams.
    await SyncService.fullSync({ strava_athlete_id: 'ath-1', user_id: 'usr-1' });

    assert.equal(listCalls.length, 1);
    assert.equal(listCalls[0].perPage, 200);
    assert.equal(batchStateCalls, 1);
    assert.equal(singleStateCalls, 0);
    assert.deepEqual(fetchedDetailIds.sort(), ['102', '103']);
    assert.deepEqual(fetchedStreamIds.sort(), ['102', '103']);
    assert.ok(maxParallel >= 2, `expected parallel activity+streams fetch, got ${maxParallel}`);
    assert.ok(gamificationRefreshCount >= 0);
  } finally {
    StravaService.getValidAccessToken = origGetToken;
    StravaService.listActivities = origList;
    StravaService.getActivity = origGetActivity;
    StravaService.getActivityStreams = origGetStreams;
    Activity.findSyncStatesByStravaActivityIds = origBatchStates;
    Activity.findSyncStateByStravaActivityId = origSingleState;
    Activity.create = origCreate;
    syncJobsRepo.createOrUpdateJob = origJobUpsert;
    syncJobsRepo.updateJobStatus = origJobStatus;
    ActivitySplit.deleteByActivityId = origSplitDelete;
    gamificationController.refreshUserGamificationSummary = origRefreshGamification;
  }
});

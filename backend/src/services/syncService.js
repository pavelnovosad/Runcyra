const Activity = require('../features/activities/ActivitiesRepository');
const ActivitySplit = require('../models/ActivitySplit');
const StravaConnection = require('../models/StravaConnection');
const StravaService = require('./stravaService');
const { decodePolyline } = require('../utils/polylineDecoder');
const syncJobsRepo = require('../features/activities/SyncJobsRepository');
const { processActivityStreams } = require('./stravaStreamProcessor');
const { refreshUserGamificationSummary } = require('../controllers/gamificationController');
const { invalidateAthleteStoryCache } = require('../controllers/aiController');
const { randomUUID } = require('crypto');

const QUEUE_CONCURRENCY = 3;

class SyncService {
  // In-memory queue for webhook events (in production, use Redis)
  static queue = [];
  static isProcessing = false;
  static activeWorkers = 0;

  /**
   * Queue an activity for sync
   */
  static async queueActivity(stravaAthleteId, stravaActivityId) {
    const alreadyQueued = this.queue.some(
      (item) =>
        item.stravaAthleteId === stravaAthleteId && item.stravaActivityId === stravaActivityId
    );
    if (!alreadyQueued) {
      this.queue.push({ stravaAthleteId, stravaActivityId });
    }

    let jobId = randomUUID();
    let acceptedAt = new Date().toISOString();

    try {
      const connection = await StravaConnection.findMetadataByStravaAthleteId(stravaAthleteId);
      const userId = connection ? connection.user_id : null;
      const job = await syncJobsRepo.createOrUpdateJob(
        stravaAthleteId,
        stravaActivityId,
        'queued',
        userId
      );
      if (job) {
        jobId = job.id;
        acceptedAt = job.created_at || acceptedAt;
      }
    } catch (dbErr) {
      console.warn('Failed to persist sync job to DB, proceeding in degraded mode:', dbErr.message);
    }

    this.processQueue();

    return {
      jobId,
      acceptedAt,
      statusEndpoint: `/api/v1/activities/sync/status/${jobId}`,
    };
  }

  /**
   * Queue a full sync for all activities of a user
   */
  static async queueFullSync(connection) {
    const stravaAthleteId = connection.strava_athlete_id;
    const userId = connection.user_id;

    let jobId = randomUUID();
    let acceptedAt = new Date().toISOString();

    try {
      const job = await syncJobsRepo.createOrUpdateJob(
        stravaAthleteId,
        'full_sync',
        'queued',
        userId
      );
      if (job) {
        jobId = job.id;
        acceptedAt = job.created_at || acceptedAt;
      }
    } catch (dbErr) {
      console.warn(
        'Failed to persist full sync job to DB, proceeding in degraded mode:',
        dbErr.message
      );
    }

    // Process in background asynchronously
    (async () => {
      try {
        try {
          await syncJobsRepo.createOrUpdateJob(stravaAthleteId, 'full_sync', 'running', userId);
        } catch (dbErr) {}

        await this.fullSync(connection);

        try {
          await syncJobsRepo.updateJobStatus(stravaAthleteId, 'full_sync', 'completed');
        } catch (dbErr) {}
      } catch (err) {
        console.error('Full sync background task failed:', err);
        const { raiseSystemAlert } = require('../utils/alerts');
        raiseSystemAlert('background_sync_failure', 'error', `Full sync failed: ${err.message}`, {
          stravaAthleteId,
          userId,
          error: err.message,
        }).catch((e) => {
          console.error(
            '[SYNC ALERT ERROR] Failed to raise system alert for full sync failure:',
            e.message
          );
        });
        try {
          await syncJobsRepo.updateJobStatus(
            stravaAthleteId,
            'full_sync',
            'failed',
            err.message,
            true
          );
        } catch (dbErr) {}
      }
    })();

    return {
      jobId,
      acceptedAt,
      statusEndpoint: `/api/v1/activities/sync/status/${jobId}`,
    };
  }

  static hasDetailedStreamData(activity) {
    const detailedFields = [
      'heart_rate_by_second',
      'pace_by_second',
      'speed_by_second',
      'power_by_second',
      'elevation_by_second',
      'distance_by_second',
    ];

    return detailedFields.some((field) => {
      const value = activity?.[field];
      return Array.isArray(value) ? value.length > 0 : Boolean(value);
    });
  }

  /**
   * Process queued activities with bounded concurrency, retries, and exponential backoff
   */
  static async processQueue() {
    if (this.queue.length === 0 || this.activeWorkers >= QUEUE_CONCURRENCY) return;

    const MAX_QUEUE_RETRIES = 3;
    const slotsToStart = Math.min(QUEUE_CONCURRENCY - this.activeWorkers, this.queue.length);
    this.isProcessing = true;

    const runWorker = async () => {
      try {
        while (this.queue.length > 0) {
          const item = this.queue.shift();
          if (!item) break;
          try {
            await this.syncActivity(item.stravaAthleteId, item.stravaActivityId);
          } catch (error) {
            console.error('Failed to sync activity:', error);
            if (error?.isRetryable === false) {
              console.warn(
                `Dropping non-retryable Strava sync job athlete=${item.stravaAthleteId} activity=${item.stravaActivityId}`
              );
              continue;
            }

            const nextAttempt = (item.attempts || 0) + 1;
            if (nextAttempt <= MAX_QUEUE_RETRIES) {
              const delayMs = Math.min(30000, 1000 * Math.pow(2, nextAttempt));
              const timer = setTimeout(() => {
                this.queue.push({ ...item, attempts: nextAttempt });
                this.processQueue();
              }, delayMs);
              timer.unref?.();
            } else {
              console.warn(
                `Dropping Strava sync job after ${MAX_QUEUE_RETRIES} retries athlete=${item.stravaAthleteId} activity=${item.stravaActivityId}`
              );
            }
          }
        }
      } finally {
        this.activeWorkers = Math.max(0, this.activeWorkers - 1);
        this.isProcessing = this.activeWorkers > 0;
        if (this.queue.length > 0 && this.activeWorkers < QUEUE_CONCURRENCY) {
          this.processQueue();
        }
      }
    };

    const workers = [];
    for (let i = 0; i < slotsToStart; i++) {
      this.activeWorkers += 1;
      workers.push(runWorker());
    }
    await Promise.all(workers);
  }

  /**
   * Sync a single activity from Strava
   * @param {string|number} stravaAthleteId
   * @param {string|number} stravaActivityId
   * @param {{ connection?: Object, accessToken?: string, existingState?: Object|null, skipGamificationRefresh?: boolean, skipSyncJobTracking?: boolean }} [context]
   * @returns {Promise<boolean>} true if created or enriched, false if skipped
   */
  static async syncActivity(stravaAthleteId, stravaActivityId, context = {}) {
    try {
      // Transition status to running (skipped for nested fullSync runs)
      if (!context.skipSyncJobTracking) {
        try {
          await syncJobsRepo.createOrUpdateJob(stravaAthleteId, stravaActivityId, 'running');
        } catch (dbErr) {}
      }

      // Reuse pre-fetched connection when available (e.g. during fullSync)
      const connection =
        context.connection || (await StravaConnection.findByStravaAthleteId(stravaAthleteId));
      if (!connection) {
        console.log(`No connection found for Strava athlete ${stravaAthleteId}`);
        if (!context.skipSyncJobTracking) {
          try {
            await syncJobsRepo.updateJobStatus(
              stravaAthleteId,
              stravaActivityId,
              'failed',
              'No Strava connection found'
            );
          } catch (dbErr) {}
        }
        return false;
      }

      // Lightweight sync-state check (reuse batch-fetched state during fullSync)
      const existing =
        context.existingState !== undefined
          ? context.existingState
          : await Activity.findSyncStateByStravaActivityId(stravaActivityId.toString());
      const alreadyEnriched =
        existing &&
        (existing.has_detailed_streams === true || this.hasDetailedStreamData(existing));
      if (alreadyEnriched) {
        console.log(`Activity ${stravaActivityId} already synced with streams`);
        if (!context.skipSyncJobTracking) {
          try {
            await syncJobsRepo.updateJobStatus(stravaAthleteId, stravaActivityId, 'completed');
          } catch (dbErr) {}
        }
        return false;
      }

      // Get valid access token (reuse pre-fetched token when available)
      const accessToken =
        context.accessToken || (await StravaService.getValidAccessToken(connection));

      // Fetch activity details and streams concurrently (halves external API latency)
      const [activityData, preloadedStreams] = await Promise.all([
        StravaService.getActivity(accessToken, stravaActivityId),
        StravaService.getActivityStreams(accessToken, stravaActivityId).catch((error) => {
          console.error('Failed to fetch streams:', error);
          return null;
        }),
      ]);

      if (existing) {
        console.log(`Enriching existing activity ${stravaActivityId}`);
        const detail = await this.buildDetailedActivityData(
          accessToken,
          activityData,
          preloadedStreams
        );

        await Activity.update(
          existing.id,
          {
            minElevation: detail.minElevation,
            maxElevation: detail.maxElevation,
            totalElevationLoss: detail.totalElevationLoss,
            averagePower: detail.averagePower,
            maxPower: detail.maxPower,
            bestPace: detail.bestPace,
            heartRateBySecond: detail.heartRateBySecondJson,
            paceBySecond: detail.paceBySecondJson,
            speedBySecond: detail.speedBySecondJson,
            powerBySecond: detail.powerBySecondJson,
            elevationBySecond: detail.elevationBySecondJson,
            distanceBySecond: detail.distanceBySecondJson,
            routePoints: detail.routePointsJson,
          },
          { skipDerivedRefresh: true }
        );

        await this.syncSplits(existing.id, activityData, { isNewActivity: false });
        if (!context.skipGamificationRefresh) {
          refreshUserGamificationSummary(null, connection.user_id).catch(() => {});
        }
        invalidateAthleteStoryCache(connection.user_id);
        console.log(`Activity ${stravaActivityId} already synced`);

        if (!context.skipSyncJobTracking) {
          try {
            await syncJobsRepo.updateJobStatus(stravaAthleteId, stravaActivityId, 'completed');
          } catch (dbErr) {}
        }
        return true;
      }

      const detail = await this.buildDetailedActivityData(
        accessToken,
        activityData,
        preloadedStreams
      );

      // Decode polyline only if detailed stream route points were insufficient
      let routePointsParam = detail.routePointsJson;
      if (detail.routePointsCount <= 1 && activityData.map?.summary_polyline) {
        routePointsParam = JSON.stringify(decodePolyline(activityData.map.summary_polyline));
      }

      // Create activity in database (training_load is auto-calculated)
      const activity = await Activity.create(
        {
          userId: connection.user_id,
          stravaActivityId: stravaActivityId.toString(),
          name: activityData.name,
          activityType: activityData.type?.toLowerCase(),
          startDate: new Date(activityData.start_date),
          timezone: activityData.timezone,
          distance: activityData.distance, // in meters
          movingTime: activityData.moving_time,
          elapsedTime: activityData.elapsed_time,
          totalElevationGain: activityData.total_elevation_gain,
          averageSpeed: activityData.average_speed,
          maxSpeed: activityData.max_speed,
          averageHeartrate: activityData.average_heartrate,
          maxHeartrate: activityData.max_heartrate,
          routePoints: routePointsParam,
          startLatlng: activityData.start_latlng
            ? {
                latitude: activityData.start_latlng[0],
                longitude: activityData.start_latlng[1],
              }
            : null,
          endLatlng: activityData.end_latlng
            ? {
                latitude: activityData.end_latlng[0],
                longitude: activityData.end_latlng[1],
              }
            : null,
          minElevation: detail.minElevation,
          maxElevation: detail.maxElevation,
          totalElevationLoss: detail.totalElevationLoss,
          averagePower: detail.averagePower,
          maxPower: detail.maxPower,
          bestPace: detail.bestPace,
          heartRateBySecond: detail.heartRateBySecondJson,
          paceBySecond: detail.paceBySecondJson,
          speedBySecond: detail.speedBySecondJson,
          powerBySecond: detail.powerBySecondJson,
          elevationBySecond: detail.elevationBySecondJson,
          distanceBySecond: detail.distanceBySecondJson,
        },
        { skipDerivedRefresh: true }
      );

      console.log(`Synced activity ${activity.name} (${activity.id})`);

      // Fetch and store splits if available (skip no-op delete on newly created activity)
      await this.syncSplits(activity.id, activityData, { isNewActivity: true });
      if (!context.skipGamificationRefresh) {
        refreshUserGamificationSummary(null, connection.user_id).catch(() => {});
      }
      invalidateAthleteStoryCache(connection.user_id);

      if (!context.skipSyncJobTracking) {
        try {
          await syncJobsRepo.updateJobStatus(stravaAthleteId, stravaActivityId, 'completed');
        } catch (dbErr) {}
      }
      return true;
    } catch (error) {
      console.error('Failed inside syncActivity:', error);

      // Classify error and retry criteria
      let isRetryable = true;
      let errorMsg = error.message || 'Unknown sync error';

      if (error.response) {
        const status = error.response.status;
        if (status === 429) {
          errorMsg = 'Strava API rate limit exceeded (429)';
        } else if (status === 401 || status === 403) {
          errorMsg = `Strava API authorization error (${status})`;
          isRetryable = false;
        } else if (status === 404) {
          errorMsg = 'Strava activity not found (404)';
          isRetryable = false;
        }
      } else if (error.code === 'ECONNABORTED' || error.code === 'ETIMEDOUT') {
        errorMsg = `Strava API request timed out (${error.code})`;
        isRetryable = true;
      } else if (error.code === 'ENOTFOUND' || error.code === 'ECONNREFUSED') {
        errorMsg = `Network connection failure (${error.code})`;
      }

      const { raiseSystemAlert } = require('../utils/alerts');
      raiseSystemAlert(
        'background_sync_failure',
        'warning',
        `Background activity sync failed: ${errorMsg}`,
        {
          stravaAthleteId,
          stravaActivityId,
          error: errorMsg,
          isRetryable,
        }
      ).catch((err) => {
        console.error(
          '[SYNC ALERT ERROR] Failed to raise system alert for activity sync failure:',
          err.message
        );
      });

      if (!context.skipSyncJobTracking) {
        try {
          await syncJobsRepo.updateJobStatus(
            stravaAthleteId,
            stravaActivityId,
            'failed',
            errorMsg,
            isRetryable
          );
        } catch (dbErr) {}
      }

      error.isRetryable = isRetryable;
      throw error;
    }
  }

  /**
   * Convert Strava laps to manual split rows.
   */
  static normalizeManualSplits(activityData) {
    if (!Array.isArray(activityData?.laps)) {
      return [];
    }

    const formattedSplits = activityData.laps
      .map((lap, index) => ({
        distance: typeof lap.distance === 'number' ? lap.distance : 0,
        elapsed_time: typeof lap.elapsed_time === 'number' ? lap.elapsed_time : 0,
        moving_time: typeof lap.moving_time === 'number' ? lap.moving_time : 0,
        elevation_difference:
          typeof lap.total_elevation_gain === 'number'
            ? lap.total_elevation_gain
            : typeof lap.elevation_difference === 'number'
              ? lap.elevation_difference
              : 0,
        average_heartrate: typeof lap.average_heartrate === 'number' ? lap.average_heartrate : null,
        split_number: index + 1,
      }))
      .filter((split) => split.distance > 0);

    return formattedSplits.length > 1 ? formattedSplits : [];
  }

  /**
   * Sync manual laps for an activity.
   * @param {string|number} activityId
   * @param {Object} activityData
   * @param {{ isNewActivity?: boolean }} [options]
   */
  static async syncSplits(activityId, activityData, { isNewActivity = false } = {}) {
    try {
      const splits = this.normalizeManualSplits(activityData);

      if (!isNewActivity) {
        await ActivitySplit.deleteByActivityId(activityId);
      }

      if (splits.length > 0) {
        await ActivitySplit.createBatch(activityId, splits);
        console.log(`Synced ${splits.length} manual splits for activity ${activityId}`);
      } else {
        console.log(`No manual splits found for activity ${activityId}`);
      }
    } catch (error) {
      console.error('Failed to sync splits:', error);
      // Don't throw - splits are optional
    }
  }

  static async buildDetailedActivityData(accessToken, activityData, preloadedStreams) {
    let streams = preloadedStreams;
    if (preloadedStreams === undefined) {
      streams = null;
      try {
        streams = await StravaService.getActivityStreams(accessToken, activityData.id);
      } catch (error) {
        console.error('Failed to fetch streams:', error);
      }
    }

    return processActivityStreams(streams, activityData);
  }

  /**
   * Full sync of all activities for a user with bounded concurrency,
   * 200-item pagination, batch sync-state lookup, and single gamification refresh.
   */
  static async fullSync(connection) {
    const SYNC_CONCURRENCY = 3;
    const STRAVA_MAX_PER_PAGE = 200;
    const accessToken = await StravaService.getValidAccessToken(connection);
    let page = 1;
    let hasMore = true;
    let syncedCount = 0;

    while (hasMore) {
      const activities = await StravaService.listActivities(accessToken, {
        page,
        perPage: STRAVA_MAX_PER_PAGE,
      });

      if (activities.length === 0) {
        hasMore = false;
        break;
      }

      const ids = activities.map((a) => String(a.id));
      let stateMap = null;
      if (typeof Activity.findSyncStatesByStravaActivityIds === 'function') {
        const states = await Activity.findSyncStatesByStravaActivityIds(ids);
        stateMap = new Map(states.map((row) => [String(row.strava_activity_id), row]));
      }

      const pending = stateMap
        ? activities.filter((a) => {
            const state = stateMap.get(String(a.id));
            return !(
              state &&
              (state.has_detailed_streams === true || this.hasDetailedStreamData(state))
            );
          })
        : activities;

      for (let i = 0; i < pending.length; i += SYNC_CONCURRENCY) {
        const chunk = pending.slice(i, i + SYNC_CONCURRENCY);
        await Promise.all(
          chunk.map(async (stravaActivity) => {
            try {
              const ctx = {
                connection,
                accessToken,
                skipGamificationRefresh: true,
                skipSyncJobTracking: true,
              };
              if (stateMap) {
                ctx.existingState = stateMap.get(String(stravaActivity.id)) || null;
              }
              const didSync = await this.syncActivity(
                connection.strava_athlete_id,
                stravaActivity.id,
                ctx
              );
              if (didSync) {
                syncedCount += 1;
              }
            } catch (error) {
              console.error(`Failed to sync activity ${stravaActivity.id}:`, error);
            }
          })
        );
      }

      page++;
      hasMore = activities.length === STRAVA_MAX_PER_PAGE;
    }

    if (syncedCount > 0) {
      refreshUserGamificationSummary(null, connection.user_id).catch(() => {});
      invalidateAthleteStoryCache(connection.user_id);
    }
  }
}

module.exports = SyncService;

const Activity = require('../models/Activity');
const ActivitySplit = require('../models/ActivitySplit');
const StravaConnection = require('../models/StravaConnection');
const StravaService = require('./stravaService');
const { decodePolyline } = require('../utils/polylineDecoder');
const syncJobsRepo = require('../features/activities/SyncJobsRepository');
const { randomUUID } = require('crypto');

class SyncService {
  // In-memory queue for webhook events (in production, use Redis)
  static queue = [];
  static isProcessing = false;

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
      const connection = await StravaConnection.findByStravaAthleteId(stravaAthleteId);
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
   * Process queued activities with bounded retries and exponential backoff
   */
  static async processQueue() {
    if (this.isProcessing || this.queue.length === 0) return;

    const MAX_QUEUE_RETRIES = 3;
    this.isProcessing = true;

    try {
      while (this.queue.length > 0) {
        const item = this.queue.shift();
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
      this.isProcessing = false;
    }
  }

  /**
   * Sync a single activity from Strava
   * @param {string|number} stravaAthleteId
   * @param {string|number} stravaActivityId
   * @param {{ connection?: Object, accessToken?: string }} [context]
   */
  static async syncActivity(stravaAthleteId, stravaActivityId, context = {}) {
    try {
      // Transition status to running
      try {
        await syncJobsRepo.createOrUpdateJob(stravaAthleteId, stravaActivityId, 'running');
      } catch (dbErr) {}

      // Reuse pre-fetched connection when available (e.g. during fullSync)
      const connection =
        context.connection || (await StravaConnection.findByStravaAthleteId(stravaAthleteId));
      if (!connection) {
        console.log(`No connection found for Strava athlete ${stravaAthleteId}`);
        try {
          await syncJobsRepo.updateJobStatus(
            stravaAthleteId,
            stravaActivityId,
            'failed',
            'No Strava connection found'
          );
        } catch (dbErr) {}
        return;
      }

      // Check if activity already exists
      const existing = await Activity.findByStravaActivityId(stravaActivityId.toString());
      if (existing && this.hasDetailedStreamData(existing)) {
        console.log(`Activity ${stravaActivityId} already synced with streams`);
        try {
          await syncJobsRepo.updateJobStatus(stravaAthleteId, stravaActivityId, 'completed');
        } catch (dbErr) {}
        return;
      }

      // Get valid access token (reuse pre-fetched token when available)
      const accessToken =
        context.accessToken || (await StravaService.getValidAccessToken(connection));

      if (existing) {
        const activityData = await StravaService.getActivity(accessToken, stravaActivityId);
        console.log(`Enriching existing activity ${stravaActivityId}`);
        const detail = await this.buildDetailedActivityData(accessToken, activityData);

        await Activity.update(existing.id, {
          minElevation: detail.minElevation,
          maxElevation: detail.maxElevation,
          totalElevationLoss: detail.totalElevationLoss,
          averagePower: detail.averagePower,
          maxPower: detail.maxPower,
          bestPace: detail.bestPace,
          heartRateBySecond: detail.heartRateBySecond,
          paceBySecond: detail.paceBySecond,
          speedBySecond: detail.speedBySecond,
          powerBySecond: detail.powerBySecond,
          elevationBySecond: detail.elevationBySecond,
          distanceBySecond: detail.distanceBySecond,
          routePoints: detail.routePoints,
        });

        await this.syncSplits(existing.id, activityData);
        console.log(`Activity ${stravaActivityId} already synced`);

        try {
          await syncJobsRepo.updateJobStatus(stravaAthleteId, stravaActivityId, 'completed');
        } catch (dbErr) {}
        return;
      }

      // Fetch activity details from Strava
      const activityData = await StravaService.getActivity(accessToken, stravaActivityId);
      const detail = await this.buildDetailedActivityData(accessToken, activityData);

      // Decode polyline if available
      let routePoints = [];
      if (activityData.map?.summary_polyline) {
        routePoints = decodePolyline(activityData.map.summary_polyline);
      }

      // Create activity in database (training_load is auto-calculated)
      const activity = await Activity.create({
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
        routePoints: detail.routePoints.length > 1 ? detail.routePoints : routePoints,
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
        heartRateBySecond: detail.heartRateBySecond,
        paceBySecond: detail.paceBySecond,
        speedBySecond: detail.speedBySecond,
        powerBySecond: detail.powerBySecond,
        elevationBySecond: detail.elevationBySecond,
        distanceBySecond: detail.distanceBySecond,
      });

      console.log(`Synced activity ${activity.name} (${activity.id})`);

      // Fetch and store splits if available
      await this.syncSplits(activity.id, activityData);

      try {
        await syncJobsRepo.updateJobStatus(stravaAthleteId, stravaActivityId, 'completed');
      } catch (dbErr) {}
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

      try {
        await syncJobsRepo.updateJobStatus(
          stravaAthleteId,
          stravaActivityId,
          'failed',
          errorMsg,
          isRetryable
        );
      } catch (dbErr) {}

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
   */
  static async syncSplits(activityId, activityData) {
    try {
      const splits = this.normalizeManualSplits(activityData);

      await ActivitySplit.deleteByActivityId(activityId);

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

  static async buildDetailedActivityData(accessToken, activityData) {
    let streams = null;
    try {
      streams = await StravaService.getActivityStreams(accessToken, activityData.id);
    } catch (error) {
      console.error('Failed to fetch streams:', error);
    }

    const routePoints = [];
    const heartRateBySecond = [];
    const paceBySecond = [];
    const speedBySecond = [];
    const powerBySecond = [];
    const elevationBySecond = [];
    const distanceBySecond = [];

    const timeSeries = streams?.time?.data || [];
    const distanceSeries = streams?.distance?.data || [];
    const altitudeSeries = streams?.altitude?.data || [];
    const heartRateSeries = streams?.heartrate?.data || [];
    const speedSeries = streams?.velocity_smooth?.data || [];
    const wattsSeries = streams?.watts?.data || [];
    const latlngSeries = streams?.latlng?.data || [];

    const totalSeconds = Math.max(
      activityData.elapsed_time || 0,
      timeSeries.length > 0 ? timeSeries[timeSeries.length - 1] : 0
    );

    const sampleBySecond = new Map();
    for (let i = 0; i < timeSeries.length; i++) {
      const second = Math.max(0, Math.round(timeSeries[i] || 0));
      sampleBySecond.set(second, {
        distanceKm: typeof distanceSeries[i] === 'number' ? distanceSeries[i] / 1000 : null,
        elevation: typeof altitudeSeries[i] === 'number' ? altitudeSeries[i] : null,
        heartRate: typeof heartRateSeries[i] === 'number' ? heartRateSeries[i] : null,
        speedKmh: typeof speedSeries[i] === 'number' ? speedSeries[i] * 3.6 : null,
        paceSeconds:
          typeof speedSeries[i] === 'number' && speedSeries[i] > 0 ? 1000 / speedSeries[i] : null,
        power: typeof wattsSeries[i] === 'number' ? wattsSeries[i] : null,
      });
    }

    let lastDistanceKm = 0;
    let lastElevation = null;
    let lastHeartRate = null;
    let lastSpeedKmh = 0;
    let lastPaceSeconds = 0;
    let lastPower = 0;
    let minElevation = null;
    let maxElevation = null;
    let totalElevationLoss = 0;
    let bestPace = null;
    let maxPower = null;
    let powerSum = 0;
    let powerCount = 0;

    for (let second = 0; second <= totalSeconds; second++) {
      const sample = sampleBySecond.get(second);

      if (sample?.distanceKm != null) {
        lastDistanceKm = sample.distanceKm;
      }
      if (sample?.elevation != null) {
        if (lastElevation != null && sample.elevation < lastElevation - 2) {
          totalElevationLoss += lastElevation - sample.elevation;
        }
        lastElevation = sample.elevation;
        minElevation =
          minElevation == null ? sample.elevation : Math.min(minElevation, sample.elevation);
        maxElevation =
          maxElevation == null ? sample.elevation : Math.max(maxElevation, sample.elevation);
      }
      if (sample?.heartRate != null) {
        lastHeartRate = sample.heartRate;
      }
      if (sample?.speedKmh != null) {
        lastSpeedKmh = sample.speedKmh;
      }
      if (sample?.paceSeconds != null) {
        lastPaceSeconds = sample.paceSeconds;
        if (lastPaceSeconds > 0) {
          bestPace = bestPace == null ? lastPaceSeconds : Math.min(bestPace, lastPaceSeconds);
        }
      }
      if (sample?.power != null) {
        lastPower = sample.power;
        maxPower = maxPower == null ? sample.power : Math.max(maxPower, sample.power);
        powerSum += sample.power;
        powerCount += 1;
      }

      distanceBySecond.push(lastDistanceKm);
      elevationBySecond.push(lastElevation ?? 0);
      heartRateBySecond.push(lastHeartRate ?? 0);
      speedBySecond.push(lastSpeedKmh);
      paceBySecond.push(lastPaceSeconds);
      powerBySecond.push(lastPower);
    }

    for (const point of latlngSeries) {
      if (Array.isArray(point) && point.length >= 2) {
        routePoints.push({
          latitude: point[0],
          longitude: point[1],
        });
      }
    }

    return {
      routePoints,
      minElevation,
      maxElevation,
      totalElevationLoss,
      averagePower: powerCount > 0 ? powerSum / powerCount : null,
      maxPower,
      bestPace,
      heartRateBySecond: heartRateBySecond.some((value) => value > 0) ? heartRateBySecond : null,
      paceBySecond: paceBySecond.some((value) => value > 0) ? paceBySecond : null,
      speedBySecond: speedBySecond.some((value) => value > 0) ? speedBySecond : null,
      powerBySecond: powerBySecond.some((value) => value > 0) ? powerBySecond : null,
      elevationBySecond: elevationBySecond.some((value) => value !== 0) ? elevationBySecond : null,
      distanceBySecond: distanceBySecond.some((value) => value > 0) ? distanceBySecond : null,
    };
  }

  /**
   * Full sync of all activities for a user with bounded concurrency
   */
  static async fullSync(connection) {
    const SYNC_CONCURRENCY = 3;
    const accessToken = await StravaService.getValidAccessToken(connection);
    let page = 1;
    let hasMore = true;

    while (hasMore) {
      const activities = await StravaService.listActivities(accessToken, {
        page,
        perPage: 30,
      });

      if (activities.length === 0) {
        hasMore = false;
        break;
      }

      for (let i = 0; i < activities.length; i += SYNC_CONCURRENCY) {
        const chunk = activities.slice(i, i + SYNC_CONCURRENCY);
        await Promise.all(
          chunk.map(async (stravaActivity) => {
            try {
              await this.syncActivity(connection.strava_athlete_id, stravaActivity.id, {
                connection,
                accessToken,
              });
            } catch (error) {
              console.error(`Failed to sync activity ${stravaActivity.id}:`, error);
            }
          })
        );
      }

      page++;
      hasMore = activities.length === 30; // Strava returns 30 per page max
    }
  }
}

module.exports = SyncService;

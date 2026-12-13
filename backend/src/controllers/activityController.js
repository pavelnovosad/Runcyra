const Activity = require('../models/Activity');
const ActivitySplit = require('../models/ActivitySplit');
const StravaConnection = require('../models/StravaConnection');
const StravaService = require('../services/stravaService');
const SyncService = require('../services/syncService');
const syncJobsRepo = require('../features/activities/SyncJobsRepository');
const { analyzeSplits } = require('../utils/splitsCalculator');
const { handleDBError } = require('../utils/dbErrorHandler');

/**
 * Get all activities for a user
 * GET /activities/:userId
 */
const getActivities = async (req, res, next) => {
  try {
    const { userId } = req.params;
    const { limit = 100, offset = 0, startDate, endDate } = req.query;
    const safeLimit = Math.min(Math.max(parseInt(String(limit), 10) || 100, 1), 500);
    const safeOffset = Math.max(parseInt(String(offset), 10) || 0, 0);

    let activities;

    if (startDate && endDate) {
      activities = await Activity.findByUserIdAndDateRange(
        userId,
        new Date(String(startDate)),
        new Date(String(endDate)),
        { limit: safeLimit }
      );
    } else {
      activities = await Activity.findByUserId(userId, {
        limit: safeLimit,
        offset: safeOffset,
      });
    }

    // Transform to API response format (omit heavy per-second telemetry on list endpoints)
    const formatted = activities.map((activity) =>
      formatActivity(activity, { includeTelemetry: false })
    );

    res.json({
      activities: formatted,
      total: activities.length,
      hasMore: activities.length === safeLimit,
    });
  } catch (error) {
    return handleDBError(
      res,
      error,
      { activities: [], total: 0, hasMore: false },
      'Failed to retrieve activities.'
    );
  }
};

/**
 * Get single activity with details and splits
 * GET /activities/activity/:activityId
 */
const getActivity = async (req, res, next) => {
  try {
    const { activityId } = req.params;

    const activity = await Activity.findById(activityId);
    if (!activity) {
      return res.status(404).json({ error: 'Activity not found' });
    }

    // IDOR protection: only the activity owner can view details and splits
    if (activity.user_id !== req.userId) {
      return res.status(403).json({ error: 'Forbidden: You do not have access to this activity' });
    }

    // Get splits
    const splits = await ActivitySplit.findByActivityId(activityId);

    // Analyze splits
    const analysis = analyzeSplits(splits);

    res.json({
      ...formatActivity(activity),
      splits: splits.map(formatSplit),
      splitAnalysis: analysis,
    });
  } catch (error) {
    return handleDBError(res, error, {}, 'Failed to retrieve activity details.');
  }
};

/**
 * Get activity by Strava ID (for webhook updates)
 * GET /activities/strava/:stravaActivityId
 */
const getActivityByStravaId = async (req, res, next) => {
  try {
    const { stravaActivityId } = req.params;

    const activity = await Activity.findByStravaActivityId(stravaActivityId);
    if (!activity) {
      return res.status(404).json({ error: 'Activity not found' });
    }

    // IDOR protection: only the activity owner can view details and splits
    if (activity.user_id !== req.userId) {
      return res.status(403).json({ error: 'Forbidden: You do not have access to this activity' });
    }

    const splits = await ActivitySplit.findByActivityId(activity.id);
    const analysis = analyzeSplits(splits);

    res.json({
      ...formatActivity(activity),
      splits: splits.map(formatSplit),
      splitAnalysis: analysis,
    });
  } catch (error) {
    return handleDBError(res, error, {}, 'Failed to retrieve activity by Strava ID.');
  }
};

/**
 * Trigger a full sync for the user
 * POST /activities/sync
 */
const triggerSync = async (req, res, next) => {
  try {
    const { userId } = req;

    const connection = await StravaConnection.findByUserId(userId);
    if (!connection) {
      return res.status(404).json({ error: 'No Strava connection found' });
    }

    // Validate Strava token synchronously to verify Strava connectivity
    let accessToken;
    try {
      accessToken = await StravaService.getValidAccessToken(connection);
    } catch (stravaError) {
      console.error('Strava credentials or connection failed:', stravaError);
      return res.status(502).json({
        message: 'Strava API authentication or connection failed. Please reconnect your Strava account.',
        status: 'failed',
        error: stravaError.message,
        code: 'STRAVA_API_FAILURE'
      });
    }

    // Queue full sync with resilient state tracking
    const result = await SyncService.queueFullSync(connection);

    res.json({
      message: 'Sync started',
      status: 'processing',
      jobId: result.jobId,
      acceptedAt: result.acceptedAt,
      statusEndpoint: result.statusEndpoint
    });
  } catch (error) {
    return handleDBError(
      res,
      error,
      { message: 'Sync failed to start', status: 'failed' },
      'Failed to trigger Strava synchronization due to database issues.'
    );
  }
};

/**
 * Get background sync history for the authenticated user
 * GET /activities/sync/history
 */
const getSyncHistory = async (req, res, next) => {
  try {
    const { userId } = req;
    const { limit = 50, offset = 0 } = req.query;

    const history = await syncJobsRepo.getJobsByUserId(userId, parseInt(limit), parseInt(offset));
    
    return res.json({
      success: true,
      history: history || [],
      metadata: {
        limit: parseInt(limit),
        offset: parseInt(offset),
        count: (history || []).length
      }
    });
  } catch (error) {
    return handleDBError(res, error, { history: [] }, 'Failed to retrieve sync history.');
  }
};

/**
 * Get status of a specific background sync job
 * GET /activities/sync/status/:jobId
 */
const getSyncStatus = async (req, res, next) => {
  try {
    const connection = req.user?.id
      ? await StravaConnection.findByUserId(req.user.id)
      : null;

    const sql = 'SELECT * FROM sync_jobs WHERE id = $1;';
    const result = await syncJobsRepo.query('GetSyncJobById', sql, [req.params.jobId]);
    const job = result.rows[0];

    if (
      !job ||
      !connection ||
      String(job.strava_athlete_id) !== String(connection.strava_athlete_id)
    ) {
      return res.status(404).json({ error: 'Sync job not found' });
    }

    return res.json({
      success: true,
      jobId: job.id,
      stravaAthleteId: job.strava_athlete_id,
      stravaActivityId: job.strava_activity_id,
      status: job.status,
      retryCount: job.retry_count,
      errorMessage: job.error_message,
      createdAt: job.created_at,
      updatedAt: job.updated_at
    });
  } catch (error) {
    return handleDBError(res, error, {}, 'Failed to retrieve sync status.');
  }
};

/**
 * Format activity for API response
 */
function formatActivity(activity, { includeTelemetry = true } = {}) {
  const base = {
    id: activity.id,
    stravaActivityId: activity.strava_activity_id,
    name: activity.name,
    activityType: activity.activity_type,
    startDate: activity.start_date,
    timezone: activity.timezone,
    distance: parseFloat(activity.distance) || 0,
    distanceKm: (parseFloat(activity.distance) || 0) / 1000,
    movingTime: activity.moving_time,
    elapsedTime: activity.elapsed_time,
    totalElevationGain: parseFloat(activity.total_elevation_gain) || 0,
    averageSpeed: parseFloat(activity.average_speed) || 0,
    averagePace: activity.average_speed > 0 ? 1000 / activity.average_speed : null,
    maxSpeed: parseFloat(activity.max_speed) || 0,
    averageHeartrate: parseFloat(activity.average_heartrate) || null,
    maxHeartrate: parseFloat(activity.max_heartrate) || null,
    averagePower: parseFloat(activity.average_power) || null,
    maxPower: parseFloat(activity.max_power) || null,
    bestPace: parseFloat(activity.best_pace) || null,
    minElevation: parseFloat(activity.min_elevation) || null,
    maxElevation: parseFloat(activity.max_elevation) || null,
    totalElevationLoss: parseFloat(activity.total_elevation_loss) || null,
    startLatlng: activity.start_latlng,
    endLatlng: activity.end_latlng,
    createdAt: activity.created_at,
  };

  if (includeTelemetry) {
    base.routePoints = activity.route_points || [];
    base.heartRateBySecond = activity.heart_rate_by_second || [];
    base.paceBySecond = activity.pace_by_second || [];
    base.speedBySecond = activity.speed_by_second || [];
    base.powerBySecond = activity.power_by_second || [];
    base.elevationBySecond = activity.elevation_by_second || [];
    base.distanceBySecond = activity.distance_by_second || [];
  }

  return base;
}

/**
 * Format split for API response
 */
function formatSplit(split) {
  return {
    id: split.id,
    splitNumber: split.split_number,
    distance: parseFloat(split.distance) || 0,
    distanceKm: (parseFloat(split.distance) || 0) / 1000,
    elapsedTime: split.elapsed_time,
    movingTime: split.moving_time,
    paceSeconds: parseFloat(split.pace_seconds) || null,
    paceFormatted: formatPace(parseFloat(split.pace_seconds)),
    elevationDifference: parseFloat(split.elevation_difference) || 0,
    averageHeartrate: parseFloat(split.average_heartrate) || null,
    avgPower: null,
    avgSpeed:
      parseFloat(split.distance) > 0 && split.moving_time > 0
          ? ((parseFloat(split.distance) / 1000) / split.moving_time) * 3600
          : null,
  };
}

/**
 * Format pace as min:sec
 */
function formatPace(secondsPerKm) {
  if (!secondsPerKm || secondsPerKm <= 0) return '--:--';
  const mins = Math.floor(secondsPerKm / 60);
  const secs = Math.round(secondsPerKm % 60);
  return `${mins}:${secs.toString().padStart(2, '0')}`;
}

module.exports = {
  getActivities,
  getActivity,
  getActivityByStravaId,
  triggerSync,
  getSyncHistory,
  getSyncStatus,
};

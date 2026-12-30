/**
 * Activities Repository
 */

const BaseRepository = require('../../core/database/BaseRepository');

const ACTIVITY_SUMMARY_COLUMNS =
  'id, user_id, strava_activity_id, name, activity_type, start_date, timezone, ' +
  'distance, moving_time, elapsed_time, total_elevation_gain, ' +
  'average_speed, max_speed, average_heartrate, max_heartrate, ' +
  'start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss, ' +
  'average_power, max_power, best_pace, training_load, created_at, updated_at';

class ActivitiesRepository extends BaseRepository {
  constructor() {
    super('activities');
    this.SUMMARY_COLUMNS = ACTIVITY_SUMMARY_COLUMNS;
  }

  async findByIdForUser(id, userId) {
    const result = await this.query(
      'FindActivityByIdForUser',
      `SELECT id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
              distance, moving_time, elapsed_time, total_elevation_gain,
              average_speed, max_speed, average_heartrate, max_heartrate,
              start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
              average_power, max_power, best_pace, training_load, created_at, updated_at,
              route_points, heart_rate_by_second, pace_by_second, speed_by_second,
              power_by_second, elevation_by_second, distance_by_second
       FROM activities
       WHERE id = $1 AND user_id = $2
       LIMIT 1`,
      [id, userId]
    );
    return result.rows[0] || null;
  }

  async existsById(id) {
    const result = await this.query(
      'ExistsActivityById',
      'SELECT 1 FROM activities WHERE id = $1 LIMIT 1',
      [id]
    );
    return result.rows.length > 0;
  }

  async findByStravaActivityIdForUser(stravaActivityId, userId) {
    const result = await this.query(
      'FindActivityByStravaIdForUser',
      `SELECT id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
              distance, moving_time, elapsed_time, total_elevation_gain,
              average_speed, max_speed, average_heartrate, max_heartrate,
              start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
              average_power, max_power, best_pace, training_load, created_at, updated_at,
              route_points, heart_rate_by_second, pace_by_second, speed_by_second,
              power_by_second, elevation_by_second, distance_by_second
       FROM activities
       WHERE strava_activity_id = $1 AND user_id = $2
       LIMIT 1`,
      [stravaActivityId, userId]
    );
    return result.rows[0] || null;
  }

  async existsByStravaActivityId(stravaActivityId) {
    const result = await this.query(
      'ExistsActivityByStravaId',
      'SELECT 1 FROM activities WHERE strava_activity_id = $1 LIMIT 1',
      [stravaActivityId]
    );
    return result.rows.length > 0;
  }

  _hasNonEmptyStreamField(value) {
    if (value === null || value === undefined) return false;
    if (Array.isArray(value)) return value.length > 0;
    if (typeof value === 'string') {
      const trimmed = value.trim();
      return trimmed.length > 2 && trimmed.startsWith('[');
    }
    return false;
  }

  _hasNonEmptyStreamData(activityData) {
    if (!activityData || typeof activityData !== 'object') return false;
    return (
      this._hasNonEmptyStreamField(activityData.heartRateBySecond) ||
      this._hasNonEmptyStreamField(activityData.heart_rate_by_second) ||
      this._hasNonEmptyStreamField(activityData.paceBySecond) ||
      this._hasNonEmptyStreamField(activityData.pace_by_second) ||
      this._hasNonEmptyStreamField(activityData.speedBySecond) ||
      this._hasNonEmptyStreamField(activityData.speed_by_second) ||
      this._hasNonEmptyStreamField(activityData.powerBySecond) ||
      this._hasNonEmptyStreamField(activityData.power_by_second) ||
      this._hasNonEmptyStreamField(activityData.elevationBySecond) ||
      this._hasNonEmptyStreamField(activityData.elevation_by_second) ||
      this._hasNonEmptyStreamField(activityData.distanceBySecond) ||
      this._hasNonEmptyStreamField(activityData.distance_by_second)
    );
  }

  _triggerDerivedRefresh(userId) {
    if (!userId) return;
    const { refreshUserGamificationSummary } = require('../../controllers/gamificationController');
    const { invalidateAthleteStoryCache } = require('../../controllers/aiController');
    refreshUserGamificationSummary(null, userId).catch(() => {});
    invalidateAthleteStoryCache(userId);
  }

  /**
   * Lightweight sync-state lookup backed by the inline has_detailed_streams boolean flag
   * to avoid detoasting megabytes of per-second JSONB telemetry columns.
   */
  async findSyncStateByStravaActivityId(stravaActivityId) {
    const result = await this.query(
      'FindActivitySyncStateByStravaId',
      `SELECT
         id,
         COALESCE(has_detailed_streams, FALSE) AS has_detailed_streams
       FROM activities
       WHERE strava_activity_id = $1
       LIMIT 1`,
      [stravaActivityId]
    );
    return result.rows[0] || null;
  }

  /**
   * Batch sync-state lookup for a page of Strava activity IDs to avoid N+1 DB queries
   * and TOAST detoasting during fullSync re-runs.
   */
  async findSyncStatesByStravaActivityIds(stravaActivityIds) {
    if (!Array.isArray(stravaActivityIds) || stravaActivityIds.length === 0) {
      return [];
    }
    const normalizedIds = stravaActivityIds.map((id) => String(id));
    const result = await this.query(
      'FindActivitySyncStatesByStravaIds',
      `SELECT
         id,
         strava_activity_id,
         COALESCE(has_detailed_streams, FALSE) AS has_detailed_streams
       FROM activities
       WHERE strava_activity_id = ANY($1::text[])`,
      [normalizedIds]
    );
    return result.rows;
  }

  async findByUserId(userId, { limit = 100, offset = 0 } = {}) {
    const safeLimit = Math.min(Math.max(parseInt(String(limit), 10) || 100, 1), 500);
    const safeOffset = Math.max(parseInt(String(offset), 10) || 0, 0);
    const result = await this.query(
      'FindActivitiesByUserId',
      `SELECT id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
              distance, moving_time, elapsed_time, total_elevation_gain,
              average_speed, max_speed, average_heartrate, max_heartrate,
              start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
              average_power, max_power, best_pace, training_load, created_at, updated_at
       FROM activities
       WHERE user_id = $1
       ORDER BY start_date DESC
       LIMIT $2 OFFSET $3`,
      [userId, safeLimit, safeOffset]
    );
    return result.rows;
  }

  async findByUserIdAndDateRange(userId, startDate, endDate, { limit = 500 } = {}) {
    const safeLimit = Math.min(Math.max(parseInt(String(limit), 10) || 500, 1), 1000);
    const result = await this.query(
      'FindActivitiesByUserIdAndDateRange',
      `SELECT id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
              distance, moving_time, elapsed_time, total_elevation_gain,
              average_speed, max_speed, average_heartrate, max_heartrate,
              start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
              average_power, max_power, best_pace, training_load, created_at, updated_at
       FROM activities
       WHERE user_id = $1 AND start_date >= $2 AND start_date <= $3
       ORDER BY start_date ASC
       LIMIT $4`,
      [userId, startDate, endDate, safeLimit]
    );
    return result.rows;
  }

  async getTotalTrainingLoadInRange(userId, startDate, endDate) {
    const result = await this.query(
      'GetTotalTrainingLoadInRange',
      `SELECT COALESCE(SUM(training_load), 0)::float AS total_load
       FROM activities
       WHERE user_id = $1 AND start_date >= $2 AND start_date <= $3`,
      [userId, startDate, endDate]
    );
    return Number(result.rows[0]?.total_load) || 0;
  }

  async getStatsSummaryInRange(userId, startDate, endDate) {
    const result = await this.query(
      'GetStatsSummaryInRange',
      `SELECT
         COUNT(*)::int AS activity_count,
         COUNT(*) FILTER (WHERE activity_type IN ('run', 'running'))::int AS running_count,
         COUNT(*) FILTER (WHERE activity_type IN ('ride', 'cycling'))::int AS cycling_count,
         COALESCE(SUM(distance), 0)::float AS total_distance,
         COALESCE(SUM(moving_time), 0)::int AS total_time,
         COALESCE(SUM(total_elevation_gain), 0)::float AS total_elevation,
         AVG(average_heartrate) FILTER (WHERE average_heartrate IS NOT NULL AND average_heartrate > 0)::float AS avg_heartrate
       FROM activities
       WHERE user_id = $1 AND start_date >= $2 AND start_date <= $3`,
      [userId, startDate, endDate]
    );
    return (
      result.rows[0] || {
        activity_count: 0,
        running_count: 0,
        cycling_count: 0,
        total_distance: 0,
        total_time: 0,
        total_elevation: 0,
        avg_heartrate: null,
      }
    );
  }

  async findStatActivityListInRange(userId, startDate, endDate, { limit = 500 } = {}) {
    const safeLimit = Math.min(Math.max(parseInt(String(limit), 10) || 500, 1), 1000);
    const result = await this.query(
      'FindStatActivityListInRange',
      `SELECT id, name, activity_type, distance, start_date
       FROM activities
       WHERE user_id = $1 AND start_date >= $2 AND start_date <= $3
       ORDER BY start_date ASC
       LIMIT $4`,
      [userId, startDate, endDate, safeLimit]
    );
    return result.rows;
  }

  async findWeeklyStatsRowsInRange(userId, startDate, endDate) {
    const result = await this.query(
      'FindWeeklyStatsRowsInRange',
      `SELECT id, name, activity_type, distance, moving_time, total_elevation_gain, average_heartrate, start_date
       FROM activities
       WHERE user_id = $1 AND start_date >= $2 AND start_date <= $3
       ORDER BY start_date ASC`,
      [userId, startDate, endDate]
    );
    return result.rows;
  }

  async getDailyStatsInRange(userId, startDate, endDate) {
    const result = await this.query(
      'GetDailyStatsInRange',
      `SELECT
         TO_CHAR(start_date AT TIME ZONE 'UTC', 'YYYY-MM-DD') AS date,
         COALESCE(SUM(distance), 0)::float AS total_distance,
         COALESCE(SUM(moving_time), 0)::int AS total_time,
         COUNT(*)::int AS activity_count
       FROM activities
       WHERE user_id = $1 AND start_date >= $2 AND start_date <= $3
       GROUP BY TO_CHAR(start_date AT TIME ZONE 'UTC', 'YYYY-MM-DD')
       ORDER BY date ASC`,
      [userId, startDate, endDate]
    );
    return result.rows;
  }

  async create(data, options = {}) {
    const toJsonParam = (v) => {
      if (v === null || v === undefined) return null;
      return typeof v === 'string' ? v : JSON.stringify(v);
    };
    const hasDetailedStreams = this._hasNonEmptyStreamData(data);

    const result = await this.query(
      'CreateActivity',
      `INSERT INTO activities
       (user_id, strava_activity_id, name, activity_type, start_date, timezone,
        distance, moving_time, elapsed_time, total_elevation_gain,
        average_speed, max_speed, average_heartrate, max_heartrate,
        route_points, start_latlng, end_latlng, min_elevation, max_elevation,
        total_elevation_loss, average_power, max_power, best_pace,
        heart_rate_by_second, pace_by_second, speed_by_second, power_by_second,
        elevation_by_second, distance_by_second, training_load, has_detailed_streams)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22, $23, $24, $25, $26, $27, $28, $29, $30, $31)
       RETURNING id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
                 distance, moving_time, elapsed_time, total_elevation_gain,
                 average_speed, max_speed, average_heartrate, max_heartrate,
                 start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
                 average_power, max_power, best_pace, training_load, has_detailed_streams, created_at, updated_at`,
      [
        data.userId,
        data.stravaActivityId,
        data.name,
        data.activityType,
        data.startDate,
        data.timezone,
        data.distance,
        data.movingTime,
        data.elapsedTime,
        data.totalElevationGain,
        data.averageSpeed,
        data.maxSpeed,
        data.averageHeartrate,
        data.maxHeartrate,
        toJsonParam(data.routePoints),
        toJsonParam(data.startLatlng),
        toJsonParam(data.endLatlng),
        data.minElevation,
        data.maxElevation,
        data.totalElevationLoss,
        data.averagePower,
        data.maxPower,
        data.bestPace,
        toJsonParam(data.heartRateBySecond),
        toJsonParam(data.paceBySecond),
        toJsonParam(data.speedBySecond),
        toJsonParam(data.powerBySecond),
        toJsonParam(data.elevationBySecond),
        toJsonParam(data.distanceBySecond),
        data.trainingLoad,
        hasDetailedStreams,
      ]
    );
    const created = result.rows[0];
    if (created?.user_id && !options.skipDerivedRefresh) {
      this._triggerDerivedRefresh(created.user_id);
    }
    return created;
  }

  async update(id, updates, options = {}) {
    if (!updates || typeof updates !== 'object') return null;

    const allowedFields = [
      'name',
      'activityType',
      'startDate',
      'timezone',
      'distance',
      'movingTime',
      'elapsedTime',
      'totalElevationGain',
      'averageSpeed',
      'maxSpeed',
      'averageHeartrate',
      'maxHeartrate',
      'routePoints',
      'startLatlng',
      'endLatlng',
      'minElevation',
      'maxElevation',
      'totalElevationLoss',
      'averagePower',
      'maxPower',
      'bestPace',
      'heartRateBySecond',
      'paceBySecond',
      'speedBySecond',
      'powerBySecond',
      'elevationBySecond',
      'distanceBySecond',
    ];

    const hasAnyField = allowedFields.some((key) => {
      const snake = key.replace(/[A-Z]/g, (letter) => `_${letter.toLowerCase()}`);
      return updates[key] !== undefined || updates[snake] !== undefined;
    });

    if (!hasAnyField) return null;

    const getVal = (camel, snake) => {
      if (updates[camel] !== undefined) return updates[camel];
      if (snake && updates[snake] !== undefined) return updates[snake];
      return null;
    };

    const getJsonVal = (camel, snake) => {
      const v = getVal(camel, snake);
      if (v === null || v === undefined) return null;
      return typeof v === 'string' ? v : JSON.stringify(v);
    };

    const sql = `
      UPDATE activities SET
        name = COALESCE($1, name),
        activity_type = COALESCE($2, activity_type),
        start_date = COALESCE($3, start_date),
        timezone = COALESCE($4, timezone),
        distance = COALESCE($5, distance),
        moving_time = COALESCE($6, moving_time),
        elapsed_time = COALESCE($7, elapsed_time),
        total_elevation_gain = COALESCE($8, total_elevation_gain),
        average_speed = COALESCE($9, average_speed),
        max_speed = COALESCE($10, max_speed),
        average_heartrate = COALESCE($11, average_heartrate),
        max_heartrate = COALESCE($12, max_heartrate),
        route_points = COALESCE($13::jsonb, route_points),
        start_latlng = COALESCE($14::jsonb, start_latlng),
        end_latlng = COALESCE($15::jsonb, end_latlng),
        min_elevation = COALESCE($16, min_elevation),
        max_elevation = COALESCE($17, max_elevation),
        total_elevation_loss = COALESCE($18, total_elevation_loss),
        average_power = COALESCE($19, average_power),
        max_power = COALESCE($20, max_power),
        best_pace = COALESCE($21, best_pace),
        heart_rate_by_second = COALESCE($22::jsonb, heart_rate_by_second),
        pace_by_second = COALESCE($23::jsonb, pace_by_second),
        speed_by_second = COALESCE($24::jsonb, speed_by_second),
        power_by_second = COALESCE($25::jsonb, power_by_second),
        elevation_by_second = COALESCE($26::jsonb, elevation_by_second),
        distance_by_second = COALESCE($27::jsonb, distance_by_second),
        has_detailed_streams = (COALESCE(has_detailed_streams, FALSE) OR $28::boolean),
        updated_at = NOW()
      WHERE id = $29
      RETURNING id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
                distance, moving_time, elapsed_time, total_elevation_gain,
                average_speed, max_speed, average_heartrate, max_heartrate,
                start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
                average_power, max_power, best_pace, training_load, has_detailed_streams, created_at, updated_at
    `;

    const hasDetailedStreams = this._hasNonEmptyStreamData(updates);
    const params = [
      getVal('name', 'name'),
      getVal('activityType', 'activity_type'),
      getVal('startDate', 'start_date'),
      getVal('timezone', 'timezone'),
      getVal('distance', 'distance'),
      getVal('movingTime', 'moving_time'),
      getVal('elapsedTime', 'elapsed_time'),
      getVal('totalElevationGain', 'total_elevation_gain'),
      getVal('averageSpeed', 'average_speed'),
      getVal('maxSpeed', 'max_speed'),
      getVal('averageHeartrate', 'average_heartrate'),
      getVal('maxHeartrate', 'max_heartrate'),
      getJsonVal('routePoints', 'route_points'),
      getJsonVal('startLatlng', 'start_latlng'),
      getJsonVal('endLatlng', 'end_latlng'),
      getVal('minElevation', 'min_elevation'),
      getVal('maxElevation', 'max_elevation'),
      getVal('totalElevationLoss', 'total_elevation_loss'),
      getVal('averagePower', 'average_power'),
      getVal('maxPower', 'max_power'),
      getVal('bestPace', 'best_pace'),
      getJsonVal('heartRateBySecond', 'heart_rate_by_second'),
      getJsonVal('paceBySecond', 'pace_by_second'),
      getJsonVal('speedBySecond', 'speed_by_second'),
      getJsonVal('powerBySecond', 'power_by_second'),
      getJsonVal('elevationBySecond', 'elevation_by_second'),
      getJsonVal('distanceBySecond', 'distance_by_second'),
      hasDetailedStreams,
      id,
    ];

    const result = await this.query('UpdateActivity', sql, params);
    const updated = result.rows[0] || null;
    if (updated?.user_id && !options.skipDerivedRefresh) {
      this._triggerDerivedRefresh(updated.user_id);
    }
    return updated;
  }

  async deleteByUserId(userId) {
    await this.query('DeleteActivitiesByUserId', 'DELETE FROM activities WHERE user_id = $1', [
      userId,
    ]);
    if (userId) {
      const {
        refreshUserGamificationSummary,
      } = require('../../controllers/gamificationController');
      const { invalidateAthleteStoryCache } = require('../../controllers/aiController');
      refreshUserGamificationSummary(null, userId).catch(() => {});
      invalidateAthleteStoryCache(userId);
    }
  }
}

module.exports = new ActivitiesRepository();

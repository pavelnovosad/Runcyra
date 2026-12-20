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

  async findById(id) {
    const result = await this.query(
      'FindActivityById',
      `SELECT id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
              distance, moving_time, elapsed_time, total_elevation_gain,
              average_speed, max_speed, average_heartrate, max_heartrate,
              start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
              average_power, max_power, best_pace, training_load, created_at, updated_at,
              route_points, heart_rate_by_second, pace_by_second, speed_by_second,
              power_by_second, elevation_by_second, distance_by_second
       FROM activities
       WHERE id = $1
       LIMIT 1`,
      [id]
    );
    return result.rows[0] || null;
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

  async findByStravaActivityId(stravaActivityId) {
    const result = await this.query(
      'FindActivityByStravaId',
      `SELECT id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
              distance, moving_time, elapsed_time, total_elevation_gain,
              average_speed, max_speed, average_heartrate, max_heartrate,
              start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
              average_power, max_power, best_pace, training_load, created_at, updated_at,
              route_points, heart_rate_by_second, pace_by_second, speed_by_second,
              power_by_second, elevation_by_second, distance_by_second
       FROM activities
       WHERE strava_activity_id = $1
       LIMIT 1`,
      [stravaActivityId]
    );
    return result.rows[0] || null;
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

  /**
   * Lightweight sync-state lookup that checks whether dense per-second stream arrays
   * are populated inside PostgreSQL without loading megabytes of JSONB into Node.js memory.
   */
  async findSyncStateByStravaActivityId(stravaActivityId) {
    const result = await this.query(
      'FindActivitySyncStateByStravaId',
      `SELECT
         id,
         (
           (jsonb_typeof(heart_rate_by_second) = 'array' AND jsonb_array_length(heart_rate_by_second) > 0) OR
           (jsonb_typeof(pace_by_second) = 'array' AND jsonb_array_length(pace_by_second) > 0) OR
           (jsonb_typeof(speed_by_second) = 'array' AND jsonb_array_length(speed_by_second) > 0) OR
           (jsonb_typeof(power_by_second) = 'array' AND jsonb_array_length(power_by_second) > 0) OR
           (jsonb_typeof(elevation_by_second) = 'array' AND jsonb_array_length(elevation_by_second) > 0) OR
           (jsonb_typeof(distance_by_second) = 'array' AND jsonb_array_length(distance_by_second) > 0)
         ) AS has_detailed_streams
       FROM activities
       WHERE strava_activity_id = $1
       LIMIT 1`,
      [stravaActivityId]
    );
    return result.rows[0] || null;
  }

  /**
   * Batch sync-state lookup for a page of Strava activity IDs to avoid N+1 DB queries
   * during fullSync re-runs.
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
         (
           (jsonb_typeof(heart_rate_by_second) = 'array' AND jsonb_array_length(heart_rate_by_second) > 0) OR
           (jsonb_typeof(pace_by_second) = 'array' AND jsonb_array_length(pace_by_second) > 0) OR
           (jsonb_typeof(speed_by_second) = 'array' AND jsonb_array_length(speed_by_second) > 0) OR
           (jsonb_typeof(power_by_second) = 'array' AND jsonb_array_length(power_by_second) > 0) OR
           (jsonb_typeof(elevation_by_second) = 'array' AND jsonb_array_length(elevation_by_second) > 0) OR
           (jsonb_typeof(distance_by_second) = 'array' AND jsonb_array_length(distance_by_second) > 0)
         ) AS has_detailed_streams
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

  async create(data) {
    const toJsonParam = (v) => {
      if (v === null || v === undefined) return null;
      return typeof v === 'string' ? v : JSON.stringify(v);
    };

    const result = await this.query(
      'CreateActivity',
      `INSERT INTO activities
       (user_id, strava_activity_id, name, activity_type, start_date, timezone,
        distance, moving_time, elapsed_time, total_elevation_gain,
        average_speed, max_speed, average_heartrate, max_heartrate,
        route_points, start_latlng, end_latlng, min_elevation, max_elevation,
        total_elevation_loss, average_power, max_power, best_pace,
        heart_rate_by_second, pace_by_second, speed_by_second, power_by_second,
        elevation_by_second, distance_by_second, training_load)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22, $23, $24, $25, $26, $27, $28, $29, $30)
       RETURNING id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
                 distance, moving_time, elapsed_time, total_elevation_gain,
                 average_speed, max_speed, average_heartrate, max_heartrate,
                 start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
                 average_power, max_power, best_pace, training_load, created_at, updated_at`,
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
      ]
    );
    return result.rows[0];
  }

  async update(id, updates) {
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
        updated_at = NOW()
      WHERE id = $28
      RETURNING id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
                distance, moving_time, elapsed_time, total_elevation_gain,
                average_speed, max_speed, average_heartrate, max_heartrate,
                start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
                average_power, max_power, best_pace, training_load, created_at, updated_at
    `;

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
      id,
    ];

    const result = await this.query('UpdateActivity', sql, params);
    return result.rows[0] || null;
  }

  async delete(id) {
    const result = await this.query(
      'DeleteActivity',
      'DELETE FROM activities WHERE id = $1 RETURNING user_id',
      [id]
    );
    const userId = result?.rows?.[0]?.user_id;
    if (userId) {
      const {
        refreshUserGamificationSummary,
      } = require('../../controllers/gamificationController');
      refreshUserGamificationSummary(null, userId).catch(() => {});
    }
  }

  async deleteByUserId(userId) {
    await this.query('DeleteActivitiesByUserId', 'DELETE FROM activities WHERE user_id = $1', [
      userId,
    ]);
    if (userId) {
      const {
        refreshUserGamificationSummary,
      } = require('../../controllers/gamificationController');
      refreshUserGamificationSummary(null, userId).catch(() => {});
    }
  }

  async countByUserId(userId) {
    const result = await this.query(
      'CountActivitiesByUserId',
      'SELECT COUNT(*) as count FROM activities WHERE user_id = $1',
      [userId]
    );
    return parseInt(result.rows[0].count, 10);
  }

  async getTotalStats(userId) {
    const result = await this.query(
      'GetActivitiesTotalStats',
      `SELECT
        COUNT(*) as total_activities,
        COALESCE(SUM(distance), 0) as total_distance,
        COALESCE(SUM(moving_time), 0) as total_moving_time,
        COALESCE(SUM(total_elevation_gain), 0) as total_elevation_gain
       FROM activities WHERE user_id = $1`,
      [userId]
    );
    return result.rows[0];
  }
}

module.exports = new ActivitiesRepository();

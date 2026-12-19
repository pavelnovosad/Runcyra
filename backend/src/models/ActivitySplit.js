const db = require('../config/database');

class ActivitySplit {
  static async findByActivityId(activityId) {
    const result = await db.query(
      `SELECT id, activity_id, split_number, distance, elapsed_time,
              moving_time, pace_seconds, elevation_difference, average_heartrate
       FROM activity_splits
       WHERE activity_id = $1
       ORDER BY split_number ASC`,
      [activityId]
    );
    return result.rows;
  }

  static async findByStravaActivityIdForUser(stravaActivityId, userId) {
    const result = await db.query(
      `SELECT s.id, s.activity_id, s.split_number, s.distance, s.elapsed_time,
              s.moving_time, s.pace_seconds, s.elevation_difference, s.average_heartrate
       FROM activity_splits s
       INNER JOIN activities a ON a.id = s.activity_id
       WHERE a.strava_activity_id = $1 AND a.user_id = $2
       ORDER BY s.split_number ASC`,
      [stravaActivityId, userId]
    );
    return result.rows;
  }

  /**
   * Insert a batch of splits for one activity.
   *
   * This built its VALUES list by string concatenation — `'${activityId}'`
   * interpolated inside quotes, and every numeric field interpolated bare. The
   * rows come from a third-party sync payload, so a value that is not the number
   * it is assumed to be produced either a syntax error or an injection point.
   * The row shape is fixed, so a generated placeholder list costs nothing.
   */
  static async createBatch(activityId, splits, { returning = false } = {}) {
    if (!splits || splits.length === 0) return [];

    const activityIds = [];
    const splitNumbers = [];
    const distances = [];
    const elapsedTimes = [];
    const movingTimes = [];
    const paceSecondsList = [];
    const elevationDiffs = [];
    const avgHeartrates = [];

    splits.forEach((split, index) => {
      const distance = Number(split.distance) || 0;
      const elapsed = Number(split.elapsed_time) || 0;
      const paceSeconds = distance > 0 ? elapsed / (distance / 1000) : null;

      activityIds.push(activityId);
      splitNumbers.push(Number(split.split_number) || index + 1);
      distances.push(distance);
      elapsedTimes.push(elapsed);
      movingTimes.push(Number(split.moving_time) || 0);
      paceSecondsList.push(Number.isFinite(paceSeconds) ? paceSeconds : null);
      elevationDiffs.push(Number(split.elevation_difference) || 0);
      avgHeartrates.push(
        split.average_heartrate === undefined || split.average_heartrate === null
          ? null
          : Number(split.average_heartrate)
      );
    });

    const params = [
      activityIds,
      splitNumbers,
      distances,
      elapsedTimes,
      movingTimes,
      paceSecondsList,
      elevationDiffs,
      avgHeartrates,
    ];

    if (returning) {
      const result = await db.query(
        `INSERT INTO activity_splits (
           activity_id, split_number, distance, elapsed_time,
           moving_time, pace_seconds, elevation_difference, average_heartrate
         )
         SELECT * FROM UNNEST(
           $1::uuid[],
           $2::int[],
           $3::numeric[],
           $4::int[],
           $5::int[],
           $6::numeric[],
           $7::numeric[],
           $8::numeric[]
         )
         RETURNING id, activity_id, split_number, distance, elapsed_time,
                   moving_time, pace_seconds, elevation_difference, average_heartrate`,
        params
      );
      return result.rows;
    }

    await db.query(
      `INSERT INTO activity_splits (
         activity_id, split_number, distance, elapsed_time,
         moving_time, pace_seconds, elevation_difference, average_heartrate
       )
       SELECT * FROM UNNEST(
         $1::uuid[],
         $2::int[],
         $3::numeric[],
         $4::int[],
         $5::int[],
         $6::numeric[],
         $7::numeric[],
         $8::numeric[]
       )`,
      params
    );

    return [];
  }

  static async deleteByActivityId(activityId) {
    await db.query('DELETE FROM activity_splits WHERE activity_id = $1', [activityId]);
  }

  static async getSplitStats(activityId) {
    const result = await db.query(
      `SELECT
        MIN(pace_seconds) as fastest_pace,
        MAX(pace_seconds) as slowest_pace,
        AVG(pace_seconds) as avg_pace,
        COUNT(*) as total_splits
       FROM activity_splits
       WHERE activity_id = $1 AND pace_seconds IS NOT NULL`,
      [activityId]
    );
    return result.rows[0];
  }
}

module.exports = ActivitySplit;

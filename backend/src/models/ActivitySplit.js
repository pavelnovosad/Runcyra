const db = require('../config/database');

class ActivitySplit {
  static async findByActivityId(activityId) {
    const result = await db.query(
      'SELECT * FROM activity_splits WHERE activity_id = $1 ORDER BY split_number ASC',
      [activityId]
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
  static async createBatch(activityId, splits) {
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

    const sql = `
      INSERT INTO activity_splits (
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
      RETURNING *;
    `;

    const result = await db.query(sql, [
      activityIds,
      splitNumbers,
      distances,
      elapsedTimes,
      movingTimes,
      paceSecondsList,
      elevationDiffs,
      avgHeartrates,
    ]);

    return result.rows;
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

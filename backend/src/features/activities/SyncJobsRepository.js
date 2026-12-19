const BaseRepository = require('../../core/database/BaseRepository');

class SyncJobsRepository extends BaseRepository {
  constructor() {
    super('sync_jobs');
  }

  /**
   * Create or update a sync job, defaulting to 'queued' status.
   */
  async createOrUpdateJob(
    stravaAthleteId,
    stravaActivityId,
    status = 'queued',
    userId = null,
    errorMsg = null
  ) {
    const sql = `
      INSERT INTO sync_jobs (user_id, strava_athlete_id, strava_activity_id, status, error_message, updated_at)
      VALUES ($1, $2, $3, $4, $5, NOW())
      ON CONFLICT (strava_athlete_id, strava_activity_id) 
      DO UPDATE SET 
        status = EXCLUDED.status,
        error_message = EXCLUDED.error_message,
        updated_at = NOW()
      RETURNING id, user_id, strava_athlete_id, strava_activity_id, status, retry_count, error_message, created_at, updated_at;
    `;
    const result = await this.query('CreateOrUpdateSyncJob', sql, [
      userId,
      stravaAthleteId.toString(),
      stravaActivityId.toString(),
      status,
      errorMsg,
    ]);
    return result.rows[0];
  }

  /**
   * Update the status of a sync job.
   */
  async updateJobStatus(
    stravaAthleteId,
    stravaActivityId,
    status,
    errorMsg = null,
    incrementRetry = false
  ) {
    let sql;
    let params;

    if (incrementRetry) {
      sql = `
        UPDATE sync_jobs
        SET status = $1, error_message = $2, retry_count = retry_count + 1, updated_at = NOW()
        WHERE strava_athlete_id = $3 AND strava_activity_id = $4
        RETURNING id, user_id, strava_athlete_id, strava_activity_id, status, retry_count, error_message, created_at, updated_at;
      `;
      params = [status, errorMsg, stravaAthleteId.toString(), stravaActivityId.toString()];
    } else {
      sql = `
        UPDATE sync_jobs
        SET status = $1, error_message = $2, updated_at = NOW()
        WHERE strava_athlete_id = $3 AND strava_activity_id = $4
        RETURNING id, user_id, strava_athlete_id, strava_activity_id, status, retry_count, error_message, created_at, updated_at;
      `;
      params = [status, errorMsg, stravaAthleteId.toString(), stravaActivityId.toString()];
    }

    const result = await this.query('UpdateSyncJobStatus', sql, params);
    return result.rows[0];
  }

  /**
   * Get a job by strava IDs
   */
  async getJob(stravaAthleteId, stravaActivityId) {
    const sql = `
      SELECT id, user_id, strava_athlete_id, strava_activity_id, status, retry_count, error_message, created_at, updated_at
      FROM sync_jobs
      WHERE strava_athlete_id = $1 AND strava_activity_id = $2;
    `;
    const result = await this.query('GetSyncJob', sql, [
      stravaAthleteId.toString(),
      stravaActivityId.toString(),
    ]);
    return result.rows[0];
  }

  /**
   * Fetch a sync job scoped to the authenticated user via JOIN (no token decryption).
   */
  async findByIdForUser(jobId, userId) {
    if (!userId) return null;
    const sql = `
      SELECT sj.id, sj.user_id, sj.strava_athlete_id, sj.strava_activity_id,
             sj.status, sj.retry_count, sj.error_message, sj.created_at, sj.updated_at
      FROM sync_jobs sj
      INNER JOIN strava_connections sc
        ON sc.strava_athlete_id = sj.strava_athlete_id
      WHERE sj.id = $1 AND sc.user_id = $2
      LIMIT 1;
    `;
    const result = await this.query('GetSyncJobByIdForUser', sql, [jobId, userId]);
    return result.rows[0] || null;
  }

  /**
   * Get all sync jobs for a user with paging
   */
  async getJobsByUserId(userId, limit = 50, offset = 0) {
    const sql = `
      SELECT id, user_id, strava_athlete_id, strava_activity_id, status, retry_count, error_message, created_at, updated_at
      FROM sync_jobs
      WHERE user_id = $1
      ORDER BY updated_at DESC
      LIMIT $2 OFFSET $3;
    `;
    const result = await this.query('GetSyncJobsByUserId', sql, [userId, limit, offset]);
    return result.rows;
  }
}

module.exports = new SyncJobsRepository();

const db = require('../config/database');

class StravaConnection {
  static async findByUserId(userId) {
    const result = await db.query('SELECT * FROM strava_connections WHERE user_id = $1', [userId]);
    return result.rows[0] || null;
  }

  static async findByStravaAthleteId(stravaAthleteId) {
    const result = await db.query('SELECT * FROM strava_connections WHERE strava_athlete_id = $1', [
      stravaAthleteId,
    ]);
    return result.rows[0] || null;
  }

  static async create({
    userId,
    stravaAthleteId,
    accessToken,
    refreshToken,
    tokenExpiresAt,
    athleteName,
    athleteAvatar,
  }) {
    const result = await db.query(
      `INSERT INTO strava_connections
       (user_id, strava_athlete_id, access_token, refresh_token, token_expires_at, athlete_name, athlete_avatar)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING *`,
      [
        userId,
        stravaAthleteId,
        accessToken,
        refreshToken,
        tokenExpiresAt,
        athleteName,
        athleteAvatar,
      ]
    );
    return result.rows[0];
  }

  static async updateTokens(id, { accessToken, refreshToken, tokenExpiresAt }) {
    const result = await db.query(
      `UPDATE strava_connections
       SET access_token = $2, refresh_token = $3, token_expires_at = $4, updated_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [id, accessToken, refreshToken, tokenExpiresAt]
    );
    return result.rows[0];
  }

  static async updateTokensByUserId(userId, { accessToken, refreshToken, tokenExpiresAt }) {
    const result = await db.query(
      `UPDATE strava_connections
       SET access_token = $2, refresh_token = $3, token_expires_at = $4, updated_at = NOW()
       WHERE user_id = $1
       RETURNING *`,
      [userId, accessToken, refreshToken, tokenExpiresAt]
    );
    return result.rows[0];
  }

  static async delete(userId) {
    await db.query('DELETE FROM strava_connections WHERE user_id = $1', [userId]);
  }

  static async isTokenExpiringSoon(connection) {
    const expiresAt = new Date(connection.token_expires_at);
    const now = new Date();
    const fifteenMinutes = 15 * 60 * 1000;
    return expiresAt.getTime() - now.getTime() < fifteenMinutes;
  }
}

module.exports = StravaConnection;

const db = require('../config/database');
const { encryptToken, decryptToken } = require('../utils/tokenCrypto');

class StravaConnection {
  static _decryptRow(row) {
    if (!row) return null;
    return {
      ...row,
      access_token: decryptToken(row.access_token),
      refresh_token: decryptToken(row.refresh_token),
    };
  }

  static async findByUserId(userId) {
    const result = await db.query(
      `SELECT id, user_id, strava_athlete_id, access_token, refresh_token,
              token_expires_at, athlete_name, athlete_avatar, created_at, updated_at
       FROM strava_connections
       WHERE user_id = $1`,
      [userId]
    );
    return StravaConnection._decryptRow(result.rows[0] || null);
  }

  static async findMetadataByUserId(userId) {
    const result = await db.query(
      `SELECT id, user_id, strava_athlete_id, token_expires_at,
              athlete_name, athlete_avatar, created_at, updated_at
       FROM strava_connections
       WHERE user_id = $1`,
      [userId]
    );
    return result.rows[0] || null;
  }

  static async findByStravaAthleteId(stravaAthleteId) {
    const result = await db.query(
      `SELECT id, user_id, strava_athlete_id, access_token, refresh_token,
              token_expires_at, athlete_name, athlete_avatar, created_at, updated_at
       FROM strava_connections
       WHERE strava_athlete_id = $1`,
      [stravaAthleteId]
    );
    return StravaConnection._decryptRow(result.rows[0] || null);
  }

  static async findMetadataByStravaAthleteId(stravaAthleteId) {
    const result = await db.query(
      `SELECT id, user_id, strava_athlete_id, token_expires_at,
              athlete_name, athlete_avatar, created_at, updated_at
       FROM strava_connections
       WHERE strava_athlete_id = $1`,
      [stravaAthleteId]
    );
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
       RETURNING id, user_id, strava_athlete_id, access_token, refresh_token,
                 token_expires_at, athlete_name, athlete_avatar, created_at, updated_at`,
      [
        userId,
        stravaAthleteId,
        encryptToken(accessToken),
        encryptToken(refreshToken),
        tokenExpiresAt,
        athleteName,
        athleteAvatar,
      ]
    );
    return StravaConnection._decryptRow(result.rows[0]);
  }

  static async updateTokens(id, { accessToken, refreshToken, tokenExpiresAt }) {
    const result = await db.query(
      `UPDATE strava_connections
       SET access_token = $2, refresh_token = $3, token_expires_at = $4, updated_at = NOW()
       WHERE id = $1
       RETURNING id, user_id, strava_athlete_id, access_token, refresh_token,
                 token_expires_at, athlete_name, athlete_avatar, created_at, updated_at`,
      [id, encryptToken(accessToken), encryptToken(refreshToken), tokenExpiresAt]
    );
    return StravaConnection._decryptRow(result.rows[0]);
  }

  static async updateTokensByUserId(userId, { accessToken, refreshToken, tokenExpiresAt }) {
    const result = await db.query(
      `UPDATE strava_connections
       SET access_token = $2, refresh_token = $3, token_expires_at = $4, updated_at = NOW()
       WHERE user_id = $1
       RETURNING id, user_id, strava_athlete_id, access_token, refresh_token,
                 token_expires_at, athlete_name, athlete_avatar, created_at, updated_at`,
      [userId, encryptToken(accessToken), encryptToken(refreshToken), tokenExpiresAt]
    );
    return StravaConnection._decryptRow(result.rows[0]);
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

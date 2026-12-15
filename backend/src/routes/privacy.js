/**
 * GDPR / Privacy routes
 *
 * DELETE /privacy/me  — right to erasure (Art. 17)
 * GET    /privacy/me  — data portability export (Art. 20)
 */

const express = require('express');
const router = express.Router();
const { authenticate } = require('../middleware/auth');
const rateLimiter = require('../middleware/rateLimiter');
const TokenService = require('../services/tokenService');
const StravaService = require('../services/stravaService');
const { decryptToken } = require('../utils/tokenCrypto');

// Strict rate limit: erasure is one-shot; abuse would cause accidental deletions
router.use(rateLimiter({ scope: 'privacy', max: 5, windowMs: 60 * 60 * 1000 })); // 5/hour

/**
 * DELETE /privacy/me
 * Permanently deletes all data associated with the authenticated user.
 */
router.delete('/me', authenticate, async (req, res) => {
  const { userId } = req;
  if (res.locals) {
    res.locals.skipFeatureTracking = true;
  }
  const db = req.app.get('db');
  if (!db) {
    return res.status(503).json({ error: 'Database unavailable' });
  }

  // Best-effort upstream Strava OAuth deauthorization before DB transaction
  // so external network I/O never holds database locks open.
  try {
    const connRes = await db.query(
      'SELECT access_token, refresh_token, token_expires_at FROM strava_connections WHERE user_id = $1 LIMIT 1',
      [userId]
    );
    const connRow = connRes?.rows?.[0];
    if (connRow?.access_token || connRow?.refresh_token) {
      await StravaService.deauthorize(decryptToken(connRow.access_token), {
        refreshToken: decryptToken(connRow.refresh_token),
        tokenExpiresAt: connRow.token_expires_at,
      });
    }
  } catch (stravaErr) {
    if (stravaErr?.code !== '42P01') {
      console.warn('[GDPR] Strava deauthorize skipped for user', userId, stravaErr.message);
    }
  }

  const deletions = [
    'DELETE FROM live_beacon_cheers WHERE beacon_token IN (SELECT token FROM live_beacons WHERE user_id = $1)',
    'DELETE FROM live_beacons WHERE user_id = $1',
    'DELETE FROM social_feed_comments WHERE user_id = $1',
    'DELETE FROM social_feed_kudos WHERE user_id = $1',
    'DELETE FROM social_feed_activities WHERE user_id = $1',
    'DELETE FROM chat_messages WHERE session_id IN (SELECT id FROM chat_sessions WHERE user_id = $1)',
    'DELETE FROM chat_sessions WHERE user_id = $1',
    'DELETE FROM activity_splits WHERE activity_id IN (SELECT id FROM activities WHERE user_id = $1)',
    'DELETE FROM activities WHERE user_id = $1',
    'DELETE FROM training_plans WHERE user_id = $1',
    'DELETE FROM nutrition_analysis WHERE user_id = $1',
    'DELETE FROM nutrition_logs WHERE user_id = $1',
    'DELETE FROM health_snapshots WHERE user_id = $1',
    'DELETE FROM user_metrics WHERE user_id = $1',
    'DELETE FROM sync_jobs WHERE user_id = $1',
    'DELETE FROM feature_usage WHERE user_id = $1',
    'DELETE FROM leaderboard WHERE user_id = $1',
    'DELETE FROM user_achievements WHERE user_id = $1',
    'DELETE FROM strava_connections WHERE user_id = $1',
    'DELETE FROM audit_logs WHERE user_id = $1',
    'DELETE FROM users WHERE id = $1',
  ];

  let client = null;
  let inTx = false;

  try {
    if (typeof db.getClient === 'function') {
      client = await db.getClient();
    } else if (typeof db.connect === 'function') {
      client = await db.connect();
    }

    if (client && typeof client.query === 'function') {
      await client.query('BEGIN');
      inTx = true;
    }

    const runner = client || db;
    for (let i = 0; i < deletions.length; i++) {
      const sp = `sp_gdpr_${i}`;
      if (inTx) {
        await runner.query(`SAVEPOINT ${sp}`);
      }
      try {
        await runner.query(deletions[i], [userId]);
        if (inTx) {
          await runner.query(`RELEASE SAVEPOINT ${sp}`);
        }
      } catch (tableErr) {
        if (inTx) {
          await runner.query(`ROLLBACK TO SAVEPOINT ${sp}`);
        }
        if (tableErr && tableErr.code === '42P01') {
          continue;
        }
        throw tableErr;
      }
    }

    if (inTx) {
      await client.query('COMMIT');
      inTx = false;
    }

    // Revoke all JWTs for this user + blacklist the specific current bearer token
    try {
      await TokenService.revokeAllUserTokens(userId, db);
      const authHeader = req.headers.authorization;
      if (authHeader && authHeader.startsWith('Bearer ')) {
        const token = authHeader.substring(7);
        await TokenService.blacklistToken(token, db);
      }
    } catch (tokenErr) {
      console.error('[GDPR] Token revocation warning for user', userId, tokenErr.message);
    }

    res.json({
      success: true,
      message: 'Your account and all associated data have been permanently deleted.',
      deletedAt: new Date().toISOString(),
    });
  } catch (err) {
    if (inTx && client) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {}
    }
    console.error('[GDPR] Erasure failed for user', userId, err.message);
    res.status(500).json({ error: 'Data erasure failed. Please contact support.' });
  } finally {
    if (client && typeof client.release === 'function') {
      client.release();
    }
  }
});

/**
 * GET /privacy/me
 * Returns a JSON export of all data held for the authenticated user.
 */
router.get('/me', authenticate, async (req, res) => {
  const { userId } = req;
  const db = req.app.get('db');
  if (!db) {
    return res.status(503).json({ error: 'Database unavailable' });
  }

  try {
    const sections = [
      {
        key: 'profile',
        isObject: true,
        promise: db.query('SELECT id, email, created_at FROM users WHERE id = $1 LIMIT 1', [
          userId,
        ]),
      },
      {
        key: 'activities',
        promise: db.query(
          `SELECT id, user_id, strava_activity_id, name, activity_type, start_date, timezone,
                  distance, moving_time, elapsed_time, total_elevation_gain,
                  average_speed, max_speed, average_heartrate, max_heartrate,
                  start_latlng, end_latlng, min_elevation, max_elevation, total_elevation_loss,
                  average_power, max_power, best_pace, training_load, created_at, updated_at
           FROM activities WHERE user_id = $1 ORDER BY start_date DESC LIMIT 1000`,
          [userId]
        ),
      },
      {
        key: 'nutritionLogs',
        promise: db.query(
          `SELECT id, date, meal_type, calories, carbs, protein, fat, fiber, sodium, hydration, meal_time, created_at
           FROM nutrition_logs WHERE user_id = $1 ORDER BY date DESC, created_at DESC LIMIT 500`,
          [userId]
        ),
      },
      {
        key: 'nutritionAnalysis',
        promise: db.query(
          `SELECT id, date, calorie_balance, calorie_needs, calorie_deficit, macro_balance,
                  hydration_status, nutrition_score, under_fueling_risk, feedback,
                  recommendations, warnings, created_at
           FROM nutrition_analysis WHERE user_id = $1 ORDER BY date DESC LIMIT 500`,
          [userId]
        ),
      },
      {
        key: 'healthSnapshots',
        promise: db.query(
          `SELECT id, snapshot_date, resting_hr, hrv_rmssd, sleep_hours, recovery_score, created_at
           FROM health_snapshots WHERE user_id = $1 ORDER BY snapshot_date DESC LIMIT 500`,
          [userId]
        ),
      },
      {
        key: 'userMetrics',
        isObject: true,
        promise: db.query(
          `SELECT id, fatigue_score, form_score, vo2max, threshold_pace, discipline,
                  weekly_distance, acute_load_ratio, created_at, updated_at
           FROM user_metrics WHERE user_id = $1 LIMIT 1`,
          [userId]
        ),
      },
      {
        key: 'trainingPlans',
        promise: db.query(
          `SELECT id, target_event, event_date, plan_data, is_active, created_at, updated_at
           FROM training_plans WHERE user_id = $1 ORDER BY created_at DESC LIMIT 100`,
          [userId]
        ),
      },
      {
        key: 'chatSessions',
        promise: db.query(
          `SELECT id, title, created_at, updated_at
           FROM chat_sessions WHERE user_id = $1 ORDER BY updated_at DESC LIMIT 100`,
          [userId]
        ),
      },
      {
        key: 'achievements',
        promise: db.query(
          `SELECT id, badge_id, unlocked_at, metadata
           FROM user_achievements WHERE user_id = $1 ORDER BY unlocked_at DESC LIMIT 200`,
          [userId]
        ),
      },
      {
        key: 'socialActivities',
        promise: db.query(
          `SELECT id, title, activity_type, distance_km, duration_seconds, created_at
           FROM social_feed_activities WHERE user_id = $1 ORDER BY created_at DESC LIMIT 500`,
          [userId]
        ),
      },
      {
        key: 'liveBeacons',
        promise: db.query(
          `SELECT token, athlete_name, activity_type, distance_km, elapsed_seconds,
                  is_active, expires_at, updated_at
           FROM live_beacons WHERE user_id = $1 ORDER BY updated_at DESC LIMIT 100`,
          [userId]
        ),
      },
      {
        key: 'chatMessages',
        promise: db.query(
          `SELECT cm.id, cm.session_id, cm.sender, cm.message, cm.created_at
           FROM chat_messages cm
           INNER JOIN chat_sessions cs ON cs.id = cm.session_id
           WHERE cs.user_id = $1
           ORDER BY cm.created_at DESC LIMIT 2000`,
          [userId]
        ),
      },
      {
        key: 'socialComments',
        promise: db.query(
          `SELECT id, activity_id, author_name, body, created_at
           FROM social_feed_comments WHERE user_id = $1 ORDER BY created_at DESC LIMIT 500`,
          [userId]
        ),
      },
      {
        key: 'socialKudos',
        promise: db.query(
          `SELECT activity_id, created_at
           FROM social_feed_kudos WHERE user_id = $1 ORDER BY created_at DESC LIMIT 500`,
          [userId]
        ),
      },
      {
        key: 'featureUsage',
        promise: db.query(
          `SELECT id, feature_name, accessed_at
           FROM feature_usage WHERE user_id = $1 ORDER BY accessed_at DESC LIMIT 500`,
          [userId]
        ),
      },
      {
        key: 'auditLogs',
        promise: db.query(
          `SELECT id, action, ip_address, details, created_at
           FROM audit_logs WHERE user_id = $1 ORDER BY created_at DESC LIMIT 500`,
          [userId]
        ),
      },
    ];

    const settled = await Promise.allSettled(sections.map((s) => s.promise));
    const exportPayload = {
      exportedAt: new Date().toISOString(),
    };
    const partialErrors = [];

    for (let i = 0; i < sections.length; i++) {
      const { key, isObject } = sections[i];
      const result = settled[i];
      if (result.status === 'fulfilled') {
        const rows = result.value?.rows || [];
        exportPayload[key] = isObject ? (rows[0] ?? null) : rows;
      } else {
        const errCode = result.reason?.code;
        if (errCode !== '42P01') {
          partialErrors.push(key);
          console.error(
            `[GDPR] Export section ${key} failed for user`,
            userId,
            result.reason?.message || errCode
          );
        }
        exportPayload[key] = isObject ? null : [];
      }
    }

    if (partialErrors.includes('profile')) {
      return res.status(500).json({ error: 'Data export failed. Please contact support.' });
    }

    if (partialErrors.length > 0) {
      exportPayload.partialErrors = partialErrors;
    }

    res.setHeader(
      'Content-Disposition',
      `attachment; filename="runcyra-data-export-${userId}.json"`
    );
    res.json(exportPayload);
  } catch (err) {
    console.error('[GDPR] Export failed for user', userId, err.message);
    res.status(500).json({ error: 'Data export failed. Please contact support.' });
  }
});

module.exports = router;

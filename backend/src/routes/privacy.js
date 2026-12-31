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
const { invalidateUserSubscriptionCache } = require('../middleware/subscriptionGuard');
const { invalidateAthleteStoryCache } = require('../controllers/aiController');
const { invalidateUserGamificationCache } = require('../controllers/gamificationController');

const EXPORT_QUERY_CONCURRENCY = 2;

const NON_FK_ERASURE_QUERIES = [
  { table: 'live_beacons', sql: 'DELETE FROM live_beacons WHERE user_id = $1' },
  { table: 'social_feed_comments', sql: 'DELETE FROM social_feed_comments WHERE user_id = $1' },
  { table: 'social_feed_kudos', sql: 'DELETE FROM social_feed_kudos WHERE user_id = $1' },
  { table: 'social_feed_activities', sql: 'DELETE FROM social_feed_activities WHERE user_id = $1' },
  { table: 'feature_usage', sql: 'DELETE FROM feature_usage WHERE user_id = $1' },
  { table: 'audit_logs', sql: 'DELETE FROM audit_logs WHERE user_id = $1' },
];
const NON_FK_ERASURE_TABLE_NAMES = NON_FK_ERASURE_QUERIES.map((q) => q.table);

async function runWithBoundedConcurrency(tasks, concurrency) {
  const results = new Array(tasks.length);
  let nextIndex = 0;

  async function worker() {
    while (nextIndex < tasks.length) {
      const idx = nextIndex++;
      try {
        const value = await tasks[idx]();
        results[idx] = { status: 'fulfilled', value };
      } catch (reason) {
        results[idx] = { status: 'rejected', reason };
      }
    }
  }

  const workerCount = Math.min(Math.max(concurrency, 1), tasks.length);
  await Promise.all(Array.from({ length: workerCount }, () => worker()));
  return results;
}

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
    // Check which non-FK tables exist in one round trip so erasure never needs SAVEPOINTs.
    // All 15 FK-referenced tables cascade automatically from DELETE FROM users WHERE id = $1
    // (and live_beacon_cheers cascades from live_beacons).
    let queriesToRun = NON_FK_ERASURE_QUERIES;
    try {
      const existingRes = await runner.query(
        'SELECT tablename FROM pg_tables WHERE schemaname = $1 AND tablename = ANY($2::text[])',
        ['public', NON_FK_ERASURE_TABLE_NAMES]
      );
      const existingRows = Array.isArray(existingRes?.rows) ? existingRes.rows : [];
      if (existingRows.length > 0) {
        const existingSet = new Set(existingRows.map((row) => row.tablename));
        queriesToRun = NON_FK_ERASURE_QUERIES.filter((q) => existingSet.has(q.table));
      }
    } catch (metaErr) {
      // Fall back to executing the full non-FK delete list when catalog check fails
    }

    for (let i = 0; i < queriesToRun.length; i++) {
      try {
        await runner.query(queriesToRun[i].sql, [userId]);
      } catch (tableErr) {
        if (!inTx && tableErr && tableErr.code === '42P01') {
          continue;
        }
        throw tableErr;
      }
    }

    await runner.query('DELETE FROM users WHERE id = $1', [userId]);

    if (inTx) {
      await client.query('COMMIT');
      inTx = false;
    }

    // Invalidate any cached subscription tier / profile / AI story / gamification entry immediately on erasure
    invalidateUserSubscriptionCache(userId);
    try {
      invalidateAthleteStoryCache(userId);
    } catch (storyCacheErr) {
      console.error(
        '[GDPR] AI story cache invalidation warning for user',
        userId,
        storyCacheErr.message
      );
    }
    try {
      await invalidateUserGamificationCache(userId);
    } catch (gamCacheErr) {
      console.error(
        '[GDPR] Gamification cache invalidation warning for user',
        userId,
        gamCacheErr.message
      );
    }

    // Revoke all JWTs for this user + blacklist the specific current bearer token concurrently
    try {
      const revocationTasks = [TokenService.revokeAllUserTokens(userId, db)];
      const authHeader = req.headers.authorization;
      if (authHeader && authHeader.startsWith('Bearer ')) {
        const token = authHeader.substring(7);
        revocationTasks.push(TokenService.blacklistToken(token, db));
      }
      await Promise.all(revocationTasks);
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
        run: () =>
          db.query('SELECT id, email, created_at FROM users WHERE id = $1 LIMIT 1', [userId]),
      },
      {
        key: 'activities',
        run: () =>
          db.query(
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
        run: () =>
          db.query(
            `SELECT id, date, meal_type, calories, carbs, protein, fat, fiber, sodium, hydration, meal_time, created_at
             FROM nutrition_logs WHERE user_id = $1 ORDER BY date DESC, created_at DESC LIMIT 500`,
            [userId]
          ),
      },
      {
        key: 'nutritionAnalysis',
        run: () =>
          db.query(
            `SELECT id, date, calorie_balance, calorie_needs, calorie_deficit, macro_balance,
                    hydration_status, nutrition_score, under_fueling_risk, feedback,
                    recommendations, warnings, created_at
             FROM nutrition_analysis WHERE user_id = $1 ORDER BY date DESC LIMIT 500`,
            [userId]
          ),
      },
      {
        key: 'healthSnapshots',
        run: () =>
          db.query(
            `SELECT id, snapshot_date, resting_hr, hrv_rmssd, sleep_hours, recovery_score, created_at
             FROM health_snapshots WHERE user_id = $1 ORDER BY snapshot_date DESC LIMIT 500`,
            [userId]
          ),
      },
      {
        key: 'userMetrics',
        isObject: true,
        run: () =>
          db.query(
            `SELECT id, fatigue_score, form_score, vo2max, threshold_pace, discipline,
                    weekly_distance, acute_load_ratio, created_at, updated_at
             FROM user_metrics WHERE user_id = $1 LIMIT 1`,
            [userId]
          ),
      },
      {
        key: 'trainingPlans',
        run: () =>
          db.query(
            `SELECT id, target_event, event_date, plan_data, is_active, created_at, updated_at
             FROM training_plans WHERE user_id = $1 ORDER BY created_at DESC LIMIT 100`,
            [userId]
          ),
      },
      {
        key: 'chatSessions',
        run: () =>
          db.query(
            `SELECT id, title, created_at, updated_at
             FROM chat_sessions WHERE user_id = $1 ORDER BY updated_at DESC LIMIT 100`,
            [userId]
          ),
      },
      {
        key: 'achievements',
        run: () =>
          db.query(
            `SELECT id, badge_id, unlocked_at, metadata
             FROM user_achievements WHERE user_id = $1 ORDER BY unlocked_at DESC LIMIT 200`,
            [userId]
          ),
      },
      {
        key: 'socialActivities',
        run: () =>
          db.query(
            `SELECT id, title, activity_type, distance_km, duration_seconds, created_at
             FROM social_feed_activities WHERE user_id = $1 ORDER BY created_at DESC LIMIT 500`,
            [userId]
          ),
      },
      {
        key: 'liveBeacons',
        run: () =>
          db.query(
            `SELECT token, athlete_name, activity_type, distance_km, elapsed_seconds,
                    is_active, expires_at, updated_at
             FROM live_beacons WHERE user_id = $1 ORDER BY updated_at DESC LIMIT 100`,
            [userId]
          ),
      },
      {
        key: 'chatMessages',
        run: () =>
          db.query(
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
        run: () =>
          db.query(
            `SELECT id, activity_id, author_name, body, created_at
             FROM social_feed_comments WHERE user_id = $1 ORDER BY created_at DESC LIMIT 500`,
            [userId]
          ),
      },
      {
        key: 'socialKudos',
        run: () =>
          db.query(
            `SELECT activity_id, created_at
             FROM social_feed_kudos WHERE user_id = $1 ORDER BY created_at DESC LIMIT 500`,
            [userId]
          ),
      },
      {
        key: 'featureUsage',
        run: () =>
          db.query(
            `SELECT id, feature_name, accessed_at
             FROM feature_usage WHERE user_id = $1 ORDER BY accessed_at DESC LIMIT 500`,
            [userId]
          ),
      },
      {
        key: 'auditLogs',
        run: () =>
          db.query(
            `SELECT id, action, ip_address, details, created_at
             FROM audit_logs WHERE user_id = $1 ORDER BY created_at DESC LIMIT 500`,
            [userId]
          ),
      },
    ];

    const settled = await runWithBoundedConcurrency(
      sections.map((s) => s.run),
      EXPORT_QUERY_CONCURRENCY
    );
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

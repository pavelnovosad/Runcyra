/**
 * Scheduled Jobs for Analytics and Maintenance
 */

const SportsScienceModels = require('../services/ai/sportsScienceModels');
const { invalidateAthleteStoryCache } = require('../controllers/aiController');

/**
 * Daily analytics job - runs at midnight
 * Calculates fatigue scores and form trends using set-based O(1) SQL queries.
 */
const dailyAnalyticsJob = async (pool) => {
  try {
    console.log('[CRON] Running daily analytics job...');

    const aggResult = await pool.query(`
      WITH active_users AS (
        SELECT id FROM users WHERE is_active = true LIMIT 1000
      )
      SELECT
        u.id AS user_id,
        COALESCE(
          ARRAY_AGG(a.training_load ORDER BY a.start_date DESC)
            FILTER (WHERE a.start_date > NOW() - INTERVAL '28 days'),
          ARRAY[]::numeric[]
        ) AS loads_28,
        COALESCE(
          ARRAY_AGG(a.training_load ORDER BY a.start_date DESC)
            FILTER (WHERE a.start_date > NOW() - INTERVAL '7 days'),
          ARRAY[]::numeric[]
        ) AS loads_7,
        COUNT(a.id) FILTER (WHERE a.start_date > NOW() - INTERVAL '30 days')::int AS count_30,
        COALESCE(
          SUM(a.training_load) FILTER (WHERE a.start_date > NOW() - INTERVAL '30 days'),
          0
        )::float AS load_30,
        COALESCE(
          SUM(a.training_load)
            FILTER (WHERE a.start_date BETWEEN NOW() - INTERVAL '60 days' AND NOW() - INTERVAL '30 days'),
          0
        )::float AS load_prev_30,
        COUNT(DISTINCT DATE(a.start_date))
          FILTER (WHERE a.start_date > NOW() - INTERVAL '28 days')::int AS active_days_28
      FROM active_users u
      LEFT JOIN activities a
        ON a.user_id = u.id
        AND a.start_date > NOW() - INTERVAL '60 days'
      GROUP BY u.id
    `);

    const rows = aggResult?.rows || [];
    if (rows.length > 0) {
      const userIds = [];
      const fatigueScores = [];
      const formScores = [];

      for (const row of rows) {
        const loads28 = Array.isArray(row.loads_28) ? row.loads_28.map((v) => Number(v) || 0) : [];
        const loads7 = Array.isArray(row.loads_7) ? row.loads_7.map((v) => Number(v) || 0) : [];
        const fatigue = SportsScienceModels.calculateFatigueScore(loads7, loads28);

        const count30 = Number(row.count_30) || 0;
        const load30 = Number(row.load_30) || 0;
        const loadPrev30 = Number(row.load_prev_30) || 0;
        const fitnessTrend =
          count30 < 3 ? 0 : loadPrev30 === 0 ? 2 : ((load30 - loadPrev30) / loadPrev30) * 10;
        const consistency = Math.min(1, (Number(row.active_days_28) || 0) / 20);

        const formData = SportsScienceModels.calculateFormScore({
          fitnessTrend,
          recoveryScore: 65,
          vo2maxTrend: 0,
          consistency,
          fatiguePenalty: fatigue - 50,
        });

        userIds.push(row.user_id);
        fatigueScores.push(fatigue);
        formScores.push(formData.score);
      }

      await pool.query(
        `
        UPDATE user_metrics
        SET fatigue_score = data.fatigue,
            form_score = data.form,
            updated_at = NOW()
        FROM (
          SELECT * FROM UNNEST($1::uuid[], $2::numeric[], $3::numeric[])
        ) AS data(user_id, fatigue, form)
        WHERE user_metrics.user_id = data.user_id
      `,
        [userIds, fatigueScores, formScores]
      );
      for (const uid of userIds) {
        invalidateAthleteStoryCache(uid);
      }
    }

    await pool.query("DELETE FROM system_alerts WHERE created_at < NOW() - INTERVAL '30 days'");
    await pool.query(
      'DELETE FROM public.live_beacons WHERE is_active = false OR expires_at <= NOW()'
    );

    console.log(`[CRON] Daily analytics complete for ${rows.length} users`);
  } catch (error) {
    console.error('[CRON] Daily analytics job failed:', error);
  }
};

/**
 * Weekly leaderboard sync job (single set-based query across all disciplines)
 */
const weeklyLeaderboardSync = async (pool) => {
  try {
    console.log('[CRON] Syncing weekly leaderboards...');
    const disciplines = ['running', 'cycling', 'swimming'];

    await pool.query(
      `
      WITH ranked_users AS (
        SELECT
          user_id,
          discipline,
          weekly_distance,
          ROW_NUMBER() OVER (PARTITION BY discipline ORDER BY weekly_distance DESC) as rank
        FROM user_metrics
        WHERE discipline = ANY($1::text[])
        AND updated_at > NOW() - INTERVAL '7 days'
      )
      UPDATE leaderboard
      SET rank = ranked_users.rank,
          updated_at = NOW()
      FROM ranked_users
      WHERE leaderboard.user_id = ranked_users.user_id
      AND leaderboard.discipline = ranked_users.discipline
    `,
      [disciplines]
    );

    console.log('[CRON] Leaderboard sync complete');
  } catch (error) {
    console.error('[CRON] Leaderboard sync failed:', error);
  }
};

/**
 * Overtraining detection job - runs every 6 hours (bounded single-query insert)
 */
const overtrainingDetectionJob = async (pool) => {
  try {
    console.log('[CRON] Running overtraining detection...');

    const flagged = await pool.query(`
      INSERT INTO notifications (user_id, type, title, body, priority, created_at)
      SELECT
        user_id,
        'overtraining_warning',
        'Overtraining Warning',
        'Your training load has been increasing rapidly. Consider taking a recovery day.',
        'high',
        NOW()
      FROM user_metrics
      WHERE acute_load_ratio > 1.5
      AND fatigue_score > 70
      AND updated_at > NOW() - INTERVAL '6 hours'
      LIMIT 500
      RETURNING user_id
    `);

    const count = flagged?.rows?.length || 0;
    console.log(`[CRON] Overtraining check complete. ${count} users flagged.`);
  } catch (error) {
    console.error('[CRON] Overtraining detection failed:', error);
  }
};

/**
 * Nightly gamification streak expiry sweep - single O(1) set-based SQL update.
 */
const gamificationStreakSweepJob = async (pool) => {
  try {
    console.log('[CRON] Running gamification streak expiry sweep...');
    await pool.query(
      `UPDATE user_gamification_summary
       SET current_streak = 0,
           updated_at = NOW()
       WHERE current_streak > 0
         AND (last_activity_date IS NULL OR last_activity_date < CURRENT_DATE - INTERVAL '1 day')`
    );
    console.log('[CRON] Gamification streak expiry sweep complete.');
  } catch (error) {
    if (error?.code !== '42P01') {
      console.error('[CRON] Gamification streak expiry sweep failed:', error);
    }
  }
};

/**
 * Initialize cron schedule using node-cron
 */
const initCronJobs = (pool) => {
  if (global.cronJobsInitialized) {
    return global.cronJobs;
  }

  const cron = require('node-cron');
  const { runStabilityAudit } = require('./stabilityAudit');

  console.log('[CRON] Scheduler initialized');
  console.log('[CRON] Jobs scheduled:');
  console.log('  - Daily analytics: 00:00');
  console.log('  - Gamification streak sweep: 00:05');
  console.log('  - Leaderboard sync: Sunday 00:00');
  console.log('  - Overtraining check: Every 6 hours');
  console.log('  - Weekly stability audit: Sunday 01:00');

  const jobs = {
    dailyAnalytics: {
      schedule: '0 0 * * *',
      handler: () => dailyAnalyticsJob(pool),
    },
    gamificationStreakSweep: {
      schedule: '5 0 * * *',
      handler: () => gamificationStreakSweepJob(pool),
    },
    weeklyLeaderboard: {
      schedule: '0 0 * * 0',
      handler: () => weeklyLeaderboardSync(pool),
    },
    overtrainingCheck: {
      schedule: '0 */6 * * *',
      handler: () => overtrainingDetectionJob(pool),
    },
    stabilityAudit: {
      schedule: '0 1 * * 0',
      handler: () => {
        console.log('[CRON] Starting weekly stability audit...');
        return runStabilityAudit().catch((err) =>
          console.error('[CRON] Stability audit failed:', err)
        );
      },
    },
  };

  // Only register node-cron schedules if not in test mode to avoid open handles hanging test suite exit
  if (process.env.NODE_ENV !== 'test') {
    jobs.dailyAnalytics.task = cron.schedule(
      jobs.dailyAnalytics.schedule,
      jobs.dailyAnalytics.handler
    );
    jobs.gamificationStreakSweep.task = cron.schedule(
      jobs.gamificationStreakSweep.schedule,
      jobs.gamificationStreakSweep.handler
    );
    jobs.weeklyLeaderboard.task = cron.schedule(
      jobs.weeklyLeaderboard.schedule,
      jobs.weeklyLeaderboard.handler
    );
    jobs.overtrainingCheck.task = cron.schedule(
      jobs.overtrainingCheck.schedule,
      jobs.overtrainingCheck.handler
    );
    jobs.stabilityAudit.task = cron.schedule(
      jobs.stabilityAudit.schedule,
      jobs.stabilityAudit.handler
    );
  } else {
    console.log('[CRON] Skipping background node-cron scheduling in test mode.');
  }

  global.cronJobsInitialized = true;
  global.cronJobs = jobs;

  return jobs;
};

module.exports = {
  initCronJobs,
  dailyAnalyticsJob,
  weeklyLeaderboardSync,
  overtrainingDetectionJob,
  gamificationStreakSweepJob,
};

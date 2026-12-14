/**
 * Scheduled Jobs for Analytics and Maintenance
 */

const SportsScienceModels = require('../services/ai/sportsScienceModels');

/**
 * Daily analytics job - runs at midnight
 * Calculates fatigue scores, form trends, updates projections
 */
const dailyAnalyticsJob = async (pool) => {
  try {
    console.log('[CRON] Running daily analytics job...');

    // Get bounded batch of active users
    const users = await pool.query('SELECT id FROM users WHERE is_active = true LIMIT 1000');

    const sevenDaysAgoMs = Date.now() - 7 * 24 * 60 * 60 * 1000;

    for (const user of users.rows) {
      // Fetch 28-day loads once and derive 7-day loads in memory (eliminates duplicate activities scan)
      const twentyEightDayLoads = await pool.query(
        `
        SELECT training_load, start_date FROM activities
        WHERE user_id = $1
        AND start_date > NOW() - INTERVAL '28 days'
        ORDER BY start_date DESC
        LIMIT 500
      `,
        [user.id]
      );

      const loads28 = twentyEightDayLoads.rows.map((r) => r.training_load || 0);
      const loads7 = twentyEightDayLoads.rows
        .filter((r) => r.start_date && new Date(r.start_date).getTime() >= sevenDaysAgoMs)
        .map((r) => r.training_load || 0);

      // Calculate fatigue
      const fatigue = SportsScienceModels.calculateFatigueScore(loads7, loads28);

      // Run independent trend queries in parallel instead of sequentially
      const [fitnessTrend, vo2maxTrend, consistency] = await Promise.all([
        calculateFitnessTrend(pool, user.id),
        calculateVO2maxTrend(pool, user.id),
        calculateConsistency(pool, user.id),
      ]);

      // Calculate form score
      const formData = SportsScienceModels.calculateFormScore({
        fitnessTrend,
        recoveryScore: 65,
        vo2maxTrend,
        consistency,
        fatiguePenalty: fatigue - 50,
      });

      // Update user metrics
      await pool.query(
        `
        UPDATE user_metrics
        SET fatigue_score = $1,
            form_score = $2,
            updated_at = NOW()
        WHERE user_id = $3
      `,
        [fatigue, formData.score, user.id]
      );

      // Check for achievement unlocks
      await checkAndUnlockAchievements(pool, user.id);
    }

    console.log(`[CRON] Daily analytics complete for ${users.rows.length} users`);
  } catch (error) {
    console.error('[CRON] Daily analytics job failed:', error);
  }
};

/**
 * Weekly leaderboard sync job
 */
const weeklyLeaderboardSync = async (pool) => {
  try {
    console.log('[CRON] Syncing weekly leaderboards...');

    // Update all discipline leaderboards
    const disciplines = ['running', 'cycling', 'swimming'];

    for (const discipline of disciplines) {
      await pool.query(
        `
        WITH ranked_users AS (
          SELECT
            user_id,
            weekly_distance,
            ROW_NUMBER() OVER (ORDER BY weekly_distance DESC) as rank
          FROM user_metrics
          WHERE discipline = $1
          AND updated_at > NOW() - INTERVAL '7 days'
        )
        UPDATE leaderboard
        SET rank = ranked_users.rank,
            updated_at = NOW()
        FROM ranked_users
        WHERE leaderboard.user_id = ranked_users.user_id
        AND leaderboard.discipline = $1
      `,
        [discipline]
      );
    }

    console.log('[CRON] Leaderboard sync complete');
  } catch (error) {
    console.error('[CRON] Leaderboard sync failed:', error);
  }
};

/**
 * Overtraining detection job - runs every 6 hours
 */
const overtrainingDetectionJob = async (pool) => {
  try {
    console.log('[CRON] Running overtraining detection...');

    // Find users with dangerous fatigue trends
    const atRisk = await pool.query(`
      SELECT user_id, fatigue_score, form_score, acute_load_ratio
      FROM user_metrics
      WHERE acute_load_ratio > 1.5
      AND fatigue_score > 70
      AND updated_at > NOW() - INTERVAL '6 hours'
    `);

    for (const user of atRisk.rows) {
      // Create notification for high-risk users
      await pool.query(
        `
        INSERT INTO notifications (user_id, type, title, body, priority, created_at)
        VALUES ($1, 'overtraining_warning', 'Overtraining Warning',
                'Your training load has been increasing rapidly. Consider taking a recovery day.',
                'high', NOW())
      `,
        [user.user_id]
      );
    }

    console.log(`[CRON] Overtraining check complete. ${atRisk.rows.length} users flagged.`);
  } catch (error) {
    console.error('[CRON] Overtraining detection failed:', error);
  }
};

/**
 * Calculate fitness trend over last 30 days
 */
async function calculateFitnessTrend(pool, userId) {
  try {
    const result = await pool.query(
      `
      SELECT
        COUNT(*) as total_activities,
        SUM(training_load) as total_load
      FROM activities
      WHERE user_id = $1
      AND start_date > NOW() - INTERVAL '30 days'
    `,
      [userId]
    );

    const data = result.rows[0];
    if (!data.total_activities || data.total_activities < 3) return 0;

    // Compare to previous 30 days
    const prevResult = await pool.query(
      `
      SELECT SUM(training_load) as prev_load
      FROM activities
      WHERE user_id = $1
      AND start_date BETWEEN NOW() - INTERVAL '60 days' AND NOW() - INTERVAL '30 days'
    `,
      [userId]
    );

    const currentLoad = data.total_load || 0;
    const prevLoad = prevResult.rows[0]?.prev_load || 0;

    if (prevLoad === 0) return 2;

    return ((currentLoad - prevLoad) / prevLoad) * 10;
  } catch {
    return 0;
  }
}

/**
 * Calculate VO2max trend
 */
async function calculateVO2maxTrend(pool, userId) {
  try {
    const result = await pool.query(
      `
      SELECT vo2max FROM user_metrics
      WHERE user_id = $1
      ORDER BY updated_at DESC
      LIMIT 30
    `,
      [userId]
    );

    if (result.rows.length < 2) return 0;

    const recent = result.rows.slice(0, 7).reduce((a, r) => a + r.vo2max, 0) / 7;
    const older = result.rows.slice(-7).reduce((a, r) => a + r.vo2max, 0) / 7;

    return recent - older;
  } catch {
    return 0;
  }
}

/**
 * Calculate training consistency
 */
async function calculateConsistency(pool, userId) {
  try {
    const result = await pool.query(
      `
      SELECT COUNT(DISTINCT DATE(start_date)) as active_days
      FROM activities
      WHERE user_id = $1
      AND start_date > NOW() - INTERVAL '28 days'
    `,
      [userId]
    );

    const activeDays = result.rows[0]?.active_days || 0;
    return Math.min(1, activeDays / 20); // 20 active days = 100% consistency
  } catch {
    return 0.5;
  }
}

/**
 * Check and unlock achievements
 */
async function checkAndUnlockAchievements(pool, userId) {
  // This would check current stats against achievement criteria
  // and insert any newly unlocked achievements
  console.log(`[CRON] Checking achievements for user ${userId}`);
}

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
  console.log('  - Leaderboard sync: Sunday 00:00');
  console.log('  - Overtraining check: Every 6 hours');
  console.log('  - Weekly stability audit: Sunday 01:00');

  const jobs = {
    dailyAnalytics: {
      schedule: '0 0 * * *',
      handler: () => dailyAnalyticsJob(pool),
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
};

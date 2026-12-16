/**
 * Gamification Controller
 */

const crypto = require('crypto');
const GamificationService = require('../services/gamification/gamificationService');
const CompetitionEngine = require('../services/competition/competitionEngine');
const MonetizationService = require('../services/monetization/monetizationService');
const { resolveUserSubscriptionTier } = require('../middleware/subscriptionGuard');
const { handleDBError } = require('../utils/dbErrorHandler');

const handleGamificationError = (res, error, context) => {
  console.error(`[Gamification] ${context} failed:`, error?.message || error);
  return res.status(500).json({ error: 'Internal server error' });
};

const LEADERBOARD_CACHE_TTL_MS = 60 * 1000;
const PROFILE_CACHE_TTL_MS = 30 * 1000;
const PROFILE_CACHE_MAX_ENTRIES = 500;

let leaderboardCache = { entries: null, lastUpdated: null, expiresAt: 0 };
let leaderboardInFlight = null;
const profileCache = new Map();

/**
 * Get user profile with gamification
 * GET /api/gamification/profile
 */
const getProfile = async (req, res) => {
  const { userId } = req.params;
  try {
    const cachedProfile = profileCache.get(userId);
    if (cachedProfile && Date.now() < cachedProfile.expiresAt) {
      return res.json(cachedProfile.payload);
    }

    const pool = req.app?.get?.('db') || require('../config/database').pool;

    // 1. Aggregate user activity stats in SQL instead of fetching up to 1,000 raw rows
    const statsResult = await pool.query(
      `
      SELECT
        COUNT(*)::int AS total_runs,
        COALESCE(SUM(distance), 0)::float AS total_distance_meters,
        COALESCE(MAX(distance), 0)::float AS farthest_run,
        MIN(moving_time) FILTER (WHERE distance >= 5000) AS best_5k_seconds,
        MIN(moving_time) FILTER (WHERE distance >= 42195) AS best_marathon_seconds,
        COALESCE(SUM(distance) FILTER (WHERE start_date >= NOW() - INTERVAL '7 days'), 0)::float AS weekly_volume_meters,
        COALESCE(
          ARRAY_AGG(DISTINCT DATE(start_date) ORDER BY DATE(start_date) ASC)
            FILTER (WHERE start_date >= NOW() - INTERVAL '365 days'),
          ARRAY[]::date[]
        ) AS activity_dates
      FROM activities
      WHERE user_id = $1
    `,
      [userId]
    );

    const row = statsResult.rows[0] || {};
    const totalRuns = Number(row.total_runs) || 0;
    const totalDistanceMeters = Number(row.total_distance_meters) || 0;
    const totalDistance = Math.round(totalDistanceMeters / 10) / 100; // in km
    const farthestRun = Number(row.farthest_run) || 0;
    const activityDates = Array.isArray(row.activity_dates) ? row.activity_dates : [];

    // Calculate streaks
    const streak = GamificationService.calculateStreaks(activityDates);

    const times = {
      fiveK: row.best_5k_seconds != null ? Number(row.best_5k_seconds) : null,
      marathon: row.best_marathon_seconds != null ? Number(row.best_marathon_seconds) : null,
    };

    const distances = {
      marathon: farthestRun,
      halfMarathon: farthestRun >= 21097 ? farthestRun : 0,
    };

    const weeklyVolumeMeters = Number(row.weekly_volume_meters) || 0;
    const weeklyVolume = Math.round(weeklyVolumeMeters / 10) / 100; // in km

    // Construct stats for achievement check
    const athleteStats = {
      totalRuns,
      longestStreak: streak.longestStreak,
      currentStreak: streak.currentStreak,
      distances,
      times,
      weeklyVolume,
      unlockedAchievements: [],
    };

    // Run checkAchievements to see what they have unlocked
    const achievementCheck = GamificationService.checkAchievements(athleteStats);

    // Give 50 XP per run + achievement XP
    const baseXP = totalRuns * 50;
    const totalXP = baseXP + achievementCheck.totalXP;

    const unlockedAchievementIds = achievementCheck.newAchievements.map((a) => a.id);
    athleteStats.unlockedAchievements = unlockedAchievementIds;
    athleteStats.totalXP = totalXP;

    const level = GamificationService.calculateLevel(totalXP);
    const progress = GamificationService.getProgressToNextAchievements({
      ...athleteStats,
      farthestRun,
    });

    const payload = {
      userId,
      level,
      streak,
      achievements: unlockedAchievementIds,
      progressToNext: progress,
      stats: {
        totalRuns,
        currentStreak: streak.currentStreak,
        longestStreak: streak.longestStreak,
        totalDistance,
        totalXP,
        unlockedAchievements: unlockedAchievementIds,
      },
    };

    if (profileCache.size >= PROFILE_CACHE_MAX_ENTRIES) {
      const oldestKey = profileCache.keys().next().value;
      if (oldestKey !== undefined) profileCache.delete(oldestKey);
    }
    profileCache.set(userId, {
      payload,
      expiresAt: Date.now() + PROFILE_CACHE_TTL_MS,
    });

    res.json(payload);
  } catch (error) {
    const fallback = {
      userId,
      level: {
        level: 1,
        totalXP: 0,
        xpForCurrentLevel: 0,
        xpForNextLevel: 1000,
        progressPercent: 0,
      },
      streak: {
        currentStreak: 0,
        longestStreak: 0,
        lastActivity: null,
        streakActive: false,
        streakWarning: false,
      },
      achievements: [],
      progressToNext: [],
      stats: {
        totalRuns: 0,
        currentStreak: 0,
        longestStreak: 0,
        totalDistance: 0,
        totalXP: 0,
        unlockedAchievements: [],
      },
    };
    return handleDBError(
      res,
      error,
      fallback,
      'Gamification profile service is temporarily degraded due to database connection or query issues.'
    );
  }
};

const _opaqueLeaderboardRef = (userId) => {
  const hmacKey =
    process.env.JWT_SECRET || process.env.TOKEN_ENCRYPTION_KEY || 'runcyra-leaderboard-anon';
  return crypto.createHmac('sha256', hmacKey).update(String(userId)).digest('hex').slice(0, 16);
};

/**
 * Global leaderboard contract (authenticated, anonymized userRef + rank)
 * GET /api/gamification/leaderboard
 */
const getGlobalLeaderboard = async (req, res) => {
  try {
    const callerRef = req.userId ? _opaqueLeaderboardRef(req.userId) : null;
    if (leaderboardCache.entries && Date.now() < leaderboardCache.expiresAt) {
      const cached = leaderboardCache.entries;
      return res.json({
        hasRemoteData: true,
        isCached: true,
        status: 'synced',
        seasonLabel: 'Season 1',
        message: 'Leaderboard served from 60s cache.',
        lastUpdated: leaderboardCache.lastUpdated,
        windowRadius: 100,
        currentUser: (callerRef && cached.find((u) => u.userRef === callerRef)) || {},
        top200: cached.slice(0, 200),
        aroundUser: cached,
      });
    }

    const pool = req.app?.get?.('db') || require('../config/database').pool;

    if (!leaderboardInFlight) {
      leaderboardInFlight = (async () => {
        const result = await pool.query(`
          WITH top_totals AS (
            SELECT
              user_id,
              COUNT(*)::int AS total_runs,
              COALESCE(SUM(distance), 0)::float AS total_distance,
              COALESCE(MAX(distance), 0)::float AS farthest_run
            FROM activities
            GROUP BY user_id
            ORDER BY total_distance DESC, total_runs DESC
            LIMIT 200
          ),
          recent_dates AS (
            SELECT
              a.user_id,
              ARRAY_AGG(DISTINCT DATE(a.start_date) ORDER BY DATE(a.start_date) DESC) AS activity_dates
            FROM activities a
            INNER JOIN top_totals t ON t.user_id = a.user_id
            WHERE a.start_date >= NOW() - INTERVAL '90 days'
            GROUP BY a.user_id
          )
          SELECT
            t.user_id,
            t.total_runs,
            t.total_distance,
            t.farthest_run,
            COALESCE(r.activity_dates, ARRAY[]::date[]) AS activity_dates
          FROM top_totals t
          LEFT JOIN recent_dates r ON r.user_id = t.user_id
          ORDER BY t.total_distance DESC, t.total_runs DESC
        `);

        const entries = result.rows.map((row) => {
          const activityDates = Array.isArray(row.activity_dates) ? row.activity_dates : [];
          const streak = GamificationService.calculateStreaks(activityDates);

          const statsForAchievements = {
            totalRuns: row.total_runs,
            longestStreak: streak.longestStreak,
            currentStreak: streak.currentStreak,
            distances: { marathon: row.farthest_run },
            unlockedAchievements: [],
          };

          const achievementCheck = GamificationService.checkAchievements(statsForAchievements);
          const totalXP = row.total_runs * 50 + achievementCheck.totalXP;

          return {
            userRef: _opaqueLeaderboardRef(row.user_id),
            username: 'Athlete',
            totalXP,
            level: Math.floor(totalXP / 1000) + 1,
            totalDistance: Math.round(row.total_distance / 10) / 100, // in km
            currentStreak: streak.currentStreak,
          };
        });

        entries.sort((a, b) => b.totalXP - a.totalXP);
        entries.forEach((item, index) => {
          item.rank = index + 1;
          item.username = `Athlete #${item.rank}`;
        });

        const lastUpdated = new Date().toISOString();
        leaderboardCache = {
          entries,
          lastUpdated,
          expiresAt: Date.now() + LEADERBOARD_CACHE_TTL_MS,
        };
        return leaderboardCache;
      })().finally(() => {
        leaderboardInFlight = null;
      });
    }

    const freshCache = await leaderboardInFlight;
    const leaderboard = freshCache.entries;
    const lastUpdated = freshCache.lastUpdated;

    res.json({
      hasRemoteData: true,
      isCached: false,
      status: 'synced',
      seasonLabel: 'Season 1',
      message: 'Leaderboard successfully synced with database.',
      lastUpdated,
      windowRadius: 100,
      currentUser: (callerRef && leaderboard.find((u) => u.userRef === callerRef)) || {},
      top200: leaderboard.slice(0, 200),
      aroundUser: leaderboard,
    });
  } catch (error) {
    const fallback = {
      top200: [],
      aroundUser: [],
    };
    return handleDBError(
      res,
      error,
      fallback,
      'Leaderboard service is temporarily degraded due to database connection or query issues.'
    );
  }
};

/**
 * Check for new achievements
 * POST /api/gamification/check-achievements
 */
const checkAchievements = async (req, res) => {
  try {
    const { athleteStats } = req.body;

    const result = GamificationService.checkAchievements(athleteStats);

    res.json(result);
  } catch (error) {
    return handleGamificationError(res, error, 'checkAchievements');
  }
};

/**
 * Create a challenge
 * POST /api/gamification/challenge
 */
const createChallenge = async (req, res) => {
  try {
    const creatorId = req.userId;
    if (!creatorId) {
      return res.status(401).json({ error: 'Authentication required' });
    }
    const { type, target, duration, participants } = req.body;

    const challenge = CompetitionEngine.createChallenge({
      creatorId,
      type,
      target,
      duration,
      participants,
    });

    res.json(challenge);
  } catch (error) {
    return handleGamificationError(res, error, 'createChallenge');
  }
};

/**
 * Join challenge
 * POST /api/gamification/challenge/join
 */
const joinChallenge = async (req, res) => {
  try {
    const userId = req.userId;
    if (!userId) {
      return res.status(401).json({ error: 'Authentication required' });
    }
    const { challenge } = req.body;

    const updated = CompetitionEngine.joinChallenge(challenge, userId);

    res.json(updated);
  } catch (error) {
    return handleGamificationError(res, error, 'joinChallenge');
  }
};

/**
 * Update challenge progress
 * POST /api/gamification/challenge/progress
 */
const updateChallengeProgress = async (req, res) => {
  try {
    const userId = req.userId;
    if (!userId) {
      return res.status(401).json({ error: 'Authentication required' });
    }
    const { challenge, progress } = req.body;

    const updated = CompetitionEngine.updateProgress(challenge, userId, progress);

    res.json(updated);
  } catch (error) {
    return handleGamificationError(res, error, 'updateChallengeProgress');
  }
};

/**
 * Get challenge leaderboard
 * POST /api/gamification/challenge/leaderboard
 */
const getChallengeLeaderboard = async (req, res) => {
  try {
    const { challenge } = req.body;

    const leaderboard = CompetitionEngine.getLeaderboard(challenge);

    res.json(leaderboard);
  } catch (error) {
    return handleGamificationError(res, error, 'getChallengeLeaderboard');
  }
};

/**
 * Head-to-head comparison
 * POST /api/gamification/head-to-head
 */
const headToHead = async (req, res) => {
  try {
    const { athlete1, athlete2, distance } = req.body;

    const result = CompetitionEngine.calculateHeadToHead({ athlete1, athlete2, distance });

    res.json(result);
  } catch (error) {
    return handleGamificationError(res, error, 'headToHead');
  }
};

/**
 * Generate race predictions
 * POST /api/gamification/race-predictions
 */
const racePredictions = async (req, res) => {
  try {
    const { athleteData, upcomingRaces } = req.body;

    const predictions = CompetitionEngine.generateRacePredictions(athleteData, upcomingRaces);

    res.json(predictions);
  } catch (error) {
    return handleGamificationError(res, error, 'racePredictions');
  }
};

/**
 * Get subscription tiers
 * GET /api/subscription/tiers
 */
const getTiers = async (req, res) => {
  try {
    res.json(MonetizationService.tiers);
  } catch (error) {
    return handleGamificationError(res, error, 'getTiers');
  }
};

/**
 * Check feature access
 * POST /api/subscription/check-access
 */
const checkAccess = async (req, res) => {
  try {
    const { feature } = req.body;
    const tierId = await resolveUserSubscriptionTier(req);

    const access = MonetizationService.checkFeatureAccess(tierId, feature);

    res.json(access);
  } catch (error) {
    return handleGamificationError(res, error, 'checkAccess');
  }
};

/**
 * Get pricing
 * POST /api/subscription/pricing
 */
const getPricing = async (req, res) => {
  try {
    const { tierId, billingCycle } = req.body;

    const pricing = MonetizationService.getPrice(tierId, billingCycle);

    res.json(pricing);
  } catch (error) {
    return handleGamificationError(res, error, 'getPricing');
  }
};

/**
 * Check usage limits
 * POST /api/subscription/usage
 */
const checkUsageLimits = async (req, res) => {
  try {
    const tierId = await resolveUserSubscriptionTier(req);
    const pool = req.app?.get?.('db') || require('../config/database').pool;
    const usageResult = await pool.query(
      `SELECT COUNT(*)::int AS activities_this_month
       FROM activities
       WHERE user_id = $1
         AND start_date >= date_trunc('month', NOW())`,
      [req.userId]
    );
    const serverUsage = {
      activitiesThisMonth: Number(usageResult?.rows?.[0]?.activities_this_month) || 0,
    };

    const limits = MonetizationService.checkUsageLimits(serverUsage, tierId);

    res.json(limits);
  } catch (error) {
    return handleGamificationError(res, error, 'checkUsageLimits');
  }
};

/**
 * Get available upgrades
 * GET /api/subscription/upgrades/:tierId
 */
const getUpgrades = async (req, res) => {
  try {
    const { tierId } = req.params;

    const upgrades = MonetizationService.getAvailableUpgrades(tierId);

    res.json(upgrades);
  } catch (error) {
    return handleGamificationError(res, error, 'getUpgrades');
  }
};

module.exports = {
  getProfile,
  getGlobalLeaderboard,
  checkAchievements,
  createChallenge,
  joinChallenge,
  updateChallengeProgress,
  getChallengeLeaderboard,
  headToHead,
  racePredictions,
  getTiers,
  checkAccess,
  getPricing,
  checkUsageLimits,
  getUpgrades,
};

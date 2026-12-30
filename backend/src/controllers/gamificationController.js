/**
 * Gamification Controller
 */

const crypto = require('crypto');
const GamificationService = require('../services/gamification/gamificationService');
const CompetitionEngine = require('../services/competition/competitionEngine');
const MonetizationService = require('../services/monetization/monetizationService');
const { resolveUserSubscriptionTier } = require('../middleware/subscriptionGuard');
const { forwardDatabaseError } = require('../core/errors/DatabaseErrors');
const redisService = require('../services/redisService');

const handleGamificationError = (res, error, context) => {
  console.error(`[Gamification] ${context} failed:`, error?.message || error);
  return res.status(500).json({ error: 'Internal server error' });
};

const LEADERBOARD_CACHE_TTL_MS = 60 * 1000;
const LEADERBOARD_REDIS_KEY = 'gamification:leaderboard:v1';
const LEADERBOARD_REDIS_TTL_SECONDS = 60;
const PROFILE_CACHE_TTL_MS = 30 * 1000;
const PROFILE_REDIS_TTL_SECONDS = 30;
const PROFILE_CACHE_MAX_ENTRIES = 500;

let leaderboardCache = { entries: null, lastUpdated: null, expiresAt: 0 };
let lastGoodLeaderboard = { entries: null, lastUpdated: null };
let leaderboardInFlight = null;
const profileCache = new Map();

function profileRedisKey(userId) {
  return `gamification:profile:v1:${userId}`;
}

async function readJsonFromRedis(key) {
  if (redisService.isRedisCircuitOpen()) return null;
  const client = redisService.getRedisClient();
  if (!client || !client.isReady) return null;
  try {
    const raw = await redisService.withRedisTimeout(client.get(key), 150);
    redisService.recordRedisSuccess();
    return raw ? JSON.parse(raw) : null;
  } catch (_) {
    redisService.recordRedisFailure();
    return null;
  }
}

async function writeJsonToRedis(key, value, ttlSeconds) {
  if (redisService.isRedisCircuitOpen()) return;
  const client = redisService.getRedisClient();
  if (!client || !client.isReady) return;
  try {
    await redisService.withRedisTimeout(
      client.set(key, JSON.stringify(value), { EX: ttlSeconds }),
      150
    );
    redisService.recordRedisSuccess();
  } catch (_) {
    redisService.recordRedisFailure();
  }
}

async function deleteKeyFromRedis(key) {
  const client = redisService.getRedisClient();
  if (!client || !client.isReady) return;
  try {
    await redisService.withRedisTimeout(client.del(key), 150);
  } catch (_) {
    // Best-effort invalidation
  }
}

function setProfileMemoryCache(userId, payload) {
  if (profileCache.has(userId)) {
    profileCache.delete(userId);
  } else if (profileCache.size >= PROFILE_CACHE_MAX_ENTRIES) {
    const oldestKey = profileCache.keys().next().value;
    if (oldestKey !== undefined) profileCache.delete(oldestKey);
  }
  profileCache.set(userId, {
    payload,
    expiresAt: Date.now() + PROFILE_CACHE_TTL_MS,
  });
}

function computeUserGamificationStats(row) {
  const totalRuns = Number(row?.total_runs) || 0;
  const totalDistanceMeters = Number(row?.total_distance_meters) || 0;
  const totalDistance = Math.round(totalDistanceMeters / 10) / 100; // in km
  const farthestRun = Number(row?.farthest_run) || 0;
  const activityDates = Array.isArray(row?.activity_dates) ? row.activity_dates : [];

  const streak = GamificationService.calculateStreaks(activityDates);

  const times = {
    fiveK: row?.best_5k_seconds != null ? Number(row.best_5k_seconds) : null,
    marathon: row?.best_marathon_seconds != null ? Number(row.best_marathon_seconds) : null,
  };

  const distances = {
    marathon: farthestRun,
    halfMarathon: farthestRun >= 21097 ? farthestRun : 0,
  };

  const weeklyVolumeMeters = Number(row?.weekly_volume_meters) || 0;
  const weeklyVolume = Math.round(weeklyVolumeMeters / 10) / 100; // in km

  const athleteStats = {
    totalRuns,
    longestStreak: streak.longestStreak,
    currentStreak: streak.currentStreak,
    distances,
    times,
    weeklyVolume,
    unlockedAchievements: [],
  };

  const achievementCheck = GamificationService.checkAchievements(athleteStats);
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

  const lastActivityDate =
    activityDates.length > 0 ? activityDates[activityDates.length - 1] : null;

  return {
    totalRuns,
    totalDistanceMeters,
    totalDistance,
    farthestRun,
    streak,
    unlockedAchievementIds,
    totalXP,
    level,
    progress,
    lastActivityDate,
  };
}

/**
 * Recompute and upsert a single user's precomputed gamification summary row,
 * then invalidate L1 + Redis profile caches. Best-effort for background callers.
 */
async function refreshUserGamificationSummary(pool, userId) {
  if (!userId) return null;
  profileCache.delete(userId);
  await deleteKeyFromRedis(profileRedisKey(userId));

  try {
    const db = pool || require('../config/database').pool;
    const statsResult = await db.query(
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

    const row = statsResult?.rows?.[0] || {};
    const computed = computeUserGamificationStats(row);

    await db.query(
      `
      INSERT INTO user_gamification_summary (
        user_id,
        total_runs,
        total_distance_meters,
        farthest_run,
        current_streak,
        longest_streak,
        total_xp,
        level,
        last_activity_date,
        updated_at
      )
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, NOW())
      ON CONFLICT (user_id) DO UPDATE SET
        total_runs = EXCLUDED.total_runs,
        total_distance_meters = EXCLUDED.total_distance_meters,
        farthest_run = EXCLUDED.farthest_run,
        current_streak = EXCLUDED.current_streak,
        longest_streak = EXCLUDED.longest_streak,
        total_xp = EXCLUDED.total_xp,
        level = EXCLUDED.level,
        last_activity_date = EXCLUDED.last_activity_date,
        updated_at = NOW()
    `,
      [
        userId,
        computed.totalRuns,
        computed.totalDistanceMeters,
        computed.farthestRun,
        computed.streak.currentStreak,
        computed.streak.longestStreak,
        computed.totalXP,
        computed.level.level,
        computed.lastActivityDate,
      ]
    );

    return computed;
  } catch (err) {
    if (err?.code === '42P01') {
      return null;
    }
    console.warn('[Gamification] Failed to refresh user summary:', err?.message || err);
    return null;
  }
}

function clearGamificationCaches({ keepStale = false } = {}) {
  leaderboardCache = { entries: null, lastUpdated: null, expiresAt: 0 };
  if (!keepStale) {
    lastGoodLeaderboard = { entries: null, lastUpdated: null };
  }
  leaderboardInFlight = null;
  profileCache.clear();
}

/**
 * Get user profile with gamification
 * GET /api/gamification/profile
 */
const getProfile = async (req, res, next) => {
  const { userId } = req.params;
  try {
    const cachedProfile = profileCache.get(userId);
    if (cachedProfile && Date.now() < cachedProfile.expiresAt) {
      return res.json(cachedProfile.payload);
    }

    const redisProfile = await readJsonFromRedis(profileRedisKey(userId));
    if (redisProfile) {
      setProfileMemoryCache(userId, redisProfile);
      return res.json(redisProfile);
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
    const computed = computeUserGamificationStats(row);

    const payload = {
      userId,
      level: computed.level,
      streak: computed.streak,
      achievements: computed.unlockedAchievementIds,
      progressToNext: computed.progress,
      stats: {
        totalRuns: computed.totalRuns,
        currentStreak: computed.streak.currentStreak,
        longestStreak: computed.streak.longestStreak,
        totalDistance: computed.totalDistance,
        totalXP: computed.totalXP,
        unlockedAchievements: computed.unlockedAchievementIds,
      },
    };

    setProfileMemoryCache(userId, payload);
    writeJsonToRedis(profileRedisKey(userId), payload, PROFILE_REDIS_TTL_SECONDS).catch(() => {});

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
    return forwardDatabaseError(
      next,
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
const getGlobalLeaderboard = async (req, res, next) => {
  const callerRef = req.userId ? _opaqueLeaderboardRef(req.userId) : null;
  try {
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

    const redisCached = await readJsonFromRedis(LEADERBOARD_REDIS_KEY);
    if (redisCached && Array.isArray(redisCached.entries)) {
      leaderboardCache = {
        entries: redisCached.entries,
        lastUpdated: redisCached.lastUpdated,
        expiresAt: Date.now() + LEADERBOARD_CACHE_TTL_MS,
      };
      lastGoodLeaderboard = {
        entries: redisCached.entries,
        lastUpdated: redisCached.lastUpdated,
      };
      return res.json({
        hasRemoteData: true,
        isCached: true,
        status: 'synced',
        seasonLabel: 'Season 1',
        message: 'Leaderboard served from shared Redis cache.',
        lastUpdated: redisCached.lastUpdated,
        windowRadius: 100,
        currentUser: (callerRef && redisCached.entries.find((u) => u.userRef === callerRef)) || {},
        top200: redisCached.entries.slice(0, 200),
        aroundUser: redisCached.entries,
      });
    }

    const pool = req.app?.get?.('db') || require('../config/database').pool;

    if (!leaderboardInFlight) {
      leaderboardInFlight = (async () => {
        const result = await pool.query(`
          SELECT
            user_id,
            total_runs,
            total_distance_meters,
            current_streak,
            total_xp,
            level
          FROM user_gamification_summary
          ORDER BY total_xp DESC, total_distance_meters DESC, total_runs DESC
          LIMIT 200
        `);

        const entries = (result?.rows || []).map((row, index) => {
          const totalXP = Number(row.total_xp) || 0;
          const totalDistanceMeters = Number(row.total_distance_meters) || 0;
          const rank = index + 1;
          return {
            userRef: _opaqueLeaderboardRef(row.user_id),
            rank,
            username: `Athlete #${rank}`,
            totalXP,
            level: Number(row.level) || Math.floor(totalXP / 1000) + 1,
            totalDistance: Math.round(totalDistanceMeters / 10) / 100, // in km
            currentStreak: Number(row.current_streak) || 0,
          };
        });

        const lastUpdated = new Date().toISOString();
        leaderboardCache = {
          entries,
          lastUpdated,
          expiresAt: Date.now() + LEADERBOARD_CACHE_TTL_MS,
        };
        lastGoodLeaderboard = { entries, lastUpdated };
        await writeJsonToRedis(
          LEADERBOARD_REDIS_KEY,
          { entries, lastUpdated },
          LEADERBOARD_REDIS_TTL_SECONDS
        );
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
    if (lastGoodLeaderboard.entries && lastGoodLeaderboard.entries.length > 0) {
      const stale = lastGoodLeaderboard.entries;
      return res.json({
        hasRemoteData: true,
        isCached: true,
        status: 'stale',
        seasonLabel: 'Season 1',
        message: 'Leaderboard served from stale cache while database recovers.',
        lastUpdated: lastGoodLeaderboard.lastUpdated,
        windowRadius: 100,
        currentUser: (callerRef && stale.find((u) => u.userRef === callerRef)) || {},
        top200: stale.slice(0, 200),
        aroundUser: stale,
      });
    }
    const fallback = {
      top200: [],
      aroundUser: [],
    };
    return forwardDatabaseError(
      next,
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
    const pool = req.app?.get?.('db') || require('../config/database').pool;
    const [tierId, usageResult] = await Promise.all([
      resolveUserSubscriptionTier(req),
      pool.query(
        `SELECT COUNT(*)::int AS activities_this_month
         FROM activities
         WHERE user_id = $1
           AND start_date >= date_trunc('month', NOW())`,
        [req.userId]
      ),
    ]);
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
  refreshUserGamificationSummary,
  clearGamificationCaches,
};

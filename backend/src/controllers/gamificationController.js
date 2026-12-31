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
const PROFILE_CACHE_TTL_MS = 5 * 60 * 1000;
const PROFILE_REDIS_TTL_SECONDS = 300;
const PROFILE_CACHE_MAX_ENTRIES = 500;

let leaderboardCache = { entries: null, lastUpdated: null, expiresAt: 0 };
let lastGoodLeaderboard = { entries: null, lastUpdated: null };
let leaderboardInFlight = null;
let leaderboardGeneration = 0;
const profileCache = new Map();
const profileInFlight = new Map();
const profileGeneration = new Map();

function bumpProfileGeneration(userId) {
  const key = String(userId || '').trim();
  if (!key) return 0;
  const next = (profileGeneration.get(key) || 0) + 1;
  if (!profileGeneration.has(key) && profileGeneration.size >= 5000) {
    const oldest = profileGeneration.keys().next().value;
    profileGeneration.delete(oldest);
  }
  profileGeneration.set(key, next);
  return next;
}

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
    best5kSeconds: times.fiveK,
    bestMarathonSeconds: times.marathon,
    streak,
    unlockedAchievementIds,
    totalXP,
    level,
    progress,
    lastActivityDate,
  };
}

function buildLiveStreakFromSummary(summaryRow, now = new Date()) {
  const storedCurrent = Number(summaryRow?.current_streak) || 0;
  const longestStreak = Number(summaryRow?.longest_streak) || 0;
  const rawLast = summaryRow?.last_activity_date;
  if (!rawLast) {
    return {
      currentStreak: 0,
      longestStreak,
      lastActivity: null,
      streakActive: false,
      streakWarning: false,
    };
  }
  const lastStr =
    rawLast instanceof Date ? rawLast.toISOString().split('T')[0] : String(rawLast).slice(0, 10);
  const lastMs = Date.parse(`${lastStr}T00:00:00.000Z`);
  if (!Number.isFinite(lastMs)) {
    return {
      currentStreak: 0,
      longestStreak,
      lastActivity: lastStr,
      streakActive: false,
      streakWarning: false,
    };
  }
  const todayUtcStr = now.toISOString().split('T')[0];
  const todayMs = Date.parse(`${todayUtcStr}T00:00:00.000Z`);
  const diffDays = Math.floor((todayMs - lastMs) / (24 * 60 * 60 * 1000));
  if (diffDays <= 0) {
    return {
      currentStreak: storedCurrent,
      longestStreak,
      lastActivity: lastStr,
      streakActive: storedCurrent > 0,
      streakWarning: false,
    };
  }
  if (diffDays === 1) {
    return {
      currentStreak: storedCurrent,
      longestStreak,
      lastActivity: lastStr,
      streakActive: storedCurrent > 0,
      streakWarning: storedCurrent > 0,
    };
  }
  return {
    currentStreak: 0,
    longestStreak,
    lastActivity: lastStr,
    streakActive: false,
    streakWarning: false,
  };
}

function buildProfilePayloadFromSummary(userId, summaryRow, weeklyVolumeMeters) {
  const totalRuns = Number(summaryRow?.total_runs) || 0;
  const totalDistanceMeters = Number(summaryRow?.total_distance_meters) || 0;
  const totalDistance = Math.round(totalDistanceMeters / 10) / 100;
  const farthestRun = Number(summaryRow?.farthest_run) || 0;
  const streak = buildLiveStreakFromSummary(summaryRow);

  const times = {
    fiveK: summaryRow?.best_5k_seconds != null ? Number(summaryRow.best_5k_seconds) : null,
    marathon:
      summaryRow?.best_marathon_seconds != null ? Number(summaryRow.best_marathon_seconds) : null,
  };
  const distances = {
    marathon: farthestRun,
    halfMarathon: farthestRun >= 21097 ? farthestRun : 0,
  };
  const weeklyVolume = Math.round((Number(weeklyVolumeMeters) || 0) / 10) / 100;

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
  const totalXP = totalRuns * 50 + achievementCheck.totalXP;
  const unlockedAchievementIds = achievementCheck.newAchievements.map((a) => a.id);
  athleteStats.unlockedAchievements = unlockedAchievementIds;
  athleteStats.totalXP = totalXP;

  const level = GamificationService.calculateLevel(totalXP);
  const progress = GamificationService.getProgressToNextAchievements({
    ...athleteStats,
    farthestRun,
  });

  return {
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
        best_5k_seconds,
        best_marathon_seconds,
        current_streak,
        longest_streak,
        total_xp,
        level,
        last_activity_date,
        updated_at
      )
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, NOW())
      ON CONFLICT (user_id) DO UPDATE SET
        total_runs = EXCLUDED.total_runs,
        total_distance_meters = EXCLUDED.total_distance_meters,
        farthest_run = EXCLUDED.farthest_run,
        best_5k_seconds = EXCLUDED.best_5k_seconds,
        best_marathon_seconds = EXCLUDED.best_marathon_seconds,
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
        computed.best5kSeconds,
        computed.bestMarathonSeconds,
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
  leaderboardGeneration = 0;
  profileCache.clear();
  profileInFlight.clear();
  profileGeneration.clear();
}

/**
 * Evicts a user's gamification profile and leaderboard caches (L1 + Redis)
 * and bumps generation counters so in-flight reads cannot repopulate stale
 * data after GDPR Art. 17 erasure.
 */
async function invalidateUserGamificationCache(userId) {
  const key = String(userId || '').trim();
  if (!key) return;
  bumpProfileGeneration(key);
  leaderboardGeneration += 1;
  profileCache.delete(key);
  profileInFlight.delete(key);
  leaderboardCache = { entries: null, lastUpdated: null, expiresAt: 0 };
  lastGoodLeaderboard = { entries: null, lastUpdated: null };
  leaderboardInFlight = null;
  await Promise.all([
    deleteKeyFromRedis(profileRedisKey(key)),
    deleteKeyFromRedis(LEADERBOARD_REDIS_KEY),
  ]);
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

    const pool = req.app?.get?.('db') || require('../config/database').pool;

    let inFlight = profileInFlight.get(userId);
    if (!inFlight) {
      const gen = profileGeneration.get(userId) || 0;
      inFlight = (async () => {
        const redisProfile = await readJsonFromRedis(profileRedisKey(userId));
        if (redisProfile) {
          if ((profileGeneration.get(userId) || 0) === gen) {
            setProfileMemoryCache(userId, redisProfile);
          }
          return redisProfile;
        }

        // Read precomputed summary row by primary key + narrow 7-day volume in parallel
        const [summaryResult, weeklyResult] = await Promise.all([
          pool.query(
            `SELECT
               total_runs,
               total_distance_meters,
               farthest_run,
               best_5k_seconds,
               best_marathon_seconds,
               current_streak,
               longest_streak,
               total_xp,
               level,
               last_activity_date
             FROM user_gamification_summary
             WHERE user_id = $1
             LIMIT 1`,
            [userId]
          ),
          pool.query(
            `SELECT COALESCE(SUM(distance), 0)::float AS weekly_volume_meters
             FROM activities
             WHERE user_id = $1 AND start_date >= NOW() - INTERVAL '7 days'`,
            [userId]
          ),
        ]);

        const weeklyVolumeMeters = Number(weeklyResult?.rows?.[0]?.weekly_volume_meters) || 0;
        let summaryRow = summaryResult?.rows?.[0] || null;
        let payload;

        if (summaryRow) {
          payload = buildProfilePayloadFromSummary(userId, summaryRow, weeklyVolumeMeters);
        } else {
          // Lazily populate missing summary row once via refreshUserGamificationSummary
          const refreshed = await refreshUserGamificationSummary(pool, userId);
          if (refreshed) {
            payload = {
              userId,
              level: refreshed.level,
              streak: refreshed.streak,
              achievements: refreshed.unlockedAchievementIds,
              progressToNext: refreshed.progress,
              stats: {
                totalRuns: refreshed.totalRuns,
                currentStreak: refreshed.streak.currentStreak,
                longestStreak: refreshed.streak.longestStreak,
                totalDistance: refreshed.totalDistance,
                totalXP: refreshed.totalXP,
                unlockedAchievements: refreshed.unlockedAchievementIds,
              },
            };
          } else {
            payload = buildProfilePayloadFromSummary(userId, {}, weeklyVolumeMeters);
          }
        }

        if ((profileGeneration.get(userId) || 0) === gen) {
          setProfileMemoryCache(userId, payload);
          writeJsonToRedis(profileRedisKey(userId), payload, PROFILE_REDIS_TTL_SECONDS).catch(
            () => {}
          );
        }
        return payload;
      })().finally(() => {
        if ((profileGeneration.get(userId) || 0) === gen) {
          profileInFlight.delete(userId);
        }
      });
      profileInFlight.set(userId, inFlight);
    }

    const payload = await inFlight;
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

const _buildLeaderboardResponseSlice = (entries, callerRef) => {
  const top200 = entries.slice(0, 200);
  const currentUser = (callerRef && top200.find((u) => u.userRef === callerRef)) || {};
  const callerInTop200 = Boolean(callerRef && currentUser.userRef === callerRef);
  return {
    currentUser,
    top200,
    aroundUser: callerInTop200 ? [] : top200.slice(0, 5),
  };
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
      const slice = _buildLeaderboardResponseSlice(cached, callerRef);
      return res.json({
        hasRemoteData: true,
        isCached: true,
        status: 'synced',
        seasonLabel: 'Season 1',
        message: 'Leaderboard served from 60s cache.',
        lastUpdated: leaderboardCache.lastUpdated,
        windowRadius: 100,
        currentUser: slice.currentUser,
        top200: slice.top200,
        aroundUser: slice.aroundUser,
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
      const slice = _buildLeaderboardResponseSlice(redisCached.entries, callerRef);
      return res.json({
        hasRemoteData: true,
        isCached: true,
        status: 'synced',
        seasonLabel: 'Season 1',
        message: 'Leaderboard served from shared Redis cache.',
        lastUpdated: redisCached.lastUpdated,
        windowRadius: 100,
        currentUser: slice.currentUser,
        top200: slice.top200,
        aroundUser: slice.aroundUser,
      });
    }

    const pool = req.app?.get?.('db') || require('../config/database').pool;

    if (!leaderboardInFlight) {
      const gen = leaderboardGeneration;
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
        const fresh = {
          entries,
          lastUpdated,
          expiresAt: Date.now() + LEADERBOARD_CACHE_TTL_MS,
        };
        if (leaderboardGeneration === gen) {
          leaderboardCache = fresh;
          lastGoodLeaderboard = { entries, lastUpdated };
          await writeJsonToRedis(
            LEADERBOARD_REDIS_KEY,
            { entries, lastUpdated },
            LEADERBOARD_REDIS_TTL_SECONDS
          );
        }
        return fresh;
      })().finally(() => {
        if (leaderboardGeneration === gen) {
          leaderboardInFlight = null;
        }
      });
    }

    const freshCache = await leaderboardInFlight;
    const leaderboard = freshCache.entries;
    const lastUpdated = freshCache.lastUpdated;
    const slice = _buildLeaderboardResponseSlice(leaderboard, callerRef);

    res.json({
      hasRemoteData: true,
      isCached: false,
      status: 'synced',
      seasonLabel: 'Season 1',
      message: 'Leaderboard successfully synced with database.',
      lastUpdated,
      windowRadius: 100,
      currentUser: slice.currentUser,
      top200: slice.top200,
      aroundUser: slice.aroundUser,
    });
  } catch (error) {
    if (lastGoodLeaderboard.entries && lastGoodLeaderboard.entries.length > 0) {
      const stale = lastGoodLeaderboard.entries;
      const slice = _buildLeaderboardResponseSlice(stale, callerRef);
      return res.json({
        hasRemoteData: true,
        isCached: true,
        status: 'stale',
        seasonLabel: 'Season 1',
        message: 'Leaderboard served from stale cache while database recovers.',
        lastUpdated: lastGoodLeaderboard.lastUpdated,
        windowRadius: 100,
        currentUser: slice.currentUser,
        top200: slice.top200,
        aroundUser: slice.aroundUser,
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
  invalidateUserGamificationCache,
};

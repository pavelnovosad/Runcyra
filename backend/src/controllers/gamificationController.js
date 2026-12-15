/**
 * Gamification Controller
 */

const GamificationService = require('../services/gamification/gamificationService');
const CompetitionEngine = require('../services/competition/competitionEngine');
const MonetizationService = require('../services/monetization/monetizationService');
const { handleDBError } = require('../utils/dbErrorHandler');

const handleGamificationError = (res, error, context) => {
  console.error(`[Gamification] ${context} failed:`, error?.message || error);
  return res.status(500).json({ error: 'Internal server error' });
};

const LEADERBOARD_CACHE_TTL_MS = 60 * 1000;
let leaderboardCache = { entries: null, lastUpdated: null, expiresAt: 0 };

/**
 * Get user profile with gamification
 * GET /api/gamification/profile
 */
const getProfile = async (req, res) => {
  const { userId } = req.params;
  try {
    const pool = req.app.get('db') || require('../config/database').pool;

    // 1. Fetch bounded user activities from database (newest 1000, reversed for chronological streak scan)
    const activitiesResult = await pool.query(
      'SELECT start_date, distance, moving_time FROM activities WHERE user_id = $1 ORDER BY start_date DESC LIMIT 1000',
      [userId]
    );

    const activities = activitiesResult.rows.slice().reverse();
    const activityDates = activities.map((a) => a.start_date);
    const totalRuns = activities.length;

    // Sum total distance (in meters in DB, converted to km)
    const totalDistanceMeters = activities.reduce(
      (sum, a) => sum + (parseFloat(a.distance) || 0),
      0
    );
    const totalDistance = Math.round(totalDistanceMeters / 10) / 100; // in km

    const farthestRun =
      activities.length > 0 ? Math.max(...activities.map((a) => parseFloat(a.distance) || 0)) : 0;

    // Calculate streaks
    const streak = GamificationService.calculateStreaks(activityDates);

    // Estimate fast times
    const fiveKTimes = activities
      .filter((a) => parseFloat(a.distance) >= 5000)
      .map((a) => a.moving_time);
    const marathonTimes = activities
      .filter((a) => parseFloat(a.distance) >= 42195)
      .map((a) => a.moving_time);

    const times = {
      fiveK: fiveKTimes.length > 0 ? Math.min(...fiveKTimes) : null,
      marathon: marathonTimes.length > 0 ? Math.min(...marathonTimes) : null,
    };

    const distances = {
      marathon: farthestRun,
      halfMarathon: farthestRun >= 21097 ? farthestRun : 0,
    };

    // Calculate weekly volume (last 7 days)
    const sevenDaysAgo = new Date();
    sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);
    const weeklyVolumeMeters = activities
      .filter((a) => new Date(a.start_date) >= sevenDaysAgo)
      .reduce((sum, a) => sum + (parseFloat(a.distance) || 0), 0);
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

    res.json({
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
    });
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

/**
 * Global leaderboard contract
 * GET /api/gamification/leaderboard
 */
const getGlobalLeaderboard = async (req, res) => {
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
        currentUser: cached.find((u) => u.userId === req.query.userId) || {},
        top200: cached.slice(0, 200),
        aroundUser: cached,
      });
    }

    const pool = req.app.get('db') || require('../config/database').pool;

    const result = await pool.query(`
      SELECT 
        u.id as user_id, 
        u.email,
        COUNT(a.id)::int as total_runs,
        COALESCE(SUM(a.distance), 0)::float as total_distance,
        COALESCE(MAX(a.distance), 0)::float as farthest_run,
        COALESCE(json_agg(a.start_date ORDER BY a.start_date DESC) FILTER (WHERE a.start_date IS NOT NULL), '[]'::json) as activity_dates
      FROM users u
      LEFT JOIN activities a ON u.id = a.user_id
      GROUP BY u.id, u.email
      ORDER BY total_distance DESC, total_runs DESC
      LIMIT 200
    `);

    const leaderboard = result.rows.map((row) => {
      const activityDates = row.activity_dates;
      const streak = GamificationService.calculateStreaks(activityDates);

      // Simple XP formula: 50 XP per run + achievement XP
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
        userId: row.user_id,
        username: row.email ? row.email.split('@')[0] : 'Athlete',
        totalXP,
        level: Math.floor(totalXP / 1000) + 1,
        totalDistance: Math.round(row.total_distance / 10) / 100, // in km
        currentStreak: streak.currentStreak,
      };
    });

    // Sort by XP descending
    leaderboard.sort((a, b) => b.totalXP - a.totalXP);

    // Assign rank positions
    leaderboard.forEach((item, index) => {
      item.rank = index + 1;
    });

    const lastUpdated = new Date().toISOString();
    leaderboardCache = {
      entries: leaderboard,
      lastUpdated,
      expiresAt: Date.now() + LEADERBOARD_CACHE_TTL_MS,
    };

    res.json({
      hasRemoteData: true,
      isCached: false,
      status: 'synced',
      seasonLabel: 'Season 1',
      message: 'Leaderboard successfully synced with database.',
      lastUpdated,
      windowRadius: 100,
      currentUser: leaderboard.find((u) => u.userId === req.query.userId) || {},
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
    const { creatorId, type, target, duration, participants } = req.body;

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
    const { challenge, userId } = req.body;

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
    const { challenge, userId, progress } = req.body;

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
    const { tierId, feature } = req.body;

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
    const { usage, tierId } = req.body;

    const limits = MonetizationService.checkUsageLimits(usage, tierId);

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

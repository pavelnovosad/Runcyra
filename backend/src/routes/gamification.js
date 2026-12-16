const express = require('express');
const router = express.Router();
const gamificationController = require('../controllers/gamificationController');
const { requireSelf } = require('../middleware/requireSelf');
const { authenticate } = require('../middleware/auth');
const rateLimiter = require('../middleware/rateLimiter');

const publicReadLimiter = rateLimiter({ scope: 'gamification-read', max: 60, windowMs: 60000 });
const authActionLimiter = rateLimiter({ scope: 'gamification-write', max: 30, windowMs: 60000 });

// Gamification endpoints
// Require authentication for global leaderboard to prevent unauthenticated enumeration
router.get('/profile/:userId', requireSelf(), gamificationController.getProfile);
router.get(
  '/leaderboard',
  authenticate,
  publicReadLimiter,
  gamificationController.getGlobalLeaderboard
);
router.post(
  '/check-achievements',
  authenticate,
  authActionLimiter,
  gamificationController.checkAchievements
);

// Challenge endpoints
router.post('/challenge', authenticate, authActionLimiter, gamificationController.createChallenge);
router.post(
  '/challenge/join',
  authenticate,
  authActionLimiter,
  gamificationController.joinChallenge
);
router.post(
  '/challenge/progress',
  authenticate,
  authActionLimiter,
  gamificationController.updateChallengeProgress
);
router.post(
  '/challenge/leaderboard',
  authenticate,
  authActionLimiter,
  gamificationController.getChallengeLeaderboard
);

// Head-to-head
router.post('/head-to-head', authenticate, authActionLimiter, gamificationController.headToHead);
router.post(
  '/race-predictions',
  authenticate,
  authActionLimiter,
  gamificationController.racePredictions
);

// Subscription endpoints
router.get('/subscription/tiers', publicReadLimiter, gamificationController.getTiers);
router.post(
  '/subscription/check-access',
  authenticate,
  authActionLimiter,
  gamificationController.checkAccess
);
router.post(
  '/subscription/pricing',
  authenticate,
  authActionLimiter,
  gamificationController.getPricing
);
router.post(
  '/subscription/usage',
  authenticate,
  authActionLimiter,
  gamificationController.checkUsageLimits
);
router.get('/subscription/upgrades/:tierId', publicReadLimiter, gamificationController.getUpgrades);

module.exports = router;

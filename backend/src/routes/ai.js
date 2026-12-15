const express = require('express');
const router = express.Router();
const aiController = require('../controllers/aiController');
const { validatePhysiologicalMetrics } = require('../middleware/validator');
const { authenticate } = require('../middleware/auth');
const { validateAiMessage } = require('../middleware/aiGuard');
const { requireSubscription } = require('../middleware/subscriptionGuard');
const rateLimiter = require('../middleware/rateLimiter');

// Every route below reads or writes one athlete's data, and the controllers used
// to take the subject from `req.query.userId` / `req.body.userId` with no token
// at all. That re-opened the same leaderboard -> id -> personal-data chain that
// requireSelf closes elsewhere, and left the paid model calls open to anyone.
router.use(authenticate);

// Rate limit all AI inference calls to prevent quota exhaustion and DoS
router.use(rateLimiter({ scope: 'ai-coach', max: 20, windowMs: 60000 }));

// ============ DAILY AI ENDPOINTS ============

// GET /api/ai/daily - Get comprehensive daily AI report
router.get('/daily', requireSubscription('ai_coaching'), aiController.getDailyAI);

// GET /api/ai/weekly - Get weekly AI report
router.get('/weekly', requireSubscription('ai_coaching'), aiController.getWeeklyAI);

// ============ NUTRITION AI (CRITICAL) ============

// POST /api/ai/nutrition/analyze - Analyze nutrition vs training load
router.post(
  '/nutrition/analyze',
  requireSubscription('ai_coaching'),
  aiController.analyzeNutrition
);

// ============ COACH CHAT ============

// GET /api/ai/coach/chat/sessions - Get user chat sessions
router.get(
  '/coach/chat/sessions',
  requireSubscription('ai_coaching'),
  aiController.getChatSessions
);

// GET /api/ai/coach/chat/sessions/:sessionId - Get chat history for session
router.get(
  '/coach/chat/sessions/:sessionId',
  requireSubscription('ai_coaching'),
  aiController.getChatMessages
);

// POST /api/ai/coach/chat - Send message and get completion (guarded against prompt injection)
router.post(
  '/coach/chat',
  validateAiMessage,
  requireSubscription('ai_coaching'),
  aiController.postCoachChat
);

// POST /api/ai/athlete-story - Get weekly microcycle athlete story
router.post('/athlete-story', requireSubscription('ai_coaching'), aiController.getAthleteStory);

// POST /api/ai/coach/message - AI Coach chat endpoint (guarded against prompt injection)
router.post(
  '/coach/message',
  validateAiMessage,
  requireSubscription('ai_coaching'),
  aiController.coachMessage
);

// Legacy coach endpoint
router.post(
  '/coach',
  validateAiMessage,
  requireSubscription('ai_coaching'),
  aiController.getCoachResponse
);

// ============ RACE STRATEGY AI ============

// POST /api/ai/race-strategy - Generate complete race day strategy
router.post('/race-strategy', requireSubscription('race_strategy'), aiController.getRaceStrategy);

// POST /api/ai/race-splits - Get split-by-split race plan
router.post('/race-splits', requireSubscription('race_strategy'), aiController.getRaceSplits);

// ============ TRAINING AI ============

// POST /api/ai/training-plan - Generate training plan
router.post(
  '/training-plan',
  requireSubscription('training_plans'),
  aiController.generateTrainingPlan
);

// POST /api/ai/adapt-plan - Adapt daily plan based on status
router.post('/adapt-plan', requireSubscription('training_plans'), aiController.adaptDailyPlan);

// POST /api/ai/daily-recommendation - Get daily training recommendation
router.post(
  '/daily-recommendation',
  requireSubscription('training_plans'),
  aiController.getDailyRecommendation
);

// ============ ANALYSIS ENDPOINTS ============

// POST /api/ai/analyze - Get comprehensive athlete analysis
router.post('/analyze', requireSubscription('advanced_analytics'), aiController.analyzeAthlete);

// POST /api/ai/predict - Get performance predictions
router.post(
  '/predict',
  validatePhysiologicalMetrics,
  requireSubscription('advanced_analytics'),
  aiController.predictPerformance
);

// POST /api/ai/pacing-strategy - Get pacing strategy for race
router.post(
  '/pacing-strategy',
  requireSubscription('race_strategy'),
  aiController.getPacingStrategy
);

// POST /api/ai/peak-window - Detect peak performance window
router.post('/peak-window', requireSubscription('advanced_analytics'), aiController.getPeakWindow);

// ============ INJURY & RECOVERY ============

// POST /api/ai/injury-risk - Get injury risk assessment
router.post('/injury-risk', requireSubscription('injury_prediction'), aiController.getInjuryRisk);

// POST /api/ai/training-imbalances - Detect training imbalances
router.post(
  '/training-imbalances',
  requireSubscription('injury_prediction'),
  aiController.getTrainingImbalances
);

// POST /api/ai/recovery-recommendation - Get recovery recommendation
router.post(
  '/recovery-recommendation',
  requireSubscription('injury_prediction'),
  aiController.getRecoveryRecommendation
);

// POST /api/ai/deload-week - Calculate deload week
router.post('/deload-week', requireSubscription('injury_prediction'), aiController.getDeloadWeek);

// POST /api/ai/sleep-optimization - Optimize sleep
router.post(
  '/sleep-optimization',
  requireSubscription('injury_prediction'),
  aiController.optimizeSleep
);

// ============ DEVELOPMENT & BENCHMARKING ============

// POST /api/ai/development-projection - Get development projection
router.post(
  '/development-projection',
  requireSubscription('advanced_analytics'),
  aiController.getDevelopmentProjection
);

// POST /api/ai/benchmark - Get global benchmark
router.post('/benchmark', requireSubscription('advanced_analytics'), aiController.getBenchmark);

// POST /api/ai/weekly-summary - Generate weekly summary
router.post('/weekly-summary', requireSubscription('ai_coaching'), aiController.getWeeklySummary);

// ============ STRATEGIC NEXT-LEVEL UPGRADES ============

// POST /api/ai/training/missed-session - Reschedule/Shift missed sessions
router.post(
  '/training/missed-session',
  requireSubscription('training_plans'),
  aiController.handleMissedSession
);

// POST /api/ai/training/grade-session - Grade completed run and reflect
router.post(
  '/training/grade-session',
  requireSubscription('training_plans'),
  aiController.gradeSession
);

// POST /api/ai/nutrition/fueling-windows - Get fueling window recommendations
router.post(
  '/nutrition/fueling-windows',
  requireSubscription('ai_coaching'),
  aiController.getFuelingWindows
);

// POST /api/ai/nutrition/drift - Scan sliding window for macro drifts
router.post('/nutrition/drift', requireSubscription('ai_coaching'), aiController.getMacroDrift);

module.exports = router;

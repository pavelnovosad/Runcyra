const express = require('express');
const router = express.Router();
const repository = require('../features/nutrition/NutritionRepository');
const activitiesRepository = require('../features/activities/ActivitiesRepository');
const NutritionIntelligenceService = require('../services/ai/nutrition_intelligence');
const { forwardDatabaseError } = require('../core/errors/DatabaseErrors');
const { authenticate } = require('../middleware/auth');
const { requireSelf } = require('../middleware/requireSelf');

/**
 * Log nutrition entry
 * POST /api/nutrition/log
 */
router.post('/log', authenticate, async (req, res, next) => {
  try {
    // The id comes from the verified token, never from the body. Trusting
    // `req.body.userId` let an unauthenticated caller write entries into any
    // athlete's food diary.
    const userId = req.userId;
    const { date, mealType, calories, carbs, protein, fat, fiber, sodium, hydration, mealTime } =
      req.body;

    const log = await repository.logNutrition(userId, {
      date,
      mealType,
      calories,
      carbs,
      protein,
      fat,
      fiber,
      sodium,
      hydration,
      mealTime,
    });

    res.json({ success: true, log });
  } catch (error) {
    return forwardDatabaseError(
      next,
      error,
      { success: false, log: null },
      'Failed to log nutrition entry.'
    );
  }
});

/**
 * Get daily nutrition summary
 * GET /api/nutrition/daily/:userId/:date
 */
router.get('/daily/:userId/:date', requireSelf(), async (req, res, next) => {
  try {
    const { userId, date } = req.params;

    const summary = await repository.getDailySummary(userId, date);

    res.json(summary);
  } catch (error) {
    return forwardDatabaseError(
      next,
      error,
      {
        total_calories: 0,
        total_carbs: 0,
        total_protein: 0,
        total_fat: 0,
        total_hydration: 0,
        meal_count: 0,
      },
      'Failed to load daily nutrition summary.'
    );
  }
});

/**
 * Analyze nutrition for a day
 * POST /api/nutrition/analyze
 */
router.post('/analyze', authenticate, async (req, res, next) => {
  try {
    // Same rule as /log: the analysis reads this athlete's food logs and
    // activities, so the subject is the token holder, not a body field.
    const userId = req.userId;
    const { date, trainingLoad, trainingIntensity } = req.body;

    const hasProvidedLoad =
      trainingLoad !== undefined && trainingLoad !== null && Number.isFinite(Number(trainingLoad));

    const [foodLogs, calculatedLoad] = await Promise.all([
      repository.getDailySummary(userId, date),
      hasProvidedLoad
        ? Promise.resolve(Number(trainingLoad))
        : activitiesRepository.getTotalTrainingLoadInRange(userId, date, date),
    ]);

    const effectiveLoad = hasProvidedLoad ? Number(trainingLoad) : calculatedLoad;
    const trainingData = {
      todaysLoad: effectiveLoad,
      weeklyLoad: effectiveLoad * 7,
      fatigueScore: 50,
      upcomingRaceDays: 0,
    };

    const analysis = NutritionIntelligenceService.analyzeNutrition(foodLogs, trainingData);

    // Store analysis result
    await repository.insertAnalysis(userId, date, analysis);

    res.json(analysis);
  } catch (error) {
    return forwardDatabaseError(next, error, {}, 'Failed to analyze nutrition.');
  }
});

/**
 * Get nutrition analysis history
 * GET /api/nutrition/history/:userId?days=7
 */
router.get('/history/:userId', requireSelf(), async (req, res, next) => {
  try {
    const { userId } = req.params;
    const days = parseInt(req.query.days, 10) || 7;

    const history = await repository.getNutritionHistory(userId, days);

    res.json(history);
  } catch (error) {
    return forwardDatabaseError(next, error, { history: [] }, 'Failed to load nutrition history.');
  }
});

module.exports = router;

const express = require('express');
const router = express.Router();
const statsController = require('../controllers/statsController');
const { requireSelf } = require('../middleware/requireSelf');

// GET /stats/:userId - Get aggregated stats
router.get('/:userId', requireSelf(), statsController.getStats);

// GET /stats/:userId/weekly - Get weekly stats
router.get('/:userId/weekly', requireSelf(), statsController.getWeeklyStats);

// GET /stats/:userId/daily - Get daily breakdown
router.get('/:userId/daily', requireSelf(), statsController.getDailyStats);

module.exports = router;

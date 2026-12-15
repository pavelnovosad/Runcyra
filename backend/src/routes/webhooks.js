const express = require('express');
const router = express.Router();
const webhookController = require('../controllers/webhookController');

// POST /webhook/strava - Receive Strava webhook events
router.post('/strava', webhookController.handleWebhook);

// GET /webhook/strava - Verify webhook subscription
router.get('/strava', webhookController.verifyWebhook);

// POST /webhook/revenuecat - Sync RevenueCat subscription tier to PostgreSQL
router.post('/revenuecat', webhookController.handleRevenueCatWebhook);

module.exports = router;

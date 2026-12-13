const express = require('express');
const router = express.Router();
const webhookController = require('../controllers/webhookController');

// POST /webhook/strava - Receive Strava webhook events
router.post('/strava', webhookController.handleWebhook);

// GET /webhook/strava - Verify webhook subscription
router.get('/strava', webhookController.verifyWebhook);

module.exports = router;

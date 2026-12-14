const crypto = require('crypto');
const config = require('../config/strava');
const SyncService = require('../services/syncService');

const hasValidVerifyToken = (providedToken) => {
  const expectedToken =
    config.strava?.webhookVerifyToken || process.env.STRAVA_WEBHOOK_VERIFY_TOKEN || '';
  const providedStr = typeof providedToken === 'string' ? providedToken : '';
  const expectedBuf = Buffer.from(expectedToken, 'utf-8');
  const providedBuf = Buffer.from(providedStr, 'utf-8');
  return (
    expectedBuf.length > 0 &&
    expectedBuf.length === providedBuf.length &&
    crypto.timingSafeEqual(expectedBuf, providedBuf)
  );
};

/**
 * Handle Strava webhook events
 * POST /webhook/strava
 */
const handleWebhook = async (req, res) => {
  try {
    if (
      !req.body ||
      typeof req.body !== 'object' ||
      Array.isArray(req.body) ||
      Object.keys(req.body).length === 0
    ) {
      return res
        .status(400)
        .json({ error: 'Invalid or missing JSON payload', code: 'BAD_REQUEST' });
    }

    const { hub } = req.body;

    // Require verify_token validation on subscription challenges regardless of HTTP method
    if (hub && typeof hub === 'object' && hub.mode === 'subscribe') {
      if (!hasValidVerifyToken(hub.verify_token)) {
        return res.status(403).json({ error: 'Invalid verify token', code: 'FORBIDDEN' });
      }
      console.log('Webhook verification requested');
      return res.json({ 'hub.challenge': hub.challenge });
    }

    // Handle the webhook event
    const { owner_id, object_id, aspect_type, object_type, subscription_id } = req.body;

    if (!hub && !object_type && !aspect_type) {
      return res.status(400).json({ error: 'Malformed webhook event shape', code: 'BAD_REQUEST' });
    }

    const expectedSubId = process.env.STRAVA_WEBHOOK_SUBSCRIPTION_ID;
    if (!expectedSubId) {
      return res.status(503).json({
        error: 'Webhook subscription verification not configured',
        code: 'SERVICE_UNAVAILABLE',
      });
    }
    if (String(subscription_id ?? '') !== String(expectedSubId)) {
      return res.status(403).json({
        error: 'Invalid webhook subscription_id',
        code: 'FORBIDDEN',
      });
    }

    console.log(`Webhook event: ${aspect_type} ${object_type} ${object_id} for owner ${owner_id}`);

    // Only handle activity events
    if (object_type !== 'activity') {
      return res.status(200).send();
    }

    const numericIdPattern = /^\d+$/;
    if (
      !numericIdPattern.test(String(owner_id ?? '')) ||
      !numericIdPattern.test(String(object_id ?? ''))
    ) {
      return res.status(400).json({
        error: 'Invalid numeric owner_id or object_id',
        code: 'BAD_REQUEST',
      });
    }

    switch (aspect_type) {
      case 'create':
        // New activity - queue for sync
        SyncService.queueActivity(owner_id, object_id);
        break;

      case 'update':
        // Re-sync updates as Strava may populate streams/laps after initial create
        SyncService.queueActivity(owner_id, object_id);
        break;

      case 'delete':
        // Activity deleted - could remove from our DB if needed
        console.log(`Activity ${object_id} was deleted`);
        break;

      default:
        console.log(`Unknown aspect type: ${aspect_type}`);
    }

    res.status(200).send();
  } catch (error) {
    console.error('Webhook error:', error);
    if (error instanceof TypeError || error instanceof SyntaxError || error instanceof RangeError) {
      return res.status(400).json({ error: 'Malformed request payload', code: 'BAD_REQUEST' });
    }
    res.status(500).json({ error: 'Internal server error', code: 'SERVER_ERROR' });
  }
};

/**
 * Verify webhook subscription
 * GET /webhook/strava
 */
const verifyWebhook = async (req, res) => {
  try {
    const {
      'hub.mode': mode,
      'hub.topic': topic,
      'hub.challenge': challenge,
      'hub.verify_token': verifyToken,
    } = req.query || {};

    console.log('Webhook verification:', { mode, topic, verifyToken });

    if (!hasValidVerifyToken(verifyToken)) {
      return res.status(403).json({ error: 'Invalid verify token' });
    }

    res.json({ 'hub.challenge': challenge });
  } catch (error) {
    console.error('Webhook verification error:', error);
    return res.status(400).json({ error: 'Malformed verification request', code: 'BAD_REQUEST' });
  }
};

module.exports = {
  handleWebhook,
  verifyWebhook,
};

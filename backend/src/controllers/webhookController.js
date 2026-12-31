const crypto = require('crypto');
const config = require('../config/strava');
const SyncService = require('../services/syncService');
const { isLocalDevEnv } = require('../utils/runtimeEnv');
const { invalidateUserSubscriptionCache } = require('../middleware/subscriptionGuard');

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

    console.log('Webhook verification:', { mode, topic, hasVerifyToken: Boolean(verifyToken) });

    if (!hasValidVerifyToken(verifyToken)) {
      return res.status(403).json({ error: 'Invalid verify token' });
    }

    res.json({ 'hub.challenge': challenge });
  } catch (error) {
    console.error('Webhook verification error:', error);
    return res.status(400).json({ error: 'Malformed verification request', code: 'BAD_REQUEST' });
  }
};

const hasValidRevenueCatSecret = (authHeader) => {
  const expectedSecret = process.env.REVENUECAT_WEBHOOK_SECRET || '';
  if (!expectedSecret) return { configured: false, valid: false };
  const raw = typeof authHeader === 'string' ? authHeader.trim() : '';
  const provided = raw.startsWith('Bearer ') ? raw.slice(7).trim() : raw;
  const expectedBuf = Buffer.from(expectedSecret, 'utf-8');
  const providedBuf = Buffer.from(provided, 'utf-8');
  const valid =
    expectedBuf.length > 0 &&
    expectedBuf.length === providedBuf.length &&
    crypto.timingSafeEqual(expectedBuf, providedBuf);
  return { configured: true, valid };
};

const UUID_REGEX = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const ACTIVE_REVENUECAT_EVENTS = new Set([
  'INITIAL_PURCHASE',
  'RENEWAL',
  'UNCANCELLATION',
  'PRODUCT_CHANGE',
  'NON_RENEWING_PURCHASE',
]);
const TERMINAL_REVENUECAT_EVENTS = new Set(['EXPIRATION', 'BILLING_ISSUE', 'SUBSCRIPTION_PAUSED']);

/**
 * Sync RevenueCat subscription lifecycle events to PostgreSQL users.subscription_tier.
 * POST /webhook/revenuecat
 */
const handleRevenueCatWebhook = async (req, res) => {
  try {
    const authCheck = hasValidRevenueCatSecret(req.headers?.authorization);
    if (!authCheck.configured) {
      return res
        .status(503)
        .json({ error: 'RevenueCat webhook secret not configured', code: 'SERVICE_UNAVAILABLE' });
    }
    if (!authCheck.valid) {
      return res.status(401).json({ error: 'Invalid webhook authorization', code: 'UNAUTHORIZED' });
    }

    const event = req.body?.event;
    if (!event || typeof event !== 'object' || Array.isArray(event)) {
      return res
        .status(400)
        .json({ error: 'Malformed RevenueCat event payload', code: 'BAD_REQUEST' });
    }

    const environment =
      typeof event.environment === 'string' ? event.environment.trim().toUpperCase() : '';
    const allowSandbox = isLocalDevEnv() && process.env.ALLOW_REVENUECAT_SANDBOX === 'true';
    if (environment !== 'PRODUCTION' && !(allowSandbox && environment === 'SANDBOX')) {
      return res.status(200).json({
        received: true,
        ignored: true,
        reason: 'non_production_environment',
      });
    }

    const appUserId = typeof event.app_user_id === 'string' ? event.app_user_id.trim() : '';
    const eventType = typeof event.type === 'string' ? event.type.trim().toUpperCase() : '';
    const eventId = typeof event.id === 'string' ? event.id.trim() : '';
    const rawTs = Number(event.event_timestamp_ms);
    if (!appUserId || !eventType || !eventId || !Number.isFinite(rawTs) || rawTs <= 0) {
      return res.status(400).json({
        error: 'Missing event.type, event.app_user_id, event.id, or event.event_timestamp_ms',
        code: 'BAD_REQUEST',
      });
    }
    const eventTsMs = Math.trunc(rawTs);

    let targetTier = null;
    if (ACTIVE_REVENUECAT_EVENTS.has(eventType)) {
      const entitlementIds = Array.isArray(event.entitlement_ids)
        ? event.entitlement_ids.map((e) => String(e).toLowerCase())
        : [];
      const singleEntitlement =
        typeof event.entitlement_id === 'string' ? event.entitlement_id.toLowerCase() : '';
      const productId = typeof event.product_id === 'string' ? event.product_id.toLowerCase() : '';
      const isElite =
        entitlementIds.some((e) => e.includes('elite')) ||
        singleEntitlement.includes('elite') ||
        productId.includes('elite');
      const isPro =
        entitlementIds.some((e) => e.includes('pro')) ||
        singleEntitlement.includes('pro') ||
        productId.includes('pro');
      const isPlus =
        entitlementIds.some((e) => e.includes('plus')) ||
        singleEntitlement.includes('plus') ||
        productId.includes('plus');
      if (isElite) {
        targetTier = 'elite';
      } else if (isPro) {
        targetTier = 'pro';
      } else if (isPlus) {
        targetTier = 'plus';
      } else {
        targetTier = 'pro';
      }
    } else if (TERMINAL_REVENUECAT_EVENTS.has(eventType)) {
      targetTier = 'free';
    } else {
      return res
        .status(200)
        .json({ received: true, ignored: true, reason: 'unhandled_event_type' });
    }

    if (!UUID_REGEX.test(appUserId)) {
      return res
        .status(200)
        .json({ received: true, ignored: true, reason: 'unmapped_subscriber_id' });
    }

    const pool = req.app?.get?.('db') || require('../config/database').pool;
    const updated = await pool.query(
      `UPDATE users
       SET subscription_tier = $1,
           last_revenuecat_event_id = $3,
           last_revenuecat_event_ts = $4,
           updated_at = NOW()
       WHERE id = $2
         AND (last_revenuecat_event_id IS NULL OR last_revenuecat_event_id <> $3)
         AND COALESCE(last_revenuecat_event_ts, 0) <= $4
       RETURNING id, subscription_tier`,
      [targetTier, appUserId, eventId, eventTsMs]
    );

    if (!updated?.rows?.length) {
      return res.status(200).json({
        received: true,
        ignored: true,
        reason: 'duplicate_or_stale_event',
      });
    }

    invalidateUserSubscriptionCache(appUserId);

    return res.status(200).json({
      received: true,
      userId: updated.rows[0].id,
      subscriptionTier: updated.rows[0].subscription_tier,
    });
  } catch (error) {
    console.error('RevenueCat webhook error:', error);
    return res.status(500).json({ error: 'Internal server error', code: 'SERVER_ERROR' });
  }
};

module.exports = {
  handleWebhook,
  verifyWebhook,
  handleRevenueCatWebhook,
};

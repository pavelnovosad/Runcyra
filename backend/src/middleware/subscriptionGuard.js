const MonetizationService = require('../services/monetization/monetizationService');

const VALID_SUBSCRIPTION_TIERS = new Set(['free', 'pro', 'elite']);

/**
 * Resolve the authenticated user's authoritative subscription tier from PostgreSQL.
 * Fail-closed: unauthenticated callers or database errors default to 'free'.
 */
async function resolveUserSubscriptionTier(req) {
  if (!req?.userId) return 'free';
  try {
    const pool = req.app?.get?.('db') || require('../config/database').pool;
    const result = await pool.query('SELECT subscription_tier FROM users WHERE id = $1 LIMIT 1', [
      req.userId,
    ]);
    const tier = String(result?.rows?.[0]?.subscription_tier || 'free').toLowerCase();
    return VALID_SUBSCRIPTION_TIERS.has(tier) ? tier : 'free';
  } catch (_) {
    return 'free';
  }
}

/**
 * Express middleware enforcing server-side MonetizationService entitlement for a feature.
 */
function requireSubscription(feature) {
  return async (req, res, next) => {
    const tierId = await resolveUserSubscriptionTier(req);
    const access = MonetizationService.checkFeatureAccess(tierId, feature);

    if (!access.hasAccess) {
      return res.status(403).json({
        error: 'Subscription upgrade required',
        code: 'SUBSCRIPTION_REQUIRED',
        feature,
        currentTier: access.currentTier,
        requiredTier: access.requiredTier,
      });
    }

    req.subscriptionTier = tierId;
    return next();
  };
}

module.exports = {
  VALID_SUBSCRIPTION_TIERS,
  resolveUserSubscriptionTier,
  requireSubscription,
};

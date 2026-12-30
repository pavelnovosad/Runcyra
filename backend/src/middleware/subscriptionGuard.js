const MonetizationService = require('../services/monetization/monetizationService');

const VALID_SUBSCRIPTION_TIERS = new Set(['free', 'pro', 'elite']);
const USER_PROFILE_CACHE_MAX = 1000;
const USER_PROFILE_CACHE_TTL_MS = 30 * 1000;

// WeakMap keyed by pool reference isolates unit tests using fresh mockDb instances,
// while sharing a bounded short-TTL LRU cache across requests on the production pool.
let poolProfileCaches = new WeakMap();
const activeCacheMaps = new Set();
let poolInFlightLookups = new WeakMap();
const activeInFlightMaps = new Set();

function getCacheForPool(pool) {
  if (!pool || typeof pool !== 'object') return null;
  let cache = poolProfileCaches.get(pool);
  if (!cache) {
    cache = new Map();
    poolProfileCaches.set(pool, cache);
    activeCacheMaps.add(cache);
  }
  return cache;
}

function getInFlightForPool(pool) {
  if (!pool || typeof pool !== 'object') return null;
  let inFlight = poolInFlightLookups.get(pool);
  if (!inFlight) {
    inFlight = new Map();
    poolInFlightLookups.set(pool, inFlight);
    activeInFlightMaps.add(inFlight);
  }
  return inFlight;
}

function getCachedEntry(pool, userId) {
  const cache = getCacheForPool(pool);
  if (!cache) return null;
  const entry = cache.get(userId);
  if (!entry) return null;
  if (Date.now() >= entry.expiresAt) {
    cache.delete(userId);
    return null;
  }
  // Refresh LRU order
  cache.delete(userId);
  cache.set(userId, entry);
  return entry;
}

function setCachedEntry(pool, userId, tier, profile) {
  const cache = getCacheForPool(pool);
  if (!cache) return;
  if (cache.has(userId)) {
    cache.delete(userId);
  } else if (cache.size >= USER_PROFILE_CACHE_MAX) {
    const oldestKey = cache.keys().next().value;
    if (oldestKey !== undefined) cache.delete(oldestKey);
  }
  cache.set(userId, {
    tier,
    profile,
    expiresAt: Date.now() + USER_PROFILE_CACHE_TTL_MS,
  });
}

function invalidateUserSubscriptionCache(userId) {
  if (!userId) return;
  for (const cache of activeCacheMaps) {
    cache.delete(userId);
  }
  for (const inFlight of activeInFlightMaps) {
    inFlight.delete(userId);
  }
}

function clearSubscriptionCache() {
  for (const cache of activeCacheMaps) {
    cache.clear();
  }
  activeCacheMaps.clear();
  poolProfileCaches = new WeakMap();
  for (const inFlight of activeInFlightMaps) {
    inFlight.clear();
  }
  activeInFlightMaps.clear();
  poolInFlightLookups = new WeakMap();
}

/**
 * Resolve the authenticated user's authoritative subscription tier and AI profile fields
 * from PostgreSQL using a bounded short-TTL per-pool LRU cache and single-flight
 * in-process promise coalescing.
 * Fail-closed: unauthenticated callers or database errors default to 'free' (and are never cached).
 */
async function resolveUserSubscriptionTier(req) {
  if (!req?.userId) return 'free';
  const pool = req.app?.get?.('db') || require('../config/database').pool;

  const cached = getCachedEntry(pool, req.userId);
  if (cached) {
    req.subscriptionTier = cached.tier;
    if (cached.profile) {
      req.userProfile = cached.profile;
    }
    return cached.tier;
  }

  const inFlightMap = getInFlightForPool(pool);
  let lookupPromise = inFlightMap?.get(req.userId);
  if (!lookupPromise) {
    const userId = req.userId;
    lookupPromise = (async () => {
      try {
        const result = await pool.query(
          `SELECT id, subscription_tier, estimated_vo2max, threshold_pace, max_heart_rate,
                  current_phase, training_age_weeks, sleep_quality, previous_injuries
           FROM users WHERE id = $1 LIMIT 1`,
          [userId]
        );
        const row = result?.rows?.[0] || null;
        const rawTier = String(row?.subscription_tier || 'free').toLowerCase();
        const tier = VALID_SUBSCRIPTION_TIERS.has(rawTier) ? rawTier : 'free';
        setCachedEntry(pool, userId, tier, row);
        return { tier, profile: row };
      } catch (_) {
        return { tier: 'free', profile: null };
      }
    })().finally(() => {
      if (inFlightMap && inFlightMap.get(userId) === lookupPromise) {
        inFlightMap.delete(userId);
      }
    });
    if (inFlightMap) {
      inFlightMap.set(userId, lookupPromise);
    }
  }

  const resolved = await lookupPromise;
  req.subscriptionTier = resolved.tier;
  if (resolved.profile) {
    req.userProfile = resolved.profile;
  }
  return resolved.tier;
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
  invalidateUserSubscriptionCache,
  clearSubscriptionCache,
};

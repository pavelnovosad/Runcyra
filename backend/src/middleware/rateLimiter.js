const crypto = require('crypto');
const { sanitizePath } = require('../utils/sanitizeRoute');

const MAX_MEMORY_KEYS = 5000;
const HEALTH_PROBE_PATHS = new Set(['/health', '/health/live', '/health/ready']);

/**
 * Declarative registry matching all 13 scoped route/app rate-limiter buckets across
 * legacy and /api/v1 mounts so `pipelinedAuthAndLimit` enforces both the global and
 * matching scoped bucket in a single Redis MULTI/EXEC round-trip.
 */
const ROUTE_RATE_LIMIT_POLICIES = [
  {
    scope: 'auth',
    methods: null,
    pattern: /^(?:\/api\/v1)?\/auth(?:\/|$)/,
    max: 15,
    windowMs: 60000,
  },
  {
    scope: 'webhook',
    methods: null,
    pattern: /^(?:\/api\/v1)?\/webhook(?:\/|$)/,
    max: 30,
    windowMs: 60000,
  },
  {
    scope: 'ai-coach',
    methods: null,
    pattern: /^(?:\/api\/v1|\/api)?\/ai(?:\/|$)/,
    max: 20,
    windowMs: 60000,
  },
  {
    scope: 'privacy',
    methods: null,
    pattern: /^(?:\/api\/v1)?\/privacy(?:\/|$)/,
    max: 5,
    windowMs: 60 * 60 * 1000,
  },
  {
    scope: 'crash-reports',
    methods: new Set(['POST']),
    pattern: /^(?:\/api\/v1)?\/crash-reports(?:\/|$)/,
    max: 30,
    windowMs: 15 * 60 * 1000,
  },
  {
    scope: 'meets-read',
    methods: new Set(['GET']),
    pattern: /^(?:\/api\/v1)?\/meets(?:\/|$)/,
    max: 60,
    windowMs: 60000,
  },
  {
    scope: 'gamification-read',
    methods: new Set(['GET']),
    pattern: /^(?:\/api\/v1|\/api)?\/gamification(?:\/|$)/,
    max: 60,
    windowMs: 60000,
  },
  {
    scope: 'gamification-write',
    methods: null,
    pattern: /^(?:\/api\/v1|\/api)?\/gamification(?:\/|$)/,
    max: 30,
    windowMs: 60000,
    excludeMethods: new Set(['GET']),
  },
  {
    scope: 'beacon-cheer',
    methods: new Set(['POST']),
    pattern: /^(?:\/api\/v1|\/api)?\/social\/beacon\/[^/]+\/cheer(?:\/|$)/,
    max: 20,
    windowMs: 60000,
  },
  {
    scope: 'beacon-read',
    methods: new Set(['GET']),
    pattern: /^(?:\/api\/v1|\/api)?\/social\/beacon(?:\/|$)/,
    max: 120,
    windowMs: 60000,
  },
  {
    scope: 'feed-read',
    methods: new Set(['GET']),
    pattern: /^(?:\/api\/v1|\/api)?\/social(?:\/|$)/,
    max: 60,
    windowMs: 60000,
  },
  {
    scope: 'social-write',
    methods: null,
    pattern: /^(?:\/api\/v1|\/api)?\/social(?:\/|$)/,
    max: 30,
    windowMs: 60000,
    excludeMethods: new Set(['GET']),
  },
  {
    scope: 'mapy-proxy',
    methods: null,
    pattern: /^(?:\/api\/v1|\/api)?\/mapy(?:\/|$)/,
    max: 60,
    windowMs: 60000,
  },
];

function resolveScopedRateLimitPolicy(method, path) {
  const upperMethod = String(method || 'GET').toUpperCase();
  const normalizedPath = String(path || '/');
  for (const policy of ROUTE_RATE_LIMIT_POLICIES) {
    if (policy.methods && !policy.methods.has(upperMethod)) continue;
    if (policy.excludeMethods && policy.excludeMethods.has(upperMethod)) continue;
    if (policy.pattern.test(normalizedPath)) {
      return {
        scope: policy.scope,
        max: policy.max,
        windowMs: policy.windowMs,
      };
    }
  }
  return null;
}

function redactClientKey(key) {
  return crypto
    .createHash('sha256')
    .update(String(key || 'anonymous'))
    .digest('hex')
    .slice(0, 12);
}

function resolveClientKey(req, userIdOverride = null) {
  const effectiveUid = userIdOverride || req.userId;
  if (effectiveUid) {
    return `user:${effectiveUid}`;
  }
  if (req.ip) {
    return `ip:${req.ip}`;
  }
  if (req.socket && req.socket.remoteAddress) {
    return `ip:${req.socket.remoteAddress}`;
  }
  return 'anonymous';
}

function sendRateLimitResponse(res, max, current, windowMs, next) {
  if (current > max) {
    res.setHeader('Retry-After', Math.ceil(windowMs / 1000));
    return res.status(429).json({
      error: 'Too many requests, please try again later.',
      limit: max,
      remaining: 0,
    });
  }
  res.setHeader('X-RateLimit-Limit', max);
  res.setHeader('X-RateLimit-Remaining', Math.max(0, max - current));
  return next();
}

function startSlidingWindowPruner(hits, windowMs) {
  // Clean memory periodically to prevent leaks (every 1 minute)
  setInterval(() => {
    const now = Date.now();
    for (const [key, timestamps] of hits.entries()) {
      const active = timestamps.filter((t) => now - t < windowMs);
      if (active.length === 0) {
        hits.delete(key);
      } else {
        hits.set(key, active);
      }
    }
  }, 60000).unref(); // unref so it doesn't keep node process alive
}

function applyInMemoryRateLimit(hits, key, windowMs, max, req, res, next) {
  const now = Date.now();

  if (!hits.has(key) && hits.size >= MAX_MEMORY_KEYS) {
    const oldestKey = hits.keys().next().value;
    if (oldestKey !== undefined) {
      hits.delete(oldestKey);
    }
  }

  const timestamps = hits.get(key) || [];
  const activeTimestamps = timestamps.filter((t) => now - t < windowMs);

  if (activeTimestamps.length >= max) {
    hits.set(key, activeTimestamps);
    const safePath = sanitizePath(req.originalUrl || req.path || '/');
    const clientHash = redactClientKey(key);
    console.warn(
      `⚠️ [RATE LIMIT EXCEEDED] ${clientHash} requested ${safePath} too frequently. Blocked.`
    );

    // Resilient background alert logging (redacted route + hashed client key)
    try {
      const { dbClient } = require('../core/database/DatabaseClient');
      const sql = `
          INSERT INTO system_alerts (alert_type, severity, message, details)
          VALUES ($1, $2, $3, $4)
        `;
      dbClient
        .query('RecordRateLimitAlert', sql, [
          'rate_limit_violation',
          'warning',
          `Rate limit exceeded for client:${clientHash} on path: ${safePath}`,
          JSON.stringify({
            clientHash,
            path: safePath,
            method: req.method,
            count: activeTimestamps.length,
          }),
        ])
        .catch(() => {});
    } catch (_) {}

    res.setHeader('Retry-After', Math.ceil(windowMs / 1000));
    return res.status(429).json({
      error: 'Too many requests, please try again later.',
      limit: max,
      remaining: 0,
    });
  }

  activeTimestamps.push(now);
  hits.set(key, activeTimestamps);

  res.setHeader('X-RateLimit-Limit', max);
  res.setHeader('X-RateLimit-Remaining', max - activeTimestamps.length);

  return next();
}

const rateLimiter = (options = {}) => {
  const windowMs = options.windowMs || 60000; // 1 minute
  const max = options.max || 60; // 60 requests per minute
  const scope = options.scope || 'default';

  const hits = new Map();
  startSlidingWindowPruner(hits, windowMs);

  return async (req, res, next) => {
    // Skip rate limiting in test suite runs and health probes
    if (process.env.NODE_ENV === 'test' || HEALTH_PROBE_PATHS.has(req.path)) {
      return next();
    }

    // Robust client key derivation: prioritize authenticated userId, then trusted IP
    const key = resolveClientKey(req);

    // 0. Reuse precomputed count when already pipelined by `pipelinedAuthAndLimit` (0 extra Redis RTTs)
    // and only when the precomputed client key matches the resolved key for this request.
    const precomputed = req._pipelinedRateLimits && req._pipelinedRateLimits[scope];
    if (precomputed && typeof precomputed.current === 'number' && precomputed.clientKey === key) {
      if (precomputed.current > max) {
        const safePath = sanitizePath(req.originalUrl || req.path || '/');
        const clientHash = redactClientKey(key);
        console.warn(
          `⚠️ [REDIS RATE LIMIT EXCEEDED] ${clientHash} requested ${safePath} too frequently (${precomputed.current}/${max}). Blocked.`
        );
      }
      return sendRateLimitResponse(res, max, precomputed.current, windowMs, next);
    }

    // 1. Distributed Redis rate limiting (if Redis is operational, bounded by 150ms timeout & circuit breaker)
    const {
      getRedisClient,
      withRedisTimeout,
      isRedisCircuitOpen,
      recordRedisFailure,
      recordRedisSuccess,
    } = require('../services/redisService');
    try {
      const redis = getRedisClient();
      if (redis && redis.isReady && !isRedisCircuitOpen()) {
        const redisKey = `ratelimit:${scope}:${key}`;
        let current;
        if (typeof redis.multi === 'function') {
          const results = await withRedisTimeout(
            redis.multi().incr(redisKey).pExpire(redisKey, windowMs, 'NX').exec(),
            150
          );
          current = Number(Array.isArray(results) ? results[0] : results);
        } else {
          current = await withRedisTimeout(redis.incr(redisKey), 150);
          if (current === 1 && typeof redis.pExpire === 'function') {
            await withRedisTimeout(redis.pExpire(redisKey, windowMs), 150);
          }
        }
        recordRedisSuccess();
        if (current > max) {
          const safePath = sanitizePath(req.originalUrl || req.path || '/');
          const clientHash = redactClientKey(key);
          console.warn(
            `⚠️ [REDIS RATE LIMIT EXCEEDED] ${clientHash} requested ${safePath} too frequently (${current}/${max}). Blocked.`
          );
        }
        return sendRateLimitResponse(res, max, current, windowMs, next);
      }
    } catch (_) {
      recordRedisFailure();
      // Fallback cleanly to bounded in-memory Map on Redis failure or timeout
    }

    // 2. High-resilience In-Memory Sliding Window Fallback (bounded to MAX_MEMORY_KEYS)
    return applyInMemoryRateLimit(hits, key, windowMs, max, req, res, next);
  };
};

/**
 * Combines `optionalAuth` revocation check and global rate limiting into a single
 * pipelined Redis RTT (`MULTI ... EXEC`) when Redis is ready and unblocked.
 * @param {{ windowMs?: number, max?: number, scope?: string }} [options]
 */
rateLimiter.pipelinedAuthAndLimit = (options = {}) => {
  const windowMs = options.windowMs || 60000;
  const max = options.max || 300;
  const scope = options.scope || 'global';

  const hits = new Map();
  startSlidingWindowPruner(hits, windowMs);

  return async (req, res, next) => {
    if (HEALTH_PROBE_PATHS.has(req.path)) {
      return next();
    }

    const TokenService = require('../services/tokenService');
    const { optionalAuth } = require('./auth');

    if (process.env.NODE_ENV === 'test') {
      return optionalAuth(req, res, next);
    }

    const authHeader = req.headers.authorization;
    const token = authHeader && authHeader.startsWith('Bearer ') ? authHeader.substring(7) : null;
    const decoded = token ? TokenService.verifyToken(token) : null;
    let activeDecoded = decoded;
    if (activeDecoded && token) {
      const memRevoked = TokenService.hasInMemoryRevocation(
        token,
        activeDecoded.userId,
        activeDecoded.iat
      );
      if (memRevoked.revoked) {
        activeDecoded = null;
      }
    }

    const key = resolveClientKey(req, activeDecoded ? activeDecoded.userId : null);
    const {
      getRedisClient,
      withRedisTimeout,
      isRedisCircuitOpen,
      recordRedisFailure,
      recordRedisSuccess,
    } = require('../services/redisService');

    try {
      const redis = getRedisClient();
      if (
        redis &&
        redis.isReady &&
        !isRedisCircuitOpen() &&
        typeof redis.multi === 'function' &&
        (!activeDecoded || TokenService.canUseFastPipeline())
      ) {
        const redisKey = `ratelimit:${scope}:${key}`;
        const scopedPolicy = resolveScopedRateLimitPolicy(req.method, req.path);
        const pipeline = redis.multi();
        let authMode = 'none';
        let revKeyCount = 0;

        if (activeDecoded && token) {
          const revKeys = TokenService.getRevocationKeys(token, activeDecoded.userId);
          revKeyCount = revKeys.length;
          if (typeof pipeline.mGet === 'function') {
            pipeline.mGet(revKeys);
            authMode = 'mget';
          } else if (typeof pipeline.get === 'function') {
            for (const revKey of revKeys) {
              pipeline.get(revKey);
            }
            authMode = 'gets';
          }
        }

        pipeline.incr(redisKey).pExpire(redisKey, windowMs, 'NX');
        const scopedRedisKey = scopedPolicy ? `ratelimit:${scopedPolicy.scope}:${key}` : null;
        if (scopedPolicy) {
          pipeline.incr(scopedRedisKey).pExpire(scopedRedisKey, scopedPolicy.windowMs, 'NX');
        }

        const results = await withRedisTimeout(pipeline.exec(), 150);
        recordRedisSuccess();

        const resArray = Array.isArray(results) ? results : [];
        let revValues = null;
        let incrIndex = 0;
        if (authMode === 'mget') {
          revValues = resArray[0];
          incrIndex = 1;
        } else if (authMode === 'gets') {
          revValues = resArray.slice(0, revKeyCount);
          incrIndex = revKeyCount;
        }

        let allowPrecomputedScoped = !activeDecoded;
        if (activeDecoded && token) {
          const cached = revValues
            ? TokenService.evaluateCachedRevocation(
                revValues,
                activeDecoded.userId,
                activeDecoded.iat
              )
            : { hit: false, revoked: false };
          if (cached.hit) {
            if (!cached.revoked) {
              req.userId = activeDecoded.userId;
              req._verifiedAuthToken = token;
              allowPrecomputedScoped = true;
              const db = req.app?.get?.('db') || null;
              if (typeof TokenService.maybeScheduleBackgroundRevocationRefresh === 'function') {
                TokenService.maybeScheduleBackgroundRevocationRefresh(db, redis);
              }
            } else {
              // Revoked JWT: do not charge the victim's user-keyed buckets.
              if (typeof redis.decr === 'function') {
                Promise.resolve(redis.decr(redisKey)).catch(() => {});
                if (scopedRedisKey) {
                  Promise.resolve(redis.decr(scopedRedisKey)).catch(() => {});
                }
              }
            }
          } else {
            const db = req.app?.get?.('db') || null;
            const { revoked, unavailable } = await TokenService.checkRevocation(
              token,
              activeDecoded.userId,
              activeDecoded.iat,
              db,
              { skipRedisRead: true, activeRedis: redis, backgroundHydrate: true }
            );
            if (!revoked && !unavailable) {
              req.userId = activeDecoded.userId;
              req._verifiedAuthToken = token;
              allowPrecomputedScoped = true;
            } else if (revoked && typeof redis.decr === 'function') {
              Promise.resolve(redis.decr(redisKey)).catch(() => {});
              if (scopedRedisKey) {
                Promise.resolve(redis.decr(scopedRedisKey)).catch(() => {});
              }
            }
          }
        }

        if (allowPrecomputedScoped && scopedPolicy && resArray.length > incrIndex + 2) {
          const scopedCurrent = Number(resArray[incrIndex + 2]);
          if (Number.isFinite(scopedCurrent)) {
            req._pipelinedRateLimits = req._pipelinedRateLimits || {};
            req._pipelinedRateLimits[scopedPolicy.scope] = {
              current: scopedCurrent,
              max: scopedPolicy.max,
              windowMs: scopedPolicy.windowMs,
              clientKey: key,
            };
          }
        }

        const current = Number(resArray[incrIndex] ?? results);
        if (current > max) {
          const safePath = sanitizePath(req.originalUrl || req.path || '/');
          const clientHash = redactClientKey(key);
          console.warn(
            `⚠️ [REDIS RATE LIMIT EXCEEDED] ${clientHash} requested ${safePath} too frequently (${current}/${max}). Blocked.`
          );
        }
        return sendRateLimitResponse(res, max, current, windowMs, next);
      }
    } catch (_) {
      recordRedisFailure();
    }

    if (!req.userId && activeDecoded && token) {
      const db = req.app?.get?.('db') || null;
      const { revoked, unavailable } = await TokenService.checkRevocation(
        token,
        activeDecoded.userId,
        activeDecoded.iat,
        db
      );
      if (!revoked && !unavailable) {
        req.userId = activeDecoded.userId;
        req._verifiedAuthToken = token;
      }
    }

    const fallbackKey = resolveClientKey(req);
    return applyInMemoryRateLimit(hits, fallbackKey, windowMs, max, req, res, next);
  };
};

rateLimiter.ROUTE_RATE_LIMIT_POLICIES = ROUTE_RATE_LIMIT_POLICIES;
rateLimiter.resolveScopedRateLimitPolicy = resolveScopedRateLimitPolicy;

module.exports = rateLimiter;

const MAX_MEMORY_KEYS = 5000;
const HEALTH_PROBE_PATHS = new Set(['/health', '/health/live', '/health/ready']);

const rateLimiter = (options = {}) => {
  const windowMs = options.windowMs || 60000; // 1 minute
  const max = options.max || 60; // 60 requests per minute
  const scope = options.scope || 'default';

  const hits = new Map();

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

  return async (req, res, next) => {
    // Skip rate limiting in test suite runs and health probes
    if (process.env.NODE_ENV === 'test' || HEALTH_PROBE_PATHS.has(req.path)) {
      return next();
    }

    // Robust client key derivation: prioritize authenticated userId, then trusted IP
    let key = 'anonymous';
    if (req.userId) {
      key = `user:${req.userId}`;
    } else if (req.ip) {
      key = `ip:${req.ip}`;
    } else if (req.socket && req.socket.remoteAddress) {
      key = `ip:${req.socket.remoteAddress}`;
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
          console.warn(
            `⚠️ [REDIS RATE LIMIT EXCEEDED] ${key} requested ${req.path} too frequently (${current}/${max}). Blocked.`
          );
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
    } catch (_) {
      recordRedisFailure();
      // Fallback cleanly to bounded in-memory Map on Redis failure or timeout
    }

    // 2. High-resilience In-Memory Sliding Window Fallback (bounded to MAX_MEMORY_KEYS)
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
      console.warn(
        `⚠️ [RATE LIMIT EXCEEDED] ${key} requested ${req.path} too frequently. Blocked.`
      );

      // Resilient background alert logging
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
            `Rate limit exceeded for IP: ${key} on path: ${req.path}`,
            JSON.stringify({
              ip: key,
              path: req.path,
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

    next();
  };
};

module.exports = rateLimiter;

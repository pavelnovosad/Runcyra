const { dbClient } = require('../database/DatabaseClient');

const KNOWN_FEATURE_NAMES = new Set([
  'auth',
  'activities',
  'stats',
  'webhook',
  'ai',
  'gamification',
  'nutrition',
  'social',
  'meets',
  'privacy',
  'api',
  'health',
  'dev',
  'root',
]);

const DB_THROTTLE_WINDOW_MS = 60 * 1000;
const MAX_THROTTLE_ENTRIES = 1000;
const recentFeatureWrites = new Map();

function normalizeFeatureName(reqPath) {
  const pathParts = String(reqPath || '')
    .split('/')
    .filter(Boolean);
  const candidate = pathParts[0] || 'root';
  return KNOWN_FEATURE_NAMES.has(candidate) ? candidate : 'other';
}

function shouldPersistFeatureWrite(userId, featureName, nowMs = Date.now()) {
  const key = `${userId}:${featureName}`;
  const lastWrite = recentFeatureWrites.get(key);
  if (lastWrite && nowMs - lastWrite < DB_THROTTLE_WINDOW_MS) {
    return false;
  }
  if (recentFeatureWrites.size >= MAX_THROTTLE_ENTRIES) {
    const oldestKey = recentFeatureWrites.keys().next().value;
    if (oldestKey !== undefined) {
      recentFeatureWrites.delete(oldestKey);
    }
  }
  recentFeatureWrites.set(key, nowMs);
  return true;
}

/**
 * Resilient Feature Usage Tracker Middleware
 */
const featureTracker = (req, res, next) => {
  const reqPath = String(req.path || '');
  if (reqPath === '/health' || reqPath === '/api/v1/health') {
    return next();
  }

  const featureName = normalizeFeatureName(reqPath);

  // Record bounded in-memory feature usage counters
  try {
    if (req.app) {
      const memoryUsage = req.app.get('memoryFeatureUsage') || {};
      memoryUsage[featureName] = (memoryUsage[featureName] || 0) + 1;
      req.app.set('memoryFeatureUsage', memoryUsage);
    }
  } catch (_) {}

  res.on('finish', () => {
    const userId = req.userId;
    if (!userId || res.statusCode >= 400) return;
    if (
      res.locals?.skipFeatureTracking ||
      (req.method === 'DELETE' && (reqPath === '/privacy/me' || reqPath === '/api/v1/privacy/me'))
    ) {
      return;
    }
    if (!shouldPersistFeatureWrite(userId, featureName)) return;

    const sql = `
      INSERT INTO feature_usage (user_id, feature_name, accessed_at)
      VALUES ($1, $2, NOW())
      ON CONFLICT DO NOTHING;
    `;
    dbClient.query('RecordFeatureUsage', sql, [userId, featureName]).catch((err) => {
      debugLog(
        `[TELEMETRY FAILURE] Failed to log feature usage metric for '${featureName}': ${err.message}`
      );
    });
  });

  next();
};

function debugLog(message) {
  if (process.env.NODE_ENV !== 'production') {
    console.log(message);
  }
}

featureTracker._resetForTesting = () => recentFeatureWrites.clear();
featureTracker._normalizeFeatureName = normalizeFeatureName;

module.exports = featureTracker;

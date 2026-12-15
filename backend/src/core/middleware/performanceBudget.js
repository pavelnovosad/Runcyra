const { sanitizeRoute } = require('../../utils/sanitizeRoute');

const ALERT_THROTTLE_MS = 60 * 1000;
const MAX_ALERT_ROUTES = 200;
const recentRouteAlerts = new Map();

function shouldEmitLatencyAlert(routePath, nowMs = Date.now()) {
  const lastAlert = recentRouteAlerts.get(routePath);
  if (lastAlert && nowMs - lastAlert < ALERT_THROTTLE_MS) {
    return false;
  }
  if (recentRouteAlerts.size >= MAX_ALERT_ROUTES) {
    const oldestKey = recentRouteAlerts.keys().next().value;
    if (oldestKey !== undefined) {
      recentRouteAlerts.delete(oldestKey);
    }
  }
  recentRouteAlerts.set(routePath, nowMs);
  return true;
}

const performanceBudget = (req, res, next) => {
  const reqPath = String(req.path || '');
  if (reqPath === '/health' || reqPath === '/api/v1/health') {
    return next();
  }

  const start = process.hrtime();
  let headersCalculated = false;

  const calculateAndSetHeaders = () => {
    if (headersCalculated) return;
    headersCalculated = true;

    const routePath = sanitizeRoute(req);
    const diff = process.hrtime(start);
    const durationMs = Math.round((diff[0] * 1e9 + diff[1]) / 1e6);

    // Determine performance budget based on route type
    let budgetMs = 50; // default for general read/write routes

    if (routePath.includes('/sync') || routePath.includes('/leaderboard')) {
      budgetMs = 150;
    } else if (routePath.includes('/ai/predict') || routePath.includes('/ai')) {
      budgetMs = 300;
    }

    if (durationMs > budgetMs) {
      if (shouldEmitLatencyAlert(routePath)) {
        console.warn(
          `⚠️ [PERFORMANCE VIOLATION] [${req.method}] ${routePath} took ${durationMs}ms (Budget: ${budgetMs}ms)`
        );

        const { raiseSystemAlert } = require('../../utils/alerts');
        raiseSystemAlert(
          'latency_alert',
          'warning',
          `Performance budget violated on [${req.method}] ${routePath}: took ${durationMs}ms (Budget: ${budgetMs}ms)`,
          {
            method: req.method,
            route: routePath,
            durationMs,
            budgetMs,
          }
        ).catch((err) => {
          console.error(
            '[LATENCY ALERT ERROR] Failed to raise system alert for performance budget violation:',
            err.message
          );
        });
      }

      if (!res.headersSent) {
        res.setHeader('X-Performance-Budget-Violated', 'true');
        res.setHeader('X-Performance-Duration-Ms', durationMs.toString());
      }
    } else if (!res.headersSent) {
      res.setHeader('X-Performance-Duration-Ms', durationMs.toString());
    }
  };

  const originalWriteHead = res.writeHead;
  res.writeHead = function (...args) {
    calculateAndSetHeaders();
    return originalWriteHead.apply(this, args);
  };

  next();
};

performanceBudget._resetForTesting = () => recentRouteAlerts.clear();

module.exports = performanceBudget;

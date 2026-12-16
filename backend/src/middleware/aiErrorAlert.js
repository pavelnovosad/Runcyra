/**
 * AI Error Alert Middleware
 * Intercepts AI routes responding with 500 and triggers a sanitized system alert.
 */
const { raiseSystemAlert } = require('../utils/alerts');
const { sanitizePath } = require('../utils/sanitizeRoute');

module.exports = (req, res, next) => {
  const originalJson = res.json;

  res.json = function (body) {
    if (res.statusCode >= 500) {
      const rawUrl = req.originalUrl || req.path || '/';
      const safePath = sanitizePath(rawUrl);
      if (safePath.includes('/ai')) {
        const safeError =
          typeof body?.error === 'string' && body.error.trim()
            ? body.error.trim().slice(0, 120)
            : 'Internal error';
        raiseSystemAlert('ai_failure', 'error', `AI endpoint [${req.method}] ${safePath} failed`, {
          method: req.method,
          path: safePath,
          statusCode: res.statusCode,
          error: safeError,
        }).catch((err) => {
          console.error(
            '[AI ALERT ERROR] Failed to raise system alert for AI failure:',
            err.message
          );
        });
      }
    }
    return originalJson.apply(this, arguments);
  };

  next();
};

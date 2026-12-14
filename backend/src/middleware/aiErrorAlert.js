/**
 * AI Error Alert Middleware
 * Intercepts AI routes responding with 500 and triggers a system alert.
 */
const { raiseSystemAlert } = require('../utils/alerts');

module.exports = (req, res, next) => {
  const originalJson = res.json;

  res.json = function (body) {
    if (res.statusCode >= 500) {
      const path = req.originalUrl || req.path;
      if (path.includes('/ai')) {
        raiseSystemAlert(
          'ai_failure',
          'error',
          `AI endpoint [${req.method}] ${path} failed: ${body?.error || 'Unknown error'}`,
          {
            method: req.method,
            path: path,
            error: body?.error,
            body: req.body,
          }
        ).catch((err) => {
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

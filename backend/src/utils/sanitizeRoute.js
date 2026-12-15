/**
 * Strips query parameters (e.g. hub.verify_token, Strava OAuth code/state) and
 * redacts sensitive path-embedded bearer tokens (e.g. live beacon `:token`).
 * @param {string} rawPath
 * @returns {string}
 */
function sanitizePath(rawPath) {
  const withoutQuery = String(rawPath || '')
    .split('?')[0]
    .split('#')[0];
  return withoutQuery
    .replace(/(\/beacon\/)([^/?#]+)/gi, '$1:token')
    .replace(/\/[A-Za-z0-9_-]{24,}(?=\/|$)/g, '/:redacted');
}

/**
 * Returns a redacted, parameter-safe route path for logging and telemetry.
 * Prefers Express's matched route template when available.
 * @param {import('express').Request} req
 * @returns {string}
 */
function sanitizeRoute(req) {
  if (!req) return '';
  if (req.route && typeof req.route.path === 'string') {
    return `${req.baseUrl || ''}${req.route.path}`;
  }
  return sanitizePath(req.originalUrl || req.path || '');
}

module.exports = {
  sanitizePath,
  sanitizeRoute,
};

/**
 * Request ID Middleware
 * Tags each incoming request with a unique X-Request-ID trace tag
 */

const { randomUUID } = require('crypto');

module.exports = (req, res, next) => {
  const requestId = req.headers['x-request-id'] || randomUUID();
  req.id = requestId;
  res.setHeader('x-request-id', requestId);
  next();
};

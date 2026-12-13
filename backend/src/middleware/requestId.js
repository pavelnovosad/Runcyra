/**
 * Request ID Middleware
 * Tags each incoming request with a unique X-Request-ID trace tag
 */

const { v4: uuidv4 } = require('uuid');

module.exports = (req, res, next) => {
  const requestId = req.headers['x-request-id'] || uuidv4();
  req.id = requestId;
  res.setHeader('x-request-id', requestId);
  next();
};

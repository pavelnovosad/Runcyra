const TokenService = require('../services/tokenService');

/**
 * Middleware to verify JWT token and reject blacklisted (logged out) sessions.
 */
const authenticate = async (req, res, next) => {
  const authHeader = req.headers.authorization;

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'No token provided' });
  }

  const token = authHeader.substring(7);

  if (req.userId && req._verifiedAuthToken === token) {
    return next();
  }

  // Verify token is not blacklisted
  const isBlacklisted = await TokenService.isTokenBlacklisted(token);
  if (isBlacklisted) {
    return res.status(401).json({ error: 'Token has been revoked (logged out)' });
  }

  const decoded = TokenService.verifyToken(token);
  if (!decoded) {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }

  const isUserRevoked = await TokenService.isUserTokenRevoked(decoded.userId, decoded.iat);
  if (isUserRevoked) {
    return res.status(401).json({ error: 'All user tokens have been revoked' });
  }

  req.userId = decoded.userId;
  next();
};

/**
 * Optional authentication - doesn't fail if no token, but verifies session and blacklist if present.
 */
const optionalAuth = async (req, res, next) => {
  const authHeader = req.headers.authorization;

  if (authHeader && authHeader.startsWith('Bearer ')) {
    const token = authHeader.substring(7);
    
    // Check blacklist first
    const isBlacklisted = await TokenService.isTokenBlacklisted(token);
    if (!isBlacklisted) {
      const decoded = TokenService.verifyToken(token);
      if (decoded) {
        const isUserRevoked = await TokenService.isUserTokenRevoked(decoded.userId, decoded.iat);
        if (!isUserRevoked) {
          req.userId = decoded.userId;
          req._verifiedAuthToken = token;
        }
      }
    }
  }

  next();
};

module.exports = {
  authenticate,
  optionalAuth,
};

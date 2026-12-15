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

  const decoded = TokenService.verifyToken(token);
  if (!decoded) {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }

  const db = req.app?.get?.('db') || null;
  const { revoked, reason, unavailable } = await TokenService.checkRevocation(
    token,
    decoded.userId,
    decoded.iat,
    db
  );
  if (unavailable) {
    return res
      .status(503)
      .json({ error: 'Authentication revocation service temporarily unavailable' });
  }
  if (revoked) {
    return res.status(401).json({
      error:
        reason === 'token'
          ? 'Token has been revoked (logged out)'
          : 'All user tokens have been revoked',
    });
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
    const decoded = TokenService.verifyToken(token);
    if (decoded) {
      const db = req.app?.get?.('db') || null;
      const { revoked, unavailable } = await TokenService.checkRevocation(
        token,
        decoded.userId,
        decoded.iat,
        db
      );
      if (!revoked && !unavailable) {
        req.userId = decoded.userId;
        req._verifiedAuthToken = token;
      }
    }
  }

  next();
};

module.exports = {
  authenticate,
  optionalAuth,
};

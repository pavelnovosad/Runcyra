const jwt = require('jsonwebtoken');
const config = require('../config/strava');
const { getRedisClient, withRedisTimeout } = require('./redisService');

// In-memory fallback blacklist for offline or local dev instances
const memoryBlacklist = new Set();
const memoryRevokedUsers = new Map();

function recordInMemoryBlacklist(token, remainingSeconds) {
  memoryBlacklist.add(token);
  const delayMs = Math.min(remainingSeconds * 1000, 2147483647);
  setTimeout(() => {
    memoryBlacklist.delete(token);
  }, delayMs).unref();
}

class TokenService {
  /**
   * Generate JWT token for user
   */
  static generateToken(userId) {
    return jwt.sign(
      { userId },
      config.jwt.secret,
      { algorithm: 'HS256', expiresIn: config.jwt.expiresIn }
    );
  }

  /**
   * Verify JWT token
   */
  static verifyToken(token) {
    try {
      return jwt.verify(token, config.jwt.secret, { algorithms: ['HS256'] });
    } catch (error) {
      return null;
    }
  }

  /**
   * Decode token without verification (for debugging)
   */
  static decodeToken(token) {
    return jwt.decode(token);
  }

  /**
   * Revokes a JWT token by storing it in the blacklist until its expiration date.
   */
  static async blacklistToken(token) {
    let remainingSeconds = 0;
    try {
      const decoded = jwt.decode(token);
      if (!decoded || !decoded.exp) return;

      remainingSeconds = decoded.exp - Math.floor(Date.now() / 1000);
      if (remainingSeconds <= 0) return;

      const redis = getRedisClient();
      if (redis && redis.isReady) {
        await withRedisTimeout(
          redis.set(`blacklist:${token}`, '1', { EX: remainingSeconds }),
          150
        );
        console.log(`✓ TokenService: Token blacklisted in Redis for ${remainingSeconds}s.`);
      } else {
        recordInMemoryBlacklist(token, remainingSeconds);
        console.log(`✓ TokenService: Token blacklisted in-memory for ${remainingSeconds}s.`);
      }
    } catch (err) {
      if (remainingSeconds > 0) {
        recordInMemoryBlacklist(token, remainingSeconds);
      }
      console.warn(`⚠️ TokenService blacklist error (using memory fallback): ${err.message}`);
    }
  }

  /**
   * Checks if a token signature has been revoked.
   */
  static async isTokenBlacklisted(token) {
    if (memoryBlacklist.has(token)) {
      return true;
    }
    try {
      const redis = getRedisClient();
      if (redis && redis.isReady) {
        const value = await withRedisTimeout(redis.get(`blacklist:${token}`), 150);
        return value !== null;
      }
      return false;
    } catch (_) {
      return memoryBlacklist.has(token);
    }
  }

  /**
   * Revokes all active JWTs for a user issued up to the current timestamp
   * (e.g., on GDPR account erasure or credential compromise).
   */
  static async revokeAllUserTokens(userId) {
    if (!userId) return;
    const revokedAtSeconds = Math.floor(Date.now() / 1000);
    memoryRevokedUsers.set(String(userId), revokedAtSeconds);
    try {
      const redis = getRedisClient();
      if (redis && redis.isReady) {
        // Keep revocation marker for 30 days (exceeding standard JWT TTL)
        await withRedisTimeout(
          redis.set(`revoked_user:${userId}`, String(revokedAtSeconds), {
            EX: 30 * 24 * 60 * 60,
          }),
          150
        );
      }
    } catch (_) {
      // In-memory fallback already updated above
    }
  }

  /**
   * Checks whether a user's tokens were globally revoked at or after `iat`.
   */
  static async isUserTokenRevoked(userId, iat) {
    if (!userId) return false;
    const key = String(userId);
    const tokenIssuedAt = typeof iat === 'number' ? iat : 0;
    const localRevokedAt = memoryRevokedUsers.get(key);
    if (localRevokedAt !== undefined && tokenIssuedAt <= localRevokedAt) {
      return true;
    }
    try {
      const redis = getRedisClient();
      if (redis && redis.isReady) {
        const value = await withRedisTimeout(redis.get(`revoked_user:${key}`), 150);
        if (value !== null) {
          const redisRevokedAt = Number(value);
          if (Number.isFinite(redisRevokedAt) && tokenIssuedAt <= redisRevokedAt) {
            return true;
          }
        }
      }
    } catch (_) {
      // Fallback already checked above
    }
    return false;
  }
}

module.exports = TokenService;

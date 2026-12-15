const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const config = require('../config/strava');
const { getRedisClient, withRedisTimeout } = require('./redisService');

function hashToken(token) {
  return crypto.createHash('sha256').update(String(token)).digest('hex');
}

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
    return jwt.sign({ userId }, config.jwt.secret, {
      algorithm: 'HS256',
      expiresIn: config.jwt.expiresIn,
    });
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
  static async blacklistToken(token, db = null) {
    let remainingSeconds = 0;
    try {
      const decoded = jwt.decode(token);
      if (!decoded || !decoded.exp) return;

      remainingSeconds = decoded.exp - Math.floor(Date.now() / 1000);
      if (remainingSeconds <= 0) return;

      recordInMemoryBlacklist(token, remainingSeconds);

      try {
        const redis = getRedisClient();
        if (redis && redis.isReady) {
          await withRedisTimeout(
            redis.set(`blacklist:${token}`, '1', { EX: remainingSeconds }),
            150
          );
          console.log(`✓ TokenService: Token blacklisted in Redis for ${remainingSeconds}s.`);
        } else {
          console.log(`✓ TokenService: Token blacklisted in-memory for ${remainingSeconds}s.`);
        }
      } catch (redisErr) {
        console.warn(`⚠️ TokenService Redis blacklist error: ${redisErr.message}`);
      }

      if (db && typeof db.query === 'function') {
        try {
          const revokedAt = Math.floor(Date.now() / 1000);
          const expiresAt = new Date(decoded.exp * 1000).toISOString();
          await db.query(
            `INSERT INTO public.token_revocations (revocation_key, user_id, revoked_at, expires_at)
             VALUES ($1, $2, $3, $4)
             ON CONFLICT (revocation_key) DO UPDATE SET
               revoked_at = GREATEST(public.token_revocations.revoked_at, EXCLUDED.revoked_at),
               expires_at = GREATEST(public.token_revocations.expires_at, EXCLUDED.expires_at)`,
            [
              `token:${hashToken(token)}`,
              decoded.userId ? String(decoded.userId) : null,
              revokedAt,
              expiresAt,
            ]
          );
        } catch (dbErr) {
          console.warn(`⚠️ TokenService DB blacklist warning: ${dbErr.message}`);
        }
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
  static async revokeAllUserTokens(userId, db = null) {
    if (!userId) return;
    const key = String(userId);
    const revokedAtSeconds = Math.floor(Date.now() / 1000);
    memoryRevokedUsers.set(key, revokedAtSeconds);
    try {
      const redis = getRedisClient();
      if (redis && redis.isReady) {
        // Keep revocation marker for 30 days (exceeding standard JWT TTL)
        await withRedisTimeout(
          redis.set(`revoked_user:${key}`, String(revokedAtSeconds), {
            EX: 30 * 24 * 60 * 60,
          }),
          150
        );
      }
    } catch (_) {
      // In-memory fallback already updated above
    }

    if (db && typeof db.query === 'function') {
      try {
        const expiresAt = new Date((revokedAtSeconds + 30 * 24 * 60 * 60) * 1000).toISOString();
        await db.query(
          `INSERT INTO public.token_revocations (revocation_key, user_id, revoked_at, expires_at)
           VALUES ($1, $2, $3, $4)
           ON CONFLICT (revocation_key) DO UPDATE SET
             revoked_at = GREATEST(public.token_revocations.revoked_at, EXCLUDED.revoked_at),
             expires_at = GREATEST(public.token_revocations.expires_at, EXCLUDED.expires_at)`,
          [`user:${key}`, key, revokedAtSeconds, expiresAt]
        );
      } catch (dbErr) {
        console.warn(`⚠️ TokenService DB user revocation warning: ${dbErr.message}`);
      }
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

  /**
   * Combined token + user revocation check in a single Redis mGet round-trip,
   * with PostgreSQL fallback when Redis is unavailable.
   * @param {string} token
   * @param {string|number} userId
   * @param {number} [iat]
   * @param {{ query: Function } | null} [db]
   * @returns {Promise<{ revoked: boolean, reason?: 'token' | 'user' }>}
   */
  static async checkRevocation(token, userId, iat, db = null) {
    if (
      this.isTokenBlacklisted !== defaultIsTokenBlacklisted ||
      this.isUserTokenRevoked !== defaultIsUserTokenRevoked
    ) {
      if (await this.isTokenBlacklisted(token)) {
        return { revoked: true, reason: 'token' };
      }
      if (await this.isUserTokenRevoked(userId, iat)) {
        return { revoked: true, reason: 'user' };
      }
      return { revoked: false };
    }

    if (memoryBlacklist.has(token)) {
      return { revoked: true, reason: 'token' };
    }

    const key = userId ? String(userId) : '';
    const tokenIssuedAt = typeof iat === 'number' ? iat : 0;
    if (key) {
      const localRevokedAt = memoryRevokedUsers.get(key);
      if (localRevokedAt !== undefined && tokenIssuedAt <= localRevokedAt) {
        return { revoked: true, reason: 'user' };
      }
    }

    try {
      const redis = getRedisClient();
      if (redis && redis.isReady) {
        const keys = key ? [`blacklist:${token}`, `revoked_user:${key}`] : [`blacklist:${token}`];
        const values = await withRedisTimeout(redis.mGet(keys), 150);
        if (Array.isArray(values)) {
          if (values[0] !== null && values[0] !== undefined) {
            return { revoked: true, reason: 'token' };
          }
          if (key && values[1] !== null && values[1] !== undefined) {
            const redisRevokedAt = Number(values[1]);
            if (Number.isFinite(redisRevokedAt) && tokenIssuedAt <= redisRevokedAt) {
              return { revoked: true, reason: 'user' };
            }
          }
        }
      }
    } catch (_) {
      // Fall through to PostgreSQL revocation table
    }

    if (db && typeof db.query === 'function') {
      try {
        const tokenKey = `token:${hashToken(token)}`;
        const userKey = key ? `user:${key}` : '';
        const res = await db.query(
          `SELECT revocation_key, revoked_at, expires_at
           FROM public.token_revocations
           WHERE revocation_key IN ($1, $2) AND expires_at > NOW()`,
          [tokenKey, userKey]
        );
        for (const row of res?.rows || []) {
          if (row.revocation_key === tokenKey) {
            const expiresMs = row.expires_at ? new Date(row.expires_at).getTime() : 0;
            const ttlSeconds = expiresMs
              ? Math.max(1, Math.floor((expiresMs - Date.now()) / 1000))
              : 3600;
            recordInMemoryBlacklist(token, ttlSeconds);
            try {
              const redis = getRedisClient();
              if (redis && redis.isReady) {
                await withRedisTimeout(
                  redis.set(`blacklist:${token}`, '1', { EX: ttlSeconds }),
                  150
                );
              }
            } catch (_) {}
            return { revoked: true, reason: 'token' };
          }
          if (userKey && row.revocation_key === userKey) {
            const dbRevokedAt = Number(row.revoked_at);
            if (Number.isFinite(dbRevokedAt)) {
              const existing = memoryRevokedUsers.get(key);
              if (existing === undefined || dbRevokedAt > existing) {
                memoryRevokedUsers.set(key, dbRevokedAt);
              }
              try {
                const redis = getRedisClient();
                if (redis && redis.isReady) {
                  await withRedisTimeout(
                    redis.set(`revoked_user:${key}`, String(dbRevokedAt), {
                      EX: 30 * 24 * 60 * 60,
                    }),
                    150
                  );
                }
              } catch (_) {}
              if (tokenIssuedAt <= dbRevokedAt) {
                return { revoked: true, reason: 'user' };
              }
            }
          }
        }
      } catch (_) {
        // Ignore missing table / transient DB failure
      }
    }

    return { revoked: false };
  }
}

const defaultIsTokenBlacklisted = TokenService.isTokenBlacklisted;
const defaultIsUserTokenRevoked = TokenService.isUserTokenRevoked;

module.exports = TokenService;

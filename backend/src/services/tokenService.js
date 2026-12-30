const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const config = require('../config/strava');
const { isProductionLikeEnv } = require('../utils/runtimeEnv');
const {
  getRedisClient,
  withRedisTimeout,
  isRedisCircuitOpen,
  recordRedisFailure,
  recordRedisSuccess,
} = require('./redisService');

const REVOCATION_SYNC_SENTINEL_KEY = 'revocation_synced';
const REVOCATION_SYNC_TTL_SECONDS = 90;
const REVOCATION_SOFT_REFRESH_MS = 60 * 1000;
const HYDRATE_BATCH_SIZE = 1000;
const HYDRATE_PIPELINE_CHUNK = 100;
const HYDRATE_MAX_PAGES = 50;
let redisNeedsRehydrate = false;
let rehydrateInFlight = null;
let lastHydratedAtMs = 0;
const pendingRedisSyncKeys = new Map();
let pendingSyncFlushListenerAttached = false;
let pendingSyncTimer = null;

async function bestEffortClearSentinel(redisClient) {
  if (!redisClient || !redisClient.isReady) return false;
  try {
    await withRedisTimeout(redisClient.del(REVOCATION_SYNC_SENTINEL_KEY), 150);
    return true;
  } catch (_) {
    return false;
  }
}

function schedulePendingRevocationFlush(redisClient, redisKey, value, exSeconds) {
  if (pendingRedisSyncKeys.size < 500) {
    pendingRedisSyncKeys.set(redisKey, { value, exSeconds });
  }
  const flushPending = async () => {
    const active = redisClient && redisClient.isReady ? redisClient : getRedisClient();
    if (!active || !active.isReady || pendingRedisSyncKeys.size === 0) return;
    try {
      await withRedisTimeout(active.del(REVOCATION_SYNC_SENTINEL_KEY), 150);
      const entries = Array.from(pendingRedisSyncKeys.entries());
      for (let i = 0; i < entries.length; i += HYDRATE_PIPELINE_CHUNK) {
        const chunk = entries.slice(i, i + HYDRATE_PIPELINE_CHUNK);
        if (typeof active.multi === 'function') {
          const multi = active.multi();
          for (const [k, item] of chunk) {
            multi.set(k, item.value, { EX: item.exSeconds });
          }
          await withRedisTimeout(multi.exec(), 1500);
        } else {
          await Promise.all(
            chunk.map(([k, item]) =>
              withRedisTimeout(active.set(k, item.value, { EX: item.exSeconds }), 150)
            )
          );
        }
        for (const [k] of chunk) {
          pendingRedisSyncKeys.delete(k);
        }
      }
      if (pendingRedisSyncKeys.size === 0) {
        redisNeedsRehydrate = false;
      }
    } catch (_) {
      // Retain pending revocations until Redis stabilizes
    }
  };
  if (redisClient && typeof redisClient.once === 'function' && !pendingSyncFlushListenerAttached) {
    pendingSyncFlushListenerAttached = true;
    redisClient.once('ready', () => {
      pendingSyncFlushListenerAttached = false;
      flushPending();
    });
  }
  if (!pendingSyncTimer && process.env.NODE_ENV !== 'test') {
    pendingSyncTimer = setTimeout(() => {
      pendingSyncTimer = null;
      if (pendingRedisSyncKeys.size > 0) flushPending();
    }, 2000);
    if (typeof pendingSyncTimer.unref === 'function') {
      pendingSyncTimer.unref();
    }
  }
}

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

      const redisTask = (async () => {
        let redisClientForClear = null;
        try {
          const redis = getRedisClient();
          redisClientForClear = redis;
          if (redis && redis.isReady) {
            await withRedisTimeout(
              redis.set(`blacklist:${token}`, '1', { EX: remainingSeconds }),
              150
            );
            recordRedisSuccess();
            console.log(`✓ TokenService: Token blacklisted in Redis for ${remainingSeconds}s.`);
          } else {
            redisNeedsRehydrate = true;
            schedulePendingRevocationFlush(redis, `blacklist:${token}`, '1', remainingSeconds);
            console.log(`✓ TokenService: Token blacklisted in-memory for ${remainingSeconds}s.`);
          }
        } catch (redisErr) {
          recordRedisFailure();
          redisNeedsRehydrate = true;
          await bestEffortClearSentinel(redisClientForClear);
          schedulePendingRevocationFlush(
            redisClientForClear,
            `blacklist:${token}`,
            '1',
            remainingSeconds
          );
          console.warn(`⚠️ TokenService Redis blacklist error: ${redisErr.message}`);
        }
      })();

      const dbTask =
        db && typeof db.query === 'function'
          ? (async () => {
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
            })()
          : Promise.resolve();

      await Promise.all([redisTask, dbTask]);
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
    const redisTask = (async () => {
      let redisClientForClear = null;
      try {
        const redis = getRedisClient();
        redisClientForClear = redis;
        if (redis && redis.isReady) {
          // Keep revocation marker for 30 days (exceeding standard JWT TTL)
          await withRedisTimeout(
            redis.set(`revoked_user:${key}`, String(revokedAtSeconds), {
              EX: 30 * 24 * 60 * 60,
            }),
            150
          );
          recordRedisSuccess();
        } else {
          redisNeedsRehydrate = true;
          schedulePendingRevocationFlush(
            redis,
            `revoked_user:${key}`,
            String(revokedAtSeconds),
            30 * 24 * 60 * 60
          );
        }
      } catch (_) {
        recordRedisFailure();
        redisNeedsRehydrate = true;
        await bestEffortClearSentinel(redisClientForClear);
        schedulePendingRevocationFlush(
          redisClientForClear,
          `revoked_user:${key}`,
          String(revokedAtSeconds),
          30 * 24 * 60 * 60
        );
        // In-memory fallback already updated above
      }
    })();

    const dbTask =
      db && typeof db.query === 'function'
        ? (async () => {
            try {
              const expiresAt = new Date(
                (revokedAtSeconds + 30 * 24 * 60 * 60) * 1000
              ).toISOString();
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
          })()
        : Promise.resolve();

    await Promise.all([redisTask, dbTask]);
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
   * Re-hydrates active PostgreSQL revocations into Redis using single-flight coalescing
   * and sets the `revocation_synced` sentinel so subsequent checks avoid DB queries.
   */
  static async _hydrateFromDbToRedis(
    db,
    redis,
    { batchSize = HYDRATE_BATCH_SIZE, maxPages = HYDRATE_MAX_PAGES } = {}
  ) {
    if (!db || typeof db.query !== 'function' || !redis || !redis.isReady || isRedisCircuitOpen()) {
      return { drainedCompletely: false };
    }
    if (rehydrateInFlight) {
      return rehydrateInFlight;
    }
    rehydrateInFlight = (async () => {
      try {
        let cursor = '';
        let drainedCompletely = false;
        const nowMs = Date.now();

        for (let page = 0; page < maxPages; page++) {
          const res = await db.query(
            `SELECT revocation_key, revoked_at, expires_at
             FROM public.token_revocations
             WHERE expires_at > NOW() AND revocation_key > $1
             ORDER BY revocation_key ASC
             LIMIT $2`,
            [cursor, batchSize]
          );
          const rows = res?.rows || [];
          const writeOps = [];

          for (const row of rows) {
            const rKey = String(row.revocation_key || '');
            const expMs = row.expires_at ? new Date(row.expires_at).getTime() : 0;
            const ttlSec = expMs ? Math.max(1, Math.floor((expMs - nowMs) / 1000)) : 3600;
            if (rKey.startsWith('token:')) {
              const tokenHash = rKey.slice('token:'.length);
              if (tokenHash) {
                writeOps.push([`blacklist_hash:${tokenHash}`, '1', ttlSec]);
              }
            } else if (rKey.startsWith('user:')) {
              const uid = rKey.slice('user:'.length);
              const dbRevokedAt = Number(row.revoked_at);
              if (uid && Number.isFinite(dbRevokedAt)) {
                const existing = memoryRevokedUsers.get(uid);
                if (existing === undefined || dbRevokedAt > existing) {
                  memoryRevokedUsers.set(uid, dbRevokedAt);
                }
                writeOps.push([`revoked_user:${uid}`, String(dbRevokedAt), ttlSec]);
              }
            }
          }

          if (writeOps.length > 0) {
            if (typeof redis.multi === 'function') {
              for (let offset = 0; offset < writeOps.length; offset += HYDRATE_PIPELINE_CHUNK) {
                const chunk = writeOps.slice(offset, offset + HYDRATE_PIPELINE_CHUNK);
                const pipeline = redis.multi();
                for (const [k, v, ttlSec] of chunk) {
                  pipeline.set(k, v, { EX: ttlSec });
                }
                await withRedisTimeout(pipeline.exec(), 150);
              }
            } else {
              for (let offset = 0; offset < writeOps.length; offset += HYDRATE_PIPELINE_CHUNK) {
                const chunk = writeOps.slice(offset, offset + HYDRATE_PIPELINE_CHUNK);
                await withRedisTimeout(
                  Promise.all(chunk.map(([k, v, ttlSec]) => redis.set(k, v, { EX: ttlSec }))),
                  150
                );
              }
            }
          }

          if (rows.length < batchSize) {
            drainedCompletely = true;
            break;
          }
          const nextCursor = String(rows[rows.length - 1]?.revocation_key || '');
          if (!nextCursor || nextCursor <= cursor) {
            break;
          }
          cursor = nextCursor;
        }

        if (drainedCompletely) {
          await withRedisTimeout(
            redis.set(REVOCATION_SYNC_SENTINEL_KEY, '1', { EX: REVOCATION_SYNC_TTL_SECONDS }),
            150
          );
          recordRedisSuccess();
          redisNeedsRehydrate = false;
          lastHydratedAtMs = Date.now();
        } else {
          await bestEffortClearSentinel(redis);
          redisNeedsRehydrate = true;
        }
        return { drainedCompletely };
      } catch (_) {
        // Leave redisNeedsRehydrate untouched; retry naturally on next miss
        return { drainedCompletely: false };
      }
    })().finally(() => {
      rehydrateInFlight = null;
    });
    return rehydrateInFlight;
  }

  /**
   * Returns true when revocation hooks are unstubbed and no Redis rehydration is pending.
   * @returns {boolean}
   */
  static canUseFastPipeline() {
    return (
      this.isTokenBlacklisted === defaultIsTokenBlacklisted &&
      this.isUserTokenRevoked === defaultIsUserTokenRevoked &&
      !redisNeedsRehydrate
    );
  }

  /**
   * Checks process-local revocation caches synchronously without I/O.
   * @param {string} token
   * @param {string|number} userId
   * @param {number} [iat]
   * @returns {{ revoked: boolean, reason?: 'token' | 'user' }}
   */
  static hasInMemoryRevocation(token, userId, iat) {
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
    return { revoked: false };
  }

  /**
   * Returns the ordered Redis keys inspected during revocation checks.
   * @param {string} token
   * @param {string|number} userId
   * @returns {string[]}
   */
  static getRevocationKeys(token, userId) {
    const tokenHash = hashToken(token);
    const key = userId ? String(userId) : '';
    return key
      ? [
          `blacklist:${token}`,
          `blacklist_hash:${tokenHash}`,
          `revoked_user:${key}`,
          REVOCATION_SYNC_SENTINEL_KEY,
        ]
      : [`blacklist:${token}`, `blacklist_hash:${tokenHash}`, REVOCATION_SYNC_SENTINEL_KEY];
  }

  /**
   * Evaluates mGet/pipelined Redis values produced for `getRevocationKeys`.
   * @param {unknown} values
   * @param {string|number} userId
   * @param {number} [iat]
   * @returns {{ hit: boolean, revoked: boolean, reason?: 'token' | 'user' }}
   */
  static evaluateCachedRevocation(values, userId, iat) {
    if (!Array.isArray(values)) {
      return { hit: false, revoked: false };
    }
    if (
      (values[0] !== null && values[0] !== undefined) ||
      (values[1] !== null && values[1] !== undefined)
    ) {
      return { hit: true, revoked: true, reason: 'token' };
    }
    const key = userId ? String(userId) : '';
    const tokenIssuedAt = typeof iat === 'number' ? iat : 0;
    if (key && values.length >= 4 && values[2] !== null && values[2] !== undefined) {
      const redisRevokedAt = Number(values[2]);
      if (Number.isFinite(redisRevokedAt) && tokenIssuedAt <= redisRevokedAt) {
        return { hit: true, revoked: true, reason: 'user' };
      }
    }
    const sentinelVal = values[values.length - 1];
    if (sentinelVal === '1' && !redisNeedsRehydrate) {
      return { hit: true, revoked: false };
    }
    return { hit: false, revoked: false };
  }

  static maybeScheduleBackgroundRevocationRefresh(db, redis) {
    if (
      !db ||
      typeof db.query !== 'function' ||
      !redis ||
      !redis.isReady ||
      isRedisCircuitOpen() ||
      redisNeedsRehydrate ||
      rehydrateInFlight
    ) {
      return false;
    }
    if (Date.now() - lastHydratedAtMs < REVOCATION_SOFT_REFRESH_MS) {
      return false;
    }
    this._hydrateFromDbToRedis(db, redis).catch(() => {});
    return true;
  }

  /**
   * Combined token + user revocation check in a single Redis mGet round-trip,
   * querying PostgreSQL only when Redis is unavailable/circuit-open or unsynced.
   * @param {string} token
   * @param {string|number} userId
   * @param {number} [iat]
   * @param {{ query: Function } | null} [db]
   * @param {{ skipRedisRead?: boolean, activeRedis?: any, backgroundHydrate?: boolean }} [options]
   * @returns {Promise<{ revoked: boolean, reason?: 'token' | 'user' | 'unavailable', unavailable?: boolean }>}
   */
  static async checkRevocation(token, userId, iat, db = null, options = {}) {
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

    const tokenHash = hashToken(token);
    const skipRedisRead = Boolean(options?.skipRedisRead);
    const backgroundHydrate =
      options?.backgroundHydrate !== undefined
        ? Boolean(options.backgroundHydrate)
        : process.env.NODE_ENV !== 'test';
    let activeRedis = options?.activeRedis || null;
    if (!skipRedisRead) {
      try {
        const redis = getRedisClient();
        if (redis && redis.isReady && !isRedisCircuitOpen()) {
          activeRedis = redis;
          const keys = key
            ? [
                `blacklist:${token}`,
                `blacklist_hash:${tokenHash}`,
                `revoked_user:${key}`,
                REVOCATION_SYNC_SENTINEL_KEY,
              ]
            : [`blacklist:${token}`, `blacklist_hash:${tokenHash}`, REVOCATION_SYNC_SENTINEL_KEY];
          const values = await withRedisTimeout(redis.mGet(keys), 150);
          recordRedisSuccess();
          if (Array.isArray(values)) {
            if (
              (values[0] !== null && values[0] !== undefined) ||
              (values[1] !== null && values[1] !== undefined)
            ) {
              return { revoked: true, reason: 'token' };
            }
            if (key && values[2] !== null && values[2] !== undefined) {
              const redisRevokedAt = Number(values[2]);
              if (Number.isFinite(redisRevokedAt) && tokenIssuedAt <= redisRevokedAt) {
                return { revoked: true, reason: 'user' };
              }
            }
            const sentinelVal = values[keys.length - 1];
            if (sentinelVal === '1') {
              if (!redisNeedsRehydrate) {
                this.maybeScheduleBackgroundRevocationRefresh(db, redis);
                return { revoked: false };
              }
              await bestEffortClearSentinel(redis);
            }
          }
        }
      } catch (_) {
        recordRedisFailure();
      }
    }

    if (db && typeof db.query === 'function') {
      try {
        const tokenKey = `token:${tokenHash}`;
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
            return { revoked: true, reason: 'token' };
          }
          if (userKey && row.revocation_key === userKey) {
            const dbRevokedAt = Number(row.revoked_at);
            if (Number.isFinite(dbRevokedAt)) {
              const existing = memoryRevokedUsers.get(key);
              if (existing === undefined || dbRevokedAt > existing) {
                memoryRevokedUsers.set(key, dbRevokedAt);
              }
              if (tokenIssuedAt <= dbRevokedAt) {
                return { revoked: true, reason: 'user' };
              }
            }
          }
        }
        if (activeRedis && activeRedis.isReady && !isRedisCircuitOpen()) {
          if (backgroundHydrate) {
            this._hydrateFromDbToRedis(db, activeRedis).catch(() => {});
          } else {
            await this._hydrateFromDbToRedis(db, activeRedis);
          }
        }
        return { revoked: false };
      } catch (dbErr) {
        if (process.env.NODE_ENV === 'test' && dbErr?.code === '42P01') {
          return { revoked: false };
        }
        return { revoked: true, reason: 'unavailable', unavailable: true };
      }
    }

    if (isProductionLikeEnv()) {
      return { revoked: true, reason: 'unavailable', unavailable: true };
    }

    return { revoked: false };
  }
}

TokenService.REVOCATION_SYNC_TTL_SECONDS = REVOCATION_SYNC_TTL_SECONDS;
TokenService.REVOCATION_SOFT_REFRESH_MS = REVOCATION_SOFT_REFRESH_MS;
TokenService.HYDRATE_PIPELINE_CHUNK = HYDRATE_PIPELINE_CHUNK;

const defaultIsTokenBlacklisted = TokenService.isTokenBlacklisted;
const defaultIsUserTokenRevoked = TokenService.isUserTokenRevoked;

module.exports = TokenService;

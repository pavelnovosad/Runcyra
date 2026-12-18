const redis = require('redis');

const REDIS_CIRCUIT_COOLDOWN_MS = 5000;

let redisClient = null;
let isRedisConnecting = false;
let redisCircuitOpenUntil = 0;

function isRedisCircuitOpen() {
  return Date.now() < redisCircuitOpenUntil;
}

function recordRedisFailure() {
  redisCircuitOpenUntil = Date.now() + REDIS_CIRCUIT_COOLDOWN_MS;
}

function recordRedisSuccess() {
  redisCircuitOpenUntil = 0;
}

function resetRedisCircuit() {
  redisCircuitOpenUntil = 0;
}

/**
 * Races any Redis command against a tight timeout so stalled sockets
 * fall back cleanly without hanging HTTP requests indefinitely.
 */
function withRedisTimeout(promise, timeoutMs = 150) {
  let timer;
  return Promise.race([
    Promise.resolve(promise),
    new Promise((_, reject) => {
      timer = setTimeout(() => reject(new Error(`Redis timeout after ${timeoutMs}ms`)), timeoutMs);
      if (typeof timer.unref === 'function') timer.unref();
    }),
  ]).finally(() => {
    if (timer) clearTimeout(timer);
  });
}

/**
 * Initializes and returns the Redis client lazily.
 * Gracefully logs connection errors and falls back to in-memory mode if unavailable.
 */
function getRedisClient() {
  const redisUrl = process.env.REDIS_URL || 'redis://localhost:6379';

  if (redisClient) {
    return redisClient;
  }

  if (isRedisConnecting) {
    return null;
  }

  isRedisConnecting = true;
  const safeRedisUrl = redisUrl.replace(/\/\/([^@/]+)@/, '//***@');
  console.log(`🔎 Attempting to initialize Redis connection at: ${safeRedisUrl}`);

  try {
    redisClient = redis.createClient({
      url: redisUrl,
      commandsQueueMaxLength: 200,
      disableOfflineQueue: true,
      socket: {
        connectTimeout: 2000,
        reconnectStrategy: (retries) => {
          if (retries > 5) {
            console.warn('⚠️ Redis reconnection limit reached. Falling back indefinitely.');
            return false; // stop reconnecting
          }
          return Math.min(retries * 200, 2000); // progressive delay
        },
      },
    });

    redisClient.on('connect', () => {
      console.log('✓ Redis Client: Connected successfully.');
      isRedisConnecting = false;
    });

    redisClient.on('error', (err) => {
      console.warn(`⚠️ Redis Client Error: ${err.message}`);
      isRedisConnecting = false;
    });

    redisClient.on('end', () => {
      console.log('✓ Redis Client: Connection closed.');
      isRedisConnecting = false;
    });

    // Fire the async connect
    redisClient.connect().catch((err) => {
      console.warn(
        `⚠️ Redis Client: Direct connect failed (${err.message}). Continuing in fallback mode.`
      );
      isRedisConnecting = false;
    });

    return redisClient;
  } catch (err) {
    console.error(`❌ Redis initialization threw exception: ${err.message}`);
    redisClient = null;
    isRedisConnecting = false;
    return null;
  }
}

async function closeRedisClient() {
  if (!redisClient) return;
  const client = redisClient;
  redisClient = null;
  isRedisConnecting = false;
  try {
    if (client.isOpen) {
      await withRedisTimeout(client.quit(), 500);
    } else {
      await client.disconnect();
    }
  } catch (_) {
    try {
      client.disconnect();
    } catch (_) {
      // Ignore cleanup errors on shutdown
    }
  }
}

module.exports = {
  getRedisClient,
  closeRedisClient,
  withRedisTimeout,
  isRedisCircuitOpen,
  recordRedisFailure,
  recordRedisSuccess,
  resetRedisCircuit,
};

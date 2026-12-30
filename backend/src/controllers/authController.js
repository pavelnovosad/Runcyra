const crypto = require('crypto');
const https = require('https');
const axios = require('axios');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const StravaConnection = require('../models/StravaConnection');
const StravaService = require('../services/stravaService');
const TokenService = require('../services/tokenService');
const SyncService = require('../services/syncService');
const { invalidateAthleteStoryCache } = require('./aiController');
const { refreshUserGamificationSummary } = require('./gamificationController');
const db = require('../config/database');

const OAUTH_EXCHANGE_TTL_MS = 120 * 1000;
const MAX_PENDING_OAUTH_EXCHANGES = 2000;
const pendingOAuthExchanges = new Map();

function createOneTimeExchangeCode(payload) {
  const now = Date.now();
  for (const [key, entry] of pendingOAuthExchanges.entries()) {
    if (!entry || entry.expiresAt <= now) {
      pendingOAuthExchanges.delete(key);
    }
  }
  if (pendingOAuthExchanges.size >= MAX_PENDING_OAUTH_EXCHANGES) {
    const oldestKey = pendingOAuthExchanges.keys().next().value;
    if (oldestKey !== undefined) {
      pendingOAuthExchanges.delete(oldestKey);
    }
  }
  const exchangeCode = crypto.randomBytes(32).toString('base64url');
  pendingOAuthExchanges.set(exchangeCode, {
    ...payload,
    expiresAt: now + OAUTH_EXCHANGE_TTL_MS,
  });
  return exchangeCode;
}

function consumeOneTimeExchangeCode(exchangeCode) {
  if (typeof exchangeCode !== 'string' || !exchangeCode) return null;
  const entry = pendingOAuthExchanges.get(exchangeCode);
  if (!entry) return null;
  pendingOAuthExchanges.delete(exchangeCode);
  if (entry.expiresAt <= Date.now()) return null;
  return entry;
}

const PKCE_CHALLENGE_REGEX = /^[A-Za-z0-9_-]{43,128}$/;
const PKCE_VERIFIER_REGEX = /^[A-Za-z0-9\-._~]{43,128}$/;
const DEFAULT_OAUTH_CALLBACK_URL = 'https://runcyra.com/auth/strava/callback';

function isValidPkceChallenge(value) {
  return typeof value === 'string' && PKCE_CHALLENGE_REGEX.test(value);
}

function verifyPkceVerifier(codeVerifier, expectedChallenge) {
  if (
    typeof codeVerifier !== 'string' ||
    !PKCE_VERIFIER_REGEX.test(codeVerifier) ||
    !isValidPkceChallenge(expectedChallenge)
  ) {
    return false;
  }
  const digest = crypto.createHash('sha256').update(codeVerifier).digest('base64url');
  const a = Buffer.from(digest, 'utf8');
  const b = Buffer.from(expectedChallenge, 'utf8');
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

function buildFrontendRedirect(params = {}) {
  const frontendUrl = process.env.FRONTEND_URL || DEFAULT_OAUTH_CALLBACK_URL;
  const redirectUrl = new URL(frontendUrl);
  const allowCustomScheme =
    process.env.ALLOW_CUSTOM_OAUTH_SCHEME === 'true' && process.env.NODE_ENV !== 'production';
  if (redirectUrl.protocol !== 'https:' && !allowCustomScheme) {
    throw new Error('FRONTEND_URL must use https:// for OAuth callbacks');
  }

  Object.entries(params).forEach(([key, value]) => {
    if (value !== undefined && value !== null && value !== '') {
      redirectUrl.searchParams.set(key, String(value));
    }
  });

  return redirectUrl.toString();
}

async function resolveTargetUser({ preferredUserId, preferredEmail, fallbackEmail }) {
  return User.findOrCreate({
    id: preferredUserId,
    email: preferredEmail || fallbackEmail,
  });
}

async function migrateLegacyStravaData({ fromUserId, toUserId }) {
  if (!fromUserId || !toUserId || fromUserId === toUserId) {
    return;
  }

  await Promise.all([
    db.query('UPDATE activities SET user_id = $1 WHERE user_id = $2', [toUserId, fromUserId]),
    db.query('UPDATE nutrition_logs SET user_id = $1 WHERE user_id = $2', [toUserId, fromUserId]),
    db.query('UPDATE nutrition_analysis SET user_id = $1 WHERE user_id = $2', [
      toUserId,
      fromUserId,
    ]),
  ]);
  invalidateAthleteStoryCache(fromUserId);
  invalidateAthleteStoryCache(toUserId);
  refreshUserGamificationSummary(null, fromUserId).catch(() => {});
  refreshUserGamificationSummary(null, toUserId).catch(() => {});
}

/**
 * Connects or resolves a Strava account for a user.
 * @param {{ code: any; preferredUserId?: string; preferredEmail?: string }} params
 */
async function connectStravaAccount({ code, preferredUserId, preferredEmail }) {
  const tokens = await StravaService.exchangeCodeForTokens(code);
  const fallbackEmail = `${tokens.athleteId}@strava.local`;
  const targetUser = await resolveTargetUser({
    preferredUserId,
    preferredEmail,
    fallbackEmail,
  });

  const [existingConnectionForUser, existingConnectionForAthlete] = await Promise.all([
    StravaConnection.findMetadataByUserId(targetUser.id),
    StravaConnection.findMetadataByStravaAthleteId(tokens.athleteId.toString()),
  ]);
  if (
    existingConnectionForUser &&
    existingConnectionForUser.strava_athlete_id !== tokens.athleteId.toString()
  ) {
    const error = /** @type {Error & { code?: string }} */ (
      new Error('already_connected_different_account')
    );
    error.code = 'already_connected_different_account';
    throw error;
  }

  if (existingConnectionForAthlete && existingConnectionForAthlete.user_id !== targetUser.id) {
    await migrateLegacyStravaData({
      fromUserId: existingConnectionForAthlete.user_id,
      toUserId: targetUser.id,
    });
    await StravaConnection.delete(existingConnectionForAthlete.user_id);
  }

  if (existingConnectionForUser) {
    await StravaConnection.delete(targetUser.id);
  }

  const connection = await StravaConnection.create({
    userId: targetUser.id,
    stravaAthleteId: tokens.athleteId.toString(),
    accessToken: tokens.accessToken,
    refreshToken: tokens.refreshToken,
    tokenExpiresAt: tokens.expiresAt,
    athleteName: tokens.athleteName,
    athleteAvatar: tokens.athleteAvatar,
  });

  return {
    connection,
    targetUser,
    tokens,
  };
}

/**
 * Get OAuth URL for connecting Strava
 * GET /auth/strava/connect/:userId
 */
const getConnectUrl = async (req, res, next) => {
  try {
    const { userId } = req.params;

    if (!userId) {
      return res.status(400).json({ error: 'User ID required' });
    }

    const rawChallenge =
      typeof req.query?.code_challenge === 'string' ? req.query.code_challenge.trim() : '';
    const rawMethod =
      typeof req.query?.code_challenge_method === 'string'
        ? req.query.code_challenge_method.trim()
        : '';
    if (rawMethod && rawMethod !== 'S256') {
      return res.status(400).json({ error: 'Only S256 code_challenge_method is supported' });
    }
    if (rawChallenge && !isValidPkceChallenge(rawChallenge)) {
      return res.status(400).json({ error: 'Invalid PKCE code_challenge' });
    }

    // Verify user exists
    const user = await User.findById(userId);
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const authUrl = StravaService.getAuthUrl(userId, {
      codeChallenge: rawChallenge || undefined,
    });
    res.json({ authUrl });
  } catch (error) {
    next(error);
  }
};

/**
 * Handle OAuth callback from Strava
 * GET /auth/strava/callback
 */
const handleCallback = async (req, res, next) => {
  try {
    const { code, error, state } = req.query;

    if (error) {
      console.error('Strava auth error:', error);
      return res.redirect(buildFrontendRedirect({ error }));
    }

    if (!code) {
      return res.status(400).json({ error: 'Authorization code required' });
    }

    // State is signed and expiring; a raw user id here used to be enough to
    // mint a token for that user (see services/stravaState.js).
    const statePayload = require('../services/stravaState').verifyStatePayload(state);
    if (!statePayload) {
      return res.redirect(buildFrontendRedirect({ error: 'invalid_or_expired_state' }));
    }
    const { userId, codeChallenge } = statePayload;

    const { connection, targetUser, tokens } = await connectStravaAccount({
      code,
      preferredUserId: userId,
    });

    // Register audit trail
    try {
      const { logAudit } = require('../middleware/auditLogger');
      logAudit(targetUser.id, 'strava_connected_callback', req, {
        athleteId: tokens.athleteId,
        athleteName: tokens.athleteName,
      });
    } catch (_) {}

    // Kick off an initial sync so the app shows activities as soon as possible
    SyncService.fullSync(connection).catch((error) => {
      console.error('Initial Strava sync failed:', error);
    });

    // Generate JWT for the user and issue a short-lived one-time exchange code
    // instead of leaking raw JWT or Strava tokens in redirect URL query parameters.
    const jwtToken = TokenService.generateToken(targetUser.id);
    const exchangeCode = createOneTimeExchangeCode({
      codeChallenge,
      token: jwtToken,
      user: {
        id: targetUser.id,
        athleteName: tokens.athleteName,
        athleteAvatar: tokens.athleteAvatar,
      },
      strava: {
        athleteId: tokens.athleteId,
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
        expiresAt:
          tokens.expiresAt instanceof Date ? tokens.expiresAt.toISOString() : tokens.expiresAt,
      },
    });

    res.redirect(
      buildFrontendRedirect({
        connected: true,
        exchangeCode,
        state,
      })
    );
  } catch (error) {
    if (error.code === 'already_connected_different_account') {
      return res.redirect(buildFrontendRedirect({ error: 'already_connected_different_account' }));
    }
    console.error('Callback error:', error);
    next(error);
  }
};

/**
 * Exchange OAuth code for JWT (for mobile apps)
 * POST /auth/strava/exchange
 */
const exchangeCode = async (req, res, next) => {
  try {
    const body = req.body || {};
    const { code, exchangeCode: oneTimeExchangeCode } = body;
    const codeVerifier = body.code_verifier || body.codeVerifier;

    if (oneTimeExchangeCode) {
      const redeemed = consumeOneTimeExchangeCode(oneTimeExchangeCode);
      if (!redeemed || !verifyPkceVerifier(codeVerifier, redeemed.codeChallenge)) {
        return res
          .status(401)
          .json({ error: 'Invalid, expired, or PKCE-unverified exchange code' });
      }
      return res.json({
        token: redeemed.token,
        user: redeemed.user,
        strava: redeemed.strava,
      });
    }

    if (!code) {
      return res.status(400).json({ error: 'Authorization code required' });
    }

    if (!req.userId) {
      return res
        .status(401)
        .json({ error: 'Authentication required for direct Strava authorization code exchange' });
    }

    // `userId` and `email` used to be read from the body and passed straight to
    // User.findOrCreate, so a caller could name any account, receive a JWT for
    // it, and overwrite its email on the way. The subject is now either the
    // verified token holder (linking Strava to an account they are signed into)
    // or nobody, in which case the Strava identity itself decides the user.
    const { connection, targetUser, tokens } = await connectStravaAccount({
      code,
      preferredUserId: req.userId,
    });

    // Register audit trail
    try {
      const { logAudit } = require('../middleware/auditLogger');
      logAudit(targetUser.id, 'strava_connected_exchange', req, {
        athleteId: tokens.athleteId,
        athleteName: tokens.athleteName,
      });
    } catch (_) {}

    // Kick off an initial sync so the app shows activities as soon as possible
    SyncService.fullSync(connection).catch((error) => {
      console.error('Initial Strava sync failed:', error);
    });

    // Generate JWT
    const jwtToken = TokenService.generateToken(targetUser.id);

    res.json({
      token: jwtToken,
      user: {
        id: targetUser.id,
        athleteName: tokens.athleteName,
        athleteAvatar: tokens.athleteAvatar,
      },
      strava: {
        athleteId: tokens.athleteId,
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
        expiresAt:
          tokens.expiresAt instanceof Date ? tokens.expiresAt.toISOString() : tokens.expiresAt,
      },
    });
  } catch (error) {
    if (error.code === 'already_connected_different_account') {
      return res.status(409).json({ error: 'already_connected_different_account' });
    }
    next(error);
  }
};

/**
 * Get connection status for authenticated user
 * GET /auth/strava/status
 */
const getStatus = async (req, res, next) => {
  try {
    const { userId } = req;

    const connection = await StravaConnection.findMetadataByUserId(userId);
    if (!connection) {
      return res.json({ connected: false });
    }

    res.json({
      connected: true,
      athlete: {
        name: connection.athlete_name,
        avatar: connection.athlete_avatar,
      },
      connectedAt: connection.created_at,
    });
  } catch (error) {
    next(error);
  }
};

/**
 * Disconnect Strava
 * POST /disconnect/strava
 */
const disconnect = async (req, res, next) => {
  try {
    const { userId } = req;

    const connection = await StravaConnection.findByUserId(userId);
    if (!connection) {
      return res.status(404).json({ error: 'No Strava connection found' });
    }

    // Register audit trail
    try {
      const { logAudit } = require('../middleware/auditLogger');
      logAudit(userId, 'strava_disconnected', req, {
        athleteId: connection.strava_athlete_id,
      });
    } catch (_) {}

    // Deauthorize from Strava
    await StravaService.deauthorize(connection.access_token, {
      refreshToken: connection.refresh_token,
      tokenExpiresAt: connection.token_expires_at,
    });

    // Delete local connection and synced activities concurrently
    await Promise.all([
      StravaConnection.delete(userId),
      require('../features/activities/ActivitiesRepository').deleteByUserId(userId),
    ]);

    res.json({ success: true });
  } catch (error) {
    next(error);
  }
};

/**
 * Revokes the active session token upon user request
 * POST /auth/logout
 */
const logout = async (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;
    if (authHeader && authHeader.startsWith('Bearer ')) {
      const token = authHeader.substring(7);
      const db = req.app?.get?.('db') || null;
      await TokenService.blacklistToken(token, db);
    }

    // Register audit trail
    try {
      const { logAudit } = require('../middleware/auditLogger');
      logAudit(req.userId || 'anonymous', 'logout', req);
    } catch (_) {}

    res.json({ success: true, message: 'Logged out successfully' });
  } catch (error) {
    next(error);
  }
};

let customOidcVerifierForTesting = null;
const OIDC_JWKS_TTL_MS = 6 * 60 * 60 * 1000;

const oidcHttpsAgent = new https.Agent({
  keepAlive: true,
  maxSockets: 10,
  maxFreeSockets: 4,
});
const oidcHttpClient = axios.create({
  httpsAgent: oidcHttpsAgent,
  timeout: 5000,
  headers: { Accept: 'application/json' },
});

const OIDC_JWKS_FORCE_REFRESH_COOLDOWN_MS = 60 * 1000;

function createJwksFetcher({ url, ttlMs = OIDC_JWKS_TTL_MS }) {
  let cachedKeys = null;
  let fetchedAt = 0;
  let lastForceRefreshAt = 0;
  let inFlight = null;
  const keyObjects = new Map();

  async function getKeys(forceRefresh = false) {
    const now = Date.now();
    if (cachedKeys) {
      if (!forceRefresh && now - fetchedAt < ttlMs) {
        return cachedKeys;
      }
      if (forceRefresh && now - lastForceRefreshAt < OIDC_JWKS_FORCE_REFRESH_COOLDOWN_MS) {
        return cachedKeys;
      }
    }
    if (forceRefresh) {
      lastForceRefreshAt = now;
    }
    if (!inFlight) {
      inFlight = (async () => {
        const resp = await oidcHttpClient.get(url, { timeout: 5000 });
        const keys = Array.isArray(resp.data?.keys) ? resp.data.keys : [];
        cachedKeys = keys;
        fetchedAt = Date.now();
        keyObjects.clear();
        return keys;
      })().finally(() => {
        inFlight = null;
      });
    }
    return inFlight;
  }

  async function getPublicKey(kid, label) {
    if (!kid) {
      throw new Error(`${label} token missing key id`);
    }
    let keys = await getKeys(false);
    let jwk = keys.find((k) => k.kid === kid);
    if (!jwk) {
      keys = await getKeys(true);
      jwk = keys.find((k) => k.kid === kid);
    }
    if (!jwk) {
      throw new Error(`${label} signing key not found`);
    }
    let pubKey = keyObjects.get(kid);
    if (!pubKey) {
      pubKey = crypto.createPublicKey({ key: jwk, format: 'jwk' });
      keyObjects.set(kid, pubKey);
    }
    return pubKey;
  }

  function clearCache() {
    cachedKeys = null;
    fetchedAt = 0;
    inFlight = null;
    keyObjects.clear();
  }

  return { getKeys, getPublicKey, clearCache };
}

const appleJwks = createJwksFetcher({
  url: 'https://appleid.apple.com/auth/keys',
  ttlMs: OIDC_JWKS_TTL_MS,
});
const googleJwks = createJwksFetcher({
  url: 'https://www.googleapis.com/oauth2/v3/certs',
  ttlMs: OIDC_JWKS_TTL_MS,
});

async function verifyGoogleOidcToken(idToken) {
  const decodedComplete = jwt.decode(idToken, { complete: true });
  const header =
    decodedComplete && typeof decodedComplete === 'object' ? decodedComplete.header : null;
  if (!header || header.alg !== 'RS256' || !header.kid) {
    throw new Error('Google token must use RS256 and include kid');
  }
  const allowedClientIds = String(process.env.GOOGLE_CLIENT_IDS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  if (allowedClientIds.length === 0) {
    throw new Error('GOOGLE_CLIENT_IDS not configured');
  }
  const publicKey = await googleJwks.getPublicKey(header.kid, 'Google');
  const verified = jwt.verify(idToken, publicKey, {
    algorithms: ['RS256'],
    issuer: ['https://accounts.google.com', 'accounts.google.com'],
    audience: allowedClientIds,
  });
  const claims = typeof verified === 'object' && verified ? verified : {};
  const sub = String(claims.sub || '').trim();
  if (!sub) {
    throw new Error('Google token missing subject');
  }
  return {
    sub,
    email: typeof claims.email === 'string' && claims.email.trim() ? claims.email.trim() : null,
    emailVerified:
      claims.email_verified === true || String(claims.email_verified).toLowerCase() === 'true',
  };
}

async function verifyAppleOidcToken(identityToken) {
  const decodedComplete = jwt.decode(identityToken, { complete: true });
  const header =
    decodedComplete && typeof decodedComplete === 'object' ? decodedComplete.header : null;
  if (!header || header.alg !== 'RS256' || !header.kid) {
    throw new Error('Apple token missing key id');
  }
  const allowedAppleIds = String(process.env.APPLE_CLIENT_IDS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  if (allowedAppleIds.length === 0) {
    throw new Error('APPLE_CLIENT_IDS not configured');
  }
  const publicKey = await appleJwks.getPublicKey(header.kid, 'Apple');
  const verified = jwt.verify(identityToken, publicKey, {
    algorithms: ['RS256'],
    issuer: 'https://appleid.apple.com',
    audience: allowedAppleIds,
  });
  const claims = typeof verified === 'object' && verified ? verified : {};
  const sub = String(claims.sub || '').trim();
  if (!sub) {
    throw new Error('Apple token missing subject');
  }
  return {
    sub,
    email: typeof claims.email === 'string' && claims.email.trim() ? claims.email.trim() : null,
    emailVerified:
      claims.email_verified === true || String(claims.email_verified).toLowerCase() === 'true',
  };
}

/**
 * Verifies Google or Apple OIDC identity tokens and returns the canonical PostgreSQL
 * `users.id` UUID + HS256 JWT so mobile clients map RevenueCat `app_user_id` to UUIDs.
 * POST /auth/oidc/exchange
 */
const exchangeOidcIdentity = async (req, res, next) => {
  try {
    const provider = String(req.body?.provider || '')
      .trim()
      .toLowerCase();
    const idToken = String(req.body?.idToken || req.body?.identityToken || '').trim();

    if ((provider !== 'google' && provider !== 'apple') || !idToken) {
      return res.status(400).json({
        error: 'Valid provider (google|apple) and idToken/identityToken are required',
        code: 'BAD_REQUEST',
      });
    }

    let claims;
    try {
      if (customOidcVerifierForTesting) {
        claims = await customOidcVerifierForTesting(provider, idToken);
      } else if (provider === 'google') {
        claims = await verifyGoogleOidcToken(idToken);
      } else {
        claims = await verifyAppleOidcToken(idToken);
      }
    } catch (_verifyErr) {
      return res.status(401).json({
        error: 'Invalid or expired identity token',
        code: 'UNAUTHORIZED',
      });
    }

    const user = await User.findOrCreateByExternalAuth({
      externalAuthId: `${provider}:${claims.sub}`,
      email: claims.email,
      emailVerified: Boolean(claims.emailVerified),
    });

    const token = TokenService.generateToken(user.id);

    try {
      const { logAudit } = require('../middleware/auditLogger');
      logAudit(user.id, 'oidc_exchange', req);
    } catch (_) {}

    return res.status(200).json({
      userId: user.id,
      subscriptionTier: user.subscription_tier || 'free',
      token,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = {
  getConnectUrl,
  handleCallback,
  exchangeCode,
  exchangeOidcIdentity,
  getStatus,
  disconnect,
  logout,
  _verifyGoogleOidcToken: verifyGoogleOidcToken,
  _verifyAppleOidcToken: verifyAppleOidcToken,
  _oidcHttpClient: oidcHttpClient,
  _clearJwksCachesForTesting: () => {
    appleJwks.clearCache();
    googleJwks.clearCache();
  },
  _setOidcVerifierForTesting: (fn) => {
    customOidcVerifierForTesting = fn;
  },
};

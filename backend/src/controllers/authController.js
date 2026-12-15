const crypto = require('crypto');
const User = require('../models/User');
const StravaConnection = require('../models/StravaConnection');
const StravaService = require('../services/stravaService');
const TokenService = require('../services/tokenService');
const SyncService = require('../services/syncService');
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

function buildFrontendRedirect(params = {}) {
  const frontendUrl = process.env.FRONTEND_URL || 'runcyra://strava-callback';
  const redirectUrl = new URL(frontendUrl);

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

  await db.query('UPDATE activities SET user_id = $1 WHERE user_id = $2', [toUserId, fromUserId]);
  await db.query('UPDATE nutrition_logs SET user_id = $1 WHERE user_id = $2', [
    toUserId,
    fromUserId,
  ]);
  await db.query('UPDATE nutrition_analysis SET user_id = $1 WHERE user_id = $2', [
    toUserId,
    fromUserId,
  ]);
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

  const existingConnectionForUser = await StravaConnection.findByUserId(targetUser.id);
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

  const existingConnectionForAthlete = await StravaConnection.findByStravaAthleteId(
    tokens.athleteId.toString()
  );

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

    // Verify user exists
    const user = await User.findById(userId);
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    const authUrl = StravaService.getAuthUrl(userId);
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
    const userId = require('../services/stravaState').verifyState(state);
    if (!userId) {
      return res.redirect(buildFrontendRedirect({ error: 'invalid_or_expired_state' }));
    }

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
    const { code, exchangeCode: oneTimeExchangeCode } = req.body || {};

    if (oneTimeExchangeCode) {
      const redeemed = consumeOneTimeExchangeCode(oneTimeExchangeCode);
      if (!redeemed) {
        return res.status(401).json({ error: 'Invalid or expired exchange code' });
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

    const connection = await StravaConnection.findByUserId(userId);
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

    // Delete local connection
    await StravaConnection.delete(userId);

    // Optionally delete activities
    await require('../models/Activity').deleteByUserId(userId);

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

module.exports = {
  getConnectUrl,
  handleCallback,
  exchangeCode,
  getStatus,
  disconnect,
  logout,
};

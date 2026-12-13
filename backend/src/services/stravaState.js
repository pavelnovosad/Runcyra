const crypto = require('crypto');
const config = require('../config/strava');

/**
 * Signed, expiring OAuth `state` values for the Strava connect flow.
 *
 * The flow used to put the raw user id in `state` and trust it on the way back:
 *
 *   GET  /auth/strava/connect/:userId  ->  authorize URL with state=<userId>
 *   GET  /auth/strava/callback?code=..&state=<userId>
 *        -> connectStravaAccount({ code, preferredUserId: state })
 *        -> User.findOrCreate({ id: state })  -> the victim's row
 *        -> TokenService.generateToken(victim.id)
 *
 * Nothing authenticated `state`. An attacker could build their own Strava
 * authorize URL with `state=<someone else's id>`, complete OAuth with their own
 * Strava account, and the callback would hand them a valid JWT for that user —
 * defeating every per-user ownership check. `POST /auth/strava/exchange` had the
 * same problem through `req.body.userId`, and `User.findOrCreate` additionally
 * overwrote the victim's email with whatever the caller passed.
 *
 * A state produced here is bound to one user id, carries a nonce and an expiry,
 * and is signed with the server's secret. It is opaque and unforgeable, so the
 * callback can trust the id it recovers.
 *
 * Note this does not make the callback *authenticated* — it makes it
 * *unforgeable*, which is what OAuth state is for. A caller still has to have
 * been through `/connect/:userId`, which requires a token for that same user.
 */

const DEFAULT_TTL_MS = 10 * 60 * 1000; // an OAuth round trip, not a session

function sign(payload) {
  return crypto
    .createHmac('sha256', config.jwt.secret)
    .update(payload)
    .digest('base64url');
}

/**
 * Build an opaque state string for [userId].
 *
 * `issuedAt` is injectable so tests can produce an expired value without
 * sleeping.
 */
function createState(userId, { issuedAt = Date.now(), ttlMs = DEFAULT_TTL_MS } = {}) {
  if (userId === undefined || userId === null || String(userId) === '') {
    throw new Error('createState requires a user id');
  }

  const nonce = crypto.randomBytes(9).toString('base64url');
  const expiresAt = issuedAt + ttlMs;
  // base64url the id so a separator can never appear inside it.
  const encodedId = Buffer.from(String(userId), 'utf8').toString('base64url');
  const payload = `${encodedId}.${expiresAt}.${nonce}`;

  return `${payload}.${sign(payload)}`;
}

/**
 * Recover the user id from a state string, or null if it is missing, malformed,
 * expired, or not signed by this server.
 *
 * Returning null rather than throwing keeps the callback's error handling in one
 * place; the caller decides what to tell the user.
 */
function verifyState(state, { now = Date.now() } = {}) {
  if (typeof state !== 'string' || state.length === 0) return null;

  const parts = state.split('.');
  if (parts.length !== 4) return null;

  const [encodedId, expiresAtRaw, nonce, signature] = parts;
  const payload = `${encodedId}.${expiresAtRaw}.${nonce}`;
  const expected = sign(payload);

  const a = Buffer.from(signature);
  const b = Buffer.from(expected);
  if (a.length !== b.length) return null;
  if (!crypto.timingSafeEqual(a, b)) return null;

  const expiresAt = Number(expiresAtRaw);
  if (!Number.isFinite(expiresAt) || now > expiresAt) return null;

  const userId = Buffer.from(encodedId, 'base64url').toString('utf8');
  return userId.length > 0 ? userId : null;
}

module.exports = { createState, verifyState, DEFAULT_TTL_MS };

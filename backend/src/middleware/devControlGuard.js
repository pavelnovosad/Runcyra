/**
 * Gate for the developer-control surface.
 *
 * `/dev/control/*` is a debugging surface, and every route on it was mounted
 * unauthenticated at three paths at once (`/dev/control`, `/api/v1/dev/control`
 * and inside the v1 router). That surface is not harmless:
 *
 *   - `GET  /dev/control/request-history` returns a circular buffer describing
 *     the last 50 `POST /api/*` requests. The capture middleware originally ran
 *     *before* `express.json()`, so `req.body` was still undefined and every
 *     entry recorded `body: {}` — it leaked which endpoints were called and
 *     when, not their contents. The capture has since been moved after the JSON
 *     parser so the buffer is actually useful, which is exactly why every entry
 *     now goes through `redactBody` on the way in: `/api/v1/auth/*` matches the
 *     capture filter, so sign-in payloads would otherwise land here verbatim.
 *   - `POST /dev/control/force-degrade` flips `dbClient.isDegraded`, i.e. it is
 *     a database kill switch anyone could reach.
 *   - `POST /dev/control/replay-request` re-issues a buffered request against
 *     127.0.0.1 and returns the response to the caller, which re-executes
 *     another user's write and hands back the result.
 *
 * The rule enforced here: in production the surface does not exist unless an
 * operator deliberately sets DEV_CONTROL_TOKEN, and even then every request must
 * present that token. Outside production it stays open, because the test suite
 * drives these routes.
 */

const TOKEN_HEADER = 'x-dev-control-token';

/**
 * Whether this process must be treated as production.
 *
 * Keying only on `NODE_ENV === 'production'` fails OPEN everywhere else — on a
 * staging box, on a container that never sets it, and notably under this repo's
 * own `.env`, which sets `NODE_ENV=development` and is loaded by `app.js`. A
 * deploy that inherits that file would have kept the whole developer-control
 * surface reachable.
 *
 * So the rule is inverted: anything that is not explicitly a known-safe local
 * environment is treated as production. Opening the surface then requires
 * saying so, rather than merely forgetting to close it.
 */
const LOCAL_ENVIRONMENTS = new Set(['development', 'dev', 'test', 'ci']);

function isProduction() {
  const env = process.env.NODE_ENV;

  // An unset NODE_ENV is the dangerous case: it is what a bare container has.
  if (typeof env !== 'string' || env.trim() === '') return true;

  return !LOCAL_ENVIRONMENTS.has(env.trim().toLowerCase());
}

function configuredToken() {
  const token = process.env.DEV_CONTROL_TOKEN;
  return typeof token === 'string' && token.length > 0 ? token : null;
}

/**
 * Whether the developer-control surface should be mounted at all.
 *
 * Keeping this separate from the per-request check lets `app.js` skip mounting
 * the routes *and* skip recording request bodies, so a production process never
 * accumulates the buffer in the first place.
 */
function devControlsEnabled() {
  if (!isProduction()) return true;
  return configuredToken() !== null;
}

/**
 * Per-request guard, applied to the dev router as defence in depth so the
 * surface stays closed even if a future change mounts it unconditionally.
 */
function requireDevControl(req, res, next) {
  if (!devControlsEnabled()) {
    // 404 rather than 403: an attacker learns nothing about what is behind it.
    return res.status(404).json({ error: 'Not found' });
  }

  if (!isProduction()) return next();

  const expected = configuredToken();
  const provided = req.headers[TOKEN_HEADER];

  if (typeof provided !== 'string' || !safeEqual(provided, expected)) {
    return res.status(404).json({ error: 'Not found' });
  }

  return next();
}

/** Length-independent comparison, so a wrong token leaks no timing signal. */
function safeEqual(a, b) {
  const crypto = require('crypto');
  const bufA = Buffer.from(String(a));
  const bufB = Buffer.from(String(b));
  if (bufA.length !== bufB.length) {
    // Still burn a comparison so the mismatch is not distinguishable by timing.
    crypto.timingSafeEqual(bufA, bufA);
    return false;
  }
  return crypto.timingSafeEqual(bufA, bufB);
}

/**
 * Field names whose values must never enter the request-history buffer.
 *
 * The buffer is a debugging aid; it does not need the secret to be useful, and
 * anything captured here can be read back wholesale by one GET.
 */
const REDACTED_KEYS = new Set([
  'password',
  'newpassword',
  'oldpassword',
  'currentpassword',
  'passwordconfirmation',
  'token',
  'accesstoken',
  'refreshtoken',
  'idtoken',
  'id_token',
  'access_token',
  'refresh_token',
  'authorization',
  'secret',
  'clientsecret',
  'client_secret',
  'apikey',
  'api_key',
  'code',
  'pin',
  'otp',
]);

/**
 * Deep copy with sensitive values replaced. Depth-limited so a hostile or
 * merely cyclic payload cannot make this recurse forever.
 */
function redactBody(value, depth = 0) {
  if (depth > 6) return '[truncated]';
  if (Array.isArray(value)) {
    return value.slice(0, 50).map((v) => redactBody(v, depth + 1));
  }
  if (value && typeof value === 'object') {
    const out = {};
    for (const [key, val] of Object.entries(value)) {
      out[key] = REDACTED_KEYS.has(key.toLowerCase())
        ? '[redacted]'
        : redactBody(val, depth + 1);
    }
    return out;
  }
  return value;
}

module.exports = {
  devControlsEnabled,
  requireDevControl,
  redactBody,
  TOKEN_HEADER,
};

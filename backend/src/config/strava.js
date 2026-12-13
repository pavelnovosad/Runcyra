/**
 * Resolve the JWT signing secret, refusing to fall back in production.
 *
 * Throwing here fails the process at require-time rather than silently signing
 * tokens nobody can trust, which is the behaviour you want for a missing secret.
 */
function resolveJwtSecret() {
  const fromEnv = process.env.JWT_SECRET;
  if (typeof fromEnv === 'string' && fromEnv.length >= 16) return fromEnv;

  // Same inversion as devControlGuard: an unset or unrecognised NODE_ENV is
  // treated as production, so a deploy cannot silently fall back to the secret
  // published in this repository just because nobody set the variable. This
  // repo's own .env sets NODE_ENV=development.
  const env = (process.env.NODE_ENV || '').trim().toLowerCase();
  const isLocal = ['development', 'dev', 'test', 'ci'].includes(env);

  if (!isLocal) {
    throw new Error(
      'JWT_SECRET is required in production and must be at least 16 characters. ' +
        'Refusing to start with the development fallback.',
    );
  }

  if (fromEnv) {
    console.warn(
      '⚠️  JWT_SECRET is shorter than 16 characters; using it anyway outside production.',
    );
    return fromEnv;
  }

  return 'dev-secret-change-in-production';
}

module.exports = {
  strava: {
    clientId: process.env.STRAVA_CLIENT_ID,
    clientSecret: process.env.STRAVA_CLIENT_SECRET,
    webhookVerifyToken: process.env.STRAVA_WEBHOOK_VERIFY_TOKEN,
    callbackUrl: process.env.STRAVA_CALLBACK_URL,
    authUrl: 'https://www.strava.com/oauth/authorize',
    tokenUrl: 'https://www.strava.com/oauth/token',
    apiUrl: 'https://www.strava.com/api/v3',
  },
  jwt: {
    // The fallback used to apply in every environment, so a production deploy
    // that forgot JWT_SECRET signed tokens with a string published in this
    // repository — enough for anyone to mint a token for any user id and walk
    // straight through the per-user ownership checks. Production must now be
    // configured explicitly; the dev default stays for local work and tests.
    secret: resolveJwtSecret(),
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  },
};

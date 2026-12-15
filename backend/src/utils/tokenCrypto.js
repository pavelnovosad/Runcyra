const crypto = require('crypto');
const { isProductionLikeEnv } = require('./runtimeEnv');

const TOKEN_PREFIX = 'enc:v1:';
const IV_LENGTH = 12;
const MIN_PRODUCTION_KEY_LENGTH = 32;

const derivedKeyCache = new Map();

function deriveKey(rawSecret) {
  let derived = derivedKeyCache.get(rawSecret);
  if (!derived) {
    derived = crypto.createHash('sha256').update(`runcyra-oauth-token-v1:${rawSecret}`).digest();
    derivedKeyCache.set(rawSecret, derived);
  }
  return derived;
}

function getPrimarySecret() {
  const isProd = isProductionLikeEnv();
  const dedicated = (process.env.TOKEN_ENCRYPTION_KEY || '').trim();

  if (isProd) {
    if (!dedicated || dedicated.length < MIN_PRODUCTION_KEY_LENGTH) {
      throw new Error(
        `FATAL SECURITY ERROR: Dedicated TOKEN_ENCRYPTION_KEY (>= ${MIN_PRODUCTION_KEY_LENGTH} chars) is required in production`
      );
    }
    return dedicated;
  }

  return dedicated || 'dev-local-oauth-token-key-32bytes';
}

function getDecryptionKeys() {
  const keys = [deriveKey(getPrimarySecret())];
  const legacyRaw = (process.env.TOKEN_ENCRYPTION_LEGACY_KEYS || '')
    .split(',')
    .map((entry) => entry.trim())
    .filter(Boolean);
  for (const legacySecret of legacyRaw) {
    keys.push(deriveKey(legacySecret));
  }
  return keys;
}

/**
 * Encrypts a sensitive OAuth token with AES-256-GCM for database storage.
 * Idempotent for already-encrypted `enc:v1:...` values.
 * @param {string | null | undefined} plaintext
 * @returns {string | null | undefined}
 */
function encryptToken(plaintext) {
  if (plaintext === null || plaintext === undefined || plaintext === '') {
    return plaintext;
  }
  const str = String(plaintext);
  if (str.startsWith(TOKEN_PREFIX)) {
    return str;
  }

  const key = deriveKey(getPrimarySecret());
  const iv = crypto.randomBytes(IV_LENGTH);
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
  const ciphertext = Buffer.concat([cipher.update(str, 'utf8'), cipher.final()]);
  const authTag = cipher.getAuthTag();

  return `${TOKEN_PREFIX}${iv.toString('base64url')}:${authTag.toString('base64url')}:${ciphertext.toString('base64url')}`;
}

/**
 * Decrypts a stored `enc:v1:...` token using primary or legacy rotation keys;
 * passes through legacy plaintext tokens unchanged.
 * @param {string | null | undefined} value
 * @returns {string | null | undefined}
 */
function decryptToken(value) {
  if (value === null || value === undefined || value === '') {
    return value;
  }
  const str = String(value);
  if (!str.startsWith(TOKEN_PREFIX)) {
    return str;
  }

  const parts = str.slice(TOKEN_PREFIX.length).split(':');
  if (parts.length !== 3) {
    throw new Error('Malformed encrypted OAuth token envelope');
  }

  const [ivB64, tagB64, dataB64] = parts;
  const iv = Buffer.from(ivB64, 'base64url');
  const authTag = Buffer.from(tagB64, 'base64url');
  const ciphertext = Buffer.from(dataB64, 'base64url');

  const keys = getDecryptionKeys();
  let lastError = null;
  for (const key of keys) {
    try {
      const decipher = crypto.createDecipheriv('aes-256-gcm', key, iv);
      decipher.setAuthTag(authTag);
      return Buffer.concat([decipher.update(ciphertext), decipher.final()]).toString('utf8');
    } catch (err) {
      lastError = err;
    }
  }
  throw lastError || new Error('Failed to decrypt OAuth token');
}

module.exports = {
  TOKEN_PREFIX,
  encryptToken,
  decryptToken,
};

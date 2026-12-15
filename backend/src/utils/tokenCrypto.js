const crypto = require('crypto');

const TOKEN_PREFIX = 'enc:v1:';
const IV_LENGTH = 12;

let cachedKeyMaterial = null;
let cachedDerivedKey = null;

function getEncryptionKey() {
  const isProd = process.env.NODE_ENV === 'production';
  const secret =
    process.env.TOKEN_ENCRYPTION_KEY ||
    process.env.HMAC_SECRET_KEY ||
    process.env.JWT_SECRET ||
    (isProd ? '' : 'dev-local-oauth-token-key');

  if (!secret || (isProd && secret.length < 16)) {
    throw new Error(
      'FATAL SECURITY ERROR: TOKEN_ENCRYPTION_KEY (or HMAC_SECRET_KEY/JWT_SECRET) is required in production'
    );
  }

  if (cachedKeyMaterial !== secret || !cachedDerivedKey) {
    cachedDerivedKey = crypto
      .createHash('sha256')
      .update(`runcyra-oauth-token-v1:${secret}`)
      .digest();
    cachedKeyMaterial = secret;
  }

  return cachedDerivedKey;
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

  const key = getEncryptionKey();
  const iv = crypto.randomBytes(IV_LENGTH);
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
  const ciphertext = Buffer.concat([cipher.update(str, 'utf8'), cipher.final()]);
  const authTag = cipher.getAuthTag();

  return `${TOKEN_PREFIX}${iv.toString('base64url')}:${authTag.toString('base64url')}:${ciphertext.toString('base64url')}`;
}

/**
 * Decrypts a stored `enc:v1:...` token; passes through legacy plaintext tokens unchanged.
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

  const decipher = crypto.createDecipheriv('aes-256-gcm', getEncryptionKey(), iv);
  decipher.setAuthTag(authTag);
  return Buffer.concat([decipher.update(ciphertext), decipher.final()]).toString('utf8');
}

module.exports = {
  TOKEN_PREFIX,
  encryptToken,
  decryptToken,
};

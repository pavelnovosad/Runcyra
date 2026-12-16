const { dbClient } = require('../core/database/DatabaseClient');
const { sanitizePath } = require('./sanitizeRoute');

const SENSITIVE_DETAIL_KEYS = new Set([
  'body',
  'prompt',
  'message',
  'messages',
  'password',
  'token',
  'secret',
  'authorization',
  'cookie',
  'email',
  'user_id',
  'userid',
  'ip',
]);

function sanitizeAlertDetails(value, depth = 0) {
  if (depth > 4) return '[Truncated]';
  if (value === null || value === undefined) return value;
  if (typeof value === 'string') {
    return value.slice(0, 200);
  }
  if (typeof value === 'number' || typeof value === 'boolean') {
    return value;
  }
  if (Array.isArray(value)) {
    return value.slice(0, 10).map((item) => sanitizeAlertDetails(item, depth + 1));
  }
  if (typeof value === 'object') {
    const out = {};
    for (const [k, v] of Object.entries(value)) {
      const lower = k.toLowerCase();
      if (SENSITIVE_DETAIL_KEYS.has(lower)) {
        continue;
      }
      if ((lower === 'path' || lower === 'route') && typeof v === 'string') {
        out[k] = sanitizePath(v).slice(0, 200);
        continue;
      }
      out[k] = sanitizeAlertDetails(v, depth + 1);
    }
    return out;
  }
  return String(value).slice(0, 200);
}

/**
 * Resilient System Alert Registry
 * Dispatches and persists operational alerts (sync issues, database down, latency budgets).
 */
const raiseSystemAlert = async (alertType, severity, message, details = {}) => {
  const safeMessage = sanitizePath(String(message || '')).slice(0, 240);
  const safeDetails = sanitizeAlertDetails(details);

  if (process.env.NODE_ENV === 'test') {
    return;
  }

  console.warn(`🚨 [SYSTEM ALERT] [${severity.toUpperCase()}] ${alertType}: ${safeMessage}`);

  // Prevent infinite query loops if pg is failing to connect
  if (alertType.startsWith('db_') || alertType.includes('database')) {
    return;
  }

  try {
    const sql = `
      INSERT INTO system_alerts (alert_type, severity, message, details)
      VALUES ($1, $2, $3, $4)
    `;
    await dbClient.query('RaiseSystemAlert', sql, [
      alertType,
      severity,
      safeMessage,
      JSON.stringify(safeDetails),
    ]);
  } catch (err) {
    console.error(`[ALERT SYSTEM FAILURE] Failed to write system alert: ${err.message}`);
  }
};

module.exports = { raiseSystemAlert, sanitizeAlertDetails };

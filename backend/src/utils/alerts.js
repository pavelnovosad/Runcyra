const { dbClient } = require('../core/database/DatabaseClient');

/**
 * Resilient System Alert Registry
 * Dispatches and persists operational alerts (sync issues, database down, latency budgets).
 */
const raiseSystemAlert = async (alertType, severity, message, details = {}) => {
  if (process.env.NODE_ENV === 'test') {
    return;
  }
  
  console.warn(`🚨 [SYSTEM ALERT] [${severity.toUpperCase()}] ${alertType}: ${message}`);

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
      message,
      JSON.stringify(details)
    ]);
  } catch (err) {
    console.error(`[ALERT SYSTEM FAILURE] Failed to write system alert: ${err.message}`);
  }
};

module.exports = { raiseSystemAlert };

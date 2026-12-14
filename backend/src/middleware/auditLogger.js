const { dbClient } = require('../core/database/DatabaseClient');

/**
 * Resilient Audit Trail Logger
 * Inserts security-sensitive and transactional user activities into audit_logs.
 */
const logAudit = async (userId, action, req, details = {}) => {
  // Gracefully skip full recording if running unit tests to prevent pool cleanup errors
  if (process.env.NODE_ENV === 'test') {
    return;
  }

  const ipAddress = req ? req.ip || req.headers['x-forwarded-for'] || '127.0.0.1' : 'system';

  try {
    const sql = `
      INSERT INTO audit_logs (user_id, action, ip_address, details)
      VALUES ($1, $2, $3, $4)
    `;
    await dbClient.query('RecordAuditLog', sql, [
      userId || 'anonymous',
      action,
      ipAddress,
      JSON.stringify(details),
    ]);
  } catch (err) {
    console.error(
      `[AUDIT LOG FAILURE] Failed to write audit trail for action '${action}':`,
      err.message
    );
  }
};

module.exports = { logAudit };

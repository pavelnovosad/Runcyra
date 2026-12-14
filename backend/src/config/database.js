/**
 * Database Adapter for Backward Compatibility
 * Routes queries through the resilient DatabaseClient.
 */

const { dbClient } = require('../core/database/DatabaseClient');

module.exports = {
  query: (text, params, retries, timeoutMs, callback) =>
    dbClient.query(text, params, retries, timeoutMs, callback),
  getClient: () => dbClient.getClient(),
  pool: dbClient.pool,
};

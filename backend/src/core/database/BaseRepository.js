/**
 * Base Repository Class
 */

const { dbClient } = require('./DatabaseClient');

class BaseRepository {
  constructor(tableName) {
    this.tableName = tableName;
    this.db = dbClient;
  }

  /**
   * Delegates query execution to the resilient dbClient.
   */
  async query(operationName, sqlText, params = [], options = {}) {
    return this.db.query(operationName, sqlText, params, options);
  }
}

module.exports = BaseRepository;

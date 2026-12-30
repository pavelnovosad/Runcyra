/**
 * Resilient Database Client Wrapper
 */

const { Pool } = require('pg');
const { isLocalDevEnv, isProductionLikeEnv } = require('../../utils/runtimeEnv');
const {
  DbClientDataError,
  DbConnectionError,
  DbQueryError,
  DbTimeoutError,
  DbConstraintError,
  isClientDataException,
} = require('../errors/DatabaseErrors');

class DatabaseClient {
  constructor() {
    this.isDegraded = false;
    const useSsl =
      isProductionLikeEnv() ||
      (process.env.DATABASE_URL || '').includes('amazonaws.com') ||
      process.env.DB_SSL === 'true';

    const poolMax = process.env.DB_POOL_MAX ? parseInt(process.env.DB_POOL_MAX, 10) : 20;
    const poolIdleTimeout = process.env.DB_POOL_IDLE_TIMEOUT
      ? parseInt(process.env.DB_POOL_IDLE_TIMEOUT, 10)
      : 30000;
    const poolConnTimeout = process.env.DB_POOL_CONN_TIMEOUT
      ? parseInt(process.env.DB_POOL_CONN_TIMEOUT, 10)
      : 1000;
    const statementTimeout = process.env.DB_STATEMENT_TIMEOUT
      ? parseInt(process.env.DB_STATEMENT_TIMEOUT, 10)
      : 5000;
    const parsedSlowQueryMs = process.env.DB_SLOW_QUERY_MS
      ? parseInt(process.env.DB_SLOW_QUERY_MS, 10)
      : 250;
    this.statementTimeout =
      Number.isFinite(statementTimeout) && statementTimeout > 0 ? statementTimeout : 5000;
    this.slowQueryMs =
      Number.isFinite(parsedSlowQueryMs) && parsedSlowQueryMs >= 0 ? parsedSlowQueryMs : 250;

    this.pool = new Pool({
      connectionString: process.env.DATABASE_URL,
      ssl: useSsl
        ? { rejectUnauthorized: process.env.PG_SSL_REJECT_UNAUTHORIZED !== 'false' }
        : false,
      max: poolMax,
      idleTimeoutMillis: poolIdleTimeout,
      connectionTimeoutMillis: poolConnTimeout,
      statement_timeout: this.statementTimeout,
    });

    this.pool.on('error', (err) => {
      console.error('Unexpected error on idle PG database connection:', err.message);
    });

    // Globally patch pool.query to route to our query parser/executor
    const self = this;
    this.pool.query = function (
      operationNameOrSql,
      paramsOrSql,
      retriesOrParams,
      timeoutMsOrRetries,
      callbackOrTimeout
    ) {
      return self.query(
        operationNameOrSql,
        paramsOrSql,
        retriesOrParams,
        timeoutMsOrRetries,
        callbackOrTimeout
      );
    };
  }

  async end() {
    await this.pool.end();
  }

  /**
   * Preferred explicit named-query entry point (no SQL-keyword sniffing).
   */
  async queryNamed(operationName, sqlText, params = [], options = {}) {
    return this.executeResilientQuery(operationName, sqlText, params, options);
  }

  /**
   * Executes a database query with retries, timeouts, error classification, and named operations tracing.
   * Supports two signatures:
   *   1. query(operationName, sqlText, params, options) -- Standard named instrumentation
   *   2. query(sqlText, params, retries, timeoutMs, callback) -- Legacy patched pool.query compatibility
   */
  async query(
    operationNameOrSql,
    paramsOrSql,
    retriesOrParams,
    timeoutMsOrRetries,
    callbackOrTimeout
  ) {
    // Determine if it is a named operation call:
    // A named operation starts with a standard identifier and does NOT contain SQL commands.
    const isNamedOperation =
      typeof operationNameOrSql === 'string' &&
      !operationNameOrSql.toUpperCase().includes('SELECT ') &&
      !operationNameOrSql.toUpperCase().includes('INSERT ') &&
      !operationNameOrSql.toUpperCase().includes('UPDATE ') &&
      !operationNameOrSql.toUpperCase().includes('DELETE ') &&
      !operationNameOrSql.toUpperCase().includes('CREATE ') &&
      !operationNameOrSql.toUpperCase().includes('DROP ') &&
      !operationNameOrSql.toUpperCase().includes('ALTER ');

    if (isNamedOperation) {
      const operationName = operationNameOrSql;
      const sqlText = paramsOrSql;
      const params = retriesOrParams || [];
      const options = timeoutMsOrRetries || {};
      return this.executeResilientQuery(operationName, sqlText, params, options);
    }

    // Otherwise, parse the legacy pool.query arguments
    const sqlText = operationNameOrSql;
    let actualParams = paramsOrSql || [];
    let actualRetries = retriesOrParams;
    let actualTimeout = timeoutMsOrRetries;
    let actualCallback = callbackOrTimeout;

    if (typeof actualParams === 'function') {
      actualCallback = actualParams;
      actualParams = [];
      actualRetries = undefined;
      actualTimeout = undefined;
    } else if (typeof actualRetries === 'function') {
      actualCallback = actualRetries;
      actualRetries = undefined;
      actualTimeout = undefined;
    } else if (typeof actualTimeout === 'function') {
      actualCallback = actualTimeout;
      actualTimeout = undefined;
    }

    const r = typeof actualRetries === 'number' ? actualRetries : 2;
    const options = { retries: r };
    if (typeof actualTimeout === 'number') {
      options.timeoutMs = actualTimeout;
    }

    if (actualCallback) {
      this.executeResilientQuery('LegacyAnonymousQuery', sqlText, actualParams, options)
        .then((res) => actualCallback(null, res))
        .catch((err) => actualCallback(err));
      return;
    }

    return this.executeResilientQuery('LegacyAnonymousQuery', sqlText, actualParams, options);
  }

  async executeResilientQuery(operationName, sqlText, params, options) {
    if (this.isDegraded) {
      const err = /** @type {Error & { code?: string }} */ (
        new Error('connect ECONNREFUSED 127.0.0.1:5432')
      );
      err.code = 'ECONNREFUSED';
      throw err;
    }
    const retries = options.retries ?? 2;
    const hasExplicitTimeout =
      typeof options.timeoutMs === 'number' &&
      Number.isFinite(options.timeoutMs) &&
      options.timeoutMs > 0;
    const safetyTimeoutMs = hasExplicitTimeout ? options.timeoutMs : this.statementTimeout + 1000;
    const reportedTimeoutMs = hasExplicitTimeout ? options.timeoutMs : this.statementTimeout;

    let attempt = 0;
    const start = Date.now();

    while (attempt < retries) {
      attempt++;
      let client;
      let timeoutId;
      try {
        client = await this.pool.connect();

        const timeoutPromise = new Promise((_, reject) => {
          timeoutId = setTimeout(() => {
            reject(new Error('DATABASE_TIMEOUT'));
          }, safetyTimeoutMs);
        });

        const queryPromise = client.query(sqlText, params);
        const result = await Promise.race([queryPromise, timeoutPromise]);

        clearTimeout(timeoutId);
        client.release();

        const duration = Date.now() - start;
        if (duration >= this.slowQueryMs) {
          console.warn(
            `[DB SLOW QUERY] [${operationName}] Duration: ${duration}ms | Attempt: ${attempt}/${retries}`
          );
        } else if (isLocalDevEnv() || process.env.DB_QUERY_DEBUG === 'true') {
          console.log(
            `[DB QUERY] [${operationName}] Duration: ${duration}ms | Attempt: ${attempt}/${retries}`
          );
        }
        return result;
      } catch (error) {
        if (timeoutId) clearTimeout(timeoutId);
        const isClientTimeout = error.message === 'DATABASE_TIMEOUT';
        const isServerCancel = error.code === '57014';
        const isTimeoutError = isClientTimeout || isServerCancel;
        if (client) {
          try {
            // Destroy only clients whose client-side timer expired while still in flight.
            // Server-side PostgreSQL statement_timeout (57014) leaves the connection reusable.
            client.release(isClientTimeout);
          } catch (_) {}
        }

        const isConnectionError =
          error.code === 'ENOTFOUND' ||
          error.code === 'EADDRNOTAVAIL' ||
          error.code === 'ECONNREFUSED' ||
          error.code === 'ETIMEDOUT' ||
          error.code === 'ECONNRESET' ||
          error.code === '08000' || // connection_exception
          error.code === '08003' || // connection_does_not_exist
          error.code === '08006' || // connection_failure
          error.code === '08001' || // sqlclient_unable_to_establish_sqlconnection
          error.code === '08004' || // sqlserver_rejected_establishment_of_sqlconnection
          error.code === '08007' || // transaction_resolution_unknown
          error.code === '08P01' || // protocol_violation
          error.code === '57P01' || // admin_shutdown
          error.code === '57P03' || // cannot_connect_now
          error.message.includes('connection') ||
          error.message.includes('Pool has been destroyed') ||
          error.message.includes('terminating connection');

        if (isConnectionError && !isTimeoutError && attempt < retries) {
          console.warn(
            `[DB RETRY] [${operationName}] failed (attempt ${attempt}/${retries}). Retrying in 150ms... Reason: ${error.message}`
          );
          await new Promise((resolve) => setTimeout(resolve, 150));
          continue;
        }

        const duration = Date.now() - start;
        console.error(
          `[DB ERROR] [${operationName}] Duration: ${duration}ms | Attempt: ${attempt} | Code: ${error.code || 'N/A'} | Message: ${error.message}`
        );

        // Asynchronously register operational alert
        try {
          const { raiseSystemAlert } = require('../../utils/alerts');
          raiseSystemAlert(
            'db_query_error',
            'warning',
            `Database query [${operationName}] failed: ${error.message}`,
            {
              operation: operationName,
              durationMs: duration,
              code: error.code,
              message: error.message,
            }
          ).catch(() => {});
        } catch (_) {}

        if (isTimeoutError) {
          const timeoutErr = new DbTimeoutError(
            `Query [${operationName}] timed out after ${reportedTimeoutMs}ms`,
            error
          );
          throw timeoutErr;
        }

        if (isConnectionError) {
          const connErr = new DbConnectionError(
            `Database connection failed on query [${operationName}]: ${error.message}`,
            error
          );
          throw connErr;
        }

        if (isClientDataException(error)) {
          throw new DbClientDataError(
            `Invalid client data on query [${operationName}]: ${error.message}`,
            error
          );
        }

        const isConstraint = error.code && error.code.startsWith('23');
        if (isConstraint) {
          const constErr = new DbConstraintError(
            `Database constraints violated on query [${operationName}]: ${error.message}`,
            error
          );
          throw constErr;
        }

        const queryErr = new DbQueryError(
          `Database query [${operationName}] failed: ${error.message}`,
          error
        );
        throw queryErr;
      }
    }
  }

  async getClient() {
    return this.pool.connect();
  }
}

const dbClientInstance = new DatabaseClient();

module.exports = {
  DatabaseClient,
  dbClient: dbClientInstance,
};

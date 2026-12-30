/**
 * Custom Domain Database Errors
 */

class DatabaseError extends Error {
  constructor(message, originalError = null) {
    super(message);
    this.name = this.constructor.name;
    this.originalError = originalError;
    this.status = 500;
    this.classification = 'DATABASE_ERROR';
    this.fallbackPayload = undefined;
    this.customMessage = undefined;
    if (originalError && originalError.code) {
      this.code = originalError.code;
    }
    Error.captureStackTrace(this, this.constructor);
  }
}

class DbClientDataError extends DatabaseError {
  constructor(message, originalError = null) {
    super(message, originalError);
    this.status = 400;
    this.classification = 'VALIDATION_ERROR';
  }
}

class DbConnectionError extends DatabaseError {
  constructor(message, originalError = null) {
    super(message, originalError);
    this.status = 503;
    this.classification = 'DB_CONNECTION_FAILURE';
  }
}

class DbQueryError extends DatabaseError {
  constructor(message, originalError = null) {
    super(message, originalError);
    this.status = 503;
    this.classification = 'DB_QUERY_FAILURE';
  }
}

class DbTimeoutError extends DatabaseError {
  constructor(message, originalError = null) {
    super(message, originalError);
    this.status = 503;
    this.classification = 'DB_CONNECTION_FAILURE';
  }
}

class DbConstraintError extends DatabaseError {
  constructor(message, originalError = null) {
    super(message, originalError);
    this.status = 400;
    this.classification = 'DB_CONSTRAINT_VIOLATION';
  }
}

/**
 * Checks whether an error is a PostgreSQL 22xxx client data exception
 * (invalid byte sequence, invalid text representation, numeric overflow, etc.).
 * @param {any} error
 * @returns {boolean}
 */
function isClientDataException(error) {
  if (!error) return false;
  const code = typeof error.code === 'string' ? error.code : '';
  const msg = typeof error.message === 'string' ? error.message : '';
  return (
    code.startsWith('22') ||
    msg.includes('invalid byte sequence') ||
    msg.includes('invalid input syntax') ||
    msg.includes('null bytes') ||
    msg.includes('22021') ||
    msg.includes('22P02')
  );
}

/**
 * Checks whether an error represents a transient/degraded database failure.
 * @param {any} error
 * @returns {boolean}
 */
function isDatabaseFailure(error) {
  if (!error) return false;
  const code = typeof error.code === 'string' ? error.code : '';
  const msg = typeof error.message === 'string' ? error.message.toLowerCase() : '';
  return (
    error instanceof DbConnectionError ||
    error instanceof DbTimeoutError ||
    error instanceof DbQueryError ||
    error.classification === 'DB_CONNECTION_FAILURE' ||
    error.classification === 'DB_QUERY_FAILURE' ||
    code === 'ECONNREFUSED' ||
    code === 'ENOTFOUND' ||
    code === 'ETIMEDOUT' ||
    code.startsWith('08') ||
    code.startsWith('57') ||
    code.startsWith('42') ||
    code.startsWith('XX') ||
    msg.includes('database_timeout') ||
    msg.includes('timeout') ||
    msg.includes('connection') ||
    msg.includes('pool') ||
    msg.includes('relation')
  );
}

/**
 * Converts a raw database error into a standardized HTTP response tuple.
 * @param {any} error
 * @returns {{ status: number, body: Record<string, any> } | null}
 */
function mapDatabaseErrorToResponse(error) {
  if (!error) return null;
  if (error instanceof DbClientDataError || isClientDataException(error)) {
    return {
      status: 400,
      body: {
        error: 'Invalid input syntax or data representation',
        code: 'VALIDATION_ERROR',
      },
    };
  }
  if (error instanceof DbConstraintError) {
    return {
      status: 400,
      body: {
        error: 'Database constraint violation',
        code: 'DB_CONSTRAINT_VIOLATION',
      },
    };
  }
  if (error instanceof DatabaseError || isDatabaseFailure(error)) {
    const fallback =
      error.fallbackPayload && typeof error.fallbackPayload === 'object'
        ? error.fallbackPayload
        : {};
    const code = error.classification || 'DB_CONNECTION_FAILURE';
    const message =
      error.customMessage ||
      'Service is temporarily degraded due to database connection or query issues.';
    return {
      status: 503,
      body: {
        ...fallback,
        degraded: true,
        error: message,
        code,
      },
    };
  }
  return null;
}

/**
 * Attaches optional degradation metadata to an error and forwards it to Express
 * global error middleware via `next(error)`.
 */
function forwardDatabaseError(next, error, fallbackPayload = {}, customMessage = '') {
  if (error && typeof error === 'object') {
    error.fallbackPayload = fallbackPayload;
    if (customMessage) error.customMessage = customMessage;
  }
  return next(error);
}

module.exports = {
  DatabaseError,
  DbClientDataError,
  DbConnectionError,
  DbQueryError,
  DbTimeoutError,
  DbConstraintError,
  isClientDataException,
  isDatabaseFailure,
  mapDatabaseErrorToResponse,
  forwardDatabaseError,
};

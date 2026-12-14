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
    if (originalError && originalError.code) {
      this.code = originalError.code;
    }
    Error.captureStackTrace(this, this.constructor);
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
    this.status = 500;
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

module.exports = {
  DatabaseError,
  DbConnectionError,
  DbQueryError,
  DbTimeoutError,
  DbConstraintError,
};

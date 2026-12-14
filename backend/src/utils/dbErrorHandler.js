/**
 * Centralized Database Error Handler & Graceful Degradation Helper
 */
const handleDBError = (res, error, fallbackPayload = {}, customMessage = '') => {
  if (!error) {
    return res.status(500).json({ error: 'Internal server error', code: 'INTERNAL_SERVER_ERROR' });
  }

  // Map PostgreSQL 22xxx data exceptions (e.g. 22021 invalid byte sequence / null bytes,
  // 22P02 invalid text representation, 22003 numeric value out of range, etc.)
  // to client validation errors (HTTP 400 or 422) instead of 500.
  const isClientDataException =
    (error.code && typeof error.code === 'string' && error.code.startsWith('22')) ||
    (error.message &&
      typeof error.message === 'string' &&
      (error.message.includes('invalid byte sequence') ||
        error.message.includes('invalid input syntax') ||
        error.message.includes('null bytes') ||
        error.message.includes('22021') ||
        error.message.includes('22P02')));

  if (isClientDataException) {
    console.warn('Client data exception caught in DB layer:', error.message);
    return res.status(400).json({
      error: 'Invalid input syntax or data representation',
      code: 'VALIDATION_ERROR',
    });
  }

  const isDBFailure =
    error.classification === 'DB_CONNECTION_FAILURE' ||
    error.classification === 'DB_QUERY_FAILURE' ||
    error.code === 'ECONNREFUSED' ||
    error.code === 'ENOTFOUND' ||
    error.code === 'ETIMEDOUT' ||
    (error.code &&
      typeof error.code === 'string' &&
      (error.code.startsWith('08') || // Connection exceptions
        error.code.startsWith('57') || // Operator intervention (shutdown/etc)
        error.code.startsWith('42') || // Syntax / undefined table (42P01)
        error.code.startsWith('XX'))) || // Internal PG errors
    (error.message &&
      typeof error.message === 'string' &&
      (error.message.includes('DATABASE_TIMEOUT') ||
        error.message.toLowerCase().includes('timeout') ||
        error.message.toLowerCase().includes('connection') ||
        error.message.toLowerCase().includes('pool') ||
        error.message.toLowerCase().includes('relation') ||
        error.message.toLowerCase().includes('query') ||
        error.message.toLowerCase().includes('select')));

  if (isDBFailure) {
    console.error('Database degradation handler triggered:', error.message);
    const code = error.classification || 'DB_CONNECTION_FAILURE';
    const message =
      customMessage ||
      `Service is temporarily degraded due to database connection or query issues.`;

    return res.status(503).json({
      ...fallbackPayload,
      degraded: true,
      error: message,
      code,
    });
  }

  // For other unexpected non-DB errors, return 500 without leaking internals
  console.error('Unhandled database controller error:', error);
  return res.status(500).json({
    error: 'Internal server error',
    code: 'INTERNAL_SERVER_ERROR',
  });
};

module.exports = { handleDBError };

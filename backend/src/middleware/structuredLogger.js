/**
 * Structured Logging Middleware
 * Outputs complete request context as clean JSON logs for telemetry and observability.
 */

module.exports = (req, res, next) => {
  const start = Date.now();
  
  res.on('finish', () => {
    const durationMs = Date.now() - start;
    const userId = req.userId || req.user?.id || req.params?.userId || 'anonymous';
    const degraded = res.locals.degraded || res.statusCode === 503;
    
    const logData = {
      timestamp: new Date().toISOString(),
      requestId: req.id || 'N/A',
      userId,
      method: req.method,
      route: req.originalUrl || req.path,
      statusCode: res.statusCode,
      durationMs,
      degraded,
    };
    
    console.log(JSON.stringify(logData));

    // Record latency metrics for the admin stats dashboard
    try {
      const stats = req.app.get('latencyStats') || [];
      stats.push({
        path: req.originalUrl || req.path,
        method: req.method,
        durationMs,
        statusCode: res.statusCode,
        timestamp: logData.timestamp
      });
      if (stats.length > 100) {
        stats.shift();
      }
      req.app.set('latencyStats', stats);
    } catch (_) {}
  });
  
  next();
};

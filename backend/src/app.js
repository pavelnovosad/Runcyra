/**
 * Main Application Factory
 * Athletics Platform Backend API
 */

require('dotenv').config();
const express = require('express');
const cors = require('cors');
const compression = require('compression');
const { isLocalDevEnv, isProductionLikeEnv } = require('./utils/runtimeEnv');
const redisService = require('./services/redisService');

function createApp(dbPool) {
  const app = express();

  // Enable gzip compression for heavy telemetry route arrays to optimize mobile cellular data usage
  app.use(
    compression({
      threshold: 1024,
      filter: (req, res) => {
        if (req.headers['x-no-compression']) return false;
        return compression.filter(req, res);
      },
    })
  );

  // Make pool available to controllers
  app.set('db', dbPool);
  app.set('requestHistory', []);

  // Enable trust proxy only when explicitly configured behind a reverse proxy
  app.set(
    'trust proxy',
    process.env.TRUST_PROXY === 'true' || process.env.TRUST_PROXY === '1' ? 1 : false
  );

  // Security response headers.
  //
  // middleware/securityHeaders.js was written and exported but never mounted, so
  // every response shipped without nosniff, X-Frame-Options, HSTS or CSP. It has
  // to run before anything can respond, hence its position here.
  app.use(require('./middleware/securityHeaders'));

  // Request tracing & logging
  app.use(require('./middleware/requestId'));
  app.use(require('./middleware/structuredLogger'));

  // Health/readiness probes mounted before optionalAuth and global rateLimiter (zero Redis overhead)
  app.get('/health', async (req, res) => {
    let dbStatus = 'disconnected';
    try {
      // Fast ping with 1 attempt and 600ms timeout to avoid hanging the check
      await dbPool.query('SELECT 1', [], 1, 600);
      dbStatus = 'connected';
    } catch (err) {
      console.error('Health check DB error:', err.message);
      dbStatus = 'disconnected';
      res.locals.degraded = true;
    }

    res.json({
      status: dbStatus === 'connected' ? 'ok' : 'degraded',
      timestamp: new Date().toISOString(),
      version: '2.0.0',
      services: {
        database: dbStatus,
        ai: 'operational',
        gamification: 'operational',
        monetization: 'operational',
      },
    });
  });

  // Liveness probe (Checks if application process is running)
  app.get('/health/live', (req, res) => {
    res.json({
      status: 'ok',
      timestamp: new Date().toISOString(),
    });
  });

  // Readiness probe (Checks dependent database, Redis cache, and deployed commit)
  app.get('/health/ready', async (req, res) => {
    let dbStatus = 'disconnected';
    try {
      await dbPool.query('SELECT 1', [], 1, 600); // 1 attempt, 600ms timeout
      dbStatus = 'connected';
    } catch (err) {
      dbStatus = 'disconnected';
    }

    const activeRedis = redisService.getRedisClient();
    const redisStatus = activeRedis && activeRedis.isReady ? 'connected' : 'fallback';
    const commitSha = process.env.APP_COMMIT_SHA || process.env.GITHUB_SHA || 'unknown';

    if (dbStatus === 'connected') {
      res.json({
        status: 'ready',
        commitSha,
        timestamp: new Date().toISOString(),
        services: { database: 'connected', redis: redisStatus },
      });
    } else {
      res.status(503).json({
        status: 'not_ready',
        commitSha,
        timestamp: new Date().toISOString(),
        services: { database: 'disconnected', redis: redisStatus },
      });
    }
  });

  // Telemetry & Performance Budget middlewares
  const featureTracker = require('./core/middleware/featureTracker');
  const performanceBudget = require('./core/middleware/performanceBudget');
  const rateLimiter = require('./middleware/rateLimiter');

  app.use(performanceBudget);
  app.use(rateLimiter.pipelinedAuthAndLimit({ scope: 'global', max: 300, windowMs: 60000 }));
  app.use(featureTracker);
  app.use(require('./middleware/aiErrorAlert'));

  // Share one rate-limiter bucket across legacy and /api/v1 mounts so limits cannot be doubled
  const authLimiter = rateLimiter({ scope: 'auth', max: 15, windowMs: 60000 });
  const webhookLimiter = rateLimiter({ scope: 'webhook', max: 30, windowMs: 60000 });
  app.use('/auth', authLimiter);
  app.use('/api/v1/auth', authLimiter);
  app.use('/webhook', webhookLimiter);
  app.use('/api/v1/webhook', webhookLimiter);

  // Middleware
  const configuredOrigin = process.env.FRONTEND_URL;
  app.use(
    cors({
      origin: (origin, callback) => {
        // Allow requests with no origin (mobile apps, server-to-server, curl)
        if (!origin) return callback(null, true);

        if (isLocalDevEnv()) {
          return callback(null, true);
        }

        if (configuredOrigin && configuredOrigin !== '*') {
          const allowed = configuredOrigin.split(',').map((s) => s.trim());
          if (allowed.includes(origin)) {
            return callback(null, true);
          }
          return callback(new Error('CORS blocked: Origin not allowed'));
        }

        return callback(new Error('CORS blocked: FRONTEND_URL not configured'));
      },
      credentials: true,
      methods: ['GET', 'POST', 'PUT', 'DELETE', 'PATCH', 'OPTIONS'],
      allowedHeaders: [
        'Content-Type',
        'Authorization',
        'X-Requested-With',
        'X-Request-ID',
        'x-signature',
      ],
      maxAge: 86400,
    })
  );

  app.use((req, res, next) => {
    if (req.method === 'POST' || req.method === 'PUT' || req.method === 'PATCH') {
      const contentLength = parseInt(String(req.headers['content-length'] || '0'), 10);
      const hasBody =
        (Number.isFinite(contentLength) && contentLength > 0) ||
        Boolean(req.headers['transfer-encoding']);
      if (hasBody) {
        const contentType = String(req.headers['content-type'] || '');
        if (
          !/^(application\/json|application\/x-www-form-urlencoded|multipart\/form-data)\b/i.test(
            contentType
          )
        ) {
          return res.status(415).json({ error: 'Unsupported Media Type' });
        }
      }
    }
    return next();
  });

  app.use(express.json({ limit: '1mb' }));
  app.use(express.urlencoded({ extended: true, limit: '1mb' }));

  // Request circular buffer logging middleware.
  //
  // This buffer is readable in full through GET /dev/control/request-history, so
  // it is only populated when that surface actually exists — a production
  // process with no DEV_CONTROL_TOKEN never holds request bodies in memory at
  // all. Bodies are redacted on the way in as well: /api/v1/auth/* matches the
  // capture filter, so sign-in payloads would otherwise land here verbatim.
  const {
    devControlsEnabled,
    requireDevControl,
    redactBody,
  } = require('./middleware/devControlGuard');
  const devControlsAvailable = devControlsEnabled();

  app.use((req, res, next) => {
    // Only capture POST requests starting with /api/ that aren't developer controls
    if (
      devControlsAvailable &&
      req.method === 'POST' &&
      req.path.startsWith('/api/') &&
      !req.path.includes('/dev/control')
    ) {
      const history = app.get('requestHistory') || [];
      const crypto = require('crypto');
      const reqId = crypto.randomUUID
        ? crypto.randomUUID()
        : Date.now().toString() + Math.random().toString().slice(2, 6);

      history.push({
        id: reqId,
        timestamp: new Date().toISOString(),
        path: req.path,
        method: req.method,
        body: redactBody(req.body || {}),
        headers: {
          'content-type': req.headers['content-type'],
        },
      });
      if (history.length > 50) {
        history.shift();
      }
      app.set('requestHistory', history);
    }
    next();
  });

  // Register global XSS input sanitizer to completely neutralize persistent/reflected attacks
  const { sanitizeInputMiddleware } = require('./middleware/validator');
  app.use(sanitizeInputMiddleware);

  // API Info
  app.get('/api', (req, res) => {
    res.json({
      name: 'Athletics Platform API',
      version: '2.0.0',
      description: 'Full sports science backend with AI coaching',
      endpoints: {
        auth: '/api/v1/auth/*',
        activities: '/api/v1/activities/*',
        stats: '/api/v1/stats/*',
        webhooks: '/api/v1/webhook/*',
        ai: '/api/v1/ai/*',
        gamification: '/api/v1/gamification/*',
        nutrition: '/api/v1/nutrition/*',
        social: '/api/v1/social/*',
        meets: '/api/v1/meets/*',
        privacy: '/api/v1/privacy/*',
        crashReports: '/api/v1/crash-reports/*',
        mapy: '/api/v1/mapy/*',
        subscription: '/api/v1/gamification/subscription/*',
      },
    });
  });

  // Import routes
  const authRoutes = require('./routes/auth');
  const activityRoutes = require('./routes/activities');
  const statsRoutes = require('./routes/stats');
  const webhookRoutes = require('./routes/webhooks');
  const aiRoutes = require('./routes/ai');
  const gamificationRoutes = require('./routes/gamification');
  const nutritionRoutes = require('./routes/nutrition');
  const devRoutes = require('./routes/dev');
  const meetsRoutes = require('./routes/meets');
  const privacyRoutes = require('./routes/privacy');
  const socialRoutes = require('./routes/social');
  const crashReportsRoutes = require('./routes/crashReports');
  const mapyRoutes = require('./routes/mapy');

  // Mount API v1 routes
  const v1Router = express.Router();
  v1Router.use('/auth', authRoutes);
  v1Router.use('/activities', activityRoutes);
  v1Router.use('/stats', statsRoutes);
  v1Router.use('/webhook', webhookRoutes);
  v1Router.use('/ai', aiRoutes);
  v1Router.use('/gamification', gamificationRoutes);
  v1Router.use('/nutrition', nutritionRoutes);
  v1Router.use('/meets', meetsRoutes);
  v1Router.use('/privacy', privacyRoutes);
  v1Router.use('/social', socialRoutes);
  v1Router.use('/crash-reports', crashReportsRoutes);
  v1Router.use('/mapy', mapyRoutes);
  v1Router.use('/dev/control', requireDevControl, devRoutes);
  app.use('/api/v1', v1Router);

  // Leaderboard sync endpoint (internal use).
  //
  // "Internal" was a naming convention, not a control: the route was mounted at
  // the root with no middleware, so anyone could trigger a full leaderboard
  // recomputation on demand. It now needs the same dev-control token as the
  // debugging surface, and it no longer returns the raw error message.
  app.post('/internal/sync-leaderboards', requireDevControl, async (req, res) => {
    try {
      const { initCronJobs } = require('./jobs/scheduledJobs');
      const jobs = initCronJobs(dbPool);
      await jobs.weeklyLeaderboard.handler();
      res.json({ success: true, message: 'Leaderboards synced' });
    } catch (error) {
      console.error('sync-leaderboards failed:', error);
      res.status(500).json({ error: 'Leaderboard sync failed' });
    }
  });

  // Centralized global error handling middleware
  app.use(
    (
      /** @type {Error & { status?: number; statusCode?: number; type?: string; code?: string }} */ err,
      req,
      res,
      next
    ) => {
      // 1. JSON parsing syntax error
      if (
        err instanceof SyntaxError &&
        (err.status === 400 || err.statusCode === 400) &&
        'body' in err
      ) {
        return res.status(400).json({ error: 'Malformed JSON payload', code: 'BAD_REQUEST' });
      }
      if (err instanceof SyntaxError) {
        return res.status(400).json({ error: 'Invalid request syntax', code: 'BAD_REQUEST' });
      }

      // 2. Payload size limit exceeded (e.g. body > 10MB)
      if (err.type === 'entity.too.large' || err.status === 413 || err.statusCode === 413) {
        return res
          .status(413)
          .json({ error: 'Payload exceeds size limit (10MB)', code: 'PAYLOAD_TOO_LARGE' });
      }

      // 3. URI decoding error (e.g. malformed %-encoding in URL parameters)
      if (err instanceof URIError) {
        return res.status(400).json({ error: 'Malformed URL encoding', code: 'BAD_REQUEST' });
      }

      // 4. Call stack limit / recursion errors from adversarial payloads
      if (err instanceof RangeError) {
        return res
          .status(400)
          .json({ error: 'Payload complexity exceeds permitted limits', code: 'BAD_REQUEST' });
      }

      // 5. Centralized DatabaseError / PostgreSQL error mapping
      const { mapDatabaseErrorToResponse } = require('./core/errors/DatabaseErrors');
      const mappedDbErr = mapDatabaseErrorToResponse(err);
      if (mappedDbErr) {
        if (mappedDbErr.status >= 500) {
          console.error('Database degradation handler triggered:', err.message);
        } else if (mappedDbErr.body.code === 'VALIDATION_ERROR') {
          console.warn('Client data exception caught in DB layer:', err.message);
        }
        return res.status(mappedDbErr.status).json(mappedDbErr.body);
      }

      // 6. Default fallback
      const statusCode = err.status || err.statusCode || 500;
      if (statusCode >= 500) {
        console.error('Unhandled server error:', err);
        return res.status(statusCode).json({
          error: 'Internal server error',
          code: 'INTERNAL_SERVER_ERROR',
        });
      }

      res.status(statusCode).json({
        error: isProductionLikeEnv() ? 'Request failed' : err.message || 'Request error',
        code: err.code || 'BAD_REQUEST',
      });
    }
  );

  // 404 handler
  app.use((req, res) => {
    res.status(404).json({
      error: 'Not found',
      path: req.path,
      method: req.method,
    });
  });

  return app;
}

const { dbClient } = require('./core/database/DatabaseClient');
const appInstance = createApp(dbClient);

// Support executing directly (start listener via bootstrap) for backward compatibility
if (require.main === module) {
  require('./bootstrap');
}

const exportedApp = /** @type {import('express').Express & { createApp: typeof createApp }} */ (
  appInstance
);
exportedApp.createApp = createApp;
module.exports = exportedApp;

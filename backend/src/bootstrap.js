/**
 * App Bootstrapping & Lifecycle Management
 */

require('dotenv').config();
const { dbClient } = require('./core/database/DatabaseClient');
const app = require('./app');

const PORT = process.env.PORT || 3000;

async function bootstrap() {
  console.log('⚡ STARTING APPLICATION BOOTSTRAP...');

  // 1. Diagnostics & Env completeness audit
  console.log('🔎 Running environment diagnostics...');
  const requiredEnv = ['DATABASE_URL'];
  const missingEnv = requiredEnv.filter((key) => !process.env[key]);

  if (missingEnv.length > 0) {
    console.error(`❌ CRITICAL: Missing required environment variables: ${missingEnv.join(', ')}`);
    process.exit(1);
  }

  console.log(`  ✓ Environment validation complete (DB URL present)`);
  console.log(`  ✓ Mode: ${process.env.NODE_ENV || 'development'}`);
  console.log(
    `  ✓ Database Host: ${process.env.DATABASE_URL ? new URL(process.env.DATABASE_URL).hostname : 'N/A'}`
  );

  // 2. Database Connection Test
  console.log('💾 Testing database connection...');
  try {
    // Ping with short timeout to verify connection is actually active
    await dbClient.query('PingConnection', 'SELECT 1', [], { retries: 1, timeoutMs: 1000 });
    console.log('  ✓ Database connection established successfully');
  } catch (err) {
    console.warn(`⚠️ WARNING: Database connection failed during startup: ${err.message}`);
    console.warn('  App starting in DEGRADED mode');
  }

  // 3. Initialize background scheduled jobs
  console.log('⏰ Initializing scheduled cron jobs...');
  try {
    const { initCronJobs } = require('./jobs/scheduledJobs');
    initCronJobs(dbClient);
    console.log('  ✓ Scheduled jobs initialized');
  } catch (cronErr) {
    console.error('⚠️ WARNING: Failed to initialize scheduled jobs:', cronErr.message);
  }

  // 4. Start Express HTTP server
  const server = app.listen(PORT, () => {
    console.log('');
    console.log('╔═══════════════════════════════════════════════════════════╗');
    console.log('║       ATHLETICS PLATFORM API - v2.0.0                     ║');
    console.log('╠═══════════════════════════════════════════════════════════╣');
    console.log(`║  Server running on port ${PORT}                              ║`);
    console.log(`║  Health check: http://localhost:${PORT}/health               ║`);
    console.log(`║  API info: http://localhost:${PORT}/api                       ║`);
    console.log('╠═══════════════════════════════════════════════════════════╣');
    console.log('║  Status: OPERATIONAL                                      ║');
    console.log('╚═══════════════════════════════════════════════════════════╝');
    console.log('');
  });

  // 4. Graceful Shutdown hook setup
  const gracefulShutdown = async (signal) => {
    console.log(`\n🛑 Received ${signal}. Starting graceful shutdown...`);

    // Set a timeout to force shutdown if cleaning up takes too long
    const forceShutdownTimeout = setTimeout(() => {
      console.error('❌ Graceful shutdown timed out. Forcing termination.');
      process.exit(1);
    }, 10000);

    try {
      console.log('  Closing HTTP server listener...');
      await new Promise((resolve) => server.close(resolve));
      console.log('  ✓ HTTP server closed');

      console.log('  Ending database connection pool...');
      await dbClient.end();
      console.log('  ✓ Database pool ended');

      clearTimeout(forceShutdownTimeout);
      console.log('  ✓ Shutdown complete. Goodbye.');
      process.exit(0);
    } catch (err) {
      console.error('❌ Error during graceful shutdown:', err);
      process.exit(1);
    }
  };

  process.on('SIGTERM', () => gracefulShutdown('SIGTERM'));
  process.on('SIGINT', () => gracefulShutdown('SIGINT'));
}

bootstrap().catch((err) => {
  console.error('❌ CRITICAL: Bootstrap crashed:', err);
  process.exit(1);
});

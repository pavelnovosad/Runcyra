const fs = require('fs');
const os = require('os');
const path = require('path');
const { dbClient } = require('../core/database/DatabaseClient');

/**
 * Executes a comprehensive system stability audit.
 */
async function runStabilityAudit() {
  console.log('🔍 STARTING SYSTEM STABILITY AUDIT...');
  const reportPath =
    process.env.STABILITY_AUDIT_REPORT_PATH ||
    path.join(os.tmpdir(), 'stability_audit_report.json');

  const report = {
    timestamp: new Date().toISOString(),
    status: 'HEALTHY',
    checks: {
      databaseConnection: 'UNKNOWN',
      slowQueries: [],
      syncJobsHealth: {},
      featureUsageOverview: [],
    },
    recommendations: [],
  };

  // 1. Test database connection
  try {
    await dbClient.query('AuditPing', 'SELECT 1', [], { timeoutMs: 1000 });
    report.checks.databaseConnection = 'ONLINE';
  } catch (err) {
    report.checks.databaseConnection = 'DEGRADED';
    report.status = 'DEGRADED';
    report.recommendations.push(
      'Database connection is currently degraded. Please verify AWS RDS connectivity.'
    );
  }

  // 2. Audit slow-running queries and sync failures if DB is online (parallelized)
  if (report.checks.databaseConnection === 'ONLINE') {
    const syncStatsSql = `
      SELECT status, COUNT(*), AVG(retry_count) as avg_retries
      FROM sync_jobs
      GROUP BY status;
    `;
    const usageSql = `
      SELECT feature_name, COUNT(*) as usage_count, MAX(accessed_at) as last_access
      FROM feature_usage
      GROUP BY feature_name
      ORDER BY usage_count ASC;
    `;

    const [syncSettled, usageSettled] = await Promise.allSettled([
      dbClient.query('AuditSyncJobs', syncStatsSql),
      dbClient.query('AuditFeatureUsage', usageSql),
    ]);

    if (syncSettled.status === 'fulfilled') {
      report.checks.syncJobsHealth = syncSettled.value.rows.reduce((acc, row) => {
        acc[row.status] = {
          count: parseInt(row.count),
          avgRetries: parseFloat(row.avg_retries),
        };
        return acc;
      }, {});

      const failedSyncs = report.checks.syncJobsHealth.failed?.count || 0;
      if (failedSyncs > 5) {
        report.recommendations.push(
          `High number of failed sync activities (${failedSyncs}). Review Strava API webhook logs.`
        );
      }
    } else {
      console.warn(
        'Failed to query sync stats for audit:',
        syncSettled.reason?.message || syncSettled.reason
      );
    }

    if (usageSettled.status === 'fulfilled') {
      report.checks.featureUsageOverview = usageSettled.value.rows;

      const lowUseFeatures = usageSettled.value.rows.filter((f) => parseInt(f.usage_count) < 10);
      if (lowUseFeatures.length > 0) {
        report.recommendations.push(
          `The following features have extremely low engagement and are recommended for pruning: ${lowUseFeatures.map((f) => f.feature_name).join(', ')}.`
        );
      }
    } else {
      console.warn(
        'Failed to query feature usage stats for audit:',
        usageSettled.reason?.message || usageSettled.reason
      );
    }
  } else {
    report.checks.syncJobsHealth = { status: 'DEGRADED', reason: 'Database is offline' };
    report.checks.featureUsageOverview = [];
  }

  // Save report asynchronously without blocking the Express event loop
  try {
    await fs.promises.writeFile(reportPath, JSON.stringify(report, null, 2), 'utf8');
    console.log(`✓ Stability audit completed. Report written to: ${reportPath}`);
  } catch (fsErr) {
    console.error('Failed to write stability audit report:', fsErr);
  }

  return report;
}

// Support direct execution
if (require.main === module) {
  runStabilityAudit()
    .then(() => process.exit(0))
    .catch((err) => {
      console.error('Audit failed:', err);
      process.exit(1);
    });
}

module.exports = { runStabilityAudit };

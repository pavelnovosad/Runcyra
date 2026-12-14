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

  // 2. Audit slow-running queries and sync failures if DB is online
  if (report.checks.databaseConnection === 'ONLINE') {
    try {
      // Find sync job stats
      const syncStatsSql = `
        SELECT status, COUNT(*), AVG(retry_count) as avg_retries 
        FROM sync_jobs 
        GROUP BY status;
      `;
      const syncResult = await dbClient.query('AuditSyncJobs', syncStatsSql);
      report.checks.syncJobsHealth = syncResult.rows.reduce((acc, row) => {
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
    } catch (err) {
      console.warn('Failed to query sync stats for audit:', err.message);
    }

    try {
      // Find low usage features to recommend pruning
      const usageSql = `
        SELECT feature_name, COUNT(*) as usage_count, MAX(accessed_at) as last_access
        FROM feature_usage
        GROUP BY feature_name
        ORDER BY usage_count ASC;
      `;
      const usageResult = await dbClient.query('AuditFeatureUsage', usageSql);
      report.checks.featureUsageOverview = usageResult.rows;

      const lowUseFeatures = usageResult.rows.filter((f) => parseInt(f.usage_count) < 10);
      if (lowUseFeatures.length > 0) {
        report.recommendations.push(
          `The following features have extremely low engagement and are recommended for pruning: ${lowUseFeatures.map((f) => f.feature_name).join(', ')}.`
        );
      }
    } catch (err) {
      console.warn('Failed to query feature usage stats for audit:', err.message);
    }
  } else {
    report.checks.syncJobsHealth = { status: 'DEGRADED', reason: 'Database is offline' };
    report.checks.featureUsageOverview = [];
  }

  // Save report to file
  try {
    fs.writeFileSync(reportPath, JSON.stringify(report, null, 2), 'utf8');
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

const express = require('express');
const router = express.Router();
const { dbClient } = require('../core/database/DatabaseClient');
const axios = require('axios');

// POST /api/v1/dev/control/force-degrade - Toggles DB connection failure simulation
router.post('/force-degrade', (req, res) => {
  const { enable } = req.body;
  dbClient.isDegraded = enable !== undefined ? !!enable : !dbClient.isDegraded;
  res.json({ success: true, degraded: dbClient.isDegraded });
});

// GET /api/v1/dev/control/inspect-sync - Get queue sync statistics
router.get('/inspect-sync', async (req, res) => {
  try {
    const pool = req.app.get('db');
    const result = await pool.query('SELECT status, COUNT(*) FROM sync_jobs GROUP BY status', []);

    const stats = result.rows.reduce((acc, row) => {
      acc[row.status] = parseInt(row.count, 10);
      return acc;
    }, {});

    const queuedCount = stats.queued || 0;
    const processingCount = stats.processing || 0;

    res.json({
      syncQueueLength: queuedCount + processingCount,
      activeJobs: processingCount,
      lastSyncedTimestamp: new Date().toISOString(),
      status: processingCount > 0 ? 'processing' : 'idle',
      pendingTransactions: queuedCount,
      stats,
    });
  } catch (error) {
    console.error('[DevControl] Sync queue status error:', error?.message || error);
    res.json({
      syncQueueLength: 0,
      activeJobs: 0,
      lastSyncedTimestamp: new Date().toISOString(),
      status: 'idle',
      pendingTransactions: 0,
      degraded: true,
      error: 'Sync queue status unavailable',
    });
  }
});

// GET /api/v1/dev/control/stats - Get system table counts and health diagnostics
router.get('/stats', async (req, res) => {
  try {
    const pool = req.app.get('db');
    const tableCounts = {
      users: 0,
      activities: 0,
      syncJobs: 0,
      featureUsage: 0,
      nutritionLogs: 0,
      leaderboard: 0,
    };

    let featurePopularity = [];
    let syncStats = { completed: 0, failed: 0, queued: 0, running: 0 };
    let recentAlertsCount = 0;
    let aiAlertsCount = 0;

    try {
      const [countsRes, popRes, syncStatsRes, alertsRes] = await Promise.all([
        pool.query(
          `SELECT
             (SELECT COUNT(*)::int FROM users) AS users_count,
             (SELECT COUNT(*)::int FROM activities) AS activities_count,
             (SELECT COUNT(*)::int FROM nutrition_logs) AS nutrition_logs_count,
             (SELECT COUNT(*)::int FROM leaderboard) AS leaderboard_count`,
          []
        ),
        pool.query(
          'SELECT feature_name as name, COUNT(*)::int as count FROM feature_usage GROUP BY feature_name ORDER BY count DESC',
          []
        ),
        pool.query('SELECT status, COUNT(*)::int as count FROM sync_jobs GROUP BY status', []),
        pool.query(
          `SELECT alert_type, COUNT(*)::int as count
           FROM system_alerts
           WHERE resolved = false AND created_at >= NOW() - INTERVAL '24 hours'
           GROUP BY alert_type`,
          []
        ),
      ]);

      const countRow = countsRes.rows[0] || {};
      tableCounts.users = parseInt(countRow.users_count, 10) || 0;
      tableCounts.activities = parseInt(countRow.activities_count, 10) || 0;
      tableCounts.nutritionLogs = parseInt(countRow.nutrition_logs_count, 10) || 0;
      tableCounts.leaderboard = parseInt(countRow.leaderboard_count, 10) || 0;

      // Derive featureUsage total from grouped rows to avoid a second table scan
      let totalFeatureUsage = 0;
      featurePopularity = popRes.rows.map((r) => {
        const count = parseInt(r.count, 10) || 0;
        totalFeatureUsage += count;
        return { name: r.name, count };
      });
      tableCounts.featureUsage = totalFeatureUsage;

      // Derive syncJobs total from grouped rows to avoid a second table scan
      let totalSyncJobs = 0;
      syncStatsRes.rows.forEach((r) => {
        const count = parseInt(r.count, 10) || 0;
        totalSyncJobs += count;
        if (syncStats[r.status] !== undefined) {
          syncStats[r.status] = count;
        }
      });
      tableCounts.syncJobs = totalSyncJobs;

      alertsRes.rows.forEach((r) => {
        const count = parseInt(r.count, 10) || 0;
        recentAlertsCount += count;
        if (r.alert_type === 'ai_failure') {
          aiAlertsCount += count;
        }
      });
    } catch (queryErr) {
      console.warn('Dev stats query failed, proceeding with fallbacks:', queryErr.message);
    }

    // Fall back to in-memory feature usage metrics if database yields no records (degraded/offline modes)
    if (featurePopularity.length === 0) {
      try {
        const memoryFeatureUsage = req.app.get('memoryFeatureUsage') || {};
        featurePopularity = Object.keys(memoryFeatureUsage)
          .map((name) => ({
            name,
            count: memoryFeatureUsage[name],
          }))
          .sort((a, b) => b.count - a.count);
      } catch (_) {}
    }

    // Calculate latency metrics from in-memory history
    const latencyHistory = req.app.get('latencyStats') || [];
    const averageLatency =
      latencyHistory.length > 0
        ? Math.round(
            latencyHistory.reduce((sum, h) => sum + h.durationMs, 0) / latencyHistory.length
          )
        : 0;

    const categories = { auth: [], activities: [], gamification: [], ai: [], other: [] };
    latencyHistory.forEach((h) => {
      const path = h.path.toLowerCase();
      if (path.includes('/auth')) categories.auth.push(h.durationMs);
      else if (path.includes('/activities')) categories.activities.push(h.durationMs);
      else if (path.includes('/gamification')) categories.gamification.push(h.durationMs);
      else if (path.includes('/ai')) categories.ai.push(h.durationMs);
      else categories.other.push(h.durationMs);
    });

    const latencyBreakdown = {};
    Object.keys(categories).forEach((cat) => {
      const durations = categories[cat];
      latencyBreakdown[cat] =
        durations.length > 0
          ? Math.round(durations.reduce((sum, d) => sum + d, 0) / durations.length)
          : null;
    });

    // Compute Product Health Score (0-100)
    let healthScore = 100;
    if (dbClient.isDegraded) {
      healthScore -= 40;
    }

    const totalSyncs = syncStats.completed + syncStats.failed;
    if (totalSyncs > 0) {
      const syncFailureRate = syncStats.failed / totalSyncs;
      healthScore -= Math.round(syncFailureRate * 30);
    }

    healthScore -= Math.min(recentAlertsCount * 5, 30);
    healthScore = Math.max(0, healthScore);

    res.json({
      timestamp: new Date().toISOString(),
      degraded: dbClient.isDegraded,
      databaseStatus: dbClient.isDegraded ? 'offline' : 'online',
      productHealthScore: healthScore,
      tableCounts,
      featurePopularity,
      syncStats,
      latencyStats: {
        averageMs: averageLatency,
        breakdownMs: latencyBreakdown,
        sampleCount: latencyHistory.length,
      },
      recentUnresolvedAlerts: recentAlertsCount,
    });
  } catch (error) {
    console.error('[DevControl] Stats error:', error?.message || error);
    res.status(500).json({ error: 'Failed to load diagnostics' });
  }
});

// GET /api/v1/dev/control/request-history - Retrieve request circular buffer history
router.get('/request-history', (req, res) => {
  const history = req.app.get('requestHistory') || [];
  res.json(history);
});

// POST /api/v1/dev/control/replay-request - Replay a previous API request
router.post('/replay-request', async (req, res) => {
  const history = req.app.get('requestHistory') || [];
  if (history.length === 0) {
    return res.status(404).json({ error: 'No requests in buffer history.' });
  }

  const { requestId } = req.body;
  const reqToReplay = requestId
    ? history.find((h) => h.id === requestId)
    : history[history.length - 1];

  if (!reqToReplay) {
    return res.status(404).json({ error: `Request with ID ${requestId} not found.` });
  }

  // Determine port
  const port = process.env.TEST_PORT || process.env.PORT || 3001;

  try {
    const response = await axios({
      method: reqToReplay.method,
      url: `http://127.0.0.1:${port}${reqToReplay.path}`,
      data: reqToReplay.body,
      headers: {
        'content-type': 'application/json',
        'x-replay-origin': reqToReplay.id,
      },
      validateStatus: () => true,
    });

    res.json({
      replayedRequest: reqToReplay,
      statusCode: response.status,
      data: response.data,
    });
  } catch (err) {
    console.error('[DevControl] Replay error:', err?.message || err);
    res.status(500).json({ error: 'Failed to replay request' });
  }
});

module.exports = router;

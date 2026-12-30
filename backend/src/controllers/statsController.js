const Activity = require('../features/activities/ActivitiesRepository');

/**
 * Get aggregated stats for a user
 * GET /stats/:userId
 */
const getStats = async (req, res, next) => {
  try {
    const { userId } = req.params;
    const { period = 'week' } = req.query;

    let startDate;
    const now = new Date();

    switch (period) {
      case 'day':
        startDate = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        break;
      case 'week':
        startDate = new Date(now);
        startDate.setDate(now.getDate() - 7);
        break;
      case 'month':
        startDate = new Date(now.getFullYear(), now.getMonth(), 1);
        break;
      case 'year':
        startDate = new Date(now.getFullYear(), 0, 1);
        break;
      default:
        startDate = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    }

    const [summary, activityList] = await Promise.all([
      Activity.getStatsSummaryInRange(userId, startDate, now),
      Activity.findStatActivityListInRange(userId, startDate, now),
    ]);

    const totalDistance = Number(summary.total_distance) || 0;
    const totalTime = Number(summary.total_time) || 0;
    const totalElevation = Number(summary.total_elevation) || 0;
    const avgPace = totalDistance > 0 ? totalTime / (totalDistance / 1000) : 0;
    const avgHeartrate =
      summary.avg_heartrate !== null && summary.avg_heartrate !== undefined
        ? Math.round(Number(summary.avg_heartrate))
        : null;

    res.json({
      period,
      activityCount: Number(summary.activity_count) || 0,
      runningCount: Number(summary.running_count) || 0,
      cyclingCount: Number(summary.cycling_count) || 0,
      totalDistanceKm: totalDistance / 1000,
      totalTimeSeconds: totalTime,
      totalElevationMeters: totalElevation,
      averagePaceSecondsPerKm: avgPace,
      averagePaceFormatted: formatPace(avgPace),
      averageHeartrate: avgHeartrate,
      activities: activityList.map((a) => ({
        id: a.id,
        name: a.name,
        type: a.activity_type,
        distanceKm: (parseFloat(a.distance) || 0) / 1000,
        startDate: a.start_date,
      })),
    });
  } catch (error) {
    next(error);
  }
};

/**
 * Get weekly summary
 * GET /stats/:userId/weekly
 */
const getWeeklyStats = async (req, res, next) => {
  try {
    const { userId } = req.params;
    const now = new Date();
    const nowMs = now.getTime();
    const weekMs = 7 * 24 * 60 * 60 * 1000;
    const rangeStart = new Date(now);
    rangeStart.setDate(now.getDate() - 84);

    // Fetch lean 8-column rows for the 12-week window in a single query
    const allActivities = await Activity.findWeeklyStatsRowsInRange(userId, rangeStart, now);

    // Bucket into 12 weeks in a single O(N) pass with one Date parse per row
    const buckets = Array.from({ length: 12 }, () => []);
    for (const activity of allActivities) {
      const t = new Date(activity.start_date).getTime();
      if (!Number.isFinite(t) || t > nowMs) continue;
      const idx = Math.floor((nowMs - t) / weekMs);
      if (idx >= 0 && idx < 12) {
        buckets[idx].push(activity);
      }
    }

    const weeklyData = [];

    for (let i = 0; i < 12; i++) {
      const weekEnd = new Date(now);
      weekEnd.setDate(now.getDate() - i * 7);

      const weekStart = new Date(weekEnd);
      weekStart.setDate(weekEnd.getDate() - 7);

      const stats = calculateStats(buckets[i], 'week');

      weeklyData.unshift({
        weekStart: weekStart.toISOString(),
        weekEnd: weekEnd.toISOString(),
        ...stats,
      });
    }

    res.json({ weekly: weeklyData });
  } catch (error) {
    next(error);
  }
};

/**
 * Get daily breakdown for a specific period
 * GET /stats/:userId/daily
 */
const getDailyStats = async (req, res, next) => {
  try {
    const { userId } = req.params;
    const { days = 30 } = req.query;
    const safeDays = Math.min(Math.max(parseInt(String(days), 10) || 30, 1), 365);

    const now = new Date();
    const startDate = new Date(now);
    startDate.setDate(now.getDate() - safeDays);

    const rows = await Activity.getDailyStatsInRange(userId, startDate, now);

    const daily = rows.map((row) => ({
      date: row.date,
      totalDistanceKm: (Number(row.total_distance) || 0) / 1000,
      totalTimeSeconds: Number(row.total_time) || 0,
      activityCount: Number(row.activity_count) || 0,
    }));

    res.json({ daily });
  } catch (error) {
    next(error);
  }
};

/**
 * Calculate stats from activities in a single O(N) pass
 */
function calculateStats(activities, period) {
  let runningCount = 0;
  let cyclingCount = 0;
  let totalDistance = 0;
  let totalTime = 0;
  let totalElevation = 0;
  let hrSum = 0;
  let hrCount = 0;
  const mappedActivities = new Array(activities.length);

  for (let i = 0; i < activities.length; i++) {
    const a = activities[i];
    const type = a.activity_type;
    if (type === 'run' || type === 'running') runningCount++;
    else if (type === 'ride' || type === 'cycling') cyclingCount++;

    const dist = parseFloat(a.distance) || 0;
    totalDistance += dist;
    totalTime += a.moving_time || 0;
    totalElevation += parseFloat(a.total_elevation_gain) || 0;

    if (a.average_heartrate) {
      hrSum += parseFloat(a.average_heartrate);
      hrCount++;
    }

    mappedActivities[i] = {
      id: a.id,
      name: a.name,
      type,
      distanceKm: dist / 1000,
      startDate: a.start_date,
    };
  }

  const avgPace = totalDistance > 0 ? totalTime / (totalDistance / 1000) : 0;
  const avgHeartrate = hrCount > 0 ? Math.round(hrSum / hrCount) : null;

  return {
    period,
    activityCount: activities.length,
    runningCount,
    cyclingCount,
    totalDistanceKm: totalDistance / 1000,
    totalTimeSeconds: totalTime,
    totalElevationMeters: totalElevation,
    averagePaceSecondsPerKm: avgPace,
    averagePaceFormatted: formatPace(avgPace),
    averageHeartrate: avgHeartrate,
    activities: mappedActivities,
  };
}

/**
 * Format pace as min:sec
 */
function formatPace(secondsPerKm) {
  if (!secondsPerKm || secondsPerKm <= 0 || !isFinite(secondsPerKm)) return '--:--';
  const mins = Math.floor(secondsPerKm / 60);
  const secs = Math.round(secondsPerKm % 60);
  return `${mins}:${secs.toString().padStart(2, '0')}`;
}

module.exports = {
  getStats,
  getWeeklyStats,
  getDailyStats,
};

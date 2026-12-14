const Activity = require('../models/Activity');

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

    const activities = await Activity.findByUserIdAndDateRange(userId, startDate, now);

    // Calculate aggregates
    const stats = calculateStats(activities, period);

    res.json(stats);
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
    const rangeStart = new Date(now);
    rangeStart.setDate(now.getDate() - 84);

    // Fetch all 12 weeks of activity summaries in a single query instead of 12 sequential round-trips
    const allActivities = await Activity.findByUserIdAndDateRange(userId, rangeStart, now, {
      limit: 1000,
    });

    const weeklyData = [];

    for (let i = 0; i < 12; i++) {
      const weekEnd = new Date(now);
      weekEnd.setDate(now.getDate() - i * 7);

      const weekStart = new Date(weekEnd);
      weekStart.setDate(weekEnd.getDate() - 7);

      const startMs = weekStart.getTime();
      const endMs = weekEnd.getTime();
      const weekActivities = allActivities.filter((a) => {
        const t = new Date(a.start_date).getTime();
        return t >= startMs && t <= endMs;
      });

      const stats = calculateStats(weekActivities, 'week');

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

    const activities = await Activity.findByUserIdAndDateRange(userId, startDate, now, {
      limit: 1000,
    });

    // Group by day
    const dailyMap = new Map();

    for (const activity of activities) {
      const dateKey = new Date(activity.start_date).toISOString().split('T')[0];

      if (!dailyMap.has(dateKey)) {
        dailyMap.set(dateKey, {
          date: dateKey,
          totalDistance: 0,
          totalTime: 0,
          activityCount: 0,
          activities: [],
        });
      }

      const dayStats = dailyMap.get(dateKey);
      dayStats.totalDistance += parseFloat(activity.distance) || 0;
      dayStats.totalTime += activity.moving_time || 0;
      dayStats.activityCount++;
      dayStats.activities.push(activity);
    }

    const daily = Array.from(dailyMap.values()).map((day) => ({
      date: day.date,
      totalDistanceKm: day.totalDistance / 1000,
      totalTimeSeconds: day.totalTime,
      activityCount: day.activityCount,
    }));

    res.json({ daily });
  } catch (error) {
    next(error);
  }
};

/**
 * Calculate stats from activities
 */
function calculateStats(activities, period) {
  const running = activities.filter(
    (a) => a.activity_type === 'run' || a.activity_type === 'running'
  );
  const cycling = activities.filter(
    (a) => a.activity_type === 'ride' || a.activity_type === 'cycling'
  );

  const totalDistance = activities.reduce((sum, a) => sum + (parseFloat(a.distance) || 0), 0);
  const totalTime = activities.reduce((sum, a) => sum + (a.moving_time || 0), 0);
  const totalElevation = activities.reduce(
    (sum, a) => sum + (parseFloat(a.total_elevation_gain) || 0),
    0
  );

  const avgPace = totalDistance > 0 ? totalTime / (totalDistance / 1000) : 0;

  // Heart rate stats
  const withHR = activities.filter((a) => a.average_heartrate);
  const avgHeartrate =
    withHR.length > 0
      ? withHR.reduce((sum, a) => sum + parseFloat(a.average_heartrate), 0) / withHR.length
      : null;

  return {
    period,
    activityCount: activities.length,
    runningCount: running.length,
    cyclingCount: cycling.length,
    totalDistanceKm: totalDistance / 1000,
    totalTimeSeconds: totalTime,
    totalElevationMeters: totalElevation,
    averagePaceSecondsPerKm: avgPace,
    averagePaceFormatted: formatPace(avgPace),
    averageHeartrate: avgHeartrate ? Math.round(avgHeartrate) : null,
    activities: activities.map((a) => ({
      id: a.id,
      name: a.name,
      type: a.activity_type,
      distanceKm: parseFloat(a.distance) / 1000,
      startDate: a.start_date,
    })),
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

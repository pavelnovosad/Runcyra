/**
 * Activity Model
 * Delegates all database calls to the ActivitiesRepository for modularity.
 */

const repository = require('../features/activities/ActivitiesRepository');

class Activity {
  static get SUMMARY_COLUMNS() {
    return repository.SUMMARY_COLUMNS;
  }

  static async findById(id) {
    return repository.findById(id);
  }

  static async findByIdForUser(id, userId) {
    return repository.findByIdForUser(id, userId);
  }

  static async existsById(id) {
    return repository.existsById(id);
  }

  static async findByStravaActivityId(stravaActivityId) {
    return repository.findByStravaActivityId(stravaActivityId);
  }

  static async findByStravaActivityIdForUser(stravaActivityId, userId) {
    return repository.findByStravaActivityIdForUser(stravaActivityId, userId);
  }

  static async existsByStravaActivityId(stravaActivityId) {
    return repository.existsByStravaActivityId(stravaActivityId);
  }

  static async findSyncStateByStravaActivityId(stravaActivityId) {
    return repository.findSyncStateByStravaActivityId(stravaActivityId);
  }

  static async findSyncStatesByStravaActivityIds(stravaActivityIds) {
    return repository.findSyncStatesByStravaActivityIds(stravaActivityIds);
  }

  static async findByUserId(userId, options = {}) {
    return repository.findByUserId(userId, options);
  }

  static async findByUserIdAndDateRange(userId, startDate, endDate, options = {}) {
    return repository.findByUserIdAndDateRange(userId, startDate, endDate, options);
  }

  static async getStatsSummaryInRange(userId, startDate, endDate) {
    return repository.getStatsSummaryInRange(userId, startDate, endDate);
  }

  static async findStatActivityListInRange(userId, startDate, endDate, options = {}) {
    return repository.findStatActivityListInRange(userId, startDate, endDate, options);
  }

  static async findWeeklyStatsRowsInRange(userId, startDate, endDate) {
    return repository.findWeeklyStatsRowsInRange(userId, startDate, endDate);
  }

  static async getDailyStatsInRange(userId, startDate, endDate) {
    return repository.getDailyStatsInRange(userId, startDate, endDate);
  }

  static async create(data) {
    return repository.create(data);
  }

  /**
   * Pure domain calculation for athletic training load (TRIMP)
   */
  static calculateTrainingLoad({ distance, movingTime, averageHeartrate, maxHeartrate }) {
    const maxHR = maxHeartrate || 185;
    if (averageHeartrate && maxHR && maxHR > 0) {
      // HR-based TRIMP calculation
      const hrPercent = ((averageHeartrate - 50) / (maxHR - 50)) * 100;
      let zoneMultiplier = 1;
      if (hrPercent >= 50 && hrPercent < 60) zoneMultiplier = 1;
      else if (hrPercent >= 60 && hrPercent < 70) zoneMultiplier = 2;
      else if (hrPercent >= 70 && hrPercent < 80) zoneMultiplier = 3;
      else if (hrPercent >= 80 && hrPercent < 90) zoneMultiplier = 4;
      else if (hrPercent >= 90) zoneMultiplier = 5;

      const durationHours = (movingTime || 0) / 3600;
      return Math.round(durationHours * hrPercent * zoneMultiplier);
    } else {
      // Pace-based estimation
      const distanceKm = (distance || 0) / 1000;
      const paceMinPerKm = distanceKm > 0 ? (movingTime || 0) / 60 / distanceKm : 5;
      const paceEfficiency = Math.max(0.5, Math.min(2.0, 5 / paceMinPerKm));
      const durationHours = (movingTime || 0) / 3600;
      return Math.round((distanceKm * paceEfficiency * durationHours) / 100);
    }
  }

  static async update(id, updates) {
    return repository.update(id, updates);
  }

  static async delete(id) {
    return repository.delete(id);
  }

  static async deleteByUserId(userId) {
    return repository.deleteByUserId(userId);
  }

  static async countByUserId(userId) {
    return repository.countByUserId(userId);
  }

  static async getTotalStats(userId) {
    return repository.getTotalStats(userId);
  }
}

module.exports = Activity;

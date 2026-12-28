/**
 * Activity Model
 * Delegates all database calls to the ActivitiesRepository for modularity.
 */

const repository = require('../features/activities/ActivitiesRepository');

class Activity {
  static get SUMMARY_COLUMNS() {
    return repository.SUMMARY_COLUMNS;
  }

  static async findByIdForUser(id, userId) {
    return repository.findByIdForUser(id, userId);
  }

  static async existsById(id) {
    return repository.existsById(id);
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

  static async update(id, updates) {
    return repository.update(id, updates);
  }

  static async deleteByUserId(userId) {
    return repository.deleteByUserId(userId);
  }
}

module.exports = Activity;

'use strict';

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long';

const assert = require('assert').strict;
const repository = require('../src/features/activities/ActivitiesRepository');
const Activity = require('../src/features/activities/ActivitiesRepository');
const ActivitySplit = require('../src/models/ActivitySplit');
const activityController = require('../src/controllers/activityController');
const statsController = require('../src/controllers/statsController');

const HEAVY_COLUMNS = [
  'route_points',
  'heart_rate_by_second',
  'pace_by_second',
  'speed_by_second',
  'power_by_second',
  'elevation_by_second',
  'distance_by_second',
];

const HEAVY_RESPONSE_KEYS = [
  'routePoints',
  'heartRateBySecond',
  'paceBySecond',
  'speedBySecond',
  'powerBySecond',
  'elevationBySecond',
  'distanceBySecond',
];

function createMockRes() {
  const res = {
    statusCode: 200,
    body: null,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
  };
  return res;
}

async function runTests() {
  const originalQuery = repository.query;
  const originalFindSplits = ActivitySplit.findByActivityId;

  try {
    const capturedQueries = [];

    repository.query = async (name, sql, params) => {
      capturedQueries.push({ name, sql, params });
      if (name === 'FindActivityById' || name === 'FindActivityByIdForUser') {
        return {
          rows: [
            {
              id: 42,
              user_id: 'user-1',
              strava_activity_id: '999',
              name: 'Morning Run',
              activity_type: 'Run',
              start_date: '2026-12-10T07:00:00.000Z',
              timezone: 'Europe/Prague',
              distance: '10000',
              moving_time: 2400,
              elapsed_time: 2450,
              total_elevation_gain: '120',
              average_speed: '4.16',
              max_speed: '5.1',
              average_heartrate: '155',
              max_heartrate: '175',
              route_points: [[50.0, 14.4]],
              heart_rate_by_second: [150, 155],
              pace_by_second: [240, 238],
              speed_by_second: [4.16, 4.2],
              power_by_second: [280, 285],
              elevation_by_second: [210, 211],
              distance_by_second: [4, 8],
              created_at: '2026-12-10T08:00:00.000Z',
            },
          ],
        };
      }
      return {
        rows: [
          {
            id: 42,
            user_id: 'user-1',
            strava_activity_id: '999',
            name: 'Morning Run',
            activity_type: 'Run',
            start_date: '2026-12-10T07:00:00.000Z',
            timezone: 'Europe/Prague',
            distance: '10000',
            moving_time: 2400,
            elapsed_time: 2450,
            total_elevation_gain: '120',
            average_speed: '4.16',
            max_speed: '5.1',
            average_heartrate: '155',
            max_heartrate: '175',
            created_at: '2026-12-10T08:00:00.000Z',
          },
        ],
      };
    };

    ActivitySplit.findByActivityId = async () => [];

    // 1. Repository list queries omit SELECT * and heavy telemetry columns & clamp limits
    await Activity.findByUserId('user-1', { limit: 9999, offset: -5 });
    const listQuery = capturedQueries[capturedQueries.length - 1];
    assert.equal(listQuery.name, 'FindActivitiesByUserId');
    assert.equal(/SELECT\s+\*/i.test(listQuery.sql), false, 'findByUserId must not use SELECT *');
    for (const col of HEAVY_COLUMNS) {
      assert.equal(listQuery.sql.includes(col), false, `findByUserId must omit ${col}`);
    }
    assert.deepEqual(listQuery.params, ['user-1', 500, 0]);

    // 2. Date-range queries omit SELECT * and heavy columns & enforce LIMIT
    await Activity.findByUserIdAndDateRange(
      'user-1',
      new Date('2026-01-01'),
      new Date('2026-12-31'),
      { limit: 5000 }
    );
    const rangeQuery = capturedQueries[capturedQueries.length - 1];
    assert.equal(rangeQuery.name, 'FindActivitiesByUserIdAndDateRange');
    assert.equal(
      /SELECT\s+\*/i.test(rangeQuery.sql),
      false,
      'findByUserIdAndDateRange must not use SELECT *'
    );
    for (const col of HEAVY_COLUMNS) {
      assert.equal(
        rangeQuery.sql.includes(col),
        false,
        `findByUserIdAndDateRange must omit ${col}`
      );
    }
    assert.ok(
      /\bLIMIT\s+\$4\b/i.test(rangeQuery.sql),
      'findByUserIdAndDateRange must enforce LIMIT $4'
    );
    assert.equal(rangeQuery.params[3], 1000);

    // Default date-range limit is 500
    await Activity.findByUserIdAndDateRange(
      'user-1',
      new Date('2026-01-01'),
      new Date('2026-12-31')
    );
    const defaultRangeQuery = capturedQueries[capturedQueries.length - 1];
    assert.equal(defaultRangeQuery.params[3], 500);

    // 3. Controller getActivities omits the 7 heavy telemetry keys from HTTP JSON
    const listRes = createMockRes();
    await activityController.getActivities(
      { params: { userId: 'user-1' }, query: { limit: '25', offset: '0' } },
      listRes,
      (err) => {
        throw err;
      }
    );
    assert.equal(listRes.body.activities.length, 1);
    const listItem = listRes.body.activities[0];
    assert.equal(listItem.name, 'Morning Run');
    for (const key of HEAVY_RESPONSE_KEYS) {
      assert.equal(
        Object.prototype.hasOwnProperty.call(listItem, key),
        false,
        `List response must omit ${key}`
      );
    }

    // 4. Controller getActivity still returns full telemetry for detail view
    const detailRes = createMockRes();
    await activityController.getActivity(
      { params: { activityId: 42 }, userId: 'user-1' },
      detailRes,
      (err) => {
        throw err;
      }
    );
    for (const key of HEAVY_RESPONSE_KEYS) {
      assert.equal(
        Object.prototype.hasOwnProperty.call(detailRes.body, key),
        true,
        `Detail response must include ${key}`
      );
    }
    assert.deepEqual(detailRes.body.heartRateBySecond, [150, 155]);

    // 5. statsController.getWeeklyStats executes 1 single DB query (not 12) & buckets 12 weeks
    capturedQueries.length = 0;
    const twoDaysAgo = new Date(Date.now() - 2 * 24 * 60 * 60 * 1000).toISOString();
    repository.query = async (name, sql, params) => {
      capturedQueries.push({ name, sql, params });
      return {
        rows: [
          {
            id: 101,
            name: 'Tempo Run',
            activity_type: 'run',
            start_date: twoDaysAgo,
            distance: '12000',
            moving_time: 3000,
            total_elevation_gain: '80',
            average_heartrate: '162',
          },
        ],
      };
    };

    const weeklyRes = createMockRes();
    await statsController.getWeeklyStats({ params: { userId: 'user-1' } }, weeklyRes, (err) => {
      throw err;
    });
    assert.equal(capturedQueries.length, 1, 'getWeeklyStats must issue only 1 SQL query');
    assert.equal(capturedQueries[0].name, 'FindWeeklyStatsRowsInRange');
    assert.equal(weeklyRes.body.weekly.length, 12);
    assert.equal(weeklyRes.body.weekly[11].activityCount, 1);
    assert.equal(weeklyRes.body.weekly[11].totalDistanceKm, 12);
    assert.equal(weeklyRes.body.weekly[0].activityCount, 0);

    console.log('activityQueryProjection tests passed (5 assertions groups).');
  } finally {
    repository.query = originalQuery;
    ActivitySplit.findByActivityId = originalFindSplits;
  }
}

runTests().catch((err) => {
  console.error(err);
  process.exit(1);
});

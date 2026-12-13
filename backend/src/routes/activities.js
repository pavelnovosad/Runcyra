const express = require('express');
const router = express.Router();
const activityController = require('../controllers/activityController');
const { authenticate } = require('../middleware/auth');
const { requireSelf } = require('../middleware/requireSelf');

// GET /activities/sync/history - Get background sync history
router.get('/sync/history', authenticate, activityController.getSyncHistory);

// GET /activities/sync/status/:jobId - Get status of specific job
router.get('/sync/status/:jobId', authenticate, activityController.getSyncStatus);

// GET /activities/:userId - Get all activities for user.
// Took the id from the URL and returned any athlete's sessions to an
// unauthenticated caller; the leaderboard hands out the ids.
router.get('/:userId', requireSelf(), activityController.getActivities);

// GET /activities/activity/:activityId - Get single activity.
// Addressed by record id, so ownership is checked in the controller once the
// row is loaded.
router.get('/activity/:activityId', authenticate, activityController.getActivity);

// GET /activities/strava/:stravaActivityId - Get by Strava ID
router.get('/strava/:stravaActivityId', authenticate, activityController.getActivityByStravaId);

// POST /activities/sync - Trigger full sync
router.post('/sync', authenticate, activityController.triggerSync);

module.exports = router;

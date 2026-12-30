const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const { authenticate } = require('../middleware/auth');
const { requireSelf } = require('../middleware/requireSelf');

// GET /auth/strava/connect/:userId - Get OAuth URL
// Unauthenticated, this both confirmed whether a given user id exists (404 vs
// 200) and minted a Strava OAuth URL carrying someone else's id in its state —
// enough to attach an attacker's Strava account to another athlete's profile.
router.get('/strava/connect/:userId', requireSelf(), authController.getConnectUrl);

// GET /auth/strava/callback - OAuth callback from Strava
router.get('/strava/callback', authController.handleCallback);

// POST /auth/strava/exchange - Exchange code for JWT (for mobile)
router.post('/strava/exchange', authController.exchangeCode);

// POST /auth/oidc/exchange - Verify Google/Apple OIDC token and map to PostgreSQL UUID + HS256 JWT
router.post('/oidc/exchange', authController.exchangeOidcIdentity);

// GET /auth/strava/status - Get connection status
router.get('/strava/status', authenticate, authController.getStatus);

// POST /api/v1/auth/strava/disconnect - Disconnect Strava account
router.post('/strava/disconnect', authenticate, authController.disconnect);

// POST /auth/logout - Logout and revoke active JWT token session
router.post('/logout', authenticate, authController.logout);

module.exports = router;

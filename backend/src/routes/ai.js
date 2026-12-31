const express = require('express');
const router = express.Router();
const aiController = require('../controllers/aiController');
const { authenticate } = require('../middleware/auth');
const { validateAiMessage } = require('../middleware/aiGuard');
const { requireSubscription } = require('../middleware/subscriptionGuard');
const rateLimiter = require('../middleware/rateLimiter');

// Every route below reads or writes one athlete's data, and the controllers used
// to take the subject from `req.query.userId` / `req.body.userId` with no token
// at all. That re-opened the same leaderboard -> id -> personal-data chain that
// requireSelf closes elsewhere, and left the paid model calls open to anyone.
router.use(authenticate);

// Rate limit all AI inference calls to prevent quota exhaustion and DoS
router.use(rateLimiter({ scope: 'ai-coach', max: 20, windowMs: 60000 }));

// ============ COACH CHAT ============

// GET /api/ai/coach/chat/sessions - Get user chat sessions
router.get(
  '/coach/chat/sessions',
  requireSubscription('ai_coaching'),
  aiController.getChatSessions
);

// GET /api/ai/coach/chat/sessions/:sessionId - Get chat history for session
router.get(
  '/coach/chat/sessions/:sessionId',
  requireSubscription('ai_coaching'),
  aiController.getChatMessages
);

// POST /api/ai/coach/chat - Send message and get completion (guarded against prompt injection)
router.post(
  '/coach/chat',
  validateAiMessage,
  requireSubscription('ai_coaching'),
  aiController.postCoachChat
);

// POST /api/v1/ai/athlete-story - Get weekly microcycle athlete story
router.post('/athlete-story', requireSubscription('ai_coaching'), aiController.getAthleteStory);

module.exports = router;

'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const aiController = require('../src/controllers/aiController');
const bedrockService = require('../src/services/ai/bedrockService');

function makeRes() {
  return {
    statusCode: 200,
    body: null,
    status(c) {
      this.statusCode = c;
      return this;
    },
    json(p) {
      this.body = p;
      return this;
    },
  };
}

test('postCoachChat consolidates existing-session DB steps into 1 parallel round trip with bounded LIMIT 7', async () => {
  const origCompletion = bedrockService.getCompletion;
  let capturedHistory = null;
  let bedrockCalls = 0;
  bedrockService.getCompletion = async (_msg, _sys, opts) => {
    bedrockCalls++;
    capturedHistory = opts?.messages || [];
    return 'Keep your easy pace relaxed today.';
  };

  const startedOps = [];
  const savedOps = [];
  const mockPool = {
    query: async (opName, sql) => {
      startedOps.push(opName);
      if (opName === 'VerifyOwnerSaveMessageAndGetContext') {
        assert.ok(sql.includes('LIMIT 7'), 'History query must bound scan with LIMIT 7');
        assert.ok(
          !sql.toUpperCase().includes('UNION ALL'),
          'History query must not use unbounded UNION ALL'
        );
        assert.ok(!sql.includes('SELECT *'), 'Must not use SELECT *');
        // DESC order returned by SQL
        return {
          rows: [
            {
              owner_id: 'u-1',
              sender: 'coach',
              message: 'Great job on intervals.',
              created_at: '2026-12-30T10:02:00Z',
            },
            {
              owner_id: 'u-1',
              sender: 'user',
              message: 'How should I recover?',
              created_at: '2026-12-30T10:01:00Z',
            },
          ],
        };
      }
      if (opName === 'GetUserMetricsForChat') {
        return {
          rows: [{ vo2max: 54, threshold_pace: '4:15', fatigue_score: 42, form_score: 71 }],
        };
      }
      if (opName === 'SaveCoachResponseAndTouchSession') {
        savedOps.push(opName);
        return { rows: [] };
      }
      return { rows: [] };
    },
  };

  try {
    const res = makeRes();
    await aiController.postCoachChat(
      {
        userId: 'u-1',
        userProfile: { estimated_vo2max: 52, threshold_pace: '4:20', current_phase: 'build' },
        body: { sessionId: 'sess-1', message: 'What about tomorrow?' },
        app: { get: () => mockPool },
      },
      res
    );

    assert.equal(res.statusCode, 200);
    assert.equal(res.body.sessionId, 'sess-1');
    assert.equal(bedrockCalls, 1);
    assert.deepEqual(startedOps.slice(0, 2).sort(), [
      'GetUserMetricsForChat',
      'VerifyOwnerSaveMessageAndGetContext',
    ]);
    assert.equal(startedOps.length, 3);
    assert.deepEqual(savedOps, ['SaveCoachResponseAndTouchSession']);
    // Chronological order passed to Bedrock
    assert.deepEqual(capturedHistory, [
      { role: 'user', content: 'How should I recover?' },
      { role: 'assistant', content: 'Great job on intervals.' },
    ]);
  } finally {
    bedrockService.getCompletion = origCompletion;
  }
});

test('postCoachChat creates new session and saves user message in one CTE without scanning chat_messages', async () => {
  const origCompletion = bedrockService.getCompletion;
  bedrockService.getCompletion = async () => 'Start with an easy 5 km.';

  const ops = [];
  const mockPool = {
    query: async (opName, sql) => {
      ops.push(opName);
      if (opName === 'CreateChatSessionAndSaveMessage') {
        assert.ok(sql.includes('INSERT INTO chat_sessions'));
        assert.ok(sql.includes('INSERT INTO chat_messages'));
        assert.ok(!sql.includes('FROM chat_messages'));
        return { rows: [{ session_id: 'new-sess-42' }] };
      }
      return { rows: [] };
    },
  };

  try {
    const res = makeRes();
    await aiController.postCoachChat(
      {
        userId: 'u-1',
        userProfile: { estimated_vo2max: 50 },
        body: { sessionId: 'new', message: 'Plan my week' },
        app: { get: () => mockPool },
      },
      res
    );
    assert.equal(res.statusCode, 200);
    assert.equal(res.body.sessionId, 'new-sess-42');
    assert.deepEqual(ops.slice(0, 2).sort(), [
      'CreateChatSessionAndSaveMessage',
      'GetUserMetricsForChat',
    ]);
  } finally {
    bedrockService.getCompletion = origCompletion;
  }
});

test('postCoachChat fails closed with 404, 403, and 503 without calling Bedrock', async () => {
  const origCompletion = bedrockService.getCompletion;
  let bedrockCalls = 0;
  bedrockService.getCompletion = async () => {
    bedrockCalls++;
    return 'SHOULD NOT RUN';
  };

  const cases = [
    {
      name: '404 unknown session',
      cteImpl: async () => ({ rows: [] }),
      expectedStatus: 404,
    },
    {
      name: '403 foreign owner',
      cteImpl: async () => ({
        rows: [{ owner_id: 'other-user', sender: null, message: null, created_at: null }],
      }),
      expectedStatus: 403,
    },
    {
      name: '503 DB verification error',
      cteImpl: async () => {
        throw new Error('db unavailable');
      },
      expectedStatus: 503,
    },
  ];

  try {
    for (const c of cases) {
      const mockPool = {
        query: async (opName) => {
          if (opName === 'VerifyOwnerSaveMessageAndGetContext') {
            return c.cteImpl();
          }
          return { rows: [] };
        },
      };
      const res = makeRes();
      await aiController.postCoachChat(
        {
          userId: 'u-1',
          userProfile: { estimated_vo2max: 50 },
          body: { sessionId: 'sess-x', message: 'Hello?' },
          app: { get: () => mockPool },
        },
        res
      );
      assert.equal(res.statusCode, c.expectedStatus, c.name);
      assert.equal(bedrockCalls, 0, `${c.name} must not call Bedrock`);
    }
  } finally {
    bedrockService.getCompletion = origCompletion;
  }
});

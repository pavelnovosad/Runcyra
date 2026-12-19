/**
 * Regression tests for the Strava connect flow's account-takeover hole.
 *
 * The flow trusted a caller-supplied user id in two places:
 *
 *   POST /auth/strava/exchange   { code, userId, email }
 *        -> User.findOrCreate({ id: userId, email })   // finds the VICTIM
 *        -> overwrote the victim's email with `email`
 *        -> TokenService.generateToken(victim.id)      // token for the victim
 *
 *   GET  /auth/strava/callback?code=..&state=<userId>
 *        -> same, with `state` taken at face value
 *
 * Neither required authentication, and the ids to target come from the public
 * `GET /api/gamification/leaderboard`. Completing OAuth with your own Strava
 * account while naming someone else's id returned a valid JWT for them — which
 * then satisfied every per-user ownership check.
 *
 * The fix has three parts, one test group each: state is signed and expiring,
 * `exchange` takes its subject from the verified token, and `findOrCreate` never
 * re-addresses an existing row.
 *
 * Run standalone: `node test/stravaState.test.js`
 */

process.env.NODE_ENV = process.env.NODE_ENV || 'test';

const assert = require('assert').strict;
const fs = require('fs');
const path = require('path');
const { closeRedisClient } = require('../src/services/redisService');

const crypto = require('crypto');
const {
  createState,
  verifyState,
  verifyStatePayload,
  DEFAULT_TTL_MS,
} = require('../src/services/stravaState');

const cases = [];
function test(name, fn) {
  cases.push([name, fn]);
}

test('a freshly issued state round-trips to the same user id', () => {
  const state = createState('user-A');

  assert.equal(verifyState(state), 'user-A');
});

test('the raw user id is not readable from the state', () => {
  // Not a security property on its own — the signature is — but a state that
  // still contains the plain id invites someone to "simplify" it back.
  const state = createState('user-A');

  assert.ok(!state.includes('user-A'));
});

test('a state naming a different user cannot be forged', () => {
  // The attack: take a state you legitimately hold and retarget it.
  const mine = createState('attacker');
  const victimEncoded = Buffer.from('victim', 'utf8').toString('base64url');
  const [, expiresAt, nonce, signature] = mine.split('.');
  const forged = `${victimEncoded}.${expiresAt}.${nonce}.${signature}`;

  assert.equal(verifyState(forged), null);
});

test('a hand-written state is rejected', () => {
  // What the old flow accepted: the bare user id.
  assert.equal(verifyState('victim'), null);
  assert.equal(verifyState('victim.1.2.3'), null);
  assert.equal(verifyState(''), null);
  assert.equal(verifyState(null), null);
  assert.equal(verifyState(undefined), null);
  assert.equal(verifyState({}), null);
});

test('an expired state is rejected', () => {
  const issuedAt = Date.now() - DEFAULT_TTL_MS - 1000;
  const state = createState('user-A', { issuedAt });

  assert.equal(verifyState(state), null);
  // ...but it was valid at the time it was issued.
  assert.equal(verifyState(state, { now: issuedAt + 1000 }), 'user-A');
});

test('two states for the same user differ', () => {
  // A replayable constant would let one captured redirect be reused forever.
  assert.notEqual(createState('user-A'), createState('user-A'));
});

test('a tampered expiry is rejected', () => {
  const state = createState('user-A');
  const [id, , nonce, signature] = state.split('.');
  const extended = `${id}.${Date.now() + 10 ** 9}.${nonce}.${signature}`;

  assert.equal(verifyState(extended), null);
});

test('exchange no longer reads a user id or email from the request body', () => {
  const source = fs.readFileSync(
    path.join(__dirname, '../src/controllers/authController.js'),
    'utf8'
  );
  const exchange = source.slice(source.indexOf('const exchangeCode'));

  assert.ok(
    !/const \{ code, userId, email \} = req\.body/.test(exchange),
    'exchangeCode must not destructure userId/email from the body'
  );
  assert.ok(
    /preferredUserId: req\.userId/.test(exchange),
    'exchangeCode must take its subject from the verified token'
  );
});

test('the callback verifies the state instead of trusting it', () => {
  const source = fs.readFileSync(
    path.join(__dirname, '../src/controllers/authController.js'),
    'utf8'
  );

  assert.ok(
    !/const userId = state;/.test(source),
    'the callback must not use the state as a user id directly'
  );
  assert.ok(/verifyState(?:Payload)?\(state\)/.test(source), 'the callback must verify the state');
});

test('PKCE code_challenge round-trips through state and exchangeCode enforces S256 verifier', async () => {
  const verifier = crypto.randomBytes(32).toString('base64url');
  const challenge = crypto.createHash('sha256').update(verifier).digest('base64url');
  const state = createState('user-pkce-1', { codeChallenge: challenge });

  const parsed = verifyStatePayload(state);
  assert.ok(parsed);
  assert.equal(parsed.userId, 'user-pkce-1');
  assert.equal(parsed.codeChallenge, challenge);

  // Tampered code_challenge breaks signature
  const parts = state.split('.');
  parts[3] = crypto.randomBytes(32).toString('base64url');
  assert.equal(verifyStatePayload(parts.join('.')), null);

  // Full handleCallback -> exchangeCode fail-closed verification with stubbed models
  const User = require('../src/models/User');
  const StravaConnection = require('../src/models/StravaConnection');
  const StravaService = require('../src/services/stravaService');
  const SyncService = require('../src/services/syncService');
  const authController = require('../src/controllers/authController');

  const origExchange = StravaService.exchangeCodeForTokens;
  const origFindOrCreate = User.findOrCreate;
  const origFindByUser = StravaConnection.findMetadataByUserId;
  const origFindByAthlete = StravaConnection.findMetadataByStravaAthleteId;
  const origDelete = StravaConnection.delete;
  const origCreate = StravaConnection.create;
  const origFullSync = SyncService.fullSync;

  StravaService.exchangeCodeForTokens = async () => ({
    accessToken: 'strava-acc-1',
    refreshToken: 'strava-ref-1',
    expiresAt: new Date(Date.now() + 3600000),
    athleteId: 777001,
    athleteName: 'Test Runner',
    athleteAvatar: 'https://example.com/a.png',
  });
  User.findOrCreate = async ({ id }) => ({ id });
  StravaConnection.findMetadataByUserId = async () => null;
  StravaConnection.findMetadataByStravaAthleteId = async () => null;
  StravaConnection.delete = async () => {};
  StravaConnection.create = async (p) => p;
  SyncService.fullSync = async () => {};

  const invokeExchange = async (codeVerifier) => {
    const cbState = createState('user-pkce-1', { codeChallenge: challenge });
    let redirectedTo = '';
    await authController.handleCallback(
      { query: { code: 'strava-auth-code', state: cbState } },
      {
        redirect: (url) => {
          redirectedTo = url;
        },
        status: () => ({ json: () => {} }),
      },
      (err) => {
        if (err) throw err;
      }
    );
    const parsedRedirect = new URL(redirectedTo);
    assert.equal(parsedRedirect.protocol, 'https:');
    assert.equal(
      parsedRedirect.origin + parsedRedirect.pathname,
      'https://runcyra.com/auth/strava/callback'
    );
    const exchangeCode = parsedRedirect.searchParams.get('exchangeCode');
    assert.ok(exchangeCode);

    let statusCode = 200;
    let jsonBody = null;
    await authController.exchangeCode(
      {
        body:
          codeVerifier !== undefined
            ? { exchangeCode, code_verifier: codeVerifier }
            : { exchangeCode },
      },
      {
        status: (c) => ({
          json: (b) => {
            statusCode = c;
            jsonBody = b;
          },
        }),
        json: (b) => {
          jsonBody = b;
        },
      },
      (err) => {
        if (err) throw err;
      }
    );
    return { statusCode, jsonBody };
  };

  try {
    const missing = await invokeExchange(undefined);
    assert.equal(missing.statusCode, 401);

    const wrong = await invokeExchange(crypto.randomBytes(32).toString('base64url'));
    assert.equal(wrong.statusCode, 401);

    const valid = await invokeExchange(verifier);
    assert.equal(valid.statusCode, 200);
    assert.ok(valid.jsonBody && valid.jsonBody.token);
  } finally {
    StravaService.exchangeCodeForTokens = origExchange;
    User.findOrCreate = origFindOrCreate;
    StravaConnection.findMetadataByUserId = origFindByUser;
    StravaConnection.findMetadataByStravaAthleteId = origFindByAthlete;
    StravaConnection.delete = origDelete;
    StravaConnection.create = origCreate;
    SyncService.fullSync = origFullSync;
  }
});

test('findOrCreate does not re-address an existing user', () => {
  const source = fs.readFileSync(path.join(__dirname, '../src/models/User.js'), 'utf8');
  const findOrCreate = source.slice(
    source.indexOf('static async findOrCreate'),
    source.indexOf('static async update')
  );

  // This is what let a lookup naming someone else's id move their account to an
  // attacker's email address.
  assert.ok(
    !/this\.update\(user\.id, \{ email \}\)/.test(findOrCreate),
    'findOrCreate must not overwrite an existing row’s email'
  );
});

test('the ai router requires a token', () => {
  const source = fs.readFileSync(path.join(__dirname, '../src/routes/ai.js'), 'utf8');

  // Every /api/ai/* route reads one athlete's data and used to take the subject
  // from req.query.userId / req.body.userId with no authentication at all.
  assert.ok(/router\.use\(authenticate\)/.test(source), 'ai routes must be authenticated');

  const controller = fs.readFileSync(
    path.join(__dirname, '../src/controllers/aiController.js'),
    'utf8'
  );
  assert.ok(
    !/req\.query\.userId|req\.body\.userId/.test(controller),
    'aiController must take the subject from req.userId, not the request'
  );
});

async function run() {
  let passed = 0;
  const failures = [];

  for (const [name, fn] of cases) {
    try {
      await fn();
      passed++;
      console.log(`  ✓ ${name}`);
    } catch (error) {
      failures.push(name);
      console.log(`  ✗ ${name}\n      ${error.message}`);
    }
  }

  console.log(`\nstrava connect flow: ${passed}/${cases.length} passed`);
  if (failures.length > 0) process.exitCode = 1;
  return failures.length === 0;
}

if (require.main === module) {
  Promise.resolve(run()).then(async () => {
    await closeRedisClient();
    process.exit(process.exitCode || 0);
  });
}

module.exports = { run };

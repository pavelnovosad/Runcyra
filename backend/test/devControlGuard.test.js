/**
 * Regression tests for the developer-control gate.
 *
 * The `/dev/control/*` surface was mounted unauthenticated at three paths, and
 * `GET /dev/control/request-history` returned the full JSON body of the last 50
 * `POST /api/*` requests. `/api/v1/auth/*` matches that capture filter, so the
 * buffer could hold sign-in payloads next to other users' nutrition and activity
 * bodies — readable by anyone, with no token.
 *
 * These tests pin the two properties that close it: the surface does not exist
 * in production without a deliberately configured token, and nothing secret
 * enters the buffer even where the surface does exist.
 *
 * Run standalone: `node test/devControlGuard.test.js`
 */

const assert = require('assert').strict;
const { closeRedisClient } = require('../src/services/redisService');
const {
  devControlsEnabled,
  requireDevControl,
  redactBody,
  TOKEN_HEADER,
} = require('../src/middleware/devControlGuard');

/** Drive the middleware and report what the caller would actually receive. */
function callGuard({ nodeEnv, token, header }) {
  const saved = {
    NODE_ENV: process.env.NODE_ENV,
    DEV_CONTROL_TOKEN: process.env.DEV_CONTROL_TOKEN,
  };

  if (nodeEnv === undefined) delete process.env.NODE_ENV;
  else process.env.NODE_ENV = nodeEnv;
  if (token === undefined) delete process.env.DEV_CONTROL_TOKEN;
  else process.env.DEV_CONTROL_TOKEN = token;

  let outcome = null;
  const req = { headers: header ? { [TOKEN_HEADER]: header } : {} };
  const res = {
    status(code) {
      outcome = code;
      return this;
    },
    json() {
      return this;
    },
  };

  try {
    requireDevControl(req, res, () => {
      outcome = 'next';
    });
    return outcome;
  } finally {
    if (saved.NODE_ENV === undefined) delete process.env.NODE_ENV;
    else process.env.NODE_ENV = saved.NODE_ENV;
    if (saved.DEV_CONTROL_TOKEN === undefined) delete process.env.DEV_CONTROL_TOKEN;
    else process.env.DEV_CONTROL_TOKEN = saved.DEV_CONTROL_TOKEN;
  }
}

function withEnv(nodeEnv, token, fn) {
  const saved = {
    NODE_ENV: process.env.NODE_ENV,
    DEV_CONTROL_TOKEN: process.env.DEV_CONTROL_TOKEN,
  };
  if (nodeEnv === undefined) delete process.env.NODE_ENV;
  else process.env.NODE_ENV = nodeEnv;
  if (token === undefined) delete process.env.DEV_CONTROL_TOKEN;
  else process.env.DEV_CONTROL_TOKEN = token;
  try {
    return fn();
  } finally {
    if (saved.NODE_ENV === undefined) delete process.env.NODE_ENV;
    else process.env.NODE_ENV = saved.NODE_ENV;
    if (saved.DEV_CONTROL_TOKEN === undefined) delete process.env.DEV_CONTROL_TOKEN;
    else process.env.DEV_CONTROL_TOKEN = saved.DEV_CONTROL_TOKEN;
  }
}

const cases = [];
function test(name, fn) {
  cases.push([name, fn]);
}

test('production without a configured token closes the surface', () => {
  assert.equal(callGuard({ nodeEnv: 'production' }), 404);
});

test('production with a token still rejects a caller that sends none', () => {
  assert.equal(callGuard({ nodeEnv: 'production', token: 'sekret' }), 404);
});

test('production with a token rejects the wrong token', () => {
  assert.equal(callGuard({ nodeEnv: 'production', token: 'sekret', header: 'wrong' }), 404);
});

test('a token of a different length is rejected, not crashed on', () => {
  // timingSafeEqual throws on length mismatch if called naively.
  assert.equal(callGuard({ nodeEnv: 'production', token: 'sekret', header: 'x' }), 404);
});

test('production with the correct token lets the request through', () => {
  assert.equal(callGuard({ nodeEnv: 'production', token: 'sekret', header: 'sekret' }), 'next');
});

test('only a known local environment opens the surface', () => {
  // Named local environments stay open so the suite can drive these routes.
  assert.equal(callGuard({ nodeEnv: 'test' }), 'next');
  assert.equal(callGuard({ nodeEnv: 'development' }), 'next');
  assert.equal(callGuard({ nodeEnv: 'dev' }), 'next');
  assert.equal(callGuard({ nodeEnv: 'ci' }), 'next');
});

test('anything that is not a known local environment is closed', () => {
  // The gate used to key on `NODE_ENV === 'production'` and so failed OPEN
  // everywhere else. That is not hypothetical here: this repo's own .env sets
  // NODE_ENV=development and app.js loads it, and a bare container sets nothing
  // at all. Unrecognised or absent now means closed.
  assert.equal(callGuard({ nodeEnv: undefined }), 404);
  assert.equal(callGuard({ nodeEnv: '' }), 404);
  assert.equal(callGuard({ nodeEnv: '   ' }), 404);
  assert.equal(callGuard({ nodeEnv: 'staging' }), 404);
  assert.equal(callGuard({ nodeEnv: 'preprod' }), 404);
  assert.equal(callGuard({ nodeEnv: 'production' }), 404);
});

test('environment matching ignores case and surrounding space', () => {
  assert.equal(callGuard({ nodeEnv: 'Development' }), 'next');
  assert.equal(callGuard({ nodeEnv: ' test ' }), 'next');
});

test('the request buffer is not populated in production without a token', () => {
  withEnv('production', undefined, () => {
    assert.equal(devControlsEnabled(), false);
  });
  withEnv('production', 'sekret', () => {
    assert.equal(devControlsEnabled(), true);
  });
  withEnv('test', undefined, () => {
    assert.equal(devControlsEnabled(), true);
  });
  // An unset NODE_ENV must not populate the buffer either.
  withEnv(undefined, undefined, () => {
    assert.equal(devControlsEnabled(), false);
  });
});

test('credentials are redacted before they can enter the buffer', () => {
  const out = redactBody({
    email: 'athlete@example.com',
    password: 'hunter2',
    nested: { refresh_token: 'abc', weightKg: 72 },
    list: [{ apiKey: 'k' }],
  });

  assert.equal(out.password, '[redacted]');
  assert.equal(out.nested.refresh_token, '[redacted]');
  assert.equal(out.list[0].apiKey, '[redacted]');
  // Non-secret fields must survive, or the buffer stops being useful.
  assert.equal(out.email, 'athlete@example.com');
  assert.equal(out.nested.weightKg, 72);
});

test('redaction is case-insensitive on the key', () => {
  const out = redactBody({ Password: 'x', ACCESS_TOKEN: 'y', IdToken: 'z' });

  assert.equal(out.Password, '[redacted]');
  assert.equal(out.ACCESS_TOKEN, '[redacted]');
  assert.equal(out.IdToken, '[redacted]');
});

test('a deeply nested payload is truncated rather than recursed forever', () => {
  let deep = { value: 'leaf' };
  for (let i = 0; i < 40; i++) deep = { nested: deep };

  // Must not throw, and must terminate.
  const out = redactBody(deep);
  assert.ok(JSON.stringify(out).includes('[truncated]'));
});

test('production refuses to start without a real JWT secret', () => {
  const { execFileSync } = require('child_process');
  const path = require('path');
  const target = path.join(__dirname, '../src/config/strava.js');

  const start = (env) => {
    try {
      execFileSync(process.execPath, ['-e', `require(${JSON.stringify(target)})`], {
        env: { ...process.env, ...env },
        stdio: 'pipe',
      });
      return 'started';
    } catch (error) {
      return String(error.stderr || '');
    }
  };

  // The fallback 'dev-secret-change-in-production' is published in this repo, so
  // signing production tokens with it would let anyone mint a token for any user
  // id and pass every per-user ownership check.
  assert.match(start({ NODE_ENV: 'production', JWT_SECRET: '' }), /JWT_SECRET is required/);
  assert.match(start({ NODE_ENV: 'production', JWT_SECRET: 'short' }), /JWT_SECRET is required/);
  assert.equal(start({ NODE_ENV: 'production', JWT_SECRET: 'x'.repeat(32) }), 'started');
  // Local work and the test suite must stay unblocked.
  assert.equal(start({ NODE_ENV: 'test', JWT_SECRET: '' }), 'started');
});

test('security headers middleware is actually mounted', () => {
  const fs = require('fs');
  const path = require('path');
  const appSource = fs.readFileSync(path.join(__dirname, '../src/app.js'), 'utf8');

  // It existed and was exported for a long time without ever being used, so the
  // headers never reached a single response.
  assert.ok(
    /app\.use\(require\('\.\/middleware\/securityHeaders'\)\)/.test(appSource),
    'securityHeaders must be mounted in app.js'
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
      failures.push({ name, error });
      console.log(`  ✗ ${name}\n      ${error.message}`);
    }
  }

  console.log(`\ndev-control guard: ${passed}/${cases.length} passed`);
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

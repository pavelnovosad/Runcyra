/**
 * End-to-end regression tests for the per-user ownership guard.
 *
 * `GET /activities/:userId`, `/stats/:userId`, `/nutrition/history/:userId` and friends
 * took the id straight from the URL and never compared it to the caller, so an
 * unauthenticated request returned any athlete's training and nutrition history. The
 * ids to walk that came from `GET /api/gamification/leaderboard`, which is public.
 *
 * These tests drive a real Express server over real HTTP rather than calling the
 * middleware directly, because the guard's riskiest property is structural:
 * `requireSelf()` returns an ARRAY `[authenticate, handler]` and relies on Express
 * expanding it at `router.get(path, requireSelf(), controller)`. If that expansion
 * ever stopped happening the guard would silently pass everything through while every
 * unit test still passed.
 *
 * Run standalone: `node test/requireSelf.test.js`
 */

process.env.NODE_ENV = process.env.NODE_ENV || 'test';

const assert = require('assert').strict;
const express = require('express');
const http = require('http');

const TokenService = require('../src/services/tokenService');
const { requireSelf, ownsRecord } = require('../src/middleware/requireSelf');

function startServer() {
  const app = express();
  app.get('/u/:userId', requireSelf(), (req, res) => res.json({ reached: true }));
  app.get('/alt/:athleteId', requireSelf('athleteId'), (req, res) =>
    res.json({ reached: true }),
  );
  return new Promise((resolve) => {
    const server = http.createServer(app).listen(0, () => resolve(server));
  });
}

function request(port, path, token) {
  return new Promise((resolve) => {
    const headers = token ? { Authorization: `Bearer ${token}` } : {};
    http.get({ port, path, headers }, (res) => {
      let body = '';
      res.on('data', (chunk) => (body += chunk));
      res.on('end', () => resolve({ status: res.statusCode, body }));
    });
  });
}

const cases = [];
function test(name, fn) {
  cases.push([name, fn]);
}

test('an unauthenticated request is rejected', async (port) => {
  const res = await request(port, '/u/user-A');
  assert.equal(res.status, 401);
});

test('a caller reading their own id is allowed through', async (port) => {
  const token = TokenService.generateToken('user-A');
  const res = await request(port, '/u/user-A', token);
  assert.equal(res.status, 200);
  assert.match(res.body, /reached/);
});

test("a caller reading someone else's id is refused", async (port) => {
  const token = TokenService.generateToken('user-A');
  const res = await request(port, '/u/user-B', token);
  assert.equal(res.status, 403);
});

test('a near-miss id does not slip through', async (port) => {
  const token = TokenService.generateToken('user-A');
  // Trailing whitespace and a case variant are the obvious ways a loose
  // comparison would leak.
  assert.equal((await request(port, '/u/user-A%20', token)).status, 403);
  assert.equal((await request(port, '/u/USER-A', token)).status, 403);
});

test('a malformed token is rejected before the id is even compared', async (port) => {
  const res = await request(port, '/u/user-A', 'not-a-real-token');
  assert.equal(res.status, 401);
});

test('a numeric id compares by value, not by type', async (port) => {
  // tokenService may carry the id as a number depending on the store.
  const token = TokenService.generateToken(42);
  assert.equal((await request(port, '/u/42', token)).status, 200);
  assert.equal((await request(port, '/u/43', token)).status, 403);
});

test('a custom parameter name is honoured', async (port) => {
  const token = TokenService.generateToken('user-A');
  assert.equal((await request(port, '/alt/user-A', token)).status, 200);
  assert.equal((await request(port, '/alt/user-B', token)).status, 403);
});

test('ownsRecord matches only the caller’s own row', () => {
  const req = { userId: 'user-A' };

  assert.equal(ownsRecord(req, { user_id: 'user-A' }), true);
  assert.equal(ownsRecord(req, { userId: 'user-A' }), true);
  assert.equal(ownsRecord(req, { user_id: 'user-B' }), false);
  // A row with no owner field must never be treated as owned.
  assert.equal(ownsRecord(req, {}), false);
  assert.equal(ownsRecord(req, null), false);
  assert.equal(ownsRecord(req, { user_id: null }), false);
});

async function run() {
  const server = await startServer();
  const port = server.address().port;
  let passed = 0;
  const failures = [];

  for (const [name, fn] of cases) {
    try {
      await fn(port);
      passed++;
      console.log(`  ✓ ${name}`);
    } catch (error) {
      failures.push(name);
      console.log(`  ✗ ${name}\n      ${error.message}`);
    }
  }

  server.close();
  console.log(`\nrequireSelf: ${passed}/${cases.length} passed`);
  if (failures.length > 0) process.exitCode = 1;
  // Redis's fallback client keeps a handle open; nothing here waits on it.
  setTimeout(() => process.exit(process.exitCode || 0), 100).unref();
  return failures.length === 0;
}

if (require.main === module) {
  run();
}

module.exports = { run };

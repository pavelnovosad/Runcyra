'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');

const { DatabaseClient } = require('../src/core/database/DatabaseClient');
const { DbTimeoutError } = require('../src/core/errors/DatabaseErrors');

function makeClientWithMockPool(mockQueryFn) {
  const instance = new DatabaseClient();
  const releases = [];
  instance.pool = {
    connect: async () => ({
      query: mockQueryFn,
      release: (destroy) => {
        releases.push(Boolean(destroy));
      },
    }),
    end: async () => {},
  };
  return { instance, releases };
}

test('DatabaseClient gates query logs in production and logs slow queries', async () => {
  const prevNodeEnv = process.env.NODE_ENV;
  const prevDebug = process.env.DB_QUERY_DEBUG;
  const prevSlow = process.env.DB_SLOW_QUERY_MS;
  const origLog = console.log;
  const origWarn = console.warn;

  const logs = [];
  const warns = [];
  console.log = (...args) => logs.push(args.join(' '));
  console.warn = (...args) => warns.push(args.join(' '));

  try {
    // 1. Production-like env with fast query emits 0 console.log calls
    process.env.NODE_ENV = 'production';
    delete process.env.DB_QUERY_DEBUG;
    process.env.DB_SLOW_QUERY_MS = '250';
    const { instance: prodClient } = makeClientWithMockPool(async () => ({ rows: [{ ok: 1 }] }));
    const res = await prodClient.queryNamed('FastProdQuery', 'SELECT 1', []);
    assert.deepEqual(res.rows, [{ ok: 1 }]);
    assert.equal(logs.filter((l) => l.includes('[DB QUERY]')).length, 0);
    assert.equal(warns.filter((w) => w.includes('[DB SLOW QUERY]')).length, 0);

    // 2. DB_QUERY_DEBUG=true emits [DB QUERY] log
    process.env.DB_QUERY_DEBUG = 'true';
    await prodClient.queryNamed('DebugQuery', 'SELECT 1', []);
    assert.equal(logs.filter((l) => l.includes('[DB QUERY] [DebugQuery]')).length, 1);

    // 3. Slow query emits [DB SLOW QUERY] warning regardless of debug flag
    delete process.env.DB_QUERY_DEBUG;
    process.env.DB_SLOW_QUERY_MS = '15';
    const { instance: slowClient } = makeClientWithMockPool(async () => {
      await new Promise((r) => setTimeout(r, 25));
      return { rows: [{ ok: 1 }] };
    });
    await slowClient.queryNamed('SlowProdQuery', 'SELECT 1', []);
    assert.equal(warns.filter((w) => w.includes('[DB SLOW QUERY] [SlowProdQuery]')).length, 1);

    // 4. Local dev env emits [DB QUERY] log
    process.env.NODE_ENV = 'development';
    process.env.DB_SLOW_QUERY_MS = '250';
    const { instance: devClient } = makeClientWithMockPool(async () => ({ rows: [{ ok: 1 }] }));
    await devClient.queryNamed('DevQuery', 'SELECT 1', []);
    assert.equal(logs.filter((l) => l.includes('[DB QUERY] [DevQuery]')).length, 1);
  } finally {
    console.log = origLog;
    console.warn = origWarn;
    if (prevNodeEnv === undefined) delete process.env.NODE_ENV;
    else process.env.NODE_ENV = prevNodeEnv;
    if (prevDebug === undefined) delete process.env.DB_QUERY_DEBUG;
    else process.env.DB_QUERY_DEBUG = prevDebug;
    if (prevSlow === undefined) delete process.env.DB_SLOW_QUERY_MS;
    else process.env.DB_SLOW_QUERY_MS = prevSlow;
  }
});

test('DatabaseClient aligns default safety timeout with statement_timeout and handles 57014 vs explicit timeout', async () => {
  const prevStmt = process.env.DB_STATEMENT_TIMEOUT;
  const origError = console.error;
  console.error = () => {};

  try {
    process.env.DB_STATEMENT_TIMEOUT = '5000';
    const { instance: defaultClient } = makeClientWithMockPool(async () => ({ rows: [] }));
    assert.equal(defaultClient.statementTimeout, 5000);

    // Legacy query without explicit timeoutMs must NOT force 1500ms
    let capturedOptions;
    const origExec = defaultClient.executeResilientQuery.bind(defaultClient);
    defaultClient.executeResilientQuery = async (op, sql, params, opts) => {
      capturedOptions = opts;
      return origExec(op, sql, params, opts);
    };
    await defaultClient.query('SELECT 1', []);
    assert.equal(capturedOptions.timeoutMs, undefined);

    // Server-side PostgreSQL cancellation (57014) releases client WITHOUT destroying it and throws DbTimeoutError
    const { instance: cancelClient, releases: cancelReleases } = makeClientWithMockPool(
      async () => {
        const err = /** @type {Error & { code?: string }} */ (
          new Error('canceling statement due to statement timeout')
        );
        err.code = '57014';
        throw err;
      }
    );
    await assert.rejects(
      () => cancelClient.queryNamed('ServerCanceled', 'SELECT 1', [], { retries: 1 }),
      (err) => err instanceof DbTimeoutError
    );
    assert.deepEqual(cancelReleases, [false]);

    // Explicit caller timeoutMs firing first destroys the busy client and throws DbTimeoutError
    const { instance: probeClient, releases: probeReleases } = makeClientWithMockPool(async () => {
      await new Promise((r) => setTimeout(r, 80));
      return { rows: [] };
    });
    await assert.rejects(
      () => probeClient.queryNamed('HealthProbe', 'SELECT 1', [], { retries: 1, timeoutMs: 25 }),
      (err) => err instanceof DbTimeoutError
    );
    assert.deepEqual(probeReleases, [true]);
  } finally {
    console.error = origError;
    if (prevStmt === undefined) delete process.env.DB_STATEMENT_TIMEOUT;
    else process.env.DB_STATEMENT_TIMEOUT = prevStmt;
  }
});

'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const express = require('express');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'mapy-proxy-test-secret-0123456789';

const mapyRouter = require('../src/routes/mapy');
const redisService = require('../src/services/redisService');

test.after(async () => {
  await redisService.closeRedisClient();
});

async function withServer(router, fn) {
  const app = express();
  app.use('/api/v1/mapy', router);
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  const baseUrl = `http://127.0.0.1:${address.port}`;
  try {
    await fn(baseUrl);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
}

test('default mapy router rejects unauthenticated requests with 401', async () => {
  await withServer(mapyRouter, async (baseUrl) => {
    const res = await fetch(`${baseUrl}/api/v1/mapy/geocode?query=Praha`);
    assert.equal(res.status, 401);
  });
});

test('mapy proxy fails closed with 503 when MAPY_API_KEY is unset', async () => {
  let called = false;
  const router = mapyRouter.createMapyRouter({
    skipAuth: true,
    apiKeyProvider: () => '',
    fetchImpl: async () => {
      called = true;
      throw new Error('Should not call upstream');
    },
  });
  await withServer(router, async (baseUrl) => {
    const res = await fetch(`${baseUrl}/api/v1/mapy/geocode?query=Praha`);
    assert.equal(res.status, 503);
    const body = await res.json();
    assert.equal(body.code, 'MAPY_UNCONFIGURED');
    assert.equal(called, false);
  });
});

test('mapy proxy injects apikey server-side and quantizes coordinates to 3 decimals', async () => {
  const capturedUrls = [];
  const router = mapyRouter.createMapyRouter({
    skipAuth: true,
    apiKeyProvider: () => 'server-only-mapy-key',
    fetchImpl: async (url) => {
      capturedUrls.push(new URL(url));
      return {
        ok: true,
        status: 200,
        json: async () => ({ items: [{ name: 'Letná' }] }),
      };
    },
  });

  await withServer(router, async (baseUrl) => {
    const rgeo = await fetch(`${baseUrl}/api/v1/mapy/rgeocode?lat=50.097812&lon=14.415987&lang=cs`);
    assert.equal(rgeo.status, 200);
    const route = await fetch(
      `${baseUrl}/api/v1/mapy/route?start=14.41729,50.10528&end=14.39201,50.12944&waypoints=14.4009,50.1112&routeType=foot_hiking`
    );
    assert.equal(route.status, 200);
    const elev = await fetch(
      `${baseUrl}/api/v1/mapy/elevation?positions=14.41729,50.10528&positions=14.39201,50.12944`
    );
    assert.equal(elev.status, 200);
  });

  assert.equal(capturedUrls.length, 3);
  assert.equal(capturedUrls[0].origin, 'https://api.mapy.com');
  assert.equal(capturedUrls[0].pathname, '/v1/rgeocode');
  assert.equal(capturedUrls[0].searchParams.get('lat'), '50.098');
  assert.equal(capturedUrls[0].searchParams.get('lon'), '14.416');
  assert.equal(capturedUrls[0].searchParams.get('apikey'), 'server-only-mapy-key');

  assert.equal(capturedUrls[1].pathname, '/v1/routing/route');
  assert.equal(capturedUrls[1].searchParams.get('start'), '14.417,50.105');
  assert.equal(capturedUrls[1].searchParams.get('end'), '14.392,50.129');
  assert.deepEqual(capturedUrls[1].searchParams.getAll('waypoints'), ['14.401,50.111']);
  assert.equal(capturedUrls[1].searchParams.get('format'), 'geojson');

  assert.equal(capturedUrls[2].pathname, '/v1/elevation');
  assert.deepEqual(capturedUrls[2].searchParams.getAll('positions'), [
    '14.417,50.105',
    '14.392,50.129',
  ]);
});

test('mapy proxy validates inputs and never leaks API key on upstream failures', async () => {
  const router = mapyRouter.createMapyRouter({
    skipAuth: true,
    apiKeyProvider: () => 'top-secret-key-xyz',
    fetchImpl: async () => {
      throw new Error('connect failed to ?apikey=top-secret-key-xyz');
    },
  });

  await withServer(router, async (baseUrl) => {
    const badRoute = await fetch(
      `${baseUrl}/api/v1/mapy/route?start=bad&end=14.4,50.1&routeType=foot_hiking`
    );
    assert.equal(badRoute.status, 400);

    const badType = await fetch(
      `${baseUrl}/api/v1/mapy/route?start=14.4,50.1&end=14.5,50.2&routeType=teleport`
    );
    assert.equal(badType.status, 400);

    const badElev = await fetch(`${baseUrl}/api/v1/mapy/elevation`);
    assert.equal(badElev.status, 400);

    const upstreamErr = await fetch(`${baseUrl}/api/v1/mapy/geocode?query=Brno`);
    assert.equal(upstreamErr.status, 502);
    const bodyText = await upstreamErr.text();
    assert.equal(bodyText.includes('top-secret-key-xyz'), false);
  });
});

test('mapy proxy caches responses, emits Cache-Control, and coalesces in-flight calls', async () => {
  let calls = 0;
  let nowMs = 1_000_000;
  const router = mapyRouter.createMapyRouter({
    skipAuth: true,
    apiKeyProvider: () => 'cache-test-key',
    nowProvider: () => nowMs,
    fetchImpl: async () => {
      calls += 1;
      await new Promise((resolve) => setTimeout(resolve, 25));
      return {
        ok: true,
        status: 200,
        json: async () => ({ items: [{ name: 'Stromovka' }] }),
      };
    },
  });

  await withServer(router, async (baseUrl) => {
    const [r1, r2] = await Promise.all([
      fetch(`${baseUrl}/api/v1/mapy/rgeocode?lat=50.1051&lon=14.4172&lang=cs`),
      fetch(`${baseUrl}/api/v1/mapy/rgeocode?lat=50.1054&lon=14.4171&lang=cs`),
    ]);
    assert.equal(r1.status, 200);
    assert.equal(r2.status, 200);
    assert.equal(calls, 1);
    assert.equal(r1.headers.get('cache-control'), 'private, max-age=3600');

    const r3 = await fetch(`${baseUrl}/api/v1/mapy/rgeocode?lat=50.1052&lon=14.4173&lang=cs`);
    assert.equal(r3.status, 200);
    assert.equal(r3.headers.get('x-cache'), 'HIT');
    assert.equal(calls, 1);

    // Advance past 60m TTL -> fresh upstream call
    nowMs += 61 * 60 * 1000;
    const r4 = await fetch(`${baseUrl}/api/v1/mapy/rgeocode?lat=50.1052&lon=14.4173&lang=cs`);
    assert.equal(r4.status, 200);
    assert.equal(r4.headers.get('x-cache'), 'MISS');
    assert.equal(calls, 2);
  });
});

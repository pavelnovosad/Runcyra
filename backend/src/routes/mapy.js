'use strict';

const express = require('express');
const { authenticate } = require('../middleware/auth');
const rateLimiter = require('../middleware/rateLimiter');

const ALLOWED_LANGS = new Set(['cs', 'en', 'de', 'es']);
const ALLOWED_ROUTE_TYPES = new Set([
  'bike_road',
  'bike_mountain',
  'foot_hiking',
  'foot_fast',
  'car_fast',
]);
const MAPY_API_ORIGIN = 'https://api.mapy.com';
const UPSTREAM_TIMEOUT_MS = 4500;
const MAX_WAYPOINTS = 20;
const MAX_ELEVATION_POSITIONS = 40;
const MAX_CACHE_ENTRIES = 256;
const CACHE_TTL_MS_BY_PATH = {
  '/v1/geocode': 15 * 60 * 1000,
  '/v1/rgeocode': 60 * 60 * 1000,
  '/v1/routing/route': 10 * 60 * 1000,
  '/v1/elevation': 60 * 60 * 1000,
};

function normalizeLang(raw) {
  const value = typeof raw === 'string' ? raw.trim().toLowerCase() : '';
  return ALLOWED_LANGS.has(value) ? value : 'cs';
}

function quantizeCoordPair(raw) {
  if (typeof raw !== 'string') return null;
  const parts = raw.split(',');
  if (parts.length !== 2) return null;
  const lon = Number.parseFloat(parts[0].trim());
  const lat = Number.parseFloat(parts[1].trim());
  if (!Number.isFinite(lon) || !Number.isFinite(lat)) return null;
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  return `${lon.toFixed(3)},${lat.toFixed(3)}`;
}

function normalizeCoordList(raw, maxItems) {
  if (raw === undefined || raw === null || raw === '') return [];
  const items = Array.isArray(raw) ? raw : [raw];
  if (items.length > maxItems) return null;
  const normalized = [];
  for (const item of items) {
    const pair = quantizeCoordPair(String(item));
    if (!pair) return null;
    normalized.push(pair);
  }
  return normalized;
}

function parseSingleNumber(raw, min, max) {
  if (typeof raw !== 'string' && typeof raw !== 'number') return null;
  const parsed = Number.parseFloat(String(raw).trim());
  if (!Number.isFinite(parsed) || parsed < min || parsed > max) return null;
  return parsed;
}

function createMapyRouter(options = {}) {
  const router = express.Router();
  const fetchImpl = options.fetchImpl || globalThis.fetch;
  const apiKeyProvider = options.apiKeyProvider || (() => (process.env.MAPY_API_KEY || '').trim());
  const skipAuth = Boolean(options.skipAuth);
  const nowProvider = options.nowProvider || (() => Date.now());
  const cache = new Map();
  const inFlight = new Map();
  const limiter = rateLimiter({
    scope: 'mapy-proxy',
    max: 60,
    windowMs: 60 * 1000,
  });

  if (!skipAuth) {
    router.use(authenticate);
  }
  router.use(limiter);

  function readCache(key, nowMs) {
    const entry = cache.get(key);
    if (!entry) return null;
    if (entry.expiresAt <= nowMs) {
      cache.delete(key);
      return null;
    }
    // Promote to most-recently-used.
    cache.delete(key);
    cache.set(key, entry);
    return entry;
  }

  function writeCache(key, data, ttlMs, nowMs) {
    if (cache.has(key)) {
      cache.delete(key);
    }
    cache.set(key, {
      data,
      expiresAt: nowMs + ttlMs,
      maxAgeSec: Math.max(1, Math.floor(ttlMs / 1000)),
    });
    while (cache.size > MAX_CACHE_ENTRIES) {
      const oldestKey = cache.keys().next().value;
      cache.delete(oldestKey);
    }
  }

  async function forwardToMapy(req, res, upstreamPath, params) {
    const apiKey = apiKeyProvider();
    if (!apiKey) {
      return res.status(503).json({
        error: 'Mapy.com proxy is not configured',
        code: 'MAPY_UNCONFIGURED',
      });
    }

    const ttlMs = CACHE_TTL_MS_BY_PATH[upstreamPath] || 5 * 60 * 1000;
    const maxAgeSec = Math.max(1, Math.floor(ttlMs / 1000));
    const cacheKey = `${upstreamPath}?${params.toString()}`;
    const nowMs = nowProvider();
    const cached = readCache(cacheKey, nowMs);
    if (cached) {
      res.set('Cache-Control', `private, max-age=${cached.maxAgeSec}`);
      res.set('X-Cache', 'HIT');
      return res.status(200).json(cached.data);
    }

    const upstreamUrl = new URL(upstreamPath, MAPY_API_ORIGIN);
    const upstreamParams = new URLSearchParams(params);
    upstreamParams.set('apikey', apiKey);
    upstreamUrl.search = upstreamParams.toString();

    let requestPromise = inFlight.get(cacheKey);
    const isOwner = !requestPromise;
    if (isOwner) {
      requestPromise = (async () => {
        const response = await fetchImpl(upstreamUrl.toString(), {
          method: 'GET',
          headers: { Accept: 'application/json' },
          signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
        });
        if (!response.ok) {
          throw Object.assign(new Error('Upstream Mapy.com request failed'), {
            upstreamStatus: response.status,
          });
        }
        const data = await response.json();
        writeCache(cacheKey, data, ttlMs, nowProvider());
        return data;
      })();
      inFlight.set(cacheKey, requestPromise);
    }

    try {
      const data = await requestPromise;
      res.set('Cache-Control', `private, max-age=${maxAgeSec}`);
      res.set('X-Cache', 'MISS');
      return res.status(200).json(data);
    } catch (error) {
      if (error && typeof error.upstreamStatus === 'number') {
        return res.status(502).json({
          error: 'Upstream Mapy.com request failed',
          code: 'MAPY_UPSTREAM_ERROR',
          upstreamStatus: error.upstreamStatus,
        });
      }
      const isTimeout = error && error.name === 'TimeoutError';
      return res.status(isTimeout ? 504 : 502).json({
        error: isTimeout
          ? 'Upstream Mapy.com request timed out'
          : 'Upstream Mapy.com request failed',
        code: isTimeout ? 'MAPY_UPSTREAM_TIMEOUT' : 'MAPY_UPSTREAM_ERROR',
      });
    } finally {
      if (isOwner && inFlight.get(cacheKey) === requestPromise) {
        inFlight.delete(cacheKey);
      }
    }
  }

  // GET /api/v1/mapy/geocode?query=...&lang=cs
  router.get('/geocode', async (req, res) => {
    const query = typeof req.query.query === 'string' ? req.query.query.trim() : '';
    if (!query || query.length > 120) {
      return res.status(400).json({
        error: 'Valid query parameter (1-120 chars) is required',
        code: 'BAD_REQUEST',
      });
    }
    const params = new URLSearchParams({
      query,
      lang: normalizeLang(req.query.lang),
    });
    return forwardToMapy(req, res, '/v1/geocode', params);
  });

  // GET /api/v1/mapy/rgeocode?lat=...&lon=...&lang=cs
  router.get('/rgeocode', async (req, res) => {
    const lat = parseSingleNumber(req.query.lat, -90, 90);
    const lon = parseSingleNumber(req.query.lon, -180, 180);
    if (lat === null || lon === null) {
      return res.status(400).json({
        error: 'Valid lat (-90..90) and lon (-180..180) parameters are required',
        code: 'BAD_REQUEST',
      });
    }
    const params = new URLSearchParams({
      lat: lat.toFixed(3),
      lon: lon.toFixed(3),
      lang: normalizeLang(req.query.lang),
    });
    return forwardToMapy(req, res, '/v1/rgeocode', params);
  });

  // GET /api/v1/mapy/route?start=lon,lat&end=lon,lat&routeType=foot_hiking&waypoints=...
  router.get('/route', async (req, res) => {
    const start = quantizeCoordPair(typeof req.query.start === 'string' ? req.query.start : '');
    const end = quantizeCoordPair(typeof req.query.end === 'string' ? req.query.end : '');
    if (!start || !end) {
      return res.status(400).json({
        error: 'Valid start and end coordinates (lon,lat) are required',
        code: 'BAD_REQUEST',
      });
    }
    const rawRouteType =
      typeof req.query.routeType === 'string' ? req.query.routeType.trim() : 'foot_hiking';
    if (!ALLOWED_ROUTE_TYPES.has(rawRouteType)) {
      return res.status(400).json({
        error: 'Unsupported routeType parameter',
        code: 'BAD_REQUEST',
      });
    }
    const waypoints = normalizeCoordList(req.query.waypoints, MAX_WAYPOINTS);
    if (waypoints === null) {
      return res.status(400).json({
        error: `waypoints must contain at most ${MAX_WAYPOINTS} valid lon,lat pairs`,
        code: 'BAD_REQUEST',
      });
    }
    const params = new URLSearchParams({
      start,
      end,
      routeType: rawRouteType,
      format: 'geojson',
      lang: normalizeLang(req.query.lang),
    });
    for (const wp of waypoints) {
      params.append('waypoints', wp);
    }
    return forwardToMapy(req, res, '/v1/routing/route', params);
  });

  // GET /api/v1/mapy/elevation?positions=lon,lat&positions=lon,lat&lang=cs
  router.get('/elevation', async (req, res) => {
    const positions = normalizeCoordList(req.query.positions, MAX_ELEVATION_POSITIONS);
    if (!positions || positions.length === 0) {
      return res.status(400).json({
        error: `1-${MAX_ELEVATION_POSITIONS} valid positions (lon,lat) are required`,
        code: 'BAD_REQUEST',
      });
    }
    const params = new URLSearchParams({
      lang: normalizeLang(req.query.lang),
    });
    for (const pos of positions) {
      params.append('positions', pos);
    }
    return forwardToMapy(req, res, '/v1/elevation', params);
  });

  return router;
}

const defaultRouter = Object.assign(createMapyRouter(), { createMapyRouter });

module.exports = defaultRouter;

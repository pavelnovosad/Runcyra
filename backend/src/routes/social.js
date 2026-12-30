const crypto = require('crypto');
const express = require('express');
const router = express.Router();
const { authenticate } = require('../middleware/auth');
const rateLimiter = require('../middleware/rateLimiter');
const { sanitizeString } = require('../middleware/validator');

const feedReadLimiter = rateLimiter({ scope: 'feed-read', max: 60, windowMs: 60000 });
const socialWriteLimiter = rateLimiter({ scope: 'social-write', max: 30, windowMs: 60000 });
const beaconReadLimiter = rateLimiter({ scope: 'beacon-read', max: 120, windowMs: 60000 });
const beaconCheerLimiter = rateLimiter({ scope: 'beacon-cheer', max: 20, windowMs: 60000 });

function getPool(req) {
  return req.app.get('db');
}

function _opaqueSocialUserRef(userId) {
  const hmacKey =
    process.env.JWT_SECRET || process.env.TOKEN_ENCRYPTION_KEY || 'runcyra-social-anon';
  return crypto.createHmac('sha256', hmacKey).update(String(userId)).digest('hex').slice(0, 16);
}

function sanitizeAvatarUrl(rawUrl) {
  if (rawUrl === undefined || rawUrl === null) {
    return { valid: true, value: null };
  }
  if (typeof rawUrl !== 'string') {
    return { valid: false, value: null };
  }
  const trimmed = rawUrl.trim();
  if (!trimmed) {
    return { valid: true, value: null };
  }
  if (trimmed.length > 512) {
    return { valid: false, value: null };
  }
  let parsed;
  try {
    parsed = new URL(trimmed);
  } catch (_) {
    return { valid: false, value: null };
  }
  if (parsed.protocol !== 'https:') {
    return { valid: false, value: null };
  }
  if (parsed.username || parsed.password) {
    return { valid: false, value: null };
  }
  const host = parsed.hostname.toLowerCase();
  if (!host || !host.includes('.')) {
    return { valid: false, value: null };
  }
  if (
    host === 'localhost' ||
    host.endsWith('.local') ||
    host.endsWith('.internal') ||
    host.endsWith('.localhost') ||
    host.includes(':') ||
    /^\d{1,3}(\.\d{1,3}){3}$/.test(host)
  ) {
    return { valid: false, value: null };
  }
  return { valid: true, value: parsed.toString() };
}

// GET /api/social/feed - Fetch recent multi-user social activities
router.get('/feed', authenticate, feedReadLimiter, async (req, res, next) => {
  try {
    const db = getPool(req);
    if (!db) {
      return res.status(503).json({ error: 'Database unavailable' });
    }
    const { rows } = await db.query(
      `WITH recent AS (
        SELECT id, user_id, user_name, user_avatar_url, title, activity_type,
               distance_km, duration_seconds, highlight_badge, tonnage_kg,
               average_pace_label, created_at
        FROM public.social_feed_activities
        ORDER BY created_at DESC
        LIMIT 50
      )
      SELECT a.id, a.user_id, a.user_name, a.user_avatar_url, a.title, a.activity_type,
             a.distance_km, a.duration_seconds, a.highlight_badge, a.tonnage_kg,
             a.average_pace_label, a.created_at,
             COALESCE(kd.kudos_count, 0)::int AS kudos_count,
             COALESCE(kd.liked_by_me, false) AS liked_by_me,
             cm.comments_json
      FROM recent a
      LEFT JOIN LATERAL (
        SELECT COUNT(DISTINCT k.user_id)::int AS kudos_count,
               COALESCE(BOOL_OR(k.user_id = $1), false) AS liked_by_me
        FROM public.social_feed_kudos k
        WHERE k.activity_id = a.id
      ) kd ON true
      LEFT JOIN LATERAL (
        SELECT COALESCE(
          json_agg(
            json_build_object('author_name', c.author_name, 'body', c.body)
            ORDER BY c.created_at ASC
          ),
          '[]'::json
        ) AS comments_json
        FROM (
          SELECT author_name, body, created_at
          FROM public.social_feed_comments
          WHERE activity_id = a.id
          ORDER BY created_at ASC
          LIMIT 50
        ) c
      ) cm ON true
      ORDER BY a.created_at DESC`,
      [req.userId]
    );
    const formatted = rows.map((r) => {
      const rawComments = Array.isArray(r.comments_json) ? r.comments_json : [];
      const comments = rawComments.slice(0, 50).map((c) => {
        const author = c && c.author_name ? `${c.author_name}: ` : '';
        return `${author}${c && c.body ? c.body : ''}`;
      });
      return {
        id: r.id,
        userRef: _opaqueSocialUserRef(r.user_id),
        userName: r.user_name,
        userAvatarUrl: sanitizeAvatarUrl(r.user_avatar_url).value,
        title: r.title,
        activityType: r.activity_type,
        distanceKm: Number(r.distance_km || 0),
        durationSeconds: Number(r.duration_seconds || 0),
        kudosCount: Number(r.kudos_count || 0),
        likedByMe: Boolean(r.liked_by_me),
        comments,
        likedByUsers: r.liked_by_me ? ['me'] : [],
        timestamp: r.created_at,
        highlightBadge: r.highlight_badge,
        tonnageKg: r.tonnage_kg !== null ? Number(r.tonnage_kg) : null,
        averagePaceLabel: r.average_pace_label,
        isSyncedRemote: true,
      };
    });
    res.json(formatted);
  } catch (err) {
    next(err);
  }
});

// POST /api/social/feed - Publish an activity
router.post('/feed', authenticate, socialWriteLimiter, async (req, res, next) => {
  try {
    const db = getPool(req);
    if (!db) {
      return res.status(503).json({ error: 'Database unavailable' });
    }
    const body = req.body || {};
    const rawId = typeof body.id === 'string' ? sanitizeString(body.id) : '';
    if (rawId && rawId.length > 128) {
      return res.status(400).json({ error: 'Invalid activity id' });
    }
    const avatarCheck = sanitizeAvatarUrl(body.userAvatarUrl);
    if (!avatarCheck.valid) {
      return res.status(400).json({ error: 'Invalid userAvatarUrl: must be a public HTTPS URL' });
    }
    const id = rawId || `feed_${Date.now()}`;
    const userId = req.userId;
    const rawUserName = typeof body.userName === 'string' ? sanitizeString(body.userName) : '';
    const userName = rawUserName ? rawUserName.slice(0, 60) : 'RunCyra Atlet';
    const userAvatarUrl = avatarCheck.value;
    const rawTitle = typeof body.title === 'string' ? sanitizeString(body.title) : '';
    const title = rawTitle ? rawTitle.slice(0, 140) : 'Trénink';
    const rawType = typeof body.activityType === 'string' ? sanitizeString(body.activityType) : '';
    const activityType = rawType ? rawType.slice(0, 40) : 'running';
    const distanceKm = Number.isFinite(Number(body.distanceKm)) ? Number(body.distanceKm) : 0;
    const durationSeconds = Number.isFinite(Number(body.durationSeconds))
      ? Math.max(0, Math.round(Number(body.durationSeconds)))
      : 0;
    const rawBadge =
      typeof body.highlightBadge === 'string' ? sanitizeString(body.highlightBadge) : '';
    const highlightBadge = rawBadge ? rawBadge.slice(0, 60) : null;
    const tonnageKg = Number.isFinite(Number(body.tonnageKg)) ? Number(body.tonnageKg) : null;
    const rawPace =
      typeof body.averagePaceLabel === 'string' ? sanitizeString(body.averagePaceLabel) : '';
    const averagePaceLabel = rawPace ? rawPace.slice(0, 32) : null;

    const result = await db.query(
      'INSERT INTO public.social_feed_activities (id, user_id, user_name, user_avatar_url, title, activity_type, distance_km, duration_seconds, highlight_badge, tonnage_kg, average_pace_label) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11) ON CONFLICT (id) DO UPDATE SET title = EXCLUDED.title, distance_km = EXCLUDED.distance_km, duration_seconds = EXCLUDED.duration_seconds, highlight_badge = EXCLUDED.highlight_badge, tonnage_kg = EXCLUDED.tonnage_kg, average_pace_label = EXCLUDED.average_pace_label WHERE public.social_feed_activities.user_id = EXCLUDED.user_id RETURNING id',
      [
        id,
        userId,
        userName,
        userAvatarUrl,
        title,
        activityType,
        distanceKm,
        durationSeconds,
        highlightBadge,
        tonnageKg,
        averagePaceLabel,
      ]
    );
    if (result && Array.isArray(result.rows) && result.rows.length === 0) {
      return res
        .status(403)
        .json({ error: "Forbidden: cannot overwrite another athlete's activity" });
    }
    res.status(201).json({ success: true, id });
  } catch (err) {
    next(err);
  }
});

// POST /api/social/feed/:id/kudos - Toggle kudos
router.post('/feed/:id/kudos', authenticate, socialWriteLimiter, async (req, res, next) => {
  try {
    const db = getPool(req);
    if (!db) {
      return res.status(503).json({ error: 'Database unavailable' });
    }
    const activityId = req.params.id;
    const userId = req.userId;
    const liked = req.body && req.body.liked !== false;

    if (liked) {
      await db.query(
        'INSERT INTO public.social_feed_kudos (activity_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
        [activityId, userId]
      );
    } else {
      await db.query(
        'DELETE FROM public.social_feed_kudos WHERE activity_id = $1 AND user_id = $2',
        [activityId, userId]
      );
    }
    res.json({ success: true, activityId, liked });
  } catch (err) {
    next(err);
  }
});

// POST /api/social/feed/:id/comments - Add comment
router.post('/feed/:id/comments', authenticate, socialWriteLimiter, async (req, res, next) => {
  try {
    const db = getPool(req);
    if (!db) {
      return res.status(503).json({ error: 'Database unavailable' });
    }
    const activityId = req.params.id;
    const userId = req.userId;
    const rawAuthor =
      req.body && typeof req.body.authorName === 'string'
        ? sanitizeString(req.body.authorName)
        : '';
    const authorName = rawAuthor ? rawAuthor.slice(0, 60) : 'Atlet';
    const commentBody =
      req.body && typeof req.body.comment === 'string' ? sanitizeString(req.body.comment) : '';
    if (!commentBody) {
      return res.status(400).json({ error: 'Comment text is required' });
    }
    if (commentBody.length > 500) {
      return res.status(400).json({ error: 'Comment text must be at most 500 characters' });
    }
    await db.query(
      'INSERT INTO public.social_feed_comments (activity_id, user_id, author_name, body) VALUES ($1, $2, $3, $4)',
      [activityId, userId, authorName, commentBody]
    );
    res.status(201).json({ success: true });
  } catch (err) {
    next(err);
  }
});

// POST /api/social/beacon - Create or update Live Beacon
router.post('/beacon', authenticate, socialWriteLimiter, async (req, res, next) => {
  try {
    const db = getPool(req);
    if (!db) {
      return res.status(503).json({ error: 'Database unavailable' });
    }
    const body = req.body || {};
    const rawToken = typeof body.token === 'string' ? body.token.trim() : '';
    if (rawToken && (rawToken.length > 64 || !/^[a-zA-Z0-9_-]+$/.test(rawToken))) {
      return res.status(400).json({ error: 'Valid beacon token is required' });
    }
    const userId = req.userId;
    const rawAthlete = typeof body.athleteName === 'string' ? sanitizeString(body.athleteName) : '';
    const athleteName = rawAthlete ? rawAthlete.slice(0, 60) : 'RunCyra Atlet';
    const rawType = typeof body.activityType === 'string' ? sanitizeString(body.activityType) : '';
    const activityType = rawType ? rawType.slice(0, 40) : 'running';

    let latitude = null;
    if (body.latitude !== undefined && body.latitude !== null) {
      const latNum = Number(body.latitude);
      if (!Number.isFinite(latNum) || latNum < -90 || latNum > 90) {
        return res.status(400).json({ error: 'Invalid latitude coordinate' });
      }
      latitude = latNum;
    }
    let longitude = null;
    if (body.longitude !== undefined && body.longitude !== null) {
      const lonNum = Number(body.longitude);
      if (!Number.isFinite(lonNum) || lonNum < -180 || lonNum > 180) {
        return res.status(400).json({ error: 'Invalid longitude coordinate' });
      }
      longitude = lonNum;
    }

    const distanceKm = Number.isFinite(Number(body.distanceKm))
      ? Math.max(0, Number(body.distanceKm))
      : 0;
    const elapsedSeconds = Number.isFinite(Number(body.elapsedSeconds))
      ? Math.max(0, Math.round(Number(body.elapsedSeconds)))
      : 0;
    const rawPace =
      typeof body.currentPaceLabel === 'string' ? sanitizeString(body.currentPaceLabel) : '';
    const paceLabel = rawPace ? rawPace.slice(0, 32) : null;
    const isActive = body.isActive !== false;

    if (!isActive) {
      if (!rawToken) {
        return res.status(400).json({ error: 'Valid beacon token is required' });
      }
      const stopped = await db.query(
        "UPDATE public.live_beacons SET is_active = false, latitude = NULL, longitude = NULL, expires_at = LEAST(expires_at, NOW() + INTERVAL '2 hours'), updated_at = NOW() WHERE token = $1 AND user_id = $2 AND is_active = true RETURNING token",
        [rawToken, userId]
      );
      if (!stopped || !Array.isArray(stopped.rows) || stopped.rows.length === 0) {
        return res.status(404).json({ error: 'Live Beacon not found, stopped, or expired' });
      }
      return res.json({ success: true, token: rawToken, status: 'ended', is_active: false });
    }

    if (rawToken) {
      const updated = await db.query(
        "UPDATE public.live_beacons SET athlete_name = $3, activity_type = $4, latitude = $5, longitude = $6, distance_km = $7, elapsed_seconds = $8, current_pace_label = $9, is_active = true, expires_at = NOW() + INTERVAL '24 hours', updated_at = NOW() WHERE token = $1 AND user_id = $2 AND is_active = true AND expires_at > NOW() RETURNING token",
        [
          rawToken,
          userId,
          athleteName,
          activityType,
          latitude,
          longitude,
          distanceKm,
          elapsedSeconds,
          paceLabel,
        ]
      );
      if (!updated || !Array.isArray(updated.rows) || updated.rows.length === 0) {
        return res.status(404).json({ error: 'Live Beacon not found, stopped, or expired' });
      }
      return res.json({ success: true, token: rawToken });
    }

    const token = crypto.randomBytes(24).toString('base64url');
    await Promise.all([
      db.query(
        'DELETE FROM public.live_beacons WHERE user_id = $1 AND (is_active = false OR expires_at <= NOW())',
        [userId]
      ),
      db.query(
        "INSERT INTO public.live_beacons (token, user_id, athlete_name, activity_type, latitude, longitude, distance_km, elapsed_seconds, current_pace_label, is_active, expires_at, updated_at) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, true, NOW() + INTERVAL '24 hours', NOW()) RETURNING token",
        [
          token,
          userId,
          athleteName,
          activityType,
          latitude,
          longitude,
          distanceKm,
          elapsedSeconds,
          paceLabel,
        ]
      ),
    ]);
    res.json({ success: true, token });
  } catch (err) {
    next(err);
  }
});

// GET /api/social/beacon/:token - Public safety beacon lookup
router.get('/beacon/:token', beaconReadLimiter, async (req, res, next) => {
  try {
    const db = getPool(req);
    if (!db) {
      return res.status(503).json({ error: 'Database unavailable' });
    }
    const token = typeof req.params.token === 'string' ? req.params.token.trim() : '';
    if (!token || token.length > 64 || !/^[a-zA-Z0-9_-]+$/.test(token)) {
      return res.status(400).json({ error: 'Invalid beacon token' });
    }
    const { rows } = await db.query(
      'SELECT token, athlete_name, activity_type, latitude, longitude, distance_km, elapsed_seconds, current_pace_label, is_active, updated_at FROM public.live_beacons WHERE token = $1 AND expires_at > NOW() LIMIT 1',
      [token]
    );
    if (!rows.length) {
      return res.status(404).json({ error: 'Live Beacon not found, stopped, or expired' });
    }
    const row = rows[0];
    const active = row.is_active !== false;
    res.json({
      ...row,
      is_active: active,
      status: active ? 'live' : 'ended',
      privacy_masked: Boolean(active && row.latitude === null && row.longitude === null),
    });
  } catch (err) {
    next(err);
  }
});

// POST /api/social/beacon/:token/cheer - Send public spectator cheer to live runner
router.post('/beacon/:token/cheer', beaconCheerLimiter, async (req, res, next) => {
  try {
    const db = getPool(req);
    if (!db) {
      return res.status(503).json({ error: 'Database unavailable' });
    }
    const token = typeof req.params.token === 'string' ? req.params.token.trim() : '';
    if (!token || token.length > 64 || !/^[a-zA-Z0-9_-]+$/.test(token)) {
      return res.status(400).json({ error: 'Invalid beacon token' });
    }
    const body = req.body;
    if (!body || typeof body !== 'object' || Array.isArray(body)) {
      return res.status(400).json({ error: 'Invalid request body' });
    }

    const rawSender = typeof body.senderName === 'string' ? sanitizeString(body.senderName) : '';
    const senderName = rawSender ? rawSender.slice(0, 40) : 'Fanoušek';

    if (typeof body.message !== 'string') {
      return res.status(400).json({ error: 'Cheer message is required' });
    }
    const message = sanitizeString(body.message);
    if (!message) {
      return res.status(400).json({ error: 'Cheer message cannot be empty' });
    }
    if (message.length > 140) {
      return res.status(400).json({ error: 'Cheer message must be at most 140 characters' });
    }

    const id = `cheer_${crypto.randomUUID()}`;
    const insertResult = await db.query(
      'INSERT INTO public.live_beacon_cheers (id, beacon_token, sender_name, message, created_at) SELECT $1, token, $3, $4, NOW() FROM public.live_beacons WHERE token = $2 AND is_active = true AND expires_at > NOW() RETURNING id, beacon_token, sender_name, message, created_at',
      [id, token, senderName, message]
    );

    if (!insertResult.rows || !insertResult.rows.length) {
      return res.status(404).json({ error: 'Live Beacon not found, stopped, or expired' });
    }

    res.status(201).json({ success: true, cheer: insertResult.rows[0] });
  } catch (err) {
    next(err);
  }
});

// GET /api/social/beacon/:token/cheers - Fetch spectator cheers for a live beacon
router.get('/beacon/:token/cheers', beaconReadLimiter, async (req, res, next) => {
  try {
    const db = getPool(req);
    if (!db) {
      return res.status(503).json({ error: 'Database unavailable' });
    }
    const token = typeof req.params.token === 'string' ? req.params.token.trim() : '';
    if (!token || token.length > 64 || !/^[a-zA-Z0-9_-]+$/.test(token)) {
      return res.status(400).json({ error: 'Invalid beacon token' });
    }

    let sinceIso = null;
    if (req.query && req.query.since !== undefined && req.query.since !== '') {
      if (typeof req.query.since !== 'string') {
        return res.status(400).json({ error: 'Invalid since parameter' });
      }
      const parsed = Date.parse(req.query.since);
      if (Number.isNaN(parsed)) {
        return res.status(400).json({ error: 'Invalid since timestamp' });
      }
      sinceIso = new Date(parsed).toISOString();
    }

    const { rows } = sinceIso
      ? await db.query(
          'SELECT b.token, c.id, c.beacon_token, c.sender_name, c.message, c.created_at FROM public.live_beacons b LEFT JOIN LATERAL (SELECT id, beacon_token, sender_name, message, created_at FROM public.live_beacon_cheers WHERE beacon_token = b.token AND created_at > $2 ORDER BY created_at ASC LIMIT 50) c ON true WHERE b.token = $1 AND b.is_active = true AND b.expires_at > NOW()',
          [token, sinceIso]
        )
      : await db.query(
          'SELECT b.token, c.id, c.beacon_token, c.sender_name, c.message, c.created_at FROM public.live_beacons b LEFT JOIN LATERAL (SELECT id, beacon_token, sender_name, message, created_at FROM public.live_beacon_cheers WHERE beacon_token = b.token ORDER BY created_at DESC LIMIT 30) c ON true WHERE b.token = $1 AND b.is_active = true AND b.expires_at > NOW()',
          [token]
        );

    if (!rows.length) {
      return res.status(404).json({ error: 'Live Beacon not found, stopped, or expired' });
    }

    const matchedCheers = rows
      .filter((r) => r.id !== null && r.id !== undefined)
      .map((r) => ({
        id: r.id,
        beacon_token: r.beacon_token,
        sender_name: r.sender_name,
        message: r.message,
        created_at: r.created_at,
      }));

    const cheers = sinceIso ? matchedCheers : matchedCheers.slice().reverse();
    res.json({ cheers });
  } catch (err) {
    next(err);
  }
});

module.exports = router;

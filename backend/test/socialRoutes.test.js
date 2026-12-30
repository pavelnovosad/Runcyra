'use strict';

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long';

const assert = require('assert').strict;
const http = require('http');
const { URL } = require('url');

const { createApp } = require('../src/app');
const TokenService = require('../src/services/tokenService');
const { closeRedisClient } = require('../src/services/redisService');

const storedActivities = [];
const storedKudos = new Set();
const storedComments = [];
const storedBeacons = new Map();
const storedBeaconCheers = [];

const queryLog = [];
const mockDbPool = {
  query: async (sql, params = []) => {
    queryLog.push(sql);
    if (sql.includes('SELECT 1')) {
      return { rows: [{ '?column?': 1 }] };
    }
    if (sql.includes('INSERT INTO public.social_feed_kudos')) {
      storedKudos.add(`${params[0]}:${params[1]}`);
      return { rows: [] };
    }
    if (sql.includes('DELETE FROM public.social_feed_kudos')) {
      storedKudos.delete(`${params[0]}:${params[1]}`);
      return { rows: [] };
    }
    if (sql.includes('INSERT INTO public.social_feed_comments')) {
      storedComments.push({
        activity_id: params[0],
        user_id: params[1],
        author_name: params[2],
        body: params[3],
        created_at: new Date().toISOString(),
      });
      return { rows: [] };
    }
    if (sql.includes('FROM public.social_feed_activities')) {
      const callerId = params[0];
      return {
        rows: storedActivities.map((a) => {
          const kudosForActivity = [...storedKudos].filter((k) => k.startsWith(`${a.id}:`));
          const commentsForActivity = storedComments
            .filter((c) => c.activity_id === a.id)
            .slice(0, 50)
            .map((c) => ({ author_name: c.author_name, body: c.body }));
          return {
            ...a,
            kudos_count: kudosForActivity.length,
            liked_by_me: Boolean(callerId && storedKudos.has(`${a.id}:${callerId}`)),
            comments_json: commentsForActivity,
          };
        }),
      };
    }
    if (sql.includes('INSERT INTO public.social_feed_activities')) {
      const existing = storedActivities.find((a) => a.id === params[0]);
      if (existing && existing.user_id !== params[1]) {
        return { rows: [] };
      }
      if (existing) {
        existing.title = params[4];
        existing.distance_km = params[6];
        existing.duration_seconds = params[7];
        existing.highlight_badge = params[8];
        existing.tonnage_kg = params[9];
        existing.average_pace_label = params[10];
      } else {
        storedActivities.unshift({
          id: params[0],
          user_id: params[1],
          user_name: params[2],
          user_avatar_url: params[3],
          title: params[4],
          activity_type: params[5],
          distance_km: params[6],
          duration_seconds: params[7],
          highlight_badge: params[8],
          tonnage_kg: params[9],
          average_pace_label: params[10],
          created_at: new Date().toISOString(),
          kudos_count: 0,
        });
      }
      return { rows: [{ id: params[0] }] };
    }
    if (sql.includes('DELETE FROM public.live_beacons')) {
      if (sql.includes('WHERE token = $1 AND user_id = $2')) {
        const existing = storedBeacons.get(params[0]);
        if (!existing || existing.user_id !== params[1]) {
          return { rows: [] };
        }
        storedBeacons.delete(params[0]);
        return { rows: [{ token: params[0] }] };
      }
      for (const [k, v] of storedBeacons.entries()) {
        if (v.user_id === params[0] && v.is_active === false) {
          storedBeacons.delete(k);
        }
      }
      return { rows: [] };
    }
    if (sql.includes('UPDATE public.live_beacons')) {
      const existing = storedBeacons.get(params[0]);
      if (!existing || existing.user_id !== params[1] || existing.is_active !== true) {
        return { rows: [] };
      }
      if (sql.includes('SET is_active = false')) {
        storedBeacons.set(params[0], {
          ...existing,
          is_active: false,
          latitude: null,
          longitude: null,
          updated_at: new Date().toISOString(),
        });
        return { rows: [{ token: params[0] }] };
      }
      storedBeacons.set(params[0], {
        ...existing,
        athlete_name: params[2],
        activity_type: params[3],
        latitude: params[4],
        longitude: params[5],
        distance_km: params[6],
        elapsed_seconds: params[7],
        current_pace_label: params[8],
        is_active: true,
        updated_at: new Date().toISOString(),
      });
      return { rows: [{ token: params[0] }] };
    }
    if (sql.includes('INSERT INTO public.live_beacons')) {
      storedBeacons.set(params[0], {
        token: params[0],
        user_id: params[1],
        athlete_name: params[2],
        activity_type: params[3],
        latitude: params[4],
        longitude: params[5],
        distance_km: params[6],
        elapsed_seconds: params[7],
        current_pace_label: params[8],
        is_active: true,
        updated_at: new Date().toISOString(),
      });
      return { rows: [{ token: params[0] }] };
    }
    if (sql.includes('INSERT INTO public.live_beacon_cheers')) {
      const beacon = storedBeacons.get(params[1]);
      if (!beacon || beacon.is_active !== true) {
        return { rows: [] };
      }
      const cheer = {
        id: params[0],
        beacon_token: params[1],
        sender_name: params[2],
        message: params[3],
        created_at: new Date().toISOString(),
      };
      storedBeaconCheers.push(cheer);
      return { rows: [cheer] };
    }
    if (sql.includes('LEFT JOIN LATERAL') && sql.includes('public.live_beacon_cheers')) {
      const token = params[0];
      const beacon = storedBeacons.get(token);
      if (!beacon || beacon.is_active !== true) {
        return { rows: [] };
      }
      const since = params[1] ? Date.parse(params[1]) : null;
      const filtered = storedBeaconCheers.filter((c) => {
        if (c.beacon_token !== token) return false;
        if (since !== null && Date.parse(c.created_at) <= since) return false;
        return true;
      });
      const ordered = since !== null ? filtered : filtered.slice().reverse();
      if (!ordered.length) {
        return { rows: [{ token: beacon.token, id: null }] };
      }
      return { rows: ordered.map((c) => ({ token: beacon.token, ...c })) };
    }
    if (sql.includes('FROM public.live_beacon_cheers')) {
      const token = params[0];
      const since = params[1] ? Date.parse(params[1]) : null;
      const filtered = storedBeaconCheers.filter((c) => {
        if (c.beacon_token !== token) return false;
        if (since !== null && Date.parse(c.created_at) <= since) return false;
        return true;
      });
      return { rows: since !== null ? filtered : filtered.slice().reverse() };
    }
    if (sql.includes('FROM public.live_beacons')) {
      const row = storedBeacons.get(params[0]);
      if (!row || (sql.includes('is_active = true') && row.is_active !== true)) {
        return { rows: [] };
      }
      return { rows: [row] };
    }
    return { rows: [] };
  },
};

function request(baseUrl, { method = 'GET', path = '/', headers = {}, body = null }) {
  return new Promise((resolve, reject) => {
    const target = new URL(path, baseUrl);
    const payload = body ? Buffer.from(JSON.stringify(body), 'utf8') : null;
    const req = http.request(
      {
        method,
        hostname: target.hostname,
        port: target.port,
        path: target.pathname + target.search,
        headers: {
          ...(payload
            ? { 'Content-Type': 'application/json', 'Content-Length': payload.length }
            : {}),
          ...headers,
        },
      },
      (res) => {
        const chunks = [];
        res.on('data', (c) => chunks.push(c));
        res.on('end', () => {
          const text = Buffer.concat(chunks).toString('utf8');
          let json = null;
          try {
            json = JSON.parse(text);
          } catch (_) {}
          resolve({ status: res.statusCode, json, text });
        });
      }
    );
    req.on('error', reject);
    if (payload) req.write(payload);
    req.end();
  });
}

async function run() {
  const app = createApp(mockDbPool);
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  const baseUrl = `http://127.0.0.1:${server.address().port}`;
  const jwt = TokenService.generateToken('athlete-test-uuid');
  const authHeader = { Authorization: `Bearer ${jwt}` };

  try {
    // 1. Unauthenticated GET/POST /feed rejected with 401
    const unauthGet = await request(baseUrl, { path: '/api/v1/social/feed' });
    assert.equal(unauthGet.status, 401);

    const unauthPost = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/feed',
      body: { title: 'Test run' },
    });
    assert.equal(unauthPost.status, 401);

    // 2. Authenticated POST /feed returns 201 and appears in GET /feed
    const postRes = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/feed',
      headers: authHeader,
      body: {
        id: 'feed_social_1',
        userName: 'Pavel',
        title: 'Intervaly 5x1km',
        activityType: 'running',
        distanceKm: 10.5,
        durationSeconds: 2700,
        highlightBadge: 'PR 1 km',
        userAvatarUrl: 'https://cdn.example.com/avatar.png',
      },
    });
    assert.equal(postRes.status, 201);

    for (const badAvatar of [
      'http://example.com/a.png',
      'javascript:alert(1)',
      'data:image/png;base64,AAA',
      'https://169.254.169.254/latest/meta-data',
      'https://127.0.0.1/a.png',
      'https://localhost/a.png',
      'https://user:pass@cdn.example.com/a.png',
    ]) {
      const badAvatarRes = await request(baseUrl, {
        method: 'POST',
        path: '/api/v1/social/feed',
        headers: authHeader,
        body: {
          title: 'Bad avatar test',
          userAvatarUrl: badAvatar,
        },
      });
      assert.equal(badAvatarRes.status, 400, `Expected 400 for unsafe avatar URL: ${badAvatar}`);
    }

    const feedRes = await request(baseUrl, { path: '/api/v1/social/feed', headers: authHeader });
    assert.equal(feedRes.status, 200);
    assert.ok(Array.isArray(feedRes.json));
    assert.equal(feedRes.json[0].id, 'feed_social_1');
    assert.equal(feedRes.json[0].userId, undefined, 'GET /social/feed must not expose raw userId');
    assert.match(feedRes.json[0].userRef, /^[a-f0-9]{16}$/);
    assert.equal(feedRes.json[0].userAvatarUrl, 'https://cdn.example.com/avatar.png');
    assert.equal(feedRes.json[0].highlightBadge, 'PR 1 km');

    // 3. Kudos and Comments
    const kudosRes = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/feed/feed_social_1/kudos',
      headers: authHeader,
      body: { liked: true },
    });
    assert.equal(kudosRes.status, 200);

    const emptyComment = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/feed/feed_social_1/comments',
      headers: authHeader,
      body: { comment: '   ' },
    });
    assert.equal(emptyComment.status, 400);

    const okComment = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/feed/feed_social_1/comments',
      headers: authHeader,
      body: { authorName: 'Jana', comment: 'Skvělý výkon!' },
    });
    assert.equal(okComment.status, 201);

    const feedAfterRes = await request(baseUrl, {
      path: '/api/v1/social/feed',
      headers: authHeader,
    });
    assert.equal(feedAfterRes.status, 200);
    assert.equal(feedAfterRes.json[0].kudosCount, 1);
    assert.equal(feedAfterRes.json[0].likedByMe, true);
    assert.deepEqual(feedAfterRes.json[0].comments, ['Jana: Skvělý výkon!']);
    assert.equal(feedAfterRes.json[0].userId, undefined);

    // 4. Live Beacon server-minted create & public read + 404 unknown/client-chosen token
    const beaconPost = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon',
      headers: authHeader,
      body: {
        athleteName: 'Pavel',
        activityType: 'running',
        latitude: 50.0755,
        longitude: 14.4378,
        distanceKm: 4.2,
        elapsedSeconds: 1120,
        currentPaceLabel: '4:26 /km',
      },
    });
    assert.equal(beaconPost.status, 200);
    const beaconToken = beaconPost.json.token;
    assert.match(beaconToken, /^[A-Za-z0-9_-]{32}$/, 'Server must mint 192-bit base64url token');

    // Client-chosen unknown tokens must never be created or leak existence
    const clientChosenPost = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon',
      headers: authHeader,
      body: { token: 'client_chosen_tok', athleteName: 'Pavel', latitude: 50.0, longitude: 14.4 },
    });
    assert.equal(clientChosenPost.status, 404);
    assert.equal(storedBeacons.has('client_chosen_tok'), false);

    // Owner update with server-minted token succeeds
    const beaconUpdate = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon',
      headers: authHeader,
      body: {
        token: beaconToken,
        athleteName: 'Pavel',
        activityType: 'running',
        latitude: 50.0756,
        longitude: 14.4379,
        distanceKm: 4.8,
        elapsedSeconds: 1260,
        currentPaceLabel: '4:22 /km',
      },
    });
    assert.equal(beaconUpdate.status, 200);

    const beaconGet = await request(baseUrl, {
      path: `/api/v1/social/beacon/${beaconToken}`,
    });
    assert.equal(beaconGet.status, 200);
    assert.equal(beaconGet.json.athlete_name, 'Pavel');
    assert.equal(beaconGet.json.distance_km, 4.8);

    const beaconMissing = await request(baseUrl, {
      path: '/api/v1/social/beacon/unknown_token',
    });
    assert.equal(beaconMissing.status, 404);

    // 5. Spectator cheers validation, creation, and retrieval
    const emptyCheer = await request(baseUrl, {
      method: 'POST',
      path: `/api/v1/social/beacon/${beaconToken}/cheer`,
      body: { senderName: 'Máma', message: '   ' },
    });
    assert.equal(emptyCheer.status, 400);

    const longCheer = await request(baseUrl, {
      method: 'POST',
      path: `/api/v1/social/beacon/${beaconToken}/cheer`,
      body: { senderName: 'Máma', message: 'x'.repeat(141) },
    });
    assert.equal(longCheer.status, 400);

    const unknownCheer = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon/unknown_token/cheer',
      body: { senderName: 'Máma', message: 'Pojď!' },
    });
    assert.equal(unknownCheer.status, 404);

    const validCheer = await request(baseUrl, {
      method: 'POST',
      path: `/api/v1/social/beacon/${beaconToken}/cheer`,
      body: { senderName: 'Trenér Petr', message: 'Drž tempo, vypadáš skvěle!' },
    });
    assert.equal(validCheer.status, 201);
    assert.equal(validCheer.json.cheer.sender_name, 'Trenér Petr');

    const cheersList = await request(baseUrl, {
      path: `/api/v1/social/beacon/${beaconToken}/cheers`,
    });
    assert.equal(cheersList.status, 200);
    assert.equal(cheersList.json.cheers.length, 1);
    assert.equal(cheersList.json.cheers[0].message, 'Drž tempo, vypadáš skvěle!');

    const badSince = await request(baseUrl, {
      path: `/api/v1/social/beacon/${beaconToken}/cheers?since=not-a-date`,
    });
    assert.equal(badSince.status, 400);

    // 6. IDOR protection & zero token-existence oracle (uniform 404)
    const otherJwt = TokenService.generateToken('attacker-other-uuid');
    const otherAuth = { Authorization: `Bearer ${otherJwt}` };

    const idorFeedOverwrite = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/feed',
      headers: otherAuth,
      body: { id: 'feed_social_1', title: 'Hijacked title' },
    });
    assert.equal(idorFeedOverwrite.status, 403);

    const idorBeaconHijack = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon',
      headers: otherAuth,
      body: { token: beaconToken, athleteName: 'Attacker', latitude: 0, longitude: 0 },
    });
    assert.equal(idorBeaconHijack.status, 404);
    assert.deepEqual(idorBeaconHijack.json, clientChosenPost.json);

    const badTokenPost = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon',
      headers: authHeader,
      body: { token: 'bad token/../../x' },
    });
    assert.equal(badTokenPost.status, 400);

    const badTokenGet = await request(baseUrl, {
      path: '/api/v1/social/beacon/bad!token',
    });
    assert.equal(badTokenGet.status, 400);

    const badCoords = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon',
      headers: authHeader,
      body: { latitude: 999, longitude: 14.4 },
    });
    assert.equal(badCoords.status, 400);

    // Active beacon inside home privacy zone omits coords and reports privacy_masked: true
    const maskedUpdate = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon',
      headers: authHeader,
      body: {
        token: beaconToken,
        athleteName: 'Pavel',
        activityType: 'running',
        latitude: null,
        longitude: null,
        distanceKm: 5.0,
        elapsedSeconds: 1320,
        currentPaceLabel: '4:24 /km',
      },
    });
    assert.equal(maskedUpdate.status, 200);
    const maskedGet = await request(baseUrl, {
      path: `/api/v1/social/beacon/${beaconToken}`,
    });
    assert.equal(maskedGet.status, 200);
    assert.equal(maskedGet.json.is_active, true);
    assert.equal(maskedGet.json.status, 'live');
    assert.equal(maskedGet.json.privacy_masked, true);
    assert.equal(maskedGet.json.latitude, null);
    assert.equal(maskedGet.json.longitude, null);

    // 7. Stopped Live Beacon soft-stops row (clears coords) & returns ended state (e7022dad)
    const stopBeaconPost = await request(baseUrl, {
      method: 'POST',
      path: '/api/v1/social/beacon',
      headers: authHeader,
      body: {
        token: beaconToken,
        athleteName: 'Pavel',
        latitude: 50.0755,
        longitude: 14.4378,
        isActive: false,
      },
    });
    assert.equal(stopBeaconPost.status, 200);
    assert.equal(stopBeaconPost.json.status, 'ended');
    assert.equal(stopBeaconPost.json.is_active, false);
    const stoppedRow = storedBeacons.get(beaconToken);
    assert.ok(stoppedRow, 'Stopped beacon row should be retained briefly for ended status');
    assert.equal(stoppedRow.is_active, false);
    assert.equal(stoppedRow.latitude, null);
    assert.equal(stoppedRow.longitude, null);

    const stoppedBeaconGet = await request(baseUrl, {
      path: `/api/v1/social/beacon/${beaconToken}`,
    });
    assert.equal(stoppedBeaconGet.status, 200);
    assert.equal(stoppedBeaconGet.json.is_active, false);
    assert.equal(stoppedBeaconGet.json.status, 'ended');
    assert.equal(stoppedBeaconGet.json.privacy_masked, false);
    assert.equal(stoppedBeaconGet.json.latitude, null);
    assert.equal(stoppedBeaconGet.json.longitude, null);

    const stoppedBeaconCheerPost = await request(baseUrl, {
      method: 'POST',
      path: `/api/v1/social/beacon/${beaconToken}/cheer`,
      body: { senderName: 'Máma', message: 'Bravo!' },
    });
    assert.equal(stoppedBeaconCheerPost.status, 404, 'Cheers on stopped beacon must return 404');

    const stoppedBeaconCheers = await request(baseUrl, {
      path: `/api/v1/social/beacon/${beaconToken}/cheers`,
    });
    assert.equal(stoppedBeaconCheers.status, 404, 'Stopped beacon cheers must return 404');

    // 8. Batch 481: GET /api/social/feed executes a single bounded LATERAL query (LIMIT 50 comments)
    queryLog.length = 0;
    const singleQueryFeed = await request(baseUrl, {
      path: '/api/v1/social/feed',
      headers: authHeader,
    });
    assert.equal(singleQueryFeed.status, 200);
    assert.equal(queryLog.length, 1, 'GET /api/social/feed must issue exactly 1 SQL query');
    assert.match(queryLog[0], /LEFT JOIN LATERAL/i);
    assert.match(queryLog[0], /FROM public\.social_feed_comments[\s\S]*LIMIT 50/i);

    console.log('✓ All socialRoutes & live beacon API tests passed!');
  } finally {
    await new Promise((resolve) => server.close(resolve));
    await closeRedisClient();
  }
}

run()
  .then(() => {
    process.exit(0);
  })
  .catch((err) => {
    console.error(err);
    process.exit(1);
  });

'use strict';

process.env.NODE_ENV = 'test';

const assert = require('assert').strict;
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const { execFileSync } = require('child_process');

const repoRoot = path.resolve(__dirname, '../..');

function hasBalancedParentheses(sql) {
  let depth = 0;
  let inSingleQuote = false;
  for (let i = 0; i < sql.length; i++) {
    const ch = sql[i];
    if (ch === "'" && sql[i - 1] !== '\\') {
      inSingleQuote = !inSingleQuote;
      continue;
    }
    if (inSingleQuote) continue;
    if (ch === '(') depth++;
    if (ch === ')') {
      depth--;
      if (depth < 0) return false;
    }
  }
  return depth === 0;
}

function testMigrateSqlAndRollback() {
  const migratePath = path.join(repoRoot, 'backend/src/config/migrate.js');
  const source = fs.readFileSync(migratePath, 'utf8');

  const queryMatches = [...source.matchAll(/client\.query\(\s*(`[^`]*`|'[^']*')\s*(?:,|\))/g)];
  assert(queryMatches.length >= 20, 'migrate.js must define core schema SQL statements');

  let createTableCount = 0;
  let dropTableCount = 0;
  for (const match of queryMatches) {
    const literal = match[1];
    assert(!literal.includes('${'), `Dynamic interpolation forbidden in SQL migration: ${literal}`);
    const sql = literal.slice(1, -1);
    assert(hasBalancedParentheses(sql), `Unbalanced parentheses in SQL statement: ${sql}`);
    if (/CREATE TABLE IF NOT EXISTS/i.test(sql)) createTableCount++;
    if (/DROP TABLE IF EXISTS/i.test(sql)) dropTableCount++;
  }

  assert(createTableCount >= 10, 'migrate.js must create core PostgreSQL tables');
  assert(dropTableCount >= 10, 'migrate.js must provide rollback DROP TABLE statements');
  assert(source.includes('--rollback'), 'migrate.js must support --rollback execution');
}

function testVercelRedirectAssets() {
  const vercelDir = path.join(repoRoot, 'vercel-redirect');
  const config = JSON.parse(fs.readFileSync(path.join(vercelDir, 'vercel.json'), 'utf8'));

  assert(Array.isArray(config.rewrites));
  assert(
    config.rewrites.some((r) => r.source === '/live/:id*' && r.destination === '/live.html'),
    'vercel.json must rewrite /live/:id* to /live.html'
  );

  const globalHeaders = (config.headers || []).find((h) => h.source === '/(.*)');
  assert(globalHeaders && Array.isArray(globalHeaders.headers));
  const headerKeys = new Set(globalHeaders.headers.map((h) => h.key));
  for (const required of [
    'Content-Security-Policy',
    'Referrer-Policy',
    'X-Content-Type-Options',
    'X-Frame-Options',
    'Strict-Transport-Security',
  ]) {
    assert(headerKeys.has(required), `vercel.json missing security header: ${required}`);
  }
  const cspHeader = globalHeaders.headers.find((h) => h.key === 'Content-Security-Policy');
  assert(
    cspHeader && cspHeader.value.includes('https://staging-api.runcyra.com'),
    'vercel.json CSP must allow https://staging-api.runcyra.com'
  );

  const liveHtml = fs.readFileSync(path.join(vercelDir, 'live.html'), 'utf8');
  assert(
    liveHtml.includes('https://staging-api.runcyra.com'),
    'live.html must allow https://staging-api.runcyra.com for staging parity'
  );
  assert(
    !liveHtml.includes('/api/social/beacon'),
    'live.html must not call removed legacy /api/social/beacon routes'
  );
  for (const suffix of ['', '/cheers', '/cheer']) {
    assert(
      liveHtml.includes(`/api/v1/social/beacon/\${encodeURIComponent(token)}${suffix}`),
      `live.html must call /api/v1/social/beacon/:token${suffix}`
    );
  }

  for (const htmlFile of ['index.html', 'live.html']) {
    const html = fs.readFileSync(path.join(vercelDir, htmlFile), 'utf8');
    const externalScripts = [...html.matchAll(/<script\s+([^>]*src="https:\/\/[^"]+"[^>]*)>/gi)];
    for (const m of externalScripts) {
      assert(/integrity="sha(256|384|512)-/i.test(m[1]), `${htmlFile} external script lacks SRI`);
    }

    const inlineScripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/gi)];
    assert(inlineScripts.length >= 1, `${htmlFile} expected inline script`);
    for (const m of inlineScripts) {
      new vm.Script(m[1], { filename: `${htmlFile}:inline-script` });
    }
  }
}

function testSetupHooksVersionParity() {
  const setupPath = path.join(repoRoot, 'scripts/setup-hooks.sh');
  const content = fs.readFileSync(setupPath, 'utf8');
  for (const token of ['--strict', '3.41.6', '0.9.10', '1.11.4', '8.24.2']) {
    assert(content.includes(token), `scripts/setup-hooks.sh must verify ${token}`);
  }
}

function testMobileDartDefinesAndTerraformEnvWiring() {
  const os = require('os');
  const scriptPath = path.join(repoRoot, 'scripts/build_mobile_dart_defines.py');
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'runcyra-defines-'));

  try {
    const validAndroidEnv = {
      ...process.env,
      API_BASE_URL: 'https://api.runcyra.com',
      AWS_ENDPOINT: 'https://aws-api.runcyra.com',
      CRASH_REPORT_ENDPOINT: 'https://crash.runcyra.com/ingest',
      // Verify server-only secrets are stripped even if present in environment
      GEMINI_API_KEY: 'must-not-bundle-gemini',
      MAPY_API_KEY: 'must-not-bundle-mapy',
      STRAVA_CLIENT_SECRET: 'must-not-bundle-strava-secret',
      GARMIN_CLIENT_SECRET: 'must-not-bundle-garmin-secret',
      HMAC_SECRET_KEY: 'must-not-bundle-hmac-secret',
      CRASH_REPORT_API_KEY: 'must-not-bundle-crash-key',
      REVENUECAT_GOOGLE_KEY: 'goog_prod_key_123456',
      ADMOB_ANDROID_BANNER_UNIT: 'ca-app-pub-1234567890123456/1111111111',
      ADMOB_ANDROID_INTERSTITIAL_UNIT: 'ca-app-pub-1234567890123456/2222222222',
      ADMOB_ANDROID_AD_UNIT: 'ca-app-pub-1234567890123456/3333333333',
      SPKI_PIN_API_PRIMARY: 'ImHOSAhYxiwiGDow1XVXfOo1+iNVP5qAAsTNfg+jFR0=',
      SPKI_PIN_API_BACKUP: 'k2/2x693m0o+0fGk+v5nK5vT0fTqK9hC9P7aH/8vV/M=',
      SPKI_PIN_AUTH_PRIMARY: 'tmJm49iXDsVJ3xsBKNE3HqALIEM5TlcKlNCVdkZ++uM=',
      SPKI_PIN_AUTH_BACKUP: 'iJi/LtBIe9HaUtL2EpBNqKJMVu7BZvoQqLI/w1DpRQM=',
      SPKI_PIN_SYNC_PRIMARY: '3yKgSg8F0KDqr7bg5oRZzP8OBKF81vHDTm03OTxHsr8=',
      SPKI_PIN_SYNC_BACKUP: 'a9wD/FP5UvmLZLfREvK8VHWPqKMHZsuFTrbnfUnUv6c=',
    };
    const androidOut = path.join(tmpDir, 'android.json');
    execFileSync('python3', [scriptPath, '--platform', 'android', '--output', androidOut], {
      env: validAndroidEnv,
      encoding: 'utf8',
    });
    const androidDefines = JSON.parse(fs.readFileSync(androidOut, 'utf8'));
    assert.equal(androidDefines.API_BASE_URL, 'https://api.runcyra.com');
    assert.equal(androidDefines.REVENUECAT_GOOGLE_KEY, 'goog_prod_key_123456');
    assert.equal(androidDefines.OFFLINE_MODE, 'false');
    for (const forbidden of [
      'GEMINI_API_KEY',
      'MAPY_API_KEY',
      'STRAVA_CLIENT_SECRET',
      'GARMIN_CLIENT_SECRET',
      'HMAC_SECRET_KEY',
      'CRASH_REPORT_API_KEY',
    ]) {
      assert(!(forbidden in androidDefines), `Mobile defines must exclude secret: ${forbidden}`);
    }
    assert.equal(
      androidDefines.SPKI_PIN_API_PRIMARY,
      'ImHOSAhYxiwiGDow1XVXfOo1+iNVP5qAAsTNfg+jFR0='
    );
    assert.equal(fs.statSync(androidOut).mode & 0o777, 0o600);

    const validIosEnv = {
      ...validAndroidEnv,
      REVENUECAT_APPLE_KEY: 'appl_prod_key_123456',
      ADMOB_IOS_BANNER_UNIT: 'ca-app-pub-1234567890123456/4444444444',
      ADMOB_IOS_INTERSTITIAL_UNIT: 'ca-app-pub-1234567890123456/5555555555',
      ADMOB_IOS_AD_UNIT: 'ca-app-pub-1234567890123456/6666666666',
    };
    const iosOut = path.join(tmpDir, 'ios.json');
    execFileSync('python3', [scriptPath, '--platform', 'ios', '--output', iosOut], {
      env: validIosEnv,
      encoding: 'utf8',
    });
    const iosDefines = JSON.parse(fs.readFileSync(iosOut, 'utf8'));
    assert.equal(iosDefines.REVENUECAT_APPLE_KEY, 'appl_prod_key_123456');
    assert.equal(fs.statSync(iosOut).mode & 0o777, 0o600);

    // Reject localhost URL, placeholder RevenueCat key, and Google test AdMob unit.
    const placeholderRc = ['goog_placeholder', 'revenuecat_key'].join('_');
    for (const badOverrides of [
      { API_BASE_URL: 'http://localhost:3000' },
      { REVENUECAT_GOOGLE_KEY: placeholderRc },
      { ADMOB_ANDROID_AD_UNIT: 'ca-app-pub-3940256099942544/5224354917' },
    ]) {
      let failed = false;
      try {
        execFileSync(
          'python3',
          [scriptPath, '--platform', 'android', '--output', path.join(tmpDir, 'bad.json')],
          { env: { ...validAndroidEnv, ...badOverrides }, encoding: 'utf8', stdio: 'pipe' }
        );
      } catch (_err) {
        failed = true;
      }
      assert(
        failed,
        `Expected build_mobile_dart_defines.py to reject ${JSON.stringify(badOverrides)}`
      );
    }
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }

  const fastfile = fs.readFileSync(path.join(repoRoot, 'fastlane/Fastfile'), 'utf8');
  const versionArgsRb = fs.readFileSync(path.join(repoRoot, 'fastlane/version_args.rb'), 'utf8');
  assert(
    fastfile.includes('--dart-define-from-file=#{defines_file}') &&
      fastfile.includes('*version_args') &&
      versionArgsRb.includes('--build-name=#{build_name}') &&
      versionArgsRb.includes('--build-number=#{build_number}') &&
      fastfile.includes('upload_params[:mapping] = mapping_path'),
    'Fastfile must pass --dart-define-from-file, versioning flags, and R8 mapping'
  );

  const cdYml = fs.readFileSync(path.join(repoRoot, '.github/workflows/cd.yml'), 'utf8');
  assert(
    cdYml.includes('build_mobile_dart_defines.py --platform android') &&
      cdYml.includes('build_mobile_dart_defines.py --platform ios') &&
      cdYml.includes("OFFLINE_MODE: 'false'") &&
      cdYml.includes('SPKI_PIN_API_PRIMARY:') &&
      cdYml.includes('SPKI_PIN_SYNC_BACKUP:') &&
      cdYml.includes('android-release-symbols-') &&
      cdYml.includes('ios-release-symbols-') &&
      cdYml.includes('actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9') &&
      cdYml.includes('postgres:16-alpine') &&
      cdYml.includes("RUN_INTEGRATION_TESTS: '1'"),
    'cd.yml must configure dart-defines, SPKI pins, OFFLINE_MODE, symbols, and Postgres integration tests'
  );

  const ciYml = fs.readFileSync(path.join(repoRoot, '.github/workflows/ci.yml'), 'utf8');
  assert(
    ciYml.includes('postgres:16-alpine') &&
      ciYml.includes('node src/config/migrate.js') &&
      ciYml.includes("RUN_INTEGRATION_TESTS: '1'"),
    'ci.yml must run migrations and backend HTTP integration tests against postgres:16-alpine'
  );

  // Contract check: every key in dart_define.example.json must match an actual lib/ fromEnvironment key.
  const exampleDefines = JSON.parse(
    fs.readFileSync(path.join(repoRoot, 'dart_define.example.json'), 'utf8')
  );
  const libKeys = new Set();
  const walkDart = (dir) => {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) walkDart(full);
      else if (entry.name.endsWith('.dart')) {
        const src = fs.readFileSync(full, 'utf8');
        for (const m of src.matchAll(
          /(?:String|bool|int)\.fromEnvironment\(\s*['"]([A-Z0-9_]+)['"]/g
        )) {
          libKeys.add(m[1]);
        }
      }
    }
  };
  walkDart(path.join(repoRoot, 'lib'));
  for (const k of Object.keys(exampleDefines)) {
    assert(
      libKeys.has(k),
      `dart_define.example.json contains unknown key ${k} not present in lib/`
    );
  }

  const mainTf = fs.readFileSync(
    path.join(repoRoot, 'infrastructure/aws-terraform/main.tf'),
    'utf8'
  );
  assert(
    mainTf.includes('STRAVA_CLIENT_ID   = var.strava_client_id') &&
      !mainTf.includes('STRAVA_CLIENT_ID   = "227167"'),
    'main.tf must parameterize STRAVA_CLIENT_ID with var.strava_client_id'
  );
  assert(
    mainTf.includes(
      'allow_origins = distinct(compact([var.frontend_url, "https://runcyra.com"]))'
    ) && !mainTf.includes('allow_origins = ["https://athletics-ivory.vercel.app"'),
    'main.tf API Gateway CORS must use var.frontend_url'
  );
}

async function testStravaCallbackAndWebhookV1Contract() {
  const cdYml = fs.readFileSync(path.join(repoRoot, '.github/workflows/cd.yml'), 'utf8');
  assert(
    cdYml.includes('https://staging-api.runcyra.com/api/v1/auth/strava/callback'),
    'cd.yml staging STRAVA_CALLBACK_URL default must use /api/v1/auth/strava/callback'
  );
  assert(
    cdYml.includes('https://api.runcyra.com/api/v1/auth/strava/callback'),
    'cd.yml production STRAVA_CALLBACK_URL default must use /api/v1/auth/strava/callback'
  );
  assert(
    !cdYml.includes('/api/auth/strava/callback'),
    'cd.yml must not reference removed /api/auth/strava/callback'
  );

  const varsTf = fs.readFileSync(
    path.join(repoRoot, 'infrastructure/aws-terraform/variables.tf'),
    'utf8'
  );
  assert(
    varsTf.includes('default     = "https://api.runcyra.com/api/v1/auth/strava/callback"'),
    'variables.tf strava_callback_url default must use /api/v1/auth/strava/callback'
  );
  assert(
    !varsTf.includes('/api/auth/strava/callback'),
    'variables.tf must not reference removed /api/auth/strava/callback'
  );

  const envExample = fs.readFileSync(path.join(repoRoot, 'backend/.env.example'), 'utf8');
  assert(
    envExample.includes('STRAVA_CALLBACK_URL=http://localhost:3000/api/v1/auth/strava/callback'),
    'backend/.env.example STRAVA_CALLBACK_URL must use /api/v1/auth/strava/callback'
  );
  assert(
    envExample.includes(
      'STRAVA_WEBHOOK_CALLBACK_URL=https://your-domain.com/api/v1/webhook/strava'
    ),
    'backend/.env.example STRAVA_WEBHOOK_CALLBACK_URL must use /api/v1/webhook/strava'
  );

  // Verify mounted Express routes match CD/Terraform defaults.
  process.env.JWT_SECRET = process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long';
  const app = require('../src/app');
  const server = app.listen(0);
  try {
    const port = server.address().port;
    const base = `http://127.0.0.1:${port}`;
    const v1Cb = await fetch(`${base}/api/v1/auth/strava/callback`);
    assert.notEqual(v1Cb.status, 404, '/api/v1/auth/strava/callback must be mounted');
    const v1Wh = await fetch(`${base}/api/v1/webhook/strava`);
    assert.notEqual(v1Wh.status, 404, '/api/v1/webhook/strava must be mounted');
    const oldApiCb = await fetch(`${base}/api/auth/strava/callback`);
    assert.equal(oldApiCb.status, 404, 'legacy /api/auth/strava/callback must return 404');
    const oldRootCb = await fetch(`${base}/auth/strava/callback`);
    assert.equal(oldRootCb.status, 404, 'legacy /auth/strava/callback must return 404');
  } finally {
    await new Promise((r) => server.close(r));
  }
}

testMigrateSqlAndRollback();
testVercelRedirectAssets();
testSetupHooksVersionParity();
testMobileDartDefinesAndTerraformEnvWiring();
testStravaCallbackAndWebhookV1Contract()
  .then(() => {
    console.log('✓ IaC, SQL migrations, web-redirect & hook parity checks passed.');
    process.exit(0);
  })
  .catch((err) => {
    console.error(err);
    process.exit(1);
  });

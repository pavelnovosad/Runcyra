#!/usr/bin/env node
'use strict';

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const BACKEND_DIR = path.resolve(__dirname, '..');
const TARGET_DIRS = [
  path.join(BACKEND_DIR, 'src'),
  path.join(BACKEND_DIR, 'test'),
];

const BANNED_PATTERNS = [
  'REDACTED_HMAC_KEY',
  'REDACTED_DB_PASSWORD_V2',
  'REDACTED_STRAVA_CLIENT_SECRET',
  'goog_your_revenuecat_google_api_key',
];

// SHA-256 digests of retired/compromised credentials (keeps zero plaintext secrets in repo)
const BANNED_TOKEN_SHA256 = new Set([
  '5e871e8fbba9f86a3cf6c25b56701090d8d9f76458fdb8ab37451a2bc85d9479',
  'cb96657144fa9e87f206ac1e81fd0f475d85254870520a2339e9b4c509e88bf8',
  '59fefae686f781964b172a060e34b5a9b2e5a1e0ef5f99f45288a310bfbb1f13',
  '6a0ee5507466c387e81e38191bacceee69e469611b0360bf22f8e47cf02c3c8f',
  '6688fd32f39c80647d05757b4cdf0dfefdbcb211b17945825bc6f1dc2ec448df',
  '399ca64b428f9dc6b657a68325f12ae15999c5ef5631f080519c5481d66438c5',
  'eb1d3eb31efce7661c9798000cd458969b0a1378a806890ab4262441602a5f9f',
  '6c80decd2f9a72cf5ae9a65889d1629f94fd1e500d37bb68a87084994a214200',
]);
const TOKEN_CANDIDATE_RE = /[A-Za-z0-9_%!.-]{18,}/g;
const UNSAFE_CONSTRUCT_RULES = [
  { re: /\bdebugger\s*;/, label: 'debugger statement' },
  { re: /\beval\s*\(/, label: 'eval() call' },
  { re: /\bnew\s+Function\s*\(/, label: 'new Function() constructor' },
];
const RAW_SQL_INTERP_RE =
  /`[^`]*\b(?:SELECT|INSERT\s+INTO|UPDATE\s+\w+\s+SET|DELETE\s+FROM)\b[^`]*\$\{[^}]+\}[^`]*`/i;

function collectJsFiles(dir, out = []) {
  if (!fs.existsSync(dir)) return out;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name !== 'node_modules' && entry.name !== '.git') {
        collectJsFiles(full, out);
      }
    } else if (entry.isFile() && entry.name.endsWith('.js')) {
      out.push(full);
    }
  }
  return out;
}

const files = TARGET_DIRS.flatMap((dir) => collectJsFiles(dir));
let errors = 0;

for (const file of files) {
  const rel = path.relative(BACKEND_DIR, file);
  try {
    execFileSync(process.execPath, ['--check', file], { stdio: 'pipe' });
  } catch (err) {
    errors++;
    console.error(`[lint-js] Syntax error in ${rel}: ${err.stderr?.toString() || err.message}`);
  }

  const content = fs.readFileSync(file, 'utf8');
  for (const pattern of BANNED_PATTERNS) {
    if (content.includes(pattern)) {
      errors++;
      console.error(`[lint-js] Banned secret/placeholder literal "${pattern}" found in ${rel}`);
    }
  }
  const candidates = content.match(TOKEN_CANDIDATE_RE) || [];
  for (const cand of candidates) {
    const digest = crypto.createHash('sha256').update(cand).digest('hex');
    if (BANNED_TOKEN_SHA256.has(digest)) {
      errors++;
      console.error(`[lint-js] Retired credential hash (${digest.slice(0, 12)}) detected in ${rel}`);
    }
  }
  for (const rule of UNSAFE_CONSTRUCT_RULES) {
    if (rule.re.test(content)) {
      errors++;
      console.error(`[lint-js] Disallowed ${rule.label} found in ${rel}`);
    }
  }
  if (rel.startsWith(`src${path.sep}`) || rel.startsWith('src/')) {
    if (RAW_SQL_INTERP_RE.test(content)) {
      errors++;
      console.error(`[lint-js] Potential raw SQL template interpolation found in ${rel}`);
    }
  }
}

if (errors > 0) {
  console.error(`[lint-js] Failed with ${errors} issue(s) across ${files.length} JS files.`);
  process.exit(1);
}

console.log(`[lint-js] Checked ${files.length} JS files: 0 syntax or banned-literal errors.`);

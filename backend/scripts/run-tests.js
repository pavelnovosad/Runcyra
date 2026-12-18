#!/usr/bin/env node
'use strict';

const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const backendRoot = path.resolve(__dirname, '..');
const testDir = path.join(backendRoot, 'test');
const securityOnly = process.argv.includes('--security-only');
const includeIntegration =
  process.argv.includes('--integration') || process.env.RUN_INTEGRATION_TESTS === '1';

const discoveredSuites = fs
  .readdirSync(testDir)
  .filter((name) => name.endsWith('.test.js'))
  .sort((a, b) => a.localeCompare(b));

if (discoveredSuites.length === 0) {
  console.error('ERROR: No *.test.js suites discovered in backend/test.');
  process.exit(1);
}

const env = {
  ...process.env,
  NODE_ENV: process.env.NODE_ENV || 'test',
  JWT_SECRET: process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long',
};

function runSuite(args) {
  console.log(`\n==> Running: node ${args.join(' ')}`);
  const res = spawnSync(process.execPath, args, {
    cwd: backendRoot,
    env,
    stdio: 'inherit',
    timeout: 120000,
  });
  if (res.error) {
    console.error(`ERROR: Failed to launch ${args.join(' ')}:`, res.error.message);
    process.exit(1);
  }
  if (res.signal) {
    console.error(`ERROR: ${args.join(' ')} terminated by signal ${res.signal}`);
    process.exit(1);
  }
  if (res.status !== 0) {
    process.exit(res.status || 1);
  }
}

for (const suite of discoveredSuites) {
  runSuite([path.join('test', suite)]);
}

if (!securityOnly) {
  runSuite([path.join('test', 'test.js'), '--unit']);
  if (includeIntegration) {
    runSuite([path.join('test', 'test.js'), '--integration']);
  }
}

console.log(
  `\n✓ All ${discoveredSuites.length} discovered *.test.js suites${securityOnly ? '' : ' + core test.js'} passed.`
);

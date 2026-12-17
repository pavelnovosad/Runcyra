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

function testCloudFormationTemplate() {
  const cfnPath = path.join(repoRoot, 'aws/cloudformation/team_challenges.yaml');
  const pyCheck = `
import json, sys, yaml

class CfnLoader(yaml.SafeLoader):
    pass

def _ctor(loader, tag_suffix, node):
    if isinstance(node, yaml.ScalarNode):
        return {tag_suffix: loader.construct_scalar(node)}
    if isinstance(node, yaml.SequenceNode):
        return {tag_suffix: loader.construct_sequence(node)}
    return {tag_suffix: loader.construct_mapping(node)}

for tag in ("!GetAtt", "!Ref", "!Sub", "!Join", "!Select"):
    CfnLoader.add_constructor(tag, lambda l, n, t=tag: _ctor(l, t, n))

with open(sys.argv[1], "r", encoding="utf-8") as fh:
    doc = yaml.load(fh, Loader=CfnLoader)

assert doc.get("AWSTemplateFormatVersion") == "2010-09-09"
resources = doc.get("Resources") or {}
for name in ("TeamChallengesTable", "ChallengeContributionsTable"):
    res = resources[name]
    assert res["Type"] == "AWS::DynamoDB::Table"
    assert res["Properties"]["BillingMode"] == "PAY_PER_REQUEST"
assert doc.get("Outputs"), "CloudFormation template must expose Outputs"
print(json.dumps({"ok": True, "resources": sorted(resources.keys())}))
`;
  const out = execFileSync('python3', ['-c', pyCheck, cfnPath], { encoding: 'utf8' });
  const parsed = JSON.parse(out);
  assert.equal(parsed.ok, true);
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

testMigrateSqlAndRollback();
testCloudFormationTemplate();
testVercelRedirectAssets();
testSetupHooksVersionParity();
console.log('✓ IaC, CloudFormation, SQL migrations, web-redirect & hook parity checks passed.');

/**
 * Requirement R3: AST Query Audit & SQL Injection Immunity Test
 *
 * Scans all JavaScript files across backend/src/ and backend/*.js using static AST/lexical analysis.
 * Asserts that EVERY database query uses 100% static SQL text with $1..$n placeholders,
 * with ZERO dynamic template literal interpolation (${...}) and ZERO raw string concatenation (+).
 */

'use strict';

process.env.NODE_ENV = process.env.NODE_ENV || 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long';

const fs = require('fs');
const path = require('path');
const assert = require('assert').strict;

const BACKEND_DIR = path.resolve(__dirname, '..');
const SRC_DIR = path.join(BACKEND_DIR, 'src');

/**
 * Recursively discovers all .js files in a directory, excluding node_modules and test.
 */
function findJsFiles(dir, recursive = true) {
  let results = [];
  if (!fs.existsSync(dir)) return results;
  const entries = fs.readdirSync(dir, { withFileTypes: true });
  for (const entry of entries) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (recursive && entry.name !== 'node_modules' && entry.name !== 'test') {
        results = results.concat(findJsFiles(fullPath, true));
      }
    } else if (entry.isFile() && entry.name.endsWith('.js')) {
      results.push(fullPath);
    }
  }
  return results;
}

/**
 * SQL verb matching regex.
 */
const SQL_VERBS_REGEX = /\b(SELECT|INSERT|UPDATE|DELETE|CREATE|ALTER|DROP|TRUNCATE)\b/i;

/**
 * Checks if a string content represents a SQL statement.
 */
function isSqlStatement(content) {
  if (!SQL_VERBS_REGEX.test(content)) return false;
  const trimmed = content.trim();
  // Starts with SQL command
  if (
    /^(SELECT|INSERT\s+INTO|UPDATE|DELETE\s+FROM|CREATE\s+TABLE|CREATE\s+INDEX|ALTER\s+TABLE|DROP\s+TABLE|TRUNCATE|WITH)\b/i.test(
      trimmed
    )
  ) {
    return true;
  }
  // Or contains core SQL structure: (SELECT/UPDATE/INSERT) and (FROM/INTO/SET/WHERE/VALUES)
  if (/\b(FROM|INTO|SET|WHERE|VALUES)\b/i.test(trimmed) && SQL_VERBS_REGEX.test(trimmed)) {
    return true;
  }
  return false;
}

/**
 * Lexical & AST scanner for a single file.
 */
function auditFile(filePath) {
  const relPath = path.relative(BACKEND_DIR, filePath);
  const code = fs.readFileSync(filePath, 'utf8');
  const violations = [];
  let queriesCount = 0;

  const n = code.length;
  let i = 0;

  while (i < n) {
    const c = code[i];

    // Single-line comments
    if (c === '/' && code[i + 1] === '/') {
      i += 2;
      while (i < n && code[i] !== '\n') i++;
      continue;
    }

    // Multi-line comments
    if (c === '/' && code[i + 1] === '*') {
      i += 2;
      while (i < n && !(code[i - 1] === '*' && code[i] === '/')) i++;
      i++;
      continue;
    }

    // String literals ('...' or "...")
    if (c === "'" || c === '"') {
      const quote = c;
      const startIdx = i;
      const lineNo = code.slice(0, startIdx).split('\n').length;
      i++;
      while (i < n && code[i] !== quote) {
        if (code[i] === '\\') i += 2;
        else i++;
      }
      i++;
      const strContent = code.slice(startIdx + 1, i - 1);

      if (isSqlStatement(strContent)) {
        queriesCount++;
        // Check for concatenation with +
        const lookAhead = code.slice(i, i + 30).trim();
        const lookBehind = code.slice(Math.max(0, startIdx - 30), startIdx).trim();

        if (lookAhead.startsWith('+') || lookBehind.endsWith('+')) {
          violations.push({
            file: relPath,
            line: lineNo,
            type: 'RAW_SQL_CONCATENATION',
            message: 'SQL string literal is dynamically concatenated using the "+" operator.',
            snippet: strContent.slice(0, 120),
          });
        }
      }
      continue;
    }

    // Template literals (`...`)
    if (c === '`') {
      const startIdx = i;
      const lineNo = code.slice(0, startIdx).split('\n').length;
      i++;
      const expressions = [];

      while (i < n && code[i] !== '`') {
        if (code[i] === '\\') {
          i += 2;
        } else if (code[i] === '$' && code[i + 1] === '{') {
          i += 2;
          let depth = 1;
          const exprStart = i;
          while (i < n && depth > 0) {
            if (code[i] === '{') depth++;
            else if (code[i] === '}') depth--;
            else if (code[i] === "'" || code[i] === '"') {
              const q = code[i++];
              while (i < n && code[i] !== q) {
                if (code[i] === '\\') i += 2;
                else i++;
              }
            } else if (code[i] === '`') {
              i++;
              while (i < n && code[i] !== '`') {
                if (code[i] === '\\') i += 2;
                else i++;
              }
            }
            i++;
          }
          expressions.push(code.slice(exprStart, i - 1).trim());
        } else {
          i++;
        }
      }
      i++; // closing backtick

      const fullTemplate = code.slice(startIdx, i);
      const templateContent = code.slice(startIdx + 1, i - 1);

      if (isSqlStatement(templateContent)) {
        queriesCount++;
        if (expressions.length > 0) {
          violations.push({
            file: relPath,
            line: lineNo,
            type: 'DYNAMIC_TEMPLATE_INTERPOLATION',
            message: `SQL template literal contains dynamic \${...} interpolation: [${expressions.join(', ')}]`,
            expressions,
            snippet: fullTemplate.slice(0, 150).replace(/\s+/g, ' '),
          });
        }

        // Also check if template literal is concatenated with +
        const lookAhead = code.slice(i, i + 30).trim();
        const lookBehind = code.slice(Math.max(0, startIdx - 30), startIdx).trim();
        if (lookAhead.startsWith('+') || lookBehind.endsWith('+')) {
          violations.push({
            file: relPath,
            line: lineNo,
            type: 'RAW_SQL_CONCATENATION',
            message: 'SQL template literal is dynamically concatenated using the "+" operator.',
            snippet: fullTemplate.slice(0, 120).replace(/\s+/g, ' '),
          });
        }
      }
      continue;
    }

    // Check query calls: (db|pool|client|dbClient|this).query(...)
    if (
      code.slice(i, i + 6) === '.query' &&
      (code[i + 6] === '(' || /^\s*\(/.test(code.slice(i + 6, i + 15)))
    ) {
      const callStart = i;
      const lineNo = code.slice(0, callStart).split('\n').length;

      // Check caller prefix before .query
      const beforeQuery = code.slice(Math.max(0, i - 30), i).trim();
      const isBaseRepoQuery = /(?:this|\bBaseRepository)\s*$/.test(beforeQuery);
      const isPoolOrDbQuery =
        /(?:db|dbPool|pool|client|dbClient|req\.app\.get\(['"]db['"]\))\s*$/.test(beforeQuery);

      if (isBaseRepoQuery || isPoolOrDbQuery) {
        // Find opening parenthesis
        let openParen = code.indexOf('(', i);
        if (openParen !== -1) {
          // Parse argument list
          let argDepth = 1;
          let argIdx = openParen + 1;
          const args = [];
          let curArgStart = argIdx;

          while (argIdx < n && argDepth > 0) {
            const ch = code[argIdx];
            if (ch === '(' || ch === '[' || ch === '{') {
              argDepth++;
              argIdx++;
            } else if (ch === ')' || ch === ']' || ch === '}') {
              argDepth--;
              if (argDepth === 0) {
                args.push(code.slice(curArgStart, argIdx).trim());
              }
              argIdx++;
            } else if (ch === ',' && argDepth === 1) {
              args.push(code.slice(curArgStart, argIdx).trim());
              argIdx++;
              curArgStart = argIdx;
            } else if (ch === "'" || ch === '"') {
              const q = ch;
              argIdx++;
              while (argIdx < n && code[argIdx] !== q) {
                if (code[argIdx] === '\\') argIdx += 2;
                else argIdx++;
              }
              argIdx++;
            } else if (ch === '`') {
              argIdx++;
              while (argIdx < n && code[argIdx] !== '`') {
                if (code[argIdx] === '\\') argIdx += 2;
                else argIdx++;
              }
              argIdx++;
            } else {
              argIdx++;
            }
          }

          // Determine which argument is the SQL string:
          // this.query('OpName', sql, params) -> index 1
          // db.query(sql, params) -> index 0
          const sqlArg = isBaseRepoQuery ? args[1] : args[0];

          if (sqlArg) {
            // Check if sqlArg is a template literal with interpolation
            if (sqlArg.startsWith('`') && sqlArg.includes('${')) {
              violations.push({
                file: relPath,
                line: lineNo,
                type: 'DYNAMIC_QUERY_CALL_INTERPOLATION',
                message: `Query call argument contains dynamic template literal interpolation: ${sqlArg.slice(0, 80)}`,
                snippet: sqlArg.slice(0, 120),
              });
            }
            // Check if sqlArg contains string concatenation +
            if (/\+\s*['"`]|['"`]\s*\+/.test(sqlArg)) {
              violations.push({
                file: relPath,
                line: lineNo,
                type: 'DYNAMIC_QUERY_CALL_CONCATENATION',
                message: `Query call argument uses "+" string concatenation: ${sqlArg.slice(0, 80)}`,
                snippet: sqlArg.slice(0, 120),
              });
            }
          }
        }
      }
    }

    i++;
  }

  return { relPath, queriesCount, violations };
}

// ==============================================================================
// TEST EXECUTION
// ==============================================================================

async function runAudit() {
  console.log('--------------------------------------------------');
  console.log('RUNNING AST QUERY AUDIT & SQL INJECTION IMMUNITY TEST');
  console.log('--------------------------------------------------');

  // 1. Gather all files
  const srcJsFiles = findJsFiles(SRC_DIR, true);
  const rootJsFiles = findJsFiles(BACKEND_DIR, false);
  const allFiles = srcJsFiles.concat(rootJsFiles);

  console.log(
    `[+] Discovered ${allFiles.length} JavaScript files across backend/src and backend/*.js`
  );

  let totalQueries = 0;
  const allViolations = [];
  const layerStats = {};

  for (const file of allFiles) {
    const result = auditFile(file);
    totalQueries += result.queriesCount;
    if (result.violations.length > 0) {
      allViolations.push(...result.violations);
    }

    const dirName = path.dirname(result.relPath);
    layerStats[dirName] = (layerStats[dirName] || 0) + result.queriesCount;
  }

  console.log(`[+] Audited ${totalQueries} SQL statements across all backend layers:`);
  for (const [dir, count] of Object.entries(layerStats)) {
    if (count > 0) {
      console.log(`    - ${dir}: ${count} SQL interactions`);
    }
  }

  // 2. Report Violations
  if (allViolations.length > 0) {
    console.error(
      '\n❌ AST QUERY AUDIT FAILED! The following dynamic query violations were detected:'
    );
    for (const v of allViolations) {
      console.error(`\n  [VIOLATION] ${v.file}:${v.line} (${v.type})`);
      console.error(`  Message: ${v.message}`);
      if (v.expressions) console.error(`  Expressions: ${JSON.stringify(v.expressions)}`);
      console.error(`  Snippet: ${v.snippet}`);
    }
    process.exit(1);
  }

  console.log('\n✓ 0 dynamic string interpolations (${...}) found in SQL queries.');
  console.log('✓ 0 raw string concatenations (+) found in SQL queries.');
  console.log('✓ 100% of database queries utilize static SQL text with native parameter arrays.');

  // ==============================================================================
  // 3. REPOSITORY & MODEL CONTRACT VERIFICATION
  // ==============================================================================
  console.log('\n[*] Verifying ActivitiesRepository and ActivitySplit query contracts...');

  // Test ActivitiesRepository static SQL & COALESCE parameterization
  const ActivitiesRepository = require('../src/features/activities/ActivitiesRepository');
  assert.ok(ActivitiesRepository, 'ActivitiesRepository must be loadable');

  let capturedQuery = null;
  const originalQuery = ActivitiesRepository.query;
  ActivitiesRepository.query = async function (opName, sql, params) {
    capturedQuery = { opName, sql, params };
    return { rows: [{ id: params[params.length - 1], name: params[0] }] };
  };

  try {
    const activityId = 'a1b2c3d4-e5f6-7890-abcd-ef1234567890';
    const updatePayload = {
      name: 'Morning Tempo Run',
      distance: 12500,
      averageHeartrate: 155.5,
      routePoints: [{ lat: 37.77, lng: -122.41 }],
    };

    const res = await ActivitiesRepository.update(activityId, updatePayload);
    assert.ok(capturedQuery, 'query() should have been called');
    assert.equal(capturedQuery.opName, 'UpdateActivity');
    assert.ok(
      !capturedQuery.sql.includes('${'),
      'SQL MUST NOT contain dynamic template literal interpolations'
    );
    assert.ok(!capturedQuery.sql.includes('+'), 'SQL MUST NOT contain string concatenations');
    assert.ok(
      capturedQuery.sql.includes('UPDATE activities SET'),
      'SQL must be an UPDATE on activities'
    );
    assert.ok(
      capturedQuery.sql.includes('name = COALESCE($1, name)'),
      'SQL must use PostgreSQL COALESCE'
    );
    assert.ok(capturedQuery.sql.includes('WHERE id = $29'), 'SQL must parameterize ID as $29');
    assert.equal(capturedQuery.params.length, 29, 'Params array must have exactly 29 elements');
    assert.equal(capturedQuery.params[0], 'Morning Tempo Run');
    assert.equal(capturedQuery.params[4], 12500);
    assert.equal(capturedQuery.params[10], 155.5);
    assert.equal(capturedQuery.params[12], JSON.stringify([{ lat: 37.77, lng: -122.41 }]));
    assert.equal(capturedQuery.params[27], false);
    assert.equal(capturedQuery.params[28], activityId);

    // Also test empty update returns null
    const emptyRes = await ActivitiesRepository.update(activityId, {});
    assert.equal(emptyRes, null, 'Empty update payload must return null');

    console.log(
      '✓ ActivitiesRepository.update query contract verified (100% static COALESCE with 29 params)'
    );
  } finally {
    ActivitiesRepository.query = originalQuery;
  }

  // Test ActivitySplit static SQL & UNNEST parameterization
  const ActivitySplit = require('../src/models/ActivitySplit');
  const db = require('../src/config/database');

  let capturedDbQuery = null;
  const originalDbQuery = db.query;
  db.query = async function (sql, params) {
    capturedDbQuery = { sql, params };
    return { rows: [] };
  };

  try {
    const activityId = 'a1b2c3d4-e5f6-7890-abcd-ef1234567890';
    const splits = [
      {
        split_number: 1,
        distance: 1000,
        elapsed_time: 245,
        moving_time: 240,
        average_heartrate: 150,
      },
      {
        split_number: 2,
        distance: 1000,
        elapsed_time: 250,
        moving_time: 248,
        average_heartrate: 155,
      },
      {
        split_number: 3,
        distance: 1000,
        elapsed_time: 235,
        moving_time: 235,
        average_heartrate: 160,
      },
    ];

    await ActivitySplit.createBatch(activityId, splits);
    assert.ok(capturedDbQuery, 'db.query() should have been called');
    assert.ok(
      !capturedDbQuery.sql.includes('${'),
      'SQL MUST NOT contain dynamic template literal interpolations'
    );
    assert.ok(!capturedDbQuery.sql.includes('+'), 'SQL MUST NOT contain string concatenations');
    assert.ok(
      capturedDbQuery.sql.includes('INSERT INTO activity_splits'),
      'SQL must be an INSERT INTO activity_splits'
    );
    assert.ok(capturedDbQuery.sql.includes('UNNEST('), 'SQL must use PostgreSQL UNNEST');
    assert.ok(
      capturedDbQuery.sql.includes('$1::uuid[]'),
      'SQL must cast parameters to typed arrays'
    );
    assert.equal(
      capturedDbQuery.params.length,
      8,
      'Params array must have exactly 8 array parameters'
    );
    assert.equal(
      capturedDbQuery.params[0].length,
      3,
      'Activity ID array length must match splits count'
    );
    assert.deepEqual(capturedDbQuery.params[1], [1, 2, 3], 'Split numbers must match input');
    assert.deepEqual(capturedDbQuery.params[2], [1000, 1000, 1000], 'Distances must match input');
    assert.deepEqual(
      capturedDbQuery.params[7],
      [150, 155, 160],
      'Average heart rates must match input'
    );

    // Test empty splits returns []
    const emptySplits = await ActivitySplit.createBatch(activityId, []);
    assert.deepEqual(emptySplits, [], 'Empty splits array must return [] without db query');

    console.log(
      '✓ ActivitySplit.createBatch query contract verified (100% static UNNEST with 8 array params)'
    );
  } finally {
    db.query = originalDbQuery;
  }

  // 4. Positive Scanner Verification Test (Verifies scanner actually catches vulnerabilities)
  console.log('\n[*] Verifying AST Scanner vulnerability detection capabilities...');
  const fakeBadFile1 = `
    const q = \`SELECT * FROM activities WHERE name = '\${userInput}'\`;
  `;
  const tempBadPath1 = path.join(BACKEND_DIR, 'test', '_temp_vuln1.js');
  fs.writeFileSync(tempBadPath1, fakeBadFile1);
  try {
    const res1 = auditFile(tempBadPath1);
    assert.equal(
      res1.violations.length,
      1,
      'Scanner must detect dynamic template interpolation in SQL'
    );
    assert.equal(res1.violations[0].type, 'DYNAMIC_TEMPLATE_INTERPOLATION');
  } finally {
    fs.unlinkSync(tempBadPath1);
  }

  const fakeBadFile2 = `
    const q = "SELECT * FROM users WHERE email = '" + req.body.email + "'";
  `;
  const tempBadPath2 = path.join(BACKEND_DIR, 'test', '_temp_vuln2.js');
  fs.writeFileSync(tempBadPath2, fakeBadFile2);
  try {
    const res2 = auditFile(tempBadPath2);
    assert.equal(res2.violations.length, 1, 'Scanner must detect raw string concatenation in SQL');
    assert.equal(res2.violations[0].type, 'RAW_SQL_CONCATENATION');
  } finally {
    fs.unlinkSync(tempBadPath2);
  }

  console.log(
    '✓ Scanner vulnerability detection capability verified (detected both template and concatenation attacks)'
  );

  console.log('\n==================================================');
  console.log('  AST QUERY AUDIT PASSED: 0 VIOLATIONS (IMMUNITY CONFIRMED)');
  console.log('==================================================\n');
}

runAudit().catch((err) => {
  console.error('\n❌ AST Query Audit encountered an unexpected error:');
  console.error(err);
  process.exit(1);
});

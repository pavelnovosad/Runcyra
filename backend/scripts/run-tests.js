#!/usr/bin/env node
'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');

const backendRoot = path.resolve(__dirname, '..');
const testDir = path.join(backendRoot, 'test');
const securityOnly = process.argv.includes('--security-only');
const includeIntegration =
  process.argv.includes('--integration') || process.env.RUN_INTEGRATION_TESTS === '1';
const enableCoverage = process.argv.includes('--coverage') || process.env.BACKEND_COVERAGE === '1';

function readArgValue(flag) {
  const eqPrefix = `${flag}=`;
  for (let i = 0; i < process.argv.length; i++) {
    const arg = process.argv[i];
    if (arg.startsWith(eqPrefix)) {
      return arg.slice(eqPrefix.length);
    }
    if (arg === flag && i + 1 < process.argv.length) {
      return process.argv[i + 1];
    }
  }
  return '';
}

const junitOutputPath = readArgValue('--junit') || process.env.JUNIT_OUTPUT_PATH || '';
const minCoverage = Number.parseFloat(process.env.BACKEND_MIN_COVERAGE || '30.0');

const discoveredSuites = fs
  .readdirSync(testDir)
  .filter((name) => name.endsWith('.test.js'))
  .sort((a, b) => a.localeCompare(b));

if (discoveredSuites.length === 0) {
  console.error('ERROR: No *.test.js suites discovered in backend/test.');
  process.exit(1);
}

function escapeXml(value) {
  return String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function writeJunitXml(outputPath, results) {
  if (!outputPath) return;
  const resolved = path.resolve(backendRoot, outputPath);
  fs.mkdirSync(path.dirname(resolved), { recursive: true });
  const totalTests = results.length;
  const totalFailures = results.filter((r) => !r.passed).length;
  const totalTime = results.reduce((sum, r) => sum + r.durationSec, 0);
  const casesXml = results
    .map((r) => {
      const attrs = `classname="backend.test" name="${escapeXml(r.name)}" time="${r.durationSec.toFixed(3)}"`;
      if (r.passed) {
        return `    <testcase ${attrs} />`;
      }
      const msg = escapeXml(r.errorMessage || `Exited with status ${r.exitCode}`);
      return `    <testcase ${attrs}>\n      <failure message="${msg}" />\n    </testcase>`;
    })
    .join('\n');
  const xml = [
    '<?xml version="1.0" encoding="UTF-8"?>',
    `<testsuites tests="${totalTests}" failures="${totalFailures}" errors="0" time="${totalTime.toFixed(3)}">`,
    `  <testsuite name="runcyra-backend" tests="${totalTests}" failures="${totalFailures}" errors="0" time="${totalTime.toFixed(3)}">`,
    casesXml,
    '  </testsuite>',
    '</testsuites>',
    '',
  ].join('\n');
  fs.writeFileSync(resolved, xml, 'utf8');
}

function walkJsFiles(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walkJsFiles(full, out);
    } else if (entry.isFile() && entry.name.endsWith('.js')) {
      out.push(fs.realpathSync(full));
    }
  }
  return out;
}

function collectExecutableLineInfo(filePath) {
  const buf = fs.readFileSync(filePath);
  const text = buf.toString('utf8');
  const rawLines = text.split('\n');
  const lineOffsets = [];
  let offset = 0;
  let inBlockComment = false;
  for (let i = 0; i < rawLines.length; i++) {
    const byteLen = Buffer.byteLength(rawLines[i], 'utf8');
    const start = offset;
    const end = offset + byteLen;
    offset = end + 1;
    const trimmed = rawLines[i].trim();
    let executable = false;
    if (inBlockComment) {
      if (trimmed.includes('*/')) {
        inBlockComment = false;
      }
    } else if (trimmed.startsWith('/*')) {
      if (!trimmed.includes('*/')) {
        inBlockComment = true;
      }
    } else if (
      trimmed &&
      !trimmed.startsWith('//') &&
      trimmed !== '{' &&
      trimmed !== '}' &&
      trimmed !== '};' &&
      trimmed !== '});' &&
      trimmed !== "'use strict';"
    ) {
      executable = true;
    }
    lineOffsets.push({ lineIndex: i, start, end, executable });
  }
  return { totalBytes: buf.length, lineOffsets };
}

function aggregateV8Coverage(covDir) {
  const srcRoot = fs.realpathSync(path.join(backendRoot, 'src'));
  const sourceFiles = walkJsFiles(srcRoot).sort((a, b) => a.localeCompare(b));
  const metaByFile = new Map();
  const coveredLinesByFile = new Map();

  for (const filePath of sourceFiles) {
    metaByFile.set(filePath, collectExecutableLineInfo(filePath));
    coveredLinesByFile.set(filePath, new Set());
  }

  const jsonFiles = fs.readdirSync(covDir).filter((name) => name.endsWith('.json'));
  for (const jf of jsonFiles) {
    const report = JSON.parse(fs.readFileSync(path.join(covDir, jf), 'utf8'));
    for (const script of report.result || []) {
      const url = script.url || '';
      if (!url.startsWith('file://')) continue;
      let resolvedPath;
      try {
        resolvedPath = fs.realpathSync(decodeURIComponent(new URL(url).pathname));
      } catch {
        continue;
      }
      const meta = metaByFile.get(resolvedPath);
      if (!meta) continue;

      const flatRanges = [];
      for (const fn of script.functions || []) {
        for (const rng of fn.ranges || []) {
          flatRanges.push({
            startOffset: rng.startOffset,
            endOffset: rng.endOffset,
            count: rng.count,
            span: rng.endOffset - rng.startOffset,
          });
        }
      }
      // Apply outer ranges first and inner ranges last so inner count=0 ranges
      // override outer wrapper ranges instead of inflating module coverage.
      flatRanges.sort((a, b) => b.span - a.span || a.startOffset - b.startOffset);

      const lineCounts = new Map();
      for (const rng of flatRanges) {
        const s = Math.max(0, rng.startOffset);
        const e = Math.min(meta.totalBytes, rng.endOffset);
        if (e <= s) continue;
        for (const line of meta.lineOffsets) {
          if (!line.executable) continue;
          if (line.end > s && line.start < e) {
            lineCounts.set(line.lineIndex, rng.count);
          }
        }
      }

      const fileCovered = coveredLinesByFile.get(resolvedPath);
      for (const [lineIdx, count] of lineCounts.entries()) {
        if (count > 0) {
          fileCovered.add(lineIdx);
        }
      }
    }
  }

  let totalLines = 0;
  let coveredLines = 0;
  const perFile = {};
  for (const filePath of sourceFiles) {
    const meta = metaByFile.get(filePath);
    const execLines = meta.lineOffsets.filter((l) => l.executable).length;
    const hitLines = coveredLinesByFile.get(filePath).size;
    totalLines += execLines;
    coveredLines += hitLines;
    perFile[path.relative(backendRoot, filePath)] = {
      coveredLines: hitLines,
      totalLines: execLines,
      pct: execLines ? Number(((hitLines / execLines) * 100).toFixed(2)) : 100,
    };
  }

  const pct = totalLines ? Number(((coveredLines / totalLines) * 100).toFixed(2)) : 0;
  return { coveredLines, totalLines, pct, fileCount: sourceFiles.length, perFile };
}

let covDir = null;
const results = [];

try {
  if (enableCoverage) {
    covDir = fs.mkdtempSync(path.join(os.tmpdir(), 'runcyra-v8cov-'));
  }

  const env = {
    ...process.env,
    NODE_ENV: process.env.NODE_ENV || 'test',
    JWT_SECRET: process.env.JWT_SECRET || 'ci-test-secret-at-least-32-characters-long',
  };
  if (covDir) {
    env.NODE_V8_COVERAGE = covDir;
  }

  const runSuite = (args) => {
    const suiteLabel = args.join(' ');
    console.log(`\n==> Running: node ${suiteLabel}`);
    const startMs = Date.now();
    const res = spawnSync(process.execPath, args, {
      cwd: backendRoot,
      env,
      stdio: 'inherit',
      timeout: 120000,
    });
    const durationSec = Math.max(0, (Date.now() - startMs) / 1000);
    if (res.error) {
      results.push({
        name: suiteLabel,
        durationSec,
        passed: false,
        exitCode: 1,
        errorMessage: res.error.message,
      });
      writeJunitXml(junitOutputPath, results);
      console.error(`ERROR: Failed to launch ${suiteLabel}:`, res.error.message);
      process.exit(1);
    }
    if (res.signal) {
      results.push({
        name: suiteLabel,
        durationSec,
        passed: false,
        exitCode: 1,
        errorMessage: `Terminated by signal ${res.signal}`,
      });
      writeJunitXml(junitOutputPath, results);
      console.error(`ERROR: ${suiteLabel} terminated by signal ${res.signal}`);
      process.exit(1);
    }
    if (res.status !== 0) {
      results.push({
        name: suiteLabel,
        durationSec,
        passed: false,
        exitCode: res.status || 1,
        errorMessage: `Exited with status ${res.status || 1}`,
      });
      writeJunitXml(junitOutputPath, results);
      process.exit(res.status || 1);
    }
    results.push({
      name: suiteLabel,
      durationSec,
      passed: true,
      exitCode: 0,
    });
  };

  for (const suite of discoveredSuites) {
    runSuite([path.join('test', suite)]);
  }

  if (!securityOnly) {
    runSuite([path.join('test', 'test.js'), '--unit']);
    if (includeIntegration) {
      runSuite([path.join('test', 'test.js'), '--integration']);
    }
  }

  writeJunitXml(junitOutputPath, results);

  if (enableCoverage && covDir) {
    const summary = aggregateV8Coverage(covDir);
    const outDir = path.join(backendRoot, 'coverage');
    fs.mkdirSync(outDir, { recursive: true });
    fs.writeFileSync(path.join(outDir, 'summary.json'), JSON.stringify(summary, null, 2), 'utf8');
    console.log(
      `\nBackend V8 line coverage: ${summary.coveredLines}/${summary.totalLines} (${summary.pct.toFixed(2)}%) across ${summary.fileCount} src files`
    );
    if (summary.pct < minCoverage) {
      console.error(
        `ERROR: Backend V8 line coverage ${summary.pct.toFixed(2)}% is below floor ${minCoverage.toFixed(2)}%`
      );
      process.exit(1);
    }
  }

  console.log(
    `\n✓ All ${discoveredSuites.length} discovered *.test.js suites${securityOnly ? '' : ' + core test.js'} passed.`
  );
} finally {
  if (covDir) {
    fs.rmSync(covDir, { recursive: true, force: true });
  }
}

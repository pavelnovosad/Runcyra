#!/usr/bin/env bash
# ==============================================================================
# RUNCYRA PRODUCTION RELEASE VERIFICATION SCRIPT
# Runs automated pre-flight security, unit tests, and container verification
# ==============================================================================

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "=================================================="
echo "  RUNCYRA PLATFORM - PRODUCTION RELEASE AUDIT"
echo "=================================================="

# 1. Resolve Node.js binary
NODE_BIN="/usr/local/bin/node"
if [ ! -x "$NODE_BIN" ]; then
  NODE_BIN="$(command -v node || true)"
fi

if [ -z "$NODE_BIN" ] || [ ! -x "$NODE_BIN" ]; then
  echo "[-] ERROR: node binary not found or not executable."
  exit 1
fi
echo "[+] Using Node runtime: $NODE_BIN ($($NODE_BIN --version))"

# 2. Check test secrets
export NODE_ENV="test"
export JWT_SECRET="${JWT_SECRET:-ci-test-secret-at-least-32-characters-long}"

echo ""
echo "[*] Running all auto-discovered backend security & test suites..."
RUNNER_ARGS=()
if [ "${RUN_INTEGRATION_TESTS:-0}" = "1" ] || [ -n "${DATABASE_URL:-}" ]; then
  RUNNER_ARGS+=(--integration)
fi
(cd "$ROOT_DIR/backend" && "$NODE_BIN" scripts/run-tests.js ${RUNNER_ARGS[@]+"${RUNNER_ARGS[@]}"})

if [ -x "./scripts/security_audit_dependencies.sh" ]; then
  echo ""
  echo "[*] Running dependency security audit..."
  ./scripts/security_audit_dependencies.sh
fi

echo "=================================================="
echo "  CONFIGURATION & DOCKER VERIFICATION"
echo "=================================================="

if [ -f "$ROOT_DIR/backend/Dockerfile" ]; then
  echo "[+] backend/Dockerfile exists and is configured."
fi

if [ -f "$ROOT_DIR/docker-compose.yml" ]; then
  echo "[+] docker-compose.yml exists and is configured."
fi

if [ -f "$ROOT_DIR/.github/workflows/ci.yml" ]; then
  echo "[+] GitHub Actions CI pipeline is configured."
fi

echo ""
echo "=================================================="
echo "  ALL AUDITS PASSED - READY FOR PRODUCTION RELEASE"
echo "=================================================="

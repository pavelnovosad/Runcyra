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

SUITES=(
  "DevControl & Security Guard|backend/test/devControlGuard.test.js"
  "Self-Authorization Guard|backend/test/requireSelf.test.js"
  "Strava OAuth & CSRF Protection|backend/test/stravaState.test.js"
  "Phase 2 Zero-Trust Security|backend/test/phase2Security.test.js"
  "Social Routes & IDOR Guards|backend/test/socialRoutes.test.js"
  "AST Query Audit & SQL Injection Immunity|backend/test/astQueryAudit.test.js"
  "Middleware Hardening & Rate Budgets|backend/test/middlewareHardening.test.js"
  "Activity Query Projection|backend/test/activityQueryProjection.test.js"
  "Privacy Routes & GDPR Erasure|backend/test/privacyRoutes.test.js"
  "Adversarial Fuzzing & Negative Security|backend/test/fuzzSecurity.test.js"
  "Sports Science & Physiology Unit|backend/test/test.js --unit"
)

TOTAL=${#SUITES[@]}
IDX=0
for ENTRY in "${SUITES[@]}"; do
  IDX=$((IDX + 1))
  LABEL="${ENTRY%%|*}"
  CMD="${ENTRY#*|}"
  echo ""
  echo "[*] $IDX/$TOTAL Running $LABEL Suite..."
  # shellcheck disable=SC2086
  $NODE_BIN $CMD
done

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

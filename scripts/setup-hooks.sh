#!/usr/bin/env bash
set -euo pipefail

# Configure local Git hooks and check tool version parity against GitHub Actions CI.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

STRICT_PARITY="${STRICT_HOOKS:-0}"
for arg in "$@"; do
  if [ "$arg" = "--strict" ]; then
    STRICT_PARITY=1
  fi
done

git config core.hooksPath .githooks
if [ -f .githooks/pre-commit ]; then
  chmod +x .githooks/pre-commit
fi

echo "[setup-hooks] Configured core.hooksPath=.githooks"
echo "[setup-hooks] Local binary & CI version parity check:"

MISSING_OR_DRIFT=0

read_tool_version() {
  local tool="$1"
  case "$tool" in
    node) node --version ;;
    flutter) flutter --version ;;
    dart) dart --version ;;
    python3) python3 --version ;;
    ruff) ruff --version ;;
    terraform) terraform version ;;
    gitleaks) gitleaks version ;;
    shellcheck) shellcheck --version ;;
    dotnet) dotnet --version ;;
    *) return 0 ;;
  esac
}

check_tool() {
  local tool="$1"
  local expected="$2"

  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "  [MISSING] $tool (CI target: ${expected:-any})"
    MISSING_OR_DRIFT=1
    return
  fi

  if [ -z "$expected" ]; then
    echo "  [OK]      $tool ($(command -v "$tool"))"
    return
  fi

  local actual=""
  actual="$(read_tool_version "$tool" 2>/dev/null | head -n 1 || true)"
  if echo "$actual" | grep -Fq "$expected"; then
    echo "  [OK]      $tool ($actual)"
  else
    echo "  [DRIFT]   $tool ($actual; CI expects $expected)"
    MISSING_OR_DRIFT=1
  fi
}

check_tool "node" "v22."
check_tool "flutter" "3.41.6"
check_tool "dart" ""
check_tool "python3" ""
check_tool "ruff" "0.9.10"
check_tool "terraform" "1.11.4"
check_tool "gitleaks" "8.24.2"
check_tool "shellcheck" ""
check_tool "dotnet" "10.0."

if [ "$STRICT_PARITY" = "1" ] && [ "$MISSING_OR_DRIFT" -ne 0 ]; then
  echo "[setup-hooks] ERROR: Missing tools or CI version drift detected (--strict)." >&2
  exit 1
fi

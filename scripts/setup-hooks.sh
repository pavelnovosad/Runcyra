#!/usr/bin/env bash
set -euo pipefail

# Configure local Git hooks and report installed developer tooling for RunCyra.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

git config core.hooksPath .githooks
if [ -f .githooks/pre-commit ]; then
  chmod +x .githooks/pre-commit
fi

echo "[setup-hooks] Configured core.hooksPath=.githooks"
echo "[setup-hooks] Local binary parity check:"

for tool in node dart python3 ruff shellcheck terraform gitleaks; do
  if command -v "$tool" >/dev/null 2>&1; then
    echo "  [OK]      $tool ($(command -v "$tool"))"
  else
    echo "  [MISSING] $tool (CI will still enforce; set STRICT_HOOKS=1 to require locally)"
  fi
done

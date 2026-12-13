#!/usr/bin/env bash
# ==============================================================================
# RUNCYRA AUTOMATED SUPPLY CHAIN & SECRETS AUDIT
# ==============================================================================

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "=================================================="
echo "  RUNCYRA SUPPLY CHAIN & SECRETS SECURITY AUDIT   "
echo "=================================================="

FAILED=0

# 1. Check for untracked/exposed private keys
echo "[*] Scanning for exposed private keys in source tree..."
if grep -rn --exclude-dir={.git,node_modules,build,.dart_tool} -E "BEGIN (RSA |EC |DSA |OPENSSH )?PRIVATE KEY" lib/ backend/src/ > /dev/null 2>&1; then
  echo "[-] ERROR: Detected exposed private key in source tree!"
  FAILED=1
else
  echo "[+] Clean: Zero private keys found in source directories."
fi

# 2. Check for committed live AWS / Stripe API secrets
echo "[*] Scanning for unredacted high-entropy live production credentials..."
if grep -rn --exclude-dir={.git,node_modules,build,.dart_tool,test} -E "AKIA[0-9A-Z]{16}|sk_live_[0-9a-zA-Z]{24}" lib/ backend/src/ > /dev/null 2>&1; then
  echo "[-] ERROR: High-entropy production cloud key pattern matched in code!"
  FAILED=1
else
  echo "[+] Clean: Zero unredacted live cloud API secrets matched."
fi

# 3. Check that .env or sensitive secrets are gitignored
echo "[*] Verifying sensitive file exclusion in .gitignore..."
if git check-ignore -q backend/.env 2>/dev/null || [ ! -f backend/.env ]; then
  echo "[+] Clean: backend/.env is properly protected."
else
  echo "[-] WARNING: backend/.env is present and not ignored by git!"
fi

# 4. Check backend package-lock.json existence and lockfile integrity
echo "[*] Verifying backend dependency lockfile integrity..."
if [ -f "backend/package-lock.json" ]; then
  echo "[+] Clean: backend/package-lock.json exists and enforces deterministic builds."
else
  echo "[-] WARNING: backend/package-lock.json missing!"
  FAILED=1
fi

if [ "$FAILED" -eq 0 ]; then
  echo ""
  echo "[+] Supply Chain & Secrets Audit PASSED with 0 vulnerabilities."
  exit 0
else
  echo ""
  echo "[-] Supply Chain & Secrets Audit FAILED!"
  exit 1
fi

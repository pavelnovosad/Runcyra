#!/usr/bin/env bash
# Generates fresh cryptographically random production secrets into a gitignored
# .env.rotated.local file and prints exact commands to apply them across
# AWS, Terraform, GitHub Secrets, and Flutter release builds.
set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
OUT_FILE="${1:-$REPO_ROOT/.env.rotated.local}"

gen_hex() {
  openssl rand -hex "$1"
}

JWT_SECRET=$(gen_hex 64)
HMAC_SECRET_KEY=$(gen_hex 32)
SESSION_SECRET=$(gen_hex 32)
GRPC_JWT_SECRET=$(gen_hex 32)
DEV_CONTROL_TOKEN=$(gen_hex 32)
STRAVA_WEBHOOK_VERIFY_TOKEN=$(gen_hex 24)
POSTGRES_PASSWORD=$(gen_hex 24)

umask 077
cat > "$OUT_FILE" << EOF
# Generated $(date -u +%Y-%m-%dT%H:%M:%SZ) — DO NOT COMMIT THIS FILE
NODE_ENV=production
JWT_SECRET=${JWT_SECRET}
HMAC_SECRET_KEY=${HMAC_SECRET_KEY}
SESSION_SECRET=${SESSION_SECRET}
GRPC_JWT_SECRET=${GRPC_JWT_SECRET}
DEV_CONTROL_TOKEN=${DEV_CONTROL_TOKEN}
STRAVA_WEBHOOK_VERIFY_TOKEN=${STRAVA_WEBHOOK_VERIFY_TOKEN}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD}
EOF

echo "✅ Generated rotated secrets at: $OUT_FILE (mode 0600)"
echo ""
echo "Next steps to complete rotation:"
echo "  1. Push new GitHub Actions secrets (gh secret set ...):"
echo "       gh secret set JWT_SECRET < <(grep '^JWT_SECRET=' '$OUT_FILE' | cut -d= -f2-)"
echo "       gh secret set HMAC_SECRET_KEY < <(grep '^HMAC_SECRET_KEY=' '$OUT_FILE' | cut -d= -f2-)"
echo "  2. Update Terraform tfvars (terraform.tfvars — gitignored):"
echo "       hmac_secret_key = \"<from .env.rotated.local>\""
echo "       session_secret  = \"<from .env.rotated.local>\""
echo "     Then run: cd infrastructure/aws-terraform && terraform apply"
echo "  3. Regenerate external third-party keys in provider dashboards:"
echo "       - Strava Client Secret & revoke dev OAuth tokens: https://www.strava.com/settings/api"
echo "       - Garmin Consumer Secret: Garmin Developer Portal"
echo "       - Mapy.com REST API Key: Mapy.com Developer Portal"
echo "  4. Pass rotated HMAC & Mapy keys to release Flutter builds via --dart-define."

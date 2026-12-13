#!/bin/bash
set -euo pipefail

NODE_BIN="/usr/local/bin/node"
if [ ! -x "$NODE_BIN" ]; then
  NODE_BIN="node"
fi

gen_key() {
  "$NODE_BIN" -e "process.stdout.write(require('crypto').randomBytes($1).toString('hex'))"
}

echo "======================================================"
echo "  Runcyra Production Cryptographic Key Generator     "
echo "======================================================"
echo

JWT_SECRET=$(gen_key 32)
HMAC_SECRET=$(gen_key 32)
DEV_CONTROL_TOKEN=$(gen_key 32)
GRPC_JWT_SECRET=$(gen_key 32)
WEBHOOK_TOKEN=$(gen_key 24)

cat << CONF
# Copy these values into your production environment or AWS Secrets Manager:

JWT_SECRET=${JWT_SECRET}
HMAC_SECRET_KEY=${HMAC_SECRET}
DEV_CONTROL_TOKEN=${DEV_CONTROL_TOKEN}
GRPC_JWT_SECRET=${GRPC_JWT_SECRET}
STRAVA_WEBHOOK_VERIFY_TOKEN=${WEBHOOK_TOKEN}

# Flutter build define for release app:
# flutter build apk --release --dart-define=HMAC_SECRET_KEY=${HMAC_SECRET}

# Terraform variables (terraform.tfvars):
# hmac_secret_key = "${HMAC_SECRET}"

CONF

echo "======================================================"
echo "Keys generated with 256-bit cryptographic entropy."
echo "Store securely and never commit production values to git."
echo "======================================================"

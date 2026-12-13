# ⚠️ SECURITY ACTION REQUIRED

This file documents legacy credentials that were removed from active code but existed in historical commits and **must be rotated before production deployment.**

---

## Credentials Requiring External Provider Rotation

| Credential | Status | Where to rotate |
|---|---|---|
| **RDS / PostgreSQL DB password** | Scrubbed from active files | Rotate in AWS RDS / console (`scripts/rotate_production_secrets.sh`) |
| **Strava OAuth Client Secret** | Scrubbed from active files | [strava.com/settings/api](https://www.strava.com/settings/api) → Regenerate |
| **Strava OAuth Access Token (dev seed)** | Scrubbed from active files | Strava → Settings → My Apps → Revoke access |
| **Strava OAuth Refresh Token (dev seed)** | Scrubbed from active files | Strava → Settings → My Apps → Revoke access |
| **Backend `JWT_SECRET`** | Scrubbed from active files | Generate fresh 64-byte hex (`scripts/rotate_production_secrets.sh`) |
| **AWS Lambda `HMAC_SECRET_KEY`** | Scrubbed from active files | Generate fresh 32-byte hex + pass via Terraform & `--dart-define` |
| **Strava Webhook Verify Token** | Scrubbed from active files | Generate fresh 24-byte hex in Backend & AWS Secrets Manager |
| **Garmin Consumer Secret** | Scrubbed from active files | Garmin Developer Portal → Regenerate Consumer Secret |
| **Mapy.com REST API Key** | Scrubbed from active files | Mapy.com Developer Portal → Regenerate & restrict origins |

---

## Step-by-Step Remediation

### 1. Generate Fresh Cryptographic Secrets & Rotate External Providers

```bash
# Writes gitignored .env.rotated.local with fresh 256-bit keys
bash scripts/rotate_production_secrets.sh
```

### 2. Optional: Purge Historical Blobs with `git-filter-repo`

Prepare a local gitignored replacements mapping `.secrets-replacements.local` (`<old_literal>==>REDACTED`) and run:

```bash
pip install git-filter-repo
bash scripts/clean_git_secrets.sh .secrets-replacements.local
git push origin --force --all --tags
```

### 3. Re-clone Downstream Working Copies

```bash
rm -rf <old-local-repo>
git clone <repo-url>
```

#!/usr/bin/env bash
# =============================================================================
# clean_git_secrets.sh
#
# Removes leaked secret files, legacy large directories, and optional local
# token replacement patterns from git history using git-filter-repo without
# embedding plaintext secrets inside the repository itself.
#
# Usage:
#   bash scripts/clean_git_secrets.sh [.secrets-replacements.local]
# =============================================================================

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
if [ -z "$REPO_ROOT" ]; then
  echo "❌ Not inside a git repository."
  exit 1
fi

cd "$REPO_ROOT"

if ! command -v git-filter-repo &>/dev/null; then
  echo "❌ git-filter-repo not found."
  echo "   Install with: pip install git-filter-repo"
  exit 1
fi

REPLACEMENTS_ARG="${1:-.secrets-replacements.local}"

echo "⚠️  This REWRITES git history."
echo "   Make a full backup first: cp -r . ../repo-backup"
echo ""
echo "   Press Ctrl+C to abort, or Enter to continue..."
read -r

# ─── Step 1: Remove secret-bearing files from history ─────────────────────────
FILES_TO_DELETE=(
  "backend/.env"
  "backend/.env.local"
  "backend/.env.production"
  "infrastructure/aws-terraform/terraform.tfstate"
  "infrastructure/aws-terraform/terraform.tfstate.backup"
)

DIRS_TO_DELETE=(
  "backend/node_modules/"
  "supabase/functions/"
)

echo "Step 1: Removing sensitive files from history..."
for f in "${FILES_TO_DELETE[@]}"; do
  if git log --all --oneline -- "$f" 2>/dev/null | grep -q .; then
    echo "  Removing: $f"
    git filter-repo --path "$f" --invert-paths --force
  fi
done

echo "Step 2: Removing legacy directories from history..."
for d in "${DIRS_TO_DELETE[@]}"; do
  if git log --all --oneline -- "$d" 2>/dev/null | grep -q .; then
    echo "  Removing directory: $d"
    git filter-repo --path "$d" --invert-paths --force
  fi
done

# ─── Step 3: Scrub operator-supplied local token replacements ─────────────────
if [ -f "$REPLACEMENTS_ARG" ]; then
  echo "Step 3: Applying local replacement rules from $REPLACEMENTS_ARG..."
  git filter-repo --replace-text "$REPLACEMENTS_ARG" --force
else
  echo "Step 3: Skipping text replacement (no $REPLACEMENTS_ARG file supplied)."
  echo "        Create a gitignored file with lines '<secret>==>REDACTED' to scrub blobs."
fi

git reflog expire --expire=now --all
git gc --prune=now --aggressive

echo ""
echo "✅ Local history cleaned. Rotate all external provider keys and force-push:"
echo "   git push origin --force --all --tags"

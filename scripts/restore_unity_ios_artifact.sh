#!/usr/bin/env bash
set -euo pipefail

# Restore and SHA-256-verify pre-built UnityFramework.framework + Data into
# ios/UnityLibrary/. Fails closed under --require-present when unavailable.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UNITY_LIB_DIR="$ROOT_DIR/ios/UnityLibrary"
MANIFEST_PATH="$ROOT_DIR/ios/unity-ios-artifact.json"
REQUIRE_PRESENT=0
CHECK_STALENESS=0

while [ $# -gt 0 ]; do
  case "$1" in
    --require-present)
      REQUIRE_PRESENT=1
      shift
      ;;
    --check-staleness)
      CHECK_STALENESS=1
      shift
      ;;
    *)
      echo "Usage: scripts/restore_unity_ios_artifact.sh [--require-present] [--check-staleness]" >&2
      exit 64
      ;;
  esac
done

MANIFEST_URL=""
MANIFEST_SHA256=""
MANIFEST_INPUT_HASH=""
if [ -f "$MANIFEST_PATH" ]; then
  read_field() {
    python3 - "$MANIFEST_PATH" "$1" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
print(data.get(sys.argv[2], "") or "")
PY
  }
  MANIFEST_URL="$(read_field url)"
  MANIFEST_SHA256="$(read_field sha256)"
  MANIFEST_INPUT_HASH="$(read_field unityInputHash)"
fi

ARTIFACT_URL="${UNITY_IOS_ARTIFACT_URL:-$MANIFEST_URL}"
ARTIFACT_SHA256="${UNITY_IOS_ARTIFACT_SHA256:-$MANIFEST_SHA256}"

check_staleness() {
  if [ "$CHECK_STALENESS" -ne 1 ]; then
    return 0
  fi
  if [ -z "$MANIFEST_INPUT_HASH" ]; then
    if [ "${STRICT_UNITY_IOS_ARTIFACT:-0}" = "1" ]; then
      echo "ERROR: unityInputHash is missing in ios/unity-ios-artifact.json under STRICT_UNITY_IOS_ARTIFACT=1." >&2
      exit 1
    fi
    return 0
  fi
  local current_hash
  current_hash="$(python3 "$ROOT_DIR/scripts/compute_unity_ios_hash.py")"
  if [ "$current_hash" != "$MANIFEST_INPUT_HASH" ]; then
    local msg="Unity inputs hash ($current_hash) differs from ios/unity-ios-artifact.json ($MANIFEST_INPUT_HASH). Re-export with: bash scripts/build_unity_ios.sh Release && bash scripts/publish_unity_ios_artifact.sh"
    if [ "${STRICT_UNITY_IOS_ARTIFACT:-0}" = "1" ]; then
      echo "ERROR: $msg" >&2
      exit 1
    else
      echo "WARN: $msg" >&2
    fi
  fi
}

if [ -f "$UNITY_LIB_DIR/UnityFramework.framework/UnityFramework" ] && [ -d "$UNITY_LIB_DIR/Data" ]; then
  echo "Unity iOS artifacts already present under ios/UnityLibrary/."
  check_staleness
  exit 0
fi

if [ -z "$ARTIFACT_URL" ] || [ -z "$ARTIFACT_SHA256" ]; then
  MSG="ios/UnityLibrary/UnityFramework.framework and Data are missing and no pinned artifact is configured (UNITY_IOS_ARTIFACT_URL/UNITY_IOS_ARTIFACT_SHA256 or ios/unity-ios-artifact.json). Run 'bash scripts/build_unity_ios.sh Release && bash scripts/publish_unity_ios_artifact.sh --release-tag unity-ios-<hash>' to publish it."
  if [ "$REQUIRE_PRESENT" -eq 1 ]; then
    echo "ERROR: $MSG" >&2
    exit 1
  fi
  echo "INFO: $MSG"
  exit 0
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
TAR_PATH="$TMP_DIR/unity-ios-artifact.tar.gz"

python3 - "$ARTIFACT_URL" "${UNITY_IOS_ARTIFACT_ALLOWED_HOSTS:-}" <<'PY'
import sys
from urllib.parse import urlparse

raw_url = sys.argv[1]
extra_hosts = {h.strip().lower() for h in sys.argv[2].split(",") if h.strip()}
allowed_hosts = {
    "github.com",
    "objects.githubusercontent.com",
    "release-assets.githubusercontent.com",
} | extra_hosts

parsed = urlparse(raw_url)
if parsed.scheme != "https":
    raise SystemExit(f"ERROR: Artifact URL must use HTTPS (got scheme '{parsed.scheme}').")
if parsed.username or parsed.password:
    raise SystemExit("ERROR: Artifact URL must not embed credentials.")
host = (parsed.hostname or "").lower()
if not host or host not in allowed_hosts:
    raise SystemExit(f"ERROR: Artifact URL host '{host}' is not in the approved allowlist.")
PY

echo "Downloading Unity iOS artifact from $ARTIFACT_URL ..."
if [ -n "${GH_TOKEN:-}" ] && [[ "$ARTIFACT_URL" == https://github.com/* ]]; then
  curl -fsSL --proto '=https' --proto-redir '=https' -H "Authorization: Bearer ${GH_TOKEN}" -o "$TAR_PATH" "$ARTIFACT_URL"
else
  curl -fsSL --proto '=https' --proto-redir '=https' -o "$TAR_PATH" "$ARTIFACT_URL"
fi

if command -v sha256sum >/dev/null 2>&1; then
  ACTUAL_SHA256="$(sha256sum "$TAR_PATH" | awk '{print $1}')"
else
  ACTUAL_SHA256="$(shasum -a 256 "$TAR_PATH" | awk '{print $1}')"
fi

if [ "$ACTUAL_SHA256" != "$ARTIFACT_SHA256" ]; then
  echo "ERROR: SHA-256 mismatch for Unity iOS artifact (expected $ARTIFACT_SHA256, got $ACTUAL_SHA256)." >&2
  exit 1
fi

python3 - "$TAR_PATH" <<'PY'
import sys, tarfile

ALLOWED_ROOTS = {"UnityFramework.framework", "Data"}
with tarfile.open(sys.argv[1], "r:*") as tf:
    for member in tf.getmembers():
        if not (member.isreg() or member.isdir()):
            raise SystemExit(f"ERROR: Unsafe tar entry type detected (must be regular file or directory): {member.name}")
        name = member.name
        if name.startswith("/"):
            raise SystemExit(f"ERROR: Unsafe absolute tar entry path detected: {name}")
        rel = name[2:] if name.startswith("./") else name
        parts = [p for p in rel.split("/") if p]
        if ".." in parts:
            raise SystemExit(f"ERROR: Unsafe tar traversal path detected: {name}")
        if not parts:
            if not member.isdir():
                raise SystemExit(f"ERROR: Unsafe root tar entry detected: {name}")
            continue
        if parts[0] not in ALLOWED_ROOTS:
            raise SystemExit(f"ERROR: Disallowed tar entry outside UnityFramework.framework/ or Data/: {name}")
PY

mkdir -p "$UNITY_LIB_DIR"
rm -rf "$UNITY_LIB_DIR/UnityFramework.framework" "$UNITY_LIB_DIR/Data"
tar -C "$UNITY_LIB_DIR" -xzf "$TAR_PATH"

if [ ! -f "$UNITY_LIB_DIR/UnityFramework.framework/UnityFramework" ] || [ ! -d "$UNITY_LIB_DIR/Data" ]; then
  echo "ERROR: Restored archive did not contain UnityFramework.framework/UnityFramework and Data." >&2
  exit 1
fi

echo "Restored and SHA-256-verified UnityFramework.framework and Data."
check_staleness

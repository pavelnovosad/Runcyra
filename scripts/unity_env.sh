#!/usr/bin/env bash
# Shared portable Unity Editor and repository root discovery for scripts/*.sh.

resolve_unity_env() {
  local caller_dir
  caller_dir="$(cd "$(dirname "${BASH_SOURCE[1]:-${BASH_SOURCE[0]:-$0}}")" && pwd)"
  REPO_ROOT="$(cd "$caller_dir/.." && pwd)"
  UNITY_PROJECT_ROOT="${ROOT:-$REPO_ROOT/unity}"

  local version_file="$UNITY_PROJECT_ROOT/ProjectSettings/ProjectVersion.txt"
  UNITY_VERSION="${UNITY_VERSION:-}"
  if [ -z "$UNITY_VERSION" ] && [ -f "$version_file" ]; then
    UNITY_VERSION="$(awk -F': ' '/^m_EditorVersion:/{print $2; exit}' "$version_file" | tr -d '\r\n')"
  fi
  if [ -z "$UNITY_VERSION" ]; then
    UNITY_VERSION="6000.4.4f1"
  fi

  UNITY_APP="${UNITY_APP:-}"
  UNITY_CONTENTS="${UNITY_CONTENTS:-}"

  if [ -z "$UNITY_CONTENTS" ] && [ -n "${UNITY_EDITOR_PATH:-}" ]; then
    if [[ "$UNITY_EDITOR_PATH" == *.app ]]; then
      UNITY_CONTENTS="$UNITY_EDITOR_PATH/Contents"
    elif [[ "$UNITY_EDITOR_PATH" == */Contents/MacOS/Unity ]]; then
      UNITY_CONTENTS="${UNITY_EDITOR_PATH%/MacOS/Unity}"
    elif [ -d "$UNITY_EDITOR_PATH/Contents" ]; then
      UNITY_CONTENTS="$UNITY_EDITOR_PATH/Contents"
    elif [ -d "$UNITY_EDITOR_PATH/Data" ]; then
      UNITY_CONTENTS="$UNITY_EDITOR_PATH/Data"
    elif [ -d "$(dirname "$UNITY_EDITOR_PATH")/Data" ]; then
      UNITY_CONTENTS="$(dirname "$UNITY_EDITOR_PATH")/Data"
    else
      UNITY_CONTENTS="$UNITY_EDITOR_PATH"
    fi
  fi

  if [ -z "$UNITY_CONTENTS" ] && [ -n "$UNITY_APP" ]; then
    if [[ "$UNITY_APP" == */Contents/MacOS/Unity ]]; then
      UNITY_CONTENTS="${UNITY_APP%/MacOS/Unity}"
    elif [[ "$UNITY_APP" == *.app ]]; then
      UNITY_CONTENTS="$UNITY_APP/Contents"
      UNITY_APP="$UNITY_CONTENTS/MacOS/Unity"
    elif [ -d "$(dirname "$UNITY_APP")/Data" ]; then
      UNITY_CONTENTS="$(dirname "$UNITY_APP")/Data"
    fi
  fi

  if [ -z "$UNITY_CONTENTS" ]; then
    local candidate
    for candidate in \
      "/Applications/Unity/Hub/Editor/${UNITY_VERSION}/Unity.app/Contents" \
      "$HOME/Applications/Unity/Hub/Editor/${UNITY_VERSION}/Unity.app/Contents" \
      "$HOME/Unity/Hub/Editor/${UNITY_VERSION}/Editor/Data" \
      "/opt/unity/Editor/Data" \
      "/opt/Unity/Editor/Data"; do
      if [ -d "$candidate" ]; then
        UNITY_CONTENTS="$candidate"
        break
      fi
    done
  fi

  if [ -z "$UNITY_APP" ] && [ -n "$UNITY_CONTENTS" ]; then
    if [ -x "$UNITY_CONTENTS/MacOS/Unity" ]; then
      UNITY_APP="$UNITY_CONTENTS/MacOS/Unity"
    elif [ -x "$(dirname "$UNITY_CONTENTS")/Unity" ]; then
      UNITY_APP="$(dirname "$UNITY_CONTENTS")/Unity"
    fi
  fi

  export REPO_ROOT UNITY_PROJECT_ROOT UNITY_VERSION UNITY_CONTENTS UNITY_APP
}

require_unity_contents() {
  if [ -z "${UNITY_CONTENTS:-}" ] || [ ! -d "$UNITY_CONTENTS" ]; then
    echo "Unity Editor Contents/Data directory not found (expected Unity ${UNITY_VERSION:-unknown})." >&2
    echo "Set UNITY_CONTENTS, UNITY_EDITOR_PATH, or UNITY_APP and retry." >&2
    exit 69
  fi
}

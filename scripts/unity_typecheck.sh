#!/bin/bash
# Strict 4-assembly Roslyn type-check mirroring RunCyra's .asmdef boundaries:
#   Pass 1:  FlutterUnityIntegration.dll          (Player, no UNITY_EDITOR)
#   Pass 2a: RunCyra.Runtime.dll                  (Player, no UNITY_EDITOR — proves zero Editor leakage)
#   Pass 2b: RunCyra.Runtime.EditorCtx.dll        (Editor context for #if UNITY_EDITOR blocks)
#   Pass 3:  RunCyra.Experimental.Editor.dll      (Editor-only quarantine, refs Runtime + FlutterUnityIntegration)
#   Pass 4:  RunCyra.Editor.dll                   (Editor + NUnit, refs Runtime + Experimental + FlutterUnityIntegration)
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=unity_env.sh
source "$HERE/unity_env.sh"
resolve_unity_env
require_unity_contents
ROOT="$UNITY_PROJECT_ROOT"
UNITY="$UNITY_CONTENTS"
DOTNET="$UNITY/Resources/Scripting/NetCoreRuntime/dotnet"
CSC="$UNITY/Resources/Scripting/DotNetSdkRoslyn/csc.dll"
UE="$UNITY/Resources/Scripting/Managed/UnityEngine"
NETSTD="$UNITY/Resources/Scripting/NetStandard/ref/2.1.0"
SHIMS="$UNITY/Resources/Scripting/NetStandard/compat/2.1.0/shims/netfx"
PKG="$ROOT/Library/ScriptAssemblies"
NUNIT="$UNITY/Resources/PackageManager/BuiltInPackages/com.unity.ext.nunit/net40/unity-custom/nunit.framework.dll"

TMP_DIR=$(mktemp -d -t runcyra_typecheck)
trap 'rm -rf "$TMP_DIR"' EXIT

compile_assembly() {
  local label="$1"
  local out_dll="$2"
  local mode="$3" # player | editor
  local extra_refs="$4"
  local sources_file="$5"

  if [ ! -s "$sources_file" ]; then
    echo "ERROR: No sources found for $label" >&2
    return 1
  fi

  local rsp="$TMP_DIR/${label}.rsp"
  {
    echo "-target:library"
    echo "-out:$out_dll"
    echo "-nostdlib+"
    echo "-langversion:9.0"
    if [ "$mode" = "editor" ]; then
      echo "-define:UNITY_EDITOR"
      echo "-define:UNITY_EDITOR_OSX"
    fi
    echo "-define:UNITY_STANDALONE_OSX"
    echo "-define:UNITY_2020_1_OR_NEWER"
    echo "-define:UNITY_6000_0_OR_NEWER"
    echo "-nowarn:0169,0414,0649,0618,0108,0114,0162,0219,0067,0429,0184"
    for dll in "$NETSTD"/*.dll; do echo "-r:$dll"; done
    for dll in "$SHIMS"/*.dll; do echo "-r:$dll"; done
    if [ "$mode" = "editor" ]; then
      echo "-r:$NUNIT"
    fi
    for dll in "$UE"/*.dll; do
      if [ "$mode" = "player" ] && [[ "$(basename "$dll")" == *Editor* ]]; then
        continue
      fi
      echo "-r:$dll"
    done
    for dll in "$PKG"/*.dll; do
      case "$(basename "$dll")" in
        Assembly-CSharp.dll|Assembly-CSharp-Editor.dll|RunCyra.*.dll|FlutterUnityIntegration*.dll) continue ;;
      esac
      if [ "$mode" = "player" ] && [[ "$(basename "$dll")" == *Editor* ]]; then
        continue
      fi
      echo "-r:$dll"
    done
    if [ -n "$extra_refs" ]; then
      while IFS= read -r ref_dll; do
        [ -n "$ref_dll" ] && echo "-r:$ref_dll"
      done <<< "$extra_refs"
    fi
    cat "$sources_file"
  } > "$rsp"

  echo "[$label] Compiling $(wc -l < "$sources_file" | tr -d ' ') source files ($mode)..."
  "$DOTNET" "$CSC" "@$rsp" 2>&1 | grep -v ": warning "
  local rc=${PIPESTATUS[0]}
  if [ "$rc" -ne 0 ]; then
    echo "[$label] FAILED (exit $rc)" >&2
    return "$rc"
  fi
  return 0
}

FUI_SRCS="$TMP_DIR/fui.srcs"
RUNTIME_SRCS="$TMP_DIR/runtime.srcs"
EXP_SRCS="$TMP_DIR/experimental.srcs"
EDITOR_SRCS="$TMP_DIR/editor.srcs"

find "$ROOT/Assets/FlutterUnityIntegration" -name '*.cs' -not -path "*/Editor/*" | sort > "$FUI_SRCS"
find "$ROOT/Assets/Scripts" -name '*.cs' -not -path "$ROOT/Assets/Scripts/Experimental/*" | sort > "$RUNTIME_SRCS"
find "$ROOT/Assets/Scripts/Experimental" -name '*.cs' | sort > "$EXP_SRCS"
find "$ROOT/Assets/Editor" -name '*.cs' | sort > "$EDITOR_SRCS"

FUI_DLL="$TMP_DIR/FlutterUnityIntegration.dll"
RUNTIME_PLAYER_DLL="$TMP_DIR/RunCyra.Runtime.dll"
RUNTIME_EDITOR_DLL="$TMP_DIR/RunCyra.Runtime.EditorCtx.dll"
EXP_DLL="$TMP_DIR/RunCyra.Experimental.Editor.dll"
EDITOR_DLL="$TMP_DIR/RunCyra.Editor.dll"

compile_assembly "Pass1_FlutterUnityIntegration" "$FUI_DLL" "player" "" "$FUI_SRCS" || exit 1
compile_assembly "Pass2a_RunCyra_Runtime_Player" "$RUNTIME_PLAYER_DLL" "player" "$FUI_DLL" "$RUNTIME_SRCS" || exit 1
compile_assembly "Pass2b_RunCyra_Runtime_EditorCtx" "$RUNTIME_EDITOR_DLL" "editor" "$FUI_DLL" "$RUNTIME_SRCS" || exit 1
compile_assembly "Pass3_RunCyra_Experimental_Editor" "$EXP_DLL" "editor" "$FUI_DLL"$'\n'"$RUNTIME_EDITOR_DLL" "$EXP_SRCS" || exit 1
compile_assembly "Pass4_RunCyra_Editor" "$EDITOR_DLL" "editor" "$FUI_DLL"$'\n'"$RUNTIME_EDITOR_DLL"$'\n'"$EXP_DLL" "$EDITOR_SRCS" || exit 1

echo "ALL_ASSEMBLIES_TYPECHECK_OK"

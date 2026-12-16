#!/bin/bash
# Type-checks the whole Assembly-CSharp (+ Editor) source tree with the same
# Roslyn compiler Unity uses, against the editor's reference assemblies and the
# project's already-built package DLLs.
#
# This exists because the Unity project lock is often held by a long-running
# batch job, and waiting hours to learn about a typo is not a workflow. It is a
# compile check only — it proves the code builds, never that it behaves. The
# EditMode suite in the real editor remains the source of truth.
#
# Usage:  scripts/unity_typecheck.sh            # whole project
#         EDITOR_ONLY=1 scripts/unity_typecheck.sh
set -u
ROOT=${ROOT:-/Users/pavelnovosad/Desktop/Test/unity}
UNITY=/Applications/Unity/Hub/Editor/6000.4.4f1/Unity.app/Contents
DOTNET=$UNITY/Resources/Scripting/NetCoreRuntime/dotnet
CSC=$UNITY/Resources/Scripting/DotNetSdkRoslyn/csc.dll
UE=$UNITY/Resources/Scripting/Managed/UnityEngine
API=$UNITY/Resources/Scripting/MonoBleedingEdge/lib/mono/unityjit-macos
# The project targets netstandard 2.1 (System.Index, Math.Clamp, DateTime.UnixEpoch).
# nunit ships a net40 build, so the netfx compat shims come along to satisfy its
# mscorlib 4.0 references — exactly the pair Unity itself compiles tests with.
NETSTD=$UNITY/Resources/Scripting/NetStandard/ref/2.1.0
SHIMS=$UNITY/Resources/Scripting/NetStandard/compat/2.1.0/shims/netfx
PKG=$ROOT/Library/ScriptAssemblies
NUNIT=$UNITY/Resources/PackageManager/BuiltInPackages/com.unity.ext.nunit/net40/unity-custom/nunit.framework.dll
TMP_OUT=""
if [ -z "${OUT:-}" ]; then
  TMP_OUT="$(mktemp -t runcyra_typecheck)"
  OUT="$TMP_OUT"
fi

RSP=$(mktemp)
trap 'rm -f "$RSP" "${TMP_OUT:-}"' EXIT
{
  echo "-target:library"
  echo "-out:$OUT"
  echo "-nostdlib+"
  echo "-langversion:9.0"
  echo "-define:UNITY_EDITOR"
  echo "-define:UNITY_EDITOR_OSX"
  echo "-define:UNITY_STANDALONE_OSX"
  echo "-define:UNITY_2020_1_OR_NEWER"
  echo "-define:UNITY_6000_0_OR_NEWER"
  echo "-nowarn:0169,0414,0649,0618,0108,0114,0162,0219,0067,0429,0184"
  for dll in "$NETSTD"/*.dll; do echo "-r:$dll"; done
  for dll in "$SHIMS"/*.dll; do echo "-r:$dll"; done
  echo "-r:$NUNIT"
  for dll in "$UE"/*.dll; do echo "-r:$dll"; done
  for dll in "$PKG"/*.dll; do
    case "$(basename "$dll")" in
      Assembly-CSharp.dll|Assembly-CSharp-Editor.dll) continue ;;
    esac
    echo "-r:$dll"
  done
  # Every hand-written .cs in the project, excluding package/example trees
  # that Unity compiles into their own assemblies.
  find "$ROOT/Assets" -name '*.cs' \
       -not -path "*/TextMesh Pro/*" \
       -not -path "*/Packages/*" \
       -not -path "*/FlutterUnityIntegration/Editor/*" 2>/dev/null
} > "$RSP"

"$DOTNET" "$CSC" "@$RSP" 2>&1 | grep -v ": warning "
rc=${PIPESTATUS[0]}
rm -f "$RSP"
exit $rc

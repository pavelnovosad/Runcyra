#!/bin/bash
# Runs pure-maths NUnit test classes outside the Unity editor.
#
# Only works for suites that touch nothing but UnityEngine value types
# (Vector3, Mathf, Mesh-free maths). Anything that needs a GameObject, an asset
# or the scene graph must run in the real EditMode suite. Use this for fast
# feedback while the editor is busy, never as a substitute for it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=unity_env.sh
source "$HERE/unity_env.sh"
resolve_unity_env
require_unity_contents
UNITY="$UNITY_CONTENTS"
UE="$UNITY/Resources/Scripting/Managed/UnityEngine"
API="$UNITY/Resources/Scripting/MonoBleedingEdge/lib/mono/4.7.1-api"
NUNIT="$UNITY/Resources/PackageManager/BuiltInPackages/com.unity.ext.nunit/net40/unity-custom/nunit.framework.dll"
RUNNER=${RUNNER:-$HERE/HeadlessTestRunner.cs}
OUT=$(mktemp -d)/tests.exe

REF_ARGS=(
  "-r:$API/Facades/netstandard.dll"
  "-r:$API/System.dll"
  "-r:$API/System.Core.dll"
  "-r:$NUNIT"
)
# Reference only the modules our code actually uses: pulling in all ~100
# UnityEngine module DLLs turns a 3 s compile into a 60 s one.
UE_MODULES=${UE_MODULES:-"UnityEngine.dll UnityEngine.CoreModule.dll UnityEngine.PhysicsModule.dll UnityEngine.AnimationModule.dll UnityEngine.ParticleSystemModule.dll UnityEngine.AudioModule.dll UnityEngine.UIModule.dll UnityEngine.IMGUIModule.dll UnityEngine.TextRenderingModule.dll UnityEngine.SharedInternalsModule.dll"}
for m in $UE_MODULES; do
  [ -f "$UE/$m" ] && REF_ARGS+=("-r:$UE/$m")
done

mcs -noconfig -nostdlib -lib:"$API" -r:"$API/mscorlib.dll" \
    -target:exe -out:"$OUT" -nowarn:0169,0414,0649 \
    "${REF_ARGS[@]}" "$RUNNER" "$@" || exit 2

cp "$NUNIT" "$(dirname "$OUT")/"
for m in $UE_MODULES; do cp "$UE/$m" "$(dirname "$OUT")/" 2>/dev/null; done
mono "$OUT"

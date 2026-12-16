#!/bin/bash
# Type-checks Unity C# files against the editor's own reference assemblies.
# Lets us catch compile errors while the Unity project lock is held by another
# process; the full EditMode suite still has to run inside the editor.
set -u
UNITY=/Applications/Unity/Hub/Editor/6000.4.4f1/Unity.app/Contents
UE=$UNITY/Resources/Scripting/Managed/UnityEngine
API=$UNITY/Resources/Scripting/MonoBleedingEdge/lib/mono/4.7.1-api
NUNIT=$UNITY/Resources/PackageManager/BuiltInPackages/com.unity.ext.nunit/net40/unity-custom/nunit.framework.dll
TMP_OUT=""
if [ -z "${OUT:-}" ]; then
  TMP_OUT="$(mktemp -t runcyra_syntax_check)"
  OUT="$TMP_OUT"
  trap 'rm -f "$TMP_OUT"' EXIT
fi

REFS="-r:$API/Facades/netstandard.dll -r:$API/System.dll -r:$API/System.Core.dll -r:$API/System.Xml.dll -r:$NUNIT"
# Reference only the modules our code actually uses: pulling in all ~100
# UnityEngine module DLLs turns a 3 s compile into a 60 s one.
UE_MODULES=${UE_MODULES:-"UnityEngine.dll UnityEngine.CoreModule.dll UnityEngine.PhysicsModule.dll UnityEngine.AnimationModule.dll UnityEngine.ParticleSystemModule.dll UnityEngine.AudioModule.dll UnityEngine.UIModule.dll UnityEngine.IMGUIModule.dll UnityEngine.TextRenderingModule.dll UnityEngine.SharedInternalsModule.dll UnityEngine.InputLegacyModule.dll"}
for m in $UE_MODULES; do [ -f "$UE/$m" ] && REFS="$REFS -r:$UE/$m"; done

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
for extra in "$PROJECT_ROOT/unity/Library/ScriptAssemblies/UnityEngine.UI.dll" "$PROJECT_ROOT/unity/Library/ScriptAssemblies/Unity.TextMeshPro.dll"; do
    [ -f "$extra" ] && REFS="$REFS -r:$extra"
done

mcs -noconfig -nostdlib -lib:"$API" -r:"$API/mscorlib.dll" \
    -target:library -out:"$OUT" -nowarn:0169,0414,0649 \
    $REFS "$@" 2>&1

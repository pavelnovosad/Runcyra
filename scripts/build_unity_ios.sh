#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIGURATION="${1:-Debug}"
UNITY_APP="${UNITY_APP:-/Applications/Unity/Hub/Editor/6000.4.4f1/Unity.app/Contents/MacOS/Unity}"

case "$CONFIGURATION" in
  Debug|debug)
    CONFIGURATION="Debug"
    UNITY_BUILD_METHOD="FlutterUnityIntegration.Editor.Build.DoBuildIOSDebug"
    ;;
  Release|release)
    CONFIGURATION="Release"
    UNITY_BUILD_METHOD="FlutterUnityIntegration.Editor.Build.DoBuildIOSRelease"
    ;;
  *)
    echo "Usage: scripts/build_unity_ios.sh [Debug|Release]" >&2
    exit 64
    ;;
esac

if [[ ! -x "$UNITY_APP" ]]; then
  echo "Unity executable not found: $UNITY_APP" >&2
  echo "Set UNITY_APP=/path/to/Unity.app/Contents/MacOS/Unity and retry." >&2
  exit 69
fi

UNITY_PROJECT="$ROOT_DIR/unity"
UNITY_LIBRARY="$ROOT_DIR/ios/UnityLibrary"
DERIVED_DATA="$ROOT_DIR/ios/UnityBuildDerived"
PRODUCT_DIR="$DERIVED_DATA/Build/Products/${CONFIGURATION}-iphoneos"
FRAMEWORK_SRC="$PRODUCT_DIR/UnityFramework.framework"
FRAMEWORK_DST="$UNITY_LIBRARY/UnityFramework.framework"
LOG_CONFIGURATION="$(printf '%s' "$CONFIGURATION" | tr '[:upper:]' '[:lower:]')"
LOG_FILE="$(mktemp -t "runcyra-unity-ios-${LOG_CONFIGURATION}")"

echo "Exporting Unity iOS project (${CONFIGURATION})..."
"$UNITY_APP" \
  -batchmode \
  -projectPath "$UNITY_PROJECT" \
  -executeMethod "$UNITY_BUILD_METHOD" \
  -quit \
  -logFile "$LOG_FILE"

echo "Building UnityFramework.framework (${CONFIGURATION}-iphoneos)..."
xcodebuild \
  -project "$UNITY_LIBRARY/Unity-iPhone.xcodeproj" \
  -scheme UnityFramework \
  -configuration "$CONFIGURATION" \
  -sdk iphoneos \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  build

if [[ ! -f "$FRAMEWORK_SRC/UnityFramework" ]]; then
  echo "UnityFramework binary was not produced at $FRAMEWORK_SRC" >&2
  exit 70
fi

rm -rf "$FRAMEWORK_DST"
cp -R "$FRAMEWORK_SRC" "$FRAMEWORK_DST"

echo "Installed fresh UnityFramework.framework:"
stat -f '%Sm %z %N' -t '%Y-%m-%d %H:%M:%S' "$FRAMEWORK_DST/UnityFramework"

#!/bin/bash
set -euo pipefail
cd /Users/pavelnovosad/Desktop/Test
export CYRA_ONLY="${CYRA_ONLY:-}"
BLENDER="/opt/homebrew/Caskroom/blender/5.1.2/Blender.app/Contents/MacOS/Blender"
echo "Blender: $BLENDER"
echo "CYRA_ONLY=${CYRA_ONLY}"
exec "$BLENDER" -b --python /Users/pavelnovosad/Desktop/Test/scripts/render_hero_landmarks.py

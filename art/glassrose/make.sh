#!/bin/bash
# Paints the sheet, builds and bakes everything of the Glass Rose into art/renders/glassrose: glassrose.glb with its skin
# (colour, metal, rough, normal), effects.glb and extras.glb with the sheet (glass, glow).
# PYTHON needs numpy, scipy and pillow. BLENDER: path of Blender 5.
set -e
cd "$(dirname "$0")"
"${PYTHON:-python3}" -B paint.py
for kind in game effects extras; do
  "${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}" -b --factory-startup --python-exit-code 1 -P build.py -- $kind "$PWD/../renders/glassrose" "${1:-48}" "${2:-6}" 2>&1 | grep -E "GAME|BAKED|Error|Traceback" &
done
wait

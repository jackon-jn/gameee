#!/bin/bash
# Makes everything of Heaven's Harp in art/renders/heavensharp: pictures, heavensharp.glb with its skin, effects.glb.
# Python needs numpy and pillow (PYTHON=...), Blender's Python needs shapely (SHAPELY=<folder>).
set -e; cd "$(dirname "$0")"
"${PYTHON:-python3}" -B paint.py
for what in game effects; do "${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}" -b --factory-startup --python-exit-code 1 -P build.py -- $what "$PWD/../renders/heavensharp" "${1:-24}" "${2:-4}" | grep -E "GAME|BAKED|Error|Traceback|line "; done

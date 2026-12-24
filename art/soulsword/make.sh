#!/bin/bash
# Paints and builds the soul sword into art/renders/soulsword. $PY is a python3 with numpy, scipy and pillow.
set -e
cd "$(dirname "$0")"
"${PY:-python3}" -B paint.py
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 -P build.py -- "$@" | grep -E "MESH|GLB|Error|error" 

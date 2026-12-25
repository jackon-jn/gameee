#!/bin/bash
# Paints the pictures, then builds and bakes the pieces of the Moth Queen into art/renders/mothqueen.
# PYTHON: a python3 with numpy, scipy and pillow. SHAPELY: a folder with shapely for Blender's Python.
set -e
cd "$(dirname "$0")"
"${PYTHON:-python3}" -B paint.py
"${PYTHON:-python3}" -B slash.py
for what in game effects; do
    "${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}" -b --factory-startup --python-exit-code 1 -P build.py -- $what "$PWD/../renders/mothqueen" "${1:-24}" "${2:-4}" | grep -E "GAME|BAKED|Error|Traceback"
done

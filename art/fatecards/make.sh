#!/bin/bash
# Paints the pictures and exports the meshes of the Fate Cards into art/renders/fatecards.
# PYTHON must have numpy and cv2. Upload glb/*.glb as models and the ten pictures as images, then fill in Pieces.luau and Skins.model.json.
set -e
cd "$(dirname "$0")"; OUT="$PWD/../renders/fatecards"; mkdir -p "$OUT/glb"
"${PYTHON:-python3}" -B paint.py "$OUT"
"${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}" -b --factory-startup --python-exit-code 1 -P build.py -- game "$OUT/glb" | grep -E "GAME|Error|Traceback"

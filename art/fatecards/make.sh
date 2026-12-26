#!/bin/bash
# Paints the pictures and exports the meshes of the Fate Cards into art/renders/fatecards.
# PYTHON must have numpy and cv2. Upload glb/*.glb as models and the eleven pictures as images (cut.png is LENS in Light.luau), then fill in Pieces.luau and Skins.model.json.
set -e
cd "$(dirname "$0")"; OUT="$PWD/../renders/fatecards"; mkdir -p "$OUT/glb"
"${PYTHON:-python3}" -B paint.py "$OUT"
"${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}" -b --factory-startup --python-exit-code 1 -P build.py -- game "$OUT/glb" | grep -E "GAME|Error|Traceback"
# The lens of a cut: white, only its alpha has the shape. It runs out slowly, fades there, and its ends stay empty, or small copies of it end in a flat edge.
ffmpeg -v error -y -f lavfi -i "color=white:s=1024x256,format=rgba" -vf "geq=r=255:g=255:b=255:a='255*clip((0.95-abs(2*(X+0.5)/W-1))/0.2\,0\,1)*clip(pow(max(1-pow((2*(X+0.5)/W-1)/0.95\,2)\,0)\,2)*(H/2-3)-abs(Y+0.5-H/2)\,0\,1)'" -frames:v 1 "$OUT/cut.png"

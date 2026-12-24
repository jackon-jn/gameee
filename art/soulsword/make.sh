#!/bin/bash
# Build the soul sword and draw it: bash art/soulsword/make.sh <texture size> <samples>
# The views are drawn by two Blenders at a time.
set -e
cd "$(dirname "$0")/../.."
B=/Applications/Blender.app/Contents/MacOS/Blender O=$PWD/art/renders/soulsword
only() { grep -E "^built|^done|Error|line " || true; }
$B -b -P art/soulsword/build.py -- "$O" "$1" 2>&1 | only
$B -b "$O/soulsword.blend" -P art/soulsword/look.py -- "$O" "$2" front turned side 2>&1 | only &
$B -b "$O/soulsword.blend" -P art/soulsword/look.py -- "$O" "$2" hilt cross middle small 2>&1 | only &
wait
ffmpeg -v error -y -i "$O/view-front.png" -i "$O/view-turned.png" -i "$O/view-side.png" -filter_complex hstack=3 "$O/sheet1.png"
ffmpeg -v error -y -i "$O/view-hilt.png" -i "$O/view-cross.png" -filter_complex hstack=2 "$O/sheet2.png"

#!/bin/bash
# Pictures or the game files of the Constellation: make.sh <view|game> <out> [samples] [threads]. SHAPELY = a folder with shapely for Python 3.13.
cd "$(dirname "$0")"
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 -P "${SCRIPT:-build.py}" -- "$@" 2>&1 | grep -E "GAME|BAKED|MESH|Error|error|line [0-9]+"
exit "${PIPESTATUS[0]}"

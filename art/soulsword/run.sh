#!/bin/bash
# run.sh <out.png> <samples> <letters> <pixels per unit>
/Applications/Blender.app/Contents/MacOS/Blender -b -P "$(dirname "$0")/shapes.py" -- "$@" 2>&1 | grep -E "^built|^done|Error|line |no bloom"

#!/bin/bash
# Builds and bakes the pieces of the Demon Hands into art/renders/demonhands. make.sh [samples] [threads] [pieces ...]
cd "$(dirname "$0")"; out="$PWD/../renders/demonhands"; mkdir -p "$out"; samples=${1:-8}; threads=${2:-4}; shift 2
for what in ${@:-Gauntlet Arm Digit Talon Fist Gust Wave Fangs Shard}; do
    "${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}" -b --factory-startup --python-exit-code 1 -P build.py -- $what "$out" "$samples" "$threads" 2>&1 | grep -E "GAME|Error|Traceback|line"
done

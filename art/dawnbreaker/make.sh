#!/bin/bash
# Makes the Dawnbreaker: skins and cuts, then the pieces. "look" renders pictures too. PY needs numpy, scipy and opencv.
set -euo pipefail
cd "$(dirname "$0")"
"${PY:-python3}" -B paint.py
"${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}" -b --factory-startup --python-exit-code 1 -P build.py -- "$@"

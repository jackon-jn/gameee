#!/bin/bash
cd /c/dev/gameee
"/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python art/props/build.py 2>&1 | grep -E "^(  |PASS|FAIL|CHECK|EXPORTED|Traceback|.*Error)" | grep -v INFO

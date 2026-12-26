#!/bin/bash
# Motion of the Demon Hands, from the repo: bash art/demonhands/motion.sh <folder of the motion packs>
set -e
cd "$(dirname "$0")/../.."
PY=$(ls /Applications/Blender.app/Contents/Resources/*/python/bin/python3.* | head -1)
PACK=src/shared/WeaponPacks/DemonHands
$PY -I scripts/retarget.py art/demonhands/clips.json "$1" $PACK/Motion.luau
[ -f art/demonhands/design.luau ] && lune run scripts/style_solve DemonHands
$PY -I art/demonhands/fix.py $PACK/Motion.luau $PACK/Clips.luau
lune run scripts/guard_bake DemonHands

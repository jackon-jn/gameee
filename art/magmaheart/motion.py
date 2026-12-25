"""scripts/retarget.py for the Magma Heart, plus "roll" in clips.json: degrees the axe is turned about its own haft, so
that the stance shows the wide side of the head. Run in the repo folder:
python3 art/magmaheart/motion.py ../../motion-packs"""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import numpy as np
import retarget

build = retarget.build


def rolled(c, packs):
    times, tips, out = build(c, packs)
    turn = retarget.rotation(np.array([0, np.radians(c.get("roll", 0)), 0]))
    out["Grip"] = [(g @ turn, p) for g, p in out["Grip"]]
    return times, tips, out


retarget.build = rolled
retarget.main(os.path.join(HERE, "clips.json"), sys.argv[1], os.path.join(ROOT, "src/shared/WeaponPacks/MagmaHeart/Motion.luau"))

"""scripts/retarget.py for the Magma Heart, with two more steps for clips.json. Run in the repo folder:
python3 art/magmaheart/motion.py ../../motion-packs

"roll": degrees the axe is turned about its own haft, so that the stance shows the wide side of the head.
"hands": 2 lays both hands on the haft. The way of the haft stays that of the source; the right hand comes in from the
side until the left arm reaches the haft too, because an R6 arm is one stiff block and cannot bend."""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import numpy as np
import retarget

build, clear = retarget.build, retarget.clear
SHOULDER = {1: np.array([1.5, 0.5, 0]), -1: np.array([-1.5, 0.5, 0])}
JOINT = {1: "RightShoulder", -1: "LeftShoulder"}
LONG = 1.75  # studs from the middle of the shoulder to the haft
FRONT = -0.95  # the haft stays this far before the middle of the chest
WIDE = np.arange(-1.35, -0.6, 0.05)  # where the left hand may lie on the haft, below the right one


def hand(out, side, i):
    """The end of an arm, in the torso's space."""
    turn, p = out[JOINT[side]][i]
    return turn, np.array([side, 0.5, 0]) + p + turn @ np.array([0.5 * side, -1.5, 0])


def reach(out, side, i, to):
    """Points an arm at `to`: turned the short way, and slid out or in so that the hand ends there."""
    turn, _ = out[JOINT[side]][i]
    way = to - SHOULDER[side]
    way = way / np.linalg.norm(way)
    old = turn @ np.array([0, -1, 0])
    axis, cos = np.cross(old, way), np.clip(old @ way, -1, 1)
    size = np.linalg.norm(axis)
    if size > 1e-6:
        turn = retarget.rotation(axis / size * np.arccos(cos)) @ turn
    out[JOINT[side]][i] = (turn, to - np.array([side, 0.5, 0]) - turn @ np.array([0.5 * side, -1.5, 0]))
    return turn


def smooth(v, wide):
    w = np.exp(-0.5 * (np.arange(-12, 13) / wide) ** 2)
    v = np.pad(v, ((12, 12), (0, 0)), "edge")
    return np.stack([np.convolve(v[:, a], w / w.sum(), "valid") for a in range(v.shape[1])], 1)


def inside(p, other):
    """The nearest point to `p` that both arms can reach, before the chest or above the shoulders."""
    for _ in range(80):
        for middle in (SHOULDER[1], other):
            d = p - middle
            far = np.linalg.norm(d)
            if far > LONG:
                p = middle + d * LONG / far
        if p[1] < 1.3 and p[2] > FRONT:
            p = np.array([p[0], p[1], FRONT])
    return p, max(np.linalg.norm(p - SHOULDER[1]) - LONG, np.linalg.norm(p - other) - LONG, 0)


def both(out):
    n = len(out["Root"])
    held, places = [], []
    for i in range(n):
        turn, at = hand(out, 1, i)
        haft = turn @ out["Grip"][i][0]
        held.append(haft)
        best = None
        for s in WIDE:
            p, miss = inside(at, SHOULDER[-1] - haft[:, 1] * s)
            cost = 60 * miss ** 2 + 0.3 * ((p - at) ** 2).sum() + 0.6 * (s + 1) ** 2
            if best is None or cost < best[0]:
                best = (cost, *p, s)
        places.append(best[1:])
    places = smooth(np.array(places), 2.5)
    for i in range(n):
        turn = reach(out, 1, i, places[i, :3])
        out["Grip"][i] = (turn.T @ held[i], np.zeros(3))
    return places[:, 3]


def left(out, slide):
    """The left hand onto the haft, wherever the haft is by now."""
    for i in range(len(slide)):
        turn, at = hand(out, 1, i)
        reach(out, -1, i, at + (turn @ out["Grip"][i][0])[:, 1] * slide[i])


def held(c, packs):
    times, tips, out = build(c, packs)
    turn = retarget.rotation(np.array([0, np.radians(c.get("roll", 0)), 0]))
    out["Grip"] = [(g @ turn, p) for g, p in out["Grip"]]
    if c.get("hands") == 2:
        slide = both(out)
        left(out, slide)
        out["slide"] = slide
    return times, tips, out


def cleared(out, *how):
    slide = out.pop("slide", None)
    out = clear(out, *how)
    if slide is not None:
        left(out, slide)
    return out


if __name__ == "__main__":
    retarget.build, retarget.clear = held, cleared
    retarget.main(os.path.join(HERE, "clips.json"), sys.argv[1],
                  os.path.join(ROOT, "src/shared/WeaponPacks/MagmaHeart/Motion.luau"))

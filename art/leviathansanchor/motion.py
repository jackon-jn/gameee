"""Motion of Leviathan's Anchor: scripts/retarget.py, then the left hand is put on the long grip wherever it reaches it.

    PY=$(ls /Applications/Blender.app/Contents/Resources/*/python/bin/python3.* | head -1)
    $PY -I art/leviathansanchor/motion.py art/leviathansanchor/clips.json <motion packs> <out.luau> [clip ...]
"""
import json
import os
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../scripts"))
import retarget as rt  # noqa: E402

PIVOT, REST = np.array([-1, 0.5, 0.0]), np.array([-0.5, -1.5, 0.0])  # left shoulder, and the hand seen from it
GRIP = (-1.9, -0.5)  # where on the weapon the left hand may hold, in studs from the right hand
SLIDE = 0.5  # the shoulder may reach this far (WeaponAnims.MAX_SHIFT)
PULL = np.array([-0.35, 0, -0.2])  # the right arm comes in to meet the left one
plain, make = rt.clear, rt.build


def build(c, packs):
    times, tips, poses = make(c, packs)
    if "spin" in c:  # the whole body turns once more round its own middle: no source clip turns all the way
        start, end, degrees = c["spin"]
        turns = [rt.rotation(np.array([0, np.radians(degrees) * smooth(t, start, end), 0])) for t in times]
        poses["Root"] = [(Y @ T, Y @ p) for Y, (T, p) in zip(turns, poses["Root"])]
        tips = np.array([Y @ tip for Y, tip in zip(turns, tips)])
    poses["palm"] = c.get("palm", GRIP)
    return times, tips, poses


def smooth(x, a, b):
    f = np.clip((x - a) / (b - a), 0, 1)
    return f * f * (3 - 2 * f)


def reach(out, palm):
    """For every frame: from the left shoulder to the nearest place it may hold, and how far it goes along (0 to 1)."""
    goal, share = [], []
    for (arm, at), (grip, _) in zip(out["RightShoulder"], out["Grip"]):
        hand = np.array([1, 0.5, 0]) + at + arm @ np.array([0.5, -1.5, 0]) - PIVOT
        blade = arm @ grip @ np.array([0, 1.0, 0])
        d = hand + blade * np.clip(-(hand @ blade), *palm)
        goal.append(d)
        # not out of reach, not through the chest or behind the back
        share.append((1 - smooth(np.linalg.norm(d), 2.7, 3.4)) * (1 - smooth(d[2], -0.5, 0.1)))
    w = np.exp(-0.5 * (np.arange(-12, 13) / 4) ** 2)
    return goal, np.convolve(np.pad(share, 12, mode="edge"), w / w.sum(), "valid")


def both_hands(out, hilt=True, weapon="sword"):
    palm = out.pop("palm")
    if not hilt:
        return plain(out, hilt, weapon)
    _, share = reach(out, palm)
    out["RightShoulder"] = [(R, p + PULL * s) for (R, p), s in zip(out["RightShoulder"], share)]
    out = plain(out, hilt, weapon)
    goal, share = reach(out, palm)
    left = []
    for (R, p), d, s in zip(out["LeftShoulder"], goal, share):
        far = np.linalg.norm(d)
        slide = d / far * np.clip(far - np.linalg.norm(REST), -0.1, SLIDE)
        a, b = rt.unit(R @ REST), rt.unit(d - slide)
        axis = np.cross(a, b)
        size = np.linalg.norm(axis)
        turn = rt.rotation(axis / max(size, 1e-6) * np.arctan2(size, a @ b) * s)
        left.append((turn @ R, p * (1 - s) + slide * s))
    out["LeftShoulder"] = left
    far = np.array([np.linalg.norm(d) for d in goal])
    print("left hand holds %3d %% of the time, then %.2f studs short" % (
        100 * np.mean(share > 0.8), max([0, *(far - np.linalg.norm(REST) - SLIDE)[share > 0.8]])))
    return out


def join(a, b, tips_a, tips_b, k):
    """rt.join, but a joint keeps turning the way it began when the two clips come to face opposite ways: the short
    way round flips there, and the blade snaps."""
    w = np.arange(k) / k
    w = w * w * (3 - 2 * w)
    out = {}
    for joint in a:
        turns = [rt.axis_angle(ra.T @ rb) for (ra, _), (rb, _) in zip(a[joint][-k:], b[joint][:k])]
        for order in (range(k // 2 + 1, k), range(k // 2 - 1, -1, -1)):  # the middle decides, its neighbours follow
            last = turns[k // 2] if k else None
            for i in order:
                v, size = turns[i], np.linalg.norm(turns[i])
                if size > 1e-6:
                    last = min((v * (1 + 2 * np.pi * n / size) for n in (-1, 0, 1)), key=lambda t: np.linalg.norm(t - last))
                    turns[i] = last
        mixed = [(ra @ rt.rotation(v * f), pa + (pb - pa) * f)
                 for f, v, (ra, pa), (_, pb) in zip(w, turns, a[joint][-k:], b[joint][:k])]
        out[joint] = a[joint][:-k] + mixed + b[joint][k:]
    f = w[:, None]
    return out, np.concatenate([tips_a[:-k], tips_a[-k:] * (1 - f) + tips_b[:k] * f, tips_b[k:]])


if __name__ == "__main__":
    spec, packs, target, *only = sys.argv[1:]
    rt.clear, rt.build, rt.join = both_hands, build, join
    if only:
        rows = json.load(open(spec))
        rows["clips"] = [c for c in rows["clips"] if c["name"] in only]
        spec = os.path.join(tempfile.mkdtemp(), "clips.json")
        json.dump(rows, open(spec, "w"))
    rt.main(spec, packs, target)

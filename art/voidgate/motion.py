"""scripts/retarget.py for the Void Gate, with two more steps for clips.json. Run in the repo folder:
python3 art/voidgate/motion.py ../../motion-packs

"roll": degrees the scythe is turned about its own haft, so that the point of the blade goes first.
"hands": 2 lays both hands on the haft. The way of the haft stays that of the source; the right hand comes in from the
side until the left arm reaches the haft too, because an R6 arm is one stiff block and cannot bend."""
import os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import numpy as np
import retarget

build = retarget.build
SHOULDER = {1: np.array([1.5, 0.5, 0]), -1: np.array([-1.5, 0.5, 0])}
JOINT = {1: "RightShoulder", -1: "LeftShoulder"}
LONG = 1.75  # studs from the middle of the shoulder to the haft
FRONT = -1.05  # the haft stays this far before the middle of the chest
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
        if p[1] < 1.95 and p[2] > FRONT:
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
    for i in range(n):  # the smoothing pulls a hand that passes the head back into it
        places[i, :3] = inside(places[i, :3], places[i, :3])[0]
    places = smooth(places, 1)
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


def ball(step, far):
    """All turns (axis times angle, degrees) on a grid of `step`, up to `far`."""
    g = np.arange(-far, far + step / 2, step)
    v = np.stack(np.meshgrid(g, g, g, indexing="ij"), -1).reshape(-1, 3)
    return v[np.linalg.norm(v, axis=1) <= far + 0.01].astype(np.float32)


def clear(out, weapon, room=0.1):
    """Keeps the scythe out of the body and the floor. retarget.clear follows the nearest way out of each frame, and with
    a haft on both sides of the hand it flips from one side to the other. This one looks at the whole clip: of all rows
    of turns that keep the scythe free, it takes the row that changes least from frame to frame."""
    low, high, slices = retarget.OUTLINES[weapon]
    past = [sum(slices[k]) / 2 for k in (4, 5)]
    pts = [[0, low, 0], [past[1] + (past[1] - past[0]) * 0.5, high, 0]]
    for k, (a, b) in enumerate(slices):  # the same points as WeaponGuard.points
        across = max(int(np.ceil((b - a) / 0.7)), 1)
        pts += [[a + (b - a) * i / across, low + (high - low) * (k + part) / 6, 0] for part in (0.2, 0.7) for i in range(across + 1)]
    pts = np.array(pts, np.float32)
    away = np.where((pts[:, 1] > -1.3) & (pts[:, 1] < 0.6), -9, 0)  # the grip may touch its own arm
    n = len(out["Root"])
    held = [hand(out, 1, i) for i in range(n)]

    def deep(i, turns):
        """How deep the worst point is with each turn, in the torso's space."""
        T, C = out["Root"][i]
        arm, at = held[i]
        first = pts @ (arm @ out["Grip"][i][0]).T.astype(np.float32)
        ways = np.array([retarget.rotation(np.radians(t)) for t in turns], np.float32)
        q = np.einsum("nij,kj->nki", ways, first) + at.astype(np.float32)
        worst = (-3 + room - (C[1] + q @ T[1])).max(1)
        neck = out["Neck"][i][0]
        boxes = [(np.eye(3), np.zeros(3), (1, 1, 0.5), 0), (neck, np.array([0, 1, 0]) + neck @ [0, 0.5, 0], (0.6, 0.6, 0.6), 0),
                 (arm, at + arm @ [0, 1.45, 0], (0.45, 0.5, 0.45), away)]
        for name, side in (("LeftHip", -1), ("RightHip", 1)):
            R, p = out[name][i]
            boxes.append((R, np.array([side, -1, 0]) + p + R @ [-0.5 * side, -1, 0], (0.5, 1, 0.5), 0))
        for R, a, half, less in boxes:
            gap = (np.array(half) + room - np.abs((q - a) @ R)).min(-1) + less
            worst = np.maximum(worst, gap.max(1))
        return worst

    row = np.zeros((n, 3), np.float32)
    for grid in (ball(15, 135), ball(5, 15), ball(2, 6)):
        cost, back = None, []
        for i in range(n):
            here = row[i] + grid
            d = deep(i, here)
            own = 0.012 * (here ** 2).sum(1) + np.where(d > 0, 20000 + 30000 * d, 0)
            if cost is None:
                cost = own
            else:
                before = row[i - 1] + grid
                step = (here ** 2).sum(1)[:, None] + (before ** 2).sum(1)[None] - 2 * here @ before.T
                step += cost
                back.append(step.argmin(1))
                cost = own + step.min(1)
        k = int(cost.argmin())
        picks = [k]
        for b in reversed(back):
            k = int(b[k])
            picks.append(k)
        row = row + grid[picks[::-1]]
        if len(grid) > 1000:  # the coarse grid makes steps
            w = np.exp(-0.5 * (np.arange(-4, 5) / 1.5) ** 2)
            row = np.stack([np.convolve(np.pad(row[:, a], 4, "edge"), w / w.sum(), "valid") for a in range(3)], 1).astype(np.float32)
    for i in range(n):
        arm, _ = held[i]
        grip, p = out["Grip"][i]
        out["Grip"][i] = (arm.T @ retarget.rotation(np.radians(row[i])) @ arm @ grip, p)
    left_in = [round(float(d), 2) for d in (deep(i, row[i:i + 1] * 0)[0] for i in range(n)) if d > room * 0.5]
    print(f"  {n} frames turned up to {np.linalg.norm(row, axis=1).max():.0f} deg, {np.linalg.norm(np.diff(row, axis=0), axis=1).max():.0f} a frame,"
          f" still inside {left_in}", flush=True)
    return out


def cleared(out, hilt, weapon):
    slide = out.pop("slide", None)
    out = clear(out, weapon)
    if slide is not None:
        left(out, slide)
    return out


if __name__ == "__main__":
    retarget.build, retarget.clear = held, cleared
    retarget.main(os.path.join(HERE, "clips.json"), sys.argv[1],
                  os.path.join(ROOT, "src/shared/WeaponPacks/VoidGate/Motion.luau"))

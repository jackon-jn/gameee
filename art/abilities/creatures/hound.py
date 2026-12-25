"""Lantern Hound: a lean guardian dog of cooled coal with a mane and tail of flame and a gold lantern at its throat."""
import math

import numpy as np

FACES = 4600
GOLD, GOLD_DARK = (214, 158, 58), (128, 78, 26)
HOT, FIRE, RED = (255, 196, 84), (255, 116, 28), (214, 44, 18)


def at(f, y, x=0.0):
    """forward, up, right"""
    return (x, y, -f)


def make(k):
    c = k.Creature()
    c.bone("Hips", None, at(-1.55, 3.45))
    c.bone("Loin", "Hips", at(-0.55, 3.6))
    c.bone("Chest", "Loin", at(0.55, 3.55))
    c.bone("Neck", "Chest", at(1.45, 3.85))
    c.bone("Head", "Neck", at(2.35, 4.95))
    c.bone("Jaw", "Head", at(2.55, 4.72))
    c.bone("Lantern", "Neck", at(2.02, 3.72))
    c.bone("Mane1", "Neck", at(1.75, 4.75))
    c.bone("Mane2", "Chest", at(0.9, 4.15))
    for i, (f, y) in enumerate(((-2.2, 3.7), (-2.85, 3.72), (-3.5, 3.98), (-4.05, 4.45))):
        c.bone(f"Tail{i + 1}", "Hips" if i == 0 else f"Tail{i}", at(f, y))
    for side, x in (("L", -1), ("R", 1)):
        c.bone("Ear" + side, "Head", at(2.2, 5.3, 0.27 * x))
        c.bone("Shoulder" + side, "Chest", at(1.2, 3.25, 0.5 * x))
        c.bone("Elbow" + side, "Shoulder" + side, at(0.75, 2.15, 0.56 * x))
        c.bone("Wrist" + side, "Elbow" + side, at(0.98, 0.95, 0.54 * x))
        c.bone("Paw" + side, "Wrist" + side, at(1.08, 0.3, 0.54 * x))
        c.bone("Hip" + side, "Hips", at(-1.6, 3.2, 0.45 * x))
        c.bone("Knee" + side, "Hip" + side, at(-1.05, 2.1, 0.58 * x))
        c.bone("Hock" + side, "Knee" + side, at(-2.05, 1.2, 0.54 * x))
        c.bone("Toe" + side, "Hock" + side, at(-1.88, 0.3, 0.54 * x))

    # trunk: deep chest, tucked waist, strong rump
    c.cone("Chest", at(0.35, 3.25), at(1.15, 3.2), 0.86, 0.8, 0.3, 0.78)
    c.cone("Chest", at(0.9, 3.85), at(1.45, 3.75), 0.5, 0.52, 0.25, 0.85)
    c.cone("Loin", at(-0.6, 3.58), at(0.2, 3.5), 0.5, 0.68, 0.35, 0.82)
    c.cone("Hips", at(-1.6, 3.42), at(-0.8, 3.58), 0.62, 0.5, 0.35, 0.85)
    c.cone("Hips", at(-2.1, 3.62), at(-1.6, 3.6), 0.28, 0.45, 0.25)
    # neck and head
    c.cone("Neck", at(1.35, 3.8), at(2.2, 4.8), 0.56, 0.38, 0.28, 0.82)
    c.cone("Head", at(2.25, 4.98), at(2.6, 4.98), 0.43, 0.38, 0.16, 0.92)
    c.cone("Head", at(2.7, 4.93), at(3.75, 4.74), 0.27, 0.15, 0.17, 0.85)  # muzzle
    c.cone("Head", at(3.72, 4.82), at(3.84, 4.8), 0.1, 0.09, 0.05)  # nose
    c.cone("Jaw", at(2.55, 4.7), at(3.55, 4.55), 0.17, 0.085, 0.05, 0.85)
    for x in (-1, 1):
        side = "L" if x < 0 else "R"
        c.cone("Head", at(2.45, 5.14, 0.2 * x), at(2.8, 5.1, 0.17 * x), 0.15, 0.1, 0.1)  # brow
        c.cone("Head", at(2.35, 4.8, 0.24 * x), at(2.65, 4.78, 0.16 * x), 0.2, 0.14, 0.12)  # cheek
        c.cone("Ear" + side, at(2.22, 5.25, 0.27 * x), at(1.85, 5.95, 0.4 * x), 0.19, 0.03, 0.08)
        # fore leg
        c.cone("Shoulder" + side, at(1.25, 3.5, 0.42 * x), at(1.15, 2.9, 0.52 * x), 0.44, 0.38, 0.16, 0.7)
        c.cone("Shoulder" + side, at(1.2, 3.0, 0.52 * x), at(0.75, 2.2, 0.56 * x), 0.36, 0.23, 0.14, 0.85)
        c.cone("Elbow" + side, at(0.72, 2.2, 0.56 * x), at(0.95, 1.05, 0.54 * x), 0.24, 0.14, 0.08)
        c.cone("Wrist" + side, at(0.98, 0.98, 0.54 * x), at(1.05, 0.35, 0.54 * x), 0.155, 0.13, 0.07)
        c.cone("Paw" + side, at(1.05, 0.24, 0.54 * x), at(1.38, 0.17, 0.54 * x), 0.19, 0.17, 0.08, 1.15)
        # hind leg
        c.cone("Hip" + side, at(-1.55, 3.2, 0.36 * x), at(-1.15, 2.3, 0.54 * x), 0.64, 0.34, 0.2, 0.66)
        c.cone("Knee" + side, at(-1.08, 2.15, 0.58 * x), at(-1.95, 1.3, 0.54 * x), 0.31, 0.15, 0.1, 0.9)
        c.cone("Hock" + side, at(-2.05, 1.24, 0.54 * x), at(-1.92, 0.35, 0.54 * x), 0.16, 0.125, 0.06)
        c.cone("Toe" + side, at(-1.9, 0.24, 0.54 * x), at(-1.58, 0.17, 0.54 * x), 0.18, 0.165, 0.08, 1.15)
    joints = [(-2.2, 3.68), (-2.85, 3.72), (-3.5, 3.98), (-4.05, 4.45), (-4.3, 4.8)]
    for i in range(4):
        c.cone(f"Tail{i + 1}", at(*joints[i]), at(*joints[i + 1]), 0.21 - i * 0.045, 0.165 - i * 0.045, 0.1)

    extras(k, c)
    return c


def lock(k, root, way, long, wide, bend, side=(1, 0, 0), flat=0.42):
    """one tongue of flame: fat near the root, an S-curve, closed to a point"""
    way = np.array(way, float) / np.linalg.norm(way)
    path, widths = [], []
    for i in range(10):
        t = i / 9
        path.append(np.array(root) + way * long * t + np.array(bend, float) * (math.sin(t * 2.6) * 0.5 - t * 0.12) * long)
        widths.append(wide * (1 - t) ** 0.8 * (0.55 + 1.5 * t) if t < 1 else 0)
    color = lambda t: k.mix(HOT, FIRE, t * 2.2) if t < 0.45 else k.mix(FIRE, RED, (t - 0.45) * 1.8)
    return k.tube(path, widths, side, flat, 8, color)


def chain(*steps):
    """weights along a chain of bones by distance from a root: ((bone, from), ...)"""

    def weigh(names, v):
        root = v[0]
        d = np.linalg.norm(v - root, axis=1)
        reach = max(d.max(), 1e-6)
        first, second = names.index(steps[0]), names.index(steps[1])
        w = np.clip((d / reach - 0.05) / 0.5, 0, 1)
        b = np.tile([first, second, 0, 0], (len(v), 1))
        return b, np.stack([1 - w, w, w * 0, w * 0], 1)

    return weigh


def extras(k, c):
    add = lambda made, kind, bone: c.extra.append((made, kind, bone))
    # mane: overlapping tongues from the brow to the withers, swept back
    crest = [(2.3, 5.38), (2.02, 5.28), (1.74, 5.0), (1.5, 4.68), (1.22, 4.42), (0.86, 4.32), (0.46, 4.24)]
    for i, (f, y) in enumerate(crest):
        bones = ("Head", "Mane1") if i < 2 else ("Neck", "Mane1") if i < 4 else ("Chest", "Mane2")
        long = (0.95, 1.35, 1.55, 1.5, 1.35, 1.1, 0.8)[i]
        rows = (0,) if i in (0, 6) else (-1, 0, 1)
        for x in rows:
            root = at(f - abs(x) * 0.12, y - abs(x) * 0.3, x * 0.24)
            way = at(-1, 0.75 - i * 0.07 - abs(x) * 0.2, x * 0.35)
            add(lock(k, root, way, long * (1 if x == 0 else 0.85), 0.2, at(0, 0.35, x * 0.12)), "glow", chain(*bones))
    # tail plume
    for i, (y, x, long) in enumerate(((0, 0, 1.75), (0.45, 0.28, 1.35), (0.45, -0.28, 1.35), (-0.4, 0.12, 1.2), (-0.35, -0.16, 1.15))):
        add(lock(k, at(-4.0, 4.4), at(-0.75, 0.85 + y, x), long, 0.24, at(0.3, 0.3, x * 0.5)), "glow", "Tail4")
    for f, y, bone, long in ((-3.45, 4.02, "Tail3", 0.95), (-2.9, 3.8, "Tail2", 0.8)):
        for x in (-0.2, 0.2):
            add(lock(k, at(f, y), at(-1, 0.8, x), long, 0.15, at(0.1, 0.3, x)), "glow", bone)
    for x in (-1, 1):
        side = "L" if x < 0 else "R"
        # eyes: slanted almonds of light
        eye = k.tube([at(2.66 + t * 0.3, 5.0 - t * 0.09, (0.335 - t * 0.075) * x) for t in np.linspace(0, 1, 7)],
                     [0.075 * math.sin(math.pi * t) ** 0.7 for t in np.linspace(0, 1, 7)], (1, 0, 0), 0.6, 6, HOT)
        add(eye, "glow", "Head")
        # flame spats behind wrists and hocks
        for f, y, bone in ((0.88, 0.95, "Wrist"), (-2.18, 1.2, "Hock")):
            for lift, long in ((0, 0.75), (-0.22, 0.5)):
                add(lock(k, at(f, y + lift, 0.54 * x), at(-1, 0.55, 0.12 * x), long, 0.12, at(0, 0.35)), "glow", bone + side)
        # ember seams: a curl on shoulder and thigh, a rib line between them, laid on the skin
        curl = lambda f, y, r, turn, start: [(f + math.cos(start + turn * t) * r * (1 - 0.8 * t), y + math.sin(start + turn * t) * r * (1 - 0.8 * t)) for t in np.linspace(0, 1, 26)]
        seams = [curl(1.12, 3.3, 0.46, 8.6, 2.2), curl(-1.5, 3.12, 0.52, -8.6, 0.6),
                 [(0.55 - t * 1.45, 3.62 + math.sin(t * 5.2) * 0.13) for t in np.linspace(0, 1, 16)],
                 [(0.35 - t * 0.95, 3.15 + math.sin(t * 5.2 + 0.6) * 0.1) for t in np.linspace(0, 1, 12)]]
        for seam in seams:
            p = np.array([at(f, y, 1.3 * x) for f, y in seam])
            for _ in range(60):  # walk in from the side until the skin is met
                p[:, 0] -= x * np.clip(k.field(c, p), -0.2, 0.2) * 0.8
            n = len(p)
            add(k.tube(p, [0.036 * math.sin(math.pi * (0.04 + 0.92 * i / (n - 1))) ** 0.6 for i in range(n)], (0, 1, 0), 1, 5, FIRE), "glow", None)
    # collar: a gold band round the neck, normal to it
    axis = np.array(at(0.65, 0.76))
    middle = np.array(at(1.72, 4.22))
    up = np.array(at(-0.76, 0.65))
    ring = [middle + np.array([1, 0, 0]) * math.cos(q) * 0.47 + up * math.sin(q) * 0.56 for q in np.linspace(0, 2 * math.pi, 25)]
    add(k.tube(ring, [0.1] * 25, axis, 1.0, 8, lambda t: k.mix(GOLD, GOLD_DARK, 0.5 + 0.5 * math.sin(t * 40))), "body", "Neck")
    # lantern: ring, roof, six ribs, foot, and the flame inside; it hangs from its own bone
    top = np.array(at(2.12, 3.72))
    down = lambda y, x=0.0, f=0.0: top + np.array([x, -y, -f])
    loop = [down(0.05 - 0.1 * math.sin(q), 0.09 * math.cos(q)) for q in np.linspace(0, 2 * math.pi, 11)]
    add(k.tube(loop, [0.03] * 11, (0, 0, 1), 1, 6, GOLD), "body", "Lantern")
    turned = lambda ys, rs, color: k.tube([down(y, 0, i * 1e-6) for i, y in enumerate(ys)], rs, (1, 0, 0), 1, 12, color)
    add(turned([0.14, 0.2, 0.27, 0.33, 0.38, 0.42], [0, 0.09, 0.13, 0.24, 0.36, 0.33], GOLD), "body", "Lantern")
    add(turned([0.9, 0.94, 1.0, 1.06, 1.16], [0.24, 0.27, 0.2, 0.08, 0], GOLD), "body", "Lantern")
    for i in range(6):
        q = i * math.pi / 3
        rib = [down(0.4 + 0.52 * t, math.cos(q) * (0.24 + 0.1 * math.sin(math.pi * t)), math.sin(q) * (0.24 + 0.1 * math.sin(math.pi * t))) for t in np.linspace(0, 1, 6)]
        add(k.tube(rib, [0.026] * 6, (0.3, 0, 1), 1, 5, GOLD), "body", "Lantern")
    add(k.ball(down(0.66), (0.2, 0.25, 0.2), HOT), "glow", "Lantern")


def coat(k, c, v, n):
    """cooled coal: near black, blue-violet where light falls, embers at the feet, ear tips and muzzle"""
    f, y = -v[:, 2], v[:, 1]
    out = np.array([k.mix((26, 20, 28), (74, 60, 82), 0.25 + 0.6 * q) for q in n[:, 1]])
    ember = np.array([198, 62, 22], float)
    foot = np.clip((1.25 - y) / 1.1, 0, 1) ** 1.4
    ear = np.clip((y - 5.5) / 0.4, 0, 1)
    belly = np.clip(-n[:, 1], 0, 1) * np.clip((3.2 - np.abs(y - 2.9) * 3) / 3, 0, 1) * 0.35 * (np.abs(f) < 1.6)
    for part, much in ((foot, 0.85), (ear, 0.7), (belly, 0.6)):
        out += (ember - out) * (part * much)[:, None]
    nose = np.clip((f - 3.72) / 0.08, 0, 1)
    out += (np.array([12, 9, 14]) - out) * nose[:, None]
    return out

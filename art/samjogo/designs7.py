"""The remade Oni-Cutter tree. Built with forge.py: few parts, one strong outline, detail in one or two places."""
import math

import numpy as np

from designs6 import D
from forge import MESH, ball, cord, curve, cut, ease, join, lerp, loft, paint, sculpt, tube, turned

INK = (0.13, 0.1, 0.17)
CORE = (1, 0.13, 0.1)
IVORY = ((0.93, 0.84, 0.68), (1, 0.97, 0.88), (0.42, 0.16, 0.14))


def dyrnwyn(c):
    """Copper Sword: a plain cast blade, a bent bar for a guard, a leather grip"""
    deep, mid, light = (0.36, 0.13, 0.08), (0.74, 0.31, 0.13), (1, 0.66, 0.4)
    n, L = 34, 3.3
    rings, cols = [], []
    for i in range(n + 1):
        t = i / n
        z = 0.1 + L * t
        w = 0.3 * (1 - 0.2 * math.sin(math.pi * min(1, t / 0.55))) if t < 0.55 else 0.3 * (1 + 0.1 * math.sin(math.pi * (t - 0.55) / 0.3)) if t < 0.72 else 0.33 * max(0, (1 - (t - 0.72) / 0.28)) ** 0.62
        w = max(w if t < 0.72 else min(w, 0.33), 0.004)
        h = 0.085 * (1 - 0.45 * t) * min(1, w / 0.14)
        # edge, bevel, bevel corner, flat, ridge foot, ridge
        half = [(-1, 0), (-0.74, 0.42), (-0.68, 0.48), (-0.24, 0.62), (-0.17, 1), (0, 1.12), (0.17, 1), (0.24, 0.62), (0.68, 0.48), (0.74, 0.42)]
        full = [(u, -v) for u, v in half] + [(1, 0)] + [(u, v) for u, v in half[:0:-1]]
        body = lerp(deep, mid, 0.35 + 0.65 * ease(t * 1.15))
        tone = {1: light, 0.74: light, 0.68: lerp(body, light, 0.35), 0.24: lerp(body, deep, 0.45), 0.17: lerp(body, light, 0.5), 0: lerp(body, light, 0.7)}
        rings.append([(u * w, v * h, z) for u, v in full])
        cols.append([tone[abs(u)] for u, v in full])
    loft(rings, cols, "metal")
    tube([(-0.78, 0, 0.16), (-0.42, 0, 0.02), (0, 0, -0.02), (0.42, 0, 0.02), (0.78, 0, 0.16)], lambda t: (0.105 + 0.055 * abs(2 * t - 1) ** 5) * (1 - max(0, (abs(2 * t - 1) - 0.92) / 0.08) ** 3) ** 0.5, lambda t, a: lerp(lerp(deep, mid, 0.55), light, 0.8 * max(0, math.cos(a)) ** 3), 60, 14, 1.15, "metal", power=0.75)
    leather, worn, seam = (0.3, 0.17, 0.12), (0.55, 0.34, 0.22), (0.16, 0.08, 0.08)
    rows = []
    for i in range(105):
        t = i / 104
        k = (t * 13) % 1
        r = 0.125 + 0.018 * math.sin(math.pi * t) + 0.012 * math.sin(math.pi * k) ** 0.6
        rows.append((-1.35 + 1.3 * t, r, lerp(seam, lerp(leather, worn, math.sin(math.pi * k) ** 3), min(1, math.sin(math.pi * k) * 2.2))))
    turned(rows, 0, 1, 0.85)
    turned([(-0.2, 0.05, deep), (-0.17, 0.13, deep), (-0.09, 0.2, mid), (0, 0.225, light), (0.09, 0.2, mid), (0.17, 0.14, mid), (0.2, 0.11, light)], -1.5, 1, 0.85, kind="metal")


def horn(pts, r, ribs=5, n=44, sides=12):
    base, light, dark = IVORY

    def col(t, a):
        c = lerp(dark, base, ease(t * 2.2))
        c = lerp(c, light, ease((t - 0.55) * 2.2))
        return lerp(c, dark, 0.45 * max(0, 1 - t * 1.6) * (0.5 + 0.5 * math.cos(t * ribs * 4 * math.pi)))

    tube(pts, lambda t: r * (1 - t) ** 0.72 * (1 + 0.07 * max(0, 1 - 1.5 * t) * math.cos(t * ribs * 4 * math.pi)), col, n, sides)


def doji(c):
    """Oni-Cutter: one long quiet blade, a red edge, and the two horns of the demon it beheaded"""
    n, L = 60, 5.7
    glow = [[], []]
    rings, cols = [], []
    for i in range(n + 1):
        t = i / n
        z = 0.12 + L * t
        bend = -0.85 * t * t
        dz, dx = L, -1.7 * t
        d = math.hypot(dx, dz)
        nx, nz = dz / d, -dx / d
        w = 0.24 * (1 - 0.18 * t)
        q = max(0, (t - 0.91) / 0.09)
        edge = 1 - 2 * (1 - math.sqrt(max(0, 1 - q * q)))  # the point: the edge sweeps up to the back
        h = 0.075 * (1 - 0.35 * t) * (1 - q) ** 0.5
        wave = 0.05 * math.sin(t * 46) + 0.03 * math.sin(t * 83 + 1)
        U = [-1, -0.9, -0.3, -0.24, 0.56 + wave, 0.64 + wave, 0.92, 1]
        V = [0.55, 0.9, 1.1, 1.08, 0.62, 0.58, 0.16, 0]
        dark = lerp((0.05, 0.035, 0.075), (0.16, 0.04, 0.08), ease(t))
        tone = [lerp(dark, (0.62, 0.55, 0.68), 0.5), dark, dark, lerp(dark, (0.6, 0.52, 0.66), 0.45), lerp(dark, (0.3, 0.2, 0.3), 0.4), (0.62, 0.55, 0.64), (0.8, 0.5, 0.54), (1, 0.3, 0.26)]
        at = lambda u, v: (bend + nx * w * (-1 + (u + 1) * (edge + 1) / 2), v * h, z + nz * w * (-1 + (u + 1) * (edge + 1) / 2))
        rings.append([at(u, -v) for u, v in zip(U, V)] + [at(u, v) for u, v in list(zip(U, V))[-2::-1]])
        cols.append(tone + tone[-2::-1])
        g = 0.026 * min(1, t * 12) * (1 - 0.5 * q)
        glow[0].append([(at(1, 0)[0] + a * nx, b, at(1, 0)[2] + a * nz) for a, b in ((g, 0), (-g * 0.6, g), (-g * 0.6, -g))])
        glow[1].append([CORE] * 3)
    loft(rings, cols, "metal")
    loft(*glow, "glow")
    gold, bright, umber = (0.95, 0.56, 0.16), (1, 0.86, 0.52), (0.4, 0.17, 0.12)
    # collar
    turned([(0, 0.27, umber), (0.05, 0.285, gold), (0.36, 0.27, gold), (0.4, 0.262, bright), (0.42, 0.24, bright)], 0.02, 1, 0.42, 20, "metal")

    # guard: a dark four-lobed plate with a bright rim
    def plate(p):
        a = np.arctan2(p[:, 1], p[:, 0])
        r = np.hypot(p[:, 0], p[:, 1])
        R = 0.47 + 0.035 * np.cos(4 * a)
        q = np.stack([r - R, np.abs(p[:, 2]) - 0.035], -1)
        d = np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - 0.025
        rim = np.hypot(r - R, p[:, 2]) - 0.075
        return np.minimum(d, rim)

    def tint(P, N, bump):
        a = np.arctan2(P[:, 1], P[:, 0])
        k = np.clip((np.hypot(P[:, 0], P[:, 1]) - (0.38 + 0.035 * np.cos(4 * a))) / 0.05, 0, 1)[:, None]
        edge = np.array(gold) + (np.array(bright) - gold) * np.clip(bump, 0, 1)[:, None]
        return np.array((0.2, 0.12, 0.17)) * (1 - k) + edge * k

    sculpt(plate, (-0.65, -0.65, -0.16), (0.65, 0.65, 0.16), tint, 0.022, 2600, "metal")
    for s in (1, -1):
        horn([(s * 0.2, -0.02, 0.05), (s * 0.55, -0.05, 0.12), (s * 0.78, -0.06, 0.42), (s * 0.68, -0.03, 0.86), (s * 0.5, 0, 1.12)], 0.125, 3, 36)
        tube([(s * 0.2, -0.02, 0.06), (s * 0.42, -0.04, 0.08)], lambda t: 0.15 - 0.02 * t, lambda t, a: lerp(gold, bright, t), 4, 14, kind="metal")
    # grip: pale skin under a crossed wrap
    skin, cloth, fold = (0.86, 0.78, 0.7), (0.5, 0.07, 0.11), (0.24, 0.03, 0.08)
    z0, z1, rx, ry = -2.33, -0.29, 0.15, 0.115
    turned([(z0 + (z1 - z0) * i / 40, 1, skin) for i in range(41)], 0, rx, ry, 20)
    turns = 3.5
    for way in (1, -1):
        for phase in (0, math.pi):

            def at(t, way=way, phase=phase):
                a = way * t * turns * 2 * math.pi + phase
                over = 0.022 + 0.012 * way * math.cos(2 * a)
                return ((rx + over) * math.cos(a), (ry + over) * math.sin(a), z0 + (z1 - z0) * t)

            N = 120
            tube([at(i / N) for i in range(N + 1)], lambda t: 0.072, lambda t, a: lerp(cloth, fold, abs(math.cos(a)) ** 3), N, 8, 0.24, face=lambda t, at=at: np.array((*at(t)[:2], 0)) / np.linalg.norm(at(t)[:2]))
    for z, up in ((-0.2, 1), (-2.42, -1)):
        turned([(-0.1, 0.17 if up > 0 else 0.13, umber), (-0.07, 0.2, gold), (0.07, 0.2, gold), (0.1, 0.18, bright)], z, 1, 0.8, 20, "metal")
    # one cord, one tassel
    red, dim = (0.82, 0.1, 0.13), (0.36, 0.03, 0.09)
    tube([(0, 0, -2.5), (0.1, -0.03, -2.66), (0.2, -0.03, -2.86), (0.2, 0, -3.02)], lambda t: 0.028, lambda t, a: red, 12, 7)
    turned([(0.08, 0.02, bright), (0.06, 0.055, gold), (0, 0.07, bright), (-0.06, 0.05, umber)], -3.04, 1, 1, 12, "metal", 0.2)
    turned([(0, 0.04, dim), (-0.08, 0.06, red), (-0.35, 0.08, red), (-0.66, 0.11, dim), (-0.67, 0.02, dim)], -3.08, 1, 1, 12, "body", 0.2)


# ---- the demon. Its jaw is a part of its own, hinged at JAW
JAW = (0, 0.02, -0.28)
SKIN = ((0.5, 0.05, 0.08), (1, 0.3, 0.2), (0.13, 0.015, 0.06))


def fold(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def oni_skull(c):
    def f(p):
        p = fold(p)
        d = ball(p, (0, 0.14, 0.3), (0.76, 0.82, 0.7))
        d = join(d, ball(p, (0, -0.38, 0.0), (0.6, 0.42, 0.5)), 0.2)
        d = join(d, ball(p, (0.52, -0.42, -0.1), (0.2, 0.26, 0.16)), 0.2)  # cheek
        d = join(d, cord(p, [(0.62, -0.2, -0.12), (0.7, 0.1, -0.2)], [0.13, 0.12]), 0.15)
        d = cut(d, cord(p, [(0.17, -0.94, 0.08), (0.36, -0.88, 0.17), (0.6, -0.7, 0.32)], [0.1, 0.17, 0.08]), 0.08)  # eye pit
        d = join(d, cord(p, [(0.0, -0.84, 0.17), (0.16, -0.88, 0.25), (0.42, -0.8, 0.44), (0.74, -0.46, 0.74)], [0.13, 0.15, 0.15, 0.05]), 0.05)  # brow
        d = join(d, cord(p, [(0, -0.8, 0.25), (0, -0.95, 0.05), (0, -1.02, -0.1)], [0.11, 0.1, 0.15]), 0.07)  # nose
        d = join(d, ball(p, (0.15, -0.92, -0.12), (0.12, 0.13, 0.1)), 0.05)
        d = cut(d, ball(p, (0.14, -1.06, -0.17), (0.06, 0.09, 0.05)), 0.03)
        d = join(d, cord(p, [(0, -0.86, -0.3), (0.24, -0.83, -0.27), (0.44, -0.62, -0.32), (0.56, -0.4, -0.46)], [0.12, 0.15, 0.13, 0.07]), 0.08)  # lip
        d = cut(d, cord(p, [(0.24, -1.0, -0.08), (0.36, -0.86, -0.1), (0.5, -0.72, -0.26)], [0.02, 0.035, 0.015]), 0.06)  # sneer
        d = cut(d, ball(p, (0, -0.35, -0.62), (0.44, 0.5, 0.33)), 0.05)  # palate
        for k in (0, 1):
            d = cut(d, cord(p, [(0, -0.82 + 0.1 * k, 0.52 + 0.16 * k), (0.2, -0.76 + 0.1 * k, 0.6 + 0.16 * k), (0.42, -0.58 + 0.1 * k, 0.8 + 0.12 * k)], [0.03, 0.055, 0.015]), 0.06)  # frown
        ear = cord(p, [(0.72, 0.12, 0.1), (0.98, 0.2, 0.26), (1.22, 0.34, 0.6)], [0.13, 0.13, 0.015])
        d = join(d, ear, 0.08)
        return cut(d, cord(p, [(0.8, 0.05, 0.14), (1.0, 0.1, 0.3), (1.12, 0.2, 0.46)], [0.02, 0.04, 0.01]), 0.06)

    sculpt(f, (-1.35, -1.3, -0.75), (1.35, 1.1, 1.3), paint(*SKIN, -0.7, 1.1), 0.03, 8000)
    mane()
    for s in (1, -1):
        horn([(s * 0.42, -0.3, 0.85), (s * 0.78, -0.42, 1.12), (s * 1.08, -0.42, 1.55), (s * 1.02, -0.25, 2.1), (s * 0.72, -0.1, 2.55)], 0.25, 5, 48, 16)
        tube([(s * 0.2, -0.86, 0.1), (s * 0.37, -0.83, 0.19), (s * 0.56, -0.68, 0.31)], lambda t: 0.075 * math.sin(math.pi * (0.04 + 0.92 * t)) ** 0.7, lambda t, a: (1, 0.82, 0.35), 14, 10, 1, "glow")
        for x, y, z, L, r in ((0.085, -0.84, -0.36, 0.2, 0.09), (0.245, -0.79, -0.36, 0.23, 0.09), (0.41, -0.65, -0.36, 0.62, 0.125), (0.53, -0.45, -0.46, 0.2, 0.08), (0.58, -0.28, -0.42, 0.16, 0.07)):
            tooth(s * x, y, z, -L, r, s)


def mane():
    """burning hair: one smooth mass whose tongues sweep back and lick upward"""
    tongues = []
    for a, L, r in ((0, 1.7, 0.27), (27, 1.35, 0.25), (52, 1.75, 0.27), (80, 1.3, 0.25), (106, 1.55, 0.25), (134, 1.0, 0.2)):
        x, z = math.sin(math.radians(a)), math.cos(math.radians(a))
        bend = 0.16 if L > 1.4 else -0.12
        line = [(x * 0.5, 0.3, 0.3 + z * 0.45), (x * 0.95, 0.55, 0.32 + z * 0.85), (x * (1.0 + 0.2 * L) + bend * z, 0.55 + 0.45 * L, 0.35 + z * (0.9 + 0.2 * L) + bend * x), (x * (1.0 + 0.36 * L) - bend * z, 0.6 + 0.7 * L, 0.42 + z * (0.9 + 0.36 * L) + 0.32 * L), (x * (0.95 + 0.42 * L), 0.65 + 0.8 * L, 0.5 + z * (0.9 + 0.42 * L) + 0.72 * L)]
        tongues.append((line, [r, r * 1.15, r * 0.95, r * 0.5, 0.012]))

    def f(p):
        p = fold(p)
        d = ball(p, (0, 0.6, 0.3), (0.72, 0.6, 0.75))
        for line, radii in tongues:
            d = join(d, cord(p, line, radii, 20), 0.13)
        return d

    def burn(P, N, bump):
        t = np.clip((np.linalg.norm(P - np.array((0, 0.4, 0.3)), axis=1) - 0.75) / 1.5, 0, 1)[:, None]
        a, b, c = (np.array(k) for k in ((0.2, 0.015, 0.05), (0.75, 0.07, 0.05), (1, 0.55, 0.16)))
        return np.where(t < 0.5, a + (b - a) * t * 2, b + (c - b) * (t * 2 - 1))

    sculpt(f, (-2.1, -0.4, -1.5), (2.1, 2.4, 3.2), burn, 0.04, 6500, soft=2)


def tooth(x, y, z, L, r, s):
    base, light, dark = IVORY
    tube([(x, y, z), (x + s * r * 0.35, y - r * 0.5, z + L * 0.5), (x + s * r * 0.1, y - r * 0.15, z + L)], lambda t: r * (1 - t) ** 0.55 * (0.85 + 0.6 * t), lambda t, a: lerp(lerp(dark, base, ease(t * 3)), light, ease(t * 1.5 - 0.5)), 12, 10)


def oni_jaw(c):
    def f(p):
        p = fold(p)
        bone = [(0.66, 0.06, -0.26), (0.62, -0.2, -0.62), (0.42, -0.6, -0.8), (0, -0.82, -0.84)]
        d = cord(p, bone, [0.12, 0.15, 0.17, 0.19])
        d = join(d, ball(p, (0, -0.4, -0.86), (0.42, 0.42, 0.12)), 0.12)
        d = join(d, cord(p, [(0, -0.9, -0.92), (0, -0.98, -1.1), (0, -0.94, -1.34)], [0.17, 0.12, 0.02]), 0.14)  # chin
        d = join(d, cord(p, [(0, -0.88, -0.7), (0.26, -0.8, -0.69), (0.5, -0.52, -0.62)], [0.09, 0.09, 0.06]), 0.05)
        return d

    sculpt(f, (-0.95, -1.25, -1.5), (0.95, 0.35, 0.0), paint(*SKIN, -1.5, -0.3), 0.03, 3500)
    for s in (1, -1):
        for x, y, z, L, r in ((0.085, -0.86, -0.68, 0.2, 0.09), (0.33, -0.76, -0.68, 0.54, 0.12), (0.2, -0.82, -0.68, 0.18, 0.06), (0.49, -0.54, -0.62, 0.2, 0.08), (0.59, -0.34, -0.6, 0.17, 0.07)):
            tooth(s * x, y, z, L, r, s)


def oni(c):
    """picture only: both parts together, mouth open"""
    oni_jaw(c)
    a = math.radians(30)
    for k, (vs, *rest) in enumerate(MESH):
        MESH[k] = ([(x, JAW[1] + (y - JAW[1]) * math.cos(a) - (z - JAW[2]) * math.sin(a), JAW[2] + (y - JAW[1]) * math.sin(a) + (z - JAW[2]) * math.cos(a)) for x, y, z in vs], *rest)
    oni_skull(c)


STEEL, GOLD = (0.78, 0.83, 0.93), (1, 0.66, 0.16)
D["dyrnwyn"] = (dyrnwyn, "Copper Sword", "Sword", 1, "", "A plain sword. It has never failed anyone.", STEEL, GOLD, (0.3, 0.17, 0.12), (1, 0.7, 0.4), "", ())
D["doji"] = (doji, *D["doji"][1:])
SPIRITS = {
    "oni_skull": (oni_skull, "Demon head", "Spirit", 10, "Japan", "", STEEL, GOLD, INK, CORE, "", ()),
    "oni_jaw": (oni_jaw, "Demon jaw", "Spirit", 10, "Japan", "", STEEL, GOLD, INK, CORE, "", ()),
}
D.update(SPIRITS)
SHOWN = {"oni": (oni, "Demon", *SPIRITS["oni_skull"][2:])}  # pictures only

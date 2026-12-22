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


def wrap(z0, z1, rx, ry, skin, cloth, fold, turns=3.5):
    """a sword grip: pale skin under a crossed cloth"""
    turned([(z0 + (z1 - z0) * i / 40, 1, skin) for i in range(41)], 0, rx, ry, 20)
    for way in (1, -1):
        for phase in (0, math.pi):

            def at(t, way=way, phase=phase):
                a = way * t * turns * 2 * math.pi + phase
                over = 0.022 + 0.012 * way * math.cos(2 * a)
                return ((rx + over) * math.cos(a), (ry + over) * math.sin(a), z0 + (z1 - z0) * t)

            N = 120
            tube([at(i / N) for i in range(N + 1)], lambda t: 0.072, lambda t, a: lerp(cloth, fold, abs(math.cos(a)) ** 3), N, 8, 0.24, face=lambda t, at=at: np.array((*at(t)[:2], 0)) / np.linalg.norm(at(t)[:2]))


def blade(pts, width, thick, tone, U, V, n=60, sweep=lambda t: 1, kind="metal"):
    """a blade along a curve: U runs from back (-1) to edge (1), V is the thickness there, tone(t) one colour for each U"""
    p = curve([(x, 0, z) for x, z in pts], n)
    rings, cols = [], []
    for i in range(n + 1):
        t = i / n
        d = p[min(i + 1, n)] - p[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        w, h, e = width(t), thick(t), sweep(t)
        at = lambda u, v: (p[i][0] + d[2] * w * (-1 + (u + 1) * (e + 1) / 2), v * h, p[i][2] - d[0] * w * (-1 + (u + 1) * (e + 1) / 2))
        rings.append([at(u, -v) for u, v in zip(U, V)] + [at(u, v) for u, v in list(zip(U, V))[-2::-1]])
        c = tone(t)
        cols.append(c + c[-2::-1])
    loft(rings, cols, kind)


def yuki(c):
    """Steel Katana: bright steel, a round iron guard, a navy grip"""
    deep, mid, light = (0.3, 0.37, 0.52), (0.6, 0.68, 0.82), (0.95, 0.98, 1)

    def tone(t):
        body = lerp(lerp(deep, mid, 0.25), mid, ease(t * 1.1))
        return [lerp(body, light, 0.5), body, body, lerp(body, light, 0.55), lerp(body, light, 0.2), lerp(body, light, 0.85), light, light]

    q = lambda t: max(0, (t - 0.92) / 0.08)
    wave = [0.6, 0.67]
    blade([(0, 0.1), (-0.09, 1.7), (-0.36, 3.3), (-0.78, 4.8)], lambda t: 0.225 * (1 - 0.18 * t), lambda t: 0.075 * (1 - 0.35 * t) * max(0, 1 - q(t)) ** 0.5, tone, [-1, -0.9, -0.3, -0.24, *wave, 0.92, 1], [0.55, 0.9, 1.1, 1.08, 0.62, 0.58, 0.16, 0], 56, lambda t: 1 - 2 * (1 - math.sqrt(max(0, 1 - q(t) ** 2))))
    iron, rim = (0.2, 0.22, 0.32), (0.5, 0.56, 0.7)
    turned([(0, 0.25, iron), (0.05, 0.27, mid), (0.3, 0.255, mid), (0.36, 0.235, light)], 0.02, 1, 0.42, 20, "metal")
    turned([(-0.05, 0.1, iron), (-0.05, 0.36, iron), (-0.075, 0.41, rim), (-0.055, 0.475, rim), (0, 0.5, light), (0.055, 0.475, rim), (0.075, 0.41, rim), (0.05, 0.36, iron), (0.05, 0.1, iron)], -0.04, 1, 0.92, 36, "metal")
    wrap(-2.1, -0.22, 0.145, 0.11, (0.8, 0.82, 0.86), (0.1, 0.16, 0.38), (0.05, 0.07, 0.2), 3)
    for z, up in ((-0.16, 1), (-2.18, -1)):
        turned([(-0.09, 0.17 if up > 0 else 0.12, iron), (-0.06, 0.19, rim), (0.06, 0.19, rim), (0.09, 0.17, light)], z, 1, 0.8, 20, "metal")


def shaft(pts, r, wood, n=60, knots=0.0):
    """a wooden pole: long grain, darker low, worn bright where hands go"""
    dark, base, light = wood
    tube(pts, lambda t: r * (1 + knots * (math.sin(t * 23) * 0.5 + math.sin(t * 51 + 2) * 0.3)) * (1 - 0.1 * abs(2 * t - 1)), lambda t, a: lerp(lerp(dark, base, ease(0.25 + t)), light, 0.55 * max(0, math.cos(a * 3 + 2.5 * math.sin(t * 9))) ** 4), n, 12)


def band(z, r, h=0.07, x=0.0, gold=((0.5, 0.24, 0.1), (0.95, 0.6, 0.18), (1, 0.88, 0.55))):
    dim, mid, light = gold
    turned([(-h, r * 0.92, dim), (-h * 0.7, r * 1.18, mid), (0, r * 1.28, light), (h * 0.7, r * 1.18, mid), (h, r * 0.92, dim)], z, 1, 1, 20, "metal", x)


def noon(c):
    """Midday Scythe: one great pale crescent, and the sun held in a gold ring where it meets the pole"""
    gold, bright, umber = (0.95, 0.58, 0.16), (1, 0.88, 0.55), (0.48, 0.22, 0.1)
    shaft([(0.1, 0, -3.5), (-0.06, 0, -1.9), (0.05, 0, -0.2), (-0.02, 0, 1.3), (0, 0, 2.35)], 0.115, ((0.2, 0.08, 0.07), (0.42, 0.18, 0.12), (0.74, 0.42, 0.25)))

    def tone(t):
        body = lerp((0.72, 0.6, 0.5), (0.98, 0.92, 0.82), ease(0.15 + t))
        return [bright, gold, lerp(gold, umber, 0.5), lerp(body, (0.55, 0.42, 0.36), 0.5), body, lerp(body, (0.6, 0.48, 0.42), 0.35), (1, 0.97, 0.9), (1, 1, 0.96)]

    belly = lambda t: (0.16 + 0.44 * math.sin(math.pi * min(1, t * 1.15 + 0.12)) ** 0.8) * max(0, 1 - t ** 5) ** 0.6 + 0.004
    blade([(-0.1, 2.75), (0.95, 3.3), (2.15, 3.0), (3.0, 1.95), (3.3, 0.55)], belly, lambda t: 0.12 * (1 - 0.6 * t) * max(0, 1 - t ** 6) ** 0.5, tone, [-1, -0.9, -0.66, -0.6, -0.1, 0.42, 0.52, 1], [0.7, 1.15, 1.15, 0.8, 0.85, 0.7, 0.4, 0], 64)
    # the counterweight: a short tail behind the ring, same finish
    blade([(-0.05, 2.8), (-0.55, 3.02), (-1.0, 2.95), (-1.35, 2.62)], lambda t: 0.22 * max(0, 1 - t) ** 0.75 + 0.004, lambda t: 0.1 * max(0, 1 - t) ** 0.6 + 0.002, lambda t: [bright, gold, umber, gold, bright], [-1, -0.6, 0, 0.6, 1], [0.1, 1, 0.8, 1, 0.1], 26)

    def ring(p):
        r = np.hypot(p[:, 0], p[:, 2] - 2.72)
        return np.minimum(np.hypot(r - 0.52, p[:, 1]) - 0.115, np.hypot(r - 0.35, p[:, 1]) - 0.05)

    sculpt(ring, (-0.75, -0.2, 2.0), (0.75, 0.2, 3.45), paint(gold, bright, umber, 1.9, 3.3), 0.032, 2600, "metal")
    turned([(-0.2, 0.01, (1, 0.7, 0.2)), (-0.15, 0.16, (1, 0.72, 0.25)), (0, 0.27, (1, 0.8, 0.35)), (0.15, 0.16, (1, 0.72, 0.25)), (0.2, 0.01, (1, 0.7, 0.2))], 2.72, 1, 0.75, 20, "glow")
    turned([(-0.5, 0.13, umber), (-0.42, 0.18, gold), (-0.1, 0.2, gold), (0.02, 0.27, bright), (0.1, 0.2, gold)], 2.18, 1, 1, 20, "metal")
    for z in (1.1, -0.55, -2.35):
        band(z, 0.125)
    turned([(-0.42, 0.01, bright), (-0.3, 0.09, gold), (-0.1, 0.16, gold), (0, 0.18, bright), (0.1, 0.14, umber)], -3.5, 1, 1, 16, "metal", 0.1)


def vasilisa(c):
    """Lantern Staff: a crooked branch that holds one iron lantern with a flame the witch gave away"""
    wood = ((0.17, 0.09, 0.1), (0.4, 0.24, 0.18), (0.68, 0.48, 0.34))
    iron = ((0.12, 0.12, 0.18), (0.3, 0.31, 0.42), (0.62, 0.66, 0.8))
    shaft([(0.08, 0, -3.3), (-0.05, 0, -1.6), (0.06, 0, 0.0), (-0.04, 0, 1.3)], 0.125, wood, 60, 0.08)
    crook = [(-0.04, 0, 1.2), (-0.3, 0, 2.0), (-0.42, 0, 2.95), (0.05, 0, 3.75), (0.8, 0, 3.72), (1.08, 0, 3.15), (0.82, 0, 2.86)]
    tube(crook, lambda t: 0.13 * (1 + 0.08 * math.sin(t * 40)) * (1 - 0.72 * t), lambda t, a: lerp(lerp(wood[1], wood[2], 0.3 * t), wood[2], 0.5 * max(0, math.cos(a * 3 + 3 * math.sin(t * 8))) ** 4), 70, 12)
    # a second, thinner root winds round the first and lets go at the top
    side = curve(crook[:5], 60)
    tube([side[i] + 0.15 * np.array((math.cos(i * 0.21), math.sin(i * 0.21), 0)) for i in range(0, 52, 3)], lambda t: 0.06 * (1 - 0.7 * t), lambda t, a: lerp(wood[0], wood[2], 0.35 + 0.4 * max(0, math.cos(a)) ** 2), 70, 8)
    # the lantern hangs inside the crook
    x = 0.42
    tube([(x, 0, 3.72), (x, 0, 3.5), (x, 0, 3.3)], lambda t: 0.03, lambda t, a: iron[1], 8, 8, kind="metal")
    turned([(0.62, 0.05, iron[2]), (0.56, 0.1, iron[1]), (0.42, 0.13, iron[1]), (0.3, 0.3, iron[1]), (0.24, 0.41, iron[2]), (0.18, 0.42, iron[1]), (0.17, 0.3, iron[0])], 2.72, 1, 1, 24, "metal", x)
    turned([(0.0, 0.3, iron[0]), (0.0, 0.38, iron[2]), (-0.07, 0.4, iron[1]), (-0.13, 0.34, iron[1]), (-0.24, 0.16, iron[0]), (-0.34, 0.06, iron[2]), (-0.4, 0.01, iron[1])], 2.02, 1, 1, 24, "metal", x)
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.31
        tube([(x + r * math.cos(a), r * math.sin(a), z) for r, z in ((0.33, 2.0), (0.4, 2.45), (0.34, 2.92))], lambda t: 0.032, lambda t, b: lerp(iron[1], iron[2], max(0, math.cos(b)) ** 2), 14, 8, kind="metal")
    lime, core = (0.55, 0.95, 0.2), (0.92, 1, 0.6)
    flame = [(x, 0, 2.03), (x - 0.05, 0, 2.25), (x + 0.05, 0, 2.55), (x - 0.02, 0, 2.85)]
    tube(flame, lambda t: 0.2 * math.sin(math.pi * min(1, 0.12 + 0.88 * t ** 0.62)) ** 0.9 + 0.004, lambda t, a: lerp(core, lime, ease(t * 1.3)), 24, 14, kind="glow")
    for z in (0.95, -0.95):
        band(z, 0.13, 0.06, 0.0, iron)
    turned([(-0.35, 0.02, iron[1]), (-0.2, 0.1, iron[1]), (0.05, 0.16, iron[2]), (0.12, 0.13, iron[0])], -3.3, 1, 1, 16, "metal", 0.08)


def baize(c):
    """Bai Ze Codex: a thick old book; the white beast's horns grow from its spine"""
    gold, bright, umber = (0.95, 0.58, 0.16), (1, 0.88, 0.55), (0.48, 0.22, 0.1)
    navy, blue, night = (0.12, 0.17, 0.42), (0.3, 0.42, 0.78), (0.05, 0.06, 0.2)
    lo, hi, W = -1.2, 1.25, 1.75
    tilt = 0.24

    def box(p, at, half, r):
        q = np.abs(p - np.array(at)) - (np.array(half) - r)
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r

    def lie(p):  # both halves lean toward the reader
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        q[:, 1] = q[:, 1] + tilt * q[:, 0]
        return q

    mid = (lo + hi) / 2
    cover = lambda p: box(lie(p), (W / 2 + 0.04, 0.06, mid), (W / 2, 0.075, (hi - lo) / 2), 0.05)

    def hide(P, N, bump):
        q = lie(P)
        edge = np.clip(1 - np.minimum(W + 0.04 - q[:, 0], np.minimum(q[:, 2] - lo, hi - q[:, 2])) / 0.16, 0, 1)[:, None]
        t = np.clip((P[:, 2] - lo) / (hi - lo), 0, 1)[:, None]
        base = np.array(night) * (1 - t) + np.array(navy) * t
        return base * (1 - 0.55 * edge) + np.array(blue) * 0.55 * edge

    sculpt(cover, (-W - 0.2, -0.75, lo - 0.1), (W + 0.2, 0.3, hi + 0.1), hide, 0.045, 3000)

    # the pages swell toward the spine and fall off at the outer edge
    def pages(p):
        q = lie(p)
        x = q[:, 0]
        top = 0.13 + 0.17 * np.sin(np.pi * np.clip(x / (W - 0.1), 0, 1) ** 0.6)
        d = np.maximum(np.abs(q[:, 1] + 0.02) - top, np.maximum(x - (W - 0.12), np.abs(q[:, 2] - mid) - (hi - lo) / 2 + 0.13))
        return np.maximum(d, q[:, 1] - 0.0)

    def paper(P, N, bump):
        q = lie(P)
        front = N[:, 1] < -0.5
        c = np.tile(np.array((1, 0.95, 0.83)), (len(P), 1))
        c[~front] *= (0.72 + 0.14 * np.sign(np.sin(q[~front, 1] * 95)))[:, None]
        gutter = np.clip(1 - q[:, 0] / 0.35, 0, 1)[:, None] ** 2
        return c * (1 - 0.45 * gutter) + np.array((0.42, 0.24, 0.2)) * 0.45 * gutter

    sculpt(pages, (-W, -0.95, lo), (W, 0.1, hi), paper, 0.035, 4200, soft=0)
    # writing: columns of ink, read from the top
    for s in (1, -1):
        for k in range(6):
            x = 0.38 + 0.2 * k
            y = -0.035 - tilt * x - 0.13 - 0.17 * math.sin(math.pi * (x / (W - 0.1)) ** 0.6)
            z = hi - 0.32
            for j in range(7):
                h = 0.12 + 0.13 * ((k * 5 + j * 3 + (s > 0)) % 4) / 3
                if z - h < lo + 0.3 or (k + j * 2) % 9 == 8:
                    break
                tube([(s * x, y, z), (s * x + 0.012, y, z - h)], lambda t: 0.024, lambda t, a: (0.24, 0.2, 0.42), 2, 5, 0.4)
                z -= h + 0.07
    # spine
    tube([(0, 0.1, lo - 0.1), (0, 0.1, mid), (0, 0.1, hi + 0.12)], lambda t: 0.16, lambda t, a: lerp(navy, night, t * 0.5), 30, 12)
    for z in (lo + 0.1, mid - 0.4, mid + 0.4, hi - 0.1):
        turned([(-0.06, 0.15, umber), (-0.04, 0.2, gold), (0.04, 0.2, bright), (0.06, 0.15, umber)], z, 1, 1, 16, "metal", 0, 0.1)
    for s in (1, -1):
        horn([(s * 0.05, 0.08, hi + 0.02), (s * 0.24, 0.08, hi + 0.42), (s * 0.72, 0.05, hi + 0.72), (s * 1.12, 0, hi + 0.56), (s * 1.16, -0.05, hi + 0.22)], 0.15, 6, 44)
        # gold corners
        for z in (lo, hi):
            up = 1 if z == lo else -1
            corner = lambda p, s=s, z=z, up=up: np.maximum(box(lie(p), (W / 2 + 0.04, 0.06, mid), (W / 2 + 0.04, 0.115, (hi - lo) / 2 + 0.04), 0.05), np.maximum(-s * p[:, 0], (W - 0.42) + (p[:, 2] - z) * up - np.abs(p[:, 0]) + 0.0))
            x0, x1 = sorted((s * (W - 0.55), s * (W + 0.2)))
            sculpt(corner, (x0, -0.75, z - 0.1 if up > 0 else z - 0.75), (x1, 0.1, z + 0.75 if up > 0 else z + 0.1), paint(gold, bright, umber, lo, hi), 0.03, 500, "metal")
    # one blue ribbon, and the eye that names every spirit, set in the spine
    tube([(0.03, -0.06, hi - 0.2), (0.1, -0.33, mid), (0.05, -0.2, lo - 0.05), (0.16, -0.12, lo - 0.5), (0.08, -0.1, lo - 0.85)], lambda t: 0.085, lambda t, a: lerp((0.35, 0.65, 1), (0.1, 0.2, 0.7), t), 40, 8, 0.2)
    turned([(-0.22, 0.02, umber), (-0.17, 0.17, gold), (0, 0.25, bright), (0.17, 0.17, gold), (0.22, 0.02, umber)], hi + 0.2, 1, 0.6, 20, "metal", 0, 0.02)
    turned([(-0.14, 0.01, (0.3, 0.65, 1)), (-0.09, 0.12, (0.3, 0.65, 1)), (0, 0.16, (0.6, 0.85, 1)), (0.09, 0.12, (0.3, 0.65, 1)), (0.14, 0.01, (0.3, 0.65, 1))], hi + 0.2, 1, 0.7, 16, "glow", 0, -0.09)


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
    wrap(z0, z1, rx, ry, skin, cloth, fold)
    for z, up in ((-0.2, 1), (-2.42, -1)):
        turned([(-0.1, 0.17 if up > 0 else 0.13, umber), (-0.07, 0.2, gold), (0.07, 0.2, gold), (0.1, 0.18, bright)], z, 1, 0.8, 20, "metal")
    # one cord, one tassel
    red, dim = (0.82, 0.1, 0.13), (0.36, 0.03, 0.09)
    tube([(0, 0, -2.5), (0.1, -0.03, -2.66), (0.2, -0.03, -2.86), (0.2, 0, -3.02)], lambda t: 0.028, lambda t, a: red, 12, 7)
    turned([(0.08, 0.02, bright), (0.06, 0.055, gold), (0, 0.07, bright), (-0.06, 0.05, umber)], -3.04, 1, 1, 12, "metal", 0.2)
    turned([(0, 0.04, dim), (-0.08, 0.06, red), (-0.35, 0.08, red), (-0.66, 0.11, dim), (-0.67, 0.02, dim)], -3.08, 1, 1, 12, "body", 0.2)


# ---- the demon: a horned mask of a face. Its jaw is a part of its own, hinged at JAW, below the ears
JAW = (0, 0.12, -0.02)
SKIN = ((0.62, 0.05, 0.07), (1, 0.36, 0.2), (0.16, 0.015, 0.06))
GUM = np.array((0.3, 0.012, 0.045))


def fold(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def flesh(z0, z1, inside):
    """the skin finish, and a wet dark red wherever inside(folded points) is below zero"""
    skin = paint(*SKIN, z0, z1)

    def f(P, N, bump):
        wet = np.clip(-inside(fold(P)) / 0.05, 0, 1)[:, None]
        brow = np.clip(-cord(fold(P), [(0.15, -0.68, 0.9), (0.27, -0.6, 1.04), (0.42, -0.45, 1.08)], [0.05, 0.1, 0.02]) / 0.04, 0, 1)[:, None]
        return (skin(P, N, bump) * (1 - wet) + GUM * wet) * (1 - 0.8 * brow)

    return f


def palate(p):
    return ball(p, (0, -0.28, -0.48), (0.56, 0.68, 0.42))


def oni_skull(c):
    def f(p):
        p = fold(p)
        d = ball(p, (0, 0.15, 0.48), (0.68, 0.76, 0.84))
        d = join(d, ball(p, (0, -0.36, 0.04), (0.58, 0.46, 0.46)), 0.16)
        d = join(d, ball(p, (0.58, -0.44, 0.02), (0.17, 0.27, 0.15)), 0.1)  # cheekbone
        d = join(d, cord(p, [(0.62, -0.25, -0.02), (0.66, 0.08, -0.02)], [0.13, 0.13]), 0.12)  # down to the hinge
        d = cut(d, cord(p, [(0.17, -0.92, 0.17), (0.36, -0.86, 0.2), (0.6, -0.62, 0.27)], [0.09, 0.15, 0.09]), 0.06)  # eye pit
        d = join(d, cord(p, [(0.05, -0.86, 0.2), (0.2, -0.93, 0.37), (0.46, -0.8, 0.53), (0.68, -0.52, 0.5), (0.76, -0.32, 0.3)], [0.1, 0.13, 0.15, 0.13, 0.08]), 0.07)  # brow roll
        d = join(d, cord(p, [(0.03, -0.72, 0.4), (0.13, -0.74, 0.62), (0.32, -0.62, 0.76), (0.6, -0.3, 0.72)], [0.06, 0.08, 0.08, 0.05]), 0.13)  # second roll
        d = join(d, cord(p, [(0.03, -0.76, 0.4), (0.1, -0.6, 0.85), (0.24, -0.26, 1.24)], [0.05, 0.055, 0.04]), 0.16)  # peak
        d = join(d, cord(p, [(0.16, -0.88, 0.05), (0.38, -0.78, 0.03), (0.6, -0.54, 0.14)], [0.05, 0.07, 0.05]), 0.06)  # lower lid
        d = join(d, cord(p, [(0, -0.8, 0.3), (0, -1.03, 0.14), (0, -1.12, -0.07)], [0.11, 0.11, 0.13]), 0.09)  # nose
        d = join(d, ball(p, (0.18, -0.93, -0.09), (0.14, 0.14, 0.1)), 0.06)
        d = cut(d, ball(p, (0.12, -1.07, -0.17), (0.065, 0.1, 0.05)), 0.02)
        d = join(d, cord(p, [(0.2, -0.88, 0.0), (0.42, -0.78, -0.12), (0.62, -0.5, -0.12), (0.7, -0.28, 0.03)], [0.05, 0.08, 0.08, 0.05]), 0.07)  # snarl fold
        d = join(d, cord(p, [(0, -0.9, -0.3), (0.26, -0.86, -0.27), (0.5, -0.62, -0.25), (0.66, -0.32, -0.13), (0.7, -0.08, 0.0)], [0.09, 0.1, 0.09, 0.07, 0.05]), 0.04)  # lip, far up the cheek
        d = join(d, ball(p, (0, 0.3, -0.3), (0.62, 0.24, 0.5)), 0.1)  # the back of the mouth
        d = cut(d, palate(p), 0.03)
        ear = cord(p, [(0.66, 0.16, 0.1), (0.88, 0.2, 0.3), (1.02, 0.26, 0.62), (1.14, 0.36, 1.0)], [0.12, 0.17, 0.12, 0.012])
        d = join(d, ear, 0.05)
        return cut(d, cord(p, [(0.8, 0.02, 0.18), (0.95, 0.06, 0.4), (1.05, 0.16, 0.7)], [0.03, 0.08, 0.015]), 0.04)

    sculpt(f, (-1.3, -1.4, -0.6), (1.3, 1.1, 1.5), flesh(-0.6, 1.1, palate), 0.026, 8400)
    hair()
    for s in (1, -1):
        longhorn([(s * 0.42, -0.28, 0.98), (s * 0.78, -0.36, 1.12), (s * 1.12, -0.36, 1.5), (s * 1.28, -0.28, 2.05), (s * 1.2, -0.16, 2.7)], 0.25)
        tube([(s * 0.19, -0.87, 0.14), (s * 0.37, -0.82, 0.18), (s * 0.57, -0.62, 0.27)], lambda t: 0.062 * math.sin(math.pi * (0.04 + 0.92 * t)) ** 0.7, lambda t, a: (1, 0.82, 0.3), 14, 10, 1, "glow")
        for x, y, z, L, r in ((0.08, -0.87, -0.34, 0.2, 0.085), (0.23, -0.84, -0.33, 0.22, 0.085), (0.38, -0.73, -0.31, 0.44, 0.1), (0.5, -0.58, -0.28, 0.2, 0.075), (0.58, -0.43, -0.23, 0.18, 0.07), (0.63, -0.28, -0.17, 0.15, 0.06)):
            tooth(s * x, y, z, -L, r, s)
    sculpt(lambda p: ball(p, (0, 0.33, -0.42), (0.3, 0.1, 0.2)), (-0.4, 0, -0.7), (0.4, 0.5, -0.1), lambda P, N, bump: np.tile((1, 0.5, 0.12), (len(P), 1)), 0.05, 300, "glow")  # the throat burns


def longhorn(pts, r):
    """a smooth horn: dark where it grows, ivory at the point"""
    dark, mid, tip = (0.13, 0.05, 0.08), (0.6, 0.36, 0.27), (1, 0.94, 0.8)
    tube(pts, lambda t: r * (1 - t) ** 0.7 * (1 + 0.035 * max(0, 1 - 1.6 * t) * math.cos(t * 44)), lambda t, a: lerp(lerp(dark, mid, ease(t * 2)), tip, ease(t * 1.9 - 0.75)), 48, 16)


def hair():
    """swept back in long locks from the temples, the ends still burning"""
    locks = []
    for k in range(15):
        t = k / 14
        x, y, z = 0.08 + 0.62 * math.sin(t * 1.75), -0.16 + 0.36 * t, 1.3 - 1.25 * t**1.35
        L = (1.5, 2.0, 1.65, 2.2, 1.75)[k % 5] * (1.12 - 0.2 * t)
        out, lift = 0.05 + 0.24 * t, 0.42 * (1 - t) - 0.3 * t
        wave = 0.09 if k % 2 else -0.07
        line = [(x * 0.95, y, z), (x + out * 0.4, y + 0.36 * L, z + 0.06 + lift * 0.4), (x + out * 0.8 + wave, y + 0.7 * L, z - 0.06 + lift * 0.5), (x + out * 1.3 - wave, y + L, z + 0.2 + lift * 1.2)]
        locks.append((line, [0.08, 0.12, 0.1, 0.028]))

    def f(p):
        p = fold(p)
        d = ball(p, (0, 0.4, 0.5), (0.7, 0.62, 0.84))
        for line, radii in locks:
            d = join(d, cord(p, line, radii, 12), 0.02)
        return d

    def tone(P, N, bump):
        t = np.clip((P[:, 1] - 0.9) / 1.4, 0, 1)[:, None]
        a, b, c = (np.array(k) for k in ((0.09, 0.03, 0.08), (0.55, 0.04, 0.06), (1, 0.5, 0.14)))
        col = np.where(t < 0.5, a + (b - a) * t * 2, b + (c - b) * (t * 2 - 1))
        return np.clip(col * (1 + 0.6 * np.clip(bump, -0.8, 1)[:, None]), 0, 1)

    sculpt(f, (-1.7, -0.4, -0.7), (1.7, 2.9, 2.3), tone, 0.03, 6700)


def tooth(x, y, z, L, r, s):
    base, light, dark = IVORY
    tube([(x, y, z), (x + s * r * 0.35, y - r * 0.5, z + L * 0.5), (x + s * r * 0.1, y - r * 0.15, z + L)], lambda t: r * (1 - t) ** 0.55 * (0.85 + 0.6 * t), lambda t, a: lerp(lerp(dark, base, ease(t * 3)), light, ease(t * 1.5 - 0.5)), 10, 8)


def oni_jaw(c):
    def floor(p):
        return ball(p, (0, -0.2, -0.42), (0.55, 0.62, 0.36))

    def f(p):
        p = fold(p)
        d = cord(p, [(0.66, 0.12, -0.02), (0.66, -0.1, -0.4), (0.58, -0.5, -0.7), (0.32, -0.82, -0.82), (0, -0.88, -0.8)], [0.14, 0.2, 0.18, 0.17, 0.18])
        d = join(d, ball(p, (0, -0.36, -0.74), (0.5, 0.52, 0.17)), 0.12)
        d = join(d, cord(p, [(0, -0.94, -0.84), (0.0, -1.0, -0.98), (0, -1.02, -1.04)], [0.18, 0.18, 0.13]), 0.14)  # the chin juts
        d = join(d, cord(p, [(0, -0.97, -1.0), (0.27, -0.86, -0.97)], [0.14, 0.13]), 0.14)
        d = join(d, cord(p, [(0, -0.98, -0.66), (0.28, -0.9, -0.65), (0.52, -0.62, -0.54), (0.68, -0.3, -0.34)], [0.09, 0.09, 0.075, 0.04]), 0.03)  # lower lip
        d = cut(d, floor(p), 0.03)
        return join(d, cord(p, [(0, 0.02, -0.62), (0, -0.35, -0.6), (0, -0.7, -0.58)], [0.2, 0.17, 0.07]), 0.03)  # tongue

    sculpt(f, (-0.95, -1.3, -1.45), (0.95, 0.35, 0.15), flesh(-1.35, -0.1, floor), 0.028, 5000)
    for s in (1, -1):
        for x, y, z, L, r in ((0.08, -0.88, -0.62, 0.17, 0.08), (0.22, -0.84, -0.62, 0.17, 0.08), (0.48, -0.6, -0.54, 0.18, 0.075), (0.57, -0.44, -0.47, 0.16, 0.065), (0.62, -0.28, -0.38, 0.14, 0.055)):
            tooth(s * x, y, z, L, r, s)
        # a tusk at each side, curling out over the upper lip
        base, light, dark = IVORY
        tube([(s * 0.36, -0.8, -0.62), (s * 0.45, -0.96, -0.42), (s * 0.58, -1.0, -0.18), (s * 0.74, -0.92, -0.02)], lambda t: 0.105 * (1 - t) ** 0.6, lambda t, a: lerp(lerp(dark, base, ease(t * 3)), light, ease(t * 1.5 - 0.5)), 20, 10)


def oni(c, deg=12):
    """picture only: both parts together, mouth open"""
    oni_jaw(c)
    a = math.radians(deg)
    for k, (vs, *rest) in enumerate(MESH):
        MESH[k] = ([(x, JAW[1] + (y - JAW[1]) * math.cos(a) - (z - JAW[2]) * math.sin(a), JAW[2] + (y - JAW[1]) * math.sin(a) + (z - JAW[2]) * math.cos(a)) for x, y, z in vs], *rest)
    oni_skull(c)


def oni_wide(c):
    oni(c, 58)


STEEL, GOLD = (0.78, 0.83, 0.93), (1, 0.66, 0.16)
D["dyrnwyn"] = (dyrnwyn, "Copper Sword", "Sword", 1, "", "A plain sword. It has never failed anyone.", STEEL, GOLD, (0.3, 0.17, 0.12), (1, 0.7, 0.4), "", ())
D["yuki"] = (yuki, "Steel Katana", "Katana", 3, "", "It leaves the sheath once. That is usually enough.", STEEL, STEEL, (0.1, 0.16, 0.38), (0.85, 0.93, 1), "", ("dyrnwyn",))
D["vasilisa"] = (vasilisa, "Vasilisa's Lantern", "Staff", 4, "Russia", "A girl carried fire home from the witch's house. The fire still goes looking for the cruel.", (0.4, 0.24, 0.18), STEEL, (0.4, 0.24, 0.18), (0.7, 1, 0.25), "", ("dyrnwyn", "stymph"))
D["noon"] = (noon, "Midday Scythe", *D["noon"][2:])
D["baize"] = (baize, *D["baize"][1:])
D["doji"] = (doji, *D["doji"][1:])


def rock(c):
    """a broken stone, one unit across: flat chipped faces, nearly white, so the game can give it the colour of the ground"""
    rng = np.random.default_rng(5)
    ways = rng.normal(size=(15, 3))
    ways /= np.linalg.norm(ways, axis=1)[:, None]
    far = 0.3 + 0.16 * rng.random(15)
    stretch = np.array((1.0, 0.85, 1.2))
    sculpt(lambda p: ((p * stretch) @ ways.T - far).max(axis=1), (-0.8,) * 3, (0.8,) * 3, paint((0.62, 0.6, 0.6), (1, 0.98, 0.95), (0.4, 0.38, 0.4), -0.5, 0.5), 0.035, 260)


SPIRITS = {
    "rock": (rock, "Broken stone", "Spirit", 10, "Japan", "", STEEL, GOLD, INK, CORE, "", ()),
    "oni_skull": (oni_skull, "Demon head", "Spirit", 10, "Japan", "", STEEL, GOLD, INK, CORE, "", ()),
    "oni_jaw": (oni_jaw, "Demon jaw", "Spirit", 10, "Japan", "", STEEL, GOLD, INK, CORE, "", ()),
}


def page(c):
    """one loose page of the Bai Ze Codex, curling as it flies"""
    def at(x, z, lift=0.0):
        return (x, -0.34 * math.sin(math.pi * (x + 0.75) / 1.5) + 0.12 * math.sin(2.2 * z) - lift, z)

    for x0, x1, r, col in ((-0.75, 0.75, 0.028, (0.95, 0.9, 0.78)),):
        n = 12
        for k in range(n):
            x = x0 + (x1 - x0) * (k + 0.5) / n
            tube([at(x, -1 + j * 0.2) for j in range(11)], lambda t: (x1 - x0) / n * 0.62, lambda t, a: col, 2, 8, 0.3)
    for s in (1, -1):
        tube([at(s * 0.76, -1.02 + j * 0.204) for j in range(11)], lambda t: 0.035, lambda t, a: (1, 0.72, 0.28), 2, 6)
    for lift in (0.05, -0.05):
        for k in range(5):
            x = -0.5 + 0.25 * k
            z = 0.8
            for j in range(6):
                h = 0.12 + 0.14 * ((k * 5 + j * 3) % 4) / 3
                if (k + j * 2) % 8 != 7:
                    tube([at(x, z, lift), at(x + 0.01, z - h, lift)], lambda t: 0.034, lambda t, a: (0.16, 0.3, 0.75), 2, 5, 0.5)
                z -= h + 0.09


SPIRITS["page"] = (page, "Loose page", "Spirit", 5, "China", "", STEEL, GOLD, INK, CORE, "", ())
D.update(SPIRITS)
SHOWN = {"oni": (oni, "Demon", *SPIRITS["oni_skull"][2:]), "oni_wide": (oni_wide, "Demon, wide", *SPIRITS["oni_skull"][2:])}  # pictures only

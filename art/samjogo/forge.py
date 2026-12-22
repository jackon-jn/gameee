"""Smooth shapes with painted corners for the remade weapons.

Two ways to make a part: `loft` skins a row of rings (blades, grips, horns), `sculpt` skins a distance field (heads, fists).
Drawing axes as in solid.py: x across, z along the blade, the front looks toward -y. Every part lands in MESH as
(points, faces, a colour for each point, kind).
"""
import math

import bpy
import numpy as np
import openvdb

MESH = []


def lerp(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def ease(t):
    t = min(1, max(0, t))
    return t * t * (3 - 2 * t)


def curve(pts, n):
    """a smooth line through all the points"""
    p = [np.array(q, float) for q in pts]
    p = [2 * p[0] - p[1], *p, 2 * p[-1] - p[-2]]
    out = []
    for i in range(n + 1):
        t = i / n * (len(p) - 3)
        k = min(int(t), len(p) - 4)
        t -= k
        a, b, c, d = p[k : k + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    return out


def loft(rings, cols, kind="body"):
    n = len(rings[0])
    vs = [tuple(map(float, p)) for r in rings for p in r]
    cs = [tuple(c) for r in cols for c in r]
    fs = [(k * n + i, k * n + (i + 1) % n, k * n + n + (i + 1) % n, k * n + n + i) for k in range(len(rings) - 1) for i in range(n)]
    fs += [tuple(range(n)), tuple(range(len(vs) - 1, len(vs) - n - 1, -1))]
    MESH.append((vs, fs, cs, kind))


def tube(pts, radius, colour, n=40, sides=12, flat=1.0, kind="body", face=(0, -1, 0), power=1.0):
    """a round bar along a curve. radius(t) and colour(t, angle) are functions; flat squeezes it toward `face`"""
    p = curve(pts, n)
    rings, cols = [], []
    for i in range(n + 1):
        d = p[min(i + 1, n)] - p[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        f = face(i / n) if callable(face) else np.array(face, float)
        side = np.cross(d, f)
        side /= np.linalg.norm(side) or 1
        out = np.cross(side, d)
        r = max(radius(i / n), 0.003)
        ring, col = [], []
        for j in range(sides):
            a = 2 * math.pi * j / sides
            ca, sa = math.cos(a), math.sin(a)
            ca, sa = math.copysign(abs(ca) ** power, ca), math.copysign(abs(sa) ** power, sa)
            ring.append(p[i] + side * r * ca + out * r * flat * sa)
            col.append(colour(i / n, a))
        rings.append(ring)
        cols.append(col)
    loft(rings, cols, kind)


def turned(rows, z0=0.0, rx=1.0, ry=1.0, sides=24, kind="body", x=0.0, y=0.0):
    """a turned part: rows of (height, radius, colour)"""
    A = [2 * math.pi * j / sides for j in range(sides)]
    loft(
        [[(x + r * rx * math.cos(a), y + r * ry * math.sin(a), z0 + z) for a in A] for z, r, _ in rows],
        [[c] * sides for _, _, c in rows],
        kind,
    )


# ---- distance fields: p is an array of points, the answer is the distance to the surface
def ball(p, c, r):
    r = np.array(r if hasattr(r, "__len__") else (r,) * 3, float)
    q = (p - np.array(c, float)) / r
    k0 = np.linalg.norm(q, axis=1)
    k1 = np.linalg.norm(q / r, axis=1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


def cord(p, pts, radii, n=14):
    """a bar along a curve, its thickness going through the given radii"""
    c = curve(pts, n) if len(pts) > 2 else [np.array(q, float) for q in pts]
    R = np.interp(np.linspace(0, 1, len(c)), np.linspace(0, 1, len(radii)), radii)
    best = np.full(len(p), 1e9)
    for a, b, ra, rb in zip(c, c[1:], R, R[1:]):
        ab = b - a
        t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
        best = np.minimum(best, np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t))
    return best


def join(a, b, k=0.08):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def cut(a, b, k=0.05):
    return -join(-a, b, k)


def sculpt(field, lo, hi, colour, step=0.035, tris=6000, kind="body", soft=1):
    """skin a field. colour(points, normals, bump) paints it; bump > 0 on ridges and < 0 in creases"""
    lo, hi = np.array(lo, float), np.array(hi, float)
    size = np.ceil((hi - lo) / step).astype(int) + 1
    grid = np.stack(np.meshgrid(*[np.arange(s) for s in size], indexing="ij"), -1).reshape(-1, 3) * step + lo
    d = np.concatenate([field(grid[i : i + 400000]) for i in range(0, len(grid), 400000)]).reshape(size)
    g = openvdb.FloatGrid(10.0)
    g.copyFromArray(d.astype(np.float32))
    pts, quads = g.convertToQuads(0.0)
    pts = pts * step + lo
    me = bpy.data.meshes.new("s")
    me.from_pydata(pts.tolist(), [], quads.tolist())
    ob = bpy.data.objects.new("s", me)
    bpy.context.scene.collection.objects.link(ob)
    if soft:
        m = ob.modifiers.new("smooth", "SMOOTH")
        m.factor, m.iterations = 0.5, soft
    m = ob.modifiers.new("less", "DECIMATE")
    m.ratio = min(1, tris / (2 * len(quads)))
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    P = np.array([v.co[:] for v in ev.vertices])
    N = np.array([v.normal[:] for v in ev.vertices])
    e = 0.05
    bump = np.clip((field(P + N * e) + field(P - N * e)) / e * 1.6, -1, 1)
    C = np.clip(colour(P, N, bump), 0, 1)
    MESH.append((P.tolist(), [tuple(f.vertices) for f in ev.polygons], [tuple(c) for c in C.tolist()], kind))
    bpy.data.objects.remove(ob)


def paint(base, light, dark, z0, z1):
    """the house finish: dark low, bright high, ridges caught by light, creases deep but never black"""
    base, light, dark = (np.array(c, float) for c in (base, light, dark))

    def f(P, N, bump):
        t = np.clip((P[:, 2] - z0) / (z1 - z0), 0, 1)[:, None]
        c = dark * (1 - t) + base * t
        up, down = np.clip(bump, 0, 1)[:, None], np.clip(-bump, 0, 1)[:, None]
        c = c + (light - c) * up * 0.75
        return c + (dark * 0.7 - c) * down * 0.8

    return f

"""Solid, bevelled parts for the weapon designs. Every part goes into PARTS as (vertices, faces, face colours, kind)."""
import math

cos = lambda a: math.cos(math.radians(a))
sin = lambda a: math.sin(math.radians(a))
TF = [1, 0, 0, 0, 1]  # scale, tilt, x, z, mirror
PARTS = []
OPT = {"dual": False}  # dual weapons are drawn as a pair; keep one, untransformed
METAL = set()  # colours that shine


def T(*c):
    return ("body", tuple(c))


def Gl(c, s=1.15):
    return ("glow", tuple(c))


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def obj(vs, fs, m, tint=None):
    k, a, dx, dz, mx = TF
    if OPT["dual"]:
        if dx == 0 or mx < 0:
            return
        k, a, dx, dz, mx = 1, 0, 0, 0, 1
    ca, sa = math.cos(a), math.sin(a)
    kind, c = m
    if kind == "body" and c in METAL:
        kind = "metal"
    tint = tint or [0] * len(fs)
    if kind == "glow":
        tint = [0] * len(fs)
    cols = [mix(c, (1, 1, 1), t) if t > 0 else mix(c, (0.02, 0.01, 0.08), -t) for t in tint]
    ys = [v[1] for v in vs]
    sides = (1, -1) if (min(ys) + max(ys)) / 2 < -0.06 else (1,)  # front decoration shows on the back too
    for side in sides:
        w = [(mx * k * (v[0] * ca + v[2] * sa) + dx, v[1] * k * side, k * (-v[0] * sa + v[2] * ca) + dz) for v in vs]
        PARTS.append((w, [tuple(f) for f in fs], cols, kind))


# cross-sections: (across, thickness, tint of the strip that starts here)
BLADE = [(-1, 0, 0.45), (-0.74, 0.62, 0.0), (-0.3, 1, -0.18), (0, 0.72, -0.18), (0.3, 1, 0.0), (0.74, 0.62, 0.45)]
LEAF = [(-1, 0, 0.16), (-0.45, 0.8, -0.05), (0.0, 1, -0.05), (0.45, 0.8, 0.16)]
THIN = [(-1, 0, 0), (0, 1, 0)]


def loop(half):
    """close a half profile into a full ring of points"""
    top = [(x, h, t) for x, h, t in half]
    last = (1, 0, half[-1][2])
    under = [(x, -h, half[i - 1][2] if i else half[0][2]) for i, (x, h, t) in list(enumerate(half))[:0:-1]]
    return top + [last] + under


ROUND = [(-math.cos(i * math.pi / 5), math.sin(i * math.pi / 5), 0) for i in range(10)]

HEX = [(-math.cos(i * math.pi / 3), math.sin(i * math.pi / 3), 0) for i in range(6)]


def sweep(P, W, m, t=0.35, y=0, line=True):
    P = [(p[0], p[1]) for p in P]
    wide = max(W)
    if t >= 0.6:
        prof = ROUND if wide > 0.14 else (HEX if wide > 0.05 else ROUND[::3])
    elif wide >= 0.2 and len(P) > 8:
        prof = loop(BLADE)
    elif wide >= 0.07:
        prof = loop(LEAF)
    else:
        prof = loop(THIN)
    n = len(prof)
    vs, fs, ts = [], [], []
    for i, p in enumerate(P):
        a, b = P[max(i - 1, 0)], P[min(i + 1, len(P) - 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        d = math.hypot(dx, dz) or 1
        nx, nz = dz / d, -dx / d
        w = max(W[i], 0.006)
        h = max(w * t, 0.005) if t > 0 else -t
        for q, e, _ in prof:
            vs.append((p[0] + nx * w * q, y - h * e, p[1] + nz * w * q))
        if i:
            k = n * i
            for j in range(n):
                fs.append((k - n + j, k - n + (j + 1) % n, k + (j + 1) % n, k + j))
                ts.append(prof[j][2])
    e = len(vs) - n
    fs += [tuple(range(n)), tuple(range(len(vs) - 1, e - 1, -1))]
    ts += [0, 0]
    obj(vs, fs, m, ts)


def lathe(rings, m, x=0, y=0, z=0, axis="z", n=16):
    """turned shape: rings of (distance along the axis, radius)"""
    vs, fs = [], []
    for d, r in rings:
        for i in range(n):
            u, v = r * cos(i * 360 / n), r * sin(i * 360 / n)
            vs.append((x + u, y + v, z + d) if axis == "z" else (x + u, y + d, z + v))
    for k in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            fs.append((k * n + i, k * n + j, k * n + n + j, k * n + n + i))
    fs += [tuple(range(n)), tuple(range(len(vs) - n, len(vs)))]
    obj(vs, fs, m)


def band(z, rx, ry, h, m):
    """a flat wrap around an arm"""
    vs, fs = [], []
    for q, k in ((-h, 0.96), (-h * 0.6, 1.05), (h * 0.6, 1.05), (h, 0.96)):
        vs += [(rx * k * cos(i * 18), ry * k * sin(i * 18), z + q + 0.12 * rx * cos(i * 18)) for i in range(20)]
    for k in range(3):
        fs += [(k * 20 + i, k * 20 + (i + 1) % 20, k * 20 + 20 + (i + 1) % 20, k * 20 + 20 + i) for i in range(20)]
    obj(vs, fs, m)


def rod(z0, z1, r, m, x=0):
    b = min(r * 0.35, (z1 - z0) * 0.35)
    lathe([(z0, r - b), (z0 + b, r), (z1 - b, r), (z1, r - b)], m, x, n=12)


def disc(x, z, r, m, y=-0.3, d=0.1, line=True, n=20):
    n = max(8, min(28, int(6 + r * 22)))
    b = min(d * 0.45, r * 0.3)
    rings = [(0, r * 0.8), (d * 0.5, r)] if r < 0.13 else [(0, r * 0.72), (b * 0.5, r - b * 0.6), (d * 0.6, r), (d, r * 0.97)]
    lathe(rings, m, x, y, z, "y", n)


def gem(x, z, r, m, h=1.4, y=-0.25, line=True):
    n = 8
    vs, fs, ts = [], [], []
    for q, k in ((-1, 0.12), (-0.45, 0.82), (0.45, 0.82), (1, 0.12)):
        for i in range(n):
            a = i * 360 / n + 22.5
            vs.append((x + r * k * cos(a), y + r * 0.8 * k * sin(a), z + r * h * q))
    for k in range(3):
        for i in range(n):
            j = (i + 1) % n
            fs.append((k * n + i, k * n + j, k * n + n + j, k * n + n + i))
            ts.append((0.3, 0.0, 0.15)[(i + k) % 3])
    fs += [tuple(range(n)), tuple(range(3 * n, 4 * n))]
    obj(vs, fs, m, ts + [0, 0.4])


def ring(x, z, r, w, m, a0=0, a1=360, y=0.3, line=True, taper=False):
    n = max(8, int(abs(a1 - a0) / 360 * (16 + r * 14)))
    A = [a0 + (a1 - a0) * i / n for i in range(n + 1)]
    W = [w * (max(0, math.sin(math.pi * i / n)) ** 0.7 if taper else 1) for i in range(n + 1)]
    sweep([(x + r * cos(a), z + r * sin(a)) for a in A], W, m, 0.45 if taper and w > 0.07 else 0.8, y)


def bez(a, b, c, n=14):
    out = []
    for i in range(n + 1):
        t = i / n
        out.append(tuple(p * (1 - t) ** 2 + q * 2 * t * (1 - t) + s * t * t for p, q, s in zip(a, b, c)))
    return out


def feather(a, b, c, w, m, y=0, both=True, t=0.35):
    W = [w * (math.sin(math.pi * min(1, (i / 14) * 0.75 + 0.25))) ** 0.8 if i < 14 else 0 for i in range(15)]
    for s in (1, -1) if both else (1,):
        sweep([(p[0] * s, p[1]) for p in bez(a, b, c)], W, m, t, y)


def quad(P, m, y, d=0.1, line=True):
    n = len(P)
    vs = [(x, y + q, z) for q in (0, d) for x, z in P]
    fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    fs += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    obj(vs, fs, m)


def bolt(a, b, m, sd, w=0.05, j=0.28):
    import random

    random.seed(sd)
    dx, dz = b[0] - a[0], b[1] - a[1]
    d = math.hypot(dx, dz)
    P = []
    for i in range(10):
        k = random.uniform(-j, j) if 0 < i < 9 else 0
        P.append((a[0] + dx * i / 9 + dz / d * k, a[1] + dz * i / 9 - dx / d * k))
    sweep(P, [w * (1 - 0.8 * i / 9) for i in range(10)], m, 0.4, -0.5)

"""Citadel landmark kit (Gameeee, south-east of spawn): data-driven from greybox.json. Rock terraces, octagonal curtain walls with
crenellations and gatehouses, round wall towers with stepped slate roofs, nave, stepped main spire + four needles, balcony ring,
flying arches, viaduct causeways, ramps, arrival plaza. Kit origin = Roblox (2150, 0, -2150); Blender = (X-2150, -(Z+2150), Y).
Run: blender -b --python art/lm_citadel/build.py -> art/export/lm_citadel.glb, renders art/renders/lm_citadel_*.png, check printout."""
import bpy, bmesh, math, os, sys, json, time
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "lib"))
from common import Asset, reset, export_glb, material, uv_box, RENDERS  # noqa: E402
import geo  # noqa: E402

T0 = time.time()
PI = math.pi
CX, CZ = 2150, -2150
Z3 = Vector((0, 0, 1))
reset()


def rb(x, y, z):
    return Vector((x - CX, -(z - CZ), y))


# ------------------------------------------------------------------ greybox
class G:
    def __init__(s, p):
        c = p["cf"]
        s.n, s.path, s.col, s.cls = p["n"], p["path"], p["col"], p["cls"]
        s.s = Vector(p["s"])
        s.c = rb(c[0], c[1], c[2])
        s.ax = [Vector((c[3 + i], -c[9 + i], c[6 + i])) for i in range(3)]
        s.cyl = "Cylinder" in s.cls
        s.skip = ("Lift" in s.path) or s.n in ("Beacon", "BeaconBeam", "FogSea", "CloudBelt1600")
        if s.cyl:
            s.axis = s.ax[0] if s.ax[0].z >= 0 else -s.ax[0]
            s.hl, s.r = s.s.x / 2, s.s.y / 2
            ext = abs(s.axis.z) * s.hl + s.r * math.sqrt(max(0.0, 1 - s.axis.z ** 2))
        else:
            s.h = [s.s.x / 2, s.s.y / 2, s.s.z / 2]
            ext = sum(abs(s.ax[i].z) * s.h[i] for i in range(3))
        s.y0, s.y1 = s.c.z - ext, s.c.z + ext
        s.fp = None


def hull(pts):
    pts = sorted(set((round(p[0], 3), round(p[1], 3)) for p in pts))
    def cr(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cr(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cr(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def box_corners(g):
    return [g.c + g.ax[0] * (sx * g.h[0]) + g.ax[1] * (sy * g.h[1]) + g.ax[2] * (sz * g.h[2])
            for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]


def dist_hull(poly, p):
    inside, best = True, 1e9
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        ex, ey, px, py = b[0] - a[0], b[1] - a[1], p[0] - a[0], p[1] - a[1]
        if ex * py - ey * px < 0:
            inside = False
        t = max(0, min(1, (px * ex + py * ey) / (ex * ex + ey * ey + 1e-9)))
        best = min(best, math.hypot(px - t * ex, py - t * ey))
    return 0.0 if inside else best


def fp_dist(g, p):
    """distance from point p (x, y) to the XZ footprint of greybox part g (0 inside)."""
    if g.cyl and abs(g.axis.z) > 0.99:
        return max(0.0, math.hypot(p[0] - g.c.x, p[1] - g.c.y) - g.r)
    if g.fp is None:
        if g.cyl:
            pts = [g.c + g.axis * (sa * g.hl) + (Vector((math.cos(t), math.sin(t), 0)) * g.r) for sa in (-1, 1) for t in [i * PI / 8 for i in range(16)]]
        else:
            pts = box_corners(g)
        g.fp = hull(pts)
    return dist_hull(g.fp, p)


PARTS = [G(p) for p in json.load(open(os.path.join(HERE, "greybox.json")))["parts"]]
COL = [g for g in PARTS if g.col]
by = {}
for g in PARTS:
    by.setdefault(g.n, []).append(g)
WALKWAYS = ["Terrace1", "Terrace2", "Terrace3", "ArrivalPlaza", "CausewayA", "CausewayB", "Ramp1", "Ramp1Landing", "Ramp2", "Ramp2Landing",
            "GateRamp", "GateRampLanding", "BalconyDeck", "GlideLip"]
FLOOR = {1: 200.0, 2: 330.0, 3: 460.0}


def near_part(p, m, y=None, skip=()):
    """True if (x, y) lies within m studs of the XZ footprint of any collidable greybox part (optionally with y overlap)."""
    for g in COL:
        if g in skip:
            continue
        if y is not None and not (g.y0 - m <= y <= g.y1 + m):
            continue
        if fp_dist(g, p) <= m:
            return True
    return False


# keep-clear boxes: (name, centre, axes(3 unit vectors), half sizes)
KEEP = []


def keep_box(name, c, ux, hx, hy, hz):
    ux = ux.normalized()
    uy = Z3
    uz = ux.cross(uy)
    KEEP.append((name, c, [ux, uy, uz], [hx, hy, hz]))


def d2(dx, dz):  # Roblox horizontal direction -> Blender
    return Vector((dx, -dz, 0))


for nm, (x, z), (dx, dz), w, y0, y1 in (
        ("Gate1 east", (2501.1, -2004.6), (0.38, -0.92), 36, 204, 266), ("Gate1 west", (1798.9, -2004.6), (0.38, 0.92), 56, 204, 266),
        ("Gate2 a", (2381.0, -2245.7), (-0.38, -0.92), 36, 331, 396), ("Gate2 b", (2054.3, -2381.0), (-0.92, 0.38), 36, 331, 396),
        ("Gate3", (2020.7, -2096.4), (0.38, 0.92), 36, 461, 526)):
    c = rb(x, (y0 + y1) / 2, z)
    keep_box(nm, c, d2(dx, dz), w / 2, (y1 - y0) / 2, 19)
KEEP.append(("SpireLift column", rb(2080, (455 + 1090) / 2, -2121), [Vector((1, 0, 0)), Vector((0, 1, 0)), Z3], [12, 12, 317.5]))
_gd = d2(-0.38, 0.92).normalized()  # glide-lip air box: 60 long along _gd, 40 wide, y 1058..1118
KEEP.append(("Glide-lip air", rb(2072.1, 1088, -1961.7), [_gd.cross(Z3) * -1, Z3, _gd], [20, 30, 30]))


def in_keep(p, m=0.25):
    for nm, c, ax, hs in KEEP:
        d = p - c
        if all(abs(d.dot(ax[i])) <= hs[i] + m for i in range(3)):
            return nm
    return None


def keep_hit(pts, m=0.25):
    """True if any point of a small primitive (or its centre) is inside / near a keep-clear box."""
    return any(in_keep(p, m) for p in pts)


# ------------------------------------------------------------------ primitives
ASSETS = {}


def asset(name):
    if name not in ASSETS:
        ASSETS[name] = Asset(name)
    return ASSETS[name]


BOXF = ((0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5))


def obox(A, s, c, ux, uy, uz, hx, hy, hz, bev=0.0, guard=True):
    """Oriented box (right-handed axes), half sizes h*. bev>0 chamfers the edges."""
    if (ux.cross(uy)).dot(uz) < 0:
        uz = -uz
    if guard and keep_hit([c + ux * a * hx + uy * b * hy + uz * d * hz for a in (-1, 0, 1) for b in (-1, 0, 1) for d in (-1, 0, 1)]):
        return None
    bm = A.bm(s)
    vs = [bm.verts.new(c + ux * (hx if i & 1 else -hx) + uy * (hy if i & 2 else -hy) + uz * (hz if i & 4 else -hz)) for i in range(8)]
    fs = [bm.faces.new([vs[i] for i in f]) for f in BOXF]
    if bev > 0 and min(hx, hy, hz) >= 1.5:
        es = list({e for f in fs for e in f.edges})
        bmesh.ops.bevel(bm, geom=es + vs, offset=min(bev, min(hx, hy, hz) * 0.8), segments=1, affect='EDGES')
    return vs


def hb(A, s, c, sx, sy, sz, rz=0.0, bev=0.0, guard=True):
    """Box by full sizes, rotated about Z by rz."""
    ux, uy = Vector((math.cos(rz), math.sin(rz), 0)), Vector((-math.sin(rz), math.cos(rz), 0))
    return obox(A, s, Vector(c), ux, uy, Z3, sx / 2, sy / 2, sz / 2, bev, guard)


def fbox(A, s, c, along, out, sa, so, z0, z1, bev=0.0, guard=True):
    """Box on a vertical facade: c = ground-plane point (xy), `along` horizontal unit vector, `out` outward unit; sizes along/out,
    z0..z1 height range (absolute)."""
    cc = Vector((c.x, c.y, (z0 + z1) / 2))
    return obox(A, s, cc, along, out, Z3, sa / 2, so / 2, (z1 - z0) / 2, bev, guard) if along.cross(out).z > 0 else \
        obox(A, s, cc, out, along, Z3, so / 2, sa / 2, (z1 - z0) / 2, bev, guard)


def lathe_ax(A, s, c, ax, e1, e2, prof, n=16, rot=0.0, flat=True, closed=False):
    """Revolve [(r, t)...] (t along ax, from c) around axis ax; e1, e2 span the cross plane. flat: r is the polygon apothem."""
    k = 1 / math.cos(PI / n) if flat else 1.0
    rings = [[c + ax * t + (e1 * math.cos(rot + 2 * PI * j / n) + e2 * math.sin(rot + 2 * PI * j / n)) * (r * k) for j in range(n)] for r, t in prof]
    geo._loft(A.bm(s), rings, closed, True)


X3, Y3 = Vector((1, 0, 0)), Vector((0, 1, 0))


def lathe(A, s, cx, cy, prof, n=16, rot=None, flat=True, closed=False):
    """Vertical lathe, profile [(r, z_abs)...], polygon apothem r (flat) so faces sit at r."""
    lathe_ax(A, s, Vector((cx, cy, 0)), Z3, X3, Y3, prof, n, PI / n if rot is None else rot, flat, closed)


def poly(A, s, pts, o, U, V, W, d, guard=True):
    """Prism: 2D polygon (u, v) in the plane spanned by U, V at o, extruded d along W (centred)."""
    if guard and keep_hit([o + U * u + V * v for u, v in pts[::max(1, len(pts) // 4)]] + [o + U * u + V * v + W * d / 2 for u, v in pts[::3]]):
        return
    fr = [o + U * u + V * v + W * (d / 2) for u, v in pts]
    bk = [o + U * u + V * v - W * (d / 2) for u, v in pts]
    geo._loft(A.bm(s), [fr, bk], False, True)


def arch_pts(hw, h, n=8, off=0.0):
    """Pointed arch from the left springing (-hw, 0) over the apex (0, h) to the right springing (hw, 0); off grows it outward."""
    R = (hw * hw + h * h) / (2 * hw)
    cxr = hw - R
    ta = math.atan2(h, -cxr)
    right = [(cxr + (R + off) * math.cos(ta * i / n), (R + off) * math.sin(ta * i / n)) for i in range(n + 1)]
    return [(-x, y) for x, y in right] + list(reversed(right[:-1]))


def facade(ang, rad, c=Vector((0, 0, 0))):
    """Frame of a vertical facade at polar angle ang, apothem rad around c: (point, tangent U, up V, outward W)."""
    n = Vector((math.cos(ang), math.sin(ang), 0))
    return c + n * rad, Vector((-math.sin(ang), math.cos(ang), 0)), Z3, n


def lancet(A, p0, U, V, W, hw, h, f=1.5, proud=1.0, dark="NightStone", stone="Stone", seg=3):
    """Pointed window at p0 (bottom centre of the facade plane): dark recessed-look pane + stone frame, total height h."""
    rise = min(h, 1.5 * hw)
    sp = h - rise
    arc = [(x, sp + y) for x, y in arch_pts(hw, rise, seg)]
    poly(A, dark, [(-hw, 0)] + arc + [(hw, 0)], p0, U, V, W, 0.5)
    ro = [(x, sp + y) for x, y in arch_pts(hw + f, rise + f, seg)]
    for i in range(len(arc) - 1):
        poly(A, stone, [arc[i], arc[i + 1], ro[i + 1], ro[i]], p0 + W * (proud / 2 - 0.2), U, V, W, proud)
    for sx in (-1, 1):
        obox(A, stone, p0 + U * (sx * (hw + f / 2)) + V * (sp / 2) + W * (proud / 2 - 0.2), U, V, W, f / 2, sp / 2, proud / 2) if sp > 0.1 else None
    obox(A, stone, p0 + V * (-0.2) + W * (proud / 2 - 0.2), U, V, W, hw + f, 0.4, proud / 2 + 0.2)


def zbox(A, s, g, z0, z1, along=None, lat=None, half_a=None, half_l=None, bev=0.0):
    """Box in wall frame: centred `along` the wall axis ux and `lat` along out/uz (None = the part's centre / full size)."""
    ux, uz = g.ax[0], g.ax[2]
    c = Vector((g.c.x, g.c.y, (z0 + z1) / 2))
    if along is not None:
        c = c + ux * along
    if lat is not None:
        c = c + uz * lat
    return obox(A, s, c, ux, Z3, uz, g.h[0] if half_a is None else half_a, (z1 - z0) / 2, g.h[2] if half_l is None else half_l, bev)


# ------------------------------------------------------------------ terraces
def pit_top(A, g, R, top, half=14.0, depth=8.0, n=96):
    """Terrace 3 cap: a slab with a square pit round the SpireLift column (the lift's base is built separately)."""
    ccol = rb(2080, 0, -2121)
    ccol.z = 0
    P0 = Vector((ccol.x - g.c.x, ccol.y - g.c.y, 0))
    ro, rh, rho, rhh = [], [], [], []
    for j in range(n):
        a = 2 * PI * j / n
        d = Vector((math.cos(a), math.sin(a), 0))
        b = P0.dot(d)
        t = -b + math.sqrt(b * b - (P0.dot(P0) - R * R))
        s_ = half / max(abs(d.x), abs(d.y))
        po = Vector((g.c.x, g.c.y, 0)) + P0 + d * t
        ph = Vector((g.c.x, g.c.y, 0)) + P0 + d * s_
        ro.append(po + Z3 * top)
        rh.append(ph + Z3 * top)
        rhh.append(ph + Z3 * (top - depth))
        rho.append(po + Z3 * (top - depth))
    geo._loft(A.bm("Stone"), [ro, rh, rhh, rho], True, True)


def terrace(i):
    g = by[f"Terrace{i}"][0]
    R, top, bot = g.r, g.c.z + g.hl, g.c.z - g.hl
    A = asset(f"LmCitadelTerrace{i}")
    rtop = top - 8.0 if i == 3 else top  # terrace 3 is dished 8 studs round the lift base (keep-clear column starts 5 below the top)
    rows, n = 8, 72
    rings = []
    for k in range(rows + 1):
        z = bot + (rtop - bot) * k / rows
        amp = 0.0 if k == rows else 1.0
        ring = []
        for j in range(n):
            th = 2 * PI * j / n
            nz = noise.noise(Vector((math.cos(th) * 2.5 + i * 7, math.sin(th) * 2.5, z * 0.03)))
            r = (R + amp * (1.0 + 1.0 * nz)) / math.cos(PI / n)
            ring.append(Vector((g.c.x + r * math.cos(th), g.c.y + r * math.sin(th), z)))
        rings.append(ring)
    geo._loft(A.bm("Rock"), rings, False, True)
    if i == 3:
        pit_top(A, g, R, top)
        return
    rin = (by[f"Terrace{i + 1}"][0].r - 3) if i < 3 else 0.0
    lathe(A, "Stone", g.c.x, g.c.y, [(R, top), (rin, top), (rin, top - 1.5), (R, top - 1.5)], 72, closed=True)


# ------------------------------------------------------------------ curtain walls
def wall(g, ring):
    A = asset(f"LmCitadelWall{ring}")
    L, Hh, T = g.h
    ux, uz = g.ax[0], g.ax[2]
    out = uz if (uz.x * g.c.x + uz.y * g.c.y) > 0 else -uz
    top, bot, ft = g.c.z + Hh, g.c.z - Hh, FLOOR[ring]
    ring_top = {1: 300.0, 2: 420.0, 3: 560.0}[ring]
    base = Vector((g.c.x, g.c.y, 0))

    def at(a, off):
        return base + ux * a + out * (T + off)

    if bot < ft - 0.1 and top > ft + 0.1:
        zbox(A, "DarkStone", g, bot, ft)
        zbox(A, "Stone", g, ft, top)
    else:
        zbox(A, "DarkStone" if top <= ft + 0.1 else "Stone", g, bot, top)
    hi = max(bot, ft)
    if bot < ft:  # retaining courses: dark slate ribs every 22 studs
        z = bot + 11
        while z < min(top, ft) - 4:
            obox(A, "DarkStone", at(0, 0.4) + Z3 * z, ux, out, Z3, L - 0.5, 0.4, 1.0)
            z += 22
    if top > ft + 0.1:
        obox(A, "Stone", at(0, 0.5) + Z3 * (top - 10), ux, out, Z3, L - 0.8, 0.55, 1.1)  # string course
        obox(A, "Stone", at(0, 1.0) + Z3 * (top - 4.6), ux, out, Z3, L - 0.8, 1.0, 0.8)  # corbel table
        a = -L + 14.0
        while a < L - 9:  # pilasters
            obox(A, "Stone", at(a, 1.6) + Z3 * ((hi + top - 12) / 2), ux, out, Z3, 2.4, 1.7, (top - 12 - hi) / 2, 0.25)
            a += 40
        a = -L + 34.0
        while a < L - 12 and top - hi > 50:  # arrow slits
            obox(A, "NightStone", at(a, 0.15) + Z3 * (top - 32), ux, out, Z3, 0.8, 0.3, 4.6)
            a += 40
        if top >= ring_top - 0.1:
            a = -L + 6
            while a < L - 5:  # merlons on the outer edge
                obox(A, "Stone", base + ux * a + out * (T - 1.6) + Z3 * (top + 2.8), ux, out, Z3, 2.7, 1.5, 2.8)
                a += 11
            obox(A, "Stone", base + out * (-(T - 0.8)) + Z3 * (top + 1.1), ux, out, Z3, L - 1, 0.8, 1.1)  # low inner parapet


def terraces_and_walls():
    for i in (1, 2, 3):
        terrace(i)
    for g in PARTS:
        if g.n in ("Wall1", "Wall2", "Wall3") and g.col:
            wall(g, int(g.n[-1]))


# ------------------------------------------------------------------ gatehouses
def arch_halfw(pts, y):
    """Half width of the pointed arch (pts left->right, springing at y=0) at height y."""
    right = [(x, yy) for x, yy in pts if x >= 0]
    for i in range(len(right) - 1):
        (x0, y0), (x1, y1) = right[i], right[i + 1]
        if y1 <= y <= y0:
            return x0 + (x1 - x0) * (y0 - y) / (y0 - y1)
    return 0.0


def arch_h(pts, x):
    """Height of the arch intrados at lateral position x."""
    right = [(xx, yy) for xx, yy in pts if xx >= 0]
    for i in range(len(right) - 1):
        (x0, y0), (x1, y1) = right[i], right[i + 1]
        if x0 <= x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    return 0.0


def gate(lint, ring, idx):
    A = asset(f"LmCitadelGate{ring}{idx}")
    gw, T = lint.h[0], lint.h[2]
    ux, uz = lint.ax[0], lint.ax[2]
    out = uz if (uz.x * lint.c.x + uz.y * lint.c.y) > 0 else -uz
    floor = FLOOR[ring]
    lt_top = lint.c.z + lint.h[1]
    kw = gw - 2.0
    hw, yS, ring_t = kw + 0.5, floor + 66.0 + 1.5, 2.0
    hA = min(lt_top - yS - ring_t - 0.6, 1.5 * hw)
    base = Vector((lint.c.x, lint.c.y, 0))
    ar, ex = arch_pts(hw, hA, 6), arch_pts(hw, hA, 6, ring_t)
    D = 2 * T + 1.0
    mid = len(ex) // 2
    for s_ in (-1, 1):  # jambs, spandrels, flanking buttresses
        obox(A, "Stone", base + ux * (s_ * (hw + gw + 1.0) / 2) + Z3 * ((floor + yS) / 2), ux, Z3, uz, (gw + 1.0 - hw) / 2, (yS - floor) / 2, D / 2)
        pp = [(0, lt_top)] + [(x, yS + y) for x, y in ex[mid:]] + [(gw + 1.0, yS), (gw + 1.0, lt_top)]
        poly(A, "Stone", [(s_ * u, v) for u, v in pp], base, ux, Z3, uz, D, guard=False)
        bp = base + ux * (s_ * (gw + 3.4)) + out * (T + 2.2)
        h1 = (lt_top - floor) * 0.78
        obox(A, "Stone", bp + Z3 * (floor + h1 / 2), ux, out, Z3, 2.6, 2.4, h1 / 2, 0.35)
        obox(A, "Stone", bp - out * 0.8 + Z3 * (floor + h1 + 6), ux, out, Z3, 2.2, 1.6, 6, 0.3)
        lathe(A, "Gold", bp.x, bp.y, [(0.9, floor + h1 + 12), (0.6, floor + h1 + 14.5), (0.0, floor + h1 + 17)], 8)
    for i in range(len(ar) - 1):  # voussoir ring + keystone
        a, b, c_, d_ = ar[i], ar[i + 1], ex[i + 1], ex[i]
        poly(A, "WhiteStone", [(a[0], yS + a[1]), (b[0], yS + b[1]), (c_[0], yS + c_[1]), (d_[0], yS + d_[1])], base, ux, Z3, uz, D + 0.8, guard=False)
    obox(A, "WhiteStone", base + Z3 * (yS + hA + ring_t * 0.5), ux, Z3, uz, 1.6, 2.6, D / 2 + 0.7, 0.2, guard=False)
    obox(A, "Gold", base + out * (T + 0.9) + Z3 * (yS + hA + ring_t + 0.2), ux, out, Z3, 0.9, 0.6, 0.9, 0.0, guard=False)
    for sd in (-1, 1):  # dark panes at both wall faces (flush, so the opening reads as a recessed void)
        poly(A, "NightStone", [(-hw + 0.2, 0)] + list(ar) + [(hw - 0.2, 0)], base + Z3 * yS + uz * (sd * (T - 0.55)), ux, Z3, uz, 0.4, guard=False)
    for side in (-1, 1):  # raised portcullis: iron grates at both wall faces over the dark panel
        o = base + uz * (side * (T - 1.2))
        k = 0
        while k * 3.4 < hw - 1:
            for u in {k * 3.4, -k * 3.4}:
                yy = arch_h(ar, abs(u)) - 0.8
                if yy > 2.0:
                    obox(A, "Iron", o + ux * u + Z3 * (yS + yy / 2), ux, Z3, uz, 0.4, yy / 2, 0.4, guard=False)
            k += 1
        for hy in range(3, int(hA), 6):
            wv = arch_halfw(ar, hy) - 0.8
            if wv > 1:
                obox(A, "Iron", o + Z3 * (yS + hy), ux, Z3, uz, wv, 0.35, 0.4, guard=False)
    obox(A, "Cobble", base + Z3 * (floor - 0.8), ux, Z3, uz, gw, 0.8, D / 2, guard=False)  # passage floor


def gates():
    for ring in (1, 2, 3):
        for idx, lint in enumerate(by[f"GateLintel{ring}"]):
            gate(lint, ring, idx + 1)


# ------------------------------------------------------------------ shafts, spires, towers
def stacks_by_xy(name):
    out = {}
    for g in by[name]:
        out.setdefault((round(g.c.x, 1), round(g.c.y, 1)), []).append(g)
    for v in out.values():
        v.sort(key=lambda g: g.c.z)
    return out


def finial(A, cx, cy, z, h, r=1.4):
    lathe(A, "Gold", cx, cy, [(r * 0.5, z), (r, z + h * 0.25), (r * 0.6, z + h * 0.45), (r * 0.9, z + h * 0.6), (0.05, z + h)], 8)


def stack(A, mat, st, n=16, ext=0.0, fin_h=8.0, crockets=False, wins=0, ledge=True):
    """Stepped spire from greybox stage cylinders (sorted bottom to top). Surfaces stay at the greybox radius except the last 4 studs."""
    for i, g in enumerate(st):
        cx, cy, r = g.c.x, g.c.y, g.r
        y0, y1 = g.c.z - g.hl, g.c.z + g.hl
        last = i == len(st) - 1
        rt = 3.0 if last else st[i + 1].r + 0.4
        lathe(A, mat, cx, cy, [(r, y0), (r, y1 - 4)], n)
        lathe(A, mat, cx, cy, [(r, y1 - 4), (rt, y1)], n)
        if ledge:
            lathe(A, "Stone", cx, cy, [(r + 1.2, y0), (r + 1.2, y0 + 2), (r, y0 + 3.5)], n)
        if crockets:
            k = 2.0 / math.cos(PI / n)
            for j in range(n):
                a = PI / n + 2 * PI * j / n
                nn = Vector((math.cos(a), math.sin(a), 0))
                for zz in range(int(y0 + 10), int(y1 - 8), 24):
                    obox(A, "Stone", Vector((cx, cy, zz)) + nn * (r / math.cos(PI / n) + 0.6), Vector((-nn.y, nn.x, 0)), nn, Z3, 0.7, 1.0, 2.2, 0.0)
        if wins and i < wins:
            for j in range(n // 2):
                a = 2 * PI * j / (n // 2)
                p, U, V, W = facade(a, r, Vector((cx, cy, y0 + 14)))
                lancet(A, p, U, V, W, max(2.0, r * 0.15), min(64.0, (y1 - y0) * 0.55), 1.2, 0.9)
    g = st[-1]
    top = g.c.z + g.hl
    if ext > 30:
        lathe(A, "Roof" if mat == "Roof" else mat, g.c.x, g.c.y, [(3.0, top), (2.0, top + ext * 0.5), (0.6, top + ext)], 8)
        finial(A, g.c.x, g.c.y, top + ext, fin_h)
    else:
        finial(A, g.c.x, g.c.y, top, fin_h, 1.6 if fin_h > 6 else 1.2)


def shaft(A, cx, cy, r, y0, y1, n=16, wins=(), whw=4.0, wh=36.0, rib=2.0, rib_from=None, band_every=100, mat="Stone"):
    lathe(A, mat, cx, cy, [(r, y0), (r, y1)], n)
    z = y0 + band_every * 0.6
    while z < y1 - 10:
        lathe(A, "Stone", cx, cy, [(r + 1.6, z), (r + 1.6, z + 3), (r, z + 4.6)], n)
        z += band_every
    rf = y0 if rib_from is None else rib_from
    for k in range(8):
        a = k * PI / 4
        p, U, V, W = facade(a, r, Vector((cx, cy, 0)))
        obox(A, "Stone", p + W * (rib * 0.4) + Z3 * ((rf + y1 - 6) / 2), U, W, Z3, rib * 0.9, rib * 0.5 + 0.4, (y1 - 6 - rf) / 2, 0.3)
    for k in range(0, 8, 2):
        a = k * PI / 4 + PI / 8
        for wy in wins:
            p, U, V, W = facade(a, r, Vector((cx, cy, wy)))
            lancet(A, p, U, V, W, whw, wh, 1.4, 1.0)


def tower(g, ring, idx):
    A = asset(f"LmCitadelTower{ring}{idx}")
    cx, cy, r = g.c.x, g.c.y, g.r - 0.45
    y0, y1 = g.c.z - g.hl, g.c.z + g.hl
    lathe(A, "Stone", cx, cy, [(r, y0), (r, y1 - 16)], 16)
    lathe(A, "Stone", cx, cy, [(r, y1 - 16), (r + 4, y1 - 9), (r + 4, y1)], 16)  # machicolation
    lathe(A, "Stone", cx, cy, [(r + 1.4, y1 - 17), (r + 1.4, y1 - 15)], 16)
    z = y0 + 70
    while z < y1 - 30:
        lathe(A, "Stone", cx, cy, [(r + 1.4, z), (r + 1.4, z + 3), (r, z + 4.4)], 16)
        z += 120
    zz = y0 + 40
    while zz < y1 - 60:
        for j in range(4):
            p, U, V, W = facade(j * PI / 2 + PI / 8, r, Vector((cx, cy, zz)))
            lancet(A, p, U, V, W, 1.3, 15.0, 0.9, 0.8, seg=2)
        zz += 120
    st = STACKS[g.n.replace("WallTower", "WallTowerSpire")][(round(cx, 1), round(cy, 1))]
    stack(A, "Roof", st, 12, fin_h=10, ledge=False)


STACKS = {}


def towers():
    for ring in (1, 2):
        STACKS[f"WallTowerSpire{ring}"] = stacks_by_xy(f"WallTowerSpire{ring}")
        for i, g in enumerate(by[f"WallTower{ring}"]):
            tower(g, ring, i + 1)


# ------------------------------------------------------------------ cathedral core
def drum_and_needles():
    g = by["MainSpireDrum"][0]
    cx, cy = g.c.x, g.c.y
    A = asset("LmCitadelDrum")
    shaft(A, cx, cy, 56.0, 460.0, 1500.0, 16, wins=(700, 800, 900, 1000, 1160, 1260, 1360), whw=4.5, wh=44.0, rib=2.6, rib_from=660)
    lathe(A, "Stone", cx, cy, [(56, 1488), (60.5, 1494), (60.5, 1500)], 16)
    L = by["MainSpireLantern"][0]
    lathe(A, "Stone", cx, cy, [(L.r, 1500), (L.r, 1580)], 16)
    for k in range(8):
        a = k * PI / 4
        p, U, V, W = facade(a, L.r, Vector((cx, cy, 1500)))
        obox(A, "Stone", p + W * 1.0 + Z3 * 40, U, W, Z3, 2.2, 1.2, 40, 0.3)
        a2 = a + PI / 8
        p, U, V, W = facade(a2, L.r, Vector((cx, cy, 1512)))
        lancet(A, p, U, V, W, 8.0, 52.0, 1.8, 1.2)
        p, U, V, W = facade(a, L.r, Vector((cx, cy, 1580)))
        obox(A, "Stone", p - W * 2.5 + Z3 * 5, U, W, Z3, 2.0, 2.0, 5.0, 0.3)
        lathe(A, "Gold", p.x - W.x * 2.5, p.y - W.y * 2.5, [(1.6, 1590), (0.9, 1595), (0.0, 1602)], 8)
    lathe(A, "Stone", cx, cy, [(L.r + 1.2, 1574), (L.r + 1.2, 1580), (L.r - 2, 1581)], 16)
    lathe(A, "Roof", cx, cy, [(L.r - 2, 1580), (51.0, 1593)], 16)
    ms = sorted(by["MainSpire"], key=lambda g: g.c.z)
    A2 = asset("LmCitadelSpire")
    stack(A2, "Roof", ms, 8, fin_h=1.2, crockets=True, wins=4)
    for k, d in enumerate(by["NeedleDrum"]):
        A = asset(f"LmCitadelNeedle{k + 1}")
        shaft(A, d.c.x, d.c.y, 28.0, 460.0, 1100.0, 16, wins=(700, 830, 960), whw=3.2, wh=32.0, rib=2.0, rib_from=560)
        st = stacks_by_xy("Needle")[(round(d.c.x, 1), round(d.c.y, 1))]
        stack(A, "Stone", st, 16, ext=[0, 60, 120, 180][k], fin_h=8 if k else 10)


def nave():
    g = by["Nave"][0]
    A = asset("LmCitadelNave")
    ux, uy, uz = g.ax[0], g.ax[1], g.ax[2]
    hx, hy, hz = g.h
    z0 = g.c.z - hy

    def box(s, w0, w1, u0, u1, y0, y1, bev=0.0):
        c = g.c + ux * ((u0 + u1) / 2) + uz * ((w0 + w1) / 2)
        c = Vector((c.x, c.y, (y0 + y1) / 2))
        obox(A, s, c, ux, Vector((0, 0, 1)), uz, (u1 - u0) / 2, (y1 - y0) / 2, (w1 - w0) / 2, bev, guard=False)

    for nw0, nw1 in ((-hz, -33.0), (-25.0, hz)):
        box("Stone", nw0, nw1, -hx, hx, z0, z0 + 2 * hy)
    box("Stone", -33.0, -25.0, -52.4, hx, z0, z0 + 2 * hy)
    top = z0 + 2 * hy
    # gabled slate roof, ridge along the nave axis
    O = Vector((g.c.x, g.c.y, top))
    for w0, w1, e0 in ((-hz - 1.5, -33.0, -hx - 1.5), (-25.0, hz + 1.5, -hx - 1.5), (-33.0, -25.0, -52.0)):
        poly(A, "Roof", [(e0, 0), (hx + 1.5, 0), (0, 62.0)], O + uz * ((w0 + w1) / 2), ux, Z3, uz, w1 - w0, guard=False)
    lathe(A, "Gold", O.x + uz.x * (hz + 1) , O.y + uz.y * (hz + 1), [(1.5, top + 61), (0.8, top + 66), (0.0, top + 74)], 8)
    # buttresses and lancets on both long walls
    for sgn in (-1, 1):
        for w in range(-110, 111, 44):
            if sgn < 0 and -40 < w < -15:
                continue
            p = g.c + ux * (sgn * hx) + uz * w
            obox(A, "Stone", Vector((p.x, p.y, z0 + 70)) + ux * (sgn * 4.0), ux, Z3, uz, 4.0, 70.0, 3.0, 0.4)
            obox(A, "Stone", Vector((p.x, p.y, z0 + 144)) + ux * (sgn * 3.0), ux, Z3, uz, 3.0, 4.0, 3.6, 0.3)
        for w in range(-88, 89, 44):
            if sgn < 0 and -50 < w < -5:
                continue
            p = g.c + ux * (sgn * hx) + uz * w
            lancet(A, Vector((p.x, p.y, z0 + 70)), uz, Z3, ux * sgn, 5.5, 90.0, 1.8, 1.2)
    # west rose window on the -uz end
    p = g.c - uz * hz
    p = Vector((p.x, p.y, z0 + 150))
    W = -uz
    U = ux
    ring = [(26 * math.cos(2 * PI * j / 24), 26 * math.sin(2 * PI * j / 24)) for j in range(24)]
    poly(A, "NightStone", ring, p, U, Z3, W, 0.6)
    ro = [(31 * math.cos(2 * PI * j / 24), 31 * math.sin(2 * PI * j / 24)) for j in range(24)]
    for j in range(24):
        j2 = (j + 1) % 24
        poly(A, "WhiteStone", [ring[j], ring[j2], ro[j2], ro[j]], p + W * 0.5, U, Z3, W, 1.4)
    for j in range(8):
        a = j * PI / 8
        obox(A, "WhiteStone", p + W * 0.5, U * math.cos(a) + Z3 * math.sin(a), -U * math.sin(a) + Z3 * math.cos(a), W, 28, 0.9, 0.9, 0.0)
    lancet(A, p + Z3 * (-95 + 0) , U, Z3, W, 14.0, 80.0, 2.4, 1.6)
    lancet(A, p + Z3 * (-95) + U * 30, U, Z3, W, 6.0, 55.0, 1.5, 1.2)
    lancet(A, p + Z3 * (-95) - U * 30, U, Z3, W, 6.0, 55.0, 1.5, 1.2)


# ------------------------------------------------------------------ walkways: decks, arches, ramps, causeways
def slab(A, s, g, hz=None):
    return obox(A, s, g.c, g.ax[0], g.ax[1], g.ax[2], g.h[0], g.h[1], g.h[2] if hz is None else hz, guard=False)


def rail_line(A, g, lat, step=8.0, hh=5.0, w=0.8, mat="Stone", y_off=0.0, m=1.6):
    """Parapet segments along a box's long axis at lateral offset lat (outside the footprint), skipping spots inside other parts."""
    ax0, ax1, ax2 = g.ax
    s = -g.h[2] + step / 2
    while s < g.h[2] - step / 2 + 0.01:
        p = g.c + ax0 * lat + ax2 * s
        q = p + ax1 * (g.h[1] + hh / 2)
        if not near_part(Vector((p.x, p.y, 0)), m, p.z, skip=(g,)):
            obox(A, mat, q, ax0, ax1, ax2, w, hh / 2, step / 2 - 0.05, 0.25)
            obox(A, "WhiteStone", q + ax1 * (hh / 2 + 0.3), ax0, ax1, ax2, w + 0.35, 0.35, step / 2, 0.0)
        s += step


def fill_under(A, g, floor):
    """DarkStone prism from the floor up to a tilted slab, in the slab's lateral extent."""
    ax0, ax1, ax2 = g.ax
    d = Vector((ax2.x, ax2.y, 0))
    ln = d.length
    if ln < 1e-6:
        return
    d /= ln
    sl = ax2.z / ln
    hw = g.h[0]
    b = lambda t: g.c.z + sl * t - g.h[1] / max(ax1.z, 0.2) + 0.4
    tl = g.h[2] * ln
    o = Vector((g.c.x, g.c.y, 0))
    W = Vector((-d.y, d.x, 0))
    poly(A, "DarkStone", [(-tl, floor), (tl, floor), (tl, b(tl)), (-tl, b(-tl))], o, d, Z3, W, 2 * hw - 0.6, guard=False)


def walkways():
    A = asset("LmCitadelBalcony")
    keepaway = by["GlideLip"][0]
    for g in by["BalconyDeck"]:
        slab(A, "Stone", g)
        radial = g.ax[2] if (g.ax[2].x * g.c.x + g.ax[2].y * g.c.y) > 0 else -g.ax[2]
        obox(A, "WhiteStone", g.c + radial * (g.h[2] + 0.4) + Z3 * 0.0, g.ax[0], Z3, radial, g.h[0], g.h[1] + 0.4, 0.4, 0.2, guard=False)
        for sx in (-45.0, -15.0, 15.0, 45.0):
            if abs(sx) > g.h[0] - 4:
                continue
            for j in range(3):
                yb = g.c.z - g.h[1] - 6 * (j + 1)
                c = g.c + g.ax[0] * sx + radial * (g.h[2] - 4 - 1.2 * j * 1.0)
                obox(A, "DarkStone", Vector((c.x, c.y, yb + 3)), g.ax[0], Z3, radial, 3.5 - 0.5 * j, 3.0, 4.0 - 1.0 * j)
        s_ = -g.h[0] + 2.5
        while s_ <= g.h[0] - 2.4:
            p = g.c + radial * (g.h[2] + 1.2) + g.ax[0] * s_
            if not near_part(Vector((p.x, p.y, 0)), 3.0, p.z + 3, skip=(g,)):
                obox(A, "Stone", Vector((p.x, p.y, g.c.z + g.h[1] + 3.5)), g.ax[0], Z3, radial, 0.6, 3.5, 0.6, 0.15)
                obox(A, "WhiteStone", Vector((p.x, p.y, g.c.z + g.h[1] + 7.2)), g.ax[0], Z3, radial, 2.5, 0.35, 0.9, 0.0)
            s_ += 5.0
    lip = by["GlideLip"][0]
    slab(A, "Stone", lip, hz=lip.h[2] - 0.45)
    # flying arches: straight top, shallow arched underside
    A = asset("LmCitadelArches")
    for g in by["FlyingArch"]:
        L = g.h[2]
        U, V, W = g.ax[2], g.ax[1], g.ax[0]
        bot = [(u, -5.0 + 4.0 * (1 - (u / L) ** 2)) for u in [(-L + 2 * L * i / 12) for i in range(13)]]
        pts = [(-L, 5.0), (L, 5.0)] + bot[::-1]
        poly(A, "Stone", pts, g.c, U, V, W, 2 * g.h[0], guard=False)
        obox(A, "WhiteStone", g.c + V * 5.4, W, V, U, g.h[0] + 0.5, 0.6, L, 0.2, guard=False)
    # ramps
    for nm, floor in (("Ramp1", 200.0), ("Ramp2", 330.0), ("GateRamp", 200.0)):
        A = asset(f"LmCitadel{nm}")
        for g in by[nm] + by.get(nm + "Landing", []):
            slab(A, "Stone", g)
            fill_under(A, g, floor)
            for lat in (-15.8, 15.8):
                rail_line(A, g, lat, 8.0)
    A = asset("LmCitadelRamp2")
    g = by["Ramp2"][0]
    for sg in (-1, 1):
        p = g.c - g.ax[2] * (g.h[2] + 3.0) + g.ax[0] * (sg * 19.6)
        p = Vector((p.x, p.y, 0))
        if near_part(p, 3.0, g.c.z, skip=(g,)):
            continue
        lathe(A, "Stone", p.x, p.y, [(3.0, 330), (3.0, 352)], 8)
        lathe(A, "DarkStone", p.x, p.y, [(4.0, 328), (4.0, 334), (3.0, 335)], 8)
        lathe(A, "Gold", p.x, p.y, [(3.6, 352), (3.6, 355), (2.0, 357), (0.0, 362)], 8)
    # causeways
    for nm in ("CausewayA", "CausewayB"):
        causeway(by[nm][0], nm)
    # plaza
    A = asset("LmCitadelPlaza")
    pl = by["ArrivalPlaza"][0]
    cx, cy, r = pl.c.x, pl.c.y, pl.r
    top = pl.c.z + pl.hl
    lathe(A, "Cobble", cx, cy, [(r, top - 0.0), (r, top)], 48)
    lathe(A, "Stone", cx, cy, [(r, top), (r - 0.4, top - 6)], 48)
    lathe(A, "DarkStone", cx, cy, [(r - 0.6, top - 6), (r - 2, top - 30)], 48)
    for j in range(32):
        a = 2 * PI * (j + 0.5) / 32
        n = Vector((math.cos(a), math.sin(a), 0))
        p = Vector((cx, cy, 0)) + n * (r + 1.2)
        if near_part(p, 3.0, top, skip=(pl,)):
            continue
        obox(A, "Stone", Vector((p.x, p.y, top + 1.0)), Vector((-n.y, n.x, 0)), n, Z3, 3.6, 1.1, 1.1, 0.25)
    for j in range(4):
        a = PI / 4 + j * PI / 2
        n = Vector((math.cos(a), math.sin(a), 0))
        p = Vector((cx, cy, 0)) + n * (r + 4.0)
        if near_part(p, 4.0, top, skip=(pl,)):
            continue
        lathe(A, "Stone", p.x, p.y, [(2.2, top - 3), (2.2, top + 16)], 8)
        lathe(A, "Stone", p.x, p.y, [(3.2, top), (3.2, top + 2), (2.4, top + 3)], 8)
        lathe(A, "Gold", p.x, p.y, [(2.8, top + 16), (2.8, top + 18), (1.4, top + 20), (0.0, top + 25)], 8)


def causeway(g, nm):
    A = asset(f"LmCitadel{nm}")
    slab(A, "Stone", g)
    ax0, ax1, ax2 = g.ax
    d = Vector((ax2.x, ax2.y, 0))
    ln = d.length
    d /= ln
    sl = ax2.z / ln
    W = Vector((-d.y, d.x, 0))
    cosx = max(ax1.z, 0.2)
    tl = g.h[2] * ln
    vb = lambda t: g.c.z + sl * t - g.h[1] / cosx
    o = Vector((g.c.x, g.c.y, 0))
    for lat in (-(g.h[0] + 0.8), g.h[0] + 0.8):
        rail_line(A, g, lat, 8.0, 6.0, 0.8, m=2.4)
    P = 30.0
    n_b = max(1, int(round(2 * tl / P)))
    pitch = 2 * tl / n_b
    hwid = g.h[0] - 3.0
    for i in range(n_b + 1):
        t = -tl + i * pitch
        if i not in (0, n_b) and not near_part(Vector((o.x + d.x * t, o.y + d.y * t, 0)), 36.0, None, skip=(g,)):
            top = vb(t) + 1.3
            hh = 8.0
            hb_ = pitch * 0.26
            obox(A, "DarkStone", o + d * t + Z3 * ((20 + top) / 2), d, Z3, W, hh / 2, (top - 20) / 2, hwid, 0.4, guard=False)
    for i in range(n_b):
        t = -tl + (i + 0.5) * pitch
        if near_part(Vector((o.x + d.x * t, o.y + d.y * t, 0)), 36.0, None, skip=(g,)):
            continue
        hwi = pitch / 2 - 4.0 - 0.01
        hA = min(40.0, 2.6 * hwi)
        ys = vb(t) - 4.0 - hA
        ar = arch_pts(hwi, hA, 6)
        tl_ = vb(t - hwi) + 1.0
        tr_ = vb(t + hwi) + 1.0
        poly(A, "Stone", [(x, ys + y) for x, y in ar] + [(hwi, tr_), (-hwi, tl_)], o + d * t, d, Z3, W, 2 * hwid, guard=False)
        ex = arch_pts(hwi, hA, 6, 1.4)
        for k in range(len(ar) - 1):
            a, b, c_, d_ = ar[k], ar[k + 1], ex[k + 1], ex[k]
            poly(A, "WhiteStone", [(a[0], ys + a[1]), (b[0], ys + b[1]), (c_[0], ys + c_[1]), (d_[0], ys + d_[1])], o + d * t, d, Z3, W, 2 * hwid + 1.0, guard=False)
        # filled soffit below the spring line: dark void behind the opening
        poly(A, "NightStone", [(-hwi + 0.3, 20)] + [(x * 0.97, ys + y * 0.97) for x, y in ar[1:-1]] + [(hwi - 0.3, 20)], o + d * t, d, Z3, W, 2 * hwid - 1.0, guard=False)


# ------------------------------------------------------------------ finish / meshes
def finish_all():
    objs = []
    for name, A in ASSETS.items():
        for suffix, bm in list(A.parts.items()):
            bm.normal_update()
            uv_box(bm)
            me = bpy.data.meshes.new(f"{name}_{suffix}")
            bm.to_mesh(me)
            bm.free()
            me.materials.append(material(suffix))
            o = bpy.data.objects.new(me.name, me)
            bpy.context.scene.collection.objects.link(o)
            objs.append(o)
        A.parts = {}
    return objs


def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def gb_mesh(g, segs=48):
    if not g.cyl:
        cs = [g.c + g.ax[0] * (sx * g.h[0]) + g.ax[1] * (sy * g.h[1]) + g.ax[2] * (sz * g.h[2])
              for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
        idx = (0, 1, 3, 2, 4, 6, 7, 5, 0, 4, 5, 1, 2, 3, 7, 6, 0, 2, 6, 4, 1, 5, 7, 3)
        tr = []
        for f in range(6):
            a, b, c_, d_ = idx[f * 4:f * 4 + 4]
            tr += [(a, b, c_), (a, c_, d_)]
        return cs, tr
    e1 = Z3.cross(g.axis) if abs(g.axis.z) < 0.99 else X3
    e1.normalize()
    e2 = g.axis.cross(e1)
    vs = [g.c + g.axis * (sa * g.hl) + (e1 * math.cos(2 * PI * j / segs) + e2 * math.sin(2 * PI * j / segs)) * g.r for sa in (-1, 1) for j in range(segs)]
    vs += [g.c - g.axis * g.hl, g.c + g.axis * g.hl]
    tr = []
    for j in range(segs):
        j2 = (j + 1) % segs
        tr += [(j, j2, segs + j2), (j, segs + j2, segs + j), (2 * segs, j2, j), (2 * segs + 1, segs + j, segs + j2)]
    return vs, tr


TRIOWN = []


def build_trees(objs):
    verts, tris = [], []
    TRIOWN.clear()
    for o in objs:
        me = o.data
        me.calc_loop_triangles()
        off = len(verts)
        TRIOWN.extend([o.name] * len(me.loop_triangles))
        verts += [v.co.copy() for v in me.vertices]
        tris += [(off + t.vertices[0], off + t.vertices[1], off + t.vertices[2]) for t in me.loop_triangles]
    mesh_tree = BVHTree.FromPolygons(verts, tris)
    gv, gt, own = [], [], []
    for gi, g in enumerate(COL):
        vs, tr = gb_mesh(g)
        off = len(gv)
        gv += vs
        gt += [(a + off, b + off, c_ + off) for a, b, c_ in tr]
        own += [gi] * len(tr)
    return verts, mesh_tree, BVHTree.FromPolygons(gv, gt), own


def inside_part(g, p):
    d = p - g.c
    if g.cyl:
        a = d.dot(g.axis)
        return abs(a) <= g.hl and (d - g.axis * a).length <= g.r
    return all(abs(d.dot(g.ax[i])) <= g.h[i] for i in range(3))


def ray_all(tree, o, d, maxd):
    """All hits along a ray as a list of (distance, location)."""
    hits, dist = [], 0.0
    while True:
        r = tree.ray_cast(o + d * dist, d, maxd - dist)
        if r[0] is None:
            return hits
        dist += r[3] + 0.002
        hits.append((dist - 0.002, r[0]))


def check1(mt, N=5, tag="CHECK 1", ytight=False):
    print(f"{tag}: walkway tops (|dz| vs greybox top, mesh within 10 studs above the surface)")
    fails, worst = 0, {}
    for nm in WALKWAYS:
        for g in by[nm]:
            tilt = (not g.cyl) and g.ax[1].z < 0.999
            tol = 1.0 if tilt else 0.2
            if g.cyl:
                up, e1 = g.axis, X3
                e2 = Y3
                top = g.c + up * g.hl
            else:
                up = g.ax[1]
                top = g.c + up * g.h[1]
            pts = []
            for fa in [-1 + 2 * i / (N - 1) for i in range(N)]:
                for fb in [-1 + 2 * i / (N - 1) for i in range(N)]:
                    if g.cyl:
                        p = top + e1 * (fa * g.r) + e2 * (fb * g.r)
                        if math.hypot(p.x - g.c.x, p.y - g.c.y) > g.r - 1:
                            continue
                        # top plane is horizontal for cylinders
                    else:
                        if abs(fa * g.h[0]) > g.h[0] - 1 or abs(fb * g.h[2]) > g.h[2] - 1:
                            continue
                        p = top + g.ax[0] * (fa * g.h[0]) + g.ax[2] * (fb * g.h[2])
                    if ytight:
                        if any(fp_dist(o, p) <= 4.0 and o.y1 > p.z - 0.5 and o.y0 < p.z + 10 for o in COL if o is not g):
                            continue
                    elif near_part((p.x, p.y), 4.0, None, skip=(g,)):
                        continue
                    pts.append(p)
            maxdz, intr, bad = 0.0, 0, 0
            for p in pts:
                hs = [h[1].z for h in ray_all(mt, Vector((p.x, p.y, p.z + 30)), Vector((0, 0, -1)), 45)]
                walk = [z for z in hs if z <= p.z + 10]
                dz = (walk[0] - p.z) if walk else 99.0
                intr_here = any(p.z + tol < z <= p.z + 10 for z in hs)
                intr += intr_here
                maxdz = max(maxdz, abs(dz))
                bad += (abs(dz) > tol) or intr_here
            key = nm
            w = worst.setdefault(key, [0.0, 0, 0, 0, tol])
            w[0], w[1], w[2], w[3] = max(w[0], maxdz), w[1] + intr, w[2] + len(pts), w[3] + bad
    for nm, (mx, intr, n, bad, tol) in worst.items():
        ok = bad == 0
        fails += not ok
        print(f"  {'PASS' if ok else 'FAIL'} {nm}: points={n} max|dz|={mx:.3f} (tol {tol}) intrusions={intr} bad={bad}")
        if not ok:
            print(f"FAIL: check1 {nm} max|dz|={mx:.2f} intrusions={intr}")
    print(f"{tag} {'PASS' if not fails else 'FAIL'}: {len(worst)} walkway groups, {fails} failing")
    return fails


def check2(mt, gt, own):
    print("CHECK 2: collidable parts hidden by the mesh (massing tolerance 0..24 studs outside)")
    stats, firsts = {}, []
    for gi, g in enumerate(COL):
        if g.skip or g.n in WALKWAYS:
            continue
        rays = []
        if g.cyl:
            e1 = X3
            e2 = Y3
            for fr in (0.17, 0.5, 0.83):
                for k in range(8):
                    a = k * PI / 4
                    r = e1 * math.cos(a) + e2 * math.sin(a)
                    p = g.c + g.axis * (g.hl * (2 * fr - 1)) + r * g.r
                    rays.append((p + r * 30, -r, "side"))
            rays.append((g.c + g.axis * g.hl + g.axis * 30, -g.axis, "top"))
        else:
            for i in (0, 2):
                for sg in (-1, 1):
                    n = g.ax[i] * sg
                    rays.append((g.c + n * (g.h[i] + 30), -n, "side"))
            rays.append((g.c + g.ax[1] * (g.h[1] + 30), -g.ax[1], "top"))
        st = stats.setdefault(g.n, [0, 0, 0])
        for s0, d, kind in rays:
            if any(inside_part(o, s0) for oi, o in enumerate(COL) if oi != gi):
                st[1] += 1
                continue
            hm = mt.ray_cast(s0, d, 80)
            dm = hm[3] if hm[0] is not None else None
            own_name = TRIOWN[hm[2]] if hm[0] is not None else "-"
            dg = None
            for _ in range(8):
                hg = gt.ray_cast(s0 + (d * (dg or 0.0)), d, 80 - (dg or 0.0))
                if hg[0] is None:
                    dg = None
                    break
                dd = (dg or 0.0) + hg[3]
                if own[hg[2]] != gi:
                    dg = dd
                    break
                dg = dd + 0.003
            if dg is not None and (dm is None or dg <= dm + 0.05):
                st[1] += 1
                continue
            st[0] += 1
            if dm is None or not (6.0 <= dm <= 30.5):
                st[2] += 1
                if len(firsts) < 30:
                    firsts.append(f"{g.n} {kind} at ({g.c.x:.0f},{g.c.y:.0f},{g.c.z:.0f}) hit={dm if dm is None else round(dm, 2)} by {own_name} dir=({d.x:.2f},{d.y:.2f},{d.z:.2f}) start=({s0.x:.0f},{s0.y:.0f},{s0.z:.0f})")
    bad = {k: v for k, v in stats.items() if v[2]}
    for k, v in sorted(stats.items()):
        print(f"  {'FAIL' if v[2] else 'PASS'} {k}: tested={v[0]} hidden-skipped={v[1]} failing={v[2]}")
    for f in firsts:
        print("  first failure:", f)
    for k, v in bad.items():
        print(f"FAIL: check2 {k} failing rays {v[2]}")
    print(f"CHECK 2 {'PASS' if not bad else 'FAIL'}: {len(stats)} part names, {sum(v[2] for v in stats.values())} failing rays of {sum(v[0] for v in stats.values())}")
    return len(bad)


def check3(verts, mt):
    print("CHECK 3: keep-clear boxes (no vertex or triangle inside)")
    fails = 0
    for nm, c, ax, hs in KEEP:
        vin = 0
        for v in verts:
            d = v - c
            if all(abs(d.dot(ax[i])) < hs[i] for i in range(3)):
                vin += 1
        bv, bt = [], []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    bv.append(c + ax[0] * (sx * hs[0]) + ax[1] * (sy * hs[1]) + ax[2] * (sz * hs[2]))
        idx = (0, 1, 3, 2, 4, 6, 7, 5, 0, 4, 5, 1, 2, 3, 7, 6, 0, 2, 6, 4, 1, 5, 7, 3)
        for f in range(6):
            a, b, c_, d_ = idx[f * 4:f * 4 + 4]
            bt += [(a, b, c_), (a, c_, d_)]
        ovl = mt.overlap(BVHTree.FromPolygons(bv, bt))
        ov = len(ovl)
        if ov:
            cnt = {}
            for a_, _b in ovl:
                cnt[TRIOWN[a_]] = cnt.get(TRIOWN[a_], 0) + 1
            print("    overlapping meshes:", cnt)
        ok = vin == 0 and ov == 0
        fails += not ok
        print(f"  {'PASS' if ok else 'FAIL'} {nm}: vertices inside={vin} triangle overlaps={ov}")
        if not ok:
            print(f"FAIL: check3 {nm}")
    print(f"CHECK 3 {'PASS' if not fails else 'FAIL'}: {len(KEEP)} boxes")
    return fails


def check4(objs):
    print("CHECK 4: triangle table (mesh, triangles, bounding box studs)")
    tot, fails = 0, 0
    for o in sorted(objs, key=lambda o: o.name):
        t = tri_count(o)
        tot += t
        vs = [v.co for v in o.data.vertices]
        mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        sz = mx - mn
        print(f"  {o.name}: tris={t} bbox=({sz.x:.0f}, {sz.y:.0f}, {sz.z:.0f})")
        if t > 20000 or max(sz) > 2048:
            print(f"FAIL: {o.name} tris={t} bbox={max(sz):.0f}")
            fails += 1
    print(f"  KIT TOTAL triangles: {tot} (budget 120000)")
    if tot > 120000:
        print(f"FAIL: kit total {tot} > 120000")
        fails += 1
    print(f"CHECK 4 {'PASS' if not fails else 'FAIL'}")
    return fails


def assembly(objs):
    print("ASSEMBLY (mesh, centre in kit coordinates = Roblox offset from the kit origin)")
    cent = {}
    for o in objs:
        vs = [v.co for v in o.data.vertices]
        mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        m = (mn + mx) / 2
        cent[o.name] = (round(m.x, 3), round(m.z, 3), round(-m.y, 3))
    ref = sorted(cent)[0]
    names = sorted({o.name.rsplit("_", 1)[0] for o in objs})
    g = cent[ref]
    for n_ in sorted(cent):
        print(f"  {n_}: centre=({cent[n_][0]}, {cent[n_][1]}, {cent[n_][2]})")
    orig = ", ".join(f"{n_} = {{ 0, 0 }}" for n_ in names)
    print(f'LmCitadelKit = {{ ref = "{ref}", centre = Vector3.new({g[0]}, {g[1]}, {g[2]}), origins = {{ {orig} }} }}')


# ------------------------------------------------------------------ renders
def setup_render():
    scn = bpy.context.scene
    scn.render.engine = "BLENDER_WORKBENCH"
    sh = scn.display.shading
    sh.light, sh.color_type = "STUDIO", "MATERIAL"
    sh.show_shadows, sh.show_cavity = True, True
    sh.cavity_type, sh.cavity_ridge_factor, sh.cavity_valley_factor = "BOTH", 1.0, 1.2
    scn.display.shadow_focus = 0.6
    scn.render.resolution_x, scn.render.resolution_y = 1280, 720
    w = bpy.data.worlds.new("W")
    w.color = (0.70, 0.76, 0.84)
    scn.world = w
    bpy.ops.mesh.primitive_plane_add(size=9000, location=(0, 0, 60))
    gp = bpy.context.object
    m = bpy.data.materials.new("GroundGrey")
    m.diffuse_color = (0.30, 0.30, 0.30, 1)
    gp.data.materials.append(m)
    return gp


def overlay_object():
    verts, tris = [], []
    for g in COL:
        if g.skip:
            continue
        vs, tr = gb_mesh(g, 24)
        off = len(verts)
        verts += [tuple(v) for v in vs]
        tris += [(a + off, b + off, c_ + off) for a, b, c_ in tr]
    me = bpy.data.meshes.new("GreyboxWire")
    me.from_pydata(verts, [], tris)
    o = bpy.data.objects.new("GreyboxWire", me)
    bpy.context.scene.collection.objects.link(o)
    m = bpy.data.materials.new("RedWire")
    m.diffuse_color = (1.0, 0.05, 0.05, 1)
    me.materials.append(m)
    md = o.modifiers.new("wire", "WIREFRAME")
    md.thickness = 1.5
    o.hide_render = True
    return o


def render_view(name, cam_rb, tgt_rb, lens=24, wire=None):
    scn = bpy.context.scene
    cd = bpy.data.cameras.get("CitCam") or bpy.data.cameras.new("CitCam")
    cd.lens, cd.clip_end, cd.clip_start = lens, 20000, 1.0
    cam = bpy.data.objects.get("CitCam") or bpy.data.objects.new("CitCam", cd)
    if cam.name not in scn.collection.objects:
        scn.collection.objects.link(cam)
    cam.location = rb(*cam_rb)
    cam.rotation_euler = (rb(*tgt_rb) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scn.camera = cam
    if wire is not None:
        wire.hide_render = name != "lm_citadel_overlay"
    scn.render.filepath = os.path.join(RENDERS, name + ".png")
    os.makedirs(RENDERS, exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scn.render.filepath)


VIEWS = (
    ("lm_citadel_arrival", (1690, 141, -1810), (2150, 800, -2150), 22),
    ("lm_citadel_far", (1200, 300, -900), (2150, 800, -2150), 16),
    ("lm_citadel_aerial", (3000, 1500, -1300), (2150, 700, -2150), 15),
    ("lm_citadel_balcony", (2120, 1106, -2040), (2150, 1700, -2150), 24),
    ("lm_citadel_overlay", (3000, 1500, -1300), (2150, 700, -2150), 15),
)


def run(which=None):
    objs = finish_all()
    print(f"built {len(objs)} meshes in {time.time() - T0:.0f}s")
    verts, mt, gt, own = build_trees(objs)
    f1 = check1(mt)
    check1(mt, 21, "CHECK 1b (supplementary: 21x21 grid, other parts only skip points when they overlap the surface height)", True)
    f2 = check2(mt, gt, own)
    f3 = check3(verts, mt)
    f4 = check4(objs)
    assembly(objs)
    print(f"SUMMARY check1={'PASS' if not f1 else 'FAIL'} check2={'PASS' if not f2 else 'FAIL'} check3={'PASS' if not f3 else 'FAIL'} check4={'PASS' if not f4 else 'FAIL'} ({time.time() - T0:.0f}s)")
    if os.environ.get("CIT_NOEXPORT") != "1":
        export_glb(objs, "lm_citadel.glb")
    if os.environ.get("CIT_NORENDER") != "1":
        gp = setup_render()
        wire = overlay_object()
        for nm, c_, t_, lens in VIEWS:
            if which and nm not in which:
                continue
            render_view(nm, c_, t_, lens, wire)
    print(f"done in {time.time() - T0:.0f}s")


def main():
    terraces_and_walls()
    gates()
    towers()
    drum_and_needles()
    nave()
    walkways()
    run(os.environ.get("CIT_VIEWS", "").split(",") if os.environ.get("CIT_VIEWS") else None)


main()

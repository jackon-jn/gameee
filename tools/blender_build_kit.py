"""Hub hero kit (Sanctuary Village): sculpted dark high-fantasy hero pieces (weathered stone, tarnished gold, marble).
Run: blender -b --python tools/blender_build_kit.py -- gazebo|tower|shrine|plaza|kit|all
1 Blender unit = 1 stud, Z up, front = +Y (Roblox local -Z). Writes art/export/hub_hero_<group>.glb, renders one
front|side|45-degree strip per asset to art/renders/sanct_hero_<asset>.png, and
prints the per-mesh triangle counts plus the Luau KitSpec origin table for tools/world/MapBuilder/HubHeroKit.luau."""
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix, noise

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "lib"))
from common import Asset, reset, check, export_glb, render, PALETTE, RENDERS  # noqa: E402
import geo  # noqa: E402

RAD, S, C, PI = math.radians, math.sin, math.cos, math.pi
PALETTE.update({
    "HStone": (150, 142, 130), "HMarble": (206, 200, 188), "HRoof": (58, 66, 82), "HTimber": (70, 46, 30),
    "HRock": (96, 100, 84), "HGold": (190, 150, 70), "HObs": (28, 24, 30), "HRune": (90, 170, 220),
    "HGlass": (30, 34, 44), "HCloth": (120, 24, 32), "HPaper": (232, 220, 190), "HIron": (40, 40, 46),
    "BanIvory": (236, 228, 206), "BanObs": (24, 20, 28), "BanCrimson": (150, 28, 44), "BanGreen": (46, 96, 60),
    "BanBlack": (18, 18, 20), "BanEmber": (230, 92, 30), "BanBlue": (26, 44, 110), "BanSilver": (196, 204, 216),
})
GROUPS = {}


# ------------------------------------------------------------------ helpers
def ring(a, s, c, r0, r1, z0, z1, segs=72):
    geo.lathe(a, s, c, [(r0, z0), (r0, z1), (r1, z1), (r1, z0)], segs, closed=True)


def ribbon(a, s, pts, depth, th, y=0.0, bev=0.05, ext=0.15):
    """Bevelled bars along a polyline in the XZ plane (open), `depth` along y, `th` across."""
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        dx, dz = x1 - x0, z1 - z0
        L = math.hypot(dx, dz)
        a.box(s, ((x0 + x1) / 2, y, (z0 + z1) / 2), (L + ext * 2, depth, th), bev, ry=-math.atan2(dz, dx))


def lancet(w, hs, n=7):
    """Pointed (equilateral) arch outline: side up to z=hs then two arcs of radius w meeting at the apex."""
    L = [(-w / 2 + w - w * C(RAD(180 - 60 * i / n)) * -1 - w, hs) for i in range(0)]
    pts = [(-w / 2, 0), (-w / 2, hs)]
    for i in range(1, n + 1):
        t = RAD(180 - 60 * i / n)
        pts.append((w / 2 + w * C(t), hs + w * S(t)))
    for i in range(n - 1, -1, -1):
        t = RAD(180 - 60 * i / n)
        pts.append((-(w / 2 + w * C(t)), hs + w * S(t)))
    pts.append((w / 2, 0))
    return pts[:2] + pts[2:n + 2] + pts[n + 2:-1] + pts[-1:]


def rpt(R, cz, t):
    return R * C(t), cz + R * S(t)


def finial(a, s, c, h=5.0, r=0.9):
    geo.lathe(a, s, c, [(r, 0), (r * 0.5, 0.3 * h), (r * 1.1, 0.45 * h), (r * 0.4, 0.75 * h), (0, h)], 10)


def spandrels(a, s, w, h, hs, y=0.0, d=0.9):
    """Triangles that turn a w x h rectangular opening into a lancet (filler between the corners and the arc)."""
    n = 6
    arc = [(w / 2 + w * C(RAD(180 - 60 * i / n)), hs + w * S(RAD(180 - 60 * i / n))) for i in range(n + 1)]
    for sx in (-1, 1):
        corner = (sx * w / 2, h)
        prev = None
        for i in range(n + 1):
            p = (sx * arc[i][0] if sx < 0 else arc[i][0], arc[i][1])
            if sx > 0:
                p = (-arc[i][0], arc[i][1])
            # mirror: arc is built for the left side; sx>0 mirrors it
            p = (-arc[i][0] * (1 if sx < 0 else -1) * -1, arc[i][1]) if False else ((arc[i][0] if sx < 0 else -arc[i][0]), arc[i][1])
            if prev is not None and p[1] < h and prev[1] <= h:
                geo.prism(a, s, (0, y, 0), [corner, prev, p], d)
            prev = p


# ------------------------------------------------------------------ sculpt helpers (lofts, lathes, chipped blocks)
JIT = {"HStone": 0.10, "HRock": 0.16, "DarkStone": 0.06, "HMarble": 0.035}  # stone noise in studs, applied in done()


def _put(a, s, rings, cyc_r=False, cyc_p=True, bev=0.0):
    bm = a.bm(s)
    geo._loft(bm, rings, cyc_r, cyc_p)
    geo._done(bm, bev)
    a.commit(s)  # mark placed at once, or the next a.box on this suffix would move these verts too


def frame(T, side):
    T = Vector(T).normalized()
    X = Vector(side) - T * Vector(side).dot(T)
    if X.length < 1e-5:
        X = Vector((1, 0, 0)) - T * T.x
    X.normalize()
    return X, X.cross(T)


def loft_path(a, s, path, prof, side=(0, 0, 1), scale=None, closed=False, bev=0.0, xf=None):
    """Lofts a closed 2D profile [(x, y)...] along a 3D polyline in any direction (geo.sweep fails on vertical paths).
    Profile x follows `side` (made normal to the path), y = x cross tangent; scale(i) -> k or (kx, ky) for ring i."""
    P = [Vector(p) for p in path]
    n, rings = len(P), []
    for i, p in enumerate(P):
        T = (P[(i + 1) % n] - P[i - 1]) if closed else (P[min(i + 1, n - 1)] - P[max(i - 1, 0)])
        X, Y = frame(T, side(i) if callable(side) else side)
        k = scale(i) if scale else 1.0
        kx, ky = k if isinstance(k, tuple) else (k, k)
        rings.append([p + X * (x * kx) + Y * (y * ky) for x, y in prof])
    _put(a, s, [[xf(q) for q in r] for r in rings] if xf else rings, closed, True, bev)


def circ(n, r=1.0):
    return [(r * C(2 * PI * j / n), r * S(2 * PI * j / n)) for j in range(n)]


def eloft(a, s, rows, n=16, fn=None, bev=0.0):
    """Stack of horizontal ellipses rows=(z, cx, cy, rx, ry), capped; fn(theta) scales the radius (keels, ridges)."""
    rings = [[Vector((cx + rx * (fn(t) if fn else 1) * C(t), cy + ry * (fn(t) if fn else 1) * S(t), z))
              for t in (2 * PI * j / n for j in range(n))] for z, cx, cy, rx, ry in rows]
    _put(a, s, rings, bev=bev)


def shell(a, s, rows, n=12, fn=None):
    """Curved plate: rows=(z, cx, cy, rx, ry, a0, a1, th) -> arc a0..a1 (radians, pi/2 = front +Y) thickened inward;
    fn(theta, z) scales the radius (cloak folds)."""
    rings = []
    for z, cx, cy, rx, ry, a0, a1, th in rows:
        out, inn = [], []
        for j in range(n + 1):
            t = a0 + (a1 - a0) * j / n
            k = fn(t, z) if fn else 1.0
            out.append(Vector((cx + rx * k * C(t), cy + ry * k * S(t), z)))
            inn.append(Vector((cx + (rx * k - th) * C(t), cy + (ry * k - th) * S(t), z)))
        rings.append(out + inn[::-1])
    _put(a, s, rings)


def lathe_at(a, s, prof, segs, c, axis=(0, 0, 1), closed=False, bev=0.0):
    """geo lathe profile [(r, h)...] revolved around `axis` through c."""
    bm = a.bm(s)
    geo._lathe(bm, prof, segs, closed)
    geo._done(bm, bev, c, Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized()).to_matrix())
    a.commit(s)


def rrect(hx, hy, cr, k=2):
    cr = max(0.0, min(cr, hx * 0.99, hy * 0.99))
    return [(sx * (hx - cr) + cr * C(RAD(90 * q + 90 * i / k)), sy * (hy - cr) + cr * S(RAD(90 * q + 90 * i / k)))
            for q, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))) for i in range(k + 1)]


def rloft(a, s, c, rows, k=2, rz=0.0):
    """Moulded rounded-rectangle stack rows=(z, hx, hy, corner_r) around c: plinths, caps, mouldings."""
    cs, sn = C(rz), S(rz)
    _put(a, s, [[Vector((c[0] + x * cs - y * sn, c[1] + x * sn + y * cs, c[2] + z)) for x, y in rrect(hx, hy, cr, k)]
                for z, hx, hy, cr in rows])


def block(a, s, pts, bev=0.12, chip=0.0, rng=None):
    """Chipped stone from 8 corners (geo._hexa order); chip pulls 1-2 random corners toward the centre."""
    P = [Vector(p) for p in pts]
    if chip and rng:
        cen = sum(P, Vector()) / 8
        for k in rng.sample(range(8), rng.choice((1, 2, 2))):
            d = cen - P[k]
            P[k] = P[k] + d.normalized() * min(chip * rng.uniform(0.5, 1.0), d.length * 0.3)
    geo._hexa(a.bm(s), P, bev)
    a.commit(s)


def bblock(a, s, c, size, rz=0.0, bev=0.15, chip=0.0, rng=None):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    cs, sn = C(rz), S(rz)
    q = ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy))
    block(a, s, [(c[0] + x * cs - y * sn, c[1] + x * sn + y * cs, c[2] + z) for z in (-hz, hz) for x, y in q], bev, chip, rng)


def wedge(a, s, c, r0, r1, t0, t1, z0, z1, bev=0.12, chip=0.0, rng=None):
    """Annular sector stone: radii r0..r1, angles t0..t1, heights z0..z1."""
    def P(r, t, z):
        return (c[0] + r * C(t), c[1] + r * S(t), c[2] + z)
    block(a, s, [P(r0, t0, z0), P(r0, t1, z0), P(r1, t1, z0), P(r1, t0, z0), P(r0, t0, z1), P(r0, t1, z1), P(r1, t1, z1), P(r1, t0, z1)],
          bev, chip, rng)


def parch(w, h):
    """Two-centred pointed arch with half-span w and rise h: (c, R); the right-hand arc is centred at (-c, 0)."""
    c = (h * h - w * w) / (2 * w)
    return c, w + c


def parc(c, rho, t):
    return -c + rho * C(t), rho * S(t)


def papex(c, rho):
    return math.acos(max(-1.0, min(1.0, c / rho)))


def pointed_pts(c, rho, n=8):
    """Closed outline (u, z) of a pointed arch of radius rho from the left springing over the apex to the right one."""
    ta = papex(c, rho)
    right = [parc(c, rho, ta * i / n) for i in range(n + 1)]
    return [(-u, z) for u, z in right] + [(u, z) for u, z in right[::-1]][1:]


def vous_ring(a, s, P, c, R, t, d0, d1, n=5, rng=None, chip=0.25, key=0.5, bev=0.1, gap=0.1):
    """Pointed arch of separate voussoirs between radii R..R+t, springing at z=0, depth d0..d1, n stones per side
    plus a proud two-piece keystone; P(u, z, d) maps the arch plane into the asset."""
    kd = (t / R) * 0.9  # keystone half-angle
    ta, tk = papex(c, R), papex(c, R + t + key)
    for sx in (1, -1):
        for i in range(n):
            g = gap / R
            t0, t1 = (ta - kd) * i / n + g, (ta - kd) * (i + 1) / n - g
            q = [parc(c, R, t0), parc(c, R, t1), parc(c, R + t, t1), parc(c, R + t, t0)]
            block(a, s, [P(sx * u, z, d) for d in (d0, d1) for u, z in q], bev, chip, rng)
        q = [parc(c, R, ta - kd + gap / R), (0.0, parc(c, R, ta)[1]), (0.0, parc(c, R + t + key, tk)[1]), parc(c, R + t + key, ta - kd + gap / R)]
        block(a, s, [P(sx * u, z, d) for d in (d0 - 0.25, d1 + 0.25) for u, z in q], bev)


CAP = 10000  # tris per exported mesh (lead's gate); common.check only enforces 20k


def etris(o):
    """Triangles of the mesh as exported (modifiers applied)."""
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    m = e.to_mesh()
    t = sum(len(p.vertices) - 2 for p in m.polygons)
    e.to_mesh_clear()
    return t


def done(a, jit=None):
    """Stone noise, then finish() with smooth shading, sharp edges by angle, a Bevel modifier on hard corners
    (dropped if it would pass CAP; blocks already carry a modelled bevel), a Decimate (UV-preserving collapse)
    only if the mesh is still over CAP, and a WeightedNormal modifier last."""
    J = dict(JIT, **(jit or {}))
    for s, bm in a.parts.items():
        if J.get(s):
            geo.jitter(bm.verts, J[s], seed=len(s))
    objs = a.finish(shade_flat=False)
    for o in objs:
        if hasattr(o.data, "set_sharp_from_angle"):
            o.data.set_sharp_from_angle(angle=RAD(38))
        b = o.modifiers.new("Bevel", 'BEVEL')
        b.limit_method, b.angle_limit, b.width, b.segments = 'ANGLE', RAD(60), 0.06, 1
        if etris(o) > CAP:
            o.modifiers.remove(b)
        t = etris(o)
        if t > CAP:
            d = o.modifiers.new("Decimate", 'DECIMATE')
            d.ratio = (CAP * 0.95) / t
            print(f"DECIMATE {o.name} {t} -> {etris(o)}")
        m = o.modifiers.new("WN", 'WEIGHTED_NORMAL')
        m.keep_sharp = True
    return objs


def build(items, spacing=200):
    reset()
    objs, origins = [], {}
    for i, (name, fn) in enumerate(items):
        a = Asset(name, (spacing * i, 0, 0))
        objs += done(a, fn(a))
        origins[name] = spacing * i
    return objs, origins


VIEW = (520, 640)


def strip(objs, asset):
    """Front | side | 45-degree renders of one asset composited into art/renders/sanct_hero_<asset>.png."""
    mine = [o for o in objs if o.name.rsplit("_", 1)[0] == asset]
    for o in bpy.context.scene.objects:
        if o.type == 'MESH':
            o.hide_render = o not in mine
    pts = [o.matrix_world @ Vector(b) for o in mine for b in o.bound_box]
    mn = Vector([min(p[i] for p in pts) for i in range(3)])
    mx = Vector([max(p[i] for p in pts) for i in range(3)])
    c, r = (mn + mx) / 2, (mx - mn).length / 2
    files, arrs = [], []
    for k, (az, el) in enumerate(((180, 8), (90, 8), (135, 28))):
        f = f"_tmp_{asset}_{k}.png"
        render(f, target=c, distance=r * 2.95, elev_deg=el, azim_deg=az, size=VIEW)
        files.append(os.path.join(RENDERS, f))
        im = bpy.data.images.load(files[-1])
        px = np.empty(len(im.pixels), dtype=np.float32)
        im.pixels.foreach_get(px)
        arrs.append(px.reshape(VIEW[1], VIEW[0], 4))
        bpy.data.images.remove(im)
    out = np.concatenate(arrs, axis=1)
    im = bpy.data.images.new(f"strip_{asset}", out.shape[1], out.shape[0], alpha=True)
    im.pixels.foreach_set(out.ravel())
    path = os.path.join(RENDERS, f"sanct_hero_{asset}.png")
    im.filepath_raw, im.file_format = path, 'PNG'
    im.save()
    bpy.data.images.remove(im)
    for f in files:
        os.remove(f)
    print("STRIP", path, f"size={tuple(round(v, 1) for v in (mx - mn))}")
    for o in bpy.context.scene.objects:
        o.hide_render = False


GLYPHS = [[(0, 1), (0.6, 0), (0, -1), (-0.6, 0)], [(0, 1), (0.8, -0.7), (-0.8, -0.7)], [(-0.22, 1), (0.22, 1), (0.22, -1), (-0.22, -1)],
          [(0, 1), (0.75, 0.15), (0.75, -0.45), (0, 0.25), (-0.75, -0.45), (-0.75, 0.15)],
          [(0.8 * C(PI / 3 * j + PI / 6), S(PI / 3 * j + PI / 6)) for j in range(6)]]


def plate(a, s, c, U, N, pts, th=0.15, bev=0.03):
    """Flat outline [(u, v)...] on the plane through c (u along U, v along U x N), extruded th along N."""
    c, U, N = Vector(c), Vector(U).normalized(), Vector(N).normalized()
    V = U.cross(N)
    r0 = [c + U * u + V * v for u, v in pts]
    _put(a, s, [r0, [p + N * th for p in r0]], bev=bev)


def rect(u0, v0, u1, v1):
    return [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]


def glyph(a, s, c, U, N, k, size=1.0, th=0.15):
    plate(a, s, c, U, N, [(u * size, v * size) for u, v in GLYPHS[k % len(GLYPHS)]], th)


def radial(t):
    return Vector((C(t), S(t), 0)), Vector((-S(t), C(t), 0))  # outward, counter-clockwise tangent


def octa(p):
    """Octagon lathe profile from apothems (geo.lathe segs=8, rz=22.5 deg puts the corners at 22.5 + 45k)."""
    return [(r / C(PI / 8), z) for r, z in p]


def hpipe(a, s, y0, y1, rx, rz, zc, th, n=10):
    """Lower half-pipe along Y (book spine): elliptical arc rx/rz around (0, zc), wall thickness th."""
    arc = [(C(PI + PI * j / n), S(PI + PI * j / n)) for j in range(n + 1)]
    prof = [(rx * x, zc + rz * z) for x, z in arc] + [((rx - th) * x, zc + (rz - th) * z) for x, z in arc[::-1]]
    _put(a, s, [[Vector((x, y, z)) for x, z in prof] for y in (y0, y1)])


# ------------------------------------------------------------------ HERO 1: CenterSpawn gazebo (deck top 12, columns r 28)
def g_dais(a):
    rng = random.Random(11)
    for k in range(5):
        R, z0, z1 = 48 - 4 * k, 2.4 * k, 2.4 * (k + 1)
        n, off = round(2 * PI * R / 7.5), rng.random()
        for i in range(n):
            g = 0.12 / R
            wedge(a, "HStone", (0, 0, 0), R - 3.2, R + rng.uniform(-0.12, 0.06), 2 * PI * (i + off) / n + g, 2 * PI * (i + 1 + off) / n - g,
                  z0, z1 - 0.55, 0.14, 0.35, rng)
        if k < 4:
            geo.lathe(a, "HMarble", (0, 0, 0), [(R - 7, z1 - 0.6), (R + 0.1, z1 - 0.6), (R + 0.35, z1 - 0.42), (R + 0.35, z1 - 0.15),
                                                 (R + 0.15, z1), (R - 7, z1)], 72, closed=True)
    geo.lathe(a, "HMarble", (0, 0, 0), [(29.4, 11.4), (32.1, 11.4), (32.35, 11.58), (32.35, 11.85), (32.15, 12), (29.4, 12)], 72, closed=True)
    ring(a, "HGold", (0, 0, 0), 32.3, 32.45, 11.6, 11.8)
    for r0, r1, n in ((24.3, 29.4, 24), (12.0, 21.7, 18)):
        for i in range(n):
            wedge(a, "HMarble", (0, 0, 0), r0, r1, 2 * PI * i / n + 0.08 / r1, 2 * PI * (i + 1) / n - 0.08 / r1, 11.4, 12.0, 0.1, 0.12, rng)
    ring(a, "HGold", (0, 0, 0), 23.7, 24.3, 11.4, 12.08)
    ring(a, "HGold", (0, 0, 0), 21.7, 22.3, 11.4, 12.08)
    ring(a, "HObs", (0, 0, 0), 22.25, 23.75, 11.4, 11.95)
    for i in range(24):
        o, tg = radial(2 * PI * (i + 0.5) / 24)
        glyph(a, "HRune", o * 23.0 + Vector((0, 0, 11.93)), tg, (0, 0, 1), i, 0.55, 0.1)
    geo.lathe(a, "HMarble", (0, 0, 0), [(0, 11.4), (12.05, 11.4), (12.05, 12.0), (0, 12.0)], 48)


def g_column(a):
    r = 3.3
    rloft(a, "HMarble", (0, 0, 0), [(0, 5.0, 5.0, 0.5), (1.3, 5.0, 5.0, 0.5), (1.5, 4.7, 4.7, 0.35), (2.0, 4.7, 4.7, 0.35)])
    geo.lathe(a, "HMarble", (0, 0, 0), [(4.3, 2.0), (4.45, 2.4), (4.3, 2.8), (3.85, 2.95), (3.75, 3.3), (3.95, 3.55), (3.8, 3.9), (r, 4.1)], 32)
    geo.lathe(a, "HMarble", (0, 0, 0), [(r, 4.0), (r * 1.03, 18), (r * 0.97, 34), (r * 0.88, 47.2)], 48, mod=lambda j: 0.93 if j % 2 == 0 else 1.0)
    ring(a, "HGold", (0, 0, 0), r * 0.97, r * 1.08, 4.0, 4.6, 32)
    ring(a, "HGold", (0, 0, 0), r * 0.85, r * 0.96, 46.6, 47.2, 32)
    geo.lathe(a, "HMarble", (0, 0, 0), [(r * 0.86, 47.0), (r * 0.95, 48.5), (r * 1.15, 50.0), (r * 1.35, 51.0), (r * 1.4, 51.4)], 24)
    for i in range(8):
        o, tg = radial(2 * PI * i / 8 + PI / 8)
        pts = [o * (r * f) + Vector((0, 0, z)) for f, z in ((0.92, 47.4), (1.2, 49.2), (1.55, 50.6), (1.72, 50.1))]
        loft_path(a, "HGold", pts, [(-0.75, 0), (0, 0.2), (0.75, 0), (0, -0.12)], side=tg, scale=lambda j: (0.6, 1.0, 0.85, 0.25)[j])
    rloft(a, "HMarble", (0, 0, 0), [(51.2, 4.7, 4.7, 0.3), (51.9, 5.0, 5.0, 0.35), (52.4, 5.0, 5.0, 0.35), (52.6, 5.3, 5.3, 0.45), (54.0, 5.3, 5.3, 0.45)])


def g_pedestal(a):
    q = RAD(22.5)
    geo.lathe(a, "HMarble", (0, 0, 0), octa([(0, 0), (10.6, 0), (10.6, 0.8), (10.1, 1.05), (0, 1.05)]), 8, q)
    geo.lathe(a, "HStone", (0, 0, 0), octa([(0, 1.0), (9.6, 1.0), (9.6, 4.7), (0, 4.7)]), 8, q)
    geo.lathe(a, "HMarble", (0, 0, 0), octa([(0, 4.6), (9.9, 4.6), (10.4, 5.0), (10.4, 5.5), (10.0, 5.75), (10.0, 6.0), (0, 6.0)]), 8, q)
    for z in (1.05, 4.25):
        geo.lathe(a, "HGold", (0, 0, 0), octa([(9.55, z), (9.75, z), (9.75, z + 0.35), (9.55, z + 0.35)]), 8, q, closed=True)
    for j in range(8):
        o, tg = radial(PI / 4 * j)
        c = o * 9.6 + Vector((0, 0, 2.85))
        for u0, v0, u1, v1 in ((-2.9, 1.2, 2.9, 1.5), (-2.9, -1.5, 2.9, -1.2), (-2.9, -1.2, -2.6, 1.2), (2.6, -1.2, 2.9, 1.2)):
            plate(a, "HMarble", c, tg, o, rect(u0, v0, u1, v1), 0.18)
        glyph(a, "HRune", c, tg, o, j, 0.9, 0.12)
        glyph(a, "HGold", o * 7.4 + Vector((0, 0, 5.98)), tg, (0, 0, 1), 0, 0.5, 0.08)
    ring(a, "HRune", (0, 0, 0), 5.9, 6.4, 5.95, 6.08, 48)
    glyph(a, "HRune", (0, 0, 5.98), (1, 0, 0), (0, 0, 1), 4, 1.8, 0.1)


def g_crown(a):
    rng = random.Random(5)
    c, R = parch(6.7, 8.8)
    t, Re = 2.6, 2.6 + parch(6.7, 8.8)[1]
    ap, hw, mt = 28 * C(PI / 8), 28 * S(PI / 8), math.tan(PI / 8)
    ta = papex(c, Re)
    arc = [parc(c, Re, ta * j / 9) for j in range(10)]
    for k in range(8):
        o, tg = radial(PI / 4 * k)

        def P(u, z, d, o=o, tg=tg):
            return tuple(o * (ap + d) + tg * u + Vector((0, 0, z)))
        vous_ring(a, "HMarble", P, c, R, t, -1.5, 1.5, n=5, rng=rng, chip=0.15, key=0.45)
        for sx in (1, -1):
            rings = [[Vector(P(sx * (hw + d * mt), z, d)) for d, z in ((-1.1, 0), (1.1, 0), (1.1, 12), (-1.1, 12))]]
            rings += [[Vector(P(sx * u, zz, d)) for d, zz in ((-1.1, z), (1.1, z), (1.1, 12), (-1.1, 12))] for u, z in arc]
            _put(a, "HStone", rings)
            for d, nn in ((1.1, o), (-1.1, -o)):
                lathe_at(a, "HGold", [(1.3, 0), (1.25, 0.2), (0.7, 0.42), (0, 0.5)], 8, P(sx * 8.4, 8.2, d), nn)
            for d in (1.5, -1.5):
                path = [Vector(P(sx * u, z, d)) for u, z in (parc(c, Re - 0.3, papex(c, Re - 0.3) * j / 9) for j in range(10))]
                loft_path(a, "HGold", path, [(0.22, 0), (0, 0.22), (-0.22, 0), (0, -0.22)], side=o)
    q = RAD(22.5)
    geo.lathe(a, "HMarble", (0, 0, 0), octa([(24.0, 12.0), (27.2, 12.0), (27.7, 12.5), (27.5, 13.0), (28.3, 13.8), (28.3, 15.0), (24.0, 15.0)]), 8, q, closed=True)
    geo.lathe(a, "HGold", (0, 0, 0), octa([(28.25, 14.0), (28.5, 14.0), (28.5, 14.5), (28.25, 14.5)]), 8, q, closed=True)
    for k in range(8):
        o, tg = radial(PI / 4 * k)
        finial(a, "HGold", tuple(o * 26.2 + Vector((0, 0, 15))), 4.5, 0.8)
        o, tg = radial(PI / 4 * k + q)
        tt = [PI / 2 * j / 10 for j in range(11)]
        loft_path(a, "HGold", [o * (5 + 23 * C(x)) + Vector((0, 0, 15 + 15 * S(x))) for x in tt], rrect(0.7, 0.9, 0.3, 1), side=tg)
        for j in (3, 5, 7):
            x = tt[j]
            nrm = (o * (15 * C(x)) + Vector((0, 0, 23 * S(x)))).normalized()
            lathe_at(a, "HGold", [(0.55, 0), (0.6, 0.35), (0.3, 0.9), (0, 1.3)], 6, o * (5 + 23 * C(x)) + Vector((0, 0, 15 + 15 * S(x))) + nrm * 0.7, nrm)
        finial(a, "HGold", tuple(o * 6.4 + Vector((0, 0, 30.8))), 2.4, 0.45)
    geo.lathe(a, "HGold", (0, 0, 0), [(4.6, 29.2), (7.4, 29.2), (7.8, 30.0), (7.4, 30.8), (4.6, 30.8)], 32, closed=True)


def book(a, k=1.0, paper="HPaper", cover="HCloth", gold="HGold", ink="HRune", seed=3):
    """Open book, spine along Y, pages to +-X, origin at the spine bottom; k=1 is about 43 wide, 30 deep."""
    rng = random.Random(seed)
    W, D, N = 20.6 * k, 14.0 * k, 14

    def zb(x):
        return 1.2 * k + (x - 0.3 * k) / (W - 0.3 * k) * 0.95 * k

    def zt(u, y, x):
        return zb(x) + k * (0.35 + 3.4 * math.sqrt(u) * (1 - 0.55 * u)) + 0.6 * k * u * u * (abs(y) / D) ** 3

    hpipe(a, cover, -D - 0.8 * k, D + 0.8 * k, 1.6 * k, 1.5 * k, 1.5 * k, 0.45 * k)
    for yy in (-0.6 * D, 0, 0.6 * D):
        hpipe(a, gold, yy - 0.5 * k, yy + 0.5 * k, 1.75 * k, 1.65 * k, 1.5 * k, 0.3 * k, 8)
    for sx in (1, -1):
        _put(a, cover, [[Vector((sx * x, y, z)) for x, z in ((1.5 * k, 1.0 * k), (21.4 * k, 1.6 * k), (21.4 * k, 2.15 * k), (1.5 * k, 1.5 * k))]
                        for y in (-D - 0.8 * k, D + 0.8 * k)], bev=0.12 * k)
        us = [(j / N) ** 1.3 for j in range(N + 1)]
        rings = []
        for y in [-D + 2 * D * i / 8 for i in range(9)]:
            xs = [0.3 * k + u * (W - 0.3 * k) for u in us]
            bot = [(x, zb(x)) for x in xs]
            top = [(x, zt(u, y, x)) for u, x in zip(us, xs)][::-1]
            h0, h1 = bot[-1][1], top[0][1]
            edge = [(W - 0.14 * k * (i % 2), h0 + (h1 - h0) * i / 5) for i in range(1, 5)]
            rings.append([Vector((sx * x, y, z)) for x, z in bot + edge + top])
        _put(a, paper, rings)
        for sy in (1, -1):
            plate(a, gold, (sx * 21.5 * k, sy * (D + 0.9 * k), 2.05 * k), (sx, 0, 0), (0, 0, 1),
                  [(0, 0), (-3.4 * k, 0), (0, sy * sx * 3.4 * k)], 0.25 * k)
        for j in range(8):
            y = -0.78 * D + j * 1.56 * D / 7
            x = 2.6 * k
            while x < W - 4 * k:
                x1 = min(x + rng.uniform(2.5, 6.5) * k, W - 2.2 * k)
                path = [Vector((sx * xx, y, zt((xx - 0.3 * k) / (W - 0.3 * k), y, xx) + 0.05 * k)) for xx in (x + (x1 - x) * i / 3 for i in range(4))]
                loft_path(a, ink, path, [(0.24 * k, 0.07 * k), (-0.24 * k, 0.07 * k), (-0.24 * k, -0.07 * k), (0.24 * k, -0.07 * k)], side=(0, 1, 0))
                x = x1 + rng.uniform(0.7, 1.2) * k


def g_page(a, seed):
    rng = random.Random(seed)
    A, T, B = rng.uniform(0.6, 1.4), rng.uniform(-1.2, 1.2), rng.uniform(0.4, 1.2)

    def z(x, y):
        return A * (x / 4) ** 2 + T * (x / 4) * (y / 5.5) + B * (y / 5.5) ** 2

    xs = [-4 + 8 * i / 10 for i in range(11)]
    _put(a, "HPaper", [[Vector((x, y, z(x, y) + dz)) for x, dz in [(x, 0.07) for x in xs] + [(x, -0.07) for x in xs[::-1]]]
                       for y in [-5.5 + 11 * j / 8 for j in range(9)]])
    for j in range(5):
        y = 3.6 - 1.7 * j
        x0, x1 = -3.0, rng.uniform(0.5, 3.0)
        loft_path(a, "HRune", [Vector((x, y, z(x, y) + 0.1)) for x in (x0 + (x1 - x0) * i / 3 for i in range(4))],
                  [(0.2, 0.05), (-0.2, 0.05), (-0.2, -0.05), (0.2, -0.05)], side=(0, 1, 0))


def g_runering(a, R, n):
    for z in (0.85, -0.85):
        geo.lathe(a, "HGold", (0, 0, 0), [(R + 0.28 * C(2 * PI * j / 6), z + 0.28 * S(2 * PI * j / 6)) for j in range(6)], 120, closed=True)
    for i in range(n):
        o, tg = radial(2 * PI * i / n)
        glyph(a, "HRune", o * R, -tg, o, i, 0.62, 0.14)
        o, tg = radial(2 * PI * (i + 0.5) / n)
        plate(a, "HGold", o * R, -tg, o, rect(-0.09, -0.85, 0.09, 0.85), 0.12, 0.0)


def build_gazebo():
    return build([("HubGazeboDais", g_dais), ("HubGazeboColumn", g_column), ("HubGazeboPedestal", g_pedestal), ("HubGazeboCrown", g_crown),
                  ("HubNarratorBook", lambda a: book(a)), ("HubBookPage1", lambda a: g_page(a, 1)), ("HubBookPage2", lambda a: g_page(a, 2)),
                  ("HubBookPage3", lambda a: g_page(a, 3)), ("HubRuneRing1", lambda a: g_runering(a, 30, 36)),
                  ("HubRuneRing2", lambda a: g_runering(a, 37, 44))])


# ------------------------------------------------------------------ HERO 2: Book Tower entrance (door opening 32 wide, apex 45)
PW, PS, PA = 16.0, 26.0, 45.0       # door half-span, springing, apex
PC, PR = parch(PW, PA - PS)         # 3.28, 19.28
RH = PR + 8.6                       # hood moulding outer radius
GB, GT, GU = 40.0, 86.0, 27.0       # wimperg base z, apex z, base half-width


def pP(u, z, d):
    return (u, -d, z)  # portal plane -> asset: d = depth into the wall (-Y)


def arc_z(u, rho):
    """Top of the pointed arch of radius rho (springing PS) above u, or None outside its span."""
    return PS + math.sqrt(max(0.0, rho * rho - (abs(u) + PC) ** 2)) if abs(u) <= rho - PC else None


def in_arch(u, z, rho):
    return abs(u) < rho - PC and z < arc_z(u, rho)


def fit(u, z, rho):
    """Moves a point inside the arch of radius rho out onto its outline (sideways below the springing, radially above)."""
    if not in_arch(u, z, rho):
        return u, z
    sx = 1 if u >= 0 else -1
    if z <= PS:
        return sx * (rho - PC), z
    du, dz = abs(u) + PC, z - PS
    L = math.hypot(du, dz)
    return sx * (-PC + du * rho / L), PS + dz * rho / L


def gline(u):
    return GB + (GT - GB) * (1 - abs(u) / GU)


def in_gable(u, z):
    return abs(u) <= GU and max(arc_z(u, RH) or GB, GB) <= z <= gline(u)


def crocket(a, c, nrm, k=1.0):
    lathe_at(a, "HGold", [(0.55 * k, 0), (0.6 * k, 0.35 * k), (0.3 * k, 0.9 * k), (0, 1.3 * k)], 6, c, nrm)


def t_core(a, rho, d0, d1, top=72.0, half=34.0):
    """Dark wall mass behind the facade with a pointed hole of radius rho (hidden structure, closes every gap)."""
    ta = papex(PC, rho)
    arc = [parc(PC, rho, ta * j / 10) for j in range(11)]
    for sx in (1, -1):
        rings = [[Vector(pP(sx * half, z, d)) for d, z in ((d0, PS), (d1, PS), (d1, top), (d0, top))]]
        rings += [[Vector(pP(sx * u, z + PS, d)) for d, z in ((d0, z), (d1, z), (d1, top - PS), (d0, top - PS))] for u, z in arc]
        _put(a, "DarkStone", rings)
        u0 = rho - PC
        block(a, "DarkStone", [pP(sx * u, z, d) for z in (0, PS) for u, d in ((u0, d0), (half, d0), (half, d1), (u0, d1))], 0.0)


def t_portal(a):
    """Gothic portal on the front plane y=0, origin at the sill centre: three chipped archivolt orders stepping back 4 each,
    colonnettes, hood moulding with label stops, ashlar wall fitted to the hood, buttresses with crocketed pinnacles,
    a wimperg with a gold book medallion, timber double doors 13 deep and a dark core behind."""
    rng = random.Random(21)
    for k in range(3):
        rho, d0, d1 = PR + 2.4 * k, 9.0 - 4.0 * k, 13.0 - 4.0 * k
        vous_ring(a, "HMarble", lambda u, z, d: pP(u, z + PS, d), PC, rho, 2.4, d0, d1, n=6, rng=rng, chip=0.2, key=0.5)
        u0 = rho - PC
        for sx in (1, -1):
            block(a, "HMarble", [pP(sx * u, z, d) for z in (0, 1.2) for u, d in ((u0 - 0.3, d0 - 0.3), (u0 + 2.7, d0 - 0.3), (u0 + 2.7, d1), (u0 - 0.3, d1))], 0.15)
            z, i = 1.2, 0
            while z < PS - 0.1:
                h = min(rng.uniform(2.3, 3.1), PS - z)
                p = 0.3 if i % 2 else 0.0
                block(a, "HMarble", [pP(sx * u, zz, d) for zz in (z + 0.06, z + h - 0.06) for u, d in ((u0, d0 - p), (u0 + 2.4, d0 - p), (u0 + 2.4, d1), (u0, d1))],
                      0.12, 0.25, rng)
                z, i = z + h, i + 1
            if k < 2:  # colonnette in the re-entrant corner in front of this order
                c = pP(sx * (u0 + 2.4 - 0.9), 0, d0 - 0.9)
                geo.lathe(a, "HMarble", c, [(0, 0), (1.25, 0), (1.25, 0.5), (0.95, 0.9), (1.05, 1.2), (0.78, 1.5), (0.72, 24.2), (0.9, 24.5), (1.15, 25.2),
                                            (1.35, 25.6), (1.35, 26), (0, 26)], 10)
                ring(a, "HGold", c, 0.68, 0.9, 12.8, 13.3, 10)
    # hood moulding with label stops
    hp = pointed_pts(PC, RH - 0.7, 12)
    path = [Vector((hp[0][0], 0.4, PS - 3))] + [Vector((u, 0.4, z + PS)) for u, z in hp] + [Vector((hp[-1][0], 0.4, PS - 3))]
    loft_path(a, "HMarble", path, [(-0.6, -0.7), (0.5, -0.7), (0.8, -0.3), (0.8, 0.3), (0.5, 0.7), (-0.6, 0.7)], side=(0, 1, 0))
    for sx in (1, -1):
        lathe_at(a, "HMarble", [(0, 0), (1.2, 0), (1.3, 0.6), (0.9, 1.3), (0, 1.6)], 10, (sx * (RH - 0.7 - PC), -0.2, PS - 3.6), (0, 1, 0))
    # ashlar wall between the buttresses, fitted around the hood, hidden behind the wimperg
    z, i = 0.0, 0
    while z < 71.9:
        h = 3.6
        u = -27.0 - (rng.uniform(0, 3) if i % 2 else 0)
        while u < 27.0:
            w = rng.uniform(4.5, 7.5)
            u0, u1 = max(u, -27.0), min(u + w, 27.0)
            cs = [(u0 + 0.06, z + 0.06), (u1 - 0.06, z + 0.06), (u1 - 0.06, z + h - 0.06), (u0 + 0.06, z + h - 0.06)]
            if u1 - u0 > 1.0 and not all(in_arch(x, y, RH) or in_gable(x, y) for x, y in cs):
                f = [fit(x, y, RH) for x, y in cs]
                df = rng.uniform(-0.15, 0.1)
                block(a, "HStone", [pP(x, y, d) for d in (df, 1.6) for x, y in f], 0.14, 0.3, rng)
            u += w
        z, i = z + h, i + 1
    t_core(a, PR + 7.5, 0.9, 5.3)
    t_core(a, PR + 2.7, 5.3, 14.5)
    t_buttresses(a, rng)
    t_wimperg(a)
    t_doors(a, rng)
    block(a, "HMarble", [pP(u, z, d) for z in (-1.0, 0.0) for u, d in ((-18, -0.6), (18, -0.6), (18, 14.5), (-18, 14.5))], 0.15)


def t_buttresses(a, rng):
    """Coursed buttress piers at |x| 27..34 (5 proud, set back to 3.5 above 43) with a weathering, cap and crocketed pinnacle."""
    for sx in (1, -1):
        z, i = 0.0, 0
        while z < 71.9:
            y1 = 5.0 if z < 43 else 3.5
            cuts = (27.0, 34.0) if i % 2 else (27.0, 30.5 + rng.uniform(-0.8, 0.8), 34.0)
            for u0, u1 in zip(cuts, cuts[1:]):
                block(a, "HStone", [(sx * u, y, zz) for zz in (z + 0.06, z + 3.54) for u, y in ((u0 + 0.06, -1.0), (u1 - 0.06, -1.0), (u1 - 0.06, y1), (u0 + 0.06, y1))],
                      0.14, 0.3, rng)
            z, i = z + 3.6, i + 1
        block(a, "HMarble", [(sx * u, y, z) for z, yy in ((43.2, 5.3), (45.0, 3.6)) for u, y in ((26.8, -1.0), (34.2, -1.0), (34.2, yy), (26.8, yy))], 0.12)
        cx = sx * 30.5
        rloft(a, "HMarble", (cx, 1.25, 0), [(71.9, 3.7, 2.45, 0.2), (72.6, 3.9, 2.65, 0.25), (73.2, 3.9, 2.65, 0.25), (73.6, 3.3, 2.1, 0.2)])
        rloft(a, "HStone", (cx, 1.25, 0), [(73.5, 2.6, 1.8, 0.15), (80.0, 2.6, 1.8, 0.15)])
        plate(a, "HRune", (cx, 3.04, 76.7), (1, 0, 0), (0, 1, 0), rect(-0.3, -2.2, 0.3, 2.2), 0.1)
        rloft(a, "HMarble", (cx, 1.25, 0), [(79.8, 2.7, 1.9, 0.2), (80.4, 3.0, 2.2, 0.25), (80.9, 2.8, 2.0, 0.2)])
        geo.lathe(a, "HMarble", (cx, 1.25, 80.8), [(2.0 * math.sqrt(2), 0), (0, 8.0)], 4, RAD(45))
        for h in (2.4, 4.9):
            for dx, dy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
                dr = Vector((dx, dy, 0)).normalized()
                crocket(a, Vector((cx, 1.25, 80.8 + h)) + dr * (2.0 * math.sqrt(2) * (1 - h / 8)), dr * 0.7 + Vector((0, 0, 0.7)), 0.8)
        finial(a, "HGold", (cx, 1.25, 88.4), 3.2, 0.7)


def t_wimperg(a):
    """Crocketed gable over the hood: stone field, marble coping, gold book medallion ringed by runes, finial."""
    for sx in (1, -1):
        rings = []
        for u in (GU * (1 - j / 16) for j in range(17)):
            zb = max(arc_z(u, RH) or GB, GB)
            zt = max(gline(u), zb)
            rings.append([Vector((sx * u, y, z)) for y, z in ((0.0, zb), (0.7, zb), (0.7, zt), (0.0, zt))])
        _put(a, "HStone", rings)
        A, B = Vector((sx * (GU + 1.0), 0.9, GB - 0.6)), Vector((0, 0.9, GT + 0.4))
        loft_path(a, "HMarble", [A, B], rrect(0.9, 1.0, 0.3, 1), side=(0, 1, 0))
        T = (B - A).normalized()
        n = Vector((sx * abs(T.z), 0, abs(T.x)))
        for t in (0.18, 0.34, 0.5, 0.66, 0.82):
            crocket(a, A + (B - A) * t + n * 0.9, n + Vector((0, 0, 0.4)), 1.3)
    lathe_at(a, "HGold", [(0, 0), (3.2, 0), (3.4, 0.3), (3.2, 0.6), (2.6, 0.75), (2.5, 0.55), (0, 0.55)], 24, (0, 0.7, 68.0), (0, 1, 0))
    for sx in (1, -1):
        plate(a, "HMarble", (0, 1.25, 68.0), (1, 0, 0), (0, 1, 0), [(sx * 0.15, -1.3), (sx * 2.3, -0.8), (sx * 2.3, 1.5), (sx * 0.15, 1.0)], 0.25)
    for i in range(10):
        t = 2 * PI * i / 10
        glyph(a, "HRune", (4.6 * S(t), 0.75, 68.0 + 4.6 * C(t)), (1, 0, 0), (0, 1, 0), i, 0.55, 0.1)
    finial(a, "HGold", (0, 0.9, GT + 1.2), 6.0, 1.2)


def t_doors(a, rng):
    """Pointed timber double doors (planks with pointed tops), iron straps with spear ends, ring pulls, gold studs."""
    for sx in (1, -1):
        for j in range(8):
            u0, u1 = 0.08 + 2.0 * j, min(0.08 + 2.0 * (j + 1) - 0.12, PW - 0.05)
            d0 = 13.0 + (0.12 if j % 2 else 0.0)
            q = [(u0, d0), (u1, d0), (u1, 14.2), (u0, 14.2)]
            zt = {u0: arc_z(u0, PR) - 0.08, u1: arc_z(u1, PR) - 0.08}
            block(a, "HTimber", [pP(sx * u, 0.05, d) for u, d in q] + [pP(sx * u, zt[u], d) for u, d in q], 0.1)
        for zs in (5.0, 14.0, 23.0, 32.0):
            ue = min(14.0, math.sqrt(PR * PR - (zs + 1.0 - PS) ** 2) - PC - 2.0) if zs + 1.0 > PS else 14.0
            block(a, "HIron", [pP(sx * u, z, d) for z in (zs, zs + 0.9) for u, d in ((0.5, 12.7), (ue, 12.7), (ue, 13.05), (0.5, 13.05))], 0.06)
            plate(a, "HIron", pP(sx * ue, zs + 0.45, 12.78), (1, 0, 0), (0, 1, 0), [(0, -0.9), (sx * 1.4, 0), (0, 0.9), (-sx * 0.4, 0)], 0.12)
            for u in [1.6 + 3.0 * m for m in range(6) if 1.6 + 3.0 * m < ue - 0.8]:
                lathe_at(a, "HGold", [(0, 0), (0.32, 0), (0.26, 0.18), (0, 0.26)], 6, pP(sx * u, zs + 0.45, 12.7), (0, 1, 0))
        lathe_at(a, "HIron", [(0.9 + 0.17 * C(2 * PI * j / 6), 0.17 * S(2 * PI * j / 6)) for j in range(6)], 12, pP(sx * 1.7, 17.6, 12.5), (0, 1, 0), closed=True)
        lathe_at(a, "HGold", [(0, 0), (0.6, 0), (0.5, 0.3), (0, 0.45)], 8, pP(sx * 1.7, 18.5, 12.95), (0, 1, 0))
    block(a, "HIron", [pP(u, z, d) for z in (0.05, PA - 0.4) for u, d in ((-0.25, 12.8), (0.25, 12.8), (0.25, 13.1), (-0.25, 13.1))], 0.05)


def crag(a, s, base, h, r, rng, lean=(0.0, 0.0), n=9, rows=6, taper=0.5, sq=1.0):
    """Faceted rock mass: an irregular n-gon lofted up h with taper, lean, low-frequency bulges and a ledge every third
    row (strata), squashed to sq in y, with a slumped top."""
    rad = [rng.uniform(0.8, 1.15) for _ in range(n)]
    ph, off, k0 = rng.uniform(0, 2 * PI), Vector((rng.uniform(0, 99), rng.uniform(0, 99), rng.uniform(0, 99))), rng.randrange(3)
    rings = []
    for k in range(rows + 1):
        f = k / rows
        rr = r * (1 - (1 - taper) * f ** 1.3) * (1.12 if (k + k0) % 3 == 1 and 0 < k < rows else 1.0)
        wob = (rng.uniform(-0.07, 0.07) * r, rng.uniform(-0.05, 0.05) * r) if 0 < k < rows else (0.0, 0.0)
        cx, cy, z = base[0] + lean[0] * h * f + wob[0], base[1] + lean[1] * h * f + wob[1], base[2] + h * f
        ring = []
        for j in range(n):
            t = ph + 2 * PI * j / n
            q = rr * rad[j] * (1 + 0.2 * noise.noise(off + Vector((C(t), S(t), z * 0.05)) * 1.6))
            ring.append(Vector((cx + q * C(t), cy + q * sq * S(t), z + (rng.uniform(-0.2, 0.2) * h / rows if 0 < k < rows else 0))))
        rings.append(ring)
    cen = sum(rings[-1], Vector()) / n
    rings.append([cen + (p - cen) * 0.6 + Vector((0, 0, h * rng.uniform(0.02, 0.06))) for p in rings[-1]])
    _put(a, s, rings)


def cliff_wall(a, s, seed):
    """One continuous rock face behind and around the facade: a cross-section whose front edge (x every 3 studs) wanders
    with V fissures, ribs and per-point chips, lofted up through 8 strata bands of uneven height. Each band is cut into
    blocks ~9 studs wide that sit forward or back, and most bands end in a lip ledge. The face leans back with height,
    every point rises to its own jagged top, the crest rolls back, and the wings fall away to the ground. Front stays
    behind y=-6 in |x|<30, wraps forward round the buttresses (y~+1 at |x| 38..60) and recedes on the wings."""
    rng = random.Random(seed)
    off = Vector((seed * 7.1, seed * 3.3, seed * 1.9))
    xs = [-96 + 3 * i for i in range(65)]
    jit = [(rng.uniform(-0.9, 0.9), rng.uniform(-1.5, 1.5)) for _ in xs]

    def ss(e0, e1, v):
        t = max(0.0, min(1.0, (v - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)

    def top(x, j):
        return (114 - 100 * ss(48, 96, abs(x)) + 9 * noise.noise(off + Vector((x * 0.045, 0.5, 0)))
                + 4 * noise.noise(off + Vector((x * 0.16, 2.5, 0))) + jit[j][1])

    def fy(x, z, f):
        ax = abs(x)
        y = -6 + 7 * ss(30, 38, ax) - 15 * ss(62, 96, ax) - 7 * f
        return (y + 4.0 * abs(noise.noise(off + Vector((x * 0.07, 5, z * 0.012)))) - 1.5
                + 1.6 * noise.noise(off + Vector((x * 0.05, 9, z * 0.05))))

    w = [rng.uniform(0.7, 1.3) for _ in range(8)]
    fb = [sum(w[:b]) / sum(w) for b in range(9)]
    rings, z0 = [], -16
    for b in range(8):
        sh, blk = rng.uniform(0, 9), [rng.uniform(-2.6, 1.6) for _ in range(24)]
        lip = 1.8 if rng.random() < 0.65 else 0.5
        for fo, dy in ((0.0, -0.4), (0.82, 0.0), (0.9, lip)):
            f = fb[b] + (fb[b + 1] - fb[b]) * fo
            ring = []
            for j, x in enumerate(xs):
                z = z0 + (top(x, j) - z0) * f
                y = fy(x, z, f) + jit[j][0] + (blk[int((x + 96 + sh) // 9)] + dy if b else 0.0)
                ring.append(Vector((x, y, z)))
            ring += [ring[-1] + Vector((0, -7, 0)), Vector((0, -46, ring[32].z)), ring[0] + Vector((0, -7, 0))]  # wedge back: thin wings
            rings.append(ring)
    last, nf = rings[-1], len(xs)
    rings.append([Vector((p.x, p.y - 4, p.z + 2.5)) if i < nf else p for i, p in enumerate(last)])
    rings.append([Vector((p.x, p.y - 12, p.z + 3.5)) if i < nf else p for i, p in enumerate(last)])
    _put(a, s, rings)
    for x, y, h, r in ((-50, -20, 22, 15), (-24, -24, 30, 13), (9, -21, 19, 16), (43, -25, 27, 14)):  # crest crags rooted in the wall
        crag(a, "Rock", (x, y, top(x, int((x + 96) // 3)) - 14), h, r, rng, lean=(rng.uniform(-0.08, 0.08), -0.06), taper=0.35, sq=0.65)


def tower_crags(a):
    """Buttress crags either side of the portal and boulders at its foot (seed 33), shared by the cliff and the crags."""
    rng = random.Random(33)
    for sx in (1, -1):
        for u, y, h, r in ((47, 5, 46, 9), (61, 7, 30, 11), (75, 1, 56, 12), (89, -9, 28, 10)):
            crag(a, "Rock", (sx * (u + rng.uniform(-1.5, 1.5)), y, -16), h + rng.uniform(-4, 4), r, rng,
                 lean=(-sx * 0.04, -0.05), taper=0.6, sq=0.8)
        for u, y, h, r in ((40, 11, 12, 5.5), (52, 16, 9, 4.5), (66, 17, 13, 6.5), (81, 12, 15, 7.5)):
            crag(a, "Rock", (sx * u, y, -16), h, r, rng, n=8, rows=3, taper=0.6)


def t_crags(a):
    """HubTowerCliff without its rock wall or crest boulders (same origin): for the hub tower, whose walk-in lobby sits
    right behind the portal, so only the crags framing the gate remain."""
    tower_crags(a)
    return {"Rock": 0.16}


def t_cliff(a):
    """Cliff the facade is set into (same origin as HubTowerPortal, z -16 = ground): one continuous stratified rock face
    rising above the gable, broad buttress crags framing it either side and boulders at the foot."""
    cliff_wall(a, "HRock", 3)
    tower_crags(a)
    return {"Rock": 0.16}


def t_steps(a):
    """48-wide flight of 16 risers (1.0 x 2.125) rising toward -Y to the portal sill at z 16, origin at the footprint
    centre on the ground: chipped stones over a dark core, sloped cheek walls, baluster rails and newel posts."""
    rng = random.Random(7)
    _put(a, "DarkStone", [[Vector((x, y, z)) for y, z in ((17, 0), (-17, 0), (-17, 15.0))] for x in (-23.9, 23.9)])
    for k in range(16):
        yf, yb, z = 17 - 2.125 * k + 0.15, 17 - 2.125 * (k + 1) - 0.4, float(k)
        cuts = [-24.0] + sorted(rng.uniform(-24 + 9 * m, -24 + 9 * m + 6) + (4.5 if k % 2 else 0) for m in range(1, 5)) + [24.0]
        cuts = [c for c in cuts if -24 <= c <= 24]
        for x0, x1 in zip(cuts, cuts[1:]):
            bblock(a, "HStone", ((x0 + x1) / 2, (yf + yb) / 2, z + 0.5), (x1 - x0 - 0.1, yf - yb, 0.98), 0.0, 0.12, 0.2, rng)

    def zw(y):
        return 1.2 + 16 * (17 - y) / 34

    for sx in (1, -1):
        x0, x1, xc = sx * 24.0, sx * 27.2, sx * 25.6
        for m in range(8):
            ya, yb = 17 - 34 * m / 8, 17 - 34 * (m + 1) / 8
            for lo, hi in ((0.0, 0.5), (0.5, 1.0)):
                block(a, "HStone", [(x, y, zw(y) * f) for f in (lo, hi) for x, y in ((x0, ya), (x1, ya), (x1, yb), (x0, yb))], 0.14, 0.25, rng)
        for zo, prof in ((0.25, rrect(1.9, 0.35, 0.15, 1)), (3.75, rrect(1.4, 0.45, 0.2, 1))):
            loft_path(a, "HMarble", [Vector((xc, y, zw(y) + zo)) for y in (14.6, -14.6)], prof, side=(1, 0, 0))
        for m in range(11):
            y = 12.0 - 2.4 * m
            geo.lathe(a, "HMarble", (xc, y, zw(y) + 0.4), [(0, 0), (0.6, 0), (0.6, 0.3), (0.35, 0.5), (0.55, 1.2), (0.62, 1.6), (0.4, 2.2),
                                                         (0.3, 2.5), (0.5, 2.8), (0.5, 3.1), (0, 3.1)], 6)
        for y in (15.2, -15.2):
            top = zw(y) + 4.8
            rloft(a, "HStone", (xc, y, 0), [(0, 2.0, 2.0, 0.2), (top, 2.0, 2.0, 0.2)])
            rloft(a, "HMarble", (xc, y, 0), [(top - 0.1, 2.2, 2.2, 0.25), (top + 0.5, 2.5, 2.5, 0.3), (top + 1.0, 2.2, 2.2, 0.2)])
            geo.lathe(a, "HGold", (xc, y, top + 1.0), [(0, 0), (0.9, 0), (0.6, 0.4), (1.1, 1.1), (0.8, 1.8), (0, 2.1)], 10)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                glyph(a, "HRune", (xc + dx * 2.02, y + dy * 2.02, top - 2.4), (dy, -dx, 0) if dy else (0, dx, 0), (dx, dy, 0), 2 + dx + 2 * dy, 0.7, 0.1)


def keel(k):
    return lambda t: 1 + k * max(0.0, S(t)) ** 6  # front ridge on lofted armour


def guardian(a):
    """Marble knight statue 36 tall on its own 6-stud plinth, greatsword planted point-down in front, hands stacked on the
    grip, great helm with a glowing eye slit, dark stone cloak. Lofted and lathed throughout."""
    rloft(a, "HMarble", (0, 0, 0), [(0, 5.8, 5.8, 0.4), (0.8, 5.8, 5.8, 0.4), (1.05, 5.45, 5.45, 0.3), (1.3, 5.0, 5.0, 0.2)])
    rloft(a, "HStone", (0, 0, 0), [(1.2, 5.0, 5.0, 0.2), (5.1, 5.0, 5.0, 0.2)])
    rloft(a, "HMarble", (0, 0, 0), [(5.0, 5.05, 5.05, 0.2), (5.35, 5.5, 5.5, 0.3), (5.75, 5.5, 5.5, 0.3), (6.0, 5.2, 5.2, 0.25)])
    for t in (PI / 2, 0, PI):
        o, tg = radial(t)
        plate(a, "HMarble", o * 5.0 + Vector((0, 0, 3.15)), -tg, o, rect(-3.5, -1.35, 3.5, 1.35), 0.14)
        glyph(a, "HRune", o * 5.14 + Vector((0, 0, 3.15)), -tg, o, int(t * 3), 0.9, 0.1)
        for sx in (1, -1):
            glyph(a, "HGold", o * 5.14 + Vector((0, 0, 3.15)) - tg * (sx * 2.3), -tg, o, 4, 0.55, 0.1)
    Z = 6.0
    for sx in (1, -1):
        x = sx * 2.2
        eloft(a, "HMarble", [(Z + 0.0, x, 0.9, 1.3, 2.5), (Z + 0.9, x, 0.8, 1.35, 2.4), (Z + 1.6, x, 0.1, 1.2, 1.5), (Z + 2.2, x, -0.2, 1.05, 1.1)], 16)
        eloft(a, "HMarble", [(Z + 2.0, x, -0.2, 1.05, 1.1), (Z + 4.5, x * 1.02, -0.1, 1.25, 1.3), (Z + 6.6, x * 1.04, 0, 1.2, 1.25),
                             (Z + 8.4, x * 1.06, 0, 1.12, 1.18)], 16, keel(0.18))
        eloft(a, "HMarble", [(Z + 8.0, x * 1.07, 0.3, 1.0, 1.0), (Z + 8.6, x * 1.07, 0.35, 1.35, 1.45), (Z + 9.3, x * 1.07, 0.35, 1.3, 1.4),
                             (Z + 9.9, x * 1.07, 0.3, 0.9, 0.9)], 14, keel(0.25))
        eloft(a, "HMarble", [(Z + 9.5, x * 1.07, 0, 1.25, 1.3), (Z + 12.0, x * 1.04, 0, 1.6, 1.65), (Z + 14.5, x * 0.95, 0, 1.85, 1.8)], 16)
    for i in range(3):  # fauld lames, lowest flares most
        rx, ry, z1 = 3.8 + 0.25 * i, 2.55 + 0.15 * i, Z + 16.2 - 0.9 * i
        eloft(a, "HMarble", [(z1 - 1.1, 0, 0, rx + 0.2, ry + 0.15), (z1, 0, 0, rx, ry)], 20)
    eloft(a, "HIron", [(Z + 15.9, 0, 0.05, 3.85, 2.65), (Z + 16.6, 0, 0.05, 3.8, 2.62)], 20)
    lathe_at(a, "HGold", [(0, 0), (0.75, 0), (0.75, 0.2), (0.45, 0.35), (0, 0.35)], 10, (0, 2.6, Z + 16.25), (0, 1, 0))
    eloft(a, "HMarble", [(Z + 16.4, 0, 0, 3.7, 2.5), (Z + 17.5, 0, 0.1, 3.6, 2.5), (Z + 19.5, 0, 0.2, 4.2, 2.8), (Z + 21.5, 0, 0.2, 4.6, 2.9),
                         (Z + 23.0, 0, 0.1, 4.4, 2.6), (Z + 23.6, 0, 0, 3.4, 2.1)], 20, keel(0.12))
    geo.lathe(a, "HMarble", (0, 0, Z), [(2.6, 23.2), (2.45, 23.9), (1.9, 24.5), (1.5, 24.6)], 16)
    for sx in (1, -1):
        ax = Vector((sx * 0.55, 0, 0.83)).normalized()
        pc = Vector((sx * 4.7, 0, Z + 22.4))
        lathe_at(a, "HMarble", [(2.5, -0.9), (3.0, -0.6), (3.05, 0.1), (2.6, 0.9), (1.8, 1.4), (0.8, 1.6), (0, 1.62)], 16, pc, ax)
        lathe_at(a, "HMarble", [(2.6, -0.5), (3.25, -0.2), (3.3, 0.3), (2.6, 0.6)], 16, pc - ax * 1.1, ax)
        lathe_at(a, "HMarble", [(2.7, -0.5), (3.45, -0.2), (3.5, 0.3), (2.7, 0.6)], 16, pc - ax * 2.0, ax)
        lathe_at(a, "HGold", [(3.08 + 0.16 * C(2 * PI * j / 6), 0.16 * S(2 * PI * j / 6)) for j in range(6)], 20, pc + ax * 0.05, ax, closed=True)
        wz = 15.2 if sx > 0 else 13.8  # right hand above the left
        P = [Vector((sx * 5.0, 0, Z + 21.5)), Vector((sx * 5.35, 0.4, Z + 19.0)), Vector((sx * 5.6, 0.8, Z + 16.5)),
             Vector((sx * 3.6, 2.5, Z + wz + 0.9)), Vector((sx * 1.5, 3.9, Z + wz))]
        loft_path(a, "HMarble", P, circ(12), side=(0, 1, 0), scale=lambda i: (1.15, 1.08, 1.0, 1.0, 0.88)[i])
        lathe_at(a, "HMarble", [(0, 0), (1.35, 0), (1.05, 0.55), (0, 0.75)], 12, (sx * 6.25, 0.8, Z + 16.6), (sx, -0.2, 0))
        z0 = Z + wz - 0.65
        eloft(a, "HMarble", [(z0, 0, 4.2, 1.0, 0.9), (z0 + 0.3, 0, 4.2, 1.25, 1.12), (z0 + 1.0, 0, 4.25, 1.25, 1.15), (z0 + 1.3, 0, 4.2, 0.9, 0.82)],
              14, keel(0.12))
    eloft(a, "HMarble", [(Z + 24.4, 0, 0.1, 1.85, 2.0), (Z + 25.3, 0, 0.15, 2.0, 2.2), (Z + 26.8, 0, 0.15, 2.05, 2.25), (Z + 28.1, 0, 0.1, 1.95, 2.1),
                         (Z + 28.9, 0, 0.0, 1.6, 1.7), (Z + 29.4, 0, 0, 0.9, 0.95), (Z + 29.6, 0, 0, 0.2, 0.2)], 16, keel(0.1))
    eloft(a, "HGold", [(Z + 25.5, 0, 0.15, 2.12, 2.32), (Z + 26.1, 0, 0.15, 2.14, 2.34)], 20)
    slit = [Vector((2.08 * C(t), 0.15 + 2.3 * S(t) * keel(0.1)(t), Z + 27.0)) for t in (RAD(d) for d in range(35, 150, 10))]
    loft_path(a, "HRune", slit, [(0.17, 0.12), (-0.17, 0.12), (-0.17, -0.12), (0.17, -0.12)], side=(0, 0, 1))
    plate(a, "HMarble", (-0.2, 0, Z), (0, -1, 0), (1, 0, 0),
          [(-1.6, 28.6), (-0.8, 30.1), (0.4, 30.8), (1.7, 30.5), (2.6, 28.3), (1.7, 28.8), (0.2, 29.4), (-1.0, 29.1)], 0.4, 0.08)

    def folds(t, z):
        return 1 + 0.06 * S(7 * t + 0.7) * (1.4 - (z - Z) / 24)

    shell(a, "DarkStone", [(Z + 24.2, 0, -0.4, 3.4, 2.5, RAD(196), RAD(344), 0.35), (Z + 22.0, 0, -0.5, 4.9, 3.2, RAD(190), RAD(350), 0.4),
                           (Z + 18.0, 0, -0.6, 5.2, 3.5, RAD(188), RAD(352), 0.45), (Z + 12.0, 0, -0.8, 5.0, 3.8, RAD(188), RAD(352), 0.45),
                           (Z + 6.0, 0, -1.0, 5.2, 4.1, RAD(186), RAD(354), 0.45), (Z + 0.7, 0, -1.2, 5.5, 4.3, RAD(184), RAD(356), 0.45)], 20, folds)
    blade = [(1.2, 0), (0.38, 0.27), (-0.38, 0.27), (-1.2, 0), (-0.38, -0.27), (0.38, -0.27)]
    loft_path(a, "HRune", [Vector((0, 4.47, Z + 3.0)), Vector((0, 4.47, Z + 11.6))], rrect(0.13, 0.05, 0.02, 1), side=(1, 0, 0))  # rune fuller
    loft_path(a, "HMarble", [Vector((0, 4.2, Z + z)) for z in (-0.4, 0.9, 3.5, 12.7)], blade, side=(1, 0, 0),
              scale=lambda i: (0.05, 0.7, 0.92, 1.0)[i])
    loft_path(a, "HGold", [Vector((x, 4.2, Z + 12.9 + 0.035 * x * x)) for x in (-4.2, -3.0, -1.5, 0, 1.5, 3.0, 4.2)], circ(8, 0.36), side=(0, 1, 0),
              scale=lambda i: (0.8, 0.9, 1.1, 1.3, 1.1, 0.9, 0.8)[i])
    for sx in (1, -1):
        geo.lathe(a, "HGold", (sx * 4.3, 4.2, Z + 13.45), [(0.45, -0.3), (0.55, 0.0), (0.4, 0.3), (0, 0.5)], 8)
    lathe_at(a, "HGold", [(0, -0.3), (0.75, -0.3), (0.75, 0.3), (0, 0.3)], 10, (0, 4.2, Z + 12.9), (0, 1, 0))
    geo.lathe(a, "HIron", (0, 4.2, Z), [(0.42, 13.2), (0.45, 14.8), (0.42, 16.5)], 8)
    lathe_at(a, "HGold", [(0, -0.32), (0.7, -0.32), (0.9, -0.12), (0.9, 0.12), (0.7, 0.32), (0, 0.32)], 14, (0, 4.2, Z + 17.25), (0, 1, 0))
    lathe_at(a, "HRune", [(0, 0), (0.35, 0), (0, 0.15)], 8, (0, 4.52, Z + 17.25), (0, 1, 0))


def leaderboard(a):
    """Pointed-top stone tablet 14 wide, 24.5 tall, gold frame; the HObs field (11 x 14, front face +Y) is its own mesh for
    a SurfaceGui; gold medallion with a rune in the arch above it."""
    rng = random.Random(9)
    bblock(a, "HStone", (0, 0, 0.75), (16, 5, 1.5), 0.0, 0.18, 0.35, rng)
    rloft(a, "HMarble", (0, 0, 0), [(1.45, 7.6, 2.2, 0.3), (2.0, 7.85, 2.45, 0.35), (2.5, 7.4, 2.0, 0.3)])
    c, R = parch(7.0, 8.0)
    out = [(7.0, 2.4), (-7.0, 2.4)] + [(u, z + 16.5) for u, z in pointed_pts(c, R, 10)]
    _put(a, "HStone", [[Vector((u, y, z)) for u, z in out] for y in (-1.4, 1.4)], bev=0.2)
    fr = [(6.2, 3.4), (-6.2, 3.4)] + [(u, z + 16.5) for u, z in pointed_pts(c, R - 0.8, 10)]
    loft_path(a, "HGold", [Vector((u, 1.45, z)) for u, z in fr], rrect(0.32, 0.36, 0.12, 1), side=(0, 1, 0), closed=True)
    plate(a, "HObs", (0, 1.38, 10.6), (1, 0, 0), (0, 1, 0), rect(-5.5, -7.0, 5.5, 7.0), 0.12, 0.02)
    lathe_at(a, "HGold", [(0, 0), (2.0, 0), (2.1, 0.25), (1.9, 0.45), (1.5, 0.5), (0, 0.5)], 20, (0, 1.4, 20.4), (0, 1, 0))
    glyph(a, "HRune", (0, 1.88, 20.4), (1, 0, 0), (0, 1, 0), 3, 1.1, 0.12)
    for u, z in ((-5.6, 3.9), (5.6, 3.9), (-5.6, 17.0), (5.6, 17.0)):
        lathe_at(a, "HGold", [(0, 0), (0.4, 0), (0.3, 0.2), (0, 0.3)], 8, (u, 1.65, z), (0, 1, 0))
    plate(a, "HGold", (0, 2.5, 0.75), (1, 0, 0), (0, 1, 0), rect(-3.2, -0.45, 3.2, 0.45), 0.12)


def queue_circle(a, runes):
    """Queue pad r 7 (scale it 1.43 for the r 10 layout): marble centre with a gold star, two stone wedge rings split by a
    glowing band, 12 glyphs in `runes` (HRune cyan or HGold) on the outer ring, gold rim."""
    rng = random.Random(len(runes))
    geo.lathe(a, "HMarble", (0, 0, 0), [(3.0, 0), (3.0, 0.38), (2.8, 0.52), (0, 0.52)], 24)
    geo.lathe(a, "DarkStone", (0, 0, 0), [(7.05, 0), (7.05, 0.28), (0, 0.28)], 36)
    for r0, r1, n in ((3.05, 5.15, 10), (5.45, 6.95, 14)):
        for i in range(n):
            t0, t1 = 2 * PI * i / n, 2 * PI * (i + 1) / n
            g0, g1 = 0.06 / r0, 0.06 / r1
            P = [(r * C(t), r * S(t)) for r, t in ((r0, t0 + g0), (r0, t1 - g0), (r1, t1 - g1), (r1, t0 + g1))]
            block(a, "HStone", [(x, y, z) for z in (0.0, 0.42) for x, y in P], 0.08, 0.12, rng)
    ring(a, "HRune", (0, 0, 0), 5.15, 5.45, 0.0, 0.3, 48)
    for i in range(12):
        o, tg = radial(2 * PI * (i + 0.5) / 12)
        glyph(a, runes, o * 6.2 + Vector((0, 0, 0.42)), tg, (0, 0, 1), i, 0.42, 0.08)
    star = [((2.3 if j % 2 == 0 else 0.85) * C(PI * j / 8), (2.3 if j % 2 == 0 else 0.85) * S(PI * j / 8)) for j in range(16)]
    plate(a, "HGold", (0, 0, 0.52), (1, 0, 0), (0, 0, 1), star, 0.1)
    lathe_at(a, runes, [(0, 0), (0.6, 0), (0.45, 0.2), (0, 0.3)], 12, (0, 0, 0.62))
    ring(a, "HGold", (0, 0, 0), 7.0, 7.3, 0.0, 0.5, 72)


def brazier(a):
    """10-tall standing brazier: octagonal stone base, iron stem and bowl, four gold claws, a mound of glowing coals."""
    geo.lathe(a, "HStone", (0, 0, 0), octa([(2.6, 0), (2.6, 0.8), (2.25, 1.1), (1.9, 1.35), (1.9, 2.6), (2.2, 2.9), (2.2, 3.3), (0, 3.3)]), 8, RAD(22.5))
    geo.lathe(a, "HIron", (0, 0, 0), [(1.0, 3.3), (0.6, 3.8), (0.5, 5.5), (0.8, 6.0), (0.55, 6.6), (0.9, 7.0), (0.6, 7.0)], 12)
    geo.lathe(a, "HIron", (0, 0, 0), [(0.6, 6.9), (2.4, 7.4), (3.2, 8.3), (3.5, 9.3), (3.3, 9.5), (3.0, 8.9), (0, 8.6)], 16)
    for i in range(4):
        o, _ = radial(PI / 4 + PI / 2 * i)
        loft_path(a, "HGold", [o * 2.3 + Vector((0, 0, 7.3)), o * 3.45 + Vector((0, 0, 8.5)), o * 3.8 + Vector((0, 0, 9.6)), o * 3.25 + Vector((0, 0, 10.3))],
                  circ(6, 0.3), side=(0, 0, 1), scale=lambda j: (1.0, 1.1, 0.9, 0.35)[j])
    eloft(a, "Lava", [(8.6, 0, 0, 3.0, 3.0), (9.3, 0, 0, 2.7, 2.7), (9.9, 0, 0, 1.8, 1.8), (10.3, 0, 0, 0.7, 0.7)], 14, lambda t: 1 + 0.1 * S(5 * t))
    return {"Lava": 0.15}


def build_tower():
    return build([("HubTowerPortal", t_portal), ("HubTowerCliff", t_cliff), ("HubTowerSteps", t_steps), ("HubGuardian", guardian),
                  ("HubLeaderboard", leaderboard), ("HubQueueCircleCyan", lambda a: queue_circle(a, "HRune")),
                  ("HubQueueCircleGold", lambda a: queue_circle(a, "HGold")), ("HubBrazier", brazier)])


# @@HEROES@@

# ------------------------------------------------------------------ HERO 3: Bloodline Shrine (pentagon, flat side +Y)
def pent(R, t):
    """Point on a pentagon of circumradius R, t in [0, 5) along the perimeter; corners at 54 + 72k degrees."""
    k, f = int(t) % 5, t - int(t)
    a0, a1 = RAD(54 + 72 * k), RAD(54 + 72 * (k + 1))
    return Vector((R * ((1 - f) * C(a0) + f * C(a1)), R * ((1 - f) * S(a0) + f * S(a1)), 0))


def shrine_altar(a):
    """Pentagonal stepped altar ~29 across the steps: three tiers of chipped kerb stones round a dark core (treads ~2,
    rises 1.2), a marble top with a gold-ringed rune circle (r 6), glyph ring and pentagram, rune glyphs on the top
    riser, and a crystal pad at each corner (r 16.2, Blender angles 54+72k deg, pad top z 1.6)."""
    rng = random.Random(41)
    rz = RAD(54)
    for R, d, z0, z1, m in ((15.0, 2.6, 0.0, 1.2, 3), (12.6, 2.6, 1.2, 2.4, 3), (10.0, 1.6, 2.4, 3.6, 2)):
        geo.lathe(a, "DarkStone", (0, 0, 0), [(0, z0), (R - d + 0.1, z0), (R - d + 0.1, z1 - 0.03), (0, z1 - 0.03)], 5, rz)
        for k in range(5):
            cuts = [k] + sorted(k + (j + rng.uniform(-0.2, 0.2)) / m for j in range(1, m)) + [k + 1]
            for t0, t1 in zip(cuts, cuts[1:]):
                t0, t1 = t0 + 0.004, t1 - 0.004
                block(a, "HStone", [pent(R - d, t0) + Vector((0, 0, z0)), pent(R - d, t1) + Vector((0, 0, z0)), pent(R, t1) + Vector((0, 0, z0)),
                                    pent(R, t0) + Vector((0, 0, z0)), pent(R - d, t0) + Vector((0, 0, z1)), pent(R - d, t1) + Vector((0, 0, z1)),
                                    pent(R, t1) + Vector((0, 0, z1)), pent(R, t0) + Vector((0, 0, z1))], 0.12, 0.25, rng)
    geo.lathe(a, "HMarble", (0, 0, 0), [(0, 2.4), (8.45, 2.4), (8.45, 3.5), (0, 3.5)], 5, rz)
    ring(a, "HGold", (0, 0, 0), 6.15, 6.55, 3.45, 3.62, 60)
    ring(a, "HRune", (0, 0, 0), 5.55, 5.95, 3.45, 3.58, 60)
    for j in range(10):
        o, tg = radial(2 * PI * j / 10 + PI / 2)
        glyph(a, "HRune", o * 4.6 + Vector((0, 0, 3.5)), -tg, (0, 0, 1), j, 0.5, 0.07)
    star = [((3.3 if j % 2 == 0 else 1.3) * C(RAD(270 + 36 * j)), -(3.3 if j % 2 == 0 else 1.3) * S(RAD(270 + 36 * j))) for j in range(10)]
    plate(a, "HGold", (0, 0, 3.5), (1, 0, 0), (0, 0, 1), star, 0.09)
    geo.lathe(a, "HRune", (0, 0, 0), [(0.9, 3.5), (0.9, 3.75), (0.5, 4.15), (0, 4.3)], 5, rz)
    for k in range(5):
        o, tg = radial(RAD(90 + 72 * k))
        c = o * 8.12 + Vector((0, 0, 3.0))
        glyph(a, "HRune", c, -tg, o, k + 1, 0.42, 0.08)
        for sgn in (1, -1):
            glyph(a, "HGold", c + tg * (sgn * 1.4), -tg, o, 0, 0.22, 0.08)
        ang = RAD(54 + 72 * k)
        o, tg = radial(ang)
        c = o * 16.2
        rloft(a, "HMarble", c, [(0, 3.3, 3.3, 0.5), (0.3, 3.3, 3.3, 0.5), (0.45, 3.0, 3.0, 0.4)], rz=ang)
        rloft(a, "HStone", c, [(0.42, 2.9, 2.9, 0.3), (1.22, 2.9, 2.9, 0.3)], rz=ang)
        rloft(a, "HMarble", c, [(1.2, 3.05, 3.05, 0.35), (1.42, 3.3, 3.3, 0.45), (1.6, 3.1, 3.1, 0.4)], rz=ang)
        glyph(a, "HGold", c + o * 2.9 + Vector((0, 0, 0.82)), -tg, o, k, 0.3, 0.08)


def xtal(a, s, base, axis, h, r, rng, n=6, tip=0.22):
    """Faceted crystal: uneven n-sided prism from base along axis, slight bulge, pointed termination tip*h long."""
    T, base = Vector(axis).normalized(), Vector(base)
    X, Y = frame(T, (0.3, 0.7, 0.1))
    rad, ph = [rng.uniform(0.85, 1.12) for _ in range(n)], rng.uniform(0, 2 * PI)
    rings = [[base + T * (h * f) + (X * C(ph + 2 * PI * j / n) + Y * S(ph + 2 * PI * j / n)) * (r * k * rad[j]) for j in range(n)]
             for f, k in ((0.0, 0.82), (0.12, 1.0), (1 - tip, 0.94))]
    rings.append([base + T * h + X * (r * 0.3)] * n)  # off-centre point: uneven termination facets
    _put(a, s, rings)


def crystal(a, idx):
    """Shrine crystal ~22 tall: a faceted main crystal and four side crystals (one Crystal mesh, tinted per bloodline in
    Studio) set in a carved pentagonal holder (base r 3.9, top z 4.4) with rune panels, a gold band and five gold claws."""
    rng = random.Random(60 + idx)
    rz = RAD(54)
    geo.lathe(a, "HMarble", (0, 0, 0), [(0, 0), (3.9, 0), (3.9, 0.45), (3.6, 0.7), (0, 0.7)], 5, rz)
    geo.lathe(a, "HStone", (0, 0, 0), [(0, 0.7), (3.3, 0.7), (3.0, 3.4), (0, 3.4)], 5, rz)
    geo.lathe(a, "HGold", (0, 0, 0), [(2.95, 2.95), (3.2, 2.95), (3.2, 3.25), (2.95, 3.25)], 5, rz, closed=True)
    geo.lathe(a, "HMarble", (0, 0, 0), [(0, 3.3), (3.1, 3.3), (3.55, 3.7), (3.55, 4.1), (3.2, 4.4), (0, 4.4)], 5, rz)
    ring(a, "HRune", (0, 0, 0), 2.35, 2.75, 4.35, 4.5, 30)
    for k in range(5):
        o, tg = radial(RAD(90 + 72 * k))
        c = o * 2.5 + Vector((0, 0, 1.85))
        glyph(a, "HRune", c, -tg, o, idx + k, 0.6, 0.1)
        for u0, v0, u1, v1 in ((-1.05, 0.85, 1.05, 1.0), (-1.05, -1.0, 1.05, -0.85)):
            plate(a, "HGold", c, -tg, o, rect(u0, v0, u1, v1), 0.1)
        o, tg = radial(RAD(54 + 72 * k))
        loft_path(a, "HGold", [o * r + Vector((0, 0, z)) for r, z in ((3.25, 3.9), (2.95, 5.2), (2.45, 6.4), (2.1, 7.3))],
                  rrect(0.4, 0.28, 0.12, 1), side=tg, scale=lambda i: 1 - 0.2 * i)
    tilt = Vector((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), 1))
    xtal(a, "Crystal", (0, 0, 3.6), tilt, 18.4, 2.2, rng)
    o, _ = radial(rng.uniform(0, 2 * PI))
    xtal(a, "Crystal", o * 0.9 + Vector((0, 0, 3.8)), o * 0.22 + Vector((0, 0, 1)), rng.uniform(10, 12), 1.25, rng)
    for j in range(4):
        t = PI / 2 * j + rng.uniform(0, 0.9)
        o, _ = radial(t)
        xtal(a, "Crystal", o * 1.7 + Vector((0, 0, 3.9)), o * rng.uniform(0.45, 0.7) + Vector((0, 0, 1)), rng.uniform(4.5, 8.0),
             rng.uniform(0.65, 0.95), rng)


CRYSTALS = (("Crimson", (170, 25, 45)), ("Cyan", (60, 200, 230)), ("Emerald", (40, 170, 90)), ("Violet", (140, 70, 200)),
            ("Gold", (230, 180, 60)))


def build_shrine():
    print("CRYSTAL TINTS (Crystal part Color, RGB):", {f"HubShrineCrystal{n}": c for n, c in CRYSTALS})
    return build([("HubShrineAltar", shrine_altar)] + [(f"HubShrineCrystal{n}", lambda a, i=i: crystal(a, i)) for i, (n, _) in enumerate(CRYSTALS)])


# ------------------------------------------------------------------ HERO 4: Waystone Plaza
def plaza_pedestal(a):
    """Octagonal pedestal for the floating tome (put HubPlazaTome about 9.5 above this origin): stepped marble base,
    stone shaft with rune panels between gold bands, flared cap with a rune ring and glyph on top (top z 7.4)."""
    q = RAD(22.5)
    geo.lathe(a, "HMarble", (0, 0, 0), octa([(0, 0), (5.6, 0), (5.6, 0.6), (5.2, 0.9), (0, 0.9)]), 8, q)
    geo.lathe(a, "HStone", (0, 0, 0), octa([(0, 0.9), (4.6, 0.9), (4.6, 1.8), (0, 1.8)]), 8, q)
    geo.lathe(a, "HMarble", (0, 0, 0), octa([(0, 1.75), (4.0, 1.75), (3.3, 2.3), (2.7, 2.5), (0, 2.5)]), 8, q)
    geo.lathe(a, "HStone", (0, 0, 0), octa([(0, 2.4), (2.6, 2.4), (2.4, 6.0), (0, 6.0)]), 8, q)
    for z, r in ((2.7, 2.58), (5.4, 2.43)):
        geo.lathe(a, "HGold", (0, 0, 0), octa([(r - 0.06, z), (r + 0.2, z), (r + 0.2, z + 0.3), (r - 0.06, z + 0.3)]), 8, q, closed=True)
    geo.lathe(a, "HMarble", (0, 0, 0), octa([(0, 5.9), (2.7, 5.9), (3.6, 6.5), (4.2, 6.9), (4.2, 7.4), (0, 7.4)]), 8, q)
    ring(a, "HRune", (0, 0, 0), 2.6, 3.0, 7.35, 7.5, 48)
    ring(a, "HGold", (0, 0, 0), 3.2, 3.45, 7.35, 7.55, 48)
    glyph(a, "HRune", (0, 0, 7.4), (1, 0, 0), (0, 0, 1), 4, 1.2, 0.08)
    for j in range(8):
        o, tg = radial(PI / 4 * j)
        glyph(a, "HRune", o * 2.49 + Vector((0, 0, 4.15)), -tg, o, j, 0.6, 0.1)


def obelisk(a):
    """Rune obelisk ~18.4 tall: moulded square plinth, five tapering shaft drums with sunk course joints, a rune glyph on
    every drum face, a gold collar and a gold pyramidion with a rune cap."""
    q = RAD(45)

    def sq(pts):
        return [(r * math.sqrt(2), z) for r, z in pts]  # half-widths -> half-diagonals for segs 4

    def hw(z):
        return 1.65 - 0.5 * (z - 3.2) / 12.0

    geo.lathe(a, "HMarble", (0, 0, 0), sq([(0, 0), (2.7, 0), (2.7, 0.5), (2.45, 0.8), (0, 0.8)]), 4, q)
    geo.lathe(a, "HStone", (0, 0, 0), sq([(0, 0.8), (2.25, 0.8), (2.25, 2.6), (0, 2.6)]), 4, q)
    geo.lathe(a, "HMarble", (0, 0, 0), sq([(0, 2.55), (2.5, 2.55), (2.5, 2.9), (2.0, 3.2), (0, 3.2)]), 4, q)
    geo.lathe(a, "DarkStone", (0, 0, 0), sq([(0, 3.2), (hw(3.2) - 0.1, 3.2), (hw(15.2) - 0.1, 15.2), (0, 15.2)]), 4, q)
    zs = (3.2, 5.8, 8.3, 10.7, 13.0, 15.2)
    for i in range(5):
        z0, z1 = zs[i] + 0.08, zs[i + 1] - 0.08
        geo.lathe(a, "HStone", (0, 0, 0), sq([(0, z0), (hw(z0) - 0.12, z0), (hw(z0), z0 + 0.12), (hw(z1), z1 - 0.12), (hw(z1) - 0.12, z1), (0, z1)]), 4, q)
        zc = (zs[i] + zs[i + 1]) / 2
        for f in range(4):
            o, tg = radial(PI / 2 * f)
            glyph(a, "HRune", o * (hw(zc) - 0.02) + Vector((0, 0, zc)), -tg, o, i + f, 0.72, 0.1)
    w = hw(15.2)
    geo.lathe(a, "HGold", (0, 0, 0), sq([(w - 0.1, 15.05), (w + 0.25, 15.05), (w + 0.25, 15.6), (w - 0.1, 15.6)]), 4, q, closed=True)
    geo.lathe(a, "HGold", (0, 0, 0), sq([(0, 15.55), (1.3, 15.55), (1.3, 15.8), (0.3, 18.0), (0, 18.0)]), 4, q)
    geo.lathe(a, "HRune", (0, 0, 0), sq([(0, 17.9), (0.35, 17.9), (0, 18.45)]), 4, q)


def ledger(a):
    """The Impossible Ledger: a stone open book ~24 wide (marble pages, rune ink, gold-rimmed stone covers) tilted 25
    degrees toward +Y on a sloped lectern plinth (body 18 x 8, front 6 / back 9.7 high) with a gold-framed inscription."""
    rng = random.Random(12)
    k = 0.57
    book(a, k, paper="HMarble", cover="HStone", gold="HGold", ink="HRune", seed=11)
    D = 14.8 * k
    for sx in (1, -1):
        loft_path(a, "HGold", [Vector((sx * 21.45 * k, y, 1.88 * k)) for y in (-D, D)], rrect(0.34, 0.2, 0.1, 1), side=(0, 0, 1))
        for sy in (1, -1):
            loft_path(a, "HGold", [Vector((sx * x * k, sy * (D + 0.02), z * k)) for x, z in ((1.5, 1.25), (21.45, 1.88))],
                      rrect(0.34, 0.2, 0.1, 1), side=(0, 0, 1))
    tn = math.tan(RAD(25))
    M = Matrix.Translation((0, 0, 6.6 + 4 * tn)) @ Matrix.Rotation(RAD(-25), 4, 'X')
    for bm in a.parts.values():
        bmesh.ops.transform(bm, matrix=M, verts=bm.verts[:])

    def zt(y):
        return 6.0 + (4 - y) * tn

    rloft(a, "HMarble", (0, 0, 0), [(0, 10.0, 5.0, 0.6), (0.6, 10.0, 5.0, 0.6), (0.9, 9.6, 4.6, 0.5), (1.1, 9.3, 4.3, 0.4)])
    block(a, "HStone", [(-9, -4, 1.0), (9, -4, 1.0), (9, 4, 1.0), (-9, 4, 1.0), (-9, -4, zt(-4)), (9, -4, zt(-4)), (9, 4, zt(4)), (-9, 4, zt(4))],
          0.2, 0.3, rng)
    block(a, "HMarble", [(x, y, zt(y) + dz) for dz in (-0.1, 0.6) for x, y in ((-9.4, -4.4), (9.4, -4.4), (9.4, 4.4), (-9.4, 4.4))], 0.12)
    c = Vector((0, 4.0, 3.6))
    plate(a, "HMarble", c, (1, 0, 0), (0, 1, 0), rect(-6.8, -1.2, 6.8, 1.2), 0.08)
    for u0, v0, u1, v1 in ((-7.1, 1.2, 7.1, 1.5), (-7.1, -1.5, 7.1, -1.2), (-7.1, -1.2, -6.8, 1.2), (6.8, -1.2, 7.1, 1.2)):
        plate(a, "HGold", c, (1, 0, 0), (0, 1, 0), rect(u0, v0, u1, v1), 0.14)
    for i in range(9):
        glyph(a, "HRune", c + Vector((-6.0 + 1.5 * i, 0, 0)), (1, 0, 0), (0, 1, 0), i, 0.55, 0.16)
    for sx in (1, -1):
        glyph(a, "HGold", (sx * 9.0, 0, 4.2), (0, -sx, 0), (sx, 0, 0), 4, 1.1, 0.12)


def build_plaza():
    return build([("HubPlazaPedestal", plaza_pedestal), ("HubPlazaTome", lambda a: book(a, 0.26, seed=7)), ("HubRuneObelisk", obelisk),
                  ("HubImpossibleLedger", ledger)])



# ------------------------------------------------------------------ HERO 3: modular wing kit
def k_band(a):
    """20-long carved band (plinth, string course or frieze): blind lancet arcade over a moulded base."""
    a.box("HStone", (0, 0.2, 2.8), (20, 1.6, 5.6), 0.2)
    a.box("HMarble", (0, .9, .6), (20.4, 2.4, 1.2), 0.2)
    a.box("HMarble", (0, 1.0, 5.9), (20.4, 2.6, 1.0), 0.2)
    for k in range(4):
        x = -7.5 + 5 * k
        ribbon(a, "HStone", [(x + dx, 1.6 + z) for dx, z in lancet(3.4, 0.6, 5)], 0.6, 0.5, 1.2, 0.05)
        a.box("HGold", (x, 1.6, 4.8), (.4, .6, .4), 0.08)
    for k in range(10):
        a.box("HGold", (-9 + 2 * k, 1.5, 6.3), (.5, .5, .5), 0.1)


def k_lancet(a, h, name_h):
    """Window surround for an 8 wide opening h tall (origin = centre of the sill on the wall face)."""
    w = 8.0
    for sx in (-1, 1):
        a.box("HMarble", (sx * 5.0, .7, h / 2), (2.2, 1.6, h), 0.2)
    a.box("HMarble", (0, 1.2, -.3), (13.5, 2.6, .8), 0.15)
    spandrels(a, "HStone", w, h, h * 0.55, 0.3, 0.9)
    ribbon(a, "HMarble", [(x * 1.18, h * 0.55 + z * 1.18 + 0.2) for x, z in lancet(w, 0, 6)][1:-1], 1.2, 1.2, .7, 0.08)
    a.box("HGold", (0, .9, h + 4.9), (.9, 1.0, .9), 0.1, ry=RAD(45))
    for sx in (-1, 1):
        a.box("HRune", (sx * 3.9, .3, h * .5), (.2, .3, h * .8), 0.02)


def k_buttress(a):
    for i, (w, z0, z1) in enumerate(((6.4, 0, 10), (5.2, 10, 18), (4.0, 18, 25))):
        a.box("HStone", (0, 7 - w / 2 + 0.0, (z0 + z1) / 2), (w, w, z1 - z0), 0.3)
        a.box("HMarble", (0, 7 - w / 2, z1 + .15), (w + .8, w + .8, .5), 0.12)
    finial(a, "HGold", (0, 4.0, 25.4), 6.0, 0.9)
    # flying arm back to the wall face (y = 0)
    for k in range(8):
        t = k / 7
        z = 22.5 - 3 * t * t
        y = 2.2 - 3.8 * t
        a.box("HStone", (0, .1 + (1 - t) * 1.5 + 0.5, 21.6 + 3.0 * t - 1.8 * t * t), (1.8, 2.6, 2.0), 0.25, rx=RAD(-20 * (1 - t)))
    a.box("HStone", (0, 0.4, 22.4), (2.6, 2.0, 2.4), 0.25)


def k_roof(a):
    geo.gable_roof(a, "HRoof", (0, 0, 0), 40, 30, 12, overhang=3.0, thickness=0.9, rows=16, row_step=0.3)
    for sy in (-1, 1):
        a.box("HTimber", (0, sy * 18.2, 1.0), (45, .8, 1.4), 0.1, rx=sy * RAD(-1))
    for sx in (-1, 1):
        a.prism = None
        geo.prism(a, "HStone", (sx * 20.1, 0, 0), [(-15, 0.02), (15, 0.02), (0, 12.0)], 0.8, rz=PI / 2) if False else None
    for sx in (-1, 1):
        a.box("HGold", (sx * 24.0, 0, 12.8), (.6, .6, .6), 0.1)
        finial(a, "HGold", (sx * 23.6, 0, 12.0), 3.4, 0.7)
    for sy in (-1, 1):  # carved timber bargeboard along the eave
        a.box("HTimber", (0, sy * 18.4, -.6), (46, .7, 1.2), 0.15)


def k_door(a):
    w, h = 22.0, 24.0
    for sx in (-1, 1):
        a.box("HMarble", (sx * 12.6, 1.0, h / 2), (3.2, 2.2, h), 0.3)
        a.box("HGold", (sx * 10.9, 1.9, h / 2), (.5, .6, h), 0.05)
    a.box("HMarble", (0, 1.2, -0.1), (w + 7, 2.8, .6), 0.15)
    spandrels(a, "HStone", w, h, h * .6, .3, 1.2)
    ribbon(a, "HMarble", [(x * 1.12, h * .6 + z * 1.12 + .2) for x, z in lancet(w, 0, 8)][1:-1], 1.6, 2.2, .9, 0.12)
    ribbon(a, "HGold", [(x * 1.02, h * .6 + z * 1.02) for x, z in lancet(w, 0, 8)][1:-1], .6, .5, 1.5, 0.05)
    a.ico("HGold", (0, 1.5, h * .6 + w * .866 * 1.12 + 1.8), 1.7, 1, scale=(1, .4, 1))
    for sx in (-1, 1):  # open timber leaves swung back against the reveal
        hx = sx * 11.6
        a.box("HTimber", (hx + sx * 0.0, 5.6, 11.4), (.9, 10.8, 22.5), 0.15)
        for r in range(3):
            a.box("HTimber", (hx - sx * .6, 5.6, 4 + r * 7), (.5, 8.0, 5.4), 0.2)
            for c in range(3):
                a.ico("HGold", (hx - sx * .95, 2.6 + c * 3.0, 4 + r * 7), .35, 1)
        a.box("HIron", (hx - sx * .6, 5.6, 9), (.4, 10.4, .8), 0.05)


def kingdom(a, name, cloth, trim, emblem):
    a.box(cloth, (0, 0, -9), (6.4, .35, 17), 0.05)
    for sx in (-1, 1):
        geo.prism(a, cloth, (sx * 1.6, 0, -18.8), [(-1.6, 1.8), (1.6, 1.8), (0, -1.8)], .3) if False else None
    geo.prism(a, cloth, (0, 0, -19.3), [(-3.2, 2.2), (3.2, 2.2), (1.6, -2.2), (0, 0), (-1.6, -2.2)], .35) if False else None
    a.box(cloth, (-1.65, 0, -19.0), (3.0, .35, 3.0), 0.05, ry=RAD(45) * 0)
    a.box(cloth, (1.65, 0, -19.0), (3.0, .35, 3.0), 0.05)
    a.box("HGold", (0, 0, .5), (8.0, 1.0, 1.0), 0.15)
    for sx in (-1, 1):
        a.ico("HGold", (sx * 4.2, 0, .5), .8, 1)
    a.box(trim, (0, .25, -.4), (6.4, .3, .8), 0.03)
    a.box(trim, (-3.1, .22, -9), (.4, .3, 17), 0.03)
    a.box(trim, (3.1, .22, -9), (.4, .3, 17), 0.03)
    emblem(a, trim)


def em_sun(a, t):
    a.ico(t, (0, .3, -8), 1.5, 1, scale=(1, .2, 1))
    for k in range(12):
        ang = RAD(30 * k)
        a.box(t, (2.6 * S(ang), .3, -8 + 2.6 * C(ang)), (.5, .15, 1.6), 0.02, ry=-ang)


def em_fang(a, t):
    for sx in (-1, 1):
        a.box(t, (sx * 1.1, .3, -7.5), (.8, .15, 5.0), 0.03, ry=sx * RAD(12))
    a.box(t, (0, .3, -5), (3.4, .15, .6), 0.03)
    a.ico(t, (0, .3, -10.5), 1.0, 1, scale=(1, .2, 1))


def em_leaf(a, t):
    a.ico(t, (0, .3, -8), 3.0, 1, scale=(.7, .1, 1.35))
    a.box("HGold", (0, .45, -8), (.3, .12, 6.6), 0.02)
    for k in range(3):
        for sx in (-1, 1):
            a.box("HGold", (sx * .9, .45, -6.5 - k * 1.5), (1.8, .12, .25), 0.02, ry=sx * RAD(35))


def em_dragon(a, t):
    for sx in (-1, 1):
        a.box(t, (sx * 1.7, .3, -7), (.8, .15, 5.0), 0.03, ry=sx * RAD(35))
        a.box(t, (sx * 2.8, .3, -5), (1.6, .15, .5), 0.03, ry=sx * RAD(-25))
    a.ico(t, (0, .3, -9), 1.1, 1, scale=(1, .2, 1.4))


def em_star(a, t):
    for k in range(8):
        ang = RAD(45 * k)
        L = 4.6 if k % 2 == 0 else 3.0
        a.box(t, (L / 2 * S(ang), .3, -8 + L / 2 * C(ang)), (.5, .15, L), 0.02, ry=-ang)
    a.ico(t, (0, .3, -8), .9, 1, scale=(1, .2, 1))


def k_rune_stag(a):
    a.box("HStone", (0, 0, 1.0), (10, 6, 2.0), 0.4)
    a.box("HGold", (0, 0, 2.15), (10.6, 6.6, .3), 0.05)
    a.ico("HRock", (0, 0, 8.4), 3.2, 2, scale=(.85, 2.1, .95), jitter=.06, seed=3)
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.cyl("HRock", (sx * 1.3, sy * 3.4, 2.3), .55, .38, 5.4, 8)
    a.cyl("HRock", (0, 5.0, 9.4), 1.15, .75, 5.5, 10, rx=RAD(-35))
    a.ico("HRock", (0, 7.4, 14.2), 1.2, 1, scale=(.8, 1.4, .9))
    for sx in (-1, 1):
        a.box("HRock", (sx * .7, 6.6, 15.2), (.4, .3, 1.2), 0.05, rz=sx * RAD(-15))
        base = Vector((sx * .6, 6.4, 15.4))
        a.cyl("HRock", tuple(base), .22, .15, 4.4, 6, ry=sx * RAD(25), rx=RAD(-10))
        for k in range(3):
            a.cyl("HRock", (base.x + sx * (1.6 + k * .7), base.y - .5 * k, base.z + 3.6 + k * 1.1), .13, .06, 2.4, 5, ry=sx * RAD(10 + k * 12), rx=RAD(-8))
    a.ico("HGold", (0, 4.6, 12.0), 1.35, 1, scale=(1, .5, .6))
    for k in range(4):
        a.box("HRune", (-0.0 + (-1) ** k * 2.7, -0.4 + k * 1.1, 9.5), (.12, .8, .5), 0.02, rz=0)
        a.box("HRune", ((-1) ** k * 2.8, -1.6 + k * 1.3, 8.3 + (k % 2)), (.12, 1.1, .35), 0.02)
    a.ico("HRune", (0, 7.8, 14.3), .22, 1)


def build_kit():
    reset()
    objs, origins = [], {}
    items = [("HubWallBand", k_band), ("HubLancetTall", lambda a: k_lancet(a, 10.0, "t")), ("HubLancetShort", lambda a: k_lancet(a, 7.0, "s")),
             ("HubButtress", k_buttress), ("HubRoofGable", k_roof), ("HubDoorway", k_door), ("HubRuneStag", k_rune_stag)]
    for nm, cl, tr, em in (("Solarian", "BanIvory", "HGold", em_sun), ("Noctis", "BanObs", "BanCrimson", em_fang), ("Sylvana", "BanGreen", "BanIvory", em_leaf),
                           ("Draconic", "BanBlack", "BanEmber", em_dragon), ("Astral", "BanBlue", "BanSilver", em_star)):
        items.append((f"HubBanner{nm}", (lambda c, t, e: lambda a: kingdom(a, "", c, t, lambda aa, tt: e(aa, tt)))(cl, tr, em)))
    for i, (name, fn) in enumerate(items):
        a = Asset(name, (100 * i, 0, 0))
        fn(a)
        objs += a.finish()
        origins[name] = 100 * i
    return objs, origins


# Agent K pieces (spliced into tools/blender_build_kit.py before GROUPS): tavern spit-roast, tower girdle + cloud bands,
# kingdom hero props for ServerStorage.WorldKit. Uses the helpers of blender_build_kit (eloft, loft_path, lathe_at, ...).
PALETTE.update({"HBone": (222, 206, 172), "HCloud": (244, 248, 255), "HMeat": (158, 84, 40), "DarkStone": (84, 78, 84),
                "Lava": (255, 100, 30), "HRoof": (58, 66, 82)})
SUF_EXTRA = {"HBone", "HCloud", "HMeat"}  # not in Kit.LOOKS: the Studio assembly step adds them


def X_(a, s, prof, segs, c, rz=0.0):  # lathe revolved around the X axis (profile = (radius, x))
    lathe_at(a, s, prof, segs, c, (1, 0, 0))


def tube(a, s, pts, r0, r1=None, n=8, side=(0, 0, 1)):
    r1 = r0 if r1 is None else r1
    m = len(pts) - 1
    loft_path(a, s, pts, circ(n), side=side, scale=lambda i: r0 + (r1 - r0) * i / max(m, 1))


# ------------------------------------------------------------------ Tavern spit-roast
def spit_frame(a):
    """Fire pit 14 x 7 with logs and coals, two forked iron posts on stone feet. Spit axis = X at z 5.6 (HubSpitRoastTurn origin)."""
    rng = random.Random(5)
    bblock(a, "HStone", (0, 0, 0.35), (15, 7.5, 0.7), 0, 0.15)
    for k in range(18):  # ring of chipped kerb stones
        t = 2 * PI * k / 18
        bblock(a, "HStone", (7.0 * C(t), 3.2 * S(t), 1.3), (2.6, 1.5, 1.2), t, 0.15, 0.2, rng)
    bblock(a, "Lava", (0, 0, 0.95), (11.5, 3.6, 0.5), 0, 0.2)
    for k, (x, y, ang) in enumerate(((-2.5, 0.6, 0.15), (0.5, -0.9, -0.1), (3.0, 0.5, 0.2), (-0.4, 1.4, -0.25))):
        a.cyl("HTimber", (x, y, 1.45), 0.55, 0.5, 6.0, 8, ry=PI / 2, rz=ang)
    for sx in (-1, 1):
        x = sx * 7.6
        bblock(a, "HStone", (x, 0, 0.9), (2.6, 2.6, 1.8), 0, 0.2, 0.15, rng)
        rloft(a, "HStone", (x, 0, 1.7), [(0, 1.15, 1.15, 0.3), (0.5, 1.0, 1.0, 0.3)])
        tube(a, "HIron", [(x, 0, 1.9), (x, 0, 4.2), (x, 0, 5.0)], 0.5, 0.42, 8)
        for sy in (-1, 1):  # fork prongs holding the spit
            tube(a, "HIron", [(x, 0, 4.9), (x, sy * 0.55, 5.4), (x, sy * 0.9, 6.3), (x, sy * 0.85, 6.9)], 0.3, 0.2, 6, side=(1, 0, 0))
        a.cyl("HIron", (x, 0, 4.8), 0.7, 0.7, 0.35, 10)  # collar
    return {"HStone": 0.1, "HTimber": 0.05}


def spit_turn(a):
    """Rotating part: iron spit, hog and crank wheel, all symmetric about the X axis through the origin (spin axis).
    Hog: plump body, big head at -X with snout disc, floppy ears on top, legs folded along the body, curled tail."""
    X_(a, "HIron", [(0.28, -9.6), (0.28, 8.0)], 8, (0, 0, 0))
    X_(a, "HIron", [(0.62, 8.0), (0.62, 8.8), (0.28, 8.8)], 8, (0, 0, 0))
    for sx in (-1, 1):  # clamp forks either side of the hog
        X_(a, "HIron", [(1.5, sx * 3.9 - 0.12), (1.5, sx * 3.9 + 0.12)], 10, (0, 0, 0))
    lathe_at(a, "HIron", [(1.85, -0.16), (2.35, -0.16), (2.35, 0.16), (1.85, 0.16)], 24, (6.6, 0, 0), (1, 0, 0), closed=True)
    for ang in (0, PI / 2):
        a.box("HIron", (6.6, 0, 0), (0.28, 4.2 if ang == 0 else 0.35, 0.35 if ang == 0 else 4.2), 0.05)
    for sgn in (1, -1):
        a.cyl("HTimber", (6.2, sgn * 2.1, 0), 0.38, 0.38, 1.4, 8, ry=PI / 2)
    # body: ham-shaped barrel, fat middle, narrower shoulders
    X_(a, "HMeat", [(0.0, -4.2), (1.9, -3.9), (2.7, -3.0), (3.1, -1.4), (3.2, 0.8), (3.0, 2.6), (2.3, 3.9), (1.2, 4.6), (0, 4.9)], 20, (0, 0, 0))
    # head: skull, cheeks, long snout with disc and nostrils, jaw
    X_(a, "HMeat", [(0.0, -4.0), (1.9, -4.4), (2.2, -5.6), (1.9, -6.8), (1.3, -7.4)], 16, (0, 0, 0))
    X_(a, "HMeat", [(1.15, -7.2), (1.05, -8.6), (1.2, -8.9), (0, -8.95)], 14, (0, 0, 0))
    for sy in (-1, 1):
        a.cyl("HTimber", (-8.95, sy * 0.45, -0.1), 0.2, 0.2, 0.25, 6, ry=PI / 2)  # nostrils
        a.ico("HGold", (-6.4, sy * 1.55, 0.7), 0.3, 1)  # eyes
        # ears: broad flaps lying on top of the head, tips drooping outward
        a.ico("HMeat", (-5.3, sy * 1.45, 1.95), 1.0, 1, scale=(0.5, 1.15, 1.5), jitter=0.05, seed=3)
    # legs folded: front pair tucked forward, rear pair tucked back, hooves tied at the body
    for sx, dr in ((-2.4, -1.0), (3.2, 1.0)):
        for sy in (-1, 1):
            for sz in (-1, 1):
                p0 = Vector((sx, sy * 2.5, sz * 2.0))
                p0 = Vector((sx, sy * 2.3, sz * 1.9))
                knee = p0 + Vector((dr * 1.5, sy * 0.5, sz * 0.5))
                hoof = p0 + Vector((dr * 2.6, sy * 0.2, sz * 0.9))
                tube(a, "HMeat", [p0, knee, hoof], 0.75, 0.4, 8, side=(1, 0, 0))
                a.ico("HTimber", tuple(hoof), 0.42, 1)
    # curled tail
    tube(a, "HMeat", [Vector((4.9, 0, 0.3)), Vector((5.6, 0, 1.1)), Vector((6.0, 0, 2.0)), Vector((5.6, 0, 2.7))], 0.3, 0.14, 6, side=(0, 1, 0))
    for k in range(5):  # crackling score bands, dark and crisp
        X_(a, "HTimber", [(3.24, -2.6 + 1.6 * k - 0.07), (3.24, -2.6 + 1.6 * k + 0.07)], 18, (0, 0, 0))
    return {}


# ------------------------------------------------------------------ Book Tower girdle (nominal wall radius RW at drum above)
RW = 79.25


def girdle(a):
    """Corbelled stone belt round the shaft (inner r 77), 8 round turrets with slate spires between 8 stepped flying
    buttresses, 16 gothic window surrounds with glowing lancets between them. z=0 is the belt's underside."""
    rng = random.Random(9)
    lathe_at(a, "HStone", [(RW - 2, 0), (RW + 7.5, 0), (RW + 14, 2.2), (RW + 14.4, 4.6), (RW + 11, 6.4), (RW - 2, 6.4)], 72, (0, 0, 0), closed=True)
    lathe_at(a, "HGold", [(RW + 14.2, 4.5), (RW + 14.9, 5.1), (RW + 14.2, 5.7)], 72, (0, 0, 0), closed=True)
    for k in range(8):
        t = 2 * PI * k / 8
        o, tg = radial(t)
        cen = o * (RW + 6.2)
        # turret: corbels, shaft with bands, gallery, slate spire, gold finial
        for j in range(8):
            lathe_at(a, "HStone", [(0, 0), (4.4 + 0.5 * j, 0), (4.6, 0)], 6, cen + Vector((0, 0, 0)), (0, 0, 1)) if False else None
        lathe_at(a, "HStone", [(0, 6.4), (7.6, 6.4), (8.4, 8.0), (9.2, 9.6), (9.2, 12.0)], 14, cen)
        lathe_at(a, "HStone", [(9.0, 12.0), (8.6, 40.0), (9.4, 41.0), (10.6, 42.5), (10.6, 44.0), (9.0, 44.5), (0, 44.5)], 14, cen)
        for zb in (20.0, 31.0):
            lathe_at(a, "HGold", [(8.9, zb), (9.4, zb + 0.35), (8.9, zb + 0.7)], 14, cen, closed=True)
        for s in (-1, 0, 1):  # three lancet slits facing outward
            u = tg * (s * 3.8)
            c0 = cen + o * 8.9 + u + Vector((0, 0, 24.0))
            plate(a, "HRune", c0, -tg, o, [(-0.8, 0), (0.8, 0), (0.8, 6), (0, 9), (-0.8, 6)], 0.25)
        lathe_at(a, "HRoof", [(12.4, 44.0), (11.0, 45.5), (6.5, 56.0), (0, 72.0)], 14, cen)
        lathe_at(a, "HGold", [(0.45, 72.0), (0.45, 78.0)], 6, cen)
        a.ico("HGold", tuple(cen + Vector((0, 0, 78.4))), 1.1, 1)
        # flying buttress half way round to the wall, between this turret and the next
        t2 = t + PI / 8
        o2, tg2 = radial(t2)
        path = [o2 * (RW + 12.5) + Vector((0, 0, 6.0)), o2 * (RW + 11.0) + Vector((0, 0, 24.0)), o2 * (RW + 7.0) + Vector((0, 0, 44.0)),
                o2 * (RW + 2.0) + Vector((0, 0, 64.0)), o2 * (RW - 0.5) + Vector((0, 0, 72.0))]
        wid = (4.2, 3.6, 2.8, 2.0, 1.4)
        loft_path(a, "HStone", path, [(-1, -1), (1, -1), (1, 1), (-1, 1)], side=tg2, scale=lambda i: (wid[i], 1.9 - 0.2 * i))
        for j, zb in enumerate((14.0, 34.0, 54.0)):  # gold caps on the buttress steps
            rr = (RW + 11.8, RW + 9.0, RW + 4.6)[j]
            bblock(a, "HGold", tuple(o2 * rr + Vector((0, 0, zb))), (0.7, 7.2 - j * 1.6, 0.5), t2, 0.1)
        # two gothic window surrounds either side of the buttress, between buttress and turrets
        for sd in (-1, 1):
            tw = t2 + sd * PI / 16
            ow, tgw = radial(tw)
            c0 = ow * (RW + 0.1) + Vector((0, 0, 11.0))
            pts_out = [(-4.0, 0), (4.0, 0), (4.0, 22), (0, 30), (-4.0, 22)]
            plate(a, "HMarble", c0, -tgw, ow, pts_out, 1.0)
            plate(a, "HRune", c0 + ow * 0.9 + Vector((0, 0, 1.2)), -tgw, ow, [(-2.4, 0), (2.4, 0), (2.4, 20), (0, 26), (-2.4, 20)], 0.35)
            plate(a, "HGold", c0 + ow * 1.1 + Vector((0, 0, 1.2)), -tgw, ow, [(-0.18, 0), (0.18, 0), (0.18, 26), (-0.18, 26)], 0.2)
    return {"HStone": 0.12}


def cloud_band(a, seed=1, ri=84.0):
    """Puffy ring of squashed cloud lumps round the tower (hole radius ri, outer ~ ri+120), 2 layers, smooth-shaded."""
    rng = random.Random(seed)
    n = 22
    for k in range(n):
        t = 2 * PI * k / n + rng.uniform(-0.06, 0.06)
        r = ri + 52 + rng.uniform(-8, 22)
        rad = rng.uniform(32, 46)
        a.ico("HCloud", (r * C(t), r * S(t), rng.uniform(-4, 6)), rad, 2, scale=(rng.uniform(1.0, 1.35), 1.0, 0.5), jitter=0.18, seed=k)
    for k in range(16):
        t = 2 * PI * (k + rng.random()) / 16
        r = ri + rng.choice((12, 20, 96, 108)) + rng.uniform(-6, 10)
        rad = rng.uniform(18, 30)
        a.ico("HCloud", (r * C(t), r * S(t), rng.uniform(8, 20)), rad, 1, scale=(1.2, 1.0, 0.6), jitter=0.2, seed=40 + k)
    return {}


# ------------------------------------------------------------------ WorldKit hero props
def astrolabe(a):
    """Solarian astrolabe: marble plinth, gold armillary of three tilted rings with tick marks, a sun orb, a meridian arch.
    ~30 tall, 28 across."""
    rloft(a, "HMarble", (0, 0, 0), [(0, 7.5, 7.5, 0.6), (0.8, 7.5, 7.5, 0.5), (1.1, 6.6, 6.6, 0.4), (3.2, 5.6, 5.6, 0.4), (3.6, 6.4, 6.4, 0.4), (4.4, 6.0, 6.0, 0.3)])
    lathe_at(a, "HGold", [(5.8, 4.4), (5.8, 4.9), (3.0, 5.4), (1.6, 8.2), (1.2, 16.0)], 16, (0, 0, 0))
    cz = 16.5
    for i, (tilt, R) in enumerate(((0.0, 11.0), (PI / 3, 12.2), (-PI / 3, 13.4))):
        for sgn in (1,):
            ax = Vector((math.sin(tilt), 0, math.cos(tilt)))
            lathe_at(a, "HGold", [(R - 0.5, -0.45), (R + 0.5, -0.45), (R + 0.5, 0.45), (R - 0.5, 0.45)], 48, (0, 0, cz), ax, closed=True)
            for j in range(36):  # tick marks on the rim
                t = 2 * PI * j / 36
                u = Vector((C(t), S(t), 0))
                rot = Vector((0, 0, 1)).rotation_difference(ax).to_matrix()
                p = Vector((0, 0, cz)) + rot @ (u * (R + 0.55))
                a.box("HRune" if j % 9 == 0 else "HMarble", tuple(p), (0.35, 0.35, 1.2 if j % 3 == 0 else 0.7), 0.04, rz=t + PI / 2) if False else None
    # tilted equator plate with rune ticks and two meridian arcs, held by strut spokes
    lathe_at(a, "HRune", [(1.6, -0.2), (10.4, -0.2), (10.4, 0.2), (1.6, 0.2)], 36, (0, 0, cz))
    for j in range(24):
        t = 2 * PI * j / 24
        glyph(a, "HGold", Vector((C(t) * 9.2, S(t) * 9.2, cz + 0.2)), (-S(t), C(t), 0), (0, 0, 1), j, 0.5, 0.1)
    for t in (0.0, PI / 2, PI, 3 * PI / 2):
        o, tg = radial(t)
        tube(a, "HGold", [o * 1.4 + Vector((0, 0, cz)), o * 6.0 + Vector((0, 0, cz)), o * 10.8 + Vector((0, 0, cz))], 0.3, 0.3, 6)
    a.ico("Glow", (0, 0, cz + 1.6), 2.9, 2)
    for k in range(12):  # sun rays
        t = 2 * PI * k / 12
        o, _ = radial(t)
        tube(a, "HGold", [o * 3.4 + Vector((0, 0, cz)), o * 5.2 + Vector((0, 0, cz))], 0.35 if k % 2 else 0.2, 0.05, 4)
    lathe_at(a, "HGold", [(0.35, 0), (0.35, 12.0)], 6, (0, 0, cz + 2.4))
    a.ico("Glow", (0, 0, cz + 14.8), 0.9, 1)
    return {"HMarble": 0.03}


def angel(a):
    """Marble angel ~34 tall incl. plinth, faces +Y: robed column with a gathered waist, round head with hair and halo, both
    hands on the pommel of a sword held point-down in front, two wings of seven feathers fanning up and out."""
    rloft(a, "HMarble", (0, 0, 0), [(0, 5.0, 5.0, 0.5), (0.7, 5.0, 5.0, 0.4), (1.0, 4.3, 4.3, 0.3), (3.4, 4.2, 4.2, 0.3), (3.8, 4.8, 4.8, 0.3), (4.5, 4.5, 4.5, 0.3)])
    f = lambda t: 1 + 0.06 * math.sin(7 * t) + 0.03 * math.sin(11 * t + 1)
    z0 = 4.4
    eloft(a, "HMarble", [(z0, 0, 0, 3.7, 3.0), (z0 + 4, 0, 0, 3.0, 2.5), (z0 + 9, 0, 0, 2.3, 2.0), (z0 + 12, 0, 0, 1.8, 1.6), (z0 + 13.5, 0, 0, 2.3, 1.7),
                       (z0 + 15.5, 0, 0, 2.2, 1.6), (z0 + 16.6, 0, 0, 0.9, 0.9)], 24, f)
    a.cyl("HMarble", (0, 0.1, z0 + 17.0), 0.75, 0.75, 1.0, 12)  # neck
    a.ico("HMarble", (0, 0.2, z0 + 19.2), 1.7, 2)  # head
    lathe_at(a, "HMarble", [(1.35, 0.1), (1.75, 0.9), (1.72, 2.0), (0.9, 2.9), (0.0, 3.1)], 18, (0, -0.1, z0 + 19.2))  # hair cap
    a.ico("HMarble", (0, 1.8, z0 + 19.0), 0.4, 1)  # nose
    lathe_at(a, "HGold", [(2.5, -0.12), (2.85, -0.12), (2.85, 0.12), (2.5, 0.12)], 32, (0, -0.4, z0 + 23.6), closed=True)  # halo
    # sword: pommel at the hands, blade down to the plinth, cross-guard above the hands
    sy, zh = 3.5, z0 + 11.6
    a.ico("HGold", (0, sy, zh + 1.3), 0.5, 1)
    tube(a, "HGold", [(0, sy, zh - 0.6), (0, sy, zh + 0.9)], 0.22, 0.22, 8)
    a.box("HGold", (0, sy, zh - 0.9), (4.2, 0.5, 0.5), 0.06)
    plate(a, "HStone", (0, sy - 0.25, zh - 1.2), (1, 0, 0), (0, 1, 0), [(-0.5, 0), (0.5, 0), (0.45, -9.6), (0, -11.4), (-0.45, -9.6)], 0.5)
    for sx in (1, -1):  # arms down from the shoulders to the pommel
        tube(a, "HMarble", [Vector((sx * 2.3, 0.2, z0 + 15.2)), Vector((sx * 2.9, 1.6, z0 + 13.3)), Vector((sx * 1.4, 3.2, z0 + 12.2)), Vector((sx * 0.35, sy, zh))], 0.8, 0.55, 10, side=(0, 1, 0))
    for sx in (1, -1):  # wings: seven feathers fanning from the shoulder blade
        for k in range(7):
            sp = 0.18 + 0.2 * k
            ln = 15.0 - 0.7 * abs(k - 3) * 0.6 - 0.8 * k * 0.3
            d = Vector((sx * math.sin(sp), -0.18, math.cos(sp)))
            root = Vector((sx * 1.9, -1.4, z0 + 14.2))
            tip = root + d * ln + Vector((sx * 0.8, -0.9, 0))
            mid = root.lerp(tip, 0.5) + Vector((sx * 0.4, -0.6, 0.6))
            loft_path(a, "HMarble", [root, mid, tip], [(-1, 0), (0, 0.4), (1, 0), (0, -0.4)], side=(math.cos(sp), 0, -sx * math.sin(sp)), scale=lambda i: ((1.1, 0.5), (1.6, 0.5), (0.15, 0.3))[i])
        tube(a, "HGold", [Vector((sx * 1.9, -1.4, z0 + 14.2)), Vector((sx * 5.0, -1.9, z0 + 21.0)), Vector((sx * 8.3, -2.4, z0 + 26.0))], 0.4, 0.3, 6)
    return {"HMarble": 0.03}


def dragon_ribs(a):
    """Half-buried dragon fossil ~44 long: spine of vertebrae with dorsal fins, seven rib pairs (some snapped), tail taper."""
    rng = random.Random(7)
    for i in range(15):
        x = -22 + 3.1 * i
        s = 1.0 - 0.45 * max(0, i - 8) / 6
        X_(a, "HBone", [(1.7 * s, -1.0), (1.2 * s, -0.4), (1.25 * s, 0.4), (1.7 * s, 1.0)], 10, (x, 0, 2.4 * s))
        loft_path(a, "HBone", [(x, 0, 2.4 * s + 1.0), (x + 0.2, 0, 2.4 * s + 2.4 * s), (x + 0.5, 0, 2.4 * s + 3.6 * s)], [(-0.35, -1.2), (0.35, -1.2), (0.2, 1.2), (-0.2, 1.2)], side=(0, 1, 0))
    for i in range(7):
        x = -14 + 4.2 * i
        R = 9.5 + 5.5 * math.sin(math.pi * (i + 0.5) / 7)
        for sy in (1, -1):
            end = 150 if (i not in (2, 5) or sy > 0) else 95
            end = end if i != 3 else 130
            pts = []
            for j in range(10):
                t = math.radians(end * j / 9)
                pts.append(Vector((x, sy * (1.0 + R * 0.55 * (1 - C(t))), 2.6 + R * 0.8 * S(t))))
            tube(a, "HBone", pts, 1.15 - 0.1 * (i % 3), 0.25, 8, side=(1, 0, 0))
    for k in range(7):  # scattered vertebra and rib chunks
        a.ico("HBone", (rng.uniform(-24, 24), rng.uniform(-9, 9) + (12 if k % 2 else -12), 0.7), rng.uniform(0.9, 1.7), 1, scale=(1.5, 1.0, 0.7), jitter=0.2, seed=k)
    return {"HBone": 0.05}


def viaduct_break(a):
    """Collapsed lava viaduct: two arched piers, left deck stub with a jagged end, right deck slab dropped into the gap,
    fallen voussoirs. 100 along X, deck 16 wide, 40 high."""
    rng = random.Random(3)
    for sx in (-1, 1):
        x = sx * 32
        rloft(a, "HStone", (x, 0, 0), [(0, 9.0, 9.0, 0.8), (3.0, 8.2, 8.2, 0.6), (30.0, 6.4, 6.4, 0.5), (33.0, 8.0, 8.0, 0.5), (36.0, 8.0, 8.0, 0.4)], k=2)
        for t0 in (-1, 1):
            geo.arch(a, "DarkStone", (x + t0 * 0, t0 * 4.2, 2.0), 7.0, 14.0, 1.2, 1.6, rz=0.0, segs=10)
    # deck left stub (x -44 .. -8 ends jagged), full width 16, 3.2 thick, parapets
    bblock(a, "HStone", (-27, 0, 37.6), (38, 16, 3.2), 0, 0.2)
    for sy in (-1, 1):
        bblock(a, "HStone", (-27, sy * 7.7, 40.0), (38, 1.2, 2.2), 0, 0.12)
        for k in range(7):
            bblock(a, "HStone", (-43 + k * 5.4, sy * 7.7, 41.4), (1.4, 1.6, 1.4), 0, 0.12, 0.1, rng)
    for k in range(7):  # jagged break: chipped teeth along the end
        bblock(a, "HStone", (-8.2 - rng.uniform(0, 2.4), -6.5 + 2.2 * k, 37.0 + rng.uniform(-0.4, 0.3)), (3.0, 2.0, 3.2 - rng.uniform(0, 1.0)), rng.uniform(-.3, .3), 0.2, 0.3, rng)
    # right deck dropped: tilted slab resting on the far pier and the ground
    bblock(a, "HStone", (6, 0, 3.0), (26, 15, 3.2), 0.12, 0.2)
    sl = bpy.context.scene  # (placeholder keep)
    # fallen blocks and a lava glow crack
    for k in range(16):
        bblock(a, "HStone" if k % 3 else "DarkStone", (rng.uniform(-14, 16), rng.uniform(-9, 9), 1.1 + rng.uniform(0, 1.2)),
               (rng.uniform(2.4, 5.0), rng.uniform(2.0, 3.6), rng.uniform(1.8, 2.8)), rng.uniform(0, 3.14), 0.2, 0.25, rng)
    bblock(a, "Lava", (0, 0, 0.12), (14, 3.0, 0.25), 0.3, 0.05)
    return {"HStone": 0.15}


def _arch_blocks(a, s, cz, R, th, depth, k0, k1, N, rng, x0=0.0):
    for k in range(k0, k1):
        t0, t1 = math.pi * k / N + 0.01, math.pi * (k + 1) / N - 0.01
        def P(r, t, y): return (x0 + r * C(t), y, cz + r * S(t))
        block(a, s, [P(R, t0, -depth / 2), P(R, t1, -depth / 2), P(R + th, t1, -depth / 2), P(R + th, t0, -depth / 2),
                     P(R, t0, depth / 2), P(R, t1, depth / 2), P(R + th, t1, depth / 2), P(R + th, t0, depth / 2)], 0.15, 0.3, rng)


def dawn_arch(a):
    """Ruined Dawn arch: one fluted marble pillar standing, the other snapped to a stump, the arch carried by 9 of 14
    voussoirs on the left, gold sun-band on the intrados, fallen drums and blocks. 26 wide, 38 tall."""
    rng = random.Random(11)
    R, th = 11.0, 3.4
    for sx in (-1, 1):
        x = sx * (R + th / 2)
        rloft(a, "HMarble", (x, 0, 0), [(0, 4.4, 4.4, 0.5), (1.0, 4.4, 4.4, 0.4), (1.4, 3.8, 3.8, 0.3)])
    geo.column(a, "HMarble", (-(R + th / 2), 0, 1.4), 22.0, 2.4, 16, True)
    geo.column(a, "HMarble", (R + th / 2, 0, 1.4), 12.0, 2.4, 16, True)
    for k in range(5):  # jagged stump crown
        bblock(a, "HMarble", (R + th / 2 + (k - 2) * 0.9, (k % 2) * 0.7 - 0.3, 13.4 + rng.uniform(0, 1.8)), (1.5, 1.5, 2.0), rng.uniform(0, 1), 0.1, 0.2, rng)
    _arch_blocks(a, "HMarble", 21.0, R - 1.6, th + 1.6, 4.4, 7, 14, 14, rng)  # left half (angles measured from +x, so 7..13 is the left)
    _arch_blocks(a, "HMarble", 21.0, R - 1.6, th + 1.6, 4.4, 5, 7, 14, rng)
    for k in range(8, 14):  # gold intrados band on the surviving voussoirs
        t0, t1 = math.pi * k / 14 + 0.02, math.pi * (k + 1) / 14 - 0.02
        plate(a, "HGold", (0, 2.3, 21.0), (1, 0, 0), (0, 1, 0), [((R - 1.7) * C(t0), (R - 1.7) * S(t0)), ((R - 1.7) * C(t1), (R - 1.7) * S(t1)),
              ((R - 0.7) * C(t1), (R - 0.7) * S(t1)), ((R - 0.7) * C(t0), (R - 0.7) * S(t0))], 0.1) if False else None
    for k in range(8, 14):
        t0, t1 = math.pi * k / 14 + 0.02, math.pi * (k + 1) / 14 - 0.02
        r0, r1 = R - 1.8, R - 1.0
        P = lambda r, t: Vector((r * C(t), 2.3, 21.0 + r * S(t)))
        geo._loft(a.bm("HGold"), [[P(r0, t0), P(r0, t1), P(r1, t1), P(r1, t0)], [P(r0, t0) + Vector((0, 0.2, 0)), P(r0, t1) + Vector((0, 0.2, 0)),
                  P(r1, t1) + Vector((0, 0.2, 0)), P(r1, t0) + Vector((0, 0.2, 0))]])
        geo._done(a.bm("HGold"))
        a.commit("HGold")
    for k in range(3):  # fallen drum sections and blocks
        X_(a, "HMarble", [(2.2, -1.6), (2.0, -1.6), (2.0, 1.6), (2.2, 1.6)], 16, (-12 + 9 * k, -7 - 2 * k, 2.1)) if False else None
        lathe_at(a, "HMarble", [(2.1, 0), (2.3, 0.0), (2.3, 3.4), (2.1, 3.4)], 16, (14 + 4 * k, -6 + 5 * k, 2.2), (1, 0.3 * k, 0))
    for k in range(10):
        bblock(a, "HMarble", (rng.uniform(-18, 22), rng.uniform(-9, 9), 1.0 + rng.uniform(0, 0.8)), (rng.uniform(2.2, 4.6), rng.uniform(2, 3.4), 1.8), rng.uniform(0, 3), 0.15, 0.25, rng)
    return {"HMarble": 0.04}


def gravestones(a):
    """Noctis graveyard cluster 24 x 14: eight leaning stones (tomb slab, celtic cross, obelisk, rounded stone, angel plinth)
    each on a turfed mound, scattered pebbles."""
    rng = random.Random(13)
    spots = [(-9, -3, 0), (-3, 2, 1), (3, -3, 2), (9, 2, 3), (-6, 5, 0), (5, 5.5, 1), (0, -6, 3), (10, -4, 0)]
    for k, (x, y, kind) in enumerate(spots):
        lean = rng.uniform(-0.12, 0.12)
        a.ico("Moss", (x, y - 1.8, 0.0), 2.2, 1, scale=(1.1, 1.8, 0.35))
        rloft(a, "DarkStone", (x, y, 0.0), [(0, 1.7, 0.8, 0.2), (0.5, 1.6, 0.75, 0.2)])
        z = 0.5
        if kind == 0:  # rounded headstone
            geo.arch(a, "DarkStone", (x, y, z + 3.6), 2.8, 1.4, 0.9, 0.3, rz=lean)
            a.box("DarkStone", (x, y, z + 2.4), (3.0, 0.9, 4.8), 0.18, rz=lean)
            plate(a, "HRune", (x, y - 0.5, z + 2.5), (1, 0, 0), (0, -1, 0), [(-0.3, 0), (0.3, 0), (0.3, 1.8), (-0.3, 1.8)], 0.08)
        elif kind == 1:  # celtic cross
            a.box("DarkStone", (x, y, z + 3.2), (1.1, 0.9, 6.4), 0.12, rz=lean)
            a.box("DarkStone", (x, y, z + 4.8), (3.6, 0.9, 1.1), 0.12, rz=lean)
            lathe_at(a, "DarkStone", [(1.0, -0.4), (1.25, -0.4), (1.25, 0.4), (1.0, 0.4)], 16, (x, y, z + 4.8), (0, 1, 0), closed=True)
        elif kind == 2:  # obelisk
            loft_path(a, "DarkStone", [(x, y, z), (x, y, z + 7.8), (x, y, z + 8.4)], [(-1, -1), (1, -1), (1, 1), (-1, 1)], side=(1, 0, 0),
                      scale=lambda i: (1.3, 1.3) if i == 0 else ((0.8, 0.8) if i == 1 else (0.05, 0.05)))
        else:  # tomb slab with a stone raven? keep: slab + pillow
            a.box("DarkStone", (x, y, z + 0.6), (3.2, 6.0, 1.2), 0.15, rz=lean)
            a.box("DarkStone", (x, y + 2.2, z + 1.4), (2.2, 1.2, 0.8), 0.15)
            plate(a, "HRune", (x, y, z + 1.2), (1, 0, 0), (0, 0, 1), [(-0.2, -2.0), (0.2, -2.0), (0.2, 1.4), (-0.2, 1.4)], 0.05)
    for k in range(18):
        a.ico("DarkStone", (rng.uniform(-12, 12), rng.uniform(-7, 7), 0.2), rng.uniform(0.25, 0.55), 1, scale=(1, 1, 0.6))
    return {"DarkStone": 0.06}


def gothic_fence(a):
    """Noctis wrought-iron fence, one 24-long bay along X: stone posts with pointed caps at both ends and the middle, 17
    pickets with spear tips and quatrefoil-free double rails, a pointed gothic gable over the middle post. 11 tall."""
    for x in (-12, 0, 12):
        rloft(a, "DarkStone", (x, 0, 0), [(0, 1.5, 1.5, 0.2), (0.8, 1.4, 1.4, 0.2), (6.8, 1.0, 1.0, 0.15), (7.4, 1.5, 1.5, 0.2), (8.4, 1.5, 1.5, 0.2)])
        loft_path(a, "DarkStone", [(x, 0, 8.4), (x, 0, 11.4), (x, 0, 12.6)], [(-1, -1), (1, -1), (1, 1), (-1, 1)], side=(1, 0, 0), scale=lambda i: (1.35, 1.35) if i == 0 else ((0.55, 0.55) if i == 1 else (0.02, 0.02)))
    for z in (2.2, 6.2):
        a.box("HIron", (0, 0, z), (24, 0.45, 0.5), 0.05)
    for k in range(17):
        x = -10.8 + 1.35 * k
        if abs(x) < 1.0 or abs(abs(x) - 12) < 1.0:
            continue
        a.box("HIron", (x, 0, 4.7), (0.42, 0.42, 9.4), 0.04)
        loft_path(a, "HIron", [(x, 0, 9.4), (x, 0, 10.6), (x, 0, 11.4)], [(-1, -1), (1, -1), (1, 1), (-1, 1)], side=(1, 0, 0), scale=lambda i: (0.5, 0.5) if i == 0 else ((0.4, 0.4) if i == 1 else (0.02, 0.02)))
    for sx in (-1, 1):  # curved gable bars over the middle post
        ribbon(a, "HIron", [(sx * 0.4, 9.0), (sx * 2.5, 10.2), (sx * 5.0, 9.4)], 0.4, 0.4)
    return {"DarkStone": 0.05}


def tower_courses(a):
    """One drum of stone coursing (96 tall, wall radius R0): 8 chamfered course bands and 24 slim pilasters, to be
    placed scaled per drum radius. z=0 is the bottom of the drum."""
    R0 = 80.0
    for k in range(8):
        z0 = 6.0 + 12.0 * k
        lathe_at(a, "HMarble", [(R0 - 0.5, z0), (R0 + 1.3, z0 + 0.5), (R0 + 1.3, z0 + 1.1), (R0 - 0.5, z0 + 1.6)], 48, (0, 0, 0), closed=True)
    rng = random.Random(4)
    for k in range(24):
        t = 2 * PI * k / 24
        o, tg = radial(t)
        bblock(a, "HStone", tuple(o * (R0 + 0.3) + Vector((0, 0, 48.0))), (1.7, 3.0, 90.0), t, 0.2, 0.0, rng)
    return {"HMarble": 0.03}


def tower_stair(a):
    """Exterior helical stair, 1.5 turns, rising 400 studs along the tower wall (wall radius falls 88 to 79 over the
    rise). Ramp slab with edge curb, parapet with merlons on the outer side, arched corbel posts underneath."""
    N = 220
    turns = 1.5
    H = 400.0
    pts_in, pts_out, pts_par = [], [], []
    for i in range(N + 1):
        u = i / N
        t = turns * 2 * PI * u
        z = H * u
        rw = 88.0 - 9.0 * u - 0.6
        o, tg = radial(t)
        pts_in.append(o * (rw + 4.2) + Vector((0, 0, z)))
        pts_par.append(o * (rw + 8.0) + Vector((0, 0, z + 1.8)))
    loft_path(a, "HMarble", pts_in, [(-4.2, -0.9), (4.2, -0.9), (4.2, 0.0), (-4.2, 0.0)], side=(0, 0, 1), scale=lambda i: 1.0)
    # parapet: low wall on the outer edge
    loft_path(a, "HStone", pts_par, [(-0.55, -1.0), (0.55, -1.0), (0.55, 1.8), (-0.55, 1.8)], side=(0, 0, 1), scale=lambda i: 1.0)
    # merlons / newel caps every 10 samples, corbel posts every 20 with a small arch under the slab
    rng = random.Random(8)
    for i in range(0, N + 1, 5):
        u = i / N
        t = turns * 2 * PI * u
        o, tg = radial(t)
        rw = 88.0 - 9.0 * u - 0.6
        bblock(a, "HGold" if i % 20 == 0 else "HStone", tuple(o * (rw + 8.0) + Vector((0, 0, H * u + 3.2))), (1.5, 1.7, 1.2), t, 0.1, 0.0, rng)
    for i in range(10, N, 20):
        u = i / N
        t = turns * 2 * PI * u
        o, tg = radial(t)
        rw = 88.0 - 9.0 * u - 0.6
        c = o * (rw + 4.2) + Vector((0, 0, H * u - 3.5))
        bblock(a, "HStone", tuple(c), (8.6, 2.4, 6.0), t, 0.2, 0.2, rng)
    return {"HMarble": 0.03}


def build_hubk():
    reset()
    items = [("HubSpitRoastFrame", spit_frame), ("HubSpitRoastTurn", spit_turn), ("HubTowerGirdle", girdle),
             ("HubTowerCloudA", lambda a: cloud_band(a, 1)), ("HubTowerCloudB", lambda a: cloud_band(a, 2))]
    return build(items, 400)


def build_hubk2():
    reset()
    return build([("HubTowerCourses", tower_courses), ("HubTowerStair", tower_stair), ("HubSpitRoastTurn", spit_turn)], 400)


def build_worldkit():
    reset()
    items = [("WkAstrolabe", astrolabe), ("WkAngel", angel), ("WkDragonRibs", dragon_ribs), ("WkViaductBreak", viaduct_break),
             ("WkDawnArch", dawn_arch), ("WkGravestones", gravestones), ("WkGothicFence", gothic_fence)]
    return build(items, 300)


GROUPS = {"hubk2": build_hubk2, "hubk": build_hubk, "worldkit": build_worldkit, "gazebo": build_gazebo, "tower": build_tower, "shrine": build_shrine, "plaza": build_plaza, "kit": build_kit,
          "crags": lambda: build([("HubTowerCrags", t_crags)])}


def report(group, objs, origins):
    ok = check(objs)
    per, top = {}, {}
    for o in objs:
        t = etris(o)
        asset = o.name.rsplit("_", 1)[0]
        per[asset] = per.get(asset, 0) + t
        top[asset] = max(top.get(asset, 0), t)
        if t > CAP:
            print(f"FAIL {o.name}: {t} tris > {CAP} per mesh")
            ok += 1
        if any(m.type == 'BEVEL' for m in o.modifiers) is False and o.name.rsplit("_", 1)[1] in ("HStone", "HMarble"):
            print(f"NOTE {o.name}: no Bevel modifier (would pass {CAP}); modelled bevels only")
    print("---- TRIS per asset (exported, all meshes):", per, "TOTAL", sum(per.values()))
    print("---- MAX TRIS per mesh, by asset:", top)
    ref = objs[0]
    pts = [ref.matrix_world @ v.co for v in ref.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (mn + mx) / 2
    print(f'LUAU {group} ref="{ref.name}" centre=Vector3.new({c.x:.3f}, {c.z:.3f}, {-c.y:.3f}) origins=', origins)
    return ok


def run_asset_check(objs, origins, cls):
    """Runs the repo's art/pipeline/asset_check.py for one asset (asset_check ends the process with os._exit, so one asset per run), on an 'Export' collection holding only that asset's meshes."""
    import runpy
    for name in origins:
        col = bpy.data.collections.get("Export") or bpy.data.collections.new("Export")
        if col.name not in bpy.context.scene.collection.children:
            bpy.context.scene.collection.children.link(col)
        for o in list(col.objects):
            col.objects.unlink(o)
        for o in objs:
            if o.name.startswith(name + "_"):
                col.objects.link(o)
        print("ASSETCHECK", name, cls)
        old = sys.argv
        sys.argv = ["asset_check.py", "--", "--class", cls]
        try:
            runpy.run_path("C:/dev/roblox/art/pipeline/asset_check.py", run_name="__main__")
        except SystemExit:
            pass
        finally:
            sys.argv = old


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    grp = args[0] if args else "all"
    bad = 0
    for g in (GROUPS if grp == "all" else [grp]):
        objs, origins = GROUPS[g]()
        bad += report(g, objs, origins)
        if "assetcheck" in args:
            run_asset_check(objs, [args[args.index("assetcheck") + 2]], args[args.index("assetcheck") + 1])
        export_glb(objs, f"hub_hero_{g}.glb")
        if g != "kit" and "norender" not in args:
            for name in [n for n in origins if n in args] or origins:  # asset names after the group render only those
                strip(objs, name)
    sys.exit(1 if bad else 0)


main()

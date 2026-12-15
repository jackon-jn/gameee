"""FIELD kit: hay bale, weapon rack, trough, lightning rod, waystone, frontier pylon, camp tent (Gameeee). Run:
blender -b --python art/field_kit/build.py  ->  art/export/field_kit.glb + art/renders/field_kit_*.png"""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

rnd = random.Random(5)
I4 = Matrix.Identity(4)
SP = 40


def D(x): return math.radians(x)
def V(*c): return Vector(c)


class Grp:
    """Everything added inside the with-block is moved by Translation(center) @ rot."""
    def __init__(s, a, center=(0, 0, 0), rot=None):
        s.a, s.c, s.rot = a, Vector(center), rot if rot is not None else I4
    def __enter__(s):
        s.snap = {k: set(bm.verts) for k, bm in s.a.parts.items()}
        return s
    def __exit__(s, *x):
        m = Matrix.Translation(s.c) @ s.rot
        for k, bm in s.a.parts.items():
            new = [v for v in bm.verts if v not in s.snap.get(k, ())]
            bmesh.ops.transform(bm, matrix=m, verts=new)


def rod(a, sfx, p0, p1, r0, r1=None, segs=6, cap=True):
    """Cone/cylinder from p0 to p1."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    m = Matrix.Translation(p0) @ q.to_matrix().to_4x4() @ Matrix.Translation((0, 0, d.length / 2))
    bmesh.ops.create_cone(a.bm(sfx), cap_ends=cap, cap_tris=False, segments=segs, radius1=r0,
                          radius2=max(r0 if r1 is None else r1, 0.0001), depth=d.length, matrix=m)
    a.commit(sfx)


def frustum(a, sfx, c0, c1, w0, d0, w1, d1, z0, z1, bevel=0.2):
    """Box whose bottom (z0, centre c0, size w0 x d0) and top (z1, centre c1, size w1 x d1) differ."""
    bm = a.bm(sfx)
    vs = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    for v in vs:
        top = v.co.z > 0
        c, w, d, z = (c1, w1, d1, z1) if top else (c0, w0, d0, z0)
        v.co = Vector((c[0] + v.co.x * w, c[1] + v.co.y * d, z))
    if bevel > 0:
        edges = list({e for v in vs for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges + vs, offset=min(bevel, min(w0, d0, w1, d1) * 0.45), segments=1,
                        affect='EDGES', profile=0.5)
    a.commit(sfx)


# 1 ---------------------------------------------------------------- hay bale
def hay_bale(a):
    a.box("Hay", (0, 0, 1), (3, 2, 2), bevel=0.3, segments=2)
    for x in (-0.8, 0.8):
        a.box("Wood", (x, 0, 1), (0.16, 2.1, 2.1), bevel=0.04)
    for i in range(30):  # loose straw tufts: sunk 0.1 into a face, pointing outward
        face = rnd.choice(["x+", "x-", "y+", "y-", "z+"])
        u, v = rnd.uniform(-0.8, 0.8), rnd.uniform(-0.8, 0.8)
        if face[0] == "x":
            s = 1 if face[1] == "+" else -1
            p, n = V(1.4 * s, u, 1 + v), V(s, 0, 0)
        elif face[0] == "y":
            s = 1 if face[1] == "+" else -1
            p, n = V(u * 1.5, 0.9 * s, 1 + v), V(0, s, 0)
        else:
            p, n = V(u * 1.5, v * 0.8, 1.97), V(0, 0, 1)
        n = (n + V(rnd.uniform(-.5, .5), rnd.uniform(-.5, .5), rnd.uniform(-.3, .5))).normalized()
        rod(a, "Hay", p - n * 0.12, p + n * rnd.uniform(0.4, 0.8), 0.07, 0.0, segs=4)


# 2 ------------------------------------------------------------ weapon rack
def sword(a):
    a.box("Iron", (0, 0, 1.275), (0.26, 0.07, 2.55), bevel=0.02)
    a.box("Gold", (0, 0, 2.5), (0.9, 0.18, 0.16), bevel=0.03)
    a.cyl("Wood", (0, 0, 2.5), 0.09, 0.09, 0.9, segs=6)
    a.ico("Gold", (0, 0, 3.45), 0.14, subdiv=1)


def weapon_rack(a):
    for s in (-1, 1):
        a.box("Timber", (2.8 * s, 0, 2.3), (0.5, 0.5, 4.4), bevel=0.06)
        a.box("Timber", (2.8 * s, 0, 0.15), (0.8, 1.0, 0.3), bevel=0.06)
    for z in (2.2, 3.8):
        a.box("Wood", (0, 0.25, z), (5.6, 0.3, 0.25), bevel=0.04)
    a.box("Timber", (0, 0, 0.45), (5.6, 0.7, 0.3), bevel=0.05)  # sword rail
    for i, x in enumerate((-2.2, -1.1, 0, 1.1, 2.2)):
        with Grp(a, (x, -0.18, 0.4), R(-3 + rnd.uniform(-1, 1), rnd.uniform(-1.5, 1.5), 0)):
            sword(a)


def R(rx=0, ry=0, rz=0):
    return Matrix.Rotation(D(rz), 4, 'Z') @ Matrix.Rotation(D(ry), 4, 'Y') @ Matrix.Rotation(D(rx), 4, 'X')


# 3 ------------------------------------------------------------------ trough
def trough(a):
    for s in (-1, 1):
        for k in range(2):  # 2 side planks each, small gap
            a.box("Timber", (1.05 * s, 0, 0.78 + k * 0.66), (0.3, 6, 0.64), bevel=0.04)
        a.box("Timber", (0, 2.85 * s, 1.05), (1.9, 0.3, 1.3), bevel=0.05)
        for y in (-2.6, 2.6):
            a.box("Iron", (1.28 * s, y, 1.05), (0.1, 0.35, 1.35), bevel=0.0)
        a.box("Iron", (0, 3.0 * s, 1.35), (2.5, 0.1, 0.25), bevel=0.0)
        for x in (-1, 1):
            a.box("Wood", (0.9 * x, 2.6 * s, 0.3), (0.4, 0.5, 0.6), bevel=0.05)
    a.box("Timber", (0, 0, 0.55), (2.0, 5.5, 0.3), bevel=0.04)
    a.box("Water", (0, 0, 1.0), (1.7, 5.4, 0.8), bevel=0.0)  # top at 1.4, rim 1.7


# 4 ------------------------------------------------------------ lightning rod
def lightning_rod(a):
    a.box("Cobble", (0, 0, 0.45), (2.5, 2.5, 0.9), bevel=0.25, segments=2)
    a.box("Cobble", (0, 0, 1.05), (1.7, 1.7, 0.5), bevel=0.15, segments=2)
    a.cyl("Iron", (0, 0, 1.0), 0.35, 0.15, 19.5, segs=12)
    for sx in (-1, 1):
        for sy in (-1, 1):  # braces from the footing to the mast
            rod(a, "Iron", V(0.8 * sx, 0.8 * sy, 1.2), V(0.1 * sx, 0.1 * sy, 4.5), 0.09, 0.07, segs=6)
    for z, r in ((4.2, 0.5), (7.5, 0.46), (11, 0.42), (14.5, 0.38), (17, 0.34)):
        a.cyl("Iron", (0, 0, z), r, r, 0.35, segs=12)
    for k in range(6):
        a.cyl("Rune", (0, 0, 18.0 + k * 0.18), 0.46, 0.46, 0.1, segs=12)
    a.ico("Gold", (0, 0, 20.85), 0.35, subdiv=2)
    a.cyl("Gold", (0, 0, 20.5), 0.3, 0.12, 0.3, segs=12)
    for k in range(3):
        ang = D(120 * k + 30)
        rod(a, "Gold", V(0, 0, 20.9), V(0.4 * math.cos(ang), 0.4 * math.sin(ang), 21.6), 0.1, 0.0, segs=8)
    rod(a, "Gold", V(0, 0, 20.9), V(0, 0, 21.6), 0.1, 0.0, segs=8)


# 5 ----------------------------------------------------------------- waystone
def waystone(a):
    a.box("Cobble", (0, 0, 0.5), (9, 9, 1), bevel=0.4, segments=2)
    a.box("Stone", (0, 0, 1.4), (6.4, 6.4, 1.2), bevel=0.25, segments=2)
    for k in range(16):  # loose pavers on the base rim
        ang = D(22.5 * k)
        r = 3.85 if k % 2 else 3.7
        a.box("Cobble", (r * 1.15 * math.cos(ang) * 0.9, r * 1.15 * math.sin(ang) * 0.9, 1.0), (0.9, 0.9, 0.2), bevel=0.06, rz=ang)
    for k in range(8):  # chipped rubble at the monolith foot
        ang = D(45 * k + 12)
        a.ico("DarkStone", (2.1 * math.cos(ang), 2.0 * math.sin(ang), 2.1), 0.45, subdiv=1, jitter=0.2, seed=k)
    lean = V(0.1, 0.05, 0)
    cen = lambda z: lean * ((z - 2) / 8.5)
    wid = lambda z: 3.3 - 0.4 * (z - 2) / 8.5
    frustum(a, "DarkStone", cen(1.8), cen(10.7), wid(1.8), wid(1.8), wid(10.7), wid(10.7), 1.8, 10.7, bevel=0.2)
    for d in (V(1, 0, 0), V(-1, 0, 0), V(0, 1, 0), V(0, -1, 0)):
        pf = lambda z: cen(z) + d * wid(z) / 2
        t = pf(8) - pf(4)
        ry = math.atan2(t.dot(d), 4.0)
        rz = math.atan2(d.y, d.x)
        for z, w, h in ((6, 0.5, 5.2), (9.4, 0.5, 0.5)):
            p = pf(z) - d * 0.1  # 0.3 thick, outer face 0.05 proud
            a.box("Rune", (p.x, p.y, z), (0.3, w, h), bevel=0.06, rz=rz, ry=ry)
    c = cen(10.5)
    a.box("Stone", (c.x, c.y, 10.8), (3.8, 3.8, 0.8), bevel=0.15, segments=2)
    with Grp(a, (c.x, c.y, 0), R(0, 0, 45)):
        rod(a, "Stone", V(0, 0, 11.1), V(0, 0, 12.6), 1.05 * 1.4142, 0.05, segs=4)
    # lectern (front, -Y)
    a.box("Stone", (0, -3.2, 2.55), (0.8, 0.8, 3.5), bevel=0.1)
    with Grp(a, (0, -3.2, 4.3), R(20)):
        a.box("Wood", (0, 0, 0), (2.6, 1.8, 0.15), bevel=0.04)
        for s in (-1, 1):  # open book: two slightly curled pages
            with Grp(a, (0.52 * s, 0, 0.1), R(0, -4 * s, 0)):
                a.box("Paper", (0, 0, 0), (1.0, 1.3, 0.05), bevel=0.01)
                for k in range(4):
                    a.box("Rune", (0, -0.4 + k * 0.27, 0.03), (0.7, 0.05, 0.03), bevel=0.0)
    a.box("Wood", (0, -3.2, 4.2), (0.5, 0.5, 0.3), bevel=0.03)  # board support under the tilt


# 6 ------------------------------------------------------------------ pylon
def pylon(a):
    a.box("DarkStone", (0, 0, 1), (10, 10, 2), bevel=0.45, segments=2)
    sw = lambda z: 8 - (z - 2) / 36
    z0, z1 = 1.8, 38.3
    o0, o1 = sw(z0) / 2 - 0.7, sw(z1) / 2 - 0.7
    for sx in (-1, 1):
        for sy in (-1, 1):
            frustum(a, "DarkStone", V(o0 * sx, o0 * sy, 0), V(o1 * sx, o1 * sy, 0), 1.4, 1.4, 1.4, 1.4, z0, z1, bevel=0.15)
    cw = lambda z: sw(z) - 0.8  # recessed core: panels sit 0.4 behind the corner pillars
    frustum(a, "DarkStone", V(0, 0, 0), V(0, 0, 0), cw(z0), cw(z0), cw(z1), cw(z1), z0, z1, bevel=0)
    for z in (2.2, 23.5):  # raised bands break the panels
        w = sw(z) + 0.3
        a.box("DarkStone", (0, 0, z + 0.7), (w, w, 1.4), bevel=0.12)
    for z in (6.5, 17.5, 29):  # small carved lintel blocks on each face centre
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            p = V(*d, 0) * (cw(z) / 2 + 0.1)
            a.box("DarkStone", (p.x, p.y, z), (0.5 if d[0] else 2.6, 0.5 if d[1] else 2.6, 0.5), bevel=0.06)
    w = sw(12) + 0.7
    a.box("Stone", (0, 0, 12), (w, w, 0.8), bevel=0.15)
    a.box("Rune", (0, 0, 34.2), (8.6, 8.6, 1.2), bevel=0.15)
    a.box("DarkStone", (0, 0, 39), (10, 10, 2), bevel=0.4)
    with Grp(a, (0, 0, 0), R(0, 0, 45)):
        rod(a, "Stone", V(0, 0, 39.9), V(0, 0, 42), 3.6 * 1.4142, 0.1, segs=4)
    a.box("Stone", (0, 0, 2.3), (9, 9, 0.6), bevel=0.15, segments=2)  # upper plinth step
    a.box("DarkStone", (0, 0, 37.3), (9.2, 9.2, 1.2), bevel=0.15, segments=2)  # corbel under the cap
    for sx in (-1, 1):
        for sy in (-1, 1):  # corner finials on the cap
            a.box("DarkStone", (4.2 * sx, 4.2 * sy, 40.3), (1.2, 1.2, 0.8), bevel=0.1, segments=2)
            with Grp(a, (4.2 * sx, 4.2 * sy, 0), R(0, 0, 45)):
                rod(a, "Stone", V(0, 0, 40.5), V(0, 0, 41.6), 0.85, 0.05, segs=4)
    for z0, z1 in ((4, 22), (26, 33)):  # raised inner frames on each panel
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            zc = (z0 + z1) / 2
            p = V(*d, 0) * (cw(zc) / 2 + 0.1)
            for off in (-1.2, 1.2):
                a.box("DarkStone", (p.x + d[1] * off, p.y + d[0] * off, zc), (0.3 if d[0] else 0.35, 0.3 if d[1] else 0.35, z1 - z0 - 1.5), bevel=0.05)


# 7 -------------------------------------------------------------------- tent
def tent(a):
    bm = a.bm("Canvas")
    N, M = 10, 4
    faces = []

    def addface(vs, out):
        f = bm.faces.new(vs)
        f.normal_update()
        if f.normal.dot(out) < 0:
            f.normal_flip()
        faces.append(f)

    for s in (-1, 1):
        g = []
        for i in range(N + 1):
            x = -6 + 12 * i / N
            row = []
            for j in range(M + 1):
                t = j / M
                z = 0.3 + 8.2 * t - 0.45 * (1 - (x / 6) ** 2) * math.sin(math.pi * t)
                if j == 0:
                    z += 0.25 * abs(math.sin(2.5 * math.pi * (x + 6) / 12)) * math.sin(math.pi * (x + 6) / 12)
                row.append(bm.verts.new((x, s * 5 * (1 - t), z)))
            g.append(row)
        for i in range(N):
            for j in range(M):
                addface((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]), V(0, s, 0.6))
    addface([bm.verts.new(p) for p in ((6, -5, .3), (6, 5, .3), (6, 0, 8.5))], V(1, 0, 0))  # closed +X gable
    door = ((-5, .3), (-1.4, .3), (-1.4, 4.2), (0, 5.6), (1.4, 4.2), (1.4, .3), (5, .3), (0, 8.5))
    addface([bm.verts.new((-6, y, z)) for y, z in door], V(-1, 0, 0))  # open -X gable
    bmesh.ops.solidify(bm, geom=faces, thickness=0.12)
    a.commit("Canvas")
    for s in (-1, 1):  # door flaps rolled and tied back
        rod(a, "Canvas", V(-6.3, 1.9 * s, 0.5), V(-6.2, 1.6 * s, 4.3), 0.4, 0.3, segs=8)
        a.cyl("Wood", (-6.3, 1.88 * s, 2.3), 0.45, 0.45, 0.14, segs=8)
    rod(a, "Wood", V(-6.7, 0, 8.5), V(6.7, 0, 8.5), 0.2, segs=8)
    for sx in (-1, 1):  # A-frame at each gable
        for s in (-1, 1):
            rod(a, "Wood", V(6.3 * sx, 4.9 * s, 0.0), V(6.3 * sx, -0.15 * s, 8.8), 0.17, segs=6)
    for sx in (-1, 1):
        for s in (-1, 1):
            x = 4.2 * sx
            rod(a, "Wood", V(x, 6.7 * s, 0.0), V(x + 0.1 * sx, 7.0 * s, 1.3), 0.17, 0.12, segs=6)
            rod(a, "Wood", V(x + 0.1 * sx, 7.0 * s, 1.2), V(x, 5.0 * s, 0.6), 0.05, segs=4)


NAMES = ["HayBale_A", "WeaponRack_A", "Trough_A", "LightningRod_A", "Waystone_A", "FrontierPylon_A", "Tent_A"]
ASSETS = [hay_bale, weapon_rack, trough, lightning_rod, waystone, pylon, tent]
AZIM = {"Tent_A": -60}  # tent door faces -X


def bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    return Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))), \
        Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))


def main():
    reset()
    allobjs, groups = [], {}
    for i, (name, fn) in enumerate(zip(NAMES, ASSETS)):
        a = Asset(name, (i * SP, 0, 0))
        fn(a)
        objs = a.finish()
        groups[name] = objs
        allobjs += objs
    check(allobjs)
    for name, objs in groups.items():
        tot = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)
        lo, hi = bbox(objs)
        sz = hi - lo
        ref = max(objs, key=lambda o: len(o.data.polygons))
        rl, rh = bbox([ref])
        c = (rl + rh) / 2
        print(f"REPORT {name}: tris={tot} " + ", ".join(f"{o.name.split('_', 2)[2]}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for o in objs))
        print(f"REPORT   bbox X,H,Z = {sz.x:.2f} x {sz.z:.2f} x {sz.y:.2f}; origin roblox x={objs[0].location.x:.0f} z={-objs[0].location.y:.0f}")
        print(f"REPORT   ref={ref.name} glb-centre (x,y,z)=({c.x:.3f}, {c.z:.3f}, {-c.y:.3f})")
    export_glb(allobjs, "field_kit.glb")
    render("field_kit_overview.png", target=(3 * SP, 0, 6), distance=330, elev_deg=35, azim_deg=0, lens=40, size=(1800, 700))
    for name, objs in groups.items():
        for o in allobjs:
            o.hide_render = o not in objs
        lo, hi = bbox(objs)
        dim = max((hi - lo).x, (hi - lo).y * 0.8, (hi - lo).z * 1.25)
        render(f"field_kit_{name}.png", target=(lo + hi) / 2, distance=dim * 1.6 + 6, elev_deg=20,
               azim_deg=AZIM.get(name, 25), lens=40, size=(1000, 800))


main()

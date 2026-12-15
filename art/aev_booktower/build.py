"""Book tower kit (Aevrathos landmark behind the spawn gazebo): terrace plinth, stairs, three 16-sided tiers with book-spine and
stacked-book bands, arched windows, buttresses, gold cornices, blue stepped spire, scholar statues, sealed arched door.
Front (door, stairs) faces Blender -Y. Origin = tower centre on the ground (z=0); terrace top z=6.
Run: blender -b --python art/aev_booktower/build.py -> art/export/aev_booktower.glb + renders in art/renders (aev_booktower_*.png)."""
import bpy, math, os, random, sys
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render, material  # noqa: E402
import geo  # noqa: E402

PI = math.pi
N = 16
ROT = PI / N
C = 1 / math.cos(PI / N)  # circumradius per unit apothem of the 16-gon
reset()
rng = random.Random(11)
BASE = Asset("BookTower")
T1A = Asset("BookTowerTier1")  # split from BookTower: one Stone mesh would exceed the 8000 triangle budget
T2A = Asset("BookTowerTier2")
T3A = Asset("BookTowerTier3")
TOP = Asset("BookTowerSpire")


# ------------------------------------------------------------------ helpers
def mk(a, s):  # mark verts as placed for geo's own layer so later geo.* bevels skip them
    geo._done(a.bm(s))


def B(a, s, c, size, bev=0.1, rz=0.0, rx=0.0):
    a.box(s, c, size, bevel=bev, rz=rz, rx=rx)
    mk(a, s)


def CY(a, s, c, r1, r2, h, segs=8, rz=0.0):
    a.cyl(s, c, r1, r2, h, segs=segs, rz=rz)
    mk(a, s)


def ICO(a, s, c, r, sub=2, scale=(1, 1, 1)):
    a.ico(s, c, r, subdiv=sub, scale=scale)
    mk(a, s)


def poly(A, z=0.0):
    return [(A * C * math.cos(ROT + 2 * PI * j / N), A * C * math.sin(ROT + 2 * PI * j / N), z) for j in range(N)]


def ring(a, s, A, profile):
    geo.sweep(a, s, poly(A), profile, True)


def wall(a, s, A, z0, z1):
    geo.lathe(a, s, (0, 0, 0), [(A * C, z0), (A * C, z1)], N, rz=ROT)


def R3(rz):
    return Matrix.Rotation(rz, 3, 'Z')


def fpos(A, f, t=0.0, z=0.0):
    """Point on face f (centre angle f*22.5 deg) at apothem A, t along the face."""
    p = f * PI / 8
    return Vector((A * math.cos(p) - t * math.sin(p), A * math.sin(p) + t * math.cos(p), z))


def win(a, A, f, z0, w, h, jamb):
    """Arched window on face f of apothem A: stone arch ring, dark jambs and sill, iron mullion, glass."""
    phi = f * PI / 8
    rz = phi - PI / 2
    P = fpos(A, f, 0, z0)
    hs, r0 = h - w / 2, w / 2
    pts = [(-r0, 0), (r0, 0)] + [(r0 * math.cos(PI * i / 6), hs + r0 * math.sin(PI * i / 6)) for i in range(7)]
    g = a.bm('Glass')
    geo._loft(g, [[Vector((x, 0.14, z)) for x, z in pts], [Vector((x, -0.02, z)) for x, z in pts]])
    geo._done(g)
    a.commit('Glass', P, rz)
    rings = []
    for i in range(7):
        t = PI * i / 6
        rings.append([Vector((rr * math.cos(t), y, hs + rr * math.sin(t))) for rr, y in ((r0, 0.6), (r0 + jamb, 0.6), (r0 + jamb, -0.1), (r0, -0.1))])
    s = a.bm('Stone')
    geo._loft(s, rings, False, True)
    geo._done(s)
    a.commit('Stone', P, rz)
    M = R3(rz)
    for sx in (-1, 1):
        B(a, 'DarkStone', P + M @ Vector((sx * (r0 + jamb / 2), 0.25, hs / 2)), (jamb, 0.7, hs), 0, rz)
    B(a, 'DarkStone', P + M @ Vector((0, 0.4, -0.05)), (w + 2 * jamb + 0.6, 1.0, 0.35), 0.05, rz)
    B(a, 'Iron', P + M @ Vector((0, 0.1, hs / 2)), (0.16, 0.16, hs), 0, rz)
    B(a, 'Iron', P + M @ Vector((0, 0.1, hs * 0.58)), (w, 0.16, 0.14), 0, rz)


def tier_top(a, A, T, inner):
    """Corbelled stone floor + gold band + crenellated parapet with pinnacled posts at the top of a tier (floor top z=T)."""
    ring(a, 'Stone', A, [(-0.8, T - 6.0), (0.5, T - 6.0), (0.5, T - 5.0), (1.0, T - 4.5), (1.0, T - 3.6), (1.5, T - 3.1), (1.5, T),
                         (-inner, T), (-inner, T - 3.0), (-0.8, T - 3.0)])
    ring(a, 'Gold', A, [(1.45, T - 3.3), (1.9, T - 3.0), (1.9, T - 0.6), (1.45, T - 0.3)])
    ring(a, 'Stone', A + 0.9, [(-0.5, T), (0.5, T), (0.5, T + 1.5), (0.7, T + 1.5), (0.7, T + 1.9), (-0.7, T + 1.9), (-0.7, T + 1.5), (-0.5, T + 1.5)])
    fw = 2 * A * math.tan(PI / N)
    for f in range(N):
        for sg in (-1, 1):
            q = fpos(A + 0.9, f, sg * fw * 0.24, T + 2.65)
            B(a, 'Stone', q, (1.0, fw * 0.3, 1.5), 0, f * PI / 8)
    for j in range(N):
        th = ROT + 2 * PI * j / N
        Rc = (A + 0.9) * C
        x, y = Rc * math.cos(th), Rc * math.sin(th)
        B(a, 'Stone', (x, y, T + 1.9), (1.5, 1.5, 3.8), 0.12, th)
        B(a, 'Gold', (x, y, T + 3.85), (1.7, 1.7, 0.3), 0.06, th)
        CY(a, 'RoofBlue', (x, y, T + 4.0), 1.0, 0.05, 2.6, 4, th + PI / 4)


def stacked_band(a, A, zb):
    """Horizontal stacked-book band: layered rings of covers (Timber, ClothBlue, DarkStone) and page edges (Paper)."""
    z = zb
    for s, th, out in (("Timber", 2.3, 1.0), ("Paper", 0.4, 0.6), ("ClothBlue", 2.0, 1.25), ("Paper", 0.4, 0.7), ("Timber", 1.8, 0.9),
                       ("Paper", 0.4, 0.6), ("DarkStone", 1.9, 1.15)):
        ring(a, s, A, [(-0.4, z), (out, z), (out, z + th), (-0.4, z + th)])
        z += th
    ring(a, 'Stone', A, [(-0.5, z), (1.3, z), (1.3, z + 0.35), (0.9, z + 0.7), (-0.5, z + 0.7)])
    ring(a, 'Stone', A, [(-0.5, zb - 0.7), (0.9, zb - 0.7), (1.3, zb - 0.35), (1.3, zb), (-0.5, zb)])


def pilasters(a, A, zlo, zhi):
    for j in range(N):
        th = ROT + 2 * PI * j / N
        Rc = A * C + 0.1
        x, y = Rc * math.cos(th), Rc * math.sin(th)
        B(a, 'DarkStone', (x, y, (zlo + zhi) / 2), (1.2, 1.2, zhi - zlo), 0.1, th)
        B(a, 'Stone', (x, y, zhi + 0.25), (1.7, 1.7, 0.5), 0.1, th)


def buttress(a, th):
    ca, sa = math.cos(th), math.sin(th)
    for z0, z1, u1, wd in ((6, 22, 17.6, 2.6), (22, 34, 16.8, 2.2), (34, 50, 16.1, 1.8)):
        u0 = 14.3
        uc = (u0 + u1) / 2
        B(a, 'Stone', (uc * ca, uc * sa, (z0 + z1) / 2), (u1 - u0, wd, z1 - z0), 0.15, th)
        u2 = u1 + 0.3
        uc2 = (u0 + u2) / 2
        B(a, 'Stone', (uc2 * ca, uc2 * sa, z1 - 0.3), (u2 - u0, wd + 0.4, 0.6), 0.12, th)


def statue(a, cx, cy, z0):
    def p(x, y, z):
        return (cx + x, cy + y, z0 + z)

    B(a, 'Marble', p(0, 0, 0.3), (3.6, 3.6, 0.6), 0.15)
    B(a, 'Marble', p(0, 0, 1.3), (2.7, 2.7, 1.4), 0.12)
    B(a, 'Gold', p(0, 0, 1.4), (2.85, 2.85, 0.22), 0.05)
    B(a, 'Marble', p(0, 0, 2.25), (3.2, 3.2, 0.5), 0.12)
    geo.lathe(a, 'Marble', p(0, 0, 2.5), [(1.3, 0), (1.35, 0.25), (1.05, 1.6), (0.9, 3.0), (1.0, 4.2), (0.85, 4.7)], 12)
    ICO(a, 'Marble', p(0, 0, 7.15), 0.9, 2, (1.25, 0.85, 0.5))
    ICO(a, 'Marble', p(0, 0.25, 8.4), 0.85, 2, (1.0, 1.0, 1.05))  # hood
    ICO(a, 'Marble', p(0, -0.2, 8.1), 0.55, 2)  # face
    for sx in (-1, 1):
        B(a, 'Marble', p(sx * 0.95, -0.55, 6.3), (0.55, 0.55, 1.8), 0.1, 0, -0.7)
    B(a, 'Marble', p(0, -1.2, 5.7), (1.7, 0.45, 1.9), 0.08, 0, 0.25)
    B(a, 'Gold', p(-0.88, -1.2, 5.7), (0.14, 0.5, 1.95), 0.04, 0, 0.25)


# ------------------------------------------------------------------ terrace plinth (z -2..6, 36x36, top z=6)
B(BASE, 'DarkStone', (0, 0, 2), (33, 33, 8), 0)
geo.sweep(BASE, 'DarkStone', [(16.5, -16.5, 0), (16.5, 16.5, 0), (-16.5, 16.5, 0), (-16.5, -16.5, 0)],
          [(-1, -2), (1.5, -2), (1.5, 1.0), (1.0, 1.5), (1.0, 4.0), (-1, 4.0)], True)
geo.sweep(BASE, 'Stone', [(16.5, -16.5, 0), (16.5, 16.5, 0), (-16.5, 16.5, 0), (-16.5, -16.5, 0)],
          [(-0.5, 4.0), (1.1, 4.0), (1.1, 4.4), (1.5, 4.8), (1.5, 5.6), (1.2, 6.0), (0, 6.0), (0, 5.0), (-0.5, 5.0)], True)
for side in range(4):  # Cobble wall panels (skip the stair-side panels at the front)
    rz = side * PI / 2
    for t in (-12, -4, 4, 12):
        if side == 3 and abs(t) < 6:
            continue
        c = R3(rz) @ Vector((t, -17.6, 2.75))
        B(BASE, 'Cobble', c, (5.6, 0.5, 2.0), 0.1, rz)
for sx in (-1, 1):
    for sy in (-1, 1):
        x, y = sx * 16.1, sy * 16.1
        B(BASE, 'DarkStone', (x, y, 3.6), (3.8, 3.8, 11.2), 0.3)  # buttress-like corner pier
        B(BASE, 'Stone', (x, y, 7.6), (4.4, 4.4, 0.6), 0.12)
        B(BASE, 'Stone', (x, y, 9.5), (4.4, 4.4, 0.7), 0.12)
        B(BASE, 'Gold', (x, y, 10.1), (4.0, 4.0, 0.3), 0.05)
        CY(BASE, 'RoofBlue', (x, y, 10.25), 2.1, 0.05, 4.6, 8, PI / 8)
geo.sweep(BASE, 'Stone', [(16.9, -14.5, 0), (16.9, 16.9, 0), (-16.9, 16.9, 0), (-16.9, -14.5, 0)],
          [(-0.5, 6), (0.5, 6), (0.5, 7.1), (0.8, 7.1), (0.8, 7.5), (-0.8, 7.5), (-0.8, 7.1), (-0.5, 7.1)], False)

# ------------------------------------------------------------------ stairs (6 steps, 14 wide) + cheek walls + gold-capped posts
for i in range(1, 7):
    top = 6 - i
    B(BASE, 'Stone', (0, -(17 + 2 * i), (top - 1) / 2), (14, 2.0, top + 1), 0.1)
for sx in (-1, 1):
    geo.prism(BASE, 'Stone', (sx * 7.8, 0, 0), [(-18, -1), (-30.5, -1), (-30.5, 1.8), (-18, 8.0)], 1.6, PI / 2)
    B(BASE, 'Stone', (sx * 7.8, -29.6, 1.5), (1.9, 1.9, 5.0), 0.12)
    B(BASE, 'Gold', (sx * 7.8, -29.6, 4.15), (2.2, 2.2, 0.7), 0.1)
    ICO(BASE, 'Gold', (sx * 7.8, -29.6, 5.05), 0.6, 2)

# ------------------------------------------------------------------ door portal on tier 1 -Y face (sealed: Timber + Iron)
geo.door(BASE, (0, -15, 6), 6, 10, rz=PI)
arc = [(5 * math.cos(PI * i / 10), 16 + 5 * math.sin(PI * i / 10)) for i in range(11)]
geo.prism(BASE, 'DarkStone', (0, -15.0, 0), [(-5, 6), (5, 6)] + arc, 0.2)
geo.arch(BASE, 'Stone', (0, -15.2, 16), 10, 5, 1.0, 1.0, voussoirs=11)
for sx in (-1, 1):
    B(BASE, 'Stone', (sx * 5.5, -15.3, 11), (1.0, 1.2, 10), 0.1)
    B(BASE, 'Stone', (sx * 5.5, -15.3, 6.4), (1.5, 1.6, 0.8), 0.1)
    B(BASE, 'Stone', (sx * 5.5, -15.3, 15.8), (1.5, 1.5, 0.5), 0.1)
# gold open-book emblem on the tympanum
B(BASE, 'Gold', (0, -15.3, 18.5), (4.2, 0.28, 1.9), 0.06)
B(BASE, 'Gold', (0, -15.45, 18.5), (0.3, 0.3, 1.9), 0.05)
for sx in (-1, 1):
    B(BASE, 'Paper', (sx * 0.95, -15.5, 18.5), (1.6, 0.16, 1.5), 0.04, sx * 0.12)

# ------------------------------------------------------------------ tier 1 (apothem 15, z 6..56)
A1, T1 = 15.0, 56.0
wall(T1A, 'Cobble', A1, 6, T1)
ring(T1A, 'Stone', A1, [(-0.5, 6), (0.8, 6), (0.8, 6.9), (0.4, 7.5), (0.4, 8.2), (-0.5, 8.2)])
for f in range(N):
    if f != 12:
        win(T1A, A1, f, 12, 3.0, 12, 0.7)
    win(T1A, A1, f, 41, 2.6, 8.2, 0.65)
ring(T1A, 'Stone', A1, [(-0.5, 26), (1.2, 26), (1.2, 27), (1.6, 27.4), (1.6, 28.2), (-0.5, 28.2)])
ring(T1A, 'Stone', A1, [(-0.5, 37.6), (1.4, 37.6), (1.4, 38.2), (1.0, 38.6), (1.0, 39.4), (-0.5, 39.4)])
ring(T1A, 'Gold', A1, [(1.38, 38.0), (1.55, 38.0), (1.55, 38.5), (1.38, 38.5)])
cols = ("Timber", "ClothBlue", "DarkStone", "Timber", "ClothBlue")
for f in range(N):  # giant book-spine reliefs
    for k, t in enumerate((-1.55, 0.0, 1.55)):
        h = rng.uniform(6.6, 8.6)
        dep = rng.uniform(0.7, 1.1)
        s = cols[(f * 3 + k) % len(cols)]
        rz = f * PI / 8
        q = fpos(A1 + dep / 2 - 0.05, f, t, 28.2 + h / 2)
        B(T1A, s, q, (dep, 1.12, h), 0.08, rz)
        q2 = fpos(A1 + dep / 2 + 0.03, f, t, 28.2 + h * 0.78)
        B(T1A, 'Gold', q2, (dep + 0.1, 1.2, 0.55), 0.03, rz)
        q3 = fpos(A1 + dep / 2 - 0.05, f, t, 28.2 + h + 0.12)
        B(T1A, 'Paper', q3, (dep - 0.12, 1.0, 0.24), 0.03, rz)
tier_top(T1A, A1, T1, 2.7)
for th in (-11.25, -168.75, 33.75, 146.25, 78.75, 101.25):
    buttress(T1A, math.radians(th))
statue(BASE, -9, -15, 6)
statue(BASE, 9, -15, 6)

# ------------------------------------------------------------------ tier 2 (apothem 12.5, z 56..101)
A2, T2 = 12.5, 101.0
wall(T2A, 'Cobble', A2, T1, T2)
ring(T2A, 'Stone', A2, [(-0.5, T1), (0.8, T1), (0.8, T1 + 0.9), (0.4, T1 + 1.5), (0.4, T1 + 2.2), (-0.5, T1 + 2.2)])
pilasters(T2A, A2, T1 + 2.2, T2 - 6.0)
for f in range(N):
    win(T2A, A2, f, 62, 2.2, 11, 0.6)
    win(T2A, A2, f, 87.4, 2.0, 6.5, 0.55)
stacked_band(T2A, A2, 77.8)
tier_top(T2A, A2, T2, 2.7)

# ------------------------------------------------------------------ tier 3 (apothem 10, z 101..139)
A3, T3 = 10.0, 139.0
wall(T3A, 'Cobble', A3, T2, T3)
ring(T3A, 'Stone', A3, [(-0.5, T2), (0.8, T2), (0.8, T2 + 0.9), (0.4, T2 + 1.5), (0.4, T2 + 2.2), (-0.5, T2 + 2.2)])
pilasters(T3A, A3, T2 + 2.2, T3 - 6.0)
for f in range(N):
    win(T3A, A3, f, 106, 1.7, 16, 0.5)
stacked_band(T3A, A3, 124.6)
tier_top(T3A, A3, T3, 3.3)

# ------------------------------------------------------------------ spire: four stepped drums with flared blue courses, gold finial
RD = [6.0, 4.0, 2.1, 0.7]
RE = [7.0, 5.0, 3.0, 1.25]
for k in range(4):
    z0 = T3 + 9 * k
    wall(TOP, 'Stone', RD[k], z0, z0 + 3.2)
    ring(TOP, 'Stone', RD[k], [(-0.3, z0), (0.5, z0), (0.5, z0 + 0.6), (-0.3, z0 + 0.6)]) if k < 3 else None
    ring(TOP, 'Gold', RD[k], [(-0.3, z0 + 2.4), (0.35, z0 + 2.4), (0.35, z0 + 3.2), (-0.3, z0 + 3.2)]) if k < 3 else None
    if k == 0:
        for f in range(0, N, 2):
            win(TOP, RD[0], f, z0 + 0.8, 1.0, 1.9, 0.3)
    rt = RD[k + 1] * C + 0.2 if k < 3 else 0.15
    n = 5
    za, zb = z0 + 3.2, z0 + 9.0
    for i in range(n):
        ra = RE[k] + (rt - RE[k]) * i / n
        rb = RE[k] + (rt - RE[k]) * (i + 1) / n
        geo.lathe(TOP, 'RoofBlue', (0, 0, 0), [(ra + 0.3, za + (zb - za) * i / n), (rb + 0.05, za + (zb - za) * (i + 1) / n)], N)
ICO(TOP, 'Gold', (0, 0, T3 + 36.4), 0.9, 2)
CY(TOP, 'Gold', (0, 0, T3 + 36.9), 0.4, 0.04, 4.0, 8)

# ------------------------------------------------------------------ finish, check, export, report
objs = []
for a in (BASE, T1A, T2A, T3A, TOP):
    objs += a.finish()
fails = check(objs)
export_glb(objs, "aev_booktower.glb")
print("MESHES (name, tris, GLB bbox centre)")
cent = {}
for o in objs:
    vs = [o.matrix_world @ v.co for v in o.data.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    m = (mn + mx) / 2
    g = (round(m.x, 3), round(m.z, 3), round(-m.y, 3))
    cent[o.name] = g
    print(f"  {o.name}: tris={sum(len(p.vertices) - 2 for p in o.data.polygons)} centre=({g[0]}, {g[1]}, {g[2]}) z=[{mn.z:.2f},{mx.z:.2f}]")
door_y = min((v.co.y for o in objs for v in o.data.vertices if abs(v.co.x) <= 4 and 6 <= v.co.z <= 18), default=0)
lect = min(((v.co - Vector((12, -15, 7.75))).length for o in objs for v in o.data.vertices))
print(f"CLEARANCE door zone min y = {door_y:.3f} (must be >= -16); nearest vertex to lectern point (12,-15,7.75) = {lect:.2f}")
ref = "BookTower_Stone"
g = cent[ref]
orig = ", ".join(f"{n} = {{ 0, 0 }}" for n in ("BookTower", "BookTowerTier1", "BookTowerTier2", "BookTowerTier3", "BookTowerSpire"))
print(f'AevBookTowerKit = {{ ref = "{ref}", centre = Vector3.new({g[0]}, {g[1]}, {g[2]}), origins = {{ {orig} }} }}')

bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, -0.02))
bpy.context.object.data.materials.append(material("Grass"))
render("aev_booktower_front.png", target=(0, 0, 88), distance=240, elev_deg=6, azim_deg=0, size=(1000, 1500))
render("aev_booktower_upper.png", target=(0, 0, 112), distance=120, elev_deg=14, azim_deg=25)
render("aev_booktower_statue.png", target=(9, -15, 11), distance=24, elev_deg=12, azim_deg=-25, size=(900, 900))
render("aev_booktower_close.png", target=(0, -20, 14), distance=75, elev_deg=16, azim_deg=32)
render("aev_booktower_back.png", target=(0, 0, 88), distance=240, elev_deg=6, azim_deg=180, size=(1000, 1500))
sys.exit(1 if fails else 0)

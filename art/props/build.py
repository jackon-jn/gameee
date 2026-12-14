"""PROPS kit: street furniture, fountain, bell frame, statue, ruins, rune stone (Gameeee). Run:
blender -b --python art/props/build.py  ->  art/export/props.glb + art/renders/props_*.png"""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

rnd = random.Random(11)
I4 = Matrix.Identity(4)


def D(x): return math.radians(x)
def tl(m=2.0): return D(rnd.uniform(-m, m))
def vr(s, f=0.07): return s * (1 + rnd.uniform(-f, f))
def R(rx=0, ry=0, rz=0):
    return Matrix.Rotation(D(rz), 4, 'Z') @ Matrix.Rotation(D(ry), 4, 'Y') @ Matrix.Rotation(D(rx), 4, 'X')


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


def lathe(a, sfx, prof, segs=16, c=(0, 0, 0), rot=None, closed=False, flute=(8, 0.12), post=None):
    """Revolve (r, z[, flute]) points about Z. Profile goes up on the outside (outward normals)."""
    bm = a.bm(sfx)
    rings = []
    for p in prof:
        r, z = p[0], p[1]
        if r < 1e-4:
            rings.append(bm.verts.new((0, 0, z)))
            continue
        ring = []
        for k in range(segs):
            th = 2 * math.pi * k / segs
            f = 1 - flute[1] * (0.5 + 0.5 * math.cos(flute[0] * th)) if (len(p) > 2 and p[2]) else 1
            ring.append(bm.verts.new((r * f * math.cos(th), r * f * math.sin(th), z)))
        rings.append(ring)
    if post:
        post(rings)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for i, j in pairs:
        for k in range(segs):
            k2 = (k + 1) % segs
            if isinstance(i, list) and isinstance(j, list):
                bm.faces.new((i[k], i[k2], j[k2], j[k]))
            elif isinstance(j, list):
                bm.faces.new((i, j[k2], j[k]))
            elif isinstance(i, list):
                bm.faces.new((i[k], i[k2], j))
    a._transform_new(bm, c, rot if rot is not None else I4)


def beam(a, sfx, p1, p2, r1, r2=None, segs=8):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    q = Vector((0, 0, 1)).rotation_difference(d)
    m = Matrix.Translation(p1 + d / 2) @ q.to_matrix().to_4x4()
    bm = a.bm(sfx)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2 or r1, depth=d.length, matrix=m)
    a._transform_new(bm, (0, 0, 0), I4)


def prism(a, sfx, pts, y0, y1, bevel=0.2, c=(0, 0, 0), rot=None):
    """Polygon in the XZ plane extruded from y0 to y1, bevelled."""
    bm = a.bm(sfx)
    before = set(bm.verts)
    vs = [bm.verts.new((x, y0, z)) for x, z in pts]
    f = bm.faces.new(vs)
    ex = bmesh.ops.extrude_face_region(bm, geom=[f])
    nv = [e for e in ex["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, y1 - y0, 0), verts=nv)
    new = [v for v in bm.verts if v not in before]
    faces = list({f2 for v in new for f2 in v.link_faces})
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    if bevel > 0:
        edges = list({e for v in new for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect='EDGES', profile=0.5, clamp_overlap=True)
    a._transform_new(bm, c, rot if rot is not None else I4)


def book(a, sfx, c=(0, 0, 0), w=2.4, d=1.7, t=0.3, rot=None):
    """Open book lying flat (pages in a shallow V, cover and spine below)."""
    with Grp(a, c, rot):
        a.box(sfx, (0, 0, 0.1), (w + 0.2, d + 0.2, 0.2), bevel=0.06)
        for s in (-1, 1):
            a.box(sfx, (s * w / 4, 0, 0.2 + t / 2), (w / 2 - 0.04, d, t), bevel=0.07, ry=-D(13) * s)


def moss(a, c, r, seed=0, h=0.3):
    a.ico("Moss", c, r, subdiv=1, scale=(1, 1, h), jitter=0.25, seed=seed)


def lantern(a, c, zb, s=1.0, rz=0):
    """Iron frame + Glow panes, unit height 3, scaled by s."""
    with Grp(a, (c[0], c[1], zb), R(rz=rz) @ Matrix.Scale(s, 4)):
        a.box("Iron", (0, 0, 0.15), (1.9, 1.9, 0.3), bevel=0.1)
        for sx in (-1, 1):
            for sy in (-1, 1):
                beam(a, "Iron", (sx * 0.78, sy * 0.78, 0.25), (sx * 0.78, sy * 0.78, 2.25), 0.1, segs=6)
        a.box("Glow", (0, 0, 1.25), (1.4, 1.4, 1.9), bevel=0.12)
        a.box("Iron", (0, 0, 2.22), (1.95, 1.95, 0.2), bevel=0.08)
        a.cyl("Iron", (0, 0, 2.3), 1.35, 0.3, 0.6, segs=4, rz=D(45))
        a.box("Iron", (0, 0, 2.95), (0.45, 0.45, 0.25), bevel=0.06)


def scroll(a, sfx, pts, mp, r=0.2):
    vs = [mp(p) for p in pts]
    for p, q in zip(vs, vs[1:]):
        beam(a, sfx, p, q, r, segs=6)
    a.ico(sfx, vs[-1], r * 1.8, subdiv=1)


def spiral(cx, cz, r0, r1, a0, a1, n=10):
    return [(cx + (r0 + (r1 - r0) * t) * math.cos(D(a0 + (a1 - a0) * t)), cz + (r0 + (r1 - r0) * t) * math.sin(D(a0 + (a1 - a0) * t)))
            for t in [i / n for i in range(n + 1)]]


def gable(a, sfx, cx, ridge_z, eave_z, half, length, th=0.45, y=0.0):
    """Two sloped slabs meeting at a ridge along Y."""
    ang = math.atan2(ridge_z - eave_z, half)
    L = math.hypot(half, ridge_z - eave_z) + 0.5
    for s in (-1, 1):
        a.box(sfx, (cx + s * half / 2, y, (ridge_z + eave_z) / 2 + 0.12), (L, length, th), bevel=0.14, ry=s * ang)
    a.box(sfx, (cx, y, ridge_z + 0.15), (1.0, length + 0.1, 0.5), bevel=0.15)


# ---------------------------------------------------------------- assets
def lamppost(a):
    prof = [(0, 0), (1.9, 0), (2.2, .3), (2.2, .9), (1.5, 1.3), (1.5, 1.7), (.9, 2.3), (.6, 2.9), (.6, 5), (.85, 5.15), (.85, 5.5),
            (.6, 5.65), (.6, 9.4), (.9, 9.6), (.9, 10.0), (.6, 10.2), (.6, 10.9), (.85, 11.05), (.4, 11.3), (.15, 12), (0, 12)]
    lathe(a, "Iron", prof, segs=12)
    mp = lambda p: Vector((p[0], 0, p[1]))
    scroll(a, "Iron", [(0.4, 10.0), (1.3, 10.75), (2.6, 10.8), (3.4, 10.45)], mp, 0.22)
    scroll(a, "Iron", spiral(1.5, 9.45, 1.35, 0.4, 195, 560), mp, 0.2)
    beam(a, "Iron", (3.4, 0, 10.4), (3.4, 0, 10.2), 0.12, segs=6)
    lantern(a, (3.4, 0), 7.35, 0.95)


def lantern_hang(a):
    a.box("Iron", (0, 0.15, 2.0), (1.1, 0.3, 2.0), bevel=0.1)
    a.box("Iron", (0, 0.15, 1.1), (1.5, 0.35, 0.3), bevel=0.08)
    mp = lambda p: Vector((0, -p[0] + 0.3, p[1]))
    scroll(a, "Iron", [(0, 2.35), (0.7, 2.75), (1.6, 2.75), (2.0, 2.5)], mp, 0.15)
    beam(a, "Iron", (0, -1.7, 2.05), (0, -1.7, 2.55), 0.1, segs=6)
    scroll(a, "Iron", spiral(0.9, 1.7, 0.95, 0.25, 200, 560, 9), mp, 0.13)
    lantern(a, (0, -1.7), 0.05, 0.68)


def wy(x, z, A=0.5):
    return A * math.sin(z * 0.65 + x * 0.4) * min(1.0, (10 - z) / 2.5)


def cloth(a, sfx, w, h, zb, th=0.3, nx=8, nz=14):
    bm = a.bm(sfx)
    hw = w / 2
    F, B = [], []
    for i in range(nx + 1):
        x = -hw + w * i / nx
        fr, bk = [], []
        for j in range(nz + 1):
            z = zb(x) + (h - zb(x)) * j / nz
            y = wy(x, z)
            fr.append(bm.verts.new((x, y - th / 2, z)))
            bk.append(bm.verts.new((x, y + th / 2, z)))
        F.append(fr)
        B.append(bk)
    for i in range(nx):
        for j in range(nz):
            bm.faces.new((F[i][j], F[i + 1][j], F[i + 1][j + 1], F[i][j + 1]))
            bm.faces.new((B[i][j], B[i][j + 1], B[i + 1][j + 1], B[i + 1][j]))
        bm.faces.new((F[i][0], B[i][0], B[i + 1][0], F[i + 1][0]))
        bm.faces.new((F[i][nz], F[i + 1][nz], B[i + 1][nz], B[i][nz]))
    for j in range(nz):
        bm.faces.new((F[0][j], F[0][j + 1], B[0][j + 1], B[0][j]))
        bm.faces.new((F[nx][j], B[nx][j], B[nx][j + 1], F[nx][j + 1]))
    a._transform_new(bm, (0, 0, 0), I4)


def banner(a, sfx, swallow):
    zb = (lambda x: 2.4 * (1 - abs(x) / 1.5)) if swallow else (lambda x: 2.6 * abs(x) / 1.5)
    cloth(a, sfx, 3.0, 9.8, zb)
    a.box(sfx, (0, 0, 9.85), (3.2, 0.7, 0.9), bevel=0.2)
    beam(a, "Timber", (-2.4, 0, 10.45), (2.4, 0, 10.45), 0.28, segs=8)
    for s in (-1, 1):
        a.ico("Gold", (s * 2.6, 0, 10.45), 0.5, subdiv=1)
        beam(a, "Timber", (s * 2.0, 0.0, 10.45), (s * 2.0, 1.4, 10.45), 0.16, segs=6)
    book(a, "Gold", (0, wy(0, 6.2) - 0.45, 6.3), w=2.3, d=1.7, t=0.3, rot=R(rx=90))


def awning(a):
    n = 10
    slope = math.atan2(2.5, 5)
    L = math.hypot(5, 2.5)
    for i in range(n):
        x = -5 + 0.5 + i
        s = "Cloth" if i % 2 == 0 else "Plaster"
        a.box(s, (x, 0, 9.25), (0.98, L, 0.3), bevel=0.08, rx=slope)
        a.box(s, (x, -2.55, 7.8), (0.98, 0.28, 0.9), bevel=0.07)
        a.cyl(s, (x, -2.55 - 0.14, 7.35), 0.49, 0.49, 0.28, segs=10, rx=D(-90))
    for sx in (-1, 1):
        a.box("Wood", (sx * 4.7, -2.4, 3.6), (0.6, 0.6, 7.2), bevel=0.15)
        beam(a, "Wood", (sx * 4.7, -2.4, 6.2), (sx * 4.7, 2.5, 9.0), 0.28, segs=6)
        a.box("Wood", (sx * 4.7, 2.55, 9.5), (0.6, 0.6, 2.0), bevel=0.12)
    a.box("Wood", (0, 2.7, 8.6), (10.0, 0.5, 0.5), bevel=0.12)
    a.box("Wood", (0, -2.5, 8.4), (10.2, 0.5, 0.45), bevel=0.12)


def fountain(a):
    lathe(a, "Stone", [(0, 0), (8.4, 0), (9, .5), (9, 2.3), (8.7, 2.7), (7.7, 2.7), (7.4, 2.3), (7.4, 1.3), (0, 1.3)], segs=28)
    lathe(a, "Water", [(0, 1.8), (7.3, 1.8), (7.45, 1.95), (7.3, 2.1), (0, 2.1)], segs=28)
    lathe(a, "Stone", [(0, 1.2), (2.4, 1.2), (2.4, 1.6), (1.6, 2.0), (1.3, 2.4), (1.3, 3.6), (1.7, 3.9), (1.7, 4.3), (1.3, 4.6), (1.3, 5.2),
                       (3.4, 5.4), (4.8, 5.9), (5.0, 6.2), (5.0, 7.4), (4.7, 7.8), (3.9, 7.8), (3.65, 7.4), (3.65, 6.7), (0, 6.7)], segs=20)
    lathe(a, "Water", [(0, 6.9), (3.6, 6.9), (3.75, 7.0), (3.6, 7.1), (0, 7.1)], segs=20)
    lathe(a, "Gold", [(0, 6.6), (.9, 6.6), (.9, 7.0), (.5, 7.3), (.5, 9.2), (1.1, 9.6), (1.1, 9.9), (0.6, 10.0), (0, 10.0)], segs=10)
    book(a, "Gold", (0, 0, 10.0), w=4.4, d=3.2, t=0.5, rot=R(rx=-18))
    for i in range(8):  # rim studs
        th = D(45 * i + 10)
        a.box("Stone", (8.2 * math.cos(th), 8.2 * math.sin(th), 2.9), (1.3, 1.0, 0.7), bevel=0.2, rz=th + tl(3))


def bellframe(a):
    for sx in (-1, 1):
        a.box("Timber", (sx * 3.4, 0, 6.0), (1.1, 1.1, 12.0), bevel=0.25, rx=tl(1), ry=tl(1))
        a.box("Timber", (sx * 3.4, 0, 0.5), (1.5, 6.4, 1.0), bevel=0.25)
        for sy in (-1, 1):
            beam(a, "Timber", (sx * 3.4, sy * 2.4, 0.8), (sx * 3.4, sy * 0.2, 5.6), 0.34, segs=6)
        beam(a, "Timber", (sx * 3.4, 0, 6.2), (sx * 1.6, 0, 10.2), 0.3, segs=6)
    for z in (6.2, 10.2):
        a.box("Timber", (0, 0, z), (7.2, 1.0, 0.9), bevel=0.22)
    a.box("Timber", (0, 0, 11.8), (8.4, 1.4, 0.8), bevel=0.2)
    gable(a, "Roof", 0, 14.2, 12.2, 4.6, 7.2)
    a.box("Timber", (0, 0, 9.5), (2.8, 0.8, 0.7), bevel=0.15)
    lathe(a, "Gold", [(0, 5.4), (1.9, 5.4), (2.1, 5.45), (2.1, 5.8), (1.6, 6.5), (1.25, 7.7), (1.0, 8.7), (0.8, 9.1), (0, 9.2)], segs=16)
    a.ico("Iron", (0, 0, 5.1), 0.45, subdiv=1)


def statue(a):
    a.box("DarkStone", (0, 0, 0.6), (10.4, 10.4, 1.2), bevel=0.35, rz=tl(1))
    a.box("DarkStone", (0, 0, 1.9), (8.4, 8.4, 1.4), bevel=0.3, rz=tl(1))
    a.box("DarkStone", (0, 0, 3.2), (6.4, 6.4, 1.3), bevel=0.3)
    a.box("DarkStone", (0, 0, 4.2), (7.0, 7.0, 0.7), bevel=0.2)
    top = 4.55
    lathe(a, "Stone", [(0, top), (2.9, top), (3.0, top + .5), (2.6, top + 2.4), (2.2, top + 4.4), (2.1, top + 6.0), (2.3, top + 6.8), (0, top + 6.8)], segs=16, rot=R(rz=11))
    a.box("Stone", (0, 0.1, top + 7.3), (5.6, 2.8, 1.8), bevel=0.75, rz=tl(1))  # shoulders
    lathe(a, "Stone", [(1.5, top + 7.9), (2.1, top + 7.8), (2.1, top + 8.3), (1.7, top + 8.6)], segs=14, closed=True)  # cowl collar
    lathe(a, "Stone", [(0, top + 8.0), (1.75, top + 8.0), (1.7, top + 8.8), (1.45, top + 9.6), (1.0, top + 10.4), (0.45, top + 11.2), (0, top + 11.8)],
          segs=14, c=(0, 0.1, 0), rot=R(rz=8))
    a.ico("Stone", (0, 0.9, top + 9.2), 1.35, subdiv=1, scale=(1, 0.9, 1.15))  # hood drape at the back
    a.ico("DarkStone", (0, -1.25, top + 9.1), 0.95, subdiv=1, scale=(0.95, 0.55, 1.2))  # shadow inside the hood
    for s in (-1, 1):  # sleeves down to the book
        beam(a, "Stone", (s * 2.6, 0, top + 7.3), (s * 1.5, -2.5, top + 5.3), 0.95, 0.8, segs=8)
        a.ico("Stone", (s * 1.45, -2.6, top + 5.2), 0.85, subdiv=1)
    book(a, "Stone", (0, -3.0, top + 4.9), w=4.4, d=3.0, t=0.5, rot=R(rx=62))
    moss(a, (3.0, -4.4, 1.2), 1.4, 3)
    moss(a, (-3.2, 3.5, 3.9), 1.2, 4)


def cart(a):
    a.box("Wood", (0, 0, 3.4), (5.0, 8.0, 0.4), bevel=0.12)
    for s in (-1, 1):
        a.box("Wood", (s * 2.6, 0, 4.4), (0.4, 8.0, 1.8), bevel=0.12)
        a.box("Wood", (s * 2.6, 0, 3.0), (0.5, 8.4, 0.4), bevel=0.1)
        for yy in (-3.9, 0, 3.9):
            a.box("Timber", (s * 2.6, yy, 4.0), (0.7, 0.5, 2.6), bevel=0.12)
        a.box("Wood", (0, s * 3.9, 4.4), (5.0, 0.4, 1.8), bevel=0.12)
        beam(a, "Wood", (s * 1.6, -3.5, 3.0), (s * 1.6, -9.5, 1.5), 0.3, segs=6)
    beam(a, "Iron", (-3.6, 0.5, 2.7), (3.6, 0.5, 2.7), 0.2, segs=8)
    a.box("Timber", (0, 0.5, 3.0), (4.2, 0.6, 0.5), bevel=0.1)
    for s in (-1, 1):
        with Grp(a, (s * 3.4, 0.5, 2.7), R(ry=90)):
            lathe(a, "Wood", [(2.0, -.3), (2.5, -.35), (2.7, -.2), (2.7, .2), (2.5, .35), (2.0, .3)], segs=16, closed=True)
            lathe(a, "Wood", [(0, -.5), (.8, -.5), (.8, .5), (0, .5)], segs=10)
            for k in range(6):
                aa = D(30 * k)
                a.box("Wood", (0, 0, 0), (5.0, 0.45, 0.4), bevel=0.08, rz=aa)
            lathe(a, "Iron", [(0.3, .5), (.9, .5), (.9, .75), (.3, .75)], segs=8, closed=True)


def barrel_r(z, h=3.6): return 1.4 + 0.42 * math.sin(math.pi * z / h)


def barrel(a, c, s=1.0, rz=0):
    h = 3.6
    with Grp(a, c, R(rz=rz) @ Matrix.Scale(s, 4)):
        zs = [0, .3, 1.0, 1.8, 2.6, 3.3, h]
        lathe(a, "Wood", [(0, 0)] + [(barrel_r(z) - (0.12 if z in (0, h) else 0), z) for z in zs] + [(barrel_r(h) - 0.35, h - .15), (0, h - .15)], segs=12)
        for z in (0.55, 1.2, 2.4, 3.05):
            r = barrel_r(z)
            lathe(a, "Iron", [(r - .1, z - .17), (r + .1, z - .17), (r + .1, z + .17), (r - .1, z + .17)], segs=12, closed=True)


def barrels(a):
    barrel(a, (-1.9, 0.4, 0), 1.0, 20)
    barrel(a, (1.9, 0, 0), 0.92, 70)
    barrel(a, (0.1, 3.2, 0), 1.05, 10)


def crate(a, c, s, rz=0):
    with Grp(a, c, R(rz=rz)):
        a.box("Wood", (0, 0, s / 2), (s, s, s), bevel=0.14)
        for sx in (-1, 1):
            for sy in (-1, 1):
                a.box("Timber", (sx * (s / 2 - 0.2), sy * (s / 2 - 0.2), s / 2), (0.6, 0.6, s + 0.08), bevel=0.1)
        beam(a, "Timber", (-s / 2 + .5, -s / 2 - 0.1, 0.7), (s / 2 - .5, -s / 2 - 0.1, s - 0.7), 0.2, segs=4)


def crates(a):
    crate(a, (-1.7, 0, 0), 3.2, 3)
    crate(a, (1.7, 0.1, 0), 3.2, -4)
    crate(a, (0.0, 0, 3.2), 3.0, 14)
    crate(a, (4.6, -2.0, 0), 2.4, 28)


def bench(a):
    for i in range(3):
        a.box("Wood", (0, -0.7 + i * 0.7, 2.6), (7.4 * (1 + rnd.uniform(-.01, .01)), 0.66, 0.4), bevel=0.1)
    for i in range(2):
        a.box("Wood", (0, 1.1, 4.0 + i * 0.95), (7.2, 0.35, 0.8), bevel=0.1, rx=D(-5))
    for s in (-1, 1):
        a.box("Timber", (s * 3.0, 0, 1.2), (0.6, 2.0, 2.5), bevel=0.14, ry=tl(1))
        a.box("Timber", (s * 3.0, 1.1, 3.9), (0.6, 0.6, 3.4), bevel=0.12, rx=D(-5))
        a.box("Timber", (s * 3.0, 0, 2.2), (0.9, 2.4, 0.4), bevel=0.1)
    a.box("Timber", (0, 0, 0.9), (6.0, 0.4, 0.4), bevel=0.1)


def well(a):
    for c in range(2):
        n = 8
        for k in range(n):
            th = 2 * math.pi * (k + 0.5 * c) / n
            a.box("Stone", (3.3 * math.cos(th), 3.3 * math.sin(th), 0.85 + c * 1.6), (vr(2.8, .04), vr(1.7, .08), 1.7 - .05 * c),
                  bevel=0.25, rz=th + math.pi / 2 + tl(2), rx=tl(1))
    lathe(a, "Water", [(0, 0.9), (2.5, 0.9), (2.6, 1.0), (0, 1.0)], segs=16)
    for s in (-1, 1):
        a.box("Timber", (s * 3.9, 0, 4.4), (0.8, 0.8, 8.8), bevel=0.2, rx=tl(1))
    beam(a, "Timber", (-3.9, 0, 5.4), (3.9, 0, 5.4), 0.38, segs=8)
    beam(a, "Iron", (3.9, 0, 5.4), (5.3, 0, 5.4), 0.14, segs=6)
    beam(a, "Iron", (5.3, 0, 5.4), (5.3, 0, 4.2), 0.14, segs=6)
    beam(a, "Timber", (0, 0, 5.2), (0, 0, 3.3), 0.09, segs=5)
    lathe(a, "Wood", [(0, 2.0), (.75, 2.0), (1.0, 3.2), (.85, 3.2), (.6, 2.3), (0, 2.3)], segs=10)
    lathe(a, "Iron", [(.82, 2.5), (1.05, 2.5), (1.05, 2.7), (.82, 2.7)], segs=10, closed=True)
    gable(a, "Roof", 0, 10.4, 8.6, 5.2, 4.8)
    a.box("Timber", (0, 0, 8.7), (9.6, 0.8, 0.5), bevel=0.14)
    moss(a, (3.0, -2.3, 2.0), 1.1, 5)
    moss(a, (-4.2, 1.5, 0.3), 1.1, 6)


def signpost(a):
    a.box("Timber", (0, 0, 4.7), (0.9, 0.9, 9.4), bevel=0.2, rx=tl(1))
    a.ico("Timber", (0, 0, 9.5), 0.65, subdiv=1)
    for i, (z, yaw, sg) in enumerate([(8.2, 0, 1), (6.4, 38, -1), (4.7, -30, 1)]):
        w = 5.4 + i * 0.4
        pts = [(-0.4 * sg, -0.7), (sg * (w - 1.1), -0.7), (sg * w, 0), (sg * (w - 1.1), 0.7), (-0.4 * sg, 0.7)]
        if sg < 0:
            pts = pts[::-1]
        with Grp(a, (0, 0, z), R(rz=yaw)):
            prism(a, "Wood", pts, -0.95, -0.55, bevel=0.1)
            a.box("Iron", (sg * 0.2, -1.0, 0), (0.3, 0.1, 0.3), bevel=0.03)
    for p in [(1.6, -0.9), (-1.4, 1.2), (0.6, 1.9)]:
        a.box("Stone", (p[0], p[1], 0.5), (vr(1.6), vr(1.4), 1.2), bevel=0.3, rz=tl(30))


def fence(a):
    for x in (-6, -2, 2, 6):
        a.box("Timber", (x, 0, 2.2), (0.9, 0.9, 4.4), bevel=0.2, ry=tl(1))
        a.cyl("Timber", (x, 0, 4.4), 0.55, 0.15, 0.4, segs=6)
    for z in (1.3, 3.0):
        a.box("Timber", (0, 0.05, z), (12.4, 0.45, 0.55), bevel=0.12, ry=tl(0.5))
    for i in range(12):
        x = -5.5 + i
        h = vr(3.9, .06)
        with Grp(a, (x, -0.65, 0), R(ry=math.degrees(tl(2)))):
            a.box("Wood", (0, 0, h / 2 + 0.3), (0.72, 0.36, h), bevel=0.08)
            a.cyl("Wood", (0, 0, h + 0.3), 0.5, 0.05, 0.55, segs=4, rz=D(45))


def brazier(a):
    for k in range(3):
        th = D(120 * k + 20)
        beam(a, "Iron", (2.5 * math.cos(th), 2.5 * math.sin(th), 0.0), (1.1 * math.cos(th), 1.1 * math.sin(th), 3.4), 0.24, segs=6)
        a.box("Iron", (2.5 * math.cos(th), 2.5 * math.sin(th), 0.15), (0.9, 0.9, 0.3), bevel=0.08, rz=th)
    lathe(a, "Iron", [(1.3, 1.6), (1.55, 1.6), (1.55, 1.95), (1.3, 1.95)], segs=12, closed=True)
    lathe(a, "Iron", [(0, 3.2), (1.0, 3.2), (2.0, 3.8), (2.7, 4.9), (3.0, 5.1), (3.0, 5.5), (2.6, 5.5), (2.4, 5.2), (1.6, 4.6), (0, 4.3)], segs=14)
    for p, r, sd in [((0, 0, 4.95), 1.7, 1), ((1.0, .6, 5.2), .9, 2), ((-.9, -.6, 5.25), .8, 3)]:
        a.ico("Glow", p, r, subdiv=1, scale=(1, 1, 0.45 if r > 1 else 0.7), jitter=0.2, seed=sd)


def telescope(a):
    for k in range(3):
        th = D(120 * k + 90)
        beam(a, "Wood", (2.8 * math.cos(th), 2.8 * math.sin(th), 0), (0.3 * math.cos(th), 0.3 * math.sin(th), 5.2), 0.28, 0.2, segs=6)
    a.box("Wood", (0, 0, 5.15), (1.5, 1.5, 0.4), bevel=0.12)
    a.box("Wood", (0, 0, 5.6), (0.9, 1.1, 0.8), bevel=0.15)
    prof = [(0, 0), (.5, 0), (.62, .15), (.62, .5), (.45, .65), (.45, 2.3), (.7, 2.45), (.7, 2.75), (.55, 2.9), (.55, 4.6), (.85, 4.75), (.85, 5.05),
            (.7, 5.2), (.7, 6.8), (.95, 6.95), (1.1, 7.4), (1.1, 8.0), (1.0, 8.1), (0, 8.1)]
    with Grp(a, (0, 0, 5.9), R(rx=58, rz=-50)):
        lathe(a, "Gold", prof, segs=12, c=(0, 0, -2.6))
    a.box("Gold", (0, 0.45, 5.9), (0.35, 0.5, 0.35), bevel=0.06)


def noticeboard(a):
    for s in (-1, 1):
        a.box("Timber", (s * 3.4, 0, 4.2), (0.8, 0.8, 8.4), bevel=0.2, rx=tl(1))
    a.box("Wood", (0, 0.1, 5.1), (6.0, 0.4, 4.4), bevel=0.12)
    for z in (2.85, 7.35):
        a.box("Timber", (0, -0.1, z), (7.0, 0.7, 0.55), bevel=0.14)
    for s in (-1, 1):
        a.box("Timber", (s * 3.0, -0.1, 5.1), (0.55, 0.7, 4.4), bevel=0.14)
    for x, z, w, h, r in [(-1.7, 5.6, 1.5, 1.9, 4), (0.1, 5.2, 1.4, 1.8, -6), (1.8, 5.8, 1.5, 1.7, 8), (-0.6, 3.9, 1.6, 1.0, -3), (1.4, 3.8, 1.2, 1.2, 10)]:
        a.box("Plaster", (x, -0.3, z), (w, 0.1, h), bevel=0.03, ry=D(r))
        a.box("Iron", (x, -0.38, z + h / 2 - 0.2), (0.2, 0.1, 0.2), bevel=0.03)
    gable(a, "Roof", 0, 10.6, 9.0, 4.3, 2.6)
    a.box("Timber", (0, 0, 8.7), (7.6, 1.6, 0.5), bevel=0.14)


def pillar_broken(a):
    a.box("Stone", (0, 0, 0.5), (5.8, 5.8, 1.0), bevel=0.3, rz=D(2))
    prof = [(0, 0.9), (2.7, 0.9), (2.9, 1.1), (2.9, 1.6), (2.45, 2.0), (2.05, 2.4, 1), (2.0, 3.5, 1), (2.05, 5, 1), (2.0, 6.5, 1), (2.0, 10, 1), (0, 10)]
    ph = rnd.uniform(0, 6)

    def post(rings):
        r = rings[-2]
        for k, v in enumerate(r):
            th = 2 * math.pi * k / len(r)
            v.co.z = 10 - (1.4 + 1.2 * math.sin(th + ph) + rnd.uniform(0, 0.35))
        rings[-1].co.z = 7.6
    lathe(a, "Stone", prof, segs=32, post=post)
    for p, s in [((3.6, -2.4, 0.6), 1.8), ((-3.4, 2.8, 0.5), 1.5), ((2.0, 4.0, 0.5), 1.2)]:
        a.box("Stone", p, (vr(s * 1.4), vr(s * 1.1), s), bevel=0.25, rz=tl(40), rx=tl(8))
    moss(a, (1.6, -1.8, 1.0), 1.2, 7)
    moss(a, (-2.0, 1.6, 1.0), 1.0, 8)
    moss(a, (0.2, -2.0, 7.9), 0.9, 9, 0.35)
    moss(a, (-2.2, -2.2, 0.5), 1.2, 10)


def column_fallen(a):
    prof = [(0, 0), (1.72, 0), (2.0, .25, 1), (2.0, 2.95, 1), (1.72, 3.2), (0, 3.2)]
    for i, (x, yaw, twist, pitch) in enumerate([(-6.0, -4, 10, 0), (-1.5, 6, 25, 2), (3.4, -12, 40, 4)]):
        with Grp(a, (x, 0.0, 2.0 - 0.1 * i), R(rz=yaw) @ R(ry=90 + pitch)):
            lathe(a, "Stone", prof, segs=24, rot=Matrix.Rotation(D(twist), 4, 'Z'))
        moss(a, (x + 1.6, 0.4, 3.9 - 0.1 * i), 0.9, 11 + i, 0.3)
    moss(a, (1.5, -1.8, 0.3), 1.3, 20)
    a.box("Stone", (7.8, 1.5, 0.7), (2.4, 1.8, 1.4), bevel=0.25, rz=D(20))
    a.box("Stone", (-8.8, -1.5, 0.6), (1.8, 2.0, 1.2), bevel=0.25, rz=D(-30), rx=D(8))


def vouss(a0, a1, ri=5.0, ro=7.0, cz=12.0):
    cs = lambda r, ang: (r * math.cos(D(ang)), cz + r * math.sin(D(ang)))
    return [cs(ri, a0), cs(ro, a0), cs(ro, a1), cs(ri, a1)]


def arch_ruin(a):
    def pier(xc, courses):
        z = 0
        for i, ch in enumerate(courses):
            wtot = 4.3 if i == 0 else 3.5
            split = rnd.uniform(0.35, 0.65) * wtot
            for (x0, x1) in [(-wtot / 2, -wtot / 2 + split), (-wtot / 2 + split, wtot / 2)]:
                a.box("Stone", (xc + (x0 + x1) / 2, 0, z + ch / 2), (x1 - x0 - 0.06, vr(4.0 if i else 4.6, .03), ch - 0.05), bevel=0.25, rz=tl(1), rx=tl(0.8))
            z += ch
        return z
    pier(-6.75, [1.6, 2.2, 2.0, 2.1, 2.0, 2.1])
    zt = pier(6.75, [1.6, 2.2, 2.0, 2.1])
    a.box("Stone", (6.2, 0, zt + 0.8), (1.9, 3.8, 1.7), bevel=0.25, rz=tl(2), ry=D(6))
    ang = [180, 157.5, 135, 112.5, 90, 67.5]
    for k in range(5):
        prism(a, "Stone", vouss(ang[k], ang[k + 1]), -2.0 + rnd.uniform(-.05, .05), 2.0, bevel=0.22)
    prism(a, "Stone", vouss(67.5, 55), -2.0, 2.0, bevel=0.22)
    for (px, py, yaw, tilt, k) in [(10.8, -3.4, 30, 20, 0), (12.5, 2.5, -40, -25, 1), (8.6, -4.6, 70, 10, 2)]:
        pts = vouss(40 - k * 20, 22 - k * 20)
        cx = sum(p[0] for p in pts) / 4
        cz = sum(p[1] for p in pts) / 4
        pts = [(p[0] - cx, p[1] - cz) for p in pts]
        prism(a, "Stone", pts, -2.0, 2.0, bevel=0.22, c=(px, py, 2.2), rot=R(rz=yaw, rx=tilt))
    a.box("Stone", (9.8, 3.4, 0.9), (2.6, 2.0, 1.8), bevel=0.25, rz=D(25), rx=D(6))
    for p, r in [((-2.6, 0, 18.5), 1.1), ((-6.9, -2.0, 12.3), 1.0), ((6.4, -0.6, 10.3), 0.9), ((-6.9, -2.2, 0.4), 1.4), ((6.7, -2.2, 0.4), 1.2), ((-4.2, 0, 17.6), 0.9)]:
        moss(a, p, r, int(abs(p[0] * 7)), 0.35)


def wall_ruin(a):
    def top(x): return 14.2 - (x + 10) * 0.33 + 1.4 * math.sin(x * 1.3)
    tops = []
    for c in range(7):
        z0 = c * 2.0
        win = 4.0 <= z0 < 10.0
        cuts = [-10.0]
        while cuts[-1] < 9.9:
            nx = cuts[-1] + rnd.uniform(2.3, 3.8) * (0.6 if (len(cuts) == 1 and c % 2) else 1)
            for edge in (-2.5, 2.5):
                if win and cuts[-1] < edge < nx:
                    nx = edge
            cuts.append(min(nx, 10.0))
        for x0, x1 in zip(cuts, cuts[1:]):
            cx = (x0 + x1) / 2
            if win and x0 >= -2.5 - 1e-3 and x1 <= 2.5 + 1e-3:
                continue
            if z0 + 1.0 > top(cx):
                continue
            ch = 1.95 if z0 + 2.0 < top(cx) else 1.2 + rnd.uniform(0, 0.7)
            a.box("Stone", (cx, 0, z0 + ch / 2), (x1 - x0 - 0.08, vr(4.0, .03), ch), bevel=0.25, rz=tl(1), rx=tl(0.8), ry=tl(0.8))
            if z0 + 3.0 > top(cx) and not (win and abs(cx) < 4):
                tops.append((cx, z0 + ch))
    a.box("Stone", (0, 0, 8.98), (5.5, 4.2, 1.95), bevel=0.25, rz=tl(0.6))  # lintel on the jambs
    a.box("Stone", (0, -0.1, 4.27), (5.8, 4.5, 0.55), bevel=0.2)  # sill
    for p, s in [((-6.0, -4.2, 0.9), 1.8), ((2.0, -4.8, 0.7), 1.5), ((7.5, -4.0, 0.6), 1.2), ((11.2, 1.0, 0.7), 1.4)]:
        a.box("Stone", p, (vr(s * 1.6), vr(s * 1.1), s), bevel=0.25, rz=tl(50), rx=tl(10))
    for cx, zt in rnd.sample(tops, min(5, len(tops))):
        moss(a, (cx, rnd.uniform(-1, 1), zt - 0.02), 1.1, int(abs(cx * 5)), 0.35)
    moss(a, (0, -2.3, 4.5), 1.0, 77, 0.35)
    for p, r in [((-9.0, -2.4, 0.4), 1.5), ((5.0, -2.4, 0.3), 1.4), ((-2.0, -2.4, 0.3), 1.2)]:
        moss(a, p, r, int(abs(p[0] * 5)), 0.35)


def rubble(a):
    for i in range(10):
        s = rnd.uniform(1.4, 3.2)
        sx, sy, sz = vr(s * 1.3, .2), vr(s, .2), vr(s * 0.8, .2)
        rx, ry = tl(14), tl(14)
        ang = 2 * math.pi * i / 10 + rnd.uniform(-.3, .3)
        rr = rnd.uniform(1, 7.5) if i > 1 else 0
        z = 0.5 * (sz * math.cos(rx) * math.cos(ry) + sx * abs(math.sin(ry)) + sy * abs(math.sin(rx))) - 0.1
        a.box("Stone", (rr * math.cos(ang), rr * math.sin(ang), z), (sx, sy, sz), bevel=0.3, rz=rnd.uniform(0, 3.14), rx=rx, ry=ry)
    for i in range(6):
        ang = rnd.uniform(0, 6.28)
        rr = rnd.uniform(2, 8.5)
        s = rnd.uniform(0.6, 1.2)
        a.box("Stone", (rr * math.cos(ang), rr * math.sin(ang), s * 0.4), (s * 1.3, s, s * 0.8), bevel=0.15, rz=rnd.uniform(0, 3.14), rx=tl(20), ry=tl(20))
    moss(a, (0.2, 0.2, 1.7), 1.6, 31, 0.35)
    moss(a, (-3.5, 2.5, 1.0), 1.0, 32, 0.35)
    moss(a, (3.8, -2.6, 1.0), 1.0, 33, 0.35)


def runestone(a):
    bm = a.bm("Rock")
    before = set(bm.verts)
    a.box("Rock", (0, 0, 5.0), (4.8, 3.4, 10.0), bevel=1.0, segments=2)
    for v in [v for v in bm.verts if v not in before]:
        t = 1 - 0.32 * (v.co.z / 10)
        v.co.x *= t
        v.co.y *= t
        n = noise.noise(v.co * 0.45 + Vector((3, 1, 2)))
        v.co.x += n * 0.35
        v.co.z += noise.noise(v.co * 0.5 + Vector((9, 4, 2))) * 0.25
        if v.co.y > -1.2:
            v.co.y += n * 0.2
        if v.co.z > 8.7:
            v.co.z -= (v.co.x * 0.18) + 0.1 * n
    for p, s in [((2.6, -1.5, 0.6), 1.6), ((-2.7, 1.2, 0.5), 1.4), ((0.8, 2.6, 0.5), 1.3)]:
        a.box("Rock", p, (vr(s * 1.5), vr(s * 1.2), s * 1.2), bevel=0.35, rz=tl(60), rx=tl(10))
    yf = -1.7 * (1 - 0.32 * 0.5) - 0.05
    with Grp(a, (0, yf, 5.6), R(rx=90)):
        lathe(a, "Rune", [(1.15, -.14), (1.4, -.14), (1.4, .16), (1.15, .16)], segs=14, closed=True)
    for p, q in [((0, 3.1), (0, 8.1)), ((-1.0, 4.3), (0.9, 6.7)), ((1.0, 4.3), (-0.9, 6.7))]:
        beam(a, "Rune", (p[0], yf, p[1]), (q[0], yf, q[1]), 0.18, segs=6)
    a.ico("Rune", (0, yf, 5.6), 0.4, subdiv=1, scale=(1, 0.5, 1))
    moss(a, (0.5, -0.3, 9.1), 0.9, 40, 0.4)
    moss(a, (-1.8, -1.6, 0.5), 1.2, 41, 0.4)


ASSETS = [lamppost, lantern_hang, None, None, awning, fountain,
          bellframe, statue, cart, barrels, crates, bench,
          well, signpost, fence, brazier, telescope, noticeboard,
          pillar_broken, column_fallen, arch_ruin, wall_ruin, rubble, runestone]
NAMES = ["LampPost_A", "Lantern_Hang_A", "Banner_A", "Banner_B", "Awning_A", "Fountain_A",
         "BellFrame_A", "Statue_A", "Cart_A", "Barrels_A", "Crates_A", "Bench_A",
         "Well_A", "Signpost_A", "Fence_A", "Brazier_A", "Telescope_A", "NoticeBoard_A",
         "Pillar_Broken_A", "Column_Fallen_A", "Arch_Ruin_A", "Wall_Ruin_A", "Rubble_A", "RuneStone_A"]
SP = 40


def main():
    reset()
    allobjs = []
    for i, (name, fn) in enumerate(zip(NAMES, ASSETS)):
        a = Asset(name, ((i % 6) * SP, (i // 6) * SP, 0))
        if name == "Banner_A":
            banner(a, "Cloth", True)
        elif name == "Banner_B":
            banner(a, "ClothBlue", False)
        else:
            fn(a)
        objs = a.finish()
        for o in objs:
            print(f"  {o.name}: tris={sum(len(p.vertices) - 2 for p in o.data.polygons)}")
        allobjs += objs
    check(allobjs)
    export_glb(allobjs, "props.glb")
    render("props_overview.png", target=(100, 60, 5), distance=330, elev_deg=52, azim_deg=0, lens=40, size=(1800, 1000))
    for i, name in enumerate(NAMES):
        mine = [o for o in allobjs if o.name.startswith(name + "_")]
        for o in allobjs:
            o.hide_render = o not in mine
        pts = [o.matrix_world @ Vector(c) for o in mine for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        dim = max((hi - lo).x, (hi - lo).y * 0.7, (hi - lo).z * 1.25)
        render(f"props_{name}.png", target=(lo + hi) / 2, distance=dim * 1.55 + 6, elev_deg=14, azim_deg=24, lens=40, size=(1000, 800))

main()

"""WILDS FEATURES kit: event beacon, ember vent, ore nodes, glyph stone, tree shrine, rock spire, vault + door,
bramble wall (Gameeee). Each replaces a greybox group in Workspace.Map.Wilds.Blockout. Run:
blender -b --python art/wilds_features/build.py  ->  art/export/wilds_features.glb + art/renders/wilds_features_*.png"""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *
from mathutils.bvhtree import BVHTree

rnd = random.Random(7)
I4 = Matrix.Identity(4)
SP = 40.0


def D(x): return math.radians(x)


def ensure(bm):
    if bm.verts.layers.int.get("done") is None:
        bm.verts.layers.int.new("done")


def _transform_new(self, bm, center, rot):
    # common.py's version re-creates the "done" layer when get() returns a falsy item; this one never does
    ensure(bm)
    lay = bm.verts.layers.int.get("done")
    fresh = [v for v in bm.verts if v[lay] == 0]
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(center)) @ rot, verts=fresh)
    for v in fresh:
        v[lay] = 1


Asset._transform_new = _transform_new


def mark(bm, verts):
    lay = bm.verts.layers.int.get("done")
    for v in verts:
        v[lay] = 1


def rbox(a, sfx, c, h, r=0.4, cuts=3, amp=0.0, seed=0, keepz=False, nfreq=0.4):
    """Rounded, subdivided box (half sizes h) with outward-only noise. Absolute local coords."""
    bm = a.bm(sfx)
    ensure(bm)
    lay = bm.verts.layers.int.get("done")
    res = bmesh.ops.create_cube(bm, size=2.0)
    edges = list({e for v in res["verts"] for e in v.link_edges})
    bmesh.ops.subdivide_edges(bm, edges=edges, cuts=cuts, use_grid_fill=True)
    mine = [v for v in bm.verts if v[lay] == 0]  # every earlier vert is marked done
    hv, off = Vector(h), Vector((seed * 7.31, seed * 3.17, seed * 5.71))
    r = min(r, min(h) * 0.9)
    for v in mine:
        P = Vector((v.co.x * hv.x, v.co.y * hv.y, v.co.z * hv.z))
        cc = Vector((max(-(hv.x - r), min(hv.x - r, P.x)), max(-(hv.y - r), min(hv.y - r, P.y)),
                     max(-(hv.z - r), min(hv.z - r, P.z))))
        d = P - cc
        if d.length > 1e-6:
            n = d.normalized()
            P = cc + n * r
        else:
            n = Vector((0, 0, 1))
        if amp:
            nz = noise.noise(P * nfreq + off)
            m = amp * max(0.0, min(1.0, 0.5 + 0.9 * nz))
            nn = Vector((n.x, n.y, 0)) if keepz else n
            P = P + nn * m
        v.co = P + Vector(c)
    mark(bm, mine)


def tube(a, sfx, pts, rad, sides=4):
    bm = a.bm(sfx)
    ensure(bm)
    pts = [Vector(p) for p in pts]
    rings, nrm = [], None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if nrm is None:
            ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            nrm = t.cross(ref)
        nrm = (nrm - nrm.dot(t) * t).normalized()
        b = t.cross(nrm)
        r = rad[i] if isinstance(rad, (list, tuple)) else rad
        rings.append([bm.verts.new(p + (nrm * math.cos(2 * math.pi * k / sides) + b * math.sin(2 * math.pi * k / sides)) * r)
                      for k in range(sides)])
    for i in range(len(rings) - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    mark(bm, [v for ring in rings for v in ring])


def torus(a, sfx, c, R, r, plane="xz", us=16, vs=6):
    bm = a.bm(sfx)
    ensure(bm)
    vv = []
    for i in range(us):
        row = []
        for j in range(vs):
            u, v = 2 * math.pi * i / us, 2 * math.pi * j / vs
            rr = R + r * math.cos(v)
            x, s, z = rr * math.cos(u), r * math.sin(v), rr * math.sin(u)
            row.append(bm.verts.new(Vector(c) + Vector((x, s, z))))
        vv.append(row)
    for i in range(us):
        for j in range(vs):
            bm.faces.new((vv[i][j], vv[(i + 1) % us][j], vv[(i + 1) % us][(j + 1) % vs], vv[i][(j + 1) % vs]))
    mark(bm, [v for row in vv for v in row])


def beam(a, sfx, p1, p2, r1, r2=None, segs=6):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    q = Vector((0, 0, 1)).rotation_difference(d)
    m = Matrix.Translation(p1 + d / 2) @ q.to_matrix().to_4x4()
    bm = a.bm(sfx)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2 or r1, depth=d.length, matrix=m)
    a._transform_new(bm, (0, 0, 0), I4)


def rz(v, deg):
    return Matrix.Rotation(D(deg), 3, 'Z') @ Vector(v)


def fixn(a):
    for bm in a.parts.values():
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


# ---------------------------------------------------------------- assets
def event_beacon(a):
    # origin = bottom of the column; column 4 x 60 x 4 occupies z 0..60
    rbox(a, "Basalt", (0, 0, 1.35), (5, 5, 1.65), r=0.7, cuts=5, amp=0.2, seed=1, keepz=True)
    rbox(a, "Basalt", (0, 0, 4.7), (3.6, 3.6, 1.8), r=0.6, cuts=4, amp=0.15, seed=2, keepz=True)
    tiers = [(6.2, 24.2, 2.75), (23.5, 42.2, 2.55), (41.5, 59.9, 2.4)]  # overlap 0.7 >= 2 * corner radius: no groove
    for i, (z0, z1, hw) in enumerate(tiers):
        rbox(a, "Basalt", (0, 0, (z0 + z1) / 2), (hw, hw, (z1 - z0) / 2), r=0.3, cuts=7, amp=0.15, seed=3 + i, keepz=True)
        # glowing seams: two per face, split into bursts with gaps
        for k in range(4):
            for t in (-0.95, 0.95):
                z = z0 + 2.0
                while z < z1 - 3.0:
                    L = rnd.uniform(3.5, 5.5)
                    L = min(L, z1 - 1.5 - z)
                    cx = Vector((hw + 0.02, t, z + L / 2))
                    a.box("Lava", rz(cx, 90 * k), (0.5, 0.5, L), bevel=0, rz=D(90 * k))
                    z += L + rnd.uniform(1.4, 2.2)
    rbox(a, "Basalt", (0, 0, 60.1), (3.0, 3.0, 0.7), r=0.5, cuts=4, amp=0.1, seed=9, keepz=True)
    # glowing ring under the crown
    for k in range(4):
        a.box("Lava", rz((2.62, 0, 59.2), 90 * k), (0.4, 3.6, 0.5), bevel=0, rz=D(90 * k))
    for (x, y, hgt, tx, ty, r1) in [(-0.9, 0.3, 9.0, -0.12, 0.06, 1.15), (0.95, -0.6, 7.0, 0.14, -0.1, 1.0),
                                    (0.25, 1.1, 5.5, 0.05, 0.2, 0.9)]:
        beam(a, "Basalt", (x, y, 60.0), (x + tx * hgt, y + ty * hgt, 60.0 + hgt), r1, 0.12, segs=5)
    fixn(a)


def ember_vent(a):
    # origin = bottom centre of the 4 x 1 x 4 anchor (z 0..1)
    a.cyl("Ash", (0, 0, -0.2), 3.3, 3.0, 0.55, segs=14)
    n = 8
    for i in range(n):
        t = 2 * math.pi * i / n + 0.2
        cx, cy = 2.35 * math.cos(t), 1.75 * math.sin(t)
        rbox(a, "Basalt", (cx, cy, 0.5), (rnd.uniform(0.75, 1.0), rnd.uniform(0.6, 0.8), rnd.uniform(0.6, 0.85)),
             r=0.35, cuts=2, amp=0.2, seed=i)
    for (x, y, w, ang) in [(-1.25, 0.0, 1.5, 12), (0.1, -0.1, 1.7, -8), (1.35, 0.1, 1.4, 10)]:
        a.box("Lava", (x, y, 0.25), (w, 0.55, 0.6), bevel=0.1, rz=D(ang))
    for (x, y) in [(-3.6, 1.2), (3.5, -1.6), (0.8, 3.4)]:
        a.ico("Basalt", (x, y, 0.2), 0.55, 1, scale=(1, 1, 0.7), jitter=0.3, seed=x)
    fixn(a)


def ore(a, body, vein, hh, zt, lumps, seed, nug):
    # body half-width hh, spans z -0.3..zt; lumps = (cx, cy, hx, hy, z0, z1)
    rbox(a, body, (0, 0, (zt - 0.3) / 2), (hh, hh, (zt + 0.3) / 2), r=0.6, cuts=5, amp=0.25, seed=seed)
    for i, (cx, cy, hx, hy, z0, z1) in enumerate(lumps):
        rbox(a, body, (cx, cy, (z0 + z1) / 2), (hx, hy, (z1 - z0) / 2), r=0.5, cuts=2, amp=0.2, seed=seed + 5 + i)
    spec = [(-1.3, 2.6, 28), (1.3, 1.8, -24), (0.0, 3.9, 8)]
    for k in range(4):
        for (y, z, tilt) in spec:
            if k % 2 == 1:
                y, tilt = -y * 0.8, -tilt
            if z > zt - 1.2:
                z = zt - 1.2
            a.box(vein, rz((hh + 0.05, y, z), 90 * k), (0.9, 0.5, 2.8), bevel=0.1, rz=D(90 * k), rx=D(tilt))
        for j in range(nug):
            y, z = rnd.uniform(-1.8, 1.8), rnd.uniform(1.0, zt - 1.0)
            a.ico(vein, rz((hh + 0.1, y, z), 90 * k), 0.4, 1, jitter=0.3, seed=k * 3 + j)
    fixn(a)


def ore_a(a):  # collider z 0..5, half 3
    ore(a, "DarkStone", "Iron", 3.3, 5.3,
        [(-0.9, 0.7, 2.1, 2.0, 4.6, 7.0), (2.6, -2.7, 1.2, 1.1, 0.8, 3.0), (-2.9, 2.5, 1.0, 1.1, 0.0, 2.2)], 11, 1)


def ore_b(a):  # collider z 0..6, half 3.5
    ore(a, "Basalt", "Gold", 3.8, 6.3,
        [(-0.7, 0.9, 2.5, 2.3, 5.4, 8.2), (1.2, -1.0, 1.4, 1.4, 7.4, 9.4), (-3.1, -2.8, 1.3, 1.2, 0.0, 3.0),
         (3.0, 3.1, 1.2, 1.2, 0.0, 2.6)], 21, 1)


def glyph_stone(a):  # collider z 0..8, half 2
    rbox(a, "DarkStone", (0, 0, 4.0), (2.3, 2.3, 4.35), r=0.45, cuts=3, amp=0.15, seed=31, keepz=True)
    a.cyl("DarkStone", (0, 0, 7.9), 2.6, 0.5, 1.7, segs=4, rz=D(45))
    for k, (x, y) in enumerate([(2.6, 2.3), (-2.5, 2.4), (-2.6, -2.2), (2.4, -2.5)]):
        rbox(a, "DarkStone", (x, y, 0.3), (0.9, 0.9, 0.7), r=0.3, cuts=1, amp=0.1, seed=40 + k)
    X = 2.32
    strokes = [  # (y, z, size y, size z, tilt)
        (0, 5.8, 0.35, 3.0, 0), (0, 7.0, 1.7, 0.35, 0), (-0.55, 4.0, 0.3, 1.6, 28), (0.55, 4.0, 0.3, 1.6, -28),
        (0, 2.0, 1.4, 0.3, 0), (0, 1.2, 0.3, 0.9, 0)]
    for k in range(4):
        for (y, z, sy, sz, tilt) in strokes:
            a.box("Rune", rz((X, y, z), 90 * k), (0.5, sy, sz), bevel=0, rz=D(90 * k), rx=D(tilt))
    fixn(a)


def tree_shrine(a):  # collider z 0..4, half 3
    a.box("Stone", (0, 0, 0.4), (7.0, 7.0, 1.4), bevel=0.3)
    rbox(a, "Stone", (0, 0, 2.15), (3.3, 3.3, 1.2), r=0.5, cuts=2, amp=0.08, seed=52)
    rbox(a, "Stone", (0, 0, 3.75), (3.55, 3.55, 0.65), r=0.35, cuts=2, amp=0.08, seed=53)
    for k in range(4):
        a.box("WhiteStone", rz((3.3, 0, 2.15), 90 * k), (0.5, 3.0, 1.5), bevel=0.1, rz=D(90 * k))
        for j in range(4):
            t = D(90 * j) + D(45)
            a.box("Rune", rz((3.6, 0.55 * math.cos(t), 2.15 + 0.55 * math.sin(t)), 90 * k), (0.4, 0.5, 0.18), bevel=0,
                  rz=D(90 * k), rx=t)
    for (sx, sy) in [(1, 1), (1, -1), (-1, 1), (-1, -1)]:
        a.box("WhiteStone", (sx * 3.2, sy * 3.2, 2.1), (0.9, 0.9, 2.5), bevel=0)
        beam(a, "Stone", (sx * 0.95, sy * 0.95, 4.2), (sx * 0.95, sy * 0.95, 6.5), 0.22, 0.2, segs=6)
    a.box("WhiteStone", (0, 0, 4.55), (3.0, 3.0, 0.9), bevel=0.2)
    a.cyl("Stone", (0, 0, 6.35), 2.4, 0.3, 1.3, segs=4, rz=D(45))
    a.ico("Rune", (0, 0, 5.4), 0.45, 1)
    fixn(a)


def rock_spire(a):  # collider z 0..40, half 5; flat top at 40.2 for SpireChest
    for i in range(9):
        z0 = -0.3 + 4.5 * i
        z1 = z0 + (4.5 if i == 8 else 5.4)  # overlap 0.9 >= 2 * corner radius: no groove
        hw = 5.65 + rnd.uniform(0.0, 0.25)
        rbox(a, "DarkStone" if i % 2 == 0 else "Rock", (0, 0, (z0 + z1) / 2),
             (hw, hw, (z1 - z0) / 2), r=0.45, cuts=4, amp=0.35, seed=60 + i, keepz=True)
    for (x, y, hgt, r1) in [(-3.9, 4.1, 6.5, 0.95), (2.2, 4.4, 4.5, 0.8), (4.3, 2.7, 3.5, 0.7)]:
        l = math.hypot(x, y)
        beam(a, "DarkStone", (x, y, 39.8), (x + x / l * 0.7, y + y / l * 0.7, 39.8 + hgt), r1, 0.1, segs=5)
    for (x, y) in [(6.4, -1.0), (-6.0, 3.0)]:
        rbox(a, "DarkStone", (x, y, 0.9), (1.9, 1.6, 1.2), r=0.5, cuts=2, amp=0.2, seed=int(x * 3))
    for (x, y, z) in [(5.2, 5.0, 9.0), (-5.3, -4.8, 18.0), (5.0, -5.1, 27.0), (-4.9, 5.1, 36.0)]:
        a.ico("Moss", (x, y, z), 1.0, 1, scale=(1, 1, 0.3), jitter=0.3, seed=x)
    fixn(a)


# Roblox -> vault-local Blender: x - 110, y = -(z + 592.5), z = y - 3
def vault(a):
    for sx in (-1, 1):  # side walls (outer 7.35, inner 4.8), z -0.2..14.5, y -6.7..6.5
        rbox(a, "Cobble", (sx * 6.075, -0.1, 7.15), (1.275, 6.6, 7.35), r=0.4, cuts=4, amp=0.15, seed=80 + sx, keepz=True)
    rbox(a, "Cobble", (0, 6.5, 7.15), (7.2, 1.2, 7.35), r=0.4, cuts=4, amp=0.15, seed=83, keepz=True)  # back y 5.3..7.7
    rbox(a, "Stone", (0, -0.05, 14.55), (7.45, 7.85, 0.75), r=0.35, cuts=5, amp=0.08, seed=85, keepz=True)  # lid z 13.8..15.3
    for sx in (-1, 1):  # plinth, front pilasters
        rbox(a, "DarkStone", (sx * 7.5, 0.5, 0.9), (0.6, 6.9, 1.1), r=0.3, cuts=2, amp=0.05, seed=86 + sx)
        a.box("Stone", (sx * 6.2, -6.6, 6.9), (1.5, 1.2, 14.0), bevel=0.2)
        a.box("DarkStone", (sx * 6.2, -6.75, 14.1), (1.9, 1.5, 0.8), bevel=0.15)
    rbox(a, "DarkStone", (0, 8.3, 0.9), (7.6, 0.6, 1.1), r=0.3, cuts=2, amp=0.05, seed=88)
    a.box("DarkStone", (0, -7.9, 14.6), (3.4, 0.9, 1.0), bevel=0.15)  # keystone over the opening, in front of the lid
    for k, x in enumerate((-7.52, 7.52)):  # rune glyph on each outer side
        for (y, z, sy, sz, tilt) in [(0, 8, 0.4, 3.2, 0), (0, 9.6, 2.0, 0.4, 0), (-0.8, 6.0, 0.35, 1.8, 28), (0.8, 6.0, 0.35, 1.8, -28)]:
            a.box("Rune", (x, y, z), (0.4, sy, sz), bevel=0, rx=D(tilt))
    for (x, y) in [(-5.5, 2.0), (4.5, -3.0), (0.0, 5.0)]:
        a.ico("Moss", (x, y, 15.3), 1.6, 1, scale=(1, 1, 0.22), jitter=0.3, seed=x)
    fixn(a)


def vault_door(a):  # box centre origin; Blender (x 10, y 3, z 12); front toward Blender -y
    a.box("DarkMetal", (0, 0, 0), (10, 2.4, 12), bevel=0.3)
    for (x, z) in [(-2.4, -3.0), (2.4, -3.0), (-2.4, 3.0), (2.4, 3.0)]:
        a.box("Iron", (x, -1.125, z), (4.2, 0.45, 5.4), bevel=0.12)
        for (dx, dz) in [(-1.6, -2.2), (1.6, -2.2), (-1.6, 2.2), (1.6, 2.2)]:
            beam(a, "Iron", (x + dx, -1.1, z + dz), (x + dx, -1.5, z + dz), 0.22, 0.19, segs=6)
    for x in (-2.4, 2.4):
        a.box("Iron", (x, 1.275, 0), (4.2, 0.45, 11.0), bevel=0.12)
    beam(a, "Gold", (0, -0.9, 0.75), (0, -1.5, 0.75), 0.5, 0.5, segs=8)
    torus(a, "Gold", (0, -1.28, -0.6), 1.45, 0.22)
    fixn(a)


def bramble_wall(a):  # collider x +-2, y +-15, z 0..30
    rbox(a, "LeafDark", (0, 0, 15), (2.4, 15.4, 15.4), r=0.6, cuts=6, amp=0.4, seed=95, nfreq=0.3)
    for s in (-1, 1):
        for k in range(4):  # strands along y, weaving up and down
            z0 = 4.0 + k * 7.5
            pts = [(s * (2.5 + 0.2 * math.sin(y * 0.8 + k)), y, z0 + 1.8 * math.sin(y * 0.45 + k * 1.7 + s))
                   for y in [-14.7 + 29.4 * i / 14 for i in range(15)]]
            tube(a, "Bark", pts, 0.5)
            for i in range(1, 14, 2):
                p = Vector(pts[i])
                d = Vector((s * 0.8, rnd.uniform(-0.5, 0.5), rnd.choice((-1, 1)) * rnd.uniform(0.5, 1.0))).normalized()
                beam(a, "Bark", p - d * 0.2, p + d * 1.0, 0.17, 0.02, segs=4)
        for k in range(3):  # strands along z
            y0 = -10 + k * 10 + s * 1.5
            pts = [(s * (2.75 + 0.15 * math.sin(z * 0.7)), y0 + 1.5 * math.sin(z * 0.4 + k), z)
                   for z in [0.0 + 30.0 * i / 14 for i in range(15)]]
            tube(a, "Bark", pts, 0.42)
            for i in range(1, 14, 2):
                p = Vector(pts[i])
                d = Vector((s * 0.8, rnd.choice((-1, 1)) * rnd.uniform(0.4, 1.0), rnd.uniform(-0.5, 0.5))).normalized()
                beam(a, "Bark", p - d * 0.2, p + d * 1.0, 0.15, 0.02, segs=4)
        for j in range(7):
            a.ico("Leaf", (s * 2.5, rnd.uniform(-13, 13), rnd.uniform(2, 28)), rnd.uniform(0.9, 1.4), 1,
                  scale=(0.55, 1, 0.8), jitter=0.3, seed=j + 3 * s)
    for j in range(8):  # ragged rim: leaf blobs on the top and sides
        a.ico("LeafDark", (rnd.uniform(-1.5, 1.5), rnd.uniform(-14.5, 14.5), 30.3), rnd.uniform(1.0, 1.5), 1,
              scale=(1, 1, 0.7), jitter=0.4, seed=j)
    fixn(a)


ASSETS = [("EventBeacon_A", event_beacon), ("EmberVent_A", ember_vent), ("OreNode_A", ore_a), ("OreNode_B", ore_b),
          ("GlyphStone_A", glyph_stone), ("TreeShrine_A", tree_shrine), ("RockSpire_A", rock_spire),
          ("Vault_A", vault), ("VaultDoor_A", vault_door), ("BrambleWall_A", bramble_wall)]

# Colliders each asset must enclose: (centre, half) in asset-local Blender coords
COLLIDERS = {
    "EventBeacon_A": [((0, 0, 30), (2, 2, 30))],
    "OreNode_A": [((0, 0, 2.5), (3, 3, 2.5))],
    "OreNode_B": [((0, 0, 3), (3.5, 3.5, 3))],
    "GlyphStone_A": [((0, 0, 4), (2, 2, 4))],
    "TreeShrine_A": [((0, 0, 2), (3, 3, 2))],
    "RockSpire_A": [((0, 0, 20), (5, 5, 20))],
    "Vault_A": [((0, 6.5, 7), (7, 1, 7)), ((6, -0.5, 7), (1, 6, 7)), ((-6, -0.5, 7), (1, 6, 7)), ((0, 0, 14.5), (7, 7.5, 0.5))],
    "BrambleWall_A": [((0, 0, 15), (2, 15, 15))],
}


def containment(name, objs, origin):
    """Shoot a ray out of every grid point on each collider face (not the bottom): the first surface it meets must be
    one it leaves through (normal along the ray) at >= 0.05 studs; anything else means the collider shows."""
    dg = bpy.context.evaluated_depsgraph_get()
    trees = [BVHTree.FromObject(o, dg) for o in objs]
    bad, total, mind = 0, 0, 9e9
    for (c, h) in COLLIDERS[name]:
        c, h = Vector(c), Vector(h)  # BVH is in object space = asset-local
        for ax in range(3):
            for sg in (-1, 1):
                if ax == 2 and sg == -1:
                    continue
                dirv = Vector((0, 0, 0))
                dirv[ax] = sg
                u, w = [i for i in range(3) if i != ax]
                nu, nw = max(4, int(h[u] * 2)), max(4, int(h[w] * 2))
                for iu in range(nu + 1):
                    for iw in range(nw + 1):
                        p = Vector(c)
                        p[ax] += sg * h[ax]
                        p[u] += (iu / nu * 2 - 1) * h[u]
                        p[w] += (iw / nw * 2 - 1) * h[w]
                        best, o = None, p.copy()  # follow the ray out; the LAST surface it crosses must be an exit
                        for _ in range(60):
                            nxt = None
                            for t in trees:
                                hit = t.ray_cast(o, dirv)
                                if hit[0] is not None and (nxt is None or hit[3] < nxt[3]):
                                    nxt = hit
                            if nxt is None:
                                break
                            best = (nxt[0], nxt[1], nxt[2], (nxt[0] - p).length)
                            o = nxt[0] + dirv * 1e-4
                        total += 1
                        if best is None or best[1].dot(dirv) <= 0 or best[3] < 0.05:
                            bad += 1
                            if bad <= 4:
                                print(f"  uncovered {name} p=({p.x:.2f},{p.y:.2f},{p.z:.2f}) dir={tuple(dirv)} hit={None if best is None else (round(best[3],2), round(best[1].dot(dirv), 2))}")
                        else:
                            mind = min(mind, best[3])
    print(f"CONTAIN {name}: {'PASS' if bad == 0 else 'FAIL'} points={total} uncovered={bad} min_margin={mind:.2f}")
    return bad


def wbounds(objs):
    pts = [o.location + Vector(c) for o in objs for c in o.bound_box]
    return Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))), \
        Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))


def main():
    reset()
    allobjs, info, fails = [], {}, 0
    for i, (name, fn) in enumerate(ASSETS):
        origin = (i * SP, 0, 0)
        a = Asset(name, origin)
        fn(a)
        objs = a.finish()
        tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}
        lo, hi = wbounds(objs)
        info[name] = (objs, origin, sum(tris.values()), lo, hi)
        print(f"{name}: total tris={sum(tris.values())} " + " ".join(f"{k.split('_')[-1]}={v}" for k, v in tris.items()))
        allobjs += objs
    fails += check(allobjs)
    bpy.context.view_layer.update()
    for name, (objs, origin, t, lo, hi) in info.items():
        rel_lo, rel_hi = lo - Vector(origin), hi - Vector(origin)
        print(f"BBOX {name}: Roblox X {rel_lo.x:.2f}..{rel_hi.x:.2f} ({hi.x - lo.x:.2f}) height {rel_lo.z:.2f}..{rel_hi.z:.2f} "
              f"({hi.z - lo.z:.2f}) Z {-rel_hi.y:.2f}..{-rel_lo.y:.2f} ({hi.y - lo.y:.2f})")
        if name in COLLIDERS:
            fails += containment(name, objs, origin)
    export_glb(allobjs, "wilds_features.glb")
    render("wilds_features_overview.png", target=(180, 0, 12), distance=640, elev_deg=30, azim_deg=0, lens=40, size=(2000, 800))
    for name, (objs, origin, t, lo, hi) in info.items():
        for o in allobjs:
            o.hide_render = o not in objs
        dim = max(hi.x - lo.x, (hi.y - lo.y) * 0.7, (hi.z - lo.z) * 1.25)
        render(f"wilds_features_{name}.png", target=(lo + hi) / 2, distance=dim * 1.55 + 6, elev_deg=18, azim_deg=24, lens=40,
               size=(1000, 800))
    ref = info["EventBeacon_A"][0][0]
    lo, hi = wbounds([ref])
    c = (lo + hi) / 2
    print(f"REF {ref.name} GLB centre Roblox ({c.x:.2f}, {c.z:.2f}, {-c.y:.2f})")
    print("FAILS", fails)
    sys.exit(1 if fails else 0)


main()

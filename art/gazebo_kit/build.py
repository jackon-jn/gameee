"""Gazebo kit meshes (Gameeee spawn hub centre): GazeboDais_A, GazeboColumn_A, GazeboArch_A, BannerRoyal_A,
OctPedestal_A, Grimoire_A, SpawnPad_A, RuneRing_A. Replace the greybox from tools/world/gazebo_retheme.luau at the same sizes.
Run: blender -b --python art/gazebo_kit/build.py  ->  art/export/gazebo_kit.glb + renders in art/renders.
Blender (x, y, z) = Roblox (x, -z, y); Roblox dir(a) = (sin a, 0, cos a) -> Blender (sin a, -cos a, 0). Z=0 of every asset is its
base; the dais, pad and ring sit at paving level G, the column / arch / pedestal sit on the dais top (G + 4)."""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render  # noqa: E402

PI = math.pi
I3 = Matrix.Identity(3)


def bx(a, suf, c, size, bevel=0.1, M=None):
    """Bevelled box in Blender coords; centre c, size (x, y, z), optional 3x3 rotation M."""
    bm = a.bm(suf)
    verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=verts)
    if bevel > 0:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges + verts, offset=min(bevel, min(size) * 0.45), segments=1, affect='EDGES', profile=0.5)
    a._transform_new(bm, c, (M or I3).to_4x4())


def lathe(a, suf, prof, segs=48, center=(0, 0, 0), M=None, apo=False, mod=None, closed=False):
    """Solid of revolution about Z. prof = [(r, z)...] along the outline; an open profile must start and end on the axis
    (r = 0), a closed one (ring) joins last to first. apo: r is the apothem of a regular `segs`-gon (flats face the axes).
    mod(j) scales the radius of segment j (flutes)."""
    bm = a.bm(suf)
    k = 1 / math.cos(PI / segs) if apo else 1.0
    ph = PI / segs if apo else 0.0
    rings = []
    for r, z in prof:
        if r < 1e-6:
            rings.append([bm.verts.new((0, 0, z))] * segs)
        else:
            rings.append([bm.verts.new((r * k * (mod(j) if mod else 1) * math.cos(ph + 2 * PI * j / segs),
                                        r * k * (mod(j) if mod else 1) * math.sin(ph + 2 * PI * j / segs), z))
                          for j in range(segs)])
    faces = []
    for i in range(len(prof) if closed else len(prof) - 1):
        p, q = rings[i], rings[(i + 1) % len(prof)]
        for j in range(segs):
            j2 = (j + 1) % segs
            vs = list(dict.fromkeys([p[j], p[j2], q[j2], q[j]]))
            if len(vs) >= 3:
                faces.append(bm.faces.new(vs))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    a._transform_new(bm, center, (M or I3).to_4x4())


def sweep_arc(a, suf, prof, u, r, n, c, rev=1):
    """Sweeps a closed 2D profile [(dr, dd)...] (dr = radial offset, dd = depth across the arch plane) along a semicircle of
    radius r centred c, in the vertical plane through the horizontal unit vector u."""
    bm = a.bm(suf)
    b = Vector((-u.y, u.x, 0))
    rings = []
    for i in range(n + 1):
        t = PI * i / n
        rad = u * math.cos(t) + Vector((0, 0, 1)) * math.sin(t)
        rings.append([bm.verts.new(Vector(c) + rad * (r + dr) + b * dd) for dr, dd in prof])
    faces = []
    m = len(prof)
    for i in range(n):
        for j in range(m):
            faces.append(bm.faces.new([rings[i][j], rings[i][(j + 1) % m], rings[i + 1][(j + 1) % m], rings[i + 1][j]]))
    faces.append(bm.faces.new(rings[0]))
    faces.append(bm.faces.new(rings[n]))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    a._transform_new(bm, (0, 0, 0), Matrix.Identity(4))


def cloth_solid(a, suf, x0, x1, zb, zt, th, fy, nx=10, nz=28, yoff=0.0):
    """Thin cloth slab on an nx x nz grid; fy(x, z) = wave offset in Y; zb(x) = bottom edge height."""
    bm = a.bm(suf)
    F, B = [], []
    for i in range(nz + 1):
        fr, bk = [], []
        for j in range(nx + 1):
            x = x0 + (x1 - x0) * j / nx
            z = zb(x) + (zt - zb(x)) * i / nz
            y = fy(x, z) + yoff
            fr.append(bm.verts.new((x, y - th / 2, z)))
            bk.append(bm.verts.new((x, y + th / 2, z)))
        F.append(fr)
        B.append(bk)
    faces = []
    for i in range(nz):
        for j in range(nx):
            faces.append(bm.faces.new([F[i][j], F[i][j + 1], F[i + 1][j + 1], F[i + 1][j]]))
            faces.append(bm.faces.new([B[i][j], B[i + 1][j], B[i + 1][j + 1], B[i][j + 1]]))
        faces.append(bm.faces.new([F[i][0], F[i + 1][0], B[i + 1][0], B[i][0]]))
        faces.append(bm.faces.new([F[i][nx], B[i][nx], B[i + 1][nx], F[i + 1][nx]]))
    for j in range(nx):
        faces.append(bm.faces.new([F[0][j], B[0][j], B[0][j + 1], F[0][j + 1]]))
        faces.append(bm.faces.new([F[nz][j], F[nz][j + 1], B[nz][j + 1], B[nz][j]]))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    a._transform_new(bm, (0, 0, 0), Matrix.Identity(4))


def rect(r0, r1, z0, z1):
    return [(r0, z0), (r1, z0), (r1, z1), (r0, z1)]


# ---------------------------------------------------------------- GazeboDais_A
def dais():
    a = Asset("GazeboDais_A", (0, 0, 0))
    S = 72
    for k, r in enumerate((32, 28, 24, 20), start=1):
        # tread is flat at exactly z = k (and the step is exactly 1 tall); only the rim is chamfered
        lathe(a, "Marble", [(0, k - 1), (r - 0.12, k - 1), (r, k - 0.88), (r, k - 0.12), (r - 0.12, k), (0, k)], S)
        lathe(a, "Gold", rect(r - 0.04, r + 0.14, k - 0.72, k - 0.36), S, closed=True)  # trim band on the riser
        if k < 4:  # thin gold inlay on the tread (0.04 proud), just inside the rim
            lathe(a, "Gold", rect(r - 0.95, r - 0.7, k - 0.02, k + 0.04), S, closed=True)
    # top tread: inlaid gold rings and six paths toward the spawn pads (every 60 deg from south)
    for r0, r1 in ((17.7, 18.2), (10.0, 10.3), (4.3, 4.6)):
        lathe(a, "Gold", rect(r0, r1, 3.98, 4.04), S, closed=True)
    for g in range(6):
        ang = math.radians(g * 60)
        d = Vector((math.sin(ang), -math.cos(ang), 0))
        M = Matrix.Rotation(ang, 3, 'Z')
        bx(a, "Gold", d * 14.0 + Vector((0, 0, 4.0)), (0.3, 7.4, 0.08), 0.02, M)
    return a


# ---------------------------------------------------------------- GazeboColumn_A
def column():
    a = Asset("GazeboColumn_A", (60, 0, 0))
    bx(a, "Marble", (0, 0, 0.45), (4.2, 4.2, 0.9), 0.15)  # plinth
    lathe(a, "Gold", [(0, 0.9), (1.9, 0.9), (1.95, 1.0), (1.95, 1.15), (1.7, 1.3), (1.7, 1.6), (0, 1.6)], 32)  # base moulding
    shaft = [(0, 1.6), (1.5, 1.6), (1.55, 3.0), (1.53, 8.0), (1.43, 13.0), (1.3, 18.4), (0, 18.4)]  # slight entasis
    lathe(a, "Marble", shaft, 48, mod=lambda j: 1.0 if j % 3 == 0 else 0.93)  # 16 flutes
    lathe(a, "Gold", [(0, 18.4), (1.5, 18.4), (1.56, 18.5), (1.56, 18.7), (1.5, 18.8), (0, 18.8)], 32)  # astragal
    lathe(a, "Gold", [(0, 18.8), (1.45, 18.8), (1.8, 19.1), (2.15, 19.5), (0, 19.5)], 32)  # echinus
    bx(a, "Gold", (0, 0, 19.75), (4.0, 4.0, 0.5), 0.12)  # abacus
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.ico("Gold", (sx * 1.65, sy * 1.65, 19.45), 0.4, subdiv=1)  # volute knobs
    return a


# ---------------------------------------------------------------- GazeboArch_A
ARCH_Z = 21.8  # arch centre above the origin (origin = dais top: COL_H 20 + 1.8)
ARCH_R = 15.0


def arch():
    a = Asset("GazeboArch_A", (120, 0, 0))
    c = Vector((0, 0, ARCH_Z))
    marble = [(-1, -0.6), (-0.8, -0.8), (0.8, -0.8), (1, -0.6), (1, 0.6), (0.8, 0.8), (-0.8, 0.8), (-1, 0.6)]
    goldin = [(-1.28, -0.88), (-0.96, -0.88), (-0.96, 0.88), (-1.28, 0.88)]
    goldout = [(0.96, -0.88), (1.28, -0.88), (1.28, 0.88), (0.96, 0.88)]
    for ang in (30, -30):
        t = math.radians(ang)
        u = Vector((math.sin(t), -math.cos(t), 0))
        # slightly different radius per arch so the two crowns do not share one surface
        r = ARCH_R + (0.0 if ang > 0 else 0.04)
        sweep_arc(a, "Marble", marble, u, r, 36, c)
        sweep_arc(a, "Gold", goldin, u, r, 36, c)
        sweep_arc(a, "Gold", goldout, u, r, 36, c)
    bx(a, "Gold", c + Vector((0, 0, ARCH_R + 1.2)), (2.4, 2.4, 2.4), 0.3, Matrix.Rotation(PI / 4, 3, 'Z'))  # keystone
    top = ARCH_Z + ARCH_R + 2.4
    lathe(a, "Gold", [(0, 0), (1.0, 0), (1.0, 0.2), (0.5, 0.5), (0.4, 1.2), (0.9, 1.6), (0.9, 2.0), (0.4, 2.4), (0.2, 3.0), (0, 4.4)],
          16, center=(0, 0, top - 0.1))  # finial
    return a


# ---------------------------------------------------------------- BannerRoyal_A
def banner():
    a = Asset("BannerRoyal_A", (180, 0, 0))
    hw = 1.7
    top, notch = 9.3, 0.9

    def wave(x, z):  # hangs: ripples grow toward the loose bottom edge
        k = ((top - z) / top) ** 0.8
        return 0.3 * k * math.sin(0.85 * z + 1.0) + 0.1 * k * math.sin(1.7 * x)

    def zb(x):  # swallow-tail: the middle is cut up
        return 1.0 + notch * (1 - abs(x) / hw)

    cloth_solid(a, "ClothBlue", -hw, hw, zb, top, 0.16, wave, 10, 28)
    for sx in (-1, 1):  # gold border stripes down both sides, riding the wave
        x0, x1 = (hw - 0.4, hw - 0.18) if sx > 0 else (-hw + 0.18, -hw + 0.4)
        cloth_solid(a, "Gold", x0, x1, zb, top - 0.3, 0.2, wave, 1, 28, yoff=-0.02)
    bx(a, "Gold", (0, 0, 9.42), (4.0, 0.3, 0.3), 0.07)  # rod
    for sx in (-1, 1):
        a.ico("Gold", (sx * 2.05, 0, 9.42), 0.28, subdiv=2)
    n = 8  # fringe tassels along the notched edge
    for i in range(n + 1):
        x = -hw + 0.2 + (2 * hw - 0.4) * i / n
        y = wave(x, zb(x))
        a.cyl("Gold", (x, y, zb(x) - 0.7), 0.1, 0.16, 0.8, segs=5)
    # emblem: a gold diamond on the cloth
    zc = 5.8
    bx(a, "Gold", (0, wave(0, zc) - 0.14, zc), (1.5, 0.14, 1.5), 0.08, Matrix.Rotation(PI / 4, 3, 'Y'))
    bx(a, "Gold", (0, wave(0, zc) - 0.2, zc), (0.7, 0.1, 0.7), 0.05, Matrix.Rotation(PI / 4, 3, 'Y'))
    return a


# ---------------------------------------------------------------- OctPedestal_A
def pedestal():
    a = Asset("OctPedestal_A", (220, 0, 0))
    prof = [(0, 0), (2.9, 0), (3.0, 0.1), (3.0, 0.5), (2.7, 0.7), (2.55, 1.0), (2.35, 1.7), (2.55, 2.4), (2.7, 2.55), (3.0, 2.7),
            (3.0, 3.1), (2.9, 3.2), (0, 3.2)]
    lathe(a, "Marble", prof, 8, apo=True)  # 6 across the flats
    lathe(a, "Gold", rect(2.96, 3.07, 2.62, 2.9), 8, apo=True, closed=True)
    lathe(a, "Gold", rect(2.96, 3.07, 0.3, 0.45), 8, apo=True, closed=True)
    lathe(a, "Gold", rect(2.45, 2.6, 3.19, 3.25), 8, apo=True, closed=True)  # inlay on the top
    for k in range(8):  # gold studs on the corners of the waist
        ang = PI / 8 + k * PI / 4
        r = 2.38 / math.cos(PI / 8)
        a.ico("Gold", (r * math.cos(ang), r * math.sin(ang), 1.7), 0.17, subdiv=1)
    return a


# ---------------------------------------------------------------- Grimoire_A
def grimoire():
    a = Asset("Grimoire_A", (260, 0, 0))
    H = 4.6
    for sy in (-1, 1):  # boards (front = -Y)
        bx(a, "ClothBlue", (0, sy * 0.61, H / 2), (3.6, 0.18, H), 0.07)
    a.cyl("ClothBlue", (-1.1, 0, 0), 0.7, 0.7, H, segs=12)  # spine
    rng = random.Random(5)
    for i in range(5):  # page layers
        sh = rng.uniform(0, 0.08)
        bx(a, "Paper", (-0.025 - sh / 2, -0.42 + 0.21 * i, H / 2), (3.3 - sh, 0.2, H - 0.36), 0.03)
    for sx in (-1, 1):  # gold corners on the front board
        for z in (0.0, H):
            sgn = 1 if z else -1
            bx(a, "Gold", (sx * 1.5, -0.7, z - sgn * 0.35), (0.7, 0.1, 0.7), 0.06)
    for x, z, w, h in ((0, 0.4, 3.0, 0.06), (0, H - 0.4, 3.0, 0.06), (-1.35, H / 2, 0.06, H - 0.8), (1.35, H / 2, 0.06, H - 0.8)):
        bx(a, "Gold", (x, -0.73, z), (w, 0.04, h), 0.015)  # frame lines
    # glowing rune on the front: ring + sigil
    zc = 2.3
    lathe(a, "Glow", rect(0.7, 0.84, -0.04, 0.04), 24, center=(0, -0.76, zc), M=Matrix.Rotation(PI / 2, 3, 'X'), closed=True)
    bx(a, "Glow", (0, -0.76, zc), (0.1, 0.06, 1.1), 0.02)
    for s in (-1, 1):
        bx(a, "Glow", (s * 0.3, -0.76, zc - 0.05), (0.1, 0.06, 0.8), 0.02, Matrix.Rotation(s * math.radians(35), 3, 'Y'))
    bx(a, "Glow", (0, -0.76, zc + 0.15), (0.9, 0.06, 0.1), 0.02)
    return a


# ---------------------------------------------------------------- SpawnPad_A
def pad():
    a = Asset("SpawnPad_A", (300, 0, 0))
    prof = [(0, 0), (4.1, 0), (4.3, 0.12), (4.3, 0.3), (4.15, 0.4), (3.95, 0.4), (3.95, 0.7), (3.8, 0.8), (3.5, 0.8), (3.5, 0.68),
            (3.15, 0.68), (3.15, 0.8), (0, 0.8)]
    lathe(a, "Marble", prof, 48)
    lathe(a, "Glow", rect(3.18, 3.47, 0.62, 0.74), 48, closed=True)  # inlaid rune ring
    lathe(a, "Gold", rect(3.93, 4.06, 0.4, 0.58), 48, closed=True)
    lathe(a, "Glow", rect(1.0, 1.14, 0.78, 0.82), 24, closed=True)
    for g in range(6):  # glyphs, like the greybox: six on r 2.8
        ang = math.radians(g * 60 + 30)
        d = Vector((math.cos(ang), math.sin(ang), 0))
        M = Matrix.Rotation(ang, 3, 'Z')
        c = d * 2.4 + Vector((0, 0, 0.8))
        bx(a, "Glow", c, (1.0, 0.16, 0.07), 0.02, M)
        for s in (-1, 1):
            bx(a, "Glow", c + M @ Vector((0.28, s * 0.16, 0)), (0.5, 0.14, 0.07), 0.02, M @ Matrix.Rotation(s * math.radians(40), 3, 'Z'))
    return a


# ---------------------------------------------------------------- RuneRing_A
GLYPHS = [  # strokes (cx, cz, length, angle deg): x along the ring, z up
    [(0, 0, 0.8, 90), (0, 0.3, 0.8, 0)],
    [(-0.4, 0, 0.8, 90), (0.4, 0, 0.8, 90), (0, 0, 0.8, 0)],
    [(0, 0, 0.9, 60), (0, 0, 0.9, -60)],
    [(-0.35, 0, 0.8, 90), (0.2, 0.25, 0.5, 0), (0.2, -0.25, 0.5, 0)],
    [(0, 0, 0.9, 90), (0.3, 0.2, 0.5, 45), (-0.3, -0.2, 0.5, 45)],
]


def ring():
    a = Asset("RuneRing_A", (360, 0, 0))
    R = 19.0
    lathe(a, "Gold", [(18.4, -0.45), (18.5, -0.5), (R, -0.5), (R + 0.1, -0.4), (R + 0.1, 0.4), (R, 0.5), (18.5, 0.5), (18.4, 0.45)], 128,
          closed=True)
    n = 32
    rng = random.Random(11)
    for k in range(n):
        t = 2 * PI * (k + 0.5) / n
        tv = Vector((-math.sin(t), math.cos(t), 0))
        rv = Vector((math.cos(t), math.sin(t), 0))
        zv = Vector((0, 0, 1))
        frame = Matrix((tv, rv, zv)).transposed()
        strokes = list(GLYPHS[rng.randrange(len(GLYPHS))])
        if k % 4 == 0:
            strokes.append((0, 0, 0.95, 90))  # taller marker bar, like the greybox
        for cx, cz, ln, ang in strokes:
            M = frame @ Matrix.Rotation(math.radians(ang), 3, 'Y')
            c = rv * (R + 0.1) + tv * cx * 1.5 + zv * cz * 0.8
            bx(a, "Glow", c, (ln * 1.2, 0.5, 0.28), 0.06, M)
    return a


def bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def main():
    reset()
    groups, allobjs = {}, []
    for mk in (dais, column, arch, banner, pedestal, grimoire, pad, ring):
        a = mk()
        objs = a.finish()
        groups[a.name] = objs
        allobjs += objs
        bpy.context.view_layer.update()
        lo, hi = bbox(objs)
        s = hi - lo
        print(f"== {a.name}: origin Blender ({a.origin.x}, {a.origin.y}) Roblox (x, z) = ({a.origin.x}, {-a.origin.y}); "
              f"size studs X {s.x:.2f} Y(height) {s.z:.2f} Z {s.y:.2f}; rel origin z {lo.z - a.origin.z:.2f}..{hi.z - a.origin.z:.2f}")
        for o in objs:
            print(f"   {o.name}: tris={sum(len(p.vertices) - 2 for p in o.data.polygons)}")
    bpy.context.view_layer.update()
    check(allobjs)
    export_glb(allobjs, "gazebo_kit.glb")
    ref = [o for o in allobjs if o.name == "GazeboColumn_A_Marble"]
    lo, hi = bbox(ref)
    c = (lo + hi) / 2
    print(f"REF GazeboColumn_A_Marble centre Roblox glb-space: {c.x:.3f}, {c.z:.3f}, {-c.y:.3f}")

    def shot(fname, names, elev, azim, size=(1000, 900), k=1.6, extra=4):
        mine = [o for n in names for o in groups[n]]
        for o in allobjs:
            o.hide_render = o not in mine
        lo, hi = bbox(mine)
        d = hi - lo
        dim = max(d.x, d.y, d.z * 0.8)
        render(fname, target=(lo + hi) / 2, distance=dim * k + extra, elev_deg=elev, azim_deg=azim, lens=40, size=size)

    shots = {"GazeboDais_A": (28, 30, 1.1), "GazeboColumn_A": (12, 35, 1.5), "GazeboArch_A": (10, 20, 1.5),
             "BannerRoyal_A": (6, 25, 1.5), "OctPedestal_A": (22, 30, 1.6), "Grimoire_A": (14, 25, 1.6),
             "SpawnPad_A": (30, 30, 1.2), "RuneRing_A": (35, 30, 1.2)}
    for name, (el, az, k) in shots.items():
        shot(f"gazebo_kit_{name}.png", [name], el, az, k=k)
    shot("gazebo_kit_overview.png", list(groups), 18, 20, (2000, 700), 0.62, 0)


main()

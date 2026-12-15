"""Hub district prop meshes (Gameeee): EnchantPedestal_A, HangingSign_A, PotionShelf_A, Cauldron_A, GuildCrest_A,
ArcheryTarget_A, MapKiosk_A. They replace the part-built greybox props of tools/world/gazebo_retheme.luau (KitPlanned).
Run: blender -b --python art/district_props/build.py  ->  art/export/district_props.glb + renders.
Axes: Blender (x, y, z) = Roblox (x, -z, y). Every asset's FRONT is Blender -Y (= Roblox +Z)."""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render, material  # noqa: E402

PI = math.pi


def Rx(t):
    return Matrix.Rotation(t, 3, 'X')


def Ry(t):
    return Matrix.Rotation(t, 3, 'Y')


def Rz(t):
    return Matrix.Rotation(t, 3, 'Z')


def bx(a, suf, c, size, bevel=0.08, M=None):
    """Bevelled box: centre c, size (x, y, z), optional 3x3 rotation M."""
    bm = a.bm(suf)
    verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=verts)
    if bevel > 0:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges + verts, offset=min(bevel, min(size) * 0.45), segments=1, affect='EDGES', profile=0.5)
    a._transform_new(bm, c, (M or Matrix.Identity(3)).to_4x4())


def rod(a, suf, p0, p1, t, bevel=0.03):
    """Square rod between two points."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    up = 'Y' if abs(d.normalized().y) < 0.9 else 'X'
    bx(a, suf, (p0 + p1) / 2, (t, t, d.length), bevel, d.to_track_quat('Z', up).to_matrix())


def lathe(a, suf, prof, c, segs=12, M=None, closed=False):
    """Solid of revolution about Z. prof = [(radius, z)...] from pole to pole (r = 0), or closed=True for a ring section."""
    bm = a.bm(suf)
    rings = []
    for r, z in prof:
        if r <= 1e-6:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * PI * i / segs), r * math.sin(2 * PI * i / segs), z)) for i in range(segs)])
    faces = []
    pairs = [(k, k + 1) for k in range(len(prof) - 1)] + ([(len(prof) - 1, 0)] if closed else [])
    for k, n in pairs:
        A, B = rings[k], rings[n]
        for i in range(segs):
            j = (i + 1) % segs
            if len(A) == 1 and len(B) == 1:
                continue
            if len(A) == 1:
                f = [A[0], B[j], B[i]]
            elif len(B) == 1:
                f = [A[i], A[j], B[0]]
            else:
                f = [A[i], A[j], B[j], B[i]]
            faces.append(bm.faces.new(f))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    a._transform_new(bm, c, (M or Matrix.Identity(3)).to_4x4())


def prism(a, suf, outline, y0, y1, inner=None, bevel=0.0):
    """Extrude a convex outline [(x, z)...] between y0 and y1; with `inner` (same point count) it becomes a ring."""
    bm = a.bm(suf)
    n = len(outline)
    o0 = [bm.verts.new((x, y0, z)) for x, z in outline]
    o1 = [bm.verts.new((x, y1, z)) for x, z in outline]
    faces = []
    if inner is None:
        faces += [bm.faces.new(o0), bm.faces.new(o1)]
    else:
        i0 = [bm.verts.new((x, y0, z)) for x, z in inner]
        i1 = [bm.verts.new((x, y1, z)) for x, z in inner]
        for i in range(n):
            j = (i + 1) % n
            faces += [bm.faces.new([o0[i], o0[j], i0[j], i0[i]]), bm.faces.new([o1[i], o1[j], i1[j], i1[i]]),
                      bm.faces.new([i0[i], i0[j], i1[j], i1[i]])]
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new([o0[i], o0[j], o1[j], o1[i]]))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    if bevel > 0:
        edges = list({e for f in faces for e in f.edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect='EDGES', profile=0.5)
    a._transform_new(bm, (0, 0, 0), Matrix.Identity(4))


def ball(a, suf, c, r, sub=1, scale=(1, 1, 1)):
    a.ico(suf, c, r, subdiv=sub, scale=scale)


# ---------------------------------------------------------------- EnchantPedestal_A  3.0 x 3.0 x 6.5, origin = plinth centre
def pedestal():
    a = Asset("EnchantPedestal_A", (0, 0, 0))
    bx(a, "DarkStone", (0, 0, 0.25), (3.0, 3.0, 0.5), 0.14)
    bx(a, "DarkStone", (0, 0, 0.72), (2.6, 2.6, 0.44), 0.12)
    bx(a, "DarkStone", (0, 0, 1.92), (2.0, 2.0, 1.96), 0.12)
    bx(a, "DarkStone", (0, 0, 3.05), (2.6, 2.6, 0.3), 0.1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(a, "Iron", (sx * 1.0, sy * 1.0, 1.92), (0.22, 0.22, 1.96), 0.05)
    for z in (1.25, 2.55):
        bx(a, "Iron", (0, 0, z), (2.14, 2.14, 0.16), 0.04)
    for k in range(4):  # slate rune panel + glowing glyph on every face
        R = Rz(k * PI / 2)
        bx(a, "NightStone", R @ Vector((0, -1.02, 1.9)), (1.0, 0.08, 1.1), 0.03, R)
        bx(a, "NeonViolet", R @ Vector((0, -1.075, 1.9)), (0.46, 0.06, 0.46), 0.02, R @ Ry(PI / 4))
    bx(a, "Iron", (0, 0, 3.34), (3.0, 3.0, 0.28), 0.08)
    for s in (-1, 1):  # gold inlay frame on the plate
        bx(a, "Gold", (0, s * 1.25, 3.49), (2.6, 0.1, 0.05), 0.015)
        bx(a, "Gold", (s * 1.25, 0, 3.49), (0.1, 2.4, 0.05), 0.015)
    a.cyl("NeonViolet", (0, 0, 3.48), 0.6, 0.55, 0.05, segs=16)
    # iron cage: four leaning posts, an octagon ring, spike finials
    for sx in (-1, 1):
        for sy in (-1, 1):
            rod(a, "Iron", (sx * 1.15, sy * 1.15, 3.48), (sx * 0.72, sy * 0.72, 5.6), 0.16, 0.04)
            a.cyl("Iron", (sx * 0.72, sy * 0.72, 5.6), 0.12, 0.0, 0.4, segs=4)
    pts = [Vector((1.13 * math.cos(k * PI / 4), 1.13 * math.sin(k * PI / 4), 5.2)) for k in range(8)]
    for k in range(8):
        rod(a, "Iron", pts[k], pts[(k + 1) % 8], 0.13, 0.03)
    lathe(a, "CrystalGlow", [(0, -1.3), (0.5, -0.35), (0.5, 0.45), (0, 1.3)], (0, 0, 5.2), segs=6, M=Rz(PI / 6))
    for ang, z, lean in ((20, 4.45, 0.3), (140, 5.85, -0.3), (260, 5.05, 0.25)):
        R = Rz(math.radians(ang))
        lathe(a, "CrystalGlow", [(0, -0.45), (0.14, -0.1), (0.14, 0.15), (0, 0.5)], R @ Vector((0.85, 0, z)), segs=5, M=R @ Ry(lean))
    return a


# ---------------------------------------------------------------- HangingSign_A  4.7 x 0.7 x 9.0, origin = post foot, arm along +X
def sign():
    a = Asset("HangingSign_A", (40, 0, 0))
    bx(a, "Wood", (0, 0, 4.325), (0.62, 0.62, 8.65), 0.1)
    for z in (0.3, 1.05, 7.7):
        bx(a, "Iron", (0, 0, z), (0.7, 0.7, 0.22), 0.04)
    ball(a, "Gold", (0, 0, 8.65), 0.35, 2)
    bx(a, "Iron", (2.0, 0, 8.4), (4.0, 0.4, 0.5), 0.09)
    ball(a, "Iron", (4.15, 0, 8.4), 0.2, 1)
    for x in (1.1, 3.7):
        bx(a, "Iron", (x, 0, 8.05), (0.12, 0.12, 0.3), 0.02)
    bx(a, "Wood", (2.4, 0, 6.4), (3.6, 0.26, 2.8), 0.06)  # plain board: the icon goes on its front (-Y)
    bx(a, "Gold", (2.4, 0, 7.775), (3.9, 0.4, 0.15), 0.04)
    bx(a, "Gold", (2.4, 0, 5.025), (3.9, 0.4, 0.15), 0.04)
    for s in (-1, 1):
        bx(a, "Gold", (2.4 + s * 1.875, 0, 6.4), (0.15, 0.4, 2.8), 0.04)
    return a


# ---------------------------------------------------------------- PotionShelf_A  5.0 x 1.6 x 4.5, origin = base centre
def shelf():
    a = Asset("PotionShelf_A", (80, 0, 0))
    bx(a, "Timber", (0, 0, 0.2), (4.8, 1.5, 0.4), 0.08)
    for s in (-1, 1):
        bx(a, "Wood", (s * 2.35, 0, 2.3), (0.3, 1.4, 3.8), 0.06)
    bx(a, "Timber", (0, 0.62, 2.3), (4.4, 0.15, 3.8), 0.03)
    rows = (0.6, 1.85, 3.1)
    for z in rows:
        bx(a, "Wood", (0, -0.05, z), (4.4, 1.2, 0.2), 0.05)
        bx(a, "Timber", (0, -0.62, z + 0.15), (4.4, 0.1, 0.3), 0.03)
    bx(a, "Wood", (0, 0, 4.35), (5.0, 1.6, 0.3), 0.1)
    bx(a, "Timber", (0, 0, 4.1), (4.6, 1.3, 0.2), 0.04)
    cols = ["NeonMint", "NeonViolet", "NeonCyan", "NeonRed"]
    for r, z in enumerate(rows):
        top = z + 0.1
        for i in range(5):
            c = cols[(i + r) % 4]
            x, y = -1.7 + i * 0.85, -0.12 + 0.08 * ((i + r) % 2)
            kind = (i + r * 2) % 3
            if kind == 0:  # round flask
                lathe(a, c, [(0, 0), (0.3, 0), (0.38, 0.25), (0.34, 0.5), (0.13, 0.7), (0.13, 0.9), (0, 0.9)], (x, y, top), segs=8)
                a.cyl("Wood", (x, y, top + 0.9), 0.1, 0.1, 0.16, segs=6)
            elif kind == 1:  # tall vial
                lathe(a, c, [(0, 0), (0.17, 0), (0.17, 0.75), (0.1, 0.85), (0, 0.85)], (x, y, top), segs=6)
                a.cyl("Wood", (x, y, top + 0.85), 0.09, 0.09, 0.14, segs=6)
            else:  # squat jar
                lathe(a, c, [(0, 0), (0.36, 0), (0.42, 0.2), (0.38, 0.45), (0.2, 0.52), (0, 0.52)], (x, y, top), segs=8)
                a.cyl("Wood", (x, y, top + 0.52), 0.2, 0.2, 0.12, segs=8)
    return a


# ---------------------------------------------------------------- Cauldron_A  3.4 x 3.4 x 2.6, origin = centre of the leg footprint
def cauldron():
    a = Asset("Cauldron_A", (120, 0, 0))
    prof = [(0, 0.45), (0.7, 0.4), (1.15, 0.6), (1.42, 1.1), (1.45, 1.6), (1.32, 2.15), (1.28, 2.4), (1.5, 2.5), (1.5, 2.62),
            (1.2, 2.62), (1.1, 2.3), (1.08, 2.0), (0, 2.0)]
    prof = [(r * 1.13, z) for r, z in prof]
    lathe(a, "Iron", prof, (0, 0, 0), segs=16)
    for k in range(3):
        R = Rz(k * 2 * PI / 3 + PI / 6)
        rod(a, "Iron", R @ Vector((1.07, 0, 0.85)), R @ Vector((1.5, 0, 0.04)), 0.3, 0.06)
    for s in (-1, 1):  # side handle rings
        lathe(a, "Iron", [(0.1 + 0.05 * math.cos(t * PI / 4), 0.05 * math.sin(t * PI / 4)) for t in range(8)], (s * 1.55, 0, 2.15),
              segs=10, M=Rx(PI / 2), closed=True)
    a.cyl("Glow", (0, 0, 2.0), 1.19, 1.19, 0.3, segs=16)
    for x, y, r in ((0.35, 0.2, 0.17), (-0.4, -0.3, 0.13), (0.1, -0.55, 0.1)):
        ball(a, "Glow", (x, y, 2.32), r, 1)
    return a


# ---------------------------------------------------------------- GuildCrest_A  5.4 x 0.4 x 6.4, origin = tip of the shield, front -Y
def shield_outline(w, h, zb, n=8):
    zt, zm = zb + h, zb + h * 0.5
    pts = [(-w / 2, zt), (w / 2, zt)]
    right = [((w / 2) * (1 - math.sin(PI / 2 * k / n) ** 1.7), zm - h * 0.5 * math.sin(PI / 2 * k / n)) for k in range(n + 1)]
    pts += right + [(-x, z) for x, z in reversed(right[:-1])]
    return pts


def crest():
    a = Asset("GuildCrest_A", (160, 0, 0))
    outer = shield_outline(5.4, 6.4, 0.0)
    inner = shield_outline(4.5, 5.4, 0.55)
    prism(a, "Gold", outer, -0.2, 0.2, inner, 0.04)
    prism(a, "ClothBlue", inner, -0.1, 0.15)
    for s in (-1, 1):  # open book
        bx(a, "Cloth", (s * 0.66, -0.1, 3.0), (1.4, 0.06, 1.4), 0.03, Ry(-s * 0.14))
        bx(a, "Paper", (s * 0.64, -0.15, 3.0), (1.22, 0.06, 1.22), 0.02, Ry(-s * 0.14))
    bx(a, "Gold", (0, -0.15, 3.0), (0.12, 0.1, 1.4), 0.02)
    bx(a, "Gold", (0, -0.15, 4.35), (1.7, 0.1, 0.25), 0.04)  # crown
    for x in (-0.65, 0, 0.65):
        a.cyl("Gold", (x, -0.15, 4.45), 0.17, 0.0, 0.5, segs=4)
    bx(a, "Gold", (0, -0.15, 1.7), (0.55, 0.08, 0.55), 0.03, Ry(PI / 4))
    for x, z in ((-2.45, 5.95), (2.45, 5.95), (-2.1, 3.7), (2.1, 3.7), (0, 0.45)):
        ball(a, "Gold", (x, -0.2, z), 0.12, 1, (1, 0.5, 1))
    return a


# ---------------------------------------------------------------- ArcheryTarget_A  5.0 x 1.6 x 7.1, origin = stand centre, face to -Y
def target():
    a = Asset("ArcheryTarget_A", (200, 0, 0))
    for s in (-1, 1):
        rod(a, "Wood", (s * 1.5, -0.4, 0), (s * 1.4, 0.05, 6.3), 0.3, 0.05)
        rod(a, "Wood", (s * 1.55, 0.62, 0), (s * 1.4, 0.05, 6.3), 0.28, 0.05)
    bx(a, "Wood", (0, 0.05, 6.3), (3.2, 0.5, 0.3), 0.07)
    for z in (3.3, 5.4):
        bx(a, "Timber", (0, -0.2, z), (3.2, 0.2, 0.25), 0.04)
    bx(a, "Timber", (0, 0.53, 1.0), (3.2, 0.2, 0.2), 0.04)
    bx(a, "Timber", (0, -0.3, 0.8), (3.2, 0.2, 0.2), 0.04)
    c = (0, -0.35, 4.6)
    a.cyl("Hay", c, 2.45, 2.45, 0.4, segs=32, rx=PI / 2)
    lathe(a, "Canvas", [(2.4 + 0.09 * math.cos(t * PI / 4), 0.09 * math.sin(t * PI / 4)) for t in range(8)], (0, -0.55, 4.6),
          segs=32, M=Rx(PI / 2), closed=True)
    for suf, r, h in (("Cloth", 2.2, 0.07), ("Paper", 1.6, 0.08), ("Cloth", 1.05, 0.09), ("Gold", 0.48, 0.1)):
        a.cyl(suf, (0, -0.7, 4.6), r, r, h, segs=32, rx=PI / 2)
    return a


# ---------------------------------------------------------------- MapKiosk_A  6.0 x 4.6 x 6.8, origin = base centre, table faces -Y
def kiosk():
    a = Asset("MapKiosk_A", (240, 0, 0))
    bx(a, "Cobble", (0, 0, 0.5), (3.4, 2.4, 1.0), 0.15)
    bx(a, "Cobble", (0, 0, 1.55), (3.1, 2.15, 1.1), 0.15)
    bx(a, "Cobble", (0, 0, 2.65), (3.4, 2.4, 1.1), 0.15)
    bx(a, "Timber", (0, -0.1, 3.5), (2.6, 2.0, 0.6), 0.06)  # cradle under the table
    T = Rx(math.radians(28))  # same 28 degree tilt and centre (z 3.8) as the greybox table
    c0 = Vector((0, -0.3, 3.8))

    def tb(suf, lc, size, bevel=0.04):
        bx(a, suf, c0 + T @ Vector(lc), size, bevel, T)

    tb("Wood", (0, 0, 0), (5.8, 3.9, 0.5), 0.12)
    for s in (-1, 1):
        tb("Timber", (s * 2.82, 0, 0.3), (0.16, 3.7, 0.2))
        tb("Timber", (0, s * 1.87, 0.3), (5.64, 0.16, 0.2))
    tb("Paper", (0, 0, 0.3), (5.1, 3.3, 0.1), 0.0)  # the flat parchment (interaction surface)
    for lc, size, rz in (((-1.1, 0.4, 0.36), (1.6, 1.2, 0.04), 0.3), ((0.5, -0.3, 0.36), (1.8, 1.1, 0.04), -0.2),
                         ((1.5, 0.8, 0.36), (1.1, 0.8, 0.04), 0.5)):
        bx(a, "Moss", c0 + T @ Vector(lc), size, 0.0, T @ Rz(rz))
    bx(a, "Water", c0 + T @ Vector((-0.2, -0.95, 0.36)), (1.3, 0.6, 0.04), 0.0, T @ Rz(0.15))
    for lc in ((-1.5, 0.7, 0.4), (-0.8, 0.2, 0.4), (0.2, 0.25, 0.4)):
        lathe(a, "Rock", [(0, 0), (0.22, 0), (0, 0.28)], c0 + T @ Vector(lc), segs=5, M=T)
    for k in range(2):
        bx(a, "Gold", c0 + T @ Vector((2.1, -1.1, 0.37)), (0.8, 0.07, 0.03), 0.0, T @ Rz(PI / 4 + k * PI / 2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            ball(a, "Rune", c0 + T @ Vector((sx * 2.82, sy * 1.87, 0.5)), 0.17, 1)
    for s in (-1, 1):  # posts, top beam, canvas canopy with a scalloped valance
        bx(a, "Timber", (s * 2.6, 2.0, 3.2), (0.5, 0.6, 6.4), 0.07)
        bx(a, "Iron", (s * 2.6, 2.0, 1.2), (0.58, 0.68, 0.2), 0.03)
    bx(a, "Timber", (0, 2.0, 6.3), (5.7, 0.6, 0.6), 0.08)
    C = Rx(math.radians(10))
    c1 = Vector((0, 0.1, 6.3))
    bx(a, "Canvas", c1, (5.6, 4.0, 0.18), 0.05, C)
    for i in range(7):
        bx(a, "Cloth", c1 + C @ Vector((-2.4 + i * 0.8, -2.0, -0.3)), (0.7, 0.1, 0.5), 0.04, C)
    return a


def bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    return (Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))),
            Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts))))


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def main():
    reset()
    groups, allobjs = {}, []
    for mk in (pedestal, sign, shelf, cauldron, crest, target, kiosk):
        a = mk()
        objs = a.finish()
        groups[a.name] = (objs, a.origin)
        allobjs += objs
        bpy.context.view_layer.update()
        lo, hi = bbox(objs)
        lo, hi = lo - a.origin, hi - a.origin
        print(f"== {a.name}: origin x={a.origin.x:g} y={a.origin.y:g}; tris={sum(tris(o) for o in objs)}")
        for o in objs:
            print(f"  {o.name}: tris={tris(o)}")
        print(f"  size studs Roblox XYZ = {hi.x - lo.x:.2f} x {hi.z - lo.z:.2f} x {hi.y - lo.y:.2f}; "
              f"rel origin Roblox X {lo.x:.2f}..{hi.x:.2f}, Y {lo.z:.2f}..{hi.z:.2f}, Z {-hi.y:.2f}..{-lo.y:.2f}")
    bpy.context.view_layer.update()
    check(allobjs)
    export_glb(allobjs, "district_props.glb")
    ref = [o for o in allobjs if o.name == "PotionShelf_A_Timber"]
    lo, hi = bbox(ref)
    print(f"REF PotionShelf_A_Timber glb-space centre Roblox: {(lo.x + hi.x) / 2:.3f}, {(lo.z + hi.z) / 2:.3f}, {-(lo.y + hi.y) / 2:.3f}")

    bpy.ops.mesh.primitive_plane_add(size=300, location=(0, 0, -0.02))
    floor = bpy.context.object
    floor.name = "PreviewFloor"
    floor.data.materials.append(material("Grass"))

    def shot(fname, names, elev, azim, size=(1000, 800), k=1.7):
        mine = [o for n in names for o in groups[n][0]]
        for o in allobjs:
            o.hide_render = o not in mine
        lo, hi = bbox(mine)
        t = (lo + hi) / 2
        floor.location = (t.x, t.y, -0.02)
        d = hi - lo
        render(fname, target=t, distance=max(d.x, d.y, d.z) * k + 2, elev_deg=elev, azim_deg=azim, lens=40, size=size)

    shot("district_props_EnchantPedestal_A.png", ["EnchantPedestal_A"], 14, 30, (800, 1000))
    shot("district_props_HangingSign_A.png", ["HangingSign_A"], 10, 25, (800, 1100), 1.5)
    shot("district_props_PotionShelf_A.png", ["PotionShelf_A"], 12, 20)
    shot("district_props_Cauldron_A.png", ["Cauldron_A"], 24, 30, (900, 800))
    shot("district_props_GuildCrest_A.png", ["GuildCrest_A"], 8, 15, (800, 900))
    shot("district_props_ArcheryTarget_A.png", ["ArcheryTarget_A"], 10, 25, (900, 900))
    shot("district_props_MapKiosk_A.png", ["MapKiosk_A"], 22, 30, (1000, 900))
    # overview: compact the row (after export, so the GLB keeps the 40-stud grid)
    for i, (n, (objs, org)) in enumerate(groups.items()):
        for o in objs:
            o.location = (i * 9.0, 0, 0)
    for o in allobjs:
        o.hide_render = False
    bpy.context.view_layer.update()
    floor.location = (27, 0, -0.02)
    render("district_props_overview.png", target=(27, 0, 3.0), distance=82, elev_deg=14, azim_deg=18, lens=40, size=(2000, 700))


main()

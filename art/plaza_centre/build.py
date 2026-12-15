"""PLAZA_CENTRE kit: NarratorAltar (crystal fountain + floating book) and BloodlinePedestal (Gameeee). Run:
blender -b --python art/plaza_centre/build.py  ->  art/export/plaza_centre.glb + art/renders/plaza_centre_*.png"""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

rnd = random.Random(5)
I4 = Matrix.Identity(4)
SP = 60  # studs between assets in the file


def D(x): return math.radians(x)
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


def lathe(a, sfx, prof, segs=16, c=(0, 0, 0), rot=None, closed=False):
    """Revolve (r, z) points about Z. Profile goes up on the outside (outward normals)."""
    bm = a.bm(sfx)
    rings = []
    for r, z in prof:
        if r < 1e-4:
            rings.append(bm.verts.new((0, 0, z)))
            continue
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / segs), r * math.sin(2 * math.pi * k / segs), z)) for k in range(segs)])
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


def ring(r0, r1, z0, z1, ch=0.15):
    """Closed annulus profile (outside up, top inward, inside down) with chamfered corners."""
    c = min(ch, (r1 - r0) / 2.5, (z1 - z0) / 2.5)
    return [(r1, z0 + c), (r1, z1 - c), (r1 - c, z1), (r0 + c, z1), (r0, z1 - c), (r0, z0 + c), (r0 + c, z0), (r1 - c, z0)]


def disc(r, z0, z1, ch=0.15):
    """Solid disc profile from axis to axis, chamfered rim."""
    return [(0, z0), (r - ch, z0), (r, z0 + ch), (r, z1 - ch), (r - ch, z1), (0, z1)]


def beam(a, sfx, p1, p2, r1, r2=None, segs=8):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    q = Vector((0, 0, 1)).rotation_difference(d)
    m = Matrix.Translation(p1 + d / 2) @ q.to_matrix().to_4x4()
    bm = a.bm(sfx)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2 or r1, depth=d.length, matrix=m)
    a._transform_new(bm, (0, 0, 0), I4)


def prism(a, sfx, pts, y0, y1, bevel=0.06, c=(0, 0, 0), rot=None):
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


def crystal(a, sfx, base, h, r, tilt=(0, 0), segs=6, rz=0):
    """Faceted hexagonal crystal: collar, shaft, shoulder chamfer, point. Base centre at `base`."""
    prof = [(0, 0), (r * 0.8, 0), (r, h * 0.05), (r, h * 0.62), (r * 0.72, h * 0.8), (r * 0.3, h * 0.94), (0, h)]
    lathe(a, sfx, prof, segs=segs, c=base, rot=R(tilt[0], tilt[1], rz))


# ---------------------------------------------------------------- NarratorAltar
def altar(a):
    S = 96
    lathe(a, "DarkStone", ring(11.5, 17, 0, 1.0, 0.25), segs=S, closed=True)                    # foot ring
    lathe(a, "Stone", disc(12.6, 0.8, 2.0, 0.2), segs=S)                                          # basin floor
    lathe(a, "Stone", ring(13, 16, 0.5, 3.5, 0.3), segs=S, closed=True)                          # wall
    lathe(a, "Marble", ring(12.7, 16.5, 3.3, 4.3, 0.35), segs=S, closed=True)                    # rim cap
    lathe(a, "Water", ring(3.3, 13.2, 2.3, 2.6, 0.1), segs=64, closed=True)                      # water
    for k in range(8):                                                                           # rune strips
        th = D(45 * k + 22.5)
        a.box("Rune", (16.05 * math.cos(th), 16.05 * math.sin(th), 1.95), (0.5, 3.4, 1.3), bevel=0.12, rz=th)
    # plinth
    lathe(a, "Stone", [(0, 1.9), (4.1, 1.9), (4.1, 2.4), (3.5, 3.0), (3.5, 8.6), (3.3, 9.2), (0, 9.2)], segs=48)
    for z0 in (4.0, 6.7):
        lathe(a, "Gold", ring(3.3, 3.75, z0, z0 + 0.7, 0.15), segs=48, closed=True)
    lathe(a, "Marble", disc(3.9, 9.0, 10.0, 0.3), segs=48)                                      # cap
    for k in range(4):                                                                           # spouts
        th = D(45 + 90 * k)
        d = Vector((math.cos(th), math.sin(th), 0))
        beam(a, "Gold", d * 3.2 + Vector((0, 0, 5.75)), d * 5.4 + Vector((0, 0, 5.35)), 0.42, 0.34, segs=12)
        beam(a, "Gold", d * 5.3 + Vector((0, 0, 5.37)), d * 5.8 + Vector((0, 0, 5.28)), 0.6, 0.55, segs=12)
    # crystals
    crystal(a, "Rune", (0.4, 0, 9.8), 14.0, 2.3, tilt=(-5, 4), rz=10)
    for k, (ang, h, tl) in enumerate([(30, 8.5, 22), (140, 7.0, 25), (235, 9.2, 20), (320, 6.0, 26)]):
        th = D(ang)
        crystal(a, "Rune", (2.6 * math.cos(th), 2.6 * math.sin(th), 9.8), h, 0.95, tilt=(-tl * math.cos(th) * -1, tl * math.sin(th)), rz=ang)
    # book (local: flat, spine along Y, then tilted 18 deg towards -Y and lifted)
    with Grp(a, (0, 0, 28.4), R(rx=18)):
        bot = lambda x: 0.14 * x
        for s in (-1, 1):
            xs = [0.08 + 6.0 * i / 10 for i in range(11)]
            top = [(s * x, bot(x) + 0.75 + 0.45 * (x / 6) ** 2) for x in xs]
            low = [(s * x, bot(x)) for x in xs]
            pts = (top + low[::-1]) if s > 0 else (top[::-1] + low)
            prism(a, "Paper", pts, -4, 4, bevel=0.07)
            cov = [(s * x, bot(x) - 0.28) for x in [0.0, 3.2, 6.55]] + [(s * 6.55, bot(6.55) + 0.2)] + [(s * x, bot(x) + 0.2) for x in [3.2, 0.0]]
            prism(a, "Cloth", cov if s > 0 else cov[::-1], -4.35, 4.35, bevel=0.1)
        beam(a, "Cloth", (0, -4.35, -0.3), (0, 4.35, -0.3), 0.7, segs=12)
    # loose pages
    for ang, rad, z, rzp, rxp in [(200, 9.5, 29.0, 30, -25), (260, 12.5, 26.8, -20, 15), (115, 10.5, 31.0, 70, -35), (330, 11.5, 28.0, 10, 30)]:
        th = D(ang)
        xs = [-1.6 + 3.2 * i / 6 for i in range(7)]
        top = [(x, 0.5 * (x / 1.6) ** 2 * 0.5 + 0.12) for x in xs]
        low = [(x, 0.5 * (x / 1.6) ** 2 * 0.5) for x in xs]
        prism(a, "Paper", top + low[::-1], -2.2, 2.2, bevel=0.03, c=(rad * math.cos(th), rad * math.sin(th), z), rot=R(rxp, 0, rzp))


# ---------------------------------------------------------------- BloodlinePedestal
def pedestal(a):
    lathe(a, "DarkStone", [(0, 0), (4.5, 0), (4.5, 0.5), (4.2, 0.72), (3.4, 0.72), (3.4, 1.0), (3.15, 1.2), (0, 1.2)], segs=8)
    lathe(a, "MarbleRed", [(0, 1.0), (2.0, 1.0), (2.0, 5.3), (0, 5.3)], segs=24)
    lathe(a, "Gold", ring(1.8, 2.35, 1.0, 2.0, 0.2), segs=24, closed=True)
    lathe(a, "Gold", disc(2.35, 4.8, 5.5, 0.22), segs=24)
    a.ico("NeonRed", (0, 0, 7.2), 1.5, subdiv=2)
    for k in range(3):
        th = D(120 * k + 90)
        d = Vector((math.cos(th), math.sin(th), 0))
        pts = [(1.4, 5.3, 0.4), (1.95, 6.2, 0.36), (2.05, 7.2, 0.3), (1.75, 8.2, 0.2), (1.1, 8.9, 0.08)]
        P = [d * r + Vector((0, 0, z)) for r, z, _ in pts]
        for i in range(len(P) - 1):
            beam(a, "Gold", P[i], P[i + 1], pts[i][2], pts[i + 1][2], segs=8)
        for i in range(1, len(P) - 1):
            a.ico("Gold", P[i], pts[i][2] * 1.02, subdiv=1)


def bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def main():
    reset()
    names = ["NarratorAltar", "BloodlinePedestal"]
    allobjs = []
    for i, (name, fn) in enumerate(zip(names, (altar, pedestal))):
        a = Asset(name, (i * SP, 0, 0))
        fn(a)
        objs = a.finish()
        allobjs += objs
    for o in allobjs:
        bpy.context.view_layer.update()
    check(allobjs)
    for name in names:
        mine = [o for o in allobjs if o.name.startswith(name + "_")]
        lo, hi = bbox(mine)
        tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in mine}
        print(f"ASSET {name}: tris={sum(tris.values())} {tris}")
        print(f"  bbox roblox X={hi.x - lo.x:.2f} H={hi.z - lo.z:.2f} Z={hi.y - lo.y:.2f}; blender lo={tuple(round(v, 2) for v in lo)} hi={tuple(round(v, 2) for v in hi)}; centre roblox=({(lo.x + hi.x) / 2:.2f},{(lo.z + hi.z) / 2:.2f},{-(lo.y + hi.y) / 2:.2f})")
    export_glb(allobjs, "plaza_centre.glb")
    render("plaza_centre_overview.png", target=(30, 0, 12), distance=130, elev_deg=20, azim_deg=0, lens=40, size=(1800, 900))
    for name in names:
        mine = [o for o in allobjs if o.name.startswith(name + "_")]
        for o in allobjs:
            o.hide_render = o not in mine
        lo, hi = bbox(mine)
        dim = max((hi - lo).x, (hi - lo).z * 1.25)
        render(f"plaza_centre_{name}.png", target=(lo + hi) / 2, distance=dim * 1.55 + 6, elev_deg=20, azim_deg=0, lens=40, size=(1000, 900))

main()

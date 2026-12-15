"""WILDS PROPS kit (Gameeee): Barricade_A, RuinCover_A, Bones_A, WarningPost_A, QuestGiver_A, Chest_A, Pinwheel_A. Run:
blender -b --python art/wilds_props/build.py  ->  art/export/wilds_props.glb + art/renders/wilds_props_*.png
Fronts face Blender +Y (= Roblox -Z, the part's LookVector). Origin = bottom centre."""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

rnd = random.Random(21)
I4 = Matrix.Identity(4)


def D(x): return math.radians(x)
def tl(m=2.0): return D(rnd.uniform(-m, m))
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


def beam(a, sfx, p1, p2, r1, r2=None, segs=8):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    q = Vector((0, 0, 1)).rotation_difference(d)
    m = Matrix.Translation(p1 + d / 2) @ q.to_matrix().to_4x4()
    bm = a.bm(sfx)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2 or r1, depth=d.length, matrix=m)
    a._transform_new(bm, (0, 0, 0), I4)


def stake(a, sfx, p1, p2, r, tip=0.9, segs=8):
    """Log with a sharpened end at p2."""
    p1, p2 = Vector(p1), Vector(p2)
    pm = p1 + (p2 - p1) * (1 - tip / (p2 - p1).length)
    beam(a, sfx, p1, pm, r, segs=segs)
    beam(a, sfx, pm, p2, r, 0.05, segs=segs)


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


def skull(a, c, rz=0, s=1.0):
    with Grp(a, c, R(rz=rz)):
        a.ico("Paper", (0, 0, 0.3 * s), 0.4 * s, subdiv=1, scale=(1, 1.1, 0.9))
        a.box("Paper", (0, 0.42 * s, 0.2 * s), (0.34 * s, 0.5 * s, 0.24 * s), bevel=0)
        a.box("Paper", (0, 0.3 * s, 0.05 * s), (0.4 * s, 0.45 * s, 0.1 * s), bevel=0)
        for sx in (-1, 1):
            a.box("Ash", (sx * 0.15 * s, 0.38 * s, 0.36 * s), (0.14 * s, 0.1 * s, 0.14 * s), bevel=0)


# ---------------------------------------------------------------- assets
def barricade(a):
    """6 x 5 x 3 (X, height, depth). Two crossed-log frames carrying three planks and a brace; sharpened stakes."""
    for sx in (-2.45, 2.45):
        for s in (-1, 1):
            stake(a, "Bark", (sx, -s * 1.15, 0.1), (sx, s * 1.15, 4.7), 0.34)
        a.box("Iron", (sx, 0, 2.4), (0.95, 0.95, 0.3), bevel=0.05)
    for z in (1.0, 2.4, 3.8):
        a.box("Timber", (0, 0, z), (5.5, 0.5, 0.8), bevel=0.08, ry=tl(1.5))
    a.box("Timber", (0, 0.45, 2.4), (5.6, 0.25, 0.6), bevel=0.06, ry=-math.atan2(2.8, 5.0))
    for x in (-1.6, 1.6):
        a.box("Iron", (x, 0.45, 2.4 + x * 0.56), (0.3, 0.12, 0.3), bevel=0.03)


def ruin_cover(a):
    """6 x 5 x 3: broken stone wall chunk, top 4.5-5 so a player hides behind it."""
    H = 1.15
    courses = [[-3, -0.6, 1.4, 3], [-3, -1.6, 0.5, 3], [-3, -1.0, 1.2, 3], [-1.6, 0.6, 3.0]]
    for i, xs in enumerate(courses):
        for x0, x1 in zip(xs, xs[1:]):
            d = 3.0 - rnd.uniform(0, 0.25)
            a.box("DarkStone" if (i + int(x0)) % 3 == 0 else "Cobble", ((x0 + x1) / 2, rnd.uniform(-1, 1) * (3 - d) / 2, i * H + H / 2),
                  (x1 - x0, d, H), bevel=0.12)
    a.box("Cobble", (-0.6, 0, 4.55 + 0.22), (2.2, 2.5, 0.45), bevel=0.1, rz=D(4))
    for x, y in ((-2.6, -1.1), (2.6, 1.1)):
        a.ico("Rock", (x, y, 0.3), 0.55, subdiv=1, scale=(1, 1, 0.7), jitter=0.2, seed=x)
    a.ico("Moss", (1.0, 0, 3.4 + 1.1 + 0.05), 0.8, subdiv=1, scale=(1.3, 1.6, 0.2), jitter=0.2, seed=2)


def bone(a, p1, p2, r):
    beam(a, "Paper", p1, p2, r, segs=5)
    d = (Vector(p2) - Vector(p1)).normalized()
    for p, sg in ((p1, 1), (p2, -1)):
        p = Vector(p)
        beam(a, "Paper", p - d * 0.04 * sg, p + d * 0.22 * sg, r * 1.7, r * 1.4, segs=5)


def bones(a):
    """3 x 0.5 x 3 scatter: five long bones, two rib arcs, two skulls."""
    for (x0, y0, x1, y1, r) in ((-1.4, -0.9, -0.2, -1.1, 0.09), (0.2, -1.4, 1.3, -0.5, 0.08), (-1.2, 0.5, -0.3, 1.2, 0.09),
                                (0.4, 0.2, 1.4, 0.9, 0.07), (-0.4, -0.2, 0.5, -0.5, 0.07)):
        bone(a, (x0, y0, 0.14), (x1, y1, 0.14), r)
    for x, y, ang in ((-0.6, 1.2, 20), (0.9, 1.2, -35)):
        with Grp(a, (x, y, 0), R(rz=ang)):
            pts = [(-0.5, 0.0, 0.1), (-0.3, 0.0, 0.32), (0.3, 0.0, 0.32), (0.5, 0.0, 0.1)]
            for p, q in zip(pts, pts[1:]):
                beam(a, "Paper", p, q, 0.06, segs=4)
    skull(a, (-1.1, -0.2, 0), rz=160, s=1.0)
    skull(a, (1.1, 0.4, 0), rz=-30, s=0.85)


def warning_post(a):
    """Post 1.5 x 12 + crossbar at 10.6, torn cloth, skull on top (centre z 12.7). Skull and cloth face +Y."""
    a.ico("Rock", (0, 0, 0.3), 1.3, subdiv=1, scale=(1.2, 1.2, 0.45), jitter=0.2, seed=3)
    for i in range(3):
        t = D(i * 120 + 20)
        a.ico("Rock", (math.cos(t) * 1.3, math.sin(t) * 1.3, 0.3), 0.55, subdiv=1, scale=(1, 1, 0.6), jitter=0.2, seed=i)
    beam(a, "Timber", (0, 0, 0.3), (0, 0, 12.0), 0.78, 0.62, segs=8)
    for z in (1.2, 5.5, 9.2):
        beam(a, "Iron", (0, 0, z), (0, 0, z + 0.3), 0.82, segs=8)
    a.box("Timber", (0, 0, 10.6), (3.8, 0.4, 0.4), bevel=0.08)
    beam(a, "Iron", (0, -0.2, 10.4), (0, 0.5, 10.4), 0.1, segs=4)
    for x, top, h, w, rz in ((1.5, 10.4, 3.4, 1.0, 11), (-1.3, 10.4, 1.7, 0.7, -8)):
        pts = [(-w / 2, 0), (w / 2, 0), (w / 2 + 0.05, -h * 0.55), (w * 0.15, -h * 0.75), (w * 0.3, -h), (-w * 0.1, -h * 0.8), (-w / 2, -h * 0.5)]
        prism(a, "Cloth", pts, -0.04, 0.04, bevel=0, c=(x, 0.02, top), rot=R(ry=-rz * 0.3))
    a.box("Timber", (0, 0, 12.0), (0.9, 0.9, 0.2), bevel=0.05)
    skull(a, (0, 0.0, 12.0), rz=0, s=1.7)
    a.cyl("Iron", (0, 0, 12.0), 0.1, 0.1, 0.2, segs=4)


def quest_giver(a):
    """Hooded hunter 2 x 6 x 2, faces +Y, staff in the figure's left hand (+X). Static prop."""
    g = "ClothGreen"
    a.cyl(g, (0, 0, 0.5), 1.0, 0.64, 3.0, segs=16)
    a.cyl("Canvas", (0, 0, 0.4), 1.05, 1.0, 0.3, segs=16)  # hem trim
    for k in range(8):  # cloak folds
        t = D(k * 45 + 22)
        beam(a, g, (math.cos(t) * 1.0, math.sin(t) * 1.0, 0.7), (math.cos(t) * 0.66, math.sin(t) * 0.66, 3.35), 0.1, segs=5)
    a.cyl(g, (0, 0, 3.2), 0.86, 0.5, 0.9, segs=12)       # mantle
    a.cyl("Canvas", (0, 0, 3.0), 0.9, 0.86, 0.3, segs=12)  # mantle trim
    a.ico(g, (0, 0, 4.55), 0.6, subdiv=2, scale=(1, 1.05, 1.15))  # hood
    a.cyl(g, (0, -0.2, 5.1), 0.4, 0.03, 1.0, segs=8, rx=D(-25))  # hood tip drooping back
    a.box("Ash", (0, 0.48, 4.5), (0.55, 0.35, 0.5), bevel=0.05)
    for sx in (-1, 1):
        a.box("Glow", (sx * 0.14, 0.68, 4.55), (0.12, 0.1, 0.08), bevel=0)
    for sx in (-1, 1):
        a.box("Timber", (sx * 0.4, 0.25, 0.35), (0.65, 0.9, 0.7), bevel=0.12)
    a.cyl("Timber", (0, 0, 2.3), 0.83, 0.83, 0.3, segs=12)  # belt
    a.box("Gold", (0, 0.84, 2.45), (0.3, 0.1, 0.3), bevel=0.02)
    a.box("Timber", (0.6, 0.72, 2.1), (0.4, 0.3, 0.5), bevel=0.06)  # pouch
    beam(a, g, (0.75, 0, 3.7), (0.9, 0.45, 2.7), 0.27, segs=8)
    beam(a, g, (-0.75, 0, 3.7), (-0.9, 0.15, 2.35), 0.27, segs=8)
    a.box("Plaster", (0.9, 0.5, 2.6), (0.42, 0.42, 0.38), bevel=0.08)
    a.box("Plaster", (-0.9, 0.2, 2.2), (0.4, 0.4, 0.36), bevel=0.08)
    beam(a, "Wood", (0.9, 0.5, 0.0), (0.9, 0.5, 5.7), 0.13, segs=6)
    for z in (5.45, 5.7):
        a.cyl("Iron", (0.9, 0.5, z), 0.22, 0.22, 0.12, segs=6)
    a.ico("Glow", (0.9, 0.5, 5.95), 0.2, subdiv=1)
    with Grp(a, (-0.2, 0, 0), R(ry=-12)):  # bow on the back, string side toward the back
        pts = [(-0.85 - 0.4 * (1 - t * t), 3.2 + 1.6 * t) for t in (-1, -0.66, -0.33, 0, 0.33, 0.66, 1)]
        for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
            beam(a, "Wood", (0, y0, z0), (0, y1, z1), 0.1, segs=5)
        beam(a, "Paper", (0, -0.85, 1.6), (0, -0.85, 4.8), 0.025, segs=3)
    with Grp(a, (0.35, -0.8, 2.3), R(rx=-12)):  # quiver with feathered arrows
        a.cyl("Timber", (0, 0, 0), 0.22, 0.26, 1.6, segs=8)
        a.cyl("Cloth", (0, 0, 1.55), 0.15, 0.15, 0.5, segs=6)


def chest(a):
    """4 x 3 x 3 (X, height, depth): plank body, barrel lid, iron bands, lock on the +Y front."""
    for i in range(3):
        a.box("Timber", (0, 0, 0.3 + i * 0.6), (3.8, 2.8, 0.58), bevel=0.06)
    arc = [(math.cos(D(a_)) * 1.4, 1.8 + math.sin(D(a_)) * 1.15) for a_ in range(180, -1, -30)]
    prism(a, "Wood", [(-1.4, 1.8)] + arc[1:-1] + [(1.4, 1.8)], -1.9, 1.9, bevel=0.1, rot=R(rz=90))
    for x in (-1.2, 1.2):
        a.box("Iron", (x, 0, 0.9), (0.42, 3.0, 1.9), bevel=0.05)
        pts = [(math.cos(D(a_)) * 1.5, 1.8 + math.sin(D(a_)) * 1.22) for a_ in range(180, -1, -30)]
        prism(a, "Iron", pts, x - 0.2, x + 0.2, bevel=0.04, rot=R(rx=90) @ I4) if False else None
        with Grp(a, (x, 0, 0), R(rz=0)):
            for p, q in zip(arc, arc[1:]):
                beam(a, "Iron", (0, -p[0] * 1.07, p[1] + 0.06), (0, -q[0] * 1.07, q[1] + 0.06), 0.16, segs=4)
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.box("Iron", (sx * 1.95, sy * 1.45, 0.45), (0.2, 0.2, 0.9), bevel=0.03)
    a.box("Gold", (0, 1.5, 1.85), (0.7, 0.2, 0.8), bevel=0.05)
    a.box("Iron", (0, 1.62, 1.8), (0.14, 0.06, 0.28), bevel=0)


def pinwheel(a):
    """Post 1.5 x 9; hub at Roblox (+0.9 east, 8.4 up, 0): spin axis = X. One ClothBlue mesh (hub + 4 blades) is the spinner."""
    a.ico("Rock", (0, 0, 0.3), 1.1, subdiv=1, scale=(1, 1, 0.5), jitter=0.2, seed=5)
    beam(a, "Wood", (0, 0, 0.2), (0, 0, 9.0), 0.75, 0.6, segs=10)
    for z in (1.0, 4.0):
        beam(a, "Iron", (0, 0, z), (0, 0, z + 0.25), 0.8, segs=10)
    a.ico("Wood", (0, 0, 9.0), 0.62, subdiv=1, scale=(1, 1, 0.6))
    beam(a, "Iron", (0.3, 0, 8.4), (1.25, 0, 8.4), 0.13, segs=6)   # axle sticking out through the hub
    a.box("Iron", (0.45, 0, 8.4), (0.5, 0.45, 0.45), bevel=0.05)  # bracket
    a.cyl("ClothBlue", (0.9, 0, 8.4), 0.4, 0.4, 0.3, segs=10, ry=D(90)) if False else None
    with Grp(a, (0.9, 0, 8.4), I4):
        a.cyl("ClothBlue", (-0.3, 0, 0), 0.4, 0.4, 0.6, segs=10, ry=D(90))
        for k in range(4):
            prism(a, "ClothBlue", [(0.3, 0), (2.9, 0), (2.9, 1.2), (0.3, 0.4)], -0.05, 0.05, bevel=0, rot=R(rx=90 * k) @ R(rz=90))
    for z in (6.2,):
        a.box("Cloth", (0, 0, z), (0, 0, 0), bevel=0) if False else None
    for z, dx in ((6.5, 0.0),):
        pts = [(-0.3, 0), (0.3, 0), (0.45, -1.3), (0.1, -1.0), (-0.3, -1.6)]
        prism(a, "Cloth", pts, -0.04, 0.04, bevel=0, c=(0.0, 0.79, 7.2), rot=R(rz=90))


NAMES = ["Barricade_A", "RuinCover_A", "Bones_A", "WarningPost_A", "QuestGiver_A", "Chest_A", "Pinwheel_A"]
ASSETS = [barricade, ruin_cover, bones, warning_post, quest_giver, chest, pinwheel]
SP = 14


def main():
    reset()
    allobjs = []
    for i, (name, fn) in enumerate(zip(NAMES, ASSETS)):
        a = Asset(name, (i * SP, 0, 0))
        fn(a)
        objs = a.finish()
        for o in objs:
            print(f"  {o.name}: tris={sum(len(p.vertices) - 2 for p in o.data.polygons)}")
        allobjs += objs
    check(allobjs)
    for o in allobjs:
        if o.name == "Barricade_A_Timber":
            pts = [o.matrix_world @ Vector(c) for c in o.bound_box]
            c = sum(pts, Vector()) / 8
            print(f"REFCENTRE {o.name} roblox=({c.x:.3f}, {c.z:.3f}, {-c.y:.3f})")
    export_glb(allobjs, "wilds_props.glb")
    render("wilds_props_overview.png", target=(SP * 3, 0, 3), distance=120, elev_deg=15, azim_deg=0, lens=40, size=(1800, 700))
    for name in NAMES:
        mine = [o for o in allobjs if o.name.startswith(name + "_")]
        for o in allobjs:
            o.hide_render = o not in mine
        pts = [o.matrix_world @ Vector(c) for o in mine for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        print(f"BBOX {name} blender-size x={hi.x - lo.x:.2f} y={hi.y - lo.y:.2f} z={hi.z - lo.z:.2f} x[{lo.x - mine[0].location.x:.2f},{hi.x - mine[0].location.x:.2f}] y[{lo.y:.2f},{hi.y:.2f}] z[{lo.z:.2f},{hi.z:.2f}]")
        dim = max((hi - lo).x, (hi - lo).y * 0.7, (hi - lo).z * 1.25)
        render(f"wilds_props_{name}.png", target=(lo + hi) / 2, distance=dim * 1.55 + 6, elev_deg=18, azim_deg=24, lens=40, size=(1000, 800))


main()

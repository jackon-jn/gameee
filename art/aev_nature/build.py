"""Aevrathos nature kit: OakA, OakB, OakC, BirchA, PineA, BushA, BushB, RockA, RockB, RockC, GrassTuft. Origin = base centre on the
ground (z=0); trunks and rocks sink ~1 stud. Row of origins x = 0, 40, 80, ... (y = 0).
Run: blender -b --python art/aev_nature/build.py -> art/export/aev_nature.glb + renders art/renders/aev_nature_*.png
Prints per-mesh tris + GLB-space bbox centre and the AevNatureKit Luau table."""
import bpy, bmesh, math, os, sys
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render  # noqa: E402
import geo  # noqa: E402

PI, RAD = math.pi, math.radians


def rough(a, suffix, fn, amt, seed):
    """Runs fn() (adds geometry to a's `suffix` mesh) then noise-displaces only the new verts: faceted rocks, lumpy cones."""
    bm = a.bm(suffix)
    before = set(bm.verts)
    fn()
    geo.jitter([v for v in bm.verts if v not in before], amt, seed)


def clump(a, suffix, c, r, sub=1, sz=0.85, jit=0.2, seed=0):
    a.ico(suffix, c, r, sub, (1, 1, sz), jit, seed)


def trunk(a, r0, r1, h, lean=0.0, flare=2.0):
    """Bark trunk from z=-1 with a root flare, optionally leaning towards +x. Returns the top point."""
    a.cyl("Bark", (0, 0, -1), r0 * flare, r0, 3.2, 8)
    a.cyl("Bark", (0, 0, 1.2), r0, r1, h - 1.2, 8, ry=RAD(lean))
    return (math.sin(RAD(lean)) * (h - 1.2), 0, h)


def branch(a, z, az, tilt, r, L):
    a.cyl("Bark", (0, 0, z), r, r * 0.45, L, 6, rz=RAD(az), ry=RAD(tilt))


def tree(a, seed, tr, trunk_h, lean, clumps, branches, leaf="Leaf", subs=None):
    dx = trunk(a, tr, tr * 0.72, trunk_h, lean)[0]
    for z, az, tilt, r, L in branches:
        branch(a, z, az, tilt, r, L)
    for i, (x, y, z, r, sub, sz) in enumerate(clumps):
        clump(a, leaf, (x + dx, y, z), r, sub + 1, sz, 0.2, seed + i)


def build_oak_a(a):
    tree(a, 1, 1.1, 11, 0, [(0, 0, 17.4, 5.2, 2, .85), (-4, 1, 14.4, 4.3, 1, .85), (4.2, -1, 14.6, 4.2, 1, .85),
                            (0.5, 4.3, 15.8, 4.2, 1, .85), (-0.5, -4.2, 16.4, 4.0, 1, .85), (-1.5, 0.5, 19.4, 3.4, 1, .85)],
         [(7, 20, 38, .55, 5.2), (8, 150, 38, .5, 5.0), (7.5, 260, 38, .5, 5.0)])


def build_oak_b(a):
    tree(a, 11, 1.0, 14, 5, [(0, 0, 20.4, 4.6, 2, .95), (-2.6, 1, 17.4, 3.6, 1, .9), (2.8, -1, 17.8, 3.6, 1, .9),
                             (0.3, 2.4, 19.2, 3.4, 1, .9), (0, -0.5, 23.2, 3.3, 1, .9)],
         [(10, 100, 30, .45, 4.2), (11, 280, 30, .45, 4.2)])


def build_oak_c(a):
    tree(a, 21, 0.8, 6.5, 0, [(0, 0, 10.2, 3.7, 2, .85), (-2.6, 0.5, 8.6, 3.0, 1, .85), (2.6, -0.5, 8.9, 3.0, 1, .85),
                              (0.2, 0.3, 12.0, 2.4, 1, .85)],
         [(4.6, 60, 35, .38, 3.6)])


def build_birch(a):
    tree(a, 31, 0.6, 11.5, 3, [(0, 0, 14.4, 3.7, 2, .9), (-2.5, 0.8, 11.9, 2.9, 1, .9), (2.6, -0.8, 12.4, 2.9, 1, .9),
                               (0.2, 0.3, 16.6, 2.4, 1, .9)],
         [(8, 30, 28, .3, 3.6), (9, 200, 28, .28, 3.4)], leaf="LeafGold")


def build_pine(a):
    a.cyl("Bark", (0, 0, -1), 1.6, 1.1, 5, 8)
    z = 2.5
    for r, h, i in ((6.2, 8.0, 0), (5.0, 7.5, 1), (3.8, 7.0, 2), (2.5, 6.5, 3)):
        prof = [(0, z + h), (r * 0.45, z + h * 0.55), (r * 0.8, z + h * 0.2), (r, z), (r * 0.55, z - 0.7)]
        rough(a, "LeafDark", lambda: geo.lathe(a, "LeafDark", (0, 0, 0), prof, 12), 0.35, 40 + i)
        z += h * 0.62


def build_bush_a(a):
    for i, (x, y, z, r, sub) in enumerate(((0, 0, 1.1, 1.9, 2), (-1.6, 0.4, 0.8, 1.4, 2), (1.7, -0.3, 0.8, 1.4, 2), (0.2, 1.5, 0.7, 1.2, 2))):
        clump(a, "Leaf", (x, y, z), r, sub, 0.8, 0.22, 50 + i)


def build_bush_b(a):
    for i, (x, y, z, r, sub) in enumerate(((0, 0, 0.9, 1.5, 2), (-1.0, 0.5, 0.6, 1.0, 2), (1.1, -0.4, 0.6, 1.0, 2))):
        clump(a, "Leaf", (x, y, z), r, sub, 0.85, 0.2, 60 + i)
    for k, (x, y, z) in enumerate(((0.5, 0.2, 2.2), (-0.7, -0.5, 1.7), (1.3, -0.3, 1.5), (-1.2, 0.7, 1.7), (0.1, 0.8, 1.8), (0.6, -1.0, 1.4))):
        a.cyl("LeafGold", (x, y, z), 0.28, 0.2, 0.22, 6, rx=RAD(15 * k - 30), ry=RAD(20 - 8 * k))


def build_rock_a(a):
    rough(a, "Rock", lambda: a.ico("Rock", (0, 0, 0.8), 2.1, 3, (1, .9, .8)), 0.25, 70)
    clump(a, "LeafDark", (0.1, 0, 2.05), 1.35, 2, 0.3, 0.2, 71)


def build_rock_b(a):
    rough(a, "Rock", lambda: a.cyl("Rock", (0, 0, -1), 4.3, 3.7, 2.7, 9), 0.4, 72)
    clump(a, "LeafDark", (0, 0, 1.7), 3.1, 2, 0.22, 0.15, 73)


def build_rock_c(a):
    for i, (x, y, z, r, sz) in enumerate(((0, 0, 0.3, 1.4, .8), (2.3, 0.9, 0.0, 1.0, .75), (-1.6, 1.7, -0.1, 0.8, .8))):
        rough(a, "Rock", lambda: a.ico("Rock", (x, y, z), r, 2, (1, .9, sz)), 0.25, 74 + i)
    clump(a, "Grass", (0, 0, 1.2), 0.9, 2, 0.25, 0.1, 78)


def build_grass(a):
    for i in range(12):
        ang = 2 * PI * i / 12 + (i % 3) * 0.2
        d = 0.35 + 0.35 * (i % 3)
        a.cyl("Grass", (d * math.cos(ang), d * math.sin(ang), 0), 0.13, 0.02, 1.0 + 0.25 * ((i * 5) % 3), 3, rz=ang + PI / 2, ry=RAD(14 + 6 * (i % 4)))


ASSETS = [("OakA", build_oak_a), ("OakB", build_oak_b), ("OakC", build_oak_c), ("BirchA", build_birch), ("PineA", build_pine),
          ("BushA", build_bush_a), ("BushB", build_bush_b), ("RockA", build_rock_a), ("RockB", build_rock_b), ("RockC", build_rock_c),
          ("GrassTuft", build_grass)]
STEP = 40

reset()
objs = []
for i, (name, fn) in enumerate(ASSETS):
    a = Asset(name, (STEP * i, 0, 0))
    fn(a)
    objs += a.finish()
ok = check(objs)
export_glb(objs, "aev_nature.glb")


def bbox_c(o):
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return (mn + mx) / 2


print("---- per mesh: name tris bbox-centre (GLB coords: x, z, -y)")
tot = {}
for o in objs:
    c = bbox_c(o)
    t = sum(len(p.vertices) - 2 for p in o.data.polygons)
    tot[o.name.split("_")[0]] = tot.get(o.name.split("_")[0], 0) + t
    print(f"{o.name}: tris={t} centre=({c.x:.3f}, {c.z:.3f}, {-c.y:.3f})")
print("---- per asset totals:", ", ".join(f"{k}={v}" for k, v in tot.items()))
c = bbox_c(next(o for o in objs if o.name == "OakA_Bark"))
print("---- Luau table")
print('AevNatureKit = { ref = "OakA_Bark", centre = Vector3.new(%.3f, %.3f, %.3f), origins = { %s } }' % (
    c.x, c.z, -c.y, ", ".join(f"{n} = {{ {STEP * i}, 0 }}" for i, (n, _) in enumerate(ASSETS))))

render("aev_nature_overview.png", target=(200, 0, 9), distance=430, elev_deg=12, azim_deg=0, lens=40, size=(2400, 700))
render("aev_nature_oaka.png", target=(0, 0, 10), distance=62, elev_deg=14, azim_deg=25, size=(1000, 900))
render("aev_nature_pinea.png", target=(160, 0, 11), distance=58, elev_deg=14, azim_deg=25, size=(1000, 900))
render("aev_nature_rocks.png", target=(340, 0, 1.5), distance=44, elev_deg=22, azim_deg=25, size=(1200, 700))
sys.exit(1 if ok else 0)

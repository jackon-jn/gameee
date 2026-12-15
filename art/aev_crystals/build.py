"""Aevrathos crystal grove kit: CrystalSpire, CrystalShard, OreNode. Hex-prism crystals with pointed tips on rock bases,
replacing the grove's plain boxes. Origin = base centre on the ground (z=0); origins x = 0, 40, 70, y = 0.
Run: blender -b --python art/aev_crystals/build.py -> art/export/aev_crystals.glb + render art/renders/aev_crystals.png
Prints per-mesh tris + GLB-space bbox centre and the AevCrystalKit Luau table."""
import math, os, sys
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render  # noqa: E402

RAD = math.radians


def crystal(a, base, r, h, lean=0.0, heading=0.0, twist=0.0):
    """Hex prism (slightly tapered) with a six-sided point, leaning `lean` degrees towards `heading`."""
    rot = Matrix.Rotation(RAD(heading), 4, 'Z') @ Matrix.Rotation(RAD(lean), 4, 'Y') @ Matrix.Rotation(RAD(twist), 4, 'Z')
    rx, ry, rz = rot.to_euler('XYZ')  # Asset.cyl applies Rz @ Ry @ Rx, the same order
    a.cyl("Crystal", base, r, r * 0.88, h, 6, rz=rz, ry=ry, rx=rx, cap=False)  # open ends: the foot sits in rock, the tip closes the top
    top = Vector(base) + rot @ Vector((0, 0, h))
    a.cyl("Crystal", tuple(top), r * 0.88, 0, r * 2.2, 6, rz=rz, ry=ry, rx=rx, cap=False)


def build_spire(a):
    a.ico("Rock", (0, 0, 0.5), 6.5, 2, (1.35, 1.25, 0.42), 0.25, 11)
    crystal(a, (0, 0, 0), 3.2, 23, lean=6, heading=40, twist=10)
    for i, (r, h, lean) in enumerate(((2.0, 15, 24), (1.5, 10, 32), (1.8, 12, 20), (1.2, 8, 38), (1.6, 11, 28), (1.1, 6, 42))):
        hd = 60 * i + 17 * math.sin(i * 2.3)
        d = 2.6 + 0.6 * math.sin(i * 1.7)
        crystal(a, (d * math.cos(RAD(hd)), d * math.sin(RAD(hd)), 0), r, h, lean, hd, twist=13 * i)


def build_shard(a):
    a.ico("Rock", (0, 0, 0.2), 1.6, 2, (1.3, 1.1, 0.45), 0.25, 21)
    crystal(a, (0, 0, 0), 0.75, 4.2, lean=8, heading=200)
    crystal(a, (0.7, 0.3, 0), 0.5, 2.8, lean=30, heading=20, twist=20)
    crystal(a, (-0.5, 0.6, 0), 0.42, 2.0, lean=36, heading=130, twist=35)


def build_ore(a):
    a.ico("Rock", (0, 0, 1.1), 1.9, 2, (1.15, 0.95, 0.8), 0.3, 31)
    crystal(a, (0.6, 0.2, 1.6), 0.38, 1.3, lean=40, heading=15)
    crystal(a, (-0.5, 0.5, 1.8), 0.32, 1.0, lean=30, heading=140, twist=25)
    crystal(a, (0.1, -0.7, 1.4), 0.28, 0.9, lean=48, heading=260, twist=40)


ASSETS = [("CrystalSpire", build_spire, 0), ("CrystalShard", build_shard, 40), ("OreNode", build_ore, 70)]

reset()
objs = []
for name, fn, ox in ASSETS:
    a = Asset(name, (ox, 0, 0))
    fn(a)
    objs += a.finish()
ok = check(objs)
export_glb(objs, "aev_crystals.glb")


def bbox_c(o):
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return (mn + mx) / 2


print("---- per mesh: name tris bbox-centre (GLB coords: x, z, -y)")
for o in objs:
    c = bbox_c(o)
    print(f"{o.name}: tris={sum(len(p.vertices) - 2 for p in o.data.polygons)} centre=({c.x:.3f}, {c.z:.3f}, {-c.y:.3f})")
c = bbox_c(next(o for o in objs if o.name == "CrystalSpire_Rock"))
print("---- Luau table")
print('AevCrystalKit = { ref = "CrystalSpire_Rock", centre = Vector3.new(%.3f, %.3f, %.3f), origins = { %s } }' % (
    c.x, c.z, -c.y, ", ".join(f"{n} = {{ {ox}, 0 }}" for n, _, ox in ASSETS)))

render("aev_crystals.png", target=(35, 0, 6), distance=95, elev_deg=14, azim_deg=-70, lens=40, size=(1400, 700))
sys.exit(1 if ok else 0)

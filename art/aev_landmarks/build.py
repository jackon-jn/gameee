"""Aevrathos far landmarks kit: Volcano, Castle, WorldTree. Seen from 1000+ studs, so big readable silhouettes and few tris.
Origin = base centre where it meets the ground (z=0); origins x = 0 (Volcano), 1300 (Castle), 2300 (WorldTree), y = 0.
Blender +Y is the front (Roblox local -Z). The Volcano's lava flows face Blender (+x, -y), towards the hub once placed.
Run: blender -b --python art/aev_landmarks/build.py -> art/export/aev_landmarks.glb + renders art/renders/aev_landmarks_*.png
Prints per-mesh tris + GLB-space bbox centre and the AevLandmarksKit Luau table."""
import bpy, bmesh, math, os, sys
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render  # noqa: E402
import geo  # noqa: E402

PI, RAD = math.pi, math.radians


# ---------------------------------------------------------------- Volcano: concave cone, radial gullies, lava flows
V_SEGS, V_H, V_R0, V_RIM = 56, 400.0, 520.0, 110.0


def v_mod(theta):
    """Radius multiplier round the cone: radial ridges and gullies, the same top to bottom."""
    return 1 + 0.05 * math.sin(9 * theta + 1.3 * math.sin(2 * theta)) + 0.025 * math.sin(23 * theta + 0.7)


def v_radius(z):
    return V_RIM + (V_R0 - V_RIM) * max(0.0, (V_H - z) / (V_H + 30)) ** 1.45


def build_volcano(a):
    mod = lambda j: v_mod(2 * PI * j / V_SEGS)  # noqa: E731
    lower = [(v_radius(z), z) for z in (-30, 0, 40, 90, 150)]
    upper = [(v_radius(z), z) for z in (150, 210, 270, 330, 375, 400)] + [(V_RIM - 6, 405), (V_RIM - 18, 392), (0, 380)]
    geo.lathe(a, "Rock", (0, 0, 0), lower, V_SEGS, mod=mod)
    geo.lathe(a, "DarkStone", (0, 0, 0), upper, V_SEGS, mod=mod)
    a.cyl("Lava", (0, 0, 380), V_RIM - 16, V_RIM - 16, 6, 24)
    # lava flows down the face that looks at the hub: ribbons laid on the cone, wider lower down
    for k, (deg, bottom) in enumerate(((300, 140), (318, 60), (338, 200))):
        for z0, z1, w in ((398, 260, 7), (262, bottom, 12)):
            path = []
            steps = 8
            for i in range(steps + 1):
                z = z0 + (z1 - z0) * i / steps
                th = RAD(deg + 4 * math.sin(i * 0.9 + k))
                r = v_radius(z) * max(v_mod(th - 2 * PI / V_SEGS), v_mod(th), v_mod(th + 2 * PI / V_SEGS)) + 4
                path.append((r * math.cos(th), r * math.sin(th), z))
            geo.sweep(a, "Lava", path, [(-w, 0), (w, 0), (w * 0.6, 3), (-w * 0.6, 3)])
    # boulder outcrops round the foot break the perfect circle
    for i in range(9):
        th = 2 * PI * i / 9 + 0.3 * math.sin(i * 2.1)
        r = V_R0 * 0.93
        a.ico("Rock", (r * math.cos(th), r * math.sin(th), 10), 38 + 14 * math.sin(i * 1.7), 1, (1.4, 1.0, 0.75), 0.25, 200 + i)


# ---------------------------------------------------------------- Castle: white walls, round towers, blue cone roofs
def merlons(a, cx, cy, length, rz, top):
    n = int(length // 6)
    for i in range(n):
        if i % 2 == 0:
            off = -length / 2 + 3 + 6 * i
            a.box("WhiteStone", (cx + off * math.cos(rz), cy + off * math.sin(rz), top + 1.75), (4.2, 4.2, 3.5), 0.3, rz=rz)


def tower(a, x, y, r, h, rise, finial=True):
    a.cyl("WhiteStone", (x, y, -6), r * 1.12, r, h + 6, 14)
    a.cyl("WhiteStone", (x, y, h - 1), r + 1.4, r + 1.4, 3, 14)  # machicolation band
    geo.cone_roof(a, "RoofBlue", (x, y, h + 2), r + 0.6, rise, segs=12, overhang=1.2, thickness=0.8, rows=2, row_step=0.5)
    if finial:
        a.cyl("Gold", (x, y, h + 2 + rise - 0.5), 0.6, 0.3, 7, 6)
    for k in range(3):  # arrow-slit windows that light up at night
        th = RAD(90 + 120 * k)
        a.box("Glass", (x + r * math.cos(th), y + r * math.sin(th), h * 0.55 + 6 * k), (1.4, 1.0, 4.5), 0.1, rz=th + PI / 2)


def build_castle(a):
    W, H = 120, 24  # curtain wall square and height
    a.ico("Rock", (0, 0, -14), 92, 2, (1, 1, 0.22), 0.18, 300)  # rocky plinth sunk into the shelf
    for (cx, cy, rz) in ((0, W / 2, 0), (0, -W / 2, 0), (W / 2, 0, PI / 2), (-W / 2, 0, PI / 2)):
        a.box("WhiteStone", (cx, cy, H / 2 - 4), (W, 6, H + 8), 0.4, rz=rz)
        merlons(a, cx, cy, W, rz, H)
    for sx in (-1, 1):
        for sy in (-1, 1):
            tower(a, sx * W / 2, sy * W / 2, 9, 60, 26)
    # gatehouse on the front (+Y): two drum towers and an arch with a gate
    for sx in (-1, 1):
        tower(a, sx * 11, W / 2 + 4, 7, 40, 18, finial=False)
    geo.arch(a, "WhiteStone", (0, W / 2 + 4, 8), 14, 7, 10, 3, 0, segs=10)
    a.box("WhiteStone", (0, W / 2 + 4, 26), (22, 10, 18), 0.3)
    merlons(a, 0, W / 2 + 8.5, 22, 0, 35)
    a.box("Timber", (0, W / 2 + 3.5, 8), (12, 1, 16), 0.2)
    # keep: a tall block with corner turrets and the central spire
    a.box("WhiteStone", (0, -6, 35), (46, 46, 70), 0.6)
    merlons(a, 0, 17, 46, 0, 70)
    merlons(a, 0, -29, 46, 0, 70)
    merlons(a, 23, -6, 46, PI / 2, 70)
    merlons(a, -23, -6, 46, PI / 2, 70)
    for sx in (-1, 1):
        for sy in (-1, 1):
            tower(a, sx * 23, -6 + sy * 23, 5, 82, 16, finial=False)
    tower(a, 0, -6, 13, 108, 42)
    for side in range(4):  # rows of lit windows on the keep faces
        rz = PI / 2 * side
        n = Vector((math.sin(rz), math.cos(rz), 0))
        for row in (28, 44, 58):
            for col in (-12, 0, 12):
                p = Vector((0, -6, row)) + n * 23.2 + Vector((math.cos(rz), -math.sin(rz), 0)) * col
                a.box("Glass", tuple(p), (3.2, 0.8, 6), 0.1, rz=-rz)
    # long blue banners on the front wall and the keep
    for x in (-36, -20, 20, 36):
        a.box("ClothBlue", (x, W / 2 + 3.4, 12), (6, 0.4, 16), 0.05)
        a.box("Gold", (x, W / 2 + 3.6, 20.5), (7, 0.8, 0.8), 0.1)
    for x in (-12, 12):
        a.box("ClothBlue", (x, 17.6, 50), (7, 0.4, 22), 0.05)


# ---------------------------------------------------------------- WorldTree: roots, fluted trunk, golden canopy, floating ruins
def build_world_tree(a):
    geo.lathe(a, "Bark", (0, 0, 0), [(64, -20), (46, 20), (39, 90), (33, 190), (28, 290), (31, 340), (20, 372)], 22,
              mod=lambda j: 0.88 if j % 2 == 0 else 1.0)
    for i in range(7):  # roots arching out from the foot
        th = 2 * PI * i / 7 + 0.25
        a.cyl("Bark", (36 * math.cos(th), 36 * math.sin(th), 18), 15, 4, 80, 8, rz=th, ry=RAD(112))
    limbs = [(300, 10, 58, 190), (320, 80, 52, 170), (290, 150, 60, 200), (330, 215, 50, 170), (305, 280, 56, 185),
             (345, 330, 40, 150), (350, 40, 30, 120)]
    tips = []
    for z, deg, tilt, L in limbs:
        th, t = RAD(deg), RAD(tilt)
        a.cyl("Bark", (0, 0, z), 15, 4.5, L, 8, rz=th, ry=t)
        tips.append((L * math.sin(t) * math.cos(th), L * math.sin(t) * math.sin(th), z + L * math.cos(t)))
    for i, (x, y, z) in enumerate(tips):
        a.ico("LeafGold", (x, y, z + 10), 110 + 14 * math.sin(i * 1.9), 2, (1, 1, 0.62), 0.22, 400 + i)
    for i, (x, y, z, r) in enumerate(((0, 0, 480, 140), (80, -60, 450, 100), (-90, 50, 445, 105), (20, 100, 505, 90))):
        a.ico("LeafGold", (x, y, z), r, 2, (1, 1, 0.6), 0.22, 420 + i)
    for i, (deg, z) in enumerate(((30, 290), (150, 345), (260, 395))):  # floating islands with ruins
        th = RAD(deg)
        x, y = 330 * math.cos(th), 330 * math.sin(th)
        a.cyl("Rock", (x, y, z - 40), 4, 30, 40, 7, rz=th)  # inverted cone: a floating island, not a dangling rock
        a.cyl("Grass", (x, y, z), 31, 30, 3, 7, rz=th)
        a.box("WhiteStone", (x - 8, y, z + 14), (5, 5, 26), 0.4, rz=th)
        a.box("WhiteStone", (x + 8, y, z + 9), (5, 5, 16), 0.4, rz=th)
        geo.arch(a, "WhiteStone", (x, y, z + 2), 14, 6, 4, 2, th, segs=8)


ASSETS = [("Volcano", build_volcano, 0), ("Castle", build_castle, 1300), ("WorldTree", build_world_tree, 2300)]

reset()
objs = []
for name, fn, ox in ASSETS:
    a = Asset(name, (ox, 0, 0))
    fn(a)
    objs += a.finish()
ok = check(objs)
export_glb(objs, "aev_landmarks.glb")


def bbox_c(o):
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return (mn + mx) / 2


print("---- per mesh: name tris bbox-centre (GLB coords: x, z, -y)")
for o in objs:
    c = bbox_c(o)
    print(f"{o.name}: tris={sum(len(p.vertices) - 2 for p in o.data.polygons)} centre=({c.x:.3f}, {c.z:.3f}, {-c.y:.3f})")
c = bbox_c(next(o for o in objs if o.name == "Volcano_Rock"))
print("---- Luau table")
print('AevLandmarksKit = { ref = "Volcano_Rock", centre = Vector3.new(%.3f, %.3f, %.3f), origins = { %s } }' % (
    c.x, c.z, -c.y, ", ".join(f"{n} = {{ {ox}, 0 }}" for n, _, ox in ASSETS)))

render("aev_landmarks_volcano.png", target=(0, 0, 160), distance=1700, elev_deg=6, azim_deg=-45, lens=40, size=(1400, 800))
render("aev_landmarks_castle.png", target=(1300, 0, 40), distance=300, elev_deg=12, azim_deg=-90, lens=40, size=(1400, 900))
render("aev_landmarks_tree.png", target=(2300, 0, 260), distance=1500, elev_deg=6, azim_deg=-60, lens=40, size=(1000, 1000))
sys.exit(1 if ok else 0)

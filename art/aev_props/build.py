"""Aevrathos prop kit: StreetLamp, Brazier, MarketCart, MapKiosk, SignPost, Hedge, Barrel, Crate, FencePanel, Tent, Campfire, Bench.
Each asset origin = centre of its footprint on the ground (z=0), front = +Y. Row of origins x = 0,30,60,...,330 (y=0).
Run: blender -b --python art/aev_props/build.py -> art/export/aev_props.glb + renders art/renders/aev_props_*.png
Prints per-mesh tris + GLB-space bbox centre and the AevPropsKit Luau table."""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render, PALETTE  # noqa: E402
import geo  # noqa: E402

PI, S, C, RAD = math.pi, math.sin, math.cos, math.radians
PALETTE.setdefault("Paving", (215, 205, 190))


# ---------------------------------------------------------------- helpers
def box(a, s, c, size, bevel=0.08, rz=0.0, rx=0.0, ry=0.0):
    a.box(s, c, size, bevel, rz, rx, ry)


def _dir(p0, p1):
    d = Vector(p1) - Vector(p0)
    L = d.length
    d /= L
    return L, math.atan2(d.y, d.x), math.acos(max(-1.0, min(1.0, d.z)))


def rod(a, s, p0, p1, r, segs=8):
    """Round bar from p0 to p1."""
    L, rz, ry = _dir(p0, p1)
    a.cyl(s, p0, r, r, L, segs, rz=rz, ry=ry)


def bar(a, s, p0, p1, t, bev=0.05, t2=None):
    """Square bar from p0 to p1 (t x t2 section)."""
    L, rz, ry = _dir(p0, p1)
    mid = tuple((u + v) / 2 for u, v in zip(p0, p1))
    a.box(s, mid, (t, t2 or t, L), bev, rz=rz, ry=ry)


def hoop(a, s, r_in, r_out, z, h=0.3, segs=16):
    geo.lathe(a, s, (0, 0, 0), [(r_in, z - h / 2), (r_out, z - h / 2), (r_out, z + h / 2), (r_in, z + h / 2)], segs, closed=True)


# ---------------------------------------------------------------- assets
def build_lamp(a):
    geo.lathe(a, "Iron", (0, 0, 0), [(0, 0), (1.0, 0), (1.0, .35), (.75, .7), (.5, 1.0), (.5, 1.3), (.3, 1.6), (.3, 2.4), (.48, 2.5), (.48, 2.7),
                                    (.3, 2.8), (.3, 7.6), (.45, 7.7), (.45, 7.9), (.3, 8.0), (.3, 8.4), (.7, 8.45), (.7, 8.5), (0, 8.5)], 10)
    for sx in (-1, 1):  # curled scrolls
        pts = [(sx * (0.9 - 0.6 * C(RAD(t))), 0, 6.4 + 0.6 * S(RAD(t))) for t in range(180, -91, -30)]
        for p, q in zip(pts, pts[1:]):
            rod(a, "Iron", p, q, 0.16, 6)
    box(a, "Iron", (0, 0, 8.65), (1.5, 1.5, .3), .05)
    box(a, "Iron", (0, 0, 9.95), (1.5, 1.5, .3), .05)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(a, "Iron", (sx * .55, sy * .55, 9.3), (.3, .3, 1.0), .04)
    box(a, "Glass", (0, 0, 9.3), (1.0, 1.0, 1.0), .05)
    a.cyl("Gold", (0, 0, 10.1), 1.0, .15, .7, 8)
    a.ico("Gold", (0, 0, 10.9), .25, 1)


def build_brazier(a):
    geo.lathe(a, "Iron", (0, 0, 0), [(0, 0), (1.0, 0), (1.0, .3), (.55, .7), (.4, 1.2), (.4, 2.3), (.65, 2.6), (.65, 2.9), (.5, 3.1), (.5, 3.4), (0, 3.4)], 10)
    geo.lathe(a, "Gold", (0, 0, 0), [(0, 3.4), (.6, 3.4), (1.3, 3.65), (1.7, 4.1), (1.7, 4.3), (1.4, 4.3), (1.3, 4.05), (.9, 3.85), (0, 3.8)], 14)
    hoop(a, "Iron", 1.6, 1.85, 3.95, 0.3, 14)
    for i, (x, y) in enumerate(((.5, .2), (-.4, .6), (-.1, -.6), (.7, -.4))):
        a.ico("DarkStone", (x, y, 4.0), .38, 1, (1, 1, .8), .2, i)


def build_cart(a):
    rng = random.Random(3)
    box(a, "Wood", (0, 0, 1.9), (5.8, 3.8, 2.0), .15)
    box(a, "Timber", (0, 0, 0.95), (6.0, 4.0, .35), .08)
    box(a, "Timber", (0, 0, 2.95), (6.0, 4.0, .3), .08)
    for z in (1.5, 2.3):
        for sy in (-1, 1):
            box(a, "Timber", (0, sy * 1.95, z), (5.9, .2, .25), .03)
    for sx in (-1, 1):
        x0 = 3.0 if sx > 0 else -3.4
        a.cyl("Wood", (x0, 0, 1.3), 1.3, 1.3, 0.4, 12, ry=PI / 2)
        a.cyl("Iron", (x0 - .1 if sx > 0 else x0 - .1, 0, 1.3), .4, .4, .6, 8, ry=PI / 2)
        xc = x0 + 0.2
        for k in range(4):
            ang = RAD(45 * k)
            rod(a, "Timber", (xc, -1.3 * S(ang), 1.3 - 1.3 * C(ang)), (xc, 1.3 * S(ang), 1.3 + 1.3 * C(ang)), .17, 6)
        a.cyl("Iron", (x0 - .05, 0, 1.3), .4, .4, .5, 8, ry=PI / 2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(a, "Timber", (sx * 2.8, sy * 1.8, 4.95), (.45, .45, 3.9), .06)
        bar(a, "Timber", (sx * 1.2, -1.9, 1.6), (sx * 1.3, -4.4, 1.9), .35)  # handles
        bar(a, "Timber", (sx * 2.5, 1.9, 1.9), (sx * 2.5, 2.9, 3.0), .3)  # counter brackets
    box(a, "Timber", (0, 2.3, 3.15), (6.2, 1.4, .3), .06)
    box(a, "Canvas", (0, 0, 7.0), (7.0, 5.0, .4), .1, rx=RAD(2.5))
    box(a, "Canvas", (0, 2.5, 6.55), (7.0, .3, .7), .05)
    for i in range(7):
        box(a, "Canvas", (-3.0 + i, 2.5, 6.0), (.8, .3, .5), .05)
    for (x, y, z), sz in (((-2.0, .2, 3.6), 1.1), ((-.7, -.2, 3.5), .9), ((-1.5, -.2, 4.65), .8)):
        box(a, "Timber", (x, y, z), (sz, sz, sz), .06, rz=rng.uniform(-.3, .3))
    for i, (x, y) in enumerate(((1.6, -.3), (2.4, .5))):
        a.ico("Plaster", (x, y, 3.65), .65, 2, (1, .85, .9), .08, i)
    for i, (x, y) in enumerate(((-1.5, 2.2), (-.9, 2.5), (-1.2, 2.0), (.6, 2.3), (1.1, 2.5))):
        a.ico("Gold", (x, y, 3.45), .3, 1, jitter=.05, seed=i)


def build_kiosk(a):
    box(a, "DarkStone", (0, 0, .25), (8.4, 6.4, .5), .12)
    box(a, "Cobble", (0, 0, .75), (8.0, 6.0, .5), .1)
    for sx in (-1, 1):
        box(a, "Timber", (sx * 3.5, -2.5, 5.0), (.8, .8, 8.0), .1)
        box(a, "DarkStone", (sx * 3.5, -2.5, 1.25), (1.3, 1.3, .5), .08)
        bar(a, "Timber", (sx * 3.1, -2.5, 7.5), (sx * 2.3, -2.5, 8.2), .45, .05)  # brackets
    box(a, "Timber", (0, -2.5, 8.55), (7.8, .7, .8), .08)
    geo.hip_roof(a, "Roof", (0, -2.5, 9.0), 8, 3, 1.8, overhang=.7, thickness=.5, rows=4, row_step=.12)
    box(a, "Gold", (0, -2.5, 11.0), (.5, .5, .5), .08, rz=PI / 4)
    for sx in (-1, 1):
        box(a, "Timber", (sx * 1.5, 1.2, 1.5), (.9, .9, 1.0), .08)  # small crates by the base
    box(a, "Cobble", (0, 3.3, .25), (3.0, .8, .5), .1)  # step


def build_sign(a):
    box(a, "Timber", (0, 0, 4.5), (.8, .8, 9.0), .1)
    box(a, "DarkStone", (0, 0, .3), (1.6, 1.6, .6), .1)
    pa = [(-2.5, -.6), (1.7, -.6), (2.5, 0), (1.7, .6), (-2.5, .6)]
    geo.prism(a, "Wood", (2.0, .6, 6.5), pa, .3)
    geo.prism(a, "Wood", (-2.0, -.6, 5.0), [(-x, z) for x, z in pa], .3, rz=RAD(25))
    for z in (6.5, 5.0):
        box(a, "Iron", (0, 0, z), (1.0, 1.0, .3), .05)
    a.cyl("Gold", (0, 0, 9.0), .55, .1, .6, 8)
    a.ico("Gold", (0, 0, 9.75), .28, 1)


def build_hedge(a):
    box(a, "Cobble", (0, 0, .2), (7.8, 2.6, .4), .1)
    box(a, "LeafDark", (0, 0, 1.4), (7.4, 2.3, 2.2), .45)
    for i in range(5):
        a.ico("LeafDark", (-3.0 + 1.5 * i, 0, 2.2), 1.3, 2, (1.05, .85, .6), .18, i)


def build_barrel(a):
    geo.lathe(a, "Wood", (0, 0, 0), [(0, 0), (1.2, 0), (1.45, .6), (1.5, 1.5), (1.45, 2.4), (1.2, 3.0), (0, 3.0)], 16,
              mod=lambda j: 0.96 if j % 2 == 0 else 1.0)
    for z, r in ((.35, 1.35), (1.0, 1.47), (2.0, 1.49), (2.65, 1.37)):
        hoop(a, "Iron", r - .15, r + .1, z, .3, 16)


def build_crate(a):
    box(a, "Timber", (0, 0, 1.5), (2.6, 2.6, 2.6), .1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(a, "Timber", (sx * 1.25, sy * 1.25, 1.5), (.5, .5, 3.0), .08)
    for z in (.55, 1.5, 2.45):
        for sy in (-1, 1):
            box(a, "Timber", (0, sy * 1.35, z), (2.2, .2, .6), .04)
        for sx in (-1, 1):
            box(a, "Timber", (sx * 1.35, 0, z), (.2, 2.2, .6), .04)
    ang = math.atan2(2.1, 2.1)
    for sy in (-1, 1):
        box(a, "Timber", (0, sy * 1.42, 1.5), (3.0, .2, .4), .03, ry=ang)
    for sx in (-1, 1):
        box(a, "Timber", (sx * 1.42, 0, 1.5), (.2, 3.0, .4), .03, rx=-ang)


def build_fence(a):
    rng = random.Random(5)
    for sx in (-1, 1):
        box(a, "Timber", (sx * 2, 0, 1.8), (.6, .6, 3.6), .08, rz=rng.uniform(-.1, .1))
        box(a, "Timber", (sx * 2, 0, 3.7), (.8, .8, .2), .05)
    for z in (1.6, 3.0):
        box(a, "Timber", (0, 0, z), (4.0, .4, .4), .05, rx=rng.uniform(-.03, .03))


def build_tent(a):
    for sx in (-1, 1):
        a.box("Canvas", (sx * 1.75, 0, 2.5), (.3, 9.0, 6.1), .05, ry=-sx * RAD(35))
    geo.prism(a, "Canvas", (0, -4.5, 0), [(-3.5, 0), (3.5, 0), (0, 5)], .3)
    for sx in (-1, 1):  # front flaps tied back, leaving the door open
        geo.prism(a, "Canvas", (0, 4.5, 0), [(sx * 3.45, 0), (sx * 1.0, 0), (sx * .15, 4.75)] if sx < 0 else [(.15, 4.75), (1.0, 0), (3.45, 0)], .3)
    rod(a, "Timber", (0, -4.95, 5.0), (0, 4.95, 5.0), .2)
    for y in (-4.75, 4.75):
        for sx in (-1, 1):
            bar(a, "Timber", (sx * 3.6, y, 0), (0, y, 5.0), .35)
    for y in (-3.0, 0, 3.0):
        for sx in (-1, 1):
            rod(a, "Timber", (sx * 4.4, y, 0), (sx * 3.9, y, 0.9), .22, 6)


def build_campfire(a):
    rng = random.Random(8)
    for i in range(8):
        ang = RAD(45 * i)
        box(a, "Rock", (2.4 * S(ang), 2.4 * C(ang), .45), (1.3, 1.0, .9), .3, rz=-ang + rng.uniform(-.3, .3))
    a.cyl("DarkStone", (0, 0, 0), 1.9, 1.7, .12, 12)
    for k in range(4):
        ang = RAD(45 * k + 12)
        d = Vector((C(ang), S(ang), 0))
        tilt = .3 if k % 2 else -.1
        rod(a, "Wood", tuple(-d * 1.7 + Vector((0, 0, .45 + tilt))), tuple(d * 1.7 + Vector((0, 0, .45 + .25 - tilt))), .35, 7)


def build_bench(a):
    for sx in (-1, 1):
        box(a, "WhiteStone", (sx * 2.6, 0, .75), (.8, 2.0, 1.5), .15)
        box(a, "WhiteStone", (sx * 2.6, -.65, 1.5), (.8, .7, 2.0), .12)
        box(a, "WhiteStone", (sx * 2.6, 0, 1.6), (1.0, 2.2, .2), .06)
    for k in range(3):
        box(a, "Timber", (0, -.55 + .55 * k, 1.8), (5.6, .5, .35), .05)
    for z in (1.95, 2.35):
        box(a, "Timber", (0, -.8, z), (5.4, .32, .35), .05)
    for sx in (-1, 1):
        box(a, "Gold", (sx * 2.6, -.65, 2.55), (.5, .5, .2), .05)


ASSETS = [("StreetLamp", build_lamp), ("Brazier", build_brazier), ("MarketCart", build_cart), ("MapKiosk", build_kiosk),
          ("SignPost", build_sign), ("Hedge", build_hedge), ("Barrel", build_barrel), ("Crate", build_crate),
          ("FencePanel", build_fence), ("Tent", build_tent), ("Campfire", build_campfire), ("Bench", build_bench)]

reset()
objs, per = [], {}
for i, (name, fn) in enumerate(ASSETS):
    a = Asset(name, (30 * i, 0, 0))
    fn(a)
    made = a.finish()
    objs += made
    per[name] = made
triangles_ok = check(objs)
export_glb(objs, "aev_props.glb")


def bbox_centre(o):
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return (mn + mx) / 2


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


print("---- per mesh: name tris bbox-centre (GLB coords: x, z, -y)")
for o in objs:
    c = bbox_centre(o)
    print(f"{o.name}: tris={tris(o)} centre=({c.x:.3f}, {c.z:.3f}, {-c.y:.3f})")
print("---- per asset tris")
for n, ms in per.items():
    print(f"{n}: {sum(tris(o) for o in ms)}")
ref = next(o for o in objs if o.name == "StreetLamp_Iron")
c = bbox_centre(ref)
print("---- Luau table")
print('AevPropsKit = { ref = "StreetLamp_Iron", centre = Vector3.new(%.3f, %.3f, %.3f), origins = { %s } }' % (
    c.x, c.z, -c.y, ", ".join(f"{n} = {{ {30 * i}, 0 }}" for i, (n, _) in enumerate(ASSETS))))

render("aev_props_overview.png", target=(165, 0, 3), distance=400, elev_deg=14, azim_deg=180, lens=35, size=(2400, 600))
for nm, i, z, dist, el, az in (("lamp", 0, 5, 26, 12, 150), ("cart", 2, 3.5, 24, 18, 150), ("kiosk", 3, 5, 28, 15, 150), ("tent", 9, 2.5, 26, 20, 150)):
    render(f"aev_props_{nm}.png", target=(30 * i, 0, z), distance=dist, elev_deg=el, azim_deg=az, size=(1000, 800))
sys.exit(1 if triangles_ok else 0)

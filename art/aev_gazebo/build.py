"""Gazebo kit: GazeboDais, GazeboColumns, GazeboCrown, GrimoirePedestal (one shared frame: origin = plaza centre, z=0 = plaza
floor) and NorthEastGate (own frame: origin = gate centre on the ground, +Y outside, -Y town). Row of origins x = 0,60,120,180,240.
Run: blender -b --python art/aev_gazebo/build.py -> art/export/aev_gazebo.glb + renders art/renders/aev_gazebo_*.png
Prints per-mesh tris + GLB-space bbox centre and the AevGazeboKit Luau table."""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render, PALETTE  # noqa: E402
import geo  # noqa: E402

PI, S, C, RAD = math.pi, math.sin, math.cos, math.radians
PALETTE.setdefault("Paving", (215, 205, 190))


# ---------------------------------------------------------------- helpers
def box(a, s, c, size, bevel=0.12, rz=0.0, rx=0.0, ry=0.0):
    a.box(s, c, size, bevel, rz, rx, ry)


def cyl(a, s, c, r1, r2, h, segs=12, rz=0.0, rx=0.0, ry=0.0):
    a.cyl(s, c, r1, r2, h, segs, rz, rx, ry)


def placed(a, fn, pos=(0, 0, 0), rz=0.0):
    """Runs fn() (which builds around the local origin) then rotates the new verts about Z by rz and moves them to pos."""
    for bm in a.parts.values():
        lay = bm.verts.layers.int.get("pl") or bm.verts.layers.int.new("pl")
        for v in bm.verts:
            v[lay] = 1
    fn()
    M = Matrix.Translation(Vector(pos)) @ Matrix.Rotation(rz, 4, 'Z')
    for bm in a.parts.values():
        lay = bm.verts.layers.int.get("pl")
        vs = [v for v in bm.verts if lay is None or v[lay] == 0]
        if vs:
            bmesh.ops.transform(bm, matrix=M, verts=vs)
        if lay is not None:
            for v in bm.verts:
                v[lay] = 1


def ring(a, suffix, center, pts, segs=48):
    """Closed revolved ring (torus-like) from a closed polygon of (radius, z)."""
    geo.lathe(a, suffix, center, pts, segs, closed=True)


def rect_ring(r1, r2, z0, z1):
    return [(r1, z0), (r1, z1), (r2, z1), (r2, z0)]


def emblem(a, sc=1.0, o=(0, 0, 0)):
    """World-Tree emblem in Gold, local frame: faces +y, centred at o, raised 0.08."""
    y = o[1] + 0.05
    for x, z, r in ((0, 1.45, .5), (-.65, 1.0, .46), (.65, 1.0, .46), (-.4, .45, .36), (.4, .45, .36), (0, .95, .45)):
        cyl(a, "Gold", (o[0] + x * sc, y, o[2] + z * sc), r * sc, r * sc, 0.09, 10, rx=-PI / 2)
    box(a, "Gold", (o[0], y + .04, o[2] - .35 * sc), (.28 * sc, .09, 1.6 * sc), 0.03)
    for sx in (-1, 1):
        box(a, "Gold", (o[0] + sx * .38 * sc, y + .04, o[2] - 1.1 * sc), (.14 * sc, .09, 1.0 * sc), 0.03, ry=sx * RAD(35))
    box(a, "Gold", (o[0], y + .04, o[2] - 1.2 * sc), (.14 * sc, .09, .6 * sc), 0.03)


# ---------------------------------------------------------------- gazebo assets
def build_dais(a):
    for k, R in enumerate((13.5, 12.0, 10.5)):
        z0 = 0.8 * k
        top = z0 + 0.8
        geo.lathe(a, "Marble", (0, 0, 0), [(R - .25, z0), (R, z0 + .2), (R, z0 + .5), (R - .15, z0 + .72), (R - .4, top), (0, top)], 64)
        ring(a, "Gold", (0, 0, 0), [(R - .06, z0 + .27), (R + .05, z0 + .3), (R + .05, z0 + .42), (R - .06, z0 + .45)], 64)
        r2 = R - 0.75
        ring(a, "Gold", (0, 0, 0), rect_ring(r2 - .1, r2 + .1, top - .02, top + .03), 64)
    ring(a, "Rune", (0, 0, 0), rect_ring(4.0, 4.22, 2.38, 2.43), 64)
    ring(a, "Rune", (0, 0, 0), rect_ring(5.78, 6.0, 2.38, 2.43), 64)
    for i in range(16):
        ang = RAD(22.5 * i)
        L = 1.4 if i % 2 == 0 else 0.8
        box(a, "Rune", (5.0 * S(ang), 5.0 * C(ang), 2.415), (0.16, L, 0.03), 0, rz=-ang)
        ang2 = ang + RAD(11.25)
        box(a, "Rune", (5.0 * S(ang2), 5.0 * C(ang2), 2.415), (0.42, 0.42, 0.03), 0, rz=-ang2 + PI / 4)


def build_columns(a):
    for i in range(8):
        ang = RAD(22.5 + 45 * i)
        pos = (8.6 * S(ang), 8.6 * C(ang), 2.4)

        def one():
            geo.column(a, "Marble", (0, 0, 0), 13, 0.9, segs=12, fluted=True)
            ring(a, "Gold", (0, 0, 0), [(0.72, 11.26), (0.95, 11.31), (1.0, 11.46), (0.95, 11.6), (0.72, 11.66)], 16)
            ring(a, "Gold", (0, 0, 0), [(1.18, 12.1), (1.38, 12.15), (1.42, 12.3), (1.38, 12.43), (1.2, 12.48)], 16)

        placed(a, one, pos, -ang)


def build_crown(a):
    R = 8.6
    path = [(R * C(RAD(22.5 + 45 * k)), R * S(RAD(22.5 + 45 * k)), 15.4) for k in range(8)]
    geo.sweep(a, "Marble", path, [(-1.4, 0), (1.4, 0), (1.4, .95), (1.85, 1.05), (1.85, 1.28), (1.55, 1.48), (-1.4, 1.48)], closed=True)
    for prof in ([(1.3, -.03), (1.52, -.03), (1.52, .17), (1.3, .17)], [(1.35, .78), (1.52, .78), (1.52, .93), (1.35, .93)],
                 [(1.2, 1.46), (1.62, 1.46), (1.62, 1.6), (1.2, 1.6)]):
        geo.sweep(a, "Gold", path, prof, closed=True)
    # rosettes on the 8 frieze faces
    for k in range(8):
        th = RAD(45 * k)
        r = 7.945 + 1.4
        for rr, off, h in ((0.46, 0.0, .1), (0.26, 0.1, .1)):
            cyl(a, "Gold", ((r + off) * C(th), (r + off) * S(th), 15.9), rr, rr, h, 14, rx=-PI / 2, rz=th - PI / 2)
    # crossed arches
    R_a = (6.1 ** 2 + 8.6 ** 2) / (2 * 6.1)
    cz = 6.1 - R_a
    t0 = math.atan2(-cz, 8.6)
    for k, rz in enumerate((0.0, PI / 2)):
        geo.arch(a, "Gold", (0, 0, 16.2), 17.2, 6.1, 0.9, 0.9, rz=rz, segs=32)
        for side in (-1, 1):
            for j in range(13):
                t = t0 + RAD(9) + (PI - 2 * t0 - RAD(18)) * j / 12
                rm = R_a + 0.45
                lx, ly, lz = rm * C(t), side * 0.45, 16.2 + cz + rm * S(t)
                wx, wy = (lx, ly) if k == 0 else (-ly, lx)
                cyl(a, "Gold", (wx, wy, lz), 0.22, 0.22, 0.1 if side > 0 else 0.1, 8, rx=-PI / 2 * side, rz=rz)
    # finial at the crossing
    geo.lathe(a, "Gold", (0, 0, 0), [(1.2, 22.9), (1.2, 23.25), (.6, 23.55), (.35, 23.8), (.5, 24.0), (.85, 24.3), (1.0, 24.8), (.85, 25.3),
                                   (.5, 25.6), (.25, 25.85), (.1, 26.6), (0, 27.4)], 16)
    # banners
    pts = [(-1.5, 15.2), (-1.5, 9.6), (0, 8.4), (1.5, 9.6), (1.5, 15.2)]
    for ad in (45, 135, 225, 315):
        ang = RAD(ad)

        def banner():
            geo.prism(a, "ClothBlue", (0, 0, 0), pts, 0.2)
            cyl(a, "Gold", (-1.95, 0.18, 15.25), .14, .14, 3.9, 10, ry=PI / 2)
            for sx in (-1, 1):
                cyl(a, "Gold", (sx * 1.95, 0.18, 15.25), .26, .26, .1, 10, ry=PI / 2 * sx * -1 if False else PI / 2)
                box(a, "Gold", (sx * 1.38, 0.13, 12.4), (.14, .1, 6.1), 0.03)
                box(a, "Gold", (sx * 0.75, 0.13, 9.0), (1.92, .1, .14), 0.03, ry=-sx * RAD(38.7))
                for tt in (0.15, 0.4, 0.65, 0.9):
                    xe, ze = sx * 1.5 * (1 - tt) * 1.0, 8.4 + 1.2 * (1 - tt) * 1.0
                    xe, ze = sx * 1.5 * tt, 8.4 + 1.2 * tt
                    cyl(a, "Gold", (xe, 0.13, ze - 0.02), .1, .02, .5, 6, rx=PI)
            box(a, "Gold", (0, 0.13, 15.0), (3.0, .1, .14), 0.03)
            emblem(a, 1.0, (0, 0.1, 11.9))

        placed(a, banner, (9.4 * S(ang), 9.4 * C(ang), 0), -ang)


def build_pedestal(a):
    z = 2.4
    geo.lathe(a, "Marble", (0, 0, 0), [(1.35, z), (1.35, z + .35), (1.15, z + .6), (.8, z + .8), (.55, z + .9)], 8)
    geo.lathe(a, "Marble", (0, 0, 0), [(.62, 3.2), (.5, 3.4), (.42, 3.7), (.5, 3.95), (.38, 4.15), (.36, 4.5), (.48, 4.65), (.7, 4.8), (.85, 4.92)], 16)
    ring(a, "Gold", (0, 0, 0), [(1.3, 2.45), (1.42, 2.48), (1.42, 2.58), (1.3, 2.62)], 8)
    ring(a, "Gold", (0, 0, 0), [(.5, 3.32), (.62, 3.36), (.62, 3.46), (.5, 3.5)], 16)
    ring(a, "Gold", (0, 0, 0), [(.36, 4.18), (.5, 4.22), (.5, 4.32), (.36, 4.36)], 16)
    ring(a, "Gold", (0, 0, 0), [(.78, 4.78), (.9, 4.8), (.9, 4.9), (.78, 4.93)], 16)
    box(a, "Marble", (0, 0, 5.13), (2.4, 2.0, 0.34), 0.08, rx=RAD(15))
    box(a, "Gold", (0, -0.963, 5.13), (2.3, 0.14, 0.22), 0.03, rx=RAD(15))
    box(a, "Gold", (0, 0.93, 5.13 + 0.25), (2.3, 0.12, 0.2), 0.03, rx=RAD(15))
    for sx in (-1, 1):
        box(a, "Gold", (sx * 1.12, 0.0, 5.13 + 0.2 * C(RAD(15)) + 0.03), (0.12, 1.9, 0.1), 0.02, rx=RAD(15))


# ---------------------------------------------------------------- gate
ZEXT_R = (6.0 ** 2 + 5.0 ** 2) / 12.0 + 1.2
CZ = 6.0 - (6.0 ** 2 + 5.0 ** 2) / 12.0


def z_ext(x):
    return 14 + CZ + math.sqrt(ZEXT_R ** 2 - x * x)


def belt(a, suf, cx, s, z, prof):
    i, o = cx - 3.5 * s, cx + 3.5 * s
    pts = [(i, -3.5, z), (o, -3.5, z), (o, 3.5, z), (i, 3.5, z)]
    if s < 0:
        pts.reverse()
    geo.sweep(a, suf, pts, prof)


def tower(a, cx, s, rng):
    box(a, "DarkStone", (s * 8.8, 0, 0.2), (7.6, 8.0, 4.4), 0.3)
    box(a, "Stone", (cx, 0, 17), (5.6, 5.6, 38), 0.2)
    belt(a, "WhiteStone", cx, s, 2.4, [(-.5, 0), (.55, 0), (.55, .25), (.3, .5), (-.5, .5)])
    belt(a, "WhiteStone", cx, s, 14.0, [(-.4, 0), (.3, 0), (.3, .4), (-.4, .4)])
    belt(a, "Gold", cx, s, 29.0, [(-.3, 0), (.22, 0), (.22, .7), (-.3, .7)])
    belt(a, "WhiteStone", cx, s, 31.8, [(-.4, 0), (.65, 0), (.65, .35), (.35, .7), (.35, 1.4), (-.4, 1.4)])
    z0, n = 2.9, 9
    ch = (36 - z0) / n
    for c in range(n):
        zc = z0 + (c + .5) * ch
        Lx, Ly = (2.4, 1.5) if c % 2 == 0 else (1.5, 2.4)
        for sx in (-1, 1):
            for sy in (-1, 1):
                box(a, "WhiteStone", (cx + sx * (3.5 - Lx / 2), sy * (3.5 - Ly / 2), zc), (Lx, Ly, ch - .07), 0.12)
        for axis, sg in (("y", 1), ("y", -1), ("x", 1), ("x", -1)):
            if axis == "y" and sg == -1 and 17.5 < zc < 32.5:
                continue
            hw = 3.5 - (Lx if axis == "y" else Ly) - 0.06
            W = 2 * hw
            parts = [W] if W < 3.2 else [W * rng.uniform(.4, .6)]
            if len(parts) == 1 and W >= 3.2:
                parts.append(W - parts[0])
            u = -hw
            for w in parts:
                uc = u + w / 2
                if axis == "y":
                    box(a, "Stone", (cx + uc, sg * 3.08, zc), (w - .06, .6, ch - .07), 0.12)
                else:
                    box(a, "Stone", (cx + sg * 3.08, uc, zc), (.6, w - .06, ch - .07), 0.12)
                u += w
    # arrow slits (outside face +y, town face -y, outer side face)
    for axis, sg, zs in (("y", 1, 10.3), ("y", 1, 22), ("y", -1, 10.3), ("x", s, 16), ("x", s, 28)):
        if axis == "y":
            box(a, "WhiteStone", (cx, sg * 3.5, zs), (1.0, .25, 3.0), 0.06)
            box(a, "DarkStone", (cx, sg * 3.62, zs), (.34, .2, 2.2), 0.04)
        else:
            box(a, "WhiteStone", (cx + sg * 3.5, 0, zs), (.25, 1.0, 3.0), 0.06)
            box(a, "DarkStone", (cx + sg * 3.62, 0, zs), (.2, .34, 2.2), 0.04)
    # banner panel on the town face
    box(a, "ClothBlue", (cx, -2.93, 24.7), (1.7, .26, 13.4), 0.04)
    for sx in (-1, 1):
        box(a, "Gold", (cx + sx * .9, -3.0, 24.7), (.14, .18, 13.7), 0.03)
    for zz in (31.45, 17.95):
        box(a, "Gold", (cx, -3.0, zz), (1.94, .18, .16), 0.03)
    placed(a, lambda: emblem(a, 0.6), (cx, -3.05, 25.5), PI)
    # roof + top
    geo.hip_roof(a, "Roof", (cx, 0, 36), 7, 7, 9.5, overhang=1.0, thickness=0.6, rows=8, row_step=0.15)
    if s < 0:  # socket frame for the lightning-rod mast at (-8.5, 0, 42..55)
        for sx in (-1, 1):
            box(a, "Iron", (cx + sx * .55, 0, 45.3), (.3, 1.4, 1.5), 0.04)
            box(a, "Iron", (cx, sx * .55, 45.3), (.8, .3, 1.5), 0.04)
        box(a, "Gold", (cx, 0, 44.55), (1.8, 1.8, .2), 0.05)
    else:
        geo.lathe(a, "Gold", (cx, 0, 0), [(.8, 45.0), (.8, 45.2), (.35, 45.5), (.6, 45.9), (.7, 46.5), (.55, 47.1), (.2, 47.4), (.08, 48.2), (0, 49.0)], 12)


def build_gate(a):
    rng = random.Random(11)
    for s in (-1, 1):
        tower(a, 8.5 * s, s, rng)
    # arch + archivolt
    geo.arch(a, "WhiteStone", (0, 0, 14), 10, 6, 6.0, 1.2, segs=24, voussoirs=11)
    for sy in (-1, 1):
        geo.arch(a, "Gold", (0, sy * 3.1, 14), 12.432, 7.2, 0.25, 0.3, segs=24)
    # spandrel backing and block courses
    for i in range(10):
        x0 = -5 + i
        far = max(abs(x0), abs(x0 + 1))
        zb = z_ext(far) - 0.45
        box(a, "Stone", (x0 + .5, 0, (zb + 25) / 2), (1.0, 4.8, 25 - zb), 0.05)
    for sy in (-1, 1):
        zt = 25.0
        while zt > 14.5:
            zb = zt - 2.1
            x = -5.0
            while x < 5 - 0.01:
                w = min(rng.uniform(1.4, 2.6), 5 - x)
                if 5 - (x + w) < 1.0:
                    w = 5 - x
                need = z_ext(0.0 if x < 0 < x + w else min(abs(x), abs(x + w)))
                bot = max(zb, need - 0.3)
                if zt - bot > 0.7:
                    box(a, "Stone", (x + w / 2, sy * 2.65, (zt + bot) / 2), (w - .06, .5, zt - bot - .06), 0.1)
                x += w
            zt = zb
    # walkway slab, gold trim, parapet
    box(a, "WhiteStone", (0, 0, 25.35), (10, 7.0, 0.7), 0.12)
    for sy in (-1, 1):
        box(a, "Gold", (0, sy * 3.55, 25.4), (10, .16, .3), 0.03)
        box(a, "WhiteStone", (0, sy * 3.1, 26.2), (10, .8, 1.0), 0.1)
        for mx in (-4.2, -1.4, 1.4, 4.2):
            box(a, "WhiteStone", (mx, sy * 3.1, 27.6), (1.6, .8, 1.8), 0.1)


# ---------------------------------------------------------------- assembly
ORIGINS = [("GazeboDais", build_dais), ("GazeboColumns", build_columns), ("GazeboCrown", build_crown),
           ("GrimoirePedestal", build_pedestal), ("NorthEastGate", build_gate)]


def build_set(prefix, origins, names):
    out = []
    for (name, fn), org in zip(ORIGINS, origins):
        if name not in names:
            continue
        a = Asset(prefix + name, org)
        fn(a)
        out += a.finish()
    return out


reset()
objs = build_set("", [(60 * i, 0, 0) for i in range(5)], [n for n, _ in ORIGINS])
triangles_ok = check(objs)
export_glb(objs, "aev_gazebo.glb")

PV_ORG = (0, -200, 0)
pv = build_set("PV_", [PV_ORG] * 4, ["GazeboDais", "GazeboColumns", "GazeboCrown", "GrimoirePedestal"])
fl = Asset("PV_Floor", PV_ORG)
geo.lathe(fl, "Paving", (0, 0, 0), [(34, -0.3), (34, -0.02), (0, -0.02)], 64)
pv += fl.finish()


def show(group):
    for o in objs + pv:
        o.hide_render = o not in group


print("---- per mesh: name tris bbox-centre (GLB coords: x, z, -y)")
for o in objs:
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (mn + mx) / 2
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print(f"{o.name}: tris={tris} centre=({c.x:.3f}, {c.z:.3f}, {-c.y:.3f})")
ref = next(o for o in objs if o.name == "GazeboDais_Marble")
pts = [ref.matrix_world @ v.co for v in ref.data.vertices]
c = (Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))) + Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))) / 2
print("---- Luau table")
print('AevGazeboKit = { ref = "GazeboDais_Marble", centre = Vector3.new(%.3f, %.3f, %.3f), origins = { %s } }' % (
    c.x, c.z, -c.y, ", ".join(f"{n} = {{ {60 * i}, 0 }}" for i, (n, _) in enumerate(ORIGINS))))

show(objs)
render("aev_gazebo_overview.png", target=(120, 0, 14), distance=330, elev_deg=20, azim_deg=10, lens=35, size=(2000, 800))
for nm, tgt, dist, el, az in (("dais", (0, 0, 1.5), 60, 30, 20), ("columns", (60, 0, 9), 52, 18, 25), ("crown", (120, 0, 18), 62, 22, 25),
                              ("pedestal", (180, 0, 4), 14, 20, 30)):
    render(f"aev_gazebo_{nm}.png", target=tgt, distance=dist, elev_deg=el, azim_deg=az, size=(1000, 800))
render("aev_gazebo_gate_town.png", target=(240, 0, 22), distance=105, elev_deg=14, azim_deg=22, size=(1000, 1100))
render("aev_gazebo_gate_outside.png", target=(240, 0, 22), distance=105, elev_deg=14, azim_deg=158, size=(1000, 1100))
show(pv)
t = (PV_ORG[0], PV_ORG[1], 11)
render("aev_gazebo_combined_34.png", target=t, distance=72, elev_deg=10, azim_deg=35, lens=32, size=(1200, 1000))
render("aev_gazebo_combined_top.png", target=(0, -200, 5), distance=62, elev_deg=82, azim_deg=0, size=(1000, 1000))
sys.exit(1 if triangles_ok else 0)

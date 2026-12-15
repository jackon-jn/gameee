"""Hub hero kit: sculpted dark high-fantasy architecture (weathered stone, tarnished gold, carved timber).
Run: blender -b --python tools/blender_build_kit.py -- gazebo|tower|kit|all
1 Blender unit = 1 stud, Z up, front = +Y (Roblox local -Z). Writes art/export/hub_hero_<group>.glb, renders
art/renders/wave2_*.png and prints the per-mesh triangle counts plus the Luau origin table for HubHeroKit.luau."""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "lib"))
from common import Asset, reset, check, export_glb, render, PALETTE  # noqa: E402
import geo  # noqa: E402

RAD, S, C, PI = math.radians, math.sin, math.cos, math.pi
PALETTE.update({
    "HStone": (150, 142, 130), "HMarble": (206, 200, 188), "HRoof": (58, 66, 82), "HTimber": (70, 46, 30),
    "HRock": (96, 100, 84), "HGold": (190, 150, 70), "HObs": (28, 24, 30), "HRune": (90, 170, 220),
    "HGlass": (30, 34, 44), "HCloth": (120, 24, 32), "HPaper": (232, 220, 190), "HIron": (40, 40, 46),
    "BanIvory": (236, 228, 206), "BanObs": (24, 20, 28), "BanCrimson": (150, 28, 44), "BanGreen": (46, 96, 60),
    "BanBlack": (18, 18, 20), "BanEmber": (230, 92, 30), "BanBlue": (26, 44, 110), "BanSilver": (196, 204, 216),
})
GROUPS = {}


# ------------------------------------------------------------------ helpers
def ring(a, s, c, r0, r1, z0, z1, segs=72):
    geo.lathe(a, s, c, [(r0, z0), (r0, z1), (r1, z1), (r1, z0)], segs, closed=True)


def ribbon(a, s, pts, depth, th, y=0.0, bev=0.05, ext=0.15):
    """Bevelled bars along a polyline in the XZ plane (open), `depth` along y, `th` across."""
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        dx, dz = x1 - x0, z1 - z0
        L = math.hypot(dx, dz)
        a.box(s, ((x0 + x1) / 2, y, (z0 + z1) / 2), (L + ext * 2, depth, th), bev, ry=-math.atan2(dz, dx))


def lancet(w, hs, n=7):
    """Pointed (equilateral) arch outline: side up to z=hs then two arcs of radius w meeting at the apex."""
    L = [(-w / 2 + w - w * C(RAD(180 - 60 * i / n)) * -1 - w, hs) for i in range(0)]
    pts = [(-w / 2, 0), (-w / 2, hs)]
    for i in range(1, n + 1):
        t = RAD(180 - 60 * i / n)
        pts.append((w / 2 + w * C(t), hs + w * S(t)))
    for i in range(n - 1, -1, -1):
        t = RAD(180 - 60 * i / n)
        pts.append((-(w / 2 + w * C(t)), hs + w * S(t)))
    pts.append((w / 2, 0))
    return pts[:2] + pts[2:n + 2] + pts[n + 2:-1] + pts[-1:]


def rpt(R, cz, t):
    return R * C(t), cz + R * S(t)


def finial(a, s, c, h=5.0, r=0.9):
    geo.lathe(a, s, c, [(r, 0), (r * 0.5, 0.3 * h), (r * 1.1, 0.45 * h), (r * 0.4, 0.75 * h), (0, h)], 10)


def spandrels(a, s, w, h, hs, y=0.0, d=0.9):
    """Triangles that turn a w x h rectangular opening into a lancet (filler between the corners and the arc)."""
    n = 6
    arc = [(w / 2 + w * C(RAD(180 - 60 * i / n)), hs + w * S(RAD(180 - 60 * i / n))) for i in range(n + 1)]
    for sx in (-1, 1):
        corner = (sx * w / 2, h)
        prev = None
        for i in range(n + 1):
            p = (sx * arc[i][0] if sx < 0 else arc[i][0], arc[i][1])
            if sx > 0:
                p = (-arc[i][0], arc[i][1])
            # mirror: arc is built for the left side; sx>0 mirrors it
            p = (-arc[i][0] * (1 if sx < 0 else -1) * -1, arc[i][1]) if False else ((arc[i][0] if sx < 0 else -arc[i][0]), arc[i][1])
            if prev is not None and p[1] < h and prev[1] <= h:
                geo.prism(a, s, (0, y, 0), [corner, prev, p], d)
            prev = p


# ------------------------------------------------------------------ HERO 1: gazebo
def g_dais(a):
    rise = 2.4
    for i, R in enumerate((48, 44, 40, 36, 32)):
        z0 = rise * i
        top = z0 + rise
        geo.lathe(a, "HMarble", (0, 0, 0), [(R - .5, z0), (R, z0 + .35), (R + .1, z0 + .8), (R, top - 1.0), (R - .3, top - .6), (R - .9, top - .35), (R - .9, top), (0, top)], 72)
        ring(a, "HGold", (0, 0, 0), R - .35, R + .22, top - .62, top - .3)
        for k in range(24):
            ang = RAD(15 * k + 7.5)
            a.box("HRune", ((R + .02) * C(ang), (R + .02) * S(ang), z0 + 0.95), (.3, .5, 1.1), 0.04, rz=ang)
    top = rise * 5
    ring(a, "HGold", (0, 0, 0), 30.4, 31.1, top - .02, top + .12)
    for k in range(12):  # carved plinth feet where the columns stand
        pass
    for k in range(6):
        ang = RAD(60 * k)
        a.box("HStone", (28 * C(ang), 28 * S(ang), top + .4), (9.4, 9.4, 1.0), 0.15, rz=ang)


def g_column(a):
    geo.column(a, "HMarble", (0, 0, 0), 54, 4.4, 24, fluted=True)
    ring(a, "HGold", (0, 0, 0), 4.3, 5.0, 6.7, 7.5, 32)
    ring(a, "HGold", (0, 0, 0), 4.0, 4.7, 46.2, 47.0, 32)
    for k in range(16):
        ang = RAD(22.5 * k)
        a.box("HMarble", (5.0 * C(ang), 5.0 * S(ang), 49.6), (.8, 1.7, 4.0), 0.15, rz=ang, ry=RAD(14))
        ang2 = ang + RAD(11.25)
        a.box("HMarble", (4.5 * C(ang2), 4.5 * S(ang2), 48.6), (.6, 1.3, 2.8), 0.12, rz=ang2, ry=RAD(10))
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.ico("HGold", (sx * 6.3, sy * 6.3, 50.8), 1.2, 1)
    # carved relief bands up the shaft: book and world-tree lozenges
    for k in range(8):
        ang = RAD(45 * k)
        z = 24 + (k % 2) * 6
        a.box("HRune", (4.0 * C(ang), 4.0 * S(ang), z), (.35, 1.4, 3.2), 0.05, rz=ang)


def g_arch(a):
    span, rise, th, depth = 56, 9.0, 3.2, 3.8
    geo.arch(a, "HGold", (0, 0, 0), span, rise, depth, th, 0.0, 28, 0)
    hs = span / 2
    R = (rise * rise + hs * hs) / (2 * rise)
    cz = rise - R
    Rm = R + th / 2
    for deg in range(56, 125, 6):  # crockets along the extrados
        t = RAD(deg)
        x, z = rpt(R + th + .5, cz, t)
        a.box("HGold", (x, 0, z), (1.0, 1.0, 2.2), 0.1, ry=RAD(90) - t)
    for i, deg in enumerate((64, 74, 84, 96, 106, 116)):
        t = RAD(deg)
        x, z = rpt(Rm, cz, t)
        ry = -(t + RAD(90))
        tx, tz = C(t + RAD(90)), S(t + RAD(90))
        for sy in (-1, 1):
            y = sy * (depth / 2 + .16)
            if i % 2 == 0:  # open book
                for sg in (-1, 1):
                    a.box("HRune", (x + sg * 1.2 * tx, y, z + sg * 1.2 * tz), (2.1, .35, 2.2), 0.06, ry=ry + sg * RAD(8))
                a.box("HStone", (x, y, z), (.4, .45, 2.5), 0.05, ry=ry)
            else:  # world tree
                a.box("HRune", (x, y, z - 0.9), (.55, .35, 2.2), 0.05, ry=ry)
                a.ico("HRune", (x, y, z + .9), 1.35, 1, scale=(1, .25, 1))
                for sg in (-1, 1):
                    a.box("HRune", (x + sg * .9 * tx, y, z - 1.4 + sg * 0), (1.4, .3, .35), 0.04, ry=ry, rx=0)


def g_crown(a):
    pts = [(28 * C(RAD(60 * k)), 28 * S(RAD(60 * k))) for k in range(6)]
    for k in range(6):
        (x0, y0), (x1, y1) = pts[k], pts[(k + 1) % 6]
        L = math.hypot(x1 - x0, y1 - y0)
        ang = math.atan2(y1 - y0, x1 - x0)
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        a.box("HMarble", (mx, my, 0), (L + 3, 3.6, 3.2), 0.25, rz=ang)
        a.box("HGold", (mx, my, 2.0), (L + 2, 4.2, 0.7), 0.1, rz=ang)
        a.box("HGold", (mx, my, -2.0), (L + 2, 4.2, 0.5), 0.1, rz=ang)
        nx, ny = -S(ang), C(ang)
        for j in range(-4, 5):  # frieze of carved dentils
            a.box("HStone", (mx + C(ang) * j * 5.4 + nx * 1.9, my + ny * 1.9, -0.3), (1.6, .5, 1.8), 0.08, rz=ang)
        finial(a, "HGold", (x0, y0, 2.4), 7.5, 1.4)
    geo.lathe(a, "HGold", (0, 0, 10.5), [(0, -3.8), (2.4, -3.0), (3.9, -1.0), (3.9, 1.0), (2.4, 3.0), (0, 3.8)], 24)
    ring(a, "HRune", (0, 0, 10.5), 3.9, 4.15, -0.5, 0.5, 24)


def g_book(a):
    for side in (-1, 1):
        phi = -RAD(12) * side
        cs, sn = C(phi), S(phi)
        P0 = (side * 10.4, 0, 2.1)

        def put(s, c, size, bev=0.05, extra=0.0):
            x, y, z = c
            wx, wz = x * cs + z * sn, -x * sn + z * cs
            a.box(s, (P0[0] + wx, y, P0[2] + wz), size, bev, ry=phi + extra)

        put("HCloth", (0, 0, -.7), (22, 29.4, 0.8), 0.2)
        put("HGold", (side * 10.9, 0, -.7), (.5, 29.4, .9), 0.08)
        put("HGold", (0, 14.6, -.7), (22, .4, .9), 0.08)
        put("HGold", (0, -14.6, -.7), (22, .4, .9), 0.08)
        for k in range(18):  # fanned page block
            x = side * (-0.2 + k * 1.05 * 0.99) * 0.97 + (0 if side > 0 else 0)
            put("HPaper", (side * (-9.6 + k * 1.05), 0, 0.0 - (17 - k) * 0.004), (1.0, 27, 0.34 + k * 0.004), 0.02)
        for sy in (-1, 1):
            put("HGold", (side * 9.4, sy * 13.2, 0.16), (2.4, 2.4, .5), 0.1)
        # underside emblem: sun and world-tree on the back cover (the book is seen from below)
        put("HGold", (side * 1.0, 0, -1.18), (14, 2.6, .12), 0.02)
        put("HGold", (side * 1.0, 0, -1.18), (2.6, 14, .12), 0.02)
        put("HRune", (side * 1.0, 0, -1.28), (6, 6, .12), 0.02, extra=RAD(45))
    geo.lathe(a, "HGold", (0, 14.8, 0.5), [(0, 0), (1.3, 0), (1.3, 29.6), (0, 29.6)], 10, rz=0) if False else None
    a.cyl("HGold", (0, -14.8, 0.5), 1.2, 1.2, 29.6, 12, rx=-PI / 2)
    for sy in (-1, 1):
        a.ico("HGold", (0, sy * 14.9, 0.5), 1.6, 1)


def g_ring(a, R):
    n = 96
    geo.lathe(a, "HGold", (0, 0, 0), [(R - 1.4, -.35), (R - 1.4, .15), (R - 1.0, .35), (R + 1.0, .35), (R + 1.4, .15), (R + 1.4, -.35)], n, closed=True)
    for k in range(15):  # carved gap between the glowing glyph segments
        ang = RAD(24 * k + 12)
        for off, sz in ((0, (2.6, .8, .25)), (-.7, (.5, .5, .3)), (.7, (.5, .5, .3))):
            a.box("HRune", ((R + off) * C(ang), (R + off) * S(ang), .42), sz if off == 0 else sz, 0.03, rz=ang + PI / 2)
    for k in range(3):
        ang = RAD(120 * k)
        a.ico("HGold", (R * C(ang), R * S(ang), 0.2), 1.5, 1)


def build_gazebo():
    reset()
    objs, spec = [], [("HubGazeboDais", g_dais), ("HubGazeboColumn", g_column), ("HubGazeboArch", g_arch), ("HubGazeboCrown", g_crown),
                      ("HubNarratorBook", g_book), ("HubRuneRing1", lambda a: g_ring(a, 30)), ("HubRuneRing2", lambda a: g_ring(a, 37)),
                      ("HubRuneRing3", lambda a: g_ring(a, 44))]
    origins = {}
    for i, (name, fn) in enumerate(spec):
        a = Asset(name, (200 * i, 0, 0))
        fn(a)
        objs += a.finish()
        origins[name] = 200 * i
    return objs, origins


# ------------------------------------------------------------------ HERO 2: Book Tower facade + guardians
def pier(a, sx):
    """One side of the facade: tapered masonry rings, stone ribs, lancet windows, chipped battlements."""
    rng = random.Random(11 if sx < 0 else 12)
    tiers = ((16, 66, 0, 52), (16, 54, 52, 88), (16, 42, 88, 118))
    for x0, x1, z0, z1 in tiers:
        xc, w, h = sx * (x0 + x1) / 2, x1 - x0, z1 - z0
        a.box("HStone", (xc, -4.5, (z0 + z1) / 2), (w, 11, h), 0.5)
        for k in range(int(h // 4)):  # masonry courses with chipped blocks
            z = z0 + 2 + 4 * k
            for j in range(int(w // 5)):
                if rng.random() < .8:
                    a.box("HStone", (sx * (x0 + 2.5 + 5 * j + rng.uniform(-.4, .4)), 1.2, z), (4.7, .7, 3.6), 0.2)
        a.box("HGold", (xc, 1.3, z1 - .3), (w + .6, 1.6, .7), 0.1)  # string course
        a.box("HMarble", (xc, 1.4, z0 + .5), (w + 1.4, 2.6, 1.4), 0.2)
    # stone ribs
    for xr in (18, 30, 42, 56):
        zt = 118 if xr < 42 else (88 if xr < 54 else 52)
        a.box("HMarble", (sx * xr, 2.4, zt / 2), (2.0, 2.4, zt), 0.3)
        finial(a, "HGold", (sx * xr, 2.4, zt), 6, 1.0)
    # recessed lancet windows (3 per pier stack)
    for xc, zc, ww, hh in ((41, 22, 9, 22), (31, 70, 8, 14), (29, 102, 7, 9)):
        pts = [(sx * (xc + dx), z) for dx, z in lancet(ww, hh)]
        ribbon(a, "HMarble", [(sx * xc + (px - sx * xc), zc + pz) for px, pz in [(p[0], p[1]) for p in pts]], 1.4, 1.1, 1.6, 0.1)
        geo.prism(a, "HGlass", (sx * xc, 0.9, zc), [(-ww / 2 + .5, 0), (ww / 2 - .5, 0), (ww / 2 - .5, hh), (0, hh + ww * 0.85), (-ww / 2 + .5, hh)], 0.5)
        a.box("HMarble", (sx * xc, 2.0, zc - .4), (ww + 2.4, 2.2, .8), 0.15)
        a.box("HGold", (sx * xc, 1.4, zc + hh * .5), (.4, .6, hh), 0.05)  # mullion
    # battlements
    zt = 118
    for k in range(int((66 - 16) // 6.2)):
        x = 16 + 3 + k * 6.2
        if x > 42 + 20 and False:
            continue
    for k in range(7):
        x = 17.5 + k * 6.0
        zz = 118 + 0.6
        if x < 42:
            h = 6.5 - rng.random() * 1.6
            a.box("HStone", (sx * (x + 1.5), -1.0, zz + h / 2 + .6), (4.2, 6.5, h), 0.35)
    for k in range(5):  # lower tier battlements (chipped)
        x = 17.5 + k * 6.0
        if x < 54:
            h = 5.5 - rng.random() * 1.4
            a.box("HStone", (sx * (x + 1.5), -1.0, 88 + h / 2 + .6), (4.2, 6.5, h), 0.35)
    for k in range(7):
        x = 17.5 + k * 6.6
        h = 5.0 - rng.random() * 1.4
        a.box("HStone", (sx * (x + 1.5), -1.0, 52 + h / 2 + .6), (4.4, 6.5, h), 0.35)
    # carved jamb pilasters (part of the pier so the arch piece never hulls the opening shut)
    a.box("HGold", (sx * 16.4, 1.6, 22), (1.6, 2.0, 44), 0.2)
    a.box("HMarble", (sx * 19.0, 1.8, 22), (3.4, 2.4, 44), 0.3)
    # engaged gold sconce hooks for the braziers
    a.box("HGold", (sx * 19, 3.4, 20), (1.4, 1.8, 1.4), 0.2)


def f_pier(a, sx):
    pier(a, sx)


def f_lintel(a):
    """Pointed portal arch (32 wide, 45 to the springing), gold archivolts, battlemented lintel across the top."""
    span = 32
    hs = 45.0
    a.box("HStone", (0, -4.5, 45 + 30), (36, 11, 60), 0.5)
    for k in range(6):
        a.box("HStone", (-14 + k * 5.6, 1.2, 62 + (k % 3) * 11), (5.0, .7, 8), 0.2)
    pts = [(x, hs + z) for x, z in lancet(span, 0, 10)]
    ribbon(a, "HGold", pts, 2.4, 2.2, 1.6, 0.2)
    ribbon(a, "HMarble", [(x, z + 2.4) for x, z in pts], 2.2, 2.8, 1.4, 0.2)
    ribbon(a, "HStone", [(x, z + 5.4) for x, z in pts], 1.8, 3.0, 1.2, 0.2)
    a.box("HGold", (0, 2.0, 45 + span * .866 + 7.8), (3.2, 2.4, 3.2), 0.3, ry=RAD(45))
    a.ico("HGold", (0, 2.4, 45 + span * .866 + 11.5), 3.0, 2, scale=(1, .5, 1))  # sun-and-book boss
    for k in range(7):  # battlements across the top
        h = 7.5 - random.Random(k).random() * 1.5
        a.box("HStone", (-15 + k * 5.0, -1.0, 75 + h / 2), (3.8, 6.5, h), 0.35)


def f_doors(a):
    """Two carved timber leaves swung open against the jambs, with gold studs and straps."""
    for sx in (-1, 1):
        hx = sx * 15.5
        a.box("HTimber", (hx - sx * 0.9, -5.2, 21.5), (1.0, 11.0, 43), 0.15)
        for r in range(4):
            for c in range(2):
                a.box("HTimber", (hx - sx * 1.5, -5.2 - 2.4 + c * 4.8 + 0.0, 6 + r * 10), (.5, 4.0, 8.0), 0.2)
        for r in range(5):
            a.box("HGold", (hx - sx * 1.35, -5.2, 4 + r * 9), (.5, 10.6, .7), 0.1)
            for c in range(5):
                a.ico("HGold", (hx - sx * 1.65, -5.2 - 4 + c * 2.0, 4 + r * 9), .42, 1)


def g_brazier(a, h=18.0):
    a.cyl("HStone", (0, 0, 0), 4.2, 3.4, 2.6, 8)
    geo.lathe(a, "HGold", (0, 0, 2.6), [(2.6, 0), (1.3, .8), (1.0, 2.2), (1.0, h * .5), (1.9, h * .56), (1.1, h * .62), (3.2, h * .72), (5.0, h * .85), (5.3, h - 2.6),
                                       (4.8, h - 2.6), (4.2, h * .78), (0, h * .72)], 20)
    for k in range(4):
        ang = RAD(90 * k + 45)
        a.box("HGold", (3.3 * C(ang), 3.3 * S(ang), 5.2), (.5, .5, 5.0), 0.08, rz=ang, ry=RAD(30))
    ring(a, "HGold", (0, 0, 2.6), 5.0, 5.7, h - 3.4, h - 2.6, 20)
    for k in range(8):
        ang = RAD(45 * k)
        a.box("HGold", (5.3 * C(ang), 5.3 * S(ang), h - 2.0), (.5, .5, 1.4), 0.08, rz=ang)


def g_guardian(a):
    a.box("HStone", (0, 0, 1.5), (14, 14, 3), 0.35)
    a.box("HStone", (0, 0, 4.5), (12, 12, 3), 0.35)
    a.box("HGold", (0, 0, 6.15), (13.2, 13.2, .6), 0.1)
    geo.lathe(a, "HStone", (0, 0, 6.3), [(6.2, 0), (5.6, 7), (4.7, 14), (4.1, 20)], 20)
    ring(a, "HGold", (0, 0, 6.3), 4.0, 4.5, 19.6, 20.5, 20)
    a.ico("HStone", (0, 0, 31), 4.8, 2, scale=(1.15, .72, 1.1))
    a.ico("HGold", (0, 3.2, 31.5), 3.4, 1, scale=(1, .22, 1.1))
    for sx in (-1, 1):
        a.ico("HGold", (sx * 6.0, 0, 34.5), 2.7, 1, scale=(1, 1, .7))
        a.box("HStone", (sx * 7.4, 0, 28.5), (2.9, 3.0, 11), 0.5, ry=sx * RAD(-6))
    a.ico("HMarble", (0, 0, 38.8), 3.3, 2)
    geo.lathe(a, "HGold", (0, 0, 39.2), [(3.7, 0), (3.5, 2.2), (2.6, 3.8), (0, 4.5)], 14)
    a.box("HGold", (0, 0, 43.6), (.8, 5.6, 3.0), 0.15)
    a.box("HObs", (0, 2.6, 38.8), (4.4, .6, .6), 0.05)
    a.cyl("HTimber", (-9.6, 1.6, 4.5), .5, .5, 41, 8)
    geo.lathe(a, "HGold", (-9.6, 1.6, 45.5), [(1.2, 0), (.5, 1.2), (.9, 2.2), (0, 6.5)], 8)
    a.box("HGold", (9.6, 2.4, 27), (.9, 7.5, 11.5), 0.3)
    a.ico("HRune", (10.1, 2.4, 27), 1.6, 1, scale=(.3, 1, 1))
    a.box("HCloth", (0, -3.6, 25), (11, .5, 22), 0.15)  # cloak behind


def build_tower():
    reset()
    objs, origins = [], {}
    for i, (name, fn) in enumerate((("HubFacadeL", lambda a: f_pier(a, -1)), ("HubFacadeR", lambda a: f_pier(a, 1)), ("HubFacadeArch", f_lintel),
                                    ("HubFacadeDoors", f_doors), ("HubBrazier", g_brazier), ("HubGuardian", g_guardian))):
        a = Asset(name, (200 * i, 0, 0))
        fn(a)
        objs += a.finish()
        origins[name] = 200 * i
    return objs, origins


# ------------------------------------------------------------------ HERO 3: modular wing kit
def k_band(a):
    """20-long carved band (plinth, string course or frieze): blind lancet arcade over a moulded base."""
    a.box("HStone", (0, 0.2, 2.8), (20, 1.6, 5.6), 0.2)
    a.box("HMarble", (0, .9, .6), (20.4, 2.4, 1.2), 0.2)
    a.box("HMarble", (0, 1.0, 5.9), (20.4, 2.6, 1.0), 0.2)
    for k in range(4):
        x = -7.5 + 5 * k
        ribbon(a, "HStone", [(x + dx, 1.6 + z) for dx, z in lancet(3.4, 0.6, 5)], 0.6, 0.5, 1.2, 0.05)
        a.box("HGold", (x, 1.6, 4.8), (.4, .6, .4), 0.08)
    for k in range(10):
        a.box("HGold", (-9 + 2 * k, 1.5, 6.3), (.5, .5, .5), 0.1)


def k_lancet(a, h, name_h):
    """Window surround for an 8 wide opening h tall (origin = centre of the sill on the wall face)."""
    w = 8.0
    for sx in (-1, 1):
        a.box("HMarble", (sx * 5.0, .7, h / 2), (2.2, 1.6, h), 0.2)
    a.box("HMarble", (0, 1.2, -.3), (13.5, 2.6, .8), 0.15)
    spandrels(a, "HStone", w, h, h * 0.55, 0.3, 0.9)
    ribbon(a, "HMarble", [(x * 1.18, h * 0.55 + z * 1.18 + 0.2) for x, z in lancet(w, 0, 6)][1:-1], 1.2, 1.2, .7, 0.08)
    a.box("HGold", (0, .9, h + 4.9), (.9, 1.0, .9), 0.1, ry=RAD(45))
    for sx in (-1, 1):
        a.box("HRune", (sx * 3.9, .3, h * .5), (.2, .3, h * .8), 0.02)


def k_buttress(a):
    for i, (w, z0, z1) in enumerate(((6.4, 0, 10), (5.2, 10, 18), (4.0, 18, 25))):
        a.box("HStone", (0, 7 - w / 2 + 0.0, (z0 + z1) / 2), (w, w, z1 - z0), 0.3)
        a.box("HMarble", (0, 7 - w / 2, z1 + .15), (w + .8, w + .8, .5), 0.12)
    finial(a, "HGold", (0, 4.0, 25.4), 6.0, 0.9)
    # flying arm back to the wall face (y = 0)
    for k in range(8):
        t = k / 7
        z = 22.5 - 3 * t * t
        y = 2.2 - 3.8 * t
        a.box("HStone", (0, .1 + (1 - t) * 1.5 + 0.5, 21.6 + 3.0 * t - 1.8 * t * t), (1.8, 2.6, 2.0), 0.25, rx=RAD(-20 * (1 - t)))
    a.box("HStone", (0, 0.4, 22.4), (2.6, 2.0, 2.4), 0.25)


def k_roof(a):
    geo.gable_roof(a, "HRoof", (0, 0, 0), 40, 30, 12, overhang=3.0, thickness=0.9, rows=16, row_step=0.3)
    for sy in (-1, 1):
        a.box("HTimber", (0, sy * 18.2, 1.0), (45, .8, 1.4), 0.1, rx=sy * RAD(-1))
    for sx in (-1, 1):
        a.prism = None
        geo.prism(a, "HStone", (sx * 20.1, 0, 0), [(-15, 0.02), (15, 0.02), (0, 12.0)], 0.8, rz=PI / 2) if False else None
    for sx in (-1, 1):
        a.box("HGold", (sx * 24.0, 0, 12.8), (.6, .6, .6), 0.1)
        finial(a, "HGold", (sx * 23.6, 0, 12.0), 3.4, 0.7)
    for sy in (-1, 1):  # carved timber bargeboard along the eave
        a.box("HTimber", (0, sy * 18.4, -.6), (46, .7, 1.2), 0.15)


def k_door(a):
    w, h = 22.0, 24.0
    for sx in (-1, 1):
        a.box("HMarble", (sx * 12.6, 1.0, h / 2), (3.2, 2.2, h), 0.3)
        a.box("HGold", (sx * 10.9, 1.9, h / 2), (.5, .6, h), 0.05)
    a.box("HMarble", (0, 1.2, -0.1), (w + 7, 2.8, .6), 0.15)
    spandrels(a, "HStone", w, h, h * .6, .3, 1.2)
    ribbon(a, "HMarble", [(x * 1.12, h * .6 + z * 1.12 + .2) for x, z in lancet(w, 0, 8)][1:-1], 1.6, 2.2, .9, 0.12)
    ribbon(a, "HGold", [(x * 1.02, h * .6 + z * 1.02) for x, z in lancet(w, 0, 8)][1:-1], .6, .5, 1.5, 0.05)
    a.ico("HGold", (0, 1.5, h * .6 + w * .866 * 1.12 + 1.8), 1.7, 1, scale=(1, .4, 1))
    for sx in (-1, 1):  # open timber leaves swung back against the reveal
        hx = sx * 11.6
        a.box("HTimber", (hx + sx * 0.0, 5.6, 11.4), (.9, 10.8, 22.5), 0.15)
        for r in range(3):
            a.box("HTimber", (hx - sx * .6, 5.6, 4 + r * 7), (.5, 8.0, 5.4), 0.2)
            for c in range(3):
                a.ico("HGold", (hx - sx * .95, 2.6 + c * 3.0, 4 + r * 7), .35, 1)
        a.box("HIron", (hx - sx * .6, 5.6, 9), (.4, 10.4, .8), 0.05)


def kingdom(a, name, cloth, trim, emblem):
    a.box(cloth, (0, 0, -9), (6.4, .35, 17), 0.05)
    for sx in (-1, 1):
        geo.prism(a, cloth, (sx * 1.6, 0, -18.8), [(-1.6, 1.8), (1.6, 1.8), (0, -1.8)], .3) if False else None
    geo.prism(a, cloth, (0, 0, -19.3), [(-3.2, 2.2), (3.2, 2.2), (1.6, -2.2), (0, 0), (-1.6, -2.2)], .35) if False else None
    a.box(cloth, (-1.65, 0, -19.0), (3.0, .35, 3.0), 0.05, ry=RAD(45) * 0)
    a.box(cloth, (1.65, 0, -19.0), (3.0, .35, 3.0), 0.05)
    a.box("HGold", (0, 0, .5), (8.0, 1.0, 1.0), 0.15)
    for sx in (-1, 1):
        a.ico("HGold", (sx * 4.2, 0, .5), .8, 1)
    a.box(trim, (0, .25, -.4), (6.4, .3, .8), 0.03)
    a.box(trim, (-3.1, .22, -9), (.4, .3, 17), 0.03)
    a.box(trim, (3.1, .22, -9), (.4, .3, 17), 0.03)
    emblem(a, trim)


def em_sun(a, t):
    a.ico(t, (0, .3, -8), 1.5, 1, scale=(1, .2, 1))
    for k in range(12):
        ang = RAD(30 * k)
        a.box(t, (2.6 * S(ang), .3, -8 + 2.6 * C(ang)), (.5, .15, 1.6), 0.02, ry=-ang)


def em_fang(a, t):
    for sx in (-1, 1):
        a.box(t, (sx * 1.1, .3, -7.5), (.8, .15, 5.0), 0.03, ry=sx * RAD(12))
    a.box(t, (0, .3, -5), (3.4, .15, .6), 0.03)
    a.ico(t, (0, .3, -10.5), 1.0, 1, scale=(1, .2, 1))


def em_leaf(a, t):
    a.ico(t, (0, .3, -8), 3.0, 1, scale=(.7, .1, 1.35))
    a.box("HGold", (0, .45, -8), (.3, .12, 6.6), 0.02)
    for k in range(3):
        for sx in (-1, 1):
            a.box("HGold", (sx * .9, .45, -6.5 - k * 1.5), (1.8, .12, .25), 0.02, ry=sx * RAD(35))


def em_dragon(a, t):
    for sx in (-1, 1):
        a.box(t, (sx * 1.7, .3, -7), (.8, .15, 5.0), 0.03, ry=sx * RAD(35))
        a.box(t, (sx * 2.8, .3, -5), (1.6, .15, .5), 0.03, ry=sx * RAD(-25))
    a.ico(t, (0, .3, -9), 1.1, 1, scale=(1, .2, 1.4))


def em_star(a, t):
    for k in range(8):
        ang = RAD(45 * k)
        L = 4.6 if k % 2 == 0 else 3.0
        a.box(t, (L / 2 * S(ang), .3, -8 + L / 2 * C(ang)), (.5, .15, L), 0.02, ry=-ang)
    a.ico(t, (0, .3, -8), .9, 1, scale=(1, .2, 1))


def k_rune_stag(a):
    a.box("HStone", (0, 0, 1.0), (10, 6, 2.0), 0.4)
    a.box("HGold", (0, 0, 2.15), (10.6, 6.6, .3), 0.05)
    a.ico("HRock", (0, 0, 8.4), 3.2, 2, scale=(.85, 2.1, .95), jitter=.06, seed=3)
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.cyl("HRock", (sx * 1.3, sy * 3.4, 2.3), .55, .38, 5.4, 8)
    a.cyl("HRock", (0, 5.0, 9.4), 1.15, .75, 5.5, 10, rx=RAD(-35))
    a.ico("HRock", (0, 7.4, 14.2), 1.2, 1, scale=(.8, 1.4, .9))
    for sx in (-1, 1):
        a.box("HRock", (sx * .7, 6.6, 15.2), (.4, .3, 1.2), 0.05, rz=sx * RAD(-15))
        base = Vector((sx * .6, 6.4, 15.4))
        a.cyl("HRock", tuple(base), .22, .15, 4.4, 6, ry=sx * RAD(25), rx=RAD(-10))
        for k in range(3):
            a.cyl("HRock", (base.x + sx * (1.6 + k * .7), base.y - .5 * k, base.z + 3.6 + k * 1.1), .13, .06, 2.4, 5, ry=sx * RAD(10 + k * 12), rx=RAD(-8))
    a.ico("HGold", (0, 4.6, 12.0), 1.35, 1, scale=(1, .5, .6))
    for k in range(4):
        a.box("HRune", (-0.0 + (-1) ** k * 2.7, -0.4 + k * 1.1, 9.5), (.12, .8, .5), 0.02, rz=0)
        a.box("HRune", ((-1) ** k * 2.8, -1.6 + k * 1.3, 8.3 + (k % 2)), (.12, 1.1, .35), 0.02)
    a.ico("HRune", (0, 7.8, 14.3), .22, 1)


def build_kit():
    reset()
    objs, origins = [], {}
    items = [("HubWallBand", k_band), ("HubLancetTall", lambda a: k_lancet(a, 10.0, "t")), ("HubLancetShort", lambda a: k_lancet(a, 7.0, "s")),
             ("HubButtress", k_buttress), ("HubRoofGable", k_roof), ("HubDoorway", k_door), ("HubRuneStag", k_rune_stag)]
    for nm, cl, tr, em in (("Solarian", "BanIvory", "HGold", em_sun), ("Noctis", "BanObs", "BanCrimson", em_fang), ("Sylvana", "BanGreen", "BanIvory", em_leaf),
                           ("Draconic", "BanBlack", "BanEmber", em_dragon), ("Astral", "BanBlue", "BanSilver", em_star)):
        items.append((f"HubBanner{nm}", (lambda c, t, e: lambda a: kingdom(a, "", c, t, lambda aa, tt: e(aa, tt)))(cl, tr, em)))
    for i, (name, fn) in enumerate(items):
        a = Asset(name, (100 * i, 0, 0))
        fn(a)
        objs += a.finish()
        origins[name] = 100 * i
    return objs, origins


GROUPS = {"gazebo": build_gazebo, "tower": build_tower, "kit": build_kit}


def report(group, objs, origins):
    ok = check(objs)
    per = {}
    for o in objs:
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        asset = o.name.rsplit("_", 1)[0]
        per[asset] = per.get(asset, 0) + t
    print("---- TRIS per asset:", per, "TOTAL", sum(per.values()))
    ref = objs[0]
    pts = [ref.matrix_world @ v.co for v in ref.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (mn + mx) / 2
    print(f'LUAU {group} ref="{ref.name}" centre=Vector3.new({c.x:.3f}, {c.z:.3f}, {-c.y:.3f}) origins=', origins)
    return ok


def main():
    grp = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "all"
    bad = 0
    for g in (GROUPS if grp == "all" else [grp]):
        objs, origins = GROUPS[g]()
        bad += report(g, objs, origins)
        export_glb(objs, f"hub_hero_{g}.glb")
        shots = {
            "gazebo": [("wave2_gazebo_dais.png", (0, 0, 6), 150, 25, 20), ("wave2_gazebo_column.png", (200, 0, 28), 90, 12, 30),
                       ("wave2_gazebo_arch.png", (400, 0, 4), 70, 5, 0), ("wave2_gazebo_crown.png", (600, 0, 6), 90, 30, 30),
                       ("wave2_gazebo_book.png", (800, 0, 2), 70, 20, 20), ("wave2_gazebo_ring.png", (1000, 0, 0), 90, 40, 20)],
            "tower": [("wave2_tower_facade.png", (100, 0, 60), 340, 8, 180), ("wave2_tower_guardian.png", (1000, 0, 25), 110, 10, 200),
                      ("wave2_tower_brazier.png", (800, 0, 9), 40, 12, 20)],
            "kit": [("wave2_kit_band_lancet.png", (50, 0, 5), 70, 5, 0), ("wave2_kit_roof.png", (400, 0, 6), 110, 25, 30),
                    ("wave2_kit_door.png", (500, 0, 14), 70, 5, 0), ("wave2_kit_banners.png", (750, 0, -9), 80, 3, 0),
                    ("wave2_kit_stag.png", (600, 0, 8), 40, 12, 30)],
        }[g]
        for fname, tgt, dist, el, az in shots:
            render(fname, target=tgt, distance=dist, elev_deg=el, azim_deg=az, size=(1000, 800))
    sys.exit(1 if bad else 0)


main()

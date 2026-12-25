"""Gates and street lights of the Royal Capital pilot district: Gatehouse, MarketGate, BridgeHouse, StreetLamp, WallLantern.
Frame: front = +Y, Z up, origin = centre of the opening on the ground (lamps: base centre / wall point)."""
import math
import blender_village_kit as vk
import geo
import common
from blender_village_kit import Fr, bar

PI = math.pi


# ------------------------------------------------------------------ shared pieces
def lamp(G, q, h=1.5, w=1.0):
    """Hanging lantern: Glow core in an Iron cage, q = hook point on top."""
    x, y, z = q
    zb = z - 0.7 - h
    G.cyl('Iron', (x, y, z - 0.7), w * 0.8, 0.12, 0.7, 4, rz=PI / 4)
    G.box('Glow', (x, y, zb + h / 2), (w - 0.2, w - 0.2, h), 0.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            G.box('Iron', (x + sx * w / 2, y + sy * w / 2, zb + h / 2), (0.16, 0.16, h + 0.1), 0.0)
    G.box('Iron', (x, y, zb - 0.1), (w + 0.2, w + 0.2, 0.2), 0.0)
    G.cyl('Iron', (x, y, z - 0.1), 0.2, 0.2, 0.3, 4)


def wall_lantern(F, q, rz=0.0):
    """Iron bracket from a wall (+v = out) with a hanging lantern at 2.3; q = point on the wall."""
    G = F.sub(q, rz)
    G.box('Iron', (0, 0.1, 0), (0.7, 0.4, 0.8), 0.0)
    G.box('Iron', (0, 1.2, 0), (0.3, 2.4, 0.3), 0.0)
    G.box('Iron', (0, 1.0, -0.7), (0.2, 0.2, 2.1), 0.0, rx=-math.atan2(1.8, 1.2))
    lamp(G, (0, 2.3, -0.15))


def banner_book(F, q, w=4.6, h=12.0, suf='ClothBlue', coin=False):
    """Banner hanging from an Iron pole (+v = out), top at q, with a Gold open book (or coin)."""
    G = F.sub(q)
    G.cyl('Iron', (-w / 2 - 0.5, 0.8, 0), 0.15, 0.15, w + 1.0, 5, ry=PI / 2)
    for sx in (-1, 1):
        G.cyl('Gold', (sx * (w / 2 + 0.6), 0.8, -0.2), 0.3, 0.05, 0.5, 5, rx=PI / 2)
        G.box('Iron', (sx * (w / 2 - 0.3), 0.4, 0), (0.2, 0.8, 0.2), 0.0)
    G.prism(suf, [(-w / 2, -0.2), (w / 2, -0.2), (w / 2, -h), (0, -h + 1.6), (-w / 2, -h)], 0.55, 0.8, 0.0)
    G.prism('Gold', [(-w / 2 - 0.05, -0.1), (w / 2 + 0.05, -0.1), (w / 2 + 0.05, -0.7), (-w / 2 - 0.05, -0.7)], 0.5,
            0.85, 0.0)
    zc = -h * 0.45
    if coin:
        G.cyl('Gold', (0, 0.8, zc), 1.7, 1.7, 0.12, 10, rx=-PI / 2)
        G.cyl('Gold', (0, 0.9, zc), 1.0, 1.0, 0.12, 10, rx=-PI / 2)
        return
    for s in (-1, 1):  # two pages around a gap for the spine
        G.prism('Gold', [(s * 0.15, zc - 1.1), (s * 1.7, zc - 1.4), (s * 1.7, zc + 0.9), (s * 0.15, zc + 1.2)], 0.8, 0.9, 0.0)
    G.prism('Gold', [(-1.8, zc - 1.7), (1.8, zc - 1.7), (1.8, zc - 1.45), (-1.8, zc - 1.45)], 0.8, 0.9, 0.0)


def strut(F, suf, p0, p1, th, v):
    """Box from p0 to p1 (u, z) at depth v, th x th."""
    du, dz = p1[0] - p0[0], p1[1] - p0[1]
    F.box(suf, ((p0[0] + p1[0]) / 2, v, (p0[1] + p1[1]) / 2), (th, th, math.hypot(du, dz)), 0.0, ry=math.atan2(du, dz))


def slit(F, u, z, h=4.0, y=0.0):
    """Arrow slit: Stone frame standing proud with a dark Glass slot (wall face at v = y)."""
    F.box('Stone', (u, y + 0.1, z + h / 2), (1.9, 0.7, h + 1.4), 0.0)
    F.box('Glass', (u, y + 0.4, z + h / 2), (0.7, 0.3, h), 0.0)


def window(F, u, z, y=0.0, w=2.6, h=4.6):
    """Lit window: Stone sill, Timber frame with a mullion, Glass pane (wall face at v = y)."""
    F.box('Stone', (u, y + 0.35, z - 0.1), (w + 1.0, 0.9, 0.4), 0.0)
    F.box('Timber', (u, y + 0.1, z + h / 2), (w + 0.8, 0.5, h + 0.8), 0.0)
    F.box('Glass', (u, y + 0.4, z + h / 2), (w, 0.3, h), 0.0)
    F.box('Timber', (u, y + 0.55, z + h / 2), (0.35, 0.3, h), 0.0)


def col_plinth(F, u, v, h, r=1.3):
    """Engaged round column with a square foot and capital, axis at (u, v)."""
    F.box('Stone', (u, v, 0.5), (3.0, 3.0, 1.0), 0.0)
    F.cyl('Stone', (u, v, 0.9), r, r * 0.88, h - 2.0, 8)
    F.box('Stone', (u, v, h - 0.7), (3.0, 3.0, 1.4), 0.0)


def moss(F, items):
    for u, v, w, d in items:
        F.box('Moss', (u, v, 0.45), (w, d, 0.9), 0.0, rz=0.3 * (u % 3))


def lean(objs):
    """Drop the finish() Bevel modifier (saves triangles; the modelled chamfers stay)."""
    for o in objs:
        if "Bevel" in o.modifiers:
            o.modifiers.remove(o.modifiers["Bevel"])


def view(name, x0, tag, target, dist, elev, azim, lens=28):
    """Extra render (from inside a passage, close-ups); the group strip is made later by the kit."""
    t = (x0 + target[0], target[1], target[2])
    common.render(f"capital_{name}_{tag}.png", t, dist, elev, azim, lens, (900, 700))


def pier_top(W, cx, w, d, z, inner, col=None):
    """Corbelled top of a pier: flared band, low parapet and merlons on the three outer sides (inner = side towards
    the middle, left open for the roof); the body ends at z + 0.7 and the merlons reach z + 3.3."""
    W.box('Stone', (cx, 0, z - 0.6), (w + 1.2, d + 1.2, 1.6), 0.2)
    zt = z + 1.4
    for ey in (-1, 1):
        W.box('Stone', (cx, ey * (d / 2 - 0.7), zt), (w, 1.4, 1.4), 0.0)
        for u in (-w / 2 + 2.0, 0, w / 2 - 2.0):
            W.box('Stone', (cx + u, ey * (d / 2 - 0.7), zt + 1.3), (3.0, 1.4, 1.2), 0.0)
    ex = -inner
    W.box('Stone', (cx + ex * (w / 2 - 0.7), 0, zt), (1.4, d - 2.8, 1.4), 0.0)
    for y in (-3.5, 0, 3.5):
        W.box('Stone', (cx + ex * (w / 2 - 0.7), y, zt + 1.3), (1.4, 2.2, 1.2), 0.0)


# ------------------------------------------------------------------ Gatehouse
def tower(W, col, sx):
    """One gate tower (20 x 44, battlements at 46, half-timbered top storey under a steep hip roof)."""
    cx = 27.0 * sx
    W.box('Stone', (cx, 0, 21), (20, 44, 42), 0.3)
    W.box('Stone', (cx, 0, 1.3), (21.6, 45.6, 2.6), 0.4)  # plinth
    for z, e in ((14.5, 0.8), (31.0, 1.0)):  # string courses
        W.box('Stone', (cx, 0, z), (20 + e, 44 + e, 0.9), 0.0)
    W.box('Stone', (cx, 0, 38.9), (21.0, 45.0, 1.8), 0.25)  # bell-cast under the corbel course
    W.box('Stone', (cx, 0, 41.0), (21.8, 45.8, 2.0), 0.25)  # corbel course
    for ex in (-1, 1):  # corner pilasters (the passage-side corners are the engaged columns)
        if ex != sx:
            continue
        for ey in (-1, 1):
            W.box('Stone', (cx + ex * 9.75, ey * 21.75, 21.0), (1.7, 1.7, 36.8), 0.0)
    # parapet ring with merlons
    W.box('Stone', (cx, 21.9, 43.2), (21.4, 1.6, 2.4), 0.0)
    W.box('Stone', (cx, -21.9, 43.2), (21.4, 1.6, 2.4), 0.0)
    for ex in (-1, 1):
        W.box('Stone', (cx + ex * 9.9, 0, 43.2), (1.6, 42.2, 2.4), 0.0)
    for u in (-7.5, 0, 7.5):
        for ey in (-1, 1):
            W.box('Stone', (cx + u, ey * 21.9, 45.2), (2.4, 1.6, 1.6), 0.0)
    for y in (-15, -7.5, 0, 7.5, 15):
        for ex in (-1, 1):
            W.box('Stone', (cx + ex * 9.9, y, 45.2), (1.6, 2.4, 1.6), 0.0)
    for ex in (-1, 1):
        for ey in (-1, 1):
            W.box('Stone', (cx + ex * 9.9, ey * 21.9, 45.2), (2.2, 2.2, 1.6), 0.0)
    # upper storey: plaster with timber frame, steep slate hip roof (top at 70.3)
    W.box('Plaster', (cx, 0, 47.5), (16, 34, 11), 0.25)
    W.box('Timber', (cx, 0, 42.6), (16.8, 34.8, 1.0), 0.0)
    W.box('Timber', (cx, 0, 52.6), (16.8, 34.8, 1.2), 0.0)
    for ex in (-1, 1):
        for ey in (-1, 1):
            W.box('Timber', (cx + ex * 8.0, ey * 17.0, 47.5), (1.0, 1.0, 10.6), 0.0)
        for y in (-8.5, 0, 8.5):
            W.box('Timber', (cx + ex * 8.1, y, 47.5), (0.8, 0.9, 10.0), 0.0)
    for ey in (-1, 1):
        for u in (-4.0, 4.0):
            W.box('Timber', (cx + u, ey * 17.1, 47.5), (0.8, 0.9, 10.0), 0.0)
        F = W.sub((cx, ey * 17.2, 43.0), 0.0 if ey > 0 else PI)
        window(F, 0, 2.6, w=3.0, h=4.6)
    geo.hip_roof(W.a, 'Roof', (cx, 0, 53.2), 16, 34, 17.2, 1.4, 0.6, rows=2)
    # fronts and back: slits, lit windows, banner; sides: slits
    for ey in (-1, 1):
        F = W.sub((cx, ey * 22.0, 0), 0.0 if ey > 0 else PI)
        slit(F, -6.5, 20.0)
        slit(F, 6.5, 20.0)
        slit(F, -6.5, 8.0, 3.2)
        slit(F, 6.5, 8.0, 3.2)
        window(F, -6.5, 33.0)
        window(F, 6.5, 33.0)
        banner_book(F, (0, 0, 40.5), 4.6, 13.0)
    for ex in (-1, 1):
        if ex != sx:
            continue
        F = W.sub((cx + ex * 10.0, 0, 0), -PI / 2 * ex)
        for u in (-13.0, 0.0, 13.0):
            slit(F, u, 20.0)
        for u in (-6.5, 6.5):
            window(F, u, 32.0)
    for ey in (-1, 1):  # moss and rubble at the foot of the outer walls
        moss(W, [(cx - 6, ey * 22.4, 1.0, 1.0), (cx + 3, ey * 22.3, 1.0, 1.0)])
    col.box("Tower", (cx, 0, 23), (20, 44, 46))


def stub(W, col, sx):
    """Broken wall stub, 14 long outward from the tower, 6 thick, stepping down from 22 to 12."""
    pts = [(37, 0), (51, 0), (51, 12.2), (50, 12.4), (49, 14.0), (47, 13.6), (46, 16.8), (44, 16.0), (43, 18.8),
           (41.2, 18.5), (40.5, 21.0), (39, 22.0), (37, 22.0)]
    W.prism('Stone', [(sx * u, z) for u, z in pts], -3.0, 3.0, 0.3)
    W.box('Stone', (sx * 44.0, 0, 0.9), (14.0, 6.8, 1.8), 0.2)  # plinth
    W.box('Moss', (sx * 46.0, 0, 17.0), (1.8, 4.6, 0.35), 0.0)
    W.box('Moss', (sx * 43.0, 0, 19.0), (1.4, 4.6, 0.35), 0.0)
    W.box('Timber', (sx * 44.0, -3.1, 11.0), (0.7, 0.7, 6.0), 0.0)  # shoring post in the broken face
    for x, y, s, r in ((44, 4.4, 2.0, 0.4), (49, -4.4, 1.7, 1.1), (40, -4.6, 1.5, 0.2), (47.5, 4.3, 1.4, 0.9)):
        W.box('Rock', (sx * x, y, s * 0.4), (s * 1.5, s, s * 0.9), 0.15, rz=r)
    moss(W, [(sx * 43, 3.4, 5.0, 1.0), (sx * 46, -3.4, 4.0, 1.0)])
    col.box("Stub", (sx * 44, 0, 11), (14, 6, 22))


def gatehouse(a, col):
    W = Fr(a)
    for sx in (-1, 1):
        tower(W, col, sx)
        stub(W, col, sx)
    # hall over the passage (underside 29, top 46) with plaster-timber gables under a slate roof
    W.box('Stone', (0, 0, 37.5), (34.8, 43.6, 17), 0.3)
    W.box('Stone', (0, 0, 33.0), (35.4, 44.4, 0.9), 0.0)
    W.box('Stone', (0, 0, 44.9), (35.4, 45.4, 2.2), 0.25)
    for ey in (-1, 1):
        F = W.sub((0, ey * 21.8, 0), 0.0 if ey > 0 else PI)
        for u in (-10.0, 10.0):
            window(F, u, 35.0, w=3.0, h=5.0)
        F.cyl('Stone', (0, 0.3, 36.5), 4.0, 3.8, 0.8, 12, rx=-PI / 2)
        F.prism('Gold', [(-2.4, 35.2), (-0.15, 35.0), (-0.15, 38.2), (-2.4, 38.4)], 0.9, 1.4, 0.0)
        F.prism('Gold', [(2.4, 35.2), (0.15, 35.0), (0.15, 38.2), (2.4, 38.4)], 0.9, 1.4, 0.0)
        F = W.sub((0, ey * 22.2, 46.0), 0.0 if ey > 0 else PI)
        vk.timber_gable(F, 32.0, 0.0, 9.4)
    Fh = Fr(a, (0, 0, 46.0), PI / 2)
    vk.roof(Fh, None, 'Roof', 43.6, 34.0, 10.0, ov=1.1, rows=3, n=4, sag=0.3)
    vk.barge(Fh, 'Timber', 43.6, 34.0, 10.0, 1.1)
    # front arch (y 18..22): underside 20+ in the middle, 17 at the walls
    prof = [(u, 23.0 - 3.0 * (abs(u) / 14.0) ** 2 if abs(u) <= 14 else 20.0 - (abs(u) - 14) * 1.0) for u in
            (-17, -14, -10, -5, 0, 5, 10, 14, 17)]
    prof = [(-17.4, 17.0)] + [(u, z) for u, z in prof[1:-1]] + [(17.4, 17.0)]
    arch = prof + [(17.4, 29.2), (-17.4, 29.2)]
    W.prism('Stone', arch, 18.0, 21.8, 0.2)
    band = [(u, z) for u, z in prof[1:-1]] + [(u, z + 1.5) for u, z in reversed(prof[1:-1])]
    W.prism('Stone', band, 21.7, 22.5, 0.15)
    # passage: ceiling, timber beams, corbels, engaged columns, lanterns, wear
    W.box('Wood', (0, -1.8, 28.85), (34.6, 40.0, 0.7), 0.0)
    for y in (-14.0, 0.0, 14.0):
        W.box('Timber', (0, y, 27.6), (34.6, 2.6, 3.2), 0.25)
    W.box('Timber', (0, -1.0, 28.0), (1.8, 42.0, 2.0), 0.0)
    for sx in (-1, 1):
        for y in (-14.0, 0.0, 14.0):
            W.box('Stone', (sx * 16.6, y, 25.4), (1.6, 3.4, 2.2), 0.0)
        for ey in (-1, 1):
            col_plinth(W, sx * 16.9, ey * 20.9, 28.5)
            F = W.sub((sx * 17.0, ey * 9.0, 12.0), PI / 2 * sx)
            wall_lantern(F, (0, 0, 0))
        for y, r in ((-12, 0.3), (-5, 1.2), (8, 0.7), (15, 0.1)):  # worn rubble at the foot of the passage walls
            W.box('Rock', (sx * 16.2, y, 0.5), (1.4, 2.0, 1.1), 0.15, rz=r)
    col.box("Hall", (0, 0, 37.5), (34, 44, 17))
    col.box("Arch", (0, 20.0, 24.5), (34, 4, 9))
    return {}


# ------------------------------------------------------------------ MarketGate
HAMMER = [(-0.25, -1.4), (0.25, -1.4), (0.25, 0.7), (1.0, 0.7), (1.0, 1.5), (-1.0, 1.5), (-1.0, 0.7), (-0.25, 0.7)]
BASKET = [(-1.5, -1.2), (1.5, -1.2), (1.9, 0.4), (1.1, 0.4), (0.8, 1.3), (-0.8, 1.3), (-1.1, 0.4), (-1.9, 0.4)]


def sign_board(F, z):
    """Blank 22 x 4.5 plank board on the +y face (v = 0) with a Timber frame; Gold pictures only at the two ends."""
    F.box('Wood', (0, 0.3, z), (22.0, 0.8, 4.5), 0.1)
    F.box('Timber', (0, 0.4, z + 2.55), (23.6, 1.0, 0.7), 0.0)
    F.box('Timber', (0, 0.4, z - 2.55), (23.6, 1.0, 0.7), 0.0)
    for sx in (-1, 1):
        F.box('Timber', (sx * 11.45, 0.4, z), (0.7, 1.0, 5.8), 0.0)
        F.box('Iron', (sx * 9.0, 0.9, z + 2.55), (0.5, 0.3, 0.5), 0.0)
    # u (left to right) as the viewer on the plaza sees it, who looks along -y: x = -u
    for pts, du, dz, sc, tilt in ((vk.ANVIL_ICON, -8.7, -0.9, 0.95, 0.0), (HAMMER, -9.3, 0.6, 0.8, 0.5),
                                  (BASKET, 8.8, -0.7, 0.85, 0.0)):
        c, sn = math.cos(tilt), math.sin(tilt)
        F.prism('Gold', [(-(du + (p[0] * c - p[1] * sn) * sc), z + dz + (p[0] * sn + p[1] * c) * sc) for p in pts],
                0.65, 0.95, 0.0)
    F.cyl('Gold', (-8.8, 0.65, z + 1.4), 0.75, 0.75, 0.3, 8, rx=-PI / 2)  # a coin above the basket


def marketgate(a, col):
    W = Fr(a)
    for sx in (-1, 1):
        cx = 25.0 * sx
        W.box('Stone', (cx, 0, 14.0), (22, 14, 28.0), 0.3)
        W.box('Plaster', (cx, 0, 33.7), (21.6, 13.6, 11.4), 0.15)  # half-timbered upper part of the pier
        W.box('Timber', (cx, 0, 39.0), (22.2, 14.2, 0.9), 0.0)
        W.box('Stone', (cx, 0, 1.3), (23.4, 15.4, 2.6), 0.4)
        W.box('Stone', (cx, 0, 13.0), (22.8, 14.8, 0.9), 0.0)  # string course
        W.box('Stone', (cx, 0, 28.0), (22.8, 14.8, 0.9), 0.0)
        for ex in (-1, 1):
            for ey in (-1, 1):
                W.box('Stone', (cx + ex * 10.75, ey * 6.75, 15.3), (1.7, 1.7, 25.4), 0.0)
        pier_top(W, cx, 22, 14, 38.7, -sx)
        F = W.sub((cx, 7.0, 0))
        slit(F, -5.5, 19.0)
        slit(F, 5.5, 19.0)
        slit(F, -5.5, 7.0, 3.2)
        slit(F, 5.5, 7.0, 3.2)
        for ey in (-1, 1):
            G = W.sub((cx, ey * 6.8, 0), 0.0 if ey > 0 else PI)
            for u in (-10.0, -5.0, 5.0, 10.0):
                G.box('Timber', (u, 0.0, 33.7), (0.9, 0.6, 11.0), 0.0)
            for u in (-7.5, 7.5):
                window(G, u, 31.8, w=2.0, h=3.6)
            bar(G, 'Timber', (-4.6, 29.0), (4.6, 38.4), 0.5, 0.5, v=0.1)
            bar(G, 'Timber', (4.6, 29.0), (-4.6, 38.4), 0.5, 0.5, v=0.1)
        banner_book(F, (0, 0, 37.0), 4.2, 13.0, suf='Cloth', coin=True)
        wall_lantern(F, (-sx * 8.2, 0, 12.0))
        for ey in (-1, 1):  # worn foot and moss on the street sides
            W.box('Rock', (cx - sx * 11.2, ey * 5.0, 0.6), (1.6, 2.2, 1.2), 0.15, rz=0.4 * ey)
        moss(W, [(cx + sx * 5, 7.4, 3.0, 1.0), (cx + sx * 9, 7.4, 2.0, 1.0)])
        col.box("Pier", (cx, 0, 21), (22, 14, 42))
    # bridge room: stone arch under a half-timbered upper part and a steep slate gable
    pts = [(-14.3, 18.0), (-14.0, 18.0), (-12.6, 20.4)] + [(u, 22.0 + 1.2 * (1 - (u / 11.0) ** 2)) for u in
                                                         (-11, -7, 0, 7, 11)] + [(12.6, 20.4), (14.0, 18.0), (14.3, 18.0)]
    W.prism('Stone', pts + [(14.3, 31.0), (-14.3, 31.0)], -7.0, 7.0, 0.2)
    W.prism('Stone', [p for p in pts[2:-2]] + [(u, z + 1.4) for u, z in reversed(pts[2:-2])], 6.9, 7.5, 0.1)
    W.box('Plaster', (0, 0, 36.5), (28.6, 14.8, 11.0), 0.2)
    W.box('Timber', (0, 0, 31.6), (29.4, 15.6, 1.0), 0.0)  # jetty sill, brackets below it
    W.box('Timber', (0, 0, 41.5), (29.4, 15.6, 1.0), 0.0)
    for sx in (-1, 1):
        for u in (-12.5, 0, 12.5):
            W.box('Timber', (u, sx * 7.0, 30.2), (1.0, 1.4, 1.8), 0.0, rx=0.0)
    for ey in (-1, 1):
        F = W.sub((0, ey * 7.4, 0), 0.0 if ey > 0 else PI)
        for u in (-14.0, -10.5, -3.5, 3.5, 10.5, 14.0):
            F.box('Timber', (u, 0.1, 36.5), (0.9, 0.6, 10.0), 0.0)
        for u in (-7.0, 0.0, 7.0):
            window(F, u, 34.0, w=2.2, h=3.0)
        for sg in (-1, 1):
            bar(F, 'Timber', (sg * 14.0, 32.0), (sg * 10.5, 37.5), 0.7, 0.5, v=0.1)
    geo.gable_roof(a, 'Roof', (0, 0, 42.0), 28.6, 14.8, 11.5, 1.1, 0.7, rows=3)
    for sx in (-1, 1):
        F = Fr(a, (sx * 14.4, 0, 42.0), -PI / 2 * sx)
        vk.timber_gable(F, 13.0, 0.0, 9.5, t=1.2)
    sign_board(Fr(a, (0, 7.0, 0)), 28.0)
    col.box("Room", (0, 0, 32), (28, 14, 20))


# ------------------------------------------------------------------ BridgeHouse
def flower_box(F, u, z):
    F.box('Wood', (u, 1.0, z), (3.4, 1.2, 1.0), 0.0)
    F.box('Leaf', (u, 1.0, z + 0.8), (3.2, 1.0, 0.8), 0.15)
    for k in (-1, 0, 1):
        F.box('Petal', (u + k * 1.0, 1.1, z + 1.35), (0.6, 0.6, 0.5), 0.0)
    for sg in (-1, 1):
        F.box('Iron', (u + sg * 1.4, 0.6, z - 0.7), (0.2, 1.0, 0.2), 0.0)


def bridgehouse(a, col):
    W = Fr(a)
    # stone piers (2 below ground) with plinth, string course, timber band and cornice under the house
    for x0, x1 in ((9.5, 16.5), (-41.5, -9.5)):
        cx, w = (x0 + x1) / 2, x1 - x0
        W.box('Stone', (cx, 0, 10.0), (w, 14, 24), 0.25)
        W.box('Stone', (cx, 0, 0.2), (w + 1.2, 15.2, 4.4), 0.3)
        W.box('Stone', (cx, 0, 10.0), (w + 0.7, 14.7, 0.9), 0.0)
        W.box('Timber', (cx, 0, 18.6), (w + 0.6, 14.6, 0.9), 0.0)
        W.box('Stone', (cx, 0, 20.6), (w + 1.2, 15.2, 1.6), 0.25)
        for ey in (-1, 1):
            W.box('Rock', (cx - w / 2 + 2, ey * 7.4, 0.6), (1.8, 1.8, 1.2), 0.15, rz=0.5)
            W.box('Moss', (cx + w / 2 - 3, ey * 7.6, 0.5), (3.0, 0.8, 1.0), 0.0)
    for x in (13.0, -13.0):
        wall_lantern(W, (x, 7.0, 11.0))
    # pier B faces: a boarded door in an arch surround, a banner with the gold book
    arc = [(math.cos(t * PI / 8) * 3.2, 8.5 + math.sin(t * PI / 8) * 3.2) for t in range(9)]
    door = [(p[0] * 0.7, 8.5 + (p[1] - 8.5) * 0.7) for p in arc]
    for ey in (-1, 1):
        F = W.sub((0, ey * 7.0, 0), 0.0 if ey > 0 else PI)
        u0 = -25.5 * ey
        F.prism('Stone', [(u0 + 3.2, 0.0)] + [(u0 + p[0], p[1]) for p in arc] + [(u0 - 3.2, 0.0)], -0.1, 0.5, 0.0)
        F.prism('Timber', [(u0 + 2.2, 0.0)] + [(u0 + p[0], p[1] - 0.2) for p in door] + [(u0 - 2.2, 0.0)], 0.4, 0.8, 0.0)
        for z in (2.5, 6.0):
            F.box('Iron', (u0, 0.9, z), (4.4, 0.2, 0.4), 0.0)
        banner_book(F, (-36.0 * ey, 0.0, 17.5), 3.6, 9.5)
    # terrace-free top: the house covers both piers. Under it: soffit, heavy beams, struts (nothing below z = 20 over
    # the opening, struts stay outside x -7..7 below z = 19)
    W.box('Wood', (0, 0, 21.4), (21.0, 13.6, 0.8), 0.0)
    for ey in (-1, 1):
        W.box('Timber', (0, ey * 5.8, 21.0), (21.0, 1.8, 1.9), 0.2)
    for x in (-6.0, 0.0, 6.0):
        W.box('Timber', (x, 0, 20.9), (1.8, 13.6, 1.5), 0.2)
    for ey in (-1, 1):
        F = W.sub((0, ey * 5.8, 0), 0.0 if ey > 0 else PI)
        for sg in (-1, 1):
            strut(F, 'Timber', (sg * 9.7, 15.8), (sg * 6.5, 20.8), 1.0, 0.0)
            W.box('Stone', (sg * 9.1, ey * 5.8, 15.4), (1.6, 2.0, 0.8), 0.0)
    lamp(W, (0, 0, 20.4), 1.3, 0.9)
    # the house: half-timbered plaster x -41.5..16.5, z 22..40; windows vary bay by bay
    xa, xb, n = -41.5, 16.5, 12
    bw = (xb - xa) / n
    W.box('Plaster', ((xa + xb) / 2, 0, 30.95), (xb - xa, 14.0, 18.1), 0.2)
    for z, h in ((22.6, 1.2), (31.2, 0.8), (39.3, 1.2)):
        W.box('Timber', ((xa + xb) / 2, 0, z), (xb - xa + 0.6, 14.6, h), 0.0)
    kinds = "wfw" "s" "W" "b" "o" "wf" "s" "b" "w"  # w window, f +flowers, W wide shop window, s shutters, b braces
    for ey in (-1, 1):
        F = W.sub((0, ey * 7.0, 0), 0.0 if ey > 0 else PI)
        for i in range(n + 1):
            F.box('Timber', (xa + i * bw if ey > 0 else -(xa + i * bw), 0.1, 31.0), (0.9, 0.6, 17.6), 0.0)
        for i, k in enumerate(kinds):
            u = (xa + (i + 0.5) * bw) * ey
            if k == 'o' and ey > 0:
                continue  # the oriel
            if k in 'wfo':
                window(F, u, 26.6, w=2.4, h=3.4)
            elif k == 's':
                window(F, u, 26.6, w=2.0, h=3.4)
                for sg in (-1, 1):
                    F.box('Wood', (u + sg * 1.9, 0.3, 28.3), (0.9, 0.3, 4.0), 0.0)
            elif k == 'W':
                window(F, u, 26.2, w=3.8, h=3.0)
            elif k == 'b':
                for p, q in (((-1, 23.6), (1, 30.4)), ((1, 23.6), (-1, 30.4))):
                    bar(F, 'Timber', (u + p[0] * (bw / 2 - 0.4), p[1]), (u + q[0] * (bw / 2 - 0.4), q[1]), 0.6, 0.5, v=0.1)
            if k == 'f' and ey > 0:
                flower_box(F, u, 25.6)
            if ey > 0 and i % 3 == 0:
                bar(F, 'Timber', (u - bw / 2 + 0.4, 32.0), (u + bw / 2 - 0.4, 38.6), 0.6, 0.5, v=0.1)
    uo = xa + 6.5 * bw
    F = W.sub((uo, 7.0, 0))
    F.box('Plaster', (0, 1.1, 29.2), (4.6, 2.4, 6.6), 0.2)
    F.box('Timber', (0, 1.1, 25.8), (5.0, 2.8, 0.8), 0.0)
    F.box('Timber', (0, 1.1, 32.6), (5.0, 2.8, 0.8), 0.0)
    for sg in (-1, 1):
        strut(F, 'Timber', (sg * 1.8, 22.4), (sg * 1.8, 25.4), 0.8, 0.6)
    window(F, 0, 27.4, y=2.3, w=2.6, h=3.6)
    geo.hip_roof(a, 'Roof', (uo, 8.1, 33.0), 4.8, 2.8, 2.6, 0.4, 0.4)
    geo.gable_roof(a, 'Roof', ((xa + xb) / 2, 0, 40.0), xb - xa, 14.0, 9.5, 1.4, 0.7, rows=2)
    for sx, xe in ((-1, xa), (1, xb)):
        F = Fr(a, (xe + sx * 0.4, 0, 40.0), -PI / 2 * sx)
        vk.timber_gable(F, 13.0, 0.0, 8.6, t=1.2)
    for x in (-30.0, 4.0):  # dormers on the front slope
        W.box('Plaster', (x, 3.4, 43.6), (4.4, 3.6, 4.0), 0.1)
        F = W.sub((x, 5.2, 0))
        window(F, 0, 42.2, w=1.8, h=1.9)
        geo.gable_roof(a, 'Roof', (x, 3.4, 45.6), 4.4, 5.0, 2.4, 0.5, 0.4, rz=PI / 2)
    col.box("PierA", (13.0, 0, 11), (7, 14, 22))
    col.box("PierB", (-25.5, 0, 11), (32, 14, 22))
    col.box("House", (-12.5, 0, 31), (58, 14, 18))


# ------------------------------------------------------------------ lamps
def street_lamp(a, col):
    G = Fr(a)
    G.box('Stone', (0, 0, 0.7), (2.6, 2.6, 1.4), 0.0)
    G.lathe('Iron', (0, 0, 1.2), [(0.9, 0.0), (0.9, 0.4), (0.4, 0.8), (0.3, 1.4), (0.26, 8.2), (0.42, 8.5), (0.0, 8.8)], 6)
    G.cyl('Iron', (0, 0, 9.8), 0.3, 0.0, 1.2, 6)
    for p0, p1 in (((0, 9.4), (0.9, 10.4)), ((0.9, 10.4), (2.2, 10.8)), ((2.2, 10.8), (3.0, 10.4))):
        strut(G, 'Iron', p0, p1, 0.3, 0.0)
    G.prism('Cloth', [(0.9, 10.2), (1.9, 10.4), (1.9, 8.6), (1.4, 9.2), (0.9, 8.6)], -0.06, 0.06, 0.0)
    lamp(G, (3.0, 0, 10.4), 1.2, 0.9)
    col.box("Post", (0, 0, 5.5), (2.6, 2.6, 11))


def wall_lantern_asset(a, col):
    wall_lantern(Fr(a), (0, 0, 0))


# ------------------------------------------------------------------ assets
# extra views: (file tag, target, distance, elev, azim, lens)
VIEWS = {"Gatehouse": [("passage", (0, 12, 17), 30, -8, 0, 22), ("ceiling", (0, 4, 25), 30, -35, 20, 22),
                       ("stub", (44, 0, 10), 40, 15, 150, 35),
                       ("wall", (-17, 0, 12), 24, 8, 80, 24)],
         "MarketGate": [("sign", (0, 7, 30), 34, 4, 180, 35), ("under", (0, 0, 26), 26, -25, 200, 24)],
         "BridgeHouse": [("under", (0, 0, 20), 30, -15, 180, 24), ("side", (-12, 0, 22), 70, 12, 150, 30)]}
ASSETS = [("Gatehouse", gatehouse), ("MarketGate", marketgate), ("BridgeHouse", bridgehouse), ("StreetLamp", street_lamp),
          ("WallLantern", wall_lantern_asset)]


def build():
    vk.reset()
    objs, origins = [], {}
    for i, (name, fn) in enumerate(ASSETS):
        if not vk.want(name):
            continue
        x = 120.0 * i
        a = vk.Asset(name, (x, 0, 0))
        fn(a, vk.Col(name))
        new = vk.finish(a, seed=20 + i)
        lean(new)
        objs += new
        origins[name] = x
        vk.shot(name, x, None)
        for v in VIEWS.get(name, ()):
            view(name, x, *v)
    return objs, origins

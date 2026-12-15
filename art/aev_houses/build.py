"""Aevrathos town houses kit: PotionShop, Tavern, GuildHall (+bell tower), Forge, Farmhouse1, Farmhouse2, Barn, Mill.
Frame per asset: origin = ground point of the building, +Y = front (door side), X = width, Y = depth, floor level z=1.
Run: blender -b --python art/aev_houses/build.py -> art/export/aev_houses.glb + renders (aev_houses_*.png)."""
import bpy, math, os, sys
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render  # noqa: E402
import geo  # noqa: E402

PI = math.pi
reset()
objs = []
ORIGINS = {}


# ---------------------------------------------------------------- helpers (all geometry goes through geo's piece layer)
def B(a, suf, c, size, bev=0.15, rx=0.0, ry=0.0, rz=0.0):
    R = Matrix.Rotation(rz, 3, 'Z') @ Matrix.Rotation(ry, 3, 'Y') @ Matrix.Rotation(rx, 3, 'X')
    geo._box(a.bm(suf), c, size, bev, R)
    a.commit(suf)


def CYL(a, suf, c, r, h, segs=12, r2=None):
    geo.lathe(a, suf, c, [(r, 0), (r if r2 is None else r2, h)], segs)


def brace(a, suf, p0, p1, t=0.45, plane='yz', bev=0.08):
    """Timber member between two points that share x (plane yz) or y (plane xz)."""
    p0, p1 = Vector(p0), Vector(p1)
    d, m = p1 - p0, (p0 + p1) / 2
    if plane == 'yz':
        B(a, suf, m, (t, math.hypot(d.y, d.z), t), bev, rx=math.atan2(d.z, d.y))
    else:
        B(a, suf, m, (math.hypot(d.x, d.z), t, t), bev, ry=-math.atan2(d.z, d.x))


def spot(face, W, D, along, off):
    """(x, y, rz) of a point `along` a face, `off` outside the wall plane; rz makes +y of a geo piece face outward."""
    return {'F': (along, D / 2 + off, 0.0), 'B': (-along, -D / 2 - off, PI),
            'R': (W / 2 + off, along, -PI / 2), 'L': (-W / 2 - off, along, PI / 2)}[face]


def bays(L, every=3.0):
    n = max(1, round(L / every))
    b = L / n
    return [-L / 2 + b * (i + 0.5) for i in range(n)]


def win(a, x, y, z, rz, w=2.4, h=3.6, arched=False, shutters=None):
    # frame and shutters in Wood and sill in DarkStone spread the triangles over more meshes
    geo.window(a, (x, y, z), w, h, rz, frame='Wood', sill='DarkStone', glass='Glass', shutters='Wood' if shutters else None, arched=arched)


def loop(w, d, z):
    return [(-w / 2, -d / 2, z), (w / 2, -d / 2, z), (w / 2, d / 2, z), (-w / 2, d / 2, z)]


def W3(ridge, u, v, z):
    return (u, v, z) if ridge == 'x' else (v, u, z)


def chimney(a, x, y, zb, zt, sx=2.6, sy=2.6):
    B(a, 'Stone', (x, y, (zb + zt) / 2), (sx, sy, zt - zb), 0.25)
    B(a, 'Stone', (x, y, zt - 2.2), (sx + 0.6, sy + 0.6, 0.45), 0.12)
    B(a, 'DarkStone', (x, y, zt + 0.25), (sx + 1.0, sy + 1.0, 0.5), 0.15)
    CYL(a, 'DarkStone', (x - sx * 0.22, y, zt + 0.5), 0.5, 0.9, 8)
    CYL(a, 'DarkStone', (x + sx * 0.22, y, zt + 0.5), 0.5, 0.9, 8)


def gable_end(a, ridge, L, Wd, T, rise, ov, fill='Plaster', drop=0.5, timber=True):
    """Gable-end infill, timber tie/king post/braces on it, rafters and bargeboards. L = ridge length, Wd = span."""
    s = rise / (Wd / 2)
    plane = 'yz' if ridge == 'x' else 'xz'
    rz = PI / 2 if ridge == 'x' else 0.0
    for su in (-1, 1):
        u0 = su * L / 2
        if fill:
            geo.prism(a, fill, W3(ridge, u0 - su * 0.4, 0, T), [(-Wd / 2, -drop), (Wd / 2, -drop), (Wd / 2, -0.7), (0, rise - 1.3), (-Wd / 2, -0.7)], 0.8, rz)
        u = u0 + su * 0.15
        if timber:
            brace(a, 'Timber', W3(ridge, u, -Wd / 2, T + 0.3), W3(ridge, u, Wd / 2, T + 0.3), 0.5, plane)
            brace(a, 'Timber', W3(ridge, u, 0, T + 0.3), W3(ridge, u, 0, T + rise - 0.9), 0.45, plane)
            for sv in (-1, 1):
                brace(a, 'Timber', W3(ridge, u, sv * Wd * 0.42, T + 0.4), W3(ridge, u, sv * Wd * 0.1, T + rise * 0.55), 0.35, plane)
        # rafter on the gable face and bargeboard at the verge
        brace(a, 'Timber', W3(ridge, u, -Wd / 2, T - 0.2), W3(ridge, u, 0, T + rise - 0.7), 0.45, plane)
        brace(a, 'Timber', W3(ridge, u, 0, T + rise - 0.7), W3(ridge, u, Wd / 2, T - 0.2), 0.45, plane)
        uo = u0 + su * ov
        brace(a, 'Timber', W3(ridge, uo, -(Wd / 2 + ov), T - s * ov - 0.25), W3(ridge, uo, 0, T + rise - 0.15), 0.4, plane)
        brace(a, 'Timber', W3(ridge, uo, 0, T + rise - 0.15), W3(ridge, uo, Wd / 2 + ov, T - s * ov - 0.25), 0.4, plane)


def dormer(a, x, T, rise, D, roof, wz=2.4):
    """Front-slope dormer of a ridge-along-x roof of depth D."""
    s = rise / (D / 2)
    yf = D / 2 - 3.2
    surf = T + rise - s * yf
    z0, zt = surf - 0.9, surf + 3.7
    B(a, 'Plaster', (x, yf - 1.7, (z0 + zt) / 2), (4.6, 3.4, zt - z0), 0.2)
    for sx in (-1, 1):
        B(a, 'Timber', (x + sx * 2.2, yf + 0.05, (surf + zt) / 2 - 0.2), (0.45, 0.45, zt - surf + 0.4), 0.08)
    B(a, 'Timber', (x, yf + 0.05, surf + 0.1), (4.6, 0.45, 0.5), 0.08)
    win(a, x, yf + 0.05, surf + 0.6, 0, 2.0, wz, shutters=None)
    geo.prism(a, 'Plaster', (x, yf - 0.4, zt), [(-2.3, -0.4), (2.3, -0.4), (2.3, 0.1), (0, 1.4), (-2.3, 0.1)], 0.7, 0)
    geo.gable_roof(a, roof, (x, yf - 1.8, zt + 0.5), 3.9, 4.8, 1.95, 0.5, 0.45, PI / 2, rows=6, row_step=0.15)


def bracket(a, xw, y, z, xt):
    """Iron wall bracket arm along +x: plate at the wall, arm to x=xt, scroll brace and a small hook (hanging point below)."""
    B(a, 'Iron', (xw, y - 0.1, z - 0.2), (0.35, 1.0, 1.5), 0.08)
    brace(a, 'Iron', (xw, y, z), (xt, y, z), 0.28, 'xz')
    brace(a, 'Iron', (xw + 0.1, y, z - 1.7), (xt - 0.6, y, z - 0.1), 0.2, 'xz')
    B(a, 'Iron', (xt, y, z - 0.35), (0.2, 0.2, 0.7), 0.04)
    B(a, 'Iron', (xt, y, z + 0.18), (0.55, 0.55, 0.3), 0.06)


def finish(a, roofs, seed=1):
    for r in roofs:
        if r in a.parts:
            geo.jitter(list(a.bm(r).verts), 0.07, seed)
    objs.extend(a.finish())


def house(name, ox, w, d, h1, h2, roof, pitch=50, ov=1.6, rows=10, fx=None, sx_=None, bx_=None, skip_up_front=0.0, tkw=None,
          ch=2.0, ch2=2.5, seed=1, door_w=4, door_h=8, hip=False, fill='Plaster', fwin_w=2.2, side_ground=True, bwf=(2.4, 4.0), bws=(3.0, 5.0), skip_faces=''):
    """Generic stone-ground-floor house (+ jettied timber upper storey when h2 > 0, + gable/hip roof). Returns (asset, ctx)."""
    a = Asset(name, (ox, 0, 0))
    ORIGINS[name] = ox
    T = 1 + h1 + h2
    jet = 0.5 if h2 else 0.0
    W, D = w + 2 * jet, d + 2 * jet
    B(a, 'DarkStone', (0, 0, -1), (w + 1, d + 1, 4), 0.4)
    # ground storey: bevelled coursed stone, quoins, darker footing band
    geo.stone_wall(a, 'Stone', (0, d / 2 - 0.72, 1), w, h1, 1.2, 0, course_h=ch, block_w=bwf, seed=seed)
    geo.stone_wall(a, 'Stone', (0, -(d / 2 - 0.72), 1), w, h1, 1.2, PI, course_h=ch2 + 0.5, block_w=bws, seed=seed + 1, bevel=0.0)
    for sgn, rz in ((1, -PI / 2), (-1, PI / 2)):
        geo.stone_wall(a, 'Stone', (sgn * (w / 2 - 0.72), 0, 1), d, h1, 1.2, rz, course_h=ch2, block_w=bws, seed=seed + 2 + sgn, bevel=0.1)
    # door + threshold step
    geo.door(a, (0, d / 2 - 0.1, 1), door_w, door_h)
    B(a, 'Stone', (0, d / 2 + 0.5, 0.5), (door_w + 2.4, 1.0, 1.0), 0.2)
    # ground windows
    wh0 = 4.4 if h1 >= 10 else 3.6
    zb = 1 + 0.55 * h1 - wh0 / 2
    x0 = max(w / 2 - 3, 4.3)
    for x in (fx if fx is not None else [-x0, x0]):
        x_, y_, rz_ = spot('F', w, d, x, -0.05)
        win(a, x_, y_, zb, rz_, fwin_w, wh0, True, shutters=abs(x) >= 5.2)
    if side_ground:
        for face, ys in (('R', sx_), ('L', sx_), ('B', bx_)):
            L = w if face == 'B' else d
            if face in skip_faces:
                continue
            for p in (ys if ys is not None else [0]):
                x_, y_, rz_ = spot(face, w, d, p, -0.05)
                win(a, x_, y_, zb, rz_, 2.2, wh0, False)
    # upper storey
    if h2:
        z0 = 1 + h1
        geo.sweep(a, 'Stone', loop(w, d, z0), [(-0.6, 0), (0.45, 0), (0.45, 0.25), (0.3, 0.5), (-0.6, 0.5)], closed=True)
        geo.sweep(a, 'Timber', loop(w, d, z0 + 0.5), [(-0.5, 0), (0.68, 0), (0.68, 0.75), (-0.5, 0.75)], closed=True)
        zu = z0 + 1.25
        hf = T - 0.9 - zu
        B(a, 'Plaster', (0, 0, (zu + T) / 2), (W, D, T - zu), 0.2)
        kw = dict(tkw or {})
        for face, (c, rz) in {'F': ((0, D / 2 - 0.05), 0), 'B': ((0, -D / 2 + 0.05), PI),
                              'R': ((W / 2 - 0.05, 0), -PI / 2), 'L': ((-W / 2 + 0.05, 0), PI / 2)}.items():
            geo.timber_frame(a, 'Timber', (c[0], c[1], zu), W if face in 'FB' else D, hf, rz, **kw)
        wh2 = min(3.4, hf - 1.4)
        zw = zu + hf / 2 - wh2 / 2 - 0.1
        for face in 'FBRL':
            L = W if face in 'FB' else D
            cs = bays(L, kw.get('post_every', 3.0))
            if len(cs) >= 3:
                cs = cs[1:-1]
            m = len(cs)
            cs = cs[::2] if m % 2 else ([cs[0], cs[-1]] + (cs[m // 2 - 1:m // 2 + 1] if m >= 6 else []))
            for p in cs:
                if face == 'F' and abs(p) < skip_up_front:
                    continue
                x_, y_, rz_ = spot(face, W, D, p, 0.1)
                win(a, x_, y_, zw, rz_, 2.2, wh2, False)
    # wall plate / cornice under the roof
    if h2:
        geo.sweep(a, 'Timber', loop(W, D, T), [(-0.5, -0.9), (0.55, -0.9), (0.55, -0.2), (-0.5, -0.2)], closed=True)
    else:
        geo.sweep(a, 'Stone', loop(w, d, T), [(-0.7, -1.3), (0.9, -1.3), (0.9, -0.75), (0.6, -0.4), (0.6, -0.05), (-0.7, -0.05)], closed=True)
    # roof
    t = math.tan(math.radians(pitch))
    TR = T + (rows - 1) / 2 * 0.2 + 0.1  # course lift: the eave courses sit lower than the centre height
    if hip:
        rise = t * min(W, D) / 2
        geo.hip_roof(a, roof, (0, 0, TR), W, D, rise, ov, 0.6, 0, rows=rows, row_step=0.2)
    else:
        rise = t * D / 2
        geo.gable_roof(a, roof, (0, 0, TR), W, D, rise, ov, 0.6, 0, rows=rows, row_step=0.2)
        gable_end(a, 'x', W, D, TR, rise, ov, fill, drop=0.5 + TR - T)
    return a, dict(T=TR, W=W, D=D, rise=rise, w=w, d=d)


# ================================================================ 1 PotionShop
a, c = house("PotionShop", 0, 14, 12, 10, 7, "Roof", seed=3, skip_faces="L", ch=2.5, ch2=3.3, bwf=(2.8, 4.4), bws=(3.6, 5.6))
T, rise = c['T'], c['rise']
chimney(a, 4.2, -1.0, T + rise - 3, T + rise + 3.0, 2.2, 2.2)
# round-ish bay window on the left side: stone base, three windows, little hip roof
B(a, 'Stone', (-8.35, 0, 4.6), (2.7, 6.0, 7.2), 0.25)
B(a, 'DarkStone', (-8.4, 0, 1.4), (3.0, 6.4, 0.6), 0.15)
win(a, -9.75, 0, 3.0, PI / 2, 2.4, 3.6, True, shutters=None)
for sy in (-1, 1):
    win(a, -8.2, sy * 3.05, 3.0, 0 if sy > 0 else PI, 1.8, 3.6, False, shutters=None)
geo.sweep(a, 'Stone', [(-9.8, -3.2, 8.2), (-6.9, -3.2, 8.2), (-6.9, 3.2, 8.2), (-9.8, 3.2, 8.2)], [(-0.3, 0), (0.4, 0), (0.4, 0.4), (-0.3, 0.4)], closed=True)
geo.hip_roof(a, "Roof", (-8.35, 0, 8.4), 2.7, 6.0, 2.8, 0.7, 0.5, 0, rows=5, row_step=0.15)
# herb boxes under the front windows
for x in (-4.3, 4.3):
    B(a, 'Wood', (x, 6.55, 3.5), (3.2, 0.9, 0.8), 0.1)
    B(a, 'Timber', (x, 6.55, 3.95), (3.0, 0.7, 0.2), 0.05)
    for k in (-1, 0, 1):
        geo.lathe(a, 'ClothBlue', (x + k * 0.9, 6.55, 4.0), [(0.05, 0), (0.5, 0.25), (0.45, 0.8), (0.1, 1.1)], 8)
bracket(a, 7.4, 6.4, 13.8, 8.5)
finish(a, ["Roof"], 3)

# ================================================================ 2 Tavern
a, c = house("Tavern", 70, 24, 18, 12, 10, "RoofRed", seed=7, fx=[-9, -5.5, 5.5, 9], ov=1.8, rows=12,
             tkw=dict(post_every=2.6, beam=0.65, depth=0.45), sx_=[0], bx_=[], ch=2.4, ch2=3.0, bwf=(2.8, 4.4), bws=(3.6, 5.6))
T, rise = c['T'], c['rise']
for sgn in (-1, 1):
    chimney(a, sgn * 8.8, -2.0, T + rise - 4, T + rise + 3.6, 3.0, 2.8)
    dormer(a, sgn * 6.5, T, rise, c['D'], "RoofRed")
bracket(a, 11.95, 9.5, 12.1, 13.5)
finish(a, ["RoofRed"], 7)

# ================================================================ 3 GuildHall + bell tower
a, c = house("GuildHall", 140, 30, 26, 14, 10, "RoofRed", pitch=40, ov=2.0, rows=14, seed=11, fx=[-12, -7.5, 7.5, 12],
             skip_up_front=8.0, tkw=dict(post_every=3.4, beam=0.6, depth=0.45), sx_=[0], bx_=[], ch=3.5, ch2=5.0, bwf=(3.4, 5.4), bws=(4.5, 7.0))
T, rise = c['T'], c['rise']
# front steps (10 wide, y=13..17) up to the z=1 floor
B(a, 'Stone', (0, 14.0, 0.5), (10.0, 2.0, 1.0), 0.15)
B(a, 'Stone', (0, 16.0, 0.25), (10.0, 2.0, 0.5), 0.12)
# portico: two columns, wall pilasters, entablature, pediment
for sgn in (-1, 1):
    geo.column(a, 'Marble', (sgn * 3.6, 16.0, 0.5), 14.5, 1.0, segs=14)
    B(a, 'Marble', (sgn * 6.4, 13.8, 7.9), (1.6, 1.6, 14.0), 0.2)
B(a, 'Marble', (0, 15.3, 15.7), (14.8, 4.4, 1.4), 0.2)
B(a, 'Marble', (0, 15.3, 16.65), (15.4, 4.9, 0.5), 0.15)
geo.prism(a, 'Marble', (0, 17.25, 16.9), [(-7.2, 0), (7.2, 0), (0, 3.1)], 0.6, 0)
geo.gable_roof(a, 'RoofRed', (0, 15.3, 17.3), 4.6, 14.4, 3.2, 0.4, 0.4, PI / 2, rows=4, row_step=0.12)
# crest frame above the door (hole 3x3 centred (0, 13.6, 13))
for sgn in (-1, 1):
    B(a, 'Stone', (sgn * 1.75, 13.45, 13), (0.5, 0.75, 3.5), 0.1)
    B(a, 'Stone', (0, 13.45, 13 + sgn * 1.75), (4.0, 0.75, 0.5), 0.1)
B(a, 'Stone', (0, 13.45, 11.15), (4.4, 0.85, 0.3), 0.08)
# chimneys on the hall ridge ends
for sgn in (-1, 1):
    chimney(a, sgn * 12.5, 1.0, T + rise - 4, T + rise + 3.2, 3.0, 3.0)
# bell tower, 9x9 at (10,-8): stone shaft from inside the roof to z=38
TX, TY = 10.0, -8.0
for (px, py, rz) in ((TX, TY + 4.5 - 0.72, 0), (TX, TY - 4.5 + 0.72, PI), (TX + 4.5 - 0.72, TY, -PI / 2), (TX - 4.5 + 0.72, TY, PI / 2)):
    geo.stone_wall(a, 'Stone', (px, py, 24), 9, 14, 1.2, rz, course_h=4.7, block_w=(3.4, 5.0), seed=int(px + py * 3) % 90)
geo.sweep(a, 'Stone', [(TX - 4.5, TY - 4.5, 38), (TX + 4.5, TY - 4.5, 38), (TX + 4.5, TY + 4.5, 38), (TX - 4.5, TY + 4.5, 38)],
          [(-0.6, -0.9), (0.85, -0.9), (0.85, -0.4), (0.5, 0), (-0.6, 0)], closed=True)
for sx in (-1, 1):
    for sy in (-1, 1):
        B(a, 'Stone', (TX + sx * 3.5, TY + sy * 3.5, 42.5), (2.0, 2.0, 9.0), 0.2)
for sg in (-1, 1):
    geo.arch(a, 'Stone', (TX, TY + sg * 3.5, 41.5), 5, 2.5, 1.6, 1.0, 0, voussoirs=7)
    geo.arch(a, 'Stone', (TX + sg * 3.5, TY, 41.5), 5, 2.5, 1.6, 1.0, PI / 2, voussoirs=7)
    B(a, 'Stone', (TX, TY + sg * 3.5, 45.5), (9.0, 1.4, 3.0), 0.2)
    B(a, 'Stone', (TX + sg * 3.5, TY, 45.5), (1.4, 9.0, 3.0), 0.2)
B(a, 'Stone', (TX, TY, 47.2), (11.0, 11.0, 0.8), 0.2)
geo.hip_roof(a, 'RoofRed', (TX, TY, 48.8), 10.0, 10.0, 11.0, 1.0, 0.6, 0, rows=14, row_step=0.2)
CYL(a, 'Gold', (TX, TY, 59.4), 0.5, 0.5, 8, 0.15)
geo.lathe(a, 'Gold', (TX, TY, 59.9), [(0.05, 0), (0.55, 0.5), (0.7, 1.0), (0.5, 1.5), (0.05, 1.9)], 10)
finish(a, ["RoofRed"], 11)

# ================================================================ 4 Forge (open front)
a = Asset("Forge", (210, 0, 0))
ORIGINS["Forge"] = 210
B(a, 'Cobble', (0, 0, -1), (23, 19, 4), 0.4)
geo.stone_wall(a, 'Stone', (0, -9, 1), 22.2, 12, 1.6, PI, course_h=2.0, block_w=(2.8, 4.6), seed=21)
for sgn, rz in ((1, -PI / 2), (-1, PI / 2)):
    geo.stone_wall(a, 'Stone', (sgn * 10.2, -0.125, 1), 17.75, 12, 1.6, rz, course_h=2.0, block_w=(2.8, 4.6), seed=22 + sgn)
# furnace 7x4x7 at (-5,-6) with a mouth 3.5x2.5 (centre z=4) on its +Y face y=-4
FX, FY = -5.0, -6.0
B(a, 'DarkStone', (FX - 2.625, FY, 4.5), (1.75, 4.0, 7.0), 0.25)
B(a, 'DarkStone', (FX + 2.625, FY, 4.5), (1.75, 4.0, 7.0), 0.25)
B(a, 'DarkStone', (FX, FY, 1.875), (3.6, 4.0, 1.75), 0.25)
B(a, 'DarkStone', (FX, FY, 6.625), (7.0, 4.0, 2.75), 0.25)
B(a, 'Iron', (FX, FY - 1.4, 4.0), (3.6, 1.2, 2.5), 0.1)
B(a, 'Stone', (FX, -3.85, 5.6), (4.7, 0.7, 0.7), 0.12)
for sgn in (-1, 1):
    B(a, 'Stone', (FX + sgn * 2.0, -3.85, 4.0), (0.5, 0.7, 2.5), 0.1)
B(a, 'Stone', (FX, -3.7, 2.5), (4.6, 0.9, 0.5), 0.1)
for z in (1.9, 7.0):
    B(a, 'Iron', (FX, FY, z), (7.3, 4.3, 0.3), 0.08)
B(a, 'DarkStone', (FX, FY - 0.25, 8.5), (6.2, 4.4, 1.0), 0.2)
B(a, 'DarkStone', (FX, -6.5, 9.5), (5.0, 4.4, 1.0), 0.2)
B(a, 'Stone', (FX, -6.5, 18.75), (4.0, 4.0, 18.5), 0.25)
for z in (13.5, 21.0):
    B(a, 'Stone', (FX, -6.5, z), (4.7, 4.7, 0.5), 0.12)
B(a, 'DarkStone', (FX, -6.5, 28.75), (5.2, 5.2, 0.5), 0.15)
# open front: three posts, beam at z=13, knee braces
for x in (-10.2, 0, 10.2):
    B(a, 'Stone', (x, 8.3, 1.3), (1.7, 1.7, 0.6), 0.15)
    B(a, 'Timber', (x, 8.3, 7.0), (0.9, 0.9, 11.4), 0.15)
    B(a, 'Timber', (x, 8.3, 12.2), (1.35, 1.35, 0.5), 0.1)
B(a, 'Timber', (0, 8.3, 13.0), (22.4, 1.0, 1.0), 0.2)
for x, dirs in ((-10.2, (1,)), (0, (-1, 1)), (10.2, (-1,))):
    for s in dirs:
        brace(a, 'Timber', (x + s * 0.3, 8.3, 9.8), (x + s * 3.0, 8.3, 12.55), 0.45, 'xz')
for y in (-2.5, 3.0):
    B(a, 'Timber', (0, y, 13.0), (21.4, 0.7, 0.8), 0.12)
geo.gable_roof(a, 'Roof', (0, 0, 14.9), 22, 18, math.tan(math.radians(40)) * 9, 2.0, 0.6, 0, rows=12, row_step=0.2)
gable_end(a, 'x', 22, 18, 14.9, math.tan(math.radians(40)) * 9, 2.0, 'Plaster', drop=2.1)
for x, y, z, rz in ((5, -9.95, 5.2, PI), (11.1, -3.5, 5.2, -PI / 2), (-11.1, -3.5, 5.2, PI / 2)):
    win(a, x, y, z, rz, 2.4, 3.6, True)
finish(a, ["Roof"], 21)

# ================================================================ 5 Farmhouse1
a, c = house("Farmhouse1", 280, 16, 12, 9, 7, "RoofRed", seed=31, ov=1.7, rows=10, ch=2.25, ch2=3.0, sx_=[0], bwf=(2.6, 4.2), bws=(3.4, 5.4),
             tkw=dict(post_every=3.2))
T, rise = c['T'], c['rise']
chimney(a, -4.8, 0.5, T + rise - 4, T + rise + 3.2, 2.6, 3.0)
# lean-to shed on the left side
for (px, py, rz, L) in ((-10.2, 3.28, 0, 4.6), (-10.2, -3.28, PI, 4.6), (-12.28, 0, PI / 2, 8.0)):
    geo.stone_wall(a, 'Stone', (px, py, 1), L, 5.6, 1.2, rz, course_h=2.0, block_w=(2.2, 3.4), seed=int(abs(px) + abs(py)) + 40)
B(a, 'RoofRed', (-10.3, 0, 7.3), (5.7, 9.2, 0.55), 0.12, ry=-math.radians(26))
for sy in (-1, 1):
    B(a, 'Timber', (-12.5, sy * 4.1, 4.0), (0.5, 0.5, 6.4), 0.1)
win(a, -13.05, 0, 3.0, PI / 2, 2.0, 2.8, False, shutters=None)
finish(a, ["RoofRed"], 31)

# ================================================================ 6 Farmhouse2
a, c = house("Farmhouse2", 350, 12, 10, 8, 0, "RoofRed", pitch=56, ov=1.5, rows=10, seed=41, ch=2.0, ch2=2.7, sx_=[0], bx_=[0],
             fx=[-4.2, 4.2], fwin_w=2.0)
T, rise = c['T'], c['rise']
B(a, 'Stone', (7.1, 0, 3.0), (3.4, 4.6, 6.4), 0.25)
zt_ = T + rise + 2.4
B(a, 'Stone', (7.0, 0, (6 + zt_) / 2), (2.4, 3.4, zt_ - 6), 0.25)
B(a, 'Stone', (7.0, 0, 6.35), (2.9, 4.0, 0.5), 0.12)
B(a, 'DarkStone', (7.0, 0, zt_ + 0.25), (3.4, 4.4, 0.5), 0.15)
CYL(a, 'DarkStone', (6.5, 0, zt_ + 0.5), 0.5, 0.9, 8)
CYL(a, 'DarkStone', (7.5, 0, zt_ + 0.5), 0.5, 0.9, 8)
finish(a, ["RoofRed"], 41)

# ================================================================ 7 Barn (ridge along Y, gable faces front)
a = Asset("Barn", (420, 0, 0))
ORIGINS["Barn"] = 420
BW, BD, BH = 18, 14, 14
T = 1 + BH
rise = math.tan(math.radians(50)) * BW / 2
s = rise / (BW / 2)
B(a, 'Cobble', (0, 0, -1), (BW + 1, BD + 1, 4), 0.4)
geo.sweep(a, 'DarkStone', loop(BW + 0.6, BD + 0.6, 1.0), [(-0.3, 0), (0.3, 0), (0.3, 0.9), (-0.3, 0.9)], closed=True)
geo.prism(a, 'Timber', (0, BD / 2 - 0.5, 0), [(-BW / 2 + 0.3, 1), (BW / 2 - 0.3, 1), (BW / 2 - 0.3, T), (0, T + 1.3 + rise - 0.6), (-BW / 2 + 0.3, T)], 0.4, 0)
geo.prism(a, 'Timber', (0, -BD / 2 + 0.5, 0), [(-BW / 2 + 0.3, 1), (BW / 2 - 0.3, 1), (BW / 2 - 0.3, T), (0, T + 1.3 + rise - 0.6), (-BW / 2 + 0.3, T)], 0.4, 0)
for sg in (-1, 1):
    B(a, 'Timber', (sg * (BW / 2 - 0.5), 0, 1 + BH / 2), (0.4, BD - 1, BH), 0.1)
n = 16
pw = (BW - 0.6) / n
for i in range(n):
    x = -BW / 2 + 0.3 + pw * (i + 0.5)
    top = T + 1.3 + rise - s * (abs(x) + pw / 2) - 0.3
    for sg in (-1, 1):
        B(a, 'Wood', (x, sg * (BD / 2 - 0.2), (1 + top) / 2), (pw - 0.06, 0.4, top - 1), 0.07)
m = 12
pl = (BD - 0.6) / m
for i in range(m):
    y = -BD / 2 + 0.3 + pl * (i + 0.5)
    for sg in (-1, 1):
        B(a, 'Wood', (sg * (BW / 2 - 0.2), y, 1 + BH / 2), (0.4, pl - 0.06, BH), 0.07)
# timber trim: corner posts, rails, side braces
for sx in (-1, 1):
    for sy in (-1, 1):
        B(a, 'Timber', (sx * (BW / 2 - 0.1), sy * (BD / 2 - 0.1), 1 + BH / 2), (0.9, 0.9, BH), 0.15)
for z in (1.3, 8.0, T - 0.4):
    for sg in (-1, 1):
        B(a, 'Timber', (0, sg * (BD / 2 + 0.05), z), (BW, 0.35, 0.6), 0.1)
        B(a, 'Timber', (sg * (BW / 2 + 0.05), 0, z), (0.35, BD, 0.6), 0.1)
for sg in (-1, 1):
    for y in (-BD * 0.25, BD * 0.25):
        B(a, 'Timber', (sg * (BW / 2 + 0.05), y, 1 + BH / 2), (0.35, 0.5, BH), 0.08)
    brace(a, 'Timber', (sg * (BW / 2 + 0.1), -BD / 2 + 0.8, 1.6), (sg * (BW / 2 + 0.1), -0.5, 7.7), 0.4, 'yz')
    brace(a, 'Timber', (sg * (BW / 2 + 0.1), BD / 2 - 0.8, 1.6), (sg * (BW / 2 + 0.1), 0.5, 7.7), 0.4, 'yz')
    for y in (-3.5, 3.5):
        win(a, sg * (BW / 2 + 0.2), y, 7.5, sg * -PI / 2, 2.2, 2.8, False)
# big double doors 6 x 9 with frame, Z-bracing and hinges
yd = BD / 2
for sg in (-1, 1):
    B(a, 'Timber', (sg * 3.45, yd + 0.1, 1 + 5.0), (0.8, 0.8, 10.2), 0.12)
    B(a, 'Wood', (sg * 1.5, yd + 0.1, 1 + 4.5), (2.9, 0.5, 9.0), 0.08)
    for z in (2.6, 8.6):
        B(a, 'Timber', (sg * 1.5, yd + 0.4, z), (2.8, 0.2, 0.6), 0.05)
        B(a, 'Iron', (sg * 2.5, yd + 0.55, z), (1.6, 0.1, 0.3), 0.04)
    brace(a, 'Timber', (sg * 0.2, yd + 0.42, 3.0), (sg * 2.8, yd + 0.42, 8.2), 0.4, 'xz', 0.05)
    B(a, 'Iron', (sg * 0.35, yd + 0.5, 5.5), (0.2, 0.2, 0.9), 0.04)
B(a, 'Timber', (0, yd + 0.1, 10.9), (7.8, 0.9, 0.9), 0.15)
B(a, 'Stone', (0, yd + 0.5, 0.5), (6.6, 1.0, 1.0), 0.2)
# hay-loft door + hoist beam in the gable
B(a, 'Wood', (0, yd + 0.05, 20.5), (3.0, 0.45, 3.6), 0.08)
for z in (18.5, 22.5):
    B(a, 'Timber', (0, yd + 0.3, z), (4.0, 0.5, 0.5), 0.08)
for sg in (-1, 1):
    B(a, 'Timber', (sg * 2.0, yd + 0.3, 20.5), (0.5, 0.5, 4.5), 0.08)
brace(a, 'Timber', (-1.3, yd + 0.4, 19.0), (1.3, yd + 0.4, 22.0), 0.3, 'xz', 0.04)
B(a, 'Timber', (0, yd + 1.1, 24.2), (0.6, 2.4, 0.6), 0.1)
brace(a, 'Timber', (0, yd + 0.2, 22.5), (0, yd + 1.8, 24.0), 0.35, 'yz')
B(a, 'Iron', (0, yd + 2.2, 23.7), (0.2, 0.2, 0.9), 0.04)
TRb = T + 1.3
geo.gable_roof(a, 'RoofRed', (0, 0, TRb), BD, BW, rise, 1.8, 0.6, PI / 2, rows=13, row_step=0.2)
gable_end(a, 'y', BD, BW, TRb, rise, 1.8, None, timber=False)
geo.sweep(a, 'Timber', loop(BW, BD, T), [(-0.5, -0.9), (0.5, -0.9), (0.5, -0.2), (-0.5, -0.2)], closed=True)
finish(a, ["RoofRed"], 51)

# ================================================================ 8 Mill (tall stone mill house, hip roof; water wheel is a game object at +X)
a, c = house("Mill", 490, 10, 10, 14, 0, "RoofRed", pitch=58, ov=1.6, rows=12, seed=61, ch=2.3, ch2=3.0, hip=True, fx=[], sx_=[], bx_=[0],
             side_ground=True)
T, rise = c['T'], c['rise']
# the wheel side (+X) stays clean: undo nothing, add details elsewhere: loft windows high up, loft door + hoist, chimney on -x
x_, y_, rz_ = spot('L', 10, 10, 0, -0.05)
win(a, x_, y_, 6.5, rz_, 2.2, 3.6, True)
win(a, x_, y_, 11.8, rz_, 2.2, 3.4, True)
B(a, 'Timber', (0, 6.3, 12.6), (0.6, 2.6, 0.6), 0.1)
brace(a, 'Timber', (0, 5.1, 10.9), (0, 6.6, 12.4), 0.35, 'yz')
B(a, 'Iron', (0, 6.9, 12.0), (0.2, 0.2, 1.2), 0.04)
chimney(a, -6.1, 0, 1.0, T + rise - 1.0, 2.6, 3.0)
finish(a, ["RoofRed"], 61)

# ================================================================ output
fails = check(objs)
export_glb(objs, "aev_houses.glb")


def glb_centre(o):
    cs = [o.matrix_world @ Vector(v) for v in o.bound_box]
    lo = Vector((min(v.x for v in cs), min(v.y for v in cs), min(v.z for v in cs)))
    hi = Vector((max(v.x for v in cs), max(v.y for v in cs), max(v.z for v in cs)))
    m = (lo + hi) / 2
    return (round(m.x, 3), round(m.z, 3), round(-m.y, 3)), tuple(round(v, 1) for v in (hi - lo))


print("MESH TABLE (name, tris, bbox centre in GLB coords (x, y, z) = (bx, bz, -by), bbox size in Blender xyz)")
tot = {}
for o in objs:
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    cen, size = glb_centre(o)
    nm = o.name.split("_")[0]
    tot[nm] = tot.get(nm, 0) + tris
    print(f"  {o.name}: tris={tris} centre=({cen[0]}, {cen[1]}, {cen[2]}) size={size}")
print("ASSET TOTALS", tot)
ref = bpy.data.objects["GuildHall_Stone"]
rc, _ = glb_centre(ref)
print("LUAU")
print(f'AevHouseKit = {{ ref = "{ref.name}", centre = Vector3.new({rc[0]}, {rc[1]}, {rc[2]}), origins = {{ ' +
      ", ".join(f"{k} = {{ {v}, 0 }}" for k, v in ORIGINS.items()) + " } }")

# renders: overview of all 8 from the front, then a front 3/4 close-up per building
render("aev_houses_overview.png", target=(245, 0, 14), distance=640, elev_deg=12, azim_deg=180, lens=35, size=(2600, 800))
for nm, ox, zt, dist in (("PotionShop", 0, 12, 75), ("Tavern", 70, 14, 95), ("GuildHall", 140, 28, 150), ("Forge", 210, 12, 85),
                         ("Farmhouse1", 280, 11, 80), ("Farmhouse2", 350, 9, 65), ("Barn", 420, 12, 90), ("Mill", 490, 12, 70)):
    render(f"aev_houses_{nm}.png", target=(ox, 0, zt), distance=dist, elev_deg=16, azim_deg=152, lens=40)
sys.exit(1 if fails else 0)

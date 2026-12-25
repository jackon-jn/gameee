"""Seven half-timbered street houses of the Royal Capital shop street (front = +Y, width = x, depth = y).
One generic builder (`house`) puts up the stone ground floor (set back, shop window and door in a deep recess), the
jettied plaster storeys in a timber frame, the gabled roof and the hanging sign; each house then adds its own silhouette
pieces (oriel, dormers, turret, balcony, chimney, crooked roof). The painted Cap_* materials carry stones, tiles and
planks, so the triangles go on outlines, depth and detail. Collision: ground body, storeys, roof slopes, big chimneys."""
import math, random
import blender_village_kit as vk
from blender_village_kit import Fr

PI = math.pi
G0 = 13.5  # top of the stone ground floor
GZ = 1.2  # top of the plinth = door threshold
SET = 1.5  # ground floor set back at the front
REC = 2.0  # depth of the shop window and door recesses
T = 1.1  # roof thickness (vertical)


# ---------------------------------------------------------------- small pieces
def tb(F, u, z, w, h, pr=0.55, ry=0.0, suf='Timber'):
    """Member on a wall face: w x h centred on (u, z), standing pr proud and sunk 0.3."""
    F.box(suf, (u, (pr - 0.3) / 2, z), (w, pr + 0.3, h), 0.0, ry=ry)


def brace(F, p0, p1, th=0.8, pr=0.55):
    L = math.hypot(p1[0] - p0[0], p1[1] - p0[1]) + th * 0.6
    F.box('Timber', ((p0[0] + p1[0]) / 2, (pr - 0.3) / 2, (p0[1] + p1[1]) / 2), (L, pr + 0.3, th), 0.0,
          ry=-math.atan2(p1[1] - p0[1], p1[0] - p0[0]))


def faces(a, W, y0, y1):
    """Four wall frames of a storey (v = out, u along the wall): F u=+x, B u=-x, L u=+y, R u=-y."""
    yc = (y0 + y1) / 2
    return {'F': (Fr(a, (0, y1, 0), 0.0), W), 'B': (Fr(a, (0, y0, 0), PI), W),
            'L': (Fr(a, (-W / 2, yc, 0), PI / 2), y1 - y0), 'R': (Fr(a, (W / 2, yc, 0), -PI / 2), y1 - y0)}


def window(F, u, z, w, h, hero=False, shut=False, flower=False):
    """Pane in a timber frame on face F, z = bottom of the glass. hero: frame of four beams, cross bars, stone sill."""
    if hero:
        F.box('Glass', (u, 0.1, z + h / 2), (w, 0.3, h), 0.0)
        for sx in (-1, 1):
            tb(F, u + sx * (w / 2 + 0.3), z + h / 2, 0.6, h + 1.2, 0.8)
        tb(F, u, z + h + 0.3, w + 1.2, 0.6, 0.8)
        tb(F, u, z + h / 2, 0.35, h, 0.5)
    else:
        F.box('Timber', (u, 0.05, z + h / 2), (w + 1.0, 0.5, h + 1.0), 0.0)
        F.box('Glass', (u, 0.3, z + h / 2), (w, 0.3, h), 0.0)
    if flower:
        F.box('Wood', (u, 0.7, z - 1.0), (w + 1.4, 1.4, 0.9), 0.0)
        F.box('Leaf', (u, 0.7, z - 0.2), (w + 0.6, 1.0, 0.8), 0.0)
        for k, du in enumerate((-0.3, 0.05, 0.35)):
            F.box('Petal', (u + du * w, 0.9, z + 0.3), (0.55, 0.55, 0.55), 0.0, rz=k)
    else:
        F.box('Stone', (u, 0.6, z - 0.75), (w + 2.0, 1.6, 0.7), 0.0)
    if shut:
        sw = max(1.0, w * 0.42)
        for sx in (-1, 1):
            tb(F, u + sx * (w / 2 + 0.6 + sw / 2), z + h / 2, sw, h + 1.2, 0.5, suf='Wood')


def oriel(F, u, z0, z1, w, dep, roof='Roof'):
    """Three-sided bay on face F (+v out) with a glowing pane in each side and a pyramid roof."""
    hw, fw = w / 2, w / 2 - dep * 0.8
    P = [(u - hw, -0.3), (u - fw, dep), (u + fw, dep), (u + hw, -0.3)]
    ring = lambda z, e=0.0: [(p[0] + sx * e, p[1] + (e if p[1] > 0 else 0), z) for p, sx in zip(P, (-1, -0.5, 0.5, 1))]
    F.loft('Plaster', [ring(z0), ring(z1)])
    F.loft('Timber', [ring(z0 - 0.6, 0.15), ring(z0 + 0.7, 0.45)])
    F.loft('Timber', [ring(z1 - 0.8, 0.45), ring(z1, 0.45)])
    for (ua, va), (ub, vb) in zip(P, P[1:]):
        L, d = math.hypot(ub - ua, vb - va), math.atan2(vb - va, ub - ua)
        nx, ny = -(vb - va) / L * 0.15, (ub - ua) / L * 0.15
        F.box('Glass', ((ua + ub) / 2 + nx, (va + vb) / 2 + ny, (z0 + z1) / 2), (L - 0.8, 0.3, z1 - z0 - 2.4), 0.0, rz=d)
    apex = [(u, dep * 0.45, z1 + 3.4)] * 4
    F.loft(roof, [ring(z1, 0.45), ring(z1 + 0.6, 1.1), apex])


def stack(a, cx, cy, w, d, z0, z1, ry=0.0):
    """Chimney stack from z0 to z1: stone shaft with a proud band, a corbelled cap and two clay pots."""
    F = Fr(a, (cx, cy, 0))
    F.box('Stone', (0, 0, (z0 + z1) / 2 - 0.4), (w, d, z1 - z0 - 0.8), 0.0, ry=ry)
    F.box('Timber', (0, 0, z1 - 3.0), (w + 0.7, d + 0.7, 0.7), 0.0)
    F.box('Stone', (0, 0, z1 - 0.4), (w + 0.9, d + 0.9, 0.9), 0.0)
    for sx in (-1, 1):
        F.cyl('Rock', (sx * w * 0.2, 0, z1 - 0.1), 0.6, 0.45, 1.5, 6)


# ---------------------------------------------------------------- roof
def zat(pts, u):
    """z of the polyline pts [(u, z)] at u (clamped)."""
    for (ua, za), (ub, zb) in zip(pts, pts[1:]):
        if ua <= u <= ub:
            return za + (zb - za) * (u - ua) / (ub - ua)
    return pts[0][1] if u < pts[0][0] else pts[-1][1]


def profile(hw, h, rise, ov, off=0.0):
    """Outer roof line across the house: tip, bell-cast kink, ridge, kink, tip (the ridge cap adds 0.5)."""
    X, zt, ze = hw + ov, h + rise - 0.5, h - 0.5
    L, R, A = (-X, ze), (X, ze), (off, zt)
    kink = lambda p: (p[0] + (A[0] - p[0]) * 0.3, p[1] + (A[1] - p[1]) * 0.2)
    return [L, kink(L), A, kink(R), R]


def gable_roof(F, suf, P, v0, v1, tw=0.0, sag=0.0, ridge=True):
    """Roof shell on frame F: the chevron (outer line P down by T) extruded along v, bargeboards on both ends.
    tw tilts the end profiles against each other and sag drops the middle (crooked roofs)."""
    tilt = lambda pts, k: [(u, z + k * u) for u, z in pts]
    ze, zt = P[0][1], P[2][1]
    sg = lambda pts: [(u, z - sag * (z - ze) / (zt - ze)) for u, z in pts]
    shell = P + [(u, z - T) for u, z in reversed(P)]
    rings = [[(u, v1, z) for u, z in tilt(shell, tw)], [(u, (v0 + v1) / 2, z) for u, z in sg(shell)],
             [(u, v0, z) for u, z in tilt(shell, -tw)]]
    F.loft(suf, rings)
    board = [(u, z + 0.3) for u, z in P] + [(u, z - T - 0.1) for u, z in reversed(P)]
    F.prism('Timber', tilt(board, tw), v1 - 0.1, v1 + 0.4, 0.0)
    F.prism('Timber', tilt(board, -tw), v0 - 0.4, v0 + 0.1, 0.0)
    if ridge:
        F.box('Timber', (P[2][0], (v0 + v1) / 2, zt - sag * 0.8 + 0.05), (0.9, v1 - v0, 0.9), 0.0)


def gable_wall(F, P, hw, zb, rng, hero=True):
    """Plaster triangle under the roof line P on frame F (v = out) between u = -hw and hw, from zb up, with tie beam,
    king post and a small window."""
    inner = [(u, z - T + 0.4) for u, z in P]
    pts = [(hw, zat(inner, hw))] + [p for p in reversed(inner) if abs(p[0]) < hw] + [(-hw, zat(inner, -hw))]
    F.prism('Plaster', [(-hw, zb), (hw, zb)] + pts, -1.6, 0.0, 0.0)
    ztop = max(z for _, z in pts)
    zt = zb + (ztop - zb) * 0.5
    half = hw * (1 - (zt - zb) / (ztop - zb)) - 0.2
    tb(F, 0, zt, 2 * half, 0.8, 0.55)
    tb(F, 0, (zb + ztop) / 2 - 0.2, 0.9, ztop - zb - 0.4, 0.55, ry=rng.uniform(-0.01, 0.01))
    for sx in (-1, 1) if hero else ():
        brace(F, (sx * half * 0.9, zt - 0.2), (sx * 0.5, ztop - 1.0), 0.6)
    wh = min(3.6, (zt - zb) - 2.0)
    if wh > 1.5:
        window(F, 0, zb + 1.0, 3.2, wh, hero)


# ---------------------------------------------------------------- storeys
def braces(F, pat, ua, ub, zb, zt, g, i):
    """Timber braces in the corners of a bay between its posts; g = free width beside the window."""
    gz = min(g * 1.5, (zt - zb) * 0.62)
    lo, hi = (ua, zb), (ua, zt)
    if pat == 'diag':
        s = 1 if i % 2 else -1
        brace(F, (ua, zb), (ua + g, zb + gz)) if s > 0 else brace(F, (ub, zb), (ub - g, zb + gz))
        brace(F, (ub - g, zt - gz), (ub, zt)) if s > 0 else brace(F, (ua, zt), (ua + g, zt - gz))
    elif pat == 'chev':
        brace(F, lo, (ua + g, zb + gz))
        brace(F, (ub - g, zb + gz), (ub, zb))
    elif pat == 'cross':
        brace(F, lo, (ua + g, zb + gz))
        brace(F, hi, (ua + g, zt - gz))
        brace(F, (ub - g, zb + gz), (ub, zb))
        brace(F, (ub - g, zt - gz), (ub, zt))
    else:  # curve: a two-piece bent brace from each upper corner and the opposite lower corner
        brace(F, hi, (ua + g * 0.45, zt - gz * 0.8))
        brace(F, (ua + g * 0.45, zt - gz * 0.8), (ua + g, zt - gz))
        brace(F, (ub - g, zb + gz), (ub - g * 0.45, zb + gz * 0.2))
        brace(F, (ub - g * 0.45, zb + gz * 0.2), (ub, zb))


def storey(a, s, ctx, z0, z1, y0, y1, win, pat, rng):
    """One plaster storey (volume, corner posts) with the timber frame and windows on its four faces."""
    W, H, zm = s['W'], z1 - z0, (z0 + z1) / 2
    a.box('Plaster', (0, (y0 + y1) / 2, zm), (W, y1 - y0, H), 0.0)
    for sx in (-1, 1):
        for y, sy in ((y1, 1), (y0, -1)):
            a.box('Timber', (sx * (W / 2 - 0.3), y - sy * 0.3, zm), (1.6, 1.6, H), 0.0, ry=rng.uniform(-0.01, 0.01))
    for k, (F, L) in faces(a, W, y0, y1).items():
        hero = k == 'F'
        tb(F, 0, z0 + 0.5, L - 2.0, 1.0)
        tb(F, 0, z1 - 0.5, L - 2.0, 1.0)
        spec = win.get(k, '')
        n = len(spec) or 2
        avail = L - 2.0
        bay = avail / n
        zb, zt = z0 + 1.0, z1 - 1.0
        for i in range(n):
            uc = -avail / 2 + bay * (i + 0.5)
            ua, ub = uc - bay / 2, uc + bay / 2
            if i and k != 'B':
                tb(F, ua, (zb + zt) / 2, 0.9, zt - zb, 0.5, ry=rng.uniform(-0.012, 0.012))
            c = spec[i] if spec else '-'
            ww = 0.0 if c in '-O' else min(bay * 0.42, 4.6 if hero else 4.0)
            wh = min(H * 0.45, 5.6)
            zw = z0 + (H - wh) / 2
            if c == 'B':  # glazed balcony door: down to the floor
                wh, zw = H - 3.4, z0 + 1.6
                ctx['balcony'] = (F, uc, zw, ww)
            if c == 'O':
                oriel(F, uc, z0 + 2.2, z1 - 1.6, min(bay - 1.2, 6.5), 1.8, s['roof'])
            elif ww:
                window(F, uc, zw, ww, wh, hero, c in 'sS', c in 'fF')
            g = min((bay - ww) / 2 - 0.85, 4.5)
            if g > 1.3 and c != 'O' and k != 'B' and (hero or i % 2 == 0):
                braces(F, pat, ua + 0.45, ub - 0.45, zb, zt, g, i)


# ---------------------------------------------------------------- ground floor, sign, awning
def good(G, kind, u, z, i):
    """One shop item standing at u on height z in the recess (frame G: v = out of the wall)."""
    v, e = -0.85, 0.0
    if kind == 'books':
        h = 2.0 + (i * 7 % 4) * 0.45
        G.box(('Cloth', 'ClothBlue', 'Wood', 'Gold')[i % 4], (u, v, z + h / 2), (0.8, 1.0, h), 0.0)
    elif kind == 'cloth':
        G.cyl(('Cloth', 'ClothBlue', 'Canvas')[i % 3], (u, v, z), 0.8, 0.8, 2.4 + 0.5 * (i % 2), 7)
    elif kind == 'bread':
        G.cyl('Hay', (u, v, z), 1.2, 0.8, 1.1, 7)
        G.cyl('Hay', (u, v, z + 1.0), 0.8, 0.5, 0.5, 7)
    elif kind == 'maps':
        G.cyl('Paper', (u, v, z), 0.55, 0.55, 2.6 + 0.4 * (i % 2), 6)
        G.cyl('Cloth', (u, v, z + 1.0), 0.6, 0.6, 0.4, 6)
    elif kind == 'candles':
        h = 1.6 + (i % 3) * 0.8
        G.cyl('Plaster', (u, v, z), 0.45, 0.45, h, 6)
        G.cyl('Glow', (u, v, z + h), 0.22, 0.0, 0.7, 4)
    elif kind == 'fish':
        if i % 2:
            G.cyl('Wood', (u, v, z), 1.0, 1.0, 1.8, 7)
            G.box('Rock', (u, v, z + 2.0), (0.6, 0.4, 1.8), 0.0, rx=0.3)
        else:
            G.box('Wood', (u, v, z + 0.6), (2.4, 1.1, 1.2), 0.0)
            G.box('Water', (u, v, z + 1.3), (1.9, 0.6, 0.4), 0.0, rz=0.2)
    else:  # boots
        G.box('Wood', (u, v, z + 1.0 + e), (0.9, 0.9, 2.0), 0.0)
        G.box('Timber', (u + 0.55, v, z + 0.35), (1.9, 0.9, 0.7), 0.0)


ICONS = {  # (suffix, polygon [(u, z)]) on the board face, board interior about 4.4 x 3.4
    'book': [('Gold', [(-2.0, -1.2), (-0.1, -0.9), (-0.1, 1.2), (-2.0, 1.5)]),
             ('Gold', [(2.0, -1.2), (0.1, -0.9), (0.1, 1.2), (2.0, 1.5)]),
             ('Iron', [(-0.15, -1.3), (0.15, -1.3), (0.15, 1.1), (-0.15, 1.1)])],
    'scissors': [('Iron', [(-1.15, 1.5), (-0.85, 1.55), (1.2, -0.9), (0.9, -1.0)]),
                 ('Iron', [(1.15, 1.5), (0.85, 1.55), (-1.2, -0.9), (-0.9, -1.0)]),
                 ('Gold', [(-1.5, -1.0), (-1.1, -1.5), (-0.55, -1.4), (-0.3, -0.9), (-0.8, -0.5)]),
                 ('Gold', [(1.5, -1.0), (1.1, -1.5), (0.55, -1.4), (0.3, -0.9), (0.8, -0.5)])],
    'bread': [('Gold', [(-1.9, -0.5), (-1.5, -1.1), (0, -1.3), (1.5, -1.1), (1.9, -0.5), (1.7, 0.4), (1.0, 1.1),
                        (0, 1.3), (-1.0, 1.1), (-1.7, 0.4)]),
              ('Iron', [(-1.0, -0.6), (-0.7, -0.6), (-0.2, 0.7), (-0.5, 0.7)]),
              ('Iron', [(-0.15, -0.7), (0.15, -0.7), (0.65, 0.8), (0.35, 0.8)]),
              ('Iron', [(0.7, -0.6), (1.0, -0.6), (1.4, 0.5), (1.1, 0.5)])],
    'compass': [('Gold', [(0, 1.6), (0.3, 0.3), (1.7, 0), (0.3, -0.3), (0, -1.6), (-0.3, -0.3), (-1.7, 0), (-0.3, 0.3)]),
                ('Gold', [(0.35, 0.9), (0.9, 0.9), (0.45, 0.45)]), ('Gold', [(-0.35, 0.9), (-0.9, 0.9), (-0.45, 0.45)]),
                ('Gold', [(0.35, -0.9), (0.9, -0.9), (0.45, -0.45)]), ('Gold', [(-0.35, -0.9), (-0.9, -0.9), (-0.45, -0.45)])],
    'candle': [('Gold', [(-0.55, -1.0), (0.55, -1.0), (0.55, 0.5), (-0.55, 0.5)]),
               ('Gold', [(-1.2, -1.5), (1.2, -1.5), (1.0, -1.0), (-1.0, -1.0)]),
               ('Gold', [(0, 0.7), (0.5, 0.95), (0.35, 1.3), (0, 1.7), (-0.35, 1.3), (-0.5, 0.95)]),
               ('Gold', [(0.55, -0.2), (1.0, -0.1), (1.0, 0.0), (0.55, 0.0)])],
    'anchor': [('Iron', [(-0.2, -1.2), (0.2, -1.2), (0.2, 1.0), (-0.2, 1.0)]),
               ('Iron', [(-0.9, 0.55), (0.9, 0.55), (0.9, 0.9), (-0.9, 0.9)]),
               ('Iron', [(0, 1.0), (0.45, 1.25), (0.45, 1.6), (0, 1.8), (-0.45, 1.6), (-0.45, 1.25)]),
               ('Iron', [(-1.7, -0.1), (-1.3, -1.0), (-0.6, -1.5), (0.6, -1.5), (1.3, -1.0), (1.7, -0.1), (1.2, -0.45),
                         (0.9, -0.9), (0.4, -1.1), (-0.4, -1.1), (-0.9, -0.9), (-1.2, -0.45)])],
    'boot': [('Iron', [(-0.8, 1.5), (0.5, 1.5), (0.5, -0.1), (1.2, -0.3), (1.8, -0.7), (1.8, -1.3), (-1.0, -1.3),
                       (-1.0, -0.8), (-0.8, -0.5)]),
             ('Gold', [(-0.8, 1.5), (0.5, 1.5), (0.5, 1.1), (-0.8, 1.1)]),
             ('Gold', [(-1.0, -1.0), (1.8, -1.0), (1.8, -1.3), (-1.0, -1.3)])],
}


def sign(a, y1, u, icon, zarm=17.4):
    """Iron arm from the upper storey front (y1) out over the street, board on two chains, picture on both faces."""
    G = Fr(a, (u, y1, 0), PI / 2)  # u = out of the wall, v = -x
    G.box('Iron', (3.1, 0, zarm), (5.8, 0.45, 0.5), 0.0)
    G.prism('Iron', [(-0.3, zarm - 0.2), (2.4, zarm - 0.2), (-0.3, zarm - 2.9)], -0.2, 0.2, 0.0)
    G.cyl('Iron', (5.9, 0, zarm - 0.25), 0.35, 0.1, 0.7, 5)
    for o in (1.2, 5.2):
        G.box('Iron', (o, 0, zarm - 0.85), (0.2, 0.2, 1.3), 0.0)
    zc = zarm - 3.55
    G.box('Wood', (3.2, 0, zc), (4.8, 0.6, 3.8), 0.0)
    for dz in (-1, 1):
        G.box('Timber', (3.2, 0, zc + dz * 1.95), (5.2, 0.9, 0.45), 0.0)
    for du in (-1, 1):
        G.box('Timber', (3.2 + du * 2.5, 0, zc), (0.45, 0.9, 3.4), 0.0)
    for suf, pts in ICONS[icon]:
        G.prism(suf, [(3.2 + p[0], zc + p[1] * 0.95) for p in pts], -0.78, 0.78, 0.0)


def ground(a, s, ctx, rng):
    """Plinth, stone ground floor with the door and the shop window in recesses, awning, goods, sign."""
    W, D, dx = s['W'], s['D'], s['dx']
    yg = D / 2 - SET
    ctx['yg'] = yg
    yc = (yg - D / 2) / 2
    a.box('Stone', (0, (yg + 1.2 - D / 2 - 1.0) / 2, -0.7), (W + 2.0, yg + 1.2 + D / 2 + 1.0, 2.6), 0.0)
    a.box('Stone', (0, (yg + 0.6 - D / 2 - 0.5) / 2, 0.85), (W + 1.0, yg + 0.6 + D / 2 + 0.5, 0.7), 0.0)
    a.box('Stone', (0, (yg - REC + 0.3 - D / 2) / 2, (GZ - 0.2 + G0 + 0.1) / 2), (W, yg - REC + 0.3 + D / 2, G0 - GZ + 0.3), 0.0)
    # window and door holes in the front layer
    s_ = 1 if dx > 0 else -1
    lo, hi = (-(W / 2 - 2.2), dx - 4 - 2.8) if s_ > 0 else (dx + 4 + 2.8, W / 2 - 2.2)
    ww = min(W / 2 - 4, hi - lo)
    wc = (lo + hi) / 2
    wz0, wz1 = 3.8, 9.6
    holes = [(dx - 4, dx + 4, 0.0, 11.2), (wc - ww / 2, wc + ww / 2, wz0, wz1)]
    for u0, u1, z0, z1 in vk.split(-W / 2, W / 2, GZ - 0.2, G0 + 0.1, holes):
        a.box('Stone', ((u0 + u1) / 2, yg - REC / 2, (z0 + z1) / 2), (u1 - u0, REC, z1 - z0), 0.0)
    F = Fr(a, (0, yg, 0))
    # quoins standing proud at the front corners, string course round the other three sides
    for sx in (-1, 1):
        for i in range(5):
            qa, qb = (2.8, 1.8) if (i + (sx > 0)) % 2 else (1.8, 2.8)
            a.box('Stone', (sx * (W / 2 - qa / 2 + 0.3), yg - qb / 2 + 0.3, 2.2 + i * 2.3), (qa, qb, 2.2), 0.0)
    yb0 = -D / 2 - 0.5
    a.box('Stone', (-W / 2 - 0.1, (yb0 + yg) / 2, 12.95), (0.8, yg - yb0, 1.1), 0.0)
    a.box('Stone', (W / 2 + 0.1, (yb0 + yg) / 2, 12.95), (0.8, yg - yb0, 1.1), 0.0)
    a.box('Stone', (0, -D / 2 - 0.1, 12.9), (W - 0.2, 0.8, 1.0), 0.0)
    # jetty: heavy floor plate under the first storey plus curved brackets
    yj = D / 2 + 0.7
    a.box('Timber', (0, (yg - 0.3 + yj) / 2, 13.1), (W, yj - yg + 0.3, 0.9), 0.0)
    br = [(-0.3, 9.2), (0.3, 10.6), (0.9, 11.7), (1.9, 12.7), (-0.3, 12.7)]
    for x in (-W / 2 + 2.0, W / 2 - 2.0, (dx + wc) / 2 + (0 if abs(dx - wc) > 9 else 0)):
        Fr(a, (x, yg, 0), PI / 2).prism('Timber', br, -0.5, 0.5, 0.0)
    # door: leaf in the recess, battens, iron straps, frame, step
    F.box('Wood', (dx, -0.95, 6.25), (8.2, 0.7, 10.3), 0.0)
    for u in (-2.4, 0.0, 2.4):
        F.box('Timber', (dx + u, -0.5, 6.2), (0.5, 0.25, 9.8), 0.0)
    for z in (3.2, 9.0):
        F.box('Iron', (dx, -0.45, z), (7.2, 0.2, 0.45), 0.0)
        F.box('Iron', (dx + 3.2 * -s_, -0.4, z), (1.0, 0.25, 1.0), 0.0)
    F.box('Iron', (dx - 2.4 * s_, -0.3, 5.6), (0.5, 0.3, 0.5), 0.0)
    for sx in (-1, 1):
        tb(F, dx + sx * 4.35, 6.5, 0.9, 11.2, 0.75)
    tb(F, dx, 11.65, 9.9, 1.1, 0.75)
    F.box('Stone', (dx, 1.4, 0.4), (9.6, 2.0, 0.9), 0.0)
    ctx['door'] = (dx, 6.2)
    # shop window: pane, shelf, goods, frame, sill, awning
    G = Fr(a, (wc, yg, 0))
    G.box('Glass', (0, -1.5, (wz0 + wz1) / 2), (ww, 0.3, wz1 - wz0), 0.0)
    G.box('Wood', (0, -0.85, 6.75), (ww + 0.3, 1.3, 0.4), 0.0)
    n = max(3, int(ww / 2.4))
    for z, m in ((wz0, n), (6.95, n - 1)):
        for i in range(m):
            good(G, s['goods'], (i - (m - 1) / 2) * (ww - 2.0) / max(m - 1, 1), z, i + (z > 5))
    for sx in (-1, 1):
        tb(G, sx * (ww / 2 + 0.45), 6.7, 0.9, 6.8, 0.75)
    tb(G, 0, 9.95, ww + 1.8, 0.8, 0.75)
    tb(G, 0, 6.9, 0.45, 5.8, 0.4)
    G.box('Stone', (0, 0.6, 3.5), (ww + 2.0, 1.8, 0.8), 0.0)
    ns = int(round((ww + 1.6) / 1.5))
    sw = (ww + 1.6) / ns
    for i in range(ns):
        x = wc - (ww + 1.6) / 2 + sw * (i + 0.5)
        Fr(a, (x, yg, 0), PI / 2).prism(AWNING[s['name']][i % 2], [(0.1, 10.5), (3.6, 8.5), (3.6, 7.8), (0.1, 9.8)],
                                      -sw / 2 - 0.05, sw / 2 + 0.05, 0.0)
    for sx in (-1, 1):
        H = Fr(a, (wc + sx * (ww / 2 + 0.7), yg, 0), PI / 2)
        H.box('Iron', (1.75, 0, 7.3), (3.8, 0.35, 0.35), 0.0, ry=-0.42)
    ctx['wc'], ctx['ww'] = wc, ww
    s_ground_windows(a, s, ctx)


def s_ground_windows(a, s, ctx):
    """One plain window on each ground floor side wall and the back, as the house asks (s['gw'])."""
    W, D, yg = s['W'], s['D'], ctx['yg']
    yc = (yg - D / 2) / 2
    G = {'L': (Fr(a, (-W / 2, yc, 0), PI / 2), yg + D / 2), 'R': (Fr(a, (W / 2, yc, 0), -PI / 2), yg + D / 2),
         'B': (Fr(a, (0, -D / 2, 0), PI), W)}
    for k, us in s['gw'].items():
        for u in us:
            window(G[k][0], u, 4.6, 3.4, 4.6, hero=False)


# ---------------------------------------------------------------- build
def house(a, col, s):
    W, D, h = s['W'], s['D'], s['h']
    rng = random.Random(s['seed'])
    ctx = {}
    ground(a, s, ctx, rng)
    yg = ctx['yg']
    zs = [G0] + s['breaks'] + [h]
    ys = [D / 2 + j * s.get('j2', 0.9) for j in range(len(zs) - 1)]
    for i in range(len(zs) - 1):
        storey(a, s, ctx, zs[i], zs[i + 1], -D / 2, ys[i], s['win'][i], s['pat'][i], rng)
        if i:  # floor plate under the next jetty
            a.box('Timber', (0, (D / 2 - 0.3 + ys[i] + 0.7) / 2, zs[i] - 0.1), (W, ys[i] - D / 2 + 1.0, 0.9), 0.0)
    y1 = D / 2  # storey-1 front plane (the sign hangs here)
    sign(a, y1, s['sign_u'], s['icon'])
    yt = ys[-1]  # top storey front plane
    # roof
    hw = (D if s['ridge'] == 'x' else W) / 2
    P = profile(hw, h, s['rise'], 1.8, s.get('off', 0.0))
    if s['ridge'] == 'y':
        G = Fr(a)
        gable_roof(G, s['roof'], P, -D / 2 - 1.8, yt + 1.6, s.get('tw', 0.0), s.get('sag', 0.0))
        gable_wall(Fr(a, (0, yt, 0)), P, hw, h, rng, True)
        gable_wall(Fr(a, (0, -D / 2, 0), PI), P, hw, h, rng, False)
        yr = (-D / 2 - 1.8 + yt + 1.6) / 2
        for sgn, p in ((-1, P[0]), (1, P[4])):
            col.ramp("Roof", (p[0], yr, p[1]), (P[2][0], yr, P[2][1]), yt + D / 2 + 3.4, 1.0)
    else:
        G = Fr(a, (0, 0, 0), PI / 2)
        gable_roof(G, s['roof'], P, -W / 2 - 1.8, W / 2 + 1.8)
        gable_wall(Fr(a, (W / 2, 0, 0), -PI / 2), P, hw, h, rng, True)
        gable_wall(Fr(a, (-W / 2, 0, 0), PI / 2), P, hw, h, rng, True)
        for p in (P[0], P[4]):
            col.ramp("Roof", (0, p[0], p[1]), (0, P[2][0], P[2][1]), W + 3.6, 1.0)
    # collision: ground body, storeys
    col.box("Ground", (0, (yg - D / 2) / 2, (1.0 + G0) / 2), (W, yg + D / 2, G0 - 1.0))
    for i in range(len(zs) - 1):
        col.box("Upper", (0, (ys[i] - D / 2) / 2, (zs[i] + zs[i + 1]) / 2), (W, ys[i] + D / 2, zs[i + 1] - zs[i]))
    s['extra'](a, col, s, ctx, P, rng)


# ---------------------------------------------------------------- the seven
def x_bookbinder(a, col, s, ctx, P, rng):
    """Ridge chimney at the back."""
    stack(a, 0, -9, 4.0, 4.0, s['h'] + 7, s['h'] + s['rise'] + 4.5)


def x_tailor(a, col, s, ctx, P, rng):
    """Two dormers in the front slope and a chimney through the back slope."""
    W, D, h = s['W'], s['D'], s['h']
    for x in (-5.5, 5.5):
        dormer(a, P, x, D / 2 - 4.5, h)
    zb = zat(P, -D / 4)
    stack(a, 6.5, -D / 4, 3.6, 3.6, zb - 2.0, h + s['rise'] + 3.0)


def dormer(a, P, x, yf, h, hw=2.5):
    """Dormer on the front slope of a ridge-along-x roof: plaster box, pitched roof, window."""
    zs = zat(P, yf)
    zt = zs + 4.2
    a.box('Plaster', (x, yf - 1.9, (zs - 1.6 + zt) / 2), (2 * hw, 3.8, zt - zs + 1.6), 0.0)
    for sx in (-1, 1):
        a.box('Timber', (x + sx * (hw - 0.2), yf - 0.2, (zs - 1.0 + zt) / 2), (0.9, 0.9, zt - zs + 1.0), 0.0)
    F = Fr(a, (x, yf, 0))
    window(F, 0, zs + 0.2, 2.2, 2.6)
    Pd = profile(hw + 0.2, zt, 2.6, 0.7)
    gable_roof(Fr(a, (x, 0, 0)), 'RoofRed', Pd, yf - 6.5, yf + 0.9, ridge=True)
    F.prism('Plaster', [(-hw, zt), (hw, zt), (0, zt + 1.9)], -1.0, 0.0, 0.0)


def x_bakery(a, col, s, ctx, P, rng):
    """Big stone stack up the right wall: the bakery's flue."""
    W, h = s['W'], s['h']
    zt = h + s['rise'] + 5.5
    stack(a, W / 2 + 0.1, -5.0, 2.8, 8.0, GZ, zt)
    a.box('Stone', (W / 2 + 0.1, -5.0, 6.0), (3.4, 8.8, 1.0), 0.0)
    a.box('Stone', (W / 2 + 0.1, -5.0, 15.0), (3.4, 8.8, 1.0), 0.0)
    col.box("Stack", (W / 2 + 0.1, -5.0, zt / 2), (2.8, 8.0, zt))


def x_mapmaker(a, col, s, ctx, P, rng):
    """Round corner turret with a cone roof at the front left, balcony with a brass telescope on the second storey."""
    W, D, h = s['W'], s['D'], s['h']
    cx, cy, r = -W / 2 + 2.2, D / 2 - 2.2, 4.2
    zt = h + 3.0
    a.cyl('Stone', (cx, cy, 9.1), 1.6, r + 0.2, 4.5, 8)
    a.cyl('Plaster', (cx, cy, 13.5), r, r, zt - 13.5, 8)
    for z in (13.9, zt - 1.0):
        a.cyl('Timber', (cx, cy, z), r + 0.5, r + 0.5, 1.0, 8)
    for z, t in ((18.5, 1.95), (18.5, 2.85), (27.5, 1.95), (27.5, 2.85)):
        a.box('Glass', (cx + (r + 0.05) * math.cos(t), cy + (r + 0.05) * math.sin(t), z), (1.8, 0.4, 3.4), 0.0, rz=t - PI / 2)
    Fr(a, (cx, cy, 0)).lathe('Roof', (0, 0, 0), [(r + 1.6, zt - 0.3), (r + 1.0, zt + 0.7), (r * 0.62, zt + 3.4), (0.0, zt + 9.5)], 8)
    a.cyl('Gold', (cx, cy, zt + 9.3), 0.25, 0.1, 2.2, 4)
    col.box("Turret", (cx, cy, zt / 2), (2 * r - 0.8, 2 * r - 0.8, zt))
    stack(a, 9.0, -14.0, 3.6, 3.6, h + 5.0, h + s['rise'] + 3.5)
    F, uc, zw, ww = ctx['balcony']
    yt = D / 2 + 1.0
    B = Fr(a, (uc, yt, 0))
    zf = zw - 0.3
    B.box('Wood', (0, 1.4, zf), (7.0, 3.0, 0.6), 0.0)
    for sx in (-1, 1):
        B.prism('Timber', [(-0.3, zf - 3.2), (0.8, zf - 1.4), (2.6, zf - 0.3), (-0.3, zf - 0.3)], sx * 3.0 - 0.45, sx * 3.0 + 0.45, 0.0)
    for x, y in ((-3.3, 2.7), (-1.1, 2.9), (1.1, 2.9), (3.3, 2.7)):
        B.box('Timber', (x, y, zf + 1.5), (0.45, 0.45, 2.7), 0.0)
    B.box('Timber', (0, 2.8, zf + 2.9), (7.1, 0.55, 0.5), 0.0)
    for sx in (-1, 1):
        B.box('Timber', (sx * 3.3, 1.5, zf + 2.9), (0.55, 2.9, 0.5), 0.0)
    for k in range(3):
        ang = k * 2.09 + 0.4
        B.box('Iron', (1.3 + 0.55 * math.cos(ang), 1.6 + 0.55 * math.sin(ang), zf + 1.2), (0.25, 0.25, 2.4), 0.0,
              rx=-0.3 * math.sin(ang), ry=0.3 * math.cos(ang))
    B.cyl('Gold', (1.3, 1.6, zf + 2.3), 0.35, 0.5, 3.4, 6, rx=-1.0)
    B.cyl('Gold', (1.3, 1.6, zf + 2.3), 0.55, 0.55, 0.6, 6, rx=-1.0)


def x_candle(a, col, s, ctx, P, rng):
    """Crooked roof, tall thin chimney on the slope."""
    W, D, h = s['W'], s['D'], s['h']
    stack(a, -6.0, -5.0, 2.8, 2.8, zat(P, -6.0) - 2.0, h + s['rise'] + 3.0, ry=0.02)


def x_fish(a, col, s, ctx, P, rng):
    """Cross-gable with loading doors and a hoist beam over the front slope, chimney on the ridge."""
    W, D, h = s['W'], s['D'], s['h']
    yf = D / 2 - 3.4
    zs = zat(P, yf)
    zw = zs + 3.0
    hw = 5.2
    a.box('Plaster', (-4.0, yf - 3.0, (zs - 2.0 + zw) / 2), (2 * hw, 6.0, zw - zs + 2.0), 0.0)
    F = Fr(a, (-4.0, yf, 0))
    for sx in (-1, 1):
        tb(F, sx * (hw - 0.45), (zs - 1.0 + zw) / 2, 0.9, zw - zs + 2.0, 0.6)
    tb(F, 0, zw - 0.5, 2 * hw - 1.2, 0.9, 0.6)
    Pc = profile(hw + 0.1, zw, 4.6, 1.0)
    gable_roof(Fr(a, (-4.0, 0, 0)), 'RoofRed', Pc, yf - 8.0, yf + 1.4)
    gable_wall(F, Pc, hw, zw, rng, False)
    F.box('Wood', (0, -0.1, zw - 0.0 - 0.9 + (zs - zw) / 2 + 1.6), (3.4, 0.5, 4.8), 0.0)
    tb(F, 0, zs + 0.9, 3.8, 0.35, 0.75)
    tb(F, 0, zs + 3.0 - 0.9, 0.35, 5.0, 0.75)
    # hoist beam on iron brackets above the loading door, rope and hook
    H = Fr(a, (-4.0, yf, zw + 4.5), PI / 2)
    H.box('Timber', (1.8, 0, 0), (4.0, 0.8, 0.8), 0.0)
    H.prism('Timber', [(0.0, -0.4), (2.2, -0.4), (0.0, -2.2)], -0.3, 0.3, 0.0)
    H.cyl('Iron', (3.2, 0, -0.9), 0.5, 0.5, 0.5, 6, rx=PI / 2)
    H.box('Iron', (3.2, 0, -2.4), (0.15, 0.15, 3.0), 0.0)
    H.box('Iron', (3.2, 0, -4.1), (0.5, 0.2, 0.5), 0.0, ry=0.8)
    stack(a, 7.5, 0.0, 3.8, 3.8, h + 5.5, h + s['rise'] + 3.8)


def x_cobbler(a, col, s, ctx, P, rng):
    """Narrow wall stack up the right side, small flower balcony on the second storey."""
    W, D, h = s['W'], s['D'], s['h']
    zt = h + s['rise'] + 3.8
    stack(a, W / 2 + 0.1, -6.0, 2.8, 4.4, G0 - 2.0, zt)
    a.box('Stone', (W / 2 + 0.1, -6.0, G0 - 2.0), (3.2, 5.2, 1.4), 0.0)
    col.box("Stack", (W / 2 + 0.1, -6.0, (zt + G0 - 2.0) / 2), (2.8, 4.4, zt - G0 + 2.0))
    F, uc, zw, ww = ctx['balcony']
    B = Fr(a, (uc, D / 2 + 1.0, 0))
    zf = zw - 0.3
    B.box('Wood', (0, 1.0, zf), (6.2, 2.2, 0.5), 0.0)
    B.prism('Timber', [(-0.3, zf - 2.8), (0.5, zf - 1.3), (2.0, zf - 0.25), (-0.3, zf - 0.25)], -2.6, -1.8, 0.0)
    B.prism('Timber', [(-0.3, zf - 2.8), (0.5, zf - 1.3), (2.0, zf - 0.25), (-0.3, zf - 0.25)], 1.8, 2.6, 0.0)
    B.box('Wood', (0, 2.0, zf + 1.0), (6.2, 0.4, 1.7), 0.0)
    B.box('Leaf', (0, 1.9, zf + 2.1), (5.6, 0.8, 0.9), 0.0)
    for k, x in enumerate((-2.0, 0.0, 2.1)):
        B.box('Petal', (x, 1.9, zf + 2.7), (0.7, 0.7, 0.6), 0.0, rz=k)
    for sx in (-1, 1):
        B.box('Wood', (sx * 3.0, 1.0, zf + 1.0), (0.4, 2.2, 1.7), 0.0)


# awning stripes: no two neighbours alike
AWNING = {'Bookbinder': ('ClothBlue', 'Canvas'), 'Tailor': ('Cloth', 'Canvas'), 'Bakery': ('Canvas', 'Wood'),
          'Mapmaker': ('ClothBlue', 'Gold'), 'Candlemaker': ('Cloth', 'Gold'), 'Fishmonger': ('ClothBlue', 'Canvas'),
          'Cobbler': ('Cloth', 'Canvas')}

HOUSES = [
    dict(name='Bookbinder', W=24, D=34, h=30, roof='Roof', dx=-6, icon='book', goods='books', seed=1, ridge='y',
         rise=11, breaks=[22.0], sign_u=-3.67, pat=['chev', 'diag'],
         win=[{'F': 'sLO', 'B': 'L-', 'L': '-L-', 'R': '-s-'}, {'F': 'fLf', 'B': 'L-', 'L': '-L', 'R': '-L'}],
         gw={'L': [4.0]}, extra=x_bookbinder),
    dict(name='Tailor', W=24, D=36, h=26, roof='RoofRed', dx=6, icon='scissors', goods='cloth', seed=2, ridge='x',
         rise=9.0, breaks=[], sign_u=3.67, pat=['diag'],
         win=[{'F': 'OLF', 'B': 's-', 'L': '-L-', 'R': 's-L'}], gw={'R': [-5.0]}, extra=x_tailor),
    dict(name='Bakery', W=28, D=34, h=22, roof='RoofRed', dx=-7, icon='bread', goods='bread', seed=3, ridge='y',
         rise=8.0, breaks=[], sign_u=-4.0, pat=['chev'],
         win=[{'F': 'sFL', 'B': 'L-', 'L': '-s-L', 'R': '-s-'}], gw={'L': [-3.0]}, extra=x_bakery),
    dict(name='Mapmaker', W=30, D=40, h=32, roof='Roof', dx=7.5, icon='compass', goods='maps', seed=4, ridge='y',
         rise=12.0, breaks=[23.0], sign_u=4.67, pat=['curve', 'diag'], j2=1.0,
         win=[{'F': '-fL', 'B': 'L-', 'L': 'sL', 'R': '-L'}, {'F': 'LLB', 'B': '-L', 'L': '-L', 'R': '-L'}],
         gw={'R': [2.0]}, extra=x_mapmaker),
    dict(name='Candlemaker', W=24, D=32, h=26, roof='RoofRed', dx=-6, icon='candle', goods='candles', seed=5, ridge='y',
         rise=10.0, breaks=[], sign_u=-3.67, pat=['curve'], tw=0.045, sag=0.7, off=0.5,
         win=[{'F': 'FsO', 'B': 'L-', 'L': '-L-', 'R': 'sL-'}], gw={'R': [3.0]}, extra=x_candle),
    dict(name='Fishmonger', W=26, D=34, h=24, roof='RoofRed', dx=6.5, icon='anchor', goods='fish', seed=6, ridge='x',
         rise=8.5, breaks=[], sign_u=3.7, pat=['chev'],
         win=[{'F': 'sLs', 'B': 'L-', 'L': 'sL', 'R': '-L-'}], gw={'L': [-2.0]}, extra=x_fish),
    dict(name='Cobbler', W=22, D=34, h=34, roof='Roof', dx=-5.5, icon='boot', goods='boots', seed=7, ridge='y',
         rise=11.5, breaks=[24.0], sign_u=0.0, pat=['chev', 'diag'], off=2.5,
         win=[{'F': 'sL', 'B': 'L-', 'L': '-s-', 'R': 'L-s'}, {'F': 'LB', 'B': 'L-', 'L': '-L', 'R': '-L'}],
         gw={'L': [3.0]}, extra=x_cobbler),
]


def build():
    vk.reset()
    objs, origins = [], {}
    for i, s in enumerate(HOUSES):
        name = s['name']
        if not vk.want(name):
            continue
        x = 80.0 * i
        a = vk.Asset(name, (x, 0, 0))
        house(a, vk.Col(name), s)
        objs += vk.finish(a, seed=20 + i)
        for o in objs:  # the chamfers are modelled; the Bevel modifier would triple the triangles
            if o.name.startswith(name + "_"):
                for m in [m for m in o.modifiers if m.type == 'BEVEL']:
                    o.modifiers.remove(m)
        origins[name] = x
        vk.shot(name, x, None)
    return objs, origins

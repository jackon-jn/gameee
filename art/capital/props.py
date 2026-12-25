"""Plaza and street set pieces of the Royal Capital: market stalls, carts, well, founder statue, planter, stage,
signpost, windmill (+ sails), crate and barrel sets, bunting. Each asset sits 40 studs apart, origin = base centre,
front = +Y. Triangle limits are met by dropping the Bevel modifier (slim) where the chamfer is not worth its cost."""
import math, random
import blender_village_kit as vk
import geo
from mathutils import Euler, Matrix, Vector

PI, C, S, RAD = math.pi, math.cos, math.sin, math.radians


# ------------------------------------------------------------------ small helpers
def bx(F, suf, c, size, rz=0.0, rx=0.0, ry=0.0):
    F.box(suf, c, size, 0.0, rz, rx, ry)


def beam(F, suf, p0, p1, w=0.5, t=None):
    """Box of cross-section w x t between two frame points."""
    p0, p1 = Vector(p0), Vector(p1)
    v = p1 - p0
    L = v.length
    v /= L
    F.box(suf, tuple((p0 + p1) / 2), (w, t or w, L), 0.0, rz=math.atan2(v.y, v.x), ry=math.acos(max(-1, min(1, v.z))))


def tube(F, suf, pts, rad, n=6, flat=1.0):
    """Round (or flattened) tube through points; rad = one radius or one per point. Closed ends."""
    pts = [Vector(p) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        nn = t.cross(ref).normalized()
        bb = t.cross(nn)
        r = rad[i] if isinstance(rad, (list, tuple)) else rad
        rings.append([p + r * (C(2 * PI * j / n) * nn + flat * S(2 * PI * j / n) * bb) for j in range(n)])
    F.loft(suf, rings)


def fruit(F, suf, c, r, sq=1.0, segs=6):
    """Small round thing (apple, pumpkin, cabbage, pot plant) with its base at c."""
    F.lathe(suf, c, [(0, 0), (r, .55 * r * sq), (r, 1.25 * r * sq), (0, 1.8 * r * sq)], segs)


def heap(F, suf, c, r, h, segs=6):
    F.lathe(suf, c, [(r, 0), (r, h * .35), (r * .65, h * .85), (0, h)], segs)


def scatter(F, suf, c, spread, n, r, rng, sq=1.0, segs=6, rmin=0.8):
    """n round things dropped on a heap at c (base level), kept apart by a simple retry."""
    pts = []
    for _ in range(n * 6):
        p = (rng.uniform(-1, 1) * spread[0], rng.uniform(-1, 1) * spread[1])
        if all(math.hypot(p[0] - q[0], p[1] - q[1]) > r * 1.5 for q in pts):
            pts.append(p)
        if len(pts) == n:
            break
    for p in pts:
        fruit(F, suf, (c[0] + p[0], c[1] + p[1], c[2] + rng.uniform(0, 0.25)), r * rng.uniform(rmin, 1.1), sq, segs)


def basket(F, c, r, h, suf='Wood'):
    F.cyl(suf, c, r * .8, r, h, 6)


def sack(F, c, r, h, suf='Canvas', segs=6):
    F.lathe(suf, c, [(0, 0), (r, h * .3), (r * .8, h * .75), (r * .4, h * .93), (0, h)], segs)


def jar(F, suf, c, r, h):
    F.lathe(suf, c, [(0, 0), (r, .08 * h), (r, h * .65), (r * .5, h * .9), (0, h)], 5)


def crate_open(F, c, size, rz=0.0):
    """Wooden crate with a timber belt; c = base centre."""
    G = F.sub(c, rz)
    w, d, h = size
    bx(G, 'Wood', (0, 0, h / 2), (w - .1, d - .1, h))
    bx(G, 'Timber', (0, 0, h * .42), (w + .1, d + .1, .45))


def slim(objs, limit):
    """Drops Bevel modifiers (largest mesh first) until the asset is within its triangle limit."""
    for o in sorted(objs, key=vk.etris, reverse=True):
        if sum(map(vk.etris, objs)) <= limit:
            break
        for m in [m for m in o.modifiers if m.type == 'BEVEL']:
            o.modifiers.remove(m)
    n = sum(map(vk.etris, objs))
    print(("PASS" if n <= limit else "FAIL"), f"limit {objs[0].name.rsplit('_', 1)[0]} tris {n}/{limit}")


# ------------------------------------------------------------------ canopy parts
def slab(F, suf, zfun, u0, u1, v0, v1, th=0.35, m=4):
    """Thick curved sheet: z(u) over u0..u1, extruded v0..v1."""
    us = [u0 + (u1 - u0) * k / m for k in range(m + 1)]
    F.prism(suf, [(u, zfun(u)) for u in us] + [(u, zfun(u) - th) for u in us[::-1]], v0, v1, 0.0)


def scallops(F, sufs, x0, x1, y, z, n, h, th=0.3):
    """Row of n scalloped valance tabs along x hanging from z, alternating materials."""
    wd = (x1 - x0) / n
    for i in range(n):
        a = x0 + i * wd
        b = a + wd
        pts = [(a, z), (b, z), (b - wd * .08, z - h * .6), (a + wd / 2, z - h), (a + wd * .08, z - h * .6)]
        F.prism(sufs[i % len(sufs)], pts, y - th / 2, y + th / 2, 0.0)


def stall_frame(F, col, w, d, zf, zb, shelves=(3.3, 5.9, 8.5), top=9.6, ctop=3.5):
    """Posts, eave beams, braces, counter, plank back wall with shelves; collision for counter and back."""
    px, py = w / 2 - 0.6, d / 2 - 0.7
    for sx in (-1, 1):
        for sy in (-1, 1):
            h = zf if sy > 0 else zb
            bx(F, 'Timber', (sx * px, sy * py, h / 2), (0.9, 0.9, h))
        beam(F, 'Timber', (sx * px, py, zf - .4), (sx * px, -py, zb - .4), .7, .8)
        for k in (1,):  # front corner braces up to the eave beam
            yy = k * py
            hz = zf if k > 0 else zb
            beam(F, 'Timber', (sx * px, yy, hz - 3.2), (sx * (px - 2.6), yy, hz - .5), .45, .45)
    for sy, z in ((1, zf), (-1, zb)):
        bx(F, 'Timber', (0, sy * py, z - .4), (w - .3, .7, .8))
    cy = d / 2 - 2.9
    bx(F, 'Wood', (0, cy, (ctop - .5) / 2), (w - .8, 2.9, ctop - .5))
    bx(F, 'Timber', (0, cy, ctop - .25), (w - .2, 3.3, .5))
    by = -d / 2 + .9
    bx(F, 'Wood', (0, by - .55, top / 2), (w - 1.4, .5, top))
    for z in shelves:
        bx(F, 'Timber', (0, by + .35, z - .2), (w - 1.6, 1.8, .4))
    col.box("Counter", (0, cy, ctop / 2), (w - .2, 3.3, ctop))
    col.box("Back", (0, by, top / 2), (w - 1.4, 1.8, top))
    return px, py, cy, by


def stall_fruit(F, col):
    w, d, zE, zR = 18, 10, 8.6, 12.4
    rng = random.Random(3)
    stall_frame(F, col, w, d, zE, zE)
    # gable canopy: ridge along x, Cloth / Canvas stripes front to back, sagging slopes
    G = F.sub((0, 0, 0), PI / 2)
    zfun = lambda u: zE + (zR - zE) * (1 - abs(u) / (d / 2)) - 0.45 * S(PI * abs(u) / (d / 2))
    n = 6
    for i in range(n):
        v0 = -w / 2 + w * i / n
        slab(G, 'Cloth' if i % 2 == 0 else 'Canvas', zfun, -d / 2, d / 2, v0, v0 + w / n, 0.35, 4)
    scallops(F, ('Cloth', 'Canvas'), -w / 2, w / 2, d / 2 - .05, zE, 6, 1.5)
    bx(F, 'Timber', (0, 0, zR - .75), (w - .4, .6, .6))  # ridge pole on king posts
    for sx in (-1, 1):
        bx(F, 'Timber', (sx * (w / 2 - .6), 0, (zE + zR) / 2 - .5), (.5, .5, zR - zE - .2))
    # counter: apple crate, pumpkin basket, cabbage crate
    z0 = 3.5
    for x in (-6.0, 0.0, 6.0):  # front planks on the counter
        bx(F, 'Timber', (x, d / 2 - .85, 1.9), (.45, .3, 3.0))
    crate_open(F, (-5.3, 3.0, z0), (5, 2.8, 1.5), 0.04)
    heap(F, 'Cloth', (-5.3, 3.0, z0 + 1.0), 2.2, 1.0)
    scatter(F, 'Cloth', (-5.3, 3.0, z0 + 1.6), (1.4, .7), 4, .65, rng)
    basket(F, (-.4, 3.0, z0), 2.3, 1.4)
    for p, r in (((-.9, 2.6), 1.25), ((.7, 3.4), 1.1), ((.3, 2.5), .9)):
        fruit(F, 'RoofRed', (-.4 + p[0], p[1], z0 + 1.0), r, .72, 6)
    crate_open(F, (5.2, 3.0, z0), (4.8, 3.0, 1.2), -0.05)
    for p, r in (((-1.2, -.3), 1.2), ((1.0, .5), 1.1), ((.2, -.9), 1.0)):
        fruit(F, 'Leaf', (5.2 + p[0], 3.0 + p[1], z0 + .9), r, .85, 6)
    # back shelves
    for i, x in enumerate((-6.3, 2.4)):
        crate_open(F, (x, -3.6, 3.3), (3.4, 1.7, 1.0))
        heap(F, ('Cloth', 'Leaf')[i], (x, -3.6, 3.9), 1.5, .8)
    for x, suf in ((-1.5, 'Cloth'), (6.2, 'RoofRed')):
        basket(F, (x, -3.6, 3.3), 1.3, .9)
        scatter(F, suf, (x, -3.6, 4.1), (.5, .4), 2, .55, rng)
    for x, suf in ((-5.5, 'Leaf'), (-.5, 'Cloth'), (4.5, 'RoofRed')):
        basket(F, (x, -3.6, 5.9), 1.3, .9)
        scatter(F, suf, (x, -3.6, 6.7), (.5, .4), 2, .55, rng)
    fruit(F, "RoofRed", (-6.0, -3.7, 8.5), 1.0, .75, 6)
    # floor: stacked crates and sacks at the sides
    crate_open(F, (-7.6, -1.2, 0), (2.6, 3.4, 2.0), 0.05)
    heap(F, 'Cloth', (-7.6, -1.2, 1.6), 1.3, .8)
    sack(F, (7.4, 0.0, 0), 1.25, 2.6)
    sack(F, (7.7, -2.0, 0), 1.0, 2.1, 'Canvas')


def slope_canopy(F, suf, w, d, zf, zb, sag=0.45):
    """Single-slope canopy from front eave zf to back eave zb, sagging in the middle."""
    G = F.sub((0, 0, 0), PI / 2)
    slab(G, suf, lambda u: zf + (zb - zf) * (d / 2 - u) / d - sag * S(PI * (d / 2 - u) / d), -d / 2, d / 2,
            -w / 2, w / 2,
         0.35, 4)


def roll(F, suf, c, r, L, axis='x'):
    """Cloth roll lying along x (c = its centre) or standing (axis 'z', c = base centre)."""
    if axis == 'x':
        F.cyl(suf, (c[0] - L / 2, c[1], c[2]), r, r, L, 6, ry=PI / 2)
    else:
        F.cyl(suf, c, r, r, L, 6)


def folded(F, c, w, d, sufs):
    """Stack of folded cloth layers, c = base centre."""
    for i, s in enumerate(sufs):
        bx(F, s, (c[0] + .08 * (i % 2), c[1], c[2] + .25 + .5 * i), (w - .15 * i, d, .5))


def stall_cloth(F, col):
    w, d, zf, zb = 16, 12, 9.6, 13.0
    px, py, cy, by = stall_frame(F, col, w, d, zf, zb, top=9.8)
    slope_canopy(F, 'ClothBlue', w, d, zf, zb)
    scallops(F, ('ClothBlue', 'Canvas'), -w / 2, w / 2, d / 2 - .05, zf, 8, 1.5)
    # pennant on the back right post
    bx(F, 'Timber', (px, -py, zb + 1.0), (.3, .3, 2.2))
    F.prism('Cloth', [(px, 14.8), (px + 2.6, 14.3), (px, 13.4)], -py - .1, -py + .1, 0.0)
    # one hanging cloth at the left front, from the eave beam
    pts = [(-7.4, 9.0), (-3.6, 9.0), (-3.6, 5.2), (-4.4, 4.4), (-5.4, 5.0), (-6.4, 4.2), (-7.4, 5.0)]
    F.prism('Cloth', pts, d / 2 - 1.5, d / 2 - 1.2, 0.0)
    bx(F, 'Timber', (-5.5, d / 2 - 1.35, 9.1), (4.4, .4, .4))
    # counter: rolls lying in a pyramid, folded stacks at the ends
    z0 = 3.5
    roll(F, 'Cloth', (-1.0, 3.0, z0 + .8), .8, 5.2)
    roll(F, 'Canvas', (-1.0, 4.4, z0 + .8), .8, 5.2)
    roll(F, 'ClothBlue', (0.4, 3.7, z0 + 2.2), .8, 5.2)
    folded(F, (-6.2, 3.2, z0), 3.0, 2.2, ('Cloth', 'Canvas', 'ClothBlue', 'Cloth'))
    folded(F, (5.9, 3.2, z0), 3.2, 2.4, ('Canvas', 'ClothBlue', 'Cloth'))
    # standing rolls and a leaning one on the floor
    for x, y, r, h, s in ((-6.6, -1.5, .9, 4.6, 'ClothBlue'), (-5.0, -.8, .8, 3.8, 'Cloth'), (6.8, -.8, 1.0,
            5.0, 'Canvas')):
        roll(F, s, (x, y, 0), r, h, 'z')
    F.cyl('Cloth', (6.6, -3.2, 0), .8, .8, 4.4, 6, ry=.25)
    # back shelves: folded stacks
    for z, row in ((3.3, ('Cloth', 'ClothBlue', 'Canvas')), (5.9, ('ClothBlue', 'Canvas', 'Cloth')), (8.5,
            ('Canvas', 'Cloth'))):
        for k, s in enumerate(row):
            x = -4.8 + k * 4.4 + (2.2 if len(row) == 2 else 0)
            folded(F, (x, -d / 2 + 1.3, z), 3.2, 1.5, (s, 'Canvas' if s != 'Canvas' else 'ClothBlue', s))


def stall_bread(F, col):
    w, d, zE = 16, 10, 8.3
    rng = random.Random(5)
    stall_frame(F, col, w, d, zE, zE, top=9.6)
    geo.hip_roof(F.a, 'Canvas', F.p((0, 0, zE - .2)), w - .6, d - .6, 3.4, 0.3, 0.35)
    scallops(F, ('Cloth', 'Canvas'), -w / 2, w / 2, d / 2 - .05, zE - .1, 8, 1.4)
    # oven at the back right: stone body, dome, glowing mouth, chimney
    ox, oy = 4.8, -2.7
    bx(F, 'Stone', (ox, oy, 1.7), (5.2, 3.8, 3.4))
    F.lathe('Stone', (ox, oy, 3.0), [(0, 0), (2.6, 0), (2.5, 1.2), (1.8, 2.5), (.9, 3.2), (0, 3.4)], 8)
    bx(F, 'Timber', (ox, oy + 1.95, 2.0), (2.2, .3, 2.0))
    bx(F, 'Glow', (ox, oy + 2.05, 1.8), (1.4, .2, 1.3))
    bx(F, 'Stone', (ox + 1.3, oy - .9, 7.0), (1.2, 1.2, 4.6))
    col.box("Oven", (ox, oy, 3.0), (5.2, 3.8, 6.0))
    # peel against the oven
    beam(F, 'Wood', (ox - 3.4, oy + 1.0, .2), (ox - 2.6, oy + .6, 6.4), .35, .15)
    bx(F, 'Wood', (ox - 2.6, oy + .6, 6.7), (1.5, 1.4, .15), rx=-.12)
    # counter: baguette basket, loaves on a tray, round loaves in a basket
    z0 = 3.5
    basket(F, (-5.6, 3.0, z0), 1.5, 1.6)
    for i in range(5):
        a = i * 2 * PI / 5
        F.cyl('Hay', (-5.6 + .7 * C(a), 3.0 + .7 * S(a), z0 + 1.0), .27, .22, 3.4, 5,
                rx=-.22 * S(a) * 0 + .18 * C(a), ry=.18 * S(a))
    bx(F, 'Wood', (-.4, 3.0, z0 + .15), (5.2, 2.6, .3))
    for i in range(4):
        F.cyl('Hay', (-2.2 + i * 1.3, 2.0, z0 + .75), .62, .5, 2.0, 6, rx=-PI / 2 + .1 * (i % 2))
    for i in range(3):
        fruit(F, 'Hay', (-1.7 + i * 1.7, 4.0, z0 + .3), .75, .6, 6)
    basket(F, (4.6, 3.2, z0), 2.1, 1.2)
    for p, r in (((-.8, -.3), 1.0), ((.8, .1), .95), ((0, 1.0), .85)):
        fruit(F, 'Hay', (4.6 + p[0], 3.2 + p[1], z0 + 1.0), r, .65, 6)
    fruit(F, 'Hay', (7.3, 3.0, z0), .8, .6, 6)
    # back shelves (left of the oven): loaves in rows, sacks of flour on the floor
    for z, n in ((3.3, 3), (5.9, 3), (8.5, 2)):
        for k in range(n):
            x = -6.6 + k * 2.4
            F.cyl('Hay', (x, -3.7, z + .6), .6, .5, 2.0, 6, rx=-PI / 2)
            fruit(F, 'Hay', (x + 1.0, -3.7 + .2 * k, z), .65, .6, 6)
    sack(F, (-7.0, -.8, 0), 1.3, 2.8)
    sack(F, (-5.2, -1.6, 0), 1.0, 2.2)
    crate_open(F, (-7.1, 1.2, 0), (2.2, 2.2, 1.8), .2)


def stall_flower(F, col):
    w, d, zE = 14, 14, 9.3
    rng = random.Random(7)
    # four posts inside the round canopy, beam ring, counter along the front, stepped shelves at the back
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(F, 'Timber', (sx * 4.6, sy * 4.6, zE / 2), (.9, .9, zE))
            beam(F, 'Timber', (sx * 4.6, sy * 4.6, zE - 3.0), (sx * 2.2, sy * 4.6, zE - .4), .45)
    for sy in (-1, 1):
        bx(F, 'Timber', (0, sy * 4.6, zE - .4), (9.6, .7, .8))
        bx(F, 'Timber', (sy * 4.6, 0, zE - .4), (.7, 9.6, .8))
    cy = 4.2
    bx(F, 'Wood', (0, cy, 1.5), (w - .8, 2.8, 3.0))
    bx(F, 'Timber', (0, cy, 3.25), (w - .2, 3.2, .5))
    col.box("Counter", (0, cy, 1.75), (w - .2, 3.2, 3.5))
    col.box("Shelves", (0, -3.6, 3.0), (11.6, 5.2, 6.0))
    zt = 13.6
    prof = [(0, zt), (2.4, zt - .8), (4.8, zt - 2.1), (7.0, zt - 3.5), (7.0, zt - 3.9), (4.8, zt - 2.5), (2.4,
            zt - 1.2), (0, zt - .4)]
    F.lathe('ClothBlue', (0, 0, 0), prof, 12)
    for i in range(12):
        a = 2 * PI * (i + .5) / 12
        G = F.sub((6.95 * C(a), 6.95 * S(a), zt - 3.8), a + PI / 2)
        wd = 2 * 7.0 * S(PI / 12)
        G.prism('Canvas' if i % 2 else 'Cloth', [(-wd / 2, 0), (wd / 2, 0), (0, -1.5)], -.15, .15, 0.0)
    # stepped shelves: three tiers, each with potted flowers
    for y, z in ((-.8, 2.2), (-3.0, 4.2), (-5.2, 6.2)):
        bx(F, 'Wood', (0, y, z / 2 - .1), (11.0, 2.0, z - .2))
    for y, z, xs in ((-.8, 2.2, (-4.2, 0.2, 4.4)), (-3.0, 4.2, (-3.0, 1.8, 5.0)), (-5.2, 6.2, (-4.6, -.2, 3.8))):
        for i, x in enumerate(xs):
            F.cyl('RoofRed', (x, y, z), .7 + .1 * (i % 2), .9, 1.2, 5)
            heap(F, 'Leaf', (x, y, z + 1.1), .9, .8, 5)
            fruit(F, 'Petal' if (i + int(z)) % 2 else 'Cloth', (x + rng.uniform(-.2, .2), y, z + 1.6), .55, .6, 5)
    # counter: buckets of cut flowers and a basket
    for x, r in ((-4.0, 1.5), (0.6, 1.3)):
        F.cyl('Wood', (x, cy + .2, 3.5), r * .8, r, 1.6, 6)
        heap(F, 'Leaf', (x, cy + .2, 5.0), r * .85, .9, 6)
        for j in range(2):
            fruit(F, 'Petal', (x + (j - .5) * 1.0, cy + .2 + (j % 2) * .4, 5.6), .5, .6, 5)
    basket(F, (5.0, cy, 3.5), 1.1, 1.2)
    heap(F, 'Petal', (5.0, cy, 4.7), 1.1, .7, 5)
    # floor: a big pot with a shrub at the side
    fruit(F, 'RoofRed', (-6.0, 1.0, 0), 1.2, .9, 6)
    heap(F, 'Leaf', (-6.0, 1.0, 2.0), 1.1, 1.2, 6)


def stall_spice(F, col):
    w, d, zf, zb = 18, 10, 11.4, 8.6
    px, py, cy, by = stall_frame(F, col, w, d, zf, zb, shelves=(3.3, 5.9, 8.5), top=9.8)
    slope_canopy(F, 'Cloth', w, d, zf, zb, 0.5)
    scallops(F, ('Cloth', 'Canvas'), -w / 2, w / 2, d / 2 - .05, zf, 8, 1.5)
    # hanging herbs on strings under the front eave beam
    for x, L, s in ((-6.0, 2.2, 'Leaf'), (-2.2, 3.0, 'Hay'), (2.4, 2.6, 'Leaf'), (6.2, 3.2, 'RoofRed')):
        bx(F, 'Iron', (x, d / 2 - 1.2, zf - .8 - L * .3), (.12, .12, L * .6))
        F.lathe(s, (x, d / 2 - 1.2, zf - .8 - L), [(0, 0), (.6, .5), (.8, 1.6), (.2, L * .5)], 5)
    z0 = 3.5
    # counter: open sacks with spices, scales in the middle, a few jars
    for x, s, r, h in ((-6.2, 'RoofRed', 1.5, 2.3), (6.4, 'Hay', 1.3, 1.9)):
        sack(F, (x, 3.2, z0), r, h)
        heap(F, s, (x, 3.2, z0 + h * .85), r * .7, .7, 6)
    bx(F, 'Timber', (.8, 3.4, z0 + .25), (2.2, 1.8, .5))
    bx(F, 'Iron', (.8, 3.4, z0 + 1.8), (.22, .22, 2.6))
    bx(F, 'Iron', (.8, 3.4, z0 + 3.0), (4.0, .2, .2))
    for dx in (-1.8, 1.8):
        F.cyl('Iron', (.8 + dx, 3.4, z0 + 1.2), .9, .6, .3, 6)
        bx(F, 'Iron', (.8 + dx, 3.4, z0 + 2.2), (.08, .08, 1.7))
    heap(F, 'Rock', (-1.0, 3.4, z0 + 1.5), .5, .3, 5)
    jar(F, 'Rock', (-3.2, 4.0, z0), .8, 1.8)
    jar(F, 'Cloth', (-4.3, 3.0, z0), .6, 1.2)
    jar(F, 'Hay', (4.0, 4.3, z0), .7, 1.5)
    # back shelves: jars of different sizes and colours
    for z, row in ((3.3, 'RoofRed Hay Rock Cloth'), (5.9, 'Hay Rock RoofRed'), (8.5, 'Rock RoofRed Hay Cloth')):
        for k, s in enumerate(row.split()):
            jar(F, s, (-6.0 + k * 3.4 + (z == 5.9) * 1.4, -3.7, z), .6 + .25 * ((k + int(z)) % 3),
                    1.2 + .5 * ((k * 2 + int(z)) % 3))
    sack(F, (-7.6, -.5, 0), 1.4, 3.0)
    sack(F, (-6.0, -1.4, 0), 1.1, 2.3, 'Canvas')
    F.cyl('Wood', (7.2, 1.0, 0), 1.2, 1.4, 2.2, 6)


def stall_book(F, col):
    w, d, zE = 16, 12, 9.0
    rng = random.Random(11)
    stall_frame(F, col, w, d, zE, zE, top=9.8)
    geo.hip_roof(F.a, 'Cloth', F.p((0, 0, zE - .2)), w - .6, d - .6, 3.6, 0.3, 0.35)
    scallops(F, ('Cloth', 'Canvas'), -w / 2, w / 2, d / 2 - .05, zE - .1, 8, 1.4)
    z0 = 3.5
    book_cols = ('Cloth', 'ClothBlue', 'Wood', 'Canvas', 'Gold')

    def pile(x, y, hs, rz0):
        z = z0
        for i, h in enumerate(hs):
            bx(F, book_cols[(i + int(x)) % 5], (x + .12 * i * (-1) ** i, y, z + h / 2), (2.8 - .3 * i,
                    2.0 - .2 * i, h), rz=rz0 + .12 * i)
            z += h

    pile(-5.8, 3.2, (.6, .5, .7, .4), .15)
    pile(-1.2, 3.6, (.8, .6, .5), -.2)
    pile(5.8, 3.0, (.5, .7, .6, .5, .4), .3)
    # open book on a lectern (centre front)
    bx(F, 'Wood', (2.2, 3.0, z0 + .9), (.7, .7, 1.8))
    bx(F, 'Wood', (2.2, 3.0, z0 + 2.0), (3.0, 2.2, .3), rx=-.45)
    for s in (-1, 1):
        bx(F, 'Cloth', (2.2 + s * 1.05, 3.0, z0 + 2.2), (1.9, 1.7, .2), ry=s * .12, rx=-.45)
        bx(F, 'Paper', (2.2 + s * 1.0, 3.0, z0 + 2.4), (1.7, 1.5, .2), ry=s * .12, rx=-.45)
    # scrolls in a box and a stack of rolled maps
    crate_open(F, (-3.4, 3.2, z0), (2.4, 2.4, 1.1))
    for i in range(3):
        F.cyl('Paper', (-3.4 + (i - 1) * .8, 2.4, z0 + 1.3), .38, .38, 1.6, 5, rx=-PI / 2 + .1 * i)
    F.cyl('Paper', (1.0, 4.4, z0 + .4), .45, .45, 2.4, 5, ry=PI / 2)
    # back shelves: rows of upright and leaning books
    for z, n in ((3.3, 7), (5.9, 6), (8.5, 5)):
        x = -6.4 + (z > 8) * 1.4
        for k in range(n):
            h = 1.5 + .5 * ((k * 3 + int(z)) % 3)
            if z == 5.9 and k == n - 1:
                bx(F, book_cols[k % 5], (x + .5, -d / 2 + 1.3, z + h / 2), (.8, 1.0, h), ry=-.3)
                break
            wd = .6 + .25 * ((k + int(z)) % 3)
            bx(F, book_cols[(k + int(z)) % 5], (x + wd / 2, -d / 2 + 1.3, z + h / 2), (wd, 1.1, h))
            x += wd + .08
    for sx in (-1, 1):  # stacks on the floor at the sides
        for i in range(4):
            bx(F, book_cols[(i + 1 + sx) % 5], (sx * 7.0 + .1 * i, -1.2 + sx * .6, .3 + .55 * i),
                    (2.8 - .2 * i, 2.0, .5), rz=.2 * i * sx)
    crate_open(F, (-6.8, 1.0, 0), (2.2, 2.2, 1.6))
    bx(F, 'Cloth', (-6.8, 1.0, 1.85), (1.8, 1.4, .3))


def fish(F, suf, c, L=3.0, rz=0.0, th=0.5):
    """Flat fish lying on its belly at c (base), head along local +x."""
    pts = [(1.0, 0), (.4, .3), (-.5, .25), (-1.0, .4), (-1.0, -.4), (-.5, -.25), (.4, -.3)]
    G = F.sub(c, rz)
    G.loft(suf, [[(u * L / 2, v * L / 2, th) for u, v in pts], [(u * L / 2, v * L / 2, 0) for u, v in pts]])


def barrel(F, c, r, h):
    F.lathe('Wood', c, [(r * .8, 0), (r, h * .5), (r * .8, h), (0, h)], 8)
    rr = r + .08
    F.lathe('Iron', (c[0], c[1], c[2] + h * .5 - .15), [(rr, 0), (rr, .3)], 8)


def stall_fish(F, col):
    w, d, zE = 18, 10, 8.3
    px, py, cy, by = stall_frame(F, col, w, d, zE, zE, top=9.8)
    # barrel-vault canopy (round front): ClothBlue and Canvas bands, half-ellipse across the depth
    G = F.sub((0, 0, 0), PI / 2)
    zfun = lambda u: zE + 3.9 * math.sqrt(max(0.0, 1 - (u / (d / 2)) ** 2)) - 0.1
    n = 4
    for i in range(n):
        slab(G, 'ClothBlue' if i % 2 == 0 else 'Canvas', zfun, -d / 2, d / 2, -w / 2 + w * i / n,
                -w / 2 + w * (i + 1) / n, .35, 6)
    scallops(F, ('ClothBlue', 'Canvas'), -w / 2, w / 2, d / 2 - .05, zE - .1, 8, 1.4)
    z0 = 3.5
    # counter: three ice crates with fish
    for x, s, ang in ((-5.6, 'ClothBlue', .3), (-.3, 'Iron', -.25), (5.0, 'Cloth', .15)):
        crate_open(F, (x, 3.2, z0), (4.6, 3.0, 1.2), ang * .2)
        bx(F, 'Paper', (x, 3.2, z0 + 1.25), (4.2, 2.6, .3))
        for k in range(2):
            fish(F, s if k == 0 else ('Iron', 'Cloth', 'ClothBlue')[int(x) % 3], (x - 1.0 + k * 1.9,
                    2.8 + k * .9, z0 + 1.4),
                 2.8 - .4 * k, ang + k * .5 - .3)
    # hanging fish from a rail
    bx(F, 'Timber', (0, 1.0, zE - .9), (w - 1.6, .35, .35))
    for x, L, s in ((-6.8, 3.0, 'Iron'), (-2.0, 3.8, 'ClothBlue'), (3.0, 2.6, 'Cloth'), (7.0, 3.2, 'Iron')):
        bx(F, 'Iron', (x, 1.0, zE - 1.1 - .4), (.1, .1, .8))
        F.prism(s, [(x, zE - 1.4), (x + .45, zE - 1.4 - L * .3), (x + .5, zE - 1.4 - L * .8), (x, zE - 1.4 - L),
                    (x - .5, zE - 1.4 - L * .8), (x - .45, zE - 1.4 - L * .3)], .8, 1.2, 0.0)
    # barrel and crates on the floor, sack of salt
    barrel(F, (7.3, -1.2, 0), 1.5, 3.2)
    barrel(F, (7.2, 1.4, 0), 1.2, 2.4)
    crate_open(F, (-7.2, -.8, 0), (2.8, 3.2, 1.8), .1)
    bx(F, 'Paper', (-7.2, -.8, 1.9), (2.4, 2.8, .25))
    fish(F, 'ClothBlue', (-7.2, -.8, 2.0), 2.4, .5)
    sack(F, (-5.4, -2.2, 0), 1.1, 2.2)
    for z, n in ((3.3, 3), (5.9, 2)):
        for k in range(n):
            x = -5.0 + k * 5.0 + (2.0 if n == 2 else 0)
            crate_open(F, (x, -3.6, z), (3.2, 1.7, .9))
            fish(F, ('Iron', 'ClothBlue', 'Cloth')[(k + int(z)) % 3], (x, -3.6, z + .9), 2.6, .1 * k)


# ------------------------------------------------------------------ carts (x = along the cart)
def wheel(F, c, R, w=.8, spokes=4):
    """Spoked wheel in the x-z plane at c, hub axle along y."""
    rings = []
    for i in range(10):
        a = 2 * PI * i / 10
        rings.append([(c[0] + (R + dr) * C(a), c[1] + dy, c[2] + (R + dr) * S(a)) for dr, dy in
                      ((-.3, -w / 2), (.3, -w / 2), (.3, w / 2), (-.3, w / 2))])
    F.loft('Wood', rings, cyc_r=True)
    for k in range(spokes):
        F.box('Wood', c, (.45, .4, 2 * R - .5), 0.0, ry=PI * k / spokes)
    F.cyl('Iron', (c[0], c[1] - w * .8, c[2]), .85, .85, w * 1.6, 6, rx=-PI / 2)


def chassis(F, col, x0, x1, hw, zb, wx, R, shaft=True, wx2=None, R2=None):
    """Floor, runners, axle, two wheels (+ two more at wx2), shafts down to the ground, chocks, collision."""
    bx(F, 'Wood', ((x0 + x1) / 2, 0, zb - .25), (x1 - x0, 2 * hw, .5))
    for sy in (-1, 1):
        bx(F, 'Timber', ((x0 + x1) / 2, sy * (hw - .5), zb - .9), (x1 - x0 - .6, .6, .8))
        for x, r in ((wx, R), (wx2, R2)):
            if x is not None:
                wheel(F, (x, sy * (hw + .5), r), r)
    for x, r in ((wx, R), (wx2, R2)):
        if x is not None:
            bx(F, 'Timber', (x, 0, r), (.6, 2 * hw + 1.4, .6))
    if shaft:
        for sy in (-1, 1):
            beam(F, 'Timber', (x1 - 2.5, sy * (hw - .9), zb - .6), (x1 + 4.4, sy * (hw - .9), .6), .55, .5)
        bx(F, 'Timber', (x1 + 3.6, 0, .9), (.5, 2 * hw - 1.6, .5))
    for sy in (-1, 1):  # chocks in front of the wheel
        F.prism('Wood', [(wx - R - .1, 0), (wx - R - 2.0, 0), (wx - R - .1, 1.3)], sy * (hw + .5) - .5,
                sy * (hw + .5) + .5, 0.0)
    col.box("Body", ((x0 + x1) / 2, 0, zb / 2 + 1.5), (x1 - x0, 2 * hw + 1.4, zb + 3.0))


def straw(F, p, tip, r):
    """One straw blade from p to its point at tip."""
    tube(F, 'Hay', [p, tip], [r, 0], 3)


def cart_hay(F, col):
    chassis(F, col, -7.6, 3.6, 2.8, 3.4, -2.2, 3.5)
    for sx in (-7.6, 3.6):  # low end boards and side rails of the bed
        bx(F, 'Wood', (sx, 0, 4.2), (.5, 5.6, 1.5))
    for sy in (-1, 1):
        bx(F, 'Wood', (-2.0, sy * 2.8, 4.2), (11.2, .5, 1.5))
        for x in (-7.2, -2.0, 3.2):
            bx(F, 'Timber', (x, sy * 2.8, 4.6), (.6, .7, 2.3))
    # one soft heap that hangs over the rails, lower at the front end, with straw sticking out all over
    rng, rings = random.Random(5), []
    lump = lambda a, k: .06 * S(3 * a + 1.7 * k) + .05 * S(5 * a - 1.1 * k) + rng.uniform(-.05, .05)
    for k, (z, s, dx) in enumerate(((3.6, .84, 0), (4.8, .9, 0), (5.1, 1.08, 0), (5.7, 1.1, 0), (6.5, 1.0, -.1),
                                    (7.3, .82, -.4), (8.1, .6, -.8), (8.7, .36, -1.1), (9.0, .1, -1.2))):
        rings.append([])
        for j in range(20):
            a = 2 * PI * j / 20
            q = (abs(C(a)) ** 3 + abs(S(a)) ** 3) ** (-1 / 3) * s  # rounded rectangle
            if k > 1:
                q *= 1 + lump(a, k)
            dz = .3 * S(2 * a + k) + rng.uniform(-.12, .12) if 1 < k < 8 else 0
            rings[-1].append(Vector((-2.0 + dx + 5.5 * q * C(a), 3.0 * q * S(a), z + dz)))
    F.loft('Hay', rings)
    for i in range(72):
        k, j = 2 + i % 6, rng.randrange(20)
        p, low = rings[k][j], rings[k - 1][j] if k > 2 else rings[k][j] - Vector((0, 0, 1))
        out = Vector((p.x + 2.0, 2 * p.y, .8 * k)).normalized()
        side = Vector((-out.y, out.x, 0)) * rng.uniform(-.7, .7)
        straw(F, p - .15 * out, p + rng.uniform(.8, 1.4) * ((low - p).normalized() + side) + rng.uniform(.25, .6) * out,
              rng.uniform(.1, .17))
    # pitchfork stuck in the heap
    beam(F, 'Wood', (.6, .6, 8.6), (1.6, .2, 12.2), .35, .35)
    for dx in (-.55, 0, .55):
        beam(F, 'Iron', (.6 + dx, .6, 8.6), (.2 + dx, .7, 6.9), .15, .15)
    bx(F, 'Iron', (.6, .6, 8.6), (1.3, .2, .2))


def lying_barrel(F, c, r, L):
    """Barrel with its axis along x, bulging in the middle, with two iron hoops."""
    prof = [(-.5, .78), (-.3, .95), (0, 1.0), (.3, .95), (.5, .78)]
    rings = [[(c[0] + L * t, c[1] + r * k * C(2 * PI * j / 8), c[2] + r * k * S(2 * PI * j / 8)) for j in range(8)]
             for t, k in prof]
    F.loft('Wood', rings)
    for t in (-.3, .3):
        k = 1.0 * .95 + .04
        F.loft('Iron', [[(c[0] + L * t + dx, c[1] + r * k * C(2 * PI * j / 8),
                c[2] + r * k * S(2 * PI * j / 8)) for j in range(8)]
                        for dx in (-.25, .25)])


def lantern_small(F, c, h=1.3):
    bx(F, 'Iron', (c[0], c[1], c[2] + .3), (.1, .1, .6))
    F.cyl('Iron', (c[0], c[1], c[2] - .1), .5, .15, .35, 4)
    bx(F, 'Glow', (c[0], c[1], c[2] - .1 - h / 2 + .1), (.7, .7, h - .2))
    bx(F, 'Iron', (c[0], c[1], c[2] - h - .05), (.9, .9, .2))


def cart_wine(F, col):
    chassis(F, col, -7.6, 3.8, 2.8, 3.4, -1.0, 3.6)
    for sy in (-1, 1):
        bx(F, 'Wood', (-1.9, sy * 2.8, 3.9), (11.4, .5, 1.0))
    bx(F, 'Wood', (-7.6, 0, 4.2), (.5, 5.6, 1.6))
    bx(F, 'Wood', (3.8, 0, 4.2), (.5, 5.6, 1.6))
    for x in (-5.0, 1.2):  # cradles: two chocks under each bottom barrel, one across
        for sy in (-1, 1):
            bx(F, 'Timber', (x, sy * 1.45, 3.6 + .8), (.9, 2.2, .7), ry=0.0)
        bx(F, 'Timber', (x, 0, 3.6 + 2.4), (.7, 3.2, .5))
        bx(F, "Timber", (x, 2.5, 3.6 + 1.4), (.6, .6, 2.5))
        bx(F, 'Timber', (x, -2.5, 3.6 + 1.4), (.6, .6, 2.5))
    lying_barrel(F, (-2.0, -1.5, 5.2), 1.55, 7.6)
    lying_barrel(F, (-1.8, 1.5, 5.2), 1.5, 7.2)
    lying_barrel(F, (-2.0, 0, 7.7), 1.45, 7.0)
    # driver bench at the front and a lantern post
    bx(F, 'Wood', (2.4, 0, 4.9), (2.0, 4.6, .4))
    bx(F, 'Wood', (3.3, 0, 6.2), (.4, 4.6, 2.6))
    bx(F, 'Timber', (-7.0, 2.4, 8.0), (.5, .5, 8.8))
    bx(F, 'Iron', (-6.3, 2.4, 8.95), (1.3, .2, .2))
    lantern_small(F, (-5.8, 2.4, 8.4))
    bx(F, 'Iron', (-7.0, 1.7, 12.05), (.2, 1.6, .2))
    lantern_small(F, (-7.0, 1.1, 11.5))
    # spare small cask and a mallet on the floor
    barrel(F, (1.6, -1.3, 4.0), .9, 1.6)


def cart_potion(F, col):
    chassis(F, col, -6.0, 4.0, 3.0, 3.3, -1.0, 3.4)
    px, py = 4.1, 2.7
    for sx in (-1, 1):  # four posts and the curved roof (ridge along x)
        for sy in (-1, 1):
            bx(F, 'Timber', (-1.0 + sx * 4.9, sy * py, 3.3 + 3.2), (.7, .7, 6.4))
        beam(F, 'Timber', (-1.0 + sx * 4.9, -py, 9.3), (-1.0 + sx * 4.9, py, 9.3), .6, .6)
    G = F.sub((-1.0, 0, 0), PI / 2)
    slab(G, 'Roof', lambda u: 9.0 + 2.5 * math.sqrt(max(0.0, 1 - (u / 3.4) ** 2)), -3.4, 3.4, -5.4, 5.4, .45, 6)
    # back wall with three shelves, shorter shelves on the left end
    bx(F, 'Wood', (-1.0, -py + .3, 6.0), (9.4, .5, 5.4))
    rng = random.Random(15)
    cols = ('Petal', 'Leaf', 'Cloth', 'ClothBlue', 'Gold', 'Petal')
    for z in (4.6, 6.6, 8.4):
        bx(F, 'Timber', (-1.0, -py + 1.0, z - .1), (9.2, 1.4, .3))
        x = -5.0
        for k in range(4):
            h = rng.choice((1.0, 1.4, 1.8))
            r = rng.choice((.35, .5, .6))
            c = (x + r, -py + 1.0, z + .05)
            if k % 3 == 2:
                fruit(F, cols[(k + int(z)) % 6], c, r * 1.1, .9, 5)
            else:
                F.lathe(cols[(k + int(z)) % 6], c, [(0, 0), (r, 0), (r, h * .6), (r * .4, h * .85), (r * .4,
                        h), (0, h)], 5)
            x += 2 * r + .6 + rng.uniform(0, .5)
    # counter at the front: tray of bottles and a cauldron-like pot
    bx(F, 'Wood', (-1.0, py - .5, 5.0), (9.4, 1.2, 1.5))
    for k, (x, r, h, s) in enumerate(((-4.6, .6, 1.8, 'Leaf'), (-3.4, .45, 1.2, 'Cloth'), (-2.2, .55, 1.5,
            'ClothBlue'), (1.8, .5, 1.4, 'Petal'))):
        F.lathe(s, (x, py - .5, 5.75), [(0, 0), (r, 0), (r, h * .6), (r * .4, h * .85), (r * .4, h), (0, h)], 5)
    F.lathe('Iron', (-.3, py - .5, 5.75), [(0, 0), (.9, 0), (1.1, .8), (.9, 1.4), (.0, 1.3)], 6)
    lantern_small(F, (px + .9, -py - .1, 9.0))
    lantern_small(F, (-1.0 - 5.6, py + .2, 9.0))
    # hitch cross bar already in the chassis; a small sign board hangs at the front end
    bx(F, 'Wood', (-6.3, 0, 6.5), (.35, 3.0, 1.6))
    col.box("Roof", (-1.0, 0, 6.0), (10.0, 6.0, 6.0))


def hoop(F, x, hw, z0, hr, th=.35):
    tube(F, 'Timber', [(x, -hw * C(PI * k / 6), z0 + hr * S(PI * k / 6)) for k in range(7)], th, 4)


def cart_merchant(F, col):
    chassis(F, col, -9.4, 6.2, 4.0, 3.5, -5.6, 3.9, wx2=2.4, R2=3.3)
    for sy in (-1, 1):
        bx(F, 'Wood', (-1.6, sy * 4.0, 4.2), (15.6, .5, 1.4))
    bx(F, 'Wood', (-9.4, 0, 4.2), (.5, 8.0, 1.4))
    # canvas cover over the front part, hoops standing proud
    G = F.sub((0, 0, 0), PI / 2)
    x0, x1 = -2.6, 6.0
    slab(G, 'Canvas', lambda u: 5.2 + 4.0 * math.sqrt(max(0.0, 1 - (u / 4.3) ** 2)), -4.3, 4.3, -x1, -x0, .5, 8)
    for x in (x0 + .1, 0.1, 3.0, x1 - .1):
        hoop(F, x, 4.45, 4.9, 4.5)
    # open rear bed: two chests, rolled carpets, a crate
    for x, y, rz, s in ((-7.5, -1.8, .1, 1.0), (-5.2, 1.6, -.2, .85)):
        G2 = F.sub((x, y, 3.5), rz)
        bx(G2, 'Wood', (0, 0, .8 * s), (3.6 * s, 2.4 * s, 1.6 * s))
        G2.prism('Timber', [(-1.8 * s, 1.6 * s), (-1.4 * s, 2.3 * s), (1.4 * s, 2.3 * s), (1.8 * s, 1.6 * s)],
                -1.1 * s, 1.1 * s, 0.0)
        for sx in (-1, 1):
            bx(G2, 'Iron', (sx * 1.1 * s, 0, 1.2 * s), (.4, 2.6 * s, 1.5 * s))
        bx(G2, 'Gold', (0, 1.25 * s, 1.5 * s), (.7, .15, .8))
    for s, y, z, x in (('Cloth', 2.9, 4.3, -3.4), ('ClothBlue', 1.6, 4.3, -3.4), ('Canvas', 2.3, 5.5, -3.4)):
        F.cyl(s, (x - 2.4, y, z), .7, .7, 4.8, 7, ry=PI / 2)
    crate_open(F, (-8.2, 2.6, 3.5), (2.4, 2.4, 2.0), .2)
    # pennant pole on the rear corner, lantern at the front corner
    bx(F, 'Timber', (-9.0, -3.4, 8.4), (.35, .35, 9.4))
    F.prism('Cloth', [(-9.0, 13.0), (-9.0, 11.2), (-6.0, 12.1)], -3.55, -3.25, 0.0)
    bx(F, 'Iron', (6.3, 3.4, 7.7), (.15, .15, 3.0))
    lantern_small(F, (6.3, 3.4, 9.2))
    col.box("Bed", (-1.6, 0, 5.0), (15.6, 8.8, 8.0))


# ------------------------------------------------------------------ set pieces
def moss_blobs(F, pts, seed):
    for i, (x, y, z, r) in enumerate(pts):
        F.ico('Moss', (x, y, z), r, 1, (1.3, 1.0, .5), .2, seed + i)


def well(F, col):
    F.lathe('Stone', (0, 0, 0), [(0, 0), (6.4, 0), (6.4, .5), (5.9, 1.1), (0, 1.1)], 10)  # step
    F.lathe('Stone', (0, 0, 0), [(2.9, 1.0), (4.5, 1.0), (4.5, 4.7), (4.9, 4.7), (4.9, 5.0), (2.9, 5.0)], 10,
            closed=True)
    F.lathe('Water', (0, 0, 3.4), [(0, 0), (2.85, 0)], 10)
    for x in (-3.9, 3.9):  # timber frame: posts with braces, cross beam, winch with crank
        bx(F, 'Timber', (x, 0, 8.4), (.8, .8, 6.8))
    bx(F, 'Timber', (0, 0, 11.6), (8.8, .8, .8))
    for x in (-3.9, 3.9):
        for sx in (-1, 1):
            beam(F, 'Timber', (x, 0, 10.4), (x + sx * 1.5, 0, 11.7), .45, .45)
    F.cyl('Wood', (0, 0, 9.2), .5, .5, 7.6, 6, ry=PI / 2)
    bx(F, 'Iron', (4.7, 0, 9.2), (.3, .3, 1.2), ry=0.0)
    bx(F, 'Wood', (5.0, .55, 9.8), (.3, 1.4, .3))
    bx(F, 'Hay', (0, 0, 7.4), (.16, .16, 3.6))
    F.cyl('Wood', (0, 0, 5.6), 1.0, .85, 1.1, 8)
    G = F.sub((0, 0, 0), 0.0)
    G.prism('Roof', [(-5.3, 11.5), (0, 14.9), (5.3, 11.5), (5.3, 11.0), (0, 14.4), (-5.3, 11.0)], -3.4, 3.4, 0.0)
    bx(F, 'Timber', (0, 0, 14.95), (.5, 6.8, .35))
    moss_blobs(F, ((3.8, 5.0, .9, 1.5), (-4.6, 4.2, .9, 1.2), (-2.0, -5.4, .9, 1.3), (5.0, -3.0, .9, 1.0),
                   (-5.2, -1.0, 1.0, 1.1), (4.8, 3.5, 4.7, .9), (-3.5, 2.6, 4.8, .8)), 3)
    col.box("Ring", (0, 0, 2.5), (9.6, 9.6, 5.0))
    col.box("Step", (0, 0, .55), (12.4, 12.4, 1.1))


def shrub(F, c, r, h, n, rng):
    """Low rounded leaf clump, uneven so that no two look alike."""
    rings = []
    for z, s in ((0, 1.0), (.6, .88), (1.0, .46)):
        ring = []
        for j in range(n):
            a, q = 2 * PI * (j + z) / n, r * s * rng.uniform(.88, 1.08)
            dz = rng.uniform(-.12, .06) if z == .6 else 0
            ring.append((c[0] + q * C(a), c[1] + q * S(a), c[2] + h * (z + dz)))
        rings.append(ring)
    F.loft('Leaf', rings)


def planter(F, col):
    k = 1 / C(RAD(22.5))
    G = F.sub((0, 0, 0), RAD(22.5))
    G.lathe('Stone', (0, 0, 0), [(r * k, z) for r, z in ((9.0, 0), (9.0, 1.7), (8.2, 1.7), (8.2, 2.9), (7.3, 2.9),
                                                         (7.3, 1.9))], 8)
    G.lathe('Paving', (0, 0, 1.6), [(9.05 * k, 0), (9.05 * k, .2), (8.1 * k, .2)], 8)
    G.lathe('Timber', (0, 0, 2.1), [(0, 0), (7.3 * k, 0)], 8)  # soil rim around the grass
    G.lathe('Grass', (0, 0, 2.2), [(0, 0), (6.7 * k, 0)], 8)
    rng = random.Random(8)
    cols = ('Petal', 'Cloth', 'Gold', 'ClothBlue')
    for i in range(10):  # low shrubs in a ring, big and small in turn; the middle stays free for a tree
        a, big = 2 * PI * (i + rng.uniform(-.15, .15)) / 10, i % 2 == 0
        r, w, h = (4.9, 1.9, rng.uniform(1.7, 2.2)) if big else (5.4, 1.25, rng.uniform(.9, 1.3))
        x, y = r * C(a), r * S(a)
        shrub(F, (x, y, 2.1), w, h, 7 if big else 5, rng)
        for j in range(5 if big else 0):  # flowers scattered over the crown, tilted with it
            b, u = 2 * PI * (j + rng.uniform(-.2, .2)) / 4 + i, rng.uniform(.42, .68) * (j < 4)
            v = Vector((u * C(b), u * S(b), .75))
            q = Vector((x + w * v.x, y + w * v.y, 2.1 + h * min(1, 1.42 - .95 * u)))
            tube(F, cols[i // 2 % 4], [q - .06 * v, q + .34 * v], [.42, 0], 5)
    for sx in (-1, 1):
        col.box("Ns", (0, sx * 8.15, 1.45), (14.0, 1.7, 2.9))
        col.box("Ew", (sx * 8.15, 0, 1.45), (1.7, 14.0, 2.9))


def signpost(F, col):
    F.lathe('Stone', (0, 0, 0), [(0, 0), (1.5, 0), (1.3, .5), (.8, 1.0), (0, 1.0)], 6)
    tube(F, 'Timber', [(0, 0, .7), (.12, .05, 4.5), (.3, .1, 7.5), (.22, .05, 10.4)], [.45, .4, .35, .32], 4)
    F.cyl('Timber', (.22, .05, 10.4), .5, 0.0, .5, 4)
    for z, rz, ln in ((8.3, .5, 3.8), (6.8, 3.7, 3.5), (5.3, -.7, 3.2)):  # pointed boards, blank on both sides
        G = F.sub((.25, .08, z), rz)
        G.prism('Wood', [(-.4, 0), (ln - .9, 0), (ln, .55), (ln - .9, 1.1), (-.4, 1.1)], -.15, .15, 0.0)
    bx(F, 'Iron', (-.8, .05, 10.0), (1.6, .12, .12))
    lantern_small(F, (-1.5, .05, 10.0), 1.0)
    col.box("Post", (0, 0, 5.4), (1.6, 1.6, 10.8))


def crates(F, col):
    for c, size, rz in (((-1.8, -.6, 0), (3.4, 2.8, 2.6), .1), ((1.9, -1.0, 0), (2.6, 2.6, 2.2), -.2),
                        ((-1.6, -.5, 2.6), (2.4, 2.2, 2.0), .5), ((.6, 1.7, 0), (2.4, 2.0, 1.8), .3)):
        G = F.sub(c, rz)
        w, d, h = size
        bx(G, 'Wood', (0, 0, h / 2), (w, d, h))
        for z in (h * .12, h * .88):
            bx(G, 'Timber', (0, 0, z), (w + .12, d + .12, .4))
        bx(G, 'Timber', (0, d / 2 + .03, h / 2), (.4, .12, h - .6), ry=0.0, rz=0.0)
        beam(G, 'Timber', (-w / 2 + .2, d / 2 + .05, .6), (w / 2 - .2, d / 2 + .05, h - .6), .35, .1)
    G = F.sub((3.0, 2.0, 0), -.4)  # open crate with cabbages
    bx(G, 'Wood', (0, 0, .9), (2.2, 2.2, 1.8))
    for x, y in ((-.5, -.4), (.5, .3), (-.2, .6)):
        fruit(G, 'Leaf', (x, y, 1.6), .55, .9, 5)
    sack(F, (-3.0, 2.2, 0), 1.0, 2.2, 'Canvas', 6)
    col.box("Left", (-1.8, -.6, 2.4), (4.4, 3.8, 4.8))
    col.box("Right", (1.9, .2, 1.1), (4.2, 4.4, 2.2))


def barrels(F, col):
    barrel(F, (-2.4, -.8, 0), 1.6, 3.0)
    barrel(F, (1.2, -1.2, 0), 1.4, 2.6)
    barrel(F, (-.4, 1.8, 0), 1.3, 2.4)
    barrel(F, (-2.0, -.8, 3.0), 1.0, 1.8)  # small cask on top of the first
    lying_barrel(F, (3.4, 2.4, 1.3), 1.3, 3.0)
    sack(F, (-3.6, 2.2, 0), 1.1, 2.4, 'Canvas', 5)
    col.box("Cluster", (-.8, 0, 1.8), (7.0, 5.0, 3.6))
    col.box("Side", (3.4, 2.4, 1.3), (3.2, 2.8, 2.6))


def bunting(F, col):
    z = lambda x: -3.0 * (1 - (x / 17.0) ** 2)
    tube(F, 'Timber', [(x, 0, z(x)) for x in [-17 + 34 * k / 12 for k in range(13)]], .07, 3)
    mats = ('Cloth', 'ClothBlue', 'Canvas')
    for i in range(12):
        x = -15.6 + 2.84 * i
        F.prism(mats[i % 3], [(x - .75, z(x) - .05), (x + .75, z(x) - .05), (x, z(x) - 1.7)], -.03, .03, 0.0)


def stool(F, c):
    F.cyl('Wood', (c[0], c[1], c[2] + 1.5), .95, .95, .25, 6)
    for k in range(3):
        a = 2 * PI * k / 3 + .5
        beam(F, 'Timber', (c[0] + .6 * C(a), c[1] + .6 * S(a), c[2] + 1.5), (c[0] + .9 * C(a),
                c[1] + .9 * S(a), c[2]), .3, .3)


def stage(F, col):
    yc = -1.4  # platform centre; the step sits in front, the whole asset is 16 deep
    bx(F, 'Timber', (0, yc, .9), (18, 13.2, 1.8))
    bx(F, 'Wood', (0, yc, 2.0), (17.6, 12.8, .4))
    bx(F, 'Timber', (0, 6.2 + .4, .5), (6, 2.8, 1.0))
    bx(F, 'Wood', (0, 6.5, 1.15), (5.6, 2.4, .3))
    for sx in (-1, 1):
        for y, h in ((-6.8, 11.2), (3.6, 11.2)):
            bx(F, 'Timber', (sx * 8.0, y, 2.0 + h / 2), (.9, .9, h))
        for y in (-6.8, 3.6):
            beam(F, 'Timber', (sx * 8.0, y, 11.0), (sx * 8.0 - sx * 1.6, y, 13.2), .45, .45)
    for sx in (-1, 1):
        bx(F, 'Timber', (sx * 8.0, yc - 1.6, 13.5), (.9, 10.4, .6))
    G = F.sub((0, yc - 1.6, 0), PI / 2)
    zf = lambda u: 13.7 + 2.1 * math.sqrt(max(0.0, 1 - (u / 6.0) ** 2))
    for i in range(6):
        slab(G, 'ClothBlue' if i % 2 else 'Canvas', zf, -6.0, 6.0, -9.0 + 3.0 * i, -6.0 + 3.0 * i, .3, 6)
    for i in range(7):  # bunting scallops along the front eave
        x0 = -8.6 + 17.2 * i / 7
        F.prism(('Cloth', 'Canvas', 'ClothBlue')[i % 3], [(x0, 13.6), (x0 + 2.45, 13.6), (x0 + 1.22, 12.2)],
                4.35, 4.65, 0.0)
    bx(F, 'ClothBlue', (0, -6.6, 7.4), (14.8, .3, 9.0))  # back drape
    bx(F, 'Gold', (0, -6.4, 11.6), (14.8, .15, .4))
    stool(F, (-4.8, -2.2, 2.2))
    stool(F, (-1.2, -.6, 2.2))
    G = F.sub((-5.0, 1.8, 2.2), .5)  # lute lying on the deck, neck to +x
    G.ico('Wood', (0, 0, .5), 1.0, 1, (1.0, .85, .5), .0, 1)
    bx(G, 'Timber', (1.9, 0, .55), (2.5, .35, .22))
    bx(G, 'Timber', (3.4, 0, .7), (.7, .5, .3), rz=.0)
    G.cyl('Gold', (0, 0, .98), .3, .3, .08, 6)
    G = F.sub((5.4, 1.0, 2.2), .0)  # drum with two sticks
    G.cyl('Wood', (0, 0, 0), 1.4, 1.4, 1.7, 8)
    G.cyl('Canvas', (0, 0, 1.7), 1.3, 1.3, .1, 8)
    G.cyl('Iron', (0, 0, .5), 1.43, 1.43, .18, 8)
    bx(G, 'Wood', (-.4, -.3, 1.9), (1.4, .12, .12), rz=.4)
    bx(G, 'Wood', (.4, .4, 1.9), (1.4, .12, .12), rz=-.3)
    col.box("Stage", (0, yc, 1.1), (18, 13.2, 2.2))
    col.box("Step", (0, 6.6, .55), (6, 2.8, 1.1))


# ------------------------------------------------------------------ founder statue
K8 = 1 / C(RAD(22.5))  # circumradius per apothem of an octagon whose flats face the axes
# height -> centre x, centre y, half width, half depth. The hips rest over the left leg (-X), the shoulders lean back
# over them and the cloak trails to -X, against the staff on +X: an S-curve instead of a cone.
BODY = ((9.8, .3, .1, 3.35, 2.75), (10.7, .25, .1, 3.1, 2.55), (13, .0, .1, 2.7, 2.25), (16.5, -.5, .2, 2.45, 2.0),
        (20, -.85, .15, 2.35, 1.8), (22.4, -.6, 0, 1.9, 1.5), (23.2, -.5, -.05, 1.9, 1.5), (25.5, -.1, -.1, 2.4, 1.7),
        (27.5, .15, -.1, 2.6, 1.6), (28.8, .2, 0, 1.8, 1.3), (29.8, .2, .1, 1.1, 1.0))
CLOAK = ((8.4, -1.1, -.4, 4.4, 4.3), (9.95, -1.05, -.4, 4.35, 4.25), (12, -.8, -.45, 3.75, 3.35),
         (15.5, -.65, -.4, 3.3, 3.0),
         (19.5, -.5, -.35, 3.0, 2.7), (23.5, -.2, -.3, 2.95, 2.45),
         (26.5, .0, -.2, 3.1, 2.2), (28.6, .1, -.1, 2.3, 1.6))


def row(tab, z):
    for a, b in zip(tab, tab[1:]):
        if z <= b[0]:
            break
    k = (z - a[0]) / (b[0] - a[0])
    return [u + (v - u) * k for u, v in zip(a[1:], b[1:])]


def pleats(rng, a0, a1, n):
    """Columns (angle, depth) of n uneven cloth folds: a narrow valley, then a broad two-column ridge."""
    out, w = [], (a1 - a0) / n
    for i in range(n):
        for t, d in ((0, rng.uniform(.65, 1.0)), (.34, rng.uniform(-.1, .1)), (.72, rng.uniform(-.1, .15))):
            out.append((a0 + w * (i + t + rng.uniform(-.06, .06)), d))
    return out


def drape(tab, z, cols, k, f=lambda th: 0.0):
    """One cloth ring: ellipse of the table at z, pressed in by k x depth at the valleys, plus a local swelling f."""
    cx, cy, rx, ry = row(tab, z)
    return [(cx + rx * (1 - k * d + f(th)) * S(th), cy + ry * (1 - k * d + f(th)) * C(th), z) for th, d in cols]


def skin(F, suf, T, rings, **kw):
    """Loft of rings given in a turned local frame T."""
    F.loft(suf, [[T @ Vector(p) for p in r] for r in rings], **kw)


def turned(c, rx=0.0, ry=0.0, rz=0.0):
    return Matrix.Translation(c) @ Euler((rx, ry, rz)).to_matrix().to_4x4()


def sleeve(F, rows, n=9):
    """Wide sleeve along rows (centre, radius, droop): the lower side of each ring sags by droop, the end is hollow."""
    pts, rings = [Vector(r[0]) for r in rows], []
    for i, (c, r, sag) in enumerate(rows):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = t.cross(Vector((0, 0, 1))).normalized()
        up = side.cross(t)
        rings.append([Vector(c) + r * (C(a) * side + S(a) * up) - Vector((0, 0, sag * max(0, -S(a)) ** 1.5))
                      for a in (2 * PI * j / n + .2 for j in range(n))])
    mid = sum(rings[-1], Vector()) / n  # the opening: a lip, then the lining going back up the sleeve
    back = (pts[-2] - pts[-1]).normalized() * .9
    lip, cuff = rings[-1], [p.lerp(q, .16) for p, q in zip(rings[-1], rings[-2])]
    c = sum(cuff, Vector()) / n
    F.loft('Gold', [[mid + (p - mid) * .97, mid + (p - mid) * 1.09, c + (q - c) * 1.09] for p, q in zip(lip, cuff)],
           cyc_r=True)
    rings.append([mid + (p - mid) * .8 for p in rings[-1]])
    rings.append([mid + (p - mid) * .5 + back for p in rings[-1]])
    F.loft('Rock', rings)


def statue_head(F, T):
    """Hood, carved face (brow, nose, cheekbones), moustache and long beard in the head frame T (eye line at z = 0)."""
    hood = ((.0, 1.3, 1.75, 1.7, 0), (1.25, 1.42, 1.95, 2.0, 0), (1.5, 1.78, 2.35, 2.45, 0), (.6, 2.1, 2.65, 2.75, 0),
            (-.8, 2.05, 2.55, 2.75, 0), (-1.8, 1.4, 1.9, 2.2, .1), (-2.5, .7, .8, 1.0, .1), (-3.0, .12, .12, .2, -.2))
    skin(F, 'Rock', T, [[(w * S(a), y + .28 * C(a), dz + (hu if C(a) > 0 else hd) * C(a))
                         for a in (2 * PI * j / 14 for j in range(14))] for y, w, hu, hd, dz in hood])
    xs = (0, .2, .6, 1.0, 1.42)
    face = ((1.7, (.98, .98, .88, .58, .1)), (.7, (1.26, 1.26, 1.18, .9, .2)), (.34, (1.34, 1.34, 1.26, 1.0, .25)),
            (.14, (1.36, 1.16, 1.06, .88, .2)), (-.12, (1.5, 1.26, 1.2, .95, .2)), (-.4, (1.7, 1.32, 1.14, .95, .2)),
            (-.62, (1.86, 1.5, 1.22, 1.02, .2)), (-.9, (2.02, 1.62, 1.2, .95, .2)), (-1.06, (1.55, 1.42, 1.18, .9, .2)),
            (-1.8, (1.3, 1.25, 1.1, .8, .2)))
    skin(F, 'Rock', T, [[(-x, y, z) for x, y in list(zip(xs, ys))[:0:-1]] + [(x, y, z) for x, y in zip(xs, ys)] +
                        [(.8, -.3, z), (-.8, -.3, z)] for z, ys in face])
    fr = (-1, -.68, -.36, 0, .36, .68, 1)
    beard = ((-.8, 1.3, 1.0), (-1.35, 1.38, 1.5), (-2.1, 1.3, 2.0), (-3.0, 1.12, 2.45), (-4.0, .86, 2.85),
             (-5.0, .52, 3.05), (-5.9, .08, 3.0))
    skin(F, 'Rock', T, [[(w * f + .16 * S(1.4 * z), y - .55 * w * f * f - .2 * min(1, w) * (i % 2), z)
                         for i, f in enumerate(fr)] + [(w * .8, y - 1.6, z), (-w * .8, y - 1.6, z)]
                        for z, w, y in beard])
    for s in (-1, 1):
        tube(F, 'Rock', [T @ Vector((s * x, y, z)) for x, y, z in
                         ((.05, 1.6, -1.12), (.55, 1.72, -1.3), (.95, 1.6, -1.85), (1.1, 1.5, -2.6))],
             [.24, .3, .22, .04], 5)
        tube(F, 'Rock', [T @ Vector((s * x, y, z)) for x, y, z in ((.18, 1.27, .46), (.62, 1.22, .6), (1.12, .92, .3))],
             [.09, .14, .06], 4)  # bushy eyebrow


def statue(F, col):
    G = F.sub((0, 0, 0), RAD(22.5))  # octagonal two-step base
    G.lathe('Stone', (0, 0, 0), [(0, 0), (9.0 * K8, 0), (9.0 * K8, 1.5), (8.6 * K8, 1.7), (0, 1.7)], 8)
    G.lathe('Stone', (0, 0, 1.7), [(0, 0), (7.6 * K8, -.3), (7.6 * K8, 1.3), (7.2 * K8, 1.5), (0, 1.5)], 8)
    bx(F, 'Stone', (0, 0, 3.4), (7.4, 7.4, 1.0))  # plinth: foot moulding, shaft, cornice
    bx(F, 'Stone', (0, 0, 6.45), (6.4, 6.4, 5.9))
    bx(F, 'Stone', (0, 0, 9.55), (7.4, 7.4, .7))
    for k in range(4):  # plaque with a small gold book on each face
        H = F.sub((0, 0, 0), k * PI / 2)
        bx(H, 'Gold', (0, 3.25, 6.5), (4.0, .3, 2.9))
        bx(H, 'Rock', (0, 3.32, 6.5), (3.4, .3, 2.3))
        for s in (-1, 1):
            H.prism('Gold', [(0, 5.9), (s * 1.1, 6.15), (s * 1.1, 7.35), (0, 7.1)], 3.4, 3.6, 0.0)
    rng = random.Random(4)
    knee = lambda th, z: math.exp(-((th - .62) / .42) ** 2 - ((z - 16.6) / 3.2) ** 2)
    cols = [(-.36, .1), (0, 0), (.36, .1)] + pleats(rng, .5, 1.8, 3) + [(2.6, 0), (3.7, 0)]  # flat below tabard, cloak
    cols += pleats(rng, 2 * PI - 1.8, 2 * PI - .5, 3)
    F.loft('Rock', [drape(BODY, z, [(th, d * (1 - .8 * knee(th, z))) for th, d in cols],
                          .04 + .24 * max(0, min(1, (22 - z) / 8)), lambda th: .17 * knee(th, z))
                    for z in (9.8, 10.7, 13, 15, 17, 20, 22.4, 23.2, 25.5, 27.5, 28.8, 29.8)])
    F.loft('Gold', [drape(BODY, z, [(2 * PI * j / 12, 0) for j in range(12)], 0, lambda th: .08) for z in (22.3, 23.3)])
    for suf, w0, off in (('Gold', .28, .09), ('Rock', 0, .14)):  # tabard with a gold border down the front
        rings = []
        for z in (27.4, 25.0, 23.2, 22.4, 19.5, 16.5, 13.5, 11.3 + w0 * -1):
            w = (w0 + 1.05 - .03 * (z - 11)) / row(BODY, z)[2]
            arc = [(math.asin(w * f), 0) for f in (-1, -.5, 0, .5, 1)]
            rings.append(drape(BODY, z, arc, 0, lambda th: off + .17 * knee(th, z)) +
                         drape(BODY, z, [arc[4], arc[0]], 0, lambda th: -.12))
        F.loft(suf, rings)
    # cloak: a sheet with a few deep folds round the back, hanging over the rear edge of the plinth
    cols = [(1.3, 0)] + pleats(rng, 1.42, 2 * PI - 1.42, 7) + [(2 * PI - 1.35, .4), (2 * PI - 1.2, 0)]
    rings = []
    for z in (8.4, 9.95, 12, 15.5, 19.5, 23.5, 26.5, 28.6):
        k = .05 + .2 * max(0, min(1, (27 - z) / 12)) - .12 * (z < 10)
        lining = [(1.35 + (2 * PI - 2.6) * j / 6, 0) for j in range(7)]
        cx, cy, rx, ry = row(CLOAK, z)
        rings.append(drape(CLOAK, z, cols, k, lambda th: .16 * (z < 10) * math.exp(-((th - 3.8) / .35) ** 2)) +
                     [(cx + (x - cx) * (1 - k) * .88, cy + (y - cy) * (1 - k) * .88, z) for x, y, _ in
                      drape(CLOAK, z, lining[::-1], 0)])
    F.loft('Rock', rings)
    # shoulder cape: broad, tilted up on the raised-arm side, pointed in front, gold hem
    cape = lambda th, r, d, z: (.15 + r * S(th), -.05 + d * C(th),
                                z + .16 * r * S(th) - .9 * max(0, C(th)) ** 4 * (r > 3))
    ths = [2 * PI * j / 18 for j in range(18)]
    prof = ((1.1, 1.0, 29.7), (2.3, 1.7, 29.1), (3.35, 2.1, 28.45), (3.65, 2.35, 26.9), (3.7, 2.4, 26.3),
            (3.2, 1.9, 26.4))
    F.loft('Rock', [[cape(th, *p) for th in ths] for p in prof])
    F.loft('Gold', [[cape(th, *p) for p in ((3.6, 2.3, 26.85), (3.85, 2.55, 26.65), (3.75, 2.45, 26.2))]
                    for th in ths], cyc_r=True)
    statue_head(F, turned((.1, .4, 31.7), -.12, .05, -.1))
    # raised arm with the staff, which stands on the corner of the plinth and leans outwards
    foot, top = Vector((3.25, 2.85, 9.8)), Vector((5.9, 1.6, 34.8))
    sleeve(F, [((2.3, 0, 27.8), 1.45, 0), ((4.2, 0, 27.3), 1.35, .4), ((5.6, .3, 27.2), 1.25, 1.4),
               ((5.6, 1.1, 28.5), 1.2, 3.4)])
    grip = foot.lerp(top, (30.6 - foot.z) / (top.z - foot.z))
    tube(F, 'Rock', [(5.6, .6, 27.6), tuple(grip + Vector((.0, -.5, -.8)))], [.62, .5], 6)
    tube(F, 'Rock', [foot, top], .3, 6)
    d = (top - foot).normalized()
    T = turned(foot, math.asin(-d.y), math.atan2(d.x, d.z))
    L = (top - foot).length
    ring = lambda r, z, n=6: [(r * C(2 * PI * j / n), r * S(2 * PI * j / n), z) for j in range(n)]
    skin(F, 'Gold', T, [ring(.42, 0), ring(.48, .9), ring(.32, 1.2)])
    skin(F, 'Gold', T, [ring(r, L + z, 8) for r, z in
                        ((.3, -1.6), (.55, -1.2), (.4, -.8), (.45, -.2), (.95, .3), (.2, .6))])
    skin(F, 'Rock', T, [ring(r, L + z, 8) for r, z in ((.3, .35), (.8, .8), (.95, 1.35), (.7, 1.95), (.05, 2.3))])
    for k in range(4):  # claws closing over the orb
        a = PI / 4 + k * PI / 2
        tube(F, 'Gold', [T @ Vector((r * C(a), r * S(a), L + z)) for r, z in
                         ((.8, .2), (1.35, .8), (1.3, 1.6), (.7, 2.4), (.05, 3.1))],
             [.2, .22, .2, .16, .06], 4)
    H = turned(grip, math.asin(-d.y), math.atan2(d.x, d.z))
    skin(F, 'Rock', H, [[(x, y - .35, z) for x, y in ((-.55, -.35), (.55, -.35), (.65, .35), (-.65, .35))]
                        for z in (-.85, .75)])
    for k in range(4):
        z = -.66 + .4 * k
        skin(F, 'Rock', H, [[(x, y, z - .18), (x, y + .3, z - .16), (x, y + .3, z + .16), (x, y, z + .18)] for x, y in
                            ((-.6, -.2), (-.5, .22), (.5, .22), (.6, -.2))])
    # open book on the other hand: gold covers, curved page blocks, turned towards the viewer below
    B = turned((-2.7, 4.0, 24.9), -.85, .0, .12)
    for s in (-1, 1):
        for suf, sec, h in (('Gold', ((0, -.15), (2.75, .35), (2.75, .6), (0, .12)), 1.95),
                            ('Paper', ((0, .05), (2.55, .5), (2.55, .8), (1.7, .95), (.7, .8), (0, .4)), 1.7)):
            skin(F, suf, B, [[(s * x, y, w) for x, w in sec] for y in (-h, h)])
    sleeve(F, [((-1.9, 0, 28.0), .6, 0), ((-2.5, 0, 27.0), 1.3, 0), ((-3.3, .1, 25.2), 1.3, .3),
               ((-4.0, .8, 23.7), 1.25, 1.5), ((-3.4, 2.3, 23.6), 1.15, 3.2)])
    tube(F, 'Rock', [(-4.0, 1.4, 23.8), (-2.9, 3.3, 24.0)], [.6, .5], 6)
    skin(F, 'Rock', B, [[(x, y, w) for x, y in ((-.8, -1.6), (.8, -1.6), (.7, .6), (-.7, .6))] for w in (-.75, -.1)])
    # toe of the free leg
    F.loft('Rock', [[(1.55 + x * w, y, 9.8 + z * h) for x, z in
                     ((-1, 0), (-.8, .7), (-.3, 1), (.3, 1), (.8, .7), (1, 0))]
                    for y, w, h in ((1.5, .7, 1.1), (2.8, .7, .9), (3.4, .55, .6), (3.65, .25, .25))])
    col.box("Base", (0, 0, 1.7), (18, 18, 3.4))
    col.box("Plinth", (0, 0, 6.6), (7.6, 7.6, 6.4))
    col.box("Figure", (0, 0, 21.5), (7.0, 5.6, 23.0))


# ------------------------------------------------------------------ windmill and sails
def mill_r(z):
    """Circumradius of the octagonal tower at height z."""
    return 7.0 - 1.8 * (z - 15.0) / 29.0


def windmill(F, col):
    G = F.sub((0, 0, 0), RAD(15))  # bell-cast stone base, a flat faces the front
    G.lathe('Stone', (0, 0, 0), [(0, 0), (9.9, 0), (9.4, 2), (8.5, 7), (7.7, 12.5), (7.3, 14.5), (0, 14.5)], 12)
    G.lathe('Paving', (0, 0, 0), [(9.45, 3.4), (9.75, 3.4), (9.75, 4.0), (9.2, 4.0)], 12, closed=True)
    # door with a stone arch and a step on the front
    arch = lambda w, h, s: [(-w, 0), (w, 0), (w, h), (w * .7, h + s * .8), (0, h + s), (-w * .7, h + s * .8), (-w, h)]
    F.prism('Stone', arch(2.3, 4.2, 1.8), 8.0, 9.5, 0.0)
    F.prism('Timber', arch(1.6, 3.6, 1.4), 8.4, 9.75, 0.0)
    bx(F, 'Iron', (0, 9.85, 2.0), (3.0, .15, .3))
    bx(F, 'Iron', (0, 9.85, 3.8), (3.0, .15, .3))
    bx(F, 'Stone', (0, 9.9, .3), (4.8, 1.4, .6))
    # balcony ring with posts and a rail
    G.lathe('Wood', (0, 0, 0), [(7.2, 13.4), (9.8, 14.4), (10.2, 15.0), (7.2, 15.0)], 12, closed=True)
    for k in range(12):
        a = RAD(15 + 30 * k)
        bx(F, 'Timber', (9.6 * C(a), 9.6 * S(a), 16.0), (.4, .4, 2.0), rz=a)
    G.lathe('Timber', (0, 0, 0), [(9.2, 16.8), (10.0, 16.8), (10.0, 17.2), (9.2, 17.2)], 12, closed=True)
    # plaster tower with timber corner posts and bands
    H = F.sub((0, 0, 0), RAD(22.5))
    H.lathe('Plaster', (0, 0, 0), [(0, 15), (mill_r(15), 15), (mill_r(44), 44), (0, 44)], 8)
    for k in range(8):
        a = RAD(22.5 + 45 * k)
        r0, r1 = mill_r(15) * 1.03, mill_r(44) * 1.03
        beam(F, 'Timber', (r0 * C(a), r0 * S(a), 15), (r1 * C(a), r1 * S(a), 44), .6, .6)
    for z in (21.0, 29.0, 37.0, 43.0):
        r = mill_r(z)
        H.lathe('Timber', (0, 0, 0), [(r - .2, z - .35), (r * 1.04 + .1, z - .35), (r * 1.04 + .1, z + .35),
                (r - .2, z + .35)], 8,
                closed=True)
    for z in (25.0, 34.0):  # windows on the front and the two diagonal faces
        ap = mill_r(z) * C(RAD(22.5))
        for rz in (0.0, PI / 4, -PI / 4):
            W = F.sub((0, 0, 0), rz)
            bx(W, 'Timber', (0, ap + .05, z), (2.4, .4, 3.4))
            bx(W, 'Glass', (0, ap + .3, z), (1.6, .2, 2.6))
            for sx in (-1, 1):
                bx(W, 'Wood', (sx * 1.6, ap + .25, z), (.8, .2, 3.0))
    F.cyl('Wood', (0, 6.5, 39.0), .55, .55, 4.4, 6, rx=-PI / 2)  # axle out of the +Y face
    F.cyl('Iron', (0, 8.5, 39.0), .9, .9, .5, 6, rx=-PI / 2)
    bx(F, 'Timber', (0, 5.1, 39.0), (2.2, 1.2, 2.2))
    # slate cone cap
    H.lathe('Roof', (0, 0, 0), [(0, 51.2), (.6, 50.2), (2.6, 48.2), (5.0, 45.9), (6.8, 44.1), (6.8, 43.7), (0,
            43.7)], 8)
    F.lathe('Iron', (0, 0, 51.0), [(0, 0), (.4, .4), (0, 1.0)], 4)
    moss_blobs(F, ((6.0, 7.8, .9, 1.4), (-5.5, 8.0, 1.0, 1.1), (-9.0, -2.0, .9, 1.2), (8.5, -4.0, .9, 1.0),
            (1.0, -9.0, .9, 1.3)), 5)
    col.box("Base", (0, 0, 7.5), (19, 19, 15))
    col.box("Tower", (0, 0, 29.5), (11, 11, 29))


def sails(F, col):
    bx(F, 'Wood', (0, 0, 0), (2.6, 1.6, 2.6))
    F.cyl('Iron', (0, .9, 0), 1.0, 1.0, .5, 6, rx=-PI / 2)
    for k in range(4):
        p = PI / 4 + k * PI / 2
        P = lambda lat, r: (r * S(p) + lat * C(p), 0.0, r * C(p) - lat * S(p))
        bx(F, 'Timber', P(0, 10.0), (.7, .5, 18.0), ry=p)  # stock
        bx(F, 'Timber', P(3.9, 11.3), (.4, .35, 14.8), ry=p)  # outer rail
        for r in (4.4, 7.4, 10.4, 13.4, 16.4, 18.6):
            bx(F, 'Timber', P(2.1, r), (4.3, .3, .35), ry=p)
        bx(F, 'Canvas', P(2.05, 13.1), (3.3, .12, 10.6), ry=p)


# ------------------------------------------------------------------ assembly
ASSETS = [("FruitStall", 1500, stall_fruit), ("ClothStall", 1500, stall_cloth), ("BreadStall", 1500, stall_bread),
          ("FlowerStall", 1500, stall_flower), ("SpiceStall", 1500, stall_spice), ("BookStall", 1500, stall_book),
          ("FishStall", 1500, stall_fish), ("HayCart", 1400, cart_hay), ("WineCart", 1400, cart_wine),
          ("PotionCart", 1400, cart_potion), ("MerchantCart", 1400, cart_merchant), ("OldWell", 1200, well),
          ("StonePlanter", 700, planter), ("MusicStage", 1600, stage), ("Signpost", 400, signpost),
          ("FounderStatue", 3600, statue), ("Windmill", 2500, windmill), ("WindmillSails", 700, sails),
          ("CrateSet", 500, crates), ("BarrelSet", 500, barrels), ("Bunting", 250, bunting)]


def build():
    vk.reset()
    objs, origins = [], {}
    for i, (name, limit, fn) in enumerate(ASSETS):
        if not vk.want(name):
            continue
        x = 40.0 * i
        a = vk.Asset(name, (x, 0, 0))
        fn(vk.Fr(a), vk.Col(name))
        vk.ROUGH["Rock"] = 0.0 if fn is statue else 0.25  # no stone noise on the carved face
        ob = vk.finish(a, seed=20 + i)
        slim(ob, limit)
        objs += ob
        origins[name] = x
        vk.shot(name, x, None)
    return objs, origins

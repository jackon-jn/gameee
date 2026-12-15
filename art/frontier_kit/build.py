"""Frontier kit: CurtainWall_A/B, Gatehouse_A, Watchtower_A (castle gate region) and Campfire_A, LogSeat_A (camps).
Run: blender -b --python art/frontier_kit/build.py   Output: art/export/frontier_kit.glb, art/renders/frontier_kit_*.png
Greybox frames: walls and gate use the Part's local frame (long axis / pillar-to-pillar axis = Blender Y / X, up = Z),
origin = centre of the bottom face. Core bodies are DarkStone (reads as mortar), facing blocks are Stone."""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

PI = math.pi
rng = random.Random(5)


def rr(a, b):
    return rng.uniform(a, b)


def rot(rx=0.0, ry=0.0, rz=0.0):
    return Matrix.Rotation(rz, 4, 'Z') @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rx, 4, 'X')


def _bev(bm, verts, off):
    edges = list({e for v in verts for e in v.link_edges})
    bmesh.ops.bevel(bm, geom=edges, offset=off, segments=1, affect='EDGES', clamp_overlap=True)


class P:
    """A placed frame: every primitive is built at the origin, then moved by frame @ local transform."""

    def __init__(s, a, m=None):
        s.a, s.m = a, (m if m is not None else Matrix.Identity(4))

    def at(s, c=(0, 0, 0), rz=0.0, rx=0.0, ry=0.0):
        return P(s.a, s.m @ Matrix.Translation(Vector(c)) @ rot(rx, ry, rz))

    def _add(s, suffix, fn, c, r):
        bm = s.a.bm(suffix)
        fn(bm)
        s.a._transform_new(bm, (0, 0, 0), s.m @ Matrix.Translation(Vector(c)) @ r)

    def box(s, suffix, c, size, bevel=0.25, rx=0.0, ry=0.0, rz=0.0):
        def f(bm):
            v = bmesh.ops.create_cube(bm, size=1.0)["verts"]
            bmesh.ops.scale(bm, vec=Vector(size), verts=v)
            b = min(bevel, min(size) * 0.45)
            if b > 0.02:
                _bev(bm, v, b)
        s._add(suffix, f, c, rot(rx, ry, rz))

    def ext(s, suffix, pts, y0, y1, bevel=0.0, c=(0, 0, 0), rx=0.0, ry=0.0, rz=0.0):
        """Profile pts (x, z) extruded along local y from y0 to y1 (closed solid)."""
        def f(bm):
            A = [bm.verts.new((u, y0, v)) for u, v in pts]
            B = [bm.verts.new((u, y1, v)) for u, v in pts]
            n = len(pts)
            fs = [bm.faces.new(A[::-1]), bm.faces.new(B)]
            for i in range(n):
                fs.append(bm.faces.new((A[i], A[(i + 1) % n], B[(i + 1) % n], B[i])))
            bmesh.ops.recalc_face_normals(bm, faces=fs)
            if bevel:
                _bev(bm, A + B, bevel)
        s._add(suffix, f, c, rot(rx, ry, rz))

    def cyl(s, suffix, c, r1, r2, h, segs=12, rz=0.0, rx=0.0, ry=0.0, cap=True):
        def f(bm):
            bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segs, radius1=r1, radius2=max(r2, 0.0001),
                                  depth=h, matrix=Matrix.Translation((0, 0, h / 2)))
        s._add(suffix, f, c, rot(rx, ry, rz))

    def beam(s, suffix, a, b, r, segs=8):
        """Cylinder of radius r from point a to point b."""
        a, b = Vector(a), Vector(b)
        d = b - a
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()

        def f(bm):
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r, depth=d.length,
                                  matrix=Matrix.Translation((0, 0, d.length / 2)))
        s._add(suffix, f, a, q)


def face(q, mat, fx, y0, y1, z0, z1, hc, tgt, dmax=0.3, sink=0.4, skip=None, gap=0.1):
    """Courses of facing blocks on the plane x=fx of frame q (normal +x, long axis y, up z). Block outer face lies in
    [fx, fx+dmax]; each block sinks `sink` into the core behind. Edges at the range ends stay flush so tiles abut."""
    n = max(1, round((z1 - z0) / hc))
    h = (z1 - z0) / n
    for c in range(n):
        za, zb = z0 + c * h, z0 + (c + 1) * h
        m = max(1, round((y1 - y0) / tgt))
        w = [rr(0.85, 1.15) for _ in range(m)]
        if c % 2 and m > 1:
            w = [0.5] + w[:m - 1] + [0.5]
        tot = sum(w)
        ys = [y0]
        for k in w:
            ys.append(ys[-1] + (y1 - y0) * k / tot)
        for i in range(len(w)):
            ya, yb = ys[i], ys[i + 1]
            if skip and skip(ya, yb, za, zb):
                continue
            ya2 = ya + (gap / 2 if i > 0 else 0)
            yb2 = yb - (gap / 2 if i < len(w) - 1 else 0)
            za2 = za + (gap / 2 if c > 0 else 0)
            zb2 = zb - (gap / 2 if c < n - 1 else 0)
            d = rr(0, dmax) if dmax else 0.0
            x0, x1 = fx - sink, fx + d
            q.box(mat, ((x0 + x1) / 2, (ya2 + yb2) / 2, (za2 + zb2) / 2), (x1 - x0, yb2 - ya2, zb2 - za2), 0)


# ------------------------------------------------------------------ curtain walls
def curtain(a, L, H, y_butt, seed):
    """Wall segment: thickness x (collider +-4), long axis y (+-L/2), z up from 0. Buttress, skirt and +X: the greybox
    Art sits on local +X only; the -X side gets the parapet, band and slit but no buttress or skirt."""
    global rng
    rng = random.Random(seed)
    p = P(a)
    T = H + 0.2
    zl = 9.4  # blocks start above the skirt on +X
    p.box('DarkStone', (0, 0, (T - 0.3) / 2), (8.2, L, T - 0.3), 0)  # core, 0.1 outside the 8-thick collider
    p.box('Cobble', (0, 0, T - 0.25), (8.3, L, 0.5), 0)  # walk slab, 0.05 proud of the core sides
    bw = 4.2  # buttress width along the wall
    bl, bh = y_butt - bw / 2, y_butt + bw / 2
    for sx in (1, -1):
        q = p if sx == 1 else p.at(rz=PI)
        if sx == 1:
            sk = lambda ya, yb, za, zb: zb < 26.0 and yb > bl - 0.1 and ya < bh + 0.1
            face(q, 'Stone', 4.2, -L / 2, L / 2, zl, T - 1.0, 3.2, 5.0, skip=sk)
        else:
            face(q, 'Stone', 4.2, -L / 2, L / 2, 0.0, T - 1.0, 3.2, 5.0)
        # lip + string band + corbel brackets + merlons
        q.box('Stone', (4.8, 0, T - 0.425), (1.7, L, 1.15), 0.12)
        q.box('Stone', (4.5, 0, T - 14.2), (1.0, L, 0.8), 0.12)
        nm = round(L / 4.6)
        pit = L / nm
        zb = T - 3.6
        prof = [(3.95, zb), (4.6, zb), (4.6, zb + 0.9), (5.1, zb + 0.9), (5.1, zb + 1.8), (5.6, zb + 1.8), (5.6, T - 0.8), (3.95, T - 0.8)]
        for i in range(nm):
            yc = -L / 2 + (i + 0.5) * pit
            q.ext('DarkStone', prof, yc - 1.1, yc + 1.1, 0.0)
            q.box('Stone', (4.85, yc, T + 1.55), (1.4, pit - 1.2, 3.2), 0.12)
        # arrow slit: stone frame with a dark slit proud of it
        ys = -(L * 0.27) * sx
        q.box('Stone', (4.5, ys, T - 8.0), (1.0, 1.9, 6.2), 0)
        q.box('Basalt', (4.9, ys, T - 8.0), (0.5, 0.9, 4.5), 0)
    # +X only: sloped skirt (in chunks) and one buttress
    prof = [(3.9, 0), (6.6, 0), (6.6, 1.2), (5.0, 8.6), (5.0, 9.4), (3.9, 9.4)]
    for lo, hi in ((-L / 2, bl), (bh, L / 2)):
        n = max(1, round((hi - lo) / 4.6))
        for i in range(n):
            ya, yb = lo + (hi - lo) * i / n, lo + (hi - lo) * (i + 1) / n
            end = (lo == -L / 2 and i == 0) or (hi == L / 2 and i == n - 1)
            k = 1.0 if end else rr(0.0, 0.12)
            pr = [(3.9, 0), (6.6 + k, 0), (6.6 + k, 1.2), (5.0 + k, 8.6), (5.0 + k, 9.4), (3.9, 9.4)]
            p.ext('DarkStone', pr, ya, yb, 0.0)
    p.ext('Stone', [(3.95, 0), (7.4, 0), (7.4, 10), (4.4, 26), (3.95, 26)], bl, bh, 0.15)
    p.box('DarkStone', (6.0, y_butt, 10.4), (3.6, bw + 0.5, 0.8), 0.1)  # plinth cap on the buttress base
    return T


# ------------------------------------------------------------------ gatehouse
def pillar(p):
    """One gate tower in its own frame: centre of the pillar footprint, inner (opening) face at local x=-4, outer +4."""
    p.box('DarkStone', (0.45, 0, 2.2), (8.9, 10.0, 4.4), 0)
    p.box('DarkStone', (0.3, 0, 5.2), (8.6, 9.4, 1.6), 0)
    p.box('DarkStone', (0.15, 0, 24.1), (7.9, 8.6, 40.2), 0)  # core z 4.0..44.2
    face(p, 'Stone', 4.2, -4.4, 4.4, 6.0, 41.8, 4.45, 4.4)
    face(p.at(rz=PI), 'Stone', 4.0, -4.4, 4.4, 6.0, 41.8, 4.45, 4.4, dmax=0.0)
    face(p.at(rz=PI / 2), 'Stone', 4.4, -3.8, 3.6, 6.0, 41.8, 4.45, 4.0)
    face(p.at(rz=-PI / 2), 'Stone', 4.4, -3.6, 3.8, 6.0, 41.8, 4.45, 4.0)
    for z in (14.0, 26.0, 38.0):  # string bands on the three outer faces
        p.box('Stone', (4.5, 0, z), (0.9, 10.0, 0.8), 0.08)
        for s in (1, -1):
            p.box('Stone', (0.4, s * 4.55, z), (8.8, 0.8, 0.8), 0.08)
    for s in (1, -1):  # arrow slits front and back
        for z in (20.0, 32.0):
            p.box('Stone', (0, s * 4.7, z), (1.9, 0.8, 6.0), 0)
            p.box('Basalt', (0, s * 5.03, z), (0.9, 0.26, 4.5), 0)
    p.box('DarkStone', (0.25, 0, 42.4), (8.5, 9.6, 1.2), 0)  # corbel steps under the tower head
    p.box('DarkStone', (0.45, 0, 43.5), (8.9, 10.0, 1.0), 0)
    p.box('Stone', (0.7, 0, 47.1), (9.4, 10.4, 6.2), 0.2)  # tower head z 44..50.2
    # gabled cap (ridge along the pillar-to-pillar axis) with tile ribs, ridge, finial
    q = p.at(rz=PI / 2)
    q.ext('DarkStone', [(-5.4, 50.05), (5.4, 50.05), (0.0, 57.25)], -5.6, 4.0, 0.0)
    th = math.atan2(7.2, 5.4)
    for s in (1, -1):
        for f in (0.2, 0.4, 0.6, 0.8):
            p.box('Stone', (0.8, s * 5.4 * (1 - f), 50.05 + 7.2 * f + 0.0), (9.2, 0.9, 0.3), 0, rx=-s * th)
    p.box('Stone', (0.8, 0, 57.1), (9.6, 0.9, 0.5), 0.08)
    p.cyl('Iron', (0.8, 0, 57.3), 0.25, 0.2, 3.4, 8)
    p.cyl('Gold', (0.8, 0, 59.9), 0.9, 0.15, 1.5, 10)


def gatehouse(a):
    global rng
    rng = random.Random(21)
    p = P(a)
    for sx in (1, -1):
        pillar(p.at((sx * 14, 0, 0), rz=0.0 if sx == 1 else PI))
    p.box('Stone', (0, 0, 47.0), (20.0, 8.8, 6.4), 0)  # lintel between the towers, z 43.8..50.2
    p.box('Stone', (0, 0, 49.9), (20.0, 10.0, 0.6), 0)  # (box tops at 50.2 via the cornice below)
    p.box('Stone', (0, 0, 44.4), (20.0, 9.6, 0.8), 0)  # lower moulding
    for s in (1, -1):
        for i in range(5):  # flat arch voussoirs: 5 wedges, keystone in the middle
            b0, b1 = -9.6 + 3.84 * i, -9.6 + 3.84 * (i + 1)
            t0, t1 = b0 * 1.12, b1 * 1.12
            hz = 0.0 if i != 2 else 0.4
            pts = [(b0, 45.4 - hz), (b1, 45.4 - hz), (t1, 49.0), (t0, 49.0)]
            a2 = P(a, p.m)
            a2.ext('Stone', pts, (4.2 if s > 0 else -4.8), (4.8 if s > 0 else -4.2), 0.0)
        for k in range(5):  # crenellations on the lintel top
            p.box('Stone', (-8.0 + 4.0 * k, s * 3.9, 51.7), (2.6, 1.2, 3.0), 0.12)
    return 50.2


# ------------------------------------------------------------------ watchtower
def edge_runs(gap):
    """Segments (lo, hi) of an edge t in [-10.9, 10.9] left after cutting the gap interval (g0, g1) or None."""
    if gap is None:
        return [(-10.9, 10.9)]
    g0, g1 = gap
    return [(lo, hi) for lo, hi in ((-10.9, g0), (g1, 10.9)) if hi - lo > 0.5]


def watchtower(a):
    global rng
    rng = random.Random(33)
    p = P(a)
    p.box('DarkStone', (0, 0, 0.75), (15.5, 15.5, 1.5), 0)
    p.cyl('DarkStone', (0, 0, 1.5), 7.0 * math.sqrt(2), 6.3 * math.sqrt(2), 8.0, 4, rz=PI / 4)
    p.box('DarkStone', (0, 0, 44.0), (12.2, 12.2, 85.0), 0)  # core z 1.5..86.0: 0.1 outside the 12-wide shaft
    z0, z1 = 9.5, 85.5
    n = round((z1 - z0) / 5.4)
    h = (z1 - z0) / n
    for c in range(n):
        for k in range(4):
            long_face = (k % 2 == 0) == (c % 2 == 0)
            r = 6.5 if long_face else 5.8
            face(p.at(rz=k * PI / 2), 'Stone', 6.2, -r, r, z0 + c * h, z0 + (c + 1) * h, 99.0, 4.2)
    for z in (22.08, 42.08, 62.08, 80.08):
        p.box('Stone', (0, 0, z), (13.2, 13.2, 1.0), 0.08)
        p.box('DarkStone', (0, 0, z - 0.9), (12.6, 12.6, 0.8), 0)
    for k in range(4):  # slits (not where a banner hangs: +Y and -X faces at the top)
        q = p.at(rz=k * PI / 2)
        for z in (28.08, 53.08, 73.08):
            if z > 70 and k in (1, 2):
                continue
            q.box('Stone', (6.4, 0, z), (0.9, 1.9, 6.2), 0)
            q.box('Basalt', (6.85, 0, z), (0.5, 0.9, 4.5), 0)
    for k in (1, 2):  # banners on +Y and -X
        q = p.at(rz=k * PI / 2)
        q.box('Cloth', (6.7, 0, 68.08), (0.3, 3.0, 9.0), 0)
        q.box('Gold', (6.7, 0, 72.8), (0.4, 4.2, 0.4), 0.05)
        for s in (1, -1):
            q.box('Gold', (6.4, s * 1.9, 72.8), (0.8, 0.3, 0.3), 0)
    # corbel table under the deck
    p.box('Cobble', (0, 0, 85.8), (14.0, 14.0, 1.0), 0.1)
    p.box('Stone', (0, 0, 86.8), (16.2, 16.2, 1.0), 0.1)
    p.box('DarkStone', (0, 0, 87.55), (17.4, 17.4, 0.5), 0)
    for k in range(4):
        q = p.at(rz=k * PI / 2)
        for s in (1, -1):
            q.ext('Stone', [(5.9, 82.7), (6.9, 85.5), (5.9, 85.5)], s * 3.5 - 0.7, s * 3.5 + 0.7, 0.0)
    # deck: planks, top exactly at z=90
    for i in range(9):
        x0, x1 = -11.2 + 22.4 * i / 9, -11.2 + 22.4 * (i + 1) / 9
        p.box('Timber', ((x0 + x1) / 2, 0, 88.9), (x1 - x0, 22.4, 2.2), 0.06)
    for k in range(4):  # fascia boards hanging off the deck edge (not at the vent landing on +X)
        q = p.at(rz=k * PI / 2)
        for lo, hi in ([(-11.4, -5.6), (5.6, 11.4)] if k == 0 else [(-11.4, 11.4)]):
            q.box('Timber', (11.25, (lo + hi) / 2, 88.8), (0.5, hi - lo, 1.2), 0.05)
    # parapet (timber rail) with gaps at the vent landing (+X, |y|<5.6) and the stair landing (-X side y<-7.6, -Y side x<-7.6)
    posts = set()
    for k, gap in ((0, (-5.6, 5.6)), (1, None), (2, (-10.9, -7.6)), (3, (-10.9, -7.6))):
        q = p.at(rz=k * PI / 2)
        for lo, hi in edge_runs(gap):
            if k == 2:  # frame rz=PI: local y = -world y, so the gap interval mirrors
                lo, hi = -hi, -lo
            np_ = max(1, math.ceil((hi - lo) / 3.6))
            for j in range(np_ + 1):
                t = lo + (hi - lo) * j / np_
                q.box('Timber', (10.9, t, 91.7), (0.5, 0.5, 3.4), 0.05)
            for z, sz in ((93.3, 0.45), (91.3, 0.3)):
                q.box('Timber', (10.9, (lo + hi) / 2, z), (0.45, hi - lo, sz), 0.04)
    # roof on posts
    for (x, y) in ((11.7, 11.7), (11.7, -11.7), (-11.7, 11.7), (-6.5, -11.7)):
        p.box('Wood', (x, y, 93.55), (1.2, 1.2, 11.1), 0.08)
    for y in (-11.7, 11.7):
        p.box('Wood', (0, y, 99.38), (25.5, 0.9, 0.8), 0.06)
    q = p.at(rz=PI / 2)
    q.ext('DarkStone', [(-13.8, 99.88), (13.8, 99.88), (0.0, 107.88)], -13.5, 13.5, 0.0)
    th = math.atan2(8.0, 13.8)
    for s in (1, -1):
        for f in (0.15, 0.3, 0.45, 0.6, 0.75, 0.9):
            p.box('Stone', (0, s * 13.8 * (1 - f), 99.88 + 8.0 * f), (26.6, 1.1, 0.3), 0, rx=-s * th)
    p.box('Basalt', (0, 0, 108.0), (28.0, 1.4, 0.9), 0.08)
    p.cyl('Iron', (0, 0, 108.4), 0.25, 0.2, 4.6, 8)
    p.ext('Cloth', [(0.2, 111.0), (3.2, 110.2), (0.2, 109.2)], -0.1, 0.1, 0.0)
    return 90.0


# ------------------------------------------------------------------ camp props
def campfire(a):
    global rng
    rng = random.Random(8)
    p = P(a)
    p.cyl('Ash', (0, 0, 0), 1.9, 1.7, 0.25, 12)
    p.ico = None
    for k in range(6):
        ang = k * PI / 3 + rr(-0.05, 0.05)
        s = rr(1.5, 1.85)
        p.box('Rock', (2.2 * math.cos(ang), 2.2 * math.sin(ang), 0.5), (s, rr(1.4, 1.7), 1.0), 0.28, rz=ang + rr(-0.3, 0.3))
    for y in (-0.55, 0.55):
        p.beam('Bark', (-1.6, y, 0.55), (1.6, y + rr(-0.1, 0.1), 0.55), 0.36, 8)
    for x in (-0.55, 0.55):
        p.beam('Bark', (x, -1.6, 1.2), (x + rr(-0.1, 0.1), 1.6, 1.2), 0.36, 8)
    for k in range(4):  # kindling leaning in the middle
        ang = k * PI / 2 + 0.6
        p.beam('Bark', (0.6 * math.cos(ang), 0.6 * math.sin(ang), 0.3), (0.1 * math.cos(ang), 0.1 * math.sin(ang), 1.9), 0.12, 6)
    return 1.9


def logseat(a):
    global rng
    rng = random.Random(9)
    p = P(a)
    r, zt = 0.9, 1.6
    pts = [(r * math.cos(PI + PI * i / 14), zt + r * math.sin(PI + PI * i / 14)) for i in range(15)]
    q = p.at(rz=PI / 2)  # log along world X: local y -> world -x
    q.ext('Bark', pts, -3.0, 3.0, 0.05)
    for s in (1, -1):
        q.ext('Wood', [(u * 0.93, zt - 0.7 + (v - zt) * 0.93 + 0.7 - 0.0) for u, v in pts], s * 3.0 - 0.0 if False else (2.85 if s > 0 else -3.15), (3.15 if s > 0 else -2.85), 0.0)
    for x in (-1.9, 1.9):
        p.cyl('Wood', (x, 0, 0), 0.5, 0.42, 0.95, 8)
    for x, ang in ((-0.9, 0.6), (1.1, 2.4)):
        p.box('Bark', (x, 0.85 * math.cos(ang), 0.95), (0.45, 0.3, 0.35), 0.06, rz=ang)
    return zt


# ------------------------------------------------------------------ layout, check, export, render
LAYOUT = [
    ("CurtainWall_A", lambda a: curtain(a, 27.5, 44.0, 3.0, 41), (0, 0, 0)),
    ("CurtainWall_B", lambda a: curtain(a, 20.3, 70.4, 0.0, 42), (40, 0, 0)),
    ("Gatehouse_A", gatehouse, (100, 0, 0)),
    ("Watchtower_A", watchtower, (190, 0, 0)),
    ("Campfire_A", campfire, (250, 0, 0)),
    ("LogSeat_A", logseat, (280, 0, 0)),
]


def bbox(objs, org):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))) - Vector(org)
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts))) - Vector(org)
    return lo, hi


def main():
    reset()
    objs, per = [], {}
    for name, fn, org in LAYOUT:
        a = Asset(name, org)
        fn(a)
        mine = a.finish()
        per[name] = (mine, org)
        objs += mine
    fails = check(objs)
    for name, (mine, org) in per.items():
        lo, hi = bbox(mine, org)
        tot = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in mine)
        parts = ", ".join(f"{o.name.split('_')[-1]}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for o in mine)
        print(f"ASSET {name}: tris={tot} [{parts}] roblox bbox X {lo.x:.2f}..{hi.x:.2f}  H {lo.z:.2f}..{hi.z:.2f}  Z {-hi.y:.2f}..{-lo.y:.2f}")
    export_glb(objs, "frontier_kit.glb")
    return objs, per


def shoot(per, name, elev, azim, lens=40, scale=1.55):
    mine, org = per[name]
    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.hide_render = o not in mine
    lo, hi = bbox(mine, org)
    org = Vector(org)
    dim = max(hi.x - lo.x, (hi.y - lo.y) * 0.8, (hi.z - lo.z) * 1.25)
    render(f"frontier_kit_{name}.png", target=org + (lo + hi) / 2, distance=dim * scale + 6, elev_deg=elev, azim_deg=azim, lens=lens, size=(1000, 900))


if __name__ == "__main__":
    objs, per = main()
    if "--norender" not in sys.argv:
        for o in objs:
            o.hide_render = False
        render("frontier_kit_overview.png", target=(150, 0, 45), distance=420, elev_deg=25, azim_deg=18, lens=40, size=(1800, 900))
        shoot(per, "CurtainWall_A", 20, 65)
        shoot(per, "CurtainWall_B", 20, 65)
        shoot(per, "Gatehouse_A", 15, 20)
        shoot(per, "Watchtower_A", 18, 35)
        shoot(per, "Campfire_A", 22, 30, scale=1.4)
        shoot(per, "LogSeat_A", 22, 30, scale=1.4)

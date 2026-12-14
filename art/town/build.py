"""Town kit: houses A-E, Tower_A, Gate_A, Bridge_A, Stair_A, Wall_A, Balustrade_A (mythic medieval stone and timber).
Run: blender -b --python art/town/build.py   Output: art/export/town.glb, art/renders/town_*.png
Front of every building faces Blender -Y (Roblox +Z). Local wall frame: outer face y=0, inward +y."""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

PI = math.pi
rng = random.Random(11)
LOD = False  # set per asset in main(): houses and tower skip bevels on thin pieces and bevel only long edges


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

    def box(s, suffix, c, size, bevel=0.25, rx=0.0, ry=0.0, rz=0.0, j=0.0, lb=False):
        if j:
            rx, ry, rz = rx + rr(-j, j), ry + rr(-j, j), rz + rr(-j, j)
            size = (size[0] * (1 + rr(-j, j) * 2), size[1], size[2])

        if LOD and bevel:
            bevel, lb = (0 if min(size) < 1.2 else bevel), True

        if LOD:  # remember the solid so faces buried inside it can be culled (cull_buried)
            b = min(bevel, min(size) * 0.45) if bevel > 0.02 else 0.0
            s.a.solids.append(((s.m @ Matrix.Translation(Vector(c)) @ rot(rx, ry, rz)).inverted(), [z / 2 - b for z in size], b))

        def f(bm):
            v = bmesh.ops.create_cube(bm, size=1.0)["verts"]
            bmesh.ops.scale(bm, vec=Vector(size), verts=v)
            b = min(bevel, min(size) * 0.45)
            if b > 0.02:
                if lb:  # bevel only the 4 edges along the longest axis (cheap beam look)
                    ax = max(range(3), key=lambda i: size[i])
                    es = [e for x in v for e in x.link_edges if all(abs(e.verts[0].co[i] - e.verts[1].co[i]) < 1e-6 for i in range(3) if i != ax)]
                    bmesh.ops.bevel(bm, geom=list(set(es)), offset=b, segments=1, affect='EDGES', clamp_overlap=True)
                else:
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


def arc_pts(cx, cz, r, a0, a1, n):
    """n+1 points from angle a0 to a1."""
    return [(cx + r * math.cos(a0 + (a1 - a0) * k / n), cz + r * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]


def arch(p, mat, cx, zc, r_in, r_out, y0, y1, n, a0=0.0, a1=PI, skip=(), alt=0.0, bevel=0.12, jit=0.03):
    """Ring of voussoir wedges around (cx, zc) in the frame's x-z plane."""
    if LOD:
        bevel = 0.0
    for i in range(n):
        if i in skip:
            continue
        t0 = a0 + (a1 - a0) * i / n + 0.008
        t1 = a0 + (a1 - a0) * (i + 1) / n - 0.008
        ro = r_out + (alt if i % 2 else 0.0) + rr(-jit, jit) * r_out
        pts = [(cx + r_in * math.cos(t0), zc + r_in * math.sin(t0)), (cx + ro * math.cos(t0), zc + ro * math.sin(t0)),
               (cx + ro * math.cos(t1), zc + ro * math.sin(t1)), (cx + r_in * math.cos(t1), zc + r_in * math.sin(t1))]
        p.ext(mat, pts, y0, y1, bevel)


# ------------------------------------------------------------------ walls, windows, doors
def wall(p, mat, L, H, t, ops, off=0.0):
    """Solid wall (x along wall centred at off, outer face y=0, inward +y) with recessed openings."""
    cur = off - L / 2
    end = off + L / 2

    def full(a, b):
        if b - a > 0.01:
            p.box(mat, ((a + b) / 2, t / 2, H / 2), (b - a, t, H), 0)
    for o in sorted(ops, key=lambda o: o['x']):
        x0, x1, rc, zb = o['x'] - o['w'] / 2, o['x'] + o['w'] / 2, o['rc'], o['zb']
        zt = zb + o['h']
        full(cur, x0)
        p.box(mat, (o['x'], (rc + t) / 2, H / 2), (o['w'], t - rc, H), 0)
        if o['kind'] in ('door', 'dbl'):
            zs = zt - o['w'] / 2
            pts = [(x0, H), (x1, H), (x1, zs)] + arc_pts(o['x'], zs, o['w'] / 2, 0, PI, 8)[1:-1] + [(x0, zs)]
            p.ext(mat, pts, 0, rc, 0)
        else:
            if zb > 0.01:
                p.box(mat, (o['x'], rc / 2, zb / 2), (o['w'], rc, zb), 0)
            if H - zt > 0.01:
                p.box(mat, (o['x'], rc / 2, (zt + H) / 2), (o['w'], rc, H - zt), 0)
        cur = x1
    full(cur, end)


def window(q, o, shut=True):
    x, w, h, zb, rc = o['x'], o['w'], o['h'], o['zb'], o['rc']
    q.box('Glow', (x, rc - 0.12, zb + h / 2), (w - 0.3, 0.16, h - 0.3), 0)
    q.box('Timber', (x, rc - 0.25, zb + h / 2), (0.28, 0.4, h - 0.2), 0)
    q.box('Timber', (x, rc - 0.25, zb + h * 0.55), (w - 0.2, 0.4, 0.28), 0)
    q.box('Timber', (x, -0.1, zb + h + 0.3), (w + 1.5, 0.8, 0.7), 0.14, j=0.01, lb=True)
    q.box('Timber', (x, -0.4, zb - 0.25), (w + 2.0, 1.3, 0.5), 0)
    for sx in (-1, 1) if shut or not LOD else ():  # jambs only where shutters sit beside them
        q.box('Timber', (x + sx * (w / 2 + 0.1), -0.1, zb + h / 2), (0.55, 0.8, h + 0.1), 0, j=0.01)
    if shut:
        for sx in (-1, 1):
            sw = w / 2 - 0.15
            hinge = x + sx * (w / 2 + 0.4)
            qq = q.at((hinge, 0.05, 0), rz=-sx * rr(0.12, 0.3))
            qq.box('Timber', (sx * sw / 2, 0, zb + h / 2), (sw, 0.28, h), 0)
            if not LOD:
                qq.box('Timber', (sx * sw / 2, -0.12, zb + h / 2), (0.14, 0.12, h - 0.4), 0)


def deco_window(q, x, z, w, h):
    """Proud framed window (gables, turrets): frame + warm pane."""
    q.box('Glow', (x, -0.12, z), (w, 0.2, h), 0)
    q.box('Timber', (x, -0.3, z), (0.26, 0.3, h), 0)
    q.box('Timber', (x, -0.3, z + h * 0.05), (w, 0.3, 0.26), 0)
    q.box('Timber', (x, -0.3, z + h / 2 + 0.3), (w + 1.2, 0.7, 0.6), 0.12)
    q.box('Timber', (x, -0.5, z - h / 2 - 0.25), (w + 1.8, 1.0, 0.5), 0.12)
    for sx in () if LOD else (-1, 1):
        q.box('Timber', (x + sx * (w / 2 + 0.2), -0.3, z), (0.5, 0.7, h + 0.1), 0.1)


def door(q, o):
    x, w, rc = o['x'], o['w'], o['rc']
    zt = o['zb'] + o['h']
    zs = zt - w / 2
    n = 7 if o['kind'] == 'door' else 9
    arch(q, 'DarkStone', x, zs, w / 2, w / 2 + 1.35, -0.55, 1.0, n, alt=0.35, bevel=0.15)
    hk = zs / 3
    for sx in (-1, 1):
        for k in range(3):
            q.box('DarkStone', (x + sx * (w / 2 + 0.7 + rr(-0.05, 0.05)), 0.2, hk * (k + 0.5)), (1.4 + (0.25 if k % 2 else 0), 1.5, hk - 0.06), 0.15)
    q.box('Stone', (x, -0.45, zs + w / 2 + 1.7), (1.7, 1.4, 1.5), 0.2)
    q.box('Stone', (x, -1.1, 0.22), (w + 1.6, 2.4, 0.45), 0.15)
    pts = [(x - w / 2 + 0.1, 0), (x + w / 2 - 0.1, 0), (x + w / 2 - 0.1, zs)] + arc_pts(x, zs, w / 2 - 0.1, 0, PI, 8)[1:-1] + [(x - w / 2 + 0.1, zs)]
    q.ext('Wood', pts, rc - 0.7, rc - 0.1, 0.0)
    for k in range(3):
        q.box('Timber', (x, rc - 0.82, 1.4 + k * zs / 3.1), (w - 0.6, 0.25, 0.45), 0.08)
    if o['kind'] == 'dbl':
        q.box('Timber', (x, rc - 0.82, zs / 2), (0.35, 0.28, zs), 0.05)
    for sx in (-1, 1):
        q.box('Iron', (x + sx * w * 0.2, rc - 0.95, zs * 0.28), (w * 0.34, 0.16, 0.3), 0.04)
        q.box('Iron', (x + sx * w * 0.2, rc - 0.95, zs * 0.72), (w * 0.34, 0.16, 0.3), 0.04)
    q.box('Iron', (x + (0.5 if o['kind'] == 'dbl' else w * 0.3), rc - 0.95, zs * 0.5), (0.5, 0.2, 0.5), 0.08)


def book(q, x, z, s=1.0):
    """Small Gold open-book plaque on a wall frame (outward -y)."""
    q.box('Timber', (x, -0.1, z), (3.0 * s, 0.4, 2.5 * s), 0.14)
    for sx in (-1, 1):
        q.box('Gold', (x + sx * 0.68 * s, -0.42 * s, z), (1.35 * s, 0.22 * s, 1.85 * s), 0.07, rz=sx * 0.3)
        q.box('Gold', (x + sx * 0.7 * s, -0.25 * s, z - 0.05), (1.5 * s, 0.15 * s, 2.0 * s), 0.05, rz=sx * 0.3)
    q.box('Gold', (x, -0.28 * s, z), (0.22 * s, 0.35 * s, 2.0 * s), 0.05)


def mk_ops(L, spec, lvl, off=0.0):
    """Bays from a spec string (W window, s small window, D door, K double door, F french door, P plaque, . blank)."""
    wt = [1.6 if c == 'K' else 1.0 for c in spec]
    tot = sum(wt) or 1
    ops, bays, x = [], [], -L / 2
    for c, wgt in zip(spec, wt):
        bw = L * wgt / tot
        cx = x + bw / 2
        zb = 3.4 if lvl == 0 else 2.4
        if c == 'W':
            ops.append(dict(kind='win', x=cx, w=3.4, h=4.8 if lvl == 0 else 4.6, zb=zb, rc=0.6))
        elif c == 's':
            ops.append(dict(kind='win', x=cx, w=2.6, h=3.4, zb=zb + 0.6, rc=0.6))
        elif c == 'F':
            ops.append(dict(kind='win', x=cx, w=3.8, h=7.4, zb=0.5, rc=0.6))
        elif c == 'D':
            ops.append(dict(kind='door', x=cx, w=5.4, h=8.6, zb=0, rc=1.4))
        elif c == 'K':
            ops.append(dict(kind='dbl', x=cx, w=8.8, h=9.2, zb=0, rc=1.4))
        bays.append((x + off, x + bw + off, c))
        x += bw
    for o in ops:
        o['x'] += off
    return ops, bays


def storey(p, w, d, z0, H, t, spec, lvl, mat, timber, shut=True, skip=(), side_over=None, plaque_s=1.0):
    q0 = p.at((0, 0, z0))
    S = {'front': (0, -d / 2, 0, w), 'back': (0, d / 2, PI, w), 'left': (-w / 2, 0, -PI / 2, d - 2 * t), 'right': (w / 2, 0, PI / 2, d - 2 * t)}
    out = {}
    for nm, (cx, cy, rz, L) in S.items():
        if nm in skip:
            continue
        off = 0.0
        if side_over and nm in side_over:
            off, L = side_over[nm]
        q = q0.at((cx, cy, 0), rz=rz)
        ops, bays = mk_ops(L, spec.get(nm, ''), lvl, off)
        wall(q, mat, L, H, t, ops, off)
        for o in ops:
            if o['kind'] == 'win':
                window(q, o, shut and nm == 'front')
            else:
                door(q, o)
        for (b0, b1, c) in bays:
            if c == 'P':
                book(q, (b0 + b1) / 2, H / 2 + 0.3, plaque_s)
        if timber:
            if nm in ('front', 'back') or True:
                q.box('Timber', (off, -0.1, 0.45), (L, 0.9, 0.9), 0.15, lb=True)
                q.box('Timber', (off, -0.1, H - 0.45), (L, 0.9, 0.9), 0.15, lb=True)
            for (b0, b1, c) in bays[1:]:
                q.box('Timber', (b0, -0.1, H / 2), (0.8, 0.9, H), 0.14, j=0.008, lb=True)
            for (b0, b1, c) in bays:
                if c == '.' and b1 - b0 > 3:
                    dx, dz = b1 - b0 - 0.8, H - 1.8
                    al, ln = math.atan2(dz, dx), math.hypot(dx, dz)
                    for sg in (-1, 1):
                        q.box('Timber', ((b0 + b1) / 2, -0.15, H / 2), (ln, 0.6, 0.55), 0, ry=sg * al)
        out[nm] = (q, ops, bays, L, off)
    return out


def corner_posts(p, w, d, z0, H):
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box('Timber', (sx * w / 2, sy * d / 2, z0 + H / 2), (1.4, 1.4, H), 0.25, j=0.006, lb=True)


def ground_extras(p, w, d, Hg, t, doors, skip=()):
    """Plinth (skipping doors), quoins, string course. doors: {side: [(x, halfwidth)]}."""
    S = {'front': (0, -d / 2, 0, w + 1.2, 0.6), 'back': (0, d / 2, PI, w + 1.2, 0.6),
         'left': (-w / 2, 0, -PI / 2, d, 0.55), 'right': (w / 2, 0, PI / 2, d, 0.55)}
    for nm, (cx, cy, rz, L, pr) in S.items():
        q = p.at((cx, cy, 0), rz=rz)
        cur = -L / 2
        for gx, gh in sorted(doors.get(nm, [])) + [(L / 2 + 1, 0)]:
            b = min(gx - gh, L / 2)
            if b > cur:
                q.box('DarkStone', ((cur + b) / 2, -pr / 2 + 0.4, 0.8), (b - cur, pr + 0.8, 1.6), 0.0 if LOD else 0.3)
            cur = gx + gh
    for sx in (-1, 1):
        for sy in (-1, 1):
            if (sx, sy) in skip:
                continue
            for i in range(3):
                a, b = (2.9, 1.9) if i % 2 == 0 else (1.9, 2.9)
                z = 1.6 + (Hg - 1.6) * (i + 0.5) / 3
                hc = (Hg - 1.6) / 3 - 0.05
                p.box('Stone', (sx * (w / 2 - a / 2), sy * d / 2, z), (a, 0.75, hc), 0.2, j=0.01, lb=True)
                p.box('Stone', (sx * w / 2, sy * (d / 2 - b / 2), z), (0.75, b, hc), 0.2, j=0.01, lb=True)
    p.box('Stone', (0, 0, Hg + 0.4), (w + 1.0, d + 1.0, 0.8), 0.25)


def jetty(p, w, d, z, j, nf, ns, th=1.2):
    """Projecting floor beam at z with corbel brackets under it. Returns new footprint."""
    W, D = w + 2 * j, d + 2 * j
    p.box('Timber', (0, 0, z + th / 2), (W + 0.3, D + 0.3, th), 0.3)
    if j > 0.9:
        for nm, (cx, cy, rz, L, n) in {'front': (0, -d / 2, 0, w, nf), 'back': (0, d / 2, PI, w, nf),
                                       'left': (-w / 2, 0, -PI / 2, d, ns), 'right': (w / 2, 0, PI / 2, d, ns)}.items():
            for i in range(n + 1):
                x = -L / 2 + 1.2 + (L - 2.4) * i / n
                q2 = p.at((cx, cy, z)).at((0, 0, 0), rz=rz).at((x, 0, 0), rz=-PI / 2)
                q2.ext('Timber', [(0, -j * 1.1), (0, 0), (j + 0.1, 0)], -0.4, 0.4, 0.0)
    return W, D


# ------------------------------------------------------------------ roofs
def roof(p, mat, S, L, ze, pitch_deg, oh=2.6, gov=2.2, th=1.2, rows=5, gable=True, plaster='Plaster', gwin=True, c=(0, 0, 0), bs=1.0):
    """Gable roof, ridge along local y. S = wall span (x), L = wall length (y); eave line passes (+-S/2, ze)."""
    pt = math.radians(pitch_deg)
    tp, cp, sp = math.tan(pt), math.cos(pt), math.sin(pt)
    X, tv, hr = S / 2 + oh, th / cp, (S / 2) * tp
    Lt = L + 2 * gov
    zl = -oh * tp
    q = p.at(c).at((0, 0, ze))
    q.ext(mat, [(-X, zl), (0, hr), (X, zl), (X, zl + tv), (0, hr + tv), (-X, zl + tv)], -Lt / 2, Lt / 2, 0.22)
    Ls = X / cp
    for sg in (-1, 1):
        for k in range(rows):
            u = (k + 0.5) * Ls / rows
            ln = Ls / rows * 1.22
            cx, cz = sg * (X - u * cp), zl + tv + u * sp
            q.box(mat, (cx + sg * 0.17 * sp, 0, cz + 0.17 * cp), (ln, Lt - 0.5 - rr(0, 0.6), 0.5 + 0.22 * (k % 2)), 0.18, ry=sg * pt, j=0.004)
        mx, mz = sg * X / 2, (zl + hr) / 2 + tv / 2
        for sy in (-1, 1):
            q.box('Timber', (mx, sy * (Lt / 2 + 0.05), mz), (X / cp + 1.0, 0.55 * bs, 1.7 * bs), 0.14 * bs, ry=sg * pt, lb=True)
    q.box('Timber', (0, 0, hr + tv + 0.1), (1.4 * bs, Lt + 0.6, 1.1 * bs), 0.25 * bs, lb=True)
    if gable:
        for sy in (-1, 1):
            q2 = q.at((0, sy * L / 2, 0), rz=0 if sy < 0 else PI)
            q2.ext(plaster, [(-S / 2, -0.4), (S / 2, -0.4), (0, hr)], 0, 1.6, 0.0)
            q2.box('Timber', (0, -0.15, hr / 2 - 0.2), (0.8, 0.8, hr - 0.4), 0.15)
            q2.box('Timber', (0, -0.15, hr * 0.28), (S * 0.62, 0.8, 0.7), 0.15)
            if gwin and hr > 7:
                deco_window(q2, 0, hr * 0.28 + 3.2, 2.6, 3.0)
    return hr + tv


def chimney(p, x, y, z0, z1):
    p.box('Stone', (x, y, (z0 + z1) / 2), (3.3, 2.8, z1 - z0), 0.3, j=0.006)
    p.box('DarkStone', (x, y, z1 - 2.2), (3.7, 3.2, 0.5), 0.15)
    p.box('Stone', (x, y, z1 + 0.35), (4.0, 3.5, 0.8), 0.25)
    p.box('Iron', (x, y, z1 + 0.9), (3.5, 3.0, 0.35), 0.1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box('Iron', (x + sx * 1.4, y + sy * 1.15, z1 + 1.5), (0.45, 0.45, 1.0), 0.05)
    p.box('Iron', (x, y, z1 + 2.05), (3.5, 3.0, 0.3), 0.08)


def dormer(rp, ys, pitch_deg, S_roof, wd=5.6, hd=6.4, th=1.2):
    """Dormer on the +x slope of a roof frame rp (origin: ridge centre line at eave plane z=0), at ridge position ys."""
    pt = math.radians(pitch_deg)
    xs = S_roof / 2 - 4.2
    zsurf = (S_roof / 2 - xs) * math.tan(pt) + th / math.cos(pt)
    q = rp.at((xs, ys, zsurf - 1.4), rz=PI / 2)
    t = 2.0
    ops = [dict(kind='win', x=0, w=2.8, h=3.0, zb=2.3, rc=0.6)]
    wall(q, 'Plaster', wd, hd, t, ops, 0)
    for sx in (-1, 1):
        q.box('Plaster', (sx * (wd / 2 - 0.4), 5.0, hd / 2), (0.8, 10.0, hd), 0)
    window(q, ops[0], True)
    for sx in (-1, 1):
        q.box('Timber', (sx * wd / 2, -0.1, hd / 2), (0.8, 0.9, hd), 0.14)
    q.box('Timber', (0, -0.1, 0.45), (wd, 0.9, 0.9), 0.14)
    roof(q, 'Roof', wd, 8.0, hd, 45, oh=1.0, gov=1.0, th=1.0, rows=3, gable=True, gwin=False, c=(0, 4.0 - 0.0, 0), bs=0.55)


# ------------------------------------------------------------------ houses
def house_A(a):
    p = P(a)
    w, d, Hg, t = 26, 20, 10.2, 2.2
    storey(p, w, d, 0, Hg, t, {'front': 'WDW', 'back': 'WWW', 'left': 'WW', 'right': 'sW'}, 0, 'Stone', False, shut=False)
    ground_extras(p, w, d, Hg, t, {'front': [(0, 2.7 + 1.5)]})
    j = 1.8
    W, D = jetty(p, w, d, Hg + 0.8, j, 3, 2)
    z0 = Hg + 0.8 + 1.2
    Hu = 9.6
    storey(p, W, D, z0, Hu, t, {'front': 'WPW', 'back': 'W.W', 'left': 'W.', 'right': '.W'}, 1, 'Plaster', True)
    corner_posts(p, W, D, z0, Hu)
    ze = z0 + Hu
    p.box('Timber', (0, 0, ze - 0.1), (W + 0.7, D + 0.7, 0.8), 0.2)
    rp = p.at((0, 0, ze), rz=-PI / 2)
    h = roof(rp, 'Roof', D, W, 0, 48, oh=2.6, gov=2.2)
    dormer(rp, -6.0, 48, D)
    dormer(rp, 6.0, 48, D)
    chimney(p, 7.0, 3.0, ze + 4.0, ze + h + 5.5)
    return ze + h


def house_B(a):
    p = P(a)
    w, d, Hg, t = 18, 16, 10.2, 2.0
    storey(p, w, d, 0, Hg, t, {'front': 'DW', 'back': 'WW', 'left': 'W', 'right': 'W'}, 0, 'Stone', False, shut=False)
    ground_extras(p, w, d, Hg, t, {'front': [(-4.5, 2.7 + 1.5)]})
    W, D = jetty(p, w, d, Hg + 0.8, 1.6, 2, 2)
    z1 = Hg + 2.0
    H1 = 9.0
    storey(p, W, D, z1, H1, t, {'front': 'WW', 'back': 'WW', 'left': 'W', 'right': '.'}, 1, 'Plaster', True)
    corner_posts(p, W, D, z1, H1)
    W2, D2 = jetty(p, W, D, z1 + H1, 0.55, 2, 2)
    z2 = z1 + H1 + 1.2
    H2 = 8.6
    storey(p, W2, D2, z2, H2, t, {'front': 'FP', 'back': 'WW', 'left': '.', 'right': 'W'}, 1, 'Plaster', True, plaque_s=0.8)
    corner_posts(p, W2, D2, z2, H2)
    # balcony in front of the french door (front bay 0 of the top floor)
    bx = -W2 / 4
    by = -D2 / 2
    bq = p.at((bx, by, z2))
    bq.box('Timber', (0, -1.7, 0.4), (7.0, 3.6, 0.8), 0.2)
    for sx in (-1, 1):
        bq.box('Timber', (sx * 2.7, -1.0, -1.0), (0.7, 0.8, 3.0), 0.12, rx=0.0)
        q2 = bq.at((sx * 2.9, -0.2, -0.1), rz=-PI / 2)
        q2.ext('Timber', [(0, -2.0), (0, 0), (3.2, 0)], -0.3, 0.3, 0.0)
    rail_h = 3.4

    def rail_run(c0, c1, y0, y1):
        rq = bq
        n = int(max(abs(c1 - c0), abs(y1 - y0)) / 1.1)
        for i in range(n + 1):
            f = i / n
            rq.box('Timber', (c0 + (c1 - c0) * f, y0 + (y1 - y0) * f, 0.8 + (rail_h - 0.8) / 2), (0.34, 0.34, rail_h - 0.8 - 0.4), 0.05)
        ln = math.hypot(c1 - c0, y1 - y0)
        ang = math.atan2(y1 - y0, c1 - c0)
        mx, my = (c0 + c1) / 2, (y0 + y1) / 2
        rq.box('Timber', (mx, my, 0.8 + rail_h - 0.55), (ln + 0.5, 0.7, 0.55), 0.14, rz=ang)
        rq.box('Timber', (mx, my, 1.0), (ln, 0.6, 0.4), 0.1, rz=ang)
    rail_run(-3.3, 3.3, -3.4, -3.4)
    rail_run(-3.3, -3.3, -3.4, -0.4)
    rail_run(3.3, 3.3, -3.4, -0.4)
    for sx in (-1, 1):
        for yy in (-3.4, -0.4):
            bq.box('Timber', (sx * 3.3, yy, 0.8 + rail_h / 2 - 0.3), (0.8, 0.8, rail_h - 0.2), 0.14)
    ze = z2 + H2
    p.box('Timber', (0, 0, ze - 0.1), (W2 + 0.7, D2 + 0.7, 0.8), 0.2)
    h = roof(p, 'Roof', W2, D2, ze, 60, oh=2.4, gov=2.2, rows=6)
    chimney(p, 5.0, 0, ze + 6.0, ze + h * 0.9 + 3.0)
    return ze + h


def cone_roof(p, mat, c, r, h, courses=6, segs=16):
    ch = h / courses
    for k in range(courses):
        r1 = r * (1 - k / courses * 0.96) + 0.0
        r2 = r * (1 - (k + 1.35) / courses * 0.96)
        p.cyl(mat, (c[0], c[1], c[2] + k * ch), r1, max(r2, 0.15), ch * 1.5, segs, rz=PI / segs)


def house_C(a):
    p = P(a)
    t, Hg, j, Hu = 2.2, 10.2, 1.8, 9.6
    # wing B (tall, runs front to back) and wing A (to the right, front)
    bw, bd, bx = 15, 24, -6.5
    aw, ad, ax, ay = 13, 14, 7.5, -5.0
    pb = p.at((bx, 0, 0))
    pa = p.at((ax, ay, 0))
    storey(pb, bw, bd, 0, Hg, t, {'front': 'sD', 'back': 'W', 'left': 'WW', 'right': 'WW'}, 0, 'Stone', False, shut=False,
           side_over={'right': (7.0, 10.0)})
    storey(pa, aw, ad, 0, Hg, t, {'front': 'WW', 'back': 'W', 'right': 'WW'}, 0, 'Stone', False, shut=False, skip=('left',))
    ground_extras(pb, bw, bd, Hg, t, {'front': [(3.0, 4.2)]}, skip=((1, 1),))
    ground_extras(pa, aw, ad, Hg, t, {}, skip=((-1, -1), (-1, 1)))
    zb_ = Hg + 0.8
    Wb, Db = jetty(pb, bw, bd, zb_, j, 2, 3)
    Wa, Da = jetty(pa, aw, ad, zb_, j, 2, 2)
    z0 = zb_ + 1.2
    storey(pb, Wb, Db, z0, Hu, t, {'front': 'WW', 'back': 'W', 'left': 'WW', 'right': 'WW'}, 1, 'Plaster', True, side_over={'right': (7.0, 10.0)})
    storey(pa, Wa, Da, z0, Hu, t, {'front': 'WP', 'back': 'W', 'right': 'WW'}, 1, 'Plaster', True, skip=('left',))
    corner_posts(pb, Wb, Db, z0, Hu)
    corner_posts(pa, Wa, Da, z0, Hu)
    ze = z0 + Hu
    pb.box('Timber', (0, 0, ze - 0.1), (Wb + 0.7, Db + 0.7, 0.8), 0.2)
    pa.box('Timber', (0, 0, ze - 0.1), (Wa + 0.7, Da + 0.7, 0.8), 0.2)
    h1 = roof(pa.at((0, 0, 0), rz=-PI / 2), 'RoofRed', Da, Wa, ze, 50, oh=2.4, gov=2.2)
    h2 = roof(pb, 'Roof', Wb, Db, ze, 50, oh=2.4, gov=2.2)
    chimney(pb, 0.0, 6.0, ze + 5.5, ze + h2 + 5.0)
    # round corner turret at the outer front-left corner
    tx, ty = bx - bw / 2, -bd / 2
    tp = p.at((tx, ty, 0))
    tp.cyl('DarkStone', (0, 0, 0), 5.5, 5.3, 1.6, 14, rz=PI / 14)
    tp.cyl('Stone', (0, 0, 1.2), 4.9, 4.7, Hg - 1.2, 14, rz=PI / 14)
    for k in range(3):
        for i in range(8):
            ang = 2 * PI * (i + 0.5 * (k % 2)) / 8
            tp.box('Stone', (4.85 * math.cos(ang), 4.85 * math.sin(ang), 2.6 + k * 2.6), (2.2, 1.0, 2.4), 0.2, rz=ang + PI / 2, lb=True)
    tp.cyl('Stone', (0, 0, Hg), 5.3, 5.3, 0.8, 14, rz=PI / 14)
    tp.cyl('Stone', (0, 0, Hg + 0.8), 4.7, 6.0, 1.6, 14, rz=PI / 14)
    tp.cyl('Timber', (0, 0, Hg + 2.4), 6.0, 6.0, 0.7, 14, rz=PI / 14)
    tp.cyl('Plaster', (0, 0, Hg + 3.1), 5.5, 5.5, Hu + 1.5, 14, rz=PI / 14)
    top = Hg + 3.1 + Hu + 1.5
    for i in range(10):
        ang = 2 * PI * i / 10 + PI / 20
        tp.box('Timber', (5.55 * math.cos(ang), 5.55 * math.sin(ang), Hg + 3.1 + (Hu + 1.5) / 2), (0.8, 0.8, Hu + 1.5), 0.14, rz=ang, lb=True)
    tp.cyl('Timber', (0, 0, top - 0.7), 6.1, 6.1, 0.8, 14, rz=PI / 14)
    for ang in (-PI / 2 - 0.35, -PI / 2 + 0.35, PI + PI / 4 - 0.1, -PI / 4 + 0.1):
        q = tp.at((6.0 * math.cos(ang), 6.0 * math.sin(ang), 0), rz=ang + PI / 2)
        deco_window(q, 0, Hg + 3.1 + 5.5, 2.4, 3.6)
    for ang in (-PI / 2 - 0.55, -PI / 2 + 0.55, -PI * 0.75):
        q = tp.at((5.0 * math.cos(ang), 5.0 * math.sin(ang), 0), rz=ang + PI / 2)
        q.box('Stone', (0, 0.0, 6.0), (2.2, 0.8, 5.0), 0.2)
        q.box('Iron', (0, -0.45, 6.0), (0.8, 0.3, 3.6), 0.05)
        q.box('Glow', (0, -0.6, 6.0), (0.35, 0.1, 2.8), 0)
    cone_roof(tp, 'Roof', (0, 0, top), 7.4, 13.5, 5, 14)
    tp.cyl('Gold', (0, 0, top + 13.3), 0.28, 0.2, 3.0, 8)
    tp.cyl('Gold', (0, 0, top + 14.0), 0.9, 0.2, 1.4, 8)
    return top + 16


def house_D(a):
    p = P(a)
    w, d, Hg, t = 40, 26, 10.6, 2.4
    storey(p, w, d, 0, Hg, t, {'front': 'WWKWW', 'back': 'WWWW', 'left': 'WWW', 'right': 'W.W'}, 0, 'Stone', False, shut=False)
    ground_extras(p, w, d, Hg, t, {'front': [(0, 4.4 + 1.8)]})
    W, D = jetty(p, w, d, Hg + 0.8, 1.9, 5, 3)
    z0 = Hg + 2.0
    Hu = 9.6
    storey(p, W, D, z0, Hu, t, {'front': 'WWPWW', 'back': 'WW.WW', 'left': 'W.W', 'right': 'W.W'}, 1, 'Plaster', True, plaque_s=1.3)
    corner_posts(p, W, D, z0, Hu)
    ze = z0 + Hu
    p.box('Timber', (0, 0, ze - 0.1), (W + 0.7, D + 0.7, 0.8), 0.2)
    rp = p.at((0, 0, 0), rz=-PI / 2)
    h = roof(rp, 'Roof', D, W, ze, 42, oh=2.8, gov=2.4, rows=6)
    rq = rp.at((0, 0, ze))
    for yy in (-9.0, 9.0):
        dormer(rq, yy, 42, D, wd=5.2, hd=6.0)
    chimney(p, -12.0, 4.5, ze + 4.0, ze + h + 4.0)
    chimney(p, 14.0, -4.5, ze + 4.0, ze + h + 4.0)
    # hanging sign: iron bracket + wood board, left of the double doors
    sx0 = -6.2
    sq = p.at((sx0, -d / 2 - 0.3, 10.0), rz=0)
    sq.box('Iron', (0, -1.9, 0), (0.45, 4.3, 0.45), 0.08)
    sq.box('Iron', (0, -1.0, -1.1), (0.4, 0.4, 3.0), 0.06, rx=-0.78)
    sq.cyl('Iron', (0, -4.0, 0), 0.8, 0.8, 0.35, 10, rx=PI / 2)
    for sy in (-3.0, -0.9):
        sq.box('Iron', (0, sy, -0.9), (0.14, 0.14, 1.3), 0)
    sq.box('Wood', (0, -1.95, -3.0), (0.5, 3.0, 2.4), 0.18)
    sq.box('Timber', (0, -1.95, -3.0), (0.7, 3.3, 0.35), 0.1)
    sq.box('Timber', (0, -1.95, -1.9), (0.7, 3.3, 0.3), 0.1)
    sq.box('Timber', (0, -1.95, -4.1), (0.7, 3.3, 0.3), 0.1)
    for sx in (-1, 1):
        book(sq.at((sx * 0.3, -1.95, -3.0), rz=PI / 2 * sx), 0, 0, 0.5)
    return ze + h


def house_E(a):
    p = P(a)
    w, d, H, t = 18, 14, 8.8, 2.0
    storey(p, w, d, 0, H, t, {'front': 'DW', 'back': 'WW', 'left': 'W', 'right': 's'}, 0, 'Stone', False, shut=True)
    ground_extras(p, w, d, H, t, {'front': [(-4.5, 4.2)]})
    # plaster half-storey band (low eaves): replace string course look with a plaster course
    rp = p.at((0, 0, 0), rz=-PI / 2)
    h = roof(rp, 'RoofRed', d, w, H + 0.6, 52, oh=2.4, gov=2.2, rows=5)
    dormer(rp.at((0, 0, H + 0.6)), 3.0, 52, d, wd=4.8, hd=6.0)
    dormer(rp.at((0, 0, H + 0.6)), -5.0, 52, d, wd=4.8, hd=6.0)
    chimney(p, 5.5, 2.0, H + 4.0, H + h + 4.5)
    return H + h


# ------------------------------------------------------------------ tower
def facing(p, c, phi):
    return p.at(c, rz=phi + PI / 2)


def tower_A(a):
    p = P(a)
    segs = 16
    rz0 = PI / segs

    def R(z):
        return 8.0 - z / 38.0

    ap = math.cos(PI / segs)
    p.cyl('DarkStone', (0, 0, 0), 9.8, 8.6, 3.2, segs, rz=rz0)
    p.cyl('Stone', (0, 0, 3.0), 8.0 * 1.0 + 0.3, 7.9, 0.9, segs, rz=rz0)
    p.cyl('Stone', (0, 0, 3.5), 8.0, 7.0, 38 - 3.5, segs, rz=rz0)
    for z in (9.0, 16.0, 23.0, 30.0):
        p.cyl('DarkStone', (0, 0, z), R(z) + 0.5, R(z) + 0.4, 0.8, segs, rz=rz0)
    # stone blocks on the base for relief
    for k in range(3):
        for i in range(16):
            ang = 2 * PI * (i + 0.5 * (k % 2)) / 16
            r = 8.45 - k * 0.12
            p.box('Stone', (r * math.cos(ang), r * math.sin(ang), 4.6 + k * 1.3 + (0.5 if k else 0)), (2.4, 0.9, 1.15), 0.2, rz=ang + PI / 2, j=0.01)
    for z in (8.0, 12.5, 17.0, 21.5, 26.0, 30.5, 35.0):
        for i in range(16):
            if rng.random() < 0.45:
                continue
            ang = 2 * PI * (i + rr(0.0, 0.5)) / 16
            r = R(z) * 0.985 + 0.1
            p.box('Stone', (r * math.cos(ang), r * math.sin(ang), z + rr(-0.6, 0.6)), (rr(2.0, 3.2), 0.6, rr(1.0, 1.7)), 0.18, rz=ang + PI / 2)
    spiral = [(12, -PI / 2), (19, -PI / 2 + PI / 4), (26, -PI / 2 + PI / 2), (33, -PI / 2 + 3 * PI / 4), (15, PI / 2), (28, PI / 2 + PI / 4), (22, 0.0), (35, -PI / 2 - PI / 4)]
    for z, ph in spiral:
        ph = round(ph / (PI / 8)) * (PI / 8)
        q = facing(p, (R(z) * ap * math.cos(ph), R(z) * ap * math.sin(ph), 0), ph)
        q.box('Stone', (0, 0.1, z), (3.0, 1.1, 7.4), 0.25)
        q.box('Stone', (0, 0.0, z + 4.0), (3.8, 1.4, 0.9), 0.2)
        q.box('Iron', (0, -0.5, z), (1.2, 0.3, 5.8), 0.05)
        q.box('Glow', (0, -0.68, z), (0.5, 0.1, 4.4), 0)
    # door
    dq = facing(p, (R(4) * ap * 0.0, -R(1) * ap, 0), -PI / 2)
    dq.box('Wood', (0, -0.1, 3.6), (4.4, 0.7, 7.2), 0.1)
    arch(dq, 'DarkStone', 0, 7.2, 2.4, 3.6, -0.6, 0.6, 9, alt=0.3)
    for sx in (-1, 1):
        for k in range(3):
            dq.box('DarkStone', (sx * 3.0, -0.2, 1.2 + k * 2.4), (1.3, 1.1, 2.3), 0.15)
        dq.box('Iron', (sx * 1.0, -0.55, 3.0), (1.8, 0.14, 0.3), 0.04)
    # corbelled band + crenellations
    zc = 38.0
    for k in range(16):
        ang = 2 * PI * k / 16
        for sub in (0, 1):
            p.box('Stone', (7.6 * math.cos(ang), 7.6 * math.sin(ang), zc + 1.6 - sub * 0.0), (1.7, 1.9 - sub * 0.3, 3.2 - sub * 1.0), 0.2, rz=ang + PI / 2, rx=0.0)
            break
    p.cyl('DarkStone', (0, 0, zc + 1.0), 7.6, 8.6, 1.4, segs, rz=rz0)
    p.cyl('Stone', (0, 0, zc + 2.4), 8.6, 9.0, 1.4, segs, rz=rz0)
    p.cyl('DarkStone', (0, 0, zc + 3.8), 9.0, 9.3, 0.6, segs, rz=rz0)
    zp = zc + 4.4
    for k in range(16):
        ang = 2 * PI * k / 16
        hh = 3.4 if k % 2 == 0 else 1.5
        p.box('Stone', (8.6 * math.cos(ang), 8.6 * math.sin(ang), zp + hh / 2), (3.7, 1.5, hh), 0.2, rz=ang + PI / 2, j=0.008)
    p.cyl('Stone', (0, 0, zp), 8.8, 8.8, 0.9, segs, rz=rz0)
    p.cyl('Stone', (0, 0, zp), 6.4, 6.2, 5.0, segs, rz=rz0)
    p.cyl('DarkStone', (0, 0, zp + 4.8), 7.0, 7.0, 0.8, segs, rz=rz0)
    zr = zp + 5.4
    for ph in (-PI / 2, PI / 2, 0.0, PI):
        q = facing(p, (6.2 * ap * math.cos(ph), 6.2 * ap * math.sin(ph), 0), ph)
        q.box('Stone', (0, 0.1, zp + 2.4), (2.2, 1.0, 3.2), 0.2)
        q.box('Glow', (0, -0.4, zp + 2.4), (0.8, 0.1, 2.2), 0)
    cone_roof(p, 'Roof', (0, 0, zr - 0.6), 8.6, 11.0, 7, segs)
    p.cyl('Gold', (0, 0, zr + 10.0), 0.3, 0.22, 3.6, 8)
    p.cyl('Gold', (0, 0, zr + 11.4), 0.95, 0.2, 1.6, 10)
    p.cyl('Gold', (0, 0, zr + 12.8), 0.25, 0.05, 1.2, 8)
    return zr + 14


# ------------------------------------------------------------------ gate
def gate_A(a):
    p = P(a)
    prof = [(-18, 0), (-9, 0), (-9, 17)] + arc_pts(0, 17, 9, PI, 0, 16)[1:-1] + [(9, 17), (9, 0), (18, 0), (18, 38), (-18, 38)]
    p.ext('Stone', prof, -7, 7, 0)
    for sx in (-1, 1):
        p.box('DarkStone', (sx * 13.6, 0, 1.3), (9.8, 15.0, 2.6), 0.3)
        p.box('DarkStone', (sx * 9.4, 0, 0.7), (1.6, 14.4, 1.4), 0.25)
    # stone course lines on piers
    for z in (7.0, 13.0, 24.0, 30.0):
        for sx in (-1, 1):
            p.box('Stone', (sx * 13.5, 0, z), (9.4, 14.7, 0.55), 0.18)
    p.box('Cobble', (0, 0, 0.35), (18, 14.4, 0.7), 0.15)
    for sy, rz in ((-1, 0.0), (1, PI)):
        fq = p.at((0, sy * 7.0, 0), rz=rz)
        # voussoir ring, rune arc band, keystone
        arch(fq, 'DarkStone', 0, 17, 9.0, 11.3, -0.9, 0.5, 17, alt=0.45, bevel=0.2)
        arch(fq, 'Stone', 0, 17, 11.5, 13.4, -0.5, 0.4, 24, skip=(11, 12), bevel=0.15, jit=0.01)
        for i in range(25):
            ang = 0.1 + (PI - 0.2) * i / 24
            if abs(ang - PI / 2) < 0.2:
                continue
            qq = fq.at((12.45 * math.cos(ang), 0, 17 + 12.45 * math.sin(ang)), ry=-(ang - PI / 2))
            kind = i % 3
            qq.box('Rune', (0, -0.62, 0), (0.28, 0.2, 1.1), 0)
            if kind == 0:
                qq.box('Rune', (0, -0.62, 0.3), (0.9, 0.2, 0.26), 0)
            elif kind == 1:
                qq.box('Rune', (0.0, -0.62, -0.3), (0.9, 0.2, 0.26), 0)
                qq.box('Rune', (0.0, -0.62, 0.3), (0.55, 0.2, 0.22), 0)
            else:
                qq.box('Rune', (0.28, -0.62, 0.0), (0.55, 0.2, 0.24), 0)
        fq.box('Stone', (0, -0.6, 28.9), (3.4, 1.8, 5.6), 0.28)
        book(fq.at((0, -1.0, 0)), 0, 29.0, 1.35)
        # carved band + cornice + parapet
        fq.box('DarkStone', (0, -0.3, 34.2), (36.8, 1.2, 2.6), 0.25)
        for i in range(-16, 17):
            fq.box('Stone', (i * 1.1, -1.0, 34.2), (0.55, 0.5, 1.4), 0.08)
        fq.box('Rune', (-9.0, -0.95, 34.9), (7.0, 0.14, 0.2), 0)
        fq.box('Rune', (9.0, -0.95, 34.9), (7.0, 0.14, 0.2), 0)
        fq.box('Stone', (0, -0.5, 38.8), (38.0, 1.9, 1.6), 0.28)
        fq.box('Stone', (0, 0.0, 41.1), (36.0, 1.6, 2.6), 0.2)
        for i in range(-3, 4):
            fq.box('Stone', (i * 4.8, 0.0, 43.0), (3.0, 1.6, 2.0), 0.22, j=0.008)
        # buttresses
        for sx in (-1, 1):
            bq = p.at((sx * 13.6, sy * 7.0, 0)).at((0, 0, 0), rz=-PI / 2 if sy < 0 else PI / 2)
            bq.ext('Stone', [(0, 0), (4.4, 0), (4.4, 5), (3.6, 5), (3.6, 15), (2.6, 15), (2.6, 24), (1.6, 24), (0, 28)], -2.3, 2.3, 0.15)
            bq.box('DarkStone', (3.7, 0, 5.2), (1.4, 5.2, 0.6), 0.15)
            bq.cyl('Stone', (1.0, 0, 28.0), 1.7, 0.2, 4.2, 4, rz=PI / 4)
    for z in (39.8,):
        p.box('Stone', (0, 0, 40.0), (36.0, 14.0, 0.8), 0.2)
    return 44


# ------------------------------------------------------------------ bridge
def bridge_A(a):
    p = P(a)
    BY = p.at((0, 0, 0), rz=PI / 2)  # profile (y, z), extruded along -x
    prof = [(-60, 0), (-54, 0), (-54, 3)]
    for cy in (-38, 0, 38):
        prof += arc_pts(cy, 3, 16, PI, 0, 22)[(1 if cy == -38 else 1):-1]
        if cy == -38:
            prof += [(-22, 3), (-22, 0), (-16, 0), (-16, 3)]
        elif cy == 0:
            prof += [(16, 3), (16, 0), (22, 0), (22, 3)]
        else:
            prof += [(54, 3), (54, 0), (60, 0)]
    prof += [(60, 23), (-60, 23)]
    BY.ext('Stone', prof, -9, 9, 0)
    for cy in (-38, 0, 38):
        for x0, x1 in ((-9.7, -8.5), (8.5, 9.7)):
            arch(BY, 'DarkStone', cy, 3, 16.0, 18.3, x0, x1, 17, alt=0.5, bevel=0.14, jit=0.01)
    # footings, piers' cutwaters
    F = p.at((0, 0, 0), rx=PI / 2)  # profile (x, -y), extruded along +z
    for py in (-19, 19):
        p.box('DarkStone', (0, py, 1.5), (26.0, 8.6, 3.0), 0.35)
        pts = [(-9.5, -(py - 3.0)), (-9.5, -(py + 3.0)), (-14.0, -py), ]
        pts = [(9.5, -(py - 3.0)), (14.2, -py), (9.5, -(py + 3.0))]
        F.ext('Stone', pts, 3.0, 21.4, 0.3)
        pts = [(-9.5, -(py - 3.0)), (-9.5, -(py + 3.0)), (-14.2, -py)]
        F.ext('Stone', pts, 3.0, 21.4, 0.3)
        for sx in (-1, 1):
            p.box('DarkStone', (sx * 11.3, py, 21.7), (5.6, 5.2, 0.8), 0.25, rz=0.0)
    p.box('Cobble', (0, 0, 23.5), (14.6, 120.0, 1.0), 0.2)
    for sx in (-1, 1):
        p.box('DarkStone', (sx * 9.0, 0, 22.3), (0.9, 120.4, 1.3), 0.25)
        n = 0
        for row in range(13):
            z = 1.4 + row * 1.55
            y = -58.0
            while y < 58.0:
                ln = rr(2.2, 3.6)
                cy_, cz_ = y + ln / 2, z
                if all(math.hypot(cy_ - c0, cz_ - 3) > 19.6 + ln / 2 * 0.0 for c0 in (-38, 0, 38)) and cz_ < 20.5 and rng.random() < 0.5 and abs(abs(cy_) - 19) > 4.5:
                    p.box('Stone', (sx * 9.0, cy_, cz_), (0.7, ln - 0.1, 1.25), 0.15, rz=0.0)
                y += ln
    # parapet blocks + coping + lamp plinths
    ys = [-59.0 + 118.0 * i / 24 for i in range(25)]
    for sx in (-1, 1):
        xc = sx * 8.1
        for i in range(24):
            y0, y1 = ys[i], ys[i + 1]
            hh = 2.95 + rr(-0.06, 0.06)
            p.box('Stone', (xc, (y0 + y1) / 2, 24 + hh / 2 - 0.0), (1.8, y1 - y0 - 0.06, hh), 0.2, rz=rr(-0.006, 0.006))
        p.box('Stone', (xc, 0, 24.6), (2.1, 120.0, 0.8), 0.18)
        for i in range(6):
            py = -50 + 20 * i
            p.box('Stone', (xc, py, 24 + 2.9), (3.1, 3.1, 5.8), 0.28, j=0.006)
            p.box('DarkStone', (xc, py, 24 + 5.95), (3.6, 3.6, 0.8), 0.22)
            p.cyl('Iron', (xc, py, 24 + 6.3), 0.5, 0.35, 1.3, 8)
        for py in (-58.6, 58.6):
            p.box('Stone', (xc, py, 24 + 3.0), (2.8, 2.8, 6.0), 0.28)
            p.box('DarkStone', (xc, py, 24 + 6.2), (3.3, 3.3, 0.8), 0.22)
        # coping pieces between plinths
        p.box('Stone', (xc, 0, 24 + 3.2), (2.5, 114.0, 0.7), 0.2)
        p.box('Stone', (xc - sx * 1.4, 0, 24.15), (1.0, 120.0, 0.4), 0.1)
    return 28


# ------------------------------------------------------------------ stair, wall, balustrade
def stair_A(a):
    p = P(a)
    poly = [(-12, 0), (12, 0), (12, 11.55)]
    for i in range(11, -1, -1):
        poly.append((-12 + 2 * i, i + 0.55))
        if i > 0:
            poly.append((-12 + 2 * i, i - 0.45))
    BY = p.at((0, 0, 0), rz=PI / 2)
    # BY maps profile x'->world y; extrusion along -x
    BY.ext('Stone', poly, -5.9, 5.9, 0)
    for i in range(12):
        wd = 12.0 + rr(-0.05, 0.05)
        p.box('Stone', (0, -12 + 2 * i + 1.1, i + 1 - 0.45), (wd, 2.5, 0.9), 0.22, rz=rr(-0.004, 0.004))
    cheek = [(-12, 0), (12, 0), (12, 15.8), (-12, 3.8)]
    L = math.hypot(24, 12)
    al = math.atan2(12, 24)
    for sx in (-1, 1):
        BY.ext('Stone', cheek, -sx * 7 - 1.0, -sx * 7 + 1.0, 0.15)
        p.box('DarkStone', (sx * 7, 0, 9.8 + 0.35), (3.0, L + 0.6, 0.7), 0.2, rx=al)
        p.box('Stone', (sx * 7, -12.6, 2.6), (2.8, 2.8, 5.2), 0.25)
        p.box('DarkStone', (sx * 7, -12.6, 5.4), (3.3, 3.3, 0.6), 0.2)
        p.box('Stone', (sx * 7, 12.6, 8.3), (2.8, 2.8, 16.6), 0.25)
        p.box('DarkStone', (sx * 7, 12.6, 16.9), (3.3, 3.3, 0.6), 0.2)
        p.box('DarkStone', (sx * 7, 0, 0.5), (3.0, 24.6, 1.0), 0.2)
    return 17


def wall_A(a):
    p = P(a)
    L, H = 24.0, 10.0
    courses = 5
    hc = 8.8 / courses
    for c in range(courses):
        x = -L / 2 + 0.2
        depth = 3.0 - 0.12 * c
        while x < L / 2 - 0.5:
            ln = min(rr(3.4, 5.4), L / 2 - x)
            if L / 2 - x - ln < 2.0:
                ln = L / 2 - x
            xc = x + ln / 2 - 0.2
            p.box('Stone', (xc, -1.5 + depth / 2 + rr(-0.05, 0.05), 1.0 + c * hc + hc / 2),
                  (ln - 0.06, depth + rr(-0.06, 0.06), hc - 0.04), 0.28, rz=rr(-0.008, 0.008))
            x += ln
        # wall faces: front (-y) steps back by 0.12 per course (battered), back flush at +1.5
    p.box('DarkStone', (0, 0, 0.5), (L + 0.6, 3.6, 1.0), 0.25)
    p.box('Stone', (0, -0.1, 9.55), (L + 0.8, 3.7, 0.9), 0.28)
    p.box('DarkStone', (0, -0.1, 9.95), (L + 0.4, 3.3, 0.5), 0.2)
    q = p.at((6.0, -1.5, 0), rz=-PI / 2)
    q.ext('Stone', [(0, 0), (3.6, 0), (3.6, 1.6), (2.8, 1.6), (2.8, 3.4), (0.5, 8.8), (0, 8.8)], -1.6, 1.6, 0.18)
    return 10


def baluster(p, x, y, z0):
    parts = [(0.52, 0.34, 0.25), (0.3, 0.3, 0.18), (0.3, 0.6, 0.45), (0.6, 0.3, 0.45), (0.3, 0.3, 0.18), (0.34, 0.5, 0.25)]
    z = z0
    for r1, r2, h in parts:
        p.cyl('Stone', (x, y, z), r1, r2, h, 8)
        z += h


def balustrade_A(a):
    p = P(a)
    L = 24.0
    p.box('Stone', (0, 0, 0.55), (L, 1.9, 1.1), 0.25)
    p.box('Stone', (0, 0, 3.05), (L, 1.7, 0.7), 0.25)
    p.box('Stone', (0, 0, 2.6), (L, 1.2, 0.3), 0.1)
    posts = [-L / 2 + 0.9 + i * (L - 1.8) / 4 for i in range(5)]
    for x in posts:
        p.box('Stone', (x, 0, 1.6), (1.7, 1.7, 3.2), 0.28, j=0.006)
        p.box('Stone', (x, 0, 3.3), (2.0, 2.0, 0.4), 0.18)
        p.box('Stone', (x, 0, 3.45), (1.2, 1.2, 0.35), 0.15)
    for i in range(4):
        x0, x1 = posts[i] + 1.0, posts[i + 1] - 1.0
        n = 5
        for k in range(n):
            baluster(p, x0 + (x1 - x0) * (k + 0.5) / n, 0, 1.1)
    return 3.9


# ------------------------------------------------------------------ layout, check, export, render
LAYOUT = [
    ("House_A", house_A, (0, 0, 0)), ("House_B", house_B, (80, 0, 0)), ("House_C", house_C, (160, 0, 0)),
    ("House_D", house_D, (240, 0, 0)), ("House_E", house_E, (320, 0, 0)),
    ("Tower_A", tower_A, (0, 80, 0)), ("Gate_A", gate_A, (80, 80, 0)), ("Stair_A", stair_A, (160, 80, 0)),
    ("Wall_A", wall_A, (240, 80, 0)), ("Balustrade_A", balustrade_A, (320, 80, 0)),
    ("Bridge_A", bridge_A, (0, 200, 0)),
]


def cull_buried(a):
    """Delete faces that lie inside another box of the same asset, or face a box they touch (never visible)."""
    import numpy as np
    inv = np.array([np.array(m) for m, _, _ in a.solids])
    half = np.array([h for _, h, _ in a.solids])
    sharp = np.array([b == 0.0 for _, _, b in a.solids])

    def inside(pts, eps, only=None):
        loc = np.einsum('nij,pj->npi', inv[:, :3, :3], pts) + inv[:, None, :3, 3]
        ok = (np.abs(loc) < half[:, None, :] - eps).all(axis=(1, 2))
        return (ok if only is None else ok & only).any()

    for bm in a.parts.values():
        dead = []
        for f in bm.faces:
            c = np.array(f.calc_center_median()[:])
            pts = np.array([v.co[:] for v in f.verts] + [c])
            if inside(pts, 0.02):
                dead.append(f)
            else:  # face flush against a sharp box on the side it faces: shrink it a little, nudge it into that box
                f.normal_update()
                if inside(c + (pts - c) * 0.9 + np.array(f.normal[:]) * 0.03, 0.0, sharp):
                    dead.append(f)
        bmesh.ops.delete(bm, geom=dead, context='FACES')


def main():
    global LOD
    reset()
    objs = []
    for name, fn, org in LAYOUT:
        LOD = name.startswith(("House_", "Tower_"))
        if name == "Gate_A":  # keep the random stream the later assets got before the house/tower triangle cuts (3314 draws)
            rng.seed(11)
            for _ in range(3314):
                rng.random()
        a = Asset(name, org)
        a.solids = []
        fn(a)
        if LOD:
            cull_buried(a)
        objs += a.finish()
    fails = check(objs)
    tot = {}
    for o in objs:
        k = o.name.rsplit('_', 1)[0]
        tot[k] = tot.get(k, 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("ASSET TOTALS", tot)
    export_glb(objs, "town.glb")
    return objs


def shoot(tag, prefixes, target, dist, elev, azim, lens=40, size=(1400, 900)):
    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.hide_render = not any(o.name.startswith(pf + "_") for pf in prefixes)
    render(f"town_{tag}.png", target=target, distance=dist, elev_deg=elev, azim_deg=azim, lens=lens, size=size)


if __name__ == "__main__":
    main()
    if "--norender" not in sys.argv:
        for o in bpy.data.objects:
            if o.type == 'MESH':
                o.hide_render = False
        render("town_overview.png", target=(170, 90, 12), distance=520, elev_deg=42, azim_deg=18, lens=40, size=(1800, 900))
        shoot("A", ["House_A"], (0, 0, 14), 85, 12, 25)
        shoot("B", ["House_B"], (80, 0, 22), 105, 12, -25)
        shoot("C", ["House_C"], (160, 0, 16), 100, 14, 30)
        shoot("D", ["House_D"], (240, 0, 14), 125, 11, -20)
        shoot("E", ["House_E"], (320, 0, 9), 62, 11, 25)
        shoot("Tower", ["Tower_A"], (0, 80, 28), 120, 10, 30, lens=35)
        shoot("Gate", ["Gate_A"], (80, 80, 20), 95, 12, 20)
        shoot("Bridge", ["Bridge_A"], (0, 200, 14), 190, 14, 28, lens=40)
        shoot("Stair", ["Stair_A"], (160, 80, 7), 80, 14, 25, lens=40)
        shoot("Wall", ["Wall_A"], (240, 80, 5), 55, 12, -20, lens=40)
        shoot("Balustrade", ["Balustrade_A"], (320, 80, 2), 42, 12, -20, lens=40)

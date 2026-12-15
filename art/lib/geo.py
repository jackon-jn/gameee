"""Geometry helpers for crafted stylized architecture (bevelled stone, mouldings, lathed columns, arches, tiled roofs,
timber frames, windows, doors). Every public function takes an `Asset` (common.py) and a material suffix, builds bmesh
geometry in a local frame (units = studs, Z up) and commits it with `center` / `rz`, so `Asset.finish()` does UVs + naming.
`center` is the base centre of the piece unless stated; `rz` rotates about Z (radians). Bmesh only: runs headless, fast.
Local wall convention: the wall plane is y=0 and the outside face is +y (rotate with rz to face another way).
Import from a kit like common: sys.path.insert(0, <art>/lib); import geo."""
import bmesh, math, os, random, sys
from mathutils import Vector, Matrix, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common  # noqa: E402,F401  (kits import it too; keeps `import geo` usable on its own)

PI = math.pi


# ---------------------------------------------------------------- internals
def _lay(bm):
    return bm.verts.layers.int.get("geo") or bm.verts.layers.int.new("geo")


def _fresh(bm):
    lay = _lay(bm)
    dn = bm.verts.layers.int.get("done")  # verts already placed by Asset.box/cyl/ico/commit are not fresh
    return [v for v in bm.verts if v[lay] == 0 and not (dn is not None and v[dn] == 1)]


def _bevel(bm, verts, off, ang=0.35):
    """Bevel only the sharp edges (> ang radians) of verts; offset is clamped to the shortest of those edges."""
    es = {e for v in verts for e in v.link_edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > ang}
    if es and off > 0:
        off = min(off, 0.4 * min(e.calc_length() for e in es))
        bmesh.ops.bevel(bm, geom=list(es), offset=off, segments=1, affect='EDGES', clamp_overlap=True)


def _done(bm, bev=0.0, c=(0, 0, 0), rot=None):
    """Finishes one piece: bevel, mark its verts as placed, move them to c / rot (3x3). Returns the verts."""
    if bev:
        _bevel(bm, _fresh(bm), bev)
    lay = _lay(bm)
    vs = _fresh(bm)
    for v in vs:
        v[lay] = 1
    M = Matrix.Translation(Vector(c)) @ (rot.to_4x4() if rot is not None else Matrix.Identity(4))
    bmesh.ops.transform(bm, matrix=M, verts=vs)
    return vs


def _box(bm, c, size, bevel=0.15, rot=None):
    vs = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=vs)
    return _done(bm, min(bevel, min(size) * 0.45), c, rot)


def _loft(bm, rings, cyc_r=False, cyc_p=True):
    """Skins a list of equal-length point rings. cyc_p: each ring is closed; cyc_r: the ring list is closed.
    Coincident points share a vertex (so degenerate rings collapse to a point). Caps open ends. Normals recalculated."""
    vm = {}

    def V(p):
        k = (round(p[0], 4), round(p[1], 4), round(p[2], 4))
        if k not in vm:
            vm[k] = bm.verts.new(p)
        return vm[k]

    R = [[V(Vector(p)) for p in r] for r in rings]
    n, m, fs = len(R), len(R[0]), []

    def face(vs):
        vs = list(dict.fromkeys(vs))
        if len(vs) >= 3:
            try:
                fs.append(bm.faces.new(vs))
            except ValueError:
                pass

    for i in range(n if cyc_r else n - 1):
        p, q = R[i], R[(i + 1) % n]
        for j in range(m if cyc_p else m - 1):
            j2 = (j + 1) % m
            face([p[j], p[j2], q[j2], q[j]])
    if cyc_p and not cyc_r:
        face(R[0])
        face(R[-1][::-1])
    if cyc_r and not cyc_p:
        face([r[0] for r in R])
        face([r[-1] for r in R])
    if fs:
        bmesh.ops.recalc_face_normals(bm, faces=fs)
    return fs


def _lathe(bm, profile, segs, closed=False, mod=None):
    rings = []
    for r, z in profile:
        rings.append([Vector((0, 0, z)) if r < 1e-6 else
                      Vector((r * (mod(j) if mod else 1) * math.cos(2 * PI * j / segs),
                              r * (mod(j) if mod else 1) * math.sin(2 * PI * j / segs), z)) for j in range(segs)])
    _loft(bm, rings, closed, True)


def _sweep(bm, path, profile, closed=False):
    P = [Vector(p) for p in path]
    n = len(P)

    def nrm(p, q):
        d = q - p
        d.z = 0
        d.normalize()
        return Vector((d.y, -d.x, 0))  # right of travel = outside for a counter-clockwise loop

    rings = []
    for i, p in enumerate(P):
        n0 = nrm(P[i - 1], p) if (closed or i > 0) else None
        n1 = nrm(p, P[(i + 1) % n]) if (closed or i < n - 1) else None
        a, b = (n0 if n0 is not None else n1), (n1 if n1 is not None else n0)
        m = a + b
        m.normalize()
        k = min(1 / max(m.dot(a), 0.3), 3.0)  # mitre
        rings.append([p + m * (x * k) + Vector((0, 0, z)) for x, z in profile])
    _loft(bm, rings, closed, True)


def _arch(bm, c, span, rise, depth, th, segs, vous):
    """Arch ring in the XZ plane (depth along y), springing line at z=c.z, built around centre c."""
    hs = span / 2
    R = (rise * rise + hs * hs) / (2 * rise)
    cz = rise - R
    t0 = math.atan2(-cz, hs)
    t1 = PI - t0
    o = Vector(c)

    def P(rad, t, y):
        return o + Vector((rad * math.cos(t), y, cz + rad * math.sin(t)))

    if vous <= 0:
        rings = []
        for i in range(segs + 1):
            t = t0 + (t1 - t0) * i / segs
            h2 = depth / 2
            rings.append([P(R, t, h2), P(R + th, t, h2), P(R + th, t, -h2), P(R, t, -h2)])
        _loft(bm, rings, False, True)
        _done(bm, 0.12)
        return
    n = vous + (1 - vous % 2)  # odd, so there is a keystone at the apex
    step, ga = (t1 - t0) / n, 0.07 / R
    for i in range(n):
        ta, tb = t0 + step * i + ga / 2, t0 + step * (i + 1) - ga / 2
        key = i == n // 2
        ro, yy = R + th + (0.3 if key else 0), depth / 2 + (0.12 if key else 0)
        _hexa(bm, [P(R, ta, yy), P(R, tb, yy), P(ro, tb, yy), P(ro, ta, yy),
                   P(R, ta, -yy), P(R, tb, -yy), P(ro, tb, -yy), P(ro, ta, -yy)], 0.07)


def _hexa(bm, p, bev=0.0):
    """Closed solid from 8 points: p[0:4] one quad, p[4:8] the opposite quad (p[i] faces p[i+4])."""
    vs = [bm.verts.new(q) for q in p]
    fs = [bm.faces.new([vs[i] for i in f]) for f in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0))]
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    _done(bm, bev)


def _courses(bm, ring, cyc, rows, rs, th):
    """Roof skin: rows=0 one slab; rows=N stacked tile courses, each lifted `rs` over the one below so the steps show."""
    n = max(rows, 1)
    for k in range(n):
        t0 = k / n
        t1 = 1.0 if k == n - 1 else min(1.0, (k + 1) / n + 0.3 / n)
        lift = Vector((0, 0, (k - (n - 1) / 2) * rs if rows else 0))
        thick = max(th * 0.6, rs * 2) if rows else th
        a = [p + lift for p in ring(t0)]
        b = [p + lift for p in ring(t1)]
        d = Vector((0, 0, -thick))
        _loft(bm, [a, b, [p + d for p in b], [p + d for p in a]], True, cyc)
        _done(bm, 0.1)


def _commit(a, bm_names, center, rz):
    for s in bm_names:
        a.commit(s, center, rz)


# ---------------------------------------------------------------- public helpers
def jitter(bm_verts, amount, seed=0):
    """Noise displacement (studs) for hand-made irregularity; same noise basis as common.ico."""
    off = Vector((seed * 7.31, seed * 3.17, seed * 5.71))
    for v in bm_verts:
        p = v.co * 0.9 + off
        v.co += Vector((noise.noise(p), noise.noise(p + Vector((17.1, 3.3, 9.7))), noise.noise(p + Vector((5.9, 21.3, 1.7))))) * amount


def lathe(a, suffix, center, profile, segs=16, rz=0.0, closed=False, mod=None):
    """Revolves [(radius, z)...] around Z. Ends with radius > 0 get caps; closed=True joins last to first (torus rings);
    mod(j) scales the radius of segment j (flutes)."""
    bm = a.bm(suffix)
    _lathe(bm, profile, segs, closed, mod)
    _done(bm)
    a.commit(suffix, center, rz)


def column(a, suffix, center, h, r, segs=16, fluted=False):
    """Classical column, total height h: plinth, torus/scotia base, entasis shaft, echinus capital, abacus."""
    bm = a.bm(suffix)
    ph, bh, ch, ah = max(0.35, h * 0.05), max(0.5, h * 0.07), max(0.7, h * 0.08), max(0.3, h * 0.04)
    z0, z1 = ph + bh, h - ah - ch
    _box(bm, (0, 0, ph / 2), (2.7 * r, 2.7 * r, ph), 0.12)
    _lathe(bm, [(r * f, ph + bh * g) for f, g in ((1.4, 0), (1.45, .2), (1.45, .45), (1.25, .55), (1.25, .7), (1.1, 1.0))], segs)
    _done(bm)
    L = z1 - z0
    _lathe(bm, [(r, z0), (r * 1.04, z0 + 0.3 * L), (r * 0.95, z0 + 0.7 * L), (r * 0.86, z1)], segs * 2 if fluted else segs,
           mod=(lambda j: 0.93 if j % 2 == 0 else 1.0) if fluted else None)
    _done(bm)
    _lathe(bm, [(r * 0.86, z1), (r * 0.92, z1 + .12 * ch), (r * 1.15, z1 + .45 * ch), (r * 1.35, z1 + .8 * ch), (r * 1.4, z1 + ch)], segs)
    _done(bm)
    _box(bm, (0, 0, h - ah / 2), (2.9 * r, 2.9 * r, ah), 0.1)
    a.commit(suffix, center)


def sweep(a, suffix, path, profile, closed=False):
    """Sweeps a closed 2D profile [(x, z)...] (x outward = right of travel, z up) along a polyline of (x, y, z) world-local
    points with mitred corners. closed=True loops the path (give it counter-clockwise so outward is outside)."""
    bm = a.bm(suffix)
    _sweep(bm, path, profile, closed)
    _done(bm, 0.05)
    a.commit(suffix)


def prism(a, suffix, center, pts, depth, rz=0.0):
    """Flat polygon [(x, z)...] (convex) extruded `depth` along y; for gable fills, tympana, glass."""
    bm = a.bm(suffix)
    _loft(bm, [[Vector((x, depth / 2, z)) for x, z in pts], [Vector((x, -depth / 2, z)) for x, z in pts]])
    _done(bm, 0.04)
    a.commit(suffix, center, rz)


def arch(a, suffix, center, span, rise, depth, thickness, rz=0.0, segs=12, voussoirs=0):
    """Arch ring standing on the springing line z=0 (centre of the opening, `span` clear width, `rise` height of the
    intrados; rise < span/2 = segmental). voussoirs=N (made odd): separate bevelled wedges with gaps and a bigger keystone."""
    bm = a.bm(suffix)
    _arch(bm, (0, 0, 0), span, rise, depth, thickness, segs, voussoirs)
    a.commit(suffix, center, rz)


def gable_roof(a, suffix, center, w, d, rise, overhang=1.0, thickness=0.6, rz=0.0, rows=0, row_step=0.15):
    """Two planes over a w x d footprint (ridge along x), eaves at z=center.z, overhang on all sides, ridge cap."""
    bm = a.bm(suffix)
    s, X, ye, eps = rise / (d / 2), w / 2 + overhang, d / 2 + overhang, 0.06
    ze = -s * overhang
    for sy in (1, -1):
        _courses(bm, lambda t, sy=sy: [Vector((-X, sy * (ye + (eps - ye) * t), ze + (rise - ze) * t)),
                                       Vector((X, sy * (ye + (eps - ye) * t), ze + (rise - ze) * t))], False, rows, row_step, thickness)
    hx = 0.55
    zb, zt = -s * hx - 0.1, -s * hx + 0.25
    _sweep(bm, [(-X - 0.15, 0, rise), (X + 0.15, 0, rise)], [(-hx, zb), (hx, zb), (hx, zt), (0, 0.25), (-hx, zt)])
    _done(bm, 0.05)
    a.commit(suffix, center, rz)


def hip_roof(a, suffix, center, w, d, rise, overhang=1.0, thickness=0.6, rz=0.0, rows=0, row_step=0.15):
    """Four planes of equal slope over a w x d footprint (ridge along the longer side), eaves at z=center.z."""
    if w < d:
        w, d, rz = d, w, rz + PI / 2
    bm = a.bm(suffix)
    s, eps = rise / (d / 2), 0.06
    ze = -s * overhang

    def ring(t):
        hw = (w / 2 + overhang) + (max((w - d) / 2, eps) - (w / 2 + overhang)) * t
        hd = (d / 2 + overhang) + (eps - (d / 2 + overhang)) * t
        z = ze + (rise - ze) * t
        return [Vector((hw, -hd, z)), Vector((hw, hd, z)), Vector((-hw, hd, z)), Vector((-hw, -hd, z))]

    _courses(bm, ring, True, rows, row_step, thickness)
    a.commit(suffix, center, rz)


def cone_roof(a, suffix, center, r, rise, segs=12, overhang=0.8, thickness=0.5, rows=0, row_step=0.15, rz=0.0):
    """Conical tower roof, eave circle at z=center.z."""
    bm = a.bm(suffix)
    s = rise / r
    ze, re = -s * overhang, r + overhang

    def ring(t):
        rr, z = re * (1 - t) + 0.06 * t, ze + (rise - ze) * t
        return [Vector((rr * math.cos(2 * PI * j / segs), rr * math.sin(2 * PI * j / segs), z)) for j in range(segs)]

    _courses(bm, ring, True, rows, row_step, thickness)
    a.commit(suffix, center, rz)


def stone_wall(a, suffix, center, w, h, t, rz=0.0, course_h=1.0, block_w=(1.4, 2.6), seed=0, relief=0.12, bevel=0.12):
    """Core box plus individually bevelled blocks on both faces (running bond, seeded widths, relief +-30%); full-thickness
    quoins wrap each end, alternating long/short. Base centre at `center`, wall plane y=0, total thickness ~ t + 2*relief."""
    bm, rng = a.bm(suffix), random.Random(seed)
    bd, gap = 0.5, 0.06
    _box(bm, (0, 0, h / 2), (w, t - 0.2, h), 0.1)
    n = max(1, round(h / course_h))
    ch = h / n
    qs, ql = block_w[0] * 0.75, block_w[1] * 0.85

    def put(c, size):
        jitter(_box(bm, c, size, bevel), 0.025, rng.randint(0, 9999))

    for c in range(n):
        z = (c + 0.5) * ch
        ll, lr = (ql, qs) if c % 2 == 0 else (qs, ql)
        for sx, L in ((-1, ll), (1, lr)):
            put((sx * (w / 2 - L / 2), 0, z), (L - gap, t + 2 * relief * (1 + rng.uniform(-.3, .3)), ch - gap))
        x, x1 = -w / 2 + ll, w / 2 - lr
        while x < x1 - 0.01:
            bw = rng.uniform(*block_w)
            if x1 - x - bw < block_w[0] * 0.6:
                bw = x1 - x
            for sy in (1, -1):
                push = relief * (1 + rng.uniform(-.3, .3))
                put((x + bw / 2, sy * (t / 2 + push - bd / 2), z), (bw - gap, bd, ch - gap * (1 + rng.uniform(0, 1))))
            x += bw
    a.commit(suffix, center, rz)


def timber_frame(a, suffix, center, w, h, rz=0.0, post_every=3.0, beam=0.5, braces=True, depth=0.35):
    """Posts, sill, head beam, mid rail and diagonal end-bay braces, on +y of the wall plane (members span y 0..depth)."""
    bm = a.bm(suffix)
    n = max(1, round(w / post_every))
    bay, yc = w / n, depth / 2
    for i in range(n + 1):
        _box(bm, (-w / 2 + i * bay, yc, h / 2), (beam, depth, h), 0.1)
    for z in (beam / 2, h / 2, h - beam / 2):
        _box(bm, (0, yc, z), (w, depth, beam), 0.1)
    if braces:
        for i, sx in ((0, 1), (n - 1, -1)):
            xo = -w / 2 + bay * (i + (0 if sx == 1 else 1))
            xi = xo + sx * bay
            for z0, z1 in ((beam, h / 2), (h / 2, h - beam)):
                dx, dz = xi - xo, z1 - z0
                _box(bm, ((xo + xi) / 2, yc, (z0 + z1) / 2), (math.hypot(dx, dz), depth * 0.8, beam * 0.8), 0.1,
                     Matrix.Rotation(-math.atan2(dz, dx), 3, 'Y'))
    a.commit(suffix, center, rz)


def window(a, center, w, h, rz=0.0, frame='Timber', sill='Stone', glass='Glow', shutters='Timber', arched=False):
    """Window opening w x h standing on z=0 of `center`, outside = +y. Frame (bars, mullion, transom), projecting sill,
    glass set back 0.15 from the frame front, optional shutters swung open 25 degrees (shutters=None to skip)."""
    fb, fd, yc = 0.3, 0.4, 0.15
    F, S, G = a.bm(frame), a.bm(sill), a.bm(glass)
    hs = h - w / 2 if arched else h
    _box(S, (0, 0.25, -0.05), (w + 0.9, 0.9, 0.3), 0.1)
    for sx in (-1, 1):
        _box(F, (sx * (w / 2 - fb / 2), yc, hs / 2), (fb, fd, hs), 0.07)
    _box(F, (0, yc, fb / 2), (w, fd, fb), 0.07)
    _box(F, (0, yc, hs / 2), (fb * 0.6, fd * 0.9, hs - fb), 0.05)
    _box(F, (0, yc, h * 0.55), (w - 2 * fb, fd * 0.9, fb * 0.6), 0.05)
    if arched:
        _arch(F, (0, yc, hs), w - 2 * fb, (w - 2 * fb) / 2, fd, fb, 12, 0)
        iw = w / 2 - fb / 2
        pts = [(-iw, fb), (iw, fb), (iw, hs)] + [(iw * math.cos(PI * i / 10), hs + iw * math.sin(PI * i / 10)) for i in range(1, 10)] + [(-iw, hs)]
        _loft(G, [[Vector((x, 0.2, z)) for x, z in pts], [Vector((x, 0.12, z)) for x, z in pts]])
        _done(G, 0.03)
    else:
        _box(F, (0, yc, h - fb / 2), (w, fd, fb), 0.07)
        _box(G, (0, 0.16, h / 2), (w - fb, 0.08, h - fb), 0.03)
    if shutters:
        T, phi, pw, ph = a.bm(shutters), math.radians(25), w / 2, hs - 0.15
        for sx in (-1, 1):
            R = Matrix.Rotation(-sx * phi, 3, 'Z')  # +x hinge swings with -phi, -x hinge with +phi
            hinge = Vector((sx * (w / 2 + 0.05), 0.4, 0))
            for off, size in (((0, 0, ph / 2 + 0.1), (pw, 0.12, ph)), ((0, 0.08, ph * 0.3 + 0.1), (pw, 0.16, 0.2)),
                              ((0, 0.08, ph * 0.8 + 0.1), (pw, 0.16, 0.2))):
                _box(T, hinge + R @ Vector((-sx * pw / 2 + off[0], off[1], 0)) + Vector((0, 0, off[2])), size, 0.05, R)
    _commit(a, {frame, sill, glass} | ({shutters} if shutters else set()), center, rz)


def door(a, center, w, h, rz=0.0, wood='Timber', iron='Iron', arched=True, surround='Stone'):
    """Plank door w x h on z=0, outside = +y: vertical planks with gaps (arched head steps along the arc), iron strap
    hinges, ring handle, stone/timber surround (arch with voussoirs, or lintel; surround=None to skip)."""
    Wd, I = a.bm(wood), a.bm(iron)
    hs = h - w / 2 if arched else h
    n = max(3, round(w / 0.7))
    pw = w / n
    for i in range(n):
        xc = -w / 2 + pw * (i + 0.5)
        ph = hs + math.sqrt(max(0.0, (w / 2) ** 2 - max(abs(xc) - pw / 2, 0.0) ** 2)) if arched else h
        _box(Wd, (xc, 0.05, ph / 2), (pw - 0.05, 0.22, ph), 0.04)
    for zf in (0.25, 0.72):
        _box(I, (-w * 0.125, 0.19, hs * zf), (w * 0.75, 0.06, 0.2), 0.025)
        _box(I, (-w / 2 + 0.15, 0.2, hs * zf), (0.3, 0.08, 0.32), 0.03)
    xh, zh = w * 0.28, hs * 0.5
    _box(I, (xh, 0.2, zh + 0.3), (0.22, 0.05, 0.22), 0.02)
    _lathe(I, [(0.28 + 0.05 * math.cos(2 * PI * i / 6), 0.05 * math.sin(2 * PI * i / 6)) for i in range(6)], 14, True)
    _done(I, 0, (xh, 0.25, zh), Matrix.Rotation(PI / 2, 3, 'X'))
    names = {wood, iron}
    if surround:
        S = a.bm(surround)
        names.add(surround)
        _box(S, (0, 0.3, 0.1), (w + 1.3, 0.9, 0.2), 0.06)
        for sx in (-1, 1):
            _box(S, (sx * (w / 2 + 0.25), 0.2, hs / 2), (0.5, 0.6, hs), 0.1)
        if arched:
            _arch(S, (0, 0.2, hs), w, w / 2, 0.6, 0.5, 12, 7)
        else:
            _box(S, (0, 0.2, h + 0.25), (w + 1.0, 0.6, 0.5), 0.1)
    _commit(a, names, center, rz)

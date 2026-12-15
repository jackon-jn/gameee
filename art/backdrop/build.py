"""BACKDROP kit: far mountains/ridges/mesa (backdrop_far.glb) and near cliffs/isles/lip rock (backdrop_near.glb).
Run: blender -b --python art/backdrop/build.py"""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

FLOOR = -60.0


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def sstep(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def rn(x, y, seed, octs=4):
    """Ridged fractal noise, roughly 0..1."""
    tot, amp, f, norm = 0.0, 1.0, 1.0, 0.0
    for o in range(octs):
        n = noise.noise(Vector((x * f + seed * 13.1, y * f + seed * 7.7, seed * 3.3 + o)))
        tot += amp * (1 - abs(n)) ** 2
        norm += amp
        amp *= 0.5
        f *= 2.1
    return tot / norm


def sn(x, y, seed):
    return noise.noise(Vector((x + seed * 5.3, y + seed * 2.9, seed)))


def terrace(h, step, t):
    q = h / step
    fl = math.floor(q)
    tq = (fl + sstep(0.3, 0.7, q - fl)) * step
    return h * (1 - t) + tq * t


def mark_done(asset):
    """Flag all existing verts as placed so a later Asset.ico/box call does not transform them again."""
    for bm in asset.parts.values():
        lay = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
        for v in bm.verts:
            v[lay] = 1


def heightfield(asset, hs, sx, sy, floor, classify):
    """hs[j][i] heights over a (nx+1)x(ny+1) grid centred on the origin; flat-shaded tris, skirt to floor, bottom cap."""
    ny, nx = len(hs) - 1, len(hs[0]) - 1
    dx, dy = sx / nx, sy / ny
    P = lambda i, j: Vector((-sx / 2 + i * dx, -sy / 2 + j * dy, hs[j][i]))

    def tri(a, b, c):
        n = (b - a).cross(c - a)
        if n.length < 1e-9:
            return
        n.normalize()
        suf = classify((a.z + b.z + c.z) / 3, n.z, (a.x + b.x + c.x) / 3, (a.y + b.y + c.y) / 3)
        bm = asset.bm(suf)
        bm.faces.new([bm.verts.new(v) for v in (a, b, c)])

    for j in range(ny):
        for i in range(nx):
            a, b, c, d = P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)
            if (i + j) % 2 == 0:
                tri(a, b, c)
                tri(a, c, d)
            else:
                tri(a, b, d)
                tri(b, c, d)
    # skirt, walking the boundary counter-clockwise (outward = right of travel)
    ring = [(i, 0) for i in range(nx)] + [(nx, j) for j in range(ny)] + [(i, ny) for i in range(nx, 0, -1)] + [(0, j) for j in range(ny, 0, -1)]
    ring.append(ring[0])
    bm = asset.bm("Rock")
    for (i0, j0), (i1, j1) in zip(ring, ring[1:]):
        a, b = P(i0, j0), P(i1, j1)
        af, bf = Vector((a.x, a.y, floor)), Vector((b.x, b.y, floor))
        f = bm.faces.new([bm.verts.new(v) for v in (a, af, bf, b)])
        mid = (a + b) / 2
        assert f.normal.dot(Vector((mid.x, mid.y, 0))) > -1e-6, "skirt faces inward"
    cap = [Vector((P(i, j).x, P(i, j).y, floor)) for i, j in reversed(ring[:-1])]
    bm.faces.new([bm.verts.new(v) for v in cap])
    mark_done(asset)


def lathe(asset, profile, sufs, segs, jit=0.0, zjit=0.0, seed=0, cap_bottom=None, cap_top=None, center=(0, 0, 0), nscale=1.2):
    """Surface of revolution. profile = [(r,z)] bottom->top with the inside on the left; sufs[i] = suffix of segment i."""
    rings = []
    for (r, z) in profile:
        ring = []
        for k in range(segs):
            th = 2 * math.pi * k / segs
            c, s = math.cos(th), math.sin(th)
            n = noise.noise(Vector((c * nscale + seed * 3.7, s * nscale + seed * 1.3, z * 0.05 + seed)))
            n2 = noise.noise(Vector((c * 2.5 + seed, s * 2.5 - seed, z * 0.11)))
            rr = max(r, 0.05) * (1 + jit * (n + 0.4 * n2))
            ring.append(Vector((c * rr + center[0], s * rr + center[1], z + center[2] + zjit * n2)))
        rings.append(ring)
    for i in range(len(profile) - 1):
        bm = asset.bm(sufs[i])
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new([bm.verts.new(v) for v in (rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k])])
    if cap_bottom:
        bm = asset.bm(cap_bottom)
        bm.faces.new([bm.verts.new(v) for v in reversed(rings[0])])
    if cap_top:
        bm = asset.bm(cap_top)
        bm.faces.new([bm.verts.new(v) for v in rings[-1]])
    mark_done(asset)


# ---------------------------------------------------------------- far assets
def nm(a, b):
    return (abs(a) ** 4 + abs(b) ** 4) ** 0.25  # square-ish norm: the foot fills the footprint, no flat apron


def peak_shape(kind, u, v, seed):
    uw, vw = u + 0.14 * sn(u * 1.3, v * 1.3, seed), v + 0.14 * sn(u * 1.3 + 9, v * 1.3, seed)
    r = nm(uw, vw)
    n = rn(u * 2.6, v * 2.6, seed)
    if kind == "horn":
        s = max(0, 1 - r) ** 1.5 * (0.7 + 0.5 * n)
    elif kind == "twin":
        c1 = max(0, 1 - nm((uw + 0.34) / 0.75, vw / 0.8)) ** 1.4
        c2 = max(0, 1 - nm((uw - 0.36) / 0.7, (vw - 0.08) / 0.75)) ** 1.4 * 0.82
        s = max(c1, c2) * (0.7 + 0.5 * n)
    elif kind == "crest":
        jag = rn(u * 7.0, v * 1.6, seed, 5)
        s = max(0, 1 - nm(uw * 0.9, vw * 2.3)) ** 1.1 * (0.35 + 0.9 * jag)
    elif kind == "massif":
        b = 0.0
        for (cx, cy, w, hh) in ((-0.3, 0.1, 0.55, 0.85), (0.25, -0.1, 0.6, 1.0), (0.05, 0.3, 0.5, 0.7)):
            b = max(b, max(0, 1 - nm((uw - cx) / w, (vw - cy) / w)) ** 0.9 * hh)
        s = b * (0.7 + 0.5 * n) * sstep(1.0, 0.55, r) ** 0.5
    else:  # spire
        ang = math.atan2(vw, uw)
        s = max(0, 1 - r) ** 2.6 * (0.65 + 0.35 * math.cos(ang * 5 + 3 * sn(u, v, seed))) * (0.7 + 0.5 * n)
    win = clamp((1 - abs(u)) / 0.12) * clamp((1 - abs(v)) / 0.12)
    return s * win


def far_peak(name, origin, kind, w, d, h, seed, cells=64, tmix=0.3):
    raw = [[peak_shape(kind, -1 + 2 * i / cells, -1 + 2 * j / cells, seed) for i in range(cells + 1)] for j in range(cells + 1)]
    mx = max(max(r) for r in raw)
    hs = [[terrace(x / mx * h, h / 16, tmix) for x in r] for r in raw]
    a = Asset(name, origin)

    def cls(z, nz, x, y):
        if z > 0.55 * h and nz > 0.55:
            return "Snow"
        if z < 0.28 * h and nz > 0.8:
            return "Grass"
        return "Rock"

    heightfield(a, hs, w, d, FLOOR, cls)
    return a.finish()


def far_ridge(name, origin, seed, L=1600, D=400, h=300, snow=0.9):
    nx, ny = 64, 24
    hs = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u, v = -1 + 2 * i / nx, -1 + 2 * j / ny
            vw = v + 0.35 * sn(u * 2.2, 0.5, seed)
            crest = max(0, 1 - abs(vw) * 1.15) ** 1.25
            prof = 0.55 + 0.45 * math.sin(u * 3.4 + seed) * 0.5 + 0.4 * rn(u * 4.5, v * 1.4, seed, 4)
            win = clamp((1 - abs(u)) / 0.15) * clamp((1 - abs(v)) / 0.2)
            row.append(crest * prof * win)
        hs.append(row)
    mx = max(max(r) for r in hs)
    hs = [[terrace(x / mx * h, h / 10, 0.4) for x in r] for r in hs]
    a = Asset(name, origin)

    def cls(z, nz, x, y):
        if z > snow * h and nz > 0.8:
            return "Snow"
        if z < 0.6 * h and nz > 0.62:
            return "Grass"
        return "Rock"

    heightfield(a, hs, L, D, FLOOR, cls)
    return a.finish()


def mesa(name, origin, seed, R=100, H=220):
    a = Asset(name, origin)
    prof, sufs = [(R * 0.8, 0)], []
    z, r = 0.0, R * 0.8
    layers = 11
    rng = random.Random(seed)
    for i in range(layers):
        t = H * (0.86 / layers) * rng.uniform(0.75, 1.25)
        rn_ = R * (0.92 + 0.07 * math.sin(i * 1.3 + 0.6)) * rng.uniform(0.94, 1.0) if i < layers - 1 else R * 0.9
        prof.append((rn_ * 1.0, z + t * 0.15))   # steep, slightly flared wall
        sufs.append("Rock")
        prof.append((rn_ * 0.985, z + t))
        sufs.append("Rock")
        z += t
        if i < layers - 1:
            nr = R * (0.92 + 0.07 * math.sin((i + 1) * 1.3 + 0.6))
            prof.append((nr * 0.97, z + 0.5))  # small ledge back in (strata step)
            sufs.append("Rock")
            z += 0.5
    zt = z
    prof.append((R * 0.9, zt + 2.0)); sufs.append("Grass")  # top lip
    prof.append((R * 0.8, zt + 4.5)); sufs.append("Grass")
    prof.append((R * 0.35, zt + 6.0)); sufs.append("Grass")
    lathe(a, prof, sufs, 36, jit=0.1, zjit=1.5, seed=seed, cap_bottom="Rock", cap_top="Grass", nscale=1.6)
    for k in range(5):  # boulders at the foot
        th = k * 1.3 + 0.4
        a.ico("Rock", (math.cos(th) * R * 0.95, math.sin(th) * R * 0.95, 4), 12 + 3 * k % 5, 1, (1, 1, 0.6), 0.3, k)
    return a.finish()


# ---------------------------------------------------------------- near assets
# Rock language (same as art/nature/build.py): convex chunks carved by planes -> big flat facets with sharp creases,
# small chamfer on every edge, flat shading, Grass/Moss carpet on facets facing up (normal z > 0.6).
def hull(pts):
    """Closed convex hull of points as a bmesh."""
    bm = bmesh.new()
    for p in pts:
        bm.verts.new(p)
    r = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.delete(bm, geom=list({g for g in r["geom_interior"] + r["geom_unused"] if isinstance(g, bmesh.types.BMVert)}), context='VERTS')
    return bm


def clip(bm, n, d):
    """Keep the part of convex bm where p.n <= d; the cut closes as one flat facet. None when (almost) nothing is left."""
    n = Vector(n).normalized()
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4, plane_co=n * d, plane_no=n, clear_outer=True)
    pts = [v.co.copy() for v in bm.verts]
    bm.free()
    if len(pts) < 4 or max(p.dot(n) for p in pts) - min(p.dot(n) for p in pts) < 0.3:
        return None
    return hull(pts)


def through(bm, n, p):
    """Clip convex bm by the plane with normal n through point p (keeps the side behind n)."""
    n = Vector(n).normalized()
    return clip(bm, n, n.dot(Vector(p)))


def chisel(bm, n, depth):
    """Cut `depth` studs off convex bm from its outermost point along n (never more than 45% through)."""
    n = Vector(n).normalized()
    s = [v.co.dot(n) for v in bm.verts]
    return clip(bm, n, max(s) - min(depth, 0.45 * (max(s) - min(s))))


def cap_shell(faces, t):
    """Closed carpet t thick lifted straight up from the given rock facets (Grass/Moss cap)."""
    mc, lo, hi = bmesh.new(), {}, {}
    for f in faces:
        for v in f.verts:
            if v not in lo:
                lo[v], hi[v] = mc.verts.new(v.co), mc.verts.new(v.co + Vector((0, 0, t)))
    fs = set(faces)
    for f in faces:
        mc.faces.new([hi[v] for v in f.verts])
        mc.faces.new([lo[v] for v in reversed(f.verts)])
        for lp in f.loops:
            if sum(g in fs for g in lp.edge.link_faces) == 1:  # region border: vertical side wall
                p, q = lp.vert, lp.link_loop_next.vert
                mc.faces.new([lo[p], lo[q], hi[q], hi[p]])
    return mc


def put(a, suffix, bm):
    """Append a finished bmesh (asset space) to the asset part, flagged as already placed."""
    dst = a.bm(suffix)
    lay = dst.verts.layers.int.get("done") or dst.verts.layers.int.new("done")
    mp = {}
    for v in bm.verts:
        mp[v] = dst.verts.new(v.co)
        mp[v][lay] = 1
    for f in bm.faces:
        dst.faces.new([mp[v] for v in f.verts])
    bm.free()


CAP_T = {"Grass": 1.2, "Moss": 0.5}


def rock_out(a, bm, cap=None, bevel=0.45, base=-1.5):
    """Flat buried base, merge coplanar facets, chamfer edges, add to the asset.
    cap(z) names the carpet suffix (or None) for each up-facing facet by its height."""
    bm = bm and clip(bm, (0, 0, -1), -base)
    if bm is None:
        return
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1), verts=bm.verts[:], edges=bm.edges[:])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect='EDGES', clamp_overlap=True, profile=0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    groups = {}
    for f in bm.faces:
        s = cap and f.normal.z > 0.6 and cap(f.calc_center_median().z)
        if s:
            groups.setdefault(s, []).append(f)
    for s, fs in groups.items():
        put(a, s, cap_shell(fs, CAP_T[s]))
    put(a, "Rock", bm)


def slab(rng, x0, x1, y0, y1, z0, z1, ends=(0, 0), under=False, top=True):
    """Faceted convex rock piece in the box x0..x1, y0..y1, z0..z1, front facing -Y. The front is a row of big leaning
    facets (tangent planes of a bulge, so every facet shows) with a sloped top edge.
    ends: 0 buried, 1 free end (corner chamfer), 2 fracture (V groove)."""
    L, D, T = x1 - x0, y1 - y0, z1 - z0
    j = lambda s: rng.uniform(-s, s)
    bm = hull([Vector((x + j(0.03 * L), y + j(0.03 * D), z + j(0.04 * T))) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)])
    xm, hl = (x0 + x1) / 2 + j(0.1 * L), L / 2
    k = max(2, round(L / 12))
    A = min(rng.uniform(0.02, 0.05) * L, 0.35 * D)  # recess of the front at the piece ends
    for i in range(k):
        u = -1 + (2 * i + 1) / k + j(0.4 / k)
        bm = bm and through(bm, (2 * A * u / hl + j(0.18), -1, j(0.35)), (xm + u * hl, y0 + A * u * u + j(0.6), z0 + T * rng.uniform(0.35, 0.65)))
    b = math.radians(rng.uniform(30, 55))  # top edge leans back (not under an overhang: that reads as a slot)
    if top:
        bm = bm and through(bm, (j(0.2), -math.cos(b), math.sin(b)), (xm, y0 + rng.uniform(0.5, 2), z0 + T * rng.uniform(0.78, 0.9)))
    if under:  # overhanging band: sloped underside
        bm = bm and through(bm, (j(0.2), -rng.uniform(0.5, 0.9), -1), (xm, y0, z0 + T * rng.uniform(0.15, 0.3)))
    for s, e in zip((-1, 1), ends):
        if e == 0:  # buried end: slant it so the joint with the next piece runs diagonally, not as a brick joint
            bm = bm and chisel(bm, (s, -rng.uniform(0.2, 0.6), rng.choice((-1, 1)) * rng.uniform(0.4, 0.9)), rng.uniform(0.08, 0.16) * L)
        if e == 1:
            bm = bm and chisel(bm, (s, -rng.uniform(0.5, 1.2), j(0.4)), rng.uniform(0.12, 0.22) * min(L, D))
        elif e == 2:
            bm = bm and chisel(bm, (s, -rng.uniform(0.6, 1.0), j(0.3)), rng.uniform(2.0, 3.5))
    for _ in range(2):  # small chips on random corners
        bm = bm and chisel(bm, (j(1), -rng.uniform(0.2, 1), j(1)), rng.uniform(0.04, 0.08) * min(L, T))
    return bm


def chunk(rng, sx, sy, sz, cuts=7):
    """Faceted block about sx * sy * sz, base at z=0 (fallen rock)."""
    j = lambda s: rng.uniform(-s, s)
    bm = hull([Vector((x * sx / 2 + j(0.1 * sx), y * sy / 2 + j(0.1 * sy), z * sz + j(0.08 * sz))) for x in (-1, 1) for y in (-1, 1) for z in (0, 1)])
    for _ in range(cuts):
        bm = chisel(bm, (j(1), j(1), rng.uniform(-0.2, 1)), rng.uniform(0.1, 0.22) * min(sx, sy, sz))
    return bm


def bands(rng, zb, zt, T0, d):
    """Strata layout in the (un-dipped) band frame: band bottoms zs from zb past zt, and each band's front recess,
    stepping 3-6 studs in or out so every band boundary is a ledge or an overhang."""
    zs, fronts, f = [zb], [], rng.uniform(0, 0.12 * d)
    while zs[-1] < zt:
        zs.append(zs[-1] + T0 * rng.uniform(0.8, 1.2))
        fronts.append(f)
        step = rng.uniform(2.5, 5) * (1 if rng.random() < 0.65 else -1)  # mostly stepping back going up
        if not 0 <= f + step <= 0.35 * d:
            step = -step
        f = clamp(f + step, 0, 0.35 * d)
    return zs, fronts


def strata(a, rng, x0, x1, d, h, zs, fronts, fracs, M, dip, pivot, clipx=(True, True)):
    """Dipping rock bands along local x0..x1 (front -Y, flat back at +d/2). Each band is a row of overlapping faceted pieces
    (vertical creases between them), split by V grooves at the fracture x's. The stack dips `dip` about local Y through x=pivot
    and is cut at the ground and at a jagged skyline near h. Local->asset matrix M. Up-facing facets: Grass near the top, Moss below."""
    D = Matrix.Translation((pivot, 0, 0)) @ Matrix.Rotation(dip, 4, 'Y') @ Matrix.Translation((-pivot, 0, 0))
    cap = lambda z: "Grass" if z > h - 7 else "Moss"
    for i in range(len(zs) - 1):
        z0, z1 = zs[i], zs[i + 1]
        T = z1 - z0
        ov = 0.2 * T + 1.0
        cuts = sorted(fx + rng.uniform(-4, 4) for fx in fracs if rng.random() < 0.45)
        segs = list(zip([x0 + rng.uniform(-3, 2)] + cuts, cuts + [x1 + rng.uniform(-2, 3)]))
        for si, (s0, s1) in enumerate(segs):
            e0, e1 = (2 if si else 1), (2 if si < len(segs) - 1 else 1)
            x = s0
            while True:
                p1 = min(x + rng.uniform(28, 44), s1)
                if s1 - p1 < 14:
                    p1 = s1
                fy = -d / 2 + fronts[i] + rng.uniform(-2, 2)
                bm = slab(rng, x, p1, fy, d / 2 + 3, z0 - ov, z1 + ov, (e0 if x == s0 else 0, e1 if p1 == s1 else 0),
                          i > 0 and fronts[i] < fronts[i - 1] - 1, not (i + 1 < len(fronts) and fronts[i + 1] < fronts[i] - 1))
                c = Vector(((x + p1) / 2, 0, (z0 + z1) / 2))
                tilt = Matrix.Translation(c) @ Matrix.Rotation(math.radians(rng.uniform(-1.5, 1.5)), 4, 'X') @ Matrix.Translation(-c)
                bm and bmesh.ops.transform(bm, matrix=D @ tilt, verts=bm.verts[:])
                bm = bm and clip(bm, (0, 1, 0), d / 2)  # flat hidden back
                for s, xb, on in ((-1, x0, clipx[0]), (1, x1, clipx[1])):  # outer ends stay inside the footprint
                    if on:
                        bm = bm and through(bm, (s, 0, rng.uniform(-0.08, 0.08)), (xb + s, 0, h / 2))
                bm = bm and through(bm, (rng.uniform(-0.2, 0.2), rng.uniform(-0.15, 0.15), 1), (c.x, 0, h - 1.5 + rng.uniform(-2.5, 2.5)))  # skyline
                if bm and max(v.co.z for v in bm.verts) - min(v.co.z for v in bm.verts) < 0.5 * T:  # skyline left a thin plate
                    bm.free()
                    bm = None
                bm = bm and chisel(bm, (rng.uniform(-1, 1), -rng.uniform(0.3, 1), rng.uniform(0.5, 1)), rng.uniform(0.8, 2.5))
                if bm:
                    bmesh.ops.transform(bm, matrix=M, verts=bm.verts[:])
                    rock_out(a, bm, cap)
                if p1 >= s1:
                    break
                x = p1 - rng.uniform(0.2, 0.3) * (p1 - x)  # next piece overlaps this one
    for _ in range(rng.randint(2, 4)):  # fallen blocks at the foot
        s = rng.uniform(4, 8)
        bm = chunk(rng, s, s * rng.uniform(0.7, 1.0), s * rng.uniform(0.6, 0.9))
        x, y = rng.uniform(x0 + 6, x1 - 6), -d / 2 + rng.uniform(-2, 1)
        bmesh.ops.transform(bm, matrix=M @ Matrix.Translation((x, y, -0.8)) @ Matrix.Rotation(rng.uniform(0, 6.28), 4, 'Z'), verts=bm.verts[:])
        rock_out(a, bm, bevel=0.3)


def cliff(name, origin, w, d, h, seed):
    """Straight cliff, base centre at the origin, front faces -Y, flat back at +d/2."""
    a = Asset(name, origin)
    rng = random.Random(seed)
    dip = math.radians(rng.uniform(5, 10)) * rng.choice((-1, 1))
    rise = w / 2 * math.tan(abs(dip))
    zs, fronts = bands(rng, -rise - 2, h + rise + 2, h / max(3, min(5, round(h / 16))), d)
    fracs = [rng.uniform(-0.3, -0.08) * w, rng.uniform(0.08, 0.3) * w] if w > 90 else [rng.uniform(-0.15, 0.15) * w]
    strata(a, rng, -w / 2, w / 2, d, h, zs, fronts, fracs, Matrix.Identity(4), dip, 0.0)
    return a.finish()


def cliff_corner(name, origin, seed, arm=60, th=30, h=60):
    """Outside corner: L-shaped strata, corner points toward -X/-Y. Both arms share the band layout and dip about the corner
    line, so ledges wrap round it."""
    a = Asset(name, origin)
    rng = random.Random(seed)
    c = -th
    d1, d2 = (math.radians(rng.uniform(5, 9)) * rng.choice((-1, 1)) for _ in range(2))
    rise = (arm - c) * math.tan(max(abs(d1), abs(d2)))
    zs, fronts = bands(rng, -rise - 2, h + rise + 2, h / 4, th)
    # arm along +X, front faces -Y
    strata(a, rng, c, arm, th, h, zs, fronts, [rng.uniform(15, 35)], Matrix.Translation((0, c + th / 2, 0)), d1, c, (False, True))
    # arm along +Y, front faces -X: local x maps to world -Y, so the arm spans local x -arm..-c
    M2 = Matrix.Translation((c + th / 2, 0, 0)) @ Matrix.Rotation(-math.pi / 2, 4, 'Z')
    strata(a, rng, -arm, -c, th, h, zs, fronts, [-rng.uniform(15, 35)], M2, d2, -c, (True, False))
    return a.finish()


def float_isle(name, origin, seed, R, H, crystals):
    a = Asset(name, origin)
    rng = random.Random(seed)
    tip = 14.0
    prof = [(0.5, tip)] + [(R * rr, tip + H * zz) for rr, zz in ((0.15, 0.12), (0.3, 0.3), (0.45, 0.5), (0.6, 0.66), (0.78, 0.8), (0.93, 0.93), (1.0, 1.0))]
    sufs = ["Rock"] * (len(prof) - 1)
    top = tip + H
    lathe(a, prof, sufs, 16, jit=0.24, zjit=2.0, seed=seed, cap_bottom="Rock", cap_top=None, nscale=1.4)
    gp = [(R * 0.97, top - 1.5), (R * 1.04, top + 0.5), (R * 0.98, top + 2.5), (R * 0.8, top + 3.4), (R * 0.4, top + 4.0)]
    lathe(a, gp, ["Grass"] * 4, 14, jit=0.1, zjit=0.5, seed=seed + 5, cap_bottom="Grass", cap_top="Grass", nscale=1.4)
    for k in range(3):
        a.ico("Rock", (rng.uniform(-R * 0.5, R * 0.5), rng.uniform(-R * 0.5, R * 0.5), top + 3.6), rng.uniform(2, 3.5), 1, (1.2, 1, 0.8), 0.3, k)
    for k in range(5):  # hanging roots or crystals
        th = rng.uniform(0, 2 * math.pi)
        rho = rng.uniform(0.2, 0.55) * R
        zc = tip + H * (0.3 + 1.1 * (rho / R) * 0.5) * 0.9
        ln = min(zc - rng.uniform(0, 2), rng.uniform(9, 14))
        p = (math.cos(th) * rho, math.sin(th) * rho, zc)
        if crystals:
            a.cyl("Rune", p, 1.7, 0.2, ln, segs=5, rx=math.pi, ry=rng.uniform(-0.3, 0.3), rz=th)
        else:
            a.cyl("Bark", p, 1.3, 0.15, ln, segs=6, rx=math.pi, ry=rng.uniform(-0.3, 0.3), rz=th)
    if crystals:
        for k in range(4):  # crystals on the grassy top too
            th = rng.uniform(0, 2 * math.pi)
            a.cyl("Rune", (math.cos(th) * R * 0.45, math.sin(th) * R * 0.45, top + 3.4), 1.6, 0.2, rng.uniform(5, 9), segs=5,
                  ry=rng.uniform(-0.3, 0.3), rz=th)
    return a.finish()


def lip_rock(name, origin, seed):
    """40 x 30 rock lip: two side masses and a lower channel bed (water, no moss) between them, all sloping down to the lip at -Y."""
    a = Asset(name, origin)
    rng = random.Random(seed)
    for x0, x1, zf, zb, cap in ((-20, -5.5, 6.0, 16.5, "Moss"), (5.5, 20, 5.0, 17.5, "Moss"), (-8, 8, 1.5, 12.5, None)):
        bm = slab(rng, x0, x1, -15, 15, -1.5, zb + 2, (1, 1))
        s = (zb - zf) / 30  # top plane falls from zb at the back to zf at the lip
        bm = through(bm, (0, -s, 1), (0, -15, zf))
        for _ in range(3 if cap else 0):  # break the mass tops into tilted facets; the channel bed stays one plane for the water
            x, y = rng.uniform(x0, x1), rng.uniform(-12, 12)
            bm = bm and through(bm, (rng.uniform(-0.3, 0.3), -s + rng.uniform(-0.2, 0.2), 1), (x, y, zf + s * (y + 15) - rng.uniform(0.4, 1.5)))
        for sx in (-1, 1):  # faceted sides
            bm = bm and chisel(bm, (sx, rng.uniform(-0.4, 0.4), rng.uniform(-0.2, 0.4)), rng.uniform(1.0, 2.5))
        for _ in range(2):  # rounded-off lip: two more chamfers along the front top edge
            bm = bm and chisel(bm, (rng.uniform(-0.3, 0.3), -1, rng.uniform(0.5, 1.6)), rng.uniform(1.0, 2.5))
        zm = (zf + zb) / 2
        rock_out(a, bm, cap and (lambda z, zm=zm: "Moss" if z > zm else None), 0.35)  # moss on the upper, back half only
    return a.finish()


# ---------------------------------------------------------------- build
def main():
    reset()
    far, near = [], []
    S = 2100
    peaks = [("Mountain_A", "horn", 1100, 1100, 800, 1), ("Mountain_B", "twin", 1500, 1000, 700, 2), ("Mountain_C", "crest", 1800, 900, 560, 3),
             ("Mountain_D", "massif", 1700, 1300, 520, 4), ("Mountain_E", "spire", 900, 900, 950, 5)]
    i = 0
    for nm, kind, w, d, h, sd in peaks:
        far += far_peak(nm, (i * S, 0, 0), kind, w, d, h, sd)
        i += 1
    far += far_ridge("Ridge_A", (i * S, 0, 0), 11, h=320, snow=0.93); i += 1
    far += far_ridge("Ridge_B", (i * S, 0, 0), 12, h=270, snow=2.0); i += 1
    far += mesa("Mesa_A", (i * S, 0, 0), 21)

    N = 150
    NY = -3000  # near assets sit away from the far ones
    near += cliff("Cliff_A", (0, NY, 0), 100, 30, 60, 31)
    near += cliff("Cliff_B", (N, NY, 0), 120, 36, 75, 32)
    near += cliff("Cliff_C", (2 * N, NY, 0), 75, 25, 45, 33)
    near += cliff_corner("CliffCorner_A", (3 * N, NY, 0), 34)
    near += float_isle("FloatIsle_A", (4 * N, NY, 0), 41, 19, 22, False)
    near += float_isle("FloatIsle_B", (5 * N, NY, 0), 42, 15, 20, True)
    near += lip_rock("LipRock_A", (6 * N, NY, 0), 51)

    bad = check(far) + check(near)
    for o in far + near:
        d = o.dimensions
        assert max(d) <= 2000, (o.name, tuple(d))
        print("DIM", o.name, round(d.x), round(d.y), round(d.z))
    # per-asset triangle total for far (limit 10,000 per mesh, brief)
    export_glb(far, "backdrop_far.glb")
    export_glb(near, "backdrop_near.glb")

    # renders
    w = bpy.data.worlds.new("W"); w.color = (0.55, 0.62, 0.72); bpy.context.scene.world = w
    render("backdrop_far_overview.png", (3.5 * S, 0, 150), 17000, 12, 8, 40, (2000, 600))
    render("backdrop_far_mountains.png", (2 * S, 0, 300), 5200, 10, 25, 40)
    render("backdrop_far_ridge_mesa.png", (6.4 * S, 0, 150), 3800, 12, 25, 40)
    render("backdrop_far_mesa.png", (7 * S, 0, 120), 520, 10, 30, 40)
    render("backdrop_near_overview.png", (3 * N, NY, 30), 520, 20, 20, 40, (1800, 800))
    render("backdrop_near_cliffA.png", (0, NY, 28), 130, 10, -15, 40)
    render("backdrop_near_cliffA_low.png", (0, NY, 26), 75, 4, 25, 35)
    render("backdrop_near_cliffB.png", (N, NY, 34), 160, 12, 18, 40)
    render("backdrop_near_cliffC.png", (2 * N, NY, 22), 125, 10, -20, 40)
    render("backdrop_near_corner.png", (3 * N + 10, NY + 10, 28), 140, 10, -40, 40)
    render("backdrop_near_isles.png", (4.5 * N, NY, 22), 150, 14, 15, 40)
    render("backdrop_near_isleB.png", (5 * N, NY, 22), 90, 14, -20, 40)
    render("backdrop_near_lip.png", (6 * N, NY, 8), 70, 18, -25, 40)
    print("BUILD DONE, failures:", bad)


main()

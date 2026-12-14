"""NATURE kit for Gameeee: trees, bushes, rocks, grass, flowers, props. Run:
blender -b --python art/nature/build.py   (output art/export/nature.glb, renders art/renders/nature_*.png)"""
import sys, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

V = Vector
Z = V((0, 0, 1))
PALETTE["Ground"] = (150, 156, 104)
SMOOTH = {"Bark", "Grass", "Plaster"}


# ---------- helpers ----------
def orient(bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def merge(a, suffix, tmp, center=(0, 0, 0), rz=0.0, tilt=(0.0, 0.0)):
    """Copy a temp bmesh into the asset's bmesh for `suffix` (rotated, then moved)."""
    bm = a.bm(suffix)
    lay = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
    m = (Matrix.Translation(V(center)) @ Matrix.Rotation(rz, 4, 'Z') @ Matrix.Rotation(tilt[1], 4, 'Y')
         @ Matrix.Rotation(tilt[0], 4, 'X'))
    mp = {}
    for v in tmp.verts:
        nv = bm.verts.new(m @ v.co)
        nv[lay] = 1
        mp[v] = nv
    for f in tmp.faces:
        try:
            bm.faces.new([mp[v] for v in f.verts])
        except ValueError:
            pass
    tmp.free()


def blob(r, sub=2, sc=(1, 1, 1), j=0.22, j2=0.07, seed=0, cut=None, under=False):
    """Noise-displaced icosphere. cut=z (unit sphere) removes everything below and closes it flat."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub + 1, radius=1.0)  # Blender: sub 1=20 tris, 2=80, 3=320, 4=1280
    off = V((seed * 7.31, seed * 3.17, seed * 5.71))
    for v in bm.verts:
        p = v.co.copy()
        d = 1 + j * noise.noise(p * 1.3 + off) + j2 * noise.noise(p * 3.1 + off * 1.7) + 0.35 * j2 * noise.noise(p * 7.0 + off * 2.3)
        q = p * d
        if under and q.z < -0.25:
            q.z = -0.25 + (q.z + 0.25) * 0.45
        v.co = V((q.x * sc[0], q.y * sc[1], q.z * sc[2])) * r
    if cut is not None:
        zc = cut * r
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < zc], context='FACES')
        bnd = [e for e in bm.edges if e.is_boundary]
        for e in bnd:
            for v in e.verts:
                v.co.z = zc
        bmesh.ops.holes_fill(bm, edges=bnd, sides=64)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_edges], context='VERTS')
    return orient(bm)


def tube(pts, radii, segs=8, squash=1.0, caps=(True, True)):
    """Tapered swept tube along a polyline (closed, outward normals)."""
    pts = [V(p) for p in pts]
    bm = bmesh.new()
    rings, n = [], None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if n is None:
            n = t.cross(Z)
            if n.length < 0.01:
                n = t.cross(V((1, 0, 0)))
        else:
            n = n - t * n.dot(t)
        n = n.normalized()
        b = t.cross(n)
        r = max(radii[i], 0.02)
        rings.append([bm.verts.new(p + (n * math.cos(6.2832 * k / segs) + b * math.sin(6.2832 * k / segs) * squash) * r)
                      for k in range(segs)])
    for i in range(len(rings) - 1):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new([rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]])
    if caps[0]:
        bm.faces.new(rings[0])
    if caps[1]:
        bm.faces.new(rings[-1])
    return orient(bm)


def bez(p0, c, p1, n):
    p0, c, p1 = V(p0), V(c), V(p1)
    return [(1 - t) ** 2 * p0 + 2 * t * (1 - t) * c + t * t * p1 for t in [i / (n - 1) for i in range(n)]]


def lerp_r(n, r0, r1, p=1.0):
    return [r0 + (r1 - r0) * (i / (n - 1)) ** p for i in range(n)]


def polar(ang, rad, z=0.0):
    return V((math.cos(ang) * rad, math.sin(ang) * rad, z))


def roots(a, rng, n, r0, rlen, zt, rr, suffix="Bark", c=(0, 0), a0=None):
    a0 = rng.random() * 6.28 if a0 is None else a0
    for k in range(n):
        ang = a0 + k * 6.2832 / n + rng.uniform(-0.25, 0.25)
        L = rlen * rng.uniform(0.8, 1.2)
        p0 = V(c).to_3d() + polar(ang, r0 * 0.6, zt)
        p1 = V(c).to_3d() + polar(ang, L, -0.35)
        ctl = V(c).to_3d() + polar(ang + 0.2, r0 + (L - r0) * 0.35, zt * 0.25)
        merge(a, suffix, tube(bez(p0, ctl, p1, 5), lerp_r(5, rr, rr * 0.3, 0.8), segs=6, caps=(False, True)))


# ---------- trees ----------
def oak(a, seed, T, W, trunks, canopy_xy=(0, 0), leaf="Leaf", dark="LeafDark"):
    rng = random.Random(seed)
    cz = T - 0.30 * W
    cx, cy = canopy_xy
    blobs = []  # (centre, r, sc, suffix, tag)
    a0 = rng.random() * 6.28
    for k in range(4):  # low tier, dark
        ang = a0 + k * 1.5708 + rng.uniform(-0.25, 0.25)
        c = polar(ang, 0.34 * W * rng.uniform(0.9, 1.1), cz - 0.13 * W + rng.uniform(-1, 1)) + V((cx, cy, 0))
        blobs.append((c, 0.18 * W * rng.uniform(0.9, 1.1), (1.1, 1.1, 0.8), dark, "low"))
    for k in range(3):  # mid tier, outer, light
        ang = a0 + 0.78 + k * 2.094 + rng.uniform(-0.2, 0.2)
        c = polar(ang, 0.30 * W * rng.uniform(0.9, 1.1), cz + 0.02 * W) + V((cx, cy, 0))
        blobs.append((c, 0.17 * W * rng.uniform(0.9, 1.1), (1.05, 1.05, 0.85), leaf, "mid"))
    for k in range(2):  # top tier
        ang = a0 + 0.4 + k * 3.14
        c = polar(ang, 0.12 * W, cz + 0.15 * W) + V((cx, cy, 0))
        blobs.append((c, 0.17 * W * rng.uniform(0.92, 1.05), (1.0, 1.0, 0.85), leaf, "top"))
    blobs.append((V((cx, cy, cz)), 0.21 * W, (1, 1, 0.8), dark, "core"))
    midn = 0
    for i, (c, r, sc, suf, tag) in enumerate(blobs):
        sub = 2
        if tag == "top" or (tag == "mid" and midn < (0 if leaf == dark else 2)):
            sub = 3
        midn += tag == "mid"
        merge(a, suf, blob(r, sub, sc, j=0.30, j2=0.12, seed=seed * 10 + i, under=True), c)
    low = [b for b in blobs if b[4] == "low"]
    mid = [b for b in blobs if b[4] == "mid"]
    for ti, (base, top, r0) in enumerate(trunks):
        topz = cz - 0.12 * W
        n = 10
        ctl = V((base[0] * 0.5 + top[0] * 0.2, base[1] * 0.5 + top[1] * 0.2, topz * 0.55))
        path = bez((base[0], base[1], -0.6), ctl, (top[0], top[1], topz), n)
        rad = [r0 * (1 - 0.42 * (i / (n - 1))) + r0 * 0.9 * math.exp(-(i / (n - 1)) * 14) for i in range(n)]
        merge(a, "Bark", tube(path, rad, segs=10))
        roots(a, rng, 5 if len(trunks) == 1 else 4, r0, r0 * 2.6, 3.2, r0 * 0.6, c=(base[0], base[1]))
        nl = 4 if len(trunks) == 1 else 2
        targets = ([low[0], mid[0], low[2], mid[1]] if len(trunks) == 1 else [(low[0], mid[0]), (low[2], mid[1])][ti])
        for k, tb in enumerate(targets[:nl]):
            tgt = tb[0]
            start = path[-2]
            end = V((tgt.x * 0.6 + start.x * 0.4, tgt.y * 0.6 + start.y * 0.4, tgt.z + 1.0))
            mid_c = V((start.x * 0.5 + end.x * 0.5, start.y * 0.5 + end.y * 0.5, start.z + (end.z - start.z) * 0.3))
            merge(a, "Bark", tube(bez(start, mid_c, end, 6), lerp_r(6, r0 * 0.62, r0 * 0.22), segs=8, caps=(False, True)))


def tier(R, h, rng, N=36):
    """Drooping conifer tier: apex, sagging mid ring, jagged notched rim, closed underside."""
    bm = bmesh.new()
    apex = bm.verts.new((0, 0, h))
    under = bm.verts.new((0, 0, h * 0.2))
    rim, mid = [], []
    for k in range(N):
        ang = 6.2832 * k / N
        tip = k % 2 == 0
        rr = R * (1.0 if tip else 0.7) * rng.uniform(0.92, 1.06)
        rim.append(bm.verts.new(polar(ang, rr, 0.0 if tip else 1.0 + rng.uniform(0, 0.5))))
        mid.append(bm.verts.new(polar(ang, R * 0.55 * (1.0 if tip else 0.93), h * 0.38 + rng.uniform(-0.3, 0.3) - (0 if tip else 0.3))))
    for k in range(N):
        k2 = (k + 1) % N
        bm.faces.new([apex, mid[k], mid[k2]])
        bm.faces.new([mid[k], rim[k], rim[k2], mid[k2]])
        bm.faces.new([under, rim[k2], rim[k]])
    return orient(bm)


def pine(a, seed, T, n):
    rng = random.Random(seed)
    R = 0.25 * T
    pts = [(rng.uniform(-0.2, 0.2) * (i / 5), rng.uniform(-0.2, 0.2) * (i / 5), -0.5 + (T * 0.97) * i / 5) for i in range(6)]
    rad = [2.0 * (1 - i / 5) + 0.35 + (1.2 * math.exp(-i * 2.2)) for i in range(6)]
    merge(a, "Bark", tube(pts, rad, segs=9))
    roots(a, rng, 4, 2.0, 5.0, 2.0, 0.9)
    z0, z1 = 0.13 * T, 0.76 * T
    dz = (z1 - z0) / (n - 1)
    for i in range(n):
        f = i / (n - 1)
        z = z0 + f * (z1 - z0)
        h = min(dz * 2.1 + 2.0, T - z) if i < n - 1 else T - z + 0.5
        merge(a, "Pine", tier(R * (1 - 0.8 * f) * rng.uniform(0.95, 1.05), h, rng), (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), z),
              rz=rng.random() * 6.28, tilt=(rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03)))


def branch(a, rng, p, d, L, r, depth):
    d = V(d).normalized()
    side = d.cross(Z)
    if side.length < 0.01:
        side = V((1, 0, 0))
    side.normalize()
    ctl = p + d * (L * 0.5) + side * rng.uniform(-1, 1) * L * 0.18
    end = p + d * L + side * rng.uniform(-1, 1) * L * 0.12 + V((0, 0, L * 0.1))
    path = bez(p, ctl, end, 6)
    merge(a, "Bark", tube(path, lerp_r(6, r, r * 0.25), segs=6, caps=(False, True)))
    if depth > 0:
        for t_i, sgn in ((3, 1), (4, -1)):
            nd = (end - path[t_i]).normalized() * 0.6 + side * sgn * 0.8 + V((0, 0, 0.35))
            branch(a, rng, path[t_i], nd, L * 0.55, r * 0.55, depth - 1)
        branch(a, rng, end, (end - path[-2]).normalized() + V((0, 0, 0.3)), L * 0.4, r * 0.3, 0)


def dead(a, seed, T=25):
    rng = random.Random(seed)
    n = 13
    path = []
    for i in range(n):
        t = i / (n - 1)
        path.append(V((1.7 * math.sin(t * 5.5) * (0.3 + t), 1.5 * math.cos(t * 4.3 + 0.5) * t - 0.4, -0.5 + T * 0.92 * t)))
    rad = [2.1 * (1 - i / (n - 1)) ** 0.85 + 0.3 + 1.3 * math.exp(-i * 1.6) for i in range(n)]
    merge(a, "Bark", tube(path, rad, segs=9))
    roots(a, rng, 4, 2.0, 5.5, 2.6, 0.8)
    for idx, ang in ((6, 0.5), (8, 2.6), (9, 4.4), (11, 1.4)):
        p = path[idx]
        branch(a, rng, p, polar(ang, 1.0, 0.8), 8.0 - (idx - 6) * 0.5, rad[idx] * 0.8, 1)
    branch(a, rng, path[-1], (0.3, 0.2, 1.0), 4.5, 0.6, 1)
    branch(a, rng, path[-2], (-0.7, 0.3, 0.9), 5.0, 0.6, 1)


def bush(a, seed, n, W, flowers=False):
    rng = random.Random(seed)
    cs = []
    for i in range(n):
        if i < 3:
            ang = i * 2.094 + rng.uniform(-0.3, 0.3)
            r, c, sub = W * 0.28 * rng.uniform(0.9, 1.1), polar(ang, W * 0.2), 2
        else:
            ang = (i - 3) * (6.28 / max(n - 3, 1)) + rng.uniform(-0.3, 0.3) + 0.5
            r, c, sub = W * 0.17 * rng.uniform(0.9, 1.15), polar(ang, W * 0.36), 1
        c.z = r * 0.5 + rng.uniform(0, 0.4)
        suf = "LeafDark" if (i == 0 or (i >= 3 and i % 2 == 1)) else "Leaf"
        merge(a, suf, blob(r, sub, (1, 1, 0.85), j=0.42, j2=0.16, seed=seed * 5 + i, cut=-0.45), c)
        cs.append((c, r))
    if flowers:
        for i in range(16):
            c, r = cs[rng.randrange(n)]
            d = V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(0.35, 1.0))).normalized()
            merge(a, "Petal", blob(0.36, 0, j=0.1), c + d * r * 0.98)


def hull(pts):
    bm = bmesh.new()
    for p in pts:
        bm.verts.new(p)
    r = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.delete(bm, geom=list({g for g in r["geom_interior"] + r["geom_unused"] if isinstance(g, bmesh.types.BMVert)}), context='VERTS')
    return bm


def clip(bm, n, d):
    """Keep the part of convex bm where p.n <= d; the cut closes as one flat facet."""
    n = V(n).normalized()
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4, plane_co=n * d, plane_no=n, clear_outer=True)
    pts = [v.co.copy() for v in bm.verts]
    bm.free()
    return hull(pts)


def cap_shell(faces, t):
    """Closed carpet t thick lifted straight up from the given rock facets (moss cap)."""
    mc, lo, hi = bmesh.new(), {}, {}
    for f in faces:
        for v in f.verts:
            if v not in lo:
                lo[v], hi[v] = mc.verts.new(v.co), mc.verts.new(v.co + Z * t)
    fs = set(faces)
    for f in faces:
        mc.faces.new([hi[v] for v in f.verts])
        mc.faces.new([lo[v] for v in reversed(f.verts)])
        for lp in f.loops:
            if sum(g in fs for g in lp.edge.link_faces) == 1:  # region border: vertical side wall
                p, q = lp.vert, lp.link_loop_next.vert
                mc.faces.new([lo[p], lo[q], hi[q], hi[p]])
    return mc


def rock(a, rng, w, d, H, c=(0, 0, 0), moss=False, rz=0.0, planes=12, chips=5, sink=0.3, split=False, deep=2):
    """Faceted boulder: a block cut by `planes` big flat facets and `chips` small ones, then sized to exactly w x d x H
    (H includes the `sink` buried below z=0). split: a crack opens it into two halves leaning apart."""
    j = lambda s: rng.uniform(-s, s)
    ax = V((w / 2, d / 2, H / 2))
    sup = lambda n: math.sqrt((ax.x * n.x) ** 2 + (ax.y * n.y) ** 2 + (ax.z * n.z) ** 2)  # ellipsoid support distance
    bm = hull([V((x * ax.x, y * ax.y, z * ax.z)) * 1.3 for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)])
    ph = rng.uniform(0, 6.283)
    for i in range(planes):  # big facets on golden-spiral directions, top to below the equator
        z = max(-0.5, min(1.0, 1 - 1.45 * (i + 0.5) / planes + j(0.12)))
        t = ph + i * 2.39996 + j(0.3)
        n = V((math.sqrt(1 - z * z) * math.cos(t), math.sqrt(1 - z * z) * math.sin(t), z))
        bm = clip(bm, n, sup(n) * rng.uniform(0.8, 0.97))
    for _ in range(deep):  # a few deep cuts break the round outline into big broken faces
        n = V((j(1), j(1), rng.uniform(0.15, 0.7))).normalized()
        bm = clip(bm, n, max(v.co.dot(n) for v in bm.verts) - rng.uniform(0.12, 0.2) * w)
    for _ in range(chips):
        n = V((j(1), j(1), rng.uniform(-0.3, 1))).normalized()
        bm = clip(bm, n, max(v.co.dot(n) for v in bm.verts) - rng.uniform(0.05, 0.11) * w)
    parts = [bm]
    if split:
        a0 = j(0.4)  # crack runs front to back, so it shows from the front
        n, o, gap = V((math.cos(a0), math.sin(a0), 0)), j(0.12) * w, 0.05 * w
        piv, tax = n * o - Z * ax.z, n.cross(Z)
        parts = []
        for p, s in ((clip(bm.copy(), n, o), 1), (clip(bm, -n, -o), -1)):  # -n half leans toward -n, +n half toward +n
            m = Matrix.Translation(-s * n * gap / 2 + piv) @ Matrix.Rotation(s * math.radians(rng.uniform(4, 8)), 4, tax) @ Matrix.Translation(-piv)
            bmesh.ops.transform(p, matrix=m, verts=p.verts[:])
            parts.append(p)
    tilt = Matrix.Translation(Z * (ax.z - sink)) @ Matrix.Rotation(j(0.12), 4, 'X') @ Matrix.Rotation(j(0.12), 4, 'Y')
    for p in parts:
        bmesh.ops.transform(p, matrix=tilt, verts=p.verts[:])
    parts = [clip(p, (0, 0, -1), sink) for p in parts]  # flat buried base
    vs = [v.co for p in parts for v in p.verts]
    lo = V([min(v[k] for v in vs) for k in range(3)])
    hi = V([max(v[k] for v in vs) for k in range(3)])
    fit = (Matrix.Translation(V((0, 0, -sink))) @ Matrix.Diagonal(V((w / (hi.x - lo.x), d / (hi.y - lo.y), H / (hi.z - lo.z), 1)))
           @ Matrix.Translation(-V(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))))
    off = max(0.2, min(0.5, 0.02 * w))
    for p in parts:
        bmesh.ops.transform(p, matrix=fit, verts=p.verts[:])
        bmesh.ops.remove_doubles(p, verts=p.verts[:], dist=2.2 * off)  # no edge shorter than the bevel, or clamp_overlap flattens it
        p = hull([v.co.copy() for v in p.verts])
        bmesh.ops.dissolve_limit(p, angle_limit=math.radians(2), verts=p.verts[:], edges=p.edges[:])
        bmesh.ops.bevel(p, geom=p.edges[:], offset=off, segments=1, affect='EDGES', clamp_overlap=True, profile=0.5)
        orient(p)
        if moss:
            top = [f for f in p.faces if f.normal.z > 0.7]
            if top:
                merge(a, "Moss", cap_shell(top, 0.12 + 0.012 * w), c, rz=rz)
        merge(a, "Rock", p, c, rz=rz)


def blades(a, rng, n, hmax, spread, suffix="Grass", w=0.16, cattails=0):
    for i in range(n):
        ang = rng.random() * 6.28
        base = polar(ang, spread * math.sqrt(rng.random()) * 0.5, -0.1)
        h = hmax * (0.55 + 0.45 * rng.random())
        out = polar(ang + rng.uniform(-0.5, 0.5), 1.0)
        bend = rng.uniform(0.15, 0.5) * h
        pts = [base + out * bend * t * t + V((0, 0, h * t)) for t in (0, 0.33, 0.66, 1.0)]
        merge(a, suffix, tube(pts, [w, w * 0.8, w * 0.5, 0.0], segs=3, caps=(True, False)))
        if i < cattails:
            d = (pts[-1] - pts[-2]).normalized()
            e = pts[-1]
            merge(a, "Bark", tube([e - d * 1.1, e - d * 0.85, e + d * 0.0, e + d * 0.35], [0.1, 0.3, 0.3, 0.1], segs=6))


def flower_head(a, suffix, c, rng, size, glow=False):
    if glow:
        merge(a, suffix, blob(size * 0.85, 1, j=0.1), c)
        return
    ang0 = rng.random() * 6.28
    for k in range(5):
        ang = ang0 + k * 1.2566
        merge(a, suffix, blob(size, 0, (0.45, 1.0, 0.3), j=0.1), c + polar(ang, size * 0.7, 0.0), rz=ang - 1.5708, tilt=(0.5, 0))
    merge(a, "Gold", blob(size * 0.38, 0, j=0.05), c + V((0, 0, 0.12)))


def flowers(a, seed, n, glow=False):
    rng = random.Random(seed)
    for i in range(n):
        ang = rng.random() * 6.28
        base = polar(ang, 2.0 * math.sqrt(rng.random()), -0.1)
        h = rng.uniform(1.3, 2.4)
        lean = polar(rng.random() * 6.28, rng.uniform(0.1, 0.4))
        pts = [base, base + lean * 0.4 + V((0, 0, h * 0.5)), base + lean + V((0, 0, h))]
        merge(a, "Grass", tube(pts, [0.09, 0.07, 0.06], segs=4))
        flower_head(a, "PetalGlow" if glow else "Petal", pts[-1], rng, 0.55 if not glow else 0.5, glow)
    for i in range(6):  # a few leaf blades at the base
        ang = rng.random() * 6.28
        b = polar(ang, 1.3 * rng.random(), -0.1)
        o = polar(ang, 1.0)
        merge(a, "Grass", tube([b, b + o * 0.35 + V((0, 0, 0.7)), b + o * 0.9 + V((0, 0, 1.0))], [0.13, 0.1, 0.0], segs=3, caps=(True, False)))


def mushrooms(a, seed):
    rng = random.Random(seed)
    spots = [(0, 0, 2.3), (2.3, 0.6, 1.6), (-1.6, 1.9, 1.3), (-1.2, -2.0, 1.0), (1.4, -1.7, 0.85), (3.2, -1.5, 0.7)]
    for i, (x, y, cr) in enumerate(spots):
        h = cr * rng.uniform(1.3, 1.7) + 0.4
        lean = polar(rng.random() * 6.28, 0.12 * h)
        pts = [V((x, y, -0.15)), V((x, y, 0)) + V((lean.x * 0.5, lean.y * 0.5, h * 0.5)), V((x, y, 0)) + V((lean.x, lean.y, h))]
        merge(a, "Plaster", tube(pts, [cr * 0.42, cr * 0.32, cr * 0.28], segs=8, caps=(True, False)))
        top = pts[-1] + V((0, 0, -cr * 0.05))
        tl = (rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1))
        merge(a, "RoofRed", blob(cr, 2, (1, 1, 0.55), j=0.08, j2=0.04, seed=i + seed, cut=0.0), top, tilt=tl)
        for k in range(4 if cr > 1.2 else 2):
            ang = rng.random() * 6.28
            sp = polar(ang, cr * rng.uniform(0.3, 0.65))
            sp.z = cr * 0.55 * math.sqrt(max(1 - (sp.length / cr) ** 2, 0)) + 0.02
            merge(a, "Plaster", blob(cr * 0.15, 0, (1, 1, 0.5), j=0.0), top + sp)


def log(a, seed):
    rng = random.Random(seed)
    n = 12
    pts = [V((-9 + 18 * i / (n - 1), 0.5 * math.sin(i * 0.9) , 1.85 + 0.12 * math.sin(i * 1.3 + 1))) for i in range(n)]
    rad = [1.85 * (1 + 0.05 * math.sin(i * 2.1)) + (0.25 if i in (0, n - 1) else 0) for i in range(n)]
    merge(a, "Bark", tube(pts, rad, segs=12))
    for sgn in (-1, 1):
        e = pts[0] if sgn < 0 else pts[-1]
        merge(a, "Wood", tube([e + V((sgn * 0.0, 0, 0)), e + V((sgn * 0.25, 0, 0))], [1.5, 1.5], segs=12))
    for x, side, L in ((-3.0, 1, 3.4), (4.5, -1, 2.6)):
        p = V((x, 0.3 * side, 2.6))
        merge(a, "Bark", tube([p, p + V((0.4, side * 1.5, 0.8)), p + V((0.8, side * 3.2, 1.1 * L / 3))], [0.7, 0.55, 0.3], segs=6, caps=(False, True)))
    for i, x in enumerate((-6.2, -2.0, 2.4, 6.0)):
        r = rng.uniform(1.7, 2.3)
        merge(a, "Moss", blob(r, 2, (1.6, 0.85, 0.4), j=0.18, seed=i + 3), V((x, 0.3 * math.sin(x * 0.45), 3.15)), rz=rng.uniform(-0.3, 0.3))


def stump(a, seed):
    rng = random.Random(seed)
    path = [V((0, 0, -0.6)), V((0, 0, 0.6)), V((0.1, 0, 2.0)), V((0.1, 0.1, 3.4))]
    merge(a, "Bark", tube(path, [3.6, 2.7, 2.4, 2.2], segs=12))
    merge(a, "Wood", tube([V((0.1, 0.1, 3.38)), V((0.1, 0.1, 3.58))], [2.0, 2.0], segs=12))
    roots(a, rng, 5, 2.4, 6.0, 2.4, 1.4)
    merge(a, "Moss", blob(1.4, 2, (1.4, 0.9, 0.4), j=0.2, seed=2), V((-3.6, 1.0, 0.25)), rz=0.5)


def lily(a, seed):
    rng = random.Random(seed)
    pads = [(-1.9, 0.9, 1.7), (1.8, 1.5, 1.4), (0.5, -1.9, 1.8), (-2.3, -2.1, 1.0), (3.0, -0.5, 0.9)]
    for pi, (x, y, r) in enumerate(pads):
        bm = bmesh.new()
        notch = rng.random() * 6.28
        ang = [notch + 0.35 + (6.2832 - 0.7) * k / 18 for k in range(19)]
        top = [bm.verts.new(V((0, 0, 0.12)))] + [bm.verts.new(polar(t, r * rng.uniform(0.95, 1.03), 0.14 if k % 2 else 0.12)) for k, t in enumerate(ang)]
        bot = [bm.verts.new((v.co.x, v.co.y, 0.0)) for v in top]
        m = len(top)
        bm.faces.new(top)
        bm.faces.new(bot[::-1])
        for k in range(m):
            k2 = (k + 1) % m
            bm.faces.new([top[k], top[k2], bot[k2], bot[k]])
        merge(a, "Leaf", orient(bm), (x, y, 0.02), rz=0.0)
        if pi in (0, 2):
            for k in range(6):
                t = k * 1.047 + pi
                merge(a, "Petal", blob(0.55, 0, (0.4, 1.0, 0.3), j=0.08), V((x, y, 0.14)) + polar(t, 0.4, 0.1), rz=t - 1.5708, tilt=(0.7, 0))
            merge(a, "Gold", blob(0.22, 0, j=0.05), V((x, y, 0.32)))


# ---------- kit layout ----------
rng0 = random.Random(1)
ROWS = [
    [("Oak_A", lambda a: oak(a, 1, 44, 28, [((0, 0), (0.6, 0.3), 2.7)])),
     ("Oak_B", lambda a: oak(a, 2, 31, 40, [((0, 0), (4.5, 1.8), 2.9)], canopy_xy=(5, 2))),
     ("Oak_C", lambda a: oak(a, 3, 37, 34, [((-2.2, 0.5), (-4, 1), 2.2), ((2.3, -0.5), (3.8, -1.2), 2.0)], canopy_xy=(0, 0))),
     ("Autumn_A", lambda a: oak(a, 4, 35, 30, [((0, 0), (-0.8, 0.5), 2.5)], leaf="LeafAutumn", dark="LeafAutumn")),
     ("Pine_A", lambda a: pine(a, 5, 38, 5)),
     ("Pine_B", lambda a: pine(a, 6, 54, 7)),
     ("DeadTree_A", lambda a: dead(a, 7))],
    [("Bush_A", lambda a: bush(a, 1, 6, 6)),
     ("Bush_B", lambda a: bush(a, 2, 8, 8)),
     ("Bush_C", lambda a: bush(a, 3, 7, 7, flowers=True)),
     ("Boulder_A", lambda a: rock(a, random.Random(11), 3.1, 2.6, 1.8, planes=9, chips=4, sink=0.2, deep=1)),
     ("Boulder_B", lambda a: rock(a, random.Random(12), 6.0, 5.6, 3.5, moss=True, planes=12, chips=7, sink=0.3)),
     ("Boulder_C", lambda a: rock(a, random.Random(13), 9.0, 8.0, 5.8, planes=14, chips=9, sink=0.4)),
     ("Boulder_D", lambda a: rock(a, random.Random(14), 14.0, 12.2, 8.0, moss=True, planes=18, chips=12, sink=0.4, split=True))],
    [("RockCluster_A", lambda a: [rock(a, random.Random(20 + i), 2.1 * r, 1.85 * r, 1.1 * r, c=(x, y, 0), moss=m, rz=i, planes=10, chips=5, sink=0.6)
                                  for i, (r, x, y, m) in enumerate([(4.5, 0, 0, False), (3.4, 5.5, 1.8, True), (2.6, -4.3, 2.4, False), (2.0, 2.5, -4.0, False)])]),
     ("RockCluster_B", lambda a: [rock(a, random.Random(30 + i), 2.1 * r, 1.85 * r, 1.1 * r, c=(x, y, 0), moss=m, rz=i, planes=10, chips=5, sink=0.5)
                                  for i, (r, x, y, m) in enumerate([(5.0, 0, 0, True), (3.6, -6.5, 1.0, False), (3.0, 5.8, -2.0, False), (2.2, -2.5, -4.6, False), (1.6, 3.0, 4.6, False)])]),
     ("GrassTuft_A", lambda a: blades(a, random.Random(1), 16, 3.0, 2.6)),
     ("GrassTuft_B", lambda a: blades(a, random.Random(2), 20, 2.0, 3.0)),
     ("Flowers_A", lambda a: flowers(a, 1, 9)),
     ("Flowers_Glow", lambda a: flowers(a, 2, 9, glow=True)),
     ("Mushrooms_A", lambda a: mushrooms(a, 1)),
     ("FallenLog_A", lambda a: log(a, 1))],
    [("Stump_A", lambda a: stump(a, 1)),
     ("Reeds_A", lambda a: blades(a, random.Random(3), 16, 5.4, 3.4, w=0.11, cattails=3)),
     ("LilyPads_A", lambda a: lily(a, 1))],
]

reset()
objs, org = [], {}
for ri, row in enumerate(ROWS):
    for ci, (name, fn) in enumerate(row):
        o = (ci * 70.0, -ri * 70.0, 0.0)
        org[name] = o
        a = Asset(name, o)
        fn(a)
        new = a.finish()
        for ob in new:
            if ob.name.rsplit("_", 1)[1] in SMOOTH:
                for p in ob.data.polygons:
                    p.use_smooth = True
        objs += new

fails = check(objs)
export_glb(objs, "nature.glb")

# per-asset summary
from collections import defaultdict
summ = defaultdict(list)
for o in objs:
    nm, suf = o.name.rsplit("_", 1)
    tr = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bb = [(o.matrix_world @ V(c)) for c in o.bound_box]
    summ[nm].append((suf, tr, bb))
for nm, lst in summ.items():
    allp = [p for _, _, bb in lst for p in bb]
    s = [max(p[i] for p in allp) - min(p[i] for p in allp) for i in range(3)]
    print(f"ASSET {nm}: {s[0]:.1f} x {s[1]:.1f} x {s[2]:.1f} top z={max(p.z for p in allp):.1f} " + ", ".join(f"{s_}={t}" for s_, t, _ in lst) + f" total={sum(t for _, t, _ in lst)}")

# render-only ground and shots
bpy.ops.mesh.primitive_plane_add(size=3000, location=(300, -100, -0.03))
g = bpy.context.active_object
g.data.materials.append(material("Ground"))


def shot(fn, names, dist, elev=12, azim=15, lens=40, zc=0.0, size=(1500, 900)):
    t = [org[n] for n in names]
    tgt = (sum(p[0] for p in t) / len(t), sum(p[1] for p in t) / len(t), zc)
    render(fn, target=tgt, distance=dist, elev_deg=elev, azim_deg=azim, lens=lens, size=size)


shot("nature_overview.png", ["Oak_A", "Boulder_A"], 640, 24, 20, 40, 8, (1800, 800))
shot("nature_oaks.png", ["Oak_A", "Autumn_A"], 300, 9, 12, 40, 20)
shot("nature_oak_b.png", ["Oak_B"], 125, 11, 25, 40, 16)
shot("nature_oak_c.png", ["Oak_C"], 125, 11, 25, 40, 18)
shot("nature_conifers.png", ["Pine_A", "DeadTree_A"], 210, 8, 15, 40, 24)
shot("nature_bush_b.png", ["Bush_B"], 22, 13, 15, 45, 1.5)
shot("nature_bush_c.png", ["Bush_C"], 20, 13, 15, 45, 1.5)
shot("nature_boulder_a.png", ["Boulder_A"], 13, 14, 20, 40, 0.9)
shot("nature_boulder_b.png", ["Boulder_B"], 24, 14, 20, 40, 1.8)
shot("nature_boulder_c.png", ["Boulder_C"], 32, 14, 20, 40, 2.8)
shot("nature_boulder_d.png", ["Boulder_D"], 40, 14, 20, 40, 3)
shot("nature_cluster_a.png", ["RockCluster_A"], 42, 14, 25, 40, 2)
shot("nature_cluster_b.png", ["RockCluster_B"], 46, 14, 25, 40, 2)
shot("nature_grass_a.png", ["GrassTuft_A"], 11, 15, 20, 45, 1.2)
shot("nature_grass_b.png", ["GrassTuft_B"], 11, 15, 20, 45, 1.0)
shot("nature_flowers_a.png", ["Flowers_A"], 14, 15, 20, 45, 1.2)
shot("nature_flowers_glow.png", ["Flowers_Glow"], 14, 15, 20, 45, 1.2)
shot("nature_mushrooms.png", ["Mushrooms_A"], 20, 18, 25, 45, 1.5)
shot("nature_log.png", ["FallenLog_A"], 45, 15, 25, 40, 2)
shot("nature_stump.png", ["Stump_A"], 28, 15, 25, 40, 1.8)
shot("nature_reeds.png", ["Reeds_A"], 17, 14, 20, 45, 2.5)
shot("nature_lily.png", ["LilyPads_A"], 17, 28, 20, 45, 0)
print("DONE fails", fails)

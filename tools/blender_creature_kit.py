"""Sanctuary Village creature kit (track C): static display models built headless in Blender 5.3, no rig.
  golem  - Stone Golem "Shard of Oryndal", ~64 studs: one asset per body part (head, torso, upper/lower arms, legs,
           hammer), each with its origin at its joint so it can be welded onto the RoamingBoss rig later.
  mounts - two warhorses (~8 studs at the withers, ~11 long) with caparison, saddle, chanfron, peytral and bridle.
  stag   - spectral spirit stag: Water (glass) body, Crystal antlers, Gold rune markings, Glow eyes and hooves.
  wolf   - lean grey wolf, ~3.5 studs at the shoulder: Fur coat, bushy hanging tail, Glow eyes (same quadruped builder as the stag).
  knight - Corrupted Stone Sentinel Knight, ~22 studs: cracked stone plate, dark veins with a lava core, greatsword
           planted ahead, tower shield. One asset per body part with its origin at its joint, like the golem.
  drake  - Volcanic Obsidian Drake, ~70 studs nose to tail: displaced obsidian scales, lava cracks, membrane wings.
           Parts: body, neck/head, jaw, wings L/R, four legs, three tail segments; origins at their joints.
Bodies are sculpted: overlapping lofted tubes and blobs, merged by a voxel remesh, then decimated to budget.
knight/drake stone is remeshed and displaced by a Voronoi crackle (cracks, scales), Iron/Gold get a Bevel modifier;
each exported object stays under 10k tris and anything built below the ground is clamped to z 0.
Run: blender -b --factory-startup --python-exit-code 1 --python tools/blender_creature_kit.py -- [golem|mounts|stag|wolf|knight|drake|all] [noexport]
Units: 1 = 1 stud, Z up, front +Y, origin at the base centre (golem parts: at their joint). Mesh names <Asset>_<Suffix>."""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix, Euler, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import blender_biome_kit as bk  # noqa: E402  (palette, polish, chain, tuft, render helpers; its main() is guarded)
from common import Asset, reset, check, export_glb, material  # noqa: E402
import geo  # noqa: E402
import blender_foliage_kit as fk  # noqa: E402

V, TAU, PI, Z = Vector, math.tau, math.pi, Vector((0, 0, 1))
RAD, SQ2 = math.radians, math.sqrt(2)


# ------------------------------------------------------------------ placement helpers (every helper places its own verts)
def fix(a, s, c=(0, 0, 0), rot=None):
    """Moves the asset's fresh verts of suffix s by rot (3x3 Matrix or Euler tuple) then c, and marks them placed."""
    if isinstance(rot, tuple):
        rot = Euler(rot, 'XYZ').to_matrix()
    a._transform_new(a.bm(s), V(c), rot.to_4x4() if rot is not None else Matrix.Identity(4))


def aim(d):
    """Rotation taking +Z to direction d."""
    return V(d).normalized().to_track_quat('Z', 'Y').to_matrix()


def loft(a, s, pts, ws, hs=None, segs=12, k=2, relief=0.0, seed=0):
    """Closed tube with elliptical sections (ws across the first side axis, hs across the other), parallel-transport
    frames so bends never twist, Catmull-Rom smoothing (k sub-steps), rounded end caps and outward normals."""
    bm = a.bm(s)
    hs = ws if hs is None else hs
    P0 = [V(p) for p in pts]
    P, W = bk.catmull(P0, list(ws), k)
    _, H = bk.catmull(P0, list(hs), k)
    n, off = len(P), V((seed * 3.7, seed * 1.9, seed * 5.3))
    t = (P[1] - P[0]).normalized()
    sd = t.cross(Z)
    sd = sd.normalized() if sd.length > 1e-3 else V((1, 0, 0))
    rings = []
    for i, p in enumerate(P):
        t = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        sd = (sd - t * sd.dot(t)).normalized()
        u = t.cross(sd)
        ring = []
        for j in range(segs):
            ang = TAU * j / segs
            f = 1 + relief * noise.noise(V((math.cos(ang) * 1.7, math.sin(ang) * 1.7, i * 0.7)) + off) if relief else 1.0
            ring.append(bm.verts.new(p + (sd * math.cos(ang) * W[i] + u * math.sin(ang) * H[i]) * f))
        rings.append(ring)
    fs = []
    for i in range(n - 1):
        for j in range(segs):
            fs.append(bm.faces.new((rings[i][j], rings[i][(j + 1) % segs], rings[i + 1][(j + 1) % segs], rings[i + 1][j])))
    for ring, p, q, w in ((rings[0], P[0], P[1], min(W[0], H[0])), (rings[-1], P[-1], P[-2], min(W[-1], H[-1]))):
        tip = bm.verts.new(p + (p - q).normalized() * w * 0.6)
        fs += [bm.faces.new((ring[j], ring[(j + 1) % segs], tip)) for j in range(segs)]
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    fix(a, s)


def loop(a, s, pts, r, segs=6):
    """Closed ring tube through pts (a strap, a link, a stirrup)."""
    P = [V(p) for p in pts]
    c = sum(P, V((0, 0, 0))) / len(P)
    rings = []
    for i, p in enumerate(P):
        t = (P[(i + 1) % len(P)] - P[i - 1]).normalized()
        rd = p - c
        sd = (rd - t * rd.dot(t)).normalized()
        u = t.cross(sd)
        rings.append([tuple(p + (sd * math.cos(TAU * j / segs) + u * math.sin(TAU * j / segs)) * r) for j in range(segs)])
    geo._loft(a.bm(s), rings, cyc_r=True)
    geo._done(a.bm(s))
    a.commit(s)


def lathe(a, s, prof, c, segs=10, rot=None, bev=0.0, closed=False):
    geo._lathe(a.bm(s), prof, segs, closed)
    geo._done(a.bm(s), bev, c, rot)
    a.commit(s)


def band(a, s, c, r, h, t, segs=8, rot=None, sy=1.0, phase=0.0, bev=0.08):
    """Ring band (rectangular section r..r+t, height h, centred on c) around local Z; segs=4 makes a square ring."""
    bm = a.bm(s)
    geo._lathe(bm, [(r, 0), (r + t, 0), (r + t, h), (r, h)], segs, closed=True)
    R = Matrix.Rotation(phase, 3, 'Z')
    for v in geo._fresh(bm):
        q = R @ v.co
        v.co = V((q.x, q.y * sy, q.z - h / 2))
    geo._done(bm, bev, c, rot)
    a.commit(s)


def blob(a, s, c, rx, ry, rz, rot=None, sub=2, j=0.06, seed=0, flat=0.0):
    fk.blob(a.bm(s), V((0, 0, 0)), rx, ry, rz, sub=sub, j=j, seed=seed, flat=flat)
    fix(a, s, c, rot)


def blade(a, s, base, h, w, lean, segs=3, seed=0):
    fk.blade(a.bm(s), V(base), h, w, lean, segs, seed)
    fix(a, s)


def hewn(a, s, c, size, rot=None, taper=1.0, jit=0.06, seed=0, bev=0.14):
    """Hewn granite block: chamfered box, top scaled by taper, corners pushed around by noise (never a plain box)."""
    bm = a.bm(s)
    vs = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    for v in vs:
        q = V((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if q.z > 0:
            q.x, q.y = q.x * taper, q.y * taper
        v.co = q
    es = list({e for v in vs for e in v.link_edges})
    bmesh.ops.bevel(bm, geom=es, offset=min(size) * bev, segments=1, affect='EDGES', profile=0.5, clamp_overlap=True)
    lay = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
    m, off = min(size), V((seed * 7.1, seed * 3.3, seed * 5.9))
    for v in bm.verts:
        if v[lay] == 0:
            v.co += noise.noise_vector(v.co * (2.2 / m) + off) * m * jit
    fix(a, s, c, rot)


def ray(bvh, o, d, off=0.0):
    """First surface hit from o along d, pulled back toward o by off (so off > 0 sits just outside)."""
    d = V(d).normalized()
    hit = bvh.ray_cast(V(o), d, 60)[0]
    return None if hit is None else hit - d * off


def crack(a, s, host, p0, p1, nrm, seed, r=0.4, zig=0.9, branches=1, off=None):
    """Glowing zigzag seam laid onto the host surface (rays along -nrm), with short side forks; off lifts it along nrm."""
    bvh = BVHTree.FromBMesh(a.bm(host))
    rng = random.Random(seed)
    p0, p1, nrm = V(p0), V(p1), V(nrm).normalized()
    d = p1 - p0
    e = nrm.cross(d).normalized()

    def walk(q0, q1, n, amp):
        out = []
        for i in range(n + 1):
            q = q0.lerp(q1, i / n) + e * (rng.uniform(-amp, amp) if 0 < i < n else 0)
            h = ray(bvh, q + nrm * 6, -nrm, -r * 0.2 if off is None else off)
            if h is not None and (not out or (h - out[-1]).length > 0.2):
                out.append(h)
        return out

    main = walk(p0, p1, max(3, int(d.length / 1.8)), zig)
    if len(main) >= 2:
        loft(a, s, main, [r] * len(main), [r * 0.7] * len(main), segs=6, k=1)
    for _ in range(branches if len(main) > 3 else 0):
        q0 = main[rng.randint(1, len(main) - 2)]
        q1 = q0 + (d.normalized() * rng.uniform(0.2, 0.5) + e * rng.choice((-1, 1))) * d.length * 0.3
        bp = walk(q0, q1, 2, zig * 0.4)
        if len(bp) >= 2:
            loft(a, s, bp, [r * 0.8, r * 0.55, r * 0.3][:len(bp)], [r * 0.55, r * 0.4, r * 0.2][:len(bp)], segs=6, k=1)


def pivot(a, j):
    """Moves every vert so the asset origin sits on joint j (the mesh keeps its place in the assembled model)."""
    for bm in a.parts.values():
        for v in bm.verts:
            v.co -= V(j)
    a.origin = V(j)


def remesh(o, voxel, smooth=1):
    """Voxel remesh merges overlapping tubes and blobs into one sculpted skin; a light smooth softens the seams."""
    m = o.modifiers.new("Re", 'REMESH')
    m.mode, m.voxel_size, m.adaptivity = 'VOXEL', voxel, 0.0
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.remove(m)
    old, name = o.data, o.data.name
    o.data = me
    bpy.data.meshes.remove(old)
    me.name = name
    if not me.materials:
        me.materials.append(material(name.rsplit("_", 1)[1]))
    bm = bmesh.new()
    bm.from_mesh(me)
    for _ in range(smooth):
        bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(me)
    bm.free()
    print(f"REMESH {o.name}: {bk.tris(o)} tris")


def vein(a, host, p0, p1, nrm, seed, r=0.3, zig=0.5, branches=1):
    """Dark corruption vein on the host surface with a thin glowing core riding on it (same seed, same zigzag)."""
    crack(a, "Basalt", host, p0, p1, nrm, seed, r=r, zig=zig, branches=branches)
    crack(a, "Lava", host, p0, p1, nrm, seed, r=r * 0.4, zig=zig, branches=branches, off=r * 0.6)


def bake(o, *mods):
    """Applies a modifier stack [(type, {attr: value})] to o's mesh, keeping its name and material."""
    for kind, kw in mods:
        m = o.modifiers.new(kind, kind)
        for k, v in kw.items():
            setattr(m, k, v)
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    old, name = o.data, o.data.name
    o.data = me
    bpy.data.meshes.remove(old)
    me.name = name
    if not me.materials:
        me.materials.append(material(name.rsplit("_", 1)[1]))


def floor(o):
    """Clamps anything built below the ground (soles, the planted sword tip, claws) to world z 0."""
    for v in o.data.vertices:
        if v.co.z + o.location.z < 0:
            v.co.z = -o.location.z


# ------------------------------------------------------------------ quadruped body (horse and stag share it)
def interp(st, s):
    """Linear interpolation in a [(s, a, b), ...] table."""
    for (s0, a0, b0), (s1, a1, b1) in zip(st, st[1:]):
        if s <= s1:
            t = (s - s0) / (s1 - s0)
            return a0 + (a1 - a0) * t, b0 + (b1 - b0) * t
    return st[-1][1], st[-1][2]


def quad(a, s, D, hx):
    """Coat of a four-legged animal from the data table D; hx moves neck and head points (head turn).
    Returns the head frame used to dress it (H(s) on the head axis, its direction, side and face-front vectors)."""
    T = D["torso"]
    loft(a, s, [(0, y, z) for y, z, w, h in T], [t[2] for t in T], [t[3] for t in T], segs=18, k=3)
    for c, r, rx in D["blobs"]:
        for sx in (-1, 1):
            blob(a, s, (sx * c[0], c[1], c[2]), *r, rot=(rx, 0, 0), seed=len(a.bm(s).verts))
    for c, r in D.get("extra", []):
        blob(a, s, hx(c), *r, j=0.1, seed=3)
    for key in ("neck", "crest"):
        S = D.get(key)
        if S:
            loft(a, s, [hx(p) for p, w, h in S], [w for p, w, h in S], [h for p, w, h in S], segs=16, k=3)
    hd = D["head"]
    p0, p1 = hx(hd["p0"]), hx(hd["p1"])
    hdir = (p1 - p0).normalized()
    side = hdir.cross(Z).normalized()
    f = side.cross(hdir)
    st = hd["st"]
    H = lambda t: p0.lerp(p1, t)  # noqa: E731
    loft(a, s, [H(t) for t, w, h in st], [w for t, w, h in st], [h for t, w, h in st], segs=16, k=3)
    blob(a, s, H(1.0) + hdir * 0.08, *hd["muzzle"], rot=aim(hdir))
    js, jo, jr = hd["jowl"]
    blob(a, s, H(js) - f * jo, *jr, rot=aim(hdir))
    so, out, back, up, ew = hd["ear"]
    hf = V((hdir.x, hdir.y, 0)).normalized()
    for sx in (-1, 1):
        b = H(0.0) + Z * interp(st, 0)[1] * 0.75 + side * sx * so
        tip = side * sx * out - hf * back + Z * up
        loft(a, s, [b - Z * 0.3, b, b + tip * 0.55 + f * 0.04, b + tip], [ew, ew, ew * 0.85, 0.03],
             [ew * 0.55, ew * 0.55, ew * 0.5, 0.02], segs=8)
    for leg in D["legs"]:
        loft(a, s, [p for p, w, h in leg], [w for p, w, h in leg], [h for p, w, h in leg], segs=12, k=3)
    if D.get("tail_in_coat"):
        tl = D["tail"]
        loft(a, s, [p for p, w, h in tl], [w for p, w, h in tl], [h for p, w, h in tl], segs=10)
    return dict(H=H, hdir=hdir, side=side, f=f, st=st, hf=hf)


def mirror(leg):
    return [((-p[0], p[1], p[2]), w, h) for p, w, h in leg]


def hoof(a, s, P, down, h, r):
    """Hoof below the leg end P along the down direction; the sole sits at P + down*h."""
    down = V(down).normalized()
    lathe(a, s, [(0, 0), (r, 0), (r * 1.04, h * 0.12), (r * 0.82, h), (0, h)], V(P) + down * h, segs=12, rot=aim(-down), bev=0.03)


# ------------------------------------------------------------------ warhorses
HORSE_T = [(-4.3, 6.55, 0.55, 0.75), (-3.9, 6.45, 1.30, 1.45), (-3.0, 6.25, 1.55, 1.70), (-1.8, 6.05, 1.55, 1.80),
           (-0.4, 5.95, 1.62, 1.85), (1.0, 6.05, 1.55, 1.90), (2.2, 6.25, 1.40, 1.85), (3.2, 6.10, 1.15, 1.65),
           (3.75, 5.95, 0.65, 1.0)]
HORSE_FRONT = [((0.85, 2.45, 6.2), .75, .85), ((0.85, 2.35, 4.6), .52, .6), ((0.85, 2.4, 3.5), .42, .46),
               ((0.85, 2.45, 2.45), .36, .4), ((0.85, 2.5, 1.6), .27, .32), ((0.85, 2.55, 0.9), .33, .37),
               ((0.85, 2.7, 0.52), .28, .3)]
HORSE_HIND = [((0.9, -3.0, 6.4), .95, 1.0), ((0.92, -2.35, 4.5), .62, .7), ((0.9, -2.9, 3.6), .45, .55),
              ((0.88, -3.45, 2.65), .36, .42), ((0.85, -3.3, 1.6), .27, .32), ((0.85, -3.2, 0.9), .33, .37),
              ((0.85, -3.0, 0.52), .28, .3)]
HORSE_LIFT = [((-0.85, 2.45, 6.2), .75, .85), ((-0.85, 2.6, 4.7), .52, .6), ((-0.85, 3.2, 4.1), .42, .46),
              ((-0.85, 3.75, 3.55), .36, .4), ((-0.85, 3.55, 2.75), .27, .32), ((-0.85, 3.3, 2.1), .33, .37),
              ((-0.85, 3.32, 1.72), .28, .3)]


def horse_data(lift):
    thick = lambda leg: [((p[0] * 1.08, p[1], p[2]), w * 1.15, h * 1.15) for p, w, h in leg]  # noqa: E731  warhorse bone
    legs = [thick(L) for L in (HORSE_FRONT, HORSE_LIFT if lift else mirror(HORSE_FRONT), HORSE_HIND, mirror(HORSE_HIND))]
    return dict(
        torso=HORSE_T,
        blobs=[((0.95, -3.05, 6.0), (0.72, 1.35, 1.55), 0.0), ((0.82, 2.45, 6.25), (0.6, 0.95, 1.45), -0.3)],
        neck=[((0, 2.2, 6.8), 1.05, 1.7), ((0, 3.2, 7.9), 0.95, 1.35), ((0, 4.0, 9.0), 0.78, 1.0),
              ((0, 4.6, 9.7), 0.62, 0.8), ((0, 4.9, 10.0), 0.55, 0.7)],
        crest=[((0, 2.1, 7.9), 0.5, 0.55), ((0, 3.0, 8.65), 0.55, 0.6), ((0, 3.85, 9.5), 0.5, 0.5), ((0, 4.5, 10.05), 0.4, 0.4)],
        head=dict(p0=(0, 4.85, 10.05), p1=(0, 6.75, 7.5),
                  st=[(0, .55, .7), (.22, .62, .85), (.5, .5, .62), (.8, .4, .46), (1, .4, .45)],
                  muzzle=(0.46, 0.5, 0.48), jowl=(0.28, 0.4, (0.6, 0.6, 0.62)), ear=(0.33, 0.14, 0.12, 0.68, 0.2)),
        legs=legs, lift=lift)


def caparison(a, s, trim, bvh, zc, y0, y1, n, hem, off=0.22, thick=0.1):
    """Cloth barding draped over the back (rays onto the coat) and hanging straight down the flanks to a dagged hem."""
    rows = []
    for i in range(n + 1):
        y = y0 + (y1 - y0) * i / n
        c = V((0, y, zc(y)))
        arc = []
        for k in range(13):
            th = -PI / 2 + PI * k / 12
            d = V((math.sin(th), 0, math.cos(th)))
            p = ray(bvh, c + d * 6, -d)
            arc.append((p if p is not None else c + d * 1.5) + d * off)
        low = [ray(bvh, c + V((sx * math.sin(t), 0, math.cos(t))) * 6, -V((sx * math.sin(t), 0, math.cos(t))))
               for sx in (-1, 1) for t in (RAD(110), RAD(130), RAD(150))]
        xm = max([abs(arc[0].x), abs(arc[-1].x)] + [abs(q.x) + off for q in low if q is not None])
        zh = hem(y)
        rows.append([V((-xm - 0.08, y, zh)), V((-xm - 0.03, y, arc[0].z - 0.45))] + arc +
                    [V((xm + 0.03, y, arc[-1].z - 0.45)), V((xm + 0.08, y, zh))])
    bm = a.bm(s)
    vs = [[bm.verts.new(p) for p in r] for r in rows]
    fs = [bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j]))
          for i in range(len(vs) - 1) for j in range(len(vs[0]) - 1)]
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    bmesh.ops.solidify(bm, geom=fs, thickness=thick)
    fix(a, s)
    for side in (0, -1):
        pts = [r[side] + V((0.06 if side else -0.06, 0, 0)) for r in rows]
        loft(a, trim, pts, [0.09] * len(pts), segs=6, k=1)
    for r in (rows[0], rows[-1]):
        loft(a, trim, r, [0.08] * len(r), segs=6, k=1)
    return rows


def horse(a, coat, cloth, mane, feather, yaw=0.0, lift=False, seed=0):
    rng = random.Random(seed)
    D = horse_data(lift)
    piv, R = V((0, 2.4, 7.0)), Matrix.Rotation(yaw, 3, 'Z')
    hx = lambda p: piv + R @ (V(p) - piv)  # noqa: E731
    hd = quad(a, coat, D, hx)
    bvh = BVHTree.FromBMesh(a.bm(coat))
    H, hdir, side, f, st = hd["H"], hd["hdir"], hd["side"], hd["f"], hd["st"]
    T = HORSE_T

    def zc(y):
        for (y0, z0, *_), (y1, z1, *_) in zip(T, T[1:]):
            if y0 <= y <= y1:
                return z0 + (z1 - z0) * (y - y0) / (y1 - y0)
        return T[0][1]

    # hooves and heavy-horse feathering
    for i, leg in enumerate(D["legs"]):
        P = [V(p) for p, w, h in leg]
        down = (P[-1] - P[-2]).normalized() if (lift and i == 1) else V((0, 0, -1))
        hoof(a, "Iron", P[-1], down, 0.52, 0.42)
        loft(a, feather, [P[-3].lerp(P[-2], 0.4), P[-2], P[-1] + down * 0.12], [0.3, 0.46, 0.6], [0.32, 0.5, 0.62],
             segs=12, relief=0.28, seed=seed + i)
    # mane: crest ridge plus locks falling to the right, and the tail
    mp = [hx(p) for p in ((0.1, 2.05, 8.42), (0.15, 3.0, 9.18), (0.15, 3.85, 9.95), (0.1, 4.5, 10.42))]
    loft(a, mane, mp, [0.26, 0.3, 0.3, 0.22], [0.42, 0.48, 0.45, 0.32], segs=10, relief=0.35, seed=seed)
    for i in range(12):
        t = (i + 0.5) / 12
        k = min(int(t * 3), 2)
        base = mp[k].lerp(mp[k + 1], t * 3 - k) + side * 0.22 - Z * 0.1
        blade(a, mane, base, -rng.uniform(0.9, 1.5), rng.uniform(0.45, 0.6), (math.atan2(-side.y, -side.x), 0.35), 3, seed + i)
    sw = 0.35 if lift else 0.0
    tail = [(0, -4.15, 7.35), (0, -4.6, 7.05), (sw * 0.3, -4.95, 6.2), (sw * 0.7, -5.1, 5.0), (sw, -5.05, 3.9), (sw * 1.1, -4.95, 3.3)]
    loft(a, mane, tail, [0.25, 0.36, 0.46, 0.5, 0.4, 0.12], [0.23, 0.32, 0.42, 0.45, 0.36, 0.1], segs=10, relief=0.3, seed=seed + 7)
    # caparison with gold piping, flank medallions
    hem = lambda y: 3.95 - 0.3 * abs(math.sin(PI * (y - 1.5) / 0.75))  # noqa: E731
    rows = caparison(a, cloth, "Gold", bvh, zc, 1.5, -3.9, 30, hem)
    mid = min(rows, key=lambda rr: abs(rr[0].y + 1.2))
    for sx in (-1, 1):
        p = V((sx * (abs(mid[1].x) + 0.1), -1.2, 4.85))  # on the hanging skirt
        lathe(a, "Gold", [(0, 0), (0.55, 0), (0.6, 0.07), (0.5, 0.14), (0.22, 0.2), (0, 0.22)], p, segs=14,
              rot=aim(V((sx, 0, 0))), bev=0.02)
    # saddle on the caparison, pommel and cantle trimmed in gold
    rings, ny, nx, hw = [], 9, 9, 0.95
    for i in range(ny):
        t = i / (ny - 1)
        y = 1.2 + (-1.35 - 1.2) * t
        rise = 0.85 * max(0.0, 1 - t / 0.22) ** 2 + 0.6 * max(0.0, (t - 0.75) / 0.25) ** 2
        bot, top = [], []
        for j in range(nx):
            x = -hw + 2 * hw * j / (nx - 1)
            p = (ray(bvh, V((x, y, 14)), -Z) or V((x, y, 8))) + Z * 0.25
            bot.append(p)
            top.append(p + Z * (0.14 + (rise + 0.06) * (1 - (x / hw) ** 2)))
        rings.append([tuple(q) for q in bot + top[::-1]])
    geo._loft(a.bm("Timber"), rings)
    geo._done(a.bm("Timber"), 0.03)
    a.commit("Timber")
    back = [V(q) + Z * 0.05 for q in rings[-1][nx:]]
    loft(a, "Gold", back, [0.06] * len(back), segs=6, k=1)
    pommel = V(rings[0][nx + nx // 2])
    # stirrup leathers outside the cloth, iron stirrups
    for sx in (-1, 1):
        ys = -0.1
        r = min(rows, key=lambda rr: abs(rr[0].y - ys))
        xh = abs(r[1].x) + 0.16
        c = V((0, ys, zc(ys)))
        hug = []
        for th in (40, 62, 84):  # strap follows the cloth over the barrel
            d = V((sx * math.sin(RAD(th)), 0, math.cos(RAD(th))))
            q = ray(bvh, c + d * 6, -d)
            if q is not None:
                hug.append(q + d * 0.3)
        sp = V((sx * xh, ys, 4.75))
        loft(a, "Timber", hug + [V((sx * (xh - 0.03), ys, 5.5)), sp], [0.13] * (len(hug) + 2), [0.04] * (len(hug) + 2), segs=6, k=2)
        c = V((sx * (xh + 0.02), ys, 4.42))
        loop(a, "Iron", [c + V((0, 0.3 * math.cos(TAU * k / 14), max(0.36 * math.sin(TAU * k / 14), -0.28))) for k in range(14)], 0.05)
    # chanfron: iron face plate with gold rim and a short spike
    rows_c = []
    for i in range(8):
        t = 0.06 + 0.72 * i / 7
        wf = interp(st, t)[0] * (0.8 - 0.35 * t)
        rows_c.append([(ray(bvh, H(t) + side * wf * (c / 3) + f * 3, -f) or H(t)) + f * 0.06 for c in range(-3, 4)])
    bm = a.bm("Iron")
    vs = [[bm.verts.new(p) for p in r] for r in rows_c]
    fs = [bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j])) for i in range(7) for j in range(6)]
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    bmesh.ops.solidify(bm, geom=fs, thickness=0.08)
    fix(a, "Iron")
    rim = [r[0] for r in rows_c] + rows_c[-1][1:-1] + [r[-1] for r in rows_c][::-1] + rows_c[0][1:-1][::-1]
    loop(a, "Gold", [p + f * 0.05 for p in rim], 0.06)
    # peytral: cloth breast piece matching the caparison, gold lower rim
    rows_p = [[(ray(bvh, V((x, 5.0, z)), V((0, -1, 0))) or V((x, 3.6, z))) + V((0, 0.2, 0))
               for x in [-1.15 + 2.3 * j / 8 for j in range(9)]] for z in [5.3 + 2.0 * i / 5 for i in range(6)]]
    bm = a.bm(cloth)
    vs = [[bm.verts.new(p) for p in r] for r in rows_p]
    fs = [bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j])) for i in range(5) for j in range(8)]
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    bmesh.ops.solidify(bm, geom=fs, thickness=0.1)
    fix(a, cloth)
    loft(a, "Gold", [p + V((0, 0.08, 0)) for p in rows_p[0]], [0.08] * 9, segs=6, k=1)
    # eyes, bridle (noseband, headpiece, cheek straps), bit rings and reins
    for sx in (-1, 1):
        e = ray(bvh, H(0.24) + f * 0.3 + side * sx * 3, -side * sx)
        if e is not None:
            blob(a, "Iron", e + side * sx * 0.03, 0.12, 0.12, 0.12, j=0.0)
    for t in (0.72, 0.03):
        w, h = interp(st, t)
        loop(a, "Timber", [H(t) + (side * math.cos(TAU * k / 16) * (w + 0.05) + f * math.sin(TAU * k / 16) * (h + 0.05)) * (1.12 if t < 0.1 else 1.0)
                           for k in range(16)], 0.055)
    for sx in (-1, 1):
        ch = [ray(bvh, H(t) + side * sx * 3, -side * sx, 0.02) for t in (0.05, 0.25, 0.45, 0.7)]
        ch = [p for p in ch if p is not None]
        loft(a, "Timber", ch, [0.05] * len(ch), [0.1] * len(ch), segs=6, k=2)
        bit = H(0.86) - f * 0.18 + side * sx * (interp(st, 0.86)[0] + 0.08)
        loop(a, "Iron", [bit + (hdir * math.cos(TAU * k / 10) + f * math.sin(TAU * k / 10)) * 0.16 for k in range(10)], 0.035)
        end = pommel + V((sx * 0.25, -0.05, 0.05))
        mid = bit.lerp(end, 0.5) - Z * 0.55
        loft(a, "Timber", [bit, bit.lerp(mid, 0.6), mid, mid.lerp(end, 0.6), end], [0.05] * 5, segs=5, k=3)


# ------------------------------------------------------------------ spirit stag
def stag_data():
    front = [((0.6, 1.95, 5.0), .5, .58), ((0.6, 1.9, 3.95), .36, .42), ((0.6, 1.98, 3.1), .27, .3),
             ((0.6, 2.05, 2.35), .21, .24), ((0.6, 2.1, 1.4), .15, .17), ((0.6, 2.15, 0.62), .18, .2), ((0.6, 2.3, 0.34), .15, .16)]
    hind = [((0.65, -2.6, 5.2), .75, .8), ((0.66, -1.95, 3.65), .5, .55), ((0.64, -2.4, 3.0), .33, .4),
            ((0.62, -2.95, 2.2), .24, .28), ((0.6, -2.8, 1.3), .15, .17), ((0.6, -2.7, 0.62), .18, .2), ((0.6, -2.55, 0.34), .15, .16)]
    return dict(
        torso=[(-3.65, 5.25, 0.45, 0.6), (-3.3, 5.2, 1.0, 1.15), (-2.4, 5.1, 1.12, 1.32), (-1.0, 5.0, 1.15, 1.42),
               (0.5, 5.1, 1.12, 1.48), (1.7, 5.35, 1.02, 1.5), (2.6, 5.25, 0.85, 1.3), (3.05, 5.05, 0.5, 0.8)],
        blobs=[((0.7, -2.65, 5.0), (0.55, 1.05, 1.15), 0.0), ((0.65, 1.85, 5.35), (0.45, 0.72, 1.12), -0.3)],
        extra=[((0, 2.75, 6.75), (0.72, 0.75, 1.1))],
        neck=[((0, 1.9, 6.0), 0.8, 1.25), ((0, 2.65, 7.3), 0.62, 0.92), ((0, 3.25, 8.4), 0.5, 0.66), ((0, 3.55, 9.05), 0.45, 0.55)],
        head=dict(p0=(0, 3.6, 9.3), p1=(0, 5.55, 8.4),
                  st=[(0, .48, .55), (.25, .5, .52), (.55, .34, .38), (.85, .25, .3), (1, .23, .28)],
                  muzzle=(0.25, 0.3, 0.27), jowl=(0.3, 0.25, (0.42, 0.45, 0.42)), ear=(0.3, 0.75, 0.15, 0.3, 0.22)),
        legs=[front, mirror(front), hind, mirror(hind)],
        tail=[((0, -3.5, 5.75), 0.22, 0.2), ((0, -3.85, 5.4), 0.3, 0.25), ((0, -3.95, 4.95), 0.12, 0.1)], tail_in_coat=True)


def antler(a, s, base, out, back, rng):
    """Main beam sweeping up, out and back then forward, with brow, bez, trez and crown tines (faceted crystal)."""
    L = lambda o, b, u: base + out * o + back * b + Z * u  # noqa: E731
    beam = [L(0, 0, -0.15), L(0.35, 0.3, 0.6), L(1.05, 0.85, 1.35), L(1.9, 1.2, 2.25), L(2.5, 1.1, 3.05), L(2.75, 0.65, 3.75), L(2.6, 0.15, 4.25)]
    rad = [0.24, 0.22, 0.19, 0.16, 0.13, 0.1, 0.05]
    loft(a, s, beam, rad, segs=6, k=2)
    for i, (o, b, u), ln in ((1, (0.25, -1.0, 0.35), 1.7), (2, (0.3, -1.0, 0.5), 1.4), (3, (0.5, -0.9, 0.7), 1.3),
                             (4, (0.6, 0.3, 1.0), 1.0), (5, (0.2, -0.6, 1.0), 1.2), (5, (0.8, 0.1, 1.0), 0.9)):
        d = (out * o + back * b + Z * u).normalized()
        q0, r0 = beam[i], rad[i] * 0.8
        ln *= rng.uniform(0.9, 1.1)
        loft(a, s, [q0, q0 + d * ln * 0.45, q0 + d * ln * 0.8 + Z * ln * 0.12, q0 + d * ln + Z * ln * 0.3],
             [r0, r0 * 0.65, r0 * 0.4, 0.03], segs=6, k=2)


def stag(a):
    rng = random.Random(77)
    D = stag_data()
    hd = quad(a, "Water", D, V)
    bvh = BVHTree.FromBMesh(a.bm("Water"))
    H, hdir, side, f, st, hf = hd["H"], hd["hdir"], hd["side"], hd["f"], hd["st"], hd["hf"]
    for sx in (-1, 1):
        antler(a, "Crystal", H(0.1) + Z * 0.45 + side * sx * 0.27, side * sx, -hf, rng)
        e = ray(bvh, H(0.28) + f * 0.2 + side * sx * 3, -side * sx)
        if e is not None:
            blob(a, "Glow", e + side * sx * 0.02, 0.1, 0.13, 0.08, rot=aim(side * sx), j=0.0)
    for leg in D["legs"]:
        hoof(a, "Glow", leg[-1][0], (0, 0, -1), 0.34, 0.17)
    # gold rune markings: a flowing line along each flank, spirals on shoulder and haunch, a blaze on the brow
    def strip(pts, w, d_in):
        hits = [ray(bvh, p - d_in * 4, d_in, 0.03) for p in pts]
        hits = [h for h in hits if h is not None]
        n = len(hits)
        ws = [w * min(1.0, 0.3 + 0.7 * min(i, n - 1 - i) / 2) for i in range(n)]
        return hits, ws

    for sx in (-1, 1):
        dx = V((-sx, 0, 0))
        flank = [(1.6, 5.75), (0.9, 6.0), (0.1, 5.85), (-0.7, 5.5), (-1.4, 5.2), (-2.0, 5.3), (-2.35, 5.75)]
        pts, ws = strip([V((sx * 2, y, z)) for y, z in flank], 0.12, dx)
        loft(a, "Gold", pts, [0.05] * len(pts), ws, segs=6, k=3)
        for cy, cz, r0 in ((-2.65, 5.05, 0.62), (1.75, 5.05, 0.5)):
            sp = [V((sx * 2, cy + math.cos(t * TAU * 1.6) * r0 * (1 - 0.75 * t), cz + math.sin(t * TAU * 1.6) * r0 * (1 - 0.75 * t)))
                  for t in [i / 14 for i in range(15)]]
            pts, ws = strip(sp, 0.1, dx)
            loft(a, "Gold", pts, [0.05] * len(pts), ws, segs=6, k=2)
        for t0 in (0.3, -0.5):
            tk = [(t0 + 0.05, 5.9 + 0.05 * sx), (t0 - 0.15, 5.45), (t0 - 0.3, 5.15)]
            pts, ws = strip([V((sx * 2, y, z)) for y, z in tk], 0.09, dx)
            loft(a, "Gold", pts, [0.05] * len(pts), ws, segs=6, k=2)
    pts = [h for h in (ray(bvh, H(t) + f * 3, -f, 0.03) for t in (0.04, 0.16, 0.3, 0.44, 0.56)) if h is not None]
    loft(a, "Gold", pts, [0.06, 0.1, 0.11, 0.08, 0.04][:len(pts)], [0.05] * len(pts), segs=6, k=2)


# ------------------------------------------------------------------ wolf (ecosystem predator)
def wolf_data():
    front = [((0.4, 1.1, 3.0), .32, .36), ((0.4, 1.05, 2.2), .2, .24), ((0.4, 1.15, 1.3), .14, .16),
             ((0.4, 1.25, 0.6), .13, .14), ((0.4, 1.45, 0.04), .17, .12)]
    hind = [((0.42, -1.2, 3.1), .42, .5), ((0.42, -1.0, 2.2), .26, .34), ((0.4, -1.4, 1.5), .15, .2),
            ((0.4, -1.45, 0.7), .12, .14), ((0.4, -1.35, 0.04), .17, .12)]
    return dict(
        torso=[(-2.0, 3.0, 0.3, 0.4), (-1.7, 3.0, 0.6, 0.7), (-1.0, 2.95, 0.68, 0.85), (0.0, 2.95, 0.7, 0.95),
               (0.9, 3.0, 0.68, 1.0), (1.5, 3.0, 0.6, 0.85), (1.85, 2.9, 0.35, 0.5)],
        blobs=[((0.5, -1.2, 3.0), (0.35, 0.6, 0.7), 0.0), ((0.5, 1.0, 3.1), (0.3, 0.5, 0.65), -0.2)],
        extra=[((0, 1.75, 3.45), (0.55, 0.5, 0.6))],
        neck=[((0, 1.2, 3.3), .5, .75), ((0, 1.9, 3.6), .42, .6), ((0, 2.4, 3.75), .36, .46)],
        head=dict(p0=(0, 2.45, 3.8), p1=(0, 3.55, 3.5),
                  st=[(0, .36, .4), (.3, .36, .38), (.65, .22, .26), (1, .15, .19)],
                  muzzle=(0.18, 0.25, 0.18), jowl=(0.3, 0.2, (0.3, 0.3, 0.28)), ear=(0.24, 0.15, 0.0, 0.6, 0.14)),
        legs=[front, mirror(front), hind, mirror(hind)],
        tail=[((0, -2.0, 3.0), 0.2, 0.2), ((0, -2.5, 2.6), 0.28, 0.28), ((0, -3.0, 2.0), 0.26, 0.28), ((0, -3.2, 1.4), 0.08, 0.1)],
        tail_in_coat=True)


def wolf(a):
    hd = quad(a, "Fur", wolf_data(), V)
    bvh = BVHTree.FromBMesh(a.bm("Fur"))
    H, side, f = hd["H"], hd["side"], hd["f"]
    for sx in (-1, 1):
        e = ray(bvh, H(0.3) + f * 0.12 + side * sx * 3, -side * sx)
        if e is not None:
            blob(a, "Glow", e + side * sx * 0.01, 0.06, 0.09, 0.05, rot=aim(side * sx), j=0.0)


# ------------------------------------------------------------------ stone golem (Shard of Oryndal), one asset per part
GOLEM_JOINTS = {  # joint pivots in Blender coordinates (front +Y); Roblox = (x, z, -y)
    "CreatureGolemTorso": (0, 0, 26), "CreatureGolemHead": (0, 1, 52.5),
    "CreatureGolemUpperArmL": (-20.5, 0, 50), "CreatureGolemUpperArmR": (20.5, 0, 50),
    "CreatureGolemLowerArmL": (-21, 0, 34), "CreatureGolemLowerArmR": (21, 0, 34),
    "CreatureGolemLegL": (-8.5, 0, 26), "CreatureGolemLegR": (8.5, 0, 26), "CreatureGolemHammer": (21, 1.5, 18.5)}


def golem_torso(a):
    hewn(a, "Rock", (0, 0, 28.5), (24, 14, 9), seed=1)
    hewn(a, "Rock", (0, 0.5, 34.5), (19, 13, 7), rot=(0, 0, 0.04), seed=2)
    hewn(a, "Rock", (0, 0, 45), (27, 16, 18), taper=1.12, seed=3)
    for sx in (-1, 1):
        hewn(a, "Rock", (sx * 7.2, 8.4, 49.5), (10.5, 3.2, 8), rot=(RAD(-6), 0, sx * RAD(-8)), seed=4 + sx)
        blob(a, "Rock", (sx * 18, -0.5, 52.5), 8, 8.5, 6.5, sub=2, j=0.18, seed=8 + sx)
    hewn(a, "Rock", (0, -7.5, 50), (20, 5, 11), rot=(RAD(12), 0, 0), seed=6)
    hewn(a, "Rock", (0, 0, 54.5), (17, 11, 3), seed=7)
    band(a, "Gold", (0, 0, 35), 9.9 * SQ2, 2.0, 1.0, segs=4, sy=0.697, phase=PI / 4)
    band(a, "Gold", (0, 7.9, 42.5), 2.6, 1.8, 0.8, segs=10, rot=Matrix.Rotation(-PI / 2, 3, 'X'))
    a.ico("Glow", (0, 8.9, 42.5), 2.4, subdiv=1, scale=(1, 0.65, 1), jitter=0.08, seed=3)
    crack(a, "Glow", "Rock", (-10, 9, 53), (-2.5, 9, 45.5), (0, 1, 0), 11)
    crack(a, "Glow", "Rock", (2.5, 9, 40), (8.5, 9, 33), (0, 1, 0), 12)
    crack(a, "Glow", "Rock", (-5, -10, 53), (5, -10, 45), (0, -1, 0), 13)
    rng = random.Random(5)
    bvh = BVHTree.FromBMesh(a.bm("Rock"))
    for sx in (-1, 1):
        c = V((sx * 18, -0.5, 52.5 + 6.5 * 0.68))  # moss cap hugging the shoulder boulder top (as bk.boulder)
        blob(a, "LeafDark", c, 8 * 0.74, 8.5 * 0.72, 6.5 * 0.34, j=0.4, seed=20 + sx, flat=0.6)
        for i in range(9):
            ang = PI * (i / 8 - 0.5) + (0 if sx > 0 else PI) + rng.uniform(-0.12, 0.12)  # outer half only
            d = V((math.cos(ang), math.sin(ang), 0))
            base = ray(bvh, V((sx * 18, -0.5, 52.8)) + d * 20, -d, 0.15)
            if base is not None:
                blade(a, "LeafDark", base, -rng.uniform(2.5, 5.0), rng.uniform(0.9, 1.4), (ang, 0.12), 3, 30 + i)
        for k in range(3):
            bk.tuft(a.bm("LeafDark"), c + V((rng.uniform(-4, 4), rng.uniform(-4, 4), 2.2)), rng, 40 + k, n=9, h=(1.6, 2.8))
            fix(a, "LeafDark")


def golem_head(a):
    hy = 2.0
    hewn(a, "Rock", (0, hy, 57), (11.5, 11, 10), taper=0.9, seed=20)
    hewn(a, "Rock", (0, hy + 5.4, 59.3), (12.5, 2.8, 2.6), rot=(RAD(10), 0, 0), seed=21)
    hewn(a, "Rock", (0, hy + 1.6, 53.2), (10, 9.5, 3.8), rot=(RAD(-5), 0, 0), seed=22)
    for sx in (-1, 1):
        blob(a, "Glow", (sx * 2.9, hy + 5.55, 57.4), 1.3, 0.45, 0.6, rot=(0, sx * RAD(-14), 0), j=0.05)
        crack(a, "Glow", "Rock", (sx * 4.4, 7, 56.2), (sx * 3.2, 7, 53.6), (0, 1, 0), 30 + sx, r=0.3, zig=0.4, branches=0)
    band(a, "Gold", (0, hy, 61.4), 5.55 * SQ2, 2.4, 1.2, segs=4, phase=PI / 4)
    for k in range(8):
        ang = TAU * k / 8
        rr = 6.2 * (SQ2 if k % 2 else 1.0)
        p = V((math.cos(ang) * rr, hy + math.sin(ang) * rr, 62.4))
        h = 3.0 if k % 2 else 4.0
        lathe(a, "Gold", [(0, 0), (1.0, 0), (0.08, h), (0, h)], p, segs=4, rot=Matrix.Rotation(ang + PI / 4, 3, 'Z'), bev=0.06)
    a.ico("Crystal", (0, hy + 7.0, 61.4), 0.95, subdiv=1, scale=(1, 0.6, 1.3), seed=4)


def golem_upper_arm(a, sx):
    hewn(a, "Rock", (sx * 21, 0, 42.5), (10, 10, 15), taper=1.08, rot=(0, sx * RAD(-3), 0), seed=30 + sx)
    band(a, "Gold", (sx * 21, 0, 40.2), 5.45 * SQ2, 1.8, 0.9, segs=4, phase=PI / 4)
    crack(a, "Glow", "Rock", (sx * 26, -0.5, 48), (sx * 26, 0.5, 43), (sx, 0, 0), 40 + sx, r=0.35)


def golem_lower_arm(a, sx):
    hewn(a, "Rock", (sx * 21, -0.5, 33.5), (8.5, 8.5, 5), seed=50 + sx)
    hewn(a, "Rock", (sx * 21, 0, 28.5), (10.5, 10.5, 9), taper=0.86, seed=52 + sx)
    hewn(a, "Rock", (sx * 21, 1, 19), (13, 12, 11), seed=54 + sx)
    for k, dx in enumerate((-4.2, -1.4, 1.4, 4.2)):
        hewn(a, "Rock", (sx * 21 + dx, 7.3, 16.2), (2.7, 2.4, 3.4), seed=56 + k + sx * 10)
    hewn(a, "Rock", (sx * (21 - 6.4), 4.5, 20), (2.6, 4.0, 5.5), rot=(RAD(-20), 0, 0), seed=58 + sx)
    band(a, "Iron", (sx * 21, 0, 25.8), 5.5 * SQ2, 2.6, 1.0, segs=4, phase=PI / 4)
    crack(a, "Glow", "Rock", (sx * 26.4, -1, 31.5), (sx * 27, 1, 21), (sx, 0, 0), 60 + sx, r=0.35)


def golem_leg(a, sx):
    hewn(a, "Rock", (sx * 8.5, 0, 19.5), (12, 12, 13), taper=1.06, seed=70 + sx)
    hewn(a, "Rock", (sx * 8.5, 5.6, 13.2), (8.5, 3.6, 6), rot=(RAD(8), 0, 0), seed=72 + sx)
    hewn(a, "Rock", (sx * 8.5, 0, 8.5), (11, 10.5, 11), taper=1.08, seed=74 + sx)
    hewn(a, "Rock", (sx * 8.5, 3, 2.2), (14, 17, 4.4), taper=0.9, seed=76 + sx)
    for k, dx in enumerate((-4.3, 0, 4.3)):
        hewn(a, "Rock", (sx * 8.5 + dx, 11.6, 1.7), (3.8, 3.6, 3.4), seed=78 + k + sx * 10)
    crack(a, "Glow", "Rock", (sx * 6, 7, 24.5), (sx * 10.5, 7, 15.5), (0, 1, 0), 80 + sx, r=0.38)
    blob(a, "LeafDark", (sx * 11.5, -4.5, 4.3), 2.8, 3.4, 0.9, j=0.4, seed=82 + sx, flat=0.6)


def golem_hammer(a):
    """Stone maul dragged from the right fist: head resting just above the ground ahead of the foot, flared
    granite halves with iron striking plates, a gold binding where the haft enters, chained to the wrist cuff."""
    G = V(GOLEM_JOINTS["CreatureGolemHammer"])
    d = V((0.2, 0.88, -0.43)).normalized()
    xa = (V((1, 0, 0)) - d * d.x).normalized()
    ya = (-d).cross(xa)
    ext = 5.6 * abs(d.z) + 5.6 * abs(ya.z) + 10.4 * abs(xa.z) - 1.2  # head reach below its centre (minus the bevel and taper)
    th = (G.z - ext) / -d.z
    Hc, P = G + d * th, G - d * 9.5
    L = 9.5 + th
    lathe(a, "Wood", [(0, 0), (0.85, 0), (1.1, 0.25), (1.1, L - 0.25), (0.85, L), (0, L)], P, segs=10, rot=aim(d))
    lathe(a, "Gold", [(0, 0), (1.25, 0), (1.6, 0.7), (1.35, 1.6), (0.6, 2.1), (0, 2.2)], P, segs=10, rot=aim(-d), bev=0.05)
    for t in (1.0, 16.5, L - 6.6):
        band(a, "Iron", P + d * t, 1.12, 0.9, 0.3, segs=10, rot=aim(d))
    for e in (-1, 1):
        zl = xa * e
        M = Matrix((ya, zl.cross(ya), zl)).transposed()
        hewn(a, "Rock", Hc + zl * 4.7, (10.5, 10.5, 9.4), rot=M, taper=0.84, jit=0.03, seed=60 + e)
        hewn(a, "Iron", Hc + zl * 9.75, (9.3, 9.3, 1.1), rot=M, taper=0.92, jit=0.005, seed=62 + e)
    hewn(a, "Gold", Hc, (11.1, 11.1, 3.0), rot=Matrix((ya, xa.cross(ya), xa)).transposed(), jit=0.0, seed=64)
    for e in (-1, 1):
        crack(a, "Glow", "Rock", Hc + ya * e * 5.4 + xa * 2.2, Hc + ya * e * 5.4 + xa * 8.0 + d * e * 1.2, ya * e, 90 + e, r=0.35)
    bk.chain(a, "Iron", G + d * (th - 7.0), (24.0, 6.8, 25.4), sag=1.5, link=1.7, r=0.32)


GOLEM = [("CreatureGolemTorso", golem_torso), ("CreatureGolemHead", golem_head),
         ("CreatureGolemUpperArmL", lambda a: golem_upper_arm(a, -1)), ("CreatureGolemUpperArmR", lambda a: golem_upper_arm(a, 1)),
         ("CreatureGolemLowerArmL", lambda a: golem_lower_arm(a, -1)), ("CreatureGolemLowerArmR", lambda a: golem_lower_arm(a, 1)),
         ("CreatureGolemLegL", lambda a: golem_leg(a, -1)), ("CreatureGolemLegR", lambda a: golem_leg(a, 1)),
         ("CreatureGolemHammer", golem_hammer)]


# ------------------------------------------------------------------ corrupted stone sentinel knight, one asset per part
KNIGHT_JOINTS = {  # joint pivots in Blender coordinates (front +Y); Roblox = (x, z, -y). Sword/Shield: the hand grips.
    "CreatureKnightTorso": (0, 0, 11.6), "CreatureKnightHead": (0, 0.2, 18.6),
    "CreatureKnightUpperArmL": (-4.4, 0, 17.0), "CreatureKnightUpperArmR": (4.4, 0, 17.0),
    "CreatureKnightLowerArmL": (-4.9, 0.2, 12.6), "CreatureKnightLowerArmR": (4.9, 0.2, 12.6),
    "CreatureKnightLegL": (-2.0, 0, 11.0), "CreatureKnightLegR": (2.0, 0, 11.0),
    "CreatureKnightSword": (5.0, 0.9, 8.4), "CreatureKnightShield": (-5.0, 0.7, 8.6)}


def knight_torso(a):
    blob(a, "Rock", (0, 0, 11.9), 3.0, 2.2, 1.7, j=0.08, seed=1)
    loft(a, "Rock", [(0, 0, 11.4), (0, 0.1, 13.2), (0, 0.15, 15.0)], [2.7, 2.5, 2.7], [1.9, 1.8, 2.0], segs=14)
    hewn(a, "DarkStone", (0, 0.2, 16.0), (6.4, 4.6, 4.4), taper=1.2, jit=0.04, seed=2, bev=0.2)
    loft(a, "DarkStone", [(0, 2.45, 13.9), (0, 2.7, 15.6), (0, 2.85, 17.7)], [0.5, 0.55, 0.45], [0.35, 0.4, 0.3], segs=8)
    for z, r in ((13.3, 2.75), (12.45, 2.95), (11.6, 3.1)):  # fauld lames
        band(a, "DarkStone", (0, 0.1, z), r, 0.95, 0.4, segs=12, sy=0.8, bev=0.06)
    for sx in (-1, 1):  # tassets over the thighs
        hewn(a, "DarkStone", (sx * 1.85, 1.95, 10.4), (2.3, 0.45, 2.6), rot=(RAD(12), 0, sx * RAD(-20)), taper=1.1, jit=0.04,
             seed=3 + sx)
    hewn(a, "DarkStone", (0, -2.05, 11.4), (4.4, 0.45, 2.2), rot=(RAD(-10), 0, 0), jit=0.04, seed=6)  # culet
    band(a, "DarkStone", (0, 0, 18.4), 1.45, 0.9, 0.45, segs=12)  # gorget
    band(a, "Basalt", (0, 2.75, 16.5), 0.75, 0.45, 0.32, segs=10, rot=Matrix.Rotation(-PI / 2, 3, 'X'))
    a.ico("Lava", (0, 2.85, 16.5), 0.78, subdiv=1, scale=(1, 0.55, 1), jitter=0.08, seed=5)  # corrupted heart
    vein(a, "DarkStone", (0.6, 3, 16.0), (2.7, 3, 13.9), (0, 1, 0), 101, r=0.24, zig=0.45)
    vein(a, "DarkStone", (-0.6, 3, 16.9), (-3.1, 3, 18.0), (0, 1, 0), 102, r=0.22, zig=0.45)
    vein(a, "DarkStone", (-0.3, 3, 15.8), (-1.4, 3, 12.4), (0, 1, 0), 103, r=0.2, zig=0.4)
    vein(a, "DarkStone", (-2.2, -3, 17.6), (1.8, -3, 13.4), (0, -1, 0), 104, r=0.24, zig=0.5)


def knight_head(a):
    loft(a, "DarkStone", [(0, 0.2, 18.75), (0, 0.22, 19.7), (0, 0.2, 20.8), (0, 0.15, 21.6), (0, 0.1, 22.0)],
         [1.2, 1.32, 1.34, 1.14, 0.6], [1.4, 1.52, 1.52, 1.3, 0.7], segs=16)  # great helm
    hewn(a, "DarkStone", (0, 1.75, 20.3), (2.3, 0.55, 2.0), rot=(RAD(6), 0, 0), taper=0.92, jit=0.03, seed=11, bev=0.2)
    loft(a, "DarkStone", [(0, 1.3, 21.75), (0, 0.4, 22.3), (0, -0.7, 22.25), (0, -1.45, 21.5)], [0.22, 0.28, 0.27, 0.18],
         [0.25, 0.4, 0.35, 0.2], segs=8)  # crest
    for sx in (-1, 1):
        loft(a, "Lava", [(sx * 0.15, 2.03, 20.55), (sx * 0.85, 1.98, 20.8)], [0.1, 0.09], [0.1, 0.08], segs=6, k=1)  # eye slits
        loft(a, "Basalt", [(sx * 1.0, 0.2, 21.0), (sx * 1.65, -0.2, 21.55), (sx * 2.05, -0.95, 22.25), (sx * 2.0, -1.8, 22.6)],
             [0.32, 0.25, 0.15, 0.04], segs=8)  # corrupted horns
    vein(a, "DarkStone", (-0.5, 2.3, 21.5), (-1.05, 1.6, 19.1), (-0.35, 1, 0), 111, r=0.16, zig=0.25, branches=0)


def knight_upper_arm(a, sx):
    loft(a, "Rock", [(sx * 4.4, 0, 17.4), (sx * 4.6, 0.05, 15.0), (sx * 4.85, 0.15, 12.9)], [1.1, 0.95, 0.9], segs=12)
    loft(a, "DarkStone", [(sx * 4.6, 0.05, 15.9), (sx * 4.75, 0.1, 14.6), (sx * 4.88, 0.15, 13.4)], [1.25, 1.2, 1.12], segs=12)
    for i in range(3):  # pauldron: three stacked lames sloping outward
        blob(a, "DarkStone", (sx * (4.6 + 0.18 * i), -0.05, 18.0 - 0.75 * i), 1.75 + 0.08 * i, 1.9 + 0.1 * i, 0.85,
             rot=(0, sx * RAD(24 + 9 * i), 0), j=0.04, seed=20 + i + 5 * sx, flat=0.5)
    vein(a, "DarkStone", (sx * 5.6, -1.2, 18.6), (sx * 6.4, 0.9, 16.4), (sx, 0, 0.4), 120 + sx, r=0.2, zig=0.4)


def knight_lower_arm(a, sx):
    blob(a, "DarkStone", (sx * 5.0, -0.15, 12.6), 1.1, 1.05, 0.95, j=0.05, seed=30 + sx)  # couter
    blob(a, "DarkStone", (sx * 5.75, -0.3, 12.6), 0.45, 0.85, 0.75, j=0.05, seed=32 + sx)
    loft(a, "Rock", [(sx * 4.95, 0.2, 12.4), (sx * 5.0, 0.4, 10.6), (sx * 5.0, 0.6, 9.2)], [0.85, 0.75, 0.68], segs=12)
    loft(a, "DarkStone", [(sx * 4.97, 0.3, 11.8), (sx * 5.0, 0.48, 10.4), (sx * 5.02, 0.6, 9.5)], [1.0, 1.05, 1.22], segs=12)
    hewn(a, "DarkStone", (sx * 5.0, 0.75, 8.55), (1.35, 1.6, 1.45), taper=1.05, jit=0.05, seed=34 + sx, bev=0.25)  # fist


def knight_leg(a, sx):
    loft(a, "Rock", [(sx * 2.0, 0, 11.3), (sx * 2.12, 0.1, 8.6), (sx * 2.25, 0.2, 6.2)], [1.4, 1.2, 1.0], [1.45, 1.25, 1.05], segs=12)
    loft(a, "DarkStone", [(sx * 2.04, 0.12, 10.2), (sx * 2.15, 0.22, 8.4), (sx * 2.24, 0.3, 7.0)], [1.55, 1.42, 1.25], segs=12)
    blob(a, "DarkStone", (sx * 2.26, 0.7, 6.25), 1.05, 0.85, 1.0, j=0.05, seed=40 + sx)  # poleyn
    blob(a, "DarkStone", (sx * 2.95, 0.45, 6.3), 0.4, 0.75, 0.8, j=0.05, seed=42 + sx)
    loft(a, "Rock", [(sx * 2.25, 0.2, 6.3), (sx * 2.33, 0.05, 3.5), (sx * 2.38, 0.0, 1.3)], [1.0, 0.88, 0.8], segs=12)
    loft(a, "DarkStone", [(sx * 2.28, 0.2, 5.6), (sx * 2.33, 0.1, 3.4), (sx * 2.38, 0.05, 1.5)], [1.18, 1.1, 1.0],
         [1.25, 1.12, 1.0], segs=12)  # greave
    loft(a, "DarkStone", [(sx * 2.4, -1.0, 0.62), (sx * 2.42, 0.3, 0.66), (sx * 2.45, 1.4, 0.55), (sx * 2.45, 2.25, 0.4)],
         [0.95, 1.02, 0.95, 0.7], [0.85, 0.88, 0.68, 0.45], segs=12)  # sabaton, sole clamped flat at z 0
    vein(a, "DarkStone", (sx * 2.5, 2, 10.0), (sx * 2.2, 2, 7.6), (0, 1, 0), 140 + sx, r=0.2, zig=0.4)


def knight_sword(a):
    """Greatsword held in the right fist, blade angled forward with its point planted in the ground."""
    G = V(KNIGHT_JOINTS["CreatureKnightSword"])
    d = V((0.07, 0.42, -0.9)).normalized()
    sd = d.cross(Z).normalized()
    u = d.cross(sd)  # the loft frame: blade width along sd, thickness along u
    tip = (G.z + 0.1) / -d.z
    T, H = [1.3, 2.6, 5.5, 8.5, tip], [0.16, 0.15, 0.12, 0.09, 0.03]
    loft(a, "Iron", [G + d * t for t in T], [0.72, 0.7, 0.6, 0.4, 0.1], H, segs=4)  # diamond section
    for e in (-1, 1):  # molten runnel down both faces
        ts = [1.9, 4.0, 6.5, 8.6]
        loft(a, "Lava", [G + d * t + u * e * h * 0.85 for t, h in zip(ts, (0.155, 0.135, 0.11, 0.087))],
             [0.11, 0.1, 0.08, 0.04], [0.04] * 4, segs=6, k=2)
    g = G + d * 1.15
    loft(a, "Gold", [g - sd * 1.9 + d * 0.45, g - sd * 1.3 + d * 0.1, g, g + sd * 1.3 + d * 0.1, g + sd * 1.9 + d * 0.45],
         [0.16, 0.24, 0.3, 0.24, 0.16], [0.2, 0.26, 0.32, 0.26, 0.2], segs=8)  # crossguard
    loft(a, "Cloth", [G - d * 1.55, G - d * 0.4, G + d * 0.9], [0.22, 0.25, 0.23], segs=8)  # grip
    lathe(a, "Gold", [(0, 0), (0.3, 0), (0.5, 0.18), (0.52, 0.4), (0.35, 0.62), (0, 0.66)], G - d * 1.55, segs=10, rot=aim(-d))
    a.ico("Lava", g - u * 0.3, 0.2, subdiv=1, seed=7)
    a.ico("Lava", G - d * 2.22, 0.2, subdiv=1, seed=8)


def knight_shield(a):
    """Curved stone tower shield on the left fist: built flat in its own frame (x across, y out, z up), then bent and placed."""
    S = V(KNIGHT_JOINTS["CreatureKnightShield"])
    n = V((-0.45, 0.89, 0)).normalized()
    xa = n.cross(Z).normalized()
    C, M = S + n * 1.45 - Z * 0.4, Matrix((xa, n, Z)).transposed()
    zs, ws = [-6.0, -4.6, -1.5, 2.0, 4.9, 5.85], [0.7, 2.1, 2.65, 2.75, 2.65, 2.0]
    loft(a, "DarkStone", [(0, 0, z) for z in zs], ws, [0.45] * 6, segs=12)
    P, W = bk.catmull([V((0, 0, z)) for z in zs], ws, 2)
    loop(a, "Iron", [V((w, 0, p.z)) for p, w in zip(P, W)] + [V((-w, 0, p.z)) for p, w in zip(P[::-1], W[::-1])], 0.42)
    face = lambda x: 0.45 * math.sqrt(max(0.0, 1 - (x / 2.75) ** 2))  # noqa: E731  lens front at height 1.0
    loft(a, "Gold", [(0, 0.42, z) for z in (-5.0, 0, 5.3)], [0.3] * 3, [0.12] * 3, segs=8)
    loft(a, "Gold", [(x, face(x) - 0.02, 1.0) for x in (-2.5, -1.7, -0.85, 0, 0.85, 1.7, 2.5)], [0.12] * 7, [0.3] * 7, segs=8)
    lathe(a, "Gold", [(0, 0), (1.15, 0), (1.05, 0.22), (0.35, 0.62), (0, 0.68)], V((0, 0.3, 1.0)), segs=4,
          rot=Matrix.Rotation(-PI / 2, 3, 'X'), bev=0.04)  # diamond boss
    a.ico("Lava", (0, 1.0, 1.0), 0.3, subdiv=1, jitter=0.05, seed=9)
    for p0, p1, sd in (((-1.6, 0, 4.2), (-0.6, 0, 1.8), 150), ((1.2, 0, -0.5), (2.0, 0, -4.2), 151),
                       ((-0.8, 0, -1.0), (-1.8, 0, -4.6), 152), ((0.7, 0, 4.6), (1.9, 0, 2.6), 153)):
        vein(a, "DarkStone", p0, p1, (0, 1, 0), sd, r=0.22, zig=0.5)
    for bm in a.parts.values():
        for v in bm.verts:
            v.co = C + M @ V((v.co.x, v.co.y - v.co.x ** 2 / 14, v.co.z))
    loft(a, "Iron", [S - Z * 1.2 + n * 1.15, S - Z * 1.2 + n * 0.15, S + Z * 1.2 + n * 0.15, S + Z * 1.2 + n * 1.15],
         [0.17] * 4, segs=6, k=1)  # grip bar through the fist


KNIGHT = [("CreatureKnightTorso", knight_torso), ("CreatureKnightHead", knight_head),
          ("CreatureKnightUpperArmL", lambda a: knight_upper_arm(a, -1)), ("CreatureKnightUpperArmR", lambda a: knight_upper_arm(a, 1)),
          ("CreatureKnightLowerArmL", lambda a: knight_lower_arm(a, -1)), ("CreatureKnightLowerArmR", lambda a: knight_lower_arm(a, 1)),
          ("CreatureKnightLegL", lambda a: knight_leg(a, -1)), ("CreatureKnightLegR", lambda a: knight_leg(a, 1)),
          ("CreatureKnightSword", knight_sword), ("CreatureKnightShield", knight_shield)]


# ------------------------------------------------------------------ volcanic obsidian drake, one asset per part
DRAKE_JOINTS = {  # joint pivots in Blender coordinates (front +Y); Roblox = (x, z, -y)
    "CreatureDrakeBody": (0, -2, 12), "CreatureDrakeNeckHead": (0, 10.5, 13.5), "CreatureDrakeJaw": (0, 20.6, 20.6),
    "CreatureDrakeWingL": (-3.0, 5.0, 16.8), "CreatureDrakeWingR": (3.0, 5.0, 16.8),
    "CreatureDrakeLegFL": (-4.6, 7.0, 11.0), "CreatureDrakeLegFR": (4.6, 7.0, 11.0),
    "CreatureDrakeLegHL": (-4.8, -9.0, 11.2), "CreatureDrakeLegHR": (4.8, -9.0, 11.2),
    "CreatureDrakeTail1": (0, -12.5, 11.8), "CreatureDrakeTail2": (1.2, -24.0, 7.6), "CreatureDrakeTail3": (2.2, -34.5, 2.6)}
DRAKE_T = [(-14, 11.6, 2.6, 2.6), (-11.5, 11.9, 3.8, 3.8), (-8.5, 12.2, 4.6, 4.6), (-4, 12.3, 5.2, 5.0), (0.5, 12.4, 5.4, 5.2),
           (4.5, 12.8, 5.0, 5.0), (8, 13.2, 4.2, 4.4), (10.8, 13.6, 3.0, 3.2), (12, 13.8, 2.5, 2.7)]  # (y, z, half w, half h)
DRAKE_HEAD = [(19.4, 22.4, 2.1, 1.9), (21.5, 22.5, 2.2, 1.7), (24.0, 21.6, 1.7, 1.2), (26.5, 21.0, 1.35, 0.95), (28.2, 20.6, 1.0, 0.7)]
DRAKE_JAW = [(20.3, 20.7, 1.85, 0.95), (22.5, 20.05, 1.7, 0.75), (25.0, 19.6, 1.25, 0.55), (27.4, 19.5, 0.8, 0.4)]


def spine(T, y):
    """(z, half width, half height) of a (y, z, w, h) section table at y."""
    z, w = interp([(t[0], t[1], t[2]) for t in T], y)
    return z, w, interp([(t[0], t[3], 0) for t in T], y)[0]


def spike(a, base, d, h, r):
    lathe(a, "Iron", [(0, 0), (r, 0), (r * 0.8, h * 0.35), (r * 0.15, h), (0, h)], base, segs=6, rot=aim(d))


def drake_body(a):
    T = DRAKE_T
    loft(a, "Basalt", [(0, y, z) for y, z, w, h in T], [t[2] for t in T], [t[3] for t in T], segs=18, k=3)
    for sx in (-1, 1):
        blob(a, "Basalt", (sx * 4.3, 6.8, 12.8), 2.2, 3.0, 3.3, j=0.08, seed=1 + sx)  # shoulders
        blob(a, "Basalt", (sx * 4.4, -8.8, 12.6), 2.4, 3.8, 3.8, j=0.08, seed=3 + sx)  # haunches
    for i in range(9):  # belly plates
        y = -10 + i * 2.2
        z, w, h = spine(T, y)
        blob(a, "Basalt", (0, y, z - h + 0.25), w * 0.55, 1.0, 0.5, j=0.05, seed=10 + i)
    for i in range(9):  # dorsal spikes swept back
        y = 9 - i * 2.6
        z, w, h = spine(T, y)
        spike(a, V((0, y, z + h - 0.35)), V((0, -0.55, 1)), 1.6 + 1.0 * math.sin(PI * (i + 0.5) / 9), 0.62)
    for sx in (-1, 1):
        crack(a, "Lava", "Basalt", (sx * 7, 3.5, 14.5), (sx * 7, -5.5, 10.0), (sx, 0, 0), 200 + sx, r=0.36)
        crack(a, "Lava", "Basalt", (sx * 7, -6.5, 15.0), (sx * 7, -11.0, 11.0), (sx, 0, 0), 210 + sx, r=0.3)
    crack(a, "Lava", "Basalt", (1.8, 6, 19), (1.2, -6, 19), (0, 0, 1), 220, r=0.32)


def drake_neckhead(a):
    NK = [(9.5, 13.0, 3.0, 3.2), (12.5, 15.0, 2.6, 2.8), (15.5, 17.8, 2.2, 2.3), (18.3, 20.4, 1.9, 2.0), (20.3, 22.0, 1.85, 1.95)]
    loft(a, "Basalt", [(0, y, z) for y, z, w, h in NK], [t[2] for t in NK], [t[3] for t in NK], segs=16, k=3)
    HD = DRAKE_HEAD
    loft(a, "Basalt", [(0, y, z) for y, z, w, h in HD], [t[2] for t in HD], [t[3] for t in HD], segs=16, k=3)
    for y, z, w, h in NK[1:]:
        spike(a, V((0, y, z + h - 0.3)), V((0, -0.7, 1)), 1.3, 0.45)
    for sx in (-1, 1):
        blob(a, "Basalt", (sx * 1.35, 22.4, 23.6), 0.85, 1.7, 0.55, rot=(RAD(-12), 0, sx * RAD(12)), j=0.05, seed=30 + sx)  # brow
        loft(a, "Iron", [(sx * 1.1, 20.4, 23.4), (sx * 1.8, 18.6, 24.7), (sx * 2.25, 16.4, 25.4), (sx * 2.35, 14.3, 25.2)],
             [0.62, 0.45, 0.26, 0.05], segs=12)  # horns
        loft(a, "Iron", [(sx * 1.7, 20.3, 22.0), (sx * 2.7, 18.8, 22.3), (sx * 3.2, 17.2, 21.8)], [0.4, 0.24, 0.04], segs=12)
        spike(a, V((sx * 1.9, 20.6, 21.3)), V((sx * 0.6, -1, -0.1)), 1.4, 0.3)  # cheek spur
        for i in range(6):  # upper teeth
            y = 22.6 + i * 1.0
            z, w, h = spine(HD, y)
            lathe(a, "Marble", [(0, 0), (0.17, 0), (0.12, 0.25), (0, 0.6 + 0.12 * (i % 2))], V((sx * w * 0.72, y, z - h * 0.55)),
                  segs=5, rot=aim(V((0, 0.15, -1))))
        crack(a, "Lava", "Basalt", (sx * 4, 17, 20.5), (sx * 4, 11.5, 13.5), (sx, 0, 0), 230 + sx, r=0.3)
    bvh = BVHTree.FromBMesh(a.bm("Basalt"))
    for sx in (-1, 1):
        e = ray(bvh, (sx * 6, 23.3, 22.75), (-sx, 0, 0))
        if e is not None:
            blob(a, "Lava", e, 0.3, 0.6, 0.26, j=0.0)  # eye
        e = ray(bvh, (sx * 0.5, 27.7, 30), (0, 0, -1))
        if e is not None:
            blob(a, "Lava", e, 0.2, 0.32, 0.14, j=0.0)  # nostril
    blob(a, "Lava", (0, 24.3, 19.95), 1.1, 3.2, 0.55, j=0.04, seed=3)  # furnace glow in the open mouth


def drake_jaw(a):
    J = V(DRAKE_JOINTS["CreatureDrakeJaw"])
    JD = DRAKE_JAW
    loft(a, "Basalt", [(0, y, z) for y, z, w, h in JD], [t[2] for t in JD], [t[3] for t in JD], segs=14, k=3)
    for sx in (-1, 1):
        for i in range(5):  # lower teeth
            y = 22.9 + i * 1.0
            z, w, h = spine(JD, y)
            lathe(a, "Marble", [(0, 0), (0.15, 0), (0.1, 0.2), (0, 0.5)], V((sx * w * 0.68, y, z + h * 0.5)), segs=5,
                  rot=aim(V((0, 0.15, 1))))
    R = Matrix.Rotation(RAD(-10), 3, 'X')  # opened 10 degrees about the hinge
    for bm in a.parts.values():
        for v in bm.verts:
            v.co = J + R @ (v.co - J)


def drake_leg(a, sx, front):
    if front:
        S, E, W, F = V((sx * 4.7, 7, 11.2)), V((sx * 5.5, 5.2, 6.4)), V((sx * 5.4, 7.6, 2.4)), V((sx * 5.5, 8.6, 0.9))
        rr = [2.6, 2.5, 2.1, 1.7, 1.4, 1.2, 1.1]
    else:
        S, E, W, F = V((sx * 4.9, -9, 11.6)), V((sx * 5.7, -5.8, 6.8)), V((sx * 5.6, -10.4, 3.6)), V((sx * 5.6, -9.2, 0.9))
        rr = [3.1, 3.0, 2.7, 2.1, 1.7, 1.3, 1.15]
    loft(a, "Basalt", [S + Z * 1.2, S, S.lerp(E, 0.5), E, E.lerp(W, 0.5), W, F], rr, segs=14, k=2)
    blob(a, "Basalt", F + V((0, 0.5, -0.05)), 1.25, 1.7, 0.85, j=0.06, seed=50 + int(front))  # foot
    for dx in (-0.75, 0, 0.75):  # three toes with iron claws touching the ground
        b = F + V((dx, 0.9, -0.25))
        tip = b + V((dx * 0.8, 1.7 - abs(dx) * 0.4, -0.15))
        loft(a, "Basalt", [b, b.lerp(tip, 0.55) + Z * 0.12, tip], [0.52, 0.46, 0.42], [0.48, 0.42, 0.4], segs=10)
        cd = (tip - b).normalized()
        lathe(a, "Iron", [(0, 0), (0.32, 0), (0.22, 0.4), (0, 1.0)], tip - cd * 0.15, segs=6, rot=aim(cd - Z * 0.9))
    spike(a, E - V((0, 0.6, 0)), V((sx * 0.3, -1, 0.2)), 1.3, 0.4)  # elbow / knee spur
    crack(a, "Lava", "Basalt", S + V((sx * 4, 0, -1.5)), E.lerp(W, 0.3) + V((sx * 4, 0, 0)), (sx, 0, 0), 240 + sx + 3 * int(front),
          r=0.26, branches=0)


def drake_tail(a, pts, ws, seed, spade=False):
    loft(a, "Basalt", pts, ws, segs=14, k=3)
    P = [V(p) for p in pts]
    for i in range(len(P) - 1):  # spikes along the top
        c, w = P[i].lerp(P[i + 1], 0.5), (ws[i] + ws[i + 1]) / 2
        spike(a, c + Z * w * 0.75, Z - (P[i + 1] - P[i]).normalized() * 0.6, w * 0.95, w * 0.3)
    for sx in (-1, 1):  # one short crack per side, staggered so they never read as a stripe
        t0 = 0.1 if sx < 0 else 0.4
        crack(a, "Lava", "Basalt", P[0].lerp(P[-1], t0) + V((sx * 4, 0, 0.3)), P[0].lerp(P[-1], t0 + 0.45) + V((sx * 4, 0, -0.2)),
              (sx, 0, 0), seed + sx, r=0.24, zig=ws[0] * 0.45, branches=1)
    if spade:
        e, d = P[-1], (P[-1] - P[-2]).normalized()
        loft(a, "Iron", [e - d * 0.4, e + d * 0.6, e + d * 1.7, e + d * 2.6], [0.35, 1.15, 0.85, 0.06], [0.22, 0.3, 0.22, 0.04], segs=4)


def drake_wing(a, sx):
    """Raised wing: iron-boned arm and three fingers, a scalloped, billowing membrane between the fingers, arm and flank."""
    R, E, W = V((sx * 3, 5, 16.8)), V((sx * 9.5, 3, 23.5)), V((sx * 15.5, 5, 29))
    F = [V((sx * 27.5, 0.5, 27)), V((sx * 25, -5.5, 20.5)), V((sx * 19.5, -8.5, 15.5))]
    F4, B = V((sx * 11.5, -8, 14.5)), V((sx * 3.6, -6.5, 15))
    loft(a, "Iron", [R - V((sx * 0.6, 0, 0.4)), R, E, W, W + (W - E).normalized() * 0.6], [0.95, 0.9, 0.72, 0.6, 0.5], segs=12)
    for f in F:
        loft(a, "Iron", [W, W.lerp(f, 0.5), f], [0.5, 0.3, 0.1], segs=12)
    spike(a, W + (W - E).normalized() * 0.4, (W - E).normalized() + Z * 0.3, 1.6, 0.4)  # wrist claw
    ribs = [(W, F[0]), (W, F[1]), (W, F[2]), (E, F4), (R, B)]
    nw = (E - R).cross(F[2] - R).normalized() * sx  # one billow direction, mirrored between the wings
    m, nt, rows = 8, 12, []
    for k in range(len(ribs) - 1):
        (s0, e0), (s1, e1) = ribs[k], ribs[k + 1]
        for i in range(m + (k == len(ribs) - 2)):
            u = i / m
            s = s0.lerp(s1, u)
            e = s + (e0.lerp(e1, u) - s) * (1 - 0.22 * math.sin(PI * u))  # scalloped trailing edge
            rows.append([s.lerp(e, 0.03 + 0.97 * t / nt) + nw * 0.9 * math.sin(PI * u) * math.sin(PI * t / nt) for t in range(nt + 1)])
    bm = a.bm("Cloth")
    vs = [[bm.verts.new(p) for p in r] for r in rows]
    fs = [bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j])) for i in range(len(vs) - 1) for j in range(nt)]
    bmesh.ops.recalc_face_normals(bm, faces=fs)
    bmesh.ops.solidify(bm, geom=fs, thickness=0.18)
    fix(a, "Cloth")


DRAKE = [("CreatureDrakeBody", drake_body), ("CreatureDrakeNeckHead", drake_neckhead), ("CreatureDrakeJaw", drake_jaw),
         ("CreatureDrakeWingL", lambda a: drake_wing(a, -1)), ("CreatureDrakeWingR", lambda a: drake_wing(a, 1)),
         ("CreatureDrakeLegFL", lambda a: drake_leg(a, -1, True)), ("CreatureDrakeLegFR", lambda a: drake_leg(a, 1, True)),
         ("CreatureDrakeLegHL", lambda a: drake_leg(a, -1, False)), ("CreatureDrakeLegHR", lambda a: drake_leg(a, 1, False)),
         ("CreatureDrakeTail1", lambda a: drake_tail(a, [(0, -11.5, 11.9), (0, -15, 11.3), (0, -19, 10.0), (0, -23, 8.3), (0, -24.6, 7.5)],
                                                     [2.6, 2.3, 1.95, 1.6, 1.5], 250)),
         ("CreatureDrakeTail2", lambda a: drake_tail(a, [(1.0, -23.2, 8.0), (1.8, -27, 6.6), (2.4, -31, 4.8), (2.3, -34, 3.0),
                                                         (2.2, -35.2, 2.5)], [1.55, 1.32, 1.08, 0.88, 0.82], 260)),
         ("CreatureDrakeTail3", lambda a: drake_tail(a, [(2.25, -34, 2.6), (1.6, -37, 1.1), (0.6, -39.5, 0.6), (-0.4, -41.2, 0.45)],
                                                     [0.86, 0.62, 0.45, 0.32], 270, spade=True))]
SOFT = {"Fur", "LeafDark", "Canvas", "Paper", "Bark", "Marble", "ClothBlue", "Cloth", "Water"}  # smooth-shaded, budgeted
VOXEL = {"Fur": 0.06, "Canvas": 0.075, "Paper": 0.075, "Water": 0.055}  # voxel size per coat material
HARD, CAP = {"Iron", "Gold"}, 10000  # bevelled metal; tri cap per exported object (knight, drake)
RIGS = {"knight": (KNIGHT, KNIGHT_JOINTS, {"DarkStone", "Rock"}, (1.6, 2.5, 0.25)),  # stone, crackle (size, intensity, depth)
        "drake": (DRAKE, DRAKE_JOINTS, {"Basalt"}, (1.8, 1.4, 0.4))}


bk.PALETTE.update({"Fur": (104, 106, 112)})  # preview colour; Studio colour is set in EcoKit

# ------------------------------------------------------------------ build, report, render
def finish(a, coat=None):
    got = a.finish()
    for o in got:
        if coat and o.name.endswith("_" + coat):
            remesh(o, VOXEL[coat])
    return (bk.polish([o for o in got if o.name.rsplit("_", 1)[1] in SOFT], organic=True) +
            bk.polish([o for o in got if o.name.rsplit("_", 1)[1] not in SOFT], organic=False))


def finish_gated(a, stone, size, intensity, depth):
    """Stone: voxel remesh, smooth, then a Voronoi crackle pushed inward (plates stay, cracks cut in), budget by area.
    Iron/Gold: Bevel modifier on edges over 40 degrees. Everything gets polish (Weighted Normals) and is clamped to z 0."""
    got = a.finish()
    t = bpy.data.textures.get("Crackle") or bpy.data.textures.new("Crackle", 'VORONOI')
    t.noise_scale, t.noise_intensity, t.weight_1, t.weight_2 = size, intensity, -1.0, 1.0
    org, hard = [], []
    for o in got:
        s = o.name.rsplit("_", 1)[1]
        if s in stone:
            area = sum(p.area for p in o.data.polygons)
            bake(o, ('REMESH', dict(mode='VOXEL', voxel_size=max(0.08, math.sqrt(2 * area / 60000)), adaptivity=0.0)),
                 ('SMOOTH', dict(factor=0.5, iterations=1)),
                 ('DISPLACE', dict(texture=t, strength=depth, mid_level=1.0, texture_coords='GLOBAL')))
            bk.decimate(o, min(8000, max(1500, int(area * 40))))
            org.append(o)
        elif s in HARD:
            bake(o, ('BEVEL', dict(limit_method='ANGLE', angle_limit=RAD(40), width=0.06, segments=2)))
            hard.append(o)
        else:
            (org if s in SOFT else hard).append(o)
    out = bk.polish(org, organic=True) + bk.polish(hard, organic=False)
    for o in out:
        floor(o)
    return out


def build(group):
    objs, origins = [], {}
    if group == "golem":
        for name, fn in GOLEM:
            a = Asset(name, (0, 0, 0))
            fn(a)
            j = V(GOLEM_JOINTS[name])
            pivot(a, j)
            objs += finish(a)
            origins[name] = (j.x, j.z, -j.y)
            print(f"JOINT {name}: Roblox Vector3.new({j.x:g}, {j.z:g}, {-j.y:g})")
    elif group == "mounts":
        for i, (name, kw) in enumerate((("CreatureHorseA", dict(coat="Canvas", cloth="ClothBlue", mane="Bark", feather="Paper", seed=1)),
                                        ("CreatureHorseB", dict(coat="Paper", cloth="Cloth", mane="Bark", feather="Paper",
                                                                yaw=RAD(-14), lift=True, seed=2)))):
            a = Asset(name, (30 * i, 0, 0))
            horse(a, **kw)
            objs += finish(a, kw["coat"])
            origins[name] = 30 * i
    elif group in RIGS:
        parts, joints, stone, tex = RIGS[group]
        for name, fn in parts:
            a = Asset(name, (0, 0, 0))
            fn(a)
            j = V(joints[name])
            pivot(a, j)
            objs += finish_gated(a, stone, *tex)
            origins[name] = (j.x, j.z, -j.y)
            print(f"JOINT {name}: Roblox Vector3.new({j.x:g}, {j.z:g}, {-j.y:g})")
    elif group == "wolf":
        a = Asset("CreatureWolf", (0, 0, 0))
        wolf(a)
        objs += finish(a, "Fur")
        for o in objs:
            floor(o)
        origins["CreatureWolf"] = 0
    else:
        a = Asset("CreatureSpiritStag", (0, 0, 0))
        stag(a)
        objs += finish(a, "Water")
        origins["CreatureSpiritStag"] = 0
    bpy.context.view_layer.update()
    return objs, origins


def report(group, objs, origins):
    fails = check(objs)
    per, lo, hi = {}, {}, {}
    for o in objs:
        k = o.name.rsplit("_", 1)[0]
        zs = [(o.matrix_world @ v.co).z for v in o.data.vertices]
        per[k] = per.get(k, 0) + bk.tris(o)
        lo[k], hi[k] = min(lo.get(k, 1e9), min(zs)), max(hi.get(k, -1e9), max(zs))
    for k in per:
        print(f"ASSET {k}: height={hi[k]:.1f} (z {lo[k]:.1f}..{hi[k]:.1f}) tris={per[k]} max_mesh="
              f"{max(bk.tris(o) for o in objs if o.name.rsplit('_', 1)[0] == k)}")
    print(f"ASSET group {group}: z {min(lo.values()):.1f}..{max(hi.values()):.1f} tris={sum(per.values())}")
    ref = objs[0]
    pts = [ref.matrix_world @ v.co for v in ref.data.vertices]
    mn = V((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = V((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (mn + mx) / 2
    print(f'LUAU {group} ref="{ref.name}" centre=Vector3.new({c.x:.3f}, {c.z:.3f}, {-c.y:.3f}) origins=', origins)
    big = max(objs, key=bk.tris)
    ws = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    print(f"MAXOBJ {big.name} {bk.tris(big)} tris; extent x {min(p.x for p in ws):.1f}..{max(p.x for p in ws):.1f} "
          f"y {min(p.y for p in ws):.1f}..{max(p.y for p in ws):.1f} z {min(p.z for p in ws):.2f}..{max(p.z for p in ws):.1f}")
    if group in RIGS:
        over = [o.name for o in objs if bk.tris(o) > CAP]
        if over:
            print(f"FAIL over {CAP} tris: {over}")
        fails += len(over)
    return fails


GROUPS = ("golem", "mounts", "stag", "wolf", "knight", "drake")


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    grp = args[0] if args else "all"
    bad = 0
    for g in (GROUPS if grp == "all" else [grp]):
        reset()
        objs, origins = build(g)
        bad += report(g, objs, origins)
        if "noexport" not in args:
            export_glb(objs, f"creature_{g}.glb")
        ground = bk.stage()
        if g == "golem" or g in RIGS:
            bk.shots(g, objs, ground)
        else:
            for n in origins:
                bk.shots(n.replace("Creature", "").lower(), [o for o in objs if o.name.rsplit("_", 1)[0] == n], ground)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()

"""Sanctuary Village nature kit (track C): 4 biome hero trees plus a smaller variant each, and roadside props.
Run: "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python tools/blender_biome_kit.py -- trees|props|all
1 unit = 1 stud, Z up, front = +Y (Roblox -Z), asset origin = base centre. Trunk and branch skeletons come from Sapling
Tree Gen (enabled for this run only, preferences untouched), skinned with our own bark tubes, root fins that dive into
the ground, and clustered displaced leaf masses at the branch ends. Mesh suffixes are tools/world/aev_materials.luau keys.
Writes art/export/biome_<group>.glb, renders art/renders/sanct_nature_<asset>_{front,side,45,sheet}.png and prints
per-mesh triangles, asset heights and the KitSpec origin table (LUAU line) that HubHeroKit.assemble consumes."""
import bpy, bmesh, math, os, random, sys, ast
from mathutils import Vector, Matrix, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "art", "lib"))
sys.path.insert(0, HERE)
from common import Asset, reset, check, export_glb, render, uv_box, PALETTE, RENDERS  # noqa: E402
import geo  # noqa: E402
import blender_foliage_kit as fk  # noqa: E402  (tube, blob, blade, curve; its main() is guarded)

V, TAU, PI = Vector, math.tau, math.pi
Z = V((0, 0, 1))
RAD = math.radians
SHARP = RAD(35)
# preview colours close to the Studio looks (aev_materials.luau), so the renders judge the real palette
PALETTE.update({"Bark": (92, 66, 46), "Leaf": (104, 156, 66), "LeafDark": (62, 108, 54), "LeafGold": (232, 184, 72),
                "Grass": (110, 160, 70), "Rock": (128, 124, 116), "DarkStone": (112, 104, 96), "Stone": (196, 186, 168),
                "Marble": (232, 228, 218), "Lava": (255, 100, 30), "Glow": (255, 196, 110), "Iron": (52, 50, 54),
                "Gold": (214, 170, 72), "Crystal": (170, 200, 255), "Path": (150, 120, 92), "Cobble": (150, 136, 118),
                "Rune": (120, 220, 255), "Wood": (150, 112, 76), "Timber": (86, 58, 40), "Roof": (96, 108, 124),
                "Canvas": (124, 100, 72), "Cloth": (150, 40, 46), "ClothBlue": (40, 70, 130), "Water": (90, 170, 200),
                "Paper": (240, 234, 220), "Plaster": (226, 220, 210), "Ground": (88, 92, 70)})


# ------------------------------------------------------------------ small helpers
def seal(a):
    """Marks every vertex of the asset as placed, so later Asset.box/cyl/commit calls never move raw geometry."""
    for bm in a.parts.values():
        lay = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
        for v in bm.verts:
            v[lay] = 1


def frame(t):
    """Side and up vectors for a tube ring around tangent t; rings s*cos + u*sin wind outward."""
    s = t.cross(Z)
    if s.length < 1e-4:
        s = V((1, 0, 0))
    s.normalize()
    return s, t.cross(s).normalized()


def ellip_tube(bm, pts, ws, hs, segs=8, relief=0.12, seed=0):
    """Tube with an elliptical section (ws across, hs up/down), noisy relief, open start, pointed tip."""
    off, n, rings = V((seed * 3.7, seed * 1.9, seed * 5.3)), len(pts), []
    for i, p in enumerate(pts):
        s, u = frame((pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized())
        ring = []
        for k in range(segs):
            a = TAU * k / segs
            f = 1 + relief * noise.noise(V((math.cos(a) * 1.7, math.sin(a) * 1.7, i * 0.9)) + off)
            ring.append(bm.verts.new(p + (s * math.cos(a) * ws[i] + u * math.sin(a) * hs[i]) * f))
        rings.append(ring)
    for i in range(n - 1):
        for k in range(segs):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % segs], rings[i + 1][(k + 1) % segs], rings[i + 1][k]))
    tip = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * min(ws[-1], hs[-1]) * 0.5)
    for k in range(segs):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % segs], tip))


def blob_rot(bm, c, rx, ry, rz, rotz=0.0, sub=2, j=0.3, seed=0, flat=0.0, rotx=0.0):
    vs = fk.blob(bm, V((0, 0, 0)), rx, ry, rz, sub=sub, j=j, seed=seed, flat=flat)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(V(c)) @ Matrix.Rotation(rotz, 4, 'Z') @ Matrix.Rotation(rotx, 4, 'X'),
                        verts=vs)
    return vs


def catmull(P, R, k=2):
    """Densifies a polyline (and its radii) with Catmull-Rom points, k sub-steps per segment."""
    if len(P) < 3:
        return P, R
    out, rr = [], []
    for i in range(len(P) - 1):
        p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for s in range(k):
            t = s / k
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
            rr.append(R[i] + (R[i + 1] - R[i]) * t)
    return out + [P[-1]], rr + [R[-1]]


def chain(a, suffix, p0, p1, sag=0.0, link=0.55, r=0.07):
    """Iron chain of alternating oval links from p0 to p1, hanging `sag` below the straight line at mid-span."""
    p0, p1 = V(p0), V(p1)
    L = (p1 - p0).length
    n = max(2, round(L / (link * 0.78)))
    bm = a.bm(suffix)
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        q0 = p0.lerp(p1, t0) - Z * sag * 4 * t0 * (1 - t0)
        q1 = p0.lerp(p1, t1) - Z * sag * 4 * t1 * (1 - t1)
        d = (q1 - q0).normalized()
        rot = d.to_track_quat('Z', 'Y').to_matrix() @ Matrix.Rotation(PI / 2 * (i % 2), 3, 'Z') @ Matrix.Diagonal((1, 1, 1.7))
        prof = [(link * 0.3 + r * math.cos(TAU * k / 6), r * math.sin(TAU * k / 6) / 1.7) for k in range(6)]
        geo._lathe(bm, prof, 8, closed=True)
        geo._done(bm, 0, (q0 + q1) / 2, rot)
    a.commit(suffix)


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def decimate(o, target):
    t = tris(o)
    if t <= target:
        return
    m = o.modifiers.new("Dec", 'DECIMATE')
    m.ratio = target / t
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.remove(m)
    old, name = o.data, o.data.name
    o.data = me
    bpy.data.meshes.remove(old)
    me.name = name
    print(f"DECIMATE {o.name}: {t} -> {tris(o)}")


def polish(objs, organic, target=8000):
    """Budget (organic meshes only), world-scale box UVs, smooth shading with sharp edges over 35 degrees on
    hard-surface meshes, and a Weighted Normal modifier (applied by the GLB export) on every mesh."""
    for o in objs:
        if organic:
            decimate(o, target)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.normal_update()
        uv_box(bm)
        for f in bm.faces:
            f.smooth = True
        if not organic:
            for e in bm.edges:
                e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > SHARP)
        bm.to_mesh(o.data)
        bm.free()
        wn = o.modifiers.new("WeightedNormal", 'WEIGHTED_NORMAL')
        wn.keep_sharp, wn.mode, wn.weight = True, 'FACE_AREA', 50
    return objs


def fit(a, H):
    """Uniform scale about the base so the top sits at H."""
    top = max(v.co.z for bm in a.parts.values() for v in bm.verts)
    s = H / top
    for bm in a.parts.values():
        for v in bm.verts:
            v.co *= s
    return s


# ------------------------------------------------------------------ Sapling skeletons
SAP = "bl_ext.blender_org.sapling_tree_gen"
_sap_on = [False]


def sapling(preset, seed, **over):
    """Runs Sapling Tree Gen with a built-in preset plus overrides, returns [(points, radii)] per stem (world space),
    then deletes everything Sapling made. The extension is enabled for this session only (persistent=False)."""
    import addon_utils
    if not _sap_on[0]:
        addon_utils.enable(SAP, default_set=False, persistent=False)
        _sap_on[0] = True
    path = os.path.join(os.path.dirname(sys.modules[SAP].__file__), "presets", preset + ".py")
    params = ast.literal_eval(open(path, encoding="utf-8").read())
    params.update(over)
    params.update(seed=seed, showLeaves=False, leafMaterial=False, useRig=False, windAnim=False, makeMesh=False)
    names = set(bpy.ops.curve.tree_add.get_rna_type().properties.keys())
    kinds = ("objects", "meshes", "materials", "images", "node_groups", "hair_curves", "curves", "textures")
    before = {k: set(getattr(bpy.data, k).keys()) for k in kinds}
    bpy.ops.curve.tree_add(preset_pending=False, do_update=True, **{k: v for k, v in params.items() if k in names})
    obj = next(o for o in bpy.data.objects if o.name not in before["objects"] and o.type == 'CURVES')
    cv, M = obj.data, obj.matrix_world
    pos, rad = [V(p.position) for p in cv.points], [p.radius for p in cv.points]
    out = []
    for c in cv.curves:
        i0 = c.first_point_index
        out.append(([M @ pos[i] for i in range(i0, i0 + c.points_length)], rad[i0:i0 + c.points_length]))
    bpy.data.batch_remove([d for k in kinds for d in getattr(bpy.data, k) if d.name not in before[k]])
    print(f"SAPLING {preset} seed={seed}: {len(out)} stems")
    return out


def norm_skeleton(curves, height):
    """Scales the skeleton so the tallest stem point sits at `height`."""
    s = height / max(p.z for P, _ in curves for p in P)
    return [([p * s for p in P], [r * s for r in R]) for P, R in curves]


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def bark(bm, curves, rmul, rmin, seed, lobes=5, flare=0.5, relief=0.13, cut=None, zcut=-1e9):
    """Skins each stem thicker than rmin with a noisy tube (segments by radius); the trunk (stem 0) sinks 1.5 studs
    and flares into lobes. cut(ci, P, R) may return a shorter (P, R) for broken limbs. A stem whose base does not
    touch an already skinned stem (its parent was cut or too thin) is dropped, so nothing floats. Sapling lists
    parents before children. Returns (stems skinned, stems attached incl. thin twigs) with radii scaled."""
    kept, att, grid = [], [], {}
    key = lambda p: (math.floor(p.x / 4), math.floor(p.y / 4), math.floor(p.z / 4))  # noqa: E731
    for ci, (P, R) in enumerate(curves):
        R = [r * rmul for r in R]
        if len(P) < 2 or (ci and P[-1].z < zcut):  # zcut: drop limbs that droop below the crown
            continue
        if ci and min((seg_dist(P[0], a, b) - r for a, b, r in grid.get(key(P[0]), ())), default=1e9) > max(0.6, R[0]):
            continue
        thin = max(R) < rmin
        if cut and ci and not thin:
            P, R = cut(ci, P, R)
            if len(P) < 2:
                continue
        for i in range(len(P) - 1):  # spatial hash: each segment goes in every 4-stud cell within r + 3 of it
            sg, e = (P[i], P[i + 1], max(R[i], R[i + 1])), max(R[i], R[i + 1]) + 3
            lo, hi = key(V(map(min, P[i], P[i + 1])) - V((e, e, e))), key(V(map(max, P[i], P[i + 1])) + V((e, e, e)))
            for gx in range(lo[0], hi[0] + 1):
                for gy in range(lo[1], hi[1] + 1):
                    for gz in range(lo[2], hi[2] + 1):
                        grid.setdefault((gx, gy, gz), []).append(sg)
        att.append((P, R))
        if thin:
            continue
        if ci == 0:
            P, R = [P[0] - Z * 1.5] + P, [R[0]] + R
        if R[0] > 0.9:
            P, R = catmull(P, R)
        r0 = max(R)
        segs = 12 if r0 > 2.5 else 9 if r0 > 1.2 else 6 if r0 > 0.5 else 4
        R = [max(r, 0.16) for r in R]
        fk.tube(bm, P, R, segs=segs, lobes=lobes if ci == 0 else 0, lobe_amp=flare, lobe_len=4, relief=relief,
                seed=seed + ci, twist=0.04, cap_end=True)
        kept.append((P, R))
    return kept, att


def root_fins(bm, n, R, rng, seed, reach=(1.9, 2.6), lift=1.5):
    """Buttress roots: tall narrow fins that leave the trunk about `lift`*R up, arch out over the ground and dive
    1.6 studs into it. Returns [(points, widths, heights)] for moss."""
    a0, out = rng.uniform(0, TAU), []
    for k in range(n):
        a = a0 + TAU * k / n + rng.uniform(-0.25, 0.25)
        o, s = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        rr, curl = R * rng.uniform(*reach), rng.uniform(-0.4, 0.4) * R
        P = [o * R * 0.3 + Z * R * lift, o * R * 0.95 + Z * R * 0.95, o * R * 1.55 + Z * R * 0.42 + s * curl * 0.3,
             o * rr * 0.82 + Z * R * 0.14 + s * curl * 0.7, o * rr + Z * -0.3 + s * curl, o * (rr + R * 0.2) + Z * -2.2 + s * curl * 1.1]
        W = [R * f for f in (0.5, 0.44, 0.34, 0.26, 0.2, 0.12)]
        Hh = [R * f for f in (0.95, 0.78, 0.5, 0.28, 0.16, 0.06)]
        Hh = catmull(P, Hh)[1]
        P, W = catmull(P, W)
        ellip_tube(bm, P, W, Hh, segs=8, relief=0.15, seed=seed + k)
        out.append((P, W, Hh))
    return out


def root_moss(bm, fins, seed):
    """Moss blanket over the top ridge of each root fin, from the trunk to where the root meets the ground."""
    for k, (P, W, Hh) in enumerate(fins):
        n = len(P) - 3
        ellip_tube(bm, [P[i] + Z * Hh[i] * 0.62 for i in range(n)], [W[i] * 1.12 for i in range(n)],
                   [Hh[i] * 0.45 for i in range(n)], segs=8, relief=0.3, seed=seed + 40 + k)


def cluster(points, cell):
    g = {}
    for p in points:
        g.setdefault((math.floor(p.x / cell), math.floor(p.y / cell), math.floor(p.z / cell)), []).append(p)
    return [(sum(ps, V()) / len(ps), len(ps)) for ps in g.values()]


def tips_of(curves, every=0):
    """Branch-end points of every stem (and every `every`-th point of thin stems, to fill the crown)."""
    out = []
    for P, R in curves[1:]:
        out.append(P[-1])
        if every and len(P) > every:
            out += P[every:-1:every]
    return out


def canopy(bms, tips, cell, rng, seed, size=(0.5, 0.13), sats=2, flat=0.35, squash=(0.7, 0.92), zmin=0.0):
    """Clustered leaf masses: one lumpy 320-tri mass per cluster of branch tips (bigger for more tips) plus small
    satellites on its upper side. bms(c) picks the leaf mesh by position. Returns [(centre, radius)]."""
    out = []
    for i, (c, n) in enumerate(sorted(cluster(tips, cell), key=lambda x: (x[0].z, x[0].x))):
        if c.z < zmin:
            continue
        r = cell * (size[0] + size[1] * min(n, 9))
        bm = bms(c)
        fk.blob(bm, c + Z * r * 0.15, r, r * rng.uniform(0.85, 1.1), r * rng.uniform(*squash), sub=2, j=0.32,
                seed=seed + i, flat=flat)
        for j in range(sats):
            a = rng.uniform(0, TAU)
            q = c + V((math.cos(a), math.sin(a), rng.uniform(0.3, 0.8))) * r * 0.75
            fk.blob(bm, q, r * 0.5, r * 0.5, r * 0.42, sub=1, j=0.3, seed=seed + i * 31 + j, flat=flat)
        out.append((c, r))
    return out


def layered_crown(bm, tips, n, rng, seed, squash=0.62, flat=0.35):
    """Dense layered crown: n stacked tiers of leaf pads set in rings over each tier's tip footprint. Neighbour pads
    overlap sideways and tiers overlap vertically, so the crown reads as one mass. Returns [(centre, radius)]."""
    zlo, zhi = min(p.z for p in tips), max(p.z for p in tips)
    T = (zhi - zlo) / n
    rz = T * 0.68  # over T/2 plus droop and jitter, so tiers never open a gap
    rh = rz / squash
    s = rh / 0.72  # pad spacing: neighbours overlap by about 0.4 s
    out = []
    for k in range(n):
        z = zlo + T * (k + 0.5)
        band = [p for p in tips if abs(p.z - z) <= T] or tips
        cx = sum((p.xy for p in band), V((0.0, 0.0))) / len(band)
        R = sorted((p.xy - cx).length for p in band)[int(len(band) * 0.85)]
        R *= 1 - 0.35 * (k / max(1, n - 1)) ** 2  # taper toward the top: an upright oval crown, not a drum
        m = round(R / s)
        rings = [(0.0, 1)] + [(R * j / m, max(4, round(TAU * R * j / m / s))) for j in range(1, m + 1)]
        for rho, cnt in rings:
            a0 = rng.uniform(0, TAU)
            for i in range(cnt):
                ang = a0 + TAU * (i + rng.uniform(-0.15, 0.15)) / cnt
                d = rho / R if R else 0.0
                lift = 0.35 if k == n - 1 and rho == 0 else 0.0  # domed top
                c = V((cx.x + math.cos(ang) * rho * rng.uniform(0.88, 1.08), cx.y + math.sin(ang) * rho * rng.uniform(0.88, 1.08),
                       z + T * (lift - 0.45 * d * d + rng.uniform(-0.15, 0.15))))  # outer pads droop: umbrella tiers
                fk.blob(bm, c, rh * rng.uniform(0.9, 1.1), rh * rng.uniform(0.9, 1.1), rz, sub=2, j=0.32,
                        seed=seed + len(out), flat=flat)
                out.append((c, rh))
        print(f"  tier {k}: z={z:.1f} R={R:.1f} pad={rh:.1f} rings={m} pads={sum(c for _, c in rings)}")
    return out


def strands(bm, anchors, rng, seed, length=(3, 7), w=0.5):
    """Hanging moss strands: double-sided tapered ribbons hanging from branch undersides."""
    for i, p in enumerate(anchors):
        fk.blade(bm, p, -rng.uniform(*length), w * rng.uniform(0.7, 1.2), (rng.uniform(0, TAU), rng.uniform(0.05, 0.2)), 3, seed + i)


def branch_points(curves, rmin, rmax, zlo, zhi):
    out = []
    for P, R in curves[1:]:
        for p, r in zip(P, R):
            if rmin <= r <= rmax and zlo <= p.z <= zhi:
                out.append((p, r))
    return out


def spread_pick(pts, n, rng, min_r=0.0):
    """Picks n points spread around the trunk axis (one per angular sector, outermost first)."""
    sec = {}
    for p, r in pts:
        if p.xy.length < min_r:
            continue
        k = int(((math.atan2(p.y, p.x) + PI) / TAU) * n) % n
        if k not in sec or p.xy.length > sec[k][0].xy.length:
            sec[k] = (p, r)
    return [sec[k] for k in sorted(sec)]


# ------------------------------------------------------------------ trees
def tree_base(name, preset, seed, H, R, over, rmin=0.35, lobes=5, flare=0.5, fins=5, cut=None, bark_s="Bark", zcut=-1e9):
    """Skeleton -> bark tubes and root fins. Returns (asset, stems skinned, stems attached, rng, fins)."""
    rng = random.Random(seed)
    sk = norm_skeleton(sapling(preset, seed, **over), H)
    trunk_P, trunk_R = sk[0]
    rmul = R / trunk_R[min(1, len(trunk_R) - 1)]
    a = Asset(name, (0, 0, 0))
    kept, sk = bark(a.bm(bark_s), sk, rmul, rmin, seed, lobes=lobes, flare=flare, cut=cut, zcut=zcut)
    fin = root_fins(a.bm(bark_s), fins, R, rng, seed) if fins else []
    return a, kept, sk, rng, fin  # sk: only stems attached to the tree, so leaves never float


def oak(name, seed, H, R, spread=1.0):
    """Dawn Meadow Ancient Oak: short massive gnarled trunk, wide low crown of olive clumps with gold sun tops,
    buttress roots wrapped in moss, a few hanging moss strands."""
    over = dict(levels=3, branches=(0, 8, 8, 0), length=(1.0, 0.95 * spread, 0.4, 0), lengthV=(0, 0.12, 0.08, 0),
                baseSize=0.4, downAngle=(0, 68, 40, 45), downAngleV=(0, -25, 10, 10), curve=(0, 25, 0, 0),
                curveV=(70, 150, 50, 0), rootFlare=1.0, segSplits=(0.3, 0.2, 0, 0), splitAngle=(20, 14, 0, 0),
                ratio=0.035, ratioPower=1.0, attractUp=(0, 0.15, 0.5, 0), shape='2', prune=False)
    a, kept, sk, rng, fin = tree_base(name, "black_oak", seed, H * 0.74, R, over, rmin=0.7, fins=7, flare=0.7,
                                      zcut=H * 0.24)
    root_moss(a.bm("LeafDark"), fin, seed)
    top = max(p.z for P, _ in sk for p in P)
    pick = lambda c: a.bm("LeafGold") if rng.random() < 0.12 + 0.4 * c.z / top else a.bm("Leaf")  # noqa: E731
    blobs = canopy(pick, tips_of(sk), H * 0.13, rng, seed, size=(0.55, 0.1), sats=3, zmin=H * 0.22)
    under = [p - Z * r for p, r in branch_points(kept, 0.8, 2.5, H * 0.3, H * 0.55)]
    strands(a.bm("LeafDark"), rng.sample(under, min(14, len(under))), rng, seed, (4, 8), 0.7)
    seal(a)
    print(f"FIT {name}: x{fit(a, H):.2f}, {len(blobs)} leaf masses")
    return a.finish(shade_flat=False)


def maple(name, seed, H, R, lanterns=4):
    """Sylvana Golden Maple: gnarled trunk, dense tall gold crown in clumps, small spirit lanterns on chains."""
    over = dict(levels=3, branches=(0, 11, 9, 0), length=(1.0, 0.62, 0.4, 0.25), baseSize=0.32, downAngle=(0, 48, 48, 45),
                downAngleV=(0, -18, 8, 10), curveV=(80, 120, 80, 0), rootFlare=1.0, ratio=0.03, ratioPower=1.2,
                attractUp=(0, 0.4, 0.5, 0.5), shape='4', segSplits=(0.2, 0.3, 0, 0), splitAngle=(15, 15, 0, 0))
    a, kept, sk, rng, fin = tree_base(name, "acer", seed, H * 0.82, R, over, rmin=0.4, fins=5)
    blobs = canopy(lambda c: a.bm("LeafGold"), tips_of(sk, 2), H * 0.085, rng, seed, sats=2, zmin=H * 0.3)
    seal(a)
    low = min(c.z - r * 0.6 for c, r in blobs)
    pts = branch_points(kept, 0.35, 1.8, low * 0.6, low + H * 0.2)
    hung = 0
    for p, r in spread_pick(pts, lanterns, rng, min_r=R * 2.2):
        top = p - Z * r * 0.8
        bot = top - Z * rng.uniform(2.5, 4.0)
        if bot.z - 4.2 < 6:  # keep 6 studs of head room under the lantern
            continue
        chain(a, "Iron", top, bot, 0.0, 0.6, 0.08)
        lantern(a, bot, 1.5)
        hung += 1
    print(f"FIT {name}: x{fit(a, H):.2f}, {len(blobs)} leaf masses, {hung} lanterns")
    return a.finish(shade_flat=False)


def lantern(a, top, k=1.0):
    """Small hanging spirit lantern (about 1.3 x 2.8 at k=1) whose cap ring hangs at `top`."""
    c = V(top)
    L = lambda prof: [(r * k, z * k) for r, z in prof]  # noqa: E731
    geo.lathe(a, "Iron", c - Z * 0.9 * k, L([(0.08, 0.9), (0.45, 0.62), (0.9, 0.25), (0.82, 0.0), (0, 0.0)]), 8)
    geo.lathe(a, "Gold", c - Z * 0.35 * k, L([(0.25, 0), (0.25, 0.25), (0, 0.32)]), 8)
    geo.lathe(a, "Glow", c - Z * 2.25 * k, L([(0, 0.05), (0.42, 0.15), (0.6, 0.65), (0.5, 1.2), (0.3, 1.4), (0, 1.45)]), 10)
    for j in range(4):
        ang = PI / 4 + j * PI / 2
        a.box("Iron", (c.x + 0.62 * k * math.cos(ang), c.y + 0.62 * k * math.sin(ang), c.z - 1.6 * k),
              (0.12 * k, 0.12 * k, 1.4 * k), 0.03, rz=ang)
    geo.lathe(a, "Iron", c - Z * 2.45 * k, L([(0, 0), (0.7, 0), (0.7, 0.2), (0.3, 0.35), (0, 0.35)]), 8)
    geo.lathe(a, "Gold", c - Z * 2.75 * k, L([(0, 0), (0.15, 0.1), (0.05, 0.32)]), 6)


def birch(name, seed, H, R, trunks=1, layers=4):
    """Noctis Pale Ghost Birch: tall twisted white trunk with dark lenticel marks, many fine branches, a dense dark
    crown of overlapping layered clumps and long hanging moss strands."""
    over = dict(levels=3, trunks=trunks, trunksFaceOut=True, baseSplits=0, branches=(0, 24, 7, 0),
                length=(1.0, 0.42, 0.42, 0.3), baseSize=0.35, downAngle=(0, 58, 50, 45), downAngleV=(0, 15, 20, 10),
                curveV=(70, 90, 90, 0), curve=(0, -20, 0, 0), rootFlare=1.0, ratio=0.022, ratioPower=1.3,
                attractUp=(0, 0.1, 0.3, 0), segSplits=(0.15, 0.2, 0.2, 0), prune=False, shape='8')
    a, kept, sk, rng, fin = tree_base(name, "white_birch", seed, H * 0.93, R, over, rmin=0.24, fins=4,
                                      bark_s="Marble", flare=0.35)
    # dark lenticel bands on the trunk(s)
    for P, Rr in kept:
        if Rr[0] < R * 0.55:
            continue
        for i in range(1, len(P) - 2):
            t = (P[i + 1] - P[i - 1]).normalized()
            s, u = frame(t)
            for j in range(2):
                ang = rng.uniform(0, TAU)
                d = s * math.cos(ang) + u * math.sin(ang)
                blob_rot(a.bm("Bark"), P[i] + d * Rr[i] * 1.0, Rr[i] * 0.14, Rr[i] * rng.uniform(0.4, 0.8), Rr[i] * 0.09,
                         math.atan2(d.y, d.x), sub=1, j=0.2, seed=seed + i * 3 + j)
    blobs = layered_crown(a.bm("LeafDark"), [p for p in tips_of(sk) if p.z >= H * 0.5], layers, rng, seed)
    under = [p - Z * r for p, r in branch_points(kept, 0.25, 1.2, H * 0.3, H * 0.85)]
    strands(a.bm("LeafDark"), rng.sample(under, min(40, len(under))), rng, seed, (5, 12), 0.6)
    seal(a)
    print(f"FIT {name}: x{fit(a, H):.2f}, {len(blobs)} leaf masses")
    return a.finish(shade_flat=False)


def ember(name, seed, H, R, limbs=8):
    """Ashfall Scorched Ember Tree: charred leafless trunk split near the top, broken limbs with jagged ends,
    glowing ember cracks running along trunk and limbs, an ember core in the split."""
    rng0 = random.Random(seed + 5)

    def cut(ci, P, R_):
        if rng0.random() < 0.55:
            n = max(2, int(len(P) * rng0.uniform(0.4, 0.75)))
            return P[:n], R_[:n]
        return P, R_

    over = dict(levels=3, branches=(0, limbs, 4, 0), length=(1.0, 0.5, 0.35, 0), baseSize=0.35, baseSplits=1,
                splitHeight=0.55, splitAngle=(22, 10, 0, 0), downAngle=(0, 55, 40, 45), downAngleV=(0, -20, 10, 10),
                curveV=(90, 140, 60, 0), rootFlare=1.0, ratio=0.04, ratioPower=1.1, attractUp=(0, 0.3, 0.4, 0),
                segSplits=(0, 0.1, 0, 0), prune=False, shape='0')
    a, kept, sk, rng, fin = tree_base(name, "black_oak", seed, H, R, over, rmin=0.75, fins=6, cut=cut,
                                      bark_s="DarkStone", flare=0.6)
    lava, char = a.bm("Lava"), a.bm("DarkStone")
    for k, (P, Rr) in enumerate(kept):  # broken ends (still thick at the tip): ring of splinters + ember core
        if Rr[-1] < 0.45:
            continue
        e, t = P[-1], (P[-1] - P[-2]).normalized()
        s, u = frame(t)
        for j in range(5):
            ang = TAU * j / 5 + rng.uniform(-0.3, 0.3)
            d = s * math.cos(ang) + u * math.sin(ang)
            b = e - t * Rr[-1] * 0.4 + d * Rr[-1] * 0.7
            fk.tube(char, [b, b + t * Rr[-1] * rng.uniform(0.8, 2.2) + d * Rr[-1] * 0.2], [Rr[-1] * 0.32, 0.05], segs=4,
                    relief=0.2, seed=seed + j, cap_end=True)
        fk.blob(lava, e, Rr[-1] * 0.75, Rr[-1] * 0.75, Rr[-1] * 0.35, sub=1, j=0.3, seed=seed + k)
    for k, (P, Rr) in enumerate(kept):
        if Rr[0] < 0.6:
            continue
        for c in range(3 if k == 0 else 2 if Rr[0] > R * 0.6 else 1):
            ang, pts, rad = rng.uniform(0, TAU), [], []
            for i, p in enumerate(P[:-1]):
                t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
                s, u = frame(t)
                ang += rng.uniform(-0.35, 0.35)
                pts.append(p + (s * math.cos(ang) + u * math.sin(ang)) * Rr[i] * 0.98)
                rad.append(max(0.2, min(0.6, Rr[i] * 0.15)))
            lo = 1 if k == 0 else 0
            if len(pts) - lo >= 3:
                fk.tube(lava, pts[lo:], rad[lo:], segs=4, relief=0.3, seed=seed + k * 9 + c, cap_end=True)
    fork = next((P[0] for P, Rr in kept[1:] if Rr[0] > R * 0.5), None)
    if fork is not None:
        fk.blob(lava, fork, R * 0.45, R * 0.45, R * 0.7, sub=1, j=0.4, seed=seed)
    for P, W, Hh in fin:
        fk.tube(lava, [P[i] + Z * Hh[i] * 0.85 for i in range(1, 6)], [0.2, 0.18, 0.15, 0.12, 0.1], segs=4, relief=0.3,
                seed=seed + 77)
    seal(a)
    print(f"FIT {name}: x{fit(a, H):.2f}")
    return a.finish(shade_flat=False)


TREES = [("BiomeOakAncient", lambda: oak("BiomeOakAncient", 7, 52, 4.8)),
         ("BiomeOakAncientSm", lambda: oak("BiomeOakAncientSm", 19, 34, 3.2, 0.85)),
         ("BiomeMapleGolden", lambda: maple("BiomeMapleGolden", 4, 62, 3.0)),
         ("BiomeMapleGoldenSm", lambda: maple("BiomeMapleGoldenSm", 23, 38, 2.1, 3)),
         ("BiomeBirchGhost", lambda: birch("BiomeBirchGhost", 11, 68, 2.0)),
         ("BiomeBirchGhostSm", lambda: birch("BiomeBirchGhostSm", 31, 42, 1.4, trunks=2, layers=3)),
         ("BiomeEmberTree", lambda: ember("BiomeEmberTree", 13, 46, 3.4)),
         ("BiomeEmberTreeSm", lambda: ember("BiomeEmberTreeSm", 41, 28, 2.4, 6))]


# ------------------------------------------------------------------ props
def boulder(a, c, rx, ry, rz, seed, moss=True, rotz=0.0):
    """Rounded chunky granite boulder sunk into the ground, with a moss cap hugging its top."""
    blob_rot(a.bm("Rock"), V(c) + Z * rz * 0.22, rx, ry, rz, rotz, sub=3, j=0.22, seed=seed, flat=0.55)
    if moss:
        blob_rot(a.bm("LeafDark"), V(c) + Z * rz * (0.22 + 0.68), rx * 0.72, ry * 0.7, rz * 0.32, rotz + 0.3, sub=2,
                 j=0.4, seed=seed + 50, flat=0.6)


def fern(bm, c, rng, seed, n=9, h=(3.5, 5.5)):
    for i in range(n):
        fk.blade(bm, V(c), rng.uniform(*h), rng.uniform(1.0, 1.6), (TAU * i / n + rng.uniform(-.2, .2), rng.uniform(0.75, 1.1)), 3, seed)


def tuft(bm, c, rng, seed, n=10, h=(1.8, 3.2)):
    for i in range(n):
        r, t = rng.uniform(0, 0.9), rng.uniform(0, TAU)
        fk.blade(bm, V(c) + V((math.cos(t) * r, math.sin(t) * r, 0)), rng.uniform(*h), 0.35, (rng.uniform(0, TAU), rng.uniform(0.2, 0.6)), 2, seed + i)


def pebbles(a, n, R, rng, seed, size=(0.3, 0.7)):
    for i in range(n):
        t, r, s = rng.uniform(0, TAU), rng.uniform(R * 0.4, R), rng.uniform(*size)
        blob_rot(a.bm("Rock"), (math.cos(t) * r, math.sin(t) * r, s * 0.15), s * 1.2, s, s * 0.6, rng.uniform(0, TAU),
                 sub=1, j=0.25, seed=seed + i)


def dirt(a, rx, ry, seed):
    blob_rot(a.bm("Path"), (0, 0, -0.25), rx, ry, 0.55, 0, sub=2, j=0.2, seed=seed, flat=1.0)


def hollow_log(a, p0, p1, R, rin, seed, rings=7, segs=10):
    """Fallen hollow log: outer bark and inner wall lofted as one closed shell, with a moss strip along its top."""
    pts = fk.curve(V(p0), V(p1), rings, V((0, 0.6, 0.25)), 0.25, seed)
    off = V((seed * 1.3, seed * 2.1, 0.7))
    outer, inner = [], []
    for i, p in enumerate(pts):
        s, u = frame((pts[min(i + 1, rings)] - pts[max(i - 1, 0)]).normalized())
        o, n_ = [], []
        for k in range(segs):
            ang = TAU * k / segs
            d = s * math.cos(ang) + u * math.sin(ang)
            o.append(p + d * R * (1 + 0.14 * noise.noise(d * 1.5 + off + V((0, 0, i)))))
            n_.append(p + d * rin * (1 + 0.1 * noise.noise(d * 2 + off + V((5, 0, i)))))
        outer.append(o)
        inner.append(n_)
    geo._loft(a.bm("Bark"), outer + inner[::-1], cyc_r=True, cyc_p=True)
    seal(a)
    for i in range(1, rings, 2):
        p = pts[i]
        d = pts[i + 1] - pts[i - 1]
        blob_rot(a.bm("LeafDark"), p + Z * R * 0.85, d.length * 0.6, R * 0.6, R * 0.3, math.atan2(d.y, d.x), sub=1, j=0.3,
                 seed=seed + i, flat=0.6)


def boulders_a(a):
    rng = random.Random(61)
    dirt(a, 10.5, 8.0, 61)
    for i, (c, r, rot) in enumerate((((-2.5, -1.5, 0), (4.6, 3.9, 3.8), 0.3), ((3.2, -2.6, 0), (3.4, 3.0, 2.9), 1.2),
                                     ((-6.4, 0.8, 0), (2.6, 2.3, 2.1), 2.0), ((1.0, 1.6, 0), (2.2, 2.0, 1.8), 0.7),
                                     ((5.6, 0.6, 0), (1.6, 1.4, 1.3), 2.4))):
        boulder(a, c, *r, 61 + i, rotz=rot)
    hollow_log(a, (-6.5, 5.2, 1.35), (5.5, 4.4, 1.25), 1.55, 1.05, 61)
    seal(a)
    for c in ((-8.0, -3.6, 0), (7.4, -1.4, 0), (-0.6, -5.2, 0)):
        fern(a.bm("Leaf"), c, rng, 61)
    for c in ((4.0, 6.8, 0), (-3.2, -6.0, 0), (8.2, 3.0, 0), (-8.8, 4.0, 0)):
        tuft(a.bm("Grass"), c, rng, 62)
    pebbles(a, 9, 9.0, rng, 63)
    seal(a)


def boulders_b(a):
    rng = random.Random(71)
    dirt(a, 8.0, 7.0, 71)
    for i, (c, r, rot) in enumerate((((0, 0, 0), (5.0, 4.4, 4.6), 0.2), ((-1.0, 0.4, 5.8), (3.6, 3.2, 3.0), 1.1),
                                     ((4.6, -1.8, 0), (2.8, 2.5, 2.4), 2.1), ((-5.0, -1.2, 0), (2.4, 2.2, 2.0), 0.6),
                                     ((-3.2, 4.0, 0), (1.7, 1.5, 1.4), 1.6))):
        boulder(a, c, *r, 71 + i, moss=i != 0, rotz=rot)
    seal(a)
    for c in ((5.6, 2.6, 0), (-6.2, 2.6, 0)):
        fern(a.bm("Leaf"), c, rng, 71, 8)
    for c in ((2.4, -5.0, 0), (-1.8, -5.2, 0), (6.4, -3.6, 0)):
        tuft(a.bm("Grass"), c, rng, 72)
    pebbles(a, 7, 7.5, rng, 73)
    seal(a)


def boulders_c(a):
    rng = random.Random(81)
    dirt(a, 11.0, 6.5, 81)
    for i, (c, r, rot) in enumerate((((-4.0, 0, 0), (5.2, 3.4, 2.2), 0.1), ((3.4, 0.6, 0), (4.4, 3.0, 1.8), 0.5),
                                     ((0, -2.8, 0), (2.6, 2.2, 1.5), 1.4), ((8.2, -1.2, 0), (2.0, 1.8, 1.4), 2.2))):
        boulder(a, c, *r, 81 + i, rotz=rot)
    seal(a)
    fern(a.bm("Leaf"), (-8.6, 2.4, 0), rng, 81, 8)
    for c in ((0.4, 3.6, 0), (-1.6, -4.4, 0), (6.0, 3.4, 0), (-9.0, -2.6, 0), (9.6, 2.0, 0)):
        tuft(a.bm("Grass"), c, rng, 82)
    pebbles(a, 8, 10.0, rng, 83)
    seal(a)


def ivy(a, top, down, rng, seed, depth_axis=V((0, 1, 0)), length=(4, 9), n=1):
    """Ivy strands hanging flush against a wall face: a thin stem plus leaf clumps along a downward path that
    starts at `top` (on the face) and runs over the face plane (normal depth_axis)."""
    for j in range(n):
        L = rng.uniform(*length)
        p = V(top) + V((rng.uniform(-0.6, 0.6), 0, 0))
        pts = [p + V((math.sin(i * 0.9 + seed) * 0.35, 0, -L * i / 5)) for i in range(6)]
        fk.tube(a.bm("LeafDark"), pts, [0.12] * 6, segs=4, relief=0.2, seed=seed + j)
        for i, q in enumerate(pts):
            s = 0.75 * (1 - i / 7)
            fk.blob(a.bm("LeafDark"), q + depth_axis * 0.12, s * 1.2, s * 0.45 if depth_axis.y else s * 1.2, s,
                    sub=1, j=0.35, seed=seed + j * 11 + i)


def ruin_arch(a):
    """Ruined round arch: two block-built pilasters with carved capitals, a voussoir arch, a stepped broken wall on
    the left, a low broken wall on the right, loose blocks and broken cobbles under the opening, ivy."""
    rng = random.Random(91)
    span, ph, pw, dep = 14.0, 13.0, 4.0, 3.6
    for sx in (-1, 1):
        x = sx * (span / 2 + pw / 2)
        geo.stone_wall(a, "DarkStone", (x, 0, 0), pw, ph, dep - 0.6, rz=0.0, course_h=1.6, block_w=(1.6, 2.4), seed=91 + sx,
                       relief=0.14, bevel=0.14)
        a.box("DarkStone", (x, 0, 0.45), (pw + 1.2, dep + 1.0, 0.9), 0.2)  # plinth
        a.box("Stone", (x, 0, ph + 0.35), (pw + 1.0, dep + 0.9, 0.7), 0.18)  # capital: abacus
        a.box("Stone", (x, 0, ph - 0.25), (pw + 0.5, dep + 0.5, 0.6), 0.16)  # echinus band
        for k in range(3):  # carved dentils under the capital
            a.box("Stone", (x - 1.2 + 1.2 * k, dep / 2 + 0.2, ph - 0.85), (0.7, 0.5, 0.6), 0.08)
    geo.arch(a, "DarkStone", (0, 0, ph + 0.7), span, span / 2, dep, 1.9, voussoirs=13)
    seal(a)
    # left wall steps down away from the arch, right wall stays low and broken
    xl = -(span / 2 + pw)
    for k, h in enumerate((10.5, 8.0, 5.6, 3.2, 1.4)):
        geo.stone_wall(a, "DarkStone", (xl - 1.25 - 2.5 * k, 0, 0), 2.5, h, 2.0, course_h=1.6, block_w=(1.2, 1.6),
                       seed=200 + k, relief=0.1, bevel=0.12)
    xr = span / 2 + pw
    for k, h in enumerate((3.8, 2.6, 3.0, 1.2)):
        geo.stone_wall(a, "DarkStone", (xr + 1.25 + 2.5 * k, 0, 0), 2.5, h, 2.0, course_h=1.3, block_w=(1.2, 1.6),
                       seed=300 + k, relief=0.1, bevel=0.12)
    for i in range(7):  # fallen blocks
        x = rng.choice((-1, 1)) * rng.uniform(3, 16)
        s = rng.uniform(0.9, 1.6)
        a.box("DarkStone", (x, rng.choice((-1, 1)) * rng.uniform(2.6, 5.0), s * 0.38), (s * 1.6, s * 1.1, s * 0.9), 0.2,
              rz=rng.uniform(0, PI), rx=rng.uniform(-0.12, 0.12))
    for ix in range(-5, 6):  # broken cobble paving under the opening
        for iy in range(-3, 4):
            if rng.random() < 0.28:
                continue
            x, y = ix * 1.3 + rng.uniform(-.2, .2), iy * 1.3 + rng.uniform(-.2, .2)
            s = rng.uniform(1.0, 1.25)
            a.box("Cobble", (x, y, 0.08 + rng.uniform(-0.05, 0.08)), (s, s * rng.uniform(0.8, 1.0), 0.4), 0.15,
                  rz=rng.uniform(-0.3, 0.3), rx=rng.uniform(-0.06, 0.06))
    # ivy: mats on top of the arch and pilaster capitals, strands hanging flush down the front faces
    R = span / 2 + 1.9
    for deg in (60, 80, 100, 128):
        t = RAD(deg)
        blob_rot(a.bm("LeafDark"), (R * math.cos(t), 0, ph + 0.7 + R * math.sin(t) - 0.1), 1.8, dep * 0.55, 0.7, 0,
                 sub=2, j=0.35, seed=deg, flat=0.6)
    for deg in (62, 76, 92, 104, 118):
        t = RAD(deg)
        x, z = (span / 2 + 0.95) * math.cos(t), ph + 0.7 + (span / 2 + 0.95) * math.sin(t)
        ivy(a, (x, dep / 2 + 0.05, z), None, rng, deg, length=(3, 6.5))
    for sx in (-1, 1):
        ivy(a, (sx * (span / 2 + pw / 2), dep / 2 + 0.25, ph - 1.2), None, rng, 7 + sx, length=(5, 9), n=2)
    seal(a)


def stone_lantern(a):
    """Roadside tiered stone lantern: two-tier base, tapered post, square light box with glowing core, two mossy
    tiered caps with upturned corners and a jewel finial. About 9 tall."""
    a.box("DarkStone", (0, 0, 0.35), (3.6, 3.6, 0.9), 0.22)
    a.box("DarkStone", (0, 0, 1.15), (2.8, 2.8, 0.7), 0.2)
    geo.lathe(a, "DarkStone", (0, 0, 1.5), [(0.95, 0), (0.8, 0.4), (0.62, 2.6), (0.75, 2.9), (0, 2.9)], 8, rz=PI / 8)
    a.box("DarkStone", (0, 0, 4.7), (2.6, 2.6, 0.6), 0.18)
    for sx in (-1, 1):  # light box frame (corner posts and rails)
        for sy in (-1, 1):
            a.box("DarkStone", (sx * 0.9, sy * 0.9, 5.75), (0.45, 0.45, 1.5), 0.08)
    for k in range(4):
        ang = k * PI / 2
        c, s = math.cos(ang), math.sin(ang)
        ex = abs(c) > 0.5  # rail on the +-x face runs along y
        a.box("DarkStone", (0.95 * c, 0.95 * s, 6.45), (0.32 if ex else 2.2, 2.2 if ex else 0.32, 0.28), 0.06)
        a.box("DarkStone", (0.95 * c, 0.95 * s, 5.12), (0.32 if ex else 2.2, 2.2 if ex else 0.32, 0.22), 0.05)
    a.box("Glow", (0, 0, 5.8), (1.4, 1.4, 1.3), 0.25)
    for z0, w, rise in ((6.6, 3.9, 1.25), (8.1, 2.5, 0.85)):  # tiered caps with upturned corners
        geo.lathe(a, "DarkStone", (0, 0, z0), [(w / 2 * 1.414, 0), (w / 2 * 1.414, 0.22), (w * 0.18, rise), (0, rise)], 4, rz=PI / 4)
        for k in range(4):
            ang = PI / 4 + k * PI / 2
            a.box("DarkStone", (w * 0.66 * math.cos(ang), w * 0.66 * math.sin(ang), z0 + 0.25), (0.7, 0.35, 0.3), 0.08,
                  rz=ang, ry=RAD(-25))
        blob_rot(a.bm("LeafDark"), (0.25, -0.2, z0 + rise * 0.42), w * 0.42, w * 0.36, 0.2, 0.5, sub=2, j=0.4,
                 seed=int(z0 * 10), flat=0.8)
        seal(a)
    a.box("DarkStone", (0, 0, 7.95), (1.0, 1.0, 0.4), 0.1)
    geo.lathe(a, "DarkStone", (0, 0, 8.9), [(0, 0), (0.32, 0.1), (0.42, 0.35), (0.2, 0.7), (0, 0.85)], 10)
    blob_rot(a.bm("LeafDark"), (-0.9, 0.7, 0.75), 1.4, 0.9, 0.25, 0.4, sub=1, j=0.4, seed=5, flat=0.8)
    seal(a)


def signpost(a):
    """Wooden signpost: octagonal post with iron bands in a stone cairn, three arrow boards at different heights,
    a capped top and a small rounded milestone beside it. About 11 tall."""
    rng = random.Random(101)
    geo.lathe(a, "Wood", (0, 0, -0.6), [(0.62, 0), (0.6, 8.0), (0.52, 11.2), (0, 11.2)], 8, rz=PI / 8)
    geo.lathe(a, "Timber", (0, 0, 10.5), [(0.85, 0), (0.85, 0.25), (0, 1.0)], 4, rz=PI / 4)
    for z in (1.4, 5.0):
        geo.lathe(a, "Iron", (0, 0, z), [(0.66, 0), (0.66, 0.35), (0.6, 0.35), (0.6, 0)], 8, closed=True, rz=PI / 8)
    for i in range(7):
        t = TAU * i / 7 + rng.uniform(-.2, .2)
        s = rng.uniform(0.55, 0.85)
        blob_rot(a.bm("Rock"), (1.1 * math.cos(t), 1.1 * math.sin(t), 0.15), s * 1.2, s, s * 0.8, t, sub=1, j=0.3, seed=i)
    seal(a)
    for z, ang, L in ((9.2, RAD(20), 5.4), (7.8, RAD(145), 4.8), (6.4, RAD(265), 5.0)):
        pts = [(-0.4, -0.55), (L - 1.0, -0.55), (L, 0.0), (L - 1.0, 0.55), (-0.4, 0.55)]
        geo.prism(a, "Timber", (0, 0, z), pts, 0.3, rz=ang)
        c, s = math.cos(ang), math.sin(ang)
        for d in (0.35, L - 1.5):
            a.box("Iron", (c * d, s * d, z), (0.25, 0.42, 1.3), 0.05, rz=ang)
        a.box("Timber", (c * 0.9 - s * 0.0, s * 0.9, z - 1.05), (0.25, 0.25, 1.4), 0.05, rz=ang, ry=RAD(40))
    top = [(0.95 * math.cos(PI * k / 6), 1.9 + 0.95 * math.sin(PI * k / 6)) for k in range(7)]  # round-topped
    geo.prism(a, "Stone", (2.6, 1.6, -0.3), [(-0.95, 0), (0.95, 0)] + top, 0.75)
    a.box("DarkStone", (2.6, 1.6 + 0.4, 1.55), (1.1, 0.08, 1.2), 0.04)  # carved face
    blob_rot(a.bm("LeafDark"), (2.45, 1.6, 2.5), 0.7, 0.45, 0.18, 0.2, sub=1, j=0.3, seed=3, flat=0.8)
    seal(a)


def crystals(a, size, n, seed):
    """Crystal cluster: faceted hexagonal shards with pointed tips fanning out of a dark rock bowl."""
    rng = random.Random(seed)
    blob_rot(a.bm("Rock"), (0, 0, 0), size * 0.42, size * 0.36, size * 0.16, 0, sub=2, j=0.3, seed=seed, flat=0.8)
    for i in range(n):
        h = size * (1.0 if i == 0 else rng.uniform(0.35, 0.8))
        r = h * rng.uniform(0.13, 0.18)
        t = rng.uniform(0, TAU)
        d = 0 if i == 0 else rng.uniform(0.1, 0.32) * size
        tilt = RAD(5 if i == 0 else rng.uniform(15, 45))
        bm = a.bm("Crystal")
        geo._lathe(bm, [(r * 0.8, -h * 0.15), (r, h * 0.1), (r * 1.06, h * 0.72), (0, h)], 6)
        rot = (Matrix.Rotation(t, 3, 'Z') @ Matrix.Rotation(tilt, 3, 'Y') @ Matrix.Rotation(rng.uniform(0, 1), 3, 'Z'))
        geo._done(bm, 0, (math.cos(t) * d, math.sin(t) * d, size * 0.05), rot)
        a.commit("Crystal")
    for i in range(5):
        t, r = rng.uniform(0, TAU), size * rng.uniform(0.35, 0.55)
        s = size * rng.uniform(0.05, 0.09)
        blob_rot(a.bm("Rock"), (math.cos(t) * r, math.sin(t) * r, 0), s * 1.3, s, s * 0.6, t, sub=1, j=0.3, seed=seed + i)
    seal(a)


def campfire(a):
    """Resting campfire: stone ring, ash bed, log teepee with flame tongues and embers, iron tripod with a hanging
    pot, three log seats, a bedroll and a crate. About 14 across."""
    rng = random.Random(111)
    blob_rot(a.bm("DarkStone"), (0, 0, -0.15), 2.1, 2.1, 0.3, 0, sub=2, j=0.15, seed=1, flat=1.0)
    for i in range(11):
        t = TAU * i / 11 + rng.uniform(-.1, .1)
        s = rng.uniform(0.6, 0.8)
        blob_rot(a.bm("Rock"), (2.35 * math.cos(t), 2.35 * math.sin(t), s * 0.25), s * 1.1, s * 0.9, s * 0.75, t, sub=2,
                 j=0.28, seed=111 + i, flat=0.5)
    for i in range(5):
        t = TAU * i / 5 + 0.3
        base = V((1.6 * math.cos(t), 1.6 * math.sin(t), 0.15))
        fk.tube(a.bm("Bark"), fk.curve(base, V((0.15 * math.cos(t), 0.15 * math.sin(t), 2.5)), 3, V((0, 0, 0.1)), 0.05, i),
                [0.26, 0.25, 0.23, 0.2], segs=6, relief=0.12, seed=i)
    for i in range(3):  # flame tongues
        t = TAU * i / 3
        pts = [V((0.45 * math.cos(t), 0.45 * math.sin(t), 0.4 + 0.9 * k)) + V((math.sin(k * 1.3 + i) * 0.25, math.cos(k + i) * 0.2, 0)) for k in range(5)]
        fk.tube(a.bm("Glow"), pts, [0.75, 0.7, 0.5, 0.3, 0.1], segs=6, relief=0.25, seed=i + 20, twist=0.3)
    for i in range(7):
        t, r = rng.uniform(0, TAU), rng.uniform(0.3, 1.5)
        fk.blob(a.bm("Lava"), V((math.cos(t) * r, math.sin(t) * r, 0.12)), 0.32, 0.3, 0.16, sub=1, j=0.3, seed=i)
    seal(a)
    apex = V((0, 0, 5.2))
    for k in range(3):  # iron tripod and pot
        t = TAU * k / 3 + 0.5
        foot = V((3.1 * math.cos(t), 3.1 * math.sin(t), -0.3))
        d = apex - foot
        q = d.normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
        bm = a.bm("Iron")
        vs = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.13, radius2=0.1, depth=d.length,
                                   matrix=Matrix.Translation((0, 0, d.length / 2)))["verts"]
        bmesh.ops.transform(bm, matrix=Matrix.Translation(foot) @ q, verts=vs)
    seal(a)
    chain(a, "Iron", apex - Z * 0.1, apex - Z * 1.6, 0, 0.45, 0.06)
    geo.lathe(a, "Iron", (0, 0, 2.3), [(0, 0), (0.6, 0.05), (0.9, 0.45), (0.92, 1.0), (0.8, 1.2), (0.86, 1.3), (0.7, 1.3), (0, 1.1)], 12)
    a.box("Iron", (0, 0, 3.65), (1.9, 0.08, 0.08), 0.02)
    for k in range(3):  # log seats with end-grain caps
        t = TAU * k / 3 + PI / 3
        c = V((5.3 * math.cos(t), 5.3 * math.sin(t), 0.62))
        side = V((-math.sin(t), math.cos(t), 0))
        fk.tube(a.bm("Bark"), fk.curve(c - side * 2.4, c + side * 2.4, 4, V((0, 0, 0.05)), 0.1, k), [0.8, 0.82, 0.84, 0.82, 0.8],
                segs=9, relief=0.1, seed=k + 40, cap_end=False)
        for e in (-1, 1):
            p = c + side * (e * 2.42)
            bm = a.bm("Wood")
            geo._lathe(bm, [(0, -0.06), (0.78, -0.06), (0.78, 0.06), (0, 0.06)], 9)
            geo._done(bm, 0, p, side.to_track_quat('Z', 'Y').to_matrix())
            a.commit("Wood")
    seal(a)
    roll = V((-3.4, -3.9, 0.45))  # bedroll and crate
    fk.tube(a.bm("Canvas"), [roll + V((-1.2, 0.5, 0)), roll + V((0, 0, 0.02)), roll + V((1.2, -0.5, 0))], [0.48, 0.5, 0.48], segs=10,
            relief=0.06, seed=3, cap_end=True)
    seal(a)
    a.box("Wood", (3.8, -3.6, 0.8), (1.6, 1.6, 1.6), 0.12, rz=0.4)
    for z in (0.15, 1.45):
        a.box("Timber", (3.8, -3.6, z), (1.75, 1.75, 0.22), 0.06, rz=0.4)


def well_house(a):
    """Forest well-house elevator, about 20 across: cobbled round apron with a kerb and a rune ring, a round
    block-built well (open shaft 8.4 wide, dark lining going down) with carved panels and a coping, four timber posts
    on stone footings carrying tie beams, braces and a slate gable roof, a winch with crank, chain and bucket."""
    rng = random.Random(121)
    geo.lathe(a, "Cobble", (0, 0, -0.4), [(4.3, 0), (9.6, 0), (9.8, 0.65), (4.3, 0.65)], 40, closed=True)
    geo.lathe(a, "Stone", (0, 0, -0.4), [(9.6, 0), (10.4, 0), (10.4, 0.75), (10.15, 0.9), (9.6, 0.9)], 40, closed=True)
    geo.lathe(a, "Rune", (0, 0, 0.2), [(7.7, 0), (8.2, 0), (8.2, 0.1), (7.7, 0.1)], 40, closed=True)
    for k in range(12):
        t = TAU * k / 12
        a.box("Rune", (7.95 * math.cos(t), 7.95 * math.sin(t), 0.26), (0.5, 1.0, 0.1), 0.03, rz=t)
    ro, ri, ch = 5.6, 4.2, 1.1
    for c in range(3):  # well wall: curved courses of bevelled blocks, running bond
        n = 14
        for k in range(n):
            t = TAU * (k + 0.5 * (c % 2)) / n
            a.box("Stone", ((ro + ri) / 2 * math.cos(t), (ro + ri) / 2 * math.sin(t), 0.25 + ch * (c + 0.5)),
                  (ro - ri + rng.uniform(0, 0.15), TAU * (ro + ri) / 2 / n - 0.08, ch - 0.07), 0.14, rz=t)
            if c == 1 and k % 2 == 0:  # carved panel on the outer face
                a.box("DarkStone", ((ro + 0.08) * math.cos(t), (ro + 0.08) * math.sin(t), 0.25 + ch * 1.5),
                      (0.25, 1.5, 0.75), 0.08, rz=t)
    geo.lathe(a, "Stone", (0, 0, 0.25 + 3 * ch), [(ri - 0.2, 0), (ro + 0.35, 0), (ro + 0.35, 0.3), (ro + 0.1, 0.5), (ri - 0.2, 0.5)], 28, closed=True)
    geo.lathe(a, "DarkStone", (0, 0, -6.0), [(ri - 0.05, 0), (ri - 0.05, 6.2), (ri + 0.4, 6.2), (ri + 0.4, 0)], 20, closed=True)
    geo.lathe(a, "DarkStone", (0, 0, -6.2), [(0, 0), (ri + 0.4, 0), (ri + 0.4, 0.3), (0, 0.3)], 20)
    P, eave = 6.7, 12.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.box("Stone", (sx * P, sy * P, 0.55), (2.0, 2.0, 1.1), 0.2)
            a.box("Timber", (sx * P, sy * P, 1.1 + (eave - 1.1) / 2), (0.95, 0.95, eave - 1.1), 0.12)
            for d in ((1, 0), (0, 1)):  # knee braces
                a.box("Timber", (sx * P - d[0] * sx * 1.2, sy * P - d[1] * sy * 1.2, eave - 1.6), (0.4 if d[1] else 2.8, 0.4 if d[0] else 2.8, 0.4),
                      0.05, rz=0, ry=(sx * RAD(40) if d[0] else 0), rx=(-sy * RAD(40) if d[1] else 0))  # low end on the post
    for sy in (-1, 1):
        a.box("Timber", (0, sy * P, eave - 0.45), (2 * P + 1.6, 0.95, 0.9), 0.12)
    for sx in (-1, 1):
        a.box("Timber", (sx * P, 0, eave - 0.45), (0.95, 2 * P + 1.6, 0.9), 0.12)
        a.box("Timber", (sx * P, 0, eave + 2.6), (0.5, 0.5, 5.2), 0.08)  # king post
        for sy in (-1, 1):
            L = math.hypot(P, 5.4)
            a.box("Timber", (sx * P, sy * P / 2, eave + 2.7), (0.5, L + 0.4, 0.5), 0.08, rx=-sy * math.atan2(5.4, P))  # eave end low, ridge end high
    geo.gable_roof(a, "Roof", (0, 0, eave), 2 * P + 1.0, 2 * P + 1.0, 5.6, overhang=1.6, thickness=0.5, rows=9, row_step=0.22)
    # winch on two uprights standing on the coping
    zc = 0.25 + 3 * ch + 0.5
    for sx in (-1, 1):
        a.box("Timber", (sx * 4.9, 0, zc + 2.4), (0.6, 0.9, 4.8), 0.1)
        a.box("Timber", (sx * 4.9, 0, zc + 0.15), (1.3, 1.6, 0.3), 0.08)
    a.cyl("Timber", (-5.3, 0, zc + 4.2), 0.42, 0.42, 10.6, 10, ry=PI / 2)
    a.box("Iron", (5.65, 0, zc + 3.5), (0.2, 0.2, 1.6), 0.04)
    a.box("Iron", (5.9, 0, zc + 2.8), (0.6, 0.2, 0.2), 0.04)
    chain(a, "Iron", (0, 0, zc + 3.75), (0, 0, zc + 0.6), 0, 0.5, 0.07)
    geo.lathe(a, "Wood", (0, 0, zc - 1.0), [(0, 0), (0.75, 0), (0.95, 1.6), (0.85, 1.6), (0.68, 0.15), (0, 0.15)], 12)
    for z in (zc - 0.7, zc + 0.3):
        geo.lathe(a, "Iron", (0, 0, z), [(0.82, 0), (0.95, 0), (0.95, 0.18), (0.82, 0.18)], 12, closed=True)
    a.box("Iron", (0, 0, zc + 0.75), (1.9, 0.08, 0.08), 0.02)
    # hanging lantern under the east tie beam
    chain(a, "Iron", (P, 0, eave - 0.9), (P, 0, eave - 2.2), 0, 0.45, 0.05)
    lantern(a, (P, 0, eave - 2.2))
    seal(a)


PROPS = [("BiomeBoulderA", boulders_a), ("BiomeBoulderB", boulders_b), ("BiomeBoulderC", boulders_c),
         ("BiomeRuinArch", ruin_arch), ("BiomeStoneLantern", stone_lantern), ("BiomeSignpost", signpost),
         ("BiomeCrystalS", lambda a: crystals(a, 3.6, 5, 131)), ("BiomeCrystalM", lambda a: crystals(a, 8.0, 8, 132)),
         ("BiomeCrystalL", lambda a: crystals(a, 16.0, 11, 133)), ("BiomeCampfire", campfire), ("BiomeWellHouse", well_house)]


# ------------------------------------------------------------------ build, report, render
def stage():
    w = bpy.data.worlds.new("Stage")
    w.color = (0.2, 0.21, 0.22)
    bpy.context.scene.world = w
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=160)
    me = bpy.data.meshes.new("Ground")
    bm.to_mesh(me)
    bm.free()
    from common import material
    me.materials.append(material("Ground"))
    g = bpy.data.objects.new("Ground", me)
    bpy.context.scene.collection.objects.link(g)
    return g


def sheet(tag, files):
    import numpy as np
    imgs = [bpy.data.images.load(os.path.join(RENDERS, f)) for f in files]
    w, h = imgs[0].size
    arrs = []
    for im in imgs:
        px = np.empty(w * h * 4, dtype=np.float32)
        im.pixels.foreach_get(px)
        arrs.append(px.reshape(h, w, 4))
    out = bpy.data.images.new("sheet_" + tag, w * len(imgs), h)
    out.pixels.foreach_set(np.concatenate(arrs, axis=1).ravel())
    out.filepath_raw = os.path.join(RENDERS, f"sanct_nature_{tag}_sheet.png")
    out.file_format = 'PNG'
    out.save()
    for im in imgs + [out]:
        bpy.data.images.remove(im)


def shots(tag, objs, ground, views=(("front", 180, 6), ("side", 90, 6), ("45", 135, 24)), size=640):
    """Front, side and 45 degree renders of objs (others hidden), plus a 3-up sheet for review."""
    pts = [o.matrix_world @ V(c) for o in objs for c in o.bound_box]
    mn, mx = V(map(min, zip(*pts))), V(map(max, zip(*pts)))
    c = (mn + mx) / 2
    ext = max(mx.x - mn.x, mx.y - mn.y, mx.z - max(mn.z, 0.0))
    for o in bpy.context.scene.objects:
        if o.type == 'MESH':
            o.hide_render = not (o in objs or o is ground)
    ground.location = (c.x, c.y, 0)
    files = []
    for view, az, el in views:
        f = f"sanct_nature_{tag}_{view}.png"
        render(f, target=(c.x, c.y, max(c.z, ext * 0.3)), distance=ext * 1.32 + 5, elev_deg=el, azim_deg=az, lens=40,
               size=(size, size))
        files.append(f)
    sheet(tag, files)


def report(group, objs, origins):
    fails = check(objs)
    per, hgt = {}, {}
    for o in objs:
        asset = o.name.rsplit("_", 1)[0]
        per[asset] = per.get(asset, 0) + tris(o)
        hgt[asset] = max(hgt.get(asset, 0.0), max(v.co.z for v in o.data.vertices))
    for k in per:
        print(f"ASSET {k}: height={hgt[k]:.1f} tris={per[k]}")
    ref = objs[0]
    pts = [ref.matrix_world @ v.co for v in ref.data.vertices]
    mn = V((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = V((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (mn + mx) / 2
    print(f'LUAU {group} ref="{ref.name}" centre=Vector3.new({c.x:.3f}, {c.z:.3f}, {-c.y:.3f}) origins=', origins)
    return fails


def build(group):
    objs, origins, spans = [], {}, {}
    if group == "trees":
        for i, (name, fn) in enumerate(TREES):
            got = fn()
            for o in got:
                o.location = (200 * i, 0, 0)
            objs += polish(got, organic=True)
            origins[name] = 200 * i
    else:
        for i, (name, fn) in enumerate(PROPS):
            a = Asset(name, (80 * i, 0, 0))
            fn(a)
            got = a.finish()
            objs += polish(got, organic=False)
            origins[name] = 80 * i
    return objs, origins


GROUPS = ("trees", "props")


def main():
    grp = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "all"
    bad = 0
    for g in (GROUPS if grp == "all" else [grp]):
        reset()
        objs, origins = build(g)
        bad += report(g, objs, origins)
        export_glb(objs, f"biome_{g}.glb")
        ground = stage()
        names = list(origins)
        for n in names:
            shots(n.replace("Biome", "").lower(), [o for o in objs if o.name.rsplit("_", 1)[0] == n], ground)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()

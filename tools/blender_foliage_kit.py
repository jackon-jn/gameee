"""FOLIAGE kit for Gameeee (wave 2): dense gnarled trees, undergrowth, biome variants, roadside ruins.
Run: "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python tools/blender_foliage_kit.py
Output: art/export/foliage_trees.glb, foliage_small.glb, renders art/renders/wave2b_tree_*.png and wave2b_trees_lineup.png.
Mesh names are <Asset>_<Part>; Part picks the Roblox material (tools/world/MapBuilder/FoliageKitAssemble.luau):
Bark, Leaf, GoldLeaf (canopies: tagged WindSway), Charred, MossyRock, Stone, Obsidian, Grass, Flower, Glow.
Trunk and canopy are always separate meshes. 1 unit = 1 stud, origin = base centre, trunks sink 1.5 studs."""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

V = Vector
TAU = math.pi * 2
PALETTE.update({
    "Bark": (88, 70, 58), "Leaf": (104, 112, 58), "GoldLeaf": (206, 150, 52), "Charred": (36, 32, 30),
    "MossyRock": (112, 112, 98), "Stone": (150, 142, 128), "Obsidian": (44, 30, 44), "Grass": (168, 150, 78),
    "Flower": (200, 90, 130), "Glow": (120, 230, 200), "Fern": (74, 100, 52), "Violet": (130, 60, 170),
    "Crimson": (170, 30, 60),
})


# ---------------------------------------------------------------- primitives
def tube(bm, pts, radii, segs=8, lobes=0, lobe_amp=0.0, lobe_len=2, relief=0.1, seed=0, twist=0.0, cap_end=True):
    """Lofted tube along pts with noisy bark relief; the first lobe_len rings flare into root buttresses."""
    off = V((seed * 3.7, seed * 1.9, seed * 5.3))
    t0 = (pts[1] - pts[0]).normalized()
    n = t0.cross(V((0, 0, 1)) if abs(t0.z) < 0.9 else V((1, 0, 0))).normalized()
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = (n - t * n.dot(t)).normalized()
        b = t.cross(n)
        fl = max(0.0, 1.0 - i / max(lobe_len, 1)) if lobes else 0.0
        ring = []
        for k in range(segs):
            a = TAU * k / segs + twist * i
            r = radii[i] * (1 + relief * noise.noise(V((math.cos(a) * 1.6, math.sin(a) * 1.6, i * 0.8)) + off))
            if fl > 0:
                r *= 1 + lobe_amp * fl * max(0.0, math.cos(lobes * a)) ** 2
            ring.append(bm.verts.new(p + (n * math.cos(a) + b * math.sin(a)) * r))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % segs], rings[i + 1][(k + 1) % segs], rings[i + 1][k]))
    if cap_end:
        tip = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * radii[-1] * 0.3)
        for k in range(segs):
            bm.faces.new((rings[-1][k], rings[-1][(k + 1) % segs], tip))
    return rings


def curve(p0, p1, n, bend=V((0, 0, 0)), wob=0.0, seed=0):
    """n+1 points p0..p1 bowed by `bend` (peak offset) with noise wobble."""
    off = V((seed * 2.3, seed * 4.1, seed * 1.3))
    out = []
    for i in range(n + 1):
        t = i / n
        p = p0.lerp(p1, t) + bend * math.sin(math.pi * t)
        p += V((noise.noise(V((t * 3, 0, 0)) + off), noise.noise(V((0, t * 3, 5)) + off), 0)) * wob
        out.append(p)
    return out


def blob(bm, c, rx, ry, rz, sub=2, j=0.3, seed=0, flat=0.0):
    """Lumpy ellipsoid (leaf mass or rock); flat squashes the underside for layered canopies."""
    vs = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)["verts"]
    off = V((seed * 7.3, seed * 3.1, seed * 5.7))
    for v in vs:
        p = v.co.copy()
        d = 1 + j * noise.noise(p * 1.4 + off) + j * 0.5 * noise.noise(p * 3.3 + off * 1.7)
        q = p * d
        if flat and q.z < 0:
            q.z *= 1 - flat
        v.co = V((q.x * rx, q.y * ry, q.z * rz)) + c
    return vs


def blade(bm, base, h, w, lean, segs=2, seed=0):
    """Tapering curved strip (grass blade / frond), double-sided via two faces per quad."""
    d = V((math.cos(lean[0]), math.sin(lean[0]), 0)) * lean[1]
    side = V((-math.sin(lean[0]), math.cos(lean[0]), 0)) * w * 0.5
    prev = None
    for i in range(segs + 1):
        t = i / segs
        c = base + V((0, 0, h * t)) + d * t * t * h
        wd = (1 - t) ** 0.8
        row = (bm.verts.new(c - side * wd), bm.verts.new(c + side * wd)) if i < segs else (bm.verts.new(c),)
        if prev is not None and len(row) == 2:
            f = (prev[0], prev[1], row[1], row[0])
            bm.faces.new(f)
            bm.faces.new([bm.verts.new(v.co) for v in f[::-1]])  # own verts: a back face
        elif prev is not None:
            bm.faces.new((prev[0], prev[1], row[0]))
            bm.faces.new([bm.verts.new(v.co) for v in (row[0], prev[1], prev[0])])
        prev = row


# ---------------------------------------------------------------- trees
# Each tree is a real skeleton (buttress roots, twisted trunk, limbs forking 2-3 times into twigs) with many small
# 80-tri leaf clumps on the outer twig tips only, so limbs read through the gaps. fit() scales it to the kit height.
def _turn(d, az, el):
    """Unit direction tilted `el` radians away from d, spun `az` radians around it."""
    p = d.cross(V((0, 0, 1)) if abs(d.z) < 0.9 else V((1, 0, 0))).normalized()
    q = d.cross(p)
    return (d * math.cos(el) + (p * math.cos(az) + q * math.sin(az)) * math.sin(el)).normalized()


def limb(bm, p0, d, L, r0, n, segs, rng, lift=0.0, wob=0.25, taper=0.35, seed=0, twist=0.15):
    """Tapered tube grown from p0 along d in n steps that bend by `lift` (+ curls up, - droops) plus random wobble.
    Starts inside its parent so the joint has no gap. Returns points, directions and radii along it."""
    d = d.normalized()
    pts, dirs = [p0 - d * r0 * 0.9], [d]
    p, dd = p0.copy(), d
    for _ in range(n):
        dd = (dd + V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * wob + V((0, 0, lift))).normalized()
        p = p + dd * (L / n)
        pts.append(p)
        dirs.append(dd)
    radii = [r0 * (1 - (1 - taper) * k / n) for k in range(n + 1)]
    tube(bm, pts, radii, segs=segs, relief=0.12, seed=seed, twist=twist)
    return pts, dirs, radii


def fork(bm, pts, dirs, radii, spec, rng, tips, seed, lvl=0):
    """Forks children off the outer part of a limb, recursively. spec[lvl] = (min kids, max kids, length ratio,
    spread radians, lift, steps, segments). Every child end goes into tips as (point, direction, level)."""
    if lvl >= len(spec):
        return
    k_lo, k_hi, ratio, spread, lift, n, segs = spec[lvl]
    L = sum((pts[i + 1] - pts[i]).length for i in range(1, len(pts) - 1))
    k = rng.randint(k_lo, k_hi)
    az = rng.uniform(0, TAU)
    for j in range(k):
        i = min(len(pts) - 1, max(1, round((0.4 + 0.55 * (j + rng.uniform(0.3, 1.0)) / k) * (len(pts) - 1))))
        d = _turn(dirs[i], az + j * 2.4 + rng.uniform(-0.4, 0.4), spread * rng.uniform(0.75, 1.2))
        cp, cd, cr = limb(bm, pts[i], d, L * ratio * rng.uniform(0.75, 1.1), max(radii[i] * 0.62, 0.14), n, segs, rng,
                          lift=lift, wob=0.22, taper=0.3, seed=seed + j * 7 + lvl)
        tips.append((cp[-1], cd[-1], lvl))
        fork(bm, cp, cd, cr, spec, rng, tips, seed + j * 13 + lvl, lvl + 1)


def roots(bm, n, R, rng, seed):
    """n buttress roots: leave the trunk about 1.6R up, arch over the ground and dive in about 3R from the axis."""
    a0 = rng.uniform(0, TAU)
    for k in range(n):
        a = a0 + TAU * k / n + rng.uniform(-0.3, 0.3)
        o, s = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0)) * rng.uniform(-0.3, 0.3) * R
        reach = R * rng.uniform(2.3, 3.1)
        pts = [o * R * 0.25 + V((0, 0, R * rng.uniform(1.4, 1.9))), o * R * 1.0 + V((0, 0, R * 0.8)) + s * 0.3,
               o * R * 1.7 + V((0, 0, R * 0.32)) + s * 0.7, o * reach + V((0, 0, -0.2)) + s,
               o * (reach + R * 0.5) + V((0, 0, -1.6)) + s]
        tube(bm, pts, [R * 0.6, R * 0.46, R * 0.32, R * 0.18, R * 0.07], segs=6, relief=0.16, seed=seed + k, twist=0.1)


def trunk(bm, top, R, rng, seed, n=6, bend=None, twist=0.3, taper=0.6):
    """Root-flared, twisted, tapered trunk from 1.5 studs below ground up to top; returns points, directions, radii."""
    bend = bend if bend is not None else V((rng.uniform(-2, 2), rng.uniform(-2, 2), 0))
    pts = curve(V((0, 0, -1.5)), top, n, bend, 1.0, seed)
    rad = [R * (1.2 - (1.2 - taper) * (i / n) ** 0.7) for i in range(n + 1)]
    tube(bm, pts, rad, segs=10, lobes=5, lobe_amp=0.5, lobe_len=2, relief=0.14, seed=seed, twist=twist)
    dirs = [(pts[min(i + 1, n)] - pts[max(i - 1, 0)]).normalized() for i in range(n + 1)]
    return pts, dirs, rad


def canopy(bm, tips, rng, size, levels, flat=0.4, squash=(0.6, 0.85), seed=0, per=1):
    """Lumpy 80-tri leaf clumps on every tip whose level is in `levels`: outer tips get `per` smaller clumps
    scattered around the tip, inner tips one bigger clump."""
    for i, (p, d, lvl) in enumerate(tips):
        if lvl in levels:
            outer = lvl == max(levels)
            for j in range(per if outer else 1):
                r = size * rng.uniform(0.65, 1.15) * (1.0 if outer else 1.3)
                c = p + d * r * 0.3 + V((0, 0, r * 0.2))
                if j:
                    c += V((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.4, 0.9))) * size * 1.1
                blob(bm, c, r, r * rng.uniform(0.8, 1.1), r * rng.uniform(*squash), sub=2, j=0.32, seed=seed + i + 1000 * j,
                     flat=flat)


def fit(a, H):
    """Scales the asset uniformly about its base so its top sits at H (the kit's placed heights stay valid)."""
    s = H / max(v.co.z for bm in a.parts.values() for v in bm.verts)
    for bm in a.parts.values():
        for v in bm.verts:
            v.co *= s
    print(f"FIT {a.name}: x{s:.2f}")


def _dir(az, el):
    return V((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el)))


def gnarled_oak(name, seed, H, R, limbs, reach, size, fork_at=0.3, twist=0.5):
    """Wide oak: low fork, heavy near-horizontal twisted limbs that curl up at the ends, leaf clumps on the outer twigs."""
    rng = random.Random(seed)
    a = Asset(name, ORIGIN())
    bt = a.bm("Bark")
    pts, dirs, rad = trunk(bt, V((rng.uniform(-1.5, 1.5), rng.uniform(-1.5, 1.5), H * fork_at)), R, rng, seed, twist=twist)
    roots(bt, 5, R, rng, seed)
    tips = []
    spec = [(2, 3, 0.55, 0.65, 0.07, 4, 5), (2, 2, 0.5, 0.7, 0.1, 3, 4)]
    az0 = rng.uniform(0, TAU)
    for k in range(limbs):
        i = len(pts) - 1 - (k % 2)  # every other limb leaves a ring below the fork
        lp, ld, lr = limb(bt, pts[i], _dir(az0 + TAU * k / limbs + rng.uniform(-0.3, 0.3), rng.uniform(0.12, 0.45)),
                          reach * rng.uniform(0.85, 1.1), rad[i] * 0.68, 6, 7, rng, lift=0.08, wob=0.3, taper=0.4,
                          seed=seed + k, twist=0.4)
        tips.append((lp[-1], ld[-1], -1))
        fork(bt, lp, ld, lr, spec, rng, tips, seed + 31 * k)
    lp, ld, lr = limb(bt, pts[-1], V((0.1, 0, 1)), reach * 0.6, rad[-1] * 0.55, 4, 6, rng, wob=0.25, seed=seed + 99)
    fork(bt, lp, ld, lr, spec, rng, tips, seed + 77)
    canopy(a.bm("Leaf"), tips, rng, size, (0, 1), seed=seed)
    fit(a, H)
    return a.finish(shade_flat=False)


def windswept_pine(name, seed, H=48):
    """Tall trunk leaning to +X (leeward); six tiers of drooping limbs swept leeward carrying flat needle pads;
    the windward -X side keeps only a few short bare stubs."""
    rng = random.Random(seed)
    a = Asset(name, ORIGIN())
    bt, bl = a.bm("Bark"), a.bm("Leaf")
    pts, dirs, rad = trunk(bt, V((H * 0.2, 0, H)), 3.0, rng, seed, n=10, bend=V((H * 0.07, 2.0, 0)), twist=0.15, taper=0.12)
    roots(bt, 4, 3.0, rng, seed)
    tips = []
    spec = [(1, 2, 0.45, 0.7, -0.12, 3, 4)]
    for tier in range(6):
        i = 4 + tier
        for k in range(4 if tier < 4 else 3):
            windward = k == 0 and tier % 2 == 1
            az = math.pi + rng.uniform(-0.5, 0.5) if windward else rng.gauss(0, 0.75)
            L = (15 - tier * 1.9) * rng.uniform(0.8, 1.1) * (0.35 if windward else 1)
            lp, ld, lr = limb(bt, pts[i], _dir(az, rng.uniform(0.05, 0.3)), L, rad[i] * 0.4, 4, 5, rng, lift=-0.14,
                              wob=0.15, taper=0.3, seed=seed + tier * 5 + k)
            if not windward:
                tips.append((lp[-1], ld[-1], 0))
                fork(bt, lp, ld, lr, spec, rng, tips, seed + tier * 11 + k)
    for k in range(3):  # crown tuft
        tips.append((pts[-1] + V((rng.uniform(-1, 1), rng.uniform(-1, 1), -k * 2.5)), V((0, 0, 1)), 0))
    canopy(bl, tips, rng, 3.4, (0,), flat=0.7, squash=(0.3, 0.42), seed=seed)
    fit(a, H)
    return a.finish(shade_flat=False)


def golden_maple(name, seed, H, R, limbs, reach, size):
    """Tall oval crown: trunk to a third of the height, steep limbs around a leader, golden clumps with open gaps."""
    rng = random.Random(seed)
    a = Asset(name, ORIGIN())
    bt = a.bm("Bark")
    pts, dirs, rad = trunk(bt, V((rng.uniform(-1, 1), rng.uniform(-1, 1), H * 0.36)), R, rng, seed, twist=0.25)
    roots(bt, 5, R, rng, seed)
    tips = []
    spec = [(2, 3, 0.55, 0.6, 0.04, 4, 5), (2, 2, 0.5, 0.6, 0.04, 3, 4)]
    az0 = rng.uniform(0, TAU)
    for k in range(limbs + 1):
        leader = k == limbs
        i = len(pts) - 1 - (0 if leader else k % 2)
        d = _dir(az0 + TAU * k / limbs + rng.uniform(-0.3, 0.3), 1.45 if leader else rng.uniform(0.75, 1.1))
        lp, ld, lr = limb(bt, pts[i], d, reach * (1.15 if leader else rng.uniform(0.85, 1.05)), rad[i] * 0.58, 5, 7, rng,
                          lift=0.03, wob=0.2, taper=0.4, seed=seed + k)
        tips.append((lp[-1], ld[-1], -1))
        fork(bt, lp, ld, lr, spec, rng, tips, seed + 31 * k)
    canopy(a.bm("GoldLeaf"), tips, rng, size, (0, 1), squash=(0.75, 0.95), seed=seed, per=2)
    fit(a, H)
    return a.finish(shade_flat=False)


def deadwood(name, seed, H, R):
    """Leafless dead tree: crooked trunk, four crooked limbs and a leader forking three times into fine twigs."""
    rng = random.Random(seed)
    a = Asset(name, ORIGIN())
    bt = a.bm("Bark")
    pts, dirs, rad = trunk(bt, V((rng.uniform(-2, 2), rng.uniform(-2, 2), H * 0.42)), R, rng, seed, n=7, twist=0.6, taper=0.5)
    roots(bt, 5, R, rng, seed)
    spec = [(2, 3, 0.6, 0.55, 0.06, 4, 4), (2, 2, 0.55, 0.6, 0.08, 3, 4), (2, 2, 0.5, 0.6, 0.1, 2, 3)]
    az0 = rng.uniform(0, TAU)
    for k in range(5):
        leader = k == 4
        i = len(pts) - 1 - (0 if leader else k % 3)
        d = _dir(az0 + TAU * k / 4 + rng.uniform(-0.4, 0.4), 1.4 if leader else rng.uniform(0.55, 1.05))
        lp, ld, lr = limb(bt, pts[i], d, H * 0.36 * rng.uniform(0.8, 1.05), rad[i] * 0.6, 5, 6, rng, lift=0.03, wob=0.38,
                          taper=0.35, seed=seed + k, twist=0.5)
        fork(bt, lp, ld, lr, spec, rng, [], seed + 31 * k)
    fit(a, H)
    return a.finish(shade_flat=False)


def charred_trunk(name, seed, H, R):
    """Lightning-split stump: buttress roots, trunk snapped at half height into three jagged shards of different
    heights leaning apart, two burnt limb stubs; no leaves."""
    rng = random.Random(seed)
    a = Asset(name, ORIGIN())
    bt = a.bm("Charred")
    top = V((rng.uniform(-1, 1), rng.uniform(-1, 1), H * 0.5))
    pts, dirs, rad = trunk(bt, top, R, rng, seed, twist=0.4, taper=0.85)
    roots(bt, 6, R, rng, seed)
    az0 = rng.uniform(0, TAU)
    for k, (h, lean) in enumerate(((1.0, 0.1), (0.62, 0.35), (0.4, 0.55))):
        o = V((math.cos(az0 + TAU * k / 3), math.sin(az0 + TAU * k / 3), 0))
        p0 = top + o * R * 0.35 - V((0, 0, 2))
        p1 = top + o * (R * 0.5 + lean * (H - top.z) * h) + V((0, 0, (H - top.z) * h))
        tube(bt, curve(p0, p1, 4, o * 0.8, 0.5, seed + k), [R * 0.62, R * 0.5, R * 0.36, R * 0.18, 0.06], segs=5,
             relief=0.3, seed=seed + k, twist=0.6)
    for k in range(2):
        az = az0 + 1.0 + k * 2.6
        limb(bt, pts[3 + k], V((math.cos(az) * 0.85, math.sin(az) * 0.85, 0.5)), R * rng.uniform(1.3, 1.9),
             rad[3 + k] * 0.4, 2, 5, rng, wob=0.2, taper=0.75, seed=seed + 40 + k)
    fit(a, H)
    return a.finish(shade_flat=False)


# ---------------------------------------------------------------- undergrowth
def fern(name, seed):
    a = Asset(name, ORIGIN())
    bm = a.bm("Fern")
    rng = random.Random(seed)
    for i in range(11):
        blade(bm, V((0, 0, 0)), rng.uniform(4, 6.5), rng.uniform(1.3, 1.9), (TAU * i / 11 + rng.uniform(-.2, .2), rng.uniform(0.7, 1.1)), 3, seed)
    return a.finish(shade_flat=False)


def tall_grass(name, seed):
    a = Asset(name, ORIGIN())
    bm = a.bm("Grass")
    rng = random.Random(seed)
    for i in range(22):
        r = rng.uniform(0, 2.4)
        t = rng.uniform(0, TAU)
        blade(bm, V((math.cos(t) * r, math.sin(t) * r, 0)), rng.uniform(3.5, 7), 0.5, (rng.uniform(0, TAU), rng.uniform(0.2, 0.6)), 2, seed)
    return a.finish(shade_flat=False)


def wildflowers(name, seed):
    a = Asset(name, ORIGIN())
    g, f = a.bm("Grass"), a.bm("Flower")
    rng = random.Random(seed)
    for i in range(9):
        r, t = rng.uniform(0, 2.5), rng.uniform(0, TAU)
        base = V((math.cos(t) * r, math.sin(t) * r, 0))
        h = rng.uniform(2.5, 4.5)
        blade(g, base, h, 0.3, (rng.uniform(0, TAU), 0.15), 2, seed)
        blob(f, base + V((0, 0, h)), 0.55, 0.55, 0.4, sub=1, j=0.2, seed=i)
    return a.finish(shade_flat=False)


def night_bloom(name, seed):
    a = Asset(name, ORIGIN())
    g, f = a.bm("Grass"), a.bm("Crimson")
    f2 = a.bm("Violet")
    rng = random.Random(seed)
    for i in range(7):
        r, t = rng.uniform(0, 2.5), rng.uniform(0, TAU)
        base = V((math.cos(t) * r, math.sin(t) * r, 0))
        h = rng.uniform(3, 6)
        blade(g, base, h, 0.35, (rng.uniform(0, TAU), 0.25), 2, seed)
        bm = f if i % 2 else f2
        blob(bm, base + V((0, 0, h)), 0.9, 0.9, 1.3, sub=1, j=0.25, seed=i)
        blob(bm, base + V((0.5, 0, h + 0.4)), 0.4, 0.4, 0.6, sub=1, j=0.2, seed=i + 5)
    return a.finish(shade_flat=False)


def lantern_flora(name, seed):
    a = Asset(name, ORIGIN())
    g, gl = a.bm("Grass"), a.bm("Glow")
    rng = random.Random(seed)
    for i in range(6):
        r, t = rng.uniform(0, 3), rng.uniform(0, TAU)
        base = V((math.cos(t) * r, math.sin(t) * r, 0))
        h = rng.uniform(3, 7)
        blade(g, base, h, 0.35, (t, 0.5), 2, seed)
        tip = base + V((math.cos(t) * 0.5 * h * 0.25, math.sin(t) * 0.5 * h * 0.25, h))
        blob(gl, tip, 0.9, 0.9, 1.1, sub=2, j=0.12, seed=i)
    return a.finish(shade_flat=False)


def boulders(name, seed, kind="MossyRock", n=3, sharp=False):
    a = Asset(name, ORIGIN())
    bm = a.bm(kind)
    rng = random.Random(seed)
    for i in range(n):
        r = rng.uniform(3, 6) * (1 if i == 0 else 0.6)
        c = V((rng.uniform(-5, 5) if i else 0, rng.uniform(-5, 5) if i else 0, r * 0.2))
        blob(bm, c, r * 1.1, r, r * 0.8, sub=3 if not sharp else 2, j=0.55 if sharp else 0.34, seed=seed + i, flat=0.6)
    if kind == "MossyRock":
        m = a.bm("Fern")
        c0 = V((0, 0, 3.2))
        blob(m, c0, 3.4, 3.0, 1.1, sub=2, j=0.3, seed=seed + 11, flat=0.9)
    return a.finish(shade_flat=sharp)


def fallen_log(name, seed):
    a = Asset(name, ORIGIN())
    bm = a.bm("Bark")
    pts = curve(V((-9, 0, 1.6)), V((9, 1.5, 1.4)), 6, V((0, 0.8, 0.4)), 0.4, seed)
    tube(bm, pts, [2.0, 2.2, 2.2, 2.1, 2.0, 1.8, 1.6], segs=9, relief=0.18, seed=seed, cap_end=True)
    tube(bm, curve(V((-3, 0.5, 2.5)), V((-6, -5, 6)), 3, V((0, 0, 1)), 0.5, seed), [0.8, 0.6, 0.4, 0.15], segs=5, seed=seed)
    m = a.bm("Fern")
    blob(m, V((1, 0, 3.4)), 6, 1.6, 0.6, sub=2, j=0.2, seed=seed, flat=0.9)
    return a.finish(shade_flat=False)


# ---------------------------------------------------------------- roadside ruins
def broken_wall(name, seed):
    a = Asset(name, ORIGIN())
    rng = random.Random(seed)
    x = -12.0
    while x < 12:
        w = rng.uniform(2.2, 3.4)
        h = rng.uniform(2.5, 7) if abs(x) > 3 else rng.uniform(5, 8)
        a.box("Stone", (x + w / 2, 0, h / 2 - 0.4), (w - 0.1, 2.2, h), bevel=0.25, rz=rng.uniform(-0.04, 0.04))
        x += w
    for i in range(3):
        r = rng.uniform(0.9, 1.6)
        a.box("Stone", (rng.uniform(-14, 14), rng.uniform(2, 3.5), r / 2), (r * 1.3, r, r), bevel=0.2, rz=rng.uniform(0, 3))
    a.ico("Fern", (rng.uniform(-6, 6), 0, 6), 1.8, 1, (2, 1, 0.5), 0.3, seed)
    return a.finish()


def vine_pillar(name, seed):
    a = Asset(name, ORIGIN())
    a.cyl("Stone", (0, 0, 0), 2.4, 2.0, 14, segs=10)
    a.box("Stone", (0, 0, 0.6), (5.4, 5.4, 1.2), bevel=0.3)
    a.box("Stone", (0.3, 0, 14.3), (5, 4.6, 1.0), bevel=0.3, rz=0.1)
    pts = [V((math.cos(i * 0.9) * 2.5, math.sin(i * 0.9) * 2.5, i * 1.3)) for i in range(11)]
    tube(a.bm("Fern"), pts, [0.35] * 11, segs=5, relief=0.25, seed=seed)
    for i in range(0, 11, 2):
        blob(a.bm("Fern"), pts[i] + V((0, 0, 0.3)), 1.1, 1.1, 0.5, sub=1, j=0.3, seed=i)
    return a.finish()


def lantern_post(name, seed):
    a = Asset(name, ORIGIN())
    a.cyl("Obsidian", (0, 0, 0), 0.9, 0.5, 11, segs=8)
    a.box("Obsidian", (0, 0, 0.5), (2.2, 2.2, 1.0), bevel=0.2)
    a.box("Obsidian", (0.8, 0, 10.6), (2.6, 0.4, 0.4), bevel=0.1)
    a.box("Glow", (1.9, 0, 9.4), (1.2, 1.2, 1.8), bevel=0.2)
    a.cyl("Obsidian", (1.9, 0, 10.3), 1.0, 0.1, 1.0, segs=4)
    return a.finish()


def viaduct(name, seed):
    """Half-ruined stone-arch viaduct span, 96 studs; deck at Z 38; the centre of the arch ring is missing."""
    a = Asset(name, ORIGIN())
    rng = random.Random(seed)
    for sx in (-40, 40):
        a.box("Stone", (sx, 0, 17), (12, 10, 36), bevel=0.4)
        a.box("Stone", (sx, 0, 0.5), (15, 13, 2), bevel=0.4)
    R, rise, n = 40, 24, 16
    for i in range(n):
        if i in (7, 8):
            continue  # fallen keystones
        t0, t1 = math.pi * i / n, math.pi * (i + 1) / n
        tm = (t0 + t1) / 2
        a.box("Stone", (-math.cos(tm) * R, 0, 20 + math.sin(tm) * rise), (4.4, 8, 4.6), bevel=0.2, ry=-tm + math.pi / 2)
    for i in range(-5, 6):
        if abs(i) in (0, 1):
            continue
        h = 38 + rng.uniform(-0.3, 0.3)
        a.box("Stone", (i * 8 + (4 if i > 0 else -4), 0, h), (8, 9, 1.6), bevel=0.2)
    for i in range(10):
        a.box("Stone", (rng.uniform(-8, 8), rng.uniform(-6, 6), 1.0), (3, 2.4, 2), bevel=0.2, rz=rng.uniform(0, 3))
    a.ico("Fern", (-38, 0, 36), 5, 1, (1.2, 1, 0.35), 0.3, seed)
    return a.finish()


# ---------------------------------------------------------------- build
_slot = [0]


def ORIGIN():
    i = _slot[0]
    _slot[0] += 1
    return ((i % 9) * 70, (i // 9) * 80, 0)


def build_all():
    T, S = [], []
    _slot[0] = 0
    T += gnarled_oak("GnarledOak_A", 3, 38.3, 3.2, 5, 15, 3.4)  # heights = the wave-2 kit's, so placements stay valid
    T += gnarled_oak("GnarledOak_B", 8, 32.5, 3.8, 4, 18, 3.4, fork_at=0.25, twist=0.8)
    T += windswept_pine("WindsweptPine", 5, 48)
    T += golden_maple("GoldenMaple_L", 12, 46.7, 3.0, 5, 17, 3.0)
    T += golden_maple("GoldenMaple_M", 17, 32.7, 2.4, 4, 12, 2.5)
    T += deadwood("Deadwood", 21, 36.3, 2.8)
    T += charred_trunk("CharredTrunk", 26, 21.6, 3.0)
    first_small = _slot[0]
    S += fern("FernBush", 1)
    S += tall_grass("GoldenTallGrass", 2)
    S += wildflowers("WildflowerPatch", 3)
    S += night_bloom("NightBloom", 4)
    S += lantern_flora("SpiritLanternFlora", 5)
    S += boulders("MossyBoulderCluster", 6, "MossyRock", 3)
    S += boulders("BasaltBoulder", 7, "Obsidian", 3, sharp=True)
    S += fallen_log("FallenLog", 8)
    S += broken_wall("BrokenStoneWall", 9)
    S += vine_pillar("VinePillar", 10)
    S += lantern_post("LanternPost", 11)
    S += viaduct("RuinedViaduct", 12)
    return T, S


def stage():
    """Mid-grey sky and a ground plane for the review renders; never exported or checked."""
    w = bpy.data.worlds.new("Stage")
    w.color = (0.21, 0.21, 0.21)
    bpy.context.scene.world = w
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=900)
    me = bpy.data.meshes.new("Ground")
    bm.to_mesh(me)
    bm.free()
    PALETTE["Ground"] = (92, 90, 80)
    me.materials.append(material("Ground"))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("Ground", me))


def eye(fname, objs, az=35):
    """3/4 review render from eye height (6 studs up), framed on the bounds of objs."""
    pts = [o.matrix_world @ V(c) for o in objs for c in o.bound_box]
    mn, mx = V(map(min, zip(*pts))), V(map(max, zip(*pts)))
    c, h = (mn + mx) / 2, mx.z
    dist = max(h * 1.05, (mx - mn).xy.length * 0.95)
    tz = h * 0.47
    render(fname, target=(c.x, c.y, tz), distance=math.hypot(dist, tz - 6), elev_deg=-math.degrees(math.atan2(tz - 6, dist)),
           azim_deg=az, lens=22)


TREE_NAMES = ["GnarledOak_A", "GnarledOak_B", "WindsweptPine", "GoldenMaple_L", "GoldenMaple_M", "Deadwood", "CharredTrunk"]

if __name__ == "__main__":
    reset()
    T, S = build_all()
    fails = check(T + S)
    for o in T + S:
        o.select_set(False)
    export_glb(T, "foliage_trees.glb")
    export_glb(S, "foliage_small.glb")
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in T + S}
    print("TRIS", tris)
    for n in TREE_NAMES:
        parts = {o.name: tris[o.name] for o in T if o.name.startswith(n + "_")}
        print(f"TREE {n}: {parts} total={sum(parts.values())}")
    import json
    cen = {}
    for o in T + S:
        bb = [V(c) for c in o.bound_box]
        mn, mx = V(map(min, zip(*bb))), V(map(max, zip(*bb)))
        cen[o.name] = [round(v, 3) for v in (o.location + (mn + mx) / 2)] + [round(v, 2) for v in (mx - mn)]
    json.dump(cen, open(os.path.join(EXPORT, "foliage_centres.json"), "w"))
    stage()
    for o in S:
        o.hide_render = True
    for n in TREE_NAMES:
        mine = [o for o in T if o.name.startswith(n + "_")]
        for o in T:
            o.hide_render = o not in mine
        eye(f"wave2b_tree_{n}.png", mine)
    for k, n in enumerate(TREE_NAMES):  # lineup: move the (already exported) trees side by side
        for o in T:
            if o.name.startswith(n + "_"):
                o.location = (k * 52, 0, 0)
                o.hide_render = False
    render("wave2b_trees_lineup.png", target=(156, 0, 20), distance=380, elev_deg=-2, azim_deg=0, lens=28, size=(2000, 800))
    sys.exit(1 if fails else 0)

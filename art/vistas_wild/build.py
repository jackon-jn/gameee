"""VISTAS_WILD kit: three far-vista landmarks of the Wilds (Gameeee): Sylvana World Tree, Draconic Volcano crown,
Astral rift. Seen from 2000-3300 studs through haze: bold chunky silhouettes, bright Neon accents. Run:
blender -b --python art/vistas_wild/build.py  ->  art/export/vistas_wild.glb + art/renders/vistas_wild_*.png"""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

rnd = random.Random(21)
I4 = Matrix.Identity(4)
SP = 1500  # spacing of the assets in the file


def D(x): return math.radians(x)
def R(rx=0, ry=0, rz=0):
    return Matrix.Rotation(D(rz), 4, 'Z') @ Matrix.Rotation(D(ry), 4, 'Y') @ Matrix.Rotation(D(rx), 4, 'X')
def lerp(a, b, t): return a + (b - a) * t
def V(x, y, z): return Vector((x, y, z))


def blob(a, sfx, c, r, sc=(1, 1, 1), jit=0.22, sub=2, rz=0.0):
    """Faceted, noise-displaced icosphere (flat shaded at finish), never a smooth sphere."""
    bm = a.bm(sfx)
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    lay = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
    off = V(rnd.uniform(0, 50), rnd.uniform(0, 50), rnd.uniform(0, 50))
    for v in [v for v in bm.verts if v[lay] == 0]:
        v.co *= 1 + jit * noise.noise(v.co * (1.7 / r) + off) + rnd.uniform(-0.05, 0.05) * (jit > 0)
        v.co = V(v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])
    a._transform_new(bm, c, Matrix.Rotation(rz, 4, 'Z'))


def revolve(a, sfx, prof, segs, c=(0, 0, 0), rot=None, jit=0.0, ridge=None):
    """Revolve (r, z) about Z; profile goes up the outside; r=0 points are tips/caps."""
    bm = a.bm(sfx)
    rings = []
    for r, z in prof:
        if r < 1e-4:
            rings.append(bm.verts.new((0, 0, z)))
            continue
        rings.append([bm.verts.new((r * f * math.cos(th), r * f * math.sin(th), z)) for k in range(segs)
                      for th in [2 * math.pi * k / segs]
                      for f in [1 + (ridge(th, z) if ridge else 0) + rnd.uniform(-jit, jit)]])
    for i, j in zip(rings, rings[1:]):
        for k in range(segs):
            k2 = (k + 1) % segs
            if isinstance(i, list) and isinstance(j, list):
                bm.faces.new((i[k], i[k2], j[k2], j[k]))
            elif isinstance(j, list):
                bm.faces.new((i, j[k2], j[k]))
            else:
                bm.faces.new((i[k], i[k2], j))
    a._transform_new(bm, c, rot if rot is not None else I4)


def loop_ring(a, sfx, poly, segs, jr=0.0, zh=None, c=(0, 0, 0)):
    """Closed (r, z) polygon swept round Z; per-angle radius jitter jr and top-height factor range zh (jagged rims)."""
    bm = a.bm(sfx)
    rings = []
    for k in range(segs):
        th = 2 * math.pi * k / segs
        rs = 1 + rnd.uniform(-jr, jr)
        hf = rnd.uniform(*zh) if zh else 1
        rings.append([bm.verts.new((r * rs * math.cos(th), r * rs * math.sin(th), z * hf if z > 0 else z)) for r, z in poly])
    n = len(poly)
    for k in range(segs):
        i, j = rings[k], rings[(k + 1) % segs]
        for m in range(n):
            bm.faces.new((i[m], j[m], j[(m + 1) % n], i[(m + 1) % n]))
    a._transform_new(bm, c, I4)


def tube(a, sfx, pts, segs=8, ridge=None, closed_ends=True):
    """Tube along [(Vector, radius)...] with parallel-transported frames and optional ridge(theta, i)."""
    bm = a.bm(sfx)
    rings, u = [], None
    for i, (p, r) in enumerate(pts):
        t = ((pts[min(i + 1, len(pts) - 1)][0] - pts[max(i - 1, 0)][0])).normalized()
        if u is None:
            u = t.cross(V(0, 0, 1))
            if u.length < 0.1:
                u = t.cross(V(1, 0, 0))
        u = (u - t * u.dot(t)).normalized()
        v = t.cross(u)
        ring = []
        for k in range(segs):
            th = 2 * math.pi * k / segs
            f = 1 + (ridge(th, i) if ridge else 0) + rnd.uniform(-0.04, 0.04)
            ring.append(bm.verts.new(p + (u * math.cos(th) + v * math.sin(th)) * r * f))
        rings.append(ring)
    for i, j in zip(rings, rings[1:]):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((i[k], i[k2], j[k2], j[k]))
    if closed_ends:
        c0, c1 = bm.verts.new(pts[0][0]), bm.verts.new(pts[-1][0])
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((c0, rings[0][k2], rings[0][k]))
            bm.faces.new((rings[-1][k], rings[-1][k2], c1))
    a._transform_new(bm, (0, 0, 0), I4)


def spire(a, sfx, c, L, th, axis, segs=8, twist=0.0):
    """Tall faceted double-pointed crystal of length L and thickness th along `axis`."""
    r = th / 2
    prof = [(0, -.5 * L), (.5 * r, -.33 * L), (r, -.12 * L), (.9 * r, .1 * L), (.55 * r, .3 * L), (0, .5 * L)]
    rot = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized()).to_matrix().to_4x4() @ Matrix.Rotation(twist, 4, 'Z')
    revolve(a, sfx, prof, segs, c, rot, jit=0.08)


# ---------------------------------------------------------------------------------------------------------------
def world_tree(a):
    SPAWN = D(-45)  # Blender (+X, -Y)
    # trunk: diameter 140 at the base -> 74 at z 950, twisting ridges
    tr = lambda z: 70 - 33 * z / 950 if z <= 950 else 37 - 7 * (z - 950) / 230
    zs = [-25] + [i * 25 for i in range(0, 39)] + [950, 1000, 1060, 1120, 1180]
    prof = [(0, -25)] + [(tr(max(z, 0)), z) for z in zs] + [(0, 1190)]
    revolve(a, "Bark", prof, 30, ridge=lambda th, z: 0.11 * math.cos(6 * th - z * 0.0065) + 0.03 * math.cos(2 * th + z * 0.011))
    # roots: 4 huge, flaring to ~200 and sinking below z 0
    for k in range(4):
        al = D(25 + 90 * k + rnd.uniform(-12, 12))
        pts = []
        for i in range(13):
            s = i / 12
            rho = 25 + 185 * s ** 0.9
            ang = al + D(14) * math.sin(s * 5 + k)
            z = 115 * (1 - s) ** 2.2 - 32 * s
            pts.append((V(rho * math.cos(ang), rho * math.sin(ang), z), lerp(54, 15, s ** 0.8)))
        tube(a, "Bark", pts, 12, ridge=lambda th, i: 0.14 * math.cos(3 * th + i * .5))
    # branches: 4, z ~780-950, up and out to ~240
    for k in range(4):
        al = D(45 + 90 * k)
        pts = []
        for i in range(11):
            s = i / 10
            rho = 20 + 245 * s
            ang = al + D(9) * math.sin(s * 6 + k)
            pts.append((V(rho * math.cos(ang), rho * math.sin(ang), 780 + 170 * s + 28 * math.sin(math.pi * s)), lerp(36, 13, s)))
        tube(a, "Bark", pts, 12, ridge=lambda th, i: 0.12 * math.cos(3 * th + i))
    # canopy: clusters of faceted displaced blobs
    cano = []  # (centre, radius, zscale) for fruit placement

    def leaf(c, r, zs=0.8, dark=None, sub=2):
        dk = (c[2] < 1000) if dark is None else dark
        blob(a, "LeafDark" if dk else "Leaf", c, r, (1, 1, zs), 0.24, sub, rnd.uniform(0, 6))
        cano.append((V(*c), r, zs))
    for k in range(4):  # 4 lobes over the branch ends, ~340 across
        al = D(45 + 90 * k)
        cx, cy = 262 * math.cos(al), 262 * math.sin(al)
        leaf((cx, cy, 985), 105, 0.85, False, 3)
        for m in range(5):
            b = al + D(rnd.uniform(0, 360)) if m else al
            o = rnd.uniform(60, 88)
            leaf((cx + o * math.cos(b), cy + o * math.sin(b), 985 + rnd.uniform(-45, 25)), rnd.uniform(70, 85))
    # big central mass, ~520 across, centred near z 1060
    leaf((0, 0, 1060), 150, 0.9, True, 3)
    for m in range(7):
        b = D(m * 360 / 7 + 10)
        leaf((120 * math.cos(b), 120 * math.sin(b), 1060 + rnd.uniform(-35, 30)), 125, sub=3)
    # top crown, ~300 across, up to z 1421
    leaf((0, 0, 1325), 95, 1.0, False)
    for m in range(5):
        b = D(m * 72 + 20)
        leaf((58 * math.cos(b), 58 * math.sin(b), 1265 + rnd.uniform(-10, 25)), 88, 0.95, False)
    leaf((0, 0, 1210), 110, 0.9, True)
    # moss patches on the upper trunk
    for m in range(9):
        al = D(m * 40 + rnd.uniform(-10, 10))
        z = rnd.uniform(690, 900)
        blob(a, "Moss", (tr(z) * 0.92 * math.cos(al), tr(z) * 0.92 * math.sin(al), z), 26, (0.45, 1.2, 1.9), 0.18, 2, al)
    # fruit: 12 NeonMint orbs hang under the canopy edge, mostly toward the spawn
    def bottom(x, y):
        best = None
        for c, r, zs in cano:
            q = ((x - c.x) ** 2 + (y - c.y) ** 2) / (r * r * 0.7)
            if q < 1:
                zb = c.z - zs * r * 0.8 * math.sqrt(1 - q)
                best = zb if best is None else min(best, zb)
        return best
    placed = 0
    while placed < 12:
        ang = SPAWN + rnd.uniform(-0.95, 0.95) if placed < 9 else rnd.uniform(0, 2 * math.pi)
        rho = rnd.uniform(200, 350)
        x, y = rho * math.cos(ang), rho * math.sin(ang)
        zb = bottom(x, y)
        if zb is None or zb < 780:
            continue
        rd = rnd.uniform(12.5, 17.5)
        blob(a, "NeonMint", (x, y, zb - 30 - rd), rd, jit=0.05, sub=2)
        a.cyl("Bark", (x, y, zb - 30 - rd), 2.5, 1.5, rd + 55, 5)
        placed += 1


# ---------------------------------------------------------------------------------------------------------------
def surf(d):
    return 122 * (d / 170) ** 2 if d < 170 else 700 * (1 - d / 900) ** 1.4 - 400


def volcano(a):
    NOTCH = D(225)  # Blender (-X, -Y), toward the spawn
    # rim crown: jagged basalt teeth on d 150-195, notch where the lava spills
    N = 60
    for i in range(N):
        al = 2 * math.pi * (i + rnd.uniform(-0.3, 0.3)) / N
        if abs((al - NOTCH + math.pi) % (2 * math.pi) - math.pi) < D(38):
            continue
        d = rnd.uniform(150, 195)
        rb = rnd.uniform(15, 25)
        zb = surf(d) - 45  # >= 15 below the surface
        zt = 122 + rnd.uniform(25, 70)
        H = zt - zb
        prof = [(0, zb), (rb, zb), (rb * .95, zb + .42 * H), (rb * .7, zb + .65 * H), (rb * .42, zb + .84 * H), (0, zt)]
        revolve(a, "Basalt", prof, 10, (d * math.cos(al), d * math.sin(al), 0), R(rnd.uniform(-8, 8), rnd.uniform(-8, 8), rnd.uniform(0, 45)), jit=0.2)
    # magma pool: lens, top at z 16, radius 62, bottom buried
    revolve(a, "Lava", [(0, -12), (48, -10), (62, 2), (62, 16), (0, 16)], 28, jit=0.0)
    for bx, by, br in [(-18, 12, 9), (20, -14, 11), (6, 26, 7)]:
        blob(a, "Lava", (bx, by, 16 + br * 0.15), br, (1, 1, 0.5), 0.15, 1)
    # 3 lava falls from the notch, d 165 -> 650, width 28 -> 14, 10 thick, top 3 above the surface
    for i, off in enumerate((-25, 0, 25)):
        bm = a.bm("Lava")
        rings = []
        ds = [165 + 12 * s for s in range(41)] + [650]
        for d in ds:
            t = (d - 165) / 485
            sm = min(1, (d - 165) / 160)
            th = NOTCH + D(off) * (0.3 + 0.7 * sm * sm * (3 - 2 * sm)) + D(2.2) * math.sin(d / 55 + i * 2)
            hw = lerp(28, 14, t) / 2 * (1 + 0.1 * math.sin(d / 23 + i))
            T, B = surf(d) + 3, surf(d) - 7
            P, n = V(d * math.cos(th), d * math.sin(th), 0), V(-math.sin(th), math.cos(th), 0)
            sec = [(-hw * .8, T), (hw * .8, T), (hw, T - 3), (hw, B), (-hw, B), (-hw, T - 3)]
            rings.append([bm.verts.new(P + n * x + V(0, 0, z)) for x, z in sec])
        for p, q in zip(rings, rings[1:]):
            for m in range(6):
                bm.faces.new((p[m], p[(m + 1) % 6], q[(m + 1) % 6], q[m]))
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
        a._transform_new(bm, (0, 0, 0), I4)
        for dp in (rnd.uniform(240, 300), rnd.uniform(400, 460)):  # small glowing pools on the way
            th = NOTCH + D(off) * 0.9
            r = rnd.uniform(17, 24)
            blob(a, "Lava", (dp * math.cos(th), dp * math.sin(th), surf(dp) + 4 - 0.4 * r), r, (1, 1, 0.4), 0.14, 2)
    # ash plume: 12 puffs rising z 150 -> 900, radius 60 -> 170, leaning to (+X, +Y), ~300 drift
    n = 14
    for i in range(n):
        t = i / (n - 1)
        R_ = lerp(60, 170, t)
        dr = 300 * t ** 1.2 / math.sqrt(2) + rnd.uniform(-12, 12)
        c = V(dr + rnd.uniform(-20, 20) * t, dr + rnd.uniform(-20, 20) * t, lerp(150, 900, t))
        blob(a, "Ash", c, R_, (1, 1, 0.88), 0.26, 4 if i == n - 1 else 3, rnd.uniform(0, 6))
        if i < 2:  # ember core peeking out toward the spawn
            blob(a, "Lava", c + V(-0.42 * R_, -0.42 * R_, -0.22 * R_), 0.62 * R_, (1, 1, 0.9), 0.2, 2)


# ---------------------------------------------------------------------------------------------------------------
def rift(a):
    FACE = D(135)  # Blender (-X, +Y), toward the spawn
    # Void crater rim (diameter ~170, z -5..20) with jagged teeth, floor, CrystalGlow ring (outer 240, z 0..12)
    loop_ring(a, "Void", [(97, -5), (90, 9), (82, 20), (72, 13), (64, 0), (58, -5)], 96, 0.05, (0.45, 1.0))
    revolve(a, "Void", [(0, -5.2), (62, -5.2), (62, -3), (0, -3)], 28, jit=0.0)
    for i in range(22):
        al = 2 * math.pi * i / 22 + rnd.uniform(-.08, .08)
        zt = rnd.uniform(12, 20)
        revolve(a, "Void", [(0, -5), (9, -5), (7, zt * .6), (3, zt * .9), (0, zt)], 5, (84 * math.cos(al), 84 * math.sin(al), 0), jit=0.2)
    loop_ring(a, "CrystalGlow", [(86, 0), (120, 0), (120, 7), (113, 12), (92, 12), (86, 6)], 96, 0.0)
    # darker Void cracks radiating outward on the ground
    bm = a.bm("Void")
    for k in range(9):
        al = 2 * math.pi * k / 9 + rnd.uniform(-.15, .15)
        rings, rho = [], 98
        while rho < 150:
            al += D(rnd.uniform(-5, 5))
            hw = lerp(4.5, 0.8, (rho - 98) / 52)
            P, n = V(rho * math.cos(al), rho * math.sin(al), 0), V(-math.sin(al), math.cos(al), 0)
            rings.append([bm.verts.new(P + n * x + V(0, 0, z)) for x, z in [(-hw, 1.2), (hw, 1.2), (hw * .8, -3), (-hw * .8, -3)]])
            rho += rnd.uniform(7, 10)
        for p, q in zip(rings, rings[1:]):
            for m in range(4):
                bm.faces.new((p[m], p[(m + 1) % 4], q[(m + 1) % 4], q[m]))
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
    a._transform_new(bm, (0, 0, 0), I4)
    # ground spires on the glow ring, leaning out
    for i in range(26):
        al = 2 * math.pi * i / 26 + rnd.uniform(-.1, .1)
        L, rho = rnd.uniform(36, 80), rnd.uniform(100, 114)
        ax = V(math.cos(al) * 0.35, math.sin(al) * 0.35, 1)
        spire(a, "CrystalGlow" if i % 3 == 0 else "Crystal", V(rho * math.cos(al), rho * math.sin(al), 10 + L * 0.3), L, rnd.uniform(11, 18), ax, 8, rnd.uniform(0, 3))
    # 10 floating shards spiralling up z 120 -> 776
    Ls = [260, 190, 300, 170, 240, 280, 160, 220, 200, 150]
    Ts = [38, 30, 45, 28, 40, 44, 25, 34, 30, 26]
    tilts = [D(x) for x in (22, 30, 18, 34, 25, 20, 32, 27, 16, 24)]
    hv = lambda i: Ls[i] / 2 * math.cos(tilts[i])
    for i in range(10):
        t = i / 9
        zc = lerp(120 + hv(0), 776 - hv(9), t) + (0 if i in (0, 9) else rnd.uniform(-14, 14))
        phi = 2.2 * i
        rho = SPIRAL_R * (1 - 0.38 * t) + 8 * math.sin(i * 2.1)
        # lean: toward the spawn side a little, plus tangent swirl
        dirv = V(math.cos(phi + 1.3), math.sin(phi + 1.3), 0) * 0.8 + V(math.cos(FACE), math.sin(FACE), 0) * 0.3
        ax = V(dirv.x * math.sin(tilts[i]), dirv.y * math.sin(tilts[i]), math.cos(tilts[i]))
        spire(a, "CrystalGlow" if i % 3 == 2 else "Crystal", V(rho * math.cos(phi), rho * math.sin(phi), zc), Ls[i], Ts[i], ax, 8, rnd.uniform(0, 3))
    # small shards and fragments between them
    for i in range(7):
        t = (i + 0.5) / 7
        phi = 2.2 * 9 * t + 1.1
        rho = SPIRAL_R * (1 - .4 * t) * rnd.uniform(0.8, 1.3)
        L = rnd.uniform(45, 85)
        ax = V(rnd.uniform(-.5, .5), rnd.uniform(-.5, .5), 1)
        spire(a, "CrystalGlow" if i % 3 == 1 else "Crystal", V(rho * math.cos(phi), rho * math.sin(phi), lerp(150, 740, t)), L, rnd.uniform(9, 15), ax, 8, rnd.uniform(0, 3))
    for i in range(16):
        t = rnd.random()
        phi = rnd.uniform(0, 2 * math.pi)
        rho = SPIRAL_R * rnd.uniform(0.6, 1.4)
        blob(a, "CrystalGlow" if i % 4 == 0 else "Crystal", (rho * math.cos(phi), rho * math.sin(phi), lerp(110, 760, t)), rnd.uniform(5, 11), (1, 1, 1.5), 0.3, 2 if i % 2 else 1, rnd.uniform(0, 6))


SPIRAL_R = 78
NAMES = ["Vista_WorldTree", "Vista_DraconicVolcano", "Vista_AstralRift"]
ASSETS = [world_tree, volcano, rift]
VIEW = [D(45), D(-45), D(-135)]  # camera azimuth: the side that faces the spawn


def bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    return Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))), Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))


def preview_terrain(origin):
    """Render-only stand-in for the existing terrain cone (never exported)."""
    a = Asset("PreviewTerrain", origin)
    ds = [0] + [10 * i for i in range(1, 17)] + [170] + [170 + 20 * i for i in range(1, 37)] + [900]
    revolve(a, "Rock", [(0, -1.5)] + [(d, surf(d) - 1.5) for d in ds[1:]] + [(0, -401)], 56)
    o = a.finish()[0]
    return o


def main():
    reset()
    allobjs = []
    for i, (name, fn) in enumerate(zip(NAMES, ASSETS)):
        a = Asset(name, (i * SP, 0, 0))
        fn(a)
        for bm in a.parts.values():
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        allobjs += a.finish()
    terrain = preview_terrain((SP, 0, 0))
    bpy.context.view_layer.update()
    check(allobjs)
    for i, name in enumerate(NAMES):
        mine = [o for o in allobjs if o.name.startswith(name + "_")]
        lo, hi = bbox(mine)
        tot = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in mine)
        s = hi - lo
        print(f"ASSET {name}: tris={tot} " + " ".join(f"{o.name.split('_', 2)[2]}={sum(len(p.vertices) - 2 for p in o.data.polygons)}" for o in mine))
        print(f"  bbox Roblox (X,height,Z) = {s.x:.0f} x {s.z:.0f} x {s.y:.0f}; origin Roblox (x,z) = ({i * SP}, 0); local min/max Blender "
              f"x {lo.x - i * SP:.0f}..{hi.x - i * SP:.0f} y {lo.y:.0f}..{hi.y:.0f} z {lo.z:.0f}..{hi.z:.0f}")
        ref = mine[0]
        rl, rh = bbox([ref])
        c = (rl + rh) / 2
        print(f"  ref {ref.name} GLB centre = ({c.x:.1f}, {c.z:.1f}, {-c.y:.1f})")
    export_glb(allobjs, "vistas_wild.glb")
    # renders
    terrain.hide_render = True
    render("vistas_wild_overview.png", target=(SP, 0, 380), distance=6800, elev_deg=12, azim_deg=0, lens=40, size=(2000, 800))
    for i, name in enumerate(NAMES):
        mine = [o for o in allobjs if o.name.startswith(name + "_")]
        for o in allobjs:
            o.hide_render = o not in mine
        terrain.hide_render = name != "Vista_DraconicVolcano"
        lo, hi = bbox(mine)
        dim = max(hi.z - lo.z, (hi.x - lo.x) * 0.8, (hi.y - lo.y) * 0.8)
        render(f"vistas_wild_{name.split('_', 1)[1]}.png", target=(lo + hi) / 2, distance=dim * 1.5 + 80, elev_deg=20,
               azim_deg=math.degrees(VIEW[i]), lens=40, size=(1000, 1000))


main()

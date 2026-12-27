"""Meshes of the environment pass: they replace what the landmark builders make from Parts (asset_manifest.json).
  blender -b --factory-startup --python assets/blender/env_kit.py                      every piece
  blender -b --factory-startup --python assets/blender/env_kit.py -- Env_Rib Env_Butte  only these
Writes assets/exports/<piece>.fbx and asset_manifest.json, and for asset_check.py one .blend a piece in build/env_kit
(not in git). Nothing here uploads anything. As art/README.md: Z up, one mesh per material, <piece>_<material>. Big
pieces are modelled small, under the 25 studs asset_check.py allows; their builder stretches them to `studs`."""
import bpy, bmesh, json, math, os, random, sys
from mathutils import Matrix, Vector, noise

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "art", "lib"))
import common, geo  # noqa: E402

EXPORTS, BUILD = os.path.join(ROOT, "assets", "exports"), os.path.join(ROOT, "build", "env_kit")
MANIFEST = os.path.join(ROOT, "asset_manifest.json")
common.PALETTE.update({  # preview only: Studio's colours stand in tools/world/MapBuilder/EnvKit.luau
    "Trunk": (132, 116, 102), "Needles": (64, 106, 72), "Bone": (176, 172, 148), "Blossom": (232, 170, 214),
    "Clover": (40, 122, 76), "Line": (206, 255, 246), "Rim": (206, 255, 246), "Iron": (46, 44, 54), "Mauve": (150, 128, 158),
    "Thatch": (206, 170, 98), "Straw": (228, 198, 124), "Plaster": (236, 222, 194), "Timber": (98, 68, 46),
    "Footing": (150, 142, 130), "Pane": (255, 206, 128),
})
TAU = 2 * math.pi


def tube(bm, path, radii, segs, flat=1.0, side=None, shape=None):
    """Skins rings across `path`. `side` keeps the ring's first axis still, `flat` squeezes the second one, and
    shape(i, a) scales a ring point's radius."""
    P, rings = [Vector(p) for p in path], []
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        u = Vector(side) if side else Vector((1, 0, 0))
        u = (u - t * u.dot(t)).normalized()
        v = t.cross(u)
        rings.append([p + (u * math.cos(a) + v * math.sin(a) * flat) * radii[i] * (shape(i, a) if shape else 1)
                      for a in (TAU * j / segs for j in range(segs))])
    geo._loft(bm, rings)
    geo._done(bm)


def thin_tree(a):
    """A tall thin swamp tree: root flare, a trunk that bends twice, broken twigs and a slim crown in five tiers."""
    rng = random.Random(11)
    zs = [0, 0.5, 1.3, 4, 8, 12, 16, 20, 24]
    rs = [0.85, 0.6, 0.45, 0.42, 0.38, 0.33, 0.26, 0.17, 0.05]

    def bend(z):
        return Vector((0.32 * math.sin(z * 0.27), 0.26 * math.sin(z * 0.21 + 0.5) - 0.12, z))
    tube(a.bm("Trunk"), [bend(z) for z in zs], rs, 7,
         shape=lambda i, t: 1 + (0.34 * math.cos(4 * t + 1) if i == 0 else 0.12 * math.cos(3 * t + i)))
    for z, turn, long in ((9.6, 0.6, 1.9), (11.4, 3.3, 1.5), (13, 5.0, 1.7)):
        out = Vector((math.cos(turn), math.sin(turn), 0.55)).normalized()
        tube(a.bm("Trunk"), [bend(z), bend(z) + out * long * 0.6, bend(z) + out * long + Vector((0, 0, 0.35))],
             [0.13, 0.09, 0.03], 4)
    for k, (z, r, high) in enumerate(((13.6, 2.05, 2.1), (15.9, 2.4, 2.4), (18.3, 2.0, 2.4), (20.5, 1.55, 2.2),
                                      (22.6, 1.0, 2.2))):
        turn = k * 2.4
        at = bend(z) + Vector((math.cos(turn), math.sin(turn), 0)) * r * 0.22
        spikes = [rng.uniform(0.82, 1.18) for _ in range(9)]

        def tier(j, r=r, spikes=spikes):  # nine fingers, long and short, so the edge is ragged against the sky
            return spikes[j % 9] * (1.1 if j % 2 else 0.8)
        rings = [[at + Vector((q * tier(j) * math.cos(TAU * j / 9 + turn), q * tier(j) * math.sin(TAU * j / 9 + turn),
                               h - (0.32 * r if j % 2 and q > 0.6 * r else 0))) for j in range(9)]
                 for q, h in ((r * 0.3, -0.25 * high), (r, -0.1 * high), (r * 0.78, 0.28 * high), (r * 0.38, 0.72 * high),
                              (0.06, high))]
        geo._loft(a.bm("Needles"), rings)
        geo._done(a.bm("Needles"))


def rib(a, upto, broken):
    """One rib of SwampArt.ribcage in its own plane, from the spine (x small) out and down to the ground; the builder
    stretches it, and turns it round for the other side. `upto`: how much of its arc there is."""
    n, tall, wide = 13, 24.0, 12.5
    path = []
    for i in range(n):
        t = math.radians(8 + 152 * upto * i / (n - 1))
        out = max(math.sin(t), 0.8) if t > math.pi / 2 else math.sin(t)
        path.append((wide * out, 0, tall / 2 * (1 + math.cos(t))))
    thick = [1.25 * (1 - 0.6 * upto * i / (n - 1)) * (1.18 if i == 0 else 1) * (1 + 0.1 * math.sin(i * 1.7))
             for i in range(n)]
    if broken:
        thick[-1] *= 0.35
    tube(a.bm("Bone"), path, thick, 7, flat=0.72, side=(0, 1, 0),
         shape=lambda i, t: 1 + 0.16 * noise.noise(Vector((i * 0.7, 3 * math.cos(t), 3 * math.sin(t)))))


def vertebra(a):
    """One bone of the spine along Y, a ring at each end, a fin that leans back and two side wings."""
    bm = a.bm("Bone")
    prof = [(-4.4, 2.3), (-3.6, 2.75), (-2.4, 1.9), (1.8, 1.7), (4.4, 2.1)]
    tube(bm, [(0, y, 0) for y, _ in prof], [r for _, r in prof], 8,
         shape=lambda i, t: 1 + 0.07 * math.cos(3 * t + i))
    tube(bm, [(0, -2.0, 1.2), (0, -1.2, 4.4), (0, 1.0, 7.4)], [2.5, 1.7, 0.35], 5, flat=0.32,
         side=(0, 1, 0))
    for s in (-1, 1):
        tube(bm, [(s * 1.4, -2.4, 0.2), (s * 3.2, -1.6, 0.9), (s * 4.3, -0.2, 1.0)], [1.0, 0.7, 0.2], 3, flat=0.6,
             side=(0, 1, 0))


def blossom_strand(a):
    """A hanging strand of blossom: bunches that swell and pinch, and get thinner to a soft tip."""
    n, long, rng = 10, 24.0, random.Random(4)
    path, r = [], []
    for i in range(n):
        t = i / (n - 1)
        path.append((0.55 * math.sin(t * 5.2), 0.3 * math.sin(t * 7 + 1), long * (1 - t)))
        r.append(max(0.16, 2.25 * (1 - t) ** 0.8 * (rng.uniform(1.02, 1.2) if i % 3 else 0.66)) if i else 1.3)
    tube(a.bm("Blossom"), path, r, 6, flat=0.5,
         shape=lambda i, t: 1 + 0.2 * math.cos(3 * t + i * 2.3) + 0.12 * math.cos(2 * t + i * 1.3))


def clover_leaf(a):
    """One heart leaflet, stem end at y = 0, tip notch at +y, cupped along its fold, with its lights: `Line`, the midrib
    and two veins a side, and `Rim`, which only the two brightest clovers keep. Lobe radius 1 as in SwampArt.leaflet, times 3."""
    size, axis = 3.0, math.radians(42)
    c = 0.82
    d = (1 + c * math.cos(axis)) / math.sin(axis)
    half = [(0, 0)] + [(c + math.cos(t), d + math.sin(t)) for t in
                       (math.radians(v) for v in (-42, -12, 20, 52, 84, 116))] + [(0, d + 0.57)]
    ring = half + [(-x, y) for x, y in half[-2:0:-1]]  # counter-clockwise from the stem

    def lift(x, y):  # folded up along the midrib, the lobes' edge curls down
        return 0.13 * abs(x) - 0.05 * x * x + 0.03 * (y - 1.4)
    mid = (0, d * 0.72)

    def put(q, up):
        return [Vector(((mid[0] + (x - mid[0]) * q) * size, (mid[1] + (y - mid[1]) * q) * size,
                        lift(x * q, mid[1] + (y - mid[1]) * q) * size + up)) for x, y in ring]
    centre = Vector((0, mid[1] * size, lift(0, mid[1]) * size))
    leaf = a.bm("Clover")
    geo._loft(leaf, [[centre - Vector((0, 0, 0.3))] * len(ring), put(0.6, -0.26), put(1, -0.08), put(1, 0.08),
                     put(0.6, 0.2), [centre + Vector((0, 0, 0.16))] * len(ring)])
    geo._done(leaf)
    rim, line = a.bm("Rim"), a.bm("Line")
    inner, outer = put(0.86, 0.2), put(0.92, 0.17)
    top = [(p + q) / 2 + Vector((0, 0, 0.1)) for p, q in zip(inner, outer)]
    geo._loft(rim, [inner, outer, top], cyc_r=True)
    geo._done(rim)

    def vein(p, q, w):
        p, q = [Vector((x * size, y * size, lift(x, y) * size + 0.2)) for x, y in (p, q)]
        tube(line, [p, (p + q) / 2 + Vector((0, 0, 0.03)), q], [w, w * 0.8, w * 0.35], 3, side=(0, 0, 1))
    vein((0, 0.12), (0, d + 0.3), 0.15)
    for s in (-1, 1):
        vein((0, d * 0.5), (s * 1.05, d * 0.92), 0.09)
        vein((0, d * 0.78), (s * 0.95, d * 1.18), 0.09)


def chain_link(a):
    """An oval link lying flat: 7.5 wide, 13 long, 2 thick, edges cut so the iron catches light."""
    bm, w, long, r = a.bm("Iron"), 7.5, 13.0, 1.0
    bend, straight = w / 2 - r, (long - w) / 2
    rings = []
    for i in range(12):  # twelve corners, so each half circle has six
        t = TAU * (i + 0.5) / 12
        out = Vector((math.cos(t), math.sin(t), 0))
        at = out * bend + Vector((0, math.copysign(straight, math.sin(t)), r))
        rings.append([at + out * x + Vector((0, 0, z)) for x, z in
                      ((r, -0.5), (r, 0.5), (-0.6, r), (-0.6, -r))])
    geo._loft(bm, rings, cyc_r=True)
    geo._done(bm)


def butte(a):
    """A rock mass with a broken double top: beds of rock that step in and out, upright cracks, scree at its foot."""
    bm = a.bm("Mauve")

    def tower(at, r, high, segs, beds, seed, squash):
        rng = random.Random(seed)
        crack = [rng.uniform(0.9, 1.08) * (0.86 if rng.random() < 0.28 else 1) for _ in range(segs)]
        rings, z = [], 0.0
        heights = [rng.uniform(0.75, 1.25) for _ in range(beds)]
        for k, h in enumerate(heights):
            t = k / beds
            grow = 1.34 - 0.62 * t ** 0.5 + rng.uniform(-0.035, 0.035)  # a wide foot, then nearly upright
            h = high * h / sum(heights)
            for q, up in ((grow, 0.0), (grow * 0.965, 0.8)):  # a bed, then the ledge to the next
                ring = []
                for j in range(segs):
                    ang = TAU * j / segs
                    rough = noise.noise(Vector((math.cos(ang) * 1.3, math.sin(ang) * 1.3, seed + (z + up * h) * 0.13)))
                    q2 = r * q * crack[j] * (1 + 0.16 * rough)
                    tilt = 0.9 * noise.noise(Vector((math.cos(ang) * 1.5, math.sin(ang) * 1.5, seed + 7.7))) * t
                    ring.append(Vector((at[0] + q2 * math.cos(ang), at[1] + q2 * math.sin(ang) * squash,
                                        max(0.0, z + up * h + tilt))))
                rings.append(ring)
            z += h
        top = rings[-1]
        mid = sum(top, Vector()) / segs
        rings.append([p.lerp(mid, 0.45) + Vector((0, 0, 0.55 + 0.5 * noise.noise(p))) for p in top])
        geo._loft(bm, rings)
        geo._done(bm)
    tower((2.2, 0.0), 6.1, 21.2, 18, 8, 3, 0.86)
    tower((-4.6, 0.8), 5.0, 16.4, 15, 6, 8, 0.95)
    tower((5.6, 4.2), 3.7, 9.6, 11, 4, 21, 0.9)
    for x, y, r, seed in ((-10.2, -4.4, 2.3, 1), (-6.3, -7.4, 1.5, 2), (1.6, -7.9, 1.9, 3), (9.8, -4.6, 1.6, 4),
                          (11.0, 3.4, 2.4, 5), (-9.2, 6.6, 1.7, 6)):
        rock = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)["verts"]
        for v in rock:
            v.co *= 1 + 0.45 * noise.noise(v.co * 0.8 + Vector((seed * 7.3, 0, 0)))
            v.co.z = max(v.co.z * 0.85, -0.3 * r)
        geo._done(bm, 0, (x, y, 0.3 * r))


def cottage(a):
    """Millbrook's first cottage (Millbrook.luau, COTTAGES[1]): 15 x 13, eaves at 10, door to +y. A sagging thatch in two
    courses with a rolled eave, crooked timbers, shutters, a stone foot and a chimney."""
    w, d, high, rise = 15.0, 13.0, 10.0, 9.5

    def box(suffix, center, size, bevel=0.0, rz=0.0):  # not Asset.box or geo.prism: they move what stands there
        geo._box(a.bm(suffix), center, size, bevel, Matrix.Rotation(rz, 3, "Z"))
    box("Plaster", (0, 0, high / 2), (w, d, high))
    geo._loft(a.bm("Plaster"), [[(x, s * (d / 2 - 0.05), z) for x, z in
                                 ((-w / 2, high - 0.1), (w / 2, high - 0.1), (0, high + rise - 0.8))] for s in (-1, 1)])
    geo._done(a.bm("Plaster"))
    rng = random.Random(5)
    for s in (-1, 1):  # field stones round the foot
        for i in range(5):
            wide = w / 5
            box("Footing", (-w / 2 + wide * (i + 0.5), s * (d / 2 + 0.1), 0.62), (wide * 0.94, 0.7, rng.uniform(1, 1.24)))
        for i in range(4):
            wide = d / 4
            box("Footing", (s * (w / 2 + 0.1), -d / 2 + wide * (i + 0.5), 0.62), (0.7, wide * 0.94, rng.uniform(1, 1.24)))

    def beam(x, z, long, thick, tilt, y, rz):  # on a wall whose outside is +y before rz
        turn = Matrix.Rotation(rz, 3, "Z")
        geo._box(a.bm("Timber"), turn @ Vector((x, y, z)), (thick, 0.45, long), 0.0,
                 turn @ Matrix.Rotation(tilt, 3, "Y"))
    for rz, wide, deep in ((0, w, d), (math.pi, w, d), (math.pi / 2, d, w), (-math.pi / 2, d, w)):
        y = deep / 2 + 0.08
        for s in (-1, 1):
            beam(s * (wide / 2 - 0.3), high / 2 + 0.5, high - 1, 0.75, 0, y, rz)
            beam(s * (wide / 2 - 1.75), high - 1.95, 3.6, 0.5, s * 0.72, y - 0.04, rz)
        beam(0, high - (0.35 if wide == w else 1.1), wide, 0.7, math.pi / 2, y + 0.02, rz)  # lower under the eaves
        if wide == w:  # the gable: a tie, a king post and two struts
            beam(0, high + 3.6, 7.2, 0.5, 0.02, y - 0.05, rz)
            for s in (-1, 1):
                beam(s * 1.7, high + 2.2, 4.0, 0.42, s * 0.75, y - 0.07, rz)

    def opening(x, z, wide, tall, rz, deep, shutters=True):
        turn = Matrix.Rotation(rz, 3, "Z")

        def put(suffix, px, pz, size, out, spin=0.0):
            geo._box(a.bm(suffix), turn @ Vector((x + px, deep / 2 + out, z + pz)), size, 0.0,
                     turn @ Matrix.Rotation(spin, 3, "Z"))
        put("Pane", 0, 0, (wide, 0.2, tall), 0.08)
        put("Timber", 0, tall / 2 + 0.2, (wide + 0.9, 0.55, 0.45), 0.2)
        put("Timber", 0, -tall / 2 - 0.2, (wide + 1.1, 0.95, 0.4), 0.35)
        put("Timber", 0, 0, (0.24, 0.3, tall), 0.18)
        put("Timber", 0, 0.2, (wide, 0.28, 0.24), 0.18)
        for s in (-1, 1):
            put("Timber", s * (wide / 2 + 0.17), 0, (0.36, 0.45, tall), 0.18)
            if shutters:
                put("Timber", s * (wide / 2 + 0.95), 0, (1.15, 0.2, tall + 0.2), 0.42, -s * 0.24)
    opening(4.3, 4.9, 2.3, 2.7, 0, d)
    opening(0, 5.0, 2.6, 2.6, math.pi, d)
    opening(-1.4, 4.9, 2.5, 2.6, math.pi / 2, w)
    opening(1.6, 4.9, 2.5, 2.6, -math.pi / 2, w)

    for i in range(4):  # the door: planks, posts, a lintel, a worn step
        box("Timber", (-2.6 + (i - 1.5) * 1.06, d / 2 + 0.14, 3.75), (1.0, 0.3 + 0.06 * (i % 2), 7.0))
    for s in (-1, 1):
        box("Timber", (-2.6 + s * 2.45, d / 2 + 0.22, 3.8), (0.7, 0.75, 7.6))
    box("Timber", (-2.6, d / 2 + 0.25, 7.85), (6.2, 0.95, 0.8), bevel=0.12)
    box("Footing", (-2.5, d / 2 + 1.05, 0.25), (5.2, 2.0, 0.5), bevel=0.12)

    def thatch(suffix, reach, thick, up, ends, lines, crooked):
        """A coat of straw over the ridge (along y): `reach` how far down the slope, sagging in the middle."""
        half = w / 2 + 1.7
        slope = rise / (w / 2)
        prof = []
        steps = 5
        for i in range(-steps, steps + 1):  # outer skin from one eave to the other
            t = i / steps
            x = half * reach * t
            prof.append((x, high + rise - slope * abs(x) * 0.985 + up + thick * (1 - 0.35 * t * t)
                         - (0.35 if i == 0 else 0)))
        foot = [(half * reach * 1.0, prof[-1][1] - thick * 1.5), (half * reach - 0.95, prof[-1][1] - thick * 1.15)]
        inner = [(0.0, high + rise + up - 0.75)]
        loop = prof + foot + inner + [(-x, z) for x, z in reversed(foot)]
        rings = []
        for k in range(lines):
            v = k / (lines - 1)
            y = (v - 0.5) * (d + ends)
            sag = -0.55 * math.sin(math.pi * v)
            puff = 0.94 if k in (0, lines - 1) else 1
            rings.append([Vector((x * puff + crooked * noise.noise(Vector((x, y * 0.4, 2.2))), y,
                                  z + sag + crooked * noise.noise(Vector((x * 0.6, y * 0.5, 9.1))))) for x, z in loop])
        geo._loft(a.bm(suffix), rings)
        geo._done(a.bm(suffix))
    thatch("Thatch", 1.0, 1.15, 0.0, 3.4, 7, 0.4)
    thatch("Thatch", 0.62, 0.7, 0.75, 3.9, 6, 0.35)
    thatch("Straw", 0.2, 0.55, 1.25, 4.3, 6, 0.3)

    z = 0.0
    for i, high2 in enumerate((8.0, 6.0, 5.0, 3.4)):  # the chimney, outside the back corner, each stage set in
        s = 3.6 - i * 0.42
        box("Footing", (4.4, -d / 2 - 1.15 + i * 0.16, z + high2 / 2), (s, s * 0.8, high2), bevel=0.22, rz=0.02 * (i % 2))
        z += high2 - 0.1
    box("Footing", (4.4, -d / 2 - 0.68, z + 0.2), (3.0, 2.6, 0.6), bevel=0.15)


# name: function, class of asset_check.py, UV tile in modelled studs, crease in degrees, its size in the world, who uses
# it instead of what
PIECES = {
    "Env_ThinTree": (thin_tree, "hero_prop", 2.6, 50, "38 to 88 tall", "SwampTrail: thin trees (posts and a squeezed kit pine)"),
    "Env_Rib": (lambda a: rib(a, 1.0, False), "hero_prop", 4.0, 60, "12 to 23 wide, 30 to 49 tall", "SwampArt.ribcage: 14 whole ribs"),
    "Env_RibBroken": (lambda a: rib(a, 5 / 9, True), "hero_prop", 4.0, 60, "about 20 wide, 25 tall", "SwampArt.ribcage: 2 broken ribs"),
    "Env_Vertebra": (vertebra, "prop", 4.0, 45, "17 long, 4 to 10 wide", "SwampArt.ribcage: 17 bones of the spine with their fins"),
    "Env_BlossomStrand": (blossom_strand, "hero_prop", 5.0, 70, "45 to 70 wide, 220 to 420 long", "WorldTreeBloom: 48 strands"),
    "Env_CloverLeaf": (clover_leaf, "prop", 6.0, 60, "6 to 16 across", "SwampArt.clovers: 40 leaflets"),
    "Env_ChainLink": (chain_link, "prop", 8.0, 35, "7.5 x 13 x 2", "SealCrystal: the links of the four chains"),
    "Env_Butte": (butte, "hero_prop", 5.0, 12, "about 250 wide, 200 tall", "HorizonPillars: each rock mass (17 kit rocks)"),
    "Env_MillbrookCottage": (cottage, "hero_prop", 8.0, 30, "18 x 17 x 23, use as it is", "Millbrook: the MeshSlot MillbrookCottage (docs/spec/MESH_PLACEHOLDERS.md)"),
}


def wrap_uv(me, tile):
    """Box projection of `tile` studs, each face moved into 0..1. Whole tiles do not show; a face that lies across an
    edge of the tile moves by less, which shows as a seam at a crease and nowhere else."""
    bm = bmesh.new()
    bm.from_mesh(me)
    common.uv_box(bm, tile)
    uv = bm.loops.layers.uv.active
    for f in bm.faces:
        for k in (0, 1):
            low, high = min(l[uv].uv[k] for l in f.loops), max(l[uv].uv[k] for l in f.loops)
            wide = max(1.0, high - low)  # only a face bigger than a tile is squeezed
            shift = math.floor(low) if high - math.floor(low) <= 1 else high - 1 if wide == 1 else low
            for l in f.loops:
                l[uv].uv[k] = (l[uv].uv[k] - shift) / wide
    bm.to_mesh(me)
    bm.free()


def build(name):
    make, cls, tile, crease, studs, use = PIECES[name]
    common.reset()
    a = common.Asset(name)
    make(a)
    objs = a.finish(shade_flat=False)
    points = [v.co for o in objs for v in o.data.vertices]
    low = Vector([min(p[i] for p in points) for i in range(3)])
    high = Vector([max(p[i] for p in points) for i in range(3)])
    mid = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))  # the middle of its foot is the origin
    if name in ("Env_ThinTree", "Env_MillbrookCottage"):
        mid = Vector((0, 0, low.z))  # these stand on their trunk and on their walls
    for o in objs:
        o.data.transform(Matrix.Translation(-mid))
    common.triangulate_all(objs)
    for o in objs:
        wrap_uv(o.data, tile)
        o.data.set_sharp_from_angle(angle=math.radians(crease))
    fails = common.check(objs)
    os.makedirs(EXPORTS, exist_ok=True)
    os.makedirs(BUILD, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BUILD, name + ".blend"))
    bpy.ops.object.select_all(action="SELECT")
    path = os.path.join(EXPORTS, name + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Z", axis_up="Y",
                             bake_space_transform=True, apply_scale_options="FBX_SCALE_ALL", mesh_smooth_type="OFF",
                             use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode="STRIP")

    def count(objects):
        return {o.name: len(o.data.polygons) for o in objects}
    made, size = count(objs), high - low
    common.reset()  # read the file back: what Studio will get
    bpy.ops.import_scene.fbx(filepath=path)
    back = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    corners = [o.matrix_world @ v.co for o in back for v in o.data.vertices]
    got = [max(p[i] for p in corners) - min(p[i] for p in corners) for i in range(3)]
    same = count(back) == made and all(abs(g - s) < 0.01 for g, s in zip(got, size))
    print("FBX", name, "reads back the same" if same else f"DIFFERS: {count(back)} {got} against {made} {tuple(size)}")
    if fails or not same:
        sys.exit(1)
    return {"name": name, "file": f"assets/exports/{name}.fbx", "check_class": cls,
            "triangles": sum(made.values()), "meshes": made,
            "size_in_file": [round(size.x, 2), round(size.z, 2), round(size.y, 2)],  # Roblox order: X, Y up, Z
            "studs_in_world": studs, "replaces": use}


def same_in_luau(piece):
    """EnvKit.luau holds each piece's size and triangles again (Studio cannot read the manifest): they must agree."""
    with open(os.path.join(ROOT, "tools", "world", "MapBuilder", "EnvKit.luau"), encoding="utf-8") as f:
        row = f.read().split(piece["name"] + " = {", 1)[-1].split("\n\t},", 1)[0]
    want = ["V3({:g}, {:g}, {:g})".format(*piece["size_in_file"])]
    want += [f"{mesh.rsplit('_', 1)[1]} = {n}" for mesh, n in piece["meshes"].items()]
    lost = [w for w in want if w not in row]
    print("LUAU", piece["name"], f"DIFFERS, put in: {', '.join(lost)}" if lost else "agrees")


picked = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(PIECES)
old = {}
if os.path.exists(MANIFEST):
    with open(MANIFEST, encoding="utf-8") as f:
        old = {p["name"]: p for p in json.load(f)["pieces"]}
old.update({name: build(name) for name in picked})
with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
    json.dump({
        "about": "Meshes of assets/blender/env_kit.py. None is uploaded; until then the builders use Parts.",
        "import": [
            "Studio, Gameeee test copy, Edit mode: Home > Import 3D (or File > Import 3D), choose the .fbx files below",
            "in the import window: World Scale Units = Stud, Import As Model = on, Anchored = on; then Import. This uploads the meshes",
            "run MapBuilder(\"EnvKit\"): materials, colours and collision, then the builders that use the pieces",
            "MapBuilder(\"EnvKit\", \"revert\") goes back to Parts",
        ],
        "pieces": [old[name] for name in PIECES if name in old],
    }, f, indent=1)
    f.write("\n")
for piece in old.values():
    same_in_luau(piece)
print("DONE", len(picked), "pieces,", sum(p["triangles"] for p in old.values()), "triangles in the manifest")

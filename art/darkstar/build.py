"""Builds the Dark Star hammer: a black hole held in a broken star of iron. Plates float round it, crystal shards sweep back.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/darkstar/build.py -- <view> <out.png> [samples] [threads]
Views: front three side back head tail grip small, or game: <out> is then a folder for darkstar.glb and its skin (colour, metal, rough,
normal, glow). Pieces that move are their own meshes. Hand at 0, z up the shaft, striking face at +x, in studs.
The look follows Dark Star Mordekaiser (docs/CREDITS.md)."""
import math, os, random, sys
sys.path[:0] = [os.environ.get("SHAPELY", "")]
sys.dont_write_bytecode = True
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import delaunay_2d_cdt
from shapely.geometry import LineString, Point, Polygon

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
HOLE = V((0, 0, 3.05))  # the middle of the black hole


# ---------------------------------------------------------------- materials (nothing depends on the view, so all can be baked)
class Net:
    """A small helper to write shader nodes."""
    def __init__(self, name):
        self.m = bpy.data.materials.new(name); self.m.use_nodes = True
        self.t = self.m.node_tree; self.b = self.t.nodes["Principled BSDF"]

    def node(self, kind, **kw):
        n = self.t.nodes.new("ShaderNode" + kind)
        for k, v in kw.items():
            setattr(n, k, v)
        return n

    def link(self, a, b):
        self.t.links.new(a, b)

    def mix(self, a, c, fac):
        n = self.node("Mix", data_type="RGBA"); self.link(fac, n.inputs[0])
        for i, v in ((6, a), (7, c)):
            self.link(v, n.inputs[i]) if hasattr(v, "links") else setattr(n.inputs[i], "default_value", (*v, 1))
        return n.outputs[2]

    def span(self, v, a, b, c=0., d=1.):
        n = self.node("MapRange"); self.link(v, n.inputs[0])
        for i, q in enumerate((a, b, c, d)):
            n.inputs[i + 1].default_value = q
        return n.outputs[0]

    def noise(self, scale, detail=4, kind="TexNoise"):
        n = self.node(kind); n.inputs["Scale"].default_value = scale
        if kind == "TexNoise":
            n.inputs["Detail"].default_value = detail
        self.link(self.node("TexCoord").outputs["Object"], n.inputs["Vector"])
        return n

    def worn(self, wide=.022, low=.86):
        """1 where an edge is, 0 on flat ground."""
        bev = self.node("Bevel", samples=6); bev.inputs["Radius"].default_value = wide
        dot = self.node("VectorMath", operation="DOT_PRODUCT")
        self.link(bev.outputs[0], dot.inputs[0]); self.link(self.node("NewGeometry").outputs["Normal"], dot.inputs[1])
        return self.span(dot.outputs["Value"], .985, low), bev.outputs[0]


def metal(name, col, edge, deep, rough=.3, hollow=.2, pits=.035):
    """Metal with worn edges, dark corners and a slightly hammered face."""
    n = Net(name)
    ao = n.node("AmbientOcclusion", samples=8); ao.inputs["Distance"].default_value = hollow
    cloud, fine = n.noise(3.2, 5), n.noise(24)
    worn, normal = n.worn()
    scratch = n.span(fine.outputs[0], .35, .6)
    c = n.mix(tuple(q*.72 for q in col), tuple(min(q*1.25, 1) for q in col), n.span(cloud.outputs[0], .35, .65))
    c = n.mix(deep, c, n.span(ao.outputs["AO"], .35, .92))
    f = n.node("Math", operation="MULTIPLY"); n.link(worn, f.inputs[0]); n.link(n.span(scratch, 0, 1, .55, 1), f.inputs[1])
    n.link(n.mix(c, edge, f.outputs[0]), n.b.inputs["Base Color"]); n.b.inputs["Metallic"].default_value = 1
    n.link(n.span(fine.outputs[0], .3, .7, rough - .06, rough + .08), n.b.inputs["Roughness"])
    bump = n.node("Bump"); bump.inputs["Strength"].default_value = pits; bump.inputs["Distance"].default_value = .03
    n.link(cloud.outputs[0], bump.inputs["Height"]); n.link(normal, bump.inputs["Normal"]); n.link(bump.outputs[0], n.b.inputs["Normal"])
    return n.m


def crystal(name):
    """Violet glass with a night sky in it: deep indigo, a magenta cloud, small stars, bright cut edges."""
    n = Net(name)
    cloud, stars = n.noise(1.9, 6), n.noise(9, kind="TexVoronoi")
    c = n.mix((.045, .012, .2), (.3, .03, .62), n.span(cloud.outputs[0], .38, .55))
    c = n.mix(c, (.95, .16, .72), n.span(cloud.outputs[0], .56, .72))
    dot = n.span(stars.outputs["Distance"], .13, .05)
    c = n.mix(c, (1, .93, 1), dot)
    worn, _ = n.worn(.018, .8)
    c = n.mix(c, (.82, .62, 1), worn)
    n.link(c, n.b.inputs["Base Color"]); n.b.inputs["Roughness"].default_value = .08; n.b.inputs["Metallic"].default_value = .25
    add = n.node("Math", operation="MAXIMUM"); n.link(dot, add.inputs[0]); n.link(n.span(cloud.outputs[0], .5, .75, .12, .6), add.inputs[1])
    n.link(add.outputs[0], n.b.inputs["Emission Strength"]); n.link(c, n.b.inputs["Emission Color"])
    return n.m


def plain(name, col, rough, glow=None, power=0., metallic=0.):
    n = Net(name); b = n.b
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metallic
    if glow:
        b.inputs["Emission Color"].default_value = (*glow, 1); b.inputs["Emission Strength"].default_value = power
    return n.m


IRON = metal("iron", (.04, .032, .075), (.5, .43, .74), (.008, .004, .02), .34)      # star-iron: near black, violet sheen
PANEL = metal("panel", (.085, .062, .16), (.62, .52, .86), (.012, .006, .03), .27)   # the raised faces
HORN = metal("horn", (.17, .15, .27), (.82, .74, .95), (.02, .012, .05), .28)
GOLD = metal("gold", (.92, .5, .13), (1, .86, .5), (.2, .05, .03), .24)
WRAP = metal("wrap", (.07, .03, .12), (.2, .1, .3), (.015, .005, .03), .75); WRAP.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0
STAR = crystal("crystal")
def plasma(name):
    """The hot inside: deep magenta with veins that run to white."""
    n = Net(name); v = n.noise(3.4, kind="TexVoronoi"); v.feature = "DISTANCE_TO_EDGE"; cloud = n.noise(2.6, 5)
    c = n.mix((.3, .0, .3), (.95, .06, .62), n.span(cloud.outputs[0], .35, .62))
    c = n.mix(c, (1, .78, .95), n.span(v.outputs[0], .07, .0))
    n.b.inputs["Base Color"].default_value = (0, 0, 0, 1); n.link(c, n.b.inputs["Emission Color"]); n.b.inputs["Emission Strength"].default_value = 1
    return n.m


CORE = plasma("core")
HOT = plain("hot", (0, 0, 0), 1, (1, .9, .62), 1); FIRE = plain("fire", (0, 0, 0), 1, (1, .52, .1), 1); EMBER = plain("ember", (0, 0, 0), 1, (.95, .2, .3), 1)
VOID = plain("void", (0, 0, 0), .5)

# ---------------------------------------------------------------- building
PIECE = {}  # name of a moving piece -> its objects


def put(piece, bm, mats, sharp=30):
    me = bpy.data.meshes.new(piece)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); me.validate()
    for m in mats if isinstance(mats, (list, tuple)) else [mats]:
        me.materials.append(m)
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    ob = bpy.data.objects.new(piece, me); scene.collection.objects.link(ob); PIECE.setdefault(piece, []).append(ob)
    return ob


def add(piece, verts, faces, mat, sharp=30):
    me = bpy.data.meshes.new("t"); me.from_pydata([tuple(v) for v in verts], [], faces); me.validate()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return put(piece, bm, mat, sharp)


def cutoff(bm, at, normal):
    """Keeps what lies behind the plane, and closes the cut."""
    g = bm.verts[:] + bm.edges[:] + bm.faces[:]
    r = bmesh.ops.bisect_plane(bm, geom=g, plane_co=at, plane_no=normal, clear_outer=True, dist=1e-5)
    e = [x for x in r["geom_cut"] if isinstance(x, bmesh.types.BMEdge)]
    if e:
        bmesh.ops.holes_fill(bm, edges=e, sides=0)


def chunk(piece, points, mats=(IRON, PANEL), planes=(), bevel=.03, inset=.055, sink=-.016, least=.07, chips=0):
    """A block of star-iron: the hull of the points, cut by planes, broken edges, and a raised or sunken field on each large face."""
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for at, normal in planes:
        cutoff(bm, V(at), V(normal))
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(4), verts=bm.verts, edges=bm.edges)
    for _ in range(chips):  # broken corners, not all the same
        v = random.choice(bm.verts[:]); c = sum((q.co for q in bm.verts), V())/len(bm.verts)
        out = (v.co - c).normalized(); cutoff(bm, v.co - out*random.uniform(.05, .11), out + V([random.gauss(0, .3) for _ in range(3)]))
    if len(bm.faces) < 4:
        bm.free(); return
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, profile=.6, affect="EDGES", clamp_overlap=True)
    big = [f for f in bm.faces if f.calc_area() > least and min(e.calc_length() for e in f.edges) > 1.6*inset]  # a thin face would fold
    for f in big:
        r = bmesh.ops.inset_individual(bm, faces=[f], thickness=inset, depth=0); del r
        r = bmesh.ops.inset_individual(bm, faces=[f], thickness=.016, depth=sink); f.material_index = 1 if len(mats) > 1 else 0
    put(piece, bm, mats)


def rings(g):
    for p in getattr(g, "geoms", [g]):
        if isinstance(p, Polygon) and not p.is_empty:
            yield from (list(p.exterior.coords)[:-1], *(list(i.coords)[:-1] for i in p.interiors))


def plate(piece, line, thick, mat, slope=.1, edge=.12, move=lambda x, y, z: (x, y, z), taper=lambda x, z: 1, groove=None, chip=.012, step=.2):
    """A blade-like plate: the outline, thin at its rim and rising to `thick` over `slope`. `groove`: (inner distance, width, material)."""
    P = Polygon(line).buffer(0); rim = P.boundary
    high = lambda x, z: thick*taper(x, z)*(edge + (1 - edge)*min(rim.distance(Point(x, z))/slope, 1))
    for part in getattr(P, "geoms", [P]):
        pts, edges = [], []
        for deep in (0, chip, *(slope*k for k in (.35, .7, 1.))):
            for r in rings(part.buffer(-deep, join_style=2)):
                n = len(pts); pts += [V(p[:2]) for p in r]; edges += [(n + i, n + (i + 1) % len(r)) for i in range(len(r))]
        x0, z0, x1, z1 = part.bounds; safe = part.buffer(-slope*1.3)
        pts += [V((x, z)) for z in np.arange(z0, z1, step) for x in np.arange(x0, x1, step) if safe.contains(Point(x, z))]
        W, _, F, *_ = delaunay_2d_cdt(pts, edges, [], 0, 1e-5)
        F = [f for f in F if part.contains(Point(*(sum((W[i] for i in f), V((0, 0)))/3)))]
        n = len(W); h = [max(high(*w), .004) for w in W]
        vs = [move(w[0], -q, w[1]) for w, q in zip(W, h)] + [move(w[0], q, w[1]) for w, q in zip(W, h)]
        fs = [tuple(f) for f in F] + [tuple(i + n for i in f[::-1]) for f in F]; count = {}
        for f in F:
            for a, b in zip(f, (*f[1:], f[0])):
                count[frozenset((a, b))] = count.get(frozenset((a, b)), 0) + 1
        fs += [(a, b, b + n, a + n) for a, b in (tuple(k) for k, c in count.items() if c == 1)]
        add(piece, vs, fs, mat)


def curve(P, step=.07):
    Q = [tuple(2*a - b for a, b in zip(P[0], P[1])), *P, tuple(2*a - b for a, b in zip(P[-1], P[-2]))]; out = []
    for a, b, c, d in zip(Q, Q[1:], Q[2:], Q[3:]):
        n = max(2, round(math.dist(b, c)/step))
        out += [tuple(.5*(2*q + (r - p)*t + (2*p - 5*q + 4*r - s)*t*t + (3*q - p - 3*r + s)*t**3) for p, q, r, s in zip(a, b, c, d)) for t in (i/n for i in range(n))]
    return out + [P[-1]]


def shape(*parts):
    return [p for part in parts for p in curve(part)[:-1]]


def lathe(piece, P, mat, seg=16, turn=0., sharp=30, squash=1.):
    n = len(P)
    vs = [(r*math.cos(2*math.pi*(j + turn)/seg), r*squash*math.sin(2*math.pi*(j + turn)/seg), z) for r, z in P for j in range(seg)]
    fs = [(i*seg + j, i*seg + (j + 1) % seg, (i + 1)*seg + (j + 1) % seg, (i + 1)*seg + j) for i in range(n - 1) for j in range(seg)]
    return add(piece, vs, fs + [tuple(range(seg)), tuple(range((n - 1)*seg, n*seg))], mat, sharp)


def tube(piece, path, size, mat, around=5, flat=1.):
    P = [V(p) for p in path]; n = len(P); vs = []
    for i, p in enumerate(P):
        way = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized(); out = V((p.x, p.y, 0))
        out = (out - way*out.dot(way)).normalized() if out.length > 1e-4 else way.orthogonal().normalized(); up = way.cross(out)
        r = size(i/(n - 1)) if callable(size) else size
        vs += [p + out*math.cos(2*math.pi*k/around)*r*flat + up*math.sin(2*math.pi*k/around)*r for k in range(around)]
    fs = [(i*around + k, i*around + (k + 1) % around, (i + 1)*around + (k + 1) % around, (i + 1)*around + k) for i in range(n - 1) for k in range(around)]
    add(piece, vs, fs + [tuple(range(around)), tuple(range(len(vs) - around, len(vs)))], mat, 40)


def polar(a, r, y=0.):
    a = math.radians(a); return V((r*math.cos(a), y, r*math.sin(a)))


def shard(piece, angle, start, length, wide, deep, mats, y=0., lean=0., bend=0., **kw):
    """A long cut stone that points away from the hole."""
    way = polar(angle, 1); side = polar(angle + 90, 1); out = V((0, 1, 0)); o = HOLE + way*start + out*y
    P = []
    for q, w in ((0, .42), (.22, 1.), (.55, .74), (1, 0)):
        c = o + way*length*q + out*lean*q + side*bend*q*q
        for s, d in ((1, 0), (.35, 1), (-.45, .9), (-1, 0), (-.4, -1), (.4, -.9)):
            P.append(c + side*s*wide*max(w, .02) + out*d*deep*max(w, .02))
    chunk(piece, P, mats, **kw)


# ---------------------------------------------------------------- the hammer
T = "Staff"
lathe(T, [(.12, -1.95), (.14, -1.2), (.14, -.62)], HORN, 8, .5); lathe(T, [(.14, .6), (.17, 1.95)], HORN, 8, .5)
lathe(T, [(.145, -.64), (.165, -.3), (.165, .3), (.15, .62)], WRAP, 14)
for way in (1, -1):  # crossed straps on the grip
    for k in range(2):
        tube(T, [(.172*math.cos(a), .172*math.sin(a), -.62 + 1.22*q) for q in [i/30 for i in range(31)] for a in [way*2*math.pi*q*2.5 + k*math.pi]], .038, WRAP if way < 0 else IRON, 4, .4)
def band(z, r=.21, h=.06, m=GOLD, seg=8):
    lathe(T, [(.1, z - h), (r*.86, z - h), (r, z - h*.4), (r, z + h*.4), (r*.86, z + h), (.1, z + h)], m, seg, .5)
for z in (-.68, .66):
    band(z)
for z, r in ((-1.62, .18), (1.0, .2), (1.12, .19)):
    band(z, r, .038)
# iron leaves grow up the shaft toward the head
for a in range(4):
    c, s = math.cos(a*math.pi/2 + math.pi/4), math.sin(a*math.pi/2 + math.pi/4)
    plate(T, shape([(0, 1.22), (.12, 1.45), (.16, 1.8), (.28, 2.2)], [(.28, 2.2), (0, 2.1)], [(0, 2.1), (0, 1.22)]), .05, IRON, .05, .3, move=lambda x, y, z, c=c, s=s: ((.12 + x)*c - y*s, (.12 + x)*s + y*c, z))
# the foot: a small caught star between three claws
chunk(T, [(0, 0, -2.66), *((.19*math.cos(k*math.pi/3), .19*math.sin(k*math.pi/3), -2.18) for k in range(6)), (0, 0, -1.92)], (STAR,), bevel=.012, least=9)
for a in range(3):
    c, s = math.cos(a*2*math.pi/3), math.sin(a*2*math.pi/3)
    plate(T, shape([(.05, -1.76), (.27, -1.98), (.31, -2.22), (.16, -2.56)], [(.16, -2.56), (.2, -2.22), (.14, -2.04), (.05, -1.96)], [(.05, -1.96), (.05, -1.76)]), .055, HORN, .04, .2, move=lambda x, y, z, c=c, s=s: (x*c - y*s, x*s + y*c, z))

# the cradle: two moons of horn, one on each side of the hole, open at the top; one horn runs out long behind
def moon(out, inn, a0, a1, tip0, tip1):
    """A crescent from angle a0 to a1 round the hole, with its two points moved out by tip0 and tip1."""
    outer = [tuple((polar(a0 + (a1 - a0)*q, out + (tip0*max(1 - q*4, 0)**2 + tip1*max(q*4 - 3, 0)**2)*1.0)).xz) for q in [i/16 for i in range(17)]]
    inner = [tuple(polar(a0 + (a1 - a0)*q, inn + (out - inn)*(abs(q*2 - 1)**5) + (tip0*max(1 - q*4, 0)**2 + tip1*max(q*4 - 3, 0)**2)).xz) for q in [i/16 for i in range(17)]]
    return shape(outer, [outer[-1], inner[-1]] if math.dist(outer[-1], inner[-1]) > .01 else [outer[-1]]*2, inner[::-1])


for y in (.4, -.4):
    plate(T, moon(1.0, .7, 30, -232, .1, .75), .1, HORN, .1, .15, move=lambda x, z0, z, y=y: (x, z0 + y*(1 - .25*min(abs(z)/1.2, 1)), z + HOLE.z))
    plate(T, moon(.72, .665, 10, -200, 0, 0), .115, GOLD, .02, .7, move=lambda x, z0, z, y=y: (x, z0 + y*(1 - .25*min(abs(z)/1.2, 1)), z + HOLE.z))
chunk(T, [(sx*.26, sy*.5, 2.12) for sx in (1, -1) for sy in (1, -1)] + [(sx*.42, sy*.44, 2.33) for sx in (1, -1) for sy in (1, -1)] + [(sx*.17, sy*.17, 1.78) for sx in (1, -1) for sy in (1, -1)], least=.04)

# the striking side: one great block, broken into three that float round the light
def slab(stations, wide=1., out=0.):
    """Eight-sided sections (x, half height, half depth, corner) as points round the hole."""
    P = []
    for x, z, y, c in stations:
        z, y = z*wide + out, y*wide + out
        P += [HOLE + V((x, sy*a, sz*b)) for sy in (1, -1) for sz in (1, -1) for a, b in ((y, z*c), (y*c, z))]
    return P


def wedge(lo, hi, gap=.05):
    """The part of the block between two rays from the hole."""
    r = []
    for a, s in ((lo, -1), (hi, 1)):
        if a is not None:
            n = polar(a + 90, 1)*s; r.append((HOLE - n*gap, n))
    return r


WEDGE = {"FrontTop": (17, None), "FrontMid": (-16, 17), "FrontLow": (None, -16)}
for name, (lo, hi) in WEDGE.items():
    far = .1 if name == "FrontMid" else 0
    chunk(name, slab([(.8, .62, .46, .55), (1.2, .92, .66, .6), (1.36, .96, .69, .6)]), planes=wedge(lo, hi), chips=1)       # the neck of the block
    chunk(name, slab([(1.33, .99, .71, .6), (1.46, .99, .71, .6)], out=.045), (GOLD,), planes=wedge(lo, hi, .07), bevel=.022, least=9)   # one gold band runs round all three
    chunk(name, slab([(1.44, 1.0, .72, .6), (1.72, 1.14, .84, .62), (2.0 + far, 1.02, .72, .6)]), planes=wedge(lo, hi, .06), chips=0 if far else 2)     # the striking head
# the face carries a four-pointed star of gold with a spark of the core in it
for turn in range(4):
    c, k = math.cos(turn*math.pi/2), math.sin(turn*math.pi/2); long = .5 if turn % 2 else .6
    P = [HOLE + V((2.12 + dx, v*c - u*k, v*k + u*c)) for u, v, dx in ((-.1, .1, -.06), (.1, .1, -.06), (0, long, -.06), (0, .06, .05), (0, long*.55, .012))]
    chunk("FrontMid", P, (GOLD,), bevel=.006, least=9)
chunk("FrontMid", [HOLE + V((2.09, 0, 0)) + V(p)*.13 for p in ((.75, 0, 0), (-.5, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))], (CORE,), bevel=.01, least=9)
# armour scales lie over the sides and point back to the hole
for y in (1, -1):
    for name, a, wide, long in (("FrontTop", 35, .24, .95), ("FrontMid", 0, .27, 1.12), ("FrontLow", -35, .24, .95)):
        way, side = polar(a, 1), polar(a + 90, 1); P = []
        for q, w, d in ((0, 0, .5), (.3, .75, .66), (.72, 1, .82), (1, .45, .88)):
            for w2, d2 in ((w, d - .1), (-w, d - .1), (w*.35, d + .05), (-w*.35, d + .05)):
                P.append(HOLE + way*(.74 + long*q) + side*w2*wide + V((0, y*d2, 0)))
        chunk(name, P, (HORN, PANEL), bevel=.022, inset=.045, least=.05)

# behind and above: shards fan out like petals and a comet's tail, long in the middle
#      piece      angle start long wide deep  what   sideways bend
for row in (("TailLow", 214, .86, 1.15, .23, .15, 0, 0, -.12), ("TailMid", 197, .84, 1.6, .2, .13, 1, .22, -.05), ("TailMid", 180, .84, 2.35, .32, .23, 1, 0, .1),
            ("TailMid", 163, .84, 1.75, .2, .13, 1, -.22, .12), ("TailTop", 146, .86, 1.75, .3, .19, 0, 0, .2), ("TailTop", 124, .88, 1.05, .2, .15, 1, .12, .12),
            ("Crown", 103, .9, 1.35, .27, .19, 0, 0, .16), ("Crown", 80, .9, .85, .2, .15, 1, -.08, .1), ("Crown", 60, .94, .55, .15, .13, 0, 0, .05)):
    name, a, start, long, wide, deep, star, y, bend = row
    if star:
        shard(name, a, start, long, wide, deep, (STAR,), y=y, lean=y*.6, bend=bend, bevel=.012, least=9)
    else:
        shard(name, a, start, long, wide, deep, (IRON, PANEL), y=y, bend=bend)
        o = HOLE + polar(a, start + .2*long)  # a gold clasp round each iron one
        chunk(name, [o + polar(a, dx) + polar(a + 90, sx*wide*w) + V((0, sy*deep*h, 0)) for dx in (-.045, .045) for sx in (1, -1) for sy in (1, -1) for w, h in ((1.08, .4), (.42, 1.1))], (GOLD,), bevel=.012, least=9)

# the hole, its ring of falling fire and the light in the gaps
bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=.42); bmesh.ops.translate(bm, verts=bm.verts, vec=HOLE); put("Hole", bm, VOID, 180)
R = Matrix.Rotation(math.radians(24), 3, "X") @ Matrix.Rotation(math.radians(14), 3, "Z")
def strand(a0, sweep, r0, r1, wide, thick, mat, lift=0.):
    """A flame of the ring: thin where it starts far out, thick near the hole, and gone in a point."""
    n = 22; vs = []
    for i in range(n + 1):
        q = i/n; a = math.radians(a0 + sweep*q); r = r0 + (r1 - r0)*q**.8; w = max(math.sin(math.pi*min(q**.7, 1))**.8, .02)
        for dr, dy in ((wide*w, 0), (0, thick*w), (-wide*w, 0), (0, -thick*w)):
            vs.append(HOLE + R @ V(((r + dr)*math.cos(a), dy + lift, (r + dr)*math.sin(a))))
    add("Disc", vs, [(4*i + k, 4*i + (k + 1) % 4, 4*i + 4 + (k + 1) % 4, 4*i + 4 + k) for i in range(n) for k in range(4)] + [(0, 1, 2, 3), tuple(4*n + k for k in range(4))], mat, 60)
for k in range(3):
    strand(k*120, 200, .47, .455, .035, .035, HOT)
for k in range(7):
    strand(k*51.4 + random.uniform(-9, 9), 125 + random.uniform(-15, 25), .64 + random.uniform(-.02, .05), .49, .042, .028, FIRE)
for k in range(6):
    strand(k*60 + 20 + random.uniform(-9, 9), 95, .74 + random.uniform(-.02, .04), .6, .026, .018, EMBER)
chunk("Core", [HOLE + V((x, y, z)) for x, y, z in [((p - HOLE).x*.9 + .02, (p - HOLE).y*.72, (p - HOLE).z*.8) for p in slab([(.86, .6, .46, .55), (1.3, .92, .68, .6), (1.9, 1.0, .74, .6)])]], (CORE,), bevel=.05, least=9)

bpy.context.view_layer.update()
total = 0
for name, obs in PIECE.items():
    n = sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons); total += n
    box = np.array([v.co for o in obs for v in o.data.vertices])
    print("MESH", name, n, box.min(0).round(2), box.max(0).round(2))
print("TOTAL", total)



def game():
    """The pieces as they are in the game: one mesh each, one skin for all of them. Roblox turns a .glb half round, so they start half round."""
    skinned = []
    for name, obs in PIECE.items():
        for o in obs:
            m = o.modifiers.new("d", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(2.5); m.delimit = {"SHARP", "MATERIAL"}
        dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new(); mats = []
        for o in obs:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(Matrix.Rotation(math.pi, 4, "Z"))
            for m in me.materials:
                if m not in mats:
                    mats.append(m)
            here = [mats.index(m) for m in me.materials]
            me.polygons.foreach_set("material_index", [here[p.material_index] for p in me.polygons]); bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
        for m in mats:
            me.materials.append(m)
        for o in obs:
            bpy.data.objects.remove(o)
        one = bpy.data.objects.new(name, me); scene.collection.objects.link(one); skinned.append(one)
        box = np.array([v.co for v in me.vertices])
        print("GAME", name, len(me.polygons), "middle", ((box.min(0) + box.max(0))/2).round(4), "size", (box.max(0) - box.min(0)).round(3))
        assert len(me.polygons) <= 10000, name
    hidden = [o for o in skinned if o.name == "Hole"]  # the hole is only black
    for o in scene.objects:
        o.select_set(o not in hidden); o.hide_render = o in hidden
    for o in skinned:
        o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = skinned[0]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.0012); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.0012, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in skinned:
        mats = list(o.data.materials); o.data.materials.clear()
        o["mats"] = [m.name for m in mats]
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "darkstar.glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)
    for o in skinned:
        for m in o["mats"]:
            o.data.materials.append(bpy.data.materials[m])
        o.select_set(o not in hidden)
    r, px = scene.render, 4096 if SAMPLES > 24 else 1024
    r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; r.threads_mode = "FIXED"; r.threads = THREADS
    scene.view_settings.view_transform = "Standard"; r.bake.margin = 8
    used = {m for o in skinned if o not in hidden for m in o.data.materials}; lights = (CORE, HOT, FIRE, EMBER)
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("glow", "Emission Strength"), ("normal", None)):
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"; undo = []
        for m in used:
            t = m.node_tree; b = t.nodes["Principled BSDF"]; tex = t.nodes.new("ShaderNodeTexImage"); tex.image = img; t.nodes.active = tex; undo.append((t, tex))
            if not field:
                continue
            e = t.nodes.new("ShaderNodeEmission"); undo.append((t, e)); src = b.inputs["Emission Color" if channel == "colour" and m in lights else field]
            if src.links:
                t.links.new(src.links[0].from_socket, e.inputs[0])
            else:
                v = src.default_value if channel != "glow" or m in lights else 0.
                e.inputs[0].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
            t.links.new(e.outputs[0], t.nodes["Material Output"].inputs[0])
        bpy.ops.object.bake(type="EMIT" if field else "NORMAL")
        img.filepath_raw = os.path.join(OUT, channel + ".png"); img.file_format = "PNG"; img.save(); print("BAKED", channel, flush=True)
        for t, n in undo:
            t.nodes.remove(n)
        for m in used:
            m.node_tree.links.new(m.node_tree.nodes["Principled BSDF"].outputs[0], m.node_tree.nodes["Material Output"].inputs[0])


if VIEW == "game":
    game()
    sys.exit()

# ---------------------------------------------------------------- the picture
VIEWS = {"front": ((0, -12, 1.4), (-.3, 0, 1.2), 8.3, 1000, 1400), "three": ((5, -10, 3.4), (-.2, 0, 1.2), 8.3, 1000, 1400), "side": ((12, -4.5, 2.6), (0, 0, 1.2), 8.3, 520, 1400),
         "back": ((-6, 9, 3), (-.2, 0, 1.2), 8.3, 1000, 1400), "head": ((4.5, -10, 5.2), (-.5, 0, 3.4), 6, 1700, 1300), "tail": ((-7, -9, 5), (-.5, 0, 3.4), 6, 1700, 1300),
         "grip": ((3, -10, .5), (0, 0, -.6), 4.4, 700, 1300), "small": ((4, -11, 3), (-.2, 0, 1.2), 8.3, 220, 310)}
eye, look, size, w, h = VIEWS[VIEW]
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
turn = math.atan2(eye[0], -eye[1])
def area(loc, size, power, col):
    l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = size, power, col
    o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); x, y, z = loc
    o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z); o.rotation_euler = (V((0, 0, 2.2)) - o.location).to_track_quat("-Z", "Y").to_euler()
area((-4, -5, 7), 3, 900, (1, .95, .88)); area((5, -3, 2), 2, 300, (.8, .6, 1)); area((2, 5, 5), 3, 1100, (.55, .65, 1)); area((-5, 1, 0), 3, 260, (1, .6, .8))
for off, p in ((V((.5, 0, 0)), 26), (V((-.6, 0, 0)), 14)):
    l = bpy.data.lights.new("g", "POINT"); l.energy, l.color, l.shadow_soft_size = p, (1, .3, .85), .15
    g = bpy.data.objects.new("g", l); g.location = HOLE + off; scene.collection.objects.link(g)
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; t = world.node_tree
co, sep, ramp = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB")
half = t.nodes.new("ShaderNodeMapRange"); half.inputs[1].default_value = -1
t.links.new(co.outputs["Generated"], sep.inputs[0]); t.links.new(sep.outputs[2], half.inputs[0]); t.links.new(half.outputs[0], ramp.inputs[0]); t.links.new(ramp.outputs[0], t.nodes["Background"].inputs[0])
e = ramp.color_ramp.elements; e[0].color, e[1].color = (.06, .05, .09, 1), (.75, .85, 1, 1); e.new(.46).color = (.16, .13, .16, 1); e.new(.54).color = (.95, .8, .68, 1)
r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
r.threads_mode = "FIXED"; r.threads = THREADS; r.film_transparent = True; scene.view_settings.view_transform = "Standard"
r.resolution_x, r.resolution_y, r.filepath = w, h, OUT
bpy.ops.render.render(write_still=True)

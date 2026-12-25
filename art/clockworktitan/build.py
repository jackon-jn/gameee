"""Builds the Clockwork Titan: a golden machine with a beast's jaw in front, turning gears in its flanks and a rocket behind.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/clockworktitan/build.py -- <view> <out.png> [samples] [threads]
Views: front three side back head tail open grip small, or game: <out> is then a folder for clockworktitan.glb and its skin (colour, metal,
rough, normal, glow). mesh writes only the .glb. partsgame, partsmesh and parts do the same for the pieces of the effects. Pieces that move are their own meshes. Fewer than 9 samples: a quick look without worn edges. Hand at 0, z up the shaft, striking face at +x, rocket at -x, in studs.
The look follows Jayce's hammer (docs/CREDITS.md)."""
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
HUB = V((-.12, 0, 3.0))  # the axle of the great gear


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



def plain(name, col, rough, glow=None, power=0., metallic=0.):
    n = Net(name); b = n.b
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metallic
    if glow:
        b.inputs["Emission Color"].default_value = (*glow, 1); b.inputs["Emission Strength"].default_value = power
    return n.m


def light(name):
    """The hot inside: deep blue with veins that run to white."""
    n = Net(name); v = n.noise(3.1, kind="TexVoronoi"); v.feature = "DISTANCE_TO_EDGE"; cloud = n.noise(2.2, 5)
    c = n.mix((.0, .03, .5), (.02, .2, 1), n.span(cloud.outputs[0], .35, .62))
    c = n.mix(c, (.75, .9, 1), n.span(v.outputs[0], .08, .0))
    n.b.inputs["Base Color"].default_value = (0, 0, 0, 1); n.link(c, n.b.inputs["Emission Color"]); n.b.inputs["Emission Strength"].default_value = 1
    return n.m


GOLD = metal("gold", (.95, .52, .12), (1, .88, .52), (.2, .05, .02), .2)             # polished: the armour and the gears
BRASS = metal("brass", (.52, .24, .06), (.98, .7, .32), (.09, .025, .01), .32)        # darker: shaft, ribs, the rocket
STEEL = metal("steel", (.028, .04, .13), (.3, .44, .85), (.004, .006, .025), .3)      # near black, a blue sheen: the body
PANEL = metal("panel", (.016, .04, .2), (.35, .55, 1), (.003, .006, .04), .2)         # blue enamel in the armour
WRAP = metal("wrap", (.1, .035, .02), (.26, .11, .05), (.02, .006, .004), .7); WRAP.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0
CORE = light("core"); SOOT = plain("soot", (.01, .01, .014), .6)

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


def chunk(piece, points, mats=(STEEL, PANEL), planes=(), bevel=.03, inset=.055, sink=-.016, least=.07, chips=0, flat=4):
    """A block of armour: the hull of the points, cut by planes, broken edges, and a raised or sunken field on each large face."""
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for at, normal in planes:
        cutoff(bm, V(at), V(normal))
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(flat), verts=bm.verts, edges=bm.edges)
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


def plate(piece, line, thick, mat, slope=.1, edge=.12, move=lambda x, y, z: (x, y, z), taper=lambda x, z: 1, groove=None, chip=.012, step=.2, cuts=(.35, .7, 1.)):
    """A blade-like plate: the outline, thin at its rim and rising to `thick` over `slope`. `groove`: (inner distance, width, material)."""
    P = (line if isinstance(line, Polygon) else Polygon(line)).buffer(0); rim = P.boundary
    high = lambda x, z: thick*taper(x, z)*(edge + (1 - edge)*min(rim.distance(Point(x, z))/slope, 1))
    for part in getattr(P, "geoms", [P]):
        pts, edges = [], []
        for deep in (0, chip, *(slope*k for k in cuts)):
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


# ---------------------------------------------------------------- machine parts
def about(p, a, axis):
    """Turns a point by `a` degrees round an axis through the origin."""
    return Matrix.Rotation(math.radians(a), 3, axis) @ V(p)


def barrel(piece, P, mat, seg=20, at=HUB, sharp=30):
    """A lathe that lies along x: P holds (x, radius)."""
    n = len(P); vs = [(x, at.y + r*math.cos(2*math.pi*(j + .5)/seg), at.z + r*math.sin(2*math.pi*(j + .5)/seg)) for x, r in P for j in range(seg)]
    fs = [(i*seg + j, i*seg + (j + 1) % seg, (i + 1)*seg + (j + 1) % seg, (i + 1)*seg + j) for i in range(n - 1) for j in range(seg)]
    add(piece, vs, fs + [tuple(range(seg)), tuple(range((n - 1)*seg, n*seg))], mat, sharp)


def wheel(root, tip, teeth, rim=0., hub=0., spokes=0, turn=0., sweep=26, slim=1.):
    """The outline of a gear: broad teeth with cut corners, and swept spokes when there is a rim."""
    step = 360/teeth; ring = lambda a, r: (r*math.cos(math.radians(a)), r*math.sin(math.radians(a)))
    line = [ring(turn + k*step + a*step*slim, r) for k in range(teeth) for a, r in ((-.31, root), (-.2, tip - .03), (-.15, tip), (.15, tip), (.2, tip - .03), (.31, root))]
    P = Polygon(line).buffer(0)
    if rim:
        P = P.difference(Point(0, 0).buffer(rim, 9))
        for k in range(spokes):
            a = turn + k*360/spokes
            arm = [ring(a + sweep*q*q, hub*.6 + (rim*1.03 - hub*.6)*q) for q in [i/6 for i in range(7)]]
            P = P.union(LineString(arm).buffer(.055 + .02*(rim > .5), cap_style=2))
        P = P.union(Point(0, 0).buffer(hub, 8))
    return P


def flank(at, y=0.):
    """Puts a flat part on the side of the head."""
    return lambda x, d, z: (at.x + x, at.y + y + d, at.z + z)


# ---------------------------------------------------------------- the shaft
T = "Shaft"
lathe(T, [(.13, -2.0), (.14, -1.2), (.14, -.7)], BRASS, 12); lathe(T, [(.14, .6), (.16, 1.4), (.2, 2.2)], BRASS, 12)
lathe(T, [(.145, -.72), (.17, -.3), (.17, .3), (.15, .7)], WRAP, 14)
for way in (1, -1):  # crossed straps on the grip
    for k in range(2):
        tube(T, [(.176*math.cos(a), .176*math.sin(a), -.68 + 1.32*q) for q in [i/30 for i in range(31)] for a in [way*2*math.pi*q*2.5 + k*math.pi]], .036, WRAP if way < 0 else BRASS, 4, .4)
def band(z, r=.23, h=.07, m=GOLD, seg=8):
    lathe(T, [(.1, z - h), (r*.84, z - h), (r, z - h*.4), (r, z + h*.4), (r*.84, z + h), (.1, z + h)], m, seg, .5)
for z in (-.76, .72, -1.95):
    band(z)
for k in range(5):  # cooling ribs under the head
    band(.93 + .1*k, .205 + .006*k, .03, BRASS, 12)
for k in range(4):  # a row of round bolts, as on the picture
    for s in (1, -1):
        z = -1.05 - .2*k; lathe(T, [(.0, 0), (.055, 0), (.075, .02), (.075, .05), (.05, .075), (0, .085)], GOLD, 8)
        me = PIECE[T][-1].data; me.transform(Matrix.Translation((s*.11, 0, z)) @ Matrix.Rotation(s*math.pi/2, 4, "Y"))
# the bulb at the foot: cut like a gem, blue faces in gold
hexa = lambda r, z, n=8, t=.5: [(r*math.cos(2*math.pi*(k + t)/n), r*math.sin(2*math.pi*(k + t)/n), z) for k in range(n)]
chunk(T, hexa(.17, -2.0) + hexa(.31, -2.2) + hexa(.31, -2.34) + hexa(.1, -2.66), (GOLD, PANEL), bevel=.014, inset=.02, least=.008)

# the collar: a gear that lies round the shaft under the head
P = wheel(.34, .5, 10).difference(Point(0, 0).buffer(.14, 12))
plate("Collar", P, .085, GOLD, .04, .55, move=lambda x, d, y: (x, y, 1.62 + d))
lathe(T, [(.12, 1.42), (.27, 1.46), (.27, 1.5), (.2, 1.54)], STEEL, 12); lathe(T, [(.2, 1.71), (.3, 1.75), (.3, 1.8), (.42, 2.0), (.3, 2.2)], STEEL, 8, .5)
band(1.78, .33, .035)

# ---------------------------------------------------------------- the body of the machine
def block(piece, stations, mats=(STEEL, PANEL), z0=HUB.z, **kw):
    """Eight-sided sections along x: (x, half height, half width, how much of the corner stays, lift)."""
    P = []
    for x, h, w, c, *up in stations:
        for sy in (1, -1):
            for sz in (1, -1):
                P += [(x, sy*w, z0 + sum(up) + sz*h*c), (x, sy*w*c, z0 + sum(up) + sz*h)]
    chunk(piece, P, mats, **kw)


block(T, [(-1.02, .52, .36, .6), (-.72, .8, .43, .6), (.5, .8, .43, .6), (.78, .62, .4, .6)], bevel=.035)
for x in (-.98, .66):  # gold straps hold it
    block(T, [(x - .07, .66, .475, .6), (x + .07, .66 if x < 0 else .78, .475, .6)], (GOLD,), bevel=.022, least=9)
chunk(T, [(sx*.3, sy*.3, 1.98) for sx in (1, -1) for sy in (1, -1)] + [(sx*.62 - .1, sy*.4, 2.34) for sx in (1, -1) for sy in (1, -1)], (GOLD, PANEL), bevel=.02, least=.03)

# the gears on both flanks: a great wheel and the pinion it drives, one behind the light
PIN = HUB + 1.215*V((math.cos(math.radians(128)), 0, math.sin(math.radians(128))))
for s in (1, -1):
    plate("Gear", wheel(.74, .92, 16, .56, .23, 5), .085, GOLD, .05, .5, move=flank(HUB, s*.62), step=.8, chip=.02, cuts=(1.,))
    plate("Pinion", wheel(.3, .47, 8, turn=11.7), .085, GOLD, .05, .5, move=flank(PIN, s*.62), step=.8, chip=.02, cuts=(1.,))
    for piece, at, r in (("Gear", HUB, .17), ("Pinion", PIN, .15)):  # a cut boss on the axle
        chunk(piece, [(at.x + a, s*(.68 if k == 0 else .8), at.z + b) for k, q in ((0, 1.25), (1, .75)) for a, b, _ in hexa(r*q, 0, 6, 0)], (BRASS,), bevel=.018, least=9)
    plate("Core", Point(0, 0).buffer(.55, 16), .03, CORE, .02, .9, move=flank(HUB, s*.47), step=.5, cuts=(1.,))
plate("Pinion", Point(0, 0).buffer(.13, 8), .62, BRASS, .01, .9, move=flank(PIN), step=.5)

# ---------------------------------------------------------------- the jaw: it bites shut round the striking block
block("Anvil", [(.74, .6, .4, .6), (1.05, .72, .5, .6), (1.5, .72, .52, .62), (1.72, .58, .42, .6)], bevel=.035)
block("Anvil", [(1.12, .755, .55, .6), (1.26, .755, .55, .6)], (GOLD,), bevel=.022, least=9)
for k in range(8):  # the face: eight teeth round a cut stud
    a = math.radians(k*45); c, z = math.cos(a), math.sin(a)
    chunk("Anvil", [(x, .42*(c*r - z*w)*.95, HUB.z + .5*(z*r + c*w)) for x, r0, r1, q in ((1.68, .5, .98, .15), (1.8, .56, .88, .1)) for r, w in ((r0, q), (r0, -q), (r1, q*1.5), (r1, -q*1.5))], (GOLD,), bevel=.012, least=9)
chunk("Anvil", [(1.68 + d, y*.17*q, HUB.z + z*.2*q) for d, q in ((0, 1), (.16, .55)) for y, z, _ in hexa(1, 0, 8)], (GOLD, PANEL), bevel=.014, inset=.02, least=.01)


def fang(piece, root, tip, wide, deep, mats=(GOLD, BRASS), bow=.0, **kw):
    """A hooked tooth: two cut blocks, broad at the root, bent forward, ending in a point."""
    root, tip = V(root), V(tip); way = tip - root; side = V((0, 1, 0)); out = side.cross(way).normalized()
    mid = root + way*.45 + out*bow
    sec = lambda c, k, d: [c + side*sy*wide*k + out*so*deep*d for sy, so in ((1, -.6), (-1, -.6), (.45, 1), (-.45, 1))]
    chunk(piece, sec(root, 1, 1) + sec(mid, .92, .95), mats, **kw); chunk(piece, sec(mid, .92, .95) + sec(tip, .02, .02), (GOLD,), bevel=.014, least=9)


def ridge(piece, line, mats=(GOLD, PANEL), **kw):
    """A long roof plate: stations (x, z of the ridge, half width of the ridge, z of the eaves, half width of the eaves)."""
    for a, b in zip(line, line[1:]):
        P = []
        for x, z, w, z1, w1 in (a, b):
            P += [(x, s*w, z) for s in (1, -1)] + [(x, s*w1, z1) for s in (1, -1)] + [(x, s*w1*.9, z1 - .1) for s in (1, -1)]
        chunk(piece, P, mats, flat=16, **kw)


def scroll(piece, a, b, c, curl, first=1):
    """Engraved gold wire on a flat plate (a, b, c lie on it): a stem along a-b with curls that turn away from it in turns."""
    a, b, c = V(a), V(b), V(c); u = (b - a).normalized(); n = u.cross(c - a).normalized(); n = n if n.y*(a.y or 1) > 0 else -n; w = n.cross(u); long = (b - a).length
    tube(piece, [a + u*long*q + w*curl*.22*math.sin(q*math.pi*3)*first + n*.004 for q in [i/12 for i in range(13)]], lambda q: .017*(1 - .6*q), GOLD, 3)
    for k in range(3):
        way = first*(-1)**k; q0 = .12 + .3*k; o = a + u*long*q0 + w*way*curl*.75; size = curl*(.62 - .1*k)
        tube(piece, [o + size*(1 - .85*q)*(u*math.sin(q*7.5) - w*way*math.cos(q*7.5)) + n*.004 for q in [i/12 for i in range(13)]], lambda q: .017*(1 - .5*q), GOLD, 3)


B, C = "Brow", "Chin"
ridge(B, [(-.32, 3.98, .14, 3.72, .44), (.45, 4.3, .2, 3.82, .6), (1.2, 4.34, .2, 3.8, .66)], bevel=.028, inset=.07)
ridge(B, [(1.16, 4.4, .17, 3.86, .7), (1.75, 4.18, .2, 3.62, .56)], bevel=.028, inset=.07)
fang(B, (1.72, 0, 3.95), (2.42, 0, 2.98), .3, .17, bow=.2, bevel=.022, least=.03)
for s in (1, -1):
    fang(B, (1.42, s*.6, 3.86), (1.98, s*.66, 2.72), .12, .27, bow=.16, bevel=.02, least=.03)
    fang(B, (.98, s*.66, 3.84), (1.4, s*.74, 2.82), .11, .26, bow=.13, bevel=.02, least=.03)
    fang(B, (.36, s*.42, 4.2), (-.98, s*.56, 5.02), .1, .2, bow=-.2, bevel=.02, least=.03)  # swept-back horns
    scroll(B, (.5, s*.6, 3.9), (1.16, s*.64, 3.92), (.5, s*.2, 4.3), .15)
    scroll(B, (-.1, s*.46, 3.8), (.4, s*.57, 3.92), (.4, s*.2, 4.28), .1, -1)
ridge(C, [(-.2, 1.98, .12, 2.24, .4), (.5, 1.8, .18, 2.2, .54), (1.25, 1.84, .18, 2.3, .56)], bevel=.028, inset=.06)
fang(C, (1.2, 0, 2.04), (2.16, 0, 2.62), .26, -.16, bow=-.16, bevel=.022, least=.03)
for s in (1, -1):
    fang(C, (.7, s*.52, 2.12), (1.72, s*.62, 2.78), .12, -.24, bow=-.16, bevel=.02, least=.03)
    fang(C, (.2, s*.48, 2.14), (1.02, s*.66, 2.5), .1, -.2, bow=-.12, bevel=.02, least=.03)

# ---------------------------------------------------------------- the rocket: a ribbed bell between petals of gold
N = "Nozzle"
barrel(N, [(-.9, .3), (-1.0, .42), (-1.2, .42), (-1.3, .33), (-1.42, .31), (-1.6, .37), (-1.85, .47), (-2.12, .53), (-2.14, .5), (-1.9, .43), (-1.62, .32)], BRASS, 16)
for x, r in ((-1.1, .46), (-1.36, .37), (-1.62, .42), (-1.86, .51), (-2.1, .57)):
    barrel(N, [(x + .045, r - .07), (x + .035, r), (x - .035, r), (x - .045, r - .07)], GOLD if x < -2 or x > -1.2 else STEEL, 16)
barrel("Core", [(-1.63, .33), (-1.66, .3), (-1.7, .16), (-1.72, .02)], CORE, 16)
for k in range(6):
    a = 90 + 60*k; piece = "FinTop" if k in (5, 0, 1) else "FinLow"; long = 1.2 if k in (0, 3) else 1.
    S = [(-.98, .2, .58, .1), (-1.35, .3, .74, .13), (-1.35 - .55*long, .24, .84, .1), (-1.35 - 1.15*long, .012, .72, .03)]
    for i, (p, q) in enumerate(zip(S, S[1:])):
        P = [(x, y, z) for x, w, r, t in (p, q) for y, z in ((w, r - t), (-w, r - t), (w*.45, r + t*.5), (-w*.45, r + t*.5))]
        chunk(piece, [V((x, 0, HUB.z)) + about((0, y, z), a - 90, "X") for x, y, z in P], (GOLD, PANEL) if i < 2 else (GOLD,), bevel=.018, inset=.05, least=.03, flat=12)

if VIEW == "open":  # as the full weapon unfolds
    HINGE = {"Brow": ((-.3, 0, 3.8), -20, (0, 0, .1)), "Chin": ((-.2, 0, 2.2), 20, (0, 0, -.05)), "Anvil": ((0, 0, 0), 0, (.3, 0, 0)), "Nozzle": ((0, 0, 0), 0, (-.25, 0, 0)), "FinTop": ((-1.0, 0, 3.5), 32, (-.1, 0, .05)), "FinLow": ((-1.0, 0, 2.5), -32, (-.1, 0, -.05))}
    for name, (at, a, by) in HINGE.items():
        for o in PIECE[name]:
            o.data.transform(Matrix.Translation(V(by)) @ Matrix.Translation(V(at)) @ Matrix.Rotation(math.radians(a), 4, "Y") @ Matrix.Translation(-V(at)))

def parts():
    """What the effects are made of: a great gear, one tooth of a cut, cogs and bolts, a slab of broken ground, the flame of the rocket, a gauge."""
    ann = lambda a, b, n=24: Point(0, 0).buffer(b, n).difference(Point(0, 0).buffer(a, n)); W = "Wheel"
    side = lambda y: (lambda x, d, z: (x, y + d, z))
    plate(W, wheel(.8, 1., 14, .62, .22, 6, sweep=34, slim=1.12), .1, GOLD, .035, .6, move=side(0), step=.9, chip=.014, cuts=(1.,))
    for s in (1, -1):
        plate(W, ann(.655, .765), .03, PANEL, .02, .5, move=side(s*.095), step=.9, chip=.008, cuts=(1.,))
        for k in range(9):  # bolts on the enamel
            a = math.radians(40*k); c = V((.71*math.cos(a), 0, .71*math.sin(a)))
            chunk(W, [(c.x + x*q, s*y, c.z + z*q) for y, q in ((.11, 1), (.15, .7)) for x, z, _ in hexa(.034, 0, 6, 0)], (GOLD,), bevel=.006, least=9)
        chunk(W, [(x*q, s*y, z*q) for y, q in ((.08, 1.15), (.2, .8)) for x, z, _ in hexa(.2, 0, 6, 0)], (BRASS,), bevel=.02, least=9)
        plate(W, Point(0, 0).buffer(.1, 8), .02, CORE, .015, .9, move=side(s*.2), step=.5, cuts=(1.,))
    # a cut is a row of these: x away from the middle of the swing, z the way it goes, one stud each
    plate("Tooth", [(-.5, -.52), (-.18, -.52), (-.08, -.46), (.12, -.2), (.46, .3), (.5, .4), (.44, .46), (.2, .5), (-.1, .52), (-.5, .52)], .15, GOLD, .16, .1, move=side(0), step=.9, chip=.03, cuts=(1.,))
    plate("Cog", wheel(.34, .5, 9, .2, .0, 0), .1, GOLD, .04, .5, move=side(0), step=.9, chip=.02, cuts=(1.,))
    chunk("Bolt", [(x, y, z) for z in (.14, .4) for x, y, _ in hexa(.3, 0, 6, 0)], (BRASS,), bevel=.03, least=9)
    lathe("Bolt", [(q, z) for k in range(4) for q, z in ((.12, -.5 + .16*k), (.16, -.42 + .16*k))] + [(.12, .15)], GOLD, 8)
    random.seed(4)
    for name, chips in (("SlabA", 3), ("SlabB", 5)):  # one tooth of a gear, broken out of the ground: wide end at +x
        chunk(name, [(x, y*w*random.uniform(.92, 1.06), z + random.uniform(-.03, .03)) for x, w in ((-.5, .3), (.12, .42), (.5, .5 if chips < 4 else .3)) for y in (1, -1) for z in (.5, .1)]
              + [(random.uniform(-.3, .3), random.uniform(-.2, .2), -random.uniform(.3, .5)) for _ in range(5)], (STEEL,), bevel=.014, least=9, chips=chips)
    vs, fs, n, m = [], [], 22, 20  # the flame: five folds that turn round each other and run to a point at -x
    for i in range(n):
        q = i/(n - 1); r = .5*((q/.16)**.5*.35 + .65 if q < .16 else (1 - ((q - .16)/.84)**1.35)**1.05)
        for j in range(m):
            a = 2*math.pi*j/m; f = r*(1 - .22*(.5 + .5*math.cos(5*a + 3.4*q))*min(q*5, 1)); vs.append((.5 - q, f*math.cos(a + .7*q), f*math.sin(a + .7*q)))
    fs = [(i*m + j, i*m + (j + 1) % m, (i + 1)*m + (j + 1) % m, (i + 1)*m + j) for i in range(n - 1) for j in range(m)] + [tuple(range(m))]
    add("Flame", vs, fs, CORE, 60)
    G = "Gauge"  # charge, worn at the shoulder: an open gear round a glass, five lamps
    plate(G, wheel(.4, .5, 12, .3, .0, 0), .07, GOLD, .03, .5, move=side(0), step=.9, chip=.012, cuts=(1.,))
    plate(G, Point(0, 0).buffer(.31, 16), .04, STEEL, .02, .8, move=side(0), step=.9, cuts=(1.,))
    plate("Needle", [(-.05, -.08), (.05, -.08), (.025, .02), (0, .27), (-.025, .02)], .075, CORE, .02, .8, move=side(0), step=.9, chip=.004, cuts=(1.,))


if VIEW.startswith("parts"):
    for obs in PIECE.values():
        for o in obs:
            bpy.data.objects.remove(o)
    PIECE.clear(); parts()
    if VIEW == "parts":  # to look at: side by side
        for k, obs in enumerate(PIECE.values()):
            for o in obs:
                o.data.transform(Matrix.Translation((-3.6 + 1.25*(k - 1) if k else -4.6, 0, 3 if k == 0 else 1.2)) @ Matrix.Scale(1.6 if k == 0 else 1, 4))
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
    bpy.ops.object.select_all(action="SELECT")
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
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "parts.glb" if VIEW.startswith("parts") else "clockworktitan.glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)
    if VIEW.endswith("mesh"):  # only the shape, no skin
        return
    for o in skinned:
        for m in o["mats"]:
            o.data.materials.append(bpy.data.materials[m])
    r, px = scene.render, (2048 if VIEW.startswith("parts") else 4096) if SAMPLES > 24 else 1024
    r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; r.threads_mode = "FIXED"; r.threads = THREADS
    scene.view_settings.view_transform = "Standard"; r.bake.margin = 8
    used = {m for o in skinned for m in o.data.materials}; lights = (CORE,)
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


if VIEW.endswith(("game", "mesh")):
    game()
    sys.exit()

# ---------------------------------------------------------------- the picture
VIEWS = {"front": ((0, -12, 1.4), (-.3, 0, 1.2), 8.3, 1000, 1400), "three": ((5, -10, 3.4), (-.2, 0, 1.2), 8.3, 1000, 1400), "side": ((12, -4.5, 2.6), (0, 0, 1.2), 8.3, 520, 1400),
         "back": ((-6, 9, 3), (-.2, 0, 1.2), 8.3, 1000, 1400), "head": ((4.5, -10, 5.2), (-.5, 0, 3.4), 6, 1700, 1300), "tail": ((-7, -9, 5), (-.5, 0, 3.4), 6, 1700, 1300),
         "open": ((4.5, -10, 5.2), (-.2, 0, 3.1), 6.4, 1700, 1300), "parts": ((1.6, -10, 3.4), (.4, 0, 1.9), 10.5, 1800, 700), "grip": ((3, -10, .5), (0, 0, -.6), 4.4, 700, 1300), "small": ((4, -11, 3), (-.2, 0, 1.2), 8.3, 220, 310)}
eye, look, size, w, h = VIEWS[VIEW]
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
turn = math.atan2(eye[0], -eye[1])
def area(loc, size, power, col):
    l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = size, power, col
    o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); x, y, z = loc
    o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z); o.rotation_euler = (V((0, 0, 2.2)) - o.location).to_track_quat("-Z", "Y").to_euler()
area((-4, -5, 7), 3, 900, (1, .95, .88)); area((5, -3, 2), 2, 300, (1, .9, .75)); area((2, 5, 5), 3, 1100, (.55, .68, 1)); area((-5, 1, 0), 3, 260, (.7, .8, 1))
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; t = world.node_tree
co, sep, ramp = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB")
half = t.nodes.new("ShaderNodeMapRange"); half.inputs[1].default_value = -1
t.links.new(co.outputs["Generated"], sep.inputs[0]); t.links.new(sep.outputs[2], half.inputs[0]); t.links.new(half.outputs[0], ramp.inputs[0]); t.links.new(ramp.outputs[0], t.nodes["Background"].inputs[0])
e = ramp.color_ramp.elements; e[0].color, e[1].color = (.06, .05, .09, 1), (.75, .85, 1, 1); e.new(.46).color = (.16, .13, .16, 1); e.new(.54).color = (.95, .8, .68, 1)
r = scene.render; r.engine = "BLENDER_EEVEE" if SAMPLES < 9 else "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
r.threads_mode = "FIXED"; r.threads = THREADS; r.film_transparent = True; scene.view_settings.view_transform = "Standard"
r.resolution_x, r.resolution_y, r.filepath = w, h, OUT
bpy.ops.render.render(write_still=True)

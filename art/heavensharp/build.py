"""Builds Heaven's Harp from shapes.py. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/heavensharp/build.py -- <view> <out.png> [samples] [threads]
Views: see show.py. View game: <out> is then a folder for the pieces (.glb) and the baked skin (colour, metal, rough, normal)."""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.environ.get("SHAPELY", "")]
sys.dont_write_bytecode = True
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import delaunay_2d_cdt
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union
import shapes as S

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


# ---------------------------------------------------------------- materials
def metal(name, col, edge, deep, rough=.3, metallic=1., grain=3.2):
    """Bright worn edges, darker corners, slightly uneven; nothing depends on the view, so it can be baked."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; N, L = t.nodes, t.links; b = N["Principled BSDF"]
    def node(kind, **kw):
        n = N.new("ShaderNode" + kind)
        for k, v in kw.items():
            setattr(n, k, v)
        return n
    def mix(a, c, fac):
        n = node("Mix", data_type="RGBA"); L.new(fac, n.inputs[0])
        for i, v in ((6, a), (7, c)):
            L.new(v, n.inputs[i]) if hasattr(v, "links") else setattr(n.inputs[i], "default_value", (*v, 1))
        return n.outputs[2]
    def span(v, a, b, c=0, d=1):
        n = node("MapRange"); L.new(v, n.inputs[0])
        for i, q in enumerate((a, b, c, d)):
            n.inputs[i + 1].default_value = q
        return n.outputs[0]
    ao = node("AmbientOcclusion", samples=8); ao.inputs["Distance"].default_value = .1
    cloud = node("TexNoise"); cloud.inputs["Scale"].default_value = grain; cloud.inputs["Detail"].default_value = 5
    fine = node("TexNoise"); fine.inputs["Scale"].default_value = 30; fine.inputs["Detail"].default_value = 4
    where = node("TexCoord")
    for n in (cloud, fine):
        L.new(where.outputs["Object"], n.inputs["Vector"])
    bev = node("Bevel", samples=6); bev.inputs["Radius"].default_value = .012
    geo = node("NewGeometry"); dot = node("VectorMath", operation="DOT_PRODUCT")
    L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
    c = mix(tuple(q*.75 for q in col), tuple(min(q*1.25, 1) for q in col), span(cloud.outputs[0], .35, .65))
    c = mix(deep, c, span(ao.outputs["AO"], .35, .92))
    c = mix(c, edge, span(dot.outputs["Value"], .985, .86))
    L.new(c, b.inputs["Base Color"]); b.inputs["Metallic"].default_value = metallic
    L.new(span(fine.outputs[0], .3, .7, rough - .05, rough + .07), b.inputs["Roughness"])
    bump = node("Bump"); bump.inputs["Strength"].default_value = .05; bump.inputs["Distance"].default_value = .02
    L.new(cloud.outputs[0], bump.inputs["Height"]); L.new(bev.outputs[0], bump.inputs["Normal"]); L.new(bump.outputs[0], b.inputs["Normal"])
    return m


def light(name, colour, power, clear=1.):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = b.inputs["Emission Color"].default_value = (*colour, 1)
    b.inputs["Emission Strength"].default_value = power; b.inputs["Alpha"].default_value = clear; b.inputs["Roughness"].default_value = .2
    return m


IVORY = metal("ivory", (.8, .69, .66), (1, .95, .9), (.36, .19, .18), .33, 0., 2.6)
ROSE = metal("rose", (.6, .42, .4), (.95, .8, .74), (.2, .08, .08), .38, 0., 3)
RIM = metal("rim", (.2, .06, .045), (.62, .3, .2), (.05, .012, .01), .4, .5)
GOLD = metal("gold", (.8, .6, .33), (1, .9, .62), (.26, .13, .05), .28, 1.)
SEAM = metal("seam", (.018, .06, .075), (.05, .16, .19), (.004, .015, .02), .5, .3)
CYAN, GLASS = light("cyan", (.03, .72, .9), 1.1), light("glass", (.02, .5, .72), .55)

PICTURES = os.path.join(HERE, "../renders/heavensharp")
def painted(m, colour, glow=None):
    """Puts pictures of paint.py on a material."""
    t = m.node_tree; b = t.nodes["Principled BSDF"]
    for name, field in ((colour, "Base Color"), (colour, "Emission Color")):
        n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(os.path.join(PICTURES, name + ".png")); t.links.new(n.outputs[0], b.inputs[field])
    if glow:
        n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(os.path.join(PICTURES, glow + ".png")); t.links.new(n.outputs[0], b.inputs["Emission Strength"])
    else:
        t.links.new(n.outputs[1], b.inputs["Alpha"])


painted(GLASS, "glass", "glass_glow")
WALL = light("wall", (1, 1, 1), 1.); painted(WALL, "wall")

# ---------------------------------------------------------------- building
PIECE = {}  # name of a piece -> its objects
MOVE = [lambda p: p]  # what happens to every point before it is stored


def add(piece, verts, faces, mat, sharp=28, uvs=None, weld=True):
    """`uvs`: a place on the picture for every vertex."""
    verts = [tuple(MOVE[0](V(v))) for v in verts]
    if MOVE[0](V((0, 1, 0))).y < MOVE[0](V((0, 0, 0))).y:  # a mirrored half
        faces = [f[::-1] for f in faces]
    me = bpy.data.meshes.new(piece); me.from_pydata(verts, [], faces); me.materials.append(mat)
    if uvs:
        layer = me.uv_layers.new(name="UVMap")
        for l in me.loops:
            layer.data[l.index].uv = uvs[l.vertex_index]
    me.validate()
    bm = bmesh.new(); bm.from_mesh(me)
    if weld:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    ob = bpy.data.objects.new(piece, me); scene.collection.objects.link(ob); PIECE.setdefault(piece, []).append(ob)
    return ob


def rings(g):
    for p in getattr(g, "geoms", [g]):
        if isinstance(p, Polygon) and not p.is_empty:
            yield from (list(p.exterior.coords)[:-1], *(list(i.coords)[:-1] for i in p.interiors))


def flat(part, chip, lines, step):
    """The shape cut into triangles that follow its rim and `lines`."""
    pts, edges = [], []
    def loop(ring, closed=True):
        n = len(pts); pts.extend(V(p[:2]) for p in ring)
        edges.extend((n + i, n + i + 1) for i in range(len(ring) - 1))
        if closed:
            edges.append((len(pts) - 1, n))
    for r in rings(part):
        loop(r)
    inner = part.buffer(-chip, join_style=2)
    for r in rings(inner):
        loop(r)
    for l in lines:
        cut = l.intersection(inner)
        for q in getattr(cut, "geoms", [cut]):
            if isinstance(q, LineString) and q.length > .01:
                loop(list(q.coords), False)
    x0, z0, x1, z1 = part.bounds
    safe = part.buffer(-max(chip*2.5, step*.3))
    pts += [V((x + (j % 2)*step/2, z)) for j, z in enumerate(np.arange(z0, z1, step*.87)) for x in np.arange(x0, x1, step) if safe.contains(Point(x + (j % 2)*step/2, z))]
    W, _, F, *_ = delaunay_2d_cdt(pts, edges, [], 0, 1e-5)
    return W, [f for f in F if part.contains(Point(*(sum((W[i] for i in f), V((0, 0)))/3)))]


def solid(piece, P, high, mat, chip=.01, lines=(), step=.16, uv=None):
    """The flat shape P with thickness: `high(x, z)` is half of it, its rims are chipped by `chip`. `lines`: where the surface bends."""
    for part in getattr(P, "geoms", [P]):
        if not isinstance(part, Polygon) or part.area < 2e-4:
            continue
        W, F = flat(part, chip, lines, step)
        h = [max(high(*w) - chip*(1 - min(part.boundary.distance(Point(*w))/chip, 1)), .002) for w in W]
        n = len(W)
        verts = [(w[0], -q, w[1]) for w, q in zip(W, h)] + [(w[0], q, w[1]) for w, q in zip(W, h)]
        faces = [tuple(f) for f in F] + [tuple(i + n for i in f[::-1]) for f in F]
        count = {}
        for f in F:
            for a, b in zip(f, (*f[1:], f[0])):
                count[frozenset((a, b))] = count.get(frozenset((a, b)), 0) + 1
        faces += [(a, b, b + n, a + n) for a, b in (tuple(k) for k, c in count.items() if c == 1)]
        add(piece, verts, faces, mat, uvs=[uv(*w) for w in W]*2 if uv else None)


def lathe(piece, P, mat, seg=16, squash=1.):
    n = len(P)
    vs = [(r*math.cos(2*math.pi*j/seg), r*squash*math.sin(2*math.pi*j/seg), z) for r, z in P for j in range(seg)]
    fs = [(i*seg + j, i*seg + (j + 1) % seg, (i + 1)*seg + (j + 1) % seg, (i + 1)*seg + j) for i in range(n - 1) for j in range(seg)]
    add(piece, vs, fs + [tuple(range(seg)), tuple(range((n - 1)*seg, n*seg))], mat)


def tube(piece, path, size, mat, around=6):
    P = [V(p) for p in path]; n = len(P); vs = []; out = None
    for i, p in enumerate(P):
        way = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        out = (out - way*out.dot(way)).normalized() if out else way.orthogonal().normalized()
        up = way.cross(out); r = size(i/(n - 1)) if callable(size) else size
        vs += [p + (out*math.cos(2*math.pi*k/around) + up*math.sin(2*math.pi*k/around))*r for k in range(around)]
    fs = [(i*around + k, i*around + (k + 1) % around, (i + 1)*around + (k + 1) % around, (i + 1)*around + k) for i in range(n - 1) for k in range(around)]
    add(piece, vs, fs + [tuple(range(around)), tuple(range((n - 1)*around, n*around))], mat, 60)


def inset(P, k):
    return [LineString([*r, r[0]]) for r in rings(P.buffer(-k, join_style=2))]


def disc(piece, middle, profile, mat, seg=40):
    """A round thing whose axis is y: profile is (radius, y)."""
    old = MOVE[0]; MOVE[0] = lambda p: old(V((p.x + middle[0], p.z, middle[1] - p.y)))
    lathe(piece, profile, mat, seg); MOVE[0] = old


def side(s, pivot, angle, out=0.):
    """One of the two halves: `out` away from the middle, opened by `angle` round an upright line through the pivot."""
    c, n = math.cos(angle), math.sin(angle)
    def move(p):
        x = p.x - pivot; y = p.y
        return V((pivot + x*c - y*n, s*(out + x*n + y*c), p.z))
    return move


def plate(piece, line, half, lie, grooves, mat=None):
    """An ivory plate with a thin copper rim and engraved lines."""
    P = Polygon(line).buffer(0); old = MOVE[0]; MOVE[0] = lambda p: old(p + V((0, lie, 0)))
    solid(piece, P, lambda x, z: half - .014, RIM, chip=.008, step=.5)
    cut = unary_union([LineString(g).buffer(.0075, cap_style=2, join_style=2) for g in grooves])
    top = P.buffer(-.017, join_style=2); rim = top.boundary
    solid(piece, top.difference(cut), lambda x, z: half - .012*(1 - min(rim.distance(Point(x, z))/.05, 1)), mat or IVORY, chip=.007, lines=inset(top, .045), step=.3)
    MOVE[0] = old


def bar(piece, root, tip, wide, cuts, mat):
    """A six-sided bar of glass with slanting ends, cut into floating lengths like a level meter: sound made solid."""
    a, b = V(root), V(tip); way = b - a; long = way.length; way = way.normalized(); out = V((way.y, -way.x))
    for i, (q0, q1) in enumerate(cuts):
        w = wide*(1 - .16*i); ends = []
        for q, last in ((q0, 0), (q1, 1)):
            row = []
            for k in range(6):
                u, y = math.cos(math.pi/3*k)*w, math.sin(math.pi/3*k)*w*.8
                p = a + way*(q*long + u*(1.6 if last and i == len(cuts) - 1 else .55)) + out*u; row.append((p.x, y, p.y))
            ends.append(row)
        vs, uv, fs = [], [], []
        for k in range(6):  # every face has corners of its own, so that the picture fits each one
            j = (k + 1) % 6; fs.append(tuple(range(len(vs), len(vs) + 4)))
            vs += [ends[0][k], ends[0][j], ends[1][j], ends[1][k]]; uv += [(0, q0), (1, q0), (1, q1), (0, q1)]
        for row, turn in ((ends[0], -1), (ends[1], 1)):
            fs.append(tuple(range(len(vs), len(vs) + 6))[::turn]); vs += row; uv += [(.02, .02)]*6
        add(piece, vs, fs, mat, 12, uv, weld=False)


OPEN, LOW_OPEN = math.radians(24), math.radians(17)
WING_OUT, LOW_OUT = .085, .05


def wing(piece, s, glass=None):
    MOVE[0] = side(s, S.HUB[0], OPEN, WING_OUT)
    for line, half, lie, grooves in S.WING:
        plate(piece, line, half, lie, grooves)
    x, z = S.PINS[0]  # the peg of the outer string
    lathe_at(piece, (x, 0, z - .05), [(.012, -.05), (.03, -.035), (.045, .0), (.03, .04), (.02, .1)], GOLD, 10)
    x, z = S.PINS[1]
    lathe_at(piece, (x, 0, z - .04), [(.01, -.04), (.024, -.03), (.036, .0), (.024, .03), (.016, .08)], GOLD, 10)
    MOVE[0] = lambda p: p


def lathe_at(piece, middle, profile, mat, seg):
    old = MOVE[0]; MOVE[0] = lambda p: old(p + V(middle)); lathe(piece, profile, mat, seg); MOVE[0] = old


def glass(piece, s, blades, pivot, angle, out):
    MOVE[0] = side(s, pivot, angle, out)
    for b in blades:
        bar(piece, *b, GLASS)
    MOVE[0] = lambda p: p


def body(piece="Body"):
    hx, hz = S.HUB
    # the hub: a drum with a bright eye on both sides
    disc(piece, S.HUB, [(.17, -.1), (.285, -.1), (.3, -.085), (.3, .085), (.285, .1), (.17, .1)], IVORY)
    disc(piece, S.HUB, [(.3, -.05), (.322, -.04), (.322, .04), (.3, .05)], RIM)
    disc(piece, S.HUB, [(.03, -.125), (.182, -.125), (.192, -.112), (.192, .112), (.182, .125), (.03, .125)], ROSE)
    disc(piece, S.HUB, [(.03, -.118), (.158, -.118), (.158, .118), (.03, .118)], SEAM)
    disc(piece, S.HUB, [(.05, -.13), (.098, -.13), (.105, -.122), (.105, .122), (.098, .13), (.05, .13)], IVORY)
    for i in range(10):  # small notches round the drum, like the pegs of a harp
        a = math.radians(-70 + i*14); c, n = math.cos(a), math.sin(a)
        tube(piece, [(hx + .238*c, y, hz + .238*n) for y in (-.108, .108)], .013, GOLD, 8)
    # hood and horn
    for k, line in enumerate(S.HOOD):
        P = Polygon(line).buffer(0); r = P.boundary; h = .075 + .035*k
        solid(piece, P, lambda x, z, r=r, h=h: h*.72, RIM if k == 0 else ROSE, chip=.01, step=.4)
        T = P.buffer(-.012); r = T.boundary
        solid(piece, T, lambda x, z, r=r, h=h: h*(.72 + .42*math.sqrt(max(0, 1 - (1 - min(r.distance(Point(x, z))/.085, 1))**2))), ROSE if k == 1 else IVORY, chip=.008, lines=inset(T, .03) + inset(T, .06), step=.13)
    plate(piece, S.HORN, .075, 0, [[S.HORN[1], S.HORN[5]]], ROSE)
    # the spine: an eight-sided bar that grows out of the hub, slim in the hand
    line = S.curve(S.SPINE, .05); vs = []
    for i, (x, z, w, d) in enumerate(line):
        x0, z0 = line[max(i - 1, 0)][:2]; x1, z1 = line[min(i + 1, len(line) - 1)][:2]; t = V((x1 - x0, z1 - z0)).normalized()
        for a in range(8):
            u, v = math.cos(math.pi/4*(a + .5))*1.06, math.sin(math.pi/4*(a + .5))*1.06; vs.append((x + t.y*u*w, v*d, z - t.x*u*w))
    n = len(line)
    add(piece, vs, [(i*8 + k, i*8 + (k + 1) % 8, i*8 + 8 + (k + 1) % 8, i*8 + 8 + k) for i in range(n - 1) for k in range(8)] + [tuple(range(8)), tuple(range(n*8 - 8, n*8))], IVORY, 25)
    # collars over and under the hand, and thin copper bands on the grip
    for x, z, k in ((-.09, .56, 1.), (-.05, -.58, 1.)):
        lathe_at(piece, (x, 0, z), [(.09, -.1), (.135, -.085), (.15, -.05), (.125, -.02), (.125, .02), (.16, .05), (.165, .08), (.1, .1)], ROSE, 8)
        lathe_at(piece, (x, 0, z), [(.12, -.022), (.137, -.015), (.137, .015), (.12, .022)], GOLD, 8)
    for z in (-.36, -.3, .3, .36):
        lathe_at(piece, (0, 0, z), [(.07, -.014), (.1, -.009), (.1, .009), (.07, .014)], RIM, 16)
    for turn in (0, math.pi):  # two bands wound round the grip
        tube(piece, [(math.cos(turn + 7*z)*.094, math.sin(turn + 7*z)*.094, z) for z in np.linspace(-.29, .29, 40)], .013, ROSE, 6)
    # keel and the lower limb
    plate(piece, S.KEEL, .055, 0, [], GOLD)
    for s in (-1, 1):
        MOVE[0] = side(s, -.1, LOW_OPEN, LOW_OUT)
        for p in S.LOW:
            plate(piece, *p)
        for x, z in S.LOW_PINS:
            lathe_at(piece, (x, 0, z + .04), [(.02, -.09), (.024, -.03), (.036, .0), (.024, .03), (.01, .045)], GOLD, 10)
        MOVE[0] = lambda p: p
    lathe_at(piece, (*(S.LOW_MIDDLE[0],), 0, S.LOW_MIDDLE[1]), [(.05, -.12), (.055, -.04), (.036, 0), (.024, .03), (.01, .045)], GOLD, 10)
    x, z = S.MIDDLE_PIN
    lathe_at(piece, (x, 0, z), [(.01, -.045), (.024, -.03), (.036, 0), (.05, .04), (.05, .14)], GOLD, 10)


def eye(piece="Eye"):
    for r0, r1, y in ((.0, .05, .136), (.105, .158, .124)):
        disc(piece, S.HUB, [(max(r0, .001), -y), (r1, -y), (r1, y), (max(r0, .001), y)], CYAN)


for part in ("waves.py", "show.py"):
    exec(compile(open(os.path.join(HERE, part)).read(), part, "exec"))

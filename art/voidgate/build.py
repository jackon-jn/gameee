"""Builds the Void Gate from shapes.py: the scythe in pieces, and the doors and cuts of its effects.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/voidgate/build.py -- <view> <out.png> [samples] [threads]
Views: front three back side head blade small, or game: <out> is then a folder for voidgate.glb and the baked skin."""
import math, os, random, sys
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

# ---------------------------------------------------------------- materials
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def metal(name, col, edge, deep, rough=.3, metallic=1., grain=3.2, paint=False):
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
    c = mix(tuple(q*.75 for q in col or (0, 0, 0)), tuple(min(q*1.25, 1) for q in col or (0, 0, 0)), span(cloud.outputs[0], .35, .65))
    if paint:  # its colour and its light are painted on the points of the mesh
        a = node("Attribute", attribute_name="col"); s = node("SeparateColor"); L.new(a.outputs["Color"], s.inputs[0])
        def ramp(stops):  # colours along the blade, bent a little by the clouds
            n = node("ValToRGB"); L.new(way, n.inputs[0]); e = n.color_ramp.elements
            for q, (at, col_) in enumerate(stops):
                x = e[q] if q < 2 else e.new(at); x.position, x.color = at, (*col_, 1)
            return n.outputs[0]
        wave = node("Math", operation="ADD"); L.new(s.outputs[0], wave.inputs[0]); L.new(span(cloud.outputs[0], .3, .7, -.07, .07), wave.inputs[1]); way = wave.outputs[0]
        k = node("Math", operation="MULTIPLY"); near = span(s.outputs[1], .62, 0); L.new(near, k.inputs[0]); L.new(near, k.inputs[1])
        body = mix(ramp(DEEP), (.004, .008, .03), span(s.outputs[1], .5, 1., 0, .55))
        c = mix(body, ramp(BRIGHT), k.outputs[0]); deep = None
        L.new(span(k.outputs[0], 0, 1, 0, .6), b.inputs["Emission Strength"]); L.new(c, b.inputs["Emission Color"])
    if name == "void":  # stars of three sizes behind the glass, thicker along one band
        dust = span(cloud.outputs[0], .42, .68); c = mix((.006, .008, .05), (.05, .03, .2), dust); glow = None
        for scale, size in ((5, .055), (11, .07), (24, .09)):
            v_ = node("TexVoronoi"); v_.inputs["Scale"].default_value = scale; L.new(where.outputs["Object"], v_.inputs["Vector"])
            s = span(v_.outputs["Distance"], size, size*.35)
            if glow:
                n = node("Math", operation="MAXIMUM"); L.new(glow, n.inputs[0]); L.new(s, n.inputs[1]); s = n.outputs[0]
            glow = s
        c = mix(c, (.75, .9, 1), glow); L.new(c, b.inputs["Emission Color"]); L.new(span(glow, 0, 1, .25, 1), b.inputs["Emission Strength"])
    c = mix(deep or (.02, .03, .06), c, span(ao.outputs["AO"], .35, .92))
    c = mix(c, edge, span(dot.outputs["Value"], .985, .86))
    L.new(c, b.inputs["Base Color"]); b.inputs["Metallic"].default_value = metallic
    L.new(span(fine.outputs[0], .3, .7, rough - .05, rough + .07), b.inputs["Roughness"])
    bump = node("Bump"); bump.inputs["Strength"].default_value = .05; bump.inputs["Distance"].default_value = .02
    L.new(cloud.outputs[0], bump.inputs["Height"]); L.new(bev.outputs[0], bump.inputs["Normal"]); L.new(bump.outputs[0], b.inputs["Normal"])
    return m


NAVY = metal("navy", (.022, .034, .085), (.2, .29, .55), (.004, .006, .018), .36)
DARK = metal("dark", (.012, .015, .032), (.12, .15, .28), (.003, .004, .01), .5)
GOLD = metal("gold", (.6, .36, .1), (1, .78, .4), (.12, .045, .012), .28)
WRAP = metal("wrap", (.02, .024, .055), (.09, .1, .2), (.005, .006, .015), .75, 0., 9)
# oil on water: rose at both points, violet, turquoise in the belly
DEEP = [(0, (.36, .04, .27)), (1, (.4, .05, .3)), (.15, (.09, .035, .32)), (.38, (.006, .13, .19)), (.6, (.006, .12, .2)), (.82, (.08, .035, .34))]
BRIGHT = [(0, (.9, .3, .66)), (1, (.95, .36, .72)), (.2, (.35, .3, .85)), (.4, (.08, .62, .66)), (.62, (.08, .6, .7)), (.84, (.4, .3, .9))]
VOID = metal("void", (.01, .012, .06), (.01, .012, .06), (.004, .004, .02), .3, 0.)
EDGE = metal("edge", None, (.75, .95, 1), None, .24, .35, paint=True)

# ---------------------------------------------------------------- building
PIECE = {}  # name of a piece -> its objects


def add(piece, verts, faces, mat, sharp=28, uvs=None, weld=True, paint=None):
    """`uvs`: a place on the picture for every vertex. `paint(x, z)`: how far along the blade it is and how far from the edge."""
    me = bpy.data.meshes.new(piece); me.from_pydata([tuple(v) for v in verts], [], faces); me.materials.append(mat)
    if uvs:
        layer = me.uv_layers.new(name="UVMap")
        for l in me.loops:
            layer.data[l.index].uv = uvs[l.vertex_index]
    me.validate()
    bm = bmesh.new(); bm.from_mesh(me)
    if weld:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    if paint:
        col = me.color_attributes.new("col", "FLOAT_COLOR", "POINT")
        for i, v in enumerate(me.vertices):
            col.data[i].color = (*paint(v.co.x, v.co.z), 0, 1)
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


def solid(piece, P, high, mat, chip=.01, lines=(), step=.16, uv=None, paint=None):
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
        add(piece, verts, faces, mat, uvs=[uv(*w) for w in W]*2 if uv else None, paint=paint)


def lathe(piece, P, mat, seg=16, squash=1.):
    n = len(P)
    vs = [(r*math.cos(2*math.pi*j/seg), r*squash*math.sin(2*math.pi*j/seg), z) for r, z in P for j in range(seg)]
    fs = [(i*seg + j, i*seg + (j + 1) % seg, (i + 1)*seg + (j + 1) % seg, (i + 1)*seg + j) for i in range(n - 1) for j in range(seg)]
    add(piece, vs, fs + [tuple(range(seg)), tuple(range((n - 1)*seg, n*seg))], mat)


def tube(piece, path, size, mat, around=5):
    P = [V(p) for p in path]; n = len(P); vs, fs = [], []; out = None; m = around
    for i, p in enumerate(P):
        way = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        out = (out - way*out.dot(way)).normalized() if out else way.orthogonal().normalized()
        up = way.cross(out); r = size(i/(n - 1)) if callable(size) else size
        vs += [p + (out*math.cos(2*math.pi*k/around) + up*math.sin(2*math.pi*k/around))*r for k in range(m)]
    fs = [(i*m + k, i*m + (k + 1) % m, i*m + m + (k + 1) % m, i*m + m + k) for i in range(n - 1) for k in range(around)]
    add(piece, vs, fs + [tuple(range(m)), tuple(range((n - 1)*m, n*m))], mat, 60)


# ---------------------------------------------------------------- the scythe
OUTER, INNER = LineString(S.OUTER), LineString(S.INNER)
MIDS = np.array([(np.array(OUTER.interpolate(i/14, True).coords[0]) + np.array(INNER.interpolate(1 - i/14, True).coords[0]))/2 for i in range(15)])
FIT = [np.polynomial.Polynomial.fit(range(15), MIDS[:, k], 4) for k in (0, 1)]  # smooth, or the colours would break at every bend
ALONG = LineString([[f(t) for f in FIT] for t in np.linspace(0, 14, 200)])
CUTS = (.2, .36, .52, .67, .82)  # the blade is six pieces, so that it can go into a door bit by bit


def shine(x, z):
    p = Point(x, z); return ALONG.project(p, normalized=True), min(OUTER.distance(p), INNER.distance(p)*1.2)/.34


def inset(P, k):
    return [LineString([*r, r[0]]) for r in rings(P.buffer(-k, join_style=2))]


def borders():
    """Where the blade is parted: a point, the way across, the way along."""
    for t in CUTS:
        p, q = (V(ALONG.interpolate(t + d, True).coords[0]) for d in (-.01, .01)); way = (q - p).normalized(); yield (p + q)/2, V((-way.y, way.x)), way


def scythe():
    blade, slot, saddle, frame, rim, hole = (Polygon(p).buffer(0) for p in (S.BLADE, S.SLOT, S.SADDLE, S.FRAME, S.RIM, S.HOLE))
    brow, neck, hook = (Polygon(p).buffer(0) for p in (S.BROW, S.NECK, S.HOOK))
    edge = blade.boundary
    def thick(x, z):  # ground from both sides, a calm middle, thinner to the points
        p = Point(x, z); d = edge.distance(p); t = ALONG.project(p, normalized=True)
        return (.006 + .084*min(d/.15, 1))*(1 - .5*max(0, (t - .6)/.4))*(1 - .4*max(0, (.2 - t)/.2))
    whole = blade.difference(slot).difference(saddle.buffer(-.04))
    solid("Blade", whole, thick, EDGE, chip=.005, lines=inset(blade, .15) + inset(blade, .34), step=.11, paint=shine)
    groove = [p for p in getattr(INNER.buffer(.3).difference(INNER.buffer(.262)).intersection(blade.buffer(-.2)).difference(slot.buffer(.09)), "geoms", [])]
    solid("Head", max(groove, key=lambda p: p.area), lambda x, z: thick(x, z) + .012, GOLD, chip=.004, step=.4)
    # a thin gold thread round the slot
    solid("Head", slot.buffer(.03).difference(slot).intersection(blade), lambda x, z: .105, GOLD, chip=.01, step=.4)
    # the plate that carries the blade: two layers, a gold line, bolts
    r = saddle.boundary
    solid("Head", saddle.difference(frame.buffer(-.05)), lambda x, z: .05 + .09*min(r.distance(Point(x, z))/.09, 1), NAVY, chip=.014, lines=inset(saddle, .09), step=.3)
    solid("Head", saddle.buffer(-.15).difference(saddle.buffer(-.19)).difference(frame.buffer(.09)), lambda x, z: .175, GOLD, chip=.012, step=.4)
    # the eye: a heavy navy frame, a gold rim that stands out, the iris behind it
    f = frame.boundary
    solid("Head", frame.difference(rim), lambda x, z: .07 + .15*min(f.distance(Point(x, z))/.11, 1), NAVY, chip=.02, lines=inset(frame, .11), step=.3)
    h = rim.difference(hole)
    solid("Head", h, lambda x, z: .25 - .5*abs(hole.exterior.distance(Point(x, z)) - .04), GOLD, chip=.02, step=.3)
    b = brow.boundary
    solid("Head", brow.difference(frame), lambda x, z: .03 + .12*min(b.distance(Point(x, z))/.07, 1), DARK, chip=.014, lines=inset(brow, .06), step=.3)
    for i in range(5):  # teeth of light metal between eye and brow, like the hours of a clock
        p, q = (V(LineString(S.curve([S.head([a])[0] for a in ((-.42, -.86), (-.7, -.4), (-.8, .1), (-.79, .3))])).interpolate(.12 + .18*i + d, True).coords[0]) for d in (0, .02))
        w = (q - p).normalized(); n = V((-w.y, w.x))
        solid("Head", LineString([p - n*.07, p + n*.07]).buffer(.018), lambda x, z: .185, GOLD, chip=.008, step=.4)
    # behind the orb and in the slot: windows into the other side
    for P in (hole.buffer(.03), slot.buffer(.01)):
        solid("Pane", P, lambda x, z: .02, VOID, chip=.004, step=.3)
    # the orb hangs free in the eye: a gold ball in two thin rings, a small sky globe
    ex, ez = S.EYE
    ball = [(.0, -.2), *((.2*math.cos(a), .2*math.sin(a)) for a in np.linspace(-1.35, 1.35, 11)), (.0, .2)]
    lathe("Orb", [(max(q, .004), z) for q, z in ball], GOLD, 20)
    for turn, size, wide in ((Matrix.Rotation(1.35, 3, "X"), .34, .024), (Matrix.Rotation(.45, 3, "Y") @ Matrix.Rotation(.35, 3, "X"), .3, .015)):
        ring = [(math.cos(a)*size, math.sin(a)*size, 0) for a in np.linspace(0, 2*math.pi, 37)]
        tube("Orb", [turn @ V(p) for p in ring], wide, GOLD, 6)
    for o in PIECE["Orb"]:
        o.data.transform(Matrix.Translation((ex, 0, ez)))
    for name, P in (("ShardA", S.SHARD_A), ("ShardB", S.SHARD_B)):
        P = Polygon(P).buffer(0); q = P.boundary
        solid(name, P, lambda x, z, q=q: .02 + .09*min(q.distance(Point(x, z))/.06, 1), NAVY, chip=.012, lines=inset(P, .06), step=.1)
    # neck: three joints that get thicker to the head
    q = neck.boundary
    solid("Head", neck, lambda x, z: .07 + .1*min(q.distance(Point(x, z))/.08, 1), NAVY, chip=.02, lines=inset(neck, .07), step=.3)
    for z, w in ((2.32, .2), (2.62, .225), (2.92, .255)):
        solid("Head", Polygon([(-w, z - .05), (w, z - .09), (w + .03, z + .01), (-w - .02, z + .06)]), lambda x, y: .215, DARK, chip=.02, step=.4)
        solid("Head", Polygon([(-w - .02, z + .06), (w + .03, z + .01), (w + .03, z + .04), (-w - .02, z + .09)]), lambda x, y: .222, GOLD, chip=.008, step=.4)
    # haft: eight-sided steel, two wrapped grips, collars
    lathe("Haft", [(.115, -2.3), (.12, -1.0), (.125, .6), (.135, 2.2)], NAVY, 8)
    for lo, hi in ((-1.85, -.95), (-.45, .55)):
        lathe("Haft", [(.13, lo), (.142, lo + .06), (.146, (lo + hi)/2), (.142, hi - .06), (.13, hi)], WRAP, 14)
        for way in (1, -1):
            tube("Haft", [((.144)*math.cos(way*a), .144*math.sin(way*a), lo + .05 + (hi - lo - .1)*a/(2*math.pi*3.5)) for a in np.linspace(0, 2*math.pi*3.5, 64)], .017, WRAP, 4)
        for z in (lo, hi):
            lathe("Haft", [(.12, z - .07), (.165, z - .045), (.182, z), (.165, z + .045), (.12, z + .07)], GOLD, 16)
    for z in (1.05, 1.5, 1.95):
        lathe("Haft", [(.12, z - .06), (.165, z - .035), (.165, z + .035), (.12, z + .06)], DARK, 8)
    q2 = hook.boundary
    solid("Haft", hook, lambda x, z: .012 + .1*min(q2.distance(Point(x, z))/.11, 1), EDGE, chip=.006, lines=inset(hook, .08), step=.14,
          paint=lambda x, z: (.5 + .3*min(max(-z - 2.4, 0)/.6, 1), q2.distance(Point(x, z))/.2))
    lathe("Haft", [(.1, -2.42), (.16, -2.38), (.175, -2.3), (.14, -2.2), (.1, -2.15)], GOLD, 16)


# ---------------------------------------------------------------- the gate: the eye of the scythe again, as a door to stand behind
def lens(k, w=1.):
    return Polygon([(x*k*w, z*k) for x, z in S.almond(.66, 1., 1.3, .1)]).buffer(0)


def gate():
    """Gate: the frame of a door, 2 high. LidRight, LidLeft: the two halves that close it. Band: the small one worn on the wrist."""
    outer, inner = lens(1.17, 1.05), lens(1.0)
    f = outer.boundary
    solid("Gate", outer.difference(inner.buffer(.035)), lambda x, z: .02 + .06*min(f.distance(Point(x, z))/.06, 1), NAVY, chip=.012, lines=inset(outer, .06), step=.3)
    r = inner.boundary
    solid("Gate", inner.buffer(.045).difference(inner), lambda x, z: .1, GOLD, chip=.012, step=.4)
    for side in (1, -1):  # four hooks lean out of the frame, no two the same
        for z, long, up in ((.62, .34, .38), (-.42, .34, -.42)):
            x = side*(.52 if z > 0 else .66); tip = (x + side*long*(1.2 if side > 0 else .85), z + up); s = math.copysign(1, up)
            P = Polygon(S.shape([(x - side*.03, z - s*.17), (x + side*long*.7, z + up*.2 - s*.03), tip], [tip, (x + side*long*.4, z + up*.5 + s*.03), (x - side*.05, z + s*.15)], [(x - side*.05, z + s*.15), (x - side*.03, z - s*.17)])).buffer(0)
            q = P.boundary
            solid("Gate", P, lambda x, z, q=q: .012 + .05*min(q.distance(Point(x, z))/.05, 1), DARK, chip=.01, lines=inset(P, .05), step=.2)
    for name, side in (("LidRight", 1), ("LidLeft", -1)):
        P = inner.buffer(.03).intersection(Polygon([(0, -2), (side*2, -2), (side*2, 2), (0, 2)]))
        q = P.boundary
        solid(name, P, lambda x, z, q=q: .015 + .035*min(q.distance(Point(x, z))/.05, 1), NAVY, chip=.01, lines=inset(P, .05), step=.25)
        for k, mat in ((.84, GOLD), (.66, DARK), (.46, GOLD), (.26, DARK)):  # shells inside each other, like the lines of an iris
            band = lens(k).difference(lens(k - (.03 if mat is GOLD else .08))).intersection(P.buffer(-.045))
            for part in getattr(band, "geoms", [band]):
                solid(name, part, lambda x, z, m=mat: .066 if m is GOLD else .06, mat, chip=.008, step=.4)
        seam = lens(.17).union(Polygon([(0, -.97), (.03, -.5), (.034, 0), (.03, .5), (0, .97), (-.03, .5), (-.034, 0), (-.03, -.5)])).intersection(P)
        solid(name, seam, lambda x, z: .074, EDGE, chip=.004, step=.4, paint=lambda x, z: (.42, 0))  # what lies behind shines through where they meet
        for a in (-.95, -.45, .05, .55, 1.05):  # spokes
            p, w = V((side*.12*math.cos(a), .2*math.sin(a))), V((side*math.cos(a), math.sin(a)))
            spoke = LineString([p + w*.12, p + w*.8]).buffer(.012).intersection(lens(.8)).intersection(P.buffer(-.05))
            if not spoke.is_empty:
                solid(name, spoke, lambda x, z: .072, GOLD, chip=.005, step=.4)
    lathe("Band", [(.62, -.16), (.7, -.13), (.72, 0), (.7, .13), (.62, .16), (.6, 0), (.62, -.16)], NAVY, 28)
    for z in (-.15, .15):
        lathe("Band", [(.64, z - .03), (.73, z - .025), (.74, z), (.73, z + .025), (.64, z + .03)], GOLD, 28)
    small = lens(.42)
    for P, t, mat in ((small.difference(lens(.34)), .1, NAVY), (lens(.35).difference(lens(.29)), .13, GOLD), (lens(.3), .05, VOID)):
        solid("Band", P, lambda x, z, t=t: t, mat, chip=.015, step=.3); PIECE["Band"][-1].data.transform(Matrix.Translation((0, -.74, 0)))


# ---------------------------------------------------------------- the effects: they wear the two pictures of paint.py
def sheet(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    for field, file in (("Base Color", "colour"), ("Emission Color", "colour"), ("Emission Strength", "glow")):
        path = os.path.join(HERE, "..", "renders", "voidgate", f"{name}-{file}.png")
        if os.path.exists(path):
            i = t.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(path, check_existing=True); t.links.new(i.outputs[0], b.inputs[field])
            if field == "Base Color":
                t.links.new(i.outputs[1], b.inputs["Alpha"])
    return m


def band(piece, mat, at, uv, cols, rows):
    """A net at(q, v) that is seen from both sides; uv(q, v) is its place on the picture, v downward."""
    vs, uvs = [], []
    for face in (-1, 1):
        for v in np.linspace(0, 1, rows):
            for q in np.linspace(0, 1, cols):
                vs.append(at(q, v) + V((0, 0, face*.0012))); a, b = uv(q, v); uvs.append((a, 1 - b))
    fs = [(v*cols + c, v*cols + c + 1, (v + 1)*cols + c + 1, (v + 1)*cols + c) for v in range(rows - 1) for c in range(cols - 1)]; o = cols*rows
    add(piece, vs, fs + [tuple(j + o for j in f[::-1]) for f in fs], mat, 180, uvs, weld=False)


def almond(t, out=0.):
    """The edge of a door of half height 1 at t (once round), `out` further out. It stands in x and z."""
    a = 2*math.pi*t; x, z = .62*math.sin(a)*abs(math.sin(a))**.25, math.cos(a)*abs(math.cos(a))**.12
    n = V((math.sin(a)*1.15, 0, math.cos(a)*.95 if abs(math.sin(a)) > .02 else math.copysign(1.1, math.cos(a))))
    return V((x, 0, z)) + n.normalized()*out


def effects():
    """Cut1 to 8: a crescent of radius 1 round the wielder; ahead is -y, it runs from +x to -x, and it is a trough, so that it is no
    line from the side. Ring1 to 8: the same almost all the way round. Door1 to 4: the rims. Sky: what is seen in a door, a bowl
    for each side of which only the inside is drawn. Splinter: a chip of a rim."""
    C, D = sheet("cut"), sheet("door")
    for i in range(8):
        x0, y0 = i % 2*.5, i//2*.25
        for name, wide, thick, cols in (("Cut", 2.5, 1, 32), ("Ring", 5.3, .74, 56)):
            def at(q, v):
                a = wide*(.5 - q); d = S.depth(q)*thick; r = 1.06 - d*v
                return V((r*math.sin(a), -r*math.cos(a), -.42*d*math.sin(math.pi*min(max((v - .1)/.65, 0), 1))))
            band(f"{name}{i + 1}", C, at, lambda q, v: (x0 + .001 + .498*q, y0 + .001 + .248*v), cols, 8)
    for i in range(4):
        for lean in (0, 1):  # a second collar stands across the first: from the side the door is still a burning eye
            def at(q, v):
                p = almond(q, (.36 if lean == 0 else .16)*(.72 - v)/.72)
                return p + V((0, ((.05 if v < .72 else 0) if lean == 0 else .3*(.72 - v)*(1 if int(q*48) % 2 or True else -1)), 0))
            band(f"Door{i + 1}", D, at, lambda q, v: (q, (i + .01 + .97*v)/8), 49, 6)
        def other(q, v):
            p = almond(q, .16*(.72 - v)/.72); return p - V((0, .3*(.72 - v), 0))
        band(f"Door{i + 1}", D, other, lambda q, v: ((q + .37) % 1.0001, (i + .01 + .97*v)/8), 49, 6)
    for side in (1, -1):
        vs, uvs, n, m = [], [], 40, 7
        for k in range(m):
            for j in range(n):
                f = k/(m - 1); p = almond(j/n)*max(1 - f**2.2, .02); vs.append(p + V((0, side*.5*f**.8, 0)))
                uvs.append((.25 + p.x*.33, .25 + p.z*.23))
        fs = [(k*n + j, k*n + (j + 1) % n, (k + 1)*n + (j + 1) % n, (k + 1)*n + j) for k in range(m - 1) for j in range(n)]
        add("Sky", vs, [f if side > 0 else f[::-1] for f in fs], D, 180, uvs, weld=False)
    P = Polygon(S.shape([(-.5, 0), (0, .16), (.5, .05)], [(.5, .05), (0, .02), (-.5, 0)])).buffer(0); q = P.boundary
    solid("Splinter", P, lambda x, z: .01 + .06*min(q.distance(Point(x, z))/.05, 1), D, chip=.006, lines=(), step=.1, uv=lambda x, z: (.53 + .06*(x + .5), .1 + .3*(x + .5)))


exec(open(os.path.join(HERE, "show.py")).read())

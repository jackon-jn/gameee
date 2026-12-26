"""Builds the Moth Queen pieces from shapes.py and the pictures of paint.py: the dagger, its stones, wings, moths, the queen
and the crescent of nine panes that every slash is made of. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/mothqueen/build.py -- <view> <out.png> [samples] [threads]
Views: front side back hilt tip small (the dagger), wings, moths, slash, or game: <out> is then a folder for mothqueen.glb and the
baked skin of the dagger (colour, metal, rough, normal)."""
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
SKIN = os.path.join(HERE, "../renders/mothqueen")
random.seed(3)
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


def picture(name, colour, glow, power, clear):
    """What a painted skin will look like in the game."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; b = t.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .25
    a, g = (t.nodes.new("ShaderNodeTexImage") for _ in range(2))
    a.image, g.image = bpy.data.images.load(f"{SKIN}/{colour}"), bpy.data.images.load(f"{SKIN}/{glow}")
    v = t.nodes.new("ShaderNodeVectorMath"); v.operation = "MULTIPLY"; t.links.new(a.outputs[0], v.inputs[0]); t.links.new(g.outputs[0], v.inputs[1])
    t.links.new(a.outputs[0], b.inputs["Base Color"]); t.links.new(v.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = power
    if clear:
        t.links.new(a.outputs[1], b.inputs["Alpha"])
    return m


STEEL = metal("steel", (.034, .032, .05), (.42, .44, .6), (.006, .005, .014), .34)
BACK = metal("back", (.02, .018, .034), (.3, .3, .46), (.004, .003, .01), .42)
GOLD = metal("gold", (.62, .37, .12), (1, .78, .42), (.12, .045, .012), .27)
WRAP = metal("wrap", (.035, .022, .085), (.12, .09, .26), (.008, .005, .02), .72, 0., 9)
SEAM = metal("seam", (.012, .01, .02), (.02, .02, .03), (.004, .003, .008), .7)
STONE, CUT, WING = picture("stone", "stone.png", "stone-glow.png", .5, False), picture("cut", "slash.png", "slash-glow.png", .8, True), picture("wing", "wing.png", "wing-glow.png", .55, True)

# ---------------------------------------------------------------- building
PIECE = {}  # name of a piece -> its objects


def add(piece, verts, faces, mat, sharp=28, uvs=None, weld=True):
    """`uvs`: a place on the picture for every vertex."""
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


def swatch(name, u, v):
    x0, y0, x1, y1 = S.SWATCH[name]
    return (x0 + 6 + (x1 - x0 - 12)*u)/S.SHEET, 1 - (y0 + 6 + (y1 - y0 - 12)*v)/S.SHEET


def tube(piece, path, size, mat, around=5, paint=None):
    """`paint`: the swatch it takes its colour from, its tip at the end of the path."""
    P = [V(p) for p in path]; n = len(P); vs, fs, uvs = [], [], []; out = None; m = around + 1
    for i, p in enumerate(P):
        way = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        out = (out - way*out.dot(way)).normalized() if out else way.orthogonal().normalized()
        up = way.cross(out); r = size(i/(n - 1)) if callable(size) else size
        vs += [p + (out*math.cos(2*math.pi*k/around) + up*math.sin(2*math.pi*k/around))*r for k in range(m)]
        uvs += [swatch(paint or "dark", k/around, 1 - i/(n - 1)) for k in range(m)]
    fs = [(i*m + k, i*m + k + 1, i*m + m + k + 1, i*m + m + k) for i in range(n - 1) for k in range(around)]
    add(piece, vs, fs if paint else fs + [tuple(range(around)), tuple(range((n - 1)*m, n*m - 1))], mat, 60, uvs if paint else None, weld=not paint)


# ---------------------------------------------------------------- the dagger
def dagger():
    blade, stone, tail, tstone = (Polygon(p).buffer(0) for p in (S.BLADE, S.STONE, S.TAIL, S.TAIL_STONE))
    back, edge = LineString(S.curve(S.BACK)), LineString(S.curve(S.EDGE))
    inlaid = lambda g: ((g[0] - S.STONE_BOX[0])/(S.STONE_BOX[1] - S.STONE_BOX[0]), (g[1] - S.STONE_BOX[2])/(S.STONE_BOX[3] - S.STONE_BOX[2]))
    uv = lambda x, z: inlaid((x, z))
    def inset(P, k):  # loops inside an outline, where its surface bends
        return [LineString([*r, r[0]]) for r in rings(P.buffer(-k, join_style=2))]
    # the steel: thick along the back, thin where the stone takes over; a split runs along the back like the hem of a wing
    hem = blade.intersection(back.buffer(.085)); body = blade.difference(stone).difference(back.buffer(.1))
    rim = blade.boundary
    high = lambda x, z: (.026 + .066*min(rim.distance(Point(x, z))/.075, 1))*(1 - .45*max(0, (z - 2.2)/1.3))
    solid("Dagger", body, lambda x, z: high(x, z)*.82, STEEL, chip=.012, lines=inset(blade, .13)[:1])
    cuts = []
    B = S.curve(S.BACK, .02)
    for i in range(14, len(B) - 40, 11):  # scales along the back, smaller to the tip
        a, b = V(B[i]), V(B[i + 1]); t = (b - a).normalized(); inward = V((t.y, -t.x))
        cuts.append(LineString(S.curve([a - inward*.02 - t*.03, a + inward*.04 + t*.035, a + inward*.1 - t*.0])).buffer(.0055))
    solid("Dagger", hem.difference(unary_union(cuts)), high, BACK, chip=.009, lines=inset(blade, .04)[:1], step=.3)
    solid("Dagger", blade.difference(stone.buffer(-.01)).buffer(-.012), lambda x, z: high(x, z)*.6, SEAM, chip=.002, step=.4)
    for t in S.THORNS:
        T = Polygon(t); r = T.boundary
        solid("Dagger", T, lambda x, z: .012 + .05*min(r.distance(Point(x, z))/.05, 1), BACK, chip=.006, lines=inset(T, .03), step=.3)
    # gold only where stone and steel meet
    front = edge.buffer(.05)
    solid("Dagger", stone.buffer(.02).difference(stone).intersection(blade).difference(front), lambda x, z: .088 - .03*max(0, (z - 2.2)/1.3), GOLD, chip=.007, step=.4)
    # the stone: a calm face with one ground edge, which is the cutting edge
    def ground(x, z):
        d = edge.distance(Point(x, z)); return (.004 + .066*min(d/.12, 1) + .008*min(max(d - .12, 0)/.15, 1))*(1 - .4*max(0, (z - 2.2)/1.0))
    face = LineString(S.curve(S.EDGE)).parallel_offset(.12, "left"); solid("Stone", stone, ground, STONE, chip=.004, lines=[face], uv=uv)
    # the second blade below the hand
    r2 = tail.boundary
    solid("Dagger", tail.difference(tstone), lambda x, z: .016 + .05*min(r2.distance(Point(x, z))/.05, 1), STEEL, chip=.008, lines=inset(tail, .04), step=.3)
    solid("Dagger", tstone.buffer(.014).difference(tstone).intersection(tail), lambda x, z: .066, GOLD, chip=.005, step=.4)
    r3 = tstone.boundary
    solid("Stone", tstone, lambda x, z: .01 + .046*min(r3.distance(Point(x, z))/.05, 1), STONE, chip=.004, lines=inset(tstone, .045), uv=uv, step=.3)
    # the guard: a folded wing with stone between its ribs, on one side only
    guard = Polygon(S.GUARD).buffer(0); cells = unary_union([Polygon(c).buffer(0) for c in S.GUARD_CELLS]); r4 = guard.boundary
    solid("Dagger", guard.difference(cells), lambda x, z: .03 + .07*min(r4.distance(Point(x, z))/.06, 1), STEEL, chip=.012, lines=inset(guard, .055), step=.3)
    solid("Dagger", cells.buffer(.017).difference(cells).intersection(guard.buffer(-.01)), lambda x, z: .104, GOLD, chip=.006, step=.4)
    for c in S.GUARD_CELLS:
        P = Polygon(c).buffer(0); r = P.boundary
        solid("Stone", P, lambda x, z, r=r: .03 + .05*min(r.distance(Point(x, z))/.06, 1), STONE, chip=.004, lines=inset(P, .05), uv=uv, step=.3)
    P = Polygon(S.PRONG).buffer(0); r5 = P.boundary
    solid("Dagger", P, lambda x, z: .02 + .07*min(r5.distance(Point(x, z))/.06, 1), STEEL, chip=.01, lines=inset(P, .05), step=.3)
    # grip: leather over a swelling core, gold thread, a collar at both ends
    core = [(.1, -.6), (.104, -.45), (.125, -.2), (.13, 0), (.118, .2), (.1, .38), (.104, .5)]
    lathe("Dagger", S.curve(core, .12), WRAP, 14, .82)
    rad = lambda z: np.interp(z, [p[1] for p in core], [p[0] for p in core])
    for way, r, mat, more_ in ((1, .024, WRAP, -.006), (-1, .024, WRAP, -.008), (1, .0085, GOLD, .015)):
        path = []
        for i in range(92):
            z = -.52 + .94*i/91; a = way*i/91*2*math.pi*6.5 + (.3 if mat is GOLD else 0); path.append(((rad(z) + more_)*math.cos(a), (rad(z) + more_)*.82*math.sin(a), z))
        tube("Dagger", path, r, mat, 4)
    for z, r, h in ((.47, .135, .05), (-.57, .128, .05)):
        lathe("Dagger", [(r - .03, z - h), (r, z - h*.6), (r + .012, z), (r, z + h*.6), (r - .03, z + h)], GOLD, 24, .85)


# ---------------------------------------------------------------- wings, moths, the queen, the slash
def bend(x, z, big):
    """Wings are cupped backwards and curl at the tip."""
    r = math.hypot(x, z)
    return big*(.16*math.sin(min(r/3.6, 1)*math.pi*.9) - .05*r + .03*math.sin(x*2.1 + z*1.3))


def sheet(piece, line, place, veins=(), side=1, k=1., big=1., step=.42, ribs=5, move=lambda p: p, rough=.05):
    P = Polygon(line).buffer(0).simplify(.012 if big else rough); W, F = flat(P, .06 if big else .02, [LineString(S.curve(v, .3)) for v in veins[:0]], step)
    uvs = [S.uv(place, *w) for w in W]; n = len(W)
    at = lambda x, z, y=0.: move(V((side*x*k, (bend(x, z, big) + y)*k, z*k)))
    verts = [at(*w, -.004) for w in W] + [at(*w, .004) for w in W]
    f0 = [tuple(f) if side > 0 else tuple(f[::-1]) for f in F]
    ob = add(piece, verts, f0 + [tuple(i + n for i in f[::-1]) for f in f0], WING, 180, uvs*2, weld=False)
    for v in veins:
        path = S.curve(v, .3); long = sum(math.dist(a, b) for a, b in zip(path, path[1:]))
        tube(piece, [at(*p) for p in path], lambda q: k*(.006 + .02*(1 - q)*min(long/3, 1)), WING, ribs, "gold")
    return ob


def leaf(piece, root, way, wide, paint, side, bow=0.):
    """A pointed flat tuft, seen from both sides."""
    root, way, side = V(root), V(way), V(side).normalized(); up = way.cross(side).normalized()
    rows = [(0, .5), (.35, 1), (.7, .62), (1, .02)]; vs, uvs = [], []
    for q, w in rows:
        c = root + way*q + up*bow*q*q*way.length
        vs += [c - side*wide*w, c + side*wide*w]; uvs += [swatch(paint, .1, 1 - q), swatch(paint, .9, 1 - q)]
    fs = [(2*i, 2*i + 1, 2*i + 3, 2*i + 2) for i in range(3)]
    add(piece, vs + vs, fs + [tuple(j + 8 for j in f[::-1]) for f in fs], WING, 180, uvs*2, weld=False)


def ball(piece, middle, size, paint, seg, rows):
    vs, fs, uvs = [], [], []; m = seg + 1
    for i in range(rows + 1):
        a = math.pi*i/rows
        for j in range(m):
            b = 2*math.pi*j/seg; vs.append(V(middle) + V((size[0]*math.sin(a)*math.cos(b), size[1]*math.sin(a)*math.sin(b), size[2]*math.cos(a)))); uvs.append(swatch(paint, j/seg, i/rows))
    fs = [(i*m + j, i*m + m + j, i*m + m + j + 1, i*m + j + 1) for i in range(rows) for j in range(seg)]
    add(piece, vs, fs, WING, 180, uvs, weld=False)


def moth(piece, k, rich):
    """Body along z, head up, back to +y. `rich`: the queen, with fur, legs and feathered feelers; None: one of a shell."""
    at = lambda x, y, z: V((x*k, y*k, z*k))
    seg, rows = (14, 8) if rich else (6, 4) if rich is False else (5, 3)
    ball(piece, at(0, 0, .22), (.27*k, .25*k, .38*k), "fur", seg, rows)  # chest
    ball(piece, at(0, -.04, .7), (.18*k, .18*k, .19*k), "fur", seg, rows)
    if rich:
        n = 9
        for i in range(n):  # rings of the hind body, each with a skirt of hair
            q = i/(n - 1); r = .25*(1 - q*.75)*k; ball(piece, at(0, -.05*q*q*3, -.12 - 1.35*q), (r, r*.9, .15*k), "fur" if i % 2 else "dark", 12, 5)
            for j in range(16):
                a = 2*math.pi*(j + i % 2*.5)/16 + random.uniform(-.1, .1); d = V((math.cos(a), math.sin(a)*.9, 0))
                leaf(piece, at(0, -.15*q*q, -.1 - 1.35*q) + d*r*.85, d*.05*k + V((0, 0, -.27*k*(1 - q*.35)*random.uniform(.75, 1.2))), .036*k*(1 - q*.5), "fur", (-d.y, d.x, 0), .1)
        for ring_, (z, r, long, count) in enumerate(((.56, .17, .3, 20), (.46, .22, .4, 24), (.3, .26, .46, 26), (.12, .27, .42, 26))):  # the ruff
            for j in range(count):
                a = 2*math.pi*(j + ring_*.5)/count + random.uniform(-.08, .08); d = V((math.cos(a), math.sin(a), 0)); L = long*random.uniform(.8, 1.2)*k
                leaf(piece, at(0, 0, z) + d*r*.75*k, d*L*.42 + V((0, 0, -L*.85)), .042*k, "fur", (-d.y, d.x, 0), .22)
        for s in (-1, 1):
            for z, reach, drop in ((.34, 1.0, .35), (.16, 1.15, -.35), (0, .95, -1.0)):  # legs that reach forward
                path = [at(s*.18, -.14, z), at(s*(.35 + .1*reach), -.5, z + .22), at(s*.5*reach, -.95, z + drop*.5), at(s*.36*reach, -1.35*reach, z + drop)]
                tube(piece, S.curve([tuple(p) for p in path], .16*k), lambda q: k*(.05 - .036*q), WING, 6, "dark")
    else:
        ball(piece, at(0, 0, -.42), (.19*k, .17*k, .5*k), "fur", seg, rows)
    for s in (-1, 1):
        if rich is not None:
            ball(piece, at(s*.125, -.12, .72), (.09*k, .085*k, .115*k), "eye", 10 if rich else 5, 6 if rich else 3)
        P = [V(p) for p in ((s*.07, -.02, .78), (s*.16, -.05, 1.02), (s*.3, -.06, 1.26), (s*.5, -.04, 1.46), (s*.72, .01, 1.58), (s*.94, .08, 1.6))]
        if rich:
            tube(piece, [p*k for p in P], lambda q: k*(.026 - .018*q), WING, 5, "gold")
            for i in range(26):  # the comb of a feeler
                q = i/25*(len(P) - 1.001); a = int(q); p = P[a].lerp(P[a + 1], q - a); t = (P[a + 1] - P[a]).normalized(); L = .27*math.sin(math.pi*min(.12 + i/25*.9, 1))**.7
                for turn in (-1, 1):
                    o = (t.cross(V((0, 1, 0)))*turn + t*.55).normalized(); leaf(piece, p*k, o*L*k, .014*k, "gold", V((0, 0, 1)) if abs(o.z) < .7 else V((1, 0, 0)))
        else:
            leaf(piece, P[0]*k, (P[-1] - P[0])*k, (.11 if rich is False else .045)*k, "dark", (.5, 0, -s*1.), 0)


def strip(piece, frame, at, cols=30, rows=5):
    """A band seen from both sides, with moment `frame` of the picture of the cut on it. at(q, v): q along the cut, v from its
    front edge to its rear."""
    vs, uvs = [], []; x0, y0 = frame % 2*.5, frame//2*.25
    for face in (-1, 1):
        for v in range(rows):
            for c in range(cols):
                q, w = c/(cols - 1), v/(rows - 1); vs.append(at(q, w, face*.0012))
                uvs.append((x0 + .002 + .496*q, 1 - (y0 + .002 + .246*w)))
    fs = [(v*cols + c, v*cols + c + 1, (v + 1)*cols + c + 1, (v + 1)*cols + c) for v in range(rows - 1) for c in range(cols - 1)]
    o = cols*rows; add(piece, vs, fs + [tuple(j + o for j in f[::-1]) for f in fs], CUT, 180, uvs, weld=False)


def cuts(wide=2.7):
    """Slash: a crescent of radius 1 round the wielder; ahead is -y, it runs from +x to -x. Its middle is raised a little, so that
    it is never a line when it is seen from the side. Dart: four fins round a line of length 1 that flies to -y, for the lunge."""
    def slash(q, v, lift):
        a = wide*(.5 - q); d = S.depth(q); r = 1 - d*v
        return V((r*math.sin(a), -r*math.cos(a), .14*math.sin(math.pi*v)*d - .05*v*d + lift))
    for i in range(8):
        strip(f"Slash{i + 1}", i, slash)
        for fin in range(4):
            def dart(q, v, lift):
                a = math.pi/2*fin + .5 + .9*q; d = S.depth(q)*.36*v; out = V((math.cos(a), 0, math.sin(a)))
                return V((0, .5 - q, 0)) + out*d + V((-out.z, 0, out.x))*(lift + d*v*.35)
            strip(f"Dart{i + 1}", i, dart, 18, 3)


def shrouds(count=26, k=.36):
    """Three shells of moths that sit on a body, back outward. Each alone is a loose swarm, the three together close over it."""
    total = 3*count; half = V((1.75, 1.6, 2.75))
    for i in range(total):
        name = f"Shroud{i % 3 + 1}"; z = 1 - 2*(i + .5)/total; a = i*2.39996 + random.uniform(-.12, .12); r = math.sqrt(1 - z*z)
        spot = V((r*math.cos(a)*half.x, r*math.sin(a)*half.y, z*half.z))*random.uniform(.94, 1.1)
        out = V((spot.x/half.x**2, spot.y/half.y**2, spot.z/half.z**2)).normalized()
        up = (V((0, 0, 1)) - out*out.z); up = up.normalized() if up.length > .1 else V((1, 0, 0))
        head = Matrix.Rotation(random.uniform(-1.1, 1.1), 3, out) @ up; side = out.cross(head)
        turn = Matrix((side, out, head)).transposed().to_4x4(); turn.translation = spot
        old = len(PIECE.get(name, [])); moth(name, k*random.uniform(.85, 1.2), None)
        for s in (-1, 1):
            lift = Matrix.Rotation(s*random.uniform(-.1, .75), 3, "Z")
            for line, place, h in ((S.HIND, "hind", .02), (S.FORE, "fore", .1)):
                sheet(name, line, place, side=s, k=.215, big=0., step=9, rough=.1, move=lambda p, h=h, s=s, lift=lift: lift @ (p + V((.03*s, 0, h))))
        for o in PIECE[name][old:]:
            o.data.transform(turn)


LEFT, RIGHT = -1, 1


def wings():
    for name, s in (("Right", RIGHT), ("Left", LEFT)):
        sheet("Fore" + name, S.FORE, "fore", S.FORE_VEINS + [S.FORE_CELL], s)
        sheet("Hind" + name, S.HIND, "hind", S.HIND_VEINS, s)


def small_moth():
    moth("Moth", .3, False)  # 1.2 studs from wing tip to wing tip with its wings
    for line, place, up in ((S.HIND, "hind", .02), (S.FORE, "fore", .1)):  # one flat wing; the other side is the same, turned over
        sheet("MothWing", line, place, k=.17, big=0., step=9, move=lambda p, up=up: p + V((.03, 0, up)))


exec(compile(open(os.path.join(HERE, "show.py")).read(), "show.py", "exec"))

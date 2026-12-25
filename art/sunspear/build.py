"""Builds the Sun Spear staff from shapes.py: plates with cut seams, gems, wrapped shaft, hourglass with a sun in it, ribbons. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/sunspear/build.py -- <view> <out.png> [samples] [threads]
Views: front three side head back hilt small, or game: <out> is then a folder for sunspear.glb and its skin (colour, metal,
rough, normal, glow), and the pieces that move are their own meshes (docs/anims/sunspear.md). [samples] of 24 or less make a small skin."""
import math, os, random, sys
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.environ.get("SHAPELY", "")]
sys.dont_write_bytecode = True
import bmesh, bpy
import numpy as np
from mathutils import Vector as V
from mathutils.geometry import delaunay_2d_cdt
import shapely
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union
import shapes as S

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


# ---------------------------------------------------------------- materials
def metal(name, col, edge, deep, rough=.3):
    """Metal with bright worn edges, darker corners and a slight hammered unevenness; nothing depends on the view, so it can be baked."""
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
    ao = node("AmbientOcclusion", samples=8); ao.inputs["Distance"].default_value = .16
    cloud = node("TexNoise"); cloud.inputs["Scale"].default_value = 3.2; cloud.inputs["Detail"].default_value = 5
    fine = node("TexNoise"); fine.inputs["Scale"].default_value = 26; fine.inputs["Detail"].default_value = 4
    where = node("TexCoord")
    for n in (cloud, fine):
        L.new(where.outputs["Object"], n.inputs["Vector"])
    bev = node("Bevel", samples=6); bev.inputs["Radius"].default_value = .02
    geo = node("NewGeometry"); dot = node("VectorMath", operation="DOT_PRODUCT")
    L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
    worn = span(dot.outputs["Value"], .985, .86)
    c = mix(tuple(q*.9 for q in col), tuple(min(q*1.05, 1) for q in col), span(cloud.outputs[0], .35, .65))
    c = mix(deep, c, span(ao.outputs["AO"], .35, .92))
    c = mix(c, edge, worn)
    L.new(c, b.inputs["Base Color"]); b.inputs["Metallic"].default_value = 1
    L.new(span(fine.outputs[0], .3, .7, rough - .03, rough + .04), b.inputs["Roughness"])
    bump = node("Bump"); bump.inputs["Strength"].default_value = .035; bump.inputs["Distance"].default_value = .02
    L.new(cloud.outputs[0], bump.inputs["Height"]); L.new(bev.outputs[0], bump.inputs["Normal"]); L.new(bump.outputs[0], b.inputs["Normal"])
    return m


def plain(name, col, rough, glow=None, power=0., metallic=0.):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metallic
    if glow:
        b.inputs["Emission Color"].default_value = (*glow, 1); b.inputs["Emission Strength"].default_value = power
    return m


GOLD = metal("gold", (.95, .5, .1), (1, .86, .46), (.2, .055, .012), .23)
PALE = metal("pale", (1, .72, .28), (1, .93, .66), (.3, .1, .02), .22)
COPPER = metal("copper", (.72, .27, .07), (1, .68, .3), (.12, .025, .01), .32)
BRONZE = metal("bronze", (.3, .13, .035), (.95, .58, .2), (.04, .01, .012), .36)
SEAM = plain("seam", (.035, .012, .012), .7)
TEAL = plain("teal", (.0, .3, .36), .06, (.0, .62, .7), .55)
CLOTH, TRIM = plain("cloth", (.11, .025, .27), .75), plain("trim", (.85, .5, .14), .4, metallic=.8)
WRAP = plain("wrap", (.055, .02, .11), .8)
SAND = plain("sand", (.85, .4, .08), .8, (1, .36, .04), .22)
GLOW = plain("sun", (0, 0, 0), 1, (1, .6, .1), 1)
GLASS = plain("glass", (.75, .9, 1), .04, metallic=1.)  # thin glass: clear in the middle, bright at its rim
_t = GLASS.node_tree; _b = _t.nodes["Principled BSDF"]
_c, _m, _f, _p = (_t.nodes.new("ShaderNode" + k) for k in ("BsdfTransparent", "MixShader", "LayerWeight", "MapRange"))
_f.inputs[0].default_value = .35; _p.inputs[3].default_value, _p.inputs[4].default_value = .03, .6
_t.links.new(_f.outputs["Facing"], _p.inputs[0]); _t.links.new(_p.outputs[0], _m.inputs[0])
_t.links.new(_c.outputs[0], _m.inputs[1]); _t.links.new(_b.outputs[0], _m.inputs[2]); _t.links.new(_m.outputs[0], _t.nodes["Material Output"].inputs[0])
_t = GLOW.node_tree
_l = _t.nodes.new("ShaderNodeLayerWeight"); _l.inputs[0].default_value = .5
_r = _t.nodes.new("ShaderNodeValToRGB"); _t.links.new(_l.outputs["Facing"], _r.inputs[0])
_r.color_ramp.elements[0].color, _r.color_ramp.elements[1].color = (1, .9, .42, 1), (.95, .1, .003, 1)
_r.color_ramp.elements.new(.5).color = (1, .42, .03, 1)
_t.links.new(_r.outputs[0], _t.nodes["Principled BSDF"].inputs["Emission Color"])


# ---------------------------------------------------------------- building
HEAD = False  # while true, everything is put where the head sits
PIECE = {}  # name of a moving piece -> its objects


def add(piece, verts, faces, mat, sharp=28, smooth=True):
    me = bpy.data.meshes.new(piece); me.from_pydata([S.head(*v) if HEAD else tuple(v) for v in verts], [], faces); me.materials.append(mat); me.validate()
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    if smooth:
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    ob = bpy.data.objects.new(piece, me); scene.collection.objects.link(ob); PIECE.setdefault(piece, []).append(ob)
    return ob


def rings(g):
    for p in getattr(g, "geoms", [g]):
        if isinstance(p, Polygon) and not p.is_empty:
            yield from (list(p.exterior.coords)[:-1], *(list(i.coords)[:-1] for i in p.interiors))


def solid(piece, P, high, mat, move=lambda x, y, z: (x, y, z), chip=.013, lines=(), step=.16):
    """The flat shape P with thickness: `high(x, z)` is half of it, its rims are chipped by `chip`. `lines`: where the surface bends."""
    for part in getattr(P, "geoms", [P]):
        if not isinstance(part, Polygon) or part.area < 2e-4:
            continue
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
        safe = part.buffer(-max(chip*2.5, .03))
        pts += [V((x + (j % 2)*step/2, z)) for j, z in enumerate(np.arange(z0, z1, step*.87)) for x in np.arange(x0, x1, step) if safe.contains(Point(x + (j % 2)*step/2, z))]
        W, _, F, *_ = delaunay_2d_cdt(pts, edges, [], 0, 1e-5)
        F = [f for f in F if part.contains(Point(*(sum((W[i] for i in f), V((0, 0)))/3)))]
        edge = part.boundary
        d = [edge.distance(Point(*w)) for w in W]
        h = [max(high(*w) - chip*(1 - min(q/chip, 1)), .002) for w, q in zip(W, d)]
        n = len(W)
        verts = [move(w[0], -q, w[1]) for w, q in zip(W, h)] + [move(w[0], q, w[1]) for w, q in zip(W, h)]
        faces = [tuple(f) for f in F] + [tuple(i + n for i in f[::-1]) for f in F]
        count = {}
        for f in F:
            for a, b in zip(f, (*f[1:], f[0])):
                count[frozenset((a, b))] = count.get(frozenset((a, b)), 0) + 1
        faces += [(a, b, b + n, a + n) for a, b in (tuple(k) for k, c in count.items() if c == 1)]
        add(piece, verts, faces, mat)


def plates(piece, line, thick, mat, seams=(), gap=.008, slope=.09, edge=.25, move=lambda x, y, z: (x, y, z), lift=(), rim=None, taper=None, cut=None):
    """An outline cut into plates by seams. The rim slopes up over `slope`. `lift`: (line, how much, material) raises the plates left of it."""
    P = Polygon(line).buffer(0)
    whole = P
    if cut is not None:
        P = P.difference(cut)
    side = whole.boundary
    t = taper or (lambda x, z: 1)
    high = lambda x, z: thick*t(x, z)*(edge + (1 - edge)*min(side.distance(Point(x, z))/slope, 1))
    bends = [LineString([*r, r[0]]) for deep in [slope*k for k in (1, .82, .64, .46, .3, .15)] for r in rings(whole.buffer(-deep, join_style=2))]
    for end in (max, min):  # the ridge that runs into a pointed end, or it turns out ragged
        ridge = [end((p for r in rings(whole.buffer(-slope*k/12, join_style=2)) for p in r), key=lambda p: p[1], default=None) for k in range(13)]
        ridge = [p for p in ridge if p]
        if len(ridge) > 1 and math.dist(ridge[0], ridge[-1]) > slope*2.5:
            bends.append(LineString(ridge))
    cuts = [LineString(s).buffer(gap, cap_style=2, join_style=2) for s in seams] + [LineString(l[0]).buffer(gap, cap_style=2, join_style=2) for l in lift]
    parts = P.difference(unary_union(cuts)) if cuts else P
    for part in getattr(parts, "geoms", [parts]):
        up, m = 0, mat
        for l, much, lm in lift:
            L = LineString(l); c = part.representative_point(); s = L.project(c)
            a, b = L.interpolate(max(s - .02, 0)), L.interpolate(min(s + .02, L.length))
            if (b.x - a.x)*(c.y - a.y) - (b.y - a.y)*(c.x - a.x) > 0:
                up, m = much, lm
        solid(piece, part, lambda x, z, up=up: high(x, z) + up, m, move, lines=bends)
    if cuts:
        solid(piece, P.buffer(-.006), lambda x, z: max(high(x, z) - .022, .004), SEAM, move, chip=.002, step=.3)


def gem(piece, line, y, tall, move=lambda x, y, z: (x, y, z), frame=.03, mat=TEAL, sides=(-1, 1)):
    """A cut stone in a raised frame, on both faces."""
    P = Polygon(line).buffer(0); c = P.centroid
    ringed = P.buffer(frame, join_style=2).difference(P.buffer(.002))
    solid(piece, ringed, lambda x, z: y + .022, PALE, move, chip=.009, step=9)
    R = [V(p) for p in rings(P).__next__()]
    m = V((c.x, c.y)); n = len(R)
    for s in sides:
        low = [move(p.x, s*(y - .01), p.y) for p in R]
        mid = [move(*(lambda q: (q.x, s*(y + tall*.75), q.y))(m + (p - m)*.6)) for p in R]
        top = move(m.x + .008, s*(y + tall), m.y + .03)
        add(piece, low + mid + [top], [f for i in range(n) for f in ((i, (i + 1) % n, n + (i + 1) % n, n + i), (n + i, n + (i + 1) % n, 2*n))], mat, smooth=False)


def lathe(piece, P, mat, seg=16, turn=0., sharp=28, squash=1.):
    n = len(P)
    vs = [(r*math.cos(2*math.pi*(j + turn)/seg), r*squash*math.sin(2*math.pi*(j + turn)/seg), z) for r, z in P for j in range(seg)]
    fs = [(i*seg + j, i*seg + (j + 1) % seg, (i + 1)*seg + (j + 1) % seg, (i + 1)*seg + j) for i in range(n - 1) for j in range(seg)]
    add(piece, vs, fs + [tuple(range(seg)), tuple(range((n - 1)*seg, n*seg))], mat, sharp)


def tube(piece, path, size, mat, around=5, flat=1., closed=False):
    P = [V(p) for p in path]; n = len(P); vs, fs = [], []
    for i, p in enumerate(P):
        way = ((P[(i + 1) % n] - P[i - 1]) if closed else P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        out = V((p.x, p.y, 0)); out = (out - way*out.dot(way)).normalized() if out.length > 1e-4 else way.orthogonal().normalized()
        up = way.cross(out); r = size(i/(n - 1)) if callable(size) else size
        vs += [p + out*math.cos(2*math.pi*k/around)*r*flat + up*math.sin(2*math.pi*k/around)*r for k in range(around)]
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        fs += [(i*around + k, i*around + (k + 1) % around, j*around + (k + 1) % around, j*around + k) for k in range(around)]
    if not closed:
        fs += [tuple(range(around)), tuple(range(len(vs) - around, len(vs)))]
    add(piece, vs, fs, mat, 40)


def ribbon(piece, keys, width, n=44):
    """A cloth band through (x, y, z, turn in degrees): it twists, and has gold hems and a pointed end."""
    P = [(q[0], q[1], q[2] + S.TOP - S.NECK, q[3]*100) for q in S.curve([(*k[:3], k[3]/100) for k in keys], .05)]; n = len(P); rows = []
    for i, p in enumerate(P):
        a, b = V(P[max(i - 1, 0)][:3]), V(P[min(i + 1, n - 1)][:3]); way = (b - a).normalized(); q = i/(n - 1)
        side = way.cross(V((0, 1, 0))).normalized(); deep = way.cross(side)
        turn = math.radians(p[3]); across = side*math.cos(turn) + deep*math.sin(turn); normal = way.cross(across)
        w = width*(.45 + .55*min(q*4, 1))*(1 + .12*math.sin(q*9)) * (1 if q < .86 else max((1 - q)/.14, .02))
        rows.append((V(p[:3]), across*w, normal))
    for lo, hi, mat, t in ((-.8, .8, CLOTH, .006), (-1, -.8, TRIM, .009), (.8, 1, TRIM, .009)):
        cols = 5 if mat is CLOTH else 2
        vs, fs = [], []
        for c, a, nn in rows:
            for s in (1, -1):
                for k in range(cols):
                    u = lo + (hi - lo)*k/(cols - 1)
                    vs.append(c + a*u + nn*(s*t + .10*a.length*math.cos(u*4.5)))
        m = 2*cols
        for i in range(len(rows) - 1):
            for k in range(cols - 1):
                fs += [(i*m + k, i*m + k + 1, i*m + m + k + 1, i*m + m + k), (i*m + cols + k + 1, i*m + cols + k, i*m + m + cols + k, i*m + m + cols + k + 1)]
            for k in (0, cols - 1):
                fs.append((i*m + k, i*m + cols + k, i*m + m + cols + k, i*m + m + k))
        add(piece, vs, fs, mat, 60)


def side(s, size=1., about=(0, 0), up=0.):
    """Mirrors a right-hand piece to side s, a little larger or smaller around a point."""
    return lambda x, y, z: (s*((x - about[0])*size + about[0]), y, (z - about[1])*size + about[1] + up)


# ---------------------------------------------------------------- the staff
T = "Staff"
lathe(T, [(.06, -2.2 - S.DROP), (.072, -1.6), (.074, -.6)], BRONZE, 8, .5)
lathe(T, [(.074, .55), (.07, S.TOP)], BRONZE, 8, .5)
band = lambda z, r=.112, h=.05, m=PALE, seg=16: lathe(T, [(.06, z - h), (r*.86, z - h), (r, z - h*.45), (r, z + h*.45), (r*.86, z + h), (.06, z + h)], m, seg)
for z in (-.66, .61):
    band(z); band(z + (-.1 if z < 0 else .1), .096, .022, GOLD)
lathe(T, [(.08, -.62), (.092, -.3), (.094, .1), (.084, .57)], WRAP, 14)
for way in (1, -1):  # the grip: two bands of cloth that cross
    for k in range(2):
        L = [(.1*math.cos(a), .1*math.sin(a), -.6 + 1.15*q) for q in [i/40 for i in range(41)] for a in [way*2*math.pi*(q*3.5) + k*math.pi]]
        tube(T, L, .03 if way > 0 else .024, CLOTH if way > 0 else WRAP, 4, .45)
    L = [(.114*math.cos(a), .114*math.sin(a), -.6 + 1.15*q) for q in [i/40 for i in range(41)] for a in [way*2*math.pi*(q*3.5) + math.pi/2]]
    tube(T, L, .009, TRIM, 4)
L = [(.079*math.cos(a), .079*math.sin(a), -1.88 - S.DROP + 1.6*q) for q in [i/52 for i in range(53)] for a in [2*math.pi*q*3.5]]
tube(T, L, lambda q: .02*math.sin(math.pi*min(max(q, .04), .96))**.4, GOLD, 5, .7)  # a line of sand climbs the shaft
band(-.88, .1, .035, GOLD, 8); band(1.12, .092, .024, GOLD); band(-1.98 - S.DROP, .104, .04, PALE, 8)
plates(T, S.SPIKE, .1, GOLD, [[(-.3, -2.36), (0, -2.46), (.3, -2.36)]], slope=.1, edge=.08, move=lambda x, y, z: (x, y, z - S.DROP))
for turn in (0, 1):
    for s in (1, -1):
        plates(T, S.SPIKE_WING, .04, PALE, slope=.05, edge=.15, move=(lambda x, y, z, s=s: (s*x, y, z - S.DROP)) if not turn else (lambda x, y, z, s=s: (y, s*x*.8, z - S.DROP)))
HEAD = True
# neck: three stepped collars, cornered to the front
for i, z in enumerate((.9, 1.0, 1.1)):
    r = .125 + .032*i
    lathe(T, [(r*.75, z - .06), (r, z - .035), (r*1.08, z + .02), (r*.8, z + .05)], (COPPER, GOLD, COPPER)[i], 4, 0, squash=.82)

for s in (1, -1):  # hooks to the front and the back, so that the head has a shape from the side too
    plates(T, S.FIN, .045, GOLD, slope=.05, edge=.12, move=lambda x, y, z, s=s: (y, s*x, z))
for s, size in ((1, 1.), (-1, 1.04)):
    plates(T, S.HOOK, .05, PALE, slope=.075, edge=.1, move=side(s, size, (0, 1.4)))
    m = side(s, size, (.5, 1.8))
    plates(T, S.ARM, .085, GOLD, slope=.11, edge=.2, move=m, taper=lambda x, z: 1 - .3*min(max(x - .3, 0)/.8, 1))
    plates(T, S.HORN, .062, GOLD, slope=.095, edge=.06, move=m, taper=lambda x, z: 1 - .3*min(abs(z - 1.95)/.95, 1), cut=Polygon(S.HORN_GEM).buffer(.015, join_style=2))
    gem(T, S.HORN_GEM, .056, .035, m, frame=.02)
plates(T, S.BLOCK, .165, BRONZE, slope=.1, edge=.5)
gem(T, S.GEM, .16, .06, frame=.028)

# the floating blade: two halves, the left one taller
for name, s, top in (("BladeRight", 1, 4.45), ("BladeLeft", -1, 4.85)):
    line = S.blade(top)
    band_line = S.blade_band(top)
    plates(name, line, .072, GOLD, slope=.085, edge=.06, move=side(s, 1 if s > 0 else 1.03, S.GLASS), lift=[(band_line[::-1], .01, PALE)],
           seams=[LineString(c).difference(Polygon([*band_line, (0, 2.0), (0, top)]).buffer(0)) for c in S.blade_cuts(top)])

# the hourglass: a small sun melts in the upper bulb and runs down as sand
x, z = S.GLASS
lathe(T, [(.1, 2.08), (.2, 2.14), (.33, 2.2), (.345, 2.25), (.31, 2.29), (.27, 2.31), (.27, 2.37), (.2, 2.375)], GOLD, 28)
lathe(T, [(.2, 3.265), (.27, 3.27), (.27, 3.33), (.32, 3.35), (.335, 3.39), (.29, 3.44), (.15, 3.49), (.07, 3.56), (.03, 3.68), (.002, 3.76)], GOLD, 28)
for a in (0, 180):  # two posts that follow the glass
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    tube(T, [(r*c, r*s, z + h) for r, h in S.curve([(.285, -.5), (.32, -.3), (.27, -.12), (.245, 0), (.27, .12), (.32, .3), (.285, .5)], .05)], .024, PALE, 8)
lathe("Glass", [(r, z + h) for r, h in S.curve(S.BULB, .05)], GLASS, 28, sharp=80)
fill = [(.2, -.45), (.255, -.36), (.258, -.27)]  # the heap in the lower bulb
lathe("Heap", [(r, z + h) for r, h in (*fill, (.235, -.235), (.12, -.17), (.03, -.125), (.004, -.12))], SAND, 24, sharp=80)
bpy.ops.mesh.primitive_uv_sphere_add(radius=.15, location=(x, 0, z + .265), segments=32, ring_count=16)
ball = bpy.context.object; ball.location = S.head(*ball.location); ball.scale = (S.SMALL,)*3; ball.data.materials.append(GLOW); ball.data.shade_smooth(); PIECE["Sun"] = [ball]
R, r, a0, b0 = .375, .012, math.radians(74), math.radians(16)  # one ring turns round the waist
L = []
for i in range(48):
    a = 2*math.pi*i/48; p = V((R*math.cos(a), R*math.sin(a)*math.sin(a0), R*math.sin(a)*math.cos(a0)))
    L.append(V((p.x*math.cos(b0) - p.z*math.sin(b0) + x, p.y, p.x*math.sin(b0) + p.z*math.cos(b0) + z)))
C = V((x, 0, z)); N = (L[0] - C).cross(L[12] - C).normalized()
vs = [q for p in L for out in [(p - C).normalized()] for q in (p + N*r*2.4, p + out*r, p - N*r*2.4, p - out*r)]
add("Ring", vs, [(4*i + k, 4*i + (k + 1) % 4, 4*((i + 1) % 48) + (k + 1) % 4, 4*((i + 1) % 48) + k) for i in range(48) for k in range(4)], PALE)

HEAD = False
ribbon("Ribbons", [(.06, .1, .86, 0), (.3, .16, .84, 10), (.52, .12, .6, 35), (.6, 0, .25, 70), (.52, -.08, -.1, 30), (.66, -.02, -.45, -15), (.92, .06, -.72, -40), (.98, .1, -1.1, 0)], .1)
ribbon("Ribbons", [(-.06, .1, .84, 0), (-.28, .18, .74, -15), (-.42, .16, .45, -45), (-.38, .04, .1, -80), (-.52, -.06, -.25, -30), (-.74, 0, -.5, 10)], .085)

bpy.context.view_layer.update()
total = 0
for name, obs in PIECE.items():
    n = sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons); total += n
    box = np.array([o.matrix_world @ v.co for o in obs for v in o.data.vertices])
    print("MESH", name, n, "triangles", box.min(0).round(3), box.max(0).round(3))
print("TOTAL", total)
def swirl(z0, z1, r0, r1, turns, phase):
    return lambda q: ((r0 + (r1 - r0)*q)*math.cos(phase + turns*2*math.pi*q), (r0 + (r1 - r0)*q)*math.sin(phase + turns*2*math.pi*q), z0 + (z1 - z0)*q)


SWIRLS = swirl(2.05, 3.0, .5, .86, .95, 2.9), swirl(2.95, 4.35, .8, .12, 1.25, 1.2)


def game():
    """The pieces as they are in the game: fewer triangles, one skin for all of them, bands of real grains, ribbons on bones."""
    global HEAD
    from mathutils import Matrix
    for o in PIECE.pop("Ribbons"):
        bpy.data.objects.remove(o)
    for name, L, wide, x in (("RibbonLong", 2.7, .12, 3), ("RibbonShort", 1.95, .1, -3)):  # straight down: the game bends them
        n = 40
        for lo, hi, mat, t, cols in ((-.8, .8, CLOTH, .006, 5), (-1, -.8, TRIM, .01, 2), (.8, 1, TRIM, .01, 2)):
            vs, fs, m = [], [], 2*cols
            for i in range(n):
                q = i/(n - 1); w = wide*(.4 + .6*min(q*5, 1))*(1 if q < .88 else max((1 - q)/.12, .02))
                vs += [(x + w*u, s*t + .1*w*math.cos(u*4.5), -L*q) for s in (1, -1) for u in [lo + (hi - lo)*k/(cols - 1) for k in range(cols)]]
            for i in range(n - 1):
                for k in range(cols - 1):
                    fs += [(i*m + k, i*m + k + 1, i*m + m + k + 1, i*m + m + k), (i*m + cols + k + 1, i*m + cols + k, i*m + m + cols + k, i*m + m + cols + k + 1)]
                for k in (0, cols - 1):
                    fs.append((i*m + k, i*m + cols + k, i*m + m + cols + k, i*m + m + k))
            add(name, vs, fs, mat, 60)
    HEAD = True
    x, z = S.GLASS
    lathe("Pool", [(max(r - .022, .008), z + h) for r, h in S.curve(S.BULB, .02) if .01 < h < .17] + [(.1, z + .12), (.02, z + .09)], SAND, 24, sharp=80)
    for name, path in zip(("SwirlLow", "SwirlHigh"), SWIRLS):
        vs, fs = [], []
        for i in range(1500):
            q = random.random(); thin = math.sin(math.pi*q)**.6; w = .035*(.3 + thin)*(1 if random.random() < .85 else 2.4)
            r = random.uniform(.008, .022)*(.45 + .55*thin); c = V(path(q)) + V([random.gauss(0, w) for _ in range(3)])
            turn = Matrix.Rotation(random.random()*6.28, 3, V((random.random() - .5, random.random() - .5, random.random() - .5)).normalized())
            fs += [tuple(4*i + k for k in f) for f in ((0, 1, 2), (0, 3, 1), (0, 2, 3), (1, 3, 2))]
            vs += [c + turn @ V(v)*r for v in ((1, 1, 1), (-1, -1, 1), (-1, 1, -1), (1, -1, -1))]
        add(name, vs, fs, SAND, smooth=False)
    HEAD = False
    skinned, done = [], []
    for name, obs in PIECE.items():
        for o in obs:
            if name in ("Staff", "BladeRight", "BladeLeft"):
                m = o.modifiers.new("d", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(2.5); m.delimit = {"SHARP", "MATERIAL"}
        dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new(); mats = []
        for o in obs:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(Matrix.Rotation(math.pi, 4, "Z") @ o.matrix_world)
            if me.materials[0] not in mats:
                mats.append(me.materials[0])
            me.polygons.foreach_set("material_index", [mats.index(me.materials[0])]*len(me.polygons)); bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
        for m in mats:
            me.materials.append(m)
        one = bpy.data.objects.new(name + "_", me); scene.collection.objects.link(one); done.append(one)
        if name not in ("Glass", "Heap", "Sun", "Pool", "SwirlLow", "SwirlHigh"):
            skinned.append(one)
        for o in obs:
            bpy.data.objects.remove(o)
        one.name = name
        box = np.array([v.co for v in me.vertices])
        print("GAME", name, sum(len(p.vertices) - 2 for p in me.polygons), "middle", ((box.min(0) + box.max(0))/2*(1, 1, 1)).round(4), "size", (box.max(0) - box.min(0)).round(3))
    # one skin
    for o in scene.objects:
        o.select_set(o in skinned); o.hide_render = o not in skinned
    bpy.context.view_layer.objects.active = skinned[0]
    for o in skinned:
        o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.0015); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.0015, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    side_px = 4096 if SAMPLES > 24 else 2048
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES
    scene.render.threads_mode = "FIXED"; scene.render.threads = THREADS; scene.view_settings.view_transform = "Standard"
    scene.render.bake.margin = 8
    used = {m for o in skinned for m in o.data.materials}
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("glow", None), ("normal", None)):
        img = bpy.data.images.new(channel, side_px, side_px); img.colorspace_settings.name = "sRGB" if channel in ("colour",) else "Non-Color"
        undo = []
        for m in used:
            t = m.node_tree; b = t.nodes["Principled BSDF"]; tex = t.nodes.new("ShaderNodeTexImage"); tex.image = img; t.nodes.active = tex; undo.append((t, tex))
            if channel == "normal":
                continue
            e = t.nodes.new("ShaderNodeEmission"); out = t.nodes["Material Output"]
            if field and b.inputs[field].links:
                t.links.new(b.inputs[field].links[0].from_socket, e.inputs[0])
            else:
                v = b.inputs[field].default_value if field else (1. if m is TEAL else 0.)
                e.inputs[0].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
            t.links.new(e.outputs[0], out.inputs[0]); undo.append((t, e))
        bpy.ops.object.bake(type="NORMAL" if channel == "normal" else "EMIT")
        img.filepath_raw = os.path.join(OUT, channel + ".png"); img.file_format = "PNG"; img.save(); print("BAKED", channel, flush=True)
        for t, n in undo:
            t.nodes.remove(n)
        for m in used:
            m.node_tree.links.new(m.node_tree.nodes["Principled BSDF"].outputs[0], m.node_tree.nodes["Material Output"].inputs[0])
    # bones: a row down the middle of each ribbon, every point held by the two next to it
    for name, L, count, x in (("RibbonLong", 2.7, 12, -3), ("RibbonShort", 1.95, 9, 3)):
        arm = bpy.data.objects.new(name + "Rig", bpy.data.armatures.new(name + "Rig")); scene.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
        for i in range(count):
            b = arm.data.edit_bones.new(f"{name}{i:02d}"); b.head = (x, 0, -L*i/(count - 1)); b.tail = b.head + V((0, 0, .1))
        bpy.ops.object.mode_set(mode="OBJECT")
        o = bpy.data.objects[name]; groups = [o.vertex_groups.new(name=f"{name}{i:02d}") for i in range(count)]
        for v in o.data.vertices:
            q = min(max(-v.co.z/L, 0), 1)*(count - 1); i = min(int(q), count - 2)
            groups[i].add([v.index], 1 - (q - i), "ADD"); groups[i + 1].add([v.index], q - i, "ADD")
        o.parent = arm; o.modifiers.new("a", "ARMATURE").object = arm
    for o in done:
        o.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "sunspear.glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


if VIEW == "game":
    game()
    sys.exit()

# ---------------------------------------------------------------- the picture: sand, light, camera
vs, fs = [], []
bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1); bm.verts.index_update()
GRAIN = [v.co.copy() for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces]
def grain(p, s):
    b = len(vs); vs.extend(p + v*s for v in GRAIN[0]); fs.extend(tuple(i + b for i in f) for f in GRAIN[1])
def stream(path, count, spread, size=.0062):
    for _ in range(count):
        q = random.random(); w = spread*(.2 + math.sin(math.pi*q))*(1 if random.random() < .82 else 2.8)
        grain(V(path(q)) + V([random.gauss(0, w) for _ in range(3)]), size*random.uniform(.4, 1.7))
if VIEW != "small":
    stream(SWIRLS[0], 3600, .02); stream(SWIRLS[1], 4200, .02)
stream(lambda q: (0, 0, S.GLASS[1] + .13 - .28*q), 500, .008, .007)  # falls through the waist
for _ in range(2600):  # loose sand on the heap and round the sun
    a, r = random.random()*2*math.pi, .245*math.sqrt(random.random())
    grain(V((r*math.cos(a), r*math.sin(a), S.GLASS[1] - .125 - .47*max(r - .02, 0) + random.gauss(0, .004))), .0085*random.uniform(.5, 1.4))
for _ in range(900):
    a, q = random.random()*2*math.pi, random.random(); r = .03 + .17*q
    grain(V((r*math.cos(a), r*math.sin(a), S.GLASS[1] + .04 + .1*q + random.gauss(0, .008))), .008*random.uniform(.5, 1.4))
HEAD = True
add("Sand", vs, fs, SAND, sharp=180)

VIEWS = {"front": ((0, -12, 1.3), (0, 0, .69), 8.7, 800, 1700), "three": ((-6, -9.5, 3), (0, 0, .69), 8.7, 800, 1700), "side": ((12, -1, 1.3), (0, 0, .69), 8.7, 520, 1700),
         "back": ((3, 11, 2), (0, 0, .69), 8.7, 800, 1700), "head": ((-2.2, -11, 3.6), (0, 0, 3.1), 3.9, 1400, 1800), "hilt": ((-3, -10, 1.6), (0, 0, .5), 3.0, 1200, 1300),
         "small": ((-3, -11, 2.5), (0, 0, .69), 8.7, 150, 330)}
eye, look, size, w, h = VIEWS[VIEW]
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
turn = math.atan2(eye[0], -eye[1])  # the lights go round with the camera
def area(loc, size, power, col):
    l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = size, power, col
    o = bpy.data.objects.new("a", l); scene.collection.objects.link(o)
    x, y, z = loc; o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z)
    o.rotation_euler = (V((0, 0, 1.8)) - o.location).to_track_quat("-Z", "Y").to_euler()
area((-4, -5, 6), 3, 620, (1, .93, .82)); area((5, -2, 2), 2, 240, (1, .65, .35)); area((2, 5, 5), 3, 800, (.55, .7, 1)); area((-5, 1, -1), 3, 110, (.75, .6, 1))
glow = bpy.data.lights.new("sunlight", "POINT"); glow.energy, glow.color, glow.shadow_soft_size = 5, (1, .6, .2), .2
g = bpy.data.objects.new("sunlight", glow); g.location = S.head(0, -.5, S.GLASS[1] + .25); scene.collection.objects.link(g)
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; t = world.node_tree
co, sep, ramp = t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"), t.nodes.new("ShaderNodeValToRGB")
half = t.nodes.new("ShaderNodeMapRange"); half.inputs[1].default_value = -1
t.links.new(co.outputs["Generated"], sep.inputs[0]); t.links.new(sep.outputs[2], half.inputs[0]); t.links.new(half.outputs[0], ramp.inputs[0]); t.links.new(ramp.outputs[0], t.nodes["Background"].inputs[0])
e = ramp.color_ramp.elements; e[0].color, e[1].color = (.05, .025, .07, 1), (.7, .8, 1, 1)
e.new(.44).color = (.12, .06, .07, 1); e.new(.52).color = (.95, .55, .28, 1)
t.nodes["Background"].inputs[1].default_value = .85
r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
r.threads_mode = "FIXED"; r.threads = THREADS; r.film_transparent = True; scene.view_settings.view_transform = "Standard"
r.resolution_x, r.resolution_y, r.filepath = w, h, OUT
bpy.ops.render.render(write_still=True)

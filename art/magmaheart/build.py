"""Builds the axe Magma Heart: a basalt blade that broke into plates round a molten heart, hexagonal basalt columns as its
back, a haft of ropy lava. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/magmaheart/build.py -- <views> <out folder> [samples] [threads]
Views (with commas): front three back side head small, or game: magmaheart.glb with its skin (colour, rough, normal, glow), then check: pictures of that.
The dense stone is only baked from; the game gets light copies of the pieces. Axe space: grip at the origin, haft along Z, edge along +X."""
import math, os, random, sys
sys.path.insert(0, os.environ.get("SHAPELY", ""))
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import delaunay_2d_cdt
import shapely
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

VIEWS, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
random.seed(11)
RNG = np.random.default_rng(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


# ---------------------------------------------------------------- shapes, (x, z)
def curve(P, step=.05):
    """A smooth line through P; a point given twice is a corner."""
    out = []
    for i in range(len(P) - 1):
        a, b = np.array(P[i], float), np.array(P[i + 1], float)
        if (a == b).all():
            continue
        p = np.array(P[max(i - 1, 0)], float); q = np.array(P[min(i + 2, len(P) - 1)], float)
        n = max(int(np.linalg.norm(b - a)/step), 1)
        for k in range(n):
            t = k/n
            out.append(tuple(.5*(2*a + (b - p)*t + (2*p - 5*a + 4*b - q)*t*t + (3*a - p - 3*b + q)*t**3)))
    return out + [tuple(P[-1])]


HEART = (.66, 3.36)  # middle of the crater
# the cutting edge, from the toe down to the long beard, chipped twice
EDGE = curve([(1.72, 4.52), (1.72, 4.52), (2.08, 4.02), (2.24, 3.5), (2.24, 3.5), (2.17, 3.42), (2.17, 3.42), (2.28, 3.02), (2.24, 2.5), (2.24, 2.5), (2.15, 2.44), (2.15, 2.44), (2.1, 2.02), (1.86, 1.52), (1.5, 1.12), (1.5, 1.12)])
UNDER = curve([(1.5, 1.12), (1.5, 1.12), (1.56, 1.62), (1.4, 2.1), (1.06, 2.42), (.62, 2.5), (.5, 2.3), (.5, 2.3), (.3, 2.62), (-.12, 2.62), (-.12, 2.62)])
TOP = curve([(-.12, 4.0), (-.12, 4.0), (.16, 4.22), (.22, 4.7), (.16, 5.1), (-.02, 5.5), (-.02, 5.5), (.42, 5.22), (.78, 4.76), (.98, 4.22), (.98, 4.22), (1.14, 4.44), (1.14, 4.44), (1.3, 4.18), (1.72, 4.52), (1.72, 4.52)])
BLADE = Polygon([*TOP[:-1], *EDGE[:-1], *UNDER]).buffer(0)
edge_line = LineString(EDGE); rim_line = LineString([*UNDER, *TOP])


def jag(P, much, step=.16):
    """A crack: the line through P, broken into short straight pieces."""
    L = LineString(P); n = max(int(L.length/step), 1); out = []
    for i in range(n + 1):
        p = L.interpolate(i/n, True); q = L.interpolate(min(i/n + .01, 1), True); r = L.interpolate(max(i/n - .01, 0), True)
        d = np.array((q.x - r.x, q.y - r.y)); d /= np.linalg.norm(d) + 1e-9
        s = much*random.uniform(-1, 1)*(0 < i < n)
        out.append((p.x - d[1]*s, p.y + d[0]*s))
    return out


def crack(P, w0, w1):
    """A crack that narrows from w0 to w1 (half widths) along P."""
    n = len(P) - 1
    return unary_union([Polygon([*Point(P[i]).buffer(w0 + (w1 - w0)*i/n, 3).exterior.coords]).union(Point(P[i + 1]).buffer(w0 + (w1 - w0)*(i + 1)/n, 3)).convex_hull for i in range(n)])


C = np.array(HEART)
hole = Polygon([tuple(C + np.array((math.cos(a)*.37, math.sin(a)*.47))*(1 + .16*math.sin(3*a + 1) + .09*math.sin(7*a))) for a in np.linspace(0, 2*math.pi, 40, endpoint=False)])
RAYS = [[HEART, (1.1, 3.85), (1.62, 4.05), (2.12, 4.25)], [HEART, (1.25, 3.42), (1.72, 3.28), (2.4, 3.36)], [HEART, (1.12, 2.95), (1.5, 2.62), (2.3, 2.28)],
        [(1.5, 2.62), (1.62, 2.1), (1.78, 1.7), (1.7, 1.3)], [HEART, (.6, 4.05), (.5, 4.55), (.2, 5.3)], [HEART, (.3, 2.95), (.2, 2.5)], [HEART, (.86, 2.72), (.8, 2.3)]]
WIDE = [(.042, .005), (.028, .005), (.055, .012), (.022, .005), (.05, .005), (.026, .007), (.018, .005)]
TIES = [[(1.62, 4.05), (1.78, 3.66), (1.72, 3.28)], [(1.72, 3.28), (1.84, 2.9), (1.8, 2.48)], [(.5, 4.55), (.78, 4.42), (1.0, 4.3)],
        [(1.5, 2.62), (1.28, 2.36), (1.3, 2.1)]]
cracks = unary_union([crack(jag(L, .045), *w) for L, w in zip(RAYS, WIDE)] + [crack(jag(L, .035), .013, .007) for L in TIES])
HOT = cracks.union(hole)


# ---------------------------------------------------------------- materials
def material(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; N, L = t.nodes, t.links
    def node(kind, **kw):
        n = N.new("ShaderNode" + kind)
        for k, v in kw.items():
            setattr(n, k, v)
        return n
    def mix(a, c, fac, blend="MIX"):
        n = node("Mix", data_type="RGBA", blend_type=blend)
        for i, v in ((0, fac), (6, a), (7, c)):
            if hasattr(v, "links"):
                L.new(v, n.inputs[i])
            else:
                n.inputs[i].default_value = (*v, 1) if isinstance(v, tuple) else v
        return n.outputs[2]
    def span(v, a, b, c=0, d=1):
        n = node("MapRange"); L.new(v, n.inputs[0])
        for i, q in enumerate((a, b, c, d)):
            n.inputs[i + 1].default_value = q
        return n.outputs[0]
    def noise(scale, detail=4, stretch=None):
        n = node("TexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail
        L.new(node("TexCoord").outputs["Object"], n.inputs["Vector"])
        return n.outputs[0]
    return m, N["Principled BSDF"], L, node, mix, span, noise


def stone(name, col, edge, deep, rough, grain=.05, sheen=None):
    """Rock: worn pale edges, dark corners, pores, and it reddens where the vertex value `heat` says that lava is near."""
    m, b, L, node, mix, span, noise = material(name)
    ao = node("AmbientOcclusion", samples=8); ao.inputs["Distance"].default_value = .14
    cloud, fine = noise(2.6, 5), noise(34, 5)
    bev = node("Bevel", samples=6); bev.inputs["Radius"].default_value = .016
    geo = node("NewGeometry"); dot = node("VectorMath", operation="DOT_PRODUCT")
    L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
    c = mix(tuple(q*.65 for q in col), tuple(q*1.45 for q in col), span(cloud, .32, .68))
    if sheen:
        c = mix(c, sheen, span(noise(1.7, 2), .5, .72))
    c = mix(c, tuple(q*.45 for q in col), span(fine, .56, .72, 0, .8))
    c = mix(deep, c, span(ao.outputs["AO"], .3, .9))
    c = mix(c, edge, span(dot.outputs["Value"], .97, .80))
    heat = node("Attribute", attribute_name="heat").outputs["Fac"]
    c = mix(c, (.34, .035, .008), span(heat, .25, 1, 0, .85))
    L.new(c, b.inputs["Base Color"]); L.new(span(fine, .3, .7, rough - .08, rough + .1), b.inputs["Roughness"])
    bump = node("Bump"); bump.inputs["Strength"].default_value = grain*4; bump.inputs["Distance"].default_value = .012
    L.new(fine, bump.inputs["Height"]); L.new(bump.outputs[0], b.inputs["Normal"])
    ramp = node("ValToRGB"); L.new(heat, ramp.inputs[0]); e = ramp.color_ramp.elements
    e[0].position, e[0].color, e[1].color = .3, (0, 0, 0, 1), (.62, .07, .004, 1); e.new(.72).color = (.12, .008, .0, 1)
    L.new(ramp.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1
    return m


def lava(name, scale=4.5):
    """Molten rock: yellow where it is thin, orange, and a dark red crust that floats on it."""
    m, b, L, node, mix, span, noise = material(name)
    ramp = node("ValToRGB"); L.new(noise(scale, 4), ramp.inputs[0]); e = ramp.color_ramp.elements
    e[0].position, e[0].color = .3, (.2, .01, .002, 1); e[1].position, e[1].color = .72, (1, .74, .22, 1)
    e.new(.43).color = (.8, .085, .005, 1); e.new(.56).color = (1, .27, .02, 1)
    L.new(ramp.outputs[0], b.inputs["Base Color"]); L.new(ramp.outputs[0], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = 1; b.inputs["Roughness"].default_value = .7
    return m


BASALT = stone("basalt", (.03, .021, .031), (.2, .14, .17), (.004, .002, .005), .6)
GLASS = stone("obsidian", (.014, .008, .021), (.34, .24, .42), (.003, .002, .005), .27, .012, (.04, .016, .07))
ROPE = stone("rope", (.028, .019, .026), (.17, .11, .12), (.012, .006, .006), .55, .03)
WRAP = stone("wrap", (.05, .014, .011), (.2, .07, .04), (.012, .004, .003), .85, .06)
LAVA = lava("lava")


# ---------------------------------------------------------------- building
PIECE = {}  # name -> its dense objects


def add(piece, verts, faces, mat, sharp=32, heat=None):
    me = bpy.data.meshes.new(piece); me.from_pydata([tuple(v) for v in verts], [], faces); me.materials.append(mat); me.validate()
    a = me.attributes.new("heat", "FLOAT", "POINT")
    P = np.array(verts, float)
    a.data.foreach_set("value", np.zeros(len(P)) if heat is None else heat(P))
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    ob = bpy.data.objects.new(piece, me); scene.collection.objects.link(ob); PIECE.setdefault(piece, []).append(ob)
    return ob


def near(P):
    """How hot the stone is: 1 at a crack, 0 a little further away; hotter toward the heart."""
    d = shapely.distance(shapely.points(P[:, 0], P[:, 2]), HOT)
    r = np.hypot(P[:, 0] - C[0], P[:, 2] - C[1])
    return np.exp(-d/(.035 + .05*np.exp(-r/.8)))*np.clip(1.1 - r*.28, .35, 1)


def cells(count, box, tilt, stretch=1.):
    """Chipped faces: every point belongs to the nearest seed and lies on its tilted plane."""
    x0, z0, x1, z1 = box
    s = np.column_stack([RNG.uniform(x0, x1, count), RNG.uniform(z0, z1, count)]); g = RNG.normal(0, tilt, (count, 2)); j = RNG.uniform(-.5, .5, count)
    def at(x, z):
        d = (x[:, None] - s[None, :, 0])**2*stretch + (z[:, None] - s[None, :, 1])**2
        k = d.argmin(1)
        return (x - s[k, 0])*g[k, 0] + (z - s[k, 1])*g[k, 1] + j[k]*tilt*.08
    return at


big, small = cells(60, BLADE.bounds, .3), cells(520, BLADE.bounds, .42, 2.)
sat = lambda v: np.clip(v, 0, 1)


def thick(x, z, plate, lift, lean):
    """Half the thickness of the blade: a long hollow bevel to the cutting edge, a chipped crater wall round the heart."""
    P = shapely.points(x, z)
    de, dr, dp, dh = (shapely.distance(P, g) for g in (edge_line, rim_line, plate.boundary, hole))
    body = .235 - .05*sat((x - .3)/1.6)
    h = np.minimum(.012 + (body - .012)*sat(de/.85)**.85, body*(.22 + .78*sat(dr/.2)**.7))
    keen = sat(de/.3)
    wall = .15*np.exp(-((dh - .07)/.11)**2)*(.75 + .35*np.sin(np.arctan2(z - C[1], x - C[0])*7 + 1))
    h = h + (.2 + .5*big(x, z) + .25*small(x, z))*np.exp(-((x - .04)/.2)**2)*sat((z - 2.5)/.2)*sat((4.15 - z)/.25)  # the socket that holds the columns
    h = h + (lift + lean[0]*(x - plate.centroid.x) + lean[1]*(z - plate.centroid.y) + big(x, z)*.55 + small(x, z)*.16)*keen + wall
    h = h - (.05*(1 - sat(dp/.055))**2 + .02*(1 - sat(dp/.13)))*sat(de/.12)
    return np.maximum(h, .008)


def slab(piece, part, high, mat, step=.03, heat=None, loops=(.008, .022, .045, .08)):
    """A flat shape with thickness `high(x, z)` on both faces."""
    pts, edges = [], []
    def ring(r):
        L = LineString(r); n = max(int(L.length/step), 8); k = len(pts)
        pts.extend(V((p.x, p.y)) for p in (L.interpolate(i/n, True) for i in range(n))); edges.extend((k + i, k + (i + 1) % n) for i in range(n))
    for off in (0, *loops):
        g = part.buffer(-off, join_style=2) if off else part
        for p in getattr(g, "geoms", [g]):
            if isinstance(p, Polygon) and p.area > 1e-3:
                for r in (p.exterior, *p.interiors):
                    ring(r.coords)
    x0, z0, x1, z1 = part.bounds
    X, Z = np.meshgrid(np.arange(x0, x1, step), np.arange(z0, z1, step*.87)); X = X + (np.arange(X.shape[0])[:, None] % 2)*step/2
    keep = shapely.contains_xy(part.buffer(-max(loops, default=0) - step*.4), X.ravel(), Z.ravel())
    pts += [V(p) for p in np.column_stack([X.ravel()[keep], Z.ravel()[keep]]) + RNG.uniform(-.2, .2, (keep.sum(), 2))*step]
    W, _, F, *_ = delaunay_2d_cdt(pts, edges, [], 0, 1e-5)
    W = np.array([tuple(w) for w in W]); F = np.array(F); mid = W[F].mean(1)
    F = F[shapely.contains_xy(part, mid[:, 0], mid[:, 1])]
    n = len(W); front, back = high(W[:, 0], W[:, 1], 0), high(W[:, 0], W[:, 1], 1)
    verts = np.vstack([np.column_stack([W[:, 0], -front, W[:, 1]]), np.column_stack([W[:, 0], back, W[:, 1]])])
    count = {}
    for f in F.tolist():
        for a, b in zip(f, (*f[1:], f[0])):
            k = (min(a, b), max(a, b)); count[k] = count.get(k, 0) + 1
    faces = F.tolist() + (F[:, ::-1] + n).tolist() + [(a, b, b + n, a + n) for (a, b), c in count.items() if c == 1]
    return add(piece, verts, faces, mat, heat=heat)


def lump(piece, middle, size, mat, rough=.16, detail=5, heat=None, cut=None, seed=0):
    """A broken stone: a ball cut flat by random planes."""
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1)
    r = np.random.default_rng(seed); N = r.normal(size=(26, 3)); N /= np.linalg.norm(N, axis=1)[:, None]; D = r.uniform(1 - rough*2, 1, 26)
    P = np.array([v.co for v in bm.verts]); far = (P@N.T)/D; P = P/np.maximum(far.max(1), .8)[:, None]
    vs = P*np.array(size) + np.array(middle); fs = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free()
    return add(piece, vs, fs, mat, 24, heat)


def tube(piece, path, size, mat, around=8, flat=1., heat=None):
    P = [V(p) for p in path]; n = len(P); vs, fs = [], []
    for i, p in enumerate(P):
        way = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        out = V((p.x, p.y, 0)); out = (out - way*out.dot(way)).normalized() if out.length > 1e-4 else way.orthogonal().normalized()
        up = way.cross(out); r = size(i/(n - 1)) if callable(size) else size
        vs += [p + out*math.cos(2*math.pi*k/around)*r*flat + up*math.sin(2*math.pi*k/around)*r for k in range(around)]
    fs = [(i*around + k, i*around + (k + 1) % around, (i + 1)*around + (k + 1) % around, (i + 1)*around + k) for i in range(n - 1) for k in range(around)]
    return add(piece, vs, fs + [tuple(range(around)), tuple(range(len(vs) - around, len(vs)))], mat, 40, heat)


def column(piece, foot, way, length, r, mat, turn=0., heat=None):
    """A basalt column: six sides, joints across it, a chipped slanted end."""
    way = V(way).normalized(); a = V((0, 1, 0)); b = way.cross(a).normalized(); a = b.cross(way)
    ts = sorted({0, *np.arange(0, length, .03), *(length - q for q in (.0, .012, .03))}); vs, fs, m = [], [], 6*5
    joints = [random.uniform(.25, .95)*length for _ in range(2)]; slant = (random.uniform(-.35, .35), random.uniform(-.35, .35))
    hexa = [V((math.cos(math.pi*k/3 + turn), math.sin(math.pi*k/3 + turn)))*random.uniform(.94, 1.03) for k in range(6)]
    for t in ts:
        w = r*(1 - .05*max(0, 1 - min(abs(t - j) for j in joints)/.025) - .13*max(0, 1 - (length - t)/.03)**2)
        for k in range(6):
            for q in range(5):
                p = hexa[k].lerp(hexa[(k + 1) % 6], q/5)*w
                s = (slant[0]*p.x + slant[1]*p.y)*(t/length)**4
                vs.append(V(foot) + a*p.x + b*p.y + way*(t + s))
    for i in range(len(ts) - 1):
        fs += [(i*m + k, i*m + (k + 1) % m, (i + 1)*m + (k + 1) % m, (i + 1)*m + k) for k in range(m)]
    return add(piece, vs, fs + [tuple(range(m)), tuple(range((len(ts) - 1)*m, len(ts)*m))], mat, 24, heat)


# ---------------------------------------------------------------- the axe
plates = BLADE.difference(HOT)
arc = Point(HEART).buffer(1.02)  # outside of it the stone cooled fast and is glass
parts = sorted((q for q in getattr(plates, "geoms", [plates]) if q.area >= .004), key=lambda q: -q.area)
main = max(parts, key=lambda q: -q.distance(Point(0, 3)))  # the plate that sits on the haft
groups = [main] + [q for q in parts if q is not main][:6]
for part in parts:
    name = "Plate" + "ABCDEFG"[min(range(len(groups)), key=lambda i: (groups[i] is not part, groups[i].distance(part), groups[i].centroid.distance(part.centroid)))]
    lifts = [(RNG.uniform(-.018, .022), RNG.normal(0, .03, 2)) for _ in range(2)]
    outer = Point(part.centroid).distance(Point(HEART)) > 1.02
    slab(name, part, lambda x, z, s, part=part, lifts=lifts: thick(x, z, part, *lifts[s]), GLASS if outer else BASALT, heat=near)
# the lava under the plates, in three pieces from the heart outward: they heat up one after the other
bed = BLADE.buffer(-.05).intersection(cracks.buffer(.03))
bed = bed.union(hole.buffer(.03))
for i, (r0, r1) in enumerate(((0, .78), (.78, 1.22), (1.22, 9))):
    ring = bed.intersection(Point(HEART).buffer(r1)).difference(Point(HEART).buffer(r0)) if r0 else bed.intersection(Point(HEART).buffer(r1))
    for part in getattr(ring, "geoms", [ring]):
        if isinstance(part, Polygon) and part.area > 2e-3:
            slab(f"Vein{i + 1}", part, lambda x, z, s: np.maximum(np.minimum(.17, .004 + .15*sat(shapely.distance(shapely.points(x, z), edge_line)/.85)), .004), LAVA, .04, loops=())
lump("Heart", (HEART[0], 0, HEART[1]), (.325, .262, .41), LAVA, .2, 5, seed=5)
# the crust that floats on the heart: plates with glowing seams between them
rr = np.random.default_rng(9); sites = np.array([(math.sin(math.acos(1 - 2*(i + .5)/26))*math.cos(2.4*i), 1 - 2*(i + .5)/26, math.sin(math.acos(1 - 2*(i + .5)/26))*math.sin(2.4*i)) for i in range(26)])
sites = sites[:, [0, 1, 2]] + rr.normal(0, .12, (26, 3)); sites /= np.linalg.norm(sites, axis=1)[:, None]
bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1); P = np.array([v.co for v in bm.verts]); F = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free()
wob = P + .05*np.sin(P[:, [1, 2, 0]]*9) + .03*np.sin(P[:, [2, 0, 1]]*17); d = np.sort(np.linalg.norm(wob[:, None] - sites[None], axis=2), 1); seam = d[:, 1] - d[:, 0]
owner = np.linalg.norm(wob[:, None] - sites[None], axis=2).argmin(1); tilt = rr.uniform(-.03, .05, 26)
far = np.where(seam > .06, 1.05 + tilt[owner] + .05*sat((seam - .06)/.05)**.5, .9)
bare = np.isin(owner, (4, 11, 17, 22))  # here the crust is gone
add("Heart", P*np.where(bare, .9, far)[:, None]*np.array((.33, .27, .42)) + np.array((HEART[0], 0, HEART[1])), F, BASALT, 30, lambda Q: np.exp(-sat((seam - .06)/.2)*2.2)*.95)

# the back: basalt columns, longer toward the top
way = V((-1, 0, .42)).normalized(); up = way.cross(V((0, 1, 0))).normalized(); up = up if up.z > 0 else -up
R = .118
for row in range(-4, 6):
    for col in ((-.5, .5) if row % 2 else (-1, 0, 1)):
        long = .4 + .46*math.sin(math.pi*(row + 5)/13)**2 + random.uniform(-.06, .09) - .13*abs(col) + (.16 if (row, col) in ((3, .5), (1, -.5), (2, 0)) else 0)
        column("Back", V((.02 + .1*(1 - abs(col)), 0, 3.24)) + up*row*R*1.51 + V((0, 1, 0))*col*R*1.75, way, max(long, .22) + .12, R*.955, BASALT)
for col in (-.5, .5):
    tube("Vein1", [V((.05, col*.18, 3.27)) + up*q + way*.16 for q in np.linspace(-.6, .72, 9)], .085, LAVA, 6)
# broken stone where the columns grow out of the blade
for i in range(14):
    q = i//2/6
    lump("Back", (.12 + .05*math.sin(i*5), (.2 + .03*math.sin(i*3))*(1 if i % 2 else -1), 2.66 + 1.36*q), (.13 + .04*math.sin(i*7), .1, .15), BASALT, .28, 3, seed=100 + i)

# the haft: strands of ropy lava
twist = lambda q, k, r: (r*math.cos(2*math.pi*(q*4.2 + k/4)), r*math.sin(2*math.pi*(q*4.2 + k/4)))
for k in range(4):
    tube("Haft", [(*twist(q, k, .062), -1.95 + 5.85*q) for q in np.linspace(0, 1, 190)], lambda q: .068 + .006*math.sin(q*70 + k), ROPE, 10)
def ring_of_stone(z, r, h, n=7, seed=0):
    rr = random.Random(seed)
    for i in range(n):
        a = 2*math.pi*(i + rr.uniform(-.1, .1))/n
        lump("Haft", (math.cos(a)*r, math.sin(a)*r, z + rr.uniform(-.02, .02)), (r*.62, r*.62, h*rr.uniform(.85, 1.15)), BASALT, .25, 3, seed=seed + i)
ring_of_stone(2.36, .16, .17, 7, 40); ring_of_stone(2.1, .125, .08, 7, 60); ring_of_stone(-1.55, .13, .1, 7, 80)
for z0, z1 in ((-.78, .72), (1.25, 1.75)):  # wrapped where the hands hold it
    turns = (z1 - z0)/.105
    tube("Haft", [((.135 + .008*math.sin(q*31))*math.cos(2*math.pi*q*turns), (.135 + .008*math.sin(q*31))*math.sin(2*math.pi*q*turns), z0 + (z1 - z0)*q) for q in np.linspace(0, 1, int(turns*18))], .064, WRAP, 8, .42)
for k in range(3):  # the pommel: three short columns, the middle one longer
    a = 2*math.pi*k/3
    column("Haft", (.075*math.cos(a), .075*math.sin(a), -1.6), (.12*math.cos(a), .12*math.sin(a), -1), (.62, .42, .5)[k], .095, BASALT, a)

for name, obs in PIECE.items():
    n = sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)
    box = np.array([v.co for o in obs for v in o.data.vertices])
    print("MESH", name, n, box.min(0).round(3), box.max(0).round(3), flush=True)


# ---------------------------------------------------------------- the pictures
CAM = {"front": ((0, -12, 1.7), (.55, 0, 1.75), 7.9, 760, 1500), "three": ((-6, -10, 3.4), (.55, 0, 1.75), 7.9, 760, 1500), "back": ((4, 11, 2.6), (.55, 0, 1.75), 7.9, 760, 1500), "side": ((12, -1.5, 2), (.55, 0, 1.75), 7.9, 420, 1500),
       "head": ((-1.6, -11, 4.6), (.72, 0, 3.35), 4.7, 1500, 1600), "small": ((-3, -11, 2.5), (.55, 0, 1.75), 7.9, 170, 330)}


def pictures():
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam; cam.data.type = "ORTHO"
    rig = bpy.data.objects.new("rig", None); scene.collection.objects.link(rig)
    for loc, size, power, col in (((-4, -5, 6), 3, 760, (1, .95, .88)), ((5, -3, 1), 2, 260, (1, .72, .5)), ((2, 5, 5), 3, 900, (.6, .7, 1)), ((-5, 1, -1), 3, 160, (.75, .65, 1))):
        l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = size, power, col
        o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); o.parent = rig; o.location = loc
        o.rotation_euler = (V((0, 0, 2.4)) - o.location).to_track_quat("-Z", "Y").to_euler()
    world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; world.node_tree.nodes["Background"].inputs[0].default_value = (.5, .58, .72, 1); world.node_tree.nodes["Background"].inputs[1].default_value = .75
    r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
    r.threads_mode = "FIXED"; r.threads = THREADS; r.film_transparent = False; scene.view_settings.view_transform = "Standard"; r.use_persistent_data = True
    for view in VIEWS.split(","):
        eye, look, size, w, h = CAM[view]
        cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
        rig.rotation_euler.z = math.atan2(eye[0], -eye[1])
        r.resolution_x, r.resolution_y, r.filepath = w, h, os.path.join(OUT, view + ".png"); bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- the game: light copies, one skin baked from the dense stone
MOST = {"PlateA": 2600, "PlateB": 1200, "PlateC": 1500, "PlateD": 900, "PlateE": 1500, "PlateF": 900, "PlateG": 900, "Vein1": 1000, "Vein2": 700, "Vein3": 700, "Heart": 2600, "Back": 6000, "Haft": 7000}


def join(name, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    return obs[0]


def game():
    dense, light = [], []
    for name, obs in PIECE.items():
        turn = Matrix.Rotation(math.pi, 4, "Z")
        for o in obs:
            o.data.transform(turn)
        d = join(name + "_dense", obs); dense.append(d)
        o = d.copy(); o.data = d.data.copy(); scene.collection.objects.link(o); o.name = name; light.append(o)
        bpy.context.view_layer.objects.active = o
        flat = o.modifiers.new("f", "DECIMATE"); flat.decimate_type = "DISSOLVE"; flat.angle_limit = math.radians(1.5); flat.delimit = {"SHARP"}
        tri = o.modifiers.new("t", "TRIANGULATE")
        me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = me
        if len(me.polygons) > MOST[name]:
            m = o.modifiers.new("d", "DECIMATE"); m.ratio = MOST[name]/len(me.polygons)
            me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = me
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(40)); me.uv_layers.new(name="UVMap")
        box = np.array([v.co for v in me.vertices])
        print("GAME", name, len(me.polygons), "middle", ((box.min(0) + box.max(0))/2).round(4), "size", (box.max(0) - box.min(0)).round(3), flush=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in light:
        o.select_set(True)
    bpy.context.view_layer.objects.active = light[0]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.0015); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.0015, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    px = 4096 if SAMPLES > 24 else 2048
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.render.threads_mode = "FIXED"; scene.render.threads = THREADS
    scene.view_settings.view_transform = "Standard"; scene.render.bake.margin = 8
    skin = bpy.data.materials.new("skin"); skin.use_nodes = True; tex = skin.node_tree.nodes.new("ShaderNodeTexImage"); skin.node_tree.nodes.active = tex
    for o in light:
        o.data.materials.clear(); o.data.materials.append(skin)
        o.visible_diffuse = o.visible_glossy = o.visible_shadow = o.visible_transmission = False
    for m in bpy.data.materials:
        if m is not skin:
            for n in m.node_tree.nodes:
                if n.type == "AMBIENT_OCCLUSION":
                    n.only_local = True
    for channel, field in (("colour", "Base Color"), ("rough", "Roughness"), ("glow", None), ("normal", None)):
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"; tex.image = img
        if channel != "normal":
            for m in bpy.data.materials:
                if m is skin or not m.use_nodes:
                    continue
                t = m.node_tree; b = t.nodes["Principled BSDF"]; e = t.nodes.new("ShaderNodeEmission")
                if field and b.inputs[field].links:
                    t.links.new(b.inputs[field].links[0].from_socket, e.inputs[0])
                elif field:
                    v = b.inputs[field].default_value; e.inputs[0].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
                elif m is LAVA:
                    e.inputs[0].default_value = (1, 1, 1, 1)
                else:
                    a = t.nodes.new("ShaderNodeAttribute"); a.attribute_name = "heat"; g = t.nodes.new("ShaderNodeMapRange")
                    g.inputs[1].default_value, g.inputs[2].default_value = .3, 1; t.links.new(a.outputs["Fac"], g.inputs[0]); t.links.new(g.outputs[0], e.inputs[0])
                t.links.new(e.outputs[0], t.nodes["Material Output"].inputs[0])
        else:
            for m in bpy.data.materials:
                if m is not skin and m.use_nodes:
                    m.node_tree.links.new(m.node_tree.nodes["Principled BSDF"].outputs[0], m.node_tree.nodes["Material Output"].inputs[0])
        for d, o in zip(dense, light):
            bpy.ops.object.select_all(action="DESELECT"); d.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active = o
            bpy.ops.object.bake(type="NORMAL" if channel == "normal" else "EMIT", use_selected_to_active=True, cage_extrusion=.02, max_ray_distance=.06, use_clear=False)
        img.filepath_raw = os.path.join(OUT, channel + ".png"); img.file_format = "PNG"; img.save(); print("BAKED", channel, flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "game.blend"))
    for o in light:
        o.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for o in light:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "magmaheart.glb"), use_selection=True, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


if VIEWS == "game":
    game()
elif VIEWS == "check":  # the light pieces with their baked skin
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, "game.blend")); scene = bpy.context.scene
    t = bpy.data.materials["skin"].node_tree; b = t.nodes["Principled BSDF"]
    for n, kind, to in (("colour", "sRGB", "Base Color"), ("rough", "Non-Color", "Roughness"), ("normal", "Non-Color", "Normal"), ("glow", "Non-Color", "Emission Strength")):
        i = t.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(os.path.join(OUT, n + ".png")); i.image.colorspace_settings.name = kind; o = i.outputs[0]
        if n == "normal":
            nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(o, nm.inputs["Color"]); o = nm.outputs[0]
        if n == "colour":
            t.links.new(o, b.inputs["Emission Color"])
        t.links.new(o, b.inputs[to])
    for o in list(scene.objects):
        if o.name.endswith("_dense"):
            bpy.data.objects.remove(o)
        else:
            o.visible_diffuse = o.visible_glossy = o.visible_shadow = True; o.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
    VIEWS = "head,three,back"; pictures()
else:
    pictures()

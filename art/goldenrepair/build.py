"""Builds the axe Golden Repair: a porcelain crescent with curled horns, painted in cobalt, broken into eleven shards that
a golden lattice holds together, on a haft of cobalt glaze. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/goldenrepair/build.py -- <views> <out folder> [samples] [threads]
Views (with commas): front three back side head small open, or game: goldenrepair.glb with its skin (colour, rough, metal, normal, glow), then check: pictures of that.
The dense pieces are only baked from; the game gets light copies. Axe space: grip at the origin, haft along Z, edge along +X."""
import hashlib, math, os, random, sys
sys.path.insert(0, os.environ.get("SHAPELY", ""))
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import delaunay_2d_cdt
import shapely
from shapely.geometry import LineString, MultiLineString, Point, Polygon
from shapely.ops import unary_union

VIEWS, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 3
random.seed(7)
RNG = np.random.default_rng(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
sat = lambda v: np.clip(v, 0, 1)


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


# the great crescent: its horns curl in like the handles of a vase, the upper one is larger
EDGE = curve([(.2, 5.02), (.2, 5.02), (.3, 5.42), (.72, 5.74), (1.3, 5.6), (1.86, 5.05), (2.24, 4.3), (2.38, 3.5), (2.28, 2.7), (1.96, 1.96), (1.5, 1.44), (1.02, 1.22), (.66, 1.36), (.52, 1.7), (.52, 1.7)])
INNER = curve([(.52, 1.7), (.52, 1.7), (.78, 1.62), (1.08, 1.8), (1.2, 2.14), (1.06, 2.5), (.74, 2.76), (.3, 2.97), (.3, 2.97)]) + curve([(.3, 3.83), (.3, 3.83), (.72, 4.04), (1.06, 4.32), (1.16, 4.72), (.98, 5.08), (.66, 5.2), (.4, 5.12), (.2, 5.02), (.2, 5.02)])
# the hook behind the haft
EDGE2 = curve([(-.86, 4.86), (-.86, 4.86), (-1.14, 4.42), (-1.24, 3.86), (-1.14, 3.3), (-.86, 2.84), (-.5, 2.52), (-.5, 2.52)])
INNER2 = curve([(-.5, 2.52), (-.5, 2.52), (-.56, 2.84), (-.48, 3.02), (-.3, 3.08), (-.3, 3.08)]) + curve([(-.3, 3.72), (-.3, 3.72), (-.52, 3.8), (-.72, 4.08), (-.76, 4.46), (-.86, 4.86), (-.86, 4.86)])
HEAD = [Polygon([*EDGE[:-1], *INNER[:-1]]).buffer(0), Polygon([*EDGE2[:-1], *INNER2[:-1]]).buffer(0)]
BLADE = unary_union(HEAD)
edge_line, rim_line = MultiLineString([EDGE[8:-8], EDGE2[4:-4]]), MultiLineString([INNER, INNER2, EDGE[:9], EDGE[-9:]])


def jag(P, much, step=.16):
    """A crack: the line through P, broken into short straight pieces."""
    L = LineString(P); n = max(int(L.length/step), 1); out = []
    for i in range(n + 1):
        p = L.interpolate(i/n, normalized=True); q = L.interpolate(min(i/n + .01, 1), normalized=True); r = L.interpolate(max(i/n - .01, 0), normalized=True)
        d = np.array((q.x - r.x, q.y - r.y)); d /= np.linalg.norm(d) + 1e-9
        s = much*random.uniform(-1, 1)*(0 < i < n)
        out.append((p.x - d[1]*s, p.y + d[0]*s))
    return out


def crack(P, w0, w1):
    """A crack that narrows from w0 to w1 (half widths) along P."""
    n = len(P) - 1
    return unary_union([Polygon([*Point(P[i]).buffer(w0 + (w1 - w0)*i/n, 3).exterior.coords]).union(Point(P[i + 1]).buffer(w0 + (w1 - w0)*(i + 1)/n, 3)).convex_hull for i in range(n)])


BLOW = (2.14, 4.5)  # here the axe was struck: the missing corner is solid gold and the cracks run out from it
RAYS = [[BLOW, (1.72, 4.62), (1.3, 4.5), (.9, 4.1)], [BLOW, (1.7, 4.0), (1.2, 3.72), (.7, 3.82), (.1, 3.6)], [BLOW, (1.98, 3.86), (1.66, 3.2), (1.5, 2.7), (1.05, 2.3)],
        [(1.86, 3.6), (2.1, 3.36), (2.5, 3.3)], [(1.66, 3.2), (1.2, 3.12), (.74, 3.22), (.1, 3.0)], [(1.5, 2.7), (1.8, 2.42), (2.3, 2.2)], [(.94, 1.9), (1.2, 1.62), (1.5, 1.2)], [(.9, 4.95), (1.02, 5.3), (1.2, 5.8)],
        [(-1.4, 3.5), (-.9, 3.62), (-.5, 3.46), (-.1, 3.5)]]
WIDE = [(.05, .03), (.055, .028), (.055, .028), (.03, .024), (.034, .024), (.034, .024), (.03, .024), (.028, .026), (.03, .028)]
cracks = unary_union([crack(jag(L, .04), *w) for L, w in zip(RAYS, WIDE)] + [Polygon([(2.5, 4.86), (1.98, 4.8), (1.8, 4.6), (1.86, 4.34), (2.1, 4.1), (2.5, 4.02)])])
SEAM = BLADE.intersection(unary_union([cracks, rim_line.buffer(.042), edge_line.buffer(.034)]))
SHARDS = sorted((q for q in BLADE.difference(SEAM).geoms if q.area > .004), key=lambda q: -q.area)
main, crumbs = SHARDS[:11], SHARDS[11:]
print("SHARDS", [round(q.area, 2) for q in SHARDS])


# ---------------------------------------------------------------- the painting: brush strokes, kept as a distance field
def stroke(P, w):
    """A brush stroke: thin, full after a third, thin again."""
    P = curve([P[0], *P, P[-1]], .03); n = len(P) - 1; r = [max(w*math.sin(math.pi*(i/n)**.62)**.8, .004) for i in range(n + 1)]
    return unary_union([Point(P[i]).buffer(r[i], 5).union(Point(P[i + 1]).buffer(r[i + 1], 5)).convex_hull for i in range(n)])


def scroll(x, z, size, turn, side=1, w=.055, rounds=1.35, tail=None):
    """A cloud scroll: a curl with a long tail."""
    P = [(x + size*(1 - .8*t)*math.cos(turn + side*t*rounds*2*math.pi), z + size*(1 - .8*t)*math.sin(turn + side*t*rounds*2*math.pi)) for t in np.linspace(0, 1, 15)]
    return stroke(([tail] if tail else []) + P, w)


band = edge_line.buffer(.4)
line = edge_line.buffer(.5).difference(edge_line.buffer(.462))
BRUSH = [scroll(1.42, 3.5, .3, 2.6, -1, .062, 1.4, (.62, 3.2)), scroll(1.0, 3.42, .15, .4, 1, .036), scroll(1.52, 2.9, .17, 1.2, 1, .042, 1.3, (1.72, 3.3)), scroll(1.36, 4.2, .2, -2.2, 1, .046, 1.3, (.86, 3.86)),
         scroll(1.44, 2.32, .17, 2.4, -1, .044, 1.3, (1.5, 2.78)), scroll(1.4, 4.92, .19, -1.2, -1, .046, 1.3, (1.44, 4.42)), scroll(1.02, 2.86, .12, 3.4, 1, .032), scroll(.62, 3.52, .13, 1.4, -1, .034),
         stroke([(.5, 2.9), (.85, 2.78), (1.15, 2.62)], .036), stroke([(.45, 3.98), (.76, 3.96), (1.02, 4.08)], .034), scroll(-.7, 3.4, .13, .4, -1, .036), scroll(-.72, 3.86, .1, 2.4, 1, .03),
         *(Point(p).buffer(r) for p, r in (((1.12, 3.86), .035), ((1.2, 3.92), .024), ((.86, 3.62), .03), ((1.72, 2.62), .028), ((1.66, 4.62), .03), ((1.2, 3.3), .028)))]
waves = unary_union([Point(p.x, p.y).buffer(.2).difference(Point(p.x, p.y).buffer(.165)).union(Point(p.x, p.y).buffer(.115).difference(Point(p.x, p.y).buffer(.085))) for g in edge_line.geoms for p in (g.interpolate(d) for d in np.arange(0, g.length, .3))])
painting = unary_union(BRUSH).difference(edge_line.buffer(.52)).union(line)
X0, Z0, X1, Z1 = -1.4, 1.0, 2.6, 6.0
PX = 170
NEAR = BLADE.buffer(.03); shapely.prepare(NEAR)


def field(name, shape):
    """A picture of the distance to the shape's border: over one half inside it, under one half outside; 0.1 studs reach."""
    w, h = int((X1 - X0)*PX), int((Z1 - Z0)*PX)
    x, z = np.meshgrid(X0 + (np.arange(w) + .5)/PX, Z0 + (np.arange(h) + .5)/PX); x, z = x.ravel(), z.ravel()
    kept = os.path.join(OUT, f"{name}-{hashlib.md5(shape.wkb).hexdigest()[:8]}-{PX}.npy")
    if os.path.exists(kept):
        d = np.load(kept)
    else:
        on = shapely.contains_xy(NEAR, x, z); d = np.full(len(x), -1.); x, z = x[on], z[on]  # only the head is painted
        far = shapely.distance(shape.boundary, shapely.points(x, z)); d[on] = np.where(shapely.contains_xy(shape, x, z), far, -far); np.save(kept, d)
    v = sat(.5 + d*5).reshape(h, w).astype(np.float32); img = bpy.data.images.new(name, w, h, float_buffer=True); img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.dstack([v, v, v, np.ones_like(v)]).ravel()); img.pack()
    return img


PAINT, BAND, WAVE = field("paint", painting), field("band", band), field("wave", waves)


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


def picture(node, L, img):
    uv = node("UVMap", uv_map="plan"); n = node("TexImage", image=img, extension="EXTEND"); L.new(uv.outputs[0], n.inputs[0])
    return n.outputs[0]


def porcelain(name, painted=True, base=(.64, .625, .575)):
    """White glaze over a cobalt painting that is darker where the brush stopped, with a hair-fine net of old cracks."""
    m, b, L, node, mix, span, noise = material(name)
    cloud, fine = noise(1.4, 3), noise(9, 3)
    c = mix(tuple(q*.9 for q in base), base, span(cloud, .35, .65))
    if painted:
        brush, band, wave = (picture(node, L, i) for i in (PAINT, BAND, WAVE))
        blue = mix((.007, .02, .18), (.025, .075, .4), span(brush, .56, .74))       # pools dark at its border
        blue = mix(blue, (.008, .02, .17), span(fine, .58, .75, 0, .6))
        c = mix(c, (.24, .31, .5), span(brush, .2, .5, 0, .45))                        # the glaze carries a little colour out
        c = mix(c, blue, span(brush, .47, .53))
        deep = mix((.016, .05, .32), (.005, .014, .125), span(cloud, .38, .62))
        deep = mix(deep, (.06, .15, .56), span(wave, .46, .56, 0, .7))
        c = mix(c, deep, span(band, .47, .53))
    ao = node("AmbientOcclusion", samples=6); ao.inputs["Distance"].default_value = .1; ao.only_local = True
    c = mix((.2, .15, .1), c, span(ao.outputs["AO"], .15, .7))
    vor = node("TexVoronoi", feature="DISTANCE_TO_EDGE"); vor.inputs["Scale"].default_value = 6.5; L.new(node("TexCoord").outputs["Object"], vor.inputs["Vector"])
    c = mix((.36, .33, .3), c, span(vor.outputs[0], 0, .012, .55, 1))
    L.new(c, b.inputs["Base Color"]); L.new(span(fine, .3, .7, .1, .2), b.inputs["Roughness"]); b.inputs["Coat Weight"].default_value = .5
    bump = node("Bump"); bump.inputs["Strength"].default_value = .12; bump.inputs["Distance"].default_value = .02
    L.new(cloud, bump.inputs["Height"]); L.new(bump.outputs[0], b.inputs["Normal"])
    return m


def metal(name, col, dark, rough=.26, glow=0.):
    """Poured gold: uneven, dark in the corners; `glow` marks the part that lights up in the game."""
    m, b, L, node, mix, span, noise = material(name)
    ao = node("AmbientOcclusion", samples=6); ao.inputs["Distance"].default_value = .12
    fine = noise(7, 3); c = mix(tuple(q*.84 for q in col), col, span(fine, .35, .6)); c = mix(dark, c, span(ao.outputs["AO"], .3, .85))
    L.new(c, b.inputs["Base Color"]); L.new(span(fine, .3, .7, rough - .06, rough + .1), b.inputs["Roughness"]); b.inputs["Metallic"].default_value = 1
    bump = node("Bump"); bump.inputs["Strength"].default_value = .2; bump.inputs["Distance"].default_value = .012
    L.new(fine, bump.inputs["Height"]); L.new(bump.outputs[0], b.inputs["Normal"]); m["glow"] = glow
    return m


def glaze(name, col, light, rough=.16):
    m, b, L, node, mix, span, noise = material(name)
    c = mix(col, light, span(noise(3.2, 4, None), .42, .7)); ao = node("AmbientOcclusion", samples=6); ao.inputs["Distance"].default_value = .1
    L.new(mix(tuple(q*.3 for q in col), c, span(ao.outputs["AO"], .3, .9)), b.inputs["Base Color"]); b.inputs["Roughness"].default_value = rough
    return m


WHITE, PLAIN = porcelain("white"), porcelain("plain", False)
GOLD, LINE = metal("gold", (.86, .53, .16), (.2, .075, .015)), metal("line", (1, .64, .2), (.42, .17, .03), .22, 1.)
COBALT, CORD = glaze("cobalt", (.008, .02, .15), (.022, .055, .33)), glaze("cord", (.012, .016, .05), (.03, .04, .11), .7)


# ---------------------------------------------------------------- building
PIECE = {}  # name -> its dense objects


def add(piece, verts, faces, mat, sharp=32):
    me = bpy.data.meshes.new(piece); me.from_pydata([tuple(v) for v in verts], [], faces); me.materials.append(mat); me.validate()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    uv = me.uv_layers.new(name="plan"); P = np.array([v.co for v in me.vertices]); at = np.zeros(len(me.loops), int); me.loops.foreach_get("vertex_index", at)
    uv.data.foreach_set("uv", np.column_stack([(P[at, 0] - X0)/(X1 - X0), (P[at, 2] - Z0)/(Z1 - Z0)]).astype(np.float32).ravel())
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    ob = bpy.data.objects.new(piece, me); scene.collection.objects.link(ob); PIECE.setdefault(piece, []).append(ob)
    return ob


def slab(piece, part, high, mat, step=.03, loops=(.008, .022, .045, .08)):
    """A flat shape with thickness `high(x, z)` on both faces."""
    pts, edges = [], []
    def ring(r):
        L = LineString(r); n = max(int(L.length/step), 8); k = len(pts)
        pts.extend(V((p.x, p.y)) for p in (L.interpolate(i/n, normalized=True) for i in range(n))); edges.extend((k + i, k + (i + 1) % n) for i in range(n))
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
    return add(piece, verts, faces, mat)


def tube(piece, path, size, mat, around=8, flat=1.):
    P = [V(p) for p in path]; n = len(P); vs, fs = [], []
    for i, p in enumerate(P):
        way = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        out = V((p.x, p.y, 0)); out = (out - way*out.dot(way)).normalized() if out.length > 1e-4 else way.orthogonal().normalized()
        up = way.cross(out); r = size(i/(n - 1)) if callable(size) else size
        vs += [p + out*math.cos(2*math.pi*k/around)*r*flat + up*math.sin(2*math.pi*k/around)*r for k in range(around)]
    fs = [(i*around + k, i*around + (k + 1) % around, (i + 1)*around + (k + 1) % around, (i + 1)*around + k) for i in range(n - 1) for k in range(around)]
    return add(piece, vs, fs + [tuple(range(around)), tuple(range(len(vs) - around, len(vs)))], mat, 40)


def lathe(piece, profile, mat, around=40, sharp=32, at=(0, 0, 0), flat=(1, 1)):
    """Turned on a wheel: (radius, height) pairs."""
    vs = [(at[0] + r*flat[0]*math.cos(2*math.pi*k/around), at[1] + r*flat[1]*math.sin(2*math.pi*k/around), at[2] + z) for r, z in profile for k in range(around)]
    n = len(profile)
    fs = [(i*around + k, i*around + (k + 1) % around, (i + 1)*around + (k + 1) % around, (i + 1)*around + k) for i in range(n - 1) for k in range(around)]
    return add(piece, vs, fs + [tuple(range(around)), tuple(range((n - 1)*around, n*around))], mat, sharp)


def body(x, z):
    """Half the thickness of the head: full like a vase in the middle, a hollow grind to the edge."""
    P = shapely.points(x, z); de, dr = shapely.distance(P, edge_line), shapely.distance(P, rim_line)
    grind = .014 + .13*sat(de/.44)**1.25 + .05*sat((de - .44)/.05) + .05*sat((de - .49)/.6)**.6
    return np.minimum(grind, .06 + .19*np.sqrt(sat(dr/.5)*(2 - sat(dr/.5))))


# ---------------------------------------------------------------- the axe
# the eleven shards, each set a hair higher or lower than its neighbour, as a mended pot has them
order = sorted(main, key=lambda q: Point(q.centroid).distance(Point(.1, 3.4)))
for part in main + crumbs:
    i = min(range(11), key=lambda i: (order[i] is not part, order[i].distance(part)))
    sit = [(RNG.uniform(-.012, .016), RNG.normal(0, .018, 2)) for _ in range(2)]
    def high(x, z, s, part=part, sit=sit):
        d = shapely.distance(shapely.points(x, z), part.boundary); de = shapely.distance(shapely.points(x, z), edge_line)
        lift, lean = sit[s]
        return np.maximum(body(x, z) + (lift + lean[0]*(x - part.centroid.x) + lean[1]*(z - part.centroid.y))*sat(de/.3) - .03*(1 - sat(d/.035))**2*sat(de/.1), .008)
    slab("Shard" + "ABCDEFGHIJK"[i], part, high, WHITE, .028)
CUT = LineString([(2.08 + .15*(1 - .85*t)*math.cos(2.2 - t*9), 4.46 + .15*(1 - .85*t)*math.sin(2.2 - t*9)) for t in np.linspace(0, 1, 40)])
for part in getattr(SEAM, "geoms", [SEAM]):
    if part.area > .002:
        slab("Seam", part, lambda x, z, s, part=part: body(x, z) + .034*np.sqrt(sat(shapely.distance(shapely.points(x, z), part.boundary)/.04)) + .002 - .03*sat(1.4 - shapely.distance(shapely.points(x, z), CUT)/.014), LINE, .022, loops=(.008, .02))

# the ring that carries the head, with a painted boss in it
C = V((0, 0, 3.4)); FACE = Matrix.Rotation(math.pi/2, 4, "X")
ring = [C + V((.53*math.cos(a), 0, .53*math.sin(a))) for a in np.linspace(0, 2*math.pi, 73)]
tube("Haft", ring, .1, GOLD, 14, 1.)
for k in range(12):  # beads on it
    a = 2*math.pi*(k + .5)/12
    for y in (-.1, .1):
        lathe("Haft", [(.045*math.sin(t), -.045*math.cos(t)) for t in np.linspace(.1, math.pi - .1, 9)], GOLD, 12, 60, (.53*math.cos(a), y, 3.4 + .53*math.sin(a)))
for s in (-1, 1):
    r = np.linspace(.4, .004, 26); prof = [(q, .06 + .2*math.sqrt(max(1 - (q/.44)**2, 0))) for q in r]
    o = lathe("Haft", prof, WHITE, 60, 50); o.data.transform(Matrix.Translation(C)@Matrix.Rotation(-s*math.pi/2 + math.pi, 4, "X"))
    petal = [V((.0, 0, 0)), V((.075, 0, .1)), V((.1, 0, .2)), V((.06, 0, .3)), V((0, 0, .355))]
    for k in range(6):  # a six-petalled flower inlaid in cobalt with a golden heart
        a = 2*math.pi*k/6; P = [(q.x*g, q.z) for g in (1, -1) for q in (petal if g > 0 else petal[::-1])]
        P = [(x*math.cos(a) - z*math.sin(a), x*math.sin(a) + z*math.cos(a) + 3.4) for x, z in P]
        f = Polygon(P).buffer(0).buffer(-.016)
        o = slab("Haft", f, lambda x, z, q, s=s: np.where(q == (s > 0), .066 + .2*np.sqrt(np.maximum(1 - (np.hypot(x, z - 3.4)/.44)**2, 0)), -.03), COBALT, .025, loops=(.01,))
    lathe("Haft", [(.075*math.sin(t), -.05*math.cos(t)) for t in np.linspace(.1, math.pi - .1, 9)], GOLD, 20, 60).data.transform(Matrix.Translation(C + V((0, s*.265, 0)))@FACE)


def claw(P, w, side=(-1, 1)):
    """A golden leaf that grips the head from the ring: broad at its root, hooked at its tip, with a ridge."""
    P = curve([P[0], *P, P[-1]], .04); n = len(P) - 1; r = [w*(1 - (i/n)**1.6)*(.72 + .28*math.sin(math.pi*min(i/n*2.2, 1))) + .006 for i in range(n + 1)]
    f = unary_union([Point(P[i]).buffer(r[i], 6).union(Point(P[i + 1]).buffer(r[i + 1], 6)).convex_hull for i in range(n)])
    mid = LineString(P)
    slab("Haft", f, lambda x, z, s: np.maximum(body(x, z)*(shapely.distance(shapely.points(x, z), BLADE) < .02), .1) + .012 + .85*np.minimum(shapely.distance(shapely.points(x, z), f.boundary), .12) - .022*(np.abs(shapely.distance(shapely.points(x, z), f.boundary) - .045) < .012), GOLD, .018, loops=(.012, .03, .045, .06))


claw([(.4, 3.78), (.72, 4.02), (1.06, 3.94), (1.3, 3.62)], .15); claw([(.4, 3.02), (.72, 2.82), (1.04, 2.92), (1.24, 3.2)], .14); claw([(.5, 3.4), (.76, 3.46), (1.02, 3.38)], .1)
claw([(-.42, 3.68), (-.64, 3.82), (-.92, 3.86), (-1.04, 4.1)], .1); claw([(-.42, 3.12), (-.64, 2.98), (-.86, 3.02)], .09)

# the haft: a slim baluster of cobalt glaze between golden collars
def swell(z):
    return .125 + .02*math.cos((z + .1)*1.9)
lathe("Haft", [(swell(z), z) for z in np.linspace(-1.75, 2.95, 95)], COBALT, 36)
def collar(z, r=.19, h=.12):
    lathe("Haft", [(.1, z - h), (r*.84, z - h), (r*.9, z - h*.72), (r*.8, z - h*.5), (r, z - h*.2), (r*1.04, z), (r, z + h*.2), (r*.8, z + h*.5), (r*.9, z + h*.72), (r*.84, z + h), (.1, z + h)], GOLD, 32, 40)
for z, r, h in ((2.72, .23, .2), (2.3, .185, .08), (.98, .19, .11), (-.92, .19, .11), (-1.66, .2, .12)):
    collar(z, r, h)
for k in range(3):  # a golden vine winds up between the collars
    tube("Haft", [((swell(z) + .012)*math.cos(2*math.pi*(k/3 + z*.62)), (swell(z) + .012)*math.sin(2*math.pi*(k/3 + z*.62)), z) for z in np.linspace(1.1, 2.22, 60)], lambda q: .008 + .012*math.sin(math.pi*q), LINE, 7)
turns = 1.7/.1  # cord where the hands hold it
tube("Haft", [((swell(z) + .02)*math.cos(2*math.pi*q*turns), (swell(z) + .02)*math.sin(2*math.pi*q*turns), z) for q in np.linspace(0, 1, int(turns*18)) for z in (-.8 + 1.66*q,)], .058, CORD, 8, .5)
# finial above the ring and a small vase as the pommel
collar(4.02, .17, .09); collar(4.42, .1, .04)
lathe("Haft", [(.1, 4.04), (.13, 4.1), (.165, 4.2), (.15, 4.31), (.085, 4.41), (.055, 4.52), (.03, 4.66), (.004, 4.74)], COBALT, 32, 50)
lathe("Haft", [(.1, -1.76), (.075, -1.84), (.12, -1.93), (.19, -2.05), (.2, -2.16), (.15, -2.32), (.1, -2.42), (.12, -2.47), (.004, -2.48)], COBALT, 36, 50)
collar(-2.42, .125, .05)


for name, obs in PIECE.items():
    n = sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)
    box = np.array([v.co for o in obs for v in o.data.vertices])
    print("MESH", name, n, box.min(0).round(3), box.max(0).round(3), flush=True)


# ---------------------------------------------------------------- the pictures
CAM = {"front": ((0, -12, 1.7), (.55, 0, 1.75), 7.9, 760, 1500), "three": ((-6, -10, 3.4), (.55, 0, 1.75), 7.9, 760, 1500), "back": ((4, 11, 2.6), (.55, 0, 1.75), 7.9, 760, 1500), "side": ((12, -1.5, 2), (.55, 0, 1.75), 7.9, 420, 1500),
       "head": ((-1.6, -11, 4.6), (.55, 0, 3.45), 4.7, 1500, 1600), "small": ((-3, -11, 2.5), (.55, 0, 1.75), 7.9, 170, 330), "open": ((-1.6, -11, 4.6), (.55, 0, 3.45), 4.7, 700, 750)}


def pictures():
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam; cam.data.type = "ORTHO"
    rig = bpy.data.objects.new("rig", None); scene.collection.objects.link(rig)
    for loc, size, power, col in (((-4, -5, 6), 3, 760, (1, .95, .88)), ((5, -3, 1), 2, 260, (1, .72, .5)), ((2, 5, 5), 3, 900, (.6, .7, 1)), ((-5, 1, -1), 3, 160, (.75, .65, 1))):
        l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = size, power, col
        o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); o.parent = rig; o.location = loc
        o.rotation_euler = (V((0, 0, 2.4)) - o.location).to_track_quat("-Z", "Y").to_euler()
    world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; world.node_tree.nodes["Background"].inputs[0].default_value = (.5, .58, .72, 1); world.node_tree.nodes["Background"].inputs[1].default_value = .75
    r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
    r.threads_mode = "FIXED"; r.threads = THREADS; r.film_transparent = False; r.resolution_percentage = 50 if SAMPLES < 16 else 100; scene.view_settings.view_transform = "Standard"; r.use_persistent_data = True
    for view in VIEWS.split(","):
        eye, look, size, w, h = CAM[view]
        for o in scene.objects:
            if o.name.startswith("Shard"):
                o.hide_render = view == "open"
        cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
        rig.rotation_euler.z = math.atan2(eye[0], -eye[1])
        r.resolution_x, r.resolution_y, r.filepath = w, h, os.path.join(OUT, view + ".png"); bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- the game: light copies, one skin baked from the dense pieces
MOST = {**{"Shard" + k: 800 for k in "ABCDEFGHIJK"}, "Seam": 5000, "Haft": 9000}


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
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(40)); me.uv_layers.remove(me.uv_layers["plan"]); me.uv_layers.new(name="UVMap")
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
    for channel, field in (("colour", "Base Color"), ("rough", "Roughness"), ("metal", "Metallic"), ("glow", None), ("normal", None)):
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
                else:
                    e.inputs[0].default_value = (*(m.get("glow", 0.),)*3, 1)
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
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "goldenrepair.glb"), use_selection=True, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


if VIEWS == "game":
    game()
elif VIEWS == "check":  # the light pieces with their baked skin
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, "game.blend")); scene = bpy.context.scene
    t = bpy.data.materials["skin"].node_tree; b = t.nodes["Principled BSDF"]
    for n, kind, to in (("colour", "sRGB", "Base Color"), ("rough", "Non-Color", "Roughness"), ("metal", "Non-Color", "Metallic"), ("normal", "Non-Color", "Normal"), ("glow", "Non-Color", "Emission Strength")):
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

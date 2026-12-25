"""The pieces of light and stone of Zero Second and their one picture. Everything has thickness, so nothing is a line from the side.
Frozen things are ice cyan with a hard edge; what lands is crimson with a white core. Places on the picture: SPOT."""
import math, os, random
import bpy
import numpy as np
from mathutils import Vector as V
from shapely.geometry import LineString, Point, Polygon
import shapes as S
from kit import add

PAINT = bpy.data.materials.new("paint")
# name -> (u from, v from, u to, v to), v counted from the top
SPOT = {"echo": (0, 0, .2, 1), "cold": (.21, .01, .99, .2), "hot": (.21, .22, .99, .41), "coldline": (.21, .43, .99, .5), "hotline": (.21, .52, .99, .59),
        "stone": (.21, .61, .59, .99), "coldstar": (.61, .61, .79, .79), "hotstar": (.81, .61, .99, .79)}
WIDE, PARTS = 2.6, 6  # radians a cut runs round the wielder, pieces it breaks into
ECHO = (-1.05, -1.7, 1.15, 6.25)  # the part of the sword that an echo shows: x from, z from, x to, z to


def spot(name, u, v):
    a, b, c, d = SPOT[name]
    return (a + (c - a)*u, 1 - (b + (d - b)*v))


def grid(piece, rows, uv):
    """A closed skin over `rows` of points (all of one length, each row goes once round)."""
    n = len(rows[0]); vs = [p for r in rows for p in r]
    fs = [(i*n + k, i*n + k + 1, (i + 1)*n + k + 1, (i + 1)*n + k) for i in range(len(rows) - 1) for k in range(n - 1)]
    add(piece, vs, fs, PAINT, 40, [uv(i/(len(rows) - 1), k/(n - 1)) for i in range(len(rows)) for k in range(n)], weld=False)


def depth(q):
    """How wide the cut is on its way: a long thin start, widest at two thirds, a short sharp end."""
    return .3*max(math.sin(math.pi*min(max(q, 0), 1)**1.45), 0)**.85 + .004


def cuts():
    """Slash: the cut in six parts that meet without a gap. Shard: the same six stretches of it, each run out to a point."""
    for name, before, after in (("Slash", 0, 1), ("Shard", -.22, 1.22)):
        for part in range(PARTS):
            def place(s, k, part=part):  # how far along the cut, how far in from its edge, how full it is there
                v = k/4 if k <= 4 else (8 - k)/4; w = math.sin(math.pi*s)**.7 if name == "Shard" else 1
                return min(max((part + before + s*(after - before))/PARTS, 0), 1), .3 + (v - .3)*w, v, w
            rows = []
            for i in range(9):
                row = []
                for k in range(9):  # once round the lens: 0..4 above, 4..8 below
                    q, deep, v, w = place(i/8, k); side = 1 if k <= 4 else -1
                    a = WIDE*(.5 - q); d = depth(q); r = 1 - d*deep
                    row.append(V((r*math.sin(a), -r*math.cos(a), side*.16*d*w*math.sin(math.pi*v)**.8 + .22*d*deep)))
                rows.append(row)
            grid(f"{name}{part + 1}", rows, lambda i, k: spot("cold", *place(i, k*8)[:2]))


def lines():
    """One long cut seen from outside, length 1 along z, widest a third from its start; also used short, as a splinter of a cut."""
    for kind, name in (("coldline", "Line"), ("hotline", "Scar")):
        rows = []
        for i in range(17):
            q = i/16; w = .5*max(math.sin(math.pi*q**.8), .0)**.6 + .002
            ring = [(1, 0), (.32, .3), (0, .42), (-.32, .3), (-1, 0), (-.32, -.3), (0, -.42), (.32, -.3), (1, 0)]
            rows.append([V((x*w, y*w, q - .5)) for x, y in ring])
        grid(name, rows, lambda i, k: spot(kind, i, abs(math.cos(k*math.pi))*.5*(1 if math.cos(k*math.pi) > 0 else -1) + .5))


def stars():
    for kind, name in (("coldstar", "Spark"), ("hotstar", "Flare")):
        P = [(math.sin(a)*r, math.cos(a)*r) for i in range(8) for a, r in [(i*math.pi/4, (1 if i % 4 == 0 else .62) if i % 2 == 0 else .15)]]
        vs = [V((0, -.13, 0)), V((0, .13, 0))] + [V((x, 0, z)) for x, z in P]
        fs = [(0, 2 + (i + 1) % 8, 2 + i) for i in range(8)] + [(1, 2 + i, 2 + (i + 1) % 8) for i in range(8)]
        add(name, vs, fs, PAINT, 40, [spot(kind, .5, .5)]*2 + [spot(kind, .5 + x/2, .5 - z/2) for x, z in P], weld=False)


def echo():
    """The sword as light: its outline with a ridge, three parts in one, back and front seen alike."""
    import shapely
    from shapely import affinity
    blade = Polygon(S.BLADE).buffer(0); parts = []
    span = [-9, *S.CUTS, 99]
    for k in range(3):
        lo, hi = span[k], span[k + 1]
        parts.append(affinity.translate(blade.intersection(Polygon([(-9, lo - 9*S.SLOPE), (9, lo + 9*S.SLOPE), (9, hi + 9*S.SLOPE), (-9, hi - 9*S.SLOPE)])), S.STEP[0]*k, S.STEP[1]*k))
    parts += [Polygon(S.GUARD).buffer(0), Polygon([(.12, .4), (.12, -1.4), (-.12, -1.4), (-.12, .4)])]
    x0, z0, x1, z1 = ECHO
    for P in parts:
        ring = list(P.simplify(.012).exterior.coords)[:-1]; n = len(ring); inner = P.buffer(-.07)
        for tri in shapely.constrained_delaunay_triangles(Polygon(ring)).geoms:
            t = [V((x, 0, z)) for x, z in list(tri.exterior.coords)[:3]]
            for side in (-1, 1):
                mid = sum(t, V())/3; h = min(P.exterior.distance(Point(mid.x, mid.z)), .07)*side
                vs = [*t, mid + V((0, h, 0))]; order = [(0, 1, 3), (1, 2, 3), (2, 0, 3)]
                add("Echo", vs, [o if side < 0 else o[::-1] for o in order], PAINT, 40, [spot("echo", (p.x - x0)/(x1 - x0), 1 - (p.z - z0)/(z1 - z0)) for p in vs], weld=False)


def stones():
    rng = random.Random(5)
    import bmesh
    for i in range(3):
        bm = bmesh.new()
        for _ in range(13):
            d = V((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized(); bm.verts.new(V((d.x*.5, d.y*.33, d.z*.42))*rng.uniform(.8, 1.1))
        bmesh.ops.convex_hull(bm, input=bm.verts); bm.verts.ensure_lookup_table()
        loose = [v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm, geom=loose, context="VERTS")
        vs, fs, uvs = [], [], []
        for f in bm.faces:  # every face has its own place on the stone picture
            o = len(vs); u, v = rng.uniform(.1, .7), rng.uniform(.1, .7); vs += [w.co.copy() for w in f.verts]; fs.append(tuple(range(o, o + len(f.verts))))
            uvs += [spot("stone", u + .1*math.cos(2.1*k), v + .1*math.sin(2.1*k)) for k in range(len(f.verts))]
        bm.free(); add(f"Stone{i + 1}", vs, fs, PAINT, 5, uvs, weld=False)


def noise(h, w, cells, rng):
    """Soft noise 0..1, `cells` = (down, across)."""
    a = rng.random((cells[0] + 2, cells[1] + 2)); y, x = np.linspace(0, cells[0], h), np.linspace(0, cells[1], w)
    yi, xi = y.astype(int), x.astype(int); fy, fx = y - yi, x - xi; fy, fx = (fy*fy*(3 - 2*fy))[:, None], (fx*fx*(3 - 2*fx))[None]
    g = lambda i, j: a[(yi + i)[:, None], (xi + j)[None]]
    return (g(0, 0)*(1 - fx) + g(0, 1)*fx)*(1 - fy) + (g(1, 0)*(1 - fx) + g(1, 1)*fx)*fy


def paint(folder, px=1024):
    """fx.png (colour and how solid) and fxglow.png (how much is light)."""
    rng = np.random.default_rng(4); pic, glow = np.zeros((px, px, 4)), np.zeros((px, px))
    pic[..., :3] = (.1, .6, .9)
    step = lambda x, a, b: (lambda t: t*t*(3 - 2*t))(np.clip((x - a)/(b - a), 0, 1))
    def put(name, colour, solid, shine):
        a, b, c, d = (round(q*px) for q in SPOT[name]); pic[b:d, a:c, :3], pic[b:d, a:c, 3], glow[b:d, a:c] = np.clip(colour, 0, 1), np.clip(solid, 0, 1), np.clip(shine, 0, 1)
    def room(name):
        a, b, c, d = (round(q*px) for q in SPOT[name]); return np.meshgrid((np.arange(c - a) + .5)/(c - a), (np.arange(d - b) + .5)/(d - b))
    ramp = lambda t, stops: np.stack([np.interp(t, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
    COLD = [(0, (.86, 1, 1)), (.1, (.62, .96, 1)), (.24, (.1, .72, 1)), (.5, (.03, .3, .72)), (.75, (.015, .06, .2)), (1, (.01, .02, .08))]
    HOT = [(0, (1, .96, .95)), (.16, (1, .7, .72)), (.32, (1, .1, .26)), (.55, (.75, .01, .24)), (.8, (.25, .005, .16)), (1, (.06, .003, .06))]
    for name, col in (("cold", COLD), ("hot", HOT)):
        u, v = room(name); h, w = u.shape; grain = noise(h, w, (26, 5), rng)*.6 + noise(h, w, (60, 9), rng)*.4
        put(name, ramp(np.clip(v + (grain - .5)*.16*step(v, .08, .3), 0, 1), col), (1 - step(v + (grain - .5)*.75, .5, .98))*.97, 1 - step(v, .3, .72))
    for name, col in (("coldline", COLD), ("hotline", HOT)):
        u, v = room(name); m = np.abs(v - .5)*2
        put(name, ramp(m*.62, col), 1 - step(m, .82, 1)*.5, 1 - step(m, .5, 1)*.6)
    for name, col in (("coldstar", COLD), ("hotstar", HOT)):
        u, v = room(name); r = np.hypot(u - .5, v - .5)*2; put(name, ramp(r*.55, col), 1 - step(r, .35, 1)*.8, 1 - r*.4)
    u, v = room("stone"); h, w = u.shape; g = noise(h, w, (9, 9), rng)*.5 + noise(h, w, (30, 30), rng)*.5
    put("stone", ramp(g, [(0, (.05, .065, .12)), (.6, (.13, .16, .24)), (1, (.27, .33, .43))]), np.ones_like(g), (g > .74)*.5)
    # the echo: a bright rim, a clear body that is a little fuller at the edge side, nothing at the hand
    x0, z0, x1, z1 = ECHO; u, v = room("echo"); X, Z = x0 + (x1 - x0)*u, z1 - (z1 - z0)*v
    edge = np.interp(Z, *zip(*[(z, x) for x, z in S.curve(S.EDGE)[::-1]])); back = np.interp(Z, *zip(*[(z, x) for x, z in S.curve(S.BACK)]))
    k = np.select([Z > S.CUTS[1] + S.SLOPE*X, Z > S.CUTS[0] + S.SLOPE*X], [2, 1], 0); X2 = X - S.STEP[0]*k
    t = np.clip((edge - X2)/np.maximum(edge - back, .05), 0, 1)  # 0 at the edge, 1 at the back
    on = Z > .75; star_ = np.hypot((X - S.GUARD_MID[0])/.9, (Z - S.GUARD_MID[1])/.7)
    t = np.where(on & (star_ > .55), t, np.clip(star_*1.1, 0, 1))
    solid = np.where(on & (star_ > .55), .92 - .62*step(t, .06, .5) + .3*step(t, .86, 1), .35 + .3*step(star_, .5, 1)); solid *= step(Z, -1.7, .4)*.9 + .1
    put("echo", ramp(t*.5, COLD), solid, 1 - step(t, .2, .9)*.6)
    for name, a in (("fx", pic), ("fxglow", np.dstack([glow]*3 + [np.ones_like(glow)]))):
        img = bpy.data.images.new(name, px, px, alpha=True); img.colorspace_settings.name = "sRGB" if name == "fx" else "Non-Color"
        img.alpha_mode = "STRAIGHT"; img.pixels.foreach_set(a[::-1].astype(np.float32).ravel()); img.filepath_raw = os.path.join(folder, name + ".png"); img.file_format = "PNG"; img.save()


def pieces():
    cuts(); lines(); stars(); echo(); stones()


def show(folder):
    """The picture on the pieces, for previews."""
    paint(folder); PAINT.use_nodes = True; t = PAINT.node_tree; b = t.nodes["Principled BSDF"]
    for name, sock in (("fx", "Base Color"), ("fxglow", "Emission Strength")):
        n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images[name]; t.links.new(n.outputs[0], b.inputs[sock])
        if name == "fx":
            t.links.new(n.outputs[0], b.inputs["Emission Color"]); t.links.new(n.outputs[1], b.inputs["Alpha"])

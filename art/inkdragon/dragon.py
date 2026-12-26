"""Builds the ink dragon of the Inkdragon's last blow: Head, Jaw (hinge at 0), Eyes and Body. The head looks along +Y, the body hangs along -Z with its back to -Y.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/inkdragon/dragon.py -- <view> <out.png> [samples] [threads]
Views: three side front top body, or game: <out> is then a folder for dragon.glb and its skin."""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.environ.get("SHAPELY", "")]
sys.dont_write_bytecode = True
import bmesh, bpy, openvdb
import numpy as np
from mathutils import Matrix, Vector as V
from shapely.geometry import Polygon

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
random.seed(3)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
source = open(os.path.join(HERE, "..", "sunspear", "build.py")).read()
part = lambda a, b: source[source.index(a):source.index(b)]
HEAD, PIECE = False, {}
exec(part("def metal(", "def plain(").replace("default_value = .02\n", "default_value = .09\n").replace("default_value = .16", "default_value = .7"))
exec(part("def plain(", "GOLD = metal("))
exec(part("def add(piece", "def rings(") + part("def tube(", "def ribbon("))


def brushed(name, col, edge, deep, stretch, much, line, rough=.34):
    """Wet ink: black, with the dry streaks of a brush along the way it was drawn, and jade where an edge is worn thin."""
    m = metal(name, col, edge, deep, rough); t = m.node_tree; b = t.nodes["Principled BSDF"]
    new = lambda k: t.nodes.new("ShaderNode" + k)
    where, scale, noise, ramp, mix = new("TexCoord"), new("Mapping"), new("TexNoise"), new("MapRange"), new("Mix")
    scale.inputs["Scale"].default_value = stretch; noise.inputs["Scale"].default_value = 1; noise.inputs["Detail"].default_value = 3; noise.inputs["Distortion"].default_value = .5
    t.links.new(where.outputs["Object"], scale.inputs[0]); t.links.new(scale.outputs[0], noise.inputs[0]); t.links.new(noise.outputs[0], ramp.inputs[0])
    for i, q in enumerate((.56, .72, 0, much)):
        ramp.inputs[i + 1].default_value = q
    mix.data_type = "RGBA"; old = b.inputs["Base Color"].links[0].from_socket
    t.links.new(ramp.outputs[0], mix.inputs[0]); t.links.new(old, mix.inputs[6]); mix.inputs[7].default_value = (*line, 1); t.links.new(mix.outputs[2], b.inputs["Base Color"])
    b.inputs["Metallic"].default_value = 0
    bump = [n for n in t.nodes if n.type == "BUMP"][0]; bump.inputs["Strength"].default_value = .3; bump.inputs["Distance"].default_value = .06
    t.links.new(noise.outputs[0], bump.inputs["Height"])
    return m


INK = brushed("ink", (.008, .012, .013), (.06, .3, .15), (.001, .002, .002), (5, .55, 5), .85, (.05, .2, .12))
LOCK = brushed("lock", (.01, .016, .016), (.09, .42, .2), (.002, .004, .004), (6, .5, 6), .9, (.05, .24, .13), .4)
SCALE = brushed("scale", (.008, .012, .013), (.06, .3, .15), (.001, .002, .002), (4, 4, .5), .8, (.05, .2, .12))
BELLY = brushed("belly", (.05, .12, .09), (.2, .6, .35), (.004, .012, .008), (4, 4, .5), .6, (.12, .4, .24), .45)
TOOTH = metal("tooth", (.62, .8, .55), (.9, 1, .75), (.05, .2, .08), .3); TOOTH.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0
JADE = plain("jade", (.35, 1, .16), .2, (.35, 1, .16), 2.5)
MOUTH = plain("mouth", (.05, .4, .1), .3, (.06, .55, .1), 1.)
_t = MOUTH.node_tree; _w, _s, _a, _m, _r = [_t.nodes.new("ShaderNode" + k) for k in ("TexCoord", "SeparateXYZ", "Math", "MapRange", "ValToRGB")]  # light deep in the throat, dark at the teeth
_a.operation = "ABSOLUTE"; _m.inputs[1].default_value = .2; _m.inputs[2].default_value = 2.6
for a, b in ((_w.outputs["Object"], _s.inputs[0]), (_s.outputs[1], _a.inputs[0]), (_a.outputs[0], _m.inputs[0]), (_m.outputs[0], _r.inputs[0]), (_r.outputs[0], _t.nodes["Principled BSDF"].inputs["Base Color"]), (_r.outputs[0], _t.nodes["Principled BSDF"].inputs["Emission Color"])):
    _t.links.new(a, b)
_r.color_ramp.elements[0].color, _r.color_ramp.elements[1].color = (.3, 1, .14, 1), (.004, .03, .015, 1); _r.color_ramp.elements.new(.45).color = (.03, .3, .07, 1)


# ---------------------------------------------------------------- sculpting with distances
def smin(a, b, k):
    h = np.clip(.5 + .5*(b - a)/k, 0, 1)
    return b*(1 - h) + a*h - k*h*(1 - h)


def cone(p, a, b, ra, rb, squash=(1, 1, 1)):
    s = np.array(squash); q = p/s; a, b = np.array(a)/s, np.array(b)/s; d = b - a
    t = np.clip(((q - a)@d)/(d@d), 0, 1)
    return np.linalg.norm(q - a - t[..., None]*d, axis=-1) - (ra + (rb - ra)*t)


def path(p, P, R, k=.12, squash=(1, 1, 1)):
    out = None
    for i in range(len(P) - 1):
        d = cone(p, P[i], P[i + 1], R[i], R[i + 1], squash); out = d if out is None else smin(out, d, k)
    return out


def sculpt(piece, field, low, high, step, mat, faces):
    low, high = np.array(low, float), np.array(high, float); n = np.ceil((high - low)/step).astype(int)
    g = np.stack(np.meshgrid(*[low[i] + np.arange(n[i])*step for i in range(3)], indexing="ij"), -1).astype(np.float32)
    whole = g.copy(); g[..., 0] = abs(g[..., 0])
    d = np.clip(field(g, whole), -4*step, 4*step).astype(np.float32)
    grid = openvdb.FloatGrid(4*step); grid.copyFromArray(d); grid.gridClass = openvdb.GridClass.LEVEL_SET
    pts, quads = grid.convertToQuads(0.)
    ob = add(piece, pts*step + low, [tuple(int(i) for i in q) for q in quads], mat, 180)
    m = ob.modifiers.new("less", "DECIMATE"); m.ratio = min(faces/(2*len(quads)), 1); m.use_symmetry = True; m.symmetry_axis = "X"
    return ob


def curve(P, n=12):
    P = [np.array(p, float) for p in P]; Q = [2*P[0] - P[1], *P, 2*P[-1] - P[-2]]; out = []
    for t in np.linspace(0, len(P) - 1.000001, n):
        i = int(t); f = t - i; a, b, c, d = Q[i:i + 4]
        out.append(.5*(2*b + (c - a)*f + (2*a - 5*b + 4*c - d)*f*f + (3*b - a - 3*c + d)*f**3))
    return out


def lock(piece, P, wide, flat=.4, mat=None, n=11, both=True, root=.55, more=0):
    """A lock of the mane: one stroke of the brush with two sharp edges, swells after its start and runs out to a point. `more`: thinner ones beside it."""
    line = [V(p) for p in curve(P, n)]; flat = min(flat, .8)
    for k in range(more):
        d = V((random.uniform(-.3, .3), random.uniform(-.2, .2), random.uniform(-.3, .3))); e = V([random.uniform(-.7, .7) for _ in range(3)]); a, z = V(P[0]), V(P[-1])
        lock(piece, [V(p) + d + e*(i/(len(P) - 1))**1.4 - (V(p) - a)*random.uniform(0, .25) for i, p in enumerate(P)], wide*random.uniform(.35, .55), flat, mat, n, both, root)
    A = 8; vs, side = [], None
    for i, p in enumerate(line):
        q = i/(n - 1); way = (line[min(i + 1, n - 1)] - line[max(i - 1, 0)]).normalized()
        out = V((p.x, 0, p.z - .3)) if piece != "Body" else V((p.x, p.y, 0))
        side = (way.cross(out) if side is None or side.length < .1 else side); side = (side - way*side.dot(way)).normalized(); up = side.cross(way)
        r = max(wide*(root + (1 - root)*math.sin(min(q*2.6, math.pi/2)))*(1 - q**1.9), .006)
        vs += [p + side*r*math.cos(t) + up*r*flat*(abs(math.sin(t))**1.5)*(1 if math.sin(t) > 0 else -.55) for t in (2*math.pi*k/A for k in range(A))]
    fs = [(i*A + k, i*A + (k + 1) % A, i*A + A + (k + 1) % A, i*A + A + k) for i in range(n - 1) for k in range(A)] + [tuple(range(A)), tuple(range(len(vs) - A, len(vs)))]
    for s in ((1, -1) if both else (1,)):
        add(piece, [(v.x*s, v.y, v.z) for v in vs], fs, mat or LOCK, 50)


def tooth(piece, at, tip, r, both=True, bend=(0, -.12, 0)):
    a, b = np.array(at, float), np.array(tip, float); c = (a + b)/2 - np.array(bend)
    for side in ((1, -1) if both else (1,)):
        tube(piece, [(x*side, y, z) for x, y, z in curve([a, c, b], 5)], lambda q: r*(1 - q*.93), TOOTH, 6)


lip = lambda y: -.22 + .16*np.sin(np.clip(y, -1, 5)*1.25) + .035*np.clip(y, 0, 5)  # the line of the closed mouth


def head(p, w):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    d = cone(p, (0, -1.5, .45), (0, .1, .55), 1.12, 1.12, (1.05, 1, .9))
    d = smin(d, cone(p, (0, .1, .35), (0, 3.6, .22), 1.0, .6, (1, 1, .88)), .5)  # snout
    d = smin(d, cone(p, (.34, 3.7, .4), (.36, 4.02, .36), .46, .36), .22)  # nose
    d = smin(d, path(p, [(.12, 3.4, .66), (.16, 2.2, .84), (.3, 1.1, 1.18)], [.13, .15, .1]), .2)  # two ridges down the nose
    d = smin(d, path(p, [(.42, 1.55, .98), (.86, .95, 1.22), (1.22, .1, 1.5), (1.5, -.9, 1.98)], [.15, .27, .27, .03]), .16)  # brow
    d = smin(d, path(p, [(.62, 2.6, .12), (1.02, 1.2, .12), (1.34, -.1, .16), (1.75, -1.5, .4)], [.1, .24, .34, .04]), .2)  # cheek
    d = smin(d, path(p, [(1.2, -.4, -.1), (1.7, -1.4, -.2), (2.15, -2.4, .06)], [.3, .18, .02]), .16)
    d = -smin(-d, cone(p, (.98, .74, .72), (1.5, 1.0, .7), .27, .4), .08)
    d = -smin(-d, cone(p, (.36, 4.22, .4), (.62, 4.0, .56), .12, .13), .06)  # nostril
    for i in range(4):  # folds behind the nose
        d = -smin(-d, path(p, [(.2, 3.15 - i*.36, .72 + i*.05), (.6, 3.0 - i*.36, .4), (.8, 3.1 - i*.36, .0)], [.0, .045, .0]), .06)
    return -smin(-d, z - lip(y), .07)


def jaw(p, w):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    d = path(p, [(1.02, -.9, -.2), (.86, .6, -.42), (.5, 2.4, -.36), (.26, 3.45, -.24)], [.42, .4, .36, .34], .3, (1, 1, .95))
    d = smin(d, cone(p, (0, .2, -.5), (0, 3.4, -.34), .46, .4, (1, 1, .7)), .3)
    d = smin(d, path(p, [(0, 3.2, -.5), (0, 3.7, -.82), (0, 3.62, -1.2)], [.26, .14, .02]), .2)  # chin
    d = -smin(-d, cone(p, (0, .2, .02), (0, 3.2, .1), .6, .24, (1, 1, .55)), .1)
    return np.maximum(d, z - lip(y) - .02)


sculpt("Head", head, (-2.6, -3.1, -1.2), (2.6, 4.8, 2.6), .05, INK, 5200)
sculpt("Jaw", jaw, (-1.8, -1.6, -1.6), (1.8, 4.2, .6), .05, INK, 1900)
# mouth: roof, tongue
tube("Head", curve([(0, -.6, -.28), (0, 1, -.06), (0, 2.6, -.02), (0, 3.5, -.1)], 8), lambda q: .62 - .3*q, MOUTH, 8, 1)
tube("Jaw", curve([(0, -.4, -.28), (0, 1.2, -.12), (0, 2.4, -.02), (0, 3.2, .16), (0, 3.6, .1)], 10), lambda q: (.36 - .1*q)*(1 - q**6*.9), MOUTH, 7, 1)
for i in range(9):
    y = 3.75 - i*.36; w = np.interp(y, [.6, 2.4, 3.9], [.9, .66, .42]); big = 1.9 if i == 1 else 1.25 if i in (4,) else .8 - i*.03
    tooth("Head", (w, y, lip(y) + .1), (w*.98, y - .08*big, lip(y) - .34*big), .1*big**.5)
    if i not in (0, 1, 2):
        tooth("Jaw", (w*.82, y - .18, lip(y) - .14), (w*.82, y - .24, lip(y) + .22), .075)
tooth("Jaw", (.36, 3.42, lip(3.4) - .14), (.42, 3.34, lip(3.4) + .62), .13)
# eyes: a slit of jade under the brow, pointed at both ends and slanting down to the nose
for side in (1, -1):
    U = np.linspace(-1, 1, 11); vs = []
    for r in (1, .6, 0):
        for up in (1, -1):
            vs += [(side*(1.07 + .13*(1 - r)*(1 - u*u) - .06*u), .8 + .42*u, .7 - .2*u + up*r*(.17 if up > 0 else .1)*(1 - abs(u)**1.7)) for u in U]
    n = len(U); row = lambda k, i: k*n + i
    add("Eyes", vs, [(row(a, i), row(a, i + 1), row(b, i + 1), row(b, i)) for a, b in ((0, 2), (2, 4), (1, 3), (3, 5)) for i in range(n - 1)], JADE)

# ---------------------------------------------------------------- horns, mane, beard, whiskers: strokes
lock("Head", [(.62, -.7, 1.3), (.95, -1.9, 2.3), (1.15, -3.5, 2.75), (1.05, -5.1, 3.5), (1.35, -6.3, 4.5)], .34, .8, n=16, root=.8)
lock("Head", [(1.05, -2.4, 2.45), (1.6, -3.3, 3.1), (1.8, -4.2, 4.0)], .19, .8, n=8, root=.8)
lock("Head", [(1.1, -4.0, 2.95), (.8, -4.8, 2.6), (.95, -5.8, 2.7)], .14, .8, n=8, root=.8)
for P, w in (([(0, .2, 1.5), (0, -1.1, 2.3), (0, -2.6, 2.4), (0, -4.0, 3.0)], .4), ([(.3, -.5, 1.4), (.5, -1.7, 2.0), (.55, -3.4, 1.9), (.4, -5.0, 2.5), (.7, -6.1, 2.4)], .5),
             ([(.8, -1.0, 1.1), (1.5, -2.2, 1.5), (1.7, -3.8, 1.2), (1.5, -5.2, 1.7), (1.9, -6.4, 1.6)], .55), ([(1.2, -1.0, .6), (2.1, -2.0, .8), (2.4, -3.5, .3), (2.2, -4.8, .7), (2.7, -5.9, .4)], .5),
             ([(1.2, -1.1, .1), (2.0, -2.1, -.1), (2.3, -3.4, -.7), (2.1, -4.7, -.5), (2.6, -5.6, -1.0)], .46), ([(1.0, -1.2, -.3), (1.6, -2.1, -.9), (1.7, -3.3, -1.5), (1.4, -4.4, -1.5), (1.7, -5.3, -2.1)], .42),
             ([(.6, -1.2, .9), (1.0, -2.7, 1.0), (1.2, -4.4, .5), (.9, -6.0, 1.0)], .55), ([(.9, -1.3, .2), (1.4, -2.8, -.2), (1.3, -4.4, -.6), (1.6, -5.8, -.2)], .5)):
    lock("Mane", P, w, .34, n=11, both=P[0][0] > 0, more=2)
lock("Head", [(.42, 4.0, .1), (1.3, 4.3, -.1), (2.2, 3.2, .3), (2.7, 1.4, -.3), (3.4, -.6, .3), (3.5, -2.6, -.2), (4.0, -4.2, .3)], .1, .9, n=26, root=.8)
for P, w in (([(0, 3.4, -.8), (0, 3.5, -1.5), (0, 2.9, -2.2), (0, 2.8, -3.0)], .24), ([(.25, 3.0, -.7), (.35, 2.8, -1.4), (.3, 2.1, -1.9), (.45, 1.7, -2.6)], .2), ([(.5, 2.0, -.7), (.7, 1.6, -1.3), (.65, .9, -1.7), (.85, .4, -2.3)], .2),
             ([(.95, .2, -.7), (1.3, -.5, -1.2), (1.3, -1.4, -1.5), (1.6, -2.2, -2.1)], .26)):
    lock("Jaw", P, w, .4, both=P[0][0] > 0, more=1)

# ---------------------------------------------------------------- body: hangs from 0, back to -Y
LONG = 26.
wide = lambda q: 1.42*np.interp(q, [0, .12, .35, .7, .9, 1], [.55, 1, .92, .56, .24, .02])
Q = np.linspace(0, 1, 66); A = 14
ring = lambda q, a, grow=1.: (wide(q)*grow*.86*math.sin(a), -wide(q)*grow*math.cos(a), -LONG*q)
add("Body", [ring(q, 2*math.pi*j/A) for q in Q for j in range(A)], [(i*A + j, i*A + (j + 1) % A, i*A + A + (j + 1) % A, i*A + A + j) for i in range(65) for j in range(A)], SCALE, 60)
for i in range(30):  # belly: overlapping plates
    a, b = i/33, (i + 1.35)/33; T = np.linspace(-.95, .95, 7)
    vs = [ring(q, math.pi + t, g) for q, g in ((a, 1.0), (b, 1.09), (b, .98)) for t in T]
    add("Body", vs, [(k*7 + j, k*7 + j + 1, k*7 + 8 + j, k*7 + 7 + j) for k in range(2) for j in range(6)], BELLY, 30)
for i in range(24):  # the mane goes on down the back
    q = .015 + i*.039; w = wide(q); t = 1 - .45*q; s = .22*(-1)**i
    lock("Body", [(0, -w*.85, -LONG*q), (s*.6, -w - .75*t, -LONG*q - .55*t), (s, -w - .95*t, -LONG*q - 1.5*t), (s*1.6, -w - 1.5*t, -LONG*q - 2.5*t)], .36*t, .36, n=8, both=False)
for i in range(6):  # wisps at the sides
    q = .1 + i*.13; w = wide(q)
    lock("Body", [(w*.7, 0, -LONG*q), (w + .5, .1, -LONG*q - 1.0), (w + .5, -.3, -LONG*q - 2.2), (w + 1.1, 0, -LONG*q - 3.4)], .26, .36, n=9)
for a, b, L in ((0, -.9, 4.2), (.7, .1, 3.8), (.35, .8, 3.4), (.4, -.5, 4.6)):  # tail: a brush
    lock("Body", [(a*.1, b*.1, -LONG*.93), (a*.9, b*.8, -LONG*.93 - L*.35), (a*.9, b*.9, -LONG*.93 - L*.7), (a*1.5, b*1.6, -LONG*.93 - L)], .34, .4, n=9, both=a > 0)

for k in ("Head", "Jaw"):  # a shorter, higher snout
    for o in PIECE[k]:
        for v in o.data.vertices:
            if v.co.y > 1:
                v.co.y = 1 + (v.co.y - 1)*.78

if VIEW == "game":
    exec(open(os.path.join(HERE, "bake.py")).read())
    end = min(v.co.z for o in PIECE["Body"] for v in o.data.vertices); top = max(v.co.z for o in PIECE["Body"] for v in o.data.vertices)
    print("GAME bones", top, end)
    bake("dragon.glb", {JADE, MOUTH}, side=2048, bones=lambda o: chain(o["Body"], 2, [top + (end - top)*i/19 for i in range(20)]))
    sys.exit()

for name in ("Jaw",):  # shown open
    for o in PIECE[name]:
        o.matrix_world = Matrix.Translation((0, -.7, -.1)) @ Matrix.Rotation(math.radians(-32), 4, "X") @ Matrix.Translation((0, .7, .1))
for o in PIECE["Body"]:  # laid behind the head
    if VIEW == "body":
        continue
    for v in o.data.vertices:
        x, y, z = v.co; v.co = (x + 1.6*math.sin(z*.3), z - 1.4, -y + .3 - 1.5*math.sin(-z*.28)*min(-z/4, 1))
VIEWS = {"three": ((-14, 16, 4), (0, -1.6, .8), 13, 1500, 1100), "side": ((30, -1, .5), (0, -1, .6), 14, 1500, 900), "front": ((0, 30, 1), (0, 0, .5), 9, 1000, 1000),
         "top": ((-10, 14, 22), (0, -8, 0), 30, 1200, 1200), "body": ((30, 0, -14), (0, 0, -14), 32, 700, 1500)}
tail = part("eye, look, size, w, h = VIEWS[VIEW]", "glow = bpy.data.lights.new(") + part("world = bpy.data.worlds.new(", "bpy.ops.render.render(") + "bpy.ops.render.render(write_still=True)"
exec(tail)

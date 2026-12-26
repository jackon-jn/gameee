"""Builds the Constellation spear from shapes.py. The helpers are those of art/sunspear/build.py. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/constellation/build.py -- <view> <out.png> [samples] [threads]
Views: front three side head back foot small, or game: <out> is then a folder for constellation.glb and its skin."""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.environ.get("SHAPELY", "")]
sys.dont_write_bytecode = True
import bmesh, bpy
import numpy as np
from mathutils import Vector as V
from mathutils.geometry import delaunay_2d_cdt
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union
import shapes as S

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# metal, plain, add, rings, solid, plates, gem, lathe and tube are the ones of the Sun Spear
source = open(os.path.join(HERE, "..", "sunspear", "build.py")).read()
part = lambda a, b: source[source.index(a):source.index(b)]
HEAD, PIECE = False, {}
exec(part("def metal(", "GOLD = metal("))
PALE = metal("pale", (.8, .53, .22), (1, .88, .6), (.16, .07, .025), .25)
BRONZE = metal("bronze", (.17, .088, .04), (.85, .55, .26), (.03, .014, .012), .36)
STEEL = metal("steel", (.035, .045, .13), (.55, .62, .95), (.008, .008, .03), .25)
POLISH = metal("polish", (.3, .33, .55), (.9, .93, 1), (.06, .06, .16), .2)
SHAFT = metal("shaft", (.022, .024, .085), (.2, .24, .5), (.005, .005, .02), .34)
SEAM = plain("seam", (.008, .008, .022), .7)
WRAP, CORD = plain("wrap", (.018, .02, .075), .75), plain("cord", (.05, .075, .24), .7)
TEAL = STAR = plain("star", (1, .82, .5), .2, (1, .78, .42), .9)
LINK = plain("link", (.25, .72, .9), .3, (.2, .72, .95), .6)
CORE = plain("core", (1, .9, .68), .1, (1, .84, .55), .9)
NIGHT = plain("night", (.02, .03, .14), .3, (.02, .03, .14), .35)
_t = NIGHT.node_tree; _b = _t.nodes["Principled BSDF"]  # a cloud of far stars behind the window of the blade
_c, _n, _r, _v, _d, _m = (_t.nodes.new("ShaderNode" + k) for k in ("TexCoord", "TexNoise", "ValToRGB", "TexVoronoi", "MapRange", "Mix"))
_n.inputs["Scale"].default_value, _n.inputs["Detail"].default_value, _n.inputs["Distortion"].default_value = 2.6, 6, 1.3
_v.inputs["Scale"].default_value = 17
for n in (_n, _v):
    _t.links.new(_c.outputs["Object"], n.inputs["Vector"])
for i, (at, col) in enumerate(((.36, (.007, .008, .05, 1)), (.5, (.022, .04, .22, 1)), (.6, (.03, .17, .42, 1)), (.72, (.16, .5, .7, 1)))):
    e = _r.color_ramp.elements[i] if i < 2 else _r.color_ramp.elements.new(at)
    e.position, e.color = at, col
_d.inputs[1].default_value, _d.inputs[2].default_value, _d.inputs[3].default_value, _d.inputs[4].default_value = .05, .13, 1, 0
_m.data_type = "RGBA"; _m.inputs[7].default_value = (1, .9, .68, 1)
_t.links.new(_n.outputs[0], _r.inputs[0]); _t.links.new(_r.outputs[0], _m.inputs[6]); _t.links.new(_v.outputs["Distance"], _d.inputs[0]); _t.links.new(_d.outputs[0], _m.inputs[0])
for k in ("Base Color", "Emission Color"):
    _t.links.new(_m.outputs[2], _b.inputs[k])
exec(part("def add(piece", "def ribbon(") + part("def side(", "# ---------------------------------------------------------------- the staff"))


def star(piece, at, long, wide, y, mat, sides=(1, -1), out=0., inner=.2):
    """A cut star with four points: `long` up and down, `wide` across, `y` thick in the middle."""
    x, z = at
    ring = []
    for k in range(8):
        a = math.pi*k/4; r = (long if k % 4 == 0 else wide) if k % 2 == 0 else inner*(long + wide)/2
        ring.append((x + r*math.sin(a), z + r*math.cos(a)))
    if len(sides) == 2 and not out:
        vs = [(p, 0, q) for p, q in ring] + [(x, y, z), (x, -y, z)]
        add(piece, vs, [f for i in range(8) for f in ((i, (i + 1) % 8, 8), ((i + 1) % 8, i, 9))], mat, smooth=False)
    else:
        for s in sides:
            add(piece, [(p, s*out, q) for p, q in ring] + [(x, s*(out + y), z)], [(i, (i + 1) % 8, 8) for i in range(8)], mat, smooth=False)


def link(piece, a, b, y, r, mat, sides=(1, -1)):
    """A raised line between two stars that is thick in the middle and leaves the stars free."""
    a, b = V((a[0], 0, a[1])), V((b[0], 0, b[1]))
    for s in sides:
        tube(piece, [a.lerp(b, q) + V((0, s*y, 0)) for q in (.2, .5, .8)], lambda q: r*(.3 + .7*math.sin(math.pi*q)), mat, 4)


# ---------------------------------------------------------------- shaft: night blue, eight sided, bronze where it is held together
T = "Spear"
lathe(T, [(.07, S.FOOT + .5), (.082, -1.6), (.086, -.7)], SHAFT, 8, .5)
lathe(T, [(.086, .66), (.084, 1.6), (.078, 2.3)], SHAFT, 8, .5)
band = lambda z, r=.122, h=.05, m=PALE, seg=10: lathe(T, [(.06, z - h), (r*.86, z - h), (r, z - h*.45), (r, z + h*.45), (r*.86, z + h), (.06, z + h)], m, seg)
for z in (-.74, .7):
    s = 1 if z > 0 else -1
    band(z, .126, .055); band(z + s*.1, .108, .03, BRONZE); band(z + s*.17, .098, .016, PALE)
lathe(T, [(.088, -.7), (.1, -.35), (.102, .1), (.092, .66)], WRAP, 14)
for way in (1, -1):  # grip: cords that cross, so that the hand has something to hold
    for k in range(2):
        L = [((.108 + .008*(way > 0))*math.cos(a), (.108 + .008*(way > 0))*math.sin(a), -.68 + 1.32*q) for q in [i/36 for i in range(37)] for a in [way*2*math.pi*q*4 + k*math.pi]]
        tube(T, L, .024, CORD, 4, .6)
# the constellation climbs the shaft: stars set in bronze, linked
for low in (-2.55, 1.0):
    P = [(.03, 0), (-.03, .36), (.032, .66), (-.02, 1.1)] if low < 0 else [(-.03, 0), (.032, .34), (-.02, .78)]
    P = [(x, z + low) for x, z in P]
    for i, p in enumerate(P):
        star(T, p, .085, .05, .02, STAR, out=.076, inner=.3)
        if i:
            link(T, P[i - 1], p, .082, .011, LINK)
for z in (-1.32, 2.0):
    band(z, .104, .03, BRONZE, 8); band(z + .06, .094, .014, PALE, 8)
# foot: spike with two short hooks, a crescent again
plates(T, S.SPIKE, .1, BRONZE, slope=.1, edge=.08)
for s in (1, -1):
    plates(T, S.HOOK, .045, PALE, slope=.06, edge=.12, move=side(s, 1 if s > 0 else .92, (0, S.FOOT + .5)))
    plates(T, S.HOOK, .04, BRONZE, slope=.06, edge=.12, move=lambda x, y, z, s=s: (y, s*x*.72, S.FOOT + .5 + (z - S.FOOT - .5)*.72))
band(S.FOOT + .62, .115, .045, PALE, 8)

# ---------------------------------------------------------------- the face below the ring
lathe(T, [(.09, 2.18), (.125, 2.22), (.13, 2.27), (.1, 2.31)], PALE, 12)
plates(T, S.FACE, .17, BRONZE, slope=.12, edge=.4)
plates(T, [(0, 2.34), (.05, 2.46), (.045, 2.62), (0, 2.76), (-.045, 2.62), (-.05, 2.46)], .195, PALE, slope=.045, edge=.7)
for s, size in ((1, 1.), (-1, 1.06)):
    plates(T, S.EAR, .06, BRONZE, slope=.075, edge=.12, move=side(s, size, (.3, 2.78)))
    plates(T, [(.4, 2.81), (.55, 2.845), (.7, 2.79), (.55, 2.71)], .07, PALE, slope=.05, edge=.3, move=side(s, size, (.3, 2.78)))
# the ring, cut into plates, with a bright inner rim
ring = lambda r: [(S.RING[0] + r*math.cos(a), S.RING[1] + r*math.sin(a)) for a in np.linspace(0, 2*math.pi, 33)[:-1]]
hole = Polygon(ring(S.OPEN))
ray = lambda a, r0, r1: [(S.RING[0] + r*math.cos(math.radians(a)), S.RING[1] + r*math.sin(math.radians(a))) for r in (r0, r1)]
plates(T, ring(S.WIDE), .135, BRONZE, slope=.07, edge=.45, cut=hole, seams=[ray(a, .2, .5) for a in (-62, -28, 8, 172, 208, 242)])
solid(T, Polygon(ring(S.OPEN + .045)).difference(Polygon(ring(S.OPEN - .012))), lambda x, z: .16, PALE, chip=.016, step=9)
for a in (-45, -10, 190, 225):  # small studs
    (x, z), _ = ray(a, S.WIDE - .075, 1); star(T, (x, z), .04, .04, .02, PALE, out=.133, inner=.6)

# ---------------------------------------------------------------- horns: round, ridged at the root, gold at the point; the left one is longer
def horn(T, s, size):
    P = S.curve(S.HORN, .09); n = len(P)
    at = lambda p: V((s*(.27 + (p[0] - .27)*size), .05*math.sin(max(p[2] - 3.24, 0)*1.2), 3.24 + (p[2] - 3.24)*size))
    def ridge(q):
        r = float(np.interp(q*(n - 1), range(n), [max(p[3], .004) for p in P]))
        return r
    cut = int(n*.62)
    tube(T, [at(p) for p in P[:cut + 1]], lambda q: ridge(q*cut/(n - 1)), BRONZE, 10, .86)
    tube(T, [at(p) for p in P[cut:]], lambda q: ridge((cut + q*(n - 1 - cut))/(n - 1)), PALE, 10, .86)
    for q, wide in ((.12, 1.14), (.62, 1.22), (.2, 1.09), (.265, 1.08), (.325, 1.07)):  # sleeves
        i = int(q*(n - 1)); w = ridge(q)*wide; big = q in (.12, .62)
        mid, way = at(P[i]), (at(P[i + 1]) - at(P[i - 1])).normalized()*(.07 if big else .022)
        tube(T, [mid + way*t for t in (-1, -.6, .6, 1)], lambda t, w=w: w*(.9 if t in (0, 1) else 1), PALE if big else BRONZE, 10, .86)
    # an inlaid line of light on the outside of the horn, front and back
    for y in (1, -1):
        L = [at(P[i]) + V((0, y*ridge(i/(n - 1))*.93, 0)) for i in range(int(n*.36), int(n*.6))]
        tube(T, L, lambda q: .016*math.sin(math.pi*min(max(q, .05), .95))**.6, LINK, 4)
horn("HornR", 1, 1.); horn("HornL", -1, 1.1)  # own pieces: they close and open

# ---------------------------------------------------------------- blade: dark plates, a polished edge, a window of night with stars in it
sky = Polygon(S.SKY).buffer(0); leaf = Polygon(S.BLADE).buffer(0)
rim = leaf.exterior
thin = lambda x, z: 1 - .4*max((z - 4.1)/(S.TIP - 4.1), 0)
solid(T, leaf.difference(leaf.buffer(-.075, join_style=2)), lambda x, z: thin(x, z)*(.006 + .05*min(rim.distance(Point(x, z))/.075, 1)), POLISH, chip=.002, step=.06)
plates(T, list(leaf.buffer(-.07, join_style=2).exterior.coords)[:-1], .1, STEEL, slope=.1, edge=.52, taper=thin, cut=sky.buffer(.03, join_style=2),
       seams=[[(s*.4, 4.02), (s*.12, 3.84)] for s in (1, -1)] + [[(s*.4, 4.62), (s*.05, 4.42)] for s in (1, -1)])
solid(T, sky.buffer(.034, join_style=2).difference(sky.buffer(.002)), lambda x, z: .118*thin(x, z), PALE, chip=.012, step=9)
solid(T, sky.buffer(.01), lambda x, z: .05, NIGHT, chip=.004, step=.12)
for i, (x, z, r) in enumerate(S.STARS):
    star(T, (x, z), r*1.35, r*.8, .035, STAR, out=.05, inner=.3)
    if i:
        link(T, S.STARS[i - 1], (x, z), .058, .013, LINK)
# the claw that holds the blade between the horns
plates(T, S.shape([(.0, 3.36), (.17, 3.4), (.3, 3.66)], [(.3, 3.66), (.16, 3.58), (0, 3.62)], [(0, 3.62), (-.16, 3.58), (-.3, 3.66)], [(-.3, 3.66), (-.17, 3.4), (0, 3.36)]), .15, PALE, slope=.07, edge=.35)

# ---------------------------------------------------------------- the core: a star that floats in the ring, and a small moon (own pieces)
star("Core", S.RING, .25, .2, .085, CORE, inner=.32)
bpy.ops.mesh.primitive_ico_sphere_add(radius=.062, subdivisions=2, location=(S.RING[0], -.34, S.RING[1]))
moon = bpy.context.object; moon.data.materials.append(PALE); moon.data.shade_smooth(); PIECE["Moon"] = [moon]

bpy.context.view_layer.update()
for name, obs in PIECE.items():
    box = np.array([o.matrix_world @ v.co for o in obs for v in o.data.vertices])
    print("MESH", name, sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons), "triangles", box.min(0).round(3), box.max(0).round(3))

if VIEW == "count":  # triangles in the game, before the slow bake
    for name, obs in PIECE.items():
        sums = {}
        for o in obs:
            m = o.modifiers.new("d", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(5); m.delimit = {"SHARP", "MATERIAL"}
        dg = bpy.context.evaluated_depsgraph_get()
        for o in obs:
            k = o.data.materials[0].name; sums[k] = sums.get(k, 0) + sum(len(p.vertices) - 2 for p in o.evaluated_get(dg).data.polygons)
        print("GAME", name, sum(sums.values()), sums)
    sys.exit()
if VIEW == "game":
    exec(open(os.path.join(HERE, "bake.py")).read())
    bake("constellation.glb", {STAR, LINK, CORE, NIGHT}, thin=(T, "HornR", "HornL"))
    sys.exit()

# ---------------------------------------------------------------- the picture
MID = (0, 0, 1.0)
VIEWS = {"front": ((0, -12, 1.2), MID, 9.6, 620, 1700), "three": ((-6, -9.5, 3), MID, 9.6, 620, 1700), "side": ((12, -1, 1.2), MID, 9.6, 420, 1700),
         "back": ((3, 11, 2), MID, 9.6, 620, 1700), "head": ((-2.2, -11, 4.6), (0, 0, 3.85), 3.9, 1100, 1500), "foot": ((-3, -10, -1), (0, 0, -2.4), 3, 700, 1100),
         "small": ((-3, -11, 3), MID, 9.6, 130, 330)}
tail = part("eye, look, size, w, h = VIEWS[VIEW]", "glow = bpy.data.lights.new(") + part("world = bpy.data.worlds.new(", "bpy.ops.render.render(") + "bpy.ops.render.render(write_still=True)"
exec(tail)

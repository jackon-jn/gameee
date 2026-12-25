"""Builds the glaive Raijin and its thunder drum from shapes.py. The helpers are those of art/sunspear/build.py. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/raijin/build.py -- <view> <out.png> [samples] [threads]
Views: front three side head back foot small, or game: <out> is then a folder for the .glb and its skin. DRUM=1 builds the drum."""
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

# metal, plain, add, solid, plates, lathe and tube are the ones of the Sun Spear
source = open(os.path.join(HERE, "..", "sunspear", "build.py")).read()
part = lambda a, b: source[source.index(a):source.index(b)]
HEAD, PIECE, DRUM = False, {}, bool(os.environ.get("DRUM"))
exec(part("def metal(", "GOLD = metal("))
PALE = metal("pale", (.86, .66, .34), (1, .95, .76), (.24, .11, .045), .3)
BRONZE = metal("bronze", (.34, .17, .055), (.95, .68, .32), (.05, .018, .012), .34)
STEEL = metal("steel", (.1, .06, .34), (.62, .55, 1), (.022, .012, .09), .3)
POLISH = metal("polish", (.58, .6, 1), (.97, .97, 1), (.2, .16, .55), .36)
HOOKS = metal("hooks", (.2, .075, .5), (.72, .5, 1), (.05, .012, .14), .26)
SHAFT = metal("shaft", (.05, .018, .15), (.36, .2, .72), (.014, .004, .045), .3)
LACQUER = metal("lacquer", (.075, .02, .19), (.42, .22, .8), (.02, .004, .05), .3)
SEAM = plain("seam", (.014, .006, .03), .7)
WRAP, CORD = plain("wrap", (.035, .014, .09), .75), plain("cord", (.13, .06, .3), .7)
ROPE = plain("rope", (.62, .4, .17), .75)
TEAL = LIGHT = plain("light", (1, .86, .5), .2, (1, .8, .42), .9)
HIDE = plain("hide", (.8, .7, .52), .55)
exec(part("def add(piece", "def ribbon(") + part("def side(", "# ---------------------------------------------------------------- the staff"))


def raised(piece, P, thick, mat, slope=.05, edge=.3, move=lambda x, y, z: (x, y, z), cut=None):
    """`plates` for a shape that may have holes or several parts."""
    for one in getattr(P, "geoms", [P]):
        holes = unary_union([Polygon(i) for i in one.interiors]) if one.interiors else None
        c = cut if holes is None else holes if cut is None else unary_union([cut, holes])
        plates(piece, list(one.exterior.simplify(.011).coords)[:-1], thick, mat, slope=slope, edge=edge, move=move, cut=c)


STUD = [(j, (j + 1) % 6, 6 + (j + 1) % 6, 6 + j) for j in range(6)] + [tuple(range(6, 12))]
band = lambda T, z, r=.122, h=.05, m=PALE, seg=12: lathe(T, [(.06, z - h), (r*.86, z - h), (r, z - h*.45), (r, z + h*.45), (r*.86, z + h), (.06, z + h)], m, seg)


def glaive():
    T = "Glaive"
    # shaft: dark lacquer, slim, with a long inlaid bolt of gold at its foot
    lathe(T, [(.075, -2.7), (.082, -1.6), (.088, -.72)], SHAFT, 10, .5)
    lathe(T, [(.088, .72), (.084, 1.5), (.082, 2.0)], SHAFT, 10, .5)
    lathe(T, [(.09, -.72), (.102, -.35), (.104, .1), (.092, .72)], WRAP, 14)
    for way in (1, -1):
        for k in range(2):
            L = [((.109 + .008*(way > 0))*math.cos(a), (.109 + .008*(way > 0))*math.sin(a), -.7 + 1.4*q) for q in [i/28 for i in range(29)] for a in [way*2*math.pi*q*4.5 + k*math.pi]]
            tube(T, L, .024, CORD, 3, .6)
    for z in (-.78, .78):
        s = 1 if z > 0 else -1
        band(T, z, .128, .055); band(T, z + s*.1, .11, .028, BRONZE); band(T, z + s*.16, .1, .015)
    for s in (1, -1):
        bolt = [(-.02, -1.25), (.035, -1.55), (-.03, -1.72), (.03, -2.05), (-.02, -2.2), (.0, -2.5)]
        tube(T, [(x, s*.084, z) for x, z in bolt], lambda q: .017*(1 - q*.7), PALE, 4, .5)
    # foot: the knob of a drumstick
    raised(T, S.WING, .06, PALE, move=side(1)); raised(T, S.WING, .06, PALE, move=side(-1, .9, (0, -2.72)))
    band(T, -2.74, .15, .07); band(T, -2.86, .12, .03, BRONZE)
    lathe(T, [(.1, -2.85), (.088, -3.0), (.098, -3.12), (.16, -3.2), (.235, -3.27), (.25, -3.34), (.21, -3.42), (.1, S.FOOT), (.02, S.FOOT - .012)], PALE, 18)
    for k in range(6):
        a = math.pi*k/3; tube(T, [(.095*math.cos(a), .095*math.sin(a), -2.92), (.115*math.cos(a), .115*math.sin(a), -3.13), (.2*math.cos(a), .2*math.sin(a), -3.225)], lambda q: .012 + .016*q, BRONZE, 5)
    # collar: gold waves lick over the lacquer
    lathe(T, [(.085, 1.3), (.1, 1.5), (.125, 1.75), (.14, 1.95), (.13, 2.15), (.1, 2.28)], LACQUER, 14)
    band(T, 1.12, .115, .035); band(T, 1.05, .098, .018, BRONZE); band(T, 2.04, .165, .04)
    for s, size in ((1, 1.), (-1, 1.12)):
        raised(T, S.LICK, .07, PALE, move=side(s, size, (0, 1.9)))
        raised(T, S.LICK, .07, PALE, move=lambda x, y, z, s=s: (y, s*x, z + .1))
    raised(T, S.EDDY, .17, PALE)
    raised(T, S.HORN, .11, PALE, slope=.07); raised(T, S.BARB, .075, PALE)
    # hooks behind the ring: violet, thin at the edge
    for line in (S.HOOK, S.CLAW):
        plates(T, line, .065, HOOKS, slope=.1, edge=.1)
    # the ring: lacquer between two gold rims
    circle = lambda r: Point(*S.RING).buffer(r, 9)
    ring = lambda a, b: circle(a).difference(circle(b))
    solid(T, ring(S.WIDE - .03, S.OPEN + .02), lambda x, z: .13, LACQUER, chip=.014, step=9)
    solid(T, ring(S.WIDE, S.WIDE - .05), lambda x, z: .165, PALE, chip=.018, step=9)
    solid(T, ring(S.OPEN + .035, S.OPEN), lambda x, z: .165, PALE, chip=.014, step=9)
    for k in range(10):  # studs of a drum
        a = 2*math.pi*(k + .5)/10; r = (S.WIDE + S.OPEN)/2 - .008
        for y in (1, -1):
            c = V((S.RING[0] + r*math.cos(a), y*.13, S.RING[1] + r*math.sin(a)))
            rows = [(.028, 0), (.015, .026)]
            add(T, [c + V((q*math.cos(b), y*h, q*math.sin(b))) for q, h in rows for b in [math.pi*j/3 for j in range(6)]], STUD, PALE)
    # blade: violet steel, a bright edge with rolling clouds
    leaf = Polygon(S.BLADE).buffer(0).simplify(.004); back = LineString(S.curve(S.SPINE)); rim = LineString(S.curve(S.EDGE))
    clouds = S.CLOUDS.intersection(leaf).buffer(0).simplify(.006)
    wide = lambda x, z: back.distance(Point(x, z)) + rim.distance(Point(x, z)) + 1e-6
    high = lambda x, z: .012 + .088*min(rim.distance(Point(x, z))/.33, 1)**.8*min(.55 + back.distance(Point(x, z))/.09*.45, 1)*min(wide(x, z)/.26, 1)
    lines = [LineString(r) for d in (.07, .2) for r in [list(rim.parallel_offset(d, "right", join_style=2).coords)] if len(r) > 1]
    solid(T, leaf.difference(clouds.buffer(.004)), high, STEEL, chip=.004, step=.16, lines=lines)
    solid(T, clouds, lambda x, z: high(x, z) + .004, POLISH, chip=.004, step=.16, lines=lines)
    solid(T, leaf.buffer(-.004), lambda x, z: high(x, z) - .022, SEAM, chip=.002, step=.2)
    groove = [(.02, 4.0), (.03, 4.35), (-.03, 4.75), (-.2, 5.14)]
    for s in (1, -1):
        tube(T, [(x, s*(high(x, z) + .002), z) for x, z in S.curve(groove, .09)], lambda q: .016*(1 - .85*q), PALE, 4, .6)
    raised(T, S.SCROLL, .155, PALE, slope=.055, edge=.3)
    # the sign of thunder hangs free in the ring
    for c in S.commas(*S.RING, S.OPEN*.93):
        plates("Commas", list(c.exterior.simplify(.003).coords)[:-1], .075, LIGHT, slope=.06, edge=.35)


def drum():
    """Lies like the pictures: skins look along y, the clouds are on top."""
    T, R, D = "Hoop", S.SKIN, S.DEEP
    seg = 28; turn = lambda P, mat, piece=T: add(piece, [(r*math.sin(2*math.pi*j/seg), y, r*math.cos(2*math.pi*j/seg)) for r, y in P for j in range(seg)],
        [(i*seg + j, i*seg + (j + 1) % seg, ((i + 1) % len(P))*seg + (j + 1) % seg, ((i + 1) % len(P))*seg + j) for i in range(len(P)) for j in range(seg)], mat)
    turn([(R*.93, -D*.8), (R*1.02, -D*.62), (R*1.1, -D*.3), (R*1.125, 0), (R*1.1, D*.3), (R*1.02, D*.62), (R*.93, D*.8), (R*.88, 0)], LACQUER)
    for s in (1, -1):
        turn([(R*.9, s*D*.72), (R*1.03, s*D*.72), (R*1.06, s*D*.8), (R*1.06, s*D*.98), (R*1.01, s*D*1.08), (R*.95, s*D*1.08), (R*.9, s*D*.98)], PALE)
        turn([(R*1.0, s*D*.5), (R*1.075, s*D*.5), (R*1.075, s*D*.6), (R*1.0, s*D*.62)], BRONZE)
        for k in range(14):
            a = 2*math.pi*(k + .5)/14; c = V((R*.985*math.sin(a), s*D*1.07, R*.985*math.cos(a)))
            add(T, [c + V((q*math.cos(b), s*h, q*math.sin(b))) for q, h in ((.044, 0), (.024, .04)) for b in [math.pi*j/3 for j in range(6)]], STUD, BRONZE)
    n = 11  # rope, laced over the body in a zigzag
    for k in range(2*n):
        a, b = math.pi*k/n, math.pi*(k + 1)/n; s = 1 if k % 2 else -1
        P = [(r*R*math.sin(g), s*y*D, r*R*math.cos(g)) for q, r, y in ((0, 1.07, -.62), (.33, 1.14, -.2), (.67, 1.14, .2), (1, 1.07, .62)) for g in [a + (b - a)*q]]
        tube(T, P, .026, ROPE, 4)
    raised(T, S.CROWN, .11, PALE, slope=.06, edge=.3)
    for x in (-.52, 0, .52):  # feet of the clouds
        z = math.sqrt(1 - x*x)*R*1.12
        tube(T, [(x*R*1.1, 0, z - .1), (x*R*1.18, 0, z + .12)], .09, BRONZE, 8)
    rows = [(R*.95, D*.98), (R*.8, D*1.0), (R*.5, D*1.05), (R*.2, D*1.09)]
    seg = 28; vs = [(r*math.sin(2*math.pi*j/seg), s*y, r*math.cos(2*math.pi*j/seg)) for s in (1, -1) for r, y in rows for j in range(seg)]
    fs = [(o + i*seg + j, o + i*seg + (j + 1) % seg, o + (i + 1)*seg + (j + 1) % seg, o + (i + 1)*seg + j) for o in (0, 4*seg) for i in range(3) for j in range(seg)] + [tuple(range(3*seg, 4*seg)), tuple(range(7*seg, 8*seg))]
    add("Skin", vs, fs, HIDE)
    for c in S.commas(0, 0, R*.7):
        solid("Sign", c, lambda x, z: D*1.1 + .035, LIGHT, chip=.02, step=.2)


(drum if DRUM else glaive)()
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
    bake("drum.glb" if DRUM else "raijin.glb", {LIGHT}, thin=("Glaive", "Hoop"))
    sys.exit()

# ---------------------------------------------------------------- the picture
MID = (0, 0, 1.0)
VIEWS = {"front": ((0, -12, 1.2), MID, 9.6, 620, 1700), "three": ((-6, -9.5, 3), MID, 9.6, 620, 1700), "side": ((12, -1, 1.2), MID, 9.6, 420, 1700),
         "back": ((3, 11, 2), MID, 9.6, 620, 1700), "head": ((-2.2, -11, 4.6), (-.15, 0, 3.75), 4.5, 1100, 1500), "foot": ((-3, -10, -1), (0, 0, -2.4), 3, 700, 1100),
         "small": ((-3, -11, 3), MID, 9.6, 130, 330)}
if DRUM:
    VIEWS = {"front": ((0, -9, .4), (0, 0, .5), 3.4, 900, 900), "three": ((-6, -7, 2.4), (0, 0, .5), 3.6, 900, 900), "side": ((9, -1, 1), (0, 0, .5), 3.6, 900, 900), "small": ((-4, -8, 1.5), (0, 0, .5), 3.4, 130, 130)}
tail = part("eye, look, size, w, h = VIEWS[VIEW]", "glow = bpy.data.lights.new(") + part("world = bpy.data.worlds.new(", "bpy.ops.render.render(") + "bpy.ops.render.render(write_still=True)"
exec(tail)

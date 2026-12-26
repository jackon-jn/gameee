"""Builds the Inkdragon katana from shapes.py. The helpers are those of art/sunspear/build.py. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/inkdragon/build.py -- <view> <out.png> [samples] [threads]
Views: front three side hilt back small, or game: <out> is then a folder for inkdragon.glb and its skin."""
import math, os, random, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.environ.get("SHAPELY", "")]
sys.dont_write_bytecode = True
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import delaunay_2d_cdt
from shapely.geometry import LineString, Point, Polygon, box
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
PALE = metal("pale", (.55, .38, .16), (1, .85, .5), (.1, .05, .02), .27)
BRONZE = metal("bronze", (.105, .07, .034), (.72, .5, .23), (.018, .012, .008), .38)
STEEL = metal("steel", (.022, .03, .033), (.3, .5, .4), (.004, .006, .008), .26)
POLISH = metal("polish", (.16, .3, .25), (.6, .95, .75), (.03, .09, .06), .24)
SPINE = metal("spine", (.012, .016, .019), (.14, .24, .19), (.002, .003, .004), .4)
SEAM = plain("seam", (.006, .012, .01), .7)
TEAL = plain("jade", (.05, .5, .2), .08, (.12, .9, .3), .35)
INK = plain("ink", (0, 0, 0), .15, (0, 0, 0), .85)
_t = INK.node_tree; _b = _t.nodes["Principled BSDF"]  # jade with threads of black that flow up the blade
_c, _m, _n, _r = (_t.nodes.new("ShaderNode" + k) for k in ("TexCoord", "Mapping", "TexNoise", "ValToRGB"))
_m.inputs["Scale"].default_value = (9, 1, 1.5); _n.inputs["Scale"].default_value = 1.7; _n.inputs["Detail"].default_value = 3; _n.inputs["Distortion"].default_value = 1.6
_t.links.new(_c.outputs["Object"], _m.inputs[0]); _t.links.new(_m.outputs[0], _n.inputs[0]); _t.links.new(_n.outputs[0], _r.inputs[0])
for at, col in ((.36, (.004, .03, .016, 1)), (.45, (.02, .3, .09, 1)), (.55, (.16, .85, .14, 1)), (.68, (.55, 1, .3, 1))):
    e = _r.color_ramp.elements.new(at); e.color = col
_r.color_ramp.elements.remove(_r.color_ramp.elements[0]); _r.color_ramp.elements.remove(_r.color_ramp.elements[-1])
for k in ("Base Color", "Emission Color"):
    _t.links.new(_r.outputs[0], _b.inputs[k])
SKIN, WRAP = plain("skin", (.02, .13, .07), .5), plain("wrap", (.008, .012, .013), .62)
SILK, HAIR = plain("silk", (.05, .26, .1), .7), plain("hair", (.012, .013, .016), .55)
exec(part("def add(piece", "def ribbon("))

# ---------------------------------------------------------------- blade
up = lambda x, z: 1 - .45*max((z - S.SPLIT)/(S.TIP - S.SPLIT), 0)
plates("Blade", S.EDGE, .085, STEEL, slope=.19, edge=.08, taper=up)
whole = Polygon(S.EDGE).buffer(0); rim = whole.exterior
wave = Polygon(S.hamon() + [(S.lean(S.TIP) + 1.5, S.TIP - .12), (2, S.FOOT)])
wave = whole.intersection(wave)
solid("Blade", wave, lambda x, z: .006 + .085*up(x, z)*min(rim.distance(Point(x, z))/.19, 1), POLISH, chip=.002, step=.05)
plates("Blade", S.MIDDLE, .088, SPINE, slope=.03, edge=.7, taper=up)
plates("Blade", S.BACK, .08, SPINE, slope=.05, edge=.55, taper=up, seams=[
    [(S.lean(z) - S.WIDE*.33 - .055*max(z - S.SPLIT, 0)**2*.9 + .006*math.sin(z*9), z) for z in np.arange(1.75, 3.75, .06)]], gap=.006)
solid("Ink", Polygon(S.channel()).buffer(0), lambda x, z: .072*up(x, z), INK, chip=.02, step=.05)
# a dark floor under the channel holds edge and back together
Z = np.arange(S.FOOT, 3.3, .1); thin = lambda z: S.WIDE*.2*min((3.3 - z)/.6, 1)
core = Polygon([(S.lean(z) - thin(z), z) for z in Z] + [(S.lean(z) + thin(z), z) for z in Z[::-1]])
solid("Blade", core, lambda x, z: .05, SEAM, chip=.004)

# ---------------------------------------------------------------- guard
line = lambda P, w: LineString(P).buffer(w, cap_style=3, join_style=2)
arms = unary_union([line(S.STEP_BACK, .06), line(S.STEP_EDGE, .06), Polygon([(-.5, S.GUARD - .06), (-.3, S.GUARD - .15), (.3, S.GUARD - .15), (.5, S.GUARD - .06), (.5, S.GUARD + .06), (.3, S.GUARD + .13), (-.3, S.GUARD + .13), (-.5, S.GUARD + .06)])])
solid("Hilt", arms, lambda x, z: .1, BRONZE, chip=.02, step=.2)
inlay = unary_union([line([(x, z) for x, z in P[1:] ], .016).union(line([(P[0][0]*5.2, P[0][1]), P[1]], .016)) for P in (S.STEP_BACK, S.STEP_EDGE)])
solid("Hilt", inlay, lambda x, z: .112, PALE, chip=.007, step=.3)
for P in (S.STEP_BACK, S.STEP_EDGE):  # small caps where the steps turn first
    for x, z in P[1:3]:
        solid("Hilt", box(x - .078, z - .078, x + .078, z + .078), lambda x, z: .128, PALE, chip=.03, step=.3)
# collar: two narrow steps that hold the blade, higher on the back, and a jade stone
for w, top, deep, m in ((.36, .1, .165, BRONZE), (.335, .3, .13, BRONZE)):
    P = [(-w, S.GUARD - .1), (w, S.GUARD - .1), (w, S.GUARD + top), (w*.3, S.GUARD + top + .05), (-w*.1, S.GUARD + top + .2), (-w, S.GUARD + top + .27)]
    solid("Hilt", Polygon(P), lambda x, z, deep=deep: deep, m, chip=.024, step=.3)
    solid("Hilt", LineString([(w - .03, S.GUARD + top - .035), (w*.3, S.GUARD + top + .012), (-w*.1, S.GUARD + top + .162), (-w + .03, S.GUARD + top + .228)]).buffer(.013, cap_style=2, join_style=2), lambda x, z, deep=deep: deep + .012, PALE, chip=.006, step=.3)
gem("Hilt", [(.0, S.GUARD - .09), (.13, S.GUARD + .03), (.0, S.GUARD + .15), (-.13, S.GUARD + .03)], .19, .06)

# ---------------------------------------------------------------- grip: dark ray skin under a crossed black band
low, high = -1.12, S.GUARD - .12
lathe("Hilt", [(.15 + .016*math.cos((z - low)/(high - low)*2*math.pi), z) for z in np.linspace(low, high, 14)], SKIN, 16, sharp=60, squash=.78)
turns = 7
for hand in (-1, 1):
    for shift in (0, .5):
        P = []
        for i in range(int(turns*18) + 1):
            q = i/(turns*18); a = hand*(q*turns + shift/1)*2*math.pi*.5*2 + (math.pi/2 if 0 else 0)
            r = .172 + .016*math.cos(q*2*math.pi) + (.012 if math.sin(a*2 + (hand > 0)*math.pi) > 0 else 0)
            P.append((r*math.cos(a), r*.8*math.sin(a), low + .13 + (high - low - .16)*q))
        tube("Hilt", P, .046, WRAP, around=6, flat=.3)
for z, r, m in ((high + .015, .215, PALE), (low + .04, .2, PALE)):
    lathe("Hilt", [(r*.8, z - .05), (r, z - .035), (r, z + .035), (r*.8, z + .05)], m, 18, squash=.82)
# pommel: a stepped cap, longer on the edge side
solid("Hilt", Polygon([(-.2, low + .0), (.24, low + .0), (.24, low - .2), (.15, low - .2), (.15, low - .3), (-.02, low - .3), (-.02, low - .24), (-.2, low - .24)]), lambda x, z: .15, BRONZE, chip=.028, step=.3)
solid("Hilt", LineString([(-.12, low - .14), (.16, low - .14), (.16, low - .1)]).buffer(.02, cap_style=3, join_style=2), lambda x, z: .165, PALE, chip=.008, step=.3)
tube("Hilt", [(.065*math.cos(a), 0, low - .36 + .065*math.sin(a)) for a in np.linspace(0, 2*math.pi, 17)[:-1]], .02, PALE, around=6, closed=True)

# ---------------------------------------------------------------- tassel: braided cord, stone, brush of hair (own piece, hangs from 0)
foot = V((0, 0, low - .42))
hang = lambda q: foot + V((.05*math.sin(q*3), 0, -.62*q))
for k in range(3):
    tube("Tassel", [hang(q) + V((.03*math.sin(q*26 + k*2.094), .024*math.sin(2*(q*26 + k*2.094)), 0)) for q in np.linspace(0, 1, 46)], .021, SILK, around=5)
end = hang(1)
lathe("Tassel", [(r, end.z + z) for r, z in ((.012, .05), (.06, .03), (.072, -.02), (.06, -.07), (.03, -.09))], TEAL, 12, sharp=20)
lathe("Tassel", [(r, end.z + z) for r, z in ((.03, -.08), (.075, -.1), (.08, -.18), (.066, -.2))], PALE, 14)
for i in range(26):
    a, r = i*2.4, .06*math.sqrt((i + .5)/26); L = random.uniform(.42, .52)*(1 - (r/.06)**2*.12)
    tube("Tassel", [(end.x*(1) + math.cos(a)*r*(1 + 1.1*math.sin(q*2.6))*(1 - q*q*.86), math.sin(a)*r*(1 + 1.1*math.sin(q*2.6))*(1 - q*q*.86), end.z - .19 - L*q) for q in (0, .2, .4, .6, .8, 1)],
         lambda q: .019*(1 - q**3*.9), HAIR, around=4)

if VIEW == "game":
    exec(open(os.path.join(HERE, "bake.py")).read())
    bake("inkdragon.glb", {INK, TEAL}, thin=("Blade", "Ink", "Hilt"), bones=lambda o: chain(o["Tassel"], 2, [foot.z - .26*i for i in range(6)]))
    sys.exit()

# ---------------------------------------------------------------- the picture
VIEWS = {"front": ((0, -12, 1.8), (-.1, 0, 1.75), 8.4, 620, 1700), "three": ((-6, -9.5, 3.4), (-.1, 0, 1.75), 8.4, 620, 1700), "side": ((12, -1, 1.8), (0, 0, 1.75), 8.4, 420, 1700),
         "back": ((3, 11, 2), (0, 0, 1.75), 8.4, 620, 1700), "hilt": ((-3, -10, 2), (-.1, 0, .35), 3.5, 1250, 1400), "tip": ((-3, -10, 5), (-.3, 0, 4.2), 3.4, 900, 1400),
         "small": ((-3, -11, 3), (0, 0, 1.75), 8.4, 130, 330)}
tail = part("eye, look, size, w, h = VIEWS[VIEW]", "glow = bpy.data.lights.new(") + part("world = bpy.data.worlds.new(", "bpy.ops.render.render(") + "bpy.ops.render.render(write_still=True)"
exec(tail)

"""Builds the pieces of Zero Second from shapes.py. Needs shapely.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/zerosecond/build.py -- <view> <out.png> [samples] [threads]
Views: front side back three hilt tip small shoulder effects, or game: <out> is then a folder for zerosecond.glb and the baked skin
(colour, metal, rough, glow, normal)."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.environ.get("SHAPELY", "")]
sys.dont_write_bytecode = True
from kit import *
import shapes as S
import fx
from shapely import affinity
from shapely.ops import unary_union

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4


# ---------------------------------------------------------------- materials
def light(name, col, power):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    for k in ("Base Color", "Emission Color"):
        b.inputs[k].default_value = (*col, 1)
    one = t.nodes.new("ShaderNodeValue"); one.outputs[0].default_value = 1; GLOW[name] = one.outputs[0]
    rgb = t.nodes.new("ShaderNodeRGB"); rgb.outputs[0].default_value = (*col, 1); t.links.new(rgb.outputs[0], b.inputs["Base Color"])
    b.inputs["Emission Strength"].default_value = power; b.inputs["Roughness"].default_value = .3
    return m


def nebula(name, mid):
    """A piece of sky held in the hilt: a white-red spark, crimson clouds round it, almost black at the rim, a few far lights."""
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; N, L = t.nodes, t.links; b = N["Principled BSDF"]
    where = N.new("ShaderNodeTexCoord"); shift = N.new("ShaderNodeVectorMath"); shift.operation = "SUBTRACT"; shift.inputs[1].default_value = (mid[0], 0, mid[1]); L.new(where.outputs["Object"], shift.inputs[0])
    flat_ = N.new("ShaderNodeVectorMath"); flat_.operation = "MULTIPLY"; flat_.inputs[1].default_value = (1, 0, 1); L.new(shift.outputs[0], flat_.inputs[0])
    far = N.new("ShaderNodeVectorMath"); far.operation = "LENGTH"; L.new(flat_.outputs[0], far.inputs[0])
    cloud = N.new("ShaderNodeTexNoise"); cloud.inputs["Scale"].default_value = 5; cloud.inputs["Detail"].default_value = 7; cloud.inputs["Distortion"].default_value = 1.6; L.new(flat_.outputs[0], cloud.inputs["Vector"])
    def maths(op, a, c, clamp=False):
        n = N.new("ShaderNodeMath"); n.operation = op; n.use_clamp = clamp
        for i, v in enumerate((a, c)):
            if hasattr(v, "links"): L.new(v, n.inputs[i])
            else: n.inputs[i].default_value = v
        return n.outputs[0]
    at = maths("ADD", maths("MULTIPLY", far.outputs["Value"], 1.75), maths("MULTIPLY", maths("SUBTRACT", cloud.outputs[0], .5), 1.5), True)
    ramp = N.new("ShaderNodeValToRGB"); L.new(at, ramp.inputs[0]); e = ramp.color_ramp.elements
    e[0].color, e[1].color = (1, .72, .66, 1), (.012, .006, .035, 1)
    for p, c in ((.1, (1, .12, .12)), (.3, (.72, .012, .085)), (.55, (.3, .01, .16)), (.78, (.06, .012, .11))):
        e.new(p).color = (*c, 1)
    dots = N.new("ShaderNodeTexVoronoi"); dots.inputs["Scale"].default_value = 15; L.new(flat_.outputs[0], dots.inputs["Vector"])
    stars = maths("LESS_THAN", dots.outputs["Distance"], .07)
    mix = N.new("ShaderNodeMix"); mix.data_type = "RGBA"; L.new(stars, mix.inputs[0]); L.new(ramp.outputs[0], mix.inputs[6]); mix.inputs[7].default_value = (.8, .95, 1, 1)
    glow = maths("ADD", maths("SUBTRACT", 1, maths("MULTIPLY", at, 1.35), True), maths("MULTIPLY", stars, .8), True); GLOW[name] = glow
    L.new(mix.outputs[2], b.inputs["Base Color"]); L.new(mix.outputs[2], b.inputs["Emission Color"]); L.new(glow, b.inputs["Emission Strength"]); b.inputs["Roughness"].default_value = .18
    return m


FACE = metal("face", (.03, .046, .1), (.3, .45, .7), (.006, .009, .024), .3)
BACK = metal("back", (.014, .018, .036), (.2, .28, .44), (.003, .004, .01), .42)
KEEN = metal("keen", (.4, .58, .74), (.85, .97, 1), (.12, .2, .32), .2, 1., 1.5)
STEEL = metal("steel", (.04, .05, .08), (.4, .5, .66), (.006, .008, .02), .33)
WRAP = metal("wrap", (.016, .03, .085), (.06, .1, .22), (.004, .006, .02), .75, 0., 9)
CORE = metal("core", (.2, .25, .32), (.55, .65, .78), (.03, .04, .07), .4)
CYAN = light("cyan", (.1, .72, 1), 1.3)
SKY = nebula("sky", S.GUARD_MID)


def rays(P, mid):
    """From the middle of a star to its four points, so that every point ends on a clean ridge."""
    x, z = mid; top, right, low, left = max(P, key=lambda p: p[1]), max(P), min(P, key=lambda p: p[1]), min(P)
    return [LineString([(x, z), p]) for p in (top, right, low, left)]


# ---------------------------------------------------------------- the sword
def sword():
    blade = Polygon(S.BLADE).buffer(0); edge, back, ridge = LineString(S.curve(S.EDGE) [::-1] + [S.TIP]), LineString(S.curve(S.BACK)), LineString(S.curve(S.RIDGE))
    thin = lambda z: 1 - .45*max(0, (z - 3)/3)
    def high(x, z):  # a high ridge, a bevel down to the back and a long hollow one down to the edge
        p = Point(x, z); e, b, r = edge.distance(p), back.distance(p), ridge.distance(p)
        t = r/(r + min(e, b) + 1e-6)
        return ((.085 - .03*t) if b < e else (.085*(1 - t)**1.25 + .004))*thin(z)
    keen = blade.intersection(edge.buffer(.085)); line = blade.intersection(edge.buffer(.108)).difference(edge.buffer(.085)); body = blade.difference(edge.buffer(.108))
    # measured notches along the back, shorter toward the tip
    B = S.curve(S.BACK, .02); notch = []
    for i in range(24, len(B) - 60, 9):
        a, b = V(B[i]), V(B[i + 1]); t = (b - a).normalized(); inward = V((t.y, -t.x)); deep = .075 if (i - 24)//9 % 4 == 0 else .042
        notch.append(LineString([a - inward*.03, a + inward*deep + t*deep*.6]).buffer(.0065))
    body = body.difference(unary_union(notch))
    span = [-9, *S.CUTS, 99]
    for k in range(3):
        part = Polygon([(-9, span[k] - 9*S.SLOPE), (9, span[k] + 9*S.SLOPE), (9, span[k + 1] + 9*S.SLOPE), (-9, span[k + 1] - 9*S.SLOPE)]) if k else Polygon([(-9, -9), (9, -9), (9, span[1] + 9*S.SLOPE), (-9, span[1] - 9*S.SLOPE)])
        n = {p: len(o) for p, o in PIECE.items()}
        solid("Sword", body.intersection(part), high, FACE, chip=.008, lines=[ridge], step=.24)
        solid("Sword", keen.intersection(part), high, KEEN, chip=.003, step=.3)
        solid("Sword", line.intersection(part).buffer(.002), lambda x, z: high(x, z) + .003, CYAN, chip=.002, step=.4)
        solid("Sword", blade.buffer(-.02).intersection(part), lambda x, z: high(x, z)*.6, BACK, chip=.002, step=.5)
        for o in PIECE["Sword"][n.get("Sword", 0):]:
            o.location = (S.STEP[0]*k, 0, S.STEP[1]*k)
    bpy.context.view_layer.update()
    for k, z in enumerate(S.CUTS):  # the light that holds the parts together
        slit = blade.buffer(-.035).intersection(Polygon([(-9, z - 9*S.SLOPE - .07), (9, z + 9*S.SLOPE - .07), (9, z + 9*S.SLOPE + .07), (-9, z - 9*S.SLOPE + .07)]))
        solid("Sword", affinity.translate(slit, S.STEP[0]*(k + .5), S.STEP[1]*(k + .5)), lambda x, z: .024, CYAN, chip=.004, step=.5)
    # the older moments
    for P, lines in S.MOMENTS:
        M = Polygon(P).buffer(0); front, ridge, back = map(LineString, lines); hem = M.intersection(front.buffer(.02))
        def high(x, z):
            p = Point(x, z); r = ridge.distance(p)
            a, b = front.distance(p), back.distance(p); return min(.006 + .055*(1 - r/(r + min(a, b) + 1e-6)), .004 + .4*(a + b))  # thin where it is narrow
        solid("Sword", M.difference(hem), high, FACE, chip=.006, lines=[ridge], step=.3)
        solid("Sword", hem, lambda x, z: min(.012, high(x, z) + .002), KEEN, chip=.003, step=.4)


def hilt():
    guard, sky = Polygon(S.GUARD).buffer(0), Polygon(S.NEBULA).buffer(0); r = guard.boundary
    solid("Sword", guard.difference(sky), lambda x, z: .025 + .105*min(r.distance(Point(x, z))/.045, 1), STEEL, chip=.01, lines=inset(guard, .045) + rays(S.GUARD, S.GUARD_MID), step=.25)
    solid("Sword", sky.buffer(.013).difference(sky), lambda x, z: .136, CYAN, chip=.004, step=.4)
    solid("Sword", sky.buffer(.004), lambda x, z: .1, SKY, chip=.004, step=.2)
    P = Polygon(S.POMMEL).buffer(0); r2 = P.boundary
    solid("Sword", P, lambda x, z: .012 + .07*min(r2.distance(Point(x, z))/.04, 1), STEEL, chip=.006, lines=inset(P, .04) + rays(S.POMMEL, (0, -1.62)), step=.25)
    core = S.curve(S.GRIP, .12); lathe("Sword", core, CORE, 14, .84)
    wide = lambda z: np.interp(z, [p[1] for p in core], [p[0] for p in core])
    for way in (1, -1):  # crossed cord with steel showing between
        for start in (0, math.pi):
            path = []
            for i in range(73):
                z = -1.12 + 1.42*i/72; a = way*(start + i/72*math.pi*2*2.5); d = wide(z) + .012 + .012*math.cos(2*a)*way
                path.append((d*math.cos(a), d*.84*math.sin(a), z))
            tube("Sword", path, .034, WRAP, 5)
    for z, h, w in ((.3, .1, .165), (-1.2, .09, .15), (-1.37, .05, .165)):
        lathe("Sword", [(w - .02, z - h/2), (w, z - h/2 + .018), (w, z + h/2 - .018), (w - .02, z + h/2)], STEEL, 16, .86)
    lathe("Sword", [(.146, -1.3), (.152, -1.296), (.152, -1.274), (.146, -1.27)], CYAN, 16, .86)


def shoulder():
    for front, back in S.SHOULDER:
        F, B = LineString(front), LineString(back); M = Polygon(front + back[::-1]).buffer(0); M = max(getattr(M, "geoms", [M]), key=lambda g: g.area).buffer(-.004).buffer(.004, join_style=2)
        hem = M.intersection(F.buffer(.026)); line = M.intersection(F.buffer(.052)).difference(hem)
        ridge = LineString([(.42*a[0] + .58*b[0], .42*a[1] + .58*b[1]) for a, b in zip([F.interpolate(i/20, True).coords[0] for i in range(21)], [B.interpolate(i/20, True).coords[0] for i in range(21)])])
        def high(x, z):
            p = Point(x, z); r = ridge.distance(p); a, b = F.distance(p), B.distance(p); return min(.008 + .085*(1 - r/(r + min(a, b) + 1e-6)), .004 + .4*(a + b))
        solid("Shoulder", M.difference(F.buffer(.052)), high, FACE, chip=.006, lines=[ridge], step=.12)
        solid("Shoulder", line, lambda x, z: high(x, z) + .004, CYAN, chip=.002, step=.4)
        solid("Shoulder", hem, high, KEEN, chip=.003, step=.4)


if VIEW == "game":
    sword(); hilt(); shoulder(); fx.pieces(); fx.paint(OUT)
    done = export(OUT, ("Sword", "Shoulder")); bake([done["Sword"], done["Shoulder"]], OUT, 4096 if SAMPLES > 24 else 2048, SAMPLES, THREADS)
    save(done, os.path.join(OUT, "zerosecond.glb")); sys.exit()
if VIEW == "cuts":  # the twelve parts of the cuts alone, on the pictures that are already there
    fx.cuts(); save(export(OUT), os.path.join(OUT, "cuts.glb")); sys.exit()
mid = (-.3, 0, 2.05)
VIEWS = {"front": ((-.3, -12, 2.05), mid, 8.6, 760, 1500), "back": ((3, 11, 3), mid, 8.6, 760, 1500), "side": ((12, -2, 1.2), mid, 8.6, 420, 1500), "three": ((-6, -9, 4), mid, 8.6, 760, 1500),
         "hilt": ((-3, -10, 1.8), (-.2, 0, .9), 3.1, 1300, 1300), "tip": ((-2, -10, 5), (-.2, 0, 4.6), 3.2, 900, 1300), "small": ((-3, -11, 3), mid, 8.6, 110, 220),
         "effects": ((-3, -9, 7), (0, 0, 0), 9, 1600, 900), "echo": ((-3, -9, 7), (0, 0, 2.2), 8.6, 700, 900),
         "shoulder": ((-1, -9, 2), (.6, 0, .5), 2.4, 900, 900)}
if VIEW == "shoulder":
    shoulder()
elif VIEW in ("effects", "echo"):
    fx.pieces(); fx.show(os.path.dirname(OUT)); done = export(OUT)
    for i, (name, o) in enumerate(done.items()):
        big = {"S": 3.2, "L": 3, "F": .8}.get(name[0], 1) if not name.startswith(("Stone", "Spark")) else .8
        o.scale = (big*(.06 if name in ("Line", "Scar") else 1),)*2 + (big,) if name != "Echo" else (1, 1, 1); o.rotation_euler.z = math.pi
        o.location = (0, 0, 0) if name == "Echo" else (-2.3, 1, 0) if name.startswith("Slash") else (2.3, 1, -.3) if name.startswith("Shard") else (-3.6 + (i - 12)*.95, -2.4, 0)
        o.hide_render = (name == "Echo") != (VIEW == "echo")
else:
    sword(); hilt()
shoot(OUT, *VIEWS[VIEW], SAMPLES, THREADS)

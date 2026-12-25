# The pieces of the Demon Hands, built by script: a claw gauntlet for each hand, the floating demon arm with bending
# fingers, and one closed fist for the storm. Every piece is sculpted fine (blobs melted together, plates laid on the
# skin), then thinned, and the fine one is baked onto the thin one.
# blender -b --factory-startup -P build.py -- <view|game> <out> [samples] [threads]
# Blender space: z runs to the fingers, -y is the back of the hand, a right hand has its thumb at -x. Roblox: (x, z, -y).
import math, os, random, sys

import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.bvhtree import BVHTree

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES = int(more[0]) if more else 12
THREADS = int(more[1]) if len(more) > 1 else 4
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
R = math.radians


# ---------------------------------------------------------------- materials
def rgb(h):
    return tuple(((int(h[i:i + 2], 16)/255 + .055)/1.055)**2.4 if int(h[i:i + 2], 16) > 10 else int(h[i:i + 2], 16)/255/12.92 for i in (0, 2, 4)) + (1,)


def ramp(t, stops, link):
    n = t.nodes.new("ShaderNodeValToRGB"); e = n.color_ramp.elements
    e[0].position, e[0].color = stops[0][0], rgb(stops[0][1]); e[1].position, e[1].color = stops[-1][0], rgb(stops[-1][1])
    for p, c in stops[1:-1]:
        e.new(p).color = rgb(c)
    t.links.new(link, n.inputs[0]); return n.outputs[0]


def matter(name, stops, rough, metallic, grain, stretch, bump, cracks, cells=None):
    """Colour from how the surface bends (dark in the creases, light on the edges) and from a grain; `cracks` = (lines
    per stud, width, share): glowing rings round the middle that a piece names (`rune`), broken off by a slow noise."""
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    new = lambda kind, **k: [setattr(n := t.nodes.new("ShaderNode" + kind), a, v) for a, v in k.items()] and n if k else t.nodes.new("ShaderNode" + kind)
    math_ = lambda op, a, c: (n := new("Math", operation=op), [t.links.new(x, n.inputs[i]) if hasattr(x, "links") else setattr(n.inputs[i], "default_value", x) for i, x in enumerate((a, c))], n.outputs[0])[2]
    co = new("TexCoord").outputs["Object"]; mp = new("Mapping"); mp.inputs["Scale"].default_value = stretch; t.links.new(co, mp.inputs[0])
    noise = new("TexNoise"); noise.inputs["Scale"].default_value = grain; noise.inputs["Detail"].default_value = 5; noise.inputs["Distortion"].default_value = .6; t.links.new(mp.outputs[0], noise.inputs["Vector"])
    geo = new("NewGeometry").outputs["Pointiness"]
    bend = new("MapRange"); bend.inputs[1].default_value, bend.inputs[2].default_value = .42, .58; t.links.new(geo, bend.inputs[0])
    mix = math_("ADD", math_("MULTIPLY", bend.outputs[0], .72), math_("MULTIPLY", noise.outputs[0], .3))
    height = noise.outputs[0]
    if cells:  # (scale, how dark, how deep, rounded): scales of a hide, or chips of glass
        big, dark, deep, kind = cells
        push = new("VectorMath", operation="MULTIPLY_ADD"); push.inputs[1].default_value = (.25,)*3; t.links.new(noise.outputs["Color"], push.inputs[0]); t.links.new(mp.outputs[0], push.inputs[2])
        cell = new("TexVoronoi", feature=kind); cell.inputs["Scale"].default_value = big; t.links.new(push.outputs[0], cell.inputs["Vector"])
        edge = math_("MINIMUM", math_("MULTIPLY", cell.outputs["Distance"], 5.), 1.) if kind == "DISTANCE_TO_EDGE" else cell.outputs["Distance"]
        mix = math_("ADD", mix, math_("MULTIPLY", math_("SUBTRACT", edge, .6), dark)); height = math_("ADD", height, math_("MULTIPLY", edge, deep))
    colour = ramp(t, stops, mix)
    glow = None
    if cracks:
        lines, width, share = cracks
        far = new("Attribute", attribute_name="rune").outputs["Fac"]
        warp = new("TexNoise"); warp.inputs["Scale"].default_value = 5; t.links.new(co, warp.inputs["Vector"])
        gate = new("TexNoise"); gate.inputs["Scale"].default_value = 3.4; t.links.new(co, gate.inputs["Vector"])
        wave = math_("PINGPONG", math_("ADD", math_("MULTIPLY", far, lines), math_("MULTIPLY", warp.outputs[0], .8)), .5)
        wide = math_("MULTIPLY", math_("MINIMUM", math_("MAXIMUM", math_("SUBTRACT", gate.outputs[0], 1 - share), 0.), .12), width/.12)
        wide = math_("MULTIPLY", wide, math_("GREATER_THAN", far, 0.))
        line = new("MapRange", interpolation_type="SMOOTHSTEP"); t.links.new(wave, line.inputs[0]); t.links.new(math_("ADD", wide, .0001), line.inputs[2]); line.inputs[3].default_value, line.inputs[4].default_value = 1, 0
        on = math_("MULTIPLY", line.outputs[0], math_("GREATER_THAN", wide, .004)); glow = on
        lava = ramp(t, ((0, "FF1E46"), (.6, "FF4A5A"), (1, "FFB9A6")), on)
        blend = new("Mix", data_type="RGBA"); t.links.new(math_("MINIMUM", math_("MULTIPLY", on, 2.2), 1.), blend.inputs[0]); t.links.new(colour, blend.inputs[6]); t.links.new(lava, blend.inputs[7]); colour = blend.outputs[2]
        height = math_("SUBTRACT", height, math_("MULTIPLY", on, .9))
    t.links.new(colour, b.inputs["Base Color"]); b.inputs["Metallic"].default_value = metallic
    rr = new("MapRange"); rr.inputs[3].default_value, rr.inputs[4].default_value = rough + .14, rough - .08; t.links.new(mix, rr.inputs[0]); t.links.new(rr.outputs[0], b.inputs["Roughness"])
    bu = new("Bump"); bu.inputs["Strength"].default_value = bump; bu.inputs["Distance"].default_value = .03; t.links.new(height, bu.inputs["Height"]); t.links.new(bu.outputs[0], b.inputs["Normal"])
    if glow:
        t.links.new(colour, b.inputs["Emission Color"]); t.links.new(math_("MULTIPLY", glow, 2.6), b.inputs["Emission Strength"])
    elif name == "Light":
        t.links.new(colour, b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 2.6
    return m


HIDE = matter("Hide", ((.1, "1A010C"), (.34, "50051A"), (.55, "960E2A"), (.75, "CF2440"), (.97, "FF7A6E")), .5, 0., 5., (1.6, 1.6, .55), .7, None, (3.6, .24, 1.1, "DISTANCE_TO_EDGE"))
KNUCKLE = matter("Knuckle", ((.1, "1E010C"), (.36, "64061C"), (.56, "AE1230"), (.76, "E03048"), (.97, "FFA08C")), .4, 0., 7., (1, 1, 1), .5, (6.2, .15, .6))
STONE = matter("Obsidian", ((.1, "04040B"), (.42, "0B0C1C"), (.6, "15183A"), (.74, "3A4690"), (.92, "A9B6F4")), .27, .2, 5., (1, 1, .6), .8, None, (3.4, -.12, 1.3, "F1"))
SKIN = matter("Sinew", ((.12, "0B0409"), (.45, "260A16"), (.7, "4A1322"), (.95, "8A3040")), .55, 0., 9., (1, 1, .4), .5, None)
LIGHT = matter("Light", ((.1, "FF3A1E"), (.5, "FF7A30"), (.9, "FFD08A")), .4, 0., 3., (1, 1, 1), 0., None)


# ---------------------------------------------------------------- shapes
def mesh(name, verts, faces, mat, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.validate(); me.update()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    me.materials.append(mat); me.polygons.foreach_set("use_smooth", [smooth]*len(me.polygons))
    o = bpy.data.objects.new(name, me); scene.collection.objects.link(o); return o


def curve(P, n):
    """n points on a smooth line through P (Catmull-Rom); works for tuples of any length."""
    P = [np.array(p, float) for p in P]; P = [2*P[0] - P[1], *P, 2*P[-1] - P[-2]]; out = []
    for i in range(n):
        q = i/(n - 1)*(len(P) - 3); a = min(int(q), len(P) - 4); t = q - a; p0, p1, p2, p3 = P[a:a + 4]
        out.append(.5*(2*p1 + (p2 - p0)*t + (2*p0 - 5*p1 + 4*p2 - p3)*t*t + (3*p1 - p0 - 3*p2 + p3)*t**3))
    return out


def limb(rows, mat, around=40, steps=60, square=2.):
    """A tube through rows (x, y, z, half width, half depth); `square` > 2 makes its section boxy."""
    L = curve(rows, steps); vs = []; side = V((1, 0, 0))
    for i, r in enumerate(L):
        way = V((L[min(i + 1, steps - 1)] - L[max(i - 1, 0)])[:3]).normalized(); x = (side - way*side.dot(way)).normalized(); y = way.cross(x)
        for j in range(around):
            a = 2*math.pi*j/around; c, s = math.cos(a), math.sin(a)
            k = (abs(c)**square + abs(s)**square)**(-1/square); vs.append(V(r[:3]) + x*c*k*max(r[3], .002) + y*s*k*max(r[4], .002))
    fs = [(i*around + j, i*around + (j + 1) % around, (i + 1)*around + (j + 1) % around, (i + 1)*around + j) for i in range(steps - 1) for j in range(around)]
    return mesh("limb", vs, fs + [tuple(range(around)), tuple(range((steps - 1)*around, steps*around))], mat)


def ball(p, r, mat):
    o = limb([(0, 0, math.cos(a)*-1, math.sin(a), math.sin(a)) for a in np.linspace(0, math.pi, 9)], mat, 20, 16)
    o.data.transform(Matrix.Translation(p) @ Matrix.Diagonal((*r, 1))); return o


def apply(o):
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = me; return o


def join(obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); return obs[0]


def melt(obs, mat, grid=.016, soft=7):
    """Blobs become one skin."""
    o = join(obs) if len(obs) > 1 else obs[0]; o.data.materials.clear(); o.data.materials.append(mat)
    m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = grid; m.use_smooth_shade = True
    s = o.modifiers.new("s", "SMOOTH"); s.iterations = soft; s.factor = .5
    return apply(o)


def tree(o):
    return BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())


def plate(skin, axis, turn, z0, z1, wide, mat=None, thick=.05, ridge=.07, lift=.1, chevron=.12, teeth=.1, shape=((0, .7), (.2, 1), (.55, .9), (.8, .55), (1, .02)), n=(30, 44), horn=0., rune=None):
    """`rune` (u, v): the middle of its lit rings. A shield on the skin round `axis` (x, y): from z0 to its point at z1, `wide` half its width, its point lifted off by `lift`.
    `horn` pulls the ridge up into a swept spike near the point."""
    top, low, far = [], [], []; cols, rows = n; seen = {}
    for i in range(rows):
        v = i/(rows - 1); w = float(np.interp(v, [s[0] for s in shape], [s[1] for s in shape]))
        w *= 1 + teeth*(abs(((v*3.2 + .15) % 1) - .5)*2 - .5)*(v > .25)
        for j in range(cols):
            u = 2*j/(cols - 1) - 1; z = z0 + (z1 - z0)*(v + (chevron*abs(u)*(1 - v)*.0) - chevron*abs(u)*(.3 + v*.5))
            far.append(math.hypot((u*w - rune[0])*wide*.5, (v - rune[1])*(z1 - z0)) if rune else -1)
            a = turn + u*w*wide; d = V((math.sin(a), -math.cos(a), 0)); o = V((*axis, z)); hit = skin.ray_cast(o + d*4, -d)
            if hit[0]:
                seen[j] = (hit[0] - o).dot(d); p, nn = hit[0], hit[1]
            else:
                p, nn = o + d*seen.get(j, .13), d  # past the end of the skin
            nn = (nn + d*1.5).normalized(); up = lift*v**1.6; r = (1 - abs(u))
            h = thick*min((1 - abs(u))*5, 1)*min(v*14 + .15, 1) + ridge*r**1.4*(1 - .4*v) + horn*max(0, r - .35)**1.6*math.exp(-((v - .78)/.13)**2)
            top.append(p + nn*(h + up) + V((0, 0, math.copysign(horn, z1 - z0)*.6*max(0, r - .35)**1.6*math.exp(-((v - .78)/.13)**2)))); low.append(p + nn*(up*.75 - .03))
    k = cols*rows; vs = top + low
    fs = [(i*cols + j, i*cols + j + 1, (i + 1)*cols + j + 1, (i + 1)*cols + j) for i in range(rows - 1) for j in range(cols - 1)]
    fs += [tuple(k + q for q in f[::-1]) for f in fs]
    rim = [j for j in range(cols)] + [i*cols + cols - 1 for i in range(1, rows)] + [(rows - 1)*cols + j for j in range(cols - 2, -1, -1)] + [i*cols for i in range(rows - 2, 0, -1)]
    fs += [(a, b, b + k, a + k) for a, b in zip(rim, rim[1:] + rim[:1])]
    o = mesh("plate", vs, fs, mat or STONE)
    if rune:
        o.data.attributes.new("rune", "FLOAT", "POINT").data.foreach_set("value", (far*2)[:len(o.data.vertices)])
    m = o.modifiers.new("b", "SUBSURF"); m.levels = 1; return apply(o)


def horn(P, r, mat=None, flat_=.7, steps=40, keel=.35, facets=18):
    """A horn along P whose section is an egg with a keel on the outside; `r` at the root, a point at the end, rings grown into it."""
    L = curve(P, steps); vs = []; prev = None
    for i, p in enumerate(L):
        q = i/(steps - 1); way = V(L[min(i + 1, steps - 1)] - L[max(i - 1, 0)]).normalized()
        out = V((V(L[steps//2]) - (V(L[0]) + V(L[-1]))/2)); out = (out - way*out.dot(way)); out = out.normalized() if out.length > 1e-4 else way.orthogonal().normalized(); prev = out; x = way.cross(out)
        k = r*(1 - q**1.5)**.9*(1 + .07*math.sin(q*34)*(1 - q)) + .003
        for j in range(facets):
            a = 2*math.pi*j/facets; c, s = math.cos(a), math.sin(a); vs.append(V(p) + out*c*k*(1 + keel*max(c, 0)**6) + x*s*k*flat_)
    fs = [(i*facets + j, i*facets + (j + 1) % facets, (i + 1)*facets + (j + 1) % facets, (i + 1)*facets + j) for i in range(steps - 1) for j in range(facets)]
    return mesh("horn", vs, fs + [tuple(range(facets)), tuple(range((steps - 1)*facets, steps*facets))], mat or STONE)


def moved(obs, m):
    for o in obs:
        o.data.transform(m)
    return obs


# ---------------------------------------------------------------- the demon arm (a palm is about 1 wide here)
# Joints of a right hand: where the finger sits, how it is turned (about y, then about its own length), its size.
JOINTS = [((-.45, -.05, 1.0), -10, 0, 1.0), ((-.155, -.08, 1.08), -3, 0, 1.1), ((.15, -.07, 1.05), 4, 0, 1.05), ((.43, -.03, .94), 12, 0, .9), ((-.5, .12, .3), -52, -58, 1.16)]
DIGIT = .5  # studs from a knuckle to the next joint


def forearm():
    """The hand without its fingers, and a forearm that tears into tongues of flame where the elbow would be."""
    P = [limb([(0, 0, -1.75, .46, .42), (0, 0, -1.35, .58, .53), (0, -.02, -.85, .57, .5), (0, 0, -.35, .42, .36), (0, 0, -.05, .37, .29), (0, 0, .2, .48, .29), (0, 0, .6, .6, .29), (0, -.02, .98, .6, .25), (0, -.02, 1.08, .5, .15)], HIDE, square=2.6)]
    for x, y, z, a, b, c in ((-.3, -.26, -1.0, .3, .28, .58), (.34, -.15, -.9, .28, .3, .62), (.2, .32, -.95, .24, .24, .58), (-.18, .34, -.9, .26, .22, .5), (-.4, .16, .36, .28, .26, .36), (.4, .18, .42, .22, .22, .38), (0, .19, .92, .5, .15, .13)):
        P.append(ball((x, y, z), (a, b, c), HIDE))
    for (x, y, z), *_ in JOINTS[:4]:
        P.append(ball((x, y - .05, z - .02), (.18, .22, .18), HIDE))
        P.append(limb([(x*.35, -.29, .0, .05, .06), (x*.65, -.31, .4, .06, .08), (x, -.27, .9, .07, .1)], HIDE, 12, 20))  # tendons
    skin = melt(P, HIDE); t = tree(skin); obs = [skin]
    obs.append(plate(t, (0, 0), 0, .95, -.18, .95, lift=.1, ridge=.1, chevron=.1, teeth=.12, shape=((0, .5), (.12, .92), (.4, 1), (.7, .72), (1, .02)), rune=(0, .5)))
    for turn, z0, z1, w, l, h in ((0, -.02, -.85, 1.0, .16, .2), (.0, -.42, -1.35, 1.05, .22, .2), (-.0, -.9, -1.95, 1.05, .3, .2)):
        obs.append(plate(t, (0, 0), turn, z0, z1, w, lift=l, horn=h, ridge=.11))
    for turn, z0, z1 in ((1.65, -.25, -1.05), (-1.65, -.25, -1.05), (1.7, -.75, -1.75), (-1.7, -.75, -1.75)):
        obs.append(plate(t, (0, 0), turn, z0, z1, .6, lift=.13, ridge=.08, n=(18, 30)))
    for x, y, z, k in ((0, -.62, -.5, .7), (0, -.68, -1.05, .95), (.5, -.34, -.75, .8), (-.5, -.34, -.75, .8), (.58, -.34, -1.3, 1.), (-.58, -.34, -1.3, 1.)):  # horns swept back to the elbow
        w = V((x, y, 0)).normalized()*k; obs.append(horn([(x*.8, y*.8, z + .1*k), tuple(V((x, y, z)) + w*.34 + V((0, 0, -.3*k))), tuple(V((x, y, z)) + w*.5 + V((0, 0, -1.02*k)))], .17*k, STONE, .8, 36, .5))
    # the eye in the back of the hand: a lit slit with obsidian lids
    p, nn, *_ = tree(obs[1]).ray_cast(V((0, -4, .52)), V((0, 1, 0)))
    obs.append(moved([horn([(0, 0, -.23), (0, -.035, 0), (0, 0, .23)], .062, LIGHT, 1., 24, 0)], Matrix.Translation(p + V((0, -.005, 0))))[0])
    for s in (-1, 1):
        obs.append(moved([horn([(s*.01, .02, .27), (s*.12, -.05, .08), (s*.13, -.05, -.12), (s*.015, .0, -.36)], .06, STONE, .8, 30, .5)], Matrix.Translation(p))[0])
    for i in range(13):  # the torn end
        a = 2*math.pi*i/13 + random.uniform(-.15, .15); d = V((math.sin(a), -math.cos(a), 0)); L = random.uniform(.7, 1.5); s = V((d.y, -d.x, 0))*random.uniform(-.25, .25)
        q = lambda r, z, w=0.: tuple(V((d.x*r, d.y*r*.92, z)) + s*w)
        obs.append(horn([q(.4, -1.4), q(.54, -1.8, .3), q(.46, -1.8 - L*.5, .9), q(.6, -1.8 - L, .7)], random.uniform(.17, .25), HIDE, .5, 26, .3, 10))
    return obs


def digit():
    skin = melt([limb([(0, 0, -.05, .16, .17), (0, 0, .1, .165, .17), (0, 0, .3, .14, .15), (0, 0, .5, .16, .165), (0, 0, .6, .11, .12)], HIDE, 24, 30), ball((0, .05, .25), (.14, .16, .2), HIDE)], HIDE, .012, 4)
    return [skin, plate(tree(skin), (0, 0), 0, .6, -.16, 1.3, KNUCKLE, lift=.08, ridge=.1, thick=.05, n=(24, 30), teeth=.08, rune=(0, .25))]


def talon():
    skin = melt([limb([(0, 0, -.06, .12, .13), (0, 0, .02, .155, .16), (0, .01, .2, .145, .15), (0, .03, .4, .125, .13), (0, .05, .5, .07, .07)], HIDE, 24, 30), ball((0, .05, .14), (.1, .11, .14), HIDE)], HIDE, .012, 4)
    return [skin, plate(tree(skin), (0, 0), 0, .42, -.12, 1.3, KNUCKLE, lift=.07, ridge=.09, thick=.045, n=(22, 26), teeth=.08, rune=(0, .3)),
            horn([(0, -.03, .26), (0, -.09, .55), (0, -.02, .88), (0, .2, 1.18)], .155, STONE, .75, 36, .6)]


def finger(i, bend, tip):
    """One posed finger as copies: for the closed fist and for pictures."""
    p, yaw, roll, k = JOINTS[i]; base = Matrix.Translation(p) @ Matrix.Rotation(R(yaw), 4, "Y") @ Matrix.Rotation(R(roll), 4, "Z") @ Matrix.Scale(k, 4)
    a = base @ Matrix.Rotation(-R(bend), 4, "X"); return moved(digit(), a) + moved(talon(), a @ Matrix.Translation((0, 0, DIGIT)) @ Matrix.Rotation(-R(tip), 4, "X"))


FIST = [(84, 96), (88, 98), (87, 98), (84, 96), (42, 62)]
CLAW = [(12, 30), (4, 34), (6, 34), (14, 32), (6, 26)]


def fist():
    obs = forearm()
    for i, (a, b) in enumerate(FIST):
        obs += finger(i, a, b)
    return obs


# ---------------------------------------------------------------- the gauntlet: the arm of the wearer is a block, 1 x 1, that ends at z = 0
def gauntlet():
    core = melt([limb([(0, 0, -.42, .55, .55), (0, 0, -.04, .56, .55), (0, 0, .12, .6, .48), (0, -.02, .3, .61, .4), (0, -.06, .5, .6, .34), (0, -.06, .57, .5, .2)], HIDE, square=3.2), ball((-.44, .2, .1), (.22, .26, .3), HIDE), ball((.36, .3, .12), (.2, .2, .28), HIDE)] + [limb([(x*.6, -.5, -.05, .05, .05), (x*.85, -.45, .2, .06, .07), (x, -.38, .45, .08, .1)], HIDE, 12, 20) for x in (-.42, -.14, .14, .42)], HIDE, .018, 5)
    cuff = melt([limb([(0, 0, -1.45, .6, .6), (0, 0, -1.1, .61, .61), (0, 0, -.5, .585, .585), (0, 0, -.22, .6, .6), (0, 0, -.14, .56, .56)], HIDE, 48, square=4.5)], HIDE, .02, 3)
    t = tree(cuff); obs = [core, cuff]
    for turn, z0, z1, w, l in ((0, -.12, -.8, .68, .1), (0, -.46, -1.25, .74, .14), (0, -.86, -1.85, .7, .2)):
        obs.append(plate(t, (0, 0), turn, z0, z1, w, lift=l, ridge=.12, teeth=.2, chevron=.2))
    for s in (-1, 1):
        for z0, z1 in ((-.15, -.85), (-.6, -1.55)):
            obs.append(plate(t, (0, 0), s*1.45, z0, z1, .56, lift=.12, ridge=.1, n=(22, 32), teeth=.2, chevron=.2))
        obs.append(plate(t, (0, 0), math.pi + s*.42, -.2, -1.0, .4, lift=.06, ridge=.08, n=(18, 28), teeth=.2, chevron=.2))
        obs.append(plate(t, (0, 0), math.pi + s*.36, -.75, -1.75, .44, lift=.1, ridge=.08, n=(18, 28), teeth=.2, chevron=.2))
        obs.append(plate(t, (0, 0), s*.8, -.95, -1.8, .34, lift=.12, ridge=.08, n=(18, 28), teeth=.2, chevron=.2))
        obs.append(plate(t, (0, 0), s*2.3, -.9, -1.85, .34, lift=.12, ridge=.08, n=(18, 28), teeth=.2, chevron=.2))
    for x, y, z, k in ((0, -.68, -.4, .55), (0, -.7, -.85, .72), (.55, -.5, -.5, .62), (.6, -.5, -.95, .85), (-.52, -.55, -.5, .5), (-.52, -.55, -.95, .6)):  # horns swept back along the arm
        w = V((x, y, 0)).normalized()*k; obs.append(horn([(x*.85, y*.85, z + .1*k), tuple(V((x, y, z)) + w*.3 + V((0, 0, -.26*k))), tuple(V((x, y, z)) + w*.46 + V((0, 0, -.98*k)))], .17*k, STONE, .8, 36, .5))
    c = tree(core)
    obs.append(plate(c, (0, 0), 0, .46, -.42, .74, KNUCKLE, lift=.1, ridge=.1, thick=.06, shape=((0, .8), (.15, 1), (.5, .85), (.8, .5), (1, .02)), rune=(0, .39)))  # back of the hand
    p, nn, *_ = tree(obs[-1]).ray_cast(V((0, -4, .12)), V((0, 1, 0)))
    obs.append(moved([horn([(0, 0, -.17), (0, -.03, 0), (0, 0, .17)], .06, LIGHT, 1., 24, 0)], Matrix.Translation(p + V((0, -.02, 0))))[0])
    for s in (-1, 1):
        obs.append(moved([horn([(s*.02, .0, .24), (s*.125, -.05, .06), (s*.13, -.05, -.1), (s*.02, .0, -.31)], .05, STONE, .8, 28, .5)], Matrix.Translation(p))[0])
    for i, x in enumerate((-.42, -.14, .14, .42)):  # knuckles, folded fingers with claws, spikes
        k = (1, 1.1, 1.06, .92)[i]; m = Matrix.Translation((x, -.24, .5)) @ Matrix.Rotation(R((-5, -1, 2, 6)[i]), 4, "Y") @ Matrix.Diagonal((.95*k, 1.1*k, 1.1*k, 1))
        a = m @ Matrix.Rotation(-R(82), 4, "X"); obs += moved(digit(), a) + moved(talon(), a @ Matrix.Translation((0, 0, DIGIT)) @ Matrix.Rotation(-R(100), 4, "X"))
        obs.append(horn([(x, -.34, .46), (x*1.04, -.5, .66), (x*1.1, -.52, .92)], .11*k, STONE, .8, 30, .5))
    m = Matrix.Translation((-.5, .05, .02)) @ Matrix.Rotation(R(-24), 4, "Y") @ Matrix.Rotation(R(-60), 4, "Z") @ Matrix.Scale(.92, 4)
    a = m @ Matrix.Rotation(-R(34), 4, "X"); obs += moved(digit(), a) + moved(talon(), a @ Matrix.Translation((0, 0, DIGIT)) @ Matrix.Rotation(-R(66), 4, "X"))
    for o in obs:  # the side to the body is flat, or it would sit in the chest
        for v in o.data.vertices:
            if v.co.x < -.5 and v.co.z < -.1:
                v.co.x = -.5 + (v.co.x + .5)*.4
    return obs


# ---------------------------------------------------------------- pieces of the effects, all of one colour that the game gives them
def gust():
    """The air a fist tears along: strands that hug the knuckles at z = 0 and run out behind."""
    obs = []
    for i in range(12):
        a = 2*math.pi*(i + random.uniform(-.3, .3))/12; L = random.uniform(1.4, 3.6); r = random.uniform(.8, 1.); w = random.uniform(.25, .7)
        q = lambda k, z, t: (math.sin(a + t)*k*r, math.cos(a + t)*k*r, z)
        obs.append(horn([q(.35, .3, 0), q(.86, .02, 0), q(1.06, -L*.35, w*.3), q(.9, -L*.7, w*.7), q(.55, -L, w)], random.uniform(.12, .24), LIGHT, .3, 26, .2, 8))
    return obs


def wave():
    """A blow that spreads: torn tongues round a hollow middle, some long, some short, none alike."""
    obs = []
    for i in range(26):
        a = 2*math.pi*(i + random.uniform(-.35, .35))/26; L = random.choice((.35, .5, .6, .9, 1.5)); t = random.uniform(-.1, .3); q = lambda k, z, t: (math.sin(a + t)*k, math.cos(a + t)*k, z)
        obs.append(horn([q(.98, 0, -.16), q(1.05, .05, 0), q(1.05 + L*.5, .1, t*.5), q(1.05 + L, .02, t)], random.uniform(.09, .2), LIGHT, .35, 24, .2, 8))
    return obs


def fangs():
    """Obsidian that breaks out of the ground round a hole."""
    obs = []
    for i in range(15):
        a = 2*math.pi*(i + random.uniform(-.3, .3))/15; h = random.uniform(.7, 2.); r = random.uniform(.85, 1.15); q = lambda k, z: (math.sin(a)*k, math.cos(a)*k, z)
        obs.append(horn([q(r*.8, -.5), q(r, .1), q(r + h*.2, h*.6), q(r + h*.16, h)], random.uniform(.2, .36), STONE, .7, 40, .6, 18))
    return obs


def tail():
    """What the wielder's own eyes see of a cuff: it runs out in torn tongues, as the demon's arms do."""
    obs = [limb([(0, 0, -1.4, .55, .55), (0, 0, -1.55, .5, .5), (.03, .02, -1.85, .32, .32), (.05, .03, -2.3, .1, .1)], STONE, 20, 14, square=3.4)]
    for ring, many, r0, z0 in ((0, 13, .5, -1.32), (1, 8, .32, -1.6)):
        for i in range(many):
            a = 2*math.pi*(i + random.uniform(-.3, .3))/many; L = random.uniform(.55, 1.15); w = random.uniform(.3, .8)
            q = lambda k, z, t: (math.sin(a + t)*k*r0, math.cos(a + t)*k*r0, z)
            obs.append(horn([q(1, z0, 0), q(1.22, z0 - L*.3, w*.3), q(1.1, z0 - L*.7, w*.7), q(.7, z0 - L, w)], random.uniform(.12, .19), STONE, .5, 16, .5, 8))
    return obs


def shard():
    return [mesh("shard", [(0, 0, .7), (.16, .05, .1), (-.05, .15, .05), (-.15, -.06, .16), (.04, -.12, 0), (.02, .02, -.5)], [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)], STONE, False)]


exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "show.py")).read(), "show.py", "exec"))

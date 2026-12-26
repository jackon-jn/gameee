"""Builds the star bull of the Constellation's last blow: Body (night, with mane and tail), Horns and Stars, all on one rig, and its gallop.
The skeleton and the motion are those of the animated bull of Quaternius (CC0, poly.pizza/m/a8PIIYwF7r); the body is our own.
BULL=<that .glb> Blender -b --factory-startup --python-exit-code 1 -P art/constellation/bull.py -- <view> <out.png> [samples] [threads]
Views: three side front, run0..run7 (the gallop), ram0..ram7, or game: <out> is then a folder for bull.glb, its skin and motion.json.
The bull looks along -Y and stands on 0."""
import json, math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
import bmesh, bpy, openvdb
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.bvhtree import BVHTree

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
random.seed(5)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------------------------------------------------------- the skeleton: where every bone is at rest and in each frame
# our bone: (its joint, where it ends, radius of the flesh round it)
L = lambda s: {
    "Thigh" + s: ("BackLeg." + s, "BackUpperLeg." + s, .62), "Shin" + s: ("BackUpperLeg." + s, "BackLowerLeg." + s, .34), "Hock" + s: ("BackLowerLeg." + s, "FFB." + s, .2),
    "Arm" + s: ("FrontUpperLeg." + s, "FrontLowerLeg." + s, .42), "Fore" + s: ("FrontLowerLeg." + s, "FF." + s, .22)}
BONES = {"Hip": ("Back", "Torso", .8), "Waist": ("Torso", "Torso2", 1.), "Chest": ("Torso2", "Neck1", 1.1), "Neck1": ("Neck1", "Neck2", .9), "Neck2": ("Neck2", "Neck3", .75), "Neck3": ("Neck3", "Head", .6),
         "Head": ("Head", None, .5), **L("L"), **L("R"), "Tail1": ("Tail1", "Tail3", .12), "Tail2": ("Tail3", "Tail5", .12), "Tail3": ("Tail5", "Tail7", .12), "Tail4": ("Tail7", None, .12)}
bpy.ops.import_scene.gltf(filepath=os.environ["BULL"])
rig = [o for o in scene.objects if o.type == "ARMATURE"][0]
rest = {b: rig.matrix_world @ rig.data.bones[src[0]].matrix_local for b, src in BONES.items()}
joint = {b.name: rig.matrix_world @ b.head_local for b in rig.data.bones}
ENDS = {b: (joint[a], joint[c] if c else joint[a] + (V((0, -.9, -.5)) if b == "Head" else V((0, .05, -.6)))) for b, (a, c, _) in BONES.items()}

TAIL = [(0, 2.35, 4.0), (0, 2.8, 3.95), (0, 2.92, 3.4), (0, 2.92, 2.7), (0, 3.0, 1.2)]  # our own: that of the source hangs to one side
for i in range(4):
    ENDS["Tail%d" % (i + 1)] = V(TAIL[i]), V(TAIL[i + 1]); rest["Tail%d" % (i + 1)] = Matrix.Translation(TAIL[i])


def frames(name, count):
    """Per frame and bone: the turn and the way from rest, as a matrix."""
    act = [a for a in bpy.data.actions if a.name.split("|")[-1] == name][0]
    rig.animation_data_create(); rig.animation_data.action = act
    if act.slots:
        rig.animation_data.action_slot = act.slots[0]
    out = []
    for i in range(count):
        t = act.frame_range[0] + (act.frame_range[1] - act.frame_range[0])*i/count
        scene.frame_set(int(t), subframe=t % 1); bpy.context.view_layer.update()
        now = {}
        for b, (src, *_) in BONES.items():
            m = rig.matrix_world @ rig.pose.bones[src].matrix @ rest[b].inverted()
            now[b] = Matrix.Translation(m @ rest[b].translation) @ m.to_quaternion().to_matrix().to_4x4() @ Matrix.Translation(-rest[b].translation)
        now["Tail1"] = now["Hip"]
        for k in range(1, 5):  # it streams behind and a wave runs down it
            at, a = V(TAIL[k - 1]), 2*math.pi*i/count - k*.9; up, side = (.1, .5, .35, .25)[k - 1] + .16*math.sin(a), .13*math.sin(a + 1)
            now["Tail%d" % k] = now["Tail%d" % max(k - 1, 1)] @ Matrix.Translation(at) @ Matrix.Rotation(up, 4, "X") @ Matrix.Rotation(side, 4, "Z") @ Matrix.Translation(-at)
        out.append(now)
    return out


RUN, RAM = frames("Gallop", 14), frames("Attack_Headbutt", 12)
for o in list(scene.objects):
    bpy.data.objects.remove(o)

# ---------------------------------------------------------------- materials
source = open(os.path.join(HERE, "..", "sunspear", "build.py")).read()
part = lambda a, b: source[source.index(a):source.index(b)]
HEAD, PIECE = False, {}
exec(part("def metal(", "def plain(").replace("default_value = .02\n", "default_value = .05\n").replace("default_value = .16", "default_value = .5"))
exec(part("def plain(", "GOLD = metal(") + part("def add(piece", "def rings(") + part("def tube(", "def ribbon("))


def night(name, col, edge, deep, clouds, stars):
    """The sky as a hide: indigo, clouds of blue and cyan running along the body, far stars, and light where the shape has an edge."""
    m = metal(name, col, edge, deep, .5); t = m.node_tree; b = t.nodes["Principled BSDF"]
    new = lambda k: t.nodes.new("ShaderNode" + k)
    where, scale, noise, ramp, mix, far, dot, top = (new(k) for k in ("TexCoord", "Mapping", "TexNoise", "ValToRGB", "Mix", "TexVoronoi", "MapRange", "Mix"))
    scale.inputs["Scale"].default_value = (1.1, .55, 1.1); noise.inputs["Scale"].default_value = 1.15; noise.inputs["Detail"].default_value = 6; noise.inputs["Distortion"].default_value = 1.4
    for a, c in ((where.outputs["Object"], scale.inputs[0]), (scale.outputs[0], noise.inputs["Vector"]), (noise.outputs[0], ramp.inputs[0]), (where.outputs["Object"], far.inputs["Vector"]), (far.outputs["Distance"], dot.inputs[0])):
        t.links.new(a, c)
    for i, (at, c) in enumerate(((.42, (0, 0, 0, 1)), (.54, (.012, .035, .2, 1)), (.63, (.02, .17, .42, 1)), (.74, (.12, .5, .7, 1)))):
        e = ramp.color_ramp.elements[i] if i < 2 else ramp.color_ramp.elements.new(at); e.position, e.color = at, c
    far.inputs["Scale"].default_value = 4.2
    for i, v in enumerate((.035, .085, stars, 0)):
        dot.inputs[i + 1].default_value = v
    old = b.inputs["Base Color"].links[0].from_socket
    mix.data_type = top.data_type = "RGBA"; mix.blend_type = "ADD"; mix.inputs[0].default_value = clouds
    t.links.new(old, mix.inputs[6]); t.links.new(ramp.outputs[0], mix.inputs[7]); t.links.new(dot.outputs[0], top.inputs[0]); t.links.new(mix.outputs[2], top.inputs[6]); top.inputs[7].default_value = (1, .92, .74, 1)
    t.links.new(top.outputs[2], b.inputs["Base Color"]); b.inputs["Metallic"].default_value = 0
    return m


HIDE = night("hide", (.016, .02, .085), (.1, .4, .62), (.003, .003, .016), 1., 1)
MANE = night("mane", (.014, .025, .11), (.16, .55, .75), (.003, .004, .02), 1.2, 0)
HORN = metal("horn", (.3, .165, .075), (1, .72, .38), (.06, .03, .02), .36)
GOLD = metal("gold", (.8, .53, .22), (1, .88, .6), (.16, .07, .025), .25)
STAR = plain("star", (1, .66, .27), .2, (1, .62, .24), 1.25)
LINK = plain("link", (.25, .72, .9), .3, (.12, .6, .9), .9)


# ---------------------------------------------------------------- sculpting with distances (as the dragon of the Inkdragon)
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
    g = np.stack(np.meshgrid(*[low[i] + np.arange(n[i])*step for i in range(3)], indexing="ij"), -1).astype(np.float32); g[..., 0] = abs(g[..., 0])
    grid = openvdb.FloatGrid(4*step); grid.copyFromArray(np.clip(field(g), -4*step, 4*step).astype(np.float32)); grid.gridClass = openvdb.GridClass.LEVEL_SET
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


def lock(P, wide, n=8, flat=.34, both=True, more=0, root=.5):
    """A strand of the mane: sharp at both edges, swells after its start, runs out to a point. `more`: thinner ones beside it."""
    line = [V(p) for p in curve(P, n)]
    for _ in range(more):
        d = V([random.uniform(-.14, .14) for _ in range(3)]); e = V([random.uniform(-.4, .4) for _ in range(3)])
        lock([V(p) + d + e*(i/(len(P) - 1))**1.4 for i, p in enumerate(P)], wide*random.uniform(.4, .6), n, flat, both, 0, root)
    A = 4; vs, across = [], None
    for i, p in enumerate(line):
        q = i/(n - 1); way = (line[min(i + 1, n - 1)] - line[max(i - 1, 0)]).normalized()
        across = way.cross(V((p.x*2, .001, .6))) if across is None else across; across = (across - way*across.dot(way)).normalized(); up = across.cross(way)
        r = max(wide*(root + (1 - root)*math.sin(min(q*2.6, math.pi/2)))*(1 - q**2.4), .004)
        vs += [p + across*r*math.cos(t) + up*r*flat*math.sin(t) for t in (2*math.pi*k/A for k in range(A))]
    fs = [(i*A + k, i*A + (k + 1) % A, i*A + A + (k + 1) % A, i*A + A + k) for i in range(n - 1) for k in range(A)] + [tuple(range(A)), tuple(range(len(vs) - A, len(vs)))]
    for s in ((1, -1) if both else (1,)):
        add("Body", [(v.x*s, v.y, v.z) for v in vs], fs, MANE, 50)


def body(p):
    d = path(p, [(0, 2.1, 3.3), (0, .6, 3.0), (0, -.9, 3.05), (0, -1.9, 3.0)], [.8, .84, 1.08, 1.0], .5, (.92, 1, 1.05))
    d = smin(d, path(p, [(0, -.5, 3.7), (0, -1.55, 4.05), (0, -2.5, 3.85)], [.42, .74, .55], .4, (.8, 1, 1)), .5)  # the hump
    d = smin(d, path(p, [(0, -1.9, 3.35), (0, -3.0, 3.6), (0, -3.95, 3.85)], [1.0, .8, .58], .4, (.8, 1, 1)), .4)  # neck
    d = smin(d, path(p, [(0, -2.0, 2.15), (0, -2.9, 2.6), (0, -3.7, 3.15)], [.34, .24, .16], .3, (.45, 1, 1)), .3)  # loose skin under it
    d = smin(d, cone(p, (.42, 1.75, 3.45), (.6, 1.75, 2.6), .66, .55), .3)  # haunch
    d = smin(d, path(p, [(.57, 1.8, 2.7), (.6, 1.62, 2.15), (.57, 2.5, 1.33), (.57, 2.42, .5), (.57, 2.3, .24)], [.5, .38, .185, .125, .14], .14), .22)
    d = smin(d, cone(p, (.55, -1.75, 3.3), (.68, -1.95, 2.35), .58, .5), .28)  # shoulder
    d = smin(d, path(p, [(.62, -1.93, 2.4), (.62, -2.0, 1.2), (.61, -1.93, .5), (.61, -2.0, .24)], [.46, .2, .125, .14], .12), .22)
    d = smin(d, cone(p, (.61, -2.03, 1.24), (.61, -2.03, 1.1), .19, .17), .08)  # knee
    for y in (-.35, .1, .55, 1.0):  # ribs
        d = -smin(-d, path(p, [(.9, y, 3.5), (1.06, y + .12, 3.0), (.84, y + .3, 2.45)], [.0, .035, .0]), .16)
    d = -smin(-d, path(p, [(1.0, -1.05, 3.9), (1.12, -1.12, 3.1), (.95, -1.2, 2.3)], [.02, .07, .02]), .2)  # behind the shoulder
    d = -smin(-d, path(p, [(1.0, 1.05, 3.6), (1.0, 1.1, 2.9)], [.03, .07]), .2)
    # head: short, broad, the brow heavy
    d = smin(d, cone(p, (0, -4.08, 3.98), (0, -4.5, 3.6), .54, .44, (1.02, 1, 1)), .22)
    d = smin(d, cone(p, (0, -4.5, 3.6), (0, -5.12, 2.98), .4, .29, (1, 1, .95)), .14)
    d = smin(d, cone(p, (.15, -5.2, 3.0), (.17, -5.3, 2.84), .2, .16), .07)  # muzzle
    d = smin(d, path(p, [(.05, -4.62, 4.12), (.34, -4.6, 3.98), (.5, -4.38, 3.86)], [.17, .2, .09]), .07)  # brow
    d = smin(d, cone(p, (.27, -4.25, 3.4), (.2, -4.75, 3.02), .24, .15), .14)  # jaw
    d = -smin(-d, cone(p, (.5, -4.78, 3.68), (.62, -4.74, 3.66), .13, .17), .05)  # eye
    d = -smin(-d, cone(p, (.16, -5.54, 3.02), (.36, -5.42, 2.9), .1, .13), .03)  # nostril
    d = -smin(-d, path(p, [(0, -5.62, 2.66), (.25, -5.45, 2.68), (.4, -5.1, 2.82)], [.055, .055, .03]), .03)  # mouth
    d = smin(d, path(p, [(0, -4.7, 3.86), (0, -5.1, 3.42), (0, -5.3, 3.18)], [.1, .12, .08]), .1)  # bridge of the nose
    d = smin(d, path(p, [(.42, -4.05, 3.95), (.8, -3.95, 3.92), (1.15, -3.85, 3.72)], [.1, .17, .02], .05, (1, .6, 1)), .06)  # ear
    return d


sculpt("Body", body, (-1.6, -5.9, .1), (1.6, 3.4, 5.2), .055, HIDE, 5200)
for s in (1, -1):  # hooves: gold, cut
    for y, x in ((2.24, .57), (-2.06, .61)):
        for toe in (.075, -.075):
            tube("Horns", [(s*x + toe*.7, y + .07, .5), (s*x + toe, y + .02, .3), (s*x + toe*1.2, y - .1, .0)], lambda q: .1 + .05*q, HORN, 6)
# horns: out, forward and up, as on the spear
H = np.array(curve([(.3, -4.2, 4.2), (.85, -4.24, 4.3), (1.36, -4.5, 4.38), (1.72, -4.95, 4.62), (1.82, -5.42, 5.04), (1.7, -5.78, 5.56), (1.4, -5.98, 6.08)], 41))
R = lambda q: float(np.interp(q, [0, .2, .5, .75, .9, 1], [.27, .255, .2, .125, .06, .006]))
BANDS = [(.075, .03, 1.16, GOLD), (.17, .014, 1.09, HORN), (.23, .014, 1.09, HORN), (.29, .014, 1.08, HORN), (.6, .03, 1.2, GOLD)]  # middle, half length, how wide
for s in (1, -1):  # one skin from skull to point: the bull is see-through, so a cap inside the horn would show as a hole
    Q = sorted({round(q, 4) for q in np.linspace(0, 1, 34) if all(abs(q - m) > h*1.5 for m, h, *_ in BANDS)} | {round(m + h*k, 4) for m, h, *_ in BANDS for k in (-1.02, -.8, .8, 1.02)})
    wide = lambda q: next((w for m, h, w, _ in BANDS if abs(q - m) < h), 1.)
    skin_of = lambda q: next((c for m, h, _, c in BANDS if abs(q - m) < h*1.02), HORN if q < .6 else GOLD)
    P = [V((s*np.interp(q*40, range(41), H[:, 0]), np.interp(q*40, range(41), H[:, 1]), np.interp(q*40, range(41), H[:, 2]))) for q in Q]; n = 10; rows = []; up = V((0, 0, 1))
    for i, p in enumerate(P):
        way = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); up = (up - way*up.dot(way)).normalized(); out = way.cross(up)
        rows += [p + (out*math.cos(2*math.pi*k/n) + up*math.sin(2*math.pi*k/n))*R(Q[i])*wide(Q[i]) for k in range(n)]
    for mat in (HORN, GOLD):
        F = [(i*n + k, i*n + (k + 1) % n, i*n + n + (k + 1) % n, i*n + n + k)[::s] for i in range(len(Q) - 1) if skin_of((Q[i] + Q[i + 1])/2) is mat for k in range(n)]
        used = sorted({v for f in F for v in f}); add("Horns", [rows[v] for v in used], [tuple(used.index(v) for v in f) for f in F], mat, 40)
ring = [(.2*math.sin(a), -5.47 - .06*(1 - math.cos(a)), 2.76 + .2*math.cos(a)) for a in np.linspace(.35, 2*math.pi - .35, 15)]  # a ring in the nose, open where it goes in
tube("Horns", ring, .045, GOLD, 6)
# mane: strands of night that stream back from brow, neck and chest; a brush at the tail; a little at the heels
for i in range(8):  # the crest: broad blades, each lying on the next
    y, z = np.interp(i, [0, 2, 5, 7], [-4.35, -3.6, -2.2, -1.1]), np.interp(i, [0, 2, 5, 7], [4.35, 4.3, 4.6, 4.5]); t = 1.1 - .05*i; x = .1*(-1)**i
    lock([(0, y - .15, z - .25), (x, y + .3*t, z + .4*t), (x*1.6, y + 1.0*t, z + .62*t), (x*2.4, y + 1.95*t, z + .5*t)], .42*t, 9, .22, both=False, more=1)
for i in range(6):  # the sides of the neck, swept back over the shoulder
    y, z = np.interp(i, [0, 5], [-4.1, -1.7]), np.interp(i, [0, 2, 5], [4.1, 4.15, 4.35]); x = np.interp(i, [0, 2, 5], [.36, .5, .62])
    lock([(x - .2, y - .1, z), (x + .22, y + .4, z - .25), (x + .34, y + 1.0, z - .7), (x + .52, y + 1.75, z - .85)], .4, 9, .22, more=1)
for y, z in ((-3.7, 3.0), (-3.1, 2.65), (-2.5, 2.25), (-2.0, 1.95)):
    lock([(.03, y, z + .15), (.07, y + .1, z - .35), (.04, y + .45, z - .7), (.1, y + .75, z - 1.15)], .3, 7, .3)
lock([(0, 2.35, 4.0), (0, 2.75, 4.02), (0, 2.92, 3.5), (0, 2.9, 2.9), (0, 2.92, 2.4)], .13, 9, .9, False, root=.9)
for a, b in ((0, 0), (.16, .1), (.1, -.12), (.2, .22)):
    lock([(a*.2, 2.9, 2.75), (a, 2.95 + b, 2.3), (a*1.1, 2.95 + b*1.3, 1.8), (a*1.9, 3.05 + b*2, 1.2)], .2, 7, .4, a > 0)
for y, x in ((2.42, .57), (-1.9, .61)):
    for d in (.09, -.09):
        lock([(x + d, y - .02, .85), (x + d*1.6, y + .2, .55), (x + d*2, y + .5, .42), (x + d*2.4, y + .85, .5)], .13, 6)

# ---------------------------------------------------------------- the constellation: stars on the hide, linked over it
dg = bpy.context.evaluated_depsgraph_get(); hide = PIECE["Body"][0].evaluated_get(dg).to_mesh()
skin = BVHTree.FromPolygons([v.co.copy() for v in hide.vertices], [tuple(p.vertices) for p in hide.polygons])
STARS = {"neck": (-3.2, 4.05, .15), "hump": (-1.65, 4.5, .2), "back": (.2, 3.72, .15), "hip": (1.75, 3.95, .19), "tail": (2.55, 3.55, .12), "thigh": (1.7, 2.75, .17), "hock": (2.5, 1.36, .14), "heel": (2.4, .5, .11),
         "flank": (.35, 2.55, .13), "heart": (-1.3, 2.75, .29), "arm": (-1.95, 2.3, .17), "knee": (-2.02, 1.2, .14), "foot": (-1.95, .5, .11), "throat": (-3.1, 3.05, .13), "cheek": (-4.4, 3.3, .11)}
LINKS = "neck hump,hump back,back hip,hip tail,hip thigh,thigh hock,hock heel,thigh flank,flank heart,heart hump,heart arm,arm knee,knee foot,heart throat,throat cheek,cheek neck"


def onto(y, z, s):
    at, n, *_ = skin.ray_cast(V((s*4, y, z)), V((-s, 0, 0)))
    return (at, n) if at else skin.find_nearest(V((s*.6, y, z)))[:2]


def star(at, n, r):
    u = V((0, 0, 1)) - n*n.z; u.normalize(); w = n.cross(u); vs = []
    for k in range(8):
        a = math.pi*k/4; q = (r*1.5 if k % 4 == 0 else r) if k % 2 == 0 else r*.3
        vs.append(at + n*.03 + u*q*math.cos(a) + w*q*math.sin(a))
    add("Stars", [tuple(v) for v in vs] + [tuple(at + n*(.05 + r*.35)), tuple(at - n*.05)], [f for i in range(8) for f in ((i, (i + 1) % 8, 8), ((i + 1) % 8, i, 9))], STAR, smooth=False)


star(*skin.ray_cast(V((0, -9, 3.95)), V((0, 1, 0)))[:2], .24)  # on the forehead
for s in (1, -1):
    for y, z, r in STARS.values():
        star(*onto(y, z, s), r)
    for pair in LINKS.split(","):
        a, b = (STARS[k] for k in pair.split()); run = math.hypot(a[0] - b[0], a[1] - b[1]); lo, hi = a[2]*1.3/run, 1 - b[2]*1.3/run; n = max(4, int(run*4)); P = []
        if (hi - lo)*run < .3:
            continue
        for q in np.linspace(lo, hi, n):
            at, nor = onto(a[0] + (b[0] - a[0])*q, a[1] + (b[1] - a[1])*q, s); P.append(at + nor*.03)
        tube("Stars", P, lambda q: .038*(.3 + .7*math.sin(math.pi*q)), LINK, 4)
    e = [(.38, -4.98, 3.6), (.47, -4.82, 3.74), (.54, -4.62, 3.8), (.57, -4.48, 3.8), (.55, -4.62, 3.68), (.47, -4.82, 3.6)]  # eye: a slit of light
    c = np.mean(e, 0); add("Stars", [(s*x, y, z) for x, y, z in e] + [(s*(c[0] + .07), c[1] - .03, c[2]), (s*(c[0] - .06), c[1], c[2])], [f for i in range(6) for f in ((i, (i + 1) % 6, 6), ((i + 1) % 6, i, 7))], STAR, smooth=False)


# ---------------------------------------------------------------- flesh on bones
def weights(P):
    """How much every point follows every bone: near ones only, measured in the radius of their flesh; left legs never pull the right side."""
    names = list(BONES); D = np.empty((len(P), len(names)))
    for j, b in enumerate(names):
        a, c = (np.array(v) for v in ENDS[b]); d = c - a; t = np.clip(((P - a)@d)/(d@d), 0, 1); D[:, j] = np.linalg.norm(P - a - t[:, None]*d, axis=1)/BONES[b][2]
        if b[-1] in "LR" and b[:-1] in ("Thigh", "Shin", "Hock", "Arm", "Fore"):
            D[:, j] *= 1 + 4*np.clip(.1 - P[:, 0]*(1 if ENDS[b][0].x > 0 else -1), 0, 1); D[:, j] += np.clip(P[:, 2] - a[2], 0, 1)*.8
        if b.startswith("Tail"):
            D[:, j] += 3*np.clip(2.5 - P[:, 1], 0, 1)
    W = 1/(D + .05)**5
    head = P[:, 1] < -4.15; W[head] = 0; W[head, names.index("Head")] = 1
    tail = (P[:, 1] > 2.62) & (abs(P[:, 0]) < np.where(P[:, 1] > 2.8, .5, .3)) & (P[:, 2] > 1.1); W[np.ix_(tail, [not b.startswith("Tail") for b in names])] = 0
    W[W < np.sort(W, 1)[:, -4:-3]] = 0
    return names, W/W.sum(1, keepdims=True)


def bend(ob, now):
    me = ob.data; P = np.array([ob.matrix_world @ v.co for v in me.vertices]); names, W = weights(P); H = np.c_[P, np.ones(len(P))]
    Q = sum(W[:, j, None]*(H@np.array(now[b]).T)[:, :3] for j, b in enumerate(names))
    me.vertices.foreach_set("co", Q.ravel())


def ram(i):  # the thrust of the head on running legs
    now = dict(RUN[(i*2) % 14]); now.update({k: RAM[i][k] for k in ("Neck1", "Neck2", "Neck3", "Head", "Chest")})
    return now


if VIEW == "game":
    exec(open(os.path.join(HERE, "bake.py")).read())
    def bones(all):
        half = Matrix.Rotation(math.pi, 4, "Z")  # bake() turns every piece half round
        for ob in all.values():
            one = bpy.data.objects.new(ob.name + "Rig", bpy.data.armatures.new(ob.name + "Rig")); scene.collection.objects.link(one)
            bpy.context.view_layer.objects.active = one; bpy.ops.object.mode_set(mode="EDIT")
            for i, b in enumerate(BONES):
                e = one.data.edit_bones.new(b); e.head = half @ rest[b].translation; e.tail = e.head + V((0, 0, .1))
                if i:
                    e.parent = one.data.edit_bones[0]
            bpy.ops.object.mode_set(mode="OBJECT")
            names, W = weights(np.array([half @ v.co for v in ob.data.vertices])); groups = [ob.vertex_groups.new(name=b) for b in names]
            for i, j in zip(*np.nonzero(W)):
                groups[j].add([int(i)], float(W[i, j]), "REPLACE")
            ob.parent = one; ob.modifiers.new("Armature", "ARMATURE").object = one; one.select_set(True)
    bake("bull.glb", {STAR, LINK}, side=4096, bones=bones)
    # motion for the game: x right, y up, z back; per bone the joint, per frame the way and the turn (a quaternion) from rest
    def row(now):
        out = []
        for b in BONES:
            at = now[b] @ rest[b].translation - rest[b].translation; q = now[b].to_quaternion()
            out += [round(v, 3) for v in (-at.x, at.z, at.y, -q.x, q.z, q.y, q.w)]
        return out
    json.dump({"bones": [[b, *(round(v, 4) for v in (-rest[b].translation.x, rest[b].translation.z, rest[b].translation.y))] for b in BONES], "run": [row(f) for f in RUN], "ram": [row(f) for f in RAM]}, open(os.path.join(OUT, "motion.json"), "w"))
    sys.exit()

print("MESH", {k: sum(len(p.vertices) - 2 for o in obs for p in o.evaluated_get(dg).to_mesh().polygons) for k, obs in PIECE.items()})
if VIEW[:3] in ("run", "ram"):
    now = RUN[int(VIEW[3:])*14//8] if VIEW[:3] == "run" else ram(int(VIEW[3:]))
    for obs in PIECE.values():
        for o in obs:
            bend(o, now)
VIEWS = {"three": ((-14, -17, 6), (0, -1.2, 2.9), 10.5, 1400, 1100), "side": ((30, -1.2, 3), (0, -1.2, 2.8), 10.5, 1400, 900), "front": ((-1, -30, 4), (0, 0, 3), 7, 900, 1000), "face": ((-9, -20, 5.5), (0, -4.2, 3.9), 4.4, 1000, 1000)}
if VIEW[:3] in ("run", "ram"):
    VIEWS[VIEW] = ((-26, -15, 5), (0, -1.2, 2.6), 11, 560, 420)
tail = part("eye, look, size, w, h = VIEWS[VIEW]", "glow = bpy.data.lights.new(") + part("world = bpy.data.worlds.new(", "bpy.ops.render.render(") + "bpy.ops.render.render(write_still=True)"
exec(tail)

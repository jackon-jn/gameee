"""Soul sword: the finished model. Blade of shape 3, guard, grip and cross of shape 2.
Each flat piece is a height field made from the distance to its outline. A dense version carries the detail,
a light version goes into the game, and Cycles bakes the first onto the second.
Run: Blender -b -P art/soulsword/build.py -- <out folder> [texture size]
Writes soulsword.glb, color/normal/roughness/metalness/emissive.png and soulsword.blend (for look.py)."""
import bpy, sys, math, os, time
import numpy as np
from mathutils import Vector, noise
from mathutils.geometry import delaunay_2d_cdt

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, SIZE = ARGS[0], int(ARGS[1]) if len(ARGS) > 1 else 2048
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene

# linear colours
DARK, FACE, WORN, SILVER = (np.array(c) for c in ((.022, .046, .082), (.36, .45, .51), (.62, .72, .77), (.43, .47, .49)))
LEATHER, SOUL, DEEP = (np.array(c) for c in ((.021, .03, .044), (.13, .8, .69), (.008, .016, .028)))


# ---------------------------------------------------------------- outlines

def cub(a, b, c, d, n=12):
    """Points along a curve, without the first one."""
    ts = [i/(n-1) for i in range(1, n)]
    return [tuple(a[k]*(1-t)**3 + b[k]*3*t*(1-t)**2 + c[k]*3*t*t*(1-t) + d[k]*t**3 for k in (0, 1)) for t in ts]


def both(right):
    """Whole outline, counter-clockwise, from its right half (bottom to top)."""
    return right + [(-x, z) for x, z in reversed(right) if x > 1e-6]


def walk(pts, step):
    """The closed outline with points at most one step apart."""
    out = []
    for i, p in enumerate(pts):
        q = pts[(i+1) % len(pts)]
        k = max(1, math.ceil(math.dist(p, q) / step))
        out += [(p[0] + (q[0]-p[0])*j/k, p[1] + (q[1]-p[1])*j/k) for j in range(k)]
    return out


def distance(P, pts, closed=True):
    """Distance from each point to the line, and whether the point is inside it."""
    A = np.array(pts, float)
    D = np.roll(A, -1, 0) - A
    if not closed:
        A, D = A[:-1], D[:-1]
    best, inside = np.full(len(P), 9.0), np.zeros(len(P), bool)
    for a, d in zip(A, D):
        r = P - a
        t = np.clip(r @ d / max(d @ d, 1e-12), 0, 1)
        best = np.minimum(best, np.hypot(*(r - t[:, None]*d).T))
        if d[1]:
            inside ^= ((a[1] > P[:, 1]) != (a[1] + d[1] > P[:, 1])) & (r[:, 0] < r[:, 1]*d[0]/d[1])
    return best, inside


def noisy(P, sx, sz, seed, octaves=3):
    return np.array([sum(noise.noise(Vector((x*sx*2**o, z*sz*2**o, seed + 7*o)))/2**o for o in range(octaves)) for x, z in P])


BLADE = [(.036, -.02), (.04, .04), *cub((.04, .04), (.045, .165), (.085, .185), (.152, .108)), *cub((.152, .108), (.146, .19), (.118, .27), (.106, .365)),
         (.112, .4), (.093, .428), *cub((.093, .428), (.089, .5), (.088, .58), (.09, .66)), (.098, .7), (.075, .732),
         *cub((.075, .732), (.07, .86), (.038, .97), (0, 1.07), 14)]
GAP = [(.015, -.02), (.018, .06), *cub((.018, .06), (.028, .15), (.047, .2), (.046, .32)), *cub((.046, .32), (.046, .46), (.044, .5), (.04, .58)), *cub((.04, .58), (.032, .7), (.012, .75), (0, .82))]
G = 1.2
GUARD = [(x*G, z*G) for x, z in [(0, -.05), (.03, -.035), (.075, -.022), *cub((.075, -.022), (.1, -.022), (.105, -.04), (.1, -.065)),
         *cub((.1, -.065), (.135, -.04), (.145, .01), (.118, .068)), *cub((.118, .068), (.115, .03), (.1, .012), (.075, .012)), (.035, .02), (0, .05)]]
TOP, LENGTH = -.052, .21
CZ = TOP - LENGTH - .05


def cross_outline(z, reach, drop, r):
    a, e = r*.42, r*1.9
    side = [(reach - r, z - a), *cub((reach - r, z - a), (reach - r*.5, z - a), (reach - r*.3, z - e*.6), (reach - r*.55, z - e)),
            *cub((reach - r*.55, z - e), (reach + r*.25, z - e*.6), (reach + r*.45, z - e*.25), (reach + r*.5, z)),
            *cub((reach + r*.5, z), (reach + r*.45, z + e*.25), (reach + r*.25, z + e*.6), (reach - r*.55, z + e)),
            *cub((reach - r*.55, z + e), (reach - r*.3, z + e*.6), (reach - r*.5, z + a), (reach - r, z + a))]
    b = z - drop
    low = [(0, b - r*.5), *cub((0, b - r*.5), (e*.35, b - r*.45), (e*.7, b - r*.1), (e, b + r*.65)),
           *cub((e, b + r*.65), (e*.6, b + r*.35), (a, b + r*.5), (a, b + r))]
    return low + [(a, z - r), (r, z - a)] + side + [(r, z + a), (r*.55, z + r*.9), (0, z + r*1.05)]


def diamond(z, w, h):
    return [(0, z - h), (w*.55, z - h*.42), (w, z), (w*.55, z + h*.42), (0, z + h)]


# ---------------------------------------------------------------- meshes

def uv_mesh(name, vs, fs, uvs, paint=None):
    """uvs per vertex. paint: (n, 3) colour and (n, 3) roughness, metalness, glow."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in vs], [], [tuple(int(i) for i in f) for f in fs])
    layer = me.uv_layers.new(name="UVMap")
    idx = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", idx)
    layer.data.foreach_set("uv", np.asarray(uvs, float)[idx].ravel())
    if paint:
        for key, v in zip(("col", "rmg"), paint):
            me.attributes.new(key, "FLOAT_COLOR", "POINT").data.foreach_set("color", np.column_stack([np.clip(v, 0, 1), np.ones(len(v))]).ravel())
    me.shade_smooth()
    o = bpy.data.objects.new(name, me)
    S.collection.objects.link(o)
    return o


def cdt(edge, P):
    co, _, fs, *_ = delaunay_2d_cdt([Vector(p) for p in edge] + [Vector(p) for p in P], [(i, (i+1) % len(edge)) for i in range(len(edge))], [], 1, 1e-7)
    return np.array([tuple(c) for c in co]), fs


def rings(pts, depths, gap):
    """Points on the lines of equal depth, thinned out: the edge loops of the light version."""
    fine = np.array(walk(pts, .003))
    t = np.roll(fine, -1, 0) - np.roll(fine, 1, 0)
    nrm = np.column_stack([-t[:, 1], t[:, 0]]) / np.maximum(np.hypot(*t.T), 1e-9)[:, None]
    out = []
    for k, dep in enumerate(depths):
        Q = fine + nrm*dep
        d, inside = distance(Q, pts)
        for q in Q[inside & (d > dep*.985)]:
            if all(math.dist(q, o) > gap*(1 if j == k else .6) for o, j in out):
                out.append((tuple(q), k))
    return [o for o, _ in out]


STRIPS = ((.772, .782), (.796, .806))  # steel, soul light
JOBS = []  # (dense, light front) pairs to bake
LIGHT = []


def piece(name, right, t, rim, uv, hole=None, taper=0.0, detail=None, step=.0016, gap=.016, wall=0.0, tops=(.75, 1, 1.75), chips=0.0):
    """uv = (u of x = 0, v of z = 0, scale)."""
    pts = both(right)
    if hole:
        pts = right + [(-x, z) for x, z in reversed(right[:-1])] + [(-x, z) for x, z in hole[:-1]] + [hole[-1]] + list(reversed(hole[:-1]))
    thin = lambda z: 1 - taper*np.maximum(z, 0)
    profile = (0, .5, .85, 1, 1.4, 5), (wall, .75, .8, .52, 1, tops[2])
    # dense
    edge = walk(pts, step)
    A = np.array(pts)
    lo, hi = A.min(0), A.max(0)
    X, Z = np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[1], hi[1], step))
    P = np.column_stack([X.ravel(), Z.ravel()])
    d, inside = distance(P, pts)
    C, fs = cdt(edge, P[inside & (d > step*.6)])
    d, _ = distance(C, pts)
    d[d < 1e-5] = 0
    n1, n2 = noisy(C, 26, 26, 3), noisy(C, 60, 7, 11)
    chip = np.clip(noisy(C, 48, 48, 23, 2) - .45, 0, 1)*chips*np.clip(1.6 - d/rim, 0, 1)  # nicks in the rim
    e = np.maximum(d/rim - chip*.5, 0)
    y = np.interp(e, *profile)
    k = lambda xs, vs: np.interp(e, xs, vs)
    face, worn = k((.98, 1.12), (0, 1)), k((0, .1, .2, 1.12, 1.3, 1.6), (1, .7, 0, 0, .85, 0))*np.clip(.55 + 1.5*n1, 0, 1)
    groove = k((.82, .95, 1.03, 1.15), (0, 1, 1, 0))
    col = DARK + (FACE - DARK)*face[:, None]
    col = col*(1 + .28*n1 + .2*n2)[:, None]*k((1.1, 5), (.82, 1.15))[:, None]
    col += (WORN - col)*(worn*.8)[:, None]
    col += (DEEP - col)*(groove*.85)[:, None]
    rough = .4 + .16*n1 + .12*n2 - .12*worn + .25*groove
    metal, glow = .5 - .3*groove + .25*worn, np.zeros(len(C))
    look = dict(P=C, d=d, e=e, y=y, col=col, rough=rough, metal=metal, glow=glow, n1=n1, pts=pts)
    if detail:
        detail(look)
    y = look["y"]*t*thin(C[:, 1])
    y[d == 0] = wall*t
    u0, v0, s = uv
    place = lambda C: np.column_stack([u0 + C[:, 0]*s, v0 + C[:, 1]*s])
    dense = uv_mesh(name + "_dense", np.column_stack([C[:, 0], -y, C[:, 1]]), fs, place(C),
                    (look["col"], np.column_stack([look["rough"], look["metal"], look["glow"]])))
    # light
    inner = rings(pts, [rim*.5, rim*1.4], gap)
    grid = P[inside][::3]
    dg, _ = distance(grid, pts)
    top = []
    for i in np.argsort(-dg):  # the ridge: the deepest points, spread out
        if dg[i] < rim*1.9:
            break
        if all(math.dist(grid[i], o) > gap*2.2 for o in top) and all(math.dist(grid[i], o) > gap*.7 for o in inner):
            top.append(tuple(grid[i]))
    L, lf = cdt(pts, inner + top)
    dl, _ = distance(L, pts)
    dl[dl < 1e-5] = 0
    yl = np.interp(dl/rim, (0, .5, 1.4, 5), (wall, *tops))*t*thin(L[:, 1])
    front = np.column_stack([L[:, 0], -yl, L[:, 1]])
    a = uv_mesh(name, front, lf, place(L))
    b = uv_mesh(name + "_back", front*(-1, -1, 1), lf, place(L))  # half a turn, so nothing is mirrored
    LIGHT.extend((a, b))
    JOBS.append((dense, a))
    if wall:  # side wall
        n = len(pts)
        w = np.array([(x, s_*wall*t*thin(z), z) for s_ in (-1, 1) for x, z in pts])
        run = np.cumsum([0] + [math.dist(a, b) for a, b in zip(pts, pts[1:] + pts[:1])])
        run /= run[-1]
        q, uvw, wf = [], [], []
        for i in range(n):
            j, lit = (i+1) % n, hole and i >= 2*len(right) - 1
            v0_, v1_ = STRIPS[bool(lit)]
            wf.append([len(q) + c for c in range(4)])
            q += [w[i], w[n+i], w[n+j], w[j]]
            uvw += [(.53 + .15*run[i], v0_), (.53 + .15*run[i], v1_), (.53 + .15*run[i+1], v1_), (.53 + .15*run[i+1], v0_)]
        LIGHT.append(uv_mesh(name + "_wall", q, wf, uvw))


def tube(name, z0, z1, nu, nv, radius, uv, flat, paint=None):
    """Upright tube. radius(u, v) in arrays, u round, v up. uv = (u0, v0, u1, v1) with the length along u."""
    U, V = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1))
    U, V = U.ravel(), V.ravel()
    r = radius(U, V)
    a = U*math.tau - math.pi/2
    vs = np.column_stack([r*np.cos(a), r*flat*np.sin(a), z0 + (z1 - z0)*V])
    uvs = np.column_stack([uv[0] + (uv[2]-uv[0])*V, uv[3] - (uv[3]-uv[1])*U])
    w = nu + 1
    fs = [(j*w+i, j*w+i+1, j*w+w+i+1, j*w+w+i) for j in range(nv) for i in range(nu)]
    return uv_mesh(name, vs, fs, uvs, paint(U, V) if paint else None)


# ---------------------------------------------------------------- details

def glow_line(k, line, width, strength=1.0, depth=.12):
    """A thin crack with soul light in it. It gets thinner towards its end."""
    line = [tuple(p) for p in line]
    end = np.array(line[-1])
    whole = sum(math.dist(a, b) for a, b in zip(line, line[1:]))
    d, _ = distance(k["P"], line, closed=False)
    w = width*np.clip(np.hypot(*(k["P"] - end).T)/whole*1.4 + .12, 0, 1)
    core, halo = np.exp(-(d/w)**2), np.exp(-(d/(w*3.2))**2)
    k["y"] = k["y"] - depth*core
    k["glow"] = np.maximum(k["glow"], strength*np.maximum(core, .22*halo))
    k["col"] = k["col"] + (SOUL - k["col"])*np.clip(core*1.1 + .3*halo, 0, 1)[:, None]*strength


def engrave(k, depth, width, amount=.14):
    """A line that follows the outline on the wide faces."""
    g = np.exp(-((k["e"] - depth)/width)**2)*np.clip(k["n1"] + 1.1, 0, 1)
    k["y"] = k["y"] - amount*g
    k["col"] = k["col"] + (DARK - k["col"])*(.75*g)[:, None]


def blade_detail(k):
    P = k["P"]
    gap, _ = distance(P, GAP + [(-x, z) for x, z in reversed(GAP[:-1])], closed=False)
    z = P[:, 1]
    lit = np.exp(-(gap/.0042)**2)*np.interp(z, (-.02, .05, .7, .86), (.4, 1, .85, 0))  # light leaks from the edge of the gap
    k["glow"] = np.maximum(k["glow"], lit*.9)
    near = np.exp(-gap/.03)*.3
    k["col"] = k["col"] + (SOUL - k["col"])*np.clip(lit + near, 0, 1)[:, None]
    k["col"] = k["col"]*np.interp(z, (0, .12, .5, 1.05), (.62, .9, 1, 1.12))[:, None]
    engrave(k, 2.15, .11)
    # souls broke out of the gap low on the blade: few cracks, calm steel above
    for s, lines in ((1, (((.047, .25), (.062, .26), (.072, .246), (.092, .252), (.103, .236)), ((.072, .246), (.08, .225), (.094, .21)),
                          ((.046, .34), (.06, .352), (.068, .343), (.083, .358)), ((.041, .56), (.054, .57), (.066, .562)))),
                     (-1, (((.046, .22), (.058, .223), (.07, .208), (.088, .212)), ((.058, .223), (.066, .242), (.083, .25), (.09, .266)),
                           ((.0465, .41), (.058, .4), (.071, .412), (.08, .406)), ((.033, .665), (.045, .67), (.055, .66))))):
        for line in lines:
            glow_line(k, [(s*x, z) for x, z in line], .0021)


def guard_detail(k):
    engrave(k, 2.1, .12)


def cross_detail(k):
    engrave(k, 2.1, .12)
    z = k["P"][:, 1]
    k["col"] = k["col"]*np.interp(z, (CZ - .24, CZ), (1.05, .95))[:, None]


def gem_detail(k):
    """Soul eye: bright round the rim, dark slit in the middle, facets from the depth."""
    P = k["P"]
    z0 = (P[:, 1].max() + P[:, 1].min())/2
    h = P[:, 1].max() - z0
    slit = np.exp(-((P[:, 0]/(h*.13*np.clip(1 - np.abs(P[:, 1] - z0)/(h*.72), .02, 1)))**2))
    k["y"] = np.interp(k["e"], (0, .5, 1.4, 5), (.8, .92, 1, 1.25)) - .08*slit
    k["col"] = SOUL*(.8 - .3*np.clip(k["e"]/3, 0, 1))[:, None]
    k["col"] = k["col"] + (DEEP - k["col"])*slit[:, None]
    k["glow"] = (.62 - .3*np.clip(k["e"]/3, 0, 1))*(1 - slit)
    k["rough"], k["metal"] = np.full(len(P), .12), np.zeros(len(P))


TURNS = 9


def grip_shape(U, V):
    p = (V*TURNS + U) % 1
    return .0178*(1 + .15*np.sin(math.pi*V))*(1 + .085*np.sin(math.pi*np.clip((p - .12)/.88, 0, 1))**.45 + .06*np.exp(-((p - .05)/.045)**2))


def grip_paint(U, V):
    p = (V*TURNS + U) % 1
    wire = np.exp(-((p - .05)/.05)**2)
    grain = np.array([noise.noise(Vector((math.cos(u*math.tau)*9, math.sin(u*math.tau)*9, v*70))) for u, v in zip(U, V)])
    col = LEATHER*(1 + .7*grain + .8*np.sin(math.pi*p)**2)[:, None]
    col = col + (SILVER*.8 - col)*(wire > .45)[:, None]
    return col, np.column_stack([.62 + .2*grain - .3*(wire > .45), .85*(wire > .45), 0*U])


def collar_shape(U, V):
    return .0205*(1.02 + .3*np.sin(math.pi*V)**.7 - .13*np.exp(-((V - .5)/.07)**2))


def collar_paint(U, V):
    dent = np.exp(-((V - .5)/.09)**2)
    n = np.array([noise.noise(Vector((u*30, v*6, 5))) for u, v in zip(U, V)])
    return SILVER*(1.1 + .3*n - .85*dent)[:, None], np.column_stack([.3 + .15*n + .2*dent, .95 - .4*dent, 0*U])


# ---------------------------------------------------------------- build

piece("blade", BLADE, .0165, .0125, (.145, .03, .88), hole=GAP, taper=.36, chips=1.4, detail=blade_detail, wall=.16, step=.0013)
piece("guard", GUARD, .021, .0085, (.7, .54, 1.5), detail=guard_detail, step=.0009, gap=.012, wall=.25)
piece("cross", cross_outline(CZ, .172, .17, .041), .019, .0085, (.7, .29 - CZ*1.4, 1.4), detail=cross_detail, step=.001, gap=.013, wall=.25)
piece("setting", diamond(0, .04, .066), .042, .0085, (.79, .885, 1.4), step=.0007, gap=.011, wall=.3, tops=(.75, 1, 1.1))
piece("setting2", diamond(CZ, .032, .042), .036, .0075, (.895, .885 - CZ*1.4, 1.4), step=.0007, gap=.01, wall=.3, tops=(.75, 1, 1.1))
piece("gem", diamond(0, .023, .042), .05, .006, (.965, .93, 1.0), detail=gem_detail, step=.0005, gap=.008, wall=.8, tops=(.92, 1, 1.25))
piece("gem2", diamond(CZ, .016, .022), .044, .005, (.965, .85 - CZ, 1.0), detail=gem_detail, step=.0004, gap=.006, wall=.8, tops=(.92, 1, 1.25))
box = (.335, .815, .715, .985)
grip = tube("grip", TOP - LENGTH, TOP, 14, 14, lambda U, V: .0178*1.05*(1 + .15*np.sin(math.pi*V)), box, 1.2)
JOBS.append((tube("grip_dense", TOP - LENGTH, TOP, 260, 620, grip_shape, box, 1.2, grip_paint), grip))
LIGHT.append(grip)
box = (.335, .775, .5, .805)
for i, z in enumerate((TOP - .002, TOP - LENGTH + .002)):
    c = tube(f"collar{i}", z - .013, z + .013, 14, 6, collar_shape, box, 1.15)
    LIGHT.append(c)
    if not i:
        JOBS.append((tube("collar_dense", z - .013, z + .013, 160, 60, collar_shape, box, 1.15, collar_paint), c))
print("built %.0fs" % time.process_time(), "triangles", sum(len(p.vertices) - 2 for o in LIGHT for p in o.data.polygons), flush=True)

# ---------------------------------------------------------------- bake

S.render.engine = "CYCLES"
S.cycles.device = "CPU"  # the Metal kernels hang in a headless run
B = S.render.bake
B.use_selected_to_active, B.use_clear, B.margin = True, False, 12
B.cage_extrusion, B.max_ray_distance = .008, .03


def image(name, fill, data=True):
    im = bpy.data.images.new(name, SIZE, SIZE, float_buffer=True, is_data=data)
    im.pixels.foreach_set(np.tile(np.array((*fill, 1), np.float32), SIZE*SIZE))
    return im


def emitter(attr):
    m = bpy.data.materials.new("see_" + attr)
    m.use_nodes = True
    n = m.node_tree.nodes
    n.clear()
    a, e, o = n.new("ShaderNodeAttribute"), n.new("ShaderNodeEmission"), n.new("ShaderNodeOutputMaterial")
    a.attribute_name = attr
    m.node_tree.links.new(a.outputs["Color"], e.inputs[0])
    m.node_tree.links.new(e.outputs[0], o.inputs[0])
    return m


target = bpy.data.materials.new("target")
target.use_nodes = True
slot = target.node_tree.nodes.new("ShaderNodeTexImage")
target.node_tree.nodes.active = slot
plain = bpy.data.materials.new("plain")
plain.use_nodes = True
IM = {"col": image("col", (.05, .08, .11)), "rmg": image("rmg", (.4, .8, 0)), "nrm": image("nrm", (.5, .5, 1)), "ao": image("ao", (1, 1, 1))}
for o in list(S.objects):
    o.hide_render = True
for dense, low in JOBS:
    # flat pieces: rays straight from the front, or slanted normals smear the detail sideways
    B.use_cage = not low.name.startswith(("grip", "collar"))
    B.cage_object = None
    if B.use_cage:
        cage = bpy.data.objects.new("cage", low.data.copy())
        S.collection.objects.link(cage)
        cage.hide_render = True
        for v in cage.data.vertices:
            v.co.y -= .012
        B.cage_object = cage
    dense.hide_render = low.hide_render = False
    low.data.materials.clear()
    low.data.materials.append(target)
    bpy.ops.object.select_all(action="DESELECT")
    dense.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    for key, kind, samples in (("col", "EMIT", 4), ("rmg", "EMIT", 4), ("nrm", "NORMAL", 4), ("ao", "AO", 48)):
        dense.data.materials.clear()
        dense.data.materials.append(emitter(key) if kind == "EMIT" else plain)
        slot.image = IM[key]
        S.cycles.samples = samples
        bpy.ops.object.bake(type=kind)
    dense.hide_render = low.hide_render = True
print("baked %.0fs" % time.process_time(), flush=True)


def read(key):
    a = np.empty(SIZE*SIZE*4, np.float32)
    IM[key].pixels.foreach_get(a)
    return a.reshape(SIZE, SIZE, 4)[..., :3]


def save(name, a, srgb=False):
    """Halve the size (smooths the edges) and write a PNG."""
    a = a if a.ndim == 3 else np.repeat(a[..., None], 3, 2)
    a = a.reshape(SIZE//2, 2, SIZE//2, 2, 3).mean((1, 3))
    if name == "normal":
        v = a*2 - 1
        a = v/np.maximum(np.linalg.norm(v, axis=2, keepdims=True), 1e-6)/2 + .5
    a = np.clip(a, 0, 1)
    if srgb:
        a = np.where(a <= .0031308, a*12.92, 1.055*a**(1/2.4) - .055)
    im = bpy.data.images.new(name, SIZE//2, SIZE//2, is_data=not srgb)
    im.pixels.foreach_set(np.dstack([a, np.ones(a.shape[:2])]).astype(np.float32).ravel())
    im.filepath_raw, im.file_format = os.path.join(OUT, name + ".png"), "PNG"
    im.save()
    return im


col, rmg, ao = read("col"), read("rmg"), read("ao")[..., :1]
for (v0, v1), c, x in zip(STRIPS, (DARK, SOUL), ((.55, .35, 0), (.5, 0, .8))):
    at = np.s_[int((v0 - .005)*SIZE):int((v1 + .005)*SIZE), int(.52*SIZE):int(.69*SIZE)]
    col[at], rmg[at] = c, x
shade = 1 - .55*(1 - ao)*(1 - rmg[..., 2:3])
save("color", col*shade, True)
save("normal", read("nrm"))
save("roughness", rmg[..., 0])
save("metalness", rmg[..., 1])
save("emissive", rmg[..., 2])

# ---------------------------------------------------------------- one mesh for the game

for o in list(S.objects):
    if o not in LIGHT:
        bpy.data.objects.remove(o)
bpy.ops.object.select_all(action="DESELECT")
skin = bpy.data.materials.new("soulsword")
skin.use_nodes = True
for o in LIGHT:
    o.hide_render = False
    o.data.materials.clear()
    o.data.materials.append(skin)
    o.select_set(True)
bpy.context.view_layer.objects.active = LIGHT[0]
bpy.ops.object.join()
sword = bpy.context.view_layer.objects.active
sword.name = sword.data.name = "SoulSword"
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "soulsword.glb"), use_selection=True, export_materials="NONE", export_attributes=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "soulsword.blend"), check_existing=False)
print("done %.0fs" % time.process_time(), "size", [round(v, 3) for v in sword.dimensions], flush=True)

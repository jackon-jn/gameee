"""Soul sword "Psyche": the finished model. The shapes come from outlines.py.
Each flat piece is a height field made from the distance to its outlines (the first is the edge, the others are holes).
A dense version carries the detail, a light version goes into the game, and Cycles bakes the first onto the second.
Run: Blender -b -P art/soulsword/build.py -- <out folder> [texture size]
Writes soulsword.glb, color/normal/roughness/metalness/emissive.png and soulsword.blend (for look.py)."""
import bpy, sys, math, os, time
import numpy as np
from mathutils import Vector, noise
from mathutils.geometry import delaunay_2d_cdt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from outlines import BEDS, BLADE, CELLS, END, EYES, GUARD, LENGTH, PUPA, SPANS, SPOTS, TOP, VEINS, left, right

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, SIZE = ARGS[0], int(ARGS[1]) if len(ARGS) > 1 else 2048
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene

# linear colours
DARK, FACE, WORN, SILVER = (np.array(c) for c in ((.022, .046, .082), (.36, .45, .51), (.62, .72, .77), (.43, .47, .49)))
LEATHER, SOUL, DEEP = (np.array(c) for c in ((.021, .03, .044), (.13, .8, .69), (.008, .016, .028)))


# ---------------------------------------------------------------- outlines

def walk(pts, step):
    """The closed outline with points at most one step apart."""
    out = []
    for i, p in enumerate(pts):
        q = pts[(i+1) % len(pts)]
        k = max(1, math.ceil(math.dist(p, q) / step))
        out += [(p[0] + (q[0]-p[0])*j/k, p[1] + (q[1]-p[1])*j/k) for j in range(k)]
    return out


def distance(P, loops, closed=True):
    """Distance from each point to the nearest line, and whether the point is inside (holes are not)."""
    best, inside = np.full(len(P), 9.0), np.zeros(len(P), bool)
    for pts in loops:
        A = np.array(pts, float)
        D = np.roll(A, -1, 0) - A
        if not closed:
            A, D = A[:-1], D[:-1]
        for a, d in zip(A, D):
            r = P - a
            t = np.clip(r @ d / max(d @ d, 1e-12), 0, 1)
            best = np.minimum(best, np.hypot(*(r - t[:, None]*d).T))
            if d[1]:
                inside ^= ((a[1] > P[:, 1]) != (a[1] + d[1] > P[:, 1])) & (r[:, 0] < r[:, 1]*d[0]/d[1])
    return best, inside


def noisy(P, sx, sz, seed, octaves=3):
    return np.array([sum(noise.noise(Vector((x*sx*2**o, z*sz*2**o, seed + 7*o)))/2**o for o in range(octaves)) for x, z in P])


def ring(x, z, r, n=40):
    return [(x + r*math.cos(math.tau*i/n), z + r*math.sin(math.tau*i/n)) for i in range(n)]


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


def cdt(loops, P, lines=()):
    """Triangles between the outlines, with the points P inside; `lines` are pairs of P that stay joined."""
    pts, edges = [], []
    for loop in loops:
        n = len(pts)
        pts += [Vector(p) for p in loop]
        edges += [(n + i, n + (i+1) % len(loop)) for i in range(len(loop))]
    edges += [(len(pts) + a, len(pts) + b) for a, b in lines]
    co, _, fs, *_ = delaunay_2d_cdt(pts + [Vector(p) for p in P], edges, [], 0, 1e-7)
    co = np.array([tuple(c) for c in co])
    fs = np.array([tuple(f) for f in fs])
    _, inside = distance(co[fs].mean(1), loops)
    return co, fs[inside]


def rings(loops, depths, gap):
    """Points on the lines of equal depth, thinned out, and the pairs that follow each other: clean edge loops."""
    out, lines = [], []
    for pts in loops:
        fine = np.array(walk(pts, .003))
        t = np.roll(fine, -1, 0) - np.roll(fine, 1, 0)
        nrm = np.column_stack([-t[:, 1], t[:, 0]]) / np.maximum(np.hypot(*t.T), 1e-9)[:, None]
        for k, dep in enumerate(depths):
            Q = fine + nrm*dep
            d, inside = distance(Q, loops)
            mine = []
            for q in Q[inside & (d > dep*.985)]:
                if all(math.dist(q, o) > gap*(1 if j == k else .5) for o, j in out):
                    mine.append(len(out))
                    out.append((tuple(q), k))
            lines += [(a, b) for a, b in zip(mine, mine[1:] + mine[:1]) if a != b and math.dist(out[a][0], out[b][0]) < gap*1.7]
    return [o for o, _ in out], lines


STRIPS = ((.772, .782), (.796, .806))  # steel, soul light
JOBS = []  # (dense, light front) pairs to bake
LIGHT = []


def piece(name, outline, t, rim, uv, holes=(), lit=False, taper=0.0, detail=None, step=.0016, gap=.016, wall=0.0, tops=(.75, 1, 1.75), chips=0.0):
    """uv = (u of x = 0, v of z = 0, scale)."""
    pts = [outline] + [h[::-1] for h in holes]  # the solid is always on the left of the line
    thin = lambda z: 1 - taper*np.maximum(z, 0)
    profile = (0, .5, .85, 1, 1.4, 5), (wall, .75, .8, .52, 1, tops[2])
    # dense
    edge = [walk(p, step) for p in pts]
    A = np.array(outline)
    lo, hi = A.min(0), A.max(0)
    X, Z = np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[1], hi[1], step))
    P = np.column_stack([X.ravel(), Z.ravel()])
    d, inside = distance(P, pts)
    rows = []  # near the edge the points follow it, row by row, so its bevels have no stairs
    for dep in np.arange(step, rim*1.8, step):
        for fine in map(np.array, edge):
            t_ = np.roll(fine, -1, 0) - np.roll(fine, 1, 0)
            Q = fine + np.column_stack([-t_[:, 1], t_[:, 0]])/np.maximum(np.hypot(*t_.T), 1e-9)[:, None]*dep
            dq, q_in = distance(Q, pts)
            rows.append(Q[q_in & (dq > dep*.985)])
    C, fs = cdt(edge, np.vstack([P[inside & (d > rim*1.8)], *rows]))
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
    inner, lines = rings(pts, [rim*.5, rim*1.4], gap)
    grid = P[inside][::3]
    dg, _ = distance(grid, pts)
    top = []
    for i in np.argsort(-dg):  # the ridge: the deepest points, spread out
        if dg[i] < rim*1.9:
            break
        if all(math.dist(grid[i], o) > gap*2.2 for o in top) and all(math.dist(grid[i], o) > gap*.7 for o in inner):
            top.append(tuple(grid[i]))
    L, lf = cdt(pts, inner + top, lines)
    dl, _ = distance(L, pts)
    dl[dl < 1e-5] = 0
    yl = np.interp(dl/rim, (0, .5, 1.4, 5), (wall, *tops))*t*thin(L[:, 1])
    front = np.column_stack([L[:, 0], -yl, L[:, 1]])
    a = uv_mesh(name, front, lf, place(L))
    b = uv_mesh(name + "_back", front*(1, -1, 1), np.asarray(lf)[:, ::-1], place(L))  # the mirror image
    LIGHT.extend((a, b))
    JOBS.append((dense, a))
    for n, loop in enumerate(pts if wall else ()):  # side walls
        w = np.array([(x, s_*wall*t*thin(z), z) for s_ in (-1, 1) for x, z in loop])
        run = np.cumsum([0] + [math.dist(a, b) for a, b in zip(loop, loop[1:] + loop[:1])])
        run /= run[-1]
        q, uvw, wf, many = [], [], [], len(loop)
        v0_, v1_ = STRIPS[bool(lit and n)]
        for i in range(many):
            j = (i+1) % many
            wf.append([len(q) + c for c in range(4)])
            q += [w[i], w[many+i], w[many+j], w[j]]
            uvw += [(.53 + .15*run[i], v0_), (.53 + .15*run[i], v1_), (.53 + .15*run[i+1], v1_), (.53 + .15*run[i+1], v0_)]
        LIGHT.append(uv_mesh(f"{name}_wall{n}", q, wf, uvw))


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
    d, _ = distance(k["P"], [line], closed=False)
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


def inlay(k, d, width, high=.22):
    """An old silver band `width` wide along a line `d` away."""
    band = np.clip(1.5 - np.abs(d - width/2)/(width*.38), 0, 1)
    k["y"] = k["y"]*(1 - band) + (np.maximum(k["y"], .8) + high*np.sqrt(band))*band
    k["col"] = k["col"] + (SILVER*(1.15 + .35*k["n1"])[:, None] - k["col"])*band[:, None]
    k["metal"], k["rough"] = k["metal"] + (.95 - k["metal"])*band, k["rough"] + (.3 - k["rough"])*band
    seam = np.exp(-((d - width*1.25)/(width*.22))**2)
    k["col"] = k["col"] + (DEEP - k["col"])*(.8*seam)[:, None]


def vein(k, line, width, depth=.16):
    """An engraved vein that gets thinner towards its end."""
    end = np.array(line[-1])
    whole = sum(math.dist(a, b) for a, b in zip(line, line[1:]))
    d, _ = distance(k["P"], [line], closed=False)
    w = width*np.clip(np.hypot(*(k["P"] - end).T)/whole*1.2 + .15, 0, 1)
    cut = np.exp(-(d/w)**2)
    k["y"] = k["y"] - depth*cut
    k["col"] = k["col"] + (DEEP - k["col"])*(.85*cut)[:, None]


def bend(a, b, sag, n=12):
    """From a to b, bowed sideways by a share of the length."""
    dx, dz = b[0] - a[0], b[1] - a[1]
    return [(a[0] + dx*t - dz*sag*4*t*(1-t), a[1] + dz*t + dx*sag*4*t*(1-t)) for t in (i/n for i in range(n + 1))]


def blade_detail(k):
    P = k["P"]
    z = P[:, 1]
    k["col"] = k["col"]*np.array((.42, .58, .78))  # dark blue steel
    # folded steel: calm bands that follow the edge
    fold = np.sin(math.tau*(k["e"]*.8 + 1.1*k["n1"] + z*5))
    k["col"] = k["col"]*(1 + .16*fold*np.clip(k["e"] - 1.2, 0, 1))[:, None]
    k["rough"] = k["rough"] + .07*fold
    k["col"] = k["col"]*np.interp(z, (0, .12, .5, 1.05), (.6, .85, 1, 1.15))[:, None]
    # the veins of a wing: from every bridge between two cells to both edges
    for (_, a), (b, _) in zip([(0, .085)] + SPANS, SPANS + [(.958, 1)]):
        m = (a + b)/2
        mid = (right(m) + left(m))/2
        vein(k, bend((mid, m), (right(m + .05) - .012, m + .05), -.12), .0021)
        vein(k, bend((mid, m), (left(m + .035) + .013, m + .035), .12), .0021)
    d, _ = distance(P, CELLS)
    inlay(k, d, .0075)
    lit = np.exp(-(d/.0022)**2)
    k["glow"] = np.maximum(k["glow"], .9*lit)
    k["col"] = k["col"] + (SOUL - k["col"])*np.clip(lit + .16*np.exp(-d/.02), 0, 1)[:, None]


def guard_detail(k):
    engrave(k, 1.75, .1, .2)
    # the body of the moth between the wings
    x, z = k["P"].T
    body = np.clip(1.4 - np.hypot(x/.03, (z + .005)/.07)**2*1.4, 0, 1)
    k["y"] = k["y"] + .5*np.sqrt(body)
    seg = np.exp(-((((z + .1)*60) % 1 - .5)/.12)**2)*body
    k["y"], k["col"] = k["y"] - .13*seg, k["col"] + (DEEP - k["col"])*(.7*seg)[:, None]


def silver(k):
    """Old silver instead of steel."""
    tone = k["col"].mean(1, keepdims=True)/FACE.mean()
    k["col"] = SILVER*np.clip(tone*1.15, .3, 1.5)*(1 + .25*k["n1"])[:, None]
    k["metal"], k["rough"] = np.maximum(k["metal"], .75), np.maximum(k["rough"], .4)


def eye_detail(k):
    """The eyespot of a wing: a deep stone with light along its lower edge, no pupil."""
    P, e = k["P"], np.clip(k["e"]/2.2, 0, 1)
    x0, z0, x1, z1, _ = SPOTS[int(P[:, 0].mean() < 0)]
    moon = np.exp(-((k["d"] - .0025)/.0016)**2)*(P[:, 1] < z0 + (z1 - z0)*(P[:, 0] - x0)/(x1 - x0))
    k["y"] = .85 + .42*np.sqrt(e*(2 - e))
    k["col"] = np.array((.012, .15, .15)) + (SOUL - (.012, .15, .15))*(.55*(1 - e)**2)[:, None]
    k["col"] = k["col"] + (np.array((.55, 1, .9)) - k["col"])*moon[:, None]
    k["glow"] = np.clip(.12 + .8*moon, 0, 1)
    k["rough"], k["metal"] = np.full(len(P), .1), np.zeros(len(P))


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


def pupa(U, V, fine=True):
    """The pommel: a chrysalis, smooth above, ringed below."""
    r = np.interp(V, *zip(*PUPA))
    if not fine:
        return r
    low = np.clip((V - .42)/.12, 0, 1)
    ringed = np.abs(np.sin(math.pi*(V - .42)*13))**.5
    wing = np.exp(-((np.abs(U*2 % 1 - .5) - .5*np.clip((V - .2)*2.6, 0, .9))/.035)**2)*(V > .2)*(1 - low)
    return r*(1 - .12*low*(1 - ringed) - .07*wing)


def pupa_paint(U, V):
    low = np.clip((V - .42)/.12, 0, 1)
    seam = low*np.exp(-(np.abs(np.sin(math.pi*(V - .42)*13))/.22)**2)
    wing = np.exp(-((np.abs(U*2 % 1 - .5) - .5*np.clip((V - .2)*2.6, 0, .9))/.04)**2)*(V > .2)*(1 - low)
    n = np.array([noise.noise(Vector((math.cos(u*math.tau)*4, math.sin(u*math.tau)*4, v*9))) for u, v in zip(U, V)])
    col = SILVER*(1.05 + .4*n)[:, None]
    col = col + (DEEP - col)*(.85*wing)[:, None]
    col = col + (SOUL - col)*seam[:, None]
    return col, np.column_stack([.32 + .15*n, .9 - .8*seam, .7*seam])


# ---------------------------------------------------------------- build

def guard_paint(k):
    guard_detail(k)
    silver(k)


piece("blade", BLADE, .0165, .0125, (.112, .05, .85), holes=CELLS, lit=True, taper=.36, chips=.25, detail=blade_detail, wall=.16, step=.001, gap=.009)
piece("guard", GUARD, .021, .0085, (.52, .571, 1.15), holes=VEINS, detail=guard_paint, step=.0009, gap=.009, wall=.25)
for i, (x0, z0, x1, z1, _) in enumerate(SPOTS):
    x, z, u = (x0 + x1)/2, (z0 + z1)/2, (.8, .92)[i]
    piece(f"setting{i}", BEDS[i], .036, .005, (u - x*1.1, .9 - z*1.1, 1.1), detail=silver, step=.0006, gap=.009, wall=.3, tops=(.75, 1, 1.1))
    piece(f"eye{i}", EYES[i], .036, .005, (u - x*1.1, .81 - z*1.1, 1.1), detail=eye_detail, step=.0004, gap=.007, wall=.8, tops=(1, 1.2, 1.3))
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
box = (.76, .03, .985, .28)
turned = lambda f: lambda U, V: f(U, 1 - V)  # a tube is made from the bottom up
drop = tube("pupa", END, TOP - LENGTH, 16, 26, turned(lambda U, V: pupa(U, V, False)), box, 1.0)
JOBS.append((tube("pupa_dense", END, TOP - LENGTH, 300, 500, turned(pupa), box, 1.0, turned(pupa_paint)), drop))
LIGHT.append(drop)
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
    B.use_cage = not low.name.startswith(("grip", "collar", "pupa"))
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

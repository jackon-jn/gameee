"""Soul sword, step 1: three blade shapes in the Ruined King family, each empty and full of souls, on one sheet for the user's pick.
Run: Blender -b -P art/soulsword/shapes.py -- <out.png> [samples] [letters]"""
import bpy, bmesh, sys, math, time
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.geometry import delaunay_2d_cdt

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, SAMPLES = ARGS[0], int(ARGS[1]) if len(ARGS) > 1 else 64
ONLY = ARGS[2] if len(ARGS) > 2 else "123"
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene


def curve(*keys):
    """Smooth function through (z, value) keys."""
    def slope(i):
        a, b = keys[max(i - 1, 0)], keys[min(i + 1, len(keys) - 1)]
        return (b[1] - a[1]) / (b[0] - a[0])

    def f(z):
        if z <= keys[0][0]:
            return keys[0][1]
        for i in range(len(keys) - 1):
            (z0, v0), (z1, v1) = keys[i], keys[i + 1]
            if z <= z1:
                d = z1 - z0
                t = (z - z0) / d
                return ((2*t**3 - 3*t*t + 1) * v0 + (t**3 - 2*t*t + t) * d * slope(i)
                        + (3*t*t - 2*t**3) * v1 + (t**3 - t*t) * d * slope(i + 1))
        return keys[-1][1]
    return f


def material(name, col, metal, rough, emit=0.0, alpha=1.0, edge=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Alpha"].default_value = alpha
    if emit:
        b.inputs["Emission Color"].default_value = (*col, 1)
        b.inputs["Emission Strength"].default_value = emit
    if edge:  # worn, brighter edges and uneven polish
        g, r = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeValToRGB")
        r.color_ramp.elements[0].position, r.color_ramp.elements[1].position = 0.5, 0.58
        x = n.new("ShaderNodeMix")
        x.data_type = "RGBA"
        x.inputs[6].default_value, x.inputs[7].default_value = (*col, 1), (*edge, 1)
        l.new(g.outputs["Pointiness"], r.inputs[0])
        l.new(r.outputs[0], x.inputs[0])
        l.new(x.outputs[2], b.inputs["Base Color"])
        t, q = n.new("ShaderNodeTexNoise"), n.new("ShaderNodeMapRange")
        t.inputs["Scale"].default_value = 14
        q.inputs[3].default_value, q.inputs[4].default_value = rough - 0.1, rough + 0.14
        l.new(t.outputs[0], q.inputs[0])
        l.new(q.outputs[0], b.inputs["Roughness"])
    return m


STEEL = material("steel", (0.05, 0.09, 0.145), 0.85, 0.3, edge=(0.3, 0.42, 0.5))
SILVER = material("silver", (0.42, 0.45, 0.46), 1, 0.33, edge=(0.8, 0.84, 0.85))
GRIP = material("grip", (0.022, 0.03, 0.042), 0, 0.62)
SOUL = material("soul", (0.16, 0.86, 0.74), 0, 0.5, emit=2.4)
GEM = material("gem", (0.06, 0.62, 0.56), 0, 0.2, emit=1.0)
AURA = material("aura", (0.1, 0.72, 0.64), 0, 0.5, emit=1.6, alpha=0.2)
n_ = AURA.node_tree.nodes
z_ = n_.new("ShaderNodeAttribute")
z_.attribute_name = "glow"
AURA.node_tree.links.new(z_.outputs["Fac"], n_["Principled BSDF"].inputs["Alpha"])
FORGE = material("forge", (0.2, 0.26, 0.315), 0.55, 0.3)
n_, l_ = FORGE.node_tree.nodes, FORGE.node_tree.links
z_, r_, t_, q_, m_ = (n_.new("ShaderNode" + k) for k in ("Attribute", "ValToRGB", "TexNoise", "MapRange", "Mix"))
z_.attribute_name = "tone"
r_.color_ramp.elements[0].color, r_.color_ramp.elements[1].color = (.012, .026, .048, 1), (.5, .62, .69, 1)
r_.color_ramp.elements.new(.45).color = (.05, .095, .15, 1)
t_.inputs["Scale"].default_value, t_.inputs["Detail"].default_value = 9, 5
q_.inputs[3].default_value, q_.inputs[4].default_value = .2, .46
m_.data_type, m_.blend_type = "RGBA", "MULTIPLY"
m_.inputs[0].default_value = .55
l_.new(z_.outputs["Fac"], r_.inputs[0])
l_.new(r_.outputs[0], m_.inputs[6])
l_.new(t_.outputs[0], m_.inputs[7])
l_.new(m_.outputs[2], n_["Principled BSDF"].inputs["Base Color"])
l_.new(t_.outputs[0], q_.inputs[0])
l_.new(q_.outputs[0], n_["Principled BSDF"].inputs["Roughness"])
PARTS = []


def loft(rings, mat, bevel=0.0):
    n = len(rings[0])
    vs = [p for r in rings for p in r]
    fs = [(i*n + j, i*n + (j+1) % n, (i+1)*n + (j+1) % n, (i+1)*n + j) for i in range(len(rings)-1) for j in range(n)]
    fs += [tuple(range(n))[::-1], tuple(range(len(vs) - n, len(vs)))]
    me = bpy.data.meshes.new("m")
    me.from_pydata(vs, [], fs)
    me.validate()
    o = bpy.data.objects.new("m", me)
    S.collection.objects.link(o)
    me.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < math.radians(32)
    bm.to_mesh(me)
    bm.free()
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, 2, "ANGLE", math.radians(24)
        b.harden_normals = False
    PARTS.append(o)
    return o


def span(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


def slab(z0, z1, left, right, t, mat, n=70):
    rings = []
    for z in span(z0, z1, n):
        a, b = left(z), right(z)
        m, h = (a + b) / 2, max((b - a) / 2, 1e-4)
        rings.append([Vector((m + h*math.cos(k*math.tau/12), t*math.sin(k*math.tau/12), z)) for k in range(12)])
    return loft(rings, mat)


def tube(path, radius, mat, flat=1.0, n=16, bevel=0.0):
    """Sweep an oval along a path in the x-z plane; radius(u), u 0..1."""
    rings = []
    for k, p in enumerate(path):
        a, b = Vector(path[max(k-1, 0)]), Vector(path[min(k+1, len(path)-1)])
        d = (b - a).normalized()
        s = Vector((d.z, 0, -d.x))
        r = max(radius(k / (len(path) - 1)), 1e-4)
        rings.append([Vector(p) + s*r*math.cos(j*math.tau/n) + Vector((0, 1, 0))*r*flat*math.sin(j*math.tau/n) for j in range(n)])
    return loft(rings, mat, bevel)


def handle(length=0.27, top=-0.03, r=0.021, lean=0.0):
    path = [Vector((lean*math.sin(math.pi*u), 0, top - length*u)) for u in span(0, 1, 60)]
    # wrapped grip: smooth swell with raised turns
    tube(path, lambda u: r*(1 + .16*math.sin(math.pi*u) + .055*abs(math.sin(u*math.pi*11))), GRIP, 1.15)
    for z in (top - .004, top - length + .004):
        tube([Vector((0, 0, z + d)) for d in (-.011, -.007, 0, .007, .011)], lambda u: r*(1.2 + .28*math.sin(math.pi*u)), SILVER, 1.1, 20)
    return top - length


def cub(a, b, c, d, n=12):
    """Points along a curve, without the first one."""
    return [tuple(a[k]*(1-t)**3 + b[k]*3*t*(1-t)**2 + c[k]*3*t*t*(1-t) + d[k]*t**3 for k in (0, 1)) for t in span(0, 1, n)][1:]


def both(right):
    """Whole outline, counter-clockwise, from its right half (bottom to top)."""
    return right + [(-x, z) for x, z in reversed(right) if x > 1e-6]


def inset(pts, d, limit=6.0):
    """Outline moved inwards by d (outwards when negative), corners kept sharp."""
    out = []
    for i, p in enumerate(pts):
        a, b = Vector(pts[i-1]), Vector(pts[(i+1) % len(pts)])
        p = Vector(p)
        u, v = (p - a).normalized(), (b - p).normalized()
        n = Vector((-u.y - v.y, u.x + v.x))
        n = n.normalized() if n.length > 1e-6 else Vector((-u.y, u.x))
        out.append(tuple(p + n * d / max(n.dot(Vector((-u.y, u.x))), 1/limit)))
    return out


def plate(pts, t, bevel, mat, taper=0.0, soft=.0016):
    """Flat piece with a sharp rim and one broad bevel, like a forged blade."""
    n, inner = len(pts), inset(pts, bevel)
    y = lambda z: t * (1 - taper*max(z, 0))
    vs = [(x, 0, z) for x, z in pts] + [(x, -y(z), z) for x, z in inner] + [(x, y(z), z) for x, z in inner]
    fs = []
    for i in range(n):
        j = (i + 1) % n
        fs += [(i, j, n+j, n+i), (j, i, 2*n+i, 2*n+j)]
    fs += [tuple(range(n, 2*n)), tuple(range(2*n, 3*n))[::-1]]
    me = bpy.data.meshes.new("plate")
    me.from_pydata(vs, [], fs)
    me.materials.append(mat)
    o = bpy.data.objects.new("plate", me)
    S.collection.objects.link(o)
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments, b.limit_method, b.angle_limit = soft, 2, "ANGLE", math.radians(20)
    PARTS.append(o)


def walk(pts, step):
    """The closed outline with points at most one step apart."""
    out = []
    for i, p in enumerate(pts):
        q = pts[(i+1) % len(pts)]
        k = max(1, math.ceil(math.dist(p, q) / step))
        out += [(p[0] + (q[0]-p[0])*j/k, p[1] + (q[1]-p[1])*j/k) for j in range(k)]
    return out


def distance(P, pts):
    """Distance from each point to the outline, and whether the point is inside it."""
    A = np.array(pts)
    D = np.roll(A, -1, 0) - A
    best, inside = np.full(len(P), 9.0), np.zeros(len(P), bool)
    for a, d in zip(A, D):
        r = P - a
        t = np.clip(r @ d / max(d @ d, 1e-12), 0, 1)
        best = np.minimum(best, np.hypot(*(r - t[:, None]*d).T))
        if d[1]:
            inside ^= ((a[1] > P[:, 1]) != (a[1] + d[1] > P[:, 1])) & (r[:, 0] < r[:, 1]*d[0]/d[1])
    return best, inside


def lattice(pts, step, room=0.0):
    A = np.array(pts)
    lo, hi = A.min(0) - room, A.max(0) + room
    X, Z = np.meshgrid(np.arange(lo[0], hi[0] + step, step), np.arange(lo[1], hi[1] + step, step))
    return np.column_stack([X.ravel(), Z.ravel()]), X.shape


def mesh(name, vs, fs, mat, attr, values, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    me.attributes.new(attr, "FLOAT", "POINT").data.foreach_set("value", values)
    me.materials.append(mat)
    me.shade_smooth()
    o = bpy.data.objects.new(name, me)
    S.collection.objects.link(o)
    PARTS.append(o)


def forged(pts, t, rim, taper=0.0, step=.0024):
    """One forged piece: sharp dark rim, a groove, then a pale face that rises to a ridge. The depth comes from the distance to the outline, so it cannot fold over itself."""
    edge = walk(pts, step)
    P, _ = lattice(pts, step)
    d, inside = distance(P, pts)
    P = P[inside & (d > step*.6)]
    co, _, fs, *_ = delaunay_2d_cdt([Vector(p) for p in edge] + [Vector(p) for p in P], [(i, (i+1) % len(edge)) for i in range(len(edge))], [], 1, 1e-6)
    C = np.array([tuple(c) for c in co])
    d, _ = distance(C, pts)
    d[d < 1e-5] = 0
    y = t*np.interp(d/rim, (0, .5, .85, 1, 1.4, 5), (0, .75, .8, .55, 1, 1.75))*(1 - taper*np.maximum(C[:, 1], 0)*.6)
    tone = np.interp(d/rim, (0, .12, .5, .85, .95, 1.05, 1.15, 1.4, 1.6, 5), (.95, .55, .42, .3, 0, 0, .75, 1, .72, .95))
    n = len(C)
    vs = [(x, -h, z) for (x, z), h in zip(C, y)] + [(x, h, z) for (x, z), h in zip(C, y)]
    fs = [tuple(f) for f in fs]
    mesh("forged", vs, fs + [tuple(n + i for i in f[::-1]) for f in fs], FORGE, "tone", np.tile(tone, 2))


def flame(pts, size, power, y=.035):
    """Soul mist that clings to the outline and drifts towards the tip."""
    P, (rows, w) = lattice(pts, .006, size*2)
    N = np.array([noise.noise(Vector((x*13, z*5, size*40))) + .5*noise.noise(Vector((x*30, z*11, 3))) for x, z in P])
    Q = P - np.column_stack([N*size*.25, size*(.35 + .5*N)])
    d, inside = distance(Q, pts)
    d1, in1 = distance(P, pts)
    glow = np.where(inside, 1, np.clip(1 - d/size, 0, 1)**2)*(.45 + .55*np.clip(.5 + N, 0, 1))
    glow = np.maximum(glow, np.where(in1, 0, np.clip(1 - d1/(size*.32), 0, 1)**1.5))*power
    glow = np.where(in1, power*np.maximum(np.clip(1.5 - d1/.022, 0, 1), .16*np.clip(.4 + 1.6*N, 0, 1.5)), glow)
    mesh("flame", [(x, y, z) for x, z in P], [(i*w+j, i*w+j+1, i*w+w+j+1, i*w+w+j) for i in range(rows-1) for j in range(w-1)], AURA, "glow", glow)


def aura(full, right):
    """5th hit: the same blade again, huge and made of soul light. Clear inside, bright soft rim."""
    if not full:
        return
    pts = both([(x*1.55, .02 + (z - .02)*1.2) for x, z in right])
    P, (rows, w) = lattice(pts, .005, .03)
    d, inside = distance(P, pts)
    glow = np.where(inside, .1 + .75*np.exp(-d/.009) + .12*np.exp(-d/.04), .5*np.clip(1 - d/.025, 0, 1)**2)*np.clip((P[:, 1] - .03)/.12, 0, 1)
    mesh("aura", [(x, -.05, z) for x, z in P], [(i*w+j, i*w+j+1, i*w+w+j+1, i*w+w+j) for i in range(rows-1) for j in range(w-1)], AURA, "glow", glow)


def eye(z, w, h, full, t=.05):
    """Pointed gem in a dark setting."""
    diamond = lambda k: both([(0, z - h*k), (w*k*.55, z - h*k*.42), (w*k, z), (w*k*.55, z + h*k*.42), (0, z + h*k)])
    plate(diamond(1.55), t*.8, .008, STEEL)
    plate(diamond(1.0), t, w*.5, SOUL if full else GEM)
    plate(diamond(.42), t*1.12, w*.2, STEEL)


def core(full, hollow):
    """Souls that fill the gap: hollow = right half of the gap, bottom to top."""
    if full:
        f = curve(*[(z, x) for x, z in hollow])
        slab(hollow[0][1], hollow[-1][1], lambda z: -f(z), f, .011, SOUL)


def blade(right, hollow, t, rim, full, taper=.6):
    pts = both(right)
    open_ = right + [(-x, z) for x, z in reversed(right[:-1])] + [(-x, z) for x, z in hollow[:-1]] + [hollow[-1]] + [(x, z) for x, z in reversed(hollow[:-1])]
    forged(open_, t, rim, taper)
    core(full, hollow)
    flame(pts, .1 if full else .07, .8 if full else .55)
    aura(full, right)


def cross(z, reach, drop, r, full):
    """Three-armed cross below the grip, each arm ending in a crescent."""
    a, e = r*.42, r*1.9
    side = [(reach - r, z - a), *cub((reach - r, z - a), (reach - r*.5, z - a), (reach - r*.3, z - e*.6), (reach - r*.55, z - e)),
            *cub((reach - r*.55, z - e), (reach + r*.25, z - e*.6), (reach + r*.45, z - e*.25), (reach + r*.5, z)),
            *cub((reach + r*.5, z), (reach + r*.45, z + e*.25), (reach + r*.25, z + e*.6), (reach - r*.55, z + e)),
            *cub((reach - r*.55, z + e), (reach - r*.3, z + e*.6), (reach - r*.5, z + a), (reach - r, z + a))]
    b = z - drop
    low = [(0, b - r*.5), *cub((0, b - r*.5), (e*.35, b - r*.45), (e*.7, b - r*.1), (e, b + r*.65)),
           *cub((e, b + r*.65), (e*.6, b + r*.35), (a, b + r*.5), (a, b + r))]
    forged(both(low + [(a, z - r*1.0), (r*1.0, z - a)] + side + [(r*1.0, z + a), (r*.55, z + r*.9), (0, z + r*1.05)]), .025, .0095)
    eye(z, r*.56, r*.7, full, .042)


def one(full):  # closest to the item picture: broad hooked blade, axe-ended guard
    right = [(.03, -.02), (.034, .05), *cub((.034, .05), (.045, .125), (.1, .15), (.165, .07)), (.138, .2), (.106, .37), (.108, .4), (.086, .43),
             (.074, .7), (.077, .73), (.06, .755), (.05, .88), (0, 1.03)]
    blade(right, [(.012, -.02), (.014, .1), (.03, .22), (.026, .56), (0, .72)], .017, .0155, full)
    g = [(0, -.07), (.035, -.055), *cub((.035, -.055), (.07, -.03), (.1, -.035), (.13, -.045)), (.142, -.092), (.205, -.075), (.222, -.01), (.2, .062),
         *cub((.2, .062), (.175, .03), (.16, .012), (.13, .008)), (.07, .012), (.04, .05), (0, .065)]
    forged(both(g), .028, .0095)
    flame(both(g), .05, .5, .05)
    eye(-.004, .029, .046, full, .056)
    e = handle(top=-.06, length=.25)
    q = [(0, e - .125), (.03, e - .09), *cub((.03, e - .09), (.06, e - .075), (.08, e - .04), (.082, e + .012)), *cub((.082, e + .012), (.06, e - .025), (.035, e - .02), (.026, e + .006)), (0, e + .008)]
    forged(both(q), .024, .0085)


def two(full):  # the king's own sword, sized for one hand: long narrow blade, great cross below the grip
    right = [(.024, -.02), (.03, .03), (.05, .055), *cub((.05, .055), (.04, .1), (.046, .125), (.088, .15)), (.074, .3), (.066, .47), (.068, .5), (.05, .53),
             (.043, .9), (.046, .92), (0, 1.1)]
    blade(right, [(.008, -.02), (.009, .12), (.02, .24), (.016, .74), (0, .86)], .015, .0115, full)
    g = [(0, -.05), (.03, -.035), (.075, -.022), *cub((.075, -.022), (.1, -.022), (.105, -.04), (.1, -.065)), *cub((.1, -.065), (.135, -.04), (.145, .01), (.118, .068)),
         *cub((.118, .068), (.115, .03), (.1, .012), (.075, .012)), (.035, .02), (0, .05)]
    forged(both(g), .024, .0078)
    flame(both(g), .045, .5, .05)
    eye(0, .024, .038, full, .05)
    e = handle(top=-.045, length=.24, r=.018)
    cross(e - .048, .178, .175, .042, full)


def three(full):  # both together: hooked blade with a wide soul gap, swept guard, small cross pommel
    right = [(.036, -.02), (.04, .04), *cub((.04, .04), (.045, .11), (.085, .125), (.15, .05)), *cub((.15, .05), (.142, .16), (.118, .24), (.106, .36)), (.112, .4), (.092, .425),
             (.09, .66), (.098, .7), (.074, .73), *cub((.074, .73), (.07, .86), (.04, .97), (0, 1.07))]
    blade(right, [(.016, -.02), (.02, .08), (.046, .24), (.043, .58), (0, .8)], .017, .0135, full)
    g = [(0, -.075), (.03, -.06), *cub((.03, -.06), (.07, -.045), (.11, -.06), (.135, -.1)), *cub((.135, -.1), (.175, -.075), (.21, -.02), (.215, .06)),
         *cub((.215, .06), (.18, .02), (.13, -.002), (.075, .002)), (.042, .04), (0, .06)]
    forged(both(g), .028, .0095)
    flame(both(g), .05, .5, .05)
    eye(-.008, .028, .046, full, .056)
    e = handle(top=-.062, length=.25)
    cross(e - .034, .098, .092, .031, full)


DESIGNS = [("1", "Item blade", one), ("2", "King's cross", two), ("3", "Mix", three)]
DESIGNS = [d for d in DESIGNS if d[0] in ONLY]
COLS = min(3, len(DESIGNS))
ROWS = math.ceil(len(DESIGNS) / COLS)
CW, CH = 1.2, 2.16
TEXT = material("text", (.75, .82, .84), 0, 1, emit=.8)


def label(body, x, z, size):
    c = bpy.data.curves.new("t", "FONT")
    c.body, c.size, c.align_x = body, size, "CENTER"
    o = bpy.data.objects.new("t", c)
    o.location, o.rotation_euler = (x, -.3, z), (math.pi/2, 0, 0)
    c.materials.append(TEXT)
    S.collection.objects.link(o)


for k, (letter, name, draw) in enumerate(DESIGNS):
    cx, cz = (k % COLS - (COLS-1)/2)*CW, ((ROWS-1)/2 - k // COLS)*CH
    for full in (False, True):
        PARTS.clear()
        draw(full)
        M = Matrix.Translation((cx + (.28 if full else -.28), 0, cz - .31)) @ Matrix.Rotation(math.radians(-24), 4, "Z")
        for o in PARTS:
            o.matrix_world = M @ o.matrix_world
    label(f"{letter}   {name}", cx, cz - 1.02, .07)
    label("empty", cx - .28, cz - .93, .032)
    label("5th hit", cx + .28, cz - .93, .032)

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type, cam.data.ortho_scale = "ORTHO", max(COLS*CW, ROWS*CH)
cam.location, cam.rotation_euler = (0, -6, 0), (math.pi/2, 0, 0)
S.collection.objects.link(cam)
S.camera = cam
for loc, size, power, col in (((-3, -4, 4), 3, 420, (.95, .97, 1)), ((4, -2.5, 1), 1.2, 260, (.6, .8, 1)), ((0, 3, 3), 5, 380, (.45, .85, 1)), ((-4, -1, -2), 1, 130, (1, .85, .7))):
    L = bpy.data.lights.new("l", "AREA")
    L.size, L.energy, L.color = size, power, col
    o = bpy.data.objects.new("l", L)
    o.location = loc
    o.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    S.collection.objects.link(o)
W = bpy.data.worlds.new("w")
S.world = W
W.use_nodes = True
nt = W.node_tree
bg = nt.nodes.get("Background") or nt.nodes.new("ShaderNodeBackground")
bg.inputs[0].default_value, bg.inputs[1].default_value = (.02, .027, .038, 1), 1.0

S.render.engine = "CYCLES"
S.cycles.samples, S.cycles.use_denoising = SAMPLES, True
S.cycles.transparent_max_bounces = 16
# CPU: the Metal kernels take minutes to start in a headless run
S.view_settings.view_transform = "AgX"
S.view_settings.look = "AgX - Medium High Contrast"
unit = int(ARGS[3]) if len(ARGS) > 3 else 720
print("built", time.process_time(), flush=True)
S.render.resolution_x, S.render.resolution_y = int(COLS*CW*unit), int(ROWS*CH*unit)
try:  # soft bloom round the light
    g = bpy.data.node_groups.new("comp", "CompositorNodeTree")
    g.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    a, b, c = g.nodes.new("CompositorNodeRLayers"), g.nodes.new("CompositorNodeGlare"), g.nodes.new("NodeGroupOutput")
    b.inputs["Type"].default_value = "Bloom"
    b.inputs["Threshold"].default_value = 0.9
    b.inputs["Strength"].default_value = 0.35
    g.links.new(a.outputs[0], b.inputs["Image"])
    g.links.new(b.outputs[0], c.inputs[0])
    S.compositing_node_group = g
except Exception as e:
    print("no bloom:", e)
S.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("done", time.process_time(), flush=True)

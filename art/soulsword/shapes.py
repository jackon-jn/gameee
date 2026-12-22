"""Soul sword, step 1: six blade shapes, each empty and full of souls, on one sheet for the user's pick.
Run: Blender -b -P art/soulsword/shapes.py -- <out.png> [samples] [letters]"""
import bpy, bmesh, sys, math, time
from mathutils import Vector, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, SAMPLES = ARGS[0], int(ARGS[1]) if len(ARGS) > 1 else 64
ONLY = ARGS[2] if len(ARGS) > 2 else "ABCDEF"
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
EMBER = material("ember", (0.12, 0.7, 0.62), 0, 0.5, emit=0.7)
AURA = material("aura", (0.1, 0.72, 0.64), 0, 0.5, emit=1.6, alpha=0.2)
n_ = AURA.node_tree.nodes
z_ = n_.new("ShaderNodeAttribute")
z_.attribute_name = "glow"
AURA.node_tree.links.new(z_.outputs["Fac"], n_["Principled BSDF"].inputs["Alpha"])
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


def rail(z0, z1, inner, outer, thick, mat=STEEL, y=lambda z: 0, n=90):
    """One side of the blade: sharp outer edge, broad bevel, flat, inner lip at the hollow."""
    rings = []
    for z in span(z0, z1, n):
        i, o, t, c = inner(z), outer(z), thick(z), y(z)
        d = o - i
        rings.append([Vector((i + d*u, c + v*t, z)) for u, v in
                      ((1, 0), (.5, .92), (.44, 1), (.1, .8), (0, .45), (0, -.45), (.1, -.8), (.44, -1), (.5, -.92))])
    return loft(rings, mat, 0.0025)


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


def bez(a, b, c, d, n=40):
    P = [Vector((x, 0, z)) for x, z in (a, b, c, d)]
    return [P[0]*(1-t)**3 + P[1]*3*t*(1-t)**2 + P[2]*3*t*t*(1-t) + P[3]*t**3 for t in span(0, 1, n)]


def follow(f, z0, z1, r, mat=SILVER, y=0.0, n=60, flat=1.0):
    pts = [Vector((f(z), y, z)) for z in span(z0, z1, n)]
    return tube(pts, lambda u: r * min(1, 8*u + .1, 8*(1-u) + .1), mat, flat, 10)


def orb(x, z, r, mat, flat=0.7):
    return tube([Vector((x, 0, z - r*math.cos(math.pi*u))) for u in span(0.02, 0.98, 16)],
                lambda u: r*math.sin(math.pi*(0.02 + .96*u)), mat, flat, 20)


def handle(length=0.27, top=-0.03, r=0.021, lean=0.0):
    path = [Vector((lean*math.sin(math.pi*u), 0, top - length*u)) for u in span(0, 1, 60)]
    # wrapped grip: smooth swell with raised turns
    tube(path, lambda u: r*(1 + .16*math.sin(math.pi*u) + .055*abs(math.sin(u*math.pi*11))), GRIP, 1.15)
    for z in (top - .004, top - length + .004):
        tube([Vector((0, 0, z + d)) for d in (-.011, -.007, 0, .007, .011)], lambda u: r*(1.2 + .28*math.sin(math.pi*u)), SILVER, 1.1, 20)
    return top - length


def mirror(f):
    return lambda z: -f(z)


def facet(path, radius, mat, flat):
    """Guard arm with a ridge: diamond section, crisp planes, pointed but not spiky end."""
    rings = []
    for k, p in enumerate(path):
        a, b = Vector(path[max(k-1, 0)]), Vector(path[min(k+1, len(path)-1)])
        d = (b - a).normalized()
        s, r = Vector((d.z, 0, -d.x)), max(radius(k / (len(path)-1)), 1e-4)
        rings.append([Vector(p) + s*r*u + Vector((0, r*flat*v, 0)) for u, v in ((1, 0), (.72, .62), (0, 1), (-.72, .62), (-1, 0), (-.72, -.62), (0, -1), (.72, -.62))])
    return loft(rings, mat, .002)


def wings(tip, a, b, r, mat=STEEL, flat=0.95, under=None):
    for s in (1, -1):
        facet(bez((0, -.012), (s*a[0], a[1]), (s*b[0], b[1]), (s*tip[0], tip[1])), lambda u: r*(1 - .7*u**1.4)*min(1, (1.0001-u)*7)**.6, mat, flat)
        if under:
            x, z = under
            facet(bez((0, -.024), (s*x*.4, -.03), (s*x*.75, z*.4 - .02), (s*x, z)), lambda u: r*.55*(1 - .6*u)*min(1, (1.0001-u)*7)**.6, SILVER, 1.5)


def collar(width, up, down=.03, mat=STEEL):
    """Shield-shaped cap where blade meets guard, with a silver rim."""
    w = curve((-down, .02), (0, width), (up*.45, width*.82), (up, .001))
    for t, k, m in ((.03, 1.0, SILVER), (.036, .78, mat)):
        rings = [[Vector((k*max(w(z), 1e-4)*u, t*v*(1 - .45*max(z, 0)/up), z*k)) for u, v in ((1, 0), (.7, .8), (0, 1), (-.7, .8), (-1, 0), (-.7, -.8), (0, -1), (.7, -.8))] for z in span(-down, up, 26)]
        loft(rings, m, .0015)


# Each design draws itself; `full` adds the light. h = hollow half width, w = blade half width.
def pair(z1, h, w, t, top, low=0.03, trim=True):
    rail(0, z1, h, w, t)
    rail(0, z1, mirror(h), mirror(w), t)
    if trim:
        for f in (h, mirror(h)):
            follow(f, low, top, .0042, SILVER, flat=2.6)


def light(full, a, b, left, right, bridges=()):
    if full:
        slab(a, b, left, right, .011, SOUL)
    for z in bridges:
        l, r = left(z), right(z)
        for x in (l, r):
            orb(x, z, .0095, SILVER, 2.0)


def aura(full, z0, z1, left, right):
    """The one huge soul blade: clear inside, a bright soft rim, fading into the guard."""
    if not full:
        return
    U, N = [-1, -.97, -.93, -.86, -.7, -.45, 0, .45, .7, .86, .93, .97, 1], 90
    vs, glow = [], []
    for z in span(z0, z1, N):
        a, b = left(z), right(z)
        for u in U:
            vs.append(((a + b)/2 + u*max(b - a, 0)/2, -.05, z))
            k = abs(u)
            rim = 0 if k == 1 else .1 + .62*k**9
            glow.append(rim*min(1, max(0, (z - z0)/.3)))
    w = len(U)
    me = bpy.data.meshes.new("aura")
    me.from_pydata(vs, [], [(i*w+j, i*w+j+1, i*w+w+j+1, i*w+w+j) for i in range(N-1) for j in range(w-1)])
    at = me.attributes.new("glow", "FLOAT", "POINT")
    at.data.foreach_set("value", glow)
    me.materials.append(AURA)
    o = bpy.data.objects.new("aura", me)
    S.collection.objects.link(o)
    PARTS.append(o)


def A(full):  # Regent: straight, broad, calm; long almond hollow
    h = curve((0, .012), (.12, .04), (.45, .043), (.7, .026), (.8, 0), (1.02, 0))
    w = curve((0, .072), (.08, .088), (.3, .082), (.65, .094), (.82, .078), (1.0, .002))
    t = curve((0, .021), (.7, .016), (1, .003))
    pair(1.0, h, w, t, .79)
    light(full, .02, .8, mirror(h), h, (.2, .4, .6))
    aura(full, .05, 1.14, curve((.05, -.09), (.6, -.15), (.85, -.12), (1.14, 0)), curve((.05, .09), (.6, .15), (.85, .12), (1.14, 0)))
    wings((.2, .06), (.07, -.04), (.15, -.03), .034, under=(.12, -.055))
    collar(.05, .15)
    orb(0, .012, .019, SOUL if full else EMBER, 2.7)
    e = handle()
    orb(0, e - .024, .032, STEEL, .85); orb(0, e - .024, .015, SILVER, 2.3)


def B(full):  # Crescent: one clean curve, sabre with the hollow near the back
    c = curve((0, 0), (.35, -.012), (.7, .035), (1.02, .16))
    k = lambda f, s=1: (lambda z: c(z) + s*f(z))
    ih, il = curve((0, .008), (.15, .026), (.55, .026), (.76, 0), (1.02, 0)), curve((0, .008), (.15, .026), (.55, .026), (.76, 0), (1.02, 0))
    edge, back = curve((0, .052), (.4, .078), (.75, .082), (1.02, .001)), curve((0, .05), (.4, .052), (.76, .036), (1.02, .001))
    t = curve((0, .02), (.7, .015), (1.02, .003))
    rail(0, 1.02, k(il, -1), k(edge, -1), t)
    rail(0, 1.02, k(ih), k(back), t)
    follow(k(ih), .03, .75, .0042, flat=2.6); follow(k(il, -1), .03, .75, .0042, flat=2.6)
    light(full, .02, .76, k(il, -1), k(ih), (.2, .38, .56))
    aura(full, .05, 1.16, curve((.05, -.08), (.5, -.15), (.85, -.03), (1.16, .235)), curve((.05, .07), (.5, .08), (.85, .15), (1.16, .24)))
    facet(bez((0, -.01), (-.06, -.02), (-.12, .0), (-.135, .075)), lambda u: .032*(1 - .7*u)*min(1, (1.0001-u)*7)**.6, STEEL, .95)
    facet(bez((0, -.01), (.06, -.0), (.12, -.05), (.15, -.12)), lambda u: .032*(1 - .7*u)*min(1, (1.0001-u)*7)**.6, STEEL, .95)
    collar(.044, .11)
    orb(0, .006, .018, SOUL if full else EMBER, 2.7)
    e = handle(lean=.012)
    tube(bez((0, e + .01), (0, e - .03), (.01, e - .045), (.045, e - .05)), lambda u: .026*(1 - .55*u)*min(1, (1.0001-u)*8)**.5, STEEL, .9)


def C(full):  # Open Crown: two edges that never meet; the soul makes the point
    h = curve((0, .014), (.15, .032), (.6, .036), (.94, .03))
    w = curve((0, .066), (.1, .082), (.5, .076), (.8, .08), (.94, .032))
    t = curve((0, .021), (.7, .016), (.94, .004))
    rail(0, .94, h, w, t)
    rail(0, .84, mirror(h), mirror(curve((0, .066), (.1, .082), (.45, .076), (.7, .08), (.84, .0375))), t)
    for f, z in ((h, .91), (mirror(h), .81)):
        follow(f, .03, z, .0042, flat=2.6)
    light(full, .02, .82, mirror(h), h, (.2, .4, .6))
    if full:
        slab(.8, 1.14, curve((.8, -.034), (.95, -.03), (1.14, -.001)), curve((.8, .034), (.95, .03), (1.14, .001)), .011, SOUL)
    aura(full, .05, 1.24, curve((.05, -.09), (.6, -.14), (.95, -.11), (1.24, 0)), curve((.05, .09), (.6, .14), (.95, .11), (1.24, 0)))
    wings((.125, .17), (.1, -.05), (.18, .03), .036)
    collar(.048, .1)
    orb(0, .006, .019, SOUL if full else EMBER, 2.7)
    e = handle()
    tube([Vector((.03*math.sin(a), 0, e - .034 - .03*math.cos(a))) for a in span(0, math.tau, 40)], lambda u: .0095, STEEL, 1.1)


def D(full):  # Willow: narrow waist, full leaf belly, big hollow
    h = curve((0, .008), (.16, .014), (.42, .05), (.6, .052), (.82, 0), (1.02, 0))
    w = curve((0, .056), (.14, .05), (.42, .1), (.6, .108), (.85, .062), (1.02, .001))
    t = curve((0, .021), (.7, .016), (1.02, .003))
    pair(1.02, h, w, t, .81)
    light(full, .04, .82, mirror(h), h, (.28, .45, .63))
    aura(full, .05, 1.16, curve((.05, -.07), (.2, -.075), (.55, -.165), (.85, -.11), (1.16, 0)), curve((.05, .07), (.2, .075), (.55, .165), (.85, .11), (1.16, 0)))
    wings((.15, -.075), (.05, .05), (.14, .05), .034)
    collar(.042, .2)
    orb(0, .012, .018, SOUL if full else EMBER, 2.7)
    e = handle()
    orb(0, e - .03, .026, STEEL, .9); orb(0, e - .03, .012, SILVER, 2.4)


def ribbon(z0, z1, mid, half, t, dy):
    rings = []
    for z in span(z0, z1, 110):
        c, h, k, y = mid(z), max(half(z), 1e-4), t(z), dy(z)
        rings.append([Vector((c + h*u, y + k*v, z)) for u, v in ((1, 0), (.3, 1), (-.3, 1), (-1, 0), (-.3, -1), (.3, -1))])
    return loft(rings, STEEL, .0025)


def E_(full):  # Entwined: two blades that cross once, two hollows
    m = curve((0, .034), (.2, .072), (.33, .042), (.44, 0), (.55, -.044), (.7, -.07), (.88, -.034), (1.0, -.004), (1.04, 0))
    wd = curve((0, .03), (.2, .034), (.44, .036), (.7, .038), (.9, .034), (1.04, .001))
    t = curve((0, .015), (.7, .013), (1.04, .003))
    dy = curve((0, 0), (.28, .002), (.44, .017), (.6, .002), (1.04, 0))
    for q in (1, -1):
        ribbon(0, 1.04, lambda z, q=q: q*m(z), wd, t, lambda z, q=q: q*dy(z))
    g1 = curve((.0, .01), (.2, .036), (.41, .001))
    g2 = curve((.47, .001), (.64, .032), (.8, .02), (.9, .001))
    light(full, .02, .4, mirror(g1), g1); light(full, .47, .9, mirror(g2), g2)
    aura(full, .05, 1.16, curve((.05, -.1), (.2, -.135), (.44, -.08), (.65, -.14), (.85, -.11), (1.16, 0)), curve((.05, .1), (.2, .135), (.44, .08), (.65, .14), (.85, .11), (1.16, 0)))
    wings((.17, .05), (.06, .05), (.1, -.1), .032, under=(.09, -.07))
    collar(.05, .09)
    orb(0, .004, .019, SOUL if full else EMBER, 2.7)
    e = handle()
    orb(0, e - .026, .03, STEEL, .85); orb(0, e - .026, .013, SILVER, 2.4)


def F(full):  # Half Crown: strong cutting edge, slim bow-shaped back rail, half ring guard
    c = curve((0, .0), (1.02, -.012))
    main_i, main_o = curve((0, .004), (.5, -.012), (.84, .018), (1.02, -.012)), curve((0, -.066), (.3, -.086), (.7, -.09), (.9, -.066), (1.02, -.013))
    bow_i, bow_o = curve((0, .03), (.2, .068), (.5, .078), (.72, .05), (.86, .016)), curve((0, .058), (.2, .098), (.5, .104), (.72, .076), (.86, .019))
    t = curve((0, .021), (.7, .016), (1.02, .003))
    rail(0, 1.02, main_i, main_o, t)
    rail(0, .86, bow_i, bow_o, curve((0, .017), (.86, .008)))
    follow(main_i, .03, .84, .0042, flat=2.6)
    light(full, .02, .845, main_i, bow_i, (.2, .4, .6))
    aura(full, .05, 1.16, curve((.05, -.08), (.5, -.145), (.85, -.12), (1.16, -.015)), curve((.05, .08), (.45, .155), (.8, .1), (1.16, -.013)))
    facet([Vector((.012 + .125*math.cos(a), 0, .055 + .085*math.sin(a))) for a in span(math.radians(-196), math.radians(8), 50)],
         lambda u: .026*min(1, 5*u + .12, 5*(1-u) + .12), STEEL, .95)
    collar(.05, .12)
    orb(0, .006, .019, SOUL if full else EMBER, 2.7)
    e = handle()
    orb(0, e - .026, .029, STEEL, .85); orb(0, e - .026, .013, SILVER, 2.4)


DESIGNS = [("A", "Regent", A), ("B", "Crescent", B), ("C", "Open Tip", C), ("D", "Willow", D), ("E", "Entwined", E_), ("F", "Bow Back", F)]
DESIGNS = [d for d in DESIGNS if d[0] in ONLY]
COLS = min(3, len(DESIGNS))
ROWS = math.ceil(len(DESIGNS) / COLS)
CW, CH = 1.12, 1.86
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
        M = Matrix.Translation((cx + (.25 if full else -.25), 0, cz - .38)) @ Matrix.Rotation(math.radians(-24), 4, "Z")
        for o in PARTS:
            o.matrix_world = M @ o.matrix_world
    label(f"{letter}   {name}", cx, cz - .9, .07)
    label("empty", cx - .25, cz - .8, .032)
    label("5th hit", cx + .25, cz - .8, .032)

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

"""The lost soul that serves the sword: a hollow-eyed, screaming head, torn shoulders and a tail, each its own mesh so
that the game can trail them behind each other. Packs src/client/WeaponModels/Soul.luau and draws a picture for review.
Blender -b -P art/soulsword/soul.py -- <out.png>
Space is the game's: x right, y up, the face looks along -z, studs."""
import base64, math, os, struct, sys
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[sys.argv.index("--") + 1]
DATA = os.path.join(HERE, "../../src/client/WeaponModels/Soul.luau")
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene


def add(o):
    S.collection.objects.link(o)
    return o


def ball(at, size, turn=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=1)
    turned = Matrix.LocRotScale(Vector(at), __import__("mathutils").Euler([math.radians(a) for a in turn]), Vector(size))
    bm.transform(turned)
    me = bpy.data.meshes.new("ball")
    bm.to_mesh(me)
    return add(bpy.data.objects.new("ball", me))


def cloth(path, wide, high, folds, deep, seed, long=90, around=96, torn=0.0):
    """a hanging of torn cloth round a path of points; `wide`/`high` = radius along it, `folds` run down its length"""
    P = [Vector(p) for p in path]
    verts, faces = [], []
    for i in range(long):
        t = i/(long - 1)
        k = min(int(t*(len(P) - 1)), len(P) - 2)
        f = t*(len(P) - 1) - k
        f = f*f*(3 - 2*f)*.5 + f*.5
        c = P[k].lerp(P[k + 1], f)
        w, h = np.interp(t, *zip(*wide)), np.interp(t, *zip(*high))
        for j in range(around):
            a = 2*math.pi*j/around
            n = noise.noise(Vector((math.cos(a)*1.3 + seed, math.sin(a)*1.3, t*2.2)))
            r = 1 + deep*min(t*3, 1)*(math.cos(folds*a + 3*n + 2.4*t) + .5*n)
            pull = torn*max(0, t - .35)*(.5 + .5*math.cos(folds*a + 3*n + 2.4*t))**2  # folds run out into points
            verts.append(c + Vector((math.cos(a)*w*r, math.sin(a)*h*r, pull)))
    for i in range(long - 1):
        for j in range(around):
            a, b = i*around + j, i*around + (j + 1) % around
            faces.append((a, b, b + around, a + around))
    faces += [tuple(range(around))[::-1], tuple(range((long - 1)*around, long*around))]
    me = bpy.data.meshes.new("cloth")
    me.from_pydata([v[:] for v in verts], [], faces)
    return add(bpy.data.objects.new("cloth", me))


def strand(path, thick):
    cu = bpy.data.curves.new("strand", "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution, cu.use_fill_caps = "3D", 1, 4, True
    sp = cu.splines.new("NURBS")
    sp.points.add(len(path) - 1)
    for q, p, r in zip(sp.points, path, thick):
        q.co, q.radius = (*p, 1), r
    sp.use_endpoint_u, sp.order_u = True, 4
    o = add(bpy.data.objects.new("strand", cu))
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    return add(bpy.data.objects.new("strand", me))


def fuse(name, solid, holes, voxel, smooth, faces):
    """joins the solids, cuts the holes, melts it into one skin and thins that out"""
    def one(parts):
        bm = bmesh.new()
        for p in parts:
            bm.from_mesh(p.data)
            bpy.data.objects.remove(p)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        return add(bpy.data.objects.new(name, me))
    o = one(solid)

    def use(kind, **settings):
        m = o.modifiers.new(kind, kind)
        for k, v in settings.items():
            setattr(m, k, v)
    use("REMESH", mode="VOXEL", voxel_size=voxel)
    if holes:
        cut = one(holes)
        cut.hide_render = True
        c = cut.modifiers.new("r", "REMESH")
        c.mode, c.voxel_size = "VOXEL", voxel
        use("BOOLEAN", operation="DIFFERENCE", object=cut, solver="EXACT")
        use("REMESH", mode="VOXEL", voxel_size=voxel)
    use("SMOOTH", factor=.5, iterations=smooth)
    dep = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dep))
    count = sum(len(p.vertices) - 2 for p in me.polygons)
    o.modifiers.clear()
    o.data = me
    use("DECIMATE", ratio=min(faces/count, 1), use_collapse_triangulate=True)
    fine, o.data = me, bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    if holes:
        bpy.data.objects.remove(cut)
    paint(o, fine)
    return o


DARK, DEEP, GLOW, PALE = (np.array(c) for c in ((.0, .05, .08), (.02, .3, .38), (.2, .82, .74), (.86, 1, .96)))


HOLES = []


def paint(o, fine):
    """light from inside: open skin glows, folds and hollows go deep"""
    me = o.data
    tree = BVHTree.FromPolygons([v.co[:] for v in fine.vertices], [p.vertices[:] for p in fine.polygons])
    rng = np.random.default_rng(3)
    rays = rng.normal(size=(56, 3))
    rays /= np.linalg.norm(rays, axis=1)[:, None]
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for v in me.vertices:
        n, seen, all_ = v.normal, 0.0, 0.0
        for r in rays:
            d = Vector(r)
            c = d.dot(n)
            if c < 0:
                d, c = -d, -c
            all_ += c
            hit = tree.ray_cast(v.co + n*.02, d, .55)
            seen += c*(1 if hit[0] is None else (hit[3]/.55)**1.4*.8)
        k = seen/max(all_, 1e-6)
        up = .5 + .5*n.y
        k = max(0, min(1, (k - .3)/.68))*(.5 + .5*up)
        for at, wide, _ in HOLES:  # sockets and mouth are black inside
            deep = sum(((v.co[i] - at[i])/wide[i])**2 for i in range(3))**.5
            k *= max(0, min(1, (deep - .95)/.4))
        c = DARK + (DEEP - DARK)*min(k/.3, 1)
        c = c + (GLOW - c)*max(0, min((k - .3)/.4, 1))
        c = c + (PALE - c)*max(0, min((k - .68)/.32, 1))*.8
        col.data[v.index].color = (*c, 1)


def mirror(f):
    return [f(-1), f(1)]


# The head: a gaunt face that screams, hair and hood drawn out behind it
solid = [ball((0, .12, .1), (.37, .44, .5)), ball((0, -.2, -.14), (.25, .42, .28)), ball((0, -.62, -.17), (.15, .12, .17))]
solid += mirror(lambda s: ball((.25*s, -.09, -.23), (.1, .075, .17), (0, 0, 32*s)))  # cheekbones
solid += mirror(lambda s: ball((.155*s, .2, -.31), (.17, .075, .13), (0, 16*s, 14*s)))  # brows, drawn down hard
solid += [ball((0, .04, -.37), (.045, .17, .08), (-12, 0, 0))]
solid += [cloth([(0, .16, -.2), (0, .16, .3), (0, .06, .95), (.04, .1, 1.6)], ((0, .3), (.12, .45), (.35, .5), (.7, .32), (1, .1)),
                ((0, .3), (.12, .46), (.35, .52), (.7, .32), (1, .1)), 9, .17, 2.0, torn=1.3)]
HOLES = mirror(lambda s: ((.16*s, .035, -.46), (.125, .1, .24), (0, 0, 24*s)))
HOLES += [((0, -.4, -.4), (.125, .27, .28), (0, 0, 0)), ((0, -.12, -.47), (.045, .055, .08), (0, 0, 0))]
holes = [ball(*h) for h in HOLES]
head = fuse("head", solid, holes, .017, 3, 2600)

HOLES = []
# Shoulders in rags, two arms that reach ahead
solid = [cloth([(0, 0, -.3), (0, -.1, .1), (0, -.14, .7), (.05, -.04, 1.5)], ((0, .12), (.22, .62), (.6, .5), (1, .2)),
               ((0, .1), (.22, .36), (.6, .36), (1, .15)), 8, .2, 5.0, torn=1.4)]


def arm(s):
    path = [(.42*s, -.05, .1), (.7*s, -.2, -.1), (.72*s, -.34, -.55), (.5*s, -.28, -1.0), (.42*s, -.22, -1.25)]
    return strand(path, (.17, .13, .085, .06, .055))


solid += mirror(arm)
for s in (-1, 1):
    for k, (dx, dy, dz) in enumerate(((-.16, .05, -.3), (-.06, .09, -.42), (.05, .07, -.42), (.15, .0, -.34), (-.13*1.6, -.12, -.1))):
        b = Vector((.42*s, -.22, -1.22))
        tip = b + Vector((dx*s*-1, dy, dz))
        solid.append(strand([b, b.lerp(tip, .4) + Vector((0, .05, 0)), b.lerp(tip, .75) + Vector((0, .03, 0)), tip - Vector((0, .05, 0))], (.05, .038, .03, .014)))
chest = fuse("chest", solid, [], .02, 2, 2400)

# The tail: rags that run out into points
tail = fuse("tail", [cloth([(0, 0, -.5), (0, .02, .1), (.07, -.05, .9), (-.06, .06, 1.9)], ((0, .1), (.2, .38), (.6, .24), (1, .03)),
                           ((0, .1), (.2, .28), (.6, .2), (1, .03)), 6, .24, 9.0, torn=1.3)], [], .018, 2, 1300)

pieces = {"head": head, "chest": chest, "tail": tail}
points = [v.co for o in pieces.values() for v in o.data.vertices]
lo = Vector(min(p[i] for p in points) for i in range(3))
hi = Vector(max(p[i] for p in points) for i in range(3))
size = hi - lo


def blob(me):
    raw = struct.pack("<HH", len(me.vertices), len(me.polygons))
    for v, c in zip(me.vertices, me.color_attributes["Col"].data):
        raw += struct.pack("<3H", *(round((v.co[i] - lo[i])/size[i]*65535) for i in range(3)))
        raw += struct.pack("<3b", *(round(q*127) for q in v.normal)) + struct.pack("<3B", *(round(255*min(x, 1)) for x in c.color[:3]))
    for f in me.polygons:
        raw += struct.pack("<3H", *f.vertices)
    return base64.b64encode(raw).decode()


text = ";".join(f"{k}:{blob(o.data)}" for k, o in pieces.items())
assert len(text) < 190_000, len(text)
with open(DATA, "w") as f:
    f.write("--!strict\n-- The lost soul: packed triangles. Generated by art/soulsword/soul.py, do not edit.\n-- stylua: ignore\nreturn {\n")
    f.write(f"\tlow = Vector3.new({lo.x:.4f}, {lo.y:.4f}, {lo.z:.4f}),\n\tsize = Vector3.new({size.x:.4f}, {size.y:.4f}, {size.z:.4f}),\n\tparts = 1,\n\tdata = \"{text}\",\n}}\n")
print("PACKED", {k: len(o.data.polygons) for k, o in pieces.items()}, len(text))

# The picture: the soul in flight, from ahead and from the side
m = bpy.data.materials.new("soul")
m.use_nodes = True
n, l = m.node_tree.nodes, m.node_tree.links
n.clear()
e, a, w = n.new("ShaderNodeEmission"), n.new("ShaderNodeVertexColor"), n.new("ShaderNodeOutputMaterial")
a.layer_name = "Col"
l.new(a.outputs[0], e.inputs[0])
l.new(e.outputs[0], w.inputs[0])
stand = Matrix.Rotation(math.radians(90), 4, "X")
for turn, x in ((205, -2.3), (110, .9)):
    for o, z in ((head, 0), (chest, .75), (tail, 2.0)):
        c = add(bpy.data.objects.new("copy", o.data))
        c.data.materials.clear()
        c.data.materials.append(m)
        c.matrix_world = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ stand @ Matrix.Translation((0, -.12*(z > 0), z))
for o in pieces.values():
    o.hide_render = True
S.world = bpy.data.worlds.new("w")
S.world.use_nodes = True
S.world.node_tree.nodes["Background"].inputs[0].default_value = (.03, .035, .05, 1)
cam = add(bpy.data.objects.new("cam", bpy.data.cameras.new("cam")))
cam.data.type, cam.data.ortho_scale = "ORTHO", 8
cam.location, cam.rotation_euler = (.3, -12, .6), (math.radians(88), 0, 0)
S.camera = cam
S.render.engine = "CYCLES"
S.cycles.samples, S.cycles.device = 16, "CPU"
S.view_settings.view_transform = "Standard"
S.render.resolution_x, S.render.resolution_y, S.render.filepath = 1500, 750, OUT
bpy.ops.render.render(write_still=True)

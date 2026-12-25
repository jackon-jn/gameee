"""What the sea needs: materials, shapes with a height, tubes, pictures and the bake. build.py and beast.py run it with exec."""
import math, os, random, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.environ.get("SHAPELY", ""))
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import delaunay_2d_cdt
import shapely
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

VIEWS, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
random.seed(7)
RNG = np.random.default_rng(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
PIECE = {}  # name -> its dense objects
LIGHT = {}  # name -> a light copy built by hand, for pieces that bend
GROW = {}  # name -> how much larger the piece is in the game than in its skin
sat = lambda v: np.clip(v, 0, 1)
FOAM, ICE, SEA, DEEP = np.array((.78, .92, .95)), np.array((.2, .62, .74)), np.array((.006, .1, .19)), np.array((.003, .022, .055))


def curve(P, step=.05):
    """A smooth line through P; a point given twice is a corner."""
    out = []
    for i in range(len(P) - 1):
        a, b = np.array(P[i], float), np.array(P[i + 1], float)
        if (a == b).all():
            continue
        p = np.array(P[max(i - 1, 0)], float); q = np.array(P[min(i + 2, len(P) - 1)], float)
        n = max(int(np.linalg.norm(b - a)/step), 1)
        for k in range(n):
            t = k/n
            out.append(tuple(.5*(2*a + (b - p)*t + (2*p - 5*a + 4*b - q)*t*t + (3*a - p - 3*b + q)*t**3)))
    return out + [tuple(P[-1])]


# ---------------------------------------------------------------- materials
def material(name, col=None, edge=None, deep=(.004, .01, .016), metal=0., rough=.4, wear=.02, light=None, strength=1., grain=.1, scale=26.):
    """`col` None: the colour painted on the points. `edge`: the paler colour of worn edges."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; N, L = t.nodes, t.links; b = N["Principled BSDF"]
    def node(kind, **kw):
        n = N.new("ShaderNode" + kind)
        for k, v in kw.items():
            setattr(n, k, v)
        return n
    def mix(a, c, fac):
        n = node("Mix", data_type="RGBA")
        for i, v in ((0, fac), (6, a), (7, c)):
            if hasattr(v, "links"):
                L.new(v, n.inputs[i])
            else:
                n.inputs[i].default_value = (*v, 1) if isinstance(v, tuple) else v
        return n.outputs[2]
    def span(v, a, c, d=0., e=1.):
        n = node("MapRange"); L.new(v, n.inputs[0])
        for i, q in enumerate((a, c, d, e)):
            n.inputs[i + 1].default_value = q
        return n.outputs[0]
    def noise(s, detail=4):
        n = node("TexNoise"); n.inputs["Scale"].default_value = s; n.inputs["Detail"].default_value = detail
        L.new(node("TexCoord").outputs["Object"], n.inputs["Vector"]); return n.outputs[0]
    fine, cloud = noise(scale, 5), noise(2.2, 4)
    c = node("Attribute", attribute_name="paint").outputs["Color"] if col is None else mix(tuple(q*.72 for q in col), tuple(min(q*1.3, 1) for q in col), span(cloud, .3, .7))
    ao = node("AmbientOcclusion", samples=8, only_local=True); ao.inputs["Distance"].default_value = .13
    c = mix(deep, c, span(ao.outputs["AO"], .25, .85))
    if edge:
        bev = node("Bevel", samples=6); bev.inputs["Radius"].default_value = wear
        geo, dot = node("NewGeometry"), node("VectorMath", operation="DOT_PRODUCT")
        L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
        c = mix(c, edge, span(dot.outputs["Value"], .985, .86))
    L.new(c, b.inputs["Base Color"]); b.inputs["Metallic"].default_value = metal
    L.new(span(fine, .3, .7, rough - .07, rough + .09), b.inputs["Roughness"])
    bump = node("Bump"); bump.inputs["Strength"].default_value = grain; bump.inputs["Distance"].default_value = .02
    L.new(fine, bump.inputs["Height"]); L.new(bump.outputs[0], b.inputs["Normal"])
    if light:
        b.inputs["Emission Color"].default_value = (*light, 1); b.inputs["Emission Strength"].default_value = strength
    m["light"] = 1. if light else 0.
    return m


# ---------------------------------------------------------------- building
def add(piece, verts, faces, mat, sharp=32, paint=None):
    me = bpy.data.meshes.new(piece); me.from_pydata([tuple(v) for v in verts], [], faces); me.materials.append(mat)
    P = np.array(verts, float); col = np.ones((len(P), 4))
    if paint is not None:
        col[:, :3] = paint(P) if callable(paint) else paint
    me.attributes.new("paint", "FLOAT_COLOR", "POINT").data.foreach_set("color", col.ravel()); me.validate()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    ob = bpy.data.objects.new(piece, me); scene.collection.objects.link(ob); PIECE.setdefault(piece, []).append(ob)
    return ob


def slab(piece, part, high, mat, step=.03, paint=None, loops=(.008, .022, .045, .08), sharp=32, rim=None):
    """A flat shape (x, z) with half thickness `high(x, z)` on both faces."""
    for one in getattr(part, "geoms", [part]):
        if not isinstance(one, Polygon) or one.area < 1e-3:
            continue
        pts, edges = [], []
        def ring(r):
            L = LineString(r); n = max(int(L.length/(rim or step)), 8); k = len(pts)
            pts.extend(V((p.x, p.y)) for p in (L.interpolate(i/n, True) for i in range(n))); edges.extend((k + i, k + (i + 1) % n) for i in range(n))
        for off in (0, *loops):
            g = one.buffer(-off, join_style=2) if off else one
            for p in getattr(g, "geoms", [g]):
                if isinstance(p, Polygon) and p.area > 1e-3:
                    for r in (p.exterior, *p.interiors):
                        ring(r.coords)
        x0, z0, x1, z1 = one.bounds
        X, Z = np.meshgrid(np.arange(x0, x1, step), np.arange(z0, z1, step*.87)); X = X + (np.arange(X.shape[0])[:, None] % 2)*step/2
        keep = shapely.contains_xy(one.buffer(-max(loops, default=0) - step*.4), X.ravel(), Z.ravel())
        pts += [V(p) for p in np.column_stack([X.ravel()[keep], Z.ravel()[keep]]) + RNG.uniform(-.15, .15, (keep.sum(), 2))*step]
        Q, _, F, *_ = delaunay_2d_cdt(pts, edges, [], 0, 1e-5)
        Q = np.array([tuple(w) for w in Q]); F = np.array(F); mid = Q[F].mean(1)
        long = np.linalg.norm(Q[F] - Q[np.roll(F, 1, 1)], axis=2).max(1); F = F[shapely.contains_xy(one, mid[:, 0], mid[:, 1]) & (long < 6*(rim or step))]; n = len(Q); h = high(Q[:, 0], Q[:, 1])
        verts = np.vstack([np.column_stack([Q[:, 0], -h, Q[:, 1]]), np.column_stack([Q[:, 0], h, Q[:, 1]])]); count = {}
        for f in F.tolist():
            for a, b in zip(f, (*f[1:], f[0])):
                k = (min(a, b), max(a, b)); count[k] = count.get(k, 0) + 1
        add(piece, verts, F.tolist() + (F[:, ::-1] + n).tolist() + [(a, b, b + n, a + n) for (a, b), c in count.items() if c == 1], mat, sharp, paint)


def tube(piece, line, size, mat, around=10, flat=1., sharp=40, closed=False, paint=None):
    P = [V(p) for p in line]; n = len(P); vs, out = [], None
    for i, p in enumerate(P):
        way = (P[(i + 1) % n if closed else min(i + 1, n - 1)] - P[(i - 1) % n if closed else max(i - 1, 0)]).normalized()
        out = way.orthogonal().normalized() if out is None else (out - way*out.dot(way)).normalized()
        up = way.cross(out); r = size(i/(n - 1)) if callable(size) else size
        vs += [p + out*math.cos(2*math.pi*k/around)*r + up*math.sin(2*math.pi*k/around)*r*flat for k in range(around)]
    m = n if closed else n - 1
    fs = [(i*around + k, i*around + (k + 1) % around, (i + 1) % n*around + (k + 1) % around, (i + 1) % n*around + k) for i in range(m) for k in range(around)]
    return add(piece, vs, fs + ([] if closed else [tuple(range(around)), tuple(range(len(vs) - around, len(vs)))]), mat, sharp, paint)


# ---------------------------------------------------------------- the great wave, as a carver cuts it
CREST = curve([(-3.2, -1.9), (-2.2, -1.25), (-1.3, -.75), (-.85, -.42), (-.45, -.02), (-.12, .4), (.2, .66), (.52, .7), (.8, .5), (.95, .18), (.95, .18)], .03)
HOLLOW = curve([(.95, .18), (.95, .18), (.8, .34), (.6, .4), (.42, .26), (.34, 0), (.42, -.3), (.7, -.55), (1.3, -.72), (2.2, -1.1), (3.2, -1.7)], .03)
WAVE = Polygon([*CREST[:-1], *HOLLOW, (3.2, -6), (-3.2, -6)]).buffer(0)
_crest, _hollow = LineString(CREST), LineString(HOLLOW)


def claws(line, a, b, count, long, wide, mid=(.25, .45), end=(.95, .35)):
    """Foam that breaks into hooked fingers along a part of a line."""
    out = []
    for i in range(count):
        p, q = (np.array(line.interpolate(a + (b - a)*(i + d)/count, True).coords[0]) for d in (0, .3)); way = (q - p)/np.linalg.norm(q - p); off = np.array((-way[1], way[0]))
        L = long*(.75 + .5*((i*7) % 5)/4); c = p + way*L*mid[0] + off*L*mid[1]; tip = p + way*L*end[0] + off*L*end[1]
        out.append(Polygon([tuple(v) for v in (p - way*wide - off*.05, *curve([tuple(p - way*wide), tuple(c - way*wide*.2 + off*wide*.4), tuple(tip)], .02), *curve([tuple(tip), tuple(c + way*wide*.3 - off*wide*.5), tuple(p + way*wide)], .02), p + way*wide - off*.05)]).buffer(0))
    return unary_union(out)


FINGERS = claws(_crest, .68, .97, 6, .3, .085)
SPRAY = unary_union([Point(x, z).buffer(r) for x, z, r in ((.62, 1.12, .05), (.95, 1.02, .035), (1.12, .74, .05), (.28, 1.08, .032), (1.3, .5, .032), (1.36, .92, .028))])
FINGERS = FINGERS.union(SPRAY); _fingers = FINGERS.boundary


def carve(x, z, waves):
    """Height and colour of overlapping waves; `waves`: (x, z, size, side), the last one lies on top."""
    h, col = np.zeros(len(x)), np.tile(DEEP, (len(x), 1))
    for i, (cx, cz, s, side) in enumerate(waves):
        u, v = (x - cx)/s*side, (z - cz)/s; P = shapely.points(u, v)
        body = shapely.contains(WAVE, P); foam = shapely.contains(FINGERS, P) & ~body
        d, e = shapely.distance(P, _crest), shapely.distance(P, _hollow)
        lines = np.cos(2*np.pi*(d - .1)/.13)*sat((d - .1)/.06)*(d < .82)
        c = SEA + (ICE*.55 - SEA)*np.exp(-d/.22)[:, None]; c = c + (DEEP - c)*sat((d - .35)/.9)[:, None]
        c = c + (ICE*.8 - c)*(sat((lines - .72)/.2)*np.exp(-d/.75))[:, None]
        white = np.maximum(sat((.075 - d)/.02), sat((.05 - e)/.02)*(u > .3)*(v > -.1)); c = c + (FOAM - c)*white[:, None]
        h = np.where(body, .035*np.exp(-d/.3) + .012*lines + .02*white, np.where(foam, .02 + .035*sat(shapely.distance(P, _fingers)*s/.03), h)); col[body] = c[body]; col[foam] = FOAM
    return h, col


# ---------------------------------------------------------------- the pictures
def pictures(cams, tilt=0):
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam; cam.data.type = "ORTHO"
    rig = bpy.data.objects.new("rig", None); scene.collection.objects.link(rig); big = next(iter(cams.values()))[2]/8
    for loc, size, power, col in (((-4, -5, 6), 3, 700, (1, .96, .9)), ((5, -3, 1), 2, 240, (.6, .85, 1)), ((2, 5, 5), 3, 900, (.7, .85, 1)), ((-5, 1, -1), 3, 160, (.7, .8, 1))):
        l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = size*big, power*big*big, col
        o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); o.parent = rig; o.location = V(loc)*big
        o.rotation_euler = (V((0, 0, 0)) - o.location).to_track_quat("-Z", "Y").to_euler()
    world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; world.node_tree.nodes["Background"].inputs[0].default_value = (.62, .68, .74, 1); world.node_tree.nodes["Background"].inputs[1].default_value = .8
    r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
    r.threads_mode = "FIXED"; r.threads = THREADS; scene.view_settings.view_transform = "Standard"; r.use_persistent_data = True
    for view in VIEWS.split(","):
        eye, look, size, w, h = cams[view]
        cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
        rig.location = look; rig.rotation_euler.z = math.atan2(eye[0] - look[0], -(eye[1] - look[1]))
        r.resolution_x, r.resolution_y, r.filepath = w, h, os.path.join(OUT, view + ".png"); bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- the game: light copies, one skin baked from the dense shapes
def join(name, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    return obs[0]


def game(file, most, side=4096, bones=None, cage=.03, reach=.09, flat=1.5):
    dense, light = [], []
    for name, obs in PIECE.items():
        for o in obs:
            o.data.transform(Matrix.Rotation(math.pi, 4, "Z") @ o.matrix_world); o.matrix_world = Matrix()
        d = join(name + "_dense", obs); dense.append(d)
        if name in LIGHT:
            o = join(name, LIGHT[name]); o.name = name; o.data.transform(Matrix.Rotation(math.pi, 4, "Z")); light.append(o); me = o.data; me.uv_layers.new(name="UVMap")
            box = np.array([v.co for v in me.vertices])*GROW.get(name, 1)
            print("GAME", name, sum(len(p.vertices) - 2 for p in me.polygons), "middle", ((box.min(0) + box.max(0))/2).round(4), "size", (box.max(0) - box.min(0)).round(3), flush=True); continue
        o = d.copy(); o.data = d.data.copy(); scene.collection.objects.link(o); o.name = name; light.append(o)
        bpy.context.view_layer.objects.active = o
        f = o.modifiers.new("f", "DECIMATE"); f.decimate_type = "DISSOLVE"; f.angle_limit = math.radians(flat); f.delimit = {"SHARP"}
        o.modifiers.new("t", "TRIANGULATE")
        me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = me
        if len(me.polygons) > most[name]:
            m = o.modifiers.new("d", "DECIMATE"); m.ratio = most[name]/len(me.polygons)
            me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = me
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(40)); me.uv_layers.new(name="UVMap")
        box = np.array([v.co for v in me.vertices])*GROW.get(name, 1)
        print("GAME", name, len(me.polygons), "middle", ((box.min(0) + box.max(0))/2).round(4), "size", (box.max(0) - box.min(0)).round(3), flush=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in light:
        o.select_set(True)
    bpy.context.view_layer.objects.active = light[0]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.0015); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.0015, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    px = side if SAMPLES > 24 else side//2
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.render.threads_mode = "FIXED"; scene.render.threads = THREADS
    scene.view_settings.view_transform = "Standard"; scene.render.bake.margin = 8
    skin = bpy.data.materials.new("skin"); skin.use_nodes = True; tex = skin.node_tree.nodes.new("ShaderNodeTexImage"); skin.node_tree.nodes.active = tex
    for o in light:
        o.data.materials.clear(); o.data.materials.append(skin)
        o.hide_render = False
        o.visible_diffuse = o.visible_glossy = o.visible_shadow = o.visible_transmission = False
    mats = [m for m in bpy.data.materials if m is not skin and m.use_nodes]
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("glow", None), ("normal", None)):
        if channel in os.environ.get("SKIP", "").split(","):
            continue
        scene.cycles.samples = min(SAMPLES, 12) if channel == "normal" else SAMPLES
        scene.cycles.max_bounces = 0
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"; tex.image = img
        for m in mats:
            t = m.node_tree; b = t.nodes["Principled BSDF"]
            if channel == "normal":
                plain = t.nodes.new("ShaderNodeBsdfDiffuse")  # only the normal counts: no colours, no bounces, or this takes half an hour
                if b.inputs["Normal"].links:
                    t.links.new(b.inputs["Normal"].links[0].from_socket, plain.inputs["Normal"])
                t.links.new(plain.outputs[0], t.nodes["Material Output"].inputs[0]); continue
            e = t.nodes.new("ShaderNodeEmission"); v = b.inputs[field].default_value if field else m.get("light", 0.)
            if field and b.inputs[field].links:
                t.links.new(b.inputs[field].links[0].from_socket, e.inputs[0])
            else:
                e.inputs[0].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
            t.links.new(e.outputs[0], t.nodes["Material Output"].inputs[0])
        for d, o in zip(dense, light):
            bpy.ops.object.select_all(action="DESELECT"); d.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active = o
            bpy.ops.object.bake(type="NORMAL" if channel == "normal" else "EMIT", use_selected_to_active=True, cage_extrusion=cage, max_ray_distance=reach, use_clear=False)
        img.filepath_raw = os.path.join(OUT, channel + ".png"); img.file_format = "PNG"; img.save(); print("BAKED", channel, flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "game.blend"))
    for o in dense:
        bpy.data.objects.remove(o)
    for o in light:
        o.data.transform(Matrix.Scale(GROW.get(o.name, 1), 4))
    if bones:
        bones({o.name: o for o in light})
    for o in light:
        o.data.materials.clear(); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


def chain(ob, places, axis=2, sides=(0,)):
    """Bones through `ob` at `places` along `axis`, one for each of `sides` along X; every point follows its neighbours. The game knows only their names and moves them itself."""
    rig = bpy.data.objects.new(ob.name + "Rig", bpy.data.armatures.new(ob.name + "Rig")); scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT"); name = lambda i, s: f"{ob.name}{i:02}" + ("" if len(sides) == 1 else "ab"[s])
    for i, p in enumerate(places):
        for s, x in enumerate(sides):
            at = np.zeros(3); at[0], at[axis] = x, p; b = rig.data.edit_bones.new(name(i, s)); b.head = at; b.tail = at + np.array((0, 0, .1))
            if i or s:
                b.parent = rig.data.edit_bones[0]
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = [[ob.vertex_groups.new(name=name(i, s)) for s in range(len(sides))] for i in range(len(places))]; way = 1 if places[-1] > places[0] else -1
    for v in ob.data.vertices:
        k = float(np.interp(v.co[axis]*way, [p*way for p in places], range(len(places)))); i = min(int(k), len(places) - 2); f = k - i
        g = float(sat((v.co.x - sides[0])/(sides[1] - sides[0]))) if len(sides) > 1 else 0.
        for j, w in ((i, 1 - f), (i + 1, f)):
            for s, u in enumerate((1 - g, g)[:len(sides)]):
                if w*u > 1e-4:
                    groups[j][s].add([v.index], w*u, "ADD")
    ob.parent = rig; ob.modifiers.new("Armature", "ARMATURE").object = rig; rig.select_set(True)


def check(cams, views, places={}):
    """The light pieces with their baked skin."""
    global scene, VIEWS
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, "game.blend")); scene = bpy.context.scene
    t = bpy.data.materials["skin"].node_tree; b = t.nodes["Principled BSDF"]
    for n, to in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("normal", "Normal")):
        i = t.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(os.path.join(OUT, n + ".png")); i.image.colorspace_settings.name = "sRGB" if n == "colour" else "Non-Color"; o = i.outputs[0]
        if n == "normal":
            nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(o, nm.inputs["Color"]); o = nm.outputs[0]
        t.links.new(o, b.inputs[to])
    for o in list(scene.objects):
        if o.name.endswith("_dense"):
            bpy.data.objects.remove(o)
        else:
            o.visible_diffuse = o.visible_glossy = o.visible_shadow = True; o.data.transform(Matrix.Rotation(math.pi, 4, "Z")); x, z = places.get(o.name, (0, 0)); o.data.transform(Matrix.Translation((x, 0, z)))
    VIEWS = views; pictures(cams)

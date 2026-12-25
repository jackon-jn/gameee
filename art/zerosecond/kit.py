"""The tools build.py uses: steel that can be baked, flat outlines with thickness, export, bake and preview pictures.
Taken over from art/mothqueen of the Moth Queen pack."""
import math, os, random, sys
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import delaunay_2d_cdt
from shapely.geometry import LineString, Point, Polygon

random.seed(3)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
GLOW = {}  # name of a material -> the socket that says how much of it is light


# ---------------------------------------------------------------- materials
def metal(name, col, edge, deep, rough=.3, metallic=1., grain=3.2):
    """Bright worn edges, darker corners, slightly uneven; nothing depends on the view, so it can be baked."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; N, L = t.nodes, t.links; b = N["Principled BSDF"]
    def node(kind, **kw):
        n = N.new("ShaderNode" + kind)
        for k, v in kw.items():
            setattr(n, k, v)
        return n
    def mix(a, c, fac):
        n = node("Mix", data_type="RGBA"); L.new(fac, n.inputs[0])
        for i, v in ((6, a), (7, c)):
            L.new(v, n.inputs[i]) if hasattr(v, "links") else setattr(n.inputs[i], "default_value", (*v, 1))
        return n.outputs[2]
    def span(v, a, b, c=0, d=1):
        n = node("MapRange"); L.new(v, n.inputs[0])
        for i, q in enumerate((a, b, c, d)):
            n.inputs[i + 1].default_value = q
        return n.outputs[0]
    ao = node("AmbientOcclusion", samples=8); ao.inputs["Distance"].default_value = .1
    cloud = node("TexNoise"); cloud.inputs["Scale"].default_value = grain; cloud.inputs["Detail"].default_value = 5
    fine = node("TexNoise"); fine.inputs["Scale"].default_value = 30; fine.inputs["Detail"].default_value = 4
    where = node("TexCoord")
    for n in (cloud, fine):
        L.new(where.outputs["Object"], n.inputs["Vector"])
    bev = node("Bevel", samples=6); bev.inputs["Radius"].default_value = .012
    geo = node("NewGeometry"); dot = node("VectorMath", operation="DOT_PRODUCT")
    L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
    c = mix(tuple(q*.75 for q in col), tuple(min(q*1.25, 1) for q in col), span(cloud.outputs[0], .35, .65))
    c = mix(deep, c, span(ao.outputs["AO"], .35, .92))
    c = mix(c, edge, span(dot.outputs["Value"], .985, .86))
    L.new(c, b.inputs["Base Color"]); b.inputs["Metallic"].default_value = metallic
    L.new(span(fine.outputs[0], .3, .7, rough - .05, rough + .07), b.inputs["Roughness"])
    bump = node("Bump"); bump.inputs["Strength"].default_value = .05; bump.inputs["Distance"].default_value = .02
    L.new(cloud.outputs[0], bump.inputs["Height"]); L.new(bev.outputs[0], bump.inputs["Normal"]); L.new(bump.outputs[0], b.inputs["Normal"])
    return m


# ---------------------------------------------------------------- building
PIECE = {}  # name of a piece -> its objects


def add(piece, verts, faces, mat, sharp=28, uvs=None, weld=True):
    """`uvs`: a place on the picture for every vertex."""
    me = bpy.data.meshes.new(piece); me.from_pydata([tuple(v) for v in verts], [], faces); me.materials.append(mat)
    if uvs:
        layer = me.uv_layers.new(name="UVMap")
        for l in me.loops:
            layer.data[l.index].uv = uvs[l.vertex_index]
    me.validate()
    bm = bmesh.new(); bm.from_mesh(me)
    if weld:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    ob = bpy.data.objects.new(piece, me); scene.collection.objects.link(ob); PIECE.setdefault(piece, []).append(ob)
    return ob


def rings(g):
    for p in getattr(g, "geoms", [g]):
        if isinstance(p, Polygon) and not p.is_empty:
            yield from (list(p.exterior.coords)[:-1], *(list(i.coords)[:-1] for i in p.interiors))


def flat(part, chip, lines, step):
    """The shape cut into triangles that follow its rim and `lines`."""
    pts, edges = [], []
    def loop(ring, closed=True):
        n = len(pts); pts.extend(V(p[:2]) for p in ring)
        edges.extend((n + i, n + i + 1) for i in range(len(ring) - 1))
        if closed:
            edges.append((len(pts) - 1, n))
    for r in rings(part):
        loop(r)
    inner = part.buffer(-chip, join_style=2)
    for r in rings(inner):
        loop(r)
    for l in lines:
        cut = l.intersection(inner)
        for q in getattr(cut, "geoms", [cut]):
            if isinstance(q, LineString) and q.length > .01:
                loop(list(q.coords), False)
    x0, z0, x1, z1 = part.bounds
    safe = part.buffer(-max(chip*2.5, step*.3))
    pts += [V((x + (j % 2)*step/2, z)) for j, z in enumerate(np.arange(z0, z1, step*.87)) for x in np.arange(x0, x1, step) if safe.contains(Point(x + (j % 2)*step/2, z))]
    W, _, F, *_ = delaunay_2d_cdt(pts, edges, [], 0, 1e-5)
    return W, [f for f in F if part.contains(Point(*(sum((W[i] for i in f), V((0, 0)))/3)))]


def solid(piece, P, high, mat, chip=.01, lines=(), step=.16, uv=None):
    """The flat shape P with thickness: `high(x, z)` is half of it, its rims are chipped by `chip`. `lines`: where the surface bends."""
    for part in getattr(P, "geoms", [P]):
        if not isinstance(part, Polygon) or part.area < 2e-4:
            continue
        W, F = flat(part, chip, lines, step)
        h = [max(high(*w) - chip*(1 - min(part.boundary.distance(Point(*w))/chip, 1)), .002) for w in W]
        n = len(W)
        verts = [(w[0], -q, w[1]) for w, q in zip(W, h)] + [(w[0], q, w[1]) for w, q in zip(W, h)]
        faces = [tuple(f) for f in F] + [tuple(i + n for i in f[::-1]) for f in F]
        count = {}
        for f in F:
            for a, b in zip(f, (*f[1:], f[0])):
                count[frozenset((a, b))] = count.get(frozenset((a, b)), 0) + 1
        faces += [(a, b, b + n, a + n) for a, b in (tuple(k) for k, c in count.items() if c == 1)]
        add(piece, verts, faces, mat, uvs=[uv(*w) for w in W]*2 if uv else None)


def lathe(piece, P, mat, seg=16, squash=1.):
    n = len(P)
    vs = [(r*math.cos(2*math.pi*j/seg), r*squash*math.sin(2*math.pi*j/seg), z) for r, z in P for j in range(seg)]
    fs = [(i*seg + j, i*seg + (j + 1) % seg, (i + 1)*seg + (j + 1) % seg, (i + 1)*seg + j) for i in range(n - 1) for j in range(seg)]
    add(piece, vs, fs + [tuple(range(seg)), tuple(range((n - 1)*seg, n*seg))], mat)


def tube(piece, path, size, mat, around=6):
    P = [V(p) for p in path]; n = len(P); vs = []; out = None
    for i, p in enumerate(P):
        way = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        out = (out - way*out.dot(way)).normalized() if out else way.orthogonal().normalized()
        up = way.cross(out); r = size(i/(n - 1)) if callable(size) else size
        vs += [p + (out*math.cos(2*math.pi*k/around) + up*math.sin(2*math.pi*k/around))*r for k in range(around)]
    fs = [(i*around + k, i*around + (k + 1) % around, (i + 1)*around + (k + 1) % around, (i + 1)*around + k) for i in range(n - 1) for k in range(around)]
    add(piece, vs, fs + [tuple(range(around)), tuple(range((n - 1)*around, n*around))], mat, 60)


def inset(P, k):
    """Loops inside an outline, where its surface bends."""
    return [LineString([*r, r[0]]) for r in rings(P.buffer(-k, join_style=2))]


# ---------------------------------------------------------------- export
def export(path, steel=()):
    """Every piece as one mesh, turned half round because the import turns it back. The pieces in `steel` share one baked skin."""
    done = {}
    for piece, obs in PIECE.items():
        if piece in steel:
            for o in obs:
                m = o.modifiers.new("d", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(5); m.delimit = {"SHARP", "MATERIAL"}
        dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new(); mats = []
        for o in obs:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(Matrix.Rotation(math.pi, 4, "Z") @ o.matrix_world)
            if me.materials[0] not in mats:
                mats.append(me.materials[0])
            me.polygons.foreach_set("material_index", [mats.index(me.materials[0])]*len(me.polygons)); bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        me = bpy.data.meshes.new(piece); bm.to_mesh(me); bm.free()
        for m in mats:
            me.materials.append(m)
        for o in obs:
            bpy.data.objects.remove(o)
        one = bpy.data.objects.new(piece, me); one.name = piece; scene.collection.objects.link(one); done[piece] = one
        box = np.array([v.co for v in me.vertices])
        print("GAME", piece, sum(len(p.vertices) - 2 for p in me.polygons), "size", (box.max(0) - box.min(0)).round(3), "middle", ((box.max(0) + box.min(0))/2).round(3))
    return done


def save(done, path):
    for x in done.values():
        x.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


def bake(obs, folder, px, samples, threads):
    for x in scene.objects:
        x.select_set(x in obs); x.hide_render = x not in obs
    bpy.context.view_layer.objects.active = obs[0]
    for o in obs:
        o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.002); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.002, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    for i, o in enumerate(obs):
        o.location.y = 20*i  # apart, so that no piece darkens another one
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = samples
    scene.render.threads_mode = "FIXED"; scene.render.threads = threads; scene.view_settings.view_transform = "Standard"; scene.render.bake.margin = 8
    mats = {m for o in obs for m in o.data.materials}
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("glow", "glow"), ("normal", None)):
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"; undo = []
        for m in mats:
            t = m.node_tree; b = t.nodes["Principled BSDF"]; tex = t.nodes.new("ShaderNodeTexImage"); tex.image = img; t.nodes.active = tex; undo.append((t, tex))
            if field:
                e = t.nodes.new("ShaderNodeEmission"); v = 0.
                source = GLOW.get(m.name) if field == "glow" else b.inputs[field].links[0].from_socket if b.inputs[field].links else None
                if source:
                    t.links.new(source, e.inputs[0])
                else:
                    v = 0. if field == "glow" else b.inputs[field].default_value; e.inputs[0].default_value = (v, v, v, 1)
                t.links.new(e.outputs[0], t.nodes["Material Output"].inputs[0]); undo.append((t, e))
        bpy.ops.object.bake(type="EMIT" if field else "NORMAL")
        img.filepath_raw = os.path.join(folder, channel + ".png"); img.file_format = "PNG"; img.save(); print("BAKED", channel, flush=True)
        for t, n in undo:
            t.nodes.remove(n)
        for m in mats:
            m.node_tree.links.new(m.node_tree.nodes["Principled BSDF"].outputs[0], m.node_tree.nodes["Material Output"].inputs[0])
    for o in obs:
        o.location.y = 0


def shoot(out, eye, look, size, w, h, samples, threads):
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
    cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
    turn = math.atan2(eye[0], -eye[1])  # the lights go round with the camera
    for loc, wide, power, col in (((-4, -5, 6), 3, 700, (1, .95, .88)), ((5, -2, 2), 2, 260, (.8, .8, 1)), ((2, 5, 5), 3, 700, (.7, .8, 1)), ((-5, 1, -1), 3, 120, (.8, .7, 1))):
        l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = wide, power, col
        o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); x, y, z = loc
        o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z + look[2]); o.rotation_euler = (V(look) - o.location).to_track_quat("-Z", "Y").to_euler()
    world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; t = world.node_tree
    co, sep, ramp, half = (t.nodes.new("ShaderNode" + k) for k in ("TexCoord", "SeparateXYZ", "ValToRGB", "MapRange")); half.inputs[1].default_value = -1
    t.links.new(co.outputs["Generated"], sep.inputs[0]); t.links.new(sep.outputs[2], half.inputs[0]); t.links.new(half.outputs[0], ramp.inputs[0]); t.links.new(ramp.outputs[0], t.nodes["Background"].inputs[0])
    e = ramp.color_ramp.elements; e[0].color, e[1].color = (.05, .06, .04, 1), (.6, .78, 1, 1); e.new(.44).color = (.1, .12, .07, 1); e.new(.52).color = (.8, .82, .8, 1)
    t.nodes["Background"].inputs[1].default_value = .8
    r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = samples; scene.cycles.use_denoising = True
    r.threads_mode = "FIXED"; r.threads = threads; r.film_transparent = False; scene.view_settings.view_transform = "Standard"
    r.resolution_x, r.resolution_y, r.filepath = w, h, out
    bpy.ops.render.render(write_still=True)

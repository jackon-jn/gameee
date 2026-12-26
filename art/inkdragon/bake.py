"""Turns the pieces of build.py or dragon.py into one .glb and one skin (colour, metal, rough, normal, glow). Run by them with exec."""
import bmesh, bpy, math, os
import numpy as np
from mathutils import Matrix


def bake(file, glowing, thin=(), side=4096, bones=None, island=60):
    """`glowing`: materials that give light. `thin`: pieces whose flat faces may be joined. `bones(objects by name)`: adds a rig before the export."""
    done = []
    for name, obs in PIECE.items():
        for o in obs:
            if name in thin:
                m = o.modifiers.new("d", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(2.5); m.delimit = {"SHARP", "MATERIAL"}
        dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new(); mats = []
        for o in obs:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(Matrix.Rotation(math.pi, 4, "Z") @ o.matrix_world)
            if me.materials[0] not in mats:
                mats.append(me.materials[0])
            me.polygons.foreach_set("material_index", [mats.index(me.materials[0])]*len(me.polygons)); bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
        for m in mats:
            me.materials.append(m)
        one = bpy.data.objects.new(name + "_", me); scene.collection.objects.link(one); done.append(one)
        for o in obs:
            bpy.data.objects.remove(o)
        one.name = name
        box = np.array([v.co for v in me.vertices])
        print("GAME", name, sum(len(p.vertices) - 2 for p in me.polygons), "middle", ((box.min(0) + box.max(0))/2).round(4), "size", (box.max(0) - box.min(0)).round(3))
    for o in scene.objects:
        o.select_set(o in done); o.hide_render = o not in done
    bpy.context.view_layer.objects.active = done[0]
    for o in done:
        o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(island), island_margin=.0015); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.0015, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    px = side if SAMPLES > 24 else side//2
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES
    scene.render.threads_mode = "FIXED"; scene.render.threads = THREADS; scene.view_settings.view_transform = "Standard"
    scene.render.bake.margin = 8
    os.makedirs(OUT, exist_ok=True)
    used = {m for o in done for m in o.data.materials}
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("glow", None), ("normal", None)):
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"
        undo = []
        for m in used:
            t = m.node_tree; b = t.nodes["Principled BSDF"]; tex = t.nodes.new("ShaderNodeTexImage"); tex.image = img; t.nodes.active = tex; undo.append((t, tex))
            if channel == "normal":
                continue
            e = t.nodes.new("ShaderNodeEmission"); out = t.nodes["Material Output"]
            if field and b.inputs[field].links:
                t.links.new(b.inputs[field].links[0].from_socket, e.inputs[0])
            else:
                v = b.inputs[field].default_value if field else (1. if m in glowing else 0.)
                e.inputs[0].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
            t.links.new(e.outputs[0], out.inputs[0]); undo.append((t, e))
        bpy.ops.object.bake(type="NORMAL" if channel == "normal" else "EMIT")
        img.filepath_raw = os.path.join(OUT, channel + ".png"); img.file_format = "PNG"; img.save(); print("BAKED", channel, flush=True)
        for t, n in undo:
            t.nodes.remove(n)
        for m in used:
            m.node_tree.links.new(m.node_tree.nodes["Principled BSDF"].outputs[0], m.node_tree.nodes["Material Output"].inputs[0])
    if bones:
        bones({o.name: o for o in done})
    for o in done:
        o.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


def chain(ob, axis, places):
    """A row of bones through `ob` at `places` along `axis`; every point follows its two neighbours."""
    rig = bpy.data.objects.new(ob.name + "Rig", bpy.data.armatures.new(ob.name + "Rig")); scene.collection.objects.link(rig)
    middle = [np.mean([v.co for v in ob.data.vertices if abs(v.co[axis] - p) < .35*abs(places[1] - places[0])] or [(0, 0, 0)], axis=0) for p in places]
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
    for i, p in enumerate(places):
        at = middle[i].copy(); at[axis] = p
        b = rig.data.edit_bones.new(f"{ob.name}{i:02}"); b.head = at; b.tail = at + np.array((0, 0, .1))
        if i:
            b.parent = rig.data.edit_bones[0]
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = [ob.vertex_groups.new(name=f"{ob.name}{i:02}") for i in range(len(places))]
    way = 1 if places[-1] > places[0] else -1
    for v in ob.data.vertices:
        k = float(np.interp(v.co[axis]*way, [p*way for p in places], range(len(places)))); i = min(int(k), len(places) - 2); f = k - i
        groups[i].add([v.index], 1 - f, "REPLACE"); groups[i + 1].add([v.index], f, "ADD")
    ob.parent = rig; ob.modifiers.new("Armature", "ARMATURE").object = rig; rig.select_set(True)

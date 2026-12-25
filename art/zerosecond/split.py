"""Splits the baked sword into Blade and Hilt (each part keeps its place on the shared skin):
Blender -b --factory-startup -P art/zerosecond/split.py -- <in.glb> <out.glb>"""
import bpy, bmesh, sys
import numpy as np

src, out = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete()
bpy.ops.import_scene.gltf(filepath=src, merge_vertices=True)
sword = bpy.data.objects["Sword"]; bpy.context.view_layer.update()
high = {}  # vertex -> its island reaches above the guard
bm = bmesh.new(); bm.from_mesh(sword.data); bm.verts.ensure_lookup_table(); seen = set()
world = sword.matrix_world
for v in bm.verts:
    if v.index in seen:
        continue
    todo, island = [v], []; seen.add(v.index)
    while todo:
        a = todo.pop(); island.append(a.index)
        for e in a.link_edges:
            b = e.other_vert(a)
            if b.index not in seen:
                seen.add(b.index); todo.append(b)
    top = max((world @ bm.verts[i].co).z for i in island); high.update((i, top > 1.05) for i in island)
bm.free()
for name, keep in (("Blade", True), ("Hilt", False)):
    o = sword.copy(); o.data = sword.data.copy(); o.name = name; o.data.name = name; bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if high[v.index] != keep], context="VERTS"); bm.to_mesh(o.data); bm.free()
    if keep:  # just under the limit of 10,000 triangles a piece
        m = o.modifiers.new("few", "DECIMATE"); m.ratio = .97
        o.data = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear()
bpy.data.objects.remove(sword)
for o in bpy.data.objects:
    if o.type == "MESH":
        box = np.array([o.matrix_world @ v.co for v in o.data.vertices])
        print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), "size", (box.max(0) - box.min(0)).round(3), "middle", ((box.max(0) + box.min(0))/2).round(3))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)

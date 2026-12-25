"""The bull's head on its own, cut from the finished game bull (same skin): BULL=<bull.glb> SCRIPT=head.py make.sh game <out folder>.
Writes head.glb (one piece, its middle at the origin, face to -Z) and a quick picture of it from the front, the side and behind."""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 2]
os.makedirs(out, exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
bpy.ops.import_scene.gltf(filepath=os.environ["BULL"])

pieces = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name[:4] in ("Body", "Horn", "Star")]
body = next(p for p in pieces if p.name.startswith("Body"))
names = {g.index: g.name for g in body.vertex_groups}


def share(v, *wanted):
    return sum(g.weight for g in v.groups if names[g.group] in wanted)


seam = [body.matrix_world @ v.co for v in body.data.vertices if 0.3 < share(v, "Head") < 0.7]  # where the head meets the neck
nape = sum(seam, Vector()) / len(seam)
tip = max((p.matrix_world @ v.co for p in pieces if p.name.startswith("Body") for v in p.data.vertices), key=lambda c: c.y)
way = (tip - nape).normalized()
cut = nape - way * 0.8  # a little of the neck stays, it frays out below
print("GAME nape", nape, "tip", tip, "seam", len(seam))

for piece in pieces:
    piece.modifiers.clear()
    world = piece.matrix_world.copy()
    piece.parent = None
    piece.matrix_world = world
    names = {g.index: g.name for g in piece.vertex_groups}
    far = [v.index for v in piece.data.vertices if share(v, "Head", "Neck3", "Neck2") < 0.5]
    mesh = bmesh.new()
    mesh.from_mesh(piece.data)
    mesh.verts.ensure_lookup_table()
    bmesh.ops.delete(mesh, geom=[mesh.verts[i] for i in far], context="VERTS")
    mesh.transform(world)
    if not piece.name.startswith("Horn"):
        geom = mesh.verts[:] + mesh.edges[:] + mesh.faces[:]
        bmesh.ops.bisect_plane(mesh, geom=geom, plane_co=cut, plane_no=-way, clear_outer=True)
    if piece.name.startswith("Body"):  # the neck runs out in points instead of ending in a flat hole
        rim = sorted({v for e in mesh.edges if e.is_boundary and abs((e.verts[0].co - cut).dot(way)) < 1e-3 for v in e.verts}, key=lambda v: v.index)
        for v in rim:
            turn = math.atan2(v.co.x, (v.co - cut).dot(way.cross(Vector((1, 0, 0)))))
            v.co -= way * (0.25 + 0.3 * abs(math.sin(turn * 3.5)))
    mesh.to_mesh(piece.data)
    mesh.free()
    piece.matrix_world.identity()
    piece.vertex_groups.clear()

bpy.ops.object.select_all(action="DESELECT")
for piece in pieces:
    piece.select_set(True)
bpy.context.view_layer.objects.active = pieces[0]
bpy.ops.object.join()
head = bpy.context.view_layer.objects.active
head.name = head.data.name = "Head"
for other in [o for o in bpy.context.scene.objects if o is not head]:
    bpy.data.objects.remove(other)
corners = [v.co.copy() for v in head.data.vertices]
low = Vector([min(c[i] for c in corners) for i in range(3)])
high = Vector([max(c[i] for c in corners) for i in range(3)])
middle = (low + high) / 2
for v in head.data.vertices:
    v.co -= middle
head.data.calc_loop_triangles()
print("GAME head size", high - low, "triangles", len(head.data.loop_triangles), "muzzle", tip - middle, "nape", nape - middle)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "head.glb"), use_selection=False, export_materials="NONE")

# Pictures of the shape
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "MATCAP"
scene.render.resolution_x = scene.render.resolution_y = 420
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
scene.collection.objects.link(camera)
scene.camera = camera
for name, eye in {"front": (0, 14, 1), "side": (14, 1, 1), "behind": (0, -14, 1)}.items():
    camera.location = eye
    camera.rotation_euler = (-Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out, name + ".png")
    bpy.ops.render.render(write_still=True)

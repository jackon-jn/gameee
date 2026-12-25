"""The bull's head on its own, cut from the finished game bull (same skin): BULL=<bull.glb> SCRIPT=head.py make.sh game <out folder>.
Writes head.glb (one piece, its middle at the origin, face to -Z) and a quick picture of it from the front, the side and behind."""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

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


def horns():
    """Both horns as one smooth, closed skin each: the shield is see-through, and the bands of the bull's horns look like
    the open ends of pipes there. The way is that of `H` and `R` in bull.py; the skin is the gold of the old horn's end."""
    def curve(points, n):
        points = [Vector(p) for p in points]
        points = [2 * points[0] - points[1], *points, 2 * points[-1] - points[-2]]
        out = []
        for i in range(n):
            t = i / (n - 1) * (len(points) - 3 - 1e-6)
            f, (a, b, c, d) = t % 1, points[int(t) : int(t) + 4]
            out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f**3))
        return out

    way = curve([(0.3, 4.2, 4.2), (0.85, 4.24, 4.3), (1.36, 4.5, 4.38), (1.72, 4.95, 4.62), (1.82, 5.42, 5.04), (1.7, 5.78, 5.56), (1.4, 5.98, 6.08)], ROWS)
    thick = [(0, 0.27), (0.2, 0.255), (0.5, 0.2), (0.75, 0.125), (0.9, 0.06), (1, 0.006)]

    def radius(q):
        for (a, one), (b, two) in zip(thick, thick[1:]):
            if q <= b:
                return one + (two - one) * (q - a) / (b - a)
        return thick[-1][1]

    rows, up = [], Vector((0, 0, 1))
    for i, at in enumerate(way):
        ahead = (way[min(i + 1, ROWS - 1)] - way[max(i - 1, 0)]).normalized()
        up = (up - ahead * up.dot(ahead)).normalized()
        rows.append((at, ahead.cross(up), up))

    # where the gold end of the old horn (right side) is in the skin
    tris = []
    for piece in pieces:
        if piece.name.startswith("Horn"):
            piece.data.calc_loop_triangles()
            uv, world = piece.data.uv_layers.active.data, piece.matrix_world
            for tri in piece.data.loop_triangles:
                corners = [world @ piece.data.vertices[v].co for v in tri.vertices]
                near = min(range(ROWS), key=lambda i: (rows[i][0] - corners[0]).length)
                if near > 0.65 * ROWS and (rows[near][0] - corners[0]).length < 0.3:
                    tris.append((corners, [uv[k].uv.to_3d() for k in tri.loops]))
    assert len(tris) > 40, "the old horn is not where bull.py puts it"
    tree = BVHTree.FromPolygons([c for corners, _ in tris for c in corners], [(i * 3, i * 3 + 1, i * 3 + 2) for i in range(len(tris))])

    def skin(q, k):
        """The colour runs along the horn only; round it, it goes to and fro inside one strip, so that no seam shows."""
        q = 0.7 + 0.24 * q
        at, side, high = rows[round(q * (ROWS - 1))]
        turn = math.tau * (0.02 + 0.05 * (1 - abs(2 * k / AROUND - 1)))
        point = at + (side * math.cos(turn) + high * math.sin(turn)) * radius(q)
        hit, _, index, _ = tree.find_nearest(point)
        corners, places = tris[index]
        return barycentric_transform(hit, *corners, *places).to_2d()

    verts, faces, places = [], [], []
    for side in (1, -1):
        first = len(verts)
        for i in range(0, ROWS, 2):
            at, out, high = rows[i]
            for k in range(AROUND):
                turn = math.tau * k / AROUND
                spot = at + (out * math.cos(turn) + high * math.sin(turn)) * radius(i / (ROWS - 1))
                verts.append(Vector((side * spot.x, spot.y, spot.z)))
        for i in range((ROWS - 1) // 2):
            for k in range(AROUND):
                ring = [(i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k)][::side]
                faces.append([first + a * AROUND + b % AROUND for a, b in ring])
                places += [skin(a * 2 / (ROWS - 1), b) for a, b in ring]
    mesh = bpy.data.meshes.new("Smooth")
    mesh.from_pydata(verts, [], faces)
    mesh.uv_layers.new(name=body.data.uv_layers.active.name)
    for spot, place in zip(mesh.uv_layers.active.data, places):
        spot.uv = place
    mesh.shade_smooth()
    test = bmesh.new()
    test.from_mesh(mesh)
    volume = test.calc_volume(signed=True)
    if volume < 0:
        mesh.flip_normals()
    test.free()
    new = bpy.data.objects.new("Smooth", mesh)
    bpy.context.scene.collection.objects.link(new)
    return new


ROWS, AROUND = 61, 16
smooth = horns()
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
    if piece.name.startswith("Horn"):  # only the ring in the nose stays
        bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if v.co.z > 3.5 or abs(v.co.x) > 0.3], context="VERTS")
    else:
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
pieces.append(smooth)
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

"""Builds the pieces of the Dawnbreaker from cuts.json (paint.py) and writes one .glb a piece.

blender -b --factory-startup --python-exit-code 1 -P build.py -- [look]   ("look" also renders pictures)
In the .glb the blade points up (+Y) and the hand is at the origin.
"""
import json
import math
import pathlib
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

HERE = pathlib.Path(__file__).parent
sys.path.insert(0, str(HERE))
import outlines as o  # noqa: E402

OUT = HERE.parent / "renders/dawnbreaker"
CUTS = json.loads((OUT / "cuts.json").read_text())
SHAPE = np.load(OUT / "shape.npy").astype(np.float32)
bpy.ops.wm.read_factory_settings(use_empty=True)


def inside(points, loops):
    """Even-odd test of many points against closed lines."""
    p = np.asarray(points, float)
    hit = np.zeros(len(p), bool)
    for loop in loops:
        a = np.asarray(loop, float)
        for (x0, y0), (x1, y1) in zip(a, np.roll(a, -1, 0)):
            if y0 != y1:
                hit ^= ((y0 > p[:, 1]) != (y1 > p[:, 1])) & (p[:, 0] < (x1 - x0) * (p[:, 1] - y0) / (y1 - y0) + x0)
    return hit


def high(points):
    """Half the thickness of the blade at these points."""
    x0, y0, _, _ = CUTS["frames"]["blade"]
    p = (np.asarray(points, float) - (x0, y0)) * 2 - 0.5
    x, y = (np.clip(np.round(p[:, i]).astype(int), 0, SHAPE.shape[1 - i] - 1) for i in (0, 1))
    return SHAPE[y, x]


def solid(bm, uv, sheet, rims, lines, height):
    """Both faces and the wall between them. rims = closed outlines; lines = closed or open lines the mesh must follow."""
    verts, edges = [], []
    for line, closed in [(l, True) for l in rims] + lines:
        k = len(verts)
        verts += [Vector(p) for p in line]
        edges += [(k + i, k + i + 1) for i in range(len(line) - 1)] + ([(k + len(line) - 1, k)] if closed else [])
    vs, _, tris, origin, _, _ = delaunay_2d_cdt(verts, edges, [], 0, 0.02)
    middle = [sum((vs[i] for i in t), Vector((0, 0))) / 3 for t in tris]
    tris = [t for t, keep in zip(tris, inside(middle, rims)) if keep]
    z = height(vs, origin)
    x0, y0, x1, y1 = CUTS["frames"][sheet]

    def point(i, side):
        x, y = o.at(vs[i].x, vs[i].y)
        return bm.verts.new((x, -side * z[i] * o.SCALE, y))

    used = sorted({i for t in tris for i in t})
    front, back = ({i: point(i, side) for i in used} for side in (1, -1))
    count = {}
    for t in tris:
        for a, b in zip(t, t[1:] + t[:1]):
            count[tuple(sorted((a, b)))] = count.get(tuple(sorted((a, b))), 0) + 1
    where = {}
    for i in used:
        where[front[i]] = where[back[i]] = ((vs[i].x - x0) / (x1 - x0), 1 - (vs[i].y - y0) / (y1 - y0))
    faces = []
    for t in tris:
        faces += [[front[i] for i in t], [back[i] for i in reversed(t)]]
        for a, b in zip(t, t[1:] + t[:1]):
            if count[tuple(sorted((a, b)))] == 1:
                faces.append([front[b], front[a], back[a], back[b]])
    for f in faces:
        try:
            face = bm.faces.new(f)
        except ValueError:
            continue
        for loop in face.loops:
            loop[uv].uv = where[loop.vert]


def finish(name, bm, sheet):
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    me.validate()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=0.5)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(skin(sheet))
    lo, hi = np.array([v.co for v in me.vertices]).min(0), np.array([v.co for v in me.vertices]).max(0)
    print("MESH", name, len(me.polygons), "from", lo.round(2), "to", hi.round(2))
    return ob


def skin(sheet):
    if sheet in bpy.data.materials:
        return bpy.data.materials[sheet]
    m = bpy.data.materials.new(sheet)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    main = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    if sheet == "sun":
        main.inputs["Base Color"].default_value = (1, 0.38, 0.24, 1)
        main.inputs["Emission Color"].default_value = (1, 0.3, 0.16, 1)
        main.inputs["Emission Strength"].default_value = 0.55
        return m

    def picture(kind, colour=False):
        n = nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(str(OUT / f"{sheet}-{kind}.png"))
        if not colour:
            n.image.colorspace_settings.name = "Non-Color"
        return n.outputs[0]

    colour = picture("color", True)
    links.new(colour, main.inputs["Base Color"])
    links.new(colour, main.inputs["Emission Color"])
    links.new(picture("glow"), main.inputs["Emission Strength"])
    links.new(picture("metal"), main.inputs["Metallic"])
    links.new(picture("rough"), main.inputs["Roughness"])
    bump = nodes.new("ShaderNodeNormalMap")
    links.new(picture("normal"), bump.inputs["Color"])
    links.new(bump.outputs[0], main.inputs["Normal"])
    return m


def bladePiece(name, rim):
    """One piece of the blade: its own outline, with the lines of the whole blade running through it."""
    dense = []
    for a, b in zip(rim, rim[1:] + rim[:1]):
        n = max(1, round(Vector((b[0] - a[0], b[1] - a[1])).length / 7))
        dense += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
    lines = []
    edge = np.array(dense)
    for way in CUTS["ways"]:
        keep = inside(way, [rim]) & (np.array([np.hypot(*(edge - p).T).min() for p in way]) > 1.5)
        run = []
        for p, k in zip(way + way[:1], [*keep, keep[0]]):
            if k:
                run.append(p)
            elif run:
                lines.append((run, False))
                run = []
        if run:
            lines.append((run, False))
    bm = bmesh.new()
    solid(bm, bm.loops.layers.uv.new(), "blade", [dense], lines, lambda vs, _: high([(v.x, v.y) for v in vs]))
    return finish(name, bm, "blade")


def layered(name, sheet, parts):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    for part in parts:
        low = part[0]["high"]
        rims = [p["line"] for p in part if p["high"] == low]
        rest = [p for p in part if p["high"] != low]
        heights = [low] * sum(map(len, rims)) + [p["high"] for p in rest for _ in p["line"]]
        solid(bm, uv, sheet, rims, [(p["line"], True) for p in rest], lambda _, origin, h=heights: [h[i[0]] if i else low for i in origin])
    return finish(name, bm, sheet)


def gem():
    """The light in the ring: an uneven cut stone."""
    c = np.mean(o.SUN, 0)
    line = lambda k, turn: [tuple(c + (np.array(p) - c) * k + (turn * (p[1] - c[1]) * 0.1, 0)) for p in o.SUN]
    return layered("Sun", "hilt", [[{"line": line(1, 0), "high": 2}, {"line": line(0.62, 1), "high": 15}, {"line": line(0.3, 2), "high": 21}]])


pieces = [layered("Hilt", "hilt", CUTS["hilt"]), gem()]
pieces[1].data.materials[0] = skin("sun")
pieces += [bladePiece("Stub" if i == 0 else f"Shard{i}", p["outer"]) for i, p in enumerate(CUTS["pieces"])]


def slash(count=9, arc=2.9, wide=0.4):
    """A cut of light in panes: a crescent of radius 1 around the origin, seen from the front, widest at two thirds."""
    turn = lambda t: arc * (0.5 - t)
    width = lambda t: wide * max(0.0, math.sin(math.pi * t**1.7)) ** 0.75
    bounds = [0, *[(i + 0.32 * (-1) ** i) / count for i in range(1, count)], 1]
    out = []
    for i, (a, b) in enumerate(zip(bounds, bounds[1:])):
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new()
        rows = []
        for r in range(5):  # across: front edge to hem
            v = r / 4
            lean = lambda t: 0 if t in (0, 1) else 0.022 * math.sin(v * 7 + t * 40) - 0.03 * v
            row = []
            for c in range(7):
                t = (a + lean(a)) + ((b + lean(b)) - (a + lean(a))) * c / 6
                far = 1 - width(t) * v
                x, z = math.sin(turn(t)) * far, math.cos(turn(t)) * far
                y = 0.012 * math.sin(math.pi * min(1, v + 0.02)) * min(1, width(t) * 6)
                row.append([bm.verts.new((x, side * y, z)) for side in (-1, 1)] + [(t, 1 - v)])
            rows.append(row)
        for r in range(4):
            for c in range(6):
                q = [rows[r][c], rows[r][c + 1], rows[r + 1][c + 1], rows[r + 1][c]]
                for side in (0, 1):
                    f = bm.faces.new([p[side] for p in (q if side else q[::-1])])
                    for loop, p in zip(f.loops, q if side else q[::-1]):
                        loop[uv].uv = p[2]
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        out.append(finish(f"Pane{i + 1}", bm, "sun"))
    return out


panes = slash()
for name, group in (("weapon", pieces), ("slash", panes)):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in group:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB", export_yup=True, use_selection=True, export_materials="NONE")

if "look" in sys.argv:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device, scene.cycles.samples, scene.cycles.use_denoising = "CPU", 10, True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("w")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.68, 0.78, 1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    sun = bpy.data.objects.new("l", bpy.data.lights.new("l", "SUN"))
    sun.data.energy, sun.data.angle = 2.6, 0.1
    sun.rotation_euler = (0.75, -0.5, 0)
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    scene.collection.objects.link(cam)
    scene.camera, cam.data.type = cam, "ORTHO"

    def shot(name, eye, look, wide, w, h):
        eye, look = Vector(eye), Vector(look)
        cam.matrix_world = Matrix.Translation(look + eye.normalized() * 20) @ eye.to_track_quat("Z", "Y").to_matrix().to_4x4()
        cam.data.ortho_scale = wide
        scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.image_settings.file_format = "JPEG"
        scene.render.filepath = str(OUT / f"view-{name}.jpg")
        bpy.ops.render.render(write_still=True)

    m = bpy.data.materials.new("cut")
    m.use_nodes = True
    tex, main = m.node_tree.nodes.new("ShaderNodeTexImage"), m.node_tree.nodes["Principled BSDF"]
    tex.image = bpy.data.images.load(str(OUT / "slash-color.png"))
    m.node_tree.links.new(tex.outputs[0], main.inputs["Emission Color"])
    m.node_tree.links.new(tex.outputs[1], main.inputs["Alpha"])
    main.inputs["Base Color"].default_value = (0, 0, 0, 1)
    main.inputs["Emission Strength"].default_value = 1
    for i, ob in enumerate(panes):
        ob.data.materials[0] = m
        ob.location = (30, 0, 0)
    shot("slash", (0, -1, 0), (30, 0, 0.35), 2.2, 700, 420)
    shot("whole", (0, -1, 0), (0, 0, 2.2), 8, 420, 1100)
    c = Vector((0.1, 0, 4))
    for i, ob in enumerate(pieces[3:]):
        m = sum((v.co for v in ob.data.vertices), Vector()) / len(ob.data.vertices)
        ob.matrix_world = Matrix.Translation(m + Vector(((m.x - 0.1) * 0.55, 0.12 * (-1) ** i, (m.z - 3.7) * 0.35))) @ Matrix.Rotation(0.3 * (-1) ** i, 4, "Y") @ Matrix.Rotation(0.4 * (-1) ** (i // 2), 4, "Z") @ Matrix.Translation(-m)
    shot("broken", (0, -1, 0), (0, 0, 2.5), 8.6, 420, 1100)
    shot("three", (0.75, -0.7, 0.15), (0, 0, 2.5), 8.6, 420, 1100)
    shot("hilt", (-0.35, -1, 0.25), (0, 0, 1.0), 3.0, 700, 1100)

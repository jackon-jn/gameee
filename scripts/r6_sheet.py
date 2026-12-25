"""Shows converted R6 clips before they go into the game: a strip of frames per clip, with the sword and its sweep.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python-exit-code 1 \
        -P scripts/r6_sheet.py -- <clips.luau> <out folder> <front|back|side> <frames> [clip or clip:from:to ...]

STAFF=1 in the environment draws a staff in place of the sword.
Reads the output of scripts/retarget.py. Each face of the body has its own colour, so a twist shows. The pale sheet is
where the blade was in the last 0.12 s.
"""
import math, os, re, sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

path, out, view, count, *wanted = sys.argv[sys.argv.index("--") + 1:]
COLS, SIZE = 8, 230
text = open(path).read()
clips = {}
for name, length, body in re.findall(r"^\t(\w+) = \{\n\t\tlength = ([\d.]+),(.*?)^\t\},", text, re.S | re.M):
    tracks = {}
    for joint, rows in re.findall(r"^\t\t\t(\w+) = \{\n(.*?)^\t\t\t\},", body, re.S | re.M):
        tracks[joint] = np.array([float(x) for x in re.findall(r"-?[\d.]+(?:e-?\d+)?", rows)]).reshape(-1, 7)
    clips[name] = (float(length), tracks)


def turn(v):
    a = Vector(v)
    return Quaternion(a.normalized(), a.length) if a.length > 1e-9 else Quaternion()


def pose(track, t):
    i = int(np.clip(np.searchsorted(track[:, 0], t, "right") - 1, 0, max(len(track) - 2, 0)))
    a, b = track[i], track[min(i + 1, len(track) - 1)]
    f = 0 if b[0] <= a[0] else min(max((t - a[0]) / (b[0] - a[0]), 0), 1)
    m = turn(a[4:7]).slerp(turn(b[4:7]), f).to_matrix().to_4x4()
    m.translation = Vector(a[1:4] + (b[1:4] - a[1:4]) * f)
    return m


def frames(tracks, t):
    get = lambda j: pose(tracks[j], t) if j in tracks else Matrix()
    torso = get("Root")
    made = {"torso": torso, "head": torso @ Matrix.Translation((0, 1, 0)) @ get("Neck") @ Matrix.Translation((0, 0.5, 0))}
    for joint, pivot, middle in (("LeftHip", (-1, -1, 0), (0.5, -1, 0)), ("RightHip", (1, -1, 0), (-0.5, -1, 0)),
                                 ("LeftShoulder", (-1, 0.5, 0), (-0.5, -0.5, 0)), ("RightShoulder", (1, 0.5, 0), (0.5, -0.5, 0))):
        made[joint] = torso @ Matrix.Translation(pivot) @ get(joint) @ Matrix.Translation(middle)
    made["sword"] = made["RightShoulder"] @ Matrix.Translation((0, -1, 0)) @ get("Grip")
    return made


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
TURN = Matrix.Rotation(math.pi / 2, 4, "X")  # Roblox Y up to Blender Z up


def colour(rgb):
    m = bpy.data.materials.new("c")
    m.diffuse_color = (*rgb, 1)
    return m


def box(size, tint):
    bpy.ops.mesh.primitive_cube_add(size=1)
    ob = bpy.context.object
    ob.data.transform(Matrix.Diagonal((*size, 1)))
    shades = {(0, 0, -1): 1.0, (0, 0, 1): 0.35, (0, 1, 0): 0.8, (0, -1, 0): 0.25, (1, 0, 0): 0.6, (-1, 0, 0): 0.5}
    for k, face in enumerate(ob.data.polygons):
        n = tuple(round(x) for x in face.normal)
        ob.data.materials.append(colour([c * shades[n] for c in tint]))
        face.material_index = k
    return ob


parts = {"torso": box((2, 2, 1), (0.3, 0.5, 1)), "head": box((1.2, 1.2, 1.2), (1, 0.8, 0.5)),
         "LeftHip": box((1, 2, 1), (0.3, 0.8, 0.4)), "RightHip": box((1, 2, 1), (0.8, 0.8, 0.3)),
         "LeftShoulder": box((1, 2, 1), (0.8, 0.5, 0.9)), "RightShoulder": box((1, 2, 1), (1, 0.4, 0.3))}
blade = box((0.5, 4.4, 0.12), (0.9, 1, 1))
blade.data.transform(Matrix.Translation((0, 2.6, 0)))
if os.environ.get("STAFF"):
    for size, at in (((0.3, 6.4, 0.3), -1.2), ((2, 0.3, 0.3), 2.5)):  # shaft and crossbar
        bar = box(size, (1, 0.7, 0.2))
        bar.data.transform(Matrix.Translation((0, at + (1.42 if at < 0 else 0), 0)))
        bar.select_set(True)
        blade.select_set(True)
        bpy.context.view_layer.objects.active = blade
        bpy.ops.object.join()
        blade = bpy.context.object
    SWEEP = (3.2, 5.4)
else:
    SWEEP = (2.4, 4.8)
bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -3))
bpy.context.object.data.materials.append(colour((0.16, 0.2, 0.16)))
glow = colour((0.35, 1, 0.9))

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
eye = {"front": (6, 3, -15), "back": (4, 5, 15), "side": (16, 2, 0)}[view]
cam.location = TURN @ Vector(eye)
cam.rotation_euler = (TURN @ Vector((0, 0.3, -0.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 42
scene.camera = cam
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.light = "FLAT"
scene.render.resolution_x = scene.render.resolution_y = SIZE
os.makedirs(out, exist_ok=True)
for want in wanted or list(clips):
    name, *span = want.split(":")
    length, tracks = clips[name]
    a, b = (float(x) for x in span) if span else (0, length)
    n = int(count)
    sheet = np.zeros((math.ceil(n / COLS) * SIZE, COLS * SIZE, 4), np.float32)
    times = np.linspace(a, b, n)
    for k, t in enumerate(times):
        for part, m in frames(tracks, t).items():
            (blade if part == "sword" else parts[part]).matrix_world = TURN @ m
        past = [frames(tracks, max(t - 0.12 * i / 12, 0))["sword"] for i in range(13)]
        mesh = bpy.data.meshes.new("sweep")
        mesh.from_pydata([TURN @ m @ Vector((0, y, 0)) for m in past for y in SWEEP], [],
                         [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(12)])
        mesh.materials.append(glow)
        sweep = bpy.data.objects.new("sweep", mesh)
        scene.collection.objects.link(sweep)
        scene.render.filepath = os.path.join(out, "_f.png")
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(sweep)
        image = bpy.data.images.load(scene.render.filepath)
        row, col = k // COLS, k % COLS
        px = np.array(image.pixels[:], np.float32).reshape(SIZE, SIZE, 4)
        top = sheet.shape[0] - (row + 1) * SIZE
        sheet[top:top + SIZE, col * SIZE:(col + 1) * SIZE] = px
        bpy.data.images.remove(image)
    made = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0])
    made.pixels = sheet.ravel()
    made.filepath_raw = os.path.join(out, f"{name}_{view}.png")
    made.file_format = "PNG"
    made.save()
    print("SHEET", made.filepath_raw, " ".join(f"{t:.2f}" for t in times))
os.remove(os.path.join(out, "_f.png"))

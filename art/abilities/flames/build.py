"""Builds the moving flame shapes of the abilities: solid flames, drawn as a few frames each like in hand-drawn animation.

    Blender -b -P art/abilities/flames/build.py -- <picture folder> [name ...]

Writes src/client/AbilityFx/Flames/<name>.luau: every frame as packed triangles with vertex colours, about 1 stud in radius.
A flame is a smooth union of balls strung along curling paths. Roblox axes; `flame` streams along +Z (behind it).
"""
import base64
import math
import os
import struct
import sys

import bpy
import numpy as np
import openvdb
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1 :]
OUT, WANT = ARGS[0], ARGS[1:]
DATA = os.path.join(HERE, "..", "..", "..", "src", "client", "AbilityFx", "Flames")
FRAMES = 6
STEP = 0.045
TURN = math.pi * 2
WHITE, YELLOW, ORANGE, RED, DEEP = (255, 226, 150), (255, 176, 44), (255, 104, 16), (228, 46, 10), (120, 16, 10)


def strand(path, widths, blend=0.12, count=26):
    """balls along a path (function of 0..1) with a width per share"""
    t = np.linspace(0, 1, count)
    return [(np.array(path(u), float), max(float(np.interp(u, np.linspace(0, 1, len(widths)), widths)), 0.012), blend, u) for u in t]


def field(balls, p):
    """smooth distance to the union, and how far along its strand the nearest part is"""
    best = np.full(p.shape[:-1], 9.0)
    along = np.zeros(p.shape[:-1])
    for at, r, k, u in balls:
        d = np.linalg.norm(p - at, axis=-1) - r
        h = np.clip(0.5 + 0.5 * (best - d) / k, 0, 1)
        best = best * (1 - h) + d * h - k * h * (1 - h)
        along = along * (1 - h) + u * h
    return best, along


def mesh(balls, faces):
    at = np.array([b[0] for b in balls])
    r = max(b[1] for b in balls) + 0.25
    lo, hi = at.min(0) - r, at.max(0) + r
    n = np.ceil((hi - lo) / STEP).astype(int)
    grid = np.stack(np.meshgrid(*(lo[i] + np.arange(n[i]) * STEP for i in range(3)), indexing="ij"), -1)
    vdb = openvdb.FloatGrid(9.0)
    vdb.copyFromArray(field(balls, grid)[0].astype(np.float32))
    v, quads = vdb.convertToQuads(0.0)
    v = v * STEP + lo
    me = bpy.data.meshes.new("skin")
    me.from_pydata([tuple(q) for q in v], [], [tuple(int(i) for i in q) for q in quads])
    me.validate()
    ob = bpy.data.objects.new("skin", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.modifiers.new("t", "TRIANGULATE")
    ob.modifiers.new("d", "DECIMATE").ratio = min(1, faces / (len(quads) * 2))
    done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    done.calc_loop_triangles()
    v = np.array([tuple(q.co) for q in done.vertices])
    f = np.array([tuple(t.vertices) for t in done.loop_triangles])
    bpy.data.objects.remove(ob)
    e = 0.01
    g = np.stack([field(balls, v + d)[0] - field(balls, v - d)[0] for d in np.eye(3) * e], -1)
    g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    a, b, c = (v[f[:, i]] for i in range(3))
    flip = (np.cross(b - a, c - a) * (g[f[:, 0]] + g[f[:, 1]] + g[f[:, 2]])).sum(1) < 0
    f[flip] = f[flip][:, ::-1]
    return v, f, g, field(balls, v)[1]


def ramp(t, colors):
    """hard-edged bands with a short blend: the look of a painted flame"""
    t = np.clip(t, 0, 1) * (len(colors) - 1)
    low = np.minimum(t.astype(int), len(colors) - 2)
    share = np.clip((t - low - 0.35) / 0.3, 0, 1)[:, None]
    c = np.array(colors, float)
    return c[low] * (1 - share) + c[low + 1] * share


# The shapes ------------------------------------------------------------------------------------------------------------


def flame(k):
    """a ball of fire whose tongues lick round it and stream away behind (+Z); loops"""
    turn = k / FRAMES * TURN
    balls = [(np.zeros(3), 0.52, 0.1, 0.0)]
    rng = np.random.default_rng(4)
    for i in range(15):
        round_, phase = i * 2.39996, rng.uniform(0, TURN)
        start = 0.3 + 0.75 * (i / 14)  # where on the ball it leaves: near the front to near the back
        reach = rng.uniform(0.9, 1.7) * (1 + 0.3 * math.sin(turn + phase))
        curl = rng.choice([-1, 1]) * rng.uniform(0.6, 1.2)

        def path(u, a=round_, s=start * math.pi / 2 * 1.5, r=reach, c=curl, p=phase):
            twist = a + c * u + 0.16 * math.sin(turn + p - u * 4) * u
            out = 0.5 * math.sin(s) + 0.42 * math.sin(u * math.pi * 0.8) + 0.12 * u * u
            return (math.cos(twist) * out, math.sin(twist) * out, -0.5 * math.cos(s) + u * r * 1.2)

        balls += strand(path, [0.13, 0.18, 0.16, 0.11, 0.06, 0.012], 0.05)
    v, f, n, along = mesh(balls, 1700)
    return v, f, n, ramp(0.05 + along, [WHITE, YELLOW, ORANGE, ORANGE, RED])


def burst(k):
    """a blast: tongues thrown out and up from the ground that curl over, thin and part; plays once"""
    t = (k + 0.6) / FRAMES
    size, thin = 1 - (1 - t) ** 2.4, max(1 - max(t - 0.45, 0) * 1.6, 0.1)
    rng = np.random.default_rng(9)
    balls = []
    if t < 0.6:
        balls.append((np.array([0, 0.12, 0]), 0.42 * size * (1 - t), 0.2, 0.0))
    for i in range(18):
        ring = i % 3
        a = i * 2.39996 + rng.uniform(-0.2, 0.2)
        steep = (0.55, 0.95, 1.3)[ring] + rng.uniform(-0.1, 0.1)
        reach = rng.uniform(0.8, 1.1) * size * (0.95, 1.2, 1.5)[ring]
        curl = rng.uniform(0.7, 1.3)
        tail = 0.75 * max(t - 0.4, 0)  # the root lets go of the middle

        def path(u, a=a, st=steep, r=reach, c=curl):
            s = tail + (1 - tail) * u
            out, up = math.cos(st) * r * s, math.sin(st) * r * s
            hook = 0.34 * s ** 3 * r
            way = a + c * s * s
            return (math.cos(way) * (out + hook), up - hook * 0.55 + 0.04, math.sin(way) * (out + hook))

        wide = 0.13 * thin * (0.6 + 0.4 * size)
        balls += strand(path, [wide * 0.8, wide * 1.3, wide * 1.35, wide * 1, wide * 0.5, 0.012], 0.05, 26)
    v, f, n, along = mesh(balls, 1700)
    return v, f, n, ramp(along * 0.8 + max(t - 0.3, 0) * 0.4, [WHITE, YELLOW, YELLOW, ORANGE, ORANGE, RED])


def swirl(k):
    """streams of energy that wind in to the middle; loops with a third of a turn"""
    turn = k / FRAMES * TURN / 3
    balls = []
    for i in range(6):
        lift = (0.42, -0.3, 0.1)[i % 3]

        def path(u, a=i * TURN / 6 + turn, y=lift):
            far = 0.2 + 0.8 * (1 - u) ** 0.8
            way = a + 2.3 * u
            return (math.cos(way) * far, y * (1 - u) ** 0.7 + 0.05 * math.sin(way * 2), math.sin(way) * far)

        balls += strand(path, [0.02, 0.04, 0.06, 0.07, 0.065, 0.045], 0.03, 44)
    v, f, n, along = mesh(balls, 1000)
    return v, f, n, ramp(along, [RED, ORANGE, YELLOW, WHITE])


SHAPES = {"flame": flame, "burst": burst, "swirl": swirl}


# Writing -----------------------------------------------------------------------------------------------------------------


def pack(v, f, n, c, lo, size):
    out = struct.pack("<HH", len(v), len(f))
    q = np.clip((v - lo) / size, 0, 1)
    for i in range(len(v)):
        out += struct.pack("<3H", *(round(x * 65535) for x in q[i])) + struct.pack("<3b", *(round(x * 127) for x in n[i]))
        out += struct.pack("<3B", *(int(max(0, min(255, x))) for x in c[i]))
    return out + b"".join(struct.pack("<3H", *(int(x) for x in t)) for t in f)


def picture(name, frames):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    for k, (v, f, n, c) in enumerate(frames):
        me = bpy.data.meshes.new(name)
        x, z = (k % 3 - 1) * 3.4, (0.5 - k // 3) * 3
        me.from_pydata([(p[0] + x, -p[2], p[1] + z) for p in v], [], [tuple(int(i) for i in t) for t in f])
        at = me.color_attributes.new("c", "BYTE_COLOR", "POINT")
        for i, q in enumerate(c):
            at.data[i].color_srgb = (*[min(max(x / 255, 0), 1) for x in q], 1)
        me.shade_smooth()
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        col = m.node_tree.nodes.new("ShaderNodeVertexColor")
        col.layer_name = "c"
        glow = m.node_tree.nodes.new("ShaderNodeEmission")
        m.node_tree.links.new(col.outputs[0], glow.inputs[0])
        m.node_tree.links.new(glow.outputs[0], m.node_tree.nodes["Material Output"].inputs[0])
        me.materials.append(m)
        s.collection.objects.link(bpy.data.objects.new(name, me))
    s.world = bpy.data.worlds.new("w")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.3, 0.42, 0.6, 1)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    s.camera, cam.data.type, cam.data.ortho_scale = cam, "ORTHO", 10.4
    way = Vector((0.55, -0.6, 0.45)).normalized()
    cam.location = way * 30
    cam.rotation_euler = way.to_track_quat("Z", "Y").to_euler()
    s.render.engine = "BLENDER_EEVEE"
    s.render.resolution_x, s.render.resolution_y = 1200, 900
    s.view_settings.view_transform = "Standard"
    s.render.filepath = os.path.join(OUT, f"flames_{name}.png")
    bpy.ops.render.render(write_still=True)


def build(name):
    frames = [SHAPES[name](k) for k in range(FRAMES)]
    every = np.concatenate([f[0] for f in frames])
    lo, size = every.min(0) - 0.01, np.ptp(every, axis=0) + 0.02
    print(name, "size", size.round(2), "points", [len(f[0]) for f in frames])
    lines = ["--!strict", "-- Generated by art/abilities/flames/build.py; never edit by hand.", "return {"]
    lines.append(f"\tlow = Vector3.new({', '.join(f'{x:.4f}' for x in lo)}),")
    lines.append(f"\tsize = Vector3.new({', '.join(f'{x:.4f}' for x in size)}),")
    lines.append("\tframes = {")
    lines += [f'\t\t"{base64.b64encode(pack(*f, lo, size)).decode()}",' for f in frames]
    text = "\n".join(lines + ["\t},", "}"]) + "\n"
    assert len(text) < 199_000, "a script holds 200,000 characters"
    os.makedirs(DATA, exist_ok=True)
    open(os.path.join(DATA, name + ".luau"), "w").write(text)
    picture(name, frames)


if __name__ == "__main__":
    for each in WANT or SHAPES:
        build(each)

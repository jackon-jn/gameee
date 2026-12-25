"""Builds the rigged creatures of the abilities.

    Blender -b -P art/abilities/creatures/build.py -- <picture folder> [name ...]

Writes src/client/AbilityFx/Creatures/<name>.luau (bones) and <name>_body, <name>_glow (packed triangles with bone weights).
Unit = stud, floor at y = 0, facing -Z, +X right (Roblox axes). Bodies are smooth unions of rounded cones,
each owned by one bone; a point takes its weights from the bones whose cones are nearest.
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
sys.path.insert(0, HERE)
ARGS = sys.argv[sys.argv.index("--") + 1 :]
OUT, WANT = ARGS[0], ARGS[1:]
DATA = os.path.join(HERE, "..", "..", "..", "src", "client", "AbilityFx", "Creatures")
SOFT = 0.17  # studs over which a joint bends


class Creature:
    """bones: name -> (parent, joint). cones: the body. extra: (points, faces, normals, colours, kind, weights)."""

    def __init__(self):
        self.bones, self.cones, self.extra = {}, [], []

    def bone(self, name, parent, at):
        self.bones[name] = (parent, np.array(at, float))

    def cone(self, bone, a, b, ra, rb, blend=0.12, wide=1.0, group="body"):
        """a rounded cone from a to b; wide < 1 makes it slim from side to side"""
        self.cones.append((bone, np.array(a, float), np.array(b, float), ra, rb, blend, wide, group))


def cone_distance(p, a, b, ra, rb, wide):
    squash = np.array([1 / wide, 1, 1])
    centre = np.array([(a[0] + b[0]) / 2, 0, 0])
    p, a, b = (p - centre) * squash, (a - centre) * squash, (b - centre) * squash
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
    return (np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)) * min(wide, 1)


def field(creature, p):
    total = None
    for _, a, b, ra, rb, k, wide, _ in creature.cones:
        d = cone_distance(p, a, b, ra, rb, wide)
        if total is None:
            total = d
        else:
            h = np.clip(0.5 + 0.5 * (total - d) / k, 0, 1)
            total = total * (1 - h) + d * h - k * h * (1 - h)
    return total


def gradient(creature, p):
    e = 0.02
    g = np.stack([field(creature, p + d) - field(creature, p - d) for d in np.eye(3) * e], -1)
    return g / np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)


def weigh(creature, p):
    names = list(creature.bones)
    d = np.full((len(p), len(names)), 9.0)
    for bone, a, b, ra, rb, _, wide, _ in creature.cones:
        i = names.index(bone)
        d[:, i] = np.minimum(d[:, i], cone_distance(p, a, b, ra, rb, wide))
    near = d.argmin(1)
    kin = np.eye(len(names), dtype=bool)
    for i, n in enumerate(names):
        parent = creature.bones[n][0]
        if parent:
            j = names.index(parent)
            kin[i, j] = kin[j, i] = True
    w = np.exp(-(d - d.min(1, keepdims=True)) / SOFT) * kin[near]
    order = np.argsort(-w, 1)[:, :4]
    top = np.take_along_axis(w, order, 1)
    top[top < 0.02] = 0
    return order, top / top.sum(1, keepdims=True)


def skin(creature, step, faces, mirror=True):
    """the body as one closed mesh of about `faces` triangles"""
    pts = np.concatenate([np.stack([c[1], c[2]]) for c in creature.cones])
    r = max(max(c[3], c[4]) for c in creature.cones) + 0.3
    lo, hi = pts.min(0) - r, pts.max(0) + r
    n = np.ceil((hi - lo) / step).astype(int)
    grid = np.stack(np.meshgrid(*(lo[i] + np.arange(n[i]) * step for i in range(3)), indexing="ij"), -1)
    values = field(creature, grid)
    vdb = openvdb.FloatGrid(9.0)
    vdb.copyFromArray(values.astype(np.float32))
    v, quads = vdb.convertToQuads(0.0)
    v = v * step + lo
    me = bpy.data.meshes.new("skin")
    me.from_pydata([tuple(q) for q in v], [], [tuple(int(i) for i in q) for q in quads])
    me.validate()
    ob = bpy.data.objects.new("skin", me)
    bpy.context.scene.collection.objects.link(ob)
    tri = ob.modifiers.new("t", "TRIANGULATE")
    dec = ob.modifiers.new("d", "DECIMATE")
    dec.ratio = min(1, faces / (len(quads) * 2))
    dec.use_symmetry, dec.symmetry_axis = mirror, "X"
    done = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    done.calc_loop_triangles()
    v = np.array([tuple(q.co) for q in done.vertices])
    f = np.array([tuple(t.vertices) for t in done.loop_triangles])
    bpy.data.objects.remove(ob)
    v -= gradient(creature, v) * field(creature, v)[:, None]  # back onto the true surface
    g = gradient(creature, v)
    a, b, c = (v[f[:, i]] for i in range(3))
    flip = (np.cross(b - a, c - a) * (g[f[:, 0]] + g[f[:, 1]] + g[f[:, 2]])).sum(1) < 0
    f[flip] = f[flip][:, ::-1]
    return v, f, g


def tube(path, widths, side, flat=1.0, sides=8, color=None):
    """a closed sweep along `path`; widths 0 at an end closes it to a point; flat < 1 makes it a blade across `side`"""
    path = np.array(path, float)
    verts, faces, colors, t = [], [], [], np.gradient(path, axis=0)
    for i, (p, w) in enumerate(zip(path, widths)):
        d = t[i] / np.linalg.norm(t[i])
        u = np.array(side, float) - d * np.dot(side, d)
        u /= np.linalg.norm(u)
        n = np.cross(d, u)
        for s in range(sides):
            q = 2 * math.pi * s / sides
            verts.append(p + (u * math.cos(q) * flat + n * math.sin(q)) * max(w, 0.004))
            colors.append(color(i / (len(path) - 1)) if callable(color) else color)
    for i in range(len(path) - 1):
        for s in range(sides):
            a, b = i * sides + s, i * sides + (s + 1) % sides
            faces += [(a, b, a + sides), (b, b + sides, a + sides)]
    for i, turn in ((0, 1), ((len(path) - 1) * sides, -1)):
        for s in range(1, sides - 1):
            faces.append((i, i + s + 1, i + s)[::turn])
    v, f = np.array(verts), np.array(faces)
    a, b, c = (v[f[:, i]] for i in range(3))
    if np.einsum("ij,ij->i", a - v.mean(0), np.cross(b - v.mean(0), c - v.mean(0))).sum() < 0:
        f = f[:, ::-1]
    return v, f, smooth(v, f), np.array(colors, float)


def ball(at, size, color, rings=6, sides=10):
    ts = [math.pi * i / rings for i in range(rings + 1)]
    path = [np.array([0, -math.cos(t), 0]) for t in ts]
    v, f, _, c = tube([p + np.array([0, 0, 1e-6 * i]) for i, p in enumerate(path)], [math.sin(t) for t in ts], (1, 0, 0), 1, sides, color)
    v = v * np.array(size) + np.array(at)
    return v, f, smooth(v, f), c


def smooth(v, f):
    n = np.zeros_like(v)
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(n, f[:, i], face)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def mix(a, b, t):
    t = np.clip(t, 0, 1)
    return np.array(a, float) * (1 - t) + np.array(b, float) * t


def blob(parts, lo, size):
    raw, faces, base = b"", b"", 0
    for v, f, n, c, bones, weights in parts:
        for i in range(len(v)):
            q = np.clip((v[i] - lo) / size, 0, 1)
            w = np.round(weights[i] * 255).astype(int)
            w[0] += 255 - w.sum()
            raw += struct.pack("<3H", *(round(x * 65535) for x in q)) + struct.pack("<3b", *(round(x * 127) for x in n[i]))
            raw += struct.pack("<3B", *(int(max(0, min(255, x))) for x in c[i])) + struct.pack("<4B4B", *bones[i], *w)
        for t in f:
            faces += struct.pack("<3H", *(int(x) + base for x in t))
        base += len(v)
    total = sum(len(p[1]) for p in parts)
    print("  points", base, "faces", total)
    return base64.b64encode(struct.pack("<HH", base, total) + raw + faces).decode()


def picture(name, kinds, middle=3, tall=7.35):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    for kind, parts in kinds.items():
        for v, f, n, c, *_ in parts:
            me = bpy.data.meshes.new(kind)
            me.from_pydata([(p[0], -p[2], p[1]) for p in v], [], [tuple(int(i) for i in t) for t in f])
            at = me.color_attributes.new("c", "BYTE_COLOR", "POINT")
            for i, q in enumerate(c):
                at.data[i].color_srgb = (*[x / 255 for x in q], 1)
            me.shade_smooth()
            m = bpy.data.materials.new(kind)
            m.use_nodes = True
            nodes, links = m.node_tree.nodes, m.node_tree.links
            col = nodes.new("ShaderNodeVertexColor")
            col.layer_name = "c"
            b = nodes["Principled BSDF"]
            links.new(col.outputs[0], b.inputs["Base Color"])
            b.inputs["Roughness"].default_value = 0.6
            if kind == "glow":
                links.new(col.outputs[0], b.inputs["Emission Color"])
                b.inputs["Emission Strength"].default_value = 1.2
            me.materials.append(m)
            s.collection.objects.link(bpy.data.objects.new(kind, me))
    s.world = bpy.data.worlds.new("w")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.55, 0.7, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 3, (0.7, 0.3, 0.5)
    s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    s.camera, cam.data.type, cam.data.ortho_scale = cam, "ORTHO", tall / 0.7
    s.render.engine = "BLENDER_EEVEE"
    s.render.resolution_x, s.render.resolution_y = 1000, 700
    s.view_settings.view_transform = "Standard"
    for tag, way in (("side", (1, 0, 0.05)), ("front", (0.35, 1, 0.15)), ("back", (0.6, -1, 0.45))):
        d = Vector(way).normalized()
        cam.location = Vector((0, 0, middle)) + d * 30
        cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        s.render.filepath = os.path.join(OUT, f"{name}_{tag}.png")
        bpy.ops.render.render(write_still=True)


def build(name):
    module = __import__(name)
    creature = module.make(sys.modules[__name__])
    names = list(creature.bones)
    v, f, n = skin(creature, 0.055, module.FACES, getattr(module, "MIRROR", True))
    bones, weights = weigh(creature, v)
    kinds = {"body": [(v, f, n, module.coat(sys.modules[__name__], creature, v, n), bones, weights)], "glow": []}
    for (v, f, n, c), kind, bone in creature.extra:
        if bone is None:
            b, w = weigh(creature, v)
        elif isinstance(bone, str):
            b = np.tile([names.index(bone), 0, 0, 0], (len(v), 1))
            w = np.tile([1.0, 0, 0, 0], (len(v), 1))
        else:
            b, w = bone(names, v)
        kinds[kind].append((v, f, n, c, b, w))
    every = np.concatenate([p[0] for parts in kinds.values() for p in parts])
    lo, size = every.min(0) - 0.01, np.ptp(every, axis=0) + 0.02
    print(name, "size", size.round(2), "low", lo.round(2))
    lines = [
        "--!strict",
        f"-- Generated by art/abilities/creatures/build.py from {name}.py; never edit by hand.",
        "return {",
        f"\tlow = Vector3.new({', '.join(f'{x:.4f}' for x in lo)}),",
        f"\tsize = Vector3.new({', '.join(f'{x:.4f}' for x in size)}),",
        "\tbones = {",
    ]
    for b, (parent, at) in creature.bones.items():
        lines.append(f'\t\t{{ name = "{b}", parent = "{parent or ""}", at = Vector3.new({", ".join(f"{x:.3f}" for x in at)}) }},')
    lines.append("\t},")
    lines.append("}")
    os.makedirs(DATA, exist_ok=True)
    write = lambda file, text: open(os.path.join(DATA, file + ".luau"), "w").write(text)
    write(name, "\n".join(lines) + "\n")
    for kind, parts in kinds.items():
        text = blob(parts, lo, size)
        assert len(text) < 199_000, "a script holds 200,000 characters"
        write(f"{name}_{kind}", f'--!strict\n-- Generated by art/abilities/creatures/build.py; never edit by hand.\nreturn "{text}"\n')
    picture(name, kinds, *getattr(module, "VIEW", (3, 7.35)))


if __name__ == "__main__":
    for each in WANT or ["hound", "heart", "hand"]:
        build(each)

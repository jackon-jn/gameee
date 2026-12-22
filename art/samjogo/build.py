"""Builds the 23 Samjogo weapons.

    Blender -b -P art/samjogo/build.py -- <picture folder> [id ...]

With PREVIEW=1 only the pictures are made and no game file is touched.
Writes src/client/WeaponModels/<id>.luau (packed triangles, read by WeaponModels/init.luau) and one picture a weapon.
Unit = stud, origin = the middle of the grip, blade along +Y, front toward +Z (Roblox axes).
"""
import base64
import math
import os
import struct
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import designs
import designs2  # adds the second tree to designs.D
import designs3  # adds the third tree
import designs4  # adds the fourth tree
import designs5  # adds the fifth tree
import designs6  # adds the sixth tree
import designs7  # remakes the third tree
import forge
import solid
from solid import OPT, PARTS, TF, METAL, Gl, T

ARGS = sys.argv[sys.argv.index("--") + 1 :]
OUT, WANT = ARGS[0], ARGS[1:]
PREVIEW = os.environ.get("PREVIEW") == "1"
DATA = os.path.join(HERE, "..", "..", "src", "client", "WeaponModels")
# id: grip height in the drawing, studs per drawing unit
FIT = {
    "talos": (-0.75, 1.0), "simurgh": (-0.85, 0.92), "maui": (-0.9, 0.95), "xibalba": (-1.0, 0.9), "barque": (-1.15, 0.92),
    "impundulu": (-1.2, 0.84), "caladbolg": (-1.2, 0.86), "cave": (-1.6, 0.76), "surtr": (-1.6, 0.8), "samjogo": (-1.6, 0.74),
    "firebird": (-0.65, 0.85), "keris": (-0.65, 0.85), "tengu": (-1.2, 0.85), "bakunawa": (-1.5, 0.9), "butterfly": (-1.3, 0.95),
    "leigong": (-1.4, 0.95), "sickle": (-0.9, 1.0), "pike": (-0.9, 1.05), "ygg": (-0.6, 0.95), "houyi": (0.0, 0.85),
    "volva": (0.2, 0.55), "anansi": (0.55, 0.92), "hfist": (0.55, 0.92),
    "labrys": (-1.3, 0.95), "arash": (0.0, 0.85), "kama": (-0.9, 0.95), "xingtian": (-1.4, 0.92), "baize": (0.2, 0.55),
    "scylla": (-0.65, 0.88), "dagda": (-1.4, 0.95), "gae": (-0.9, 1.0), "gram": (-1.35, 0.86), "pangu": (-1.5, 0.88),
    "dyrnwyn": (-0.7, 0.98), "stymph": (0.0, 0.85), "serket": (-0.65, 0.88), "yuki": (-1.2, 0.85), "vasilisa": (-0.6, 0.95),
    "noon": (-0.9, 0.95), "sedna": (-0.9, 1.0), "destinies": (0.2, 0.55), "hundred": (0.55, 0.92), "doji": (-1.3, 0.84),
    "dokkae": (-1.4, 0.95), "carn": (-0.65, 0.88), "grendel": (0.55, 0.92), "stag": (0.0, 0.85), "oakfell": (-1.3, 0.92),
    "ankou": (-0.9, 0.93), "naga": (-0.6, 0.93), "calibur": (-1.25, 0.86), "gungnir": (-0.9, 0.95), "quetz": (-0.7, 0.92),
    "kalevi": (-1.1, 0.9), "kappa": (-1.2, 0.88), "catsith": (-0.65, 0.88), "nemea": (0.55, 0.92), "thoth": (0.2, 0.55),
    "rabbit": (-1.4, 0.92), "kronos": (-0.9, 0.93), "durandal": (-1.4, 0.84), "omukade": (0.0, 0.85), "wukong": (-0.9, 0.88),
    "circe": (-0.7, 0.9), "skofnung": (-1.15, 0.9), "sibyl": (0.2, 0.55), "nue": (-1.25, 0.86), "sampo": (-1.4, 0.92),
    "nuada": (0.55, 0.92), "nuhoko": (-0.9, 0.92), "ammit": (-0.9, 0.93), "kunpeng": (-1.45, 0.84), "moye": (-0.8, 0.9),
    "page": (0, 1), "rock": (0, 1), "oni_skull": (0, 1), "oni_jaw": (0, 1), "oni": (0, 1), "oni_wide": (0, 1),
}
DUAL = {"firebird", "keris", "scylla", "anansi", "hfist", "serket", "hundred", "carn", "grendel", "catsith", "nemea", "nuada", "moye"}
GAMMA = 0.72  # the drawings were lit on their own; lift them for daylight
CHUNK = 170_000  # a script holds 200,000 characters
KINDS = ("body", "metal", "glow")


class C:
    pass


def gather(id_):
    d = designs.D.get(id_) or designs7.SHOWN[id_]
    c = C()
    c.id, c.tier = id_, d[3]
    c.M, c.G, c.H, c.g, c.w = T(*d[6]), T(*d[7]), T(*d[8]), Gl(d[9]), Gl(tuple(0.6 + 0.4 * x for x in d[9]))
    METAL.clear()
    METAL.update({designs.GOLD, designs.STEEL, designs.BRZ, tuple(d[7])})
    if d[2] not in ("Gauntlets", "Staff", "Axe", "Bow", "Book"):
        METAL.add(tuple(d[6]))
    PARTS.clear()
    forge.MESH.clear()
    TF[:] = [1, 0, 0, 0, 1]
    OPT["dual"] = id_ in DUAL
    d[0](c)
    return d


def triangles(id_):
    """kind -> list of ((a, b, c) positions, colour) in studs, wound outward"""
    z0, k = FIT[id_]
    out = {n: [] for n in KINDS}
    smooth = [(vs, fs, [tuple(cs[i] for i in f) for f in fs], kind) for vs, fs, cs, kind in forge.MESH]
    for vs, fs, cols, kind in PARTS + smooth:
        w = [Vector((x * k, (z - z0) * k, -y * k)) for x, y, z in vs]
        tris = []
        vol = 0.0
        mid = sum(w, Vector()) / len(w)
        for f, col in zip(fs, cols):
            for i in range(1, len(f) - 1):
                a, b, c = w[f[0]], w[f[i]], w[f[i + 1]]
                if (b - a).cross(c - a).length > 1e-7:
                    paint = (col[0], col[i], col[i + 1]) if isinstance(col[0], tuple) else (col,) * 3
                    tris.append((a, b, c, paint))
                    vol += (a - mid).dot((b - mid).cross(c - mid))
        out[kind] += [(a, b, c, col) if vol >= 0 else (a, c, b, (col[0], col[2], col[1])) for a, b, c, col in tris]
    return out


def hemisphere(n):
    return [
        Vector((math.sqrt(1 - z * z) * math.cos(i * 2.39996), math.sqrt(1 - z * z) * math.sin(i * 2.39996), z))
        for i, z in ((i, (i + 0.5) / n) for i in range(n))
    ]


RAYS = hemisphere(14)


def buried(tri, bvh):
    """true when the whole triangle sits inside other parts, so nobody can see it"""
    a, b, c, _ = tri
    n = (b - a).cross(c - a).normalized()
    q = n.to_track_quat("Z", "Y")
    for p in (a, b, c, (a + b + c) / 3):
        o = p.lerp((a + b + c) / 3, 0.15) + n * 0.004
        for r in RAYS[::2]:
            d = q @ r
            at, normal, _, _ = bvh.ray_cast(o, d)
            if at is None or normal.dot(d) < 0:
                return False
    return True


def pack(tris, bvh, kind, box):
    """split corners by crease and colour, bake soft contact shadow into the vertex colours"""
    at = {}
    normals = [(b - a).cross(c - a) for a, b, c, _ in tris]
    for i, (a, b, c, _) in enumerate(tris):
        for p in (a, b, c):
            at.setdefault(tuple(round(q, 3) for q in p), []).append(i)
    verts, index, faces, shade = [], {}, [], {}
    units = [n.normalized() for n in normals]
    for i, (a, b, c, col) in enumerate(tris):
        f = []
        for p, tone in zip((a, b, c), col):
            key = tuple(round(q, 3) for q in p)
            n = sum((normals[j] for j in at[key] if units[j].dot(units[i]) > 0.8), Vector()).normalized()
            v = (key, 0 if kind == "glow" else tuple(round(q * 12) for q in n), tone)
            if v not in index:
                light = 1.0
                if kind != "glow":
                    s = (key, v[1])
                    if s not in shade:
                        q = n.to_track_quat("Z", "Y")
                        hit = 0.0
                        for r in RAYS:
                            d = bvh.ray_cast(p + n * 0.02, q @ r, 0.7)[3]
                            hit += 0 if d is None else 1 - d / 0.7
                        shade[s] = 1 - 0.75 * hit / len(RAYS)
                    light = shade[s]
                    light *= 0.86 + 0.2 * (p.y - box[0]) / (box[1] - box[0])
                index[v] = len(verts)
                verts.append((p, n, tuple(min(1, x ** GAMMA * light) for x in tone)))
            f.append(index[v])
        faces.append(f)
    return verts, faces


def srgb(x):
    return max(0, min(255, round(255 * x)))


def blob(verts, faces, lo, size):
    raw = struct.pack("<HH", len(verts), len(faces))
    for p, n, c in verts:
        raw += struct.pack("<3H", *(round((p[i] - lo[i]) / size[i] * 65535) for i in range(3)))
        raw += struct.pack("<3b", *(round(q * 127) for q in n)) + struct.pack("<3B", *(srgb(x) for x in c))
    for f in faces:
        raw += struct.pack("<3H", *f)
    return base64.b64encode(raw).decode()


def picture(id_, meshes):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for kind, (verts, faces) in meshes.items():
        if not faces:
            continue
        me = bpy.data.meshes.new(kind)
        me.from_pydata([(p.x, -p.z, p.y) for p, _, _ in verts], [], faces)
        me.validate()  # two faces on the same corners crash the next steps
        ca = me.color_attributes.new("c", "FLOAT_COLOR", "POINT")
        for i, (p, n, c) in enumerate(verts):
            ca.data[i].color = (*(x**2.2 for x in c), 1)
            lo, hi = Vector(map(min, lo, p)), Vector(map(max, hi, p))
        me.normals_split_custom_set_from_vertices([(n.x, -n.z, n.y) for _, n, _ in verts])
        m = bpy.data.materials.new(kind)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        v = m.node_tree.nodes.new("ShaderNodeVertexColor")
        v.layer_name = "c"
        m.node_tree.links.new(v.outputs[0], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = 0.35 if kind == "metal" else 0.6
        b.inputs["Metallic"].default_value = 0.35 if kind == "metal" else 0
        if kind == "glow":
            m.node_tree.links.new(v.outputs[0], b.inputs["Emission Color"])
            b.inputs["Emission Strength"].default_value = 1.6
        elif designs.D.get(id_, ("",) * 3)[2] == "Spirit" or id_ in designs7.SHOWN:  # how a spirit should look in the game: dark core, burning edges
            f = m.node_tree.nodes.new("ShaderNodeLayerWeight")
            f.inputs[0].default_value = 0.32
            b.inputs["Emission Color"].default_value = (1, 0.07, 0.03, 1)
            m.node_tree.links.new(f.outputs["Facing"], b.inputs["Emission Strength"])
        me.materials.append(m)
        s.collection.objects.link(bpy.data.objects.new(kind, me))
    mid = (lo + hi) / 2
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    s.collection.objects.link(cam)
    s.camera = cam
    cam.data.type = "ORTHO"
    for power, colour, turn in ((3.0, (1, 0.95, 0.88), (0.8, 0.3, 0.6)), (1.2, (0.6, 0.7, 1), (1.1, 0, -1.2)), (4.0, (0.75, 0.82, 1), (-1.0, 0, 0.6))):
        sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
        sun.data.energy, sun.data.color, sun.rotation_euler = power, colour, turn
        s.collection.objects.link(sun)
    s.world = bpy.data.worlds.new("w")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.1, 0.1, 0.16, 1)
    s.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in {e.identifier for e in type(s.render).bl_rna.properties["engine"].enum_items} else "BLENDER_EEVEE_NEXT"
    s.view_settings.view_transform = "Standard"
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = 1400
    whole = max(hi.y - lo.y, hi.x - lo.x) * 1.14
    for name, at, width in ((id_, mid, whole), (id_ + "_close", Vector((mid.x, 0.35, 0)), 2.9)):
        cam.data.ortho_scale = width
        aim = Vector((at.x, -at.z, at.y))
        cam.location = aim + Vector((7, -17, 3))
        cam.rotation_euler = (aim - cam.location).to_track_quat("-Z", "Y").to_euler()
        s.render.filepath = os.path.join(OUT, name + ".png")
        bpy.ops.render.render(write_still=True)

os.makedirs(DATA, exist_ok=True)
os.makedirs(OUT, exist_ok=True)
for id_ in WANT or designs.D:
    d = gather(id_)
    tris = triangles(id_)
    every = [t for k in KINDS for t in tris[k]]
    pts = [p for t in every for p in t[:3]]
    lo = Vector(min(p[i] for p in pts) for i in range(3))
    hi = Vector(max(p[i] for p in pts) for i in range(3))
    flat = [p for t in every for p in t[:3]]
    bvh = BVHTree.FromPolygons(flat, [(i, i + 1, i + 2) for i in range(0, len(flat), 3)])
    tris = {k: [t for t in tris[k] if not buried(t, bvh)] for k in KINDS}
    every = [t for k in KINDS for t in tris[k]]
    meshes = {}
    for k in KINDS:
        meshes[k] = pack(tris[k], bvh, k, (lo.y, hi.y))
    n = len(every)
    assert id_ in designs7.SHOWN or n <= 20000, f"{id_}: {n} triangles"
    if PREVIEW:
        print(f"PREVIEW {id_:10} tris {n:6}")
        picture(id_, meshes)
        continue
    for old in os.listdir(DATA):
        if old == id_ + ".luau" or old.startswith(id_ + "_"):
            os.remove(os.path.join(DATA, old))
    text = ";".join(f"{k}:{blob(*meshes[k], lo, hi - lo)}" for k in KINDS if tris[k])
    cuts = [text[i : i + CHUNK] for i in range(0, len(text), CHUNK)]
    head = f"--!strict\n-- {d[1]}: packed triangles. Generated by art/samjogo/build.py, do not edit.\n-- stylua: ignore\nreturn {{\n"
    for i, cut in enumerate(cuts):
        with open(os.path.join(DATA, id_ + (f"_{i + 1}" if i else "") + ".luau"), "w") as f:
            f.write(head)
            if i == 0:
                f.write(f"\tlow = Vector3.new({lo.x:.4f}, {lo.y:.4f}, {lo.z:.4f}),\n\tsize = Vector3.new({hi.x-lo.x:.4f}, {hi.y-lo.y:.4f}, {hi.z-lo.z:.4f}),\n\tparts = {len(cuts)},\n")
            f.write(f'\tdata = "{cut}",\n}}\n')
    print(f"BUILT {id_:10} tris {n:6} kb {len(text)//1024:4} x {lo.x:.1f}..{hi.x:.1f} y {lo.y:.1f}..{hi.y:.1f} z {lo.z:.1f}..{hi.z:.1f}")
    picture(id_, meshes)

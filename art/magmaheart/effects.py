"""The bodies of Magma Heart's effects: stone flakes, rocks, basalt tiles and columns, cracks in the ground, thrown lava.
One skin for all of them (colour, glow, rough, normal): dark crust that floats on lava, basalt with lava in its cracks.
The game turns the glow down while a piece cools.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/magmaheart/effects.py -- <out folder>
Writes effects.glb, the four pictures of the skin and one picture of all pieces."""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector, noise
from mathutils.geometry import delaunay_2d_cdt

sys.path.insert(0, os.environ["SHAPELY"])
from shapely.geometry import Point, Polygon
from shapely.ops import unary_union

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
rng = random.Random(7)


def add(name, bm):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def apply(ob, *mods):
    for kind, values in mods:
        m = ob.modifiers.new(kind, kind)
        for k, v in values.items():
            setattr(m, k, v)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    ob.data = me
    return ob


def chip(name, size, points, power=1.0):
    """A struck stone: the hull of random points, its edges chipped off."""
    bm = bmesh.new()
    for _ in range(points):
        d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        d *= rng.uniform(0.78, 1)
        d.z = math.copysign(abs(d.z) ** power, d.z)
        bm.verts.new((d.x * size[0] / 2, d.y * size[1] / 2, d.z * size[2] / 2))
    r = bmesh.ops.convex_hull(bm, input=bm.verts)
    inside = [g for g in r["geom_interior"] + r["geom_unused"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.delete(bm, geom=list(set(inside)), context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(14), verts=bm.verts, edges=bm.edges)
    return apply(add(name, bm), ("BEVEL", {"width": min(size) * 0.07, "segments": 1, "limit_method": "ANGLE"}),
                 ("TRIANGULATE", {}))


def prism(bm, x, y, radius, low, high, twist, lean=0.0):
    """One basalt column: six uneven sides, joints across it, a broken top."""
    seed = Vector((x * 3.1, y * 2.7, 1))
    rings = []
    levels = [low] + sorted(rng.uniform(low + 0.2 * (high - low), high * 0.92) for _ in range(2)) + [high]
    shape = [radius * rng.uniform(0.88, 1.1) for _ in range(6)]
    for i, z in enumerate(levels):
        for shift, inset in (((-0.02, 1), (0, 0.93), (0.02, 1)) if 0 < i < 3 else (((0, 1),) if i == 0 else ((-0.09, 1), (0, 0.84)))):
            ring = []
            for k in range(6):
                a = twist + k * math.pi / 3
                r = shape[k] * inset * (1 + 0.05 * noise.noise(seed + Vector((k, z, 0))))
                top = rng.uniform(-0.1, 0.1) * radius if z == high else 0
                ring.append(bm.verts.new((x + r * math.cos(a) + lean * z * x, y + r * math.sin(a) + lean * z * y,
                                          z + shift * (high - low) ** 0.3 * 2 + top)))
            rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(6):
            bm.faces.new((a[k], a[(k + 1) % 6], b[(k + 1) % 6], b[k]))
    bm.faces.new(rings[-1])
    bm.faces.new(rings[0][::-1])


def columns(name, spots, radius, lean):
    bm = bmesh.new()
    for x, y, h in spots:
        prism(bm, x, y, radius * 0.97, -0.6, h, 0.0, lean)
    return apply(add(name, bm), ("BEVEL", {"width": radius * 0.06, "segments": 1, "limit_method": "ANGLE"}), ("TRIANGULATE", {}))


def crack(points, start, end=0.0):
    """A jagged strip, wide at its root and running out to a point."""
    n = len(points)
    left, right = [], []
    for i, p in enumerate(points):
        d = (points[min(i + 1, n - 1)] - points[max(i - 1, 0)]).normalized()
        side = Vector((-d.y, d.x))
        w = (start * (1 - i / (n - 1)) ** 0.8 + end) / 2 * (1 if i in (0, n - 1) else rng.uniform(0.55, 1.35))
        left.append(p + side * w)
        right.append(p - side * w)
    return Polygon([tuple(p) for p in left + right[::-1]]).buffer(0)


def walk(at, angle, length, step, wild):
    out = [at.copy()]
    done = 0
    a = angle
    while done < length:
        a = angle + rng.uniform(-wild, wild)
        s = step * rng.uniform(0.6, 1.3)
        out.append(out[-1] + Vector((math.cos(a), math.sin(a))) * s)
        done += s
    return out


def cracks():
    """A ground split from its middle: nine arms, each with branches. Two layers: the wide glow and the hot middle."""
    lines = []
    for k in range(9):
        a = k * math.tau / 9 + rng.uniform(-0.17, 0.17)
        main = walk(Vector((0, 0)), a, 10 if k % 2 == 0 else 7.4, 0.95, 0.62)
        lines.append((main, 1.25))
        for i in range(2, len(main) - 2):
            if rng.random() < 0.62:
                way = a + rng.choice((-1, 1)) * rng.uniform(0.5, 1.0)
                lines.append((walk(main[i], way, rng.uniform(1.4, 3.6) * (1 - i / len(main) * 0.4), 0.6, 0.5), 0.55))
    for name, share, high in (("CrackWide", 1.0, 0.1), ("CrackHot", 0.42, 0.16)):
        shape = unary_union([crack(p, w * share) for p, w in lines] + [Polygon([(math.cos(t * math.tau / 9) * 1.1 * share * rng.uniform(.7, 1.2), math.sin(t * math.tau / 9) * 1.1 * share * rng.uniform(.7, 1.2)) for t in range(9)])]).simplify(0.02)
        parts = getattr(shape, "geoms", [shape])
        bm = bmesh.new()
        for g in parts:
            if g.area < 0.02:
                continue
            pts, edges = [], []
            for loop in [g.exterior, *g.interiors]:
                c = list(loop.coords)[:-1]
                s = len(pts)
                pts += [Vector(p) for p in c]
                edges += [(s + i, s + (i + 1) % len(c)) for i in range(len(c))]
            v, _, f, *_ = delaunay_2d_cdt(pts, edges, [], 1, 1e-5)
            vs = [bm.verts.new((p.x, p.y, high)) for p in v]
            for tri in f:
                a, b, c = (v[i] for i in tri)
                m = (a + b + c) / 3
                if g.contains(Point(m.x, m.y)):
                    try:
                        bm.faces.new([vs[i] for i in tri])
                    except ValueError:
                        pass
        bmesh.ops.delete(bm, geom=[x for x in bm.verts if not x.link_faces], context="VERTS")
        r = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
        bmesh.ops.translate(bm, verts=[x for x in r["geom"] if isinstance(x, bmesh.types.BMVert)], vec=(0, 0, -high))
        apply(add(name, bm), ("TRIANGULATE", {}))


def lava(name, count, wide, high, core, faces, voxel, seed):
    """Lava thrown up out of a hole: many torn tongues of uneven height that part from one stem and end in points,
    with drops that have already let go. Melted into one body, wide at its foot."""
    r = random.Random(seed)
    bm = bmesh.new()

    def ball(p, size, long=1.0, way=Vector((0, 0, 1))):
        m = Matrix.Translation(p) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, long, 1))
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=size, matrix=m)

    for k in range(count):
        a = k * 2.399963 + r.uniform(-0.3, 0.3)  # golden angle: no two tongues line up
        lean = math.sqrt((k + 0.5) / count)  # the inner ones stand, the outer ones fall outward
        top = high * (1.05 - 0.62 * lean ** 1.6) * r.uniform(0.82, 1.12)
        reach = wide * lean ** 1.3 * r.uniform(0.75, 1.15)
        thick = core * (0.46 - 0.16 * lean) * r.uniform(0.8, 1.25)
        twist = r.uniform(0.2, 0.7)

        def at(t):
            out = core * 0.55 * lean + reach * t ** 1.7
            z = top * (t * (1 + 0.55 * lean) - 0.55 * lean * t * t)
            wave = 0.14 * core * noise.noise(Vector((t * 3.2, k * 1.7, seed)))
            return Vector((math.cos(a + twist * t) * out + wave, math.sin(a + twist * t) * out - wave, z))

        n = 60
        for i in range(n):
            t = i / n * 0.86
            wob = 1 + 0.3 * noise.noise(Vector((t * 6, k * 3.3, seed + 5)))
            ball(at(t), max(thick * (1 - t / 0.86) ** 0.75 * wob, voxel * 0.75))
        for t in (r.uniform(0.9, 0.95), r.uniform(1.0, 1.06)):
            if r.random() < 0.75:
                way = (at(t + 0.02) - at(t)).normalized()
                ball(at(t), thick * r.uniform(0.25, 0.42), r.uniform(1.6, 2.6), way)
    for i in range(12):  # the foot, spreading over the ground
        t = i / 11
        ball(Vector((0, 0, core * 0.9 * t)), core * (0.75 + 0.75 * (1 - t) ** 3), 0.4 + 0.5 * t)
    ob = apply(add(name, bm), ("REMESH", {"mode": "VOXEL", "voxel_size": voxel}),
               ("SMOOTH", {"iterations": 4, "factor": 0.5}))
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(ob.data)
    bm.free()
    count = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    return apply(ob, ("DECIMATE", {"ratio": min(1, faces / count)}), ("TRIANGULATE", {}))


RINGS, LONG = 20, 7.0


def wave(name, seed, faces):
    """The lava that the axe drags behind it, laid out straight: the blade travels along +Y and X points away from the
    fighter. A point at both ends, a smooth inner side, torn tongues on the outer one. The game bends it along the cut
    with two bones per ring, so nothing may reach over X = -0.5 to 0.5."""
    r = random.Random(seed)
    bm = bmesh.new()

    def ball(x, y, z, size):
        size = min(size, 0.49 - abs(x))
        if size > 0.012:
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=size,
                                       matrix=Matrix.Translation((x, y, z)) @ Matrix.Diagonal((1, 1.6, 0.75, 1)))

    def wide(t):  # 0 at the tail, 1 at the head
        return (t / 0.72) ** 1.1 * ((1 - t) / 0.28) ** 0.42 if 0 < t < 1 else 0

    def middle(t):
        return -0.3 + 0.12 * wide(t) + 0.02 * math.sin(9 * t + seed)

    for i in range(1, 260):
        t = i / 260
        size = 0.03 + 0.21 * min(wide(t), 1.05) * (1 + 0.3 * noise.noise(Vector((t * 11, seed, 0))))
        ball(middle(t), LONG * (t - 0.5), 0.05 * noise.noise(Vector((t * 7, 0, seed))), size)
    for k in range(13):
        t = 0.14 + 0.063 * k + r.uniform(-0.02, 0.02)
        far = r.uniform(0.45, 1.0) * (0.45 + 0.6 * min(wide(t), 1))
        lag = r.uniform(0.7, 1.5) * (0.5 + 0.5 * wide(t))
        up = r.uniform(-0.16, 0.16)
        thick = r.uniform(0.07, 0.125) * (0.5 + 0.6 * wide(t))
        for i in range(60):
            u = i / 59
            ball(middle(t) + 0.08 + (0.36 - middle(t)) * far * math.sin(u * math.pi / 2), LONG * (t - 0.5) - lag * u ** 1.3,
                 up * u * u, max(thick * (1 - u) ** 0.65, 0.02))
    ob = apply(add(name, bm), ("REMESH", {"mode": "VOXEL", "voxel_size": 0.026}),
               ("SMOOTH", {"iterations": 3, "factor": 0.5}))
    bm = bmesh.new()  # without the crumbs that came off
    bm.from_mesh(ob.data)
    left, parts = set(bm.verts), []
    while left:
        part, new = set(), [left.pop()]
        while new:
            v = new.pop()
            part.add(v)
            near = {e.other_vert(v) for e in v.link_edges} & left
            left -= near
            new += near
        parts.append(part)
    bmesh.ops.delete(bm, geom=[v for p in parts if p is not max(parts, key=len) for v in p], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    count = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    return apply(ob, ("DECIMATE", {"ratio": min(1, faces / count)}), ("TRIANGULATE", {}))


def bones(ob):
    """Two bones a ring, inner (a) and outer (b). Every vertex hangs on the four around it, as far as it is from each."""
    rig = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    step = LONG / (RINGS - 1)
    for i in range(RINGS):
        for side, x in (("a", -0.5), ("b", 0.5)):
            one = rig.data.edit_bones.new(f"Wave{i:02d}{side}")
            one.head = (x, i * step - LONG / 2, 0)
            one.tail = one.head + Vector((0, 0.2, 0))
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = {b.name: ob.vertex_groups.new(name=b.name) for b in rig.data.bones}
    for v in ob.data.vertices:
        at = min(max((v.co.y + LONG / 2) / step, 0), RINGS - 1.001)
        ring, along = int(at), at - int(at)
        out = min(max(v.co.x + 0.5, 0), 1)
        for i, w in ((ring, 1 - along), (ring + 1, along)):
            groups[f"Wave{i:02d}a"].add([v.index], w * (1 - out), "REPLACE")
            groups[f"Wave{i:02d}b"].add([v.index], w * out, "REPLACE")
    ob.parent = rig
    ob.modifiers.new("Rig", "ARMATURE").object = rig
    return rig


# flakes the swing leaves in the air: long along Y (the way of the blade), thin
for i in range(3):
    chip(f"Flake{i + 1}", (0.55, 1.5, 0.22), 26, 0.8)
chip("RockA", (1.0, 1.1, 0.9), 30)
chip("RockB", (1.3, 0.9, 0.75), 26)
bm = bmesh.new()
prism(bm, 0, 0, 0.5, -0.22, 0.22, 0.0)
apply(add("Tile", bm), ("BEVEL", {"width": 0.035, "segments": 1, "limit_method": "ANGLE"}), ("TRIANGULATE", {}))
S = 1.02
honey = [(0, 0), (1.5, .866), (1.5, -.866), (0, 1.732), (0, -1.732), (-1.5, .866), (-1.5, -.866)]
columns("ColumnsA", [(x * .52, y * .52, h) for (x, y), h in zip(honey, (4.6, 3.6, 2.7, 3.1, 2.0, 1.5, 2.4))], 0.52, 0.03)
columns("ColumnsB", [(x * .52, y * .52, h) for (x, y), h in zip(honey[:5], (3.2, 4.1, 1.7, 2.5, 1.2))], 0.52, 0.05)
cracks()
lava("GushDeep", 17, 3.6, 10.5, 1.7, 6500, 0.12, 3)
lava("GushHot", 9, 1.7, 9.6, 1.15, 3600, 0.1, 8)
lava("SplashDeep", 13, 2.6, 2.4, 0.72, 3000, 0.065, 5)
lava("SplashHot", 8, 1.5, 1.9, 0.5, 1700, 0.055, 11)
wave("Wave", 4, 5200)

for o in bpy.data.objects:
    assert len(o.data.polygons) < 10000
    print("PIECE", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
    o.data.materials.clear()


SIZE = int(sys.argv[-1]) if sys.argv[-1].isdigit() else 2048


# the skin ---------------------------------------------------------------------------------------------------------
def skin(kind, bias):
    """`kind`: lava that flows along Z, the wave behind the axe along Y, the split ground, or stone. `bias`: how hot."""
    cold = kind in ("stone", "column")
    m = bpy.data.materials.new(f"{kind}{bias}")
    m.use_nodes = True
    n, link = m.node_tree.nodes, m.node_tree.links.new
    n.clear()

    def node(name, **values):
        one = n.new("ShaderNode" + name)
        for k, v in values.items():
            if k[0].isupper():
                one.inputs[k.replace("_", " ")].default_value = v
            else:
                setattr(one, k, v)
        return one

    def calc(op, a, b):
        one = node("Math", operation=op, use_clamp=False)
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                one.inputs[i].default_value = v
            else:
                link(v, one.inputs[i])
        return one.outputs[0]

    def span(v, a, b, c=0.0, d=1.0):
        one = node("MapRange", interpolation_type="SMOOTHSTEP")
        link(v, one.inputs[0])
        for i, q in enumerate((a, b, c, d)):
            one.inputs[i + 1].default_value = q
        return one.outputs[0]

    where = node("TexCoord")
    space = where.outputs["Object"]
    box = node("SeparateXYZ")
    link(where.outputs["Generated"], box.inputs[0])
    if kind == "ground":  # hottest in the middle
        far = node("VectorMath", operation="DISTANCE")
        link(where.outputs["Generated"], far.inputs[0])
        far.inputs[1].default_value = (0.5, 0.45, 0.5)
        cool = calc("MULTIPLY", far.outputs["Value"], 2)
    elif kind == "wave":  # hottest at the axe
        cool = calc("SUBTRACT", 1, box.outputs[1])
    else:  # hottest at the foot
        cool = box.outputs[2]
    bend = node("TexNoise", Scale=1.1 if not cold else 2.5, Detail=3)
    link(space, bend.inputs["Vector"])
    mix = node("VectorMath", operation="MULTIPLY_ADD")
    link(bend.outputs["Color"], mix.inputs[0])
    mix.inputs[1].default_value = (0.7,) * 3 if not cold else (0.16,) * 3
    link(space, mix.inputs[2])
    size = {"flow": (1.7, 1.7, 0.22), "wave": (3.4, 1.5, 3.4), "ground": (0.8, 0.8, 0.8), "column": (0.75, 0.75, 0.55), "stone": (1.5, 1.5, 1.5)}[kind]
    grid = node("Mapping", vector_type="POINT")
    grid.inputs["Scale"].default_value = size
    link(mix.outputs[0], grid.inputs[0])
    cells = node("TexVoronoi", feature="DISTANCE_TO_EDGE", Scale=1.0)
    link(grid.outputs[0], cells.inputs["Vector"])
    fine = node("TexNoise", Scale=2.2 if not cold else 7.0, Detail=5)
    link(grid.outputs[0], fine.inputs["Vector"])
    edge = cells.outputs["Distance"]
    if cold:  # basalt: lava only in the cracks
        hot = calc("ADD", span(edge, 0.0, 0.045, 1.0, 0), calc("MULTIPLY", calc("SUBTRACT", fine.outputs[0], 0.5), 0.5))
        hot = calc("MULTIPLY", hot, span(edge, 0.03, 0.12, 1, 0))
        if kind == "column":
            hot = calc("MULTIPLY", hot, span(cool, 0.15, 1.0, 1.0, 0.35))
    else:  # rafts of crust, broken and thin
        raft = calc("ADD", span(edge, 0.05, 0.3 if kind == "wave" else 0.45, 0, 0.5 if kind == "wave" else 0.2), calc("MULTIPLY", calc("SUBTRACT", cool, 0.35), 0.75 if kind == "wave" else 0.45))
        hot = calc("SUBTRACT", calc("ADD", calc("MULTIPLY", fine.outputs[0], 0.9), bias), raft)
    ramp = node("ValToRGB")
    link(hot, ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.16, (0.022, 0.016, 0.022, 1)
    e[1].position, e[1].color = 0.95, (1, 0.47, 0.08, 1)
    for at, color in ((0.3, (0.16, 0.012, 0.006, 1)), (0.46, (0.75, 0.07, 0.006, 1)), (0.68, (1, 0.24, 0.02, 1))):
        e.new(at).color = color
    crust = node("Mix", data_type="RGBA", blend_type="MULTIPLY")
    crust.inputs[0].default_value = 0.7
    link(ramp.outputs[0], crust.inputs[6])
    link(span(fine.outputs[0], 0.35, 0.65, 0.55, 1.5 if cold else 1.1), crust.inputs[7])
    glow = span(hot, 0.2, 0.6)
    rough = span(hot, 0.2, 0.6, 0.86, 0.55)
    bump = node("Bump", Strength=0.75, Distance=0.05 if not cold else 0.03)
    high = calc("ADD", span(edge, 0.0, 0.14), calc("MULTIPLY", fine.outputs[0], 0.7))
    link(high, bump.inputs["Height"])
    shade = node("BsdfDiffuse")
    link(bump.outputs[0], shade.inputs["Normal"])
    out = node("OutputMaterial")
    light = node("Emission")
    link(light.outputs[0], out.inputs[0])
    image = node("TexImage")
    n.active = image
    return m, {"colour": crust.outputs[2], "glow": glow, "rough": rough}, shade, light, out, image


SKINS = {}
WARM = {"GushDeep": ("flow", 0.08), "GushHot": ("flow", 0.28), "SplashDeep": ("flow", 0.08), "SplashHot": ("flow", 0.28),
        "Wave": ("wave", 0.3),
        "CrackWide": ("ground", 0.04), "CrackHot": ("ground", 0.44)}
pieces = list(bpy.data.objects)
for o in pieces:
    key = WARM.get(o.name, ("column" if o.name.startswith("Columns") else "stone", 0))
    SKINS[key] = SKINS.get(key) or skin(*key)
    o.data.materials.append(SKINS[key][0])
    o.data.shade_smooth()
    o.data.set_sharp_from_angle(angle=math.radians(50 if o.name in WARM else 25))
    o.data.uv_layers.new(name="UVMap")
    o.select_set(True)
bpy.context.view_layer.objects.active = pieces[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.001)
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(margin=0.001, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")
sc = bpy.context.scene
sc.render.engine, sc.cycles.device, sc.cycles.samples = "CYCLES", "CPU", 4
sc.render.threads_mode, sc.render.threads = "FIXED", 6
sc.view_settings.view_transform = "Standard"
sc.render.bake.margin = 4
images = {}
for channel in ("colour", "glow", "rough", "normal"):
    img = images[channel] = bpy.data.images.new(channel, SIZE, SIZE)
    img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"
    for m, source, shade, light, out, image in SKINS.values():
        image.image = img
        if channel == "normal":
            m.node_tree.links.new(shade.outputs[0], out.inputs[0])
        else:
            m.node_tree.links.new(source[channel], light.inputs[0])
    bpy.ops.object.bake(type="NORMAL" if channel == "normal" else "EMIT", use_clear=True)
    img.filepath_raw, img.file_format = f"{OUT}/{channel}.png", "PNG"
    img.save()
    print("BAKED", channel, flush=True)
for o in pieces:
    o.data.materials.clear()
rig = bones(bpy.data.objects["Wave"])
rig.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/effects.glb", export_format="GLB", use_selection=True, export_yup=True,
                          export_materials="NONE")

# one picture, all in a row, with the skin
look = bpy.data.materials.new("look")
look.use_nodes = True
tree = look.node_tree
face = tree.nodes["Principled BSDF"]
for channel, to in (("colour", "Base Color"), ("rough", "Roughness"), ("glow", "Emission Strength")):
    one = tree.nodes.new("ShaderNodeTexImage")
    one.image = images[channel]
    tree.links.new(one.outputs[0], face.inputs[to])
    if channel == "colour":
        tree.links.new(one.outputs[0], face.inputs["Emission Color"])
x = 0
for o in sorted(pieces, key=lambda o: o.name):
    o.data.materials.append(look)
    w = max(o.dimensions.x, 1)
    o.location = (x + w / 2, 0, 0)
    x += w + 0.6
    if o.name.startswith(("Crack", "Wave")):
        o.rotation_euler = Euler((math.radians(60), 0, 0))
        o.location.z = 5
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3
sun.rotation_euler = (0.7, 0.3, 0)
sc.collection.objects.link(sun)
sc.cycles.samples = 16
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = x + 1
cam.location = (x / 2, -60, 14)
cam.rotation_euler = (math.radians(80), 0, 0)
cam.data.clip_end = 500
sc.render.resolution_x, sc.render.resolution_y = 2800, 680
sc.render.filepath = f"{OUT}/effects.png"
bpy.ops.render.render(write_still=True)

"""The bodies of Golden Repair's effects: the plates of a painted vase and the gold between them, the porcelain that a
swing leaves in the air with its gold lining, a stream of liquid gold, crumbs and a drop.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/goldenrepair/effects.py -- <out> [pixels]
Writes effects.glb, glaze.glb, lining.glb, stream.glb (each of the last three has bones), five pictures of the one skin
and a picture of all pieces."""
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise
from mathutils.geometry import delaunay_2d_cdt

sys.path.insert(0, os.environ["SHAPELY"])
import shapely
from shapely import affinity
from shapely.geometry import MultiPoint, Point, Polygon, box
from shapely.ops import unary_union, voronoi_diagram

OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SIZE = int(more[0]) if more else 2048
os.makedirs(OUT, exist_ok=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
rng = random.Random(11)
AROUND = 1.7  # the painting is laid out flat: angle * AROUND across, height up
ROUND, HIGH = math.tau * AROUND, 6.0
RINGS, LONG = 20, 7.0


def curve(points, step=0.06):
    out = []
    for i in range(len(points) - 1):
        p, a, b, q = (np.array(points[k], float) for k in (max(i - 1, 0), i, i + 1, min(i + 2, len(points) - 1)))
        n = max(int(np.linalg.norm(b - a) / step), 1)
        out += [tuple(0.5 * (2 * a + (b - p) * t + (2 * p - 5 * a + 4 * b - q) * t * t + (3 * a - p - 3 * b + q) * t**3))
                for t in np.arange(n) / n]
    return out + [tuple(points[-1])]


# the vase ---------------------------------------------------------------------------------------------------------
SIDE = np.array(curve([(1.02, 0), (0.98, 0.3), (1.2, 0.9), (1.75, 1.9), (2.02, 2.9), (1.85, 3.75), (1.25, 4.45),
                       (0.86, 4.95), (0.9, 5.4), (1.24, 5.85), (1.3, 6.0)], 0.05))


def radius(z):
    return float(np.interp(z, SIDE[:, 1], SIDE[:, 0]))


def on_vase(s, z, out):
    a = s / AROUND - math.pi / 2  # s = 0 is the front, which looks along -Y here and along -Z in the game
    r = radius(z) + out
    return Vector((r * math.cos(a), r * math.sin(a), z))


def on_strip(x, y, out):
    return Vector((x, y, out * max(1 - (2 * x) ** 2, 0.15) if out > 0 else out))


def shaken(shape, much, at):
    """Moves every border point by a noise that is the same for both neighbours, so their edges still fit."""
    def move(p):
        out = []
        for x, y in p:
            q = Vector(at(x, y))
            n = noise.noise_vector(q * 1.6) * much + noise.noise_vector(q * 6.5) * much * 0.4
            out.append((x + n.x, y + n.y))
        return np.array(out)
    return shapely.transform(shapely.segmentize(shape, 0.09), move).buffer(0)


def round_the_vase(x, y):
    return (math.cos(x / AROUND) * AROUND, math.sin(x / AROUND) * AROUND, y)


def add(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def plate(name, shapes, place, thick, high=0.0, bevel=0.02, grid=0.32, gold=False, shift=0.0):
    """A shell over flat shapes: bent by `place`, its broken sides gold, its face with the painting's place in "plan"."""
    bm = bmesh.new()
    plan = bm.loops.layers.uv.new("plan")
    for shape in shapes:
        shape = shape.simplify(0.012).segmentize(grid * 1.3)  # a long straight side would cut across the round body
        points, edges = [], []
        for loop in [shape.exterior, *shape.interiors]:
            c = list(loop.coords)[:-1]
            s = len(points)
            points += c
            edges += [(s + i, s + (i + 1) % len(c)) for i in range(len(c))]
        x0, y0, x1, y1 = shape.bounds
        within = shape.buffer(-grid * 0.4)
        points += [(x, y) for x in np.arange(x0 + grid / 2, x1, grid) for y in np.arange(y0 + grid / 2, y1, grid)
                   if within.contains(Point(x, y))]
        v, _, faces, *_ = delaunay_2d_cdt([Vector(p) for p in points], edges, [], 1, 1e-5)
        faces = [f for f in faces if shape.contains(Point(*(sum((v[i] for i in f), Vector((0, 0))) / 3)))]
        top = [bm.verts.new(place(p.x, p.y, high)) for p in v]
        low = [bm.verts.new(place(p.x, p.y, high - thick)) for p in v]
        flat = {**{q: v[i] for i, q in enumerate(top)}, **{q: v[i] for i, q in enumerate(low)}}
        count = {}
        for f in faces:
            for one, slot in ((bm.faces.new([top[i] for i in f]), 0), (bm.faces.new([low[i] for i in f[::-1]]), 1)):
                one.material_index = 2 if gold else slot
                for corner in one.loops:
                    corner[plan].uv = ((flat[corner.vert].x + shift) / 20, flat[corner.vert].y / 20)
            for i in range(3):
                e = (f[i], f[(i + 1) % 3])
                count[e] = True
        for a, b in list(count):
            if (b, a) not in count:
                bm.faces.new((top[b], top[a], low[a], low[b])).material_index = 2
    bmesh.ops.delete(bm, geom=[x for x in bm.verts if not x.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = add(name, bm)
    for m, values in (("BEVEL", {"width": bevel, "segments": 1, "limit_method": "ANGLE", "angle_limit": 0.9}), ("TRIANGULATE", {})):
        one = ob.modifiers.new(m, m)
        for k, w in values.items():
            setattr(one, k, w)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = me
    return ob


sites = [((k + 0.5 * (row % 2) + rng.uniform(-0.2, 0.2)) * ROUND / n - ROUND / 2, z + rng.uniform(-0.25, 0.25))
         for row, (z, n) in enumerate(((0.55, 5), (1.9, 6), (3.3, 6), (5.0, 4))) for k in range(n)]
every = [(x + k * ROUND, z) for k in (-1, 0, 1) for x, z in sites]
cells = list(voronoi_diagram(MultiPoint(every), box(-2 * ROUND, -1, 2 * ROUND, HIGH + 1)).geoms)
whole = box(-2 * ROUND, 0, 2 * ROUND, HIGH)
PLATES = []
for at in sites:
    cell = next(c for c in cells if c.contains(Point(at)))
    PLATES.append((at, shaken(cell.intersection(whole), 0.17, round_the_vase).intersection(whole)))
gaps = box(-ROUND / 2, 0, ROUND / 2, HIGH).difference(unary_union(
    [affinity.translate(p.buffer(-0.05), k * ROUND, 0) for _, p in PLATES for k in (-1, 0, 1)]))
PLATES.sort(key=lambda p: p[0][1])
for i, (at, p) in enumerate(PLATES):
    front = abs(at[0]) < ROUND / 4
    p = max(getattr(p.buffer(-0.045), "geoms", [p.buffer(-0.045)]), key=lambda q: q.area)
    plate(f"Plate{i + 1:02d}{'F' if front else 'B'}", [p], on_vase, 0.12)
for i in range(5):
    for side, x0, x1 in (("F", -ROUND / 4, ROUND / 4), ("B", ROUND / 4, 3 * ROUND / 4)):
        both = unary_union([gaps, affinity.translate(gaps, ROUND, 0)])
        part = both.intersection(box(x0, i * HIGH / 5, x1, (i + 1) * HIGH / 5))
        plate(f"Seam{i + 1}{side}", [g for g in getattr(part, "geoms", [part]) if g.geom_type == "Polygon" and g.area > 0.004],
              on_vase, 0.13, 0.035, 0.025, gold=True)

# the porcelain of a swing ------------------------------------------------------------------------------------------
def wide(t):  # 0 at the tail, 1 at the head
    return (t / 0.7) ** 0.95 * ((1 - t) / 0.3) ** 0.41 if 0 < t < 1 else 0


T = np.linspace(0, 1, 70)
crescent = Polygon([(-0.5 + 0.06 + 0.9 * wide(t), LONG * (t - 0.5)) for t in T] +
                   [(-0.5 + 0.06 + 0.2 * math.sin(math.pi * t) ** 2 * (1 - t), LONG * (t - 0.5)) for t in T[::-1]]).buffer(0)
spots = [(rng.uniform(-0.5, 0.5), LONG * (k / 17 - 0.5) + rng.uniform(-0.15, 0.15)) for k in range(18)]
cells = voronoi_diagram(MultiPoint([(x * 1.6, y) for x, y in spots]), box(-3, -5, 3, 5)).geoms
glaze = []
for c in cells:
    c = shaken(affinity.scale(c, 1 / 1.6, 1, origin=(0, 0)), 0.05, lambda x, y: (x, y, 3)).buffer(-0.013).intersection(crescent.buffer(-0.02))
    glaze += [g for g in getattr(c, "geoms", [c]) if g.area > 0.01]
plate("Glaze", glaze, on_strip, 0.1, 0.075, 0.008, 0.2, shift=13)
plate("Lining", [crescent], on_strip, 0.075, 0.05, 0.008, 0.2, gold=True)

# crumbs: small pieces of the same bowl, and liquid gold
for i in range(3):
    n = 5 + i
    P = Polygon([(math.cos(k * math.tau / n + rng.uniform(-0.3, 0.3)) * rng.uniform(0.3, 0.5),
                  2.6 + i * 0.5 + math.sin(k * math.tau / n + rng.uniform(-0.3, 0.3)) * rng.uniform(0.35, 0.6)) for k in range(n)]).buffer(0)
    plate(f"Crumb{i + 1}", [P], on_vase, 0.11, 0, 0.018, 0.25, shift=1.6 + i * 2.2)


def poured(name, path, size, count):
    """A body of revolution along Y with uneven swellings, as liquid metal draws itself out."""
    bm = bmesh.new()
    rings = []
    for i in range(count + 1):
        t = i / count
        r, (x, z) = size(t), path(t)
        rings.append([bm.verts.new((x + r * math.cos(k * math.tau / 10), LONG * (t - 0.5), z + r * math.sin(k * math.tau / 10))) for k in range(10)])
    for a, b in zip(rings, rings[1:]):
        for k in range(10):
            bm.faces.new((a[k], a[(k + 1) % 10], b[(k + 1) % 10], b[k]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    for f in bm.faces:
        f.material_index = 2
    ob = add(name, bm)
    return ob


poured("Stream", lambda t: (0.13 * math.sin(t * 9), 0.13 * math.cos(t * 7)),
       lambda t: 0.3 * wide(t) * (1 + 0.45 * noise.noise(Vector((t * 13, 0, 4)))), 120)
drop = poured("Drop", lambda t: (0, 0), lambda t: 0.3 * math.sin(math.pi * t ** 1.9) ** 0.8, 22)
drop.data.transform(Matrix.Diagonal((1, 1.5 / LONG, 1, 1)))


def bones(ob):
    """Two bones a ring, inner (a) and outer (b). Every vertex hangs on the four around it, as far as it is from each."""
    rig = bpy.data.objects.new("Rig" + ob.name, bpy.data.armatures.new("Rig"))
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


# the painting -----------------------------------------------------------------------------------------------------
def stroke(points, w):
    P = curve([points[0], *points, points[-1]], 0.05)
    n = len(P) - 1
    r = [max(w * math.sin(math.pi * (i / n) ** 0.62) ** 0.8, 0.006) for i in range(n + 1)]
    return unary_union([Point(P[i]).buffer(r[i], 5).union(Point(P[i + 1]).buffer(r[i + 1], 5)).convex_hull for i in range(n)])


def scroll(x, z, size, turn, side=1, w=0.09, rounds=1.35, tail=None):
    P = [(x + size * (1 - 0.8 * t) * math.cos(turn + side * t * rounds * math.tau),
          z + size * (1 - 0.8 * t) * math.sin(turn + side * t * rounds * math.tau)) for t in np.linspace(0, 1, 15)]
    return stroke(([tail] if tail else []) + P, w)


def bar(z0, z1):
    return box(-ROUND, z0, ROUND, z1)


def leaf(x, z, w, h):
    """An upright leaf with a white border and a vein."""
    one = Polygon(curve([(x - w, z), (x - w * 0.9, z + h * 0.45), (x, z + h)]) + curve([(x, z + h), (x + w * 0.9, z + h * 0.45), (x + w, z)]))
    return one.difference(one.buffer(-0.04)).union(one.buffer(-0.085).difference(box(x - 0.018, z, x + 0.018, z + h * 0.8)))


solid, lines = [bar(0.0, 0.16), bar(3.98, 4.42), bar(5.72, 5.9)], [bar(1.0, 1.04), bar(1.1, 1.18), bar(3.84, 3.9), bar(4.5, 4.55), bar(5.6, 5.64)]
lines += [leaf(-ROUND / 2 + (k + 0.5) * ROUND / 16, 0.22, ROUND / 34, 0.72) for k in range(16)]
lines += [leaf(-ROUND / 2 + (k + 0.5) * ROUND / 14, 4.6, ROUND / 30, 0.95) for k in range(14)]
for k in range(5):
    x = -ROUND / 2 + (k + 0.5) * ROUND / 5
    lines += [scroll(x, 2.55, 0.52, 2.6, -1, 0.11, 1.45, (x - 0.95, 1.75)), scroll(x + 0.86, 3.1, 0.3, 0.4, 1, 0.07, 1.3, (x + 0.3, 3.35)),
              scroll(x + 0.75, 1.85, 0.27, 1.2, 1, 0.065, 1.3, (x + 0.25, 1.5)), scroll(x - 0.55, 3.2, 0.2, 3.4, 1, 0.05),
              stroke([(x + 0.35, 2.2), (x + 0.85, 2.4), (x + 1.25, 2.3)], 0.055), *(Point(x + a, b).buffer(r) for a, b, r in ((-0.62, 2.2, 0.06), (0.62, 2.72, 0.05), (-0.2, 1.45, 0.045)))]
curls = [Point(-ROUND / 2 + k * ROUND / 26, 3.98).buffer(r).difference(Point(-ROUND / 2 + k * ROUND / 26, 3.98).buffer(r - 0.035)) for k in range(27) for r in (0.36, 0.22)]
away = lambda shape: affinity.translate(shape, 13, 3.5)  # the strip's own place on the sheet
outer = Polygon([(-0.44 + 0.9 * wide(t) - 0.16 * min(wide(t) * 3, 1), LONG * (t - 0.5)) for t in T] + [(2, LONG / 2), (2, -LONG / 2)]).buffer(0)
lines += [away(stroke([(-0.42 + 0.5 * q * wide(t), LONG * (t - 0.5)) for t in np.linspace(a, b, 9)], w))
          for q, a, b, w in ((0.35, 0.12, 0.8, 0.035), (0.7, 0.3, 0.9, 0.05), (1.05, 0.42, 0.93, 0.03), (0.15, 0.4, 0.97, 0.025))]
solid.append(away(outer))
curls += [away(Point(-0.44 + 0.9 * wide(t), LONG * (t - 0.5)).buffer(r).difference(Point(-0.44 + 0.9 * wide(t), LONG * (t - 0.5)).buffer(r - 0.022))) for t in np.arange(0.2, 0.97, 0.034) for r in (0.13, 0.08)]

DOTS = 130  # pixels a stud; the sheet is 20 studs wide and starts at (-ROUND / 2, 0)
W, H = int(16.4 * DOTS), int(7.1 * DOTS)
gx, gy = np.meshgrid((np.arange(W) + 0.5) / DOTS - ROUND / 2, (np.arange(H) + 0.5) / DOTS)


print("PIECE shapes done", flush=True)


def ink(shapes, soft=0.012):
    """How much of each pixel a shape covers, with a soft border."""
    shape = unary_union([s.buffer(0) for s in shapes])
    shapely.prepare(shape)
    out = shapely.contains_xy(shape, gx, gy).astype(float)
    border = shape.boundary
    rim = border.buffer(soft)
    shapely.prepare(border)
    shapely.prepare(rim)
    near = shapely.contains_xy(rim, gx, gy)
    d = shapely.distance(border, shapely.points(gx[near], gy[near]))
    out[near] = 0.5 + np.where(out[near] > 0, d, -d) / soft / 2
    return out[..., None]


white, blue, deep, pale = (np.array(c) for c in ((0.68, 0.665, 0.61), (0.02, 0.06, 0.36), (0.008, 0.022, 0.19), (0.07, 0.17, 0.6)))
sheet = np.ones((H, W, 3)) * white
brush = ink(lines)
sheet = sheet * (1 - brush) + blue * brush
fill, curl = ink(solid), ink(curls)
sheet = sheet * (1 - fill) + (deep * (1 - 0.75 * curl) + pale * 0.75 * curl) * fill
paint = bpy.data.images.new("paint", W, H, float_buffer=True)
paint.colorspace_settings.name = "Non-Color"
paint.pixels.foreach_set(np.dstack([sheet, np.ones((H, W))]).astype(np.float32).ravel())
paint.pack()


def skin(kind):
    m = bpy.data.materials.new(kind)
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

    def flat(v):
        one = node("Value")
        one.outputs[0].default_value = v
        return one.outputs[0]

    def span(v, a, b, c, d):
        one = node("MapRange")
        link(v, one.inputs[0])
        for i, q in enumerate((a, b, c, d)):
            one.inputs[i + 1].default_value = q
        return one.outputs[0]

    space = node("TexCoord").outputs["Object"]
    fine = node("TexNoise", Scale=2.6 if kind == "gold" else 1.6, Detail=3)
    link(space, fine.inputs["Vector"])
    colour = node("Mix", data_type="RGBA", blend_type="MULTIPLY")
    colour.inputs[0].default_value = 1
    if kind == "gold":
        colour.inputs[6].default_value = (0.95, 0.58, 0.17, 1)
        link(span(fine.outputs[0], 0.35, 0.65, 0.72, 1.1), colour.inputs[7])
        glow, rough, metal = flat(1), span(fine.outputs[0], 0.3, 0.7, 0.2, 0.36), flat(1)
    else:
        if kind == "painted":
            uv = node("UVMap", uv_map="plan")
            move = node("Mapping", vector_type="POINT")
            move.inputs["Location"].default_value = (ROUND / 2 * DOTS / W, 0, 0)
            move.inputs["Scale"].default_value = (20 * DOTS / W, 20 * DOTS / H, 1)
            link(uv.outputs[0], move.inputs[0])
            image = node("TexImage", image=paint, extension="REPEAT")
            link(move.outputs[0], image.inputs[0])
            link(image.outputs[0], colour.inputs[6])
        else:
            colour.inputs[6].default_value = (*white, 1)
        cells = node("TexVoronoi", feature="DISTANCE_TO_EDGE", Scale=3.4)
        link(space, cells.inputs["Vector"])
        shade = node("Math", operation="MULTIPLY")
        link(span(cells.outputs["Distance"], 0, 0.016, 0.72, 1), shade.inputs[0])
        link(span(fine.outputs[0], 0.35, 0.65, 0.88, 1.04), shade.inputs[1])
        link(shade.outputs[0], colour.inputs[7])
        glow, rough, metal = flat(0), span(fine.outputs[0], 0.3, 0.7, 0.12, 0.24), flat(0)
    bump = node("Bump", Strength=0.35 if kind == "gold" else 0.1, Distance=0.05)
    link(fine.outputs[0], bump.inputs["Height"])
    shade = node("BsdfDiffuse")
    link(bump.outputs[0], shade.inputs["Normal"])
    light, out, image = node("Emission"), node("OutputMaterial"), node("TexImage")
    link(light.outputs[0], out.inputs[0])
    n.active = image
    return m, {"colour": colour.outputs[2], "glow": glow, "rough": rough, "metal": metal}, shade, light, out, image


print("PIECE painting done", flush=True)
SKINS = [skin(k) for k in ("painted", "plain", "gold")]
pieces = [o for o in bpy.data.objects if o.type == "MESH"]
for o in pieces:
    kept = [p.material_index for p in o.data.polygons]  # before the clear, which sets them all to 0
    o.data.materials.clear()
    for s in SKINS:
        o.data.materials.append(s[0])
    o.data.polygons.foreach_set("material_index", kept)
    o.data.shade_smooth()
    o.data.set_sharp_from_angle(angle=math.radians(35))
    o.data.uv_layers.active = o.data.uv_layers.new(name="UVMap")
    o.data.uv_layers["UVMap"].active_render = True
    o.select_set(True)
    count = len(o.data.polygons)
    assert count < 10000, o.name
    print("PIECE", o.name, count, [round(v, 2) for v in o.dimensions])
bpy.context.view_layer.objects.active = pieces[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.001)
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(margin=0.0015, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")
sc = bpy.context.scene
sc.render.engine, sc.cycles.device, sc.cycles.samples = "CYCLES", "CPU", 4
sc.render.threads_mode, sc.render.threads = "FIXED", 4
sc.view_settings.view_transform = "Standard"
sc.render.bake.margin = 4
images = {}
for channel in ("colour", "glow", "rough", "metal", "normal"):
    img = images[channel] = bpy.data.images.new(channel, SIZE, SIZE)
    img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"
    for m, source, shade, light, out, image in SKINS:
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
    o.data.uv_layers.remove(o.data.uv_layers["plan"]) if "plan" in o.data.uv_layers else None


def write(name, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", use_selection=True, export_yup=True, export_materials="NONE")


soft = {"Glaze": "glaze", "Lining": "lining", "Stream": "stream"}
write("effects", [o for o in pieces if o.name not in soft])
for piece, name in soft.items():
    write(name, [bpy.data.objects[piece], bones(bpy.data.objects[piece])])

# one picture: the vase whole and with its plates apart, the strips, the small pieces
look = bpy.data.materials.new("look")
look.use_nodes = True
tree = look.node_tree
face = tree.nodes["Principled BSDF"]
for channel, to in (("colour", "Base Color"), ("rough", "Roughness"), ("metal", "Metallic")):
    one = tree.nodes.new("ShaderNodeTexImage")
    one.image = images[channel]
    tree.links.new(one.outputs[0], face.inputs[to])
for o in pieces:
    o.data.materials.append(look)
    if o.name.startswith("Plate"):
        far = o.copy()
        sc.collection.objects.link(far)
        way = sum((Vector(c) for c in o.bound_box), Vector()) / 8
        far.location = Vector((way.x, way.y, 0)) * 0.55 + Vector((7.5, 0, 0))
row = 12.5
for name in ("Glaze", "Lining", "Stream"):
    o = bpy.data.objects[name]
    o.parent.rotation_euler = Euler((math.radians(90), 0, 0))
    o.parent.location = (row, 0, 3.2)
    row += 1.6
for name in ("Crumb1", "Crumb2", "Crumb3", "Drop"):
    o = bpy.data.objects[name]
    o.location = Vector((row, 0, 1 if name == "Drop" else 0))
    row += 1.5
world = sc.world or bpy.data.worlds.new("w")
sc.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.42, 0.5, 1)
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3
sun.rotation_euler = (0.8, 0.4, 0)
sc.collection.objects.link(sun)
sc.cycles.samples = 12
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = 27
cam.location = (9.5, -40, 9.5)
cam.rotation_euler = (math.radians(81), 0, 0)
sc.render.resolution_x, sc.render.resolution_y = 1900, 640
sc.render.filepath = f"{OUT}/effects.png"
bpy.ops.render.render(write_still=True)
print("DONE")

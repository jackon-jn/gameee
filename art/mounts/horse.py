"""Builds the horse mount: one rigged mesh and one picture per coat.

    Blender -b -P art/mounts/horse.py -- <picture folder> [quick] [out=<export folder>]

Writes art/export/horse.glb, horse_<coat>.png and horse.blend (for asset_check), src/shared/HorseBones.luau, and renders to
<picture folder>. Unit = stud, floor at y = 0, facing -Z, +X right (Roblox axes). The body is a smooth union of rounded
cones, as for the ability creatures. Only the +X half is built and unwrapped: the other half is its mirror image and shares
the picture. `quick` skips the renders.
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(HERE, "..", "abilities", "creatures"))
import build as k  # noqa: E402

OUT = k.OUT
EXPORT = next((a[4:] for a in sys.argv if a.startswith("out=")), os.path.join(ROOT, "art", "export"))
BODY_FACES = 2900
SIZE = 512
METRE = 0.28  # a Roblox stud in the metres of a GLB
HIDE, HOOF, HAIR, CLOTH, LEATHER, METAL, EYE = range(7)


def at(f, y, x=0.0):
    """forward, up, right"""
    return np.array((x, y, -f), float)


# ---------------------------------------------------------------- body


def skeleton():
    c = k.Creature()
    c.bone("Root", None, at(0, 0))
    c.bone("Hips", "Root", at(-1.75, 3.95))
    c.bone("Loin", "Hips", at(-0.8, 4.0))
    c.bone("Chest", "Loin", at(0.8, 3.95))
    c.bone("Neck", "Chest", at(1.7, 4.3))
    c.bone("Head", "Neck", at(3.0, 6.1))
    for i, (f, y) in enumerate(((-2.65, 4.45), (-3.05, 3.4))):
        c.bone(f"Tail{i + 1}", "Hips" if i == 0 else f"Tail{i}", at(f, y))
    for side, x in (("L", -1), ("R", 1)):
        c.bone("Ear" + side, "Head", at(3.02, 6.5, 0.2 * x))
        c.bone("Shoulder" + side, "Chest", at(1.75, 3.4, 0.55 * x))
        c.bone("Elbow" + side, "Shoulder" + side, at(1.28, 2.85, 0.6 * x))
        c.bone("Wrist" + side, "Elbow" + side, at(1.5, 1.58, 0.55 * x))
        c.bone("Paw" + side, "Wrist" + side, at(1.62, 0.3, 0.55 * x))
        c.bone("Hip" + side, "Hips", at(-1.75, 3.55, 0.45 * x))
        c.bone("Knee" + side, "Hip" + side, at(-1.2, 2.75, 0.6 * x))
        c.bone("Hock" + side, "Knee" + side, at(-2.1, 1.8, 0.55 * x))
        c.bone("Toe" + side, "Hock" + side, at(-1.82, 0.3, 0.55 * x))
    return c


def flesh(c):
    # trunk: deep girth, tucked flank, round croup, a dip where the saddle lies
    c.cone("Loin", at(-0.8, 3.92), at(0.5, 3.78), 0.92, 1.0, 0.3, 0.92)
    c.cone("Chest", at(0.6, 3.76), at(1.4, 3.82), 1.02, 0.92, 0.3, 0.84)
    c.cone("Chest", at(0.95, 4.62), at(1.5, 4.72), 0.42, 0.4, 0.3, 0.6)  # withers
    c.cone("Chest", at(1.7, 3.6), at(1.9, 4.05), 0.56, 0.54, 0.3, 0.95)  # breast
    c.cone("Hips", at(-1.95, 4.12), at(-1.1, 4.2), 0.76, 0.7, 0.3, 1.02)
    c.cone("Tail1", at(-2.45, 4.48), at(-2.85, 4.25), 0.2, 0.13, 0.18)
    # neck: heavy at the shoulder, arched crest, clean throat
    c.cone("Neck", at(1.6, 4.25), at(2.35, 5.2), 0.8, 0.6, 0.3, 0.56)
    c.cone("Neck", at(2.35, 5.2), at(2.95, 6.05), 0.6, 0.42, 0.25, 0.58)
    c.cone("Neck", at(1.75, 5.05), at(2.6, 6.15), 0.3, 0.24, 0.3, 0.55)
    # head: broad brow, big flat cheek, dished nose, square muzzle
    c.cone("Head", at(3.05, 6.15), at(3.5, 5.85), 0.4, 0.37, 0.15, 0.78)
    c.cone("Head", at(3.45, 5.85), at(4.2, 4.98), 0.31, 0.2, 0.16, 0.8)
    c.cone("Head", at(4.2, 4.96), at(4.34, 4.8), 0.23, 0.2, 0.1, 0.95)
    c.cone("Head", at(3.3, 5.5), at(4.05, 4.72), 0.2, 0.14, 0.14, 0.8)
    for x in (-1, 1):
        side = "L" if x < 0 else "R"
        c.cone("Head", at(3.18, 5.72, 0.17 * x), at(3.4, 5.55, 0.17 * x), 0.34, 0.25, 0.08, 0.42)  # cheek
        c.cone("Head", at(3.42, 6.07, 0.22 * x), at(3.62, 5.92, 0.21 * x), 0.13, 0.1, 0.08)  # brow bone
        c.cone("Head", at(4.36, 4.95, 0.11 * x), at(4.42, 4.88, 0.11 * x), 0.09, 0.08, 0.06)  # nostril
        c.cone("Ear" + side, at(3.02, 6.45, 0.2 * x), at(3.06, 6.78, 0.25 * x), 0.13, 0.11, 0.06, 0.8)
        c.cone("Ear" + side, at(3.06, 6.78, 0.25 * x), at(3.16, 7.05, 0.23 * x), 0.11, 0.02, 0.04, 0.8)
        c.cone("Chest", at(2.0, 3.45, 0.32 * x), at(1.8, 3.25, 0.4 * x), 0.42, 0.34, 0.14, 0.85)  # breast muscle
        # fore leg
        c.cone("Shoulder" + side, at(1.35, 4.35, 0.42 * x), at(1.8, 3.4, 0.58 * x), 0.42, 0.42, 0.16, 0.6)
        c.cone("Shoulder" + side, at(1.75, 3.35, 0.58 * x), at(1.25, 2.95, 0.62 * x), 0.42, 0.36, 0.14, 0.75)
        c.cone("Elbow" + side, at(1.32, 2.85, 0.6 * x), at(1.48, 1.78, 0.55 * x), 0.34, 0.18, 0.1, 0.9)
        c.cone("Wrist" + side, at(1.51, 1.62, 0.55 * x), at(1.51, 1.5, 0.55 * x), 0.19, 0.17, 0.08)
        c.cone("Wrist" + side, at(1.48, 1.5, 0.55 * x), at(1.48, 0.7, 0.55 * x), 0.135, 0.125, 0.08)
        c.cone("Wrist" + side, at(1.46, 0.62, 0.55 * x), at(1.5, 0.6, 0.55 * x), 0.16, 0.15, 0.07)
        c.cone("Wrist" + side, at(1.5, 0.58, 0.55 * x), at(1.62, 0.36, 0.55 * x), 0.135, 0.17, 0.06)
        # hind leg
        c.cone("Hips", at(-2.05, 4.05, 0.38 * x), at(-2.1, 3.45, 0.46 * x), 0.6, 0.5, 0.3, 0.72)  # buttock
        c.cone("Hip" + side, at(-1.7, 3.75, 0.45 * x), at(-1.5, 2.95, 0.58 * x), 0.78, 0.52, 0.2, 0.6)
        c.cone("Knee" + side, at(-1.2, 2.85, 0.6 * x), at(-1.45, 2.55, 0.6 * x), 0.36, 0.34, 0.14, 0.75)
        c.cone("Knee" + side, at(-1.45, 2.6, 0.6 * x), at(-2.02, 1.9, 0.55 * x), 0.38, 0.19, 0.12, 0.8)
        c.cone("Hock" + side, at(-2.05, 1.82, 0.55 * x), at(-2.08, 1.65, 0.55 * x), 0.2, 0.17, 0.08)
        c.cone("Hock" + side, at(-2.2, 1.98, 0.55 * x), at(-2.16, 1.7, 0.55 * x), 0.1, 0.1, 0.08)  # point of hock
        c.cone("Hock" + side, at(-2.07, 1.62, 0.55 * x), at(-1.98, 0.7, 0.55 * x), 0.145, 0.13, 0.08)
        c.cone("Hock" + side, at(-2.0, 0.62, 0.55 * x), at(-1.96, 0.6, 0.55 * x), 0.165, 0.155, 0.07)
        c.cone("Hock" + side, at(-1.96, 0.58, 0.55 * x), at(-1.84, 0.36, 0.55 * x), 0.14, 0.17, 0.06)


# ---------------------------------------------------------------- closed pieces laid on the body


def onto(c, p, off=0.0):
    p = np.array(p, float)
    for _ in range(6):
        p = p - k.gradient(c, p) * (k.field(c, p) - off)[..., None]
    return p


def dense(points, n):
    points = np.array(points, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    t = np.linspace(0, s[-1], n)
    return np.stack([np.interp(t, s, points[:, i]) for i in range(3)], -1)


def ribbon(c, points, n, width, thick, closed=False):
    """a strap laid on the body along `points`"""
    path = onto(c, dense(points, n + closed))[: n if closed else None]
    ahead = (np.roll(path, -1, 0) - np.roll(path, 1, 0)) if closed else np.gradient(path, axis=0)
    ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
    up = k.gradient(c, path)
    side = np.cross(ahead, up)
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    ring = [path + up * o + side * s * width / 2 for o, s in ((thick, -1), (thick, 1), (-0.04, 1), (-0.04, -1))]
    verts = np.stack(ring, 1).reshape(-1, 3)
    faces = []
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for s in range(4):
            a, b, d, e = i * 4 + s, i * 4 + (s + 1) % 4, j * 4 + (s + 1) % 4, j * 4 + s
            faces += [(a, b, d), (a, d, e)]
    if not closed:
        e = (n - 1) * 4
        faces += [(0, 2, 1), (0, 3, 2), (e, e + 1, e + 2), (e, e + 2, e + 3)]
    return piece(verts, faces)


def shell(c, fs, angles, off, middle=4.0):
    """a pad wrapped over the back: `off(u, v)` is its height above the body for u, v in 0..1 (front to back, side to side)"""
    rows, cols = len(fs), len(angles)
    r = np.linspace(0.2, 2.4, 260)
    outer, inner, marks = [], [], []
    for i, f in enumerate(fs):
        for j, a in enumerate(angles):
            a = a(i / (rows - 1)) if callable(a) else a
            way = np.array([math.sin(a), math.cos(a), 0])
            d = k.field(c, at(f, middle) + r[:, None] * way)
            u, v = i / (rows - 1), j / (cols - 1)
            for into, o in ((outer, off(u, v)), (inner, -0.06)):
                last = np.nonzero(d < o)[0][-1]
                into.append(at(f, middle) + r[last] * way)
            marks.append((u, v))
    verts, faces, n = np.array(outer + inner), [], rows * cols
    for i in range(rows - 1):
        for j in range(cols - 1):
            a, b, d, e = i * cols + j, i * cols + j + 1, (i + 1) * cols + j + 1, (i + 1) * cols + j
            faces += [(a, b, d), (a, d, e), (a + n, d + n, b + n), (a + n, e + n, d + n)]
    rim = [(0, j) for j in range(cols)] + [(i, cols - 1) for i in range(1, rows)]
    rim += [(rows - 1, j) for j in range(cols - 2, -1, -1)] + [(i, 0) for i in range(rows - 2, 0, -1)]
    rim = [i * cols + j for i, j in rim]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        faces += [(b, a, a + n), (b, a + n, b + n)]
    return piece(verts, faces, np.array(marks + [(0, 0)] * n))


def piece(verts, faces, marks=None):
    """a closed piece with its faces outward; marks: two numbers a point for the painter"""
    v, f = np.array(verts, float), np.array(faces)
    a, b, c = (v[f[:, i]] for i in range(3))
    if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() < 0:
        f = f[:, ::-1]
    return v, f, np.zeros((len(v), 2)) if marks is None else marks


def lock(points, widths, side, flat, sides=6, shade=0.5):
    """a tongue of hair; its marks are how far along it a point is, and the shade of the lock"""
    path = dense(points, len(widths))
    v, f, _, col = k.tube(path, widths, side, flat, sides, lambda t: (t, shade, 0))
    return piece(v, f, col[:, :2])


def hoof(f, x):
    n = 8
    rings = ((0.0, 0.05, 0.27), (0.03, 0.06, 0.285), (0.36, -0.03, 0.2), (0.4, -0.04, 0.17))
    verts = []
    for y, fwd, r in rings:
        verts += [at(f + fwd + math.cos(2 * math.pi * s / n) * r * 1.06, y, x + math.sin(2 * math.pi * s / n) * r) for s in range(n)]
    faces = []
    for i in range(len(rings) - 1):
        for s in range(n):
            a, b = i * n + s, i * n + (s + 1) % n
            faces += [(a, b, b + n), (a, b + n, a + n)]
    top = (len(rings) - 1) * n
    for s in range(1, n - 1):
        faces += [(0, s + 1, s), (top, top + s, top + s + 1)]
    return piece(verts, faces)


EYE_AT = at(3.5, 5.88, 0.29)


def pieces(c):
    """[(points, faces, marks), look, bone or None]: None weighs a piece like the body under it"""
    out = []
    for f, bone in ((1.6, "Paw"), (-1.86, "Toe")):
        out.append((hoof(f, 0.55), HOOF, bone + "R"))
    out.append((piece(*k.ball(EYE_AT, (0.055, 0.1, 0.12), (0, 0, 0), 4, 8)[:2]), EYE, "Head"))
    # mane: overlapping locks from the poll to the withers, falling to both sides
    crest = [(3.0, 6.6), (2.75, 6.52), (2.5, 6.3), (2.27, 6.02), (2.05, 5.72), (1.83, 5.42), (1.62, 5.16), (1.4, 5.02)]
    for i, (f, y) in enumerate(crest):
        long = (0.72, 1.0, 0.9, 1.22, 1.0, 1.15, 0.82, 0.62)[i]
        lean = (0.0, 0.1, -0.05, 0.08, -0.06, 0.1, 0.0, 0.05)[i]
        root = onto(c, [at(f, y, 0.03)], 0.05)[0]
        fall = onto(c, [at(f - 0.1, y - long * 0.35, 0.4), at(f - 0.14 - lean, y - long * 0.75, 0.5)], 0.09)
        end = fall[1] + at(-0.1 - lean * 2, -0.36, 0.05)
        path = [root, onto(c, [at(f - 0.03, y, 0.2)], 0.1)[0], fall[0], fall[1], end]
        out.append((lock(path, (0.15, 0.23, 0.24, 0.2, 0.12, 0.0), (1, 0.3, 0), 0.4, 4, 0.25 + 0.5 * (i % 3) / 2), HAIR, None))
    brow = [at(3.05, 6.62, 0.05), at(3.35, 6.5, 0.08), at(3.62, 6.18, 0.1), at(3.8, 5.8, 0.06)]
    out.append((lock(brow, (0.12, 0.15, 0.11, 0.0), (1, 0, 0), 0.8, 5, 0.4), HAIR, "Head"))
    # tail: a full switch, longest in the middle
    for x, low, back, wide, shade in ((0.02, 1.0, 0.0, 0.24, 0.6), (0.16, 1.35, 0.06, 0.2, 0.3), (0.12, 1.7, -0.14, 0.17, 0.8)):
        path = [at(-2.6, 4.5, x * 0.4), at(-2.95 + back, 4.2, x), at(-3.12 + back, 3.4, x * 1.4), at(-3.18 + back, 2.4, x * 1.5), at(-3.05 + back, low, x)]
        out.append((lock(path, (0.12, 0.19, wide, wide * 1.12, wide * 0.8, 0.0), (1, 0, 0), 1.0, 6, shade), HAIR, "tail"))
    # tack
    wrap = lambda deg, n: [math.radians(x) for x in np.linspace(-deg, deg, n)]
    out.append((shell(c, np.linspace(0.92, -1.05, 6), wrap(66, 11), lambda u, v: 0.05), CLOTH, "Loin"))
    seat = lambda u, v: 0.12 + (0.08 * max(0, 1 - u / 0.35) + 0.13 * max(0, (u - 0.55) / 0.45)) * math.cos((v - 0.5) * math.pi)
    out.append((shell(c, np.linspace(0.78, -0.72, 8), wrap(33, 7), seat), LEATHER, "Loin"))
    out.append((shell(c, np.linspace(0.62, -0.28, 4), wrap(60, 9), lambda u, v: 0.1), LEATHER, "Loin"))
    around = [at(0.42, 3.9) + 1.3 * np.array([math.sin(a), math.cos(a), 0]) for a in np.linspace(0, 2 * math.pi, 25)]
    out.append((ribbon(c, around, 14, 0.17, 0.045, True), LEATHER, "Loin"))
    collar = [at(0.8, 4.35, -1.0), at(1.5, 3.95, -1.0), at(2.2, 3.7, -0.7), at(2.6, 3.62, 0), at(2.2, 3.7, 0.7), at(1.5, 3.95, 1.0), at(0.8, 4.35, 1.0)]
    out.append((ribbon(c, collar, 13, 0.13, 0.04), LEATHER, None))
    stud = onto(c, [at(2.6, 3.62, 0)], 0.05)[0]
    out.append((piece(*k.ball(stud, (0.13, 0.13, 0.06), (0, 0, 0), 3, 8)[:2]), METAL, "Chest"))
    way = np.array((0, -0.76, -0.65))  # down the nose
    across = np.cross(way, (1, 0, 0))
    ring = lambda f, y: [at(f, y) + 0.55 * (np.array([math.cos(a), 0, 0]) + across * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 17)]
    out.append((ribbon(c, ring(3.86, 5.22), 10, 0.09, 0.03, True), LEATHER, "Head"))
    out.append((ribbon(c, ring(3.24, 6.0), 10, 0.09, 0.03, True), LEATHER, "Head"))
    out.append((ribbon(c, [at(3.35, 6.0, 0.4), at(3.6, 5.5, 0.4), at(3.98, 4.98, 0.4)], 5, 0.08, 0.03), LEATHER, "Head"))
    bit = onto(c, [at(4.02, 4.9, 0.4)], 0.03)[0]
    out.append((piece(*k.ball(bit, (0.045, 0.09, 0.09), (0, 0, 0), 3, 6)[:2]), METAL, "Head"))
    rein = [bit + (0.03, 0, 0), at(3.55, 4.85, 0.42), at(2.75, 4.85, 0.6), at(2.0, 4.95, 0.52), at(1.4, 5.06, 0.3), at(1.2, 5.16, 0.0)]
    out.append((lock(rein, (0.03,) * 8, (0, 1, 0), 1.0, 4), LEATHER, None))
    return out


# ---------------------------------------------------------------- one half, unwrapped, then mirrored


def half(c):
    """the +X half as one mesh with a picture layout: points, faces, uv per corner, look per face, marks and bone rule per point"""
    v, f, _ = k.skin(c, 0.05, BODY_FACES, True)
    parts = [((v, f, np.zeros((len(v), 2))), HIDE, None)] + pieces(c)
    bm = bmesh.new()
    look = bm.faces.layers.int.new("look")
    which = bm.verts.layers.int.new("which")
    mark = [bm.verts.layers.float.new("mark0"), bm.verts.layers.float.new("mark1")]
    for number, ((pv, pf, pm), paint, _) in enumerate(parts):
        made = [bm.verts.new(p) for p in pv]
        for q, m in zip(made, pm):
            q[which] = number
            q[mark[0]], q[mark[1]] = float(m[0]), float(m[1])
        for t in pf:
            bm.faces.new([made[i] for i in t])[look] = paint
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4, plane_co=(0, 0, 0), plane_no=(-1, 0, 0), clear_outer=True)
    for q in bm.verts:
        if q.co.x < 2e-3:
            q.co.x = 0
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.dissolve_degenerate(bm, dist=2e-3, edges=bm.edges[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    slim_body(bm, look, BODY_FACES // 2)
    flat = [t for t in bm.faces if all(q.co.x == 0 for q in t.verts)]  # a wall on the mirror plane would be inside the horse
    bmesh.ops.delete(bm, geom=flat, context="FACES")
    me = bpy.data.meshes.new("half")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("half", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    me.uv_layers.new(name="uv")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(74), island_margin=0.006, area_weight=0.6, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    me.polygons.foreach_set("select", folded(me))  # a patch that folds over itself is cut there
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(30), island_margin=0.006, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    on = np.array([d.value for d in me.attributes["look"].data])
    buried = (on != HIDE) & (k.field(c, np.array([tuple(q.center) for q in me.polygons])) < -0.02)
    me.polygons.foreach_set("select", ~buried)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.004, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    n, m = len(me.vertices), len(me.polygons)
    points = np.array([tuple(q.co) for q in me.vertices])
    faces = np.array([tuple(p.vertices) for p in me.polygons])
    uv = np.array([tuple(d.uv) for d in me.uv_layers["uv"].data]).reshape(m, 3, 2)
    uv[buried] = 0.001  # faces inside the body are never seen: they get no room in the picture
    looks = np.array([d.value for d in me.attributes["look"].data])
    whose = np.array([d.value for d in me.attributes["which"].data])
    marks = np.stack([[d.value for d in me.attributes[a].data] for a in ("mark0", "mark1")], -1)
    left = folded(me) & ~buried
    bpy.data.objects.remove(ob)
    return points, faces, uv, looks, whose, marks, [p[2] for p in parts], left


def folded(me):
    """the triangles that share picture pixels with another one"""
    size = 1024
    uv = np.array([tuple(d.uv) for d in me.uv_layers["uv"].data]).reshape(-1, 3, 2) * size - 0.5
    owner, twice = np.full((size, size), -1), np.zeros(len(uv), bool)
    for t, q in enumerate(uv):
        lo, hi = np.maximum(np.floor(q.min(0)).astype(int), 0), np.minimum(np.ceil(q.max(0)).astype(int) + 1, size)
        ys, xs = np.mgrid[lo[1] : hi[1], lo[0] : hi[0]]
        side = [(b[0] - a[0]) * (ys - a[1]) - (b[1] - a[1]) * (xs - a[0]) for a, b in zip(q, np.roll(q, -1, 0))]
        inside = np.all([d > 0.7 for d in side], 0) | np.all([d < -0.7 for d in side], 0)
        mine = owner[lo[1] : hi[1], lo[0] : hi[0]]
        twice[t] = (mine[inside] >= 0).any()
        mine[inside] = t
    return twice


def slim_body(bm, look, want):
    """bisecting adds slivers along the mirror plane: collapse the shortest of them"""
    while sum(t[look] == HIDE for t in bm.faces) > want:
        rim = [e for e in bm.edges if e.link_faces and all(t[look] == HIDE for t in e.link_faces) and all(q.co.x == 0 for q in e.verts)]
        e = min(rim, key=lambda e: e.calc_length(), default=None)
        if e is None or e.calc_length() > 0.08:
            return
        bmesh.ops.collapse(bm, edges=[e])


def weights(c, points, whose, rules):
    names = list(c.bones)
    bones, w = k.weigh(c, points)
    tail = [names.index(f"Tail{i}") for i in (1, 2)]
    top = c.bones["Tail1"][1][1]
    for i, rule in enumerate(rules):
        mine = whose == i
        if rule is None:
            continue
        bones[mine], w[mine] = 0, 0
        if rule == "tail":
            y = points[mine, 1]
            second = np.clip((top - 0.4 - y) / 1.2, 0, 1)
            bones[mine, :2] = tail
            w[mine, :2] = np.stack([1 - second, second], -1)
        else:
            bones[mine, 0], w[mine, 0] = names.index(rule), 1
    return names, bones, w


def whole(c, parts):
    """both halves as a Blender object with vertex groups; the seam points are shared"""
    points, faces, uv, looks, whose, marks, rules, _ = parts
    names, bones, w = weights(c, points, whose, rules)
    other = [names.index(n[:-1] + ("L" if n[-1] == "R" else "R")) if n[-1] in "LR" and n[:-1] + "L" in names else i for i, n in enumerate(names)]
    seam = points[:, 0] == 0
    twin = np.where(seam, np.arange(len(points)), len(points) + np.cumsum(~seam) - 1)
    allpoints = np.concatenate([points, points[~seam] * (-1, 1, 1)])
    allfaces = np.concatenate([faces, twin[faces][:, ::-1]])
    alluv = np.concatenate([uv, uv[:, ::-1]])
    me = bpy.data.meshes.new("Horse")
    me.from_pydata([(p[0], -p[2], p[1]) for p in allpoints], [], [tuple(int(i) for i in t) for t in allfaces])
    layer = me.uv_layers.new(name="uv")
    layer.data.foreach_set("uv", alluv.reshape(-1))
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(52))
    me.validate()
    ob = bpy.data.objects.new("Horse", me)
    bpy.context.scene.collection.objects.link(ob)
    groups = [ob.vertex_groups.new(name=n) for n in names]
    for i in range(len(points)):
        both = {}
        for b, x in zip(bones[i], w[i]):
            both[b] = both.get(b, 0) + x
        if seam[i]:  # a seam point follows both sides alike
            mixed = {}
            for b, x in both.items():
                mixed[b] = mixed.get(b, 0) + x / 2
                mixed[other[b]] = mixed.get(other[b], 0) + x / 2
            both = dict(sorted(mixed.items(), key=lambda q: -q[1])[:4])
        total = sum(both.values())
        for b, x in both.items():
            if x > 0.004:
                groups[b].add([i], float(x / total), "REPLACE")
                if not seam[i]:
                    groups[other[b]].add([int(twin[i])], float(x / total), "REPLACE")
    return ob


# ---------------------------------------------------------------- pictures


def noise(p, scale, seed=0):
    q = p * scale + seed * 7.31
    n = np.zeros(p.shape[:-1])
    for i, (a, b, c) in enumerate(((1.0, 0.7, -0.4), (-0.6, 1.1, 0.8), (0.9, -0.5, 1.2), (-1.3, 0.4, -0.9), (0.3, 1.7, -1.1))):
        n = n + np.sin(q @ np.array((a, b, c)) + 2.1 * i + 1.3 * np.sin(q @ np.array((c, a, b)) + i))
    return n / 5


def step(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def layout(parts):
    """for every pixel of the picture that the horse uses: its point, normal, look and marks"""
    points, faces, uv, looks, whose, marks, _, _ = parts
    n = k.smooth(points, faces)
    n[points[:, 0] == 0, 0] = 0
    where = np.zeros((SIZE, SIZE, 3))
    normal, mark = np.zeros_like(where), np.zeros((SIZE, SIZE, 2))
    look = np.full((SIZE, SIZE), -1)
    for t in range(len(faces)):
        q = uv[t] * SIZE - 0.5
        lo, hi = np.floor(q.min(0)).astype(int), np.ceil(q.max(0)).astype(int) + 1
        lo, hi = np.maximum(lo, 0), np.minimum(hi, SIZE)
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        (ax, ay), (bx, by), (cx, cy) = q
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(area) < 1e-9:
            continue
        wb = ((xs - ax) * (cy - ay) - (cx - ax) * (ys - ay)) / area
        wc = ((bx - ax) * (ys - ay) - (xs - ax) * (by - ay)) / area
        wa = 1 - wb - wc
        inside = (wa > -0.01) & (wb > -0.01) & (wc > -0.01)
        w = np.stack([wa, wb, wc], -1)[inside]
        y, x = ys[inside], xs[inside]
        where[y, x], normal[y, x], mark[y, x], look[y, x] = w @ points[faces[t]], w @ n[faces[t]], w @ marks[faces[t]], looks[t]
    normal /= np.maximum(np.linalg.norm(normal, axis=-1, keepdims=True), 1e-9)
    return where, normal, mark, look


COATS = {
    # hide, shadow of the hide, points (legs, muzzle, ears), mane, hoof, how white the blaze is, how white the socks are
    "Black": dict(hide=(46, 42, 46), dark=(24, 22, 27), points=(26, 23, 27), mane=(22, 20, 25), hoof=(48, 44, 44), blaze=0.0, sock=0.0),
    "White": dict(hide=(226, 220, 210), dark=(182, 174, 168), points=(150, 142, 140), mane=(238, 234, 226), hoof=(132, 118, 104), blaze=0.0, sock=0.0),
    "Brown": dict(hide=(136, 80, 44), dark=(86, 46, 25), points=(38, 27, 23), mane=(31, 23, 21), hoof=(70, 58, 50), blaze=1.0, sock=1.0),
    "Zebra": dict(hide=(232, 226, 214), dark=(196, 186, 172), points=(44, 38, 38), mane=(228, 222, 210), hoof=(58, 52, 50), blaze=0.0, sock=0.0),
}
STRIPE = (32, 27, 29)


def stripes(p):
    """1 on a dark stripe: upright on the barrel, fanning to level over the rump and down the legs, square to the neck and nose"""
    f, y, x = -p[..., 2], p[..., 1], np.abs(p[..., 0])
    wobble = 0.16 * noise(p, 2.3, 1) + 0.07 * noise(p, 5.0, 2)
    trunk = 2.5 * f
    fan = 2.5 * -0.75 - 3.3 * np.arctan2(np.maximum(-0.75 - f, 0), np.maximum(y - 3.0, 1e-3))
    hind = np.where(y > 3.0, fan, 2.5 * -0.75 - 3.3 * math.pi / 2 - 2.9 * (3.0 - y))
    count = np.where(f < -0.75, hind, trunk)
    up, over = (f - 3.05) * 0.62 + (y - 5.1) * 0.78, (f - 3.05) * -0.78 + (y - 5.1) * 0.62  # along the neck, from the throat
    nose = (f - 3.05) * 0.65 - (y - 5.1) * 0.76
    head = np.where(nose > 0, 3 * 1.762 + 3.2 * nose, 3 * np.arctan2(up, over))  # the stripes fan round the throat
    neck = 7.4 + np.where(up < 0, 2.6 * up, head)
    count = count + (neck - count) * step(-0.15, 0.35, (f - 1.2) * 0.62 + (y - 4.4) * 0.78)
    fore = 2.5 * 1.4 - 2.9 * (3.2 - y)
    low = step(3.5, 2.9, y) * step(0.7, 1.0, f)
    count = count + (fore - count) * low
    wave = np.sin(2 * math.pi * (count + wobble))
    under = step(3.25, 2.85, y) * step(0.55, 0.25, x) * step(-1.6, -1.2, f) * step(1.7, 1.3, f)  # the belly stays pale
    return step(-0.16, 0.16, wave - 0.05 - 1.3 * under)


def paint(coat, page, shade):
    p, n, mark, look = page
    s = COATS[coat]
    f, y, x = -p[..., 2], p[..., 1], np.abs(p[..., 0])
    mix = lambda a, b, t: np.asarray(a, float) * (1 - t[..., None]) + np.asarray(b, float) * t[..., None]
    rgb = np.zeros(p.shape)
    # hide
    under = np.clip(0.5 - 0.5 * n[..., 1], 0, 1) * step(4.6, 2.6, y)
    hide = mix(s["hide"], s["dark"], np.clip(0.75 * under + 0.22 * noise(p, 1.4), 0, 1))
    muzzle = step(0.62, 0.28, np.linalg.norm(p - at(4.36, 4.78), axis=-1) - 0.25 * x)
    leg = step(1.9, 1.2, y)
    if coat == "Zebra":
        hide = mix(hide, STRIPE, stripes(p) * (1 - muzzle))
        hide = mix(hide, s["points"], muzzle)
    elif coat == "White":
        dapple = step(0.25, 0.6, noise(p, 5.5, 3)) * step(0.6, -0.9, f) * step(3.0, 3.6, y)
        hide = mix(hide, s["dark"], np.clip(0.4 * dapple + 0.45 * leg + 0.85 * muzzle, 0, 1))
    else:
        hide = mix(hide, s["points"], np.clip(leg + muzzle, 0, 1))
        shine = step(0.35, 0.95, n[..., 1] + 0.25 * noise(p, 1.8, 5)) * step(2.6, 3.6, y)
        hide = mix(hide, np.array(s["hide"]) * 1.28, 0.4 * shine)
    if s["blaze"]:
        nose = step(0.35, 0.75, n[..., 2] * -0.75 + n[..., 1] * 0.65) * step(4.9, 5.1, y) * step(6.35, 6.15, y) * (f > 3.2)
        hide = mix(hide, (232, 226, 216), nose * step(0.15, 0.1, x + 0.03 * noise(p, 9)))
        hide = mix(hide, (226, 219, 208), step(1.02, 0.92, y + 0.06 * noise(p, 7)) * (f < 0))
    nostril = np.linalg.norm((p - at(4.47, 4.88, 0.14)) * (1, 0.8, 1), axis=-1)
    hide = mix(hide, (18, 13, 14), step(0.085, 0.05, nostril))
    lips = np.abs(y - (4.7 + 0.12 * (4.45 - f))) + 0.6 * np.maximum(4.05 - f, 0)
    hide = mix(hide, (22, 16, 17), 0.8 * step(0.035, 0.012, lips) * (f > 3.8) * (y < 5.2))
    ear = step(6.5, 6.7, y) * step(0.35, 0.75, -n[..., 2]) * (f > 2.9)
    hide = mix(hide, np.array(s["dark"]) * 0.7, 0.8 * ear)
    socket = np.linalg.norm(p - EYE_AT, axis=-1)
    hide = mix(hide, (20, 15, 16), 0.85 * step(0.17, 0.1, socket))
    # the rest
    along, tone = mark[..., 0], mark[..., 1]
    strand = 0.5 + 0.5 * np.sin(p[..., 2] * 38 + p[..., 0] * 30 + 3 * noise(p, 3.1))
    hair = mix(np.array(s["mane"]) * 0.74, np.array(s["mane"]) * 1.2, np.clip(0.35 * tone + 0.4 * strand + 0.25 * along, 0, 1))
    if coat == "Zebra":
        hair = np.where((f > 0)[..., None], mix(hair, STRIPE, np.maximum(stripes(p), step(0.72, 0.85, along))), mix(hair, STRIPE, step(0.35, 0.5, along)))
    horn = mix(np.array(s["hoof"]) * 0.7, np.array(s["hoof"]) * 1.15, np.clip(y / 0.4 + 0.12 * np.sin(y * 70), 0, 1))
    edge = np.minimum(np.minimum(along, 1 - along) * 1.95, np.minimum(tone, 1 - tone) * 2.6)
    cloth = mix((34, 46, 78), (24, 33, 58), np.clip(0.5 + 0.5 * noise(p, 6), 0, 1))
    cloth = mix(cloth, (196, 154, 74), step(0.05, 0.075, edge) * step(0.2, 0.17, edge))
    leather = mix((112, 68, 38), (76, 43, 25), np.clip(0.5 + 0.6 * noise(p, 4.5, 4), 0, 1))
    leather = mix(leather, (58, 32, 19), 0.7 * step(0.09, 0.03, edge) * (tone > 0))
    glint = step(0.045, 0.02, np.linalg.norm(p - EYE_AT - (0.05, 0.04, -0.03), axis=-1))
    eye = mix((24, 15, 12), (235, 235, 235), glint)
    for which, colour in ((HIDE, hide), (HOOF, horn), (HAIR, hair), (CLOTH, cloth), (LEATHER, leather), (EYE, eye)):
        rgb[look == which] = colour[look == which]
    rgb[look == METAL] = (190, 150, 74)
    rgb *= (0.5 + 0.5 * shade)[..., None]
    return spread(np.clip(rgb, 0, 255), look >= 0)


def spread(rgb, used):
    """grows the islands into the empty pixels, so a small copy of the picture has no dark seams"""
    rgb, used = rgb.copy(), used.copy()
    for _ in range(12):
        total, count = np.zeros_like(rgb), np.zeros(used.shape)
        for axis, way in ((0, 1), (0, -1), (1, 1), (1, -1)):
            near = np.roll(used, way, axis)
            total += np.roll(rgb, way, axis) * near[..., None]
            count += near
        new = ~used & (count > 0)
        rgb[new] = total[new] / count[new][:, None]
        used |= new
    rgb[~used] = rgb[used].mean(0)
    return rgb


def picture(name, rgb):
    img = bpy.data.images.new(name, SIZE, SIZE)
    img.pixels.foreach_set(np.concatenate([rgb / 255, np.ones((SIZE, SIZE, 1))], -1).astype(np.float32).ravel())
    img.filepath_raw, img.file_format = os.path.join(EXPORT, name + ".png"), "PNG"
    img.save()
    return img


def crevices(ob, page):
    """how open every pixel is to the sky (1 = fully)"""
    s = bpy.context.scene
    s.render.engine, s.cycles.samples, s.cycles.device = "CYCLES", 48, "CPU"
    s.render.bake.margin = 0
    s.world = s.world or bpy.data.worlds.new("w")
    s.world.light_settings.distance = 1.6
    img = bpy.data.images.new("open", SIZE, SIZE, float_buffer=True)
    m = bpy.data.materials.new("bake")
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    m.node_tree.nodes.active = node
    ob.data.materials.append(m)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="AO")
    a = np.array(img.pixels[:]).reshape(SIZE, SIZE, 4)[..., 0]
    ob.data.materials.clear()
    return a


# ---------------------------------------------------------------- out


def show(ob, coats):
    s = bpy.context.scene
    s.render.engine = "BLENDER_EEVEE"
    s.render.resolution_x, s.render.resolution_y = 900, 760
    s.view_settings.view_transform = "Standard"
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.58, 0.7, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 3.2, (0.7, 0.35, 0.6)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    for each in (sun, cam):
        s.collection.objects.link(each)
    s.camera = cam
    m = bpy.data.materials.new("coat")
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    shader = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(node.outputs[0], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.75
    ob.data.materials.append(m)
    views = {"side": ((1, 0, 0.03), (0, 0.6, 3.4), 12), "front": ((0.75, 1, 0.2), (0, 0.6, 3.5), 11), "back": ((0.7, -1, 0.5), (0, 0, 3.4), 11), "head": ((0.9, 0.6, 0.1), (0, 3.2, 5.5), 4.2)}
    for coat, img in coats.items():
        node.image = img
        for tag, (way, middle, wide) in views.items():
            if tag == "back" and coat in ("Black", "White"):
                continue
            way = Vector(way).normalized()
            cam.data.type, cam.data.ortho_scale = "ORTHO", wide
            cam.location, cam.rotation_euler = Vector(middle) + way * 30, way.to_track_quat("Z", "Y").to_euler()
            s.render.filepath = os.path.join(OUT, f"horse_{coat}_{tag}.png")
            bpy.ops.render.render(write_still=True)
    ob.data.materials.clear()
    for each in (sun, cam):
        bpy.data.objects.remove(each)


def rig(c, ob):
    arm = bpy.data.armatures.new("Rig")
    body = bpy.data.objects.new("Rig", arm)
    bpy.context.scene.collection.objects.link(body)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, p) in c.bones.items():
        b = arm.edit_bones.new(name)
        b.head = (p[0], -p[2], p[1])
        b.tail = b.head + Vector((0, 0.3, 0))
        b.parent = arm.edit_bones[parent] if parent else None
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = body
    ob.modifiers.new("rig", "ARMATURE").object = body
    return body


def export(c, ob):
    body = rig(c, ob)
    ship = bpy.data.collections.new("Export")
    bpy.context.scene.collection.children.link(ship)
    for each in (ob, body):
        bpy.context.scene.collection.objects.unlink(each)
        ship.objects.link(each)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.abspath(EXPORT), "horse.blend"))
    for each in (ob, body):
        each.data.transform(__import__("mathutils").Matrix.Scale(METRE, 4))
    bpy.ops.object.select_all(action="DESELECT")
    for each in (ob, body):
        each.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(EXPORT, "horse.glb"), export_format="GLB", use_selection=True, export_animations=False, export_materials="NONE")


def table(c, ob):
    v = np.array([(q.co.x, q.co.z, -q.co.y) for q in ob.data.vertices])
    lo, hi = v.min(0), v.max(0)
    three = lambda p: ", ".join(f"{x:.3f}" for x in p)
    lines = ["--!strict", "-- Generated by art/mounts/horse.py; never edit by hand. The horse's joints, floor at y = 0, facing -Z.", "return {"]
    lines += [f"\tmiddle = Vector3.new({three((lo + hi) / 2)}),", f"\tsize = Vector3.new({three(hi - lo)}),", "\tbones = {"]
    for name, (parent, p) in c.bones.items():
        lines.append(f'\t\t{{ name = "{name}", parent = "{parent or ""}", at = Vector3.new({three(p)}) }},')
    lines += ["\t},", "}"]
    with open(os.path.join(ROOT, "src", "shared", "HorseBones.luau"), "w", newline="\n") as out:
        out.write("\n".join(lines) + "\n")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(EXPORT, exist_ok=True)
    c = skeleton()
    flesh(c)
    parts = half(c)
    ob = whole(c, parts)
    names = ["hide", "hoof", "hair", "cloth", "leather", "metal", "eye"]
    print("triangles", len(ob.data.polygons), {n: int((parts[3] == i).sum()) * 2 for i, n in enumerate(names)}, "bones", len(c.bones))
    page = layout(parts)
    print("picture used", round(float((page[3] >= 0).mean()), 2), "folded triangles", int(parts[7].sum()))
    open_sky = crevices(ob, page)
    coats = {coat: picture(f"horse_{coat.lower()}", paint(coat, page, open_sky)) for coat in COATS}
    if "quick" not in sys.argv:
        show(ob, coats)
    table(c, ob)
    export(c, ob)


main()

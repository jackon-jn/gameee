"""Builds the Inkfin shark mount: one rigged mesh and one painted picture.

    Blender -b -P art/mounts/shark.py -- <render folder> [out=<export folder>] [step=<voxel>] [quick]

Writes shark.glb, shark_ink.png and shark.blend (for asset_check) to the export folder, src/shared/SharkBones.luau, and
renders to <render folder>. Unit = stud, y = 0 is the water line, facing -Z, +X right (Roblox axes). The body and the fins
are one smooth union (rounded cones plus thin lens-shaped blades); only the +X half is built and unwrapped, the other half
is its mirror image and shares the picture. `quick` skips the renders.
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, os.path.join(HERE, "..", "abilities", "creatures"))
import build as k  # noqa: E402

OUT = k.OUT
arg = lambda name, default: next((a[len(name) + 1 :] for a in sys.argv if a.startswith(name + "=")), default)
EXPORT = arg("out", os.path.join(ROOT, "art", "export"))
STEP = float(arg("step", 0.065))
BODY_FACES = int(arg("faces", 4100))
SIZE = 512
METRE = 0.28  # a Roblox stud in the metres of a GLB
HIDE, PAD, STRAP, EYE, TEETH = range(5)
BONES = ("Head", "Mid", "Tail1", "Tail2", "Tail3")


def ss(lo, hi, x):
    t = np.clip((np.asarray(x, float) - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- the shape: cones for the body, blades for the fins


class Blade:
    """a thin closed fin: `poly` is its outline as (span, chord) points from `origin` along U and V; thickest in the middle"""

    def __init__(self, origin, U, V, poly, half, reach=0.6, rim=0.09):
        self.o, U = np.array(origin, float), np.array(U, float) / np.linalg.norm(U)
        V = np.array(V, float) - U * np.dot(V, U)
        V /= np.linalg.norm(V)
        self.U, self.m = U, np.stack([U, V, np.cross(U, V)])
        self.poly, self.half, self.reach, self.rim = np.array(poly, float), half, reach, rim
        corners = self.o + self.poly @ self.m[:2]
        self.lo, self.hi = corners.min(0) - half - 0.6, corners.max(0) + half + 0.6

    def dist(self, p):
        flat = p.reshape(-1, 3)
        out = np.full(len(flat), 5.0)
        near = np.all((flat >= self.lo) & (flat <= self.hi), 1)
        u, v, w = ((flat[near] - self.o) @ self.m.T).T
        sq, inside = np.full(u.shape, 1e9), np.zeros(u.shape, bool)
        for a, b in zip(self.poly, np.roll(self.poly, -1, 0)):
            e = b - a
            t = np.clip(((u - a[0]) * e[0] + (v - a[1]) * e[1]) / (e @ e), 0, 1)
            sq = np.minimum(sq, (u - a[0] - t * e[0]) ** 2 + (v - a[1] - t * e[1]) ** 2)
            hit = (a[1] > v) != (b[1] > v)
            inside ^= hit & (u < a[0] + (v - a[1]) * e[0] / (e[1] if e[1] else 1e-9))
        d2 = np.where(inside, -np.sqrt(sq), np.sqrt(sq))
        h = max(self.half - 0.035, 0.02) * np.sqrt(np.clip(-d2 / self.reach, 0, 1))
        out[near] = np.where(d2 > 0, np.hypot(d2, w), np.abs(w) - h) - self.rim
        return out.reshape(p.shape[:-1])

    def span(self, p):
        return (p - self.o) @ self.U


BLADES, GROOVES, PECT, MOUTH = [], [], {}, {}
BASE_FIELD = k.field


def sdf(c, p):
    d = BASE_FIELD(c, p)
    for blade in BLADES:
        e = blade.dist(p)
        h = np.clip(0.5 + 0.5 * (d - e) / 0.2, 0, 1)
        d = d * (1 - h) + e * h - 0.2 * h * (1 - h)
    for a, b, r in GROOVES:
        ab = b - a
        t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
        d = np.maximum(d, r - np.linalg.norm(p - a - t[..., None] * ab, axis=-1))
    return d


k.field = sdf  # skin, gradient and onto of build.py all see the fins and the dents

# (z, how full the girth is): a torpedo that tapers to the snout and to the tail stalk
GIRTH = ((-7.5, 0.0), (-7.0, 0.14), (-6.0, 0.4), (-5.0, 0.65), (-4.0, 0.82), (-3.0, 0.94), (-2, 1.0), (-1, 1.0), (0, 0.99), (1, 0.95), (2, 0.86), (3, 0.72), (4, 0.55), (5, 0.40), (5.9, 0.3))


def skeleton():
    c = k.Creature()
    for name, parent, at in (
        ("Root", None, (0, 0, 0)),
        ("Mid", "Root", (0, -0.4, 0)),
        ("Head", "Mid", (0, -0.5, -3.2)),
        ("Tail1", "Mid", (0, -0.5, 2.5)),
        ("Tail2", "Tail1", (0, -0.4, 4.6)),
        ("Tail3", "Tail2", (0, 0.1, 6.4)),
        ("FinL", "Mid", (-1.2, -1.55, -3.3)),
        ("FinR", "Mid", (1.2, -1.55, -3.3)),
    ):
        c.bone(name, parent, at)
    return c


def flesh(c):
    zs = np.array((-7.4, -6.8, -6.0, -5.0, -4.0, -3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 5.9))
    f = np.interp(zs, *np.array(GIRTH).T)
    jaw = 0.55 + 0.45 * ss(-6.9, -4.2, zs)  # the lower jaw sits back under the snout
    for i in range(len(zs) - 1):
        for lower in (True, False):
            ends = []
            for j in (i, i + 1):
                if lower:
                    ends.append((np.array((0, -0.55 - 0.35 * f[j], zs[j])), 1.6 * f[j] * jaw[j]))
                else:
                    ends.append((np.array((0, -0.55 + 0.85 * f[j], zs[j])), 1.4 * f[j]))
            (a, ra), (b, rb) = ends
            c.cone("Mid", a, b, max(ra, 0.05), max(rb, 0.05), 0.3, 1.0625 if lower else 0.75)
    c.cone("Root", (-4.6, -2.5, -7.5), (4.6, 4.7, 8.6), -2.0, -2.0, 0.1)  # only widens the box the mesh is cut from
    # fins: dorsal behind the rider, a small second dorsal, the crescent tail standing upright
    BLADES.append(Blade((0, 0, 0), (0, 0, 1), (0, 1, 0), [(1.8, 0.0), (1.9, 1.1), (2.4, 2.4), (3.2, 3.6), (4.5, 4.6), (4.0, 3.5), (3.75, 2.4), (3.8, 1.3), (4.1, 0.0)], 0.2, 0.7))
    BLADES.append(Blade((0, 0, 0), (0, 0, 1), (0, 1, 0), [(4.5, -0.1), (4.8, 0.7), (5.15, 1.0), (5.5, 0.55), (5.5, -0.1)], 0.1, 0.3))
    BLADES.append(Blade((0, 0, 0), (0, 0, 1), (0, 1, 0), [(5.3, 0.4), (6.1, 1.2), (7.0, 2.4), (8.55, 3.7), (7.95, 2.2), (7.45, 1.0), (7.2, 0.1), (7.55, -0.9), (8.1, -2.0), (7.1, -1.6), (6.2, -0.9), (5.3, -0.4)], 0.17, 0.5))
    for s in (1, -1):
        # pectoral: long, swept back, a little drooped
        b = Blade((1.2 * s, -1.55, -3.3), (s, -0.2, 0), (0, 0, 1), [(-0.3, -0.1), (1.0, 0.2), (2.0, 0.9), (3.0, 2.0), (3.2, 2.5), (2.3, 2.1), (1.4, 2.3), (0.6, 2.6), (-0.3, 2.4)], 0.13, 0.55)
        BLADES.append(b)
        PECT[s] = b
        # pelvic: small, low on the belly
        BLADES.append(Blade((0.7 * s, -2.0, 3.0), (s, -0.25, 0), (0, 0, 1), [(-0.2, 0), (0.7, 0.2), (1.3, 0.8), (1.1, 1.1), (0.4, 0.9), (-0.2, 0.9)], 0.08, 0.3))


def onto(c, p, off=0.0):
    p = np.array(p, float)
    for _ in range(8):
        p = p - k.gradient(c, p) * (k.field(c, p) - off)[..., None]
    return p


def refine(c, v):
    """Newton steps onto the true surface: the thin rims of the fins stay one smooth curve"""
    for _ in range(6):
        f = k.field(c, v)
        g = np.stack([k.field(c, v + d) - k.field(c, v - d) for d in np.eye(3) * 0.01], -1) / 0.02
        step = g * (f / np.maximum((g * g).sum(1), 1e-6))[:, None]
        v = v - step * np.minimum(1, 0.12 / np.maximum(np.linalg.norm(step, axis=1, keepdims=True), 1e-9))
    return v


def flank(c, y, z):
    """the point on the side of the body at height y and place z"""
    lo, hi = np.zeros(len(y)), np.full(len(y), 3.0)
    for _ in range(24):
        mid = (lo + hi) / 2
        inside = k.field(c, np.stack([mid, y, z], -1)) < 0
        lo, hi = np.where(inside, mid, lo), np.where(inside, hi, mid)
    return np.stack([lo, y, z], -1)


def dent(c, points, r, onflank=False):
    pts = np.array(points, float) if onflank else onto(c, points)
    for a, b in zip(pts, pts[1:]):
        GROOVES.append((a, b, r))
    return pts


def marks_of_body(c):
    """gill slits, five on each side, and the closed mouth: pressed into the body and painted dark"""
    for s in (1, -1):
        for i in range(5):
            z = -4.25 + 0.34 * i
            ys = np.array((0.4 - 0.08 * i, -0.3, -1.0 + 0.06 * i))
            line = flank(c, ys, z + np.array((0, 0.1, 0.05)))
            dent(c, line * (s, 1, 1), 0.085, True)
        MOUTH[s] = dent(c, [(0, -1.1, -7.0), (2.5 * s, -1.15, -6.3), (2.5 * s, -1.3, -5.6), (2.5 * s, -1.42, -5.0), (2.5 * s, -1.4, -4.5)], 0.06)
    return GROOVES[:]


# ---------------------------------------------------------------- closed pieces laid on the body


def piece(verts, faces, marks=None):
    """a closed piece with its faces outward; marks: two numbers a point for the painter"""
    v, f = np.array(verts, float), np.array(faces)
    a, b, c = (v[f[:, i]] for i in range(3))
    if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() < 0:
        f = f[:, ::-1]
    return v, f, np.zeros((len(v), 2)) if marks is None else marks


def ribbon(c, ring, n, width, thick):
    """a closed strap round the body through the points of `ring`"""
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))])
    t = np.linspace(0, s[-1], n + 1)
    path = onto(c, np.stack([np.interp(t, s, ring[:, i]) for i in range(3)], -1))[:n]
    ahead = np.roll(path, -1, 0) - np.roll(path, 1, 0)
    ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
    up = k.gradient(c, path)
    side = np.cross(ahead, up)
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    corners = [path + up * o + side * s * width / 2 for o, s in ((thick, -1), (thick, 1), (-0.04, 1), (-0.04, -1))]
    verts, faces = np.stack(corners, 1).reshape(-1, 3), []
    for i in range(n):
        j = (i + 1) % n
        for q in range(4):
            a, b, d, e = i * 4 + q, i * 4 + (q + 1) % 4, j * 4 + (q + 1) % 4, j * 4 + q
            faces += [(a, b, d), (a, d, e)]
    return piece(verts, faces)


def shell(c, zs, angles, off, middle):
    """a pad wrapped over the back: `off(u, v)` is its height above the body (u front to back, v side to side, both 0..1)"""
    rows, cols = len(zs), len(angles)
    r = np.linspace(0.2, 2.4, 260)
    outer, inner, marks = [], [], []
    for i, z in enumerate(zs):
        for j, a in enumerate(angles):
            u, v = i / (rows - 1), j / (cols - 1)
            a *= 0.5 + 0.5 * math.sqrt(max(0, 1 - (2 * u - 1) ** 6))  # rounded corners
            way = np.array([math.sin(a), math.cos(a), 0])
            d = k.field(c, np.array((0, middle, z)) + r[:, None] * way)
            for into, o in ((outer, off(u, v)), (inner, -0.06)):
                into.append(np.array((0, middle, z)) + r[np.nonzero(d < o)[0][-1]] * way)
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


EYES = [np.array((0.0, 0, 0))] * 2


def pieces(c):
    """[(points, faces, marks), look, rule]: rule 'body' follows the body weights, 'mid' is all Mid"""
    out = []
    wrap = lambda deg, n: [math.radians(x) for x in np.linspace(-deg, deg, n)]
    seat = lambda u, v: 0.07 + 0.07 * math.cos((v - 0.5) * math.pi) * (0.55 + 0.45 * math.sin(u * math.pi))
    out.append((shell(c, np.linspace(-1.75, 1.35, 9), wrap(62, 9), seat, 0.1), PAD, "mid"))
    knob = onto(c, [(0, 1.5, -1.2)], 0.1)[0] + (0, 0.07, 0)
    out.append((piece(*k.ball(knob, (0.4, 0.24, 0.3), (0, 0, 0), 4, 10)[:2]), PAD, "mid"))
    for z in (-0.85, 0.95):
        ring = np.array([(2.6 * math.sin(a), -0.5 + 3.0 * math.cos(a), z) for a in np.linspace(0, 2 * math.pi, 25)])
        fins = BLADES[:]
        BLADES.clear()  # the strap hugs the trunk and passes through the fin's root, not over the fin
        out.append((ribbon(c, ring, 22, 0.26, 0.06), STRAP, "body"))
        BLADES.extend(fins)
    for s in (1, -1):
        eye = onto(c, [(2 * s, 0.1, -5.65)])[0]
        EYES[(s + 1) // 2] = eye
        out.append((piece(*k.ball(eye + (0.015 * s, 0, 0), (0.07, 0.14, 0.17), (0, 0, 0), 4, 8)[:2]), EYE, "body"))
        for i in range(4):  # a hint of teeth on the closed lip
            line = MOUTH[s]
            t = 1.2 + 2.0 * i / 3
            root = line[int(t)] + (line[int(t) + 1] - line[int(t)]) * (t % 1)
            path = [root + (0, 0.04, 0), root + (0, -0.075, 0.015)]
            v, f, _, _ = k.tube(path, (0.05, 0.0), (1, 0, 0), 1, 4)
            out.append((piece(v, f), TEETH, "body"))
    return out


# ---------------------------------------------------------------- one half, unwrapped, then mirrored


def half(c):
    """the +X half as one mesh with a picture layout: points, faces, uv per corner, look per face, marks and rule per point"""
    v, f, _ = k.skin(c, STEP, BODY_FACES, True)
    v = refine(c, v)
    parts = [((v, f, np.zeros((len(v), 2))), HIDE, "body")] + pieces(c)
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
            try:
                bm.faces.new([made[i] for i in t])[look] = paint
            except ValueError:
                print('DUP face in part', number, paint)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4, plane_co=(0, 0, 0), plane_no=(-1, 0, 0), clear_outer=True)
    for q in bm.verts:
        if q.co.x < 2e-3:
            q.co.x = 0
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.dissolve_degenerate(bm, dist=2e-3, edges=bm.edges[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.delete(bm, geom=[t for t in bm.faces if all(q.co.x == 0 for q in t.verts)], context="FACES")  # a wall on the mirror plane
    me = bpy.data.meshes.new("half")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("half", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    me.uv_layers.new(name="uv")
    edit = lambda: bpy.ops.object.mode_set(mode="EDIT")
    edit()
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(52), island_margin=0.006, area_weight=0.6, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    on = np.array([d.value for d in me.attributes["look"].data])
    buried = (on != HIDE) & (k.field(c, np.array([[tuple(me.vertices[i].co) for i in q.vertices] for q in me.polygons])).max(1) < -0.02)  # inside the body: never seen
    me.polygons.foreach_set("select", ~buried)
    edit()
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.016, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    m = len(me.polygons)
    points = np.array([tuple(q.co) for q in me.vertices])
    faces = np.array([tuple(p.vertices) for p in me.polygons])
    uv = np.array([tuple(d.uv) for d in me.uv_layers["uv"].data]).reshape(m, 3, 2)
    uv[buried] = 0.001
    looks = np.array([d.value for d in me.attributes["look"].data])
    whose = np.array([d.value for d in me.attributes["which"].data])
    marks = np.stack([[d.value for d in me.attributes[a].data] for a in ("mark0", "mark1")], -1)
    bpy.data.objects.remove(ob)
    return points, faces, uv, looks, np.array([parts[i][2] for i in whose]), marks


def weights(points, rule):
    """per point: weights over BONES + FinL, FinR. Smooth along the body, the saddle all Mid."""
    z = points[:, 2]
    s = [ss(-4.6, -1.6, z), ss(1.6, 3.4, z), ss(3.4, 5.2, z), ss(5.2, 6.3, z)]
    hat = np.stack([1 - s[0], s[0] * (1 - s[1]), s[0] * s[1] * (1 - s[2]), s[0] * s[1] * s[2] * (1 - s[3]), s[0] * s[1] * s[2] * s[3]], -1)
    fin = np.zeros((len(points), 2))
    for col, sign in ((0, -1), (1, 1)):
        b = PECT[sign]
        near = 1 - ss(0.0, 0.35, b.dist(points))
        fin[:, col] = np.where(points[:, 0] * sign > 0, near * ss(0.0, 1.4, b.span(points) * 1.0), 0)
    w = np.concatenate([hat * (1 - fin.sum(1, keepdims=True)), fin], -1)
    w[rule == "mid"] = np.array([0, 1, 0, 0, 0, 0, 0])
    return w


def whole(c, parts):
    """both halves as a Blender object with vertex groups; the seam points are shared"""
    points, faces, uv, looks, rule, _ = parts
    seam = points[:, 0] == 0
    twin = np.where(seam, np.arange(len(points)), len(points) + np.cumsum(~seam) - 1)
    allpoints = np.concatenate([points, points[~seam] * (-1, 1, 1)])
    allrule = np.concatenate([rule, rule[~seam]])
    allfaces = np.concatenate([faces, twin[faces][:, ::-1]])
    alluv = np.concatenate([uv, uv[:, ::-1]])
    me = bpy.data.meshes.new("Shark")
    me.from_pydata([(p[0], -p[2], p[1]) for p in allpoints], [], [tuple(int(i) for i in t) for t in allfaces])
    me.uv_layers.new(name="uv").data.foreach_set("uv", alluv.reshape(-1))
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(52))
    me.validate()
    ob = bpy.data.objects.new("Shark", me)
    bpy.context.scene.collection.objects.link(ob)
    names = list(c.bones)
    w = weights(allpoints, allrule)
    columns = [names.index(n) for n in BONES + ("FinL", "FinR")]
    groups = [ob.vertex_groups.new(name=n) for n in names]
    for i, row in enumerate(w):
        top = np.argsort(-row)[:4]
        total = row[top].sum()
        for j in top:
            if row[j] > 0.004:
                groups[columns[j]].add([i], float(row[j] / total), "REPLACE")
    return ob


# ---------------------------------------------------------------- picture


def noise(p, scale, seed=0):
    q = p * scale + seed * 7.31
    n = np.zeros(p.shape[:-1])
    for i, (a, b, c) in enumerate(((1.0, 0.7, -0.4), (-0.6, 1.1, 0.8), (0.9, -0.5, 1.2), (-1.3, 0.4, -0.9), (0.3, 1.7, -1.1))):
        n = n + np.sin(q @ np.array((a, b, c)) + 2.1 * i + 1.3 * np.sin(q @ np.array((c, a, b)) + i))
    return n / 5


def layout(parts):
    """for every pixel of the picture that the shark uses: its point, normal, look and marks"""
    points, faces, uv, looks, _, marks = parts
    n = k.smooth(points, faces)
    n[points[:, 0] == 0, 0] = 0
    where, normal, mark = np.zeros((SIZE, SIZE, 3)), np.zeros((SIZE, SIZE, 3)), np.zeros((SIZE, SIZE, 2))
    look, twice = np.full((SIZE, SIZE), -1), 0
    for t in range(len(faces)):
        q = uv[t] * SIZE - 0.5
        lo, hi = np.maximum(np.floor(q.min(0)).astype(int), 0), np.minimum(np.ceil(q.max(0)).astype(int) + 1, SIZE)
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        (ax, ay), (bx, by), (cx, cy) = q
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(area) < 1e-9:
            continue
        wb = ((xs - ax) * (cy - ay) - (cx - ax) * (ys - ay)) / area
        wc = ((bx - ax) * (ys - ay) - (xs - ax) * (by - ay)) / area
        w = np.stack([1 - wb - wc, wb, wc], -1)
        inside = np.all(w > -0.01, -1)
        y, x = ys[inside], xs[inside]
        twice += int((look[y, x] >= 0).sum())
        where[y, x], normal[y, x], mark[y, x], look[y, x] = w[inside] @ points[faces[t]], w[inside] @ n[faces[t]], w[inside] @ marks[faces[t]], looks[t]
    normal /= np.maximum(np.linalg.norm(normal, axis=-1, keepdims=True), 1e-9)
    print("picture used", round(float((look >= 0).mean()), 2), "pixels painted twice", twice)
    return where, normal, mark, look


def near_line(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1)


def paint(page):
    p, n, mark, look = page
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    mix = lambda a, b, t: np.asarray(a, float) * (1 - t[..., None]) + np.asarray(b, float) * t[..., None]
    # back, flank, pale belly with a clean irregular edge
    q = -n[..., 1] + 0.13 * noise(p, 1.3, 1) + 0.06 * noise(p, 4.0, 2) + 0.012 * noise(p, 9.0, 5)
    upright = np.minimum.reduce([b.dist(p) for b in BLADES[:3]])  # the dorsal fins and the tail stand upright: no pale underside there
    belly = ss(0.17, 0.21, q) * ss(0.06, 0.3, upright)
    hide = mix((17, 16, 33), (46, 49, 82), ss(0.5, -0.05, n[..., 1] + 0.1 * noise(p, 2, 3)))
    # flowing brush strokes: they start on the back, lean backwards as they go down and thin out like a lifted brush
    down = np.clip((1.3 - y) / 3.2, 0, 1)
    phase = z * 1.05 + 2.1 * down**1.3 + 0.5 * noise(p, 0.7, 4) + 0.12 * noise(p, 3.0, 10) + 0.07 * noise(p, 5.5, 6)
    gap = np.abs((phase % 1.0) - 0.5)
    stroke = 0.46 * (1 - down) ** 0.6 * np.clip(0.75 + 0.9 * noise(p * (0.5, 0.2, 0.9), 1, 7) + 0.25 * noise(p * (0.3, 9, 0.3), 1, 11), 0.15, 1.3)
    ink = ss(stroke * 0.5 + 0.035, stroke * 0.5 - 0.02, gap) * ss(-6.0, -4.7, z) * ss(6.9, 5.6, z)
    dry = 0.78 + 0.22 * noise(p * (0.4, 22, 0.4), 1, 8)
    hide = mix(hide, (9, 9, 20), np.clip(ink * dry, 0, 1))
    pale = mix((208, 202, 187), (186, 181, 168), np.clip(0.5 + 0.8 * noise(p, 2.2, 9), 0, 1))
    hide = mix(hide, pale, belly)
    # gills, mouth, the socket round each eye
    line = np.full(z.shape, 9.0)
    for a, b, r in GROOVES:
        line = np.minimum(line, near_line(p * (np.sign(a[0]), 1, 1), a, b))
    hide = mix(hide, (8, 7, 14), 0.9 * ss(0.075, 0.04, line))
    for e in EYES:
        hide = mix(hide, (8, 7, 14), ss(0.34, 0.2, np.linalg.norm(p * (np.sign(e[0]), 1, 1) - e, axis=-1)) * 0.85)
    along, tone = mark[..., 0], mark[..., 1]
    edge = np.minimum(np.minimum(along, 1 - along) * 2.0, np.minimum(tone, 1 - tone) * 2.7)
    leather = mix((72, 46, 31), (50, 31, 22), np.clip(0.5 + 0.7 * noise(p, 5.0, 4), 0, 1))
    pad = mix(leather, (178, 142, 70), ss(0.09, 0.07, edge) * ss(0.02, 0.035, edge))
    strap = mix(leather, (36, 22, 16), 0.3 * noise(p, 9, 2) + 0.3)
    eye = mix((10, 8, 10), (230, 230, 230), ss(0.03, 0.015, np.linalg.norm(p - EYES[1] * (np.sign(EYES[1][0]), 1, 1) - (0.05, 0.05, -0.05), axis=-1)))
    teeth = (222, 214, 192) + 0 * hide
    rgb = np.zeros(p.shape)
    for which, colour in ((HIDE, hide), (PAD, pad), (STRAP, strap), (EYE, eye), (TEETH, teeth)):
        rgb[look == which] = colour[look == which]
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


# ---------------------------------------------------------------- rig, renders, out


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


def show(ob, body, img):
    s = bpy.context.scene
    s.render.engine = "BLENDER_EEVEE"
    s.render.resolution_x, s.render.resolution_y = 1000, 720
    s.view_settings.view_transform = "Standard"
    s.world = bpy.data.worlds.new("w")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.58, 0.7, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.rotation_euler = 3.2, (0.7, 0.35, 0.6)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    for each in (sun, cam):
        s.collection.objects.link(each)
    s.camera = cam
    m = bpy.data.materials.new("ink")
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    shader = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(node.outputs[0], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.8
    shader.inputs["Specular IOR Level"].default_value = 0.15
    ob.data.materials.append(m)
    mid = (0, -0.5, 1.0)  # Blender axes: x, -z, y
    views = {
        "side": ((1, 0, 0.03), 19),
        "front": ((0.03, 1, 0.12), 11),
        "top": ((0, 0.04, 1), 19),
        "front34": ((0.75, 1, 0.35), 17),
        "back34": ((0.7, -1, 0.45), 17),
        "pose": ((0.7, -0.35, 1.1), 17),
    }
    for tag, (way, wide) in views.items():
        if tag == "pose":
            for bone, deg in (("Tail1", 15), ("Tail2", 20), ("Tail3", 25)):
                body.pose.bones[bone].rotation_mode = "XYZ"
                body.pose.bones[bone].rotation_euler = (0, 0, math.radians(deg))
            for bone, deg in (("FinL", 15), ("FinR", -15)):
                body.pose.bones[bone].rotation_mode = "XYZ"
                body.pose.bones[bone].rotation_euler = (0, math.radians(deg), 0)
            way = (0, 0.05, 1)
            for t2, w2 in (("pose", (0.7, 0.6, 0.55)), ("poseTop", way)):
                cam.data.type, cam.data.ortho_scale = "ORTHO", 19
                d = Vector(w2).normalized()
                cam.location, cam.rotation_euler = Vector(mid) + d * 30, d.to_track_quat("Z", "Y").to_euler()
                s.render.filepath = os.path.join(OUT, f"shark_{t2}.png")
                bpy.ops.render.render(write_still=True)
            for pb in body.pose.bones:
                pb.rotation_euler = (0, 0, 0)
            continue
        d = Vector(way).normalized()
        cam.data.type, cam.data.ortho_scale = "ORTHO", wide
        cam.location, cam.rotation_euler = Vector(mid) + d * 30, d.to_track_quat("Z", "Y").to_euler()
        s.render.filepath = os.path.join(OUT, f"shark_{tag}.png")
        bpy.ops.render.render(write_still=True)
    ob.data.materials.clear()
    for each in (sun, cam):
        bpy.data.objects.remove(each)


def export(ob, body):
    ship = bpy.data.collections.new("Export")
    bpy.context.scene.collection.children.link(ship)
    for each in (ob, body):
        bpy.context.scene.collection.objects.unlink(each)
        ship.objects.link(each)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.abspath(EXPORT), "shark.blend"))
    for each in (ob, body):
        each.data.transform(Matrix.Scale(METRE, 4))
    bpy.ops.object.select_all(action="DESELECT")
    for each in (ob, body):
        each.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(EXPORT, "shark.glb"), export_format="GLB", use_selection=True, export_animations=False, export_materials="NONE")


def table(c, ob):
    v = np.array([(q.co.x, q.co.z, -q.co.y) for q in ob.data.vertices])
    lo, hi = v.min(0), v.max(0)
    three = lambda p: ", ".join(f"{x:.3f}" for x in p)
    lines = ["--!strict", "-- Generated by art/mounts/shark.py; never edit by hand. The shark's joints, water line at y = 0, facing -Z.", "return {"]
    lines += [f"\tmiddle = Vector3.new({three((lo + hi) / 2)}),", f"\tsize = Vector3.new({three(hi - lo)}),", "\tbones = {"]
    for name, (parent, p) in c.bones.items():
        lines.append(f'\t\t{{ name = "{name}", parent = "{parent or ""}", at = Vector3.new({three(p)}) }},')
    lines += ["\t},", "}"]
    with open(os.path.join(ROOT, "src", "shared", "SharkBones.luau"), "w", newline="\n") as out:
        out.write("\n".join(lines) + "\n")
    print("size", (hi - lo).round(3), "middle", ((lo + hi) / 2).round(3), "min", lo.round(2), "max", hi.round(2))
    for name, (_, p) in c.bones.items():
        assert np.all(p >= lo - 1e-6) and np.all(p <= hi + 1e-6), name + " outside the mesh bounds"


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(EXPORT, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    c = skeleton()
    flesh(c)
    marks_of_body(c)
    parts = half(c)
    ob = whole(c, parts)
    me = ob.data
    print("triangles", len(me.polygons), "vertices", len(me.vertices), "max weights", max(len(v.groups) for v in me.vertices))
    img = picture("shark_ink", paint(layout(parts)))
    body = rig(c, ob)
    if "quick" not in sys.argv:
        show(ob, body, img)
    table(c, ob)
    export(ob, body)


main()

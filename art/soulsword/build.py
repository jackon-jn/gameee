"""Builds the soul sword as three light meshes (Blade, Hilt, Tendrils) from outlines.py, with the pictures of paint.py on
them, and writes soulsword.glb. Blender's x, y, z in metres become x, z, -y in studs in the game.
Blender -b --factory-startup --python-exit-code 1 -P art/soulsword/build.py -- [look]     (after paint.py)"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from outlines import BLADE, DIAMOND, FRONT, GEM, GUARD, POMMEL, REAR, at, line

OUT = os.path.join(HERE, "../renders/soulsword")
FRAMES = {"hilt": (-1.74, 1.74, -1.32, 1.8), "blade": (-.5, .5, .74, 5.8)}  # the same as in paint.py


def depth(P, line):
    """Distance from each point to the closed line."""
    A = np.array(line); B = np.roll(A, -1, 0)
    d = B - A
    t = np.clip(((P[:, None] - A)*d).sum(2)/np.maximum((d*d).sum(1), 1e-12), 0, 1)
    return np.linalg.norm(P[:, None] - (A + t[..., None]*d), axis=2).min(1)


def inside(P, line):
    A = np.array(line); B = np.roll(A, -1, 0)
    up = (A[:, 1] > P[:, None, 1]) != (B[:, 1] > P[:, None, 1])
    with np.errstate(divide="ignore", invalid="ignore"):
        x = (B[:, 0] - A[:, 0])*(P[:, None, 1] - A[:, 1])/(B[:, 1] - A[:, 1]) + A[:, 0]
    return (up & (P[:, None, 0] < x)).sum(1) % 2 == 1


class Mesh:
    def __init__(self, name):
        self.name, self.v, self.f, self.uv = name, [], [], []

    def add(self, verts, faces, uvs):
        n = len(self.v)
        self.v += [tuple(v) for v in verts]; self.uv += [tuple(u) for u in uvs]
        self.f += [tuple(i + n for i in f) for f in faces]

    def plate(self, line, thick, bevel, sheet, step=.09, ridge=None):
        """A pillow with the outline as its sharp rim: it rises over `bevel`, then stays flat or climbs to a middle ridge."""
        A = np.array(line)
        keep = [0]
        for i in range(1, len(A)):  # no points closer than the eye can tell
            if np.linalg.norm(A[i] - A[keep[-1]]) > .022:
                keep.append(i)
        A = A[keep]
        way = np.roll(A, -1, 0) - np.roll(A, 1, 0)
        inn = np.stack((-way[:, 1], way[:, 0]), 1)/np.maximum(np.linalg.norm(way, axis=1), 1e-9)[:, None]
        pts, edges = [Vector(p) for p in A], [(i, (i + 1) % len(A)) for i in range(len(A))]
        for share in (.3, 1):
            Q = A + inn*bevel*share
            good = inside(Q, line) & (depth(Q, line) > bevel*share*.93)
            last = None
            for i, q in enumerate(Q):
                if good[i]:
                    pts.append(Vector(q))
                    if last == i - 1 and i:
                        edges.append((len(pts) - 2, len(pts) - 1))
                    last = i
        lo, hi = A.min(0), A.max(0)
        G = np.array([(x + (j % 2)*step/2, z) for j, z in enumerate(np.arange(lo[1], hi[1], step*.87)) for x in np.arange(lo[0], hi[0], step)])
        G = G[inside(G, line)]
        pts += [Vector(p) for p in G[depth(G, line) > bevel*1.5]]
        if ridge:
            n = len(pts)
            pts += [Vector((ridge[2] if len(ridge) > 2 else 0, z)) for z in np.linspace(*ridge[:2], 24)]
            edges += [(i, i + 1) for i in range(n, len(pts) - 1)]
        V, _, F, *_ = delaunay_2d_cdt(pts, edges, [list(range(len(A)))], 1, 1e-5)
        P = np.array([tuple(v) for v in V])
        d = depth(P, line)
        t = np.clip(d/bevel, 0, 1)
        h = thick*np.sqrt(np.clip(1 - (1 - t)**2, 0, 1))
        if ridge:
            h = h*.55 + thick*.45*np.clip(d/.25, 0, 1)
        rim = d < 1e-4
        x0, x1, z0, z1 = FRAMES[sheet]
        uv = [((x - x0)/(x1 - x0), (z - z0)/(z1 - z0)) for x, z in P]
        front = [(x, -y, z) for (x, z), y in zip(P, h)]
        back = {i: len(P) + k for k, i in enumerate(np.flatnonzero(~rim))}
        verts = front + [(P[i][0], h[i], P[i][1]) for i in back]
        faces = [tuple(f) for f in F] + [tuple(back.get(i, i) for i in f[::-1]) for f in F]
        self.add(verts, faces, uv + [uv[i] for i in back])

    def tube(self, path, sizes, around, uv, squash=1.):
        """A tube along the points; its frame does not twist."""
        P = [Vector(p) for p in path]
        up = Vector((0, 0, 1)) if abs((P[1] - P[0]).normalized().z) < .9 else Vector((1, 0, 0))
        verts, uvs, faces, run = [], [], [], 0
        for i, p in enumerate(P):
            way = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
            up = (up - way*up.dot(way)).normalized()
            side = way.cross(up)
            run += (p - P[i - 1]).length if i else 0
            for k in range(around + 1):
                a = 2*math.pi*k/around
                verts.append(p + (up*math.cos(a)*squash + side*math.sin(a))*sizes[i]); uvs.append(uv(k/around, run, verts[-1]))
        n = around + 1
        for i in range(len(P) - 1):
            faces += [(i*n + k, i*n + k + 1, i*n + n + k + 1, i*n + n + k) for k in range(around)]
        self.add(verts, faces, uvs)

    def make(self, sheet):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        layer = me.uv_layers.new(name="UVMap")
        for loop in me.loops:
            layer.data[loop.index].uv = self.uv[loop.vertex_index]
        me.validate(); me.update()
        me.shade_smooth()
        mat = bpy.data.materials.new(self.name); mat.use_nodes = True
        tree = mat.node_tree
        tex = tree.nodes.new("ShaderNodeTexImage"); tex.image = bpy.data.images.load(os.path.join(OUT, sheet + ".png"))
        tree.links.new(tex.outputs[0], tree.nodes["Principled BSDF"].inputs["Base Color"])
        me.materials.append(mat)
        ob = bpy.data.objects.new(self.name, me); bpy.context.collection.objects.link(ob)
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        print("MESH", self.name, len(me.polygons), "triangles", [round(v, 3) for v in np.array([v.co for v in me.vertices]).min(0)], [round(v, 3) for v in np.array([v.co for v in me.vertices]).max(0)])


def smooth(points, n):
    """n points on a smooth line through the given ones (Catmull-Rom)."""
    P = np.array(points, float); P = np.vstack((2*P[0] - P[1], P, 2*P[-1] - P[-2]))
    out = []
    for q in np.linspace(0, len(points) - 1 - 1e-6, n):
        i, t = int(q), q % 1
        a, b, c, d = P[i:i + 4]
        out.append(.5*(2*b + (c - a)*t + (2*a - 5*b + 4*c - d)*t*t + (3*b - a - 3*c + d)*t**3))
    return np.array(out)


# where the dark strands run: pixels of the straightened picture along and off the middle, then depth in studs (minus is in front)
WRAPS = [
    (.09, [(870, 70, .1), (915, 150, .14), (985, 118, .13), (1055, 225, .04), (1108, 190, -.12), (1112, 60, -.19), (1140, -60, -.19),
           (1185, -175, -.1), (1225, -262, .02), (1275, -225, .13), (1290, -120, .17), (1240, -40, .17), (1210, 60, .15), (1235, 150, .08), (1290, 190, .02)]),
    (.07, [(790, 62, .1), (690, 120, .11), (560, 205, .08), (428, 272, 0), (424, 180, -.09), (468, 60, -.15), (520, -60, -.15), (556, -200, -.04),
            (480, -205, .04), (340, -135, .09), (255, -60, .12), (225, 10, .12), (150, 66, .09), (75, 80, 0), (15, 45, -.09), (-35, -10, -.1), (-95, -62, -.02), (-170, -60, .07), (-230, -10, .09)]),
    (.036, [(840, 84, -.02), (740, 120, -.06), (600, 150, -.05), (520, 110, .05), (540, 50, .1), (600, -20, .11), (690, -100, .06), (760, -140, 0), (850, -110, -.03)]),
]


def tendrils():
    m = Mesh("Tendrils")
    for size, keys in WRAPS:
        n = len(keys)*7
        P = smooth([(*(lambda q: (q[0], q[1]))(at(x - 1100, 590 - h)), y) for x, h, y in keys], n)[:, [0, 2, 1]]
        s = np.linspace(0, 1, n)
        body = size*np.clip(np.sin(np.pi*s)**.5, .06, 1)*(1 + .25*np.sin(s*37))
        for k in range(4):
            a = 2*np.pi*(k/4 + s*len(keys)/7)
            way = np.gradient(P, axis=0); way /= np.linalg.norm(way, axis=1)[:, None]
            u = np.cross(way, (0., 1., 0.)); u /= np.maximum(np.linalg.norm(u, axis=1), 1e-6)[:, None]
            w = np.cross(way, u)
            loose = body*(.6 + 1.2*np.sin(s*len(keys)*1.4 + k*1.3)**2)
            m.tube(P + (u*np.cos(a)[:, None] + w*np.sin(a)[:, None])*loose[:, None], body*(.7, .5, .38, .24)[k], 6, lambda q, run, v, k=k: (q + k*.25, run*.8 + k*.3))
        if size > .05:  # thorns that lean along the strand, away from the sword
            for j, i in enumerate(range(6, n - 6, 9)):
                out = P[i]*(1, 1, 0); out /= np.linalg.norm(out)
                way = P[i + 1] - P[i - 1]; way /= np.linalg.norm(way)
                tall = size*(2.1 + 1.1*math.sin(j*2.4))
                spine = [P[i] + out*tall*q + way*tall*1.1*q*q for q in (0, .35, .7, 1)]
                m.tube(spine, [size*k for k in (1, .62, .28, .02)], 5, lambda q, run, v: (q, run))
    m.make("tendril")


bpy.ops.wm.read_factory_settings(use_empty=True)
blade = Mesh("Blade")
blade.plate(BLADE, .085, .05, "blade", .085, ridge=(1.5, 5.6))
blade.plate(GEM, .125, .07, "blade", .06)
blade.make("blade")

hilt = Mesh("Hilt")
hilt.plate(POMMEL, .075, .035, "hilt")
hilt.plate(GUARD, .11, .08, "hilt")
hilt.plate(DIAMOND, .165, .05, "hilt")
hilt.plate([at(822, 590), at(934, 500), at(1068, 590), at(934, 680)][::-1], .115, .03, "hilt")
hook = [(862, 312), (934, 370), (990, 426), (1022, 480), (962, 452), (906, 402)]
for flip in (False, True):
    P = line(*[(u, 1180 - v) if flip else (u, v) for u, v in hook + hook[:1]])[:-1]
    hilt.plate(P if sum(a[0]*b[1] - b[0]*a[1] for a, b in zip(P, P[1:] + P[:1])) > 0 else P[::-1], .1, .018, "hilt")
top, low = at(0, 556)[0], at(0, 626)[0]
x0, x1, z0, z1 = FRAMES["hilt"]
mid, half = (top + low)/2, (top - low)/2
rows = np.linspace(REAR - .1, FRONT + .12, 40)
hilt.tube([(mid, 0, z) for z in rows], [half*(1 + .05*math.sin(z*2*math.pi/.115)) for z in rows], 12,
          lambda q, run, v: ((v.x - x0)/(x1 - x0), (v.z - z0)/(z1 - z0)))
hilt.make("hilt")
tendrils()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "soulsword.glb"), export_format="GLB", export_yup=True)
print("GLB", os.path.getsize(os.path.join(OUT, "soulsword.glb")))

VIEWS = (("front", (0, -9, 2), (0, 0, 2), 7.9, 460, 1040), ("three", (6, -7, 5), (0, 0, 2), 7.9, 460, 1040),
         ("side", (9, -.8, 2), (0, 0, 2), 7.9, 300, 1040), ("hilt", (2.2, -6, 1.6), (0, 0, -.1), 3.9, 1040, 1040))
if "look" in sys.argv:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = 12
    scene.world = bpy.data.worlds.new("w"); scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.12, .17, .23, 1)
    scene.view_settings.view_transform = "Standard"
    for mat in bpy.data.materials:
        b = mat.node_tree.nodes.get("Principled BSDF")
        tex = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE")
        mat.node_tree.links.new(tex.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .75
        b.inputs["Roughness"].default_value = .35
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2; sun.rotation_euler = (.9, .3, .4)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    for o in (sun, cam):
        bpy.context.collection.objects.link(o)
    scene.camera = cam; cam.data.type = "ORTHO"
    for name, eye, look, size, w, h in VIEWS:
        cam.location = eye
        cam.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        cam.data.ortho_scale = size; scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.filepath = os.path.join(OUT, "look-" + name + ".png")
        bpy.ops.render.render(write_still=True)

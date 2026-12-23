"""Packs the soul sword for src/client/WeaponModels: the sword with its pictures baked into the points, the four souls
that fill the gap, and the great blade of the last hit.
Blender -b -P art/soulsword/export.py   (after make.sh)"""
import ast, base64, os, struct
import bmesh, bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
MADE = os.path.join(HERE, "../renders/soulsword")
DATA = os.path.join(HERE, "../../src/client/WeaponModels")
STUDS, GRIP, CHUNK = 4.0, -.157, 190_000
MOST = 19_000  # triangles of the sword; Roblox takes 20,000 a mesh

# the two outlines come from build.py, which cannot be imported (it builds the model)
source = open(os.path.join(HERE, "build.py")).read()
space = {"np": np}
for node in ast.parse(source).body:
    name = getattr(node, "name", None) or getattr(getattr(node, "targets", [None])[0], "id", None)
    if name in ("cub", "BLADE", "GAP"):
        exec(compile(ast.Module([node], []), "build.py", "exec"), space)


def width(outline):
    P = np.array(outline, float)
    zs = np.linspace(P[:, 1].min(), P[:, 1].max(), 400)
    ws = np.zeros(400)
    for (x0, z0), (x1, z1) in zip(P[:-1], P[1:]):
        lo, hi = min(z0, z1), max(z0, z1)
        at = (zs >= lo) & (zs <= hi)
        if hi - lo > 1e-9:
            ws[at] = np.maximum(ws[at], x0 + (x1 - x0)*(zs[at] - z0)/(z1 - z0))
    return zs, ws


def game(p):
    return Vector((p[0]*STUDS, (p[2] - GRIP)*STUDS, -p[1]*STUDS))


def lens(zs, ws, thick, inner, outer, around=12):
    """a flat drop of light: bright along the middle, deep at the edges"""
    verts, faces = [], []
    for z, w in zip(zs, ws):
        for k in range(around):
            a = 2*np.pi*k/around
            c, s = np.cos(a), np.sin(a)
            n = Vector((c*thick, s*max(w, 1e-3), 0)).normalized()
            mix = abs(c)**1.5
            verts.append((game((c*w, s*thick*min(1, w/.03), z)), game((n.x, n.y, GRIP)).normalized(), inner*(1 - mix) + outer*mix))
    for i in range(len(zs) - 1):
        for k in range(around):
            a, b = i*around + k, i*around + (k + 1) % around
            faces += [(a, b, b + around), (a, b + around, a + around)]
    # both ends closed
    for i, flip in ((0, True), (len(zs) - 1, False)):
        for k in range(1, around - 1):
            f = (i*around, i*around + k, i*around + k + 1)
            faces.append(f[::-1] if flip else f)
    return verts, faces


def picture(name):
    im = bpy.data.images.load(os.path.join(MADE, name + ".png"))
    im.colorspace_settings.name = "Non-Color"
    a = np.empty(im.size[0]*im.size[1]*4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(im.size[1], im.size[0], 4)[..., :3]


def sword():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(MADE, "soulsword.blend"))
    o = bpy.data.objects["SoulSword"]
    o.data.transform(o.matrix_world)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    while True:  # split the longest edges until the points are close enough to carry the pictures
        edges = sorted(bm.edges, key=lambda e: -e.calc_length())[:400]
        if len(bm.faces) + 2*len(edges) > MOST:
            break
        bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    me = bpy.data.meshes.new("fine")
    bm.to_mesh(me)
    me.calc_tangents()
    maps = {n: picture(n) for n in ("color", "normal", "emissive", "metalness")}
    size = maps["color"].shape[0]
    uv = me.uv_layers.active.data
    out = {"metal": ([], [], {}), "glow": ([], [], {})}
    for f in me.polygons:
        loops = [me.loops[i] for i in f.loop_indices]
        at = [tuple(min(size - 1, max(0, int(uv[i].uv[k]*size))) for k in (1, 0)) for i in f.loop_indices]
        kind = "glow" if sum(maps["emissive"][a][0] for a in at)/3 > .45 else "metal"
        verts, faces, index = out[kind]
        ids = []
        for l, a in zip(loops, at):
            p = me.vertices[l.vertex_index].co
            t = maps["normal"][a]*2 - 1
            n = (l.tangent*float(t[0]) + l.bitangent*float(t[1]) + l.normal*float(t[2])).normalized()
            c = maps["color"][a]
            if kind == "metal":  # no metal shading on point colours, so lift the dark steel a little
                c = np.clip(c*1.12 + np.array((.012, .02, .03)), 0, 1)
            key = (l.vertex_index, a)
            if key not in index:
                index[key] = len(verts)
                verts.append((game(p), Vector((n.x, n.z, -n.y)), c))
            ids.append(index[key])
        faces.append(ids)
    return {k: v[:2] for k, v in out.items()}


meshes = sword()
white, teal, deep = np.array((.86, 1, .97)), np.array((.25, .93, .82)), np.array((.03, .42, .5))
zs, ws = width(space["GAP"])
cuts = [-.02, .2, .41, .62, .83]
for name, lo, hi in zip(("soula", "soulb", "soulc", "sould"), cuts, cuts[1:]):
    at = (zs >= lo - .001) & (zs <= hi + .001)
    meshes[name] = lens(zs[at][::3], np.maximum(ws[at][::3]*.94, .0008), .011, white, teal)
zs, ws = width(space["BLADE"])
ws = np.convolve(np.pad(ws, 12, "edge"), np.hanning(25)/np.hanning(25).sum(), "valid")
ws[-1] = .0008
meshes["great"] = lens(zs[::4]*2.0, ws[::4]*2.3, .035, teal, deep, 16)
meshes["core"] = lens(zs[::4]*1.9, ws[::4]*1.25, .05, white, teal, 16)

points = [p for v, _ in meshes.values() for p, _, _ in v]
lo = Vector(min(p[i] for p in points) for i in range(3))
hi = Vector(max(p[i] for p in points) for i in range(3))
size = hi - lo


def blob(verts, faces):
    raw = struct.pack("<HH", len(verts), len(faces))
    for p, n, c in verts:
        raw += struct.pack("<3H", *(round((p[i] - lo[i])/size[i]*65535) for i in range(3)))
        raw += struct.pack("<3b", *(round(q*127) for q in n)) + struct.pack("<3B", *(int(max(0, min(255, round(255*x)))) for x in c))
    for f in faces:
        raw += struct.pack("<3H", *f)
    return base64.b64encode(raw).decode()


text = ";".join(f"{k}:{blob(*m)}" for k, m in meshes.items())
parts = [text[i:i + CHUNK] for i in range(0, len(text), CHUNK)]
for i, part in enumerate(parts):
    with open(os.path.join(DATA, "SoulSword" + (f"_{i + 1}" if i else "") + ".luau"), "w") as f:
        f.write("--!strict\n-- Soul Sword: packed triangles. Generated by art/soulsword/export.py, do not edit.\n-- stylua: ignore\nreturn {\n")
        if i == 0:
            f.write(f"\tlow = Vector3.new({lo.x:.4f}, {lo.y:.4f}, {lo.z:.4f}),\n\tsize = Vector3.new({size.x:.4f}, {size.y:.4f}, {size.z:.4f}),\n\tparts = {len(parts)},\n")
        f.write(f'\tdata = "{part}",\n}}\n')
print("PACKED", {k: (len(v), len(f)) for k, (v, f) in meshes.items()}, "files", len(parts), "low", [round(q, 2) for q in lo], "high", [round(q, 2) for q in hi])

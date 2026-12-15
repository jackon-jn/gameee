"""Shared helpers for Gameeee Blender kit scripts (run headless: blender -b --python <kit>/build.py).
Conventions (art/README.md): 1 Blender unit = 1 stud, Z up, asset origin = centre of its base,
one mesh per material named <Asset>_<Material>, box-projected world-scale UVs, GLB export (Y up)."""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix, noise

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # .../art
EXPORT = os.path.join(ROOT, "export")
RENDERS = os.path.join(ROOT, "renders")
UV_STUDS = 8.0  # 1 UV unit = this many studs (Roblox tiles materials over MeshPart UVs)
HARD_TRIS, SOFT_TRIS = 20000, 8000

# Material suffix -> preview colour (sRGB 0-255). Studio sets the real Material/Color from the same suffix.
PALETTE = {
    "Stone": (196, 178, 148), "DarkStone": (112, 104, 96), "Cobble": (150, 136, 118), "Plaster": (232, 220, 196),
    "Timber": (86, 58, 40), "Roof": (62, 92, 108), "RoofRed": (150, 70, 52), "Gold": (214, 170, 72),
    "Iron": (52, 50, 54), "Glow": (255, 196, 110), "Rune": (120, 220, 255), "Cloth": (150, 40, 46),
    "ClothBlue": (40, 70, 130), "Bark": (92, 66, 46), "Leaf": (96, 150, 64), "LeafDark": (58, 104, 52),
    "LeafAutumn": (204, 128, 52), "Pine": (46, 88, 60), "Rock": (128, 124, 116), "Moss": (92, 120, 60),
    "Snow": (236, 240, 248), "Grass": (110, 160, 70), "Petal": (230, 120, 160), "PetalGlow": (150, 230, 255),
    "Water": (70, 150, 170), "Wood": (140, 100, 64),
    "WhiteStone": (236, 230, 214),
    "Marble": (230, 226, 214),
    "MarbleRed": (150, 60, 70),
    "NightStone": (34, 28, 44),
    "NightTrim": (56, 30, 66),
    "Basalt": (74, 58, 52),
    "Ash": (80, 66, 62),
    "Lava": (255, 100, 30),
    "DarkMetal": (26, 28, 40),
    "NeonCyan": (40, 230, 255),
    "NeonViolet": (170, 70, 255),
    "NeonMagenta": (210, 50, 150),
    "NeonRed": (230, 60, 80),
    "NeonMint": (140, 255, 210),
    "Crystal": (205, 195, 255),
    "CrystalGlow": (160, 130, 255),
    "Void": (20, 10, 35),
    "PlasterRed": (190, 50, 45),
    "Paper": (245, 236, 212),
    "Hay": (214, 178, 96),
    "ClothGreen": (60, 120, 70),
    "Canvas": (124, 100, 72),
    "Glass": (64, 56, 48),
    "RoofBlue": (70, 96, 150),
    "LeafGold": (232, 184, 72),
    "Paving": (215, 205, 190),
    "Path": (205, 172, 138),
}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb_to_linear(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(suffix):
    m = bpy.data.materials.get(suffix)
    if m:
        return m
    m = bpy.data.materials.new(suffix)
    m.use_nodes = True
    rgb = PALETTE.get(suffix, (200, 200, 200))
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*[srgb_to_linear(v) for v in rgb], 1)
    m.diffuse_color = (*[srgb_to_linear(v) for v in rgb], 1)  # workbench preview
    return m


def uv_box(bm, studs=UV_STUDS):
    """World-scale box projection: each face takes the two axes it does not face."""
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        a, b = [(1, 2), (0, 2), (0, 1)][ax]
        for l in f.loops:
            co = l.vert.co
            l[uv].uv = (co[a] / studs, co[b] / studs)


class Asset:
    """Collects geometry per material suffix; finish() makes one object per suffix at `origin`."""

    def __init__(self, name, origin=(0, 0, 0)):
        self.name, self.origin, self.parts = name, Vector(origin), {}

    def bm(self, suffix):
        if suffix not in self.parts:
            self.parts[suffix] = bmesh.new()
        return self.parts[suffix]

    def _place(self, bm, geom_verts, center, rot):
        m = Matrix.Translation(Vector(center)) @ rot
        bmesh.ops.transform(bm, matrix=m, verts=geom_verts)

    def box(self, suffix, center, size, bevel=0.25, rz=0.0, rx=0.0, ry=0.0, segments=1):
        bm = self.bm(suffix)
        res = bmesh.ops.create_cube(bm, size=1.0)
        verts = res["verts"]
        bmesh.ops.scale(bm, vec=Vector(size), verts=verts)
        if bevel > 0:
            edges = list({e for v in verts for e in v.link_edges})
            bevel = min(bevel, min(size) * 0.45)
            bmesh.ops.bevel(bm, geom=edges + verts, offset=bevel, segments=segments, affect='EDGES', profile=0.5)
        rot = (Matrix.Rotation(rz, 4, 'Z') @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rx, 4, 'X'))
        self._transform_new(bm, center, rot)
        return bm

    def _transform_new(self, bm, center, rot):
        # transform every vert added since the last call (tracked with a layer flag)
        lay = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
        fresh = [v for v in bm.verts if v[lay] == 0]
        bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(center)) @ rot, verts=fresh)
        for v in fresh:
            v[lay] = 1

    def cyl(self, suffix, center, r1, r2, h, segs=12, rz=0.0, rx=0.0, ry=0.0, cap=True):
        """Tapered cylinder/cone, base at center, height along +Z (before rotation)."""
        bm = self.bm(suffix)
        bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segs, radius1=r1, radius2=max(r2, 0.0001), depth=h,
                              matrix=Matrix.Translation((0, 0, h / 2)))
        rot = (Matrix.Rotation(rz, 4, 'Z') @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rx, 4, 'X'))
        self._transform_new(bm, center, rot)
        return bm

    def ico(self, suffix, center, radius, subdiv=2, scale=(1, 1, 1), jitter=0.0, seed=0):
        """Icosphere blob; jitter displaces verts by noise (fraction of radius) for rocks/canopies."""
        bm = self.bm(suffix)
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
        lay = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
        fresh = [v for v in bm.verts if v[lay] == 0]
        off = Vector((seed * 7.31, seed * 3.17, seed * 5.71))
        for v in fresh:
            if jitter:
                d = noise.noise(v.co * (1.6 / radius) + off)
                v.co *= 1 + jitter * d
            v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
        self._transform_new(bm, center, Matrix.Identity(4))
        return bm

    def raw(self, suffix):
        """Escape hatch: returns the bmesh; call commit(suffix, center, rot) after adding verts yourself."""
        return self.bm(suffix)

    def commit(self, suffix, center=(0, 0, 0), rz=0.0):
        self._transform_new(self.bm(suffix), center, Matrix.Rotation(rz, 4, 'Z'))

    def finish(self, shade_flat=True):
        objs = []
        for suffix, bm in self.parts.items():
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
            bm.normal_update()
            uv_box(bm)
            me = bpy.data.meshes.new(f"{self.name}_{suffix}")
            bm.to_mesh(me)
            bm.free()
            for p in me.polygons:
                p.use_smooth = not shade_flat
            me.materials.append(material(suffix))
            o = bpy.data.objects.new(f"{self.name}_{suffix}", me)
            bpy.context.scene.collection.objects.link(o)
            o.location = self.origin
            objs.append(o)
        self.parts = {}
        return objs


def triangulate_all(objs):
    for o in objs:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.to_mesh(o.data)
        bm.free()


def check(objs):
    """Prints PASS/FAIL per mesh; returns number of failures."""
    fails, names = 0, set()
    for o in objs:
        me = o.data
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        bm = bmesh.new()
        bm.from_mesh(me)
        nonman = sum(1 for e in bm.edges if not e.is_manifold)
        bm.free()
        bad = []
        if tris > HARD_TRIS:
            bad.append(f"tris {tris} > {HARD_TRIS}")
        if not me.uv_layers:
            bad.append("no UVs")
        if o.name in names:
            bad.append("duplicate name")
        if tris == 0:
            bad.append("empty")
        names.add(o.name)
        warn = (f" WARN tris>{SOFT_TRIS}" if tris > SOFT_TRIS else "") + (f" WARN nonmanifold_edges={nonman}" if nonman else "")
        print(("FAIL " if bad else "PASS ") + f"{o.name}: tris={tris}{warn} {'; '.join(bad)}")
        fails += bool(bad)
    print(f"CHECK {'FAILED' if fails else 'PASSED'}: {len(objs)} meshes, {fails} failures")
    return fails


def export_glb(objs, filename):
    os.makedirs(EXPORT, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    path = os.path.join(EXPORT, filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=True, export_materials='EXPORT')
    print("EXPORTED", path, os.path.getsize(path), "bytes")
    return path


def render(filename, target=(0, 0, 0), distance=120, elev_deg=25, azim_deg=35, lens=40, size=(1400, 900), ortho_scale=None):
    """Workbench preview render with material colours, shadows and cavity, saved under art/renders."""
    os.makedirs(RENDERS, exist_ok=True)
    scn = bpy.context.scene
    scn.render.engine = 'BLENDER_WORKBENCH'
    sh = scn.display.shading
    sh.light, sh.color_type = 'STUDIO', 'MATERIAL'
    sh.show_shadows, sh.show_cavity = True, True
    sh.cavity_type, sh.cavity_ridge_factor, sh.cavity_valley_factor = 'BOTH', 1.0, 1.2
    scn.display.shadow_focus = 0.6
    scn.render.resolution_x, scn.render.resolution_y = size
    cam_data = bpy.data.cameras.get("PreviewCam") or bpy.data.cameras.new("PreviewCam")
    cam_data.lens = lens
    if ortho_scale:
        cam_data.type, cam_data.ortho_scale = 'ORTHO', ortho_scale
    cam = bpy.data.objects.get("PreviewCam") or bpy.data.objects.new("PreviewCam", cam_data)
    if cam.name not in scn.collection.objects:
        scn.collection.objects.link(cam)
    e, a = math.radians(elev_deg), math.radians(azim_deg)
    t = Vector(target)
    cam.location = t + Vector((math.cos(e) * math.sin(a), -math.cos(e) * math.cos(a), math.sin(e))) * distance
    cam.rotation_euler = (t - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scn.camera = cam
    cam_data.clip_end = distance * 10
    scn.render.filepath = os.path.join(RENDERS, filename)
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scn.render.filepath)

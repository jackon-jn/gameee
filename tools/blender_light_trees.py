"""Phone budget (gameee #148): lighter versions of the tree, bush and grass meshes that are placed in the world.
Run: blender -b --python tools/blender_light_trees.py -- <dir with nature.glb and foliage_trees.glb> <out dir>
Output: <out>/trees_light.glb and <out>/plants_light.glb (same mesh names, same origin, same bounding box) and before/after renders.
The clumps of a canopy are joined into one shell (no hidden inner faces), then collapsed to TARGET triangles.
Collapsing the kit's thin forked limbs tears them, so that bark is grown again from the same seeds with fewer sides and rings.
The bounding box is restored exactly: Roblox centres a MeshPart on it, so a swap in place must not move a tree."""
import bpy, bmesh, math, os, sys
from mathutils import Vector, kdtree

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(HERE, "art", "lib"), os.path.join(HERE, "tools")]
import common  # noqa: E402
import blender_foliage_kit as kit  # noqa: E402

SRC, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
common.EXPORT, common.RENDERS = OUT, OUT

TARGET = {  # full-detail triangles
    "WindsweptPine_Bark": 900, "WindsweptPine_Leaf": 1050,
    "GnarledOak_A_Bark": 1030, "GnarledOak_A_Leaf": 950,
    "GnarledOak_B_Bark": 910, "GnarledOak_B_Leaf": 850,
    "GoldenMaple_L_Bark": 1030, "GoldenMaple_L_GoldLeaf": 1200,
    "GoldenMaple_M_Bark": 870, "GoldenMaple_M_GoldLeaf": 950,
    "Oak_A_Bark": 360, "Oak_A_Leaf": 900, "Oak_A_LeafDark": 420,
    "Oak_B_Bark": 360, "Oak_B_Leaf": 900, "Oak_B_LeafDark": 420,
    "Oak_C_Bark": 460, "Oak_C_Leaf": 900, "Oak_C_LeafDark": 420,
    "Autumn_A_Bark": 360, "Autumn_A_LeafAutumn": 1100,
    "DeadTree_A_Bark": 1000,
    "Bush_A_Leaf": 290, "Bush_A_LeafDark": 200,
    "GrassTuft_A_Grass": 160, "GrassTuft_B_Grass": 200,
}
PLANTS = ("Bush_", "GrassTuft_")
SIDES = {10: 6, 8: 5, 7: 4, 6: 4}  # kit tube sides -> light tube sides; thinner tubes get 3
MAX_DRIFT = 0.045  # silhouette check: 95% of old surface points stay this close, as a share of the mesh's size


full_tube = kit.tube


def light_tube(bm, pts, radii, segs=8, lobes=0, lobe_amp=0.0, lobe_len=2, **kw):
    """The kit's tube with fewer sides and every other ring; positions come from the caller's seed, so limbs stay put."""
    # 10 sides sample the 5-lobed root flare only at its peaks, so the flare is a plain widening of the first rings
    r = [q * (1 + lobe_amp * max(0.0, 1 - i / max(lobe_len, 1))) if lobes else q for i, q in enumerate(radii)]
    keep = [i for i in range(len(pts)) if i % 2 == 0 or i == len(pts) - 1]
    kw["twist"] = kw.get("twist", 0.0) * 2
    return full_tube(bm, [pts[i] for i in keep], [r[i] for i in keep], segs=SIDES.get(segs, 3), **kw)


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def bbox(o):
    xs = [v.co for v in o.data.vertices]
    return Vector([min(v[i] for v in xs) for i in range(3)]), Vector([max(v[i] for v in xs) for i in range(3)])


def only(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def join_shell(o):
    """Union of the mesh's own overlapping clumps. Keeps the old mesh if the solver loses a side of the shape."""
    old, lo, hi = o.data.copy(), *bbox(o)
    only(o)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=0.001)
    bpy.ops.mesh.intersect_boolean(operation='UNION', use_self=True, solver='EXACT')
    bpy.ops.object.mode_set(mode='OBJECT')
    if o.data.polygons:
        a, b = bbox(o)
        if (a - lo).length < 0.02 and (b - hi).length < 0.02:
            return True
    o.data = old
    return False


def weld(bm):
    """A GLB stores flat faces unconnected; collapsing them like that tears the mesh."""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)


def open_edges(o):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    weld(bm)
    n = sum(e.is_boundary for e in bm.edges)
    bm.free()
    return n


def collapse(o, target):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    weld(bm)
    bm.to_mesh(o.data)
    bm.free()
    for _ in range(4):
        n = tris(o)
        if n <= target:
            return
        only(o)
        m = o.modifiers.new("d", 'DECIMATE')
        m.ratio, m.use_collapse_triangulate = target / n, True
        bpy.ops.object.modifier_apply(modifier="d")


def light_blades(o):
    """nature.glb grass: every blade is 4 rings of 3 points. Keep the foot, one ring at half height and a pointed tip."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    weld(bm)
    left, blades = set(bm.verts), []
    while left:
        blade, todo = [], [left.pop()]
        while todo:
            v = todo.pop()
            blade.append(v)
            near = {e.other_vert(v) for e in v.link_edges} & left
            left -= near
            todo += near
        assert len(blade) == 12, len(blade)
        blades.append([v.co.copy() for v in sorted(blade, key=lambda v: v.co.z)])
    bm.clear()
    for co in blades:
        foot, low, high, end = co[0:3], co[3:6], co[6:9], co[9:12]
        mid = [(a + min(high, key=lambda b: (b - a).length)) / 2 for a in low]
        c = sum(foot, Vector()) / 3
        foot = [min(foot, key=lambda f: (f - c - (m - sum(mid, Vector()) / 3)).length) for m in mid]
        assert len({tuple(f) for f in foot}) == 3, "foot and middle ring do not pair up"
        f, m, tip = [bm.verts.new(p) for p in foot], [bm.verts.new(p) for p in mid], bm.verts.new(sum(end, Vector()) / 3)
        bm.faces.new(f)
        for i in range(3):
            j = (i + 1) % 3
            bm.faces.new((f[i], f[j], m[j], m[i]))
            bm.faces.new((m[i], m[j], tip))
    bm.to_mesh(o.data)
    bm.free()


def drift(old, new):
    """95th percentile distance from old vertices on the outer shell to the new surface, over the mesh's size."""
    d = []
    for v in old:
        hit, loc, _, _ = new.closest_point_on_mesh(v)
        d.append((loc - v).length)
    d.sort()
    lo, hi = bbox(new)
    return d[int(len(d) * 0.95)] / (hi - lo).length


def outer(o):
    """Vertices seen from outside: a ray away from the middle of the mesh meets nothing else."""
    lo, hi = bbox(o)
    mid, pts = (lo + hi) / 2, []
    for v in o.data.vertices:
        d = (v.co - mid).normalized()
        if not o.ray_cast(v.co + d * 0.05, d)[0]:
            pts.append(v.co.copy())
    return pts


def main():
    common.reset()
    for f in ("nature.glb", "foliage_trees.glb"):
        bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, f))
    src = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
    missing = [n for n in TARGET if n not in src]
    assert not missing, missing
    kit.tube = light_tube
    grown = {o.name.split(".")[0]: o for o in kit.build_all()[0]}
    done, fails = [], 0
    for name, target in TARGET.items():
        old = src[name]
        only(old)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        regrow = name in grown and name.endswith("_Bark")
        new = (grown[name] if regrow else old).copy()
        new.data = new.data.copy()
        bpy.context.scene.collection.objects.link(new)
        grass = name.endswith("_Grass")
        if grass:
            light_blades(new)
        joined = grass or name.endswith(("_Bark", "Bush_A_Leaf")) or join_shell(new)  # a union of thin or barely touching pieces grows; collapse those as they are
        shell = tris(new)
        if not regrow:
            collapse(new, target)
        lo, hi = bbox(old)
        a, b = bbox(new)
        for v in new.data.vertices:  # exact old box, so the swap keeps position and size
            v.co = Vector([lo[i] + (v.co[i] - a[i]) * (hi[i] - lo[i]) / (b[i] - a[i]) for i in range(3)])
        smooth = sum(p.use_smooth for p in old.data.polygons) * 2 > len(old.data.polygons)  # faceted canopies stay faceted
        bm = bmesh.new()
        bm.from_mesh(new.data)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        sides = [frozenset(f.verts) for f in bm.faces]  # a clump collapsed to nothing is two faces on the same three points
        bmesh.ops.delete(bm, geom=[f for f, k in zip(bm.faces[:], sides) if sides.count(k) > 1], context='FACES')
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        for lay in list(bm.loops.layers.uv):
            bm.loops.layers.uv.remove(lay)
        for f in bm.faces:
            f.smooth = smooth
        common.uv_box(bm)
        bm.to_mesh(new.data)
        bm.free()
        bpy.context.view_layer.update()
        dr = drift(outer(old), new)
        torn = open_edges(new) - open_edges(old)
        bad = dr > MAX_DRIFT or tris(new) > target * 1.1 or torn > 0
        fails += bad
        print(f"LIGHT {'FAIL' if bad else 'ok  '} {name}: {tris(old)} -> shell {shell}{'' if joined else ' (union refused)'}"
              f" -> {tris(new)} {'smooth' if smooth else 'flat'}, drift {dr:.3f}, open edges {torn:+d}, box {tuple(round(v, 1) for v in hi - lo)}")
        old.name, new.name = name + "_old", name
        new.data.name = name
        done.append((old, new))
    keep = {o for p in done for o in p}
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o)
    news = [n for _, n in done]
    for n in news:
        n.location = (0, 0, 0)
    fails += common.check(news)
    plants = [n for n in news if n.name.startswith(PLANTS)]
    common.export_glb([n for n in news if n not in plants], "trees_light.glb")
    common.export_glb(plants, "plants_light.glb")
    print("TOTAL", sum(tris(o) for o, _ in done), "->", sum(tris(n) for n in news), "FAILS", fails)

    # before (back row) and after (front row), same light, same lens
    world = bpy.data.worlds.new("Sky")
    world.color = (0.35, 0.45, 0.6)
    bpy.context.scene.world = world
    species = []
    for _, n in done:
        s = n.name.rsplit("_", 1)[0]
        if s not in species:
            species.append(s)
    for tag in ("before", "after"):
        for old, new in done:
            s = new.name.rsplit("_", 1)[0]
            o, hide = (old, new) if tag == "before" else (new, old)
            hide.hide_render, o.hide_render = True, False
            o.location = (species.index(s) * 62, 0, 0)
        w = (len(species) - 1) * 62
        for shot in range(3):
            common.render(f"light_{tag}_{shot}.png", ((1 + 3.5 * shot) * 62, 0, 22), 300, 4, 0, 50, (1700, 560))
        common.render(f"light_{tag}_far.png", (w / 2, 0, 20), 1500, 4, 0, 50, (1800, 420))
        for s in ("Bush_A", "GrassTuft_A", "GrassTuft_B"):
            common.render(f"light_{tag}_{s}.png", (species.index(s) * 62, 0, 1.2), 14, 12, 20, 45, (700, 500))


main()

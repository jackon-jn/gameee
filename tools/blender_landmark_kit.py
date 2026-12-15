"""LANDMARK kit for Gameeee: kingdom landmarks, one GLB per landmark (art/export/lm_<key>.glb).
Run: "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python tools/blender_landmark_kit.py -- <key>
Keys: tree (Sylvana Golden World Tree), solarian (Solarian Sanctum), noctis (Noctis cathedral quarter), cinder (Ashfall
Caldera), abyss (Starlight Abyss floor), sky (sky islands and rift gate); legacy: castle, waterfall, glass.
1 unit = 1 stud, Z up, origin = centre of the footprint at ground level, entrances face -Y (Roblox +Z).
Every mesh is <Asset>_<Look> with Look a tools/world/aev_materials.luau LOOKS key, and asset names are prefixed per
landmark (Wt, Sol, Noc, Ash, Aby, Sky) so HubHeroKit.assemble never mixes two landmarks. Walkable surfaces are
separate assets named Deck* (flat or <= 18 deg, >= 16 studs clear between kerbs; checked here) for the collision pass.
Architecture gets a Bevel + Weighted Normal modifier (baked by the GLB export), rock and foliage noise displacement.
Every exported mesh is held to 10,000 triangles after modifiers: bigger meshes are split by loose parts into
<Asset>A/B/..., a single part that is still too big is decimated. Prints per-mesh triangles, the deck checks and the
LUAU line for HubHeroKit.assemble; renders art/renders/wave2c_<key>_{front,side,45,...}.png."""
import sys, math, random, os, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "art", "lib"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from common import *
import bmesh
import geo
from mathutils import Vector, Matrix, noise
from blender_foliage_kit import tube, curve, limb, fork, canopy, blob, _dir  # the foliage kit's tree skeleton

V = Vector
TAU = math.pi * 2
RAD = math.radians
LM = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "tree"
LOOKS = set(("Stone Paving Cobble DarkStone WhiteStone Rune Crystal Marble Plaster Timber Roof RoofBlue RoofRed Thatch "
             "Brick Basalt Gold Iron ClothBlue Cloth Canvas Path Wood Bark BarkBirch Leaf LeafDark LeafGold Grass Rock "
             "Water Glow Glass Lava Paper").split())
ORGANIC = {"Bark", "BarkBirch", "Leaf", "LeafDark", "LeafGold", "Grass", "Rock", "Water"}  # no bevel
LEGACY = {"Ivory": "WhiteStone", "RoofSky": "RoofBlue", "Win": "Glass", "GoldLeaf": "LeafGold", "Obsidian": "Basalt",
          "Crimson": "Cloth", "Foam": "Water", "MossyRock": "Rock"}  # old suffixes of the legacy builders
TRI_CAP = 10000
# preview colours close to the Studio looks, so the renders judge the real palette
PALETTE.update({
    "Ivory": (236, 228, 208), "RoofSky": (92, 128, 176), "Win": (255, 214, 130), "GoldLeaf": (206, 150, 52),
    "Obsidian": (36, 26, 40), "Crimson": (190, 30, 60), "Foam": (240, 246, 250), "MossyRock": (112, 112, 98),
    "Stone": (196, 186, 168), "Paving": (172, 162, 146), "DarkStone": (84, 78, 84), "WhiteStone": (246, 242, 230),
    "Marble": (232, 228, 218), "Basalt": (58, 54, 54), "Rune": (110, 220, 255), "Crystal": (170, 200, 255),
    "Gold": (222, 176, 76), "Iron": (52, 50, 54), "Glow": (255, 206, 120), "Glass": (64, 56, 60), "Lava": (255, 100, 30),
    "Bark": (92, 66, 46), "LeafGold": (232, 184, 72), "Leaf": (104, 156, 66), "Wood": (150, 112, 76),
    "Timber": (86, 58, 40), "Thatch": (196, 166, 104), "Roof": (78, 84, 100), "RoofBlue": (70, 100, 150),
    "Cloth": (150, 40, 46), "ClothBlue": (40, 70, 130), "Rock": (128, 124, 116), "Grass": (110, 160, 70),
    "Water": (90, 170, 200), "Paper": (240, 232, 214), "Plaster": (226, 220, 210), "Ground": (88, 90, 78)})
DECKS = []  # (asset, clear width, max slope in degrees) for every walkable deck


# ---------------------------------------------------------------- deck, rock and path helpers
def arc(c, r, a0, a1, n, z=0.0):
    """n+1 points on a circle around c from angle a0 to a1 (radians, counter-clockwise when a1 > a0)."""
    return [V((c[0] + r * math.cos(a0 + (a1 - a0) * i / n), c[1] + r * math.sin(a0 + (a1 - a0) * i / n), z)) for i in range(n + 1)]


def _sw(a, suf, path, prof, closed=False):
    bm = a.bm(suf)
    geo._sweep(bm, [V(p) for p in path], prof, closed)
    geo._done(bm)
    a.commit(suf)


def kerb(a, suf, path, x0, x1, h, closed=False):
    """Kerb or parapet strip from x0 to x1 (right of travel), h above the path, 0.3 sunk into the deck."""
    _sw(a, suf, path, [(x0, -0.3), (x1, -0.3), (x1, h), (x0, h)], closed)


def slope(path):
    m = 0.0
    for p, q in zip(path, path[1:]):
        m = max(m, math.degrees(math.atan2(abs(q[2] - p[2]), math.hypot(q[0] - p[0], q[1] - p[1]))))
    return m


def deck(a, suf, path, w, t=2.5, kw=1.6, kh=2.2, ksuf=None, sides=(True, True), closed=False):
    """Walkable slab whose top follows the path; w = clear width between the kerbs; kerbs on the chosen sides.
    Registers the deck for the width/slope check."""
    hw = w / 2 + kw
    _sw(a, suf, path, [(-hw, -t), (hw, -t), (hw, 0), (-hw, 0)], closed)
    if sides[0]:
        kerb(a, ksuf or suf, path, -hw, -w / 2, kh, closed)
    if sides[1]:
        kerb(a, ksuf or suf, path, w / 2, hw, kh, closed)
    DECKS.append((a.name, w, slope(path)))


def rock(a, suf, c, r, scale=(1, 1, 1), sub=3, amp=0.32, seed=0, top=None, rz=0.0, bottom=None, floor=None):
    """Organic rock: icosphere with three octaves of noise along the radius; `top` flattens everything above that
    height (island tops), `floor` everything below it (rocks sitting on the ground; both local to c), `bottom` drags
    the underside into a point (floating island roots)."""
    bm = a.bm(suf)
    vs = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)["verts"]
    off = V((seed * 5.3, seed * 2.9, seed * 7.1))
    for v in vs:
        p = v.co.copy()
        d = 1 + amp * (noise.noise(p * 1.3 + off) + 0.5 * noise.noise(p * 2.9 + off * 1.3) + 0.25 * noise.noise(p * 6.1 + off * 0.7))
        q = p * d
        q = V((q.x * r * scale[0], q.y * r * scale[1], q.z * r * scale[2]))
        if bottom is not None and q.z < 0:
            q.z *= 1 + bottom * (1 - min(1, p.xy.length)) ** 2
        if top is not None and q.z > top:
            q.z = top + (q.z - top) * 0.06
        if floor is not None and q.z < floor:
            q.z = floor + (q.z - floor) * 0.06
        v.co = q
    a.commit(suf, c, rz)


def lathe_rot(a, suf, c, prof, segs, rot, closed=False):
    """geo lathe around Z, turned by the 3x3 matrix rot, then moved to c (rings that are not horizontal)."""
    bm = a.bm(suf)
    geo._lathe(bm, prof, segs, closed)
    geo._done(bm, 0, (0, 0, 0), rot)
    a.commit(suf, c)


def posts(a, suf, pts, z0, z1, r=1.4, segs=6):
    for p in pts:
        a.cyl(suf, (p[0], p[1], z0), r, r * 0.9, z1 - z0, segs)


# ---------------------------------------------------------------- polish, budget, checks, renders
def _bbox(o, evaluated=False):
    if evaluated:
        dg = bpy.context.evaluated_depsgraph_get()
        oe = o.evaluated_get(dg)
        me = oe.to_mesh()
        pts = [o.matrix_world @ v.co for v in me.vertices]
        oe.to_mesh_clear()
    else:
        pts = [o.matrix_world @ v.co for v in o.data.vertices]
    mn = V((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = V((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def _mods(o):
    """Smooth shading (flat facets on Rock); Bevel (sharp edges only, clamped) on architecture; Weighted Normals."""
    suf = o.name.rsplit("_", 1)[1]
    for p in o.data.polygons:
        p.use_smooth = suf != "Rock"
    if suf not in ORGANIC:
        if "bw" not in o:
            mn, mx = _bbox(o)
            o["bw"] = min(0.6, max(0.22, max(mx - mn) * 0.0025))
        b = o.modifiers.new("Bevel", 'BEVEL')
        b.limit_method, b.angle_limit = 'ANGLE', RAD(50)
        b.width, b.segments, b.use_clamp_overlap = o["bw"], 1, True
    wn = o.modifiers.new("WeightedNormal", 'WEIGHTED_NORMAL')
    wn.mode, wn.weight, wn.keep_sharp = 'FACE_AREA', 50, True


def etris(o):
    """Triangles after modifiers: what the GLB export writes."""
    dg = bpy.context.evaluated_depsgraph_get()
    oe = o.evaluated_get(dg)
    me = oe.to_mesh()
    t = sum(len(p.vertices) - 2 for p in me.polygons)
    oe.to_mesh_clear()
    return t


def _islands(bm):
    seen, out = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        st, isl = [f], []
        seen.add(f.index)
        while st:
            g = st.pop()
            isl.append(g.index)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        st.append(h)
        out.append(isl)
    return out


def _split(o, est, aim=8600):
    """Splits o by loose parts, grouped along its longest axis, into meshes of about `aim` evaluated tris."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.faces.ensure_lookup_table()
    bm.faces.index_update()
    isl = _islands(bm)
    if len(isl) < 2:
        bm.free()
        return None
    base = sum(len(f.verts) - 2 for f in bm.faces)
    k = est / max(base, 1)
    cen = [sum((bm.faces[i].calc_center_median() for i in g), V()) / len(g) for g in isl]
    lo = V((min(c.x for c in cen), min(c.y for c in cen), min(c.z for c in cen)))
    hi = V((max(c.x for c in cen), max(c.y for c in cen), max(c.z for c in cen)))
    ax = max(range(3), key=lambda i: hi[i] - lo[i])
    groups, cur, cw = [], [], 0.0
    for j in sorted(range(len(isl)), key=lambda j: cen[j][ax]):
        w = k * sum(len(bm.faces[i].verts) - 2 for i in isl[j])
        if cur and cw + w > aim:
            groups.append(cur)
            cur, cw = [], 0.0
        cur += isl[j]
        cw += w
    groups.append(cur)
    if len(groups) < 2:
        bm.free()
        return None
    asset, suf = o.name.rsplit("_", 1)
    out = []
    for gi, g in enumerate(groups):
        b2 = bm.copy()
        b2.faces.ensure_lookup_table()
        b2.faces.index_update()
        keep = set(g)
        bmesh.ops.delete(b2, geom=[f for f in b2.faces if f.index not in keep], context='FACES')
        name = f"{asset}{'ABCDEFGHJKLMNPQRSTUVWXYZ'[gi]}_{suf}"
        me = bpy.data.meshes.new(name)
        b2.to_mesh(me)
        b2.free()
        me.materials.append(o.data.materials[0])
        n = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(n)
        n.matrix_world = o.matrix_world
        if "bw" in o:
            n["bw"] = o["bw"]
        _mods(n)
        out.append(n)
    bm.free()
    print(f"SPLIT {o.name} ({est} tris) -> " + ", ".join(x.name for x in out))
    me = o.data
    bpy.data.objects.remove(o)
    bpy.data.meshes.remove(me)
    return out


def _decimate(o, cap):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    old, name = o.data, o.data.name
    o.data = me
    bpy.data.meshes.remove(old)
    me.name = name
    t = sum(len(p.vertices) - 2 for p in me.polygons)
    m = o.modifiers.new("Dec", 'DECIMATE')
    m.ratio = cap * 0.95 / t
    bpy.context.view_layer.update()
    me2 = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    o.data = me2
    bpy.data.meshes.remove(me)
    me2.name = name
    wn = o.modifiers.new("WeightedNormal", 'WEIGHTED_NORMAL')
    wn.mode, wn.weight, wn.keep_sharp = 'FACE_AREA', 50, True
    print(f"DECIMATE {o.name}: {t} -> {sum(len(p.vertices) - 2 for p in me2.polygons)}")


def finalize(objs):
    """Legacy suffix map, modifiers, then the 10k-per-mesh budget on evaluated triangles."""
    for o in objs:
        asset, suf = o.name.rsplit("_", 1)
        if suf in LEGACY:
            o.name = o.data.name = f"{asset}_{LEGACY[suf]}"
            o.data.materials[0] = material(LEGACY[suf])
        _mods(o)
    out, q = [], list(objs)
    while q:
        bpy.context.view_layer.update()
        o = q.pop(0)
        t = etris(o)
        if t <= TRI_CAP:
            out.append(o)
            continue
        parts = _split(o, t)
        if parts:
            q.extend(parts)
        else:
            _decimate(o, TRI_CAP)
            out.append(o)
    bpy.context.view_layer.update()
    return out


def gates(objs):
    """Name, triangle and deck checks; returns the number of failures."""
    fails = 0
    names = set()
    for o in sorted(objs, key=lambda o: o.name):
        t = etris(o)
        m = re.fullmatch(r"([A-Za-z0-9]+)_([A-Za-z]+)", o.name)
        bad = []
        if t > TRI_CAP:
            bad.append(f"tris>{TRI_CAP}")
        if not m or m.group(2) not in LOOKS:
            bad.append("name/look")
        if o.name in names:
            bad.append("duplicate")
        names.add(o.name)
        fails += bool(bad)
        print(f"TRIS {o.name} {t}" + (" FAIL " + ",".join(bad) if bad else ""))
    for name, w, s in DECKS:
        ok = w >= 16 and s <= 18.0
        fails += not ok
        print(f"DECK {name} clear_width={w:.1f} max_slope={s:.1f}deg {'PASS' if ok else 'FAIL'}")
    print(f"GATE10K {'PASS' if not fails else 'FAIL'}: {len(objs)} meshes, max {max(etris(o) for o in objs)} tris, "
          f"total {sum(etris(o) for o in objs)}, {fails} failures")
    return fails


def luau(lm, objs, ref_name):
    ref = next(o for o in objs if o.name == ref_name)
    mn, mx = _bbox(ref, evaluated=True)
    c = (mn + mx) / 2
    assets = sorted({o.name.rsplit("_", 1)[0] for o in objs})
    print(f'LUAU {lm} ref="{ref.name}" centre=Vector3.new({c.x:.3f}, {c.z:.3f}, {-c.y:.3f}) origins={{'
          + ", ".join(f"{n} = 0" for n in assets) + "}")
    print("DECK_ASSETS", sorted({n for n in assets if n.startswith("Deck")}))


def stage(z, size):
    w = bpy.data.worlds.new("Stage")
    w.color = (0.21, 0.21, 0.21)
    bpy.context.scene.world = w
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=size)
    me = bpy.data.meshes.new("Ground")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material("Ground"))
    g = bpy.data.objects.new("Ground", me)
    g.location.z = z
    bpy.context.scene.collection.objects.link(g)


def shots(lm, objs, extra=()):
    """Front (camera on -Y), side (+X) and 45-degree views framed on the bounds, plus extra close-ups."""
    pts = [b for o in objs for b in _bbox(o)]
    mn = V((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = V((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (mn + mx) / 2
    stage(mn.z - 0.5, max(mx - mn) * 3)
    print(f"BOUNDS {lm} min={tuple(round(x) for x in mn)} max={tuple(round(x) for x in mx)} size={tuple(round(x) for x in mx - mn)}")
    th, tv = math.tan(math.atan(18 / 35)), math.tan(math.atan(18 * 900 / 1400 / 35))
    for tag, az, el in (("front", 0, 6), ("side", 90, 6), ("45", 45, 24)):
        a = RAD(az)
        right, fwd = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
        corners = [V((x, y, 0)) for x in (mn.x, mx.x) for y in (mn.y, mx.y)]
        W = max(p.dot(right) for p in corners) - min(p.dot(right) for p in corners)
        D = max(p.dot(fwd) for p in corners) - min(p.dot(fwd) for p in corners)
        H = (mx.z - mn.z) * math.cos(RAD(el)) + D * math.sin(RAD(el))
        dist = max(W / 2 / th, H / 2 / tv) * 1.08 + D / 2
        render(f"wave2c_{lm}_{tag}.png", target=c, distance=dist, elev_deg=el, azim_deg=az, lens=35, size=(1400, 900))
    for tag, tgt, dist, el, az in extra:
        render(f"wave2c_{lm}_{tag}.png", target=tgt, distance=dist, elev_deg=el, azim_deg=az, lens=35, size=(1400, 900))


# ---------------------------------------------------------------- legacy helpers (castle, waterfall, glass)
def merlons(a, suf, p0, p1, z, step=7.0, w=3.6, h=3.2, t=3.2):
    d = V(p1) - V(p0)
    n = max(1, int(d.length // step))
    ang = math.atan2(d.y, d.x)
    for i in range(n):
        c = V(p0) + d * ((i + 0.5) / n)
        a.box(suf, (c.x, c.y, z + h / 2), (w, t, h), bevel=0, rz=ang)


def wall(a, p0, p1, h, t, z0=-2.0, gold=True):
    d = V(p1) - V(p0)
    c = (V(p0) + V(p1)) / 2
    ang = math.atan2(d.y, d.x)
    a.box("Ivory", (c.x, c.y, z0 + (h - z0) / 2), (d.length, t, h - z0), bevel=0, rz=ang)
    a.box("Gold", (c.x, c.y, h - 0.6), (d.length + 0.4, t + 1.4, 1.2), bevel=0, rz=ang)  # gold coping
    a.box("Ivory", (c.x, c.y, h + 0.9), (d.length, t + 1.8, 1.8), bevel=0, rz=ang)  # wall-walk lip
    merlons(a, "Ivory", p0, p1, h + 1.8, t=t + 1.8)
    # buttresses every 22 studs
    n = max(1, int(d.length // 22))
    nrm = V((-d.y, d.x, 0)).normalized()
    for i in range(n):
        p = V(p0) + d * ((i + 0.5) / n)
        a.box("Ivory", (p.x + nrm.x * (t / 2 + 1.2), p.y + nrm.y * (t / 2 + 1.2), (h - 6) / 2), (3.0, 2.6, h - 6), bevel=0, rz=ang)
        a.box("Ivory", (p.x - nrm.x * (t / 2 + 1.2), p.y - nrm.y * (t / 2 + 1.2), (h - 6) / 2), (3.0, 2.6, h - 6), bevel=0, rz=ang)


def cone_roof(a, c, r, z, rise, ring_suf="Gold", suf="RoofSky", segs=20, fin=9):
    a.cyl(suf, (c[0], c[1], z), r * 1.1, r * 0.04, rise, segs)  # eave flare
    a.cyl("Gold", (c[0], c[1], z - 0.2), r * 1.12, r * 1.12, 1.4, segs)  # gold trim at the eave
    a.cyl("Gold", (c[0], c[1], z + rise * 0.5), r * 0.62, r * 0.62, 0.9, segs)  # mid roof band
    a.cyl("Gold", (c[0], c[1], z + rise - 0.5), 1.1, 0.25, fin, 6)  # finial
    a.ico("Gold", (c[0], c[1], z + rise + fin * 0.7), 1.3, 1)


def tower(a, c, r, h, rise, seed=0, wins=3, taper=0.88):
    x, y = c
    a.cyl("Ivory", (x, y, -2), r * 1.28, r * 1.12, 9, 24)  # plinth
    a.cyl("Ivory", (x, y, 6), r * 1.1, r * taper, h - 6, 24)
    for zb in (h * 0.38, h * 0.74):
        rr = r * (1.1 - (1.1 - taper) * (zb - 6) / (h - 6)) + 0.45
        a.cyl("Gold", (x, y, zb), rr, rr, 1.6, 24)
    a.cyl("Ivory", (x, y, h - 4.5), r * taper, r * 1.3, 4.5, 24)  # corbel flare
    a.cyl("Ivory", (x, y, h), r * 1.3, r * 1.3, 2.2, 24)
    a.cyl("Gold", (x, y, h + 2.2), r * 1.34, r * 1.34, 1.1, 24)
    for k in range(10):  # merlons ring -> roofless ring of teeth under the roof for silhouette
        ang = TAU * k / 10
        a.box("Ivory", (x + math.cos(ang) * r * 1.22, y + math.sin(ang) * r * 1.22, h + 3.6), (2.6, 2.4, 3.0), bevel=0, rz=ang)
    cone_roof(a, c, r * 1.22, h + 5.2, rise)
    for zi, k in ((h * 0.22, wins), (h * 0.56, wins), (h * 0.86, wins)):
        for j in range(k):
            ang = TAU * (j + 0.5 * (zi > h * 0.5)) / k + seed
            rr = r * (1.1 - (1.1 - taper) * (zi - 6) / (h - 6))
            p = (x + math.cos(ang) * (rr + 0.2), y + math.sin(ang) * (rr + 0.2), zi)
            a.box("Win", p, (1.0, 2.0, 5.2), bevel=0, rz=ang)
            a.box("Gold", (p[0] + math.cos(ang) * 0.1, p[1] + math.sin(ang) * 0.1, zi + 3.2), (0.9, 3.0, 1.0), bevel=0, rz=ang)


def gable(a, suf, c, w, d, h, rz=0.0, ridge_x=True):
    """Triangular-prism roof, ridge along x (before rz); eave at c.z, ridge at c.z+h."""
    bm = a.bm(suf)
    hw, hd = w / 2, d / 2
    v = [bm.verts.new(p) for p in ((-hw, -hd, 0), (hw, -hd, 0), (hw, hd, 0), (-hw, hd, 0), (-hw, 0, h), (hw, 0, h))]
    for f in ((0, 1, 5, 4), (3, 4, 5, 2), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)):
        bm.faces.new([v[i] for i in f])
    a.commit(suf, c, rz)


def arch_ring(a, suf, c, span, rise, depth, th, rz=0.0, n=14, tip=True):
    """Arch of voussoir boxes in the XZ plane at c (c.z = springing line); each stone follows the curve tangent."""
    R = span / 2
    seg = math.pi * (R + rise) / 2 / n * 1.18
    for i in range(n):
        ang = math.pi * (i + 0.5) / n
        px, pz = -math.cos(ang) * R, math.sin(ang) * rise
        ty = -math.atan2(math.cos(ang) * rise, math.sin(ang) * R)
        a.box(suf, (c[0] + px * math.cos(rz), c[1] + px * math.sin(rz), c[2] + pz), (seg, depth, th), bevel=0, rz=rz, ry=ty)


def ico_spire(a, suf, c, r, h, segs=8, twist=0.0, rings=14, notch=0.0, seed=0):
    """Tapered faceted spire (lofted rings) with optional twist and notched edges."""
    bm = a.bm(suf)
    rng = random.Random(seed)
    rows = []
    for i in range(rings + 1):
        t = i / rings
        rr = r * (1 - t) ** 1.25 + 0.15
        row = []
        for k in range(segs):
            ang = TAU * k / segs + twist * t
            rk = rr * (1 + notch * (0.5 if k % 2 else -0.3) * (1 - t)) * (1 + 0.04 * rng.uniform(-1, 1))
            row.append(bm.verts.new((c[0] + math.cos(ang) * rk, c[1] + math.sin(ang) * rk, c[2] + h * t + (0.2 * rng.uniform(-1, 1)))))
        rows.append(row)
    for i in range(rings):
        for k in range(segs):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % segs], rows[i + 1][(k + 1) % segs], rows[i + 1][k]))
    top = bm.verts.new((c[0], c[1], c[2] + h + r * 0.4))
    for k in range(segs):
        bm.faces.new((rows[-1][k], rows[-1][(k + 1) % segs], top))
    bot = bm.verts.new((c[0], c[1], c[2] - 1))
    for k in range(segs):
        bm.faces.new((rows[0][(k + 1) % segs], rows[0][k], bot))
    a.commit(suf, (0, 0, 0))


def win_wall(a, c, w, h, rz, n=1, face=1.0):
    """Tall arched window set into a wall face: dark pane + gold frame, outward normal at angle rz-90deg."""
    nx, ny = -math.sin(rz), math.cos(rz)
    for i in range(n):
        off = (i - (n - 1) / 2) * (w + 3.2)
        px, py = c[0] + math.cos(rz) * off, c[1] + math.sin(rz) * off
        a.box("Win", (px + nx * face, py + ny * face, c[2] + h / 2), (w, 0.6, h), bevel=0, rz=rz)
        a.box("Gold", (px + nx * (face - 0.1), py + ny * (face - 0.1), c[2] + h + 0.9), (w + 1.6, 0.8, 1.2), bevel=0, rz=rz)
        a.box("Gold", (px + nx * (face - 0.1), py + ny * (face - 0.1), c[2] - 0.4), (w + 2.0, 1.2, 0.8), bevel=0, rz=rz)
        a.cyl("Win", (px + nx * face, py + ny * face, c[2] + h), w / 2, w / 2, 0.6, 8, rx=math.pi / 2, rz=rz)


# ---------------------------------------------------------------- castle
def castle():
    out = []
    HX, HY = 112, 96
    a = Asset("Walls", (0, 0, 0))
    corners = [(-HX, -HY), (HX, -HY), (HX, HY), (-HX, HY)]
    gate_w = 26
    wall(a, corners[0], corners[1], 36, 8)
    wall(a, corners[1], corners[2], 36, 8)
    wall(a, corners[3], (-gate_w, HY), 36, 8)
    wall(a, (gate_w, HY), corners[2], 36, 8)
    wall(a, corners[0], corners[3], 36, 8)
    # arrow slits along the outer walls
    for sx in range(-90, 100, 30):
        a.box("Win", (sx, -HY - 4.3, 22), (1.1, 0.5, 6), bevel=0)
    for sy in range(-70, 80, 30):
        a.box("Win", (-HX - 4.3, sy, 22), (0.5, 1.1, 6), bevel=0)
        a.box("Win", (HX + 4.3, sy, 22), (0.5, 1.1, 6), bevel=0)
    out += a.finish(shade_flat=True)

    a = Asset("Towers", (0, 0, 0))
    for i, (x, y) in enumerate(corners):
        tower(a, (x, y), 19, 84, 46, seed=i)
    for (x, y) in ((-HX, 0), (HX, 0), (0, -HY), (-HX / 2, HY), (HX / 2, HY)):
        tower(a, (x, y), 11, 60, 30, seed=x)
    out += a.finish(shade_flat=True)

    a = Asset("Gate", (0, 0, 0))
    for sx in (-1, 1):
        tower(a, (sx * 38, HY + 4), 15, 70, 38, seed=sx, wins=4)
    # gate block with pointed arch opening (26 wide, 26 high)
    a.box("Ivory", (-19.5, HY, 21), (13, 14, 46), bevel=0)
    a.box("Ivory", (19.5, HY, 21), (13, 14, 46), bevel=0)
    a.box("Ivory", (0, HY, 40.5), (26, 14, 11), bevel=0)
    a.box("Gold", (0, HY + 7.6, 46.5), (60, 1.6, 1.8), bevel=0)
    arch_ring(a, "Gold", (0, HY + 7.4, 26.5), 26, 13.5, 1.8, 2.2, n=15)
    merlons(a, "Ivory", (-32, HY), (32, HY), 46.2, step=6.6, h=3.4, t=14)
    a.box("Ivory", (0, HY, 44.8), (64, 15, 2.4), bevel=0)
    for gx in range(-11, 12, 4):  # raised portcullis bars
        a.box("Iron", (gx, HY + 6.2, 31), (0.9, 0.9, 12), bevel=0)
    a.box("Iron", (0, HY + 6.2, 27), (24, 0.9, 1.0), bevel=0)
    a.box("Iron", (0, HY + 6.2, 31), (24, 0.9, 1.0), bevel=0)
    win_wall(a, (-19.5, HY + 7, 30), 2.4, 7, 0, n=1)
    win_wall(a, (19.5, HY + 7, 30), 2.4, 7, 0, n=1)
    for sx in (-1, 1):  # banners
        a.box("Cloth", (sx * 38, HY + 19.6, 62), (6.0, 0.4, 20), bevel=0)
        a.box("Gold", (sx * 38, HY + 19.5, 72.5), (7.0, 0.6, 1.0), bevel=0)
    out += a.finish(shade_flat=True)

    a = Asset("Keep", (0, 0, 0))
    ky = -22
    a.box("Ivory", (0, ky, -2 + 8), (74, 62, 16), bevel=0)  # podium
    a.box("Ivory", (0, ky, 56), (62, 50, 100), bevel=0)  # main body
    a.box("Gold", (0, ky, 38), (64.4, 52.4, 2.0), bevel=0)
    a.box("Gold", (0, ky, 104), (65, 53, 2.4), bevel=0)
    merlons(a, "Ivory", (-31, ky - 25), (31, ky - 25), 106.4, h=3.6, t=3)
    merlons(a, "Ivory", (-31, ky + 25), (31, ky + 25), 106.4, h=3.6, t=3)
    merlons(a, "Ivory", (-31, ky - 25), (-31, ky + 25), 106.4, h=3.6, t=3)
    merlons(a, "Ivory", (31, ky - 25), (31, ky + 25), 106.4, h=3.6, t=3)
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        tower(a, (sx * 31, ky + sy * 25), 9.5, 120, 36, seed=sx + sy, wins=2)
    # central lantern tower and great spire
    a.cyl("Ivory", (0, ky, 104), 17, 14, 52, 20)
    a.cyl("Gold", (0, ky, 128), 15.8, 15.8, 1.8, 20)
    for k in range(8):
        ang = TAU * k / 8
        a.box("Win", (math.cos(ang) * 14.8, ky + math.sin(ang) * 14.8, 138), (0.8, 2.6, 12), bevel=0, rz=ang)
    a.cyl("Ivory", (0, ky, 156), 14, 18.5, 5, 20)
    cone_roof(a, (0, ky), 17.5, 161, 70, fin=16)
    # front stair and buttresses on the gate-facing face (+Y)
    for i in range(6):
        a.box("Ivory", (0, ky + 25 + 12 - i * 2.2, 3 + i * 1.8 - 2), (28, 6 + (5 - i) * 2.4, 3.6), bevel=0)
    for bx in (-22, -8, 8, 22):
        a.box("Ivory", (bx, ky + 27, 20), (3.4, 4.4, 40), bevel=0, rx=0.0)
    for zi in (20, 62, 86):
        win_wall(a, (0, ky + 25, zi), 3.4, 11, 0, n=5)
        win_wall(a, (0, ky - 25, zi), 3.4, 11, math.pi, n=5, face=1.0)
    for zi in (62, 86):
        win_wall(a, (31, ky, zi), 3.4, 11, math.pi / 2, n=4)
        win_wall(a, (-31, ky, zi), 3.4, 11, -math.pi / 2, n=4)
    out += a.finish(shade_flat=True)

    a = Asset("Halls", (0, 0, 0))
    for (cx, cy, w, d, rz) in ((-82, -4, 52, 22, 0), (80, -8, 46, 22, 0), (-70, 62, 40, 18, 0)):
        a.box("Ivory", (cx, cy, 11), (w, d, 24), bevel=0)
        gable(a, "RoofSky", (cx, cy, 22), w + 3, d + 3, 16, 0)
        gable(a, "Gold", (cx, cy, 21.2), w + 3.6, d + 3.6, 1.2, 0)
        for wx in range(-int(w / 2) + 6, int(w / 2) - 4, 11):
            win_wall(a, (cx + wx, cy + d / 2, 6), 2.2, 9, 0, n=1)
    out += a.finish(shade_flat=True)
    return out


# ---------------------------------------------------------------- waterfall
def waterfall():
    out = []
    a = Asset("Sheet", (0, 0, 0))
    bm = a.bm("Water")
    H, NC, NR = 100.0, 14, 30
    rng = random.Random(4)
    grid = []
    for r in range(NR + 1):
        t = r / NR
        z = H * (1 - t)
        width = 64 + 26 * t + 3 * math.sin(t * 5)
        y = -(10 * t ** 3 + 6 * t ** 8)  # sheet leaves the lip and curls outward at the base
        row = []
        for c in range(NC + 1):
            u = c / NC - 0.5
            ripple = 0.8 * noise.noise(V((u * 7, t * 9, 1.3)))
            row.append(bm.verts.new((u * width, y + ripple * (0.4 + t), z)))
        grid.append(row)
    for r in range(NR):
        for c in range(NC):
            f = (grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c])
            bm.faces.new(f)
            bm.faces.new([bm.verts.new(v.co) for v in f[::-1]])
    a.commit("Water", (0, 0, 0))
    a.ico("Foam", (0, -13, 3), 26, 2, (1.6, 1.0, 0.45), 0.25, 1)
    a.ico("Foam", (-24, -9, 4), 12, 2, (1.2, 1, 0.5), 0.3, 2)
    a.ico("Foam", (26, -9, 4), 13, 2, (1.2, 1, 0.5), 0.3, 3)
    out += a.finish(shade_flat=False)
    a = Asset("Pool", (0, 0, 0))
    for k, (x, y, h, r) in enumerate(((-28, -34, 22, 4.2), (14, -48, 30, 4.8), (36, -30, 16, 3.8), (-6, -62, 26, 4.4), (-44, -58, 12, 3.6))):
        a.cyl("Stone", (x, y, -h * 0.5), r, r * 0.9, h, 10)  # half-submerged column
        a.cyl("Stone", (x, y, h * 0.5 - 0.5), r * 1.18, r * 1.18, 1.6, 10)
        a.cyl("Gold", (x, y, h * 0.5 + 1.0), r * 1.05, r * 1.05, 0.8, 10)
        a.box("Stone", (x + r * 1.5, y + 1, -h * 0.1), (r * 1.6, r * 1.6, 2.4), bevel=0, rz=0.6 + k)  # fallen drum
    for k in range(10):
        ang = k * 0.63
        a.ico("MossyRock", (math.cos(ang) * 18 + 2, -6 - 4 * (k % 3), 1), 6 + (k % 4), 1, (1.3, 1, 0.8), 0.3, k)
    out += a.finish(shade_flat=True)
    return out



def glass():
    out = []
    a = Asset("Glass", (0, 0, 0))
    # ruined gothic window wall: two buttressed piers, broken pointed arch, crimson panes, black tracery
    a.box("Obsidian", (-26, 0, 30), (9, 8, 64), bevel=0)
    a.box("Obsidian", (26, 0, 22), (9, 8, 48), bevel=0, rx=0.0)
    for sx, h in ((-31, 46), (31, 34)):
        a.box("Obsidian", (sx, 0, h / 2), (5, 14, h), bevel=0)
    arch_ring(a, "Obsidian", (0, 0, 40), 52, 26, 5, 4.4, n=14)
    a.box("Obsidian", (0, 0, -1), (62, 9, 3), bevel=0)
    for gx in range(-20, 24, 8):  # panes between mullions
        for gz, ph in ((8, 12), (22, 12), (36, 8)):
            if abs(gx) > 12 and gz > 30:
                continue
            a.box("Crimson", (gx, 0, gz + ph / 2), (6.6, 0.6, ph - 1.0), bevel=0)
        a.box("Obsidian", (gx + 4, 0, 24), (0.9, 1.4, 44), bevel=0)
    for gz in (7, 21, 34):
        a.box("Obsidian", (0, 0, gz), (52, 1.4, 0.9), bevel=0)
    for k in range(6):
        a.cyl("Obsidian", (-30 + k * 12, 3, 62 - (k % 3) * 4), 1.2, 0.2, 14 + k * 3, 5)
    a.ico("Obsidian", (-8, 12, 1), 6, 1, (1.3, 1, 0.6), 0.3, 2)
    a.ico("Obsidian", (14, -10, 1), 5, 1, (1.3, 1, 0.6), 0.3, 3)
    out += a.finish(shade_flat=True)
    return out


# ---------------------------------------------------------------- Sylvana Golden World Tree
def worldtree():
    """Sylvana Golden World Tree, ~1,250 tall. A lobed, twisted trunk (r ~92) forks at 700 into nine climbing limbs
    and a leader under a golden crown. Six tall arch roots leave the trunk at ~160 and dive into the ground past
    r 400: you walk under them (80+ clear). Six low buttress roots alternate with them and carry the root village: a
    20-wide boardwalk ring at z 40 (six arcs, each a Deck), two radial ramps (front and back, 14 deg) down to the
    ground, and four hut platforms tucked under the arch roots, each with a round thatched hut and lanterns."""
    out = []
    rng = random.Random(9)
    R, FORK, n = 92.0, 700.0, 40
    a = Asset("WtTrunk")
    pts = curve(V((0, 0, -10)), V((12, -8, FORK)), n, V((16, 10, 0)), 6.0, 9)
    rad = [R * (1.25 - 0.62 * (i / n) ** 0.6) for i in range(n + 1)]
    tube(a.bm("Bark"), pts, rad, segs=56, lobes=7, lobe_amp=0.45, lobe_len=7, relief=0.1, seed=9, twist=0.12)
    out += a.finish(shade_flat=False)

    RING, RZ, W = 178.0, 40.0, 20.0  # boardwalk centre radius, top height, clear width
    arches = [RAD(-90 + 60 * k) for k in range(6)]
    for k, ang in enumerate(arches + [x + RAD(30) for x in arches]):
        o, s = V((math.cos(ang), math.sin(ang), 0)), V((-math.sin(ang), math.cos(ang), 0))
        w = rng.uniform(-0.12, 0.12) * R
        if k < 6:  # tall arch root: leaves high, walk-under clear height 80+, dives in past r 400
            rz = ((0.9, 160), (1.6, 168), (2.4, 152), (3.2, 118), (3.85, 74), (4.3, 26), (4.55, -10))
            rr = (0.62, 0.48, 0.38, 0.32, 0.28, 0.25, 0.18)
        else:  # low buttress root under the boardwalk
            rz = ((0.9, 52), (1.35, 32), (1.75, 16), (2.3, 4), (2.85, -9))
            rr = (0.3, 0.24, 0.19, 0.12, 0.06)
        path = [o * R * r + s * w * math.sin(i * 0.9) + V((0, 0, z)) for i, (r, z) in enumerate(rz)]
        a = Asset(f"WtRoot{k + 1}")
        tube(a.bm("Bark"), curve_through(path, 3), [R * x for x in interp(rr, 3)], segs=18, relief=0.14, seed=k + 3, twist=0.08)
        out += a.finish(shade_flat=False)

    # boardwalk ring: six arcs, each with a gap in the outer kerb at its centre (ramp or hut platform)
    gap = RAD(4.4)
    for k, ang in enumerate(arches):
        a0, a1 = ang - RAD(30), ang + RAD(30)
        a = Asset(f"DeckWtRing{k + 1}")
        deck(a, "Wood", arc((0, 0), RING, a0, a1, 12, RZ), W, ksuf="Timber", sides=(False, False))
        kerb(a, "Timber", arc((0, 0), RING, a0, a1, 12, RZ), -W / 2 - 1.6, -W / 2, 2.2)
        for b0, b1 in ((a0, ang - gap), (ang + gap, a1)):
            kerb(a, "Timber", arc((0, 0), RING, b0, b1, 6, RZ), W / 2, W / 2 + 1.6, 2.2)
        out += a.finish()
    # stilts under the boardwalk and lamps on its outer kerb
    a = Asset("WtStilts")
    ring_pts = [(r * math.cos(RAD(t)), r * math.sin(RAD(t))) for t in range(0, 360, 15) for r in (RING - 9, RING + 9)]
    posts(a, "Timber", ring_pts, -6, RZ - 2.5, r=1.5)
    for t in range(0, 360, 15):  # cross braces
        c = V((RING * math.cos(RAD(t)), RING * math.sin(RAD(t)), RZ - 9))
        a.box("Timber", c, (1.0, 19, 1.2), bevel=0, rz=RAD(t) + math.pi / 2)
    out += a.finish()

    a = Asset("WtLamps")
    for t in range(15, 360, 30):
        c = V((math.cos(RAD(t)), math.sin(RAD(t)), 0)) * (RING + W / 2 + 0.8)
        a.cyl("Iron", (c.x, c.y, RZ), 0.45, 0.4, 9, 6)
        a.box("Iron", (c.x, c.y, RZ + 9.4), (2.2, 2.2, 0.6), bevel=0, rz=RAD(t))
        a.ico("Glow", (c.x, c.y, RZ + 10.9), 1.1, 1)
    out += a.finish()

    # ramps: radial, front (-Y) and back (+Y), under the arch roots, 40 down over 165
    for k, ang in ((1, RAD(-90)), (2, RAD(90))):
        d = V((math.cos(ang), math.sin(ang), 0))
        p0 = d * (RING + W / 2 + 1.0) + V((0, 0, RZ - 0.05))
        p1 = d * (RING + W / 2 + 1.0 + 165) + V((0, 0, 0))
        a = Asset(f"DeckWtRamp{k}")
        deck(a, "Wood", [p0, p0 + d * 4 - V((0, 0, 40 * 4 / 165)), p1], 18, ksuf="Timber")
        out += a.finish()
        a = Asset(f"WtRampStilts{k}")
        sd = V((-d.y, d.x, 0))
        for i in range(1, 6):
            q = p0.lerp(p1, i / 6)
            posts(a, "Timber", [q + sd * 9, q - sd * 9], -6, q.z - 2.5, r=1.4)
        out += a.finish()

    # hut platforms under the four side arch roots
    for k, ang in ((1, arches[1]), (2, arches[2]), (3, arches[4]), (4, arches[5])):
        d = V((math.cos(ang), math.sin(ang), 0))
        pc = d * (RING + W / 2 + 1.6 + 22)
        a = Asset(f"DeckWtHut{k}")
        a.cyl("Wood", (pc.x, pc.y, RZ - 2.55), 24, 24, 2.5, 28)
        back = ang + math.pi
        kerb(a, "Timber", arc(pc, 24 - 0.8, back + RAD(34), back + TAU - RAD(34), 20, RZ - 0.05), -0.8, 0.8, 2.2)
        DECKS.append((a.name, 48.0, 0.0))
        out += a.finish()
        a = Asset(f"WtHut{k}")
        hc = pc + d * 7
        a.cyl("Wood", (hc.x, hc.y, RZ - 0.1), 9.5, 9.0, 13, 14)
        a.cyl("Timber", (hc.x, hc.y, RZ + 12.4), 10.2, 10.2, 1.2, 14)
        geo.cone_roof(a, "Thatch", (hc.x, hc.y, RZ + 13), 10.5, 11, segs=14, overhang=2.2, thickness=1.0, rows=3, row_step=0.5)
        a.cyl("Timber", (hc.x, hc.y, RZ + 22), 0.6, 0.2, 7, 6)
        dp = hc - d * 9.2
        a.box("Timber", (dp.x, dp.y, RZ + 3.6), (5.0, 1.2, 7.4), bevel=0, rz=ang + math.pi / 2)
        a.box("Glow", (dp.x, dp.y, RZ + 3.6), (3.6, 1.4, 6.0), bevel=0, rz=ang + math.pi / 2)
        for sgn in (-1, 1):  # round windows either side
            wa = ang + math.pi + sgn * 0.9
            wp = hc + V((math.cos(wa), math.sin(wa), 0)) * 9.1
            a.cyl("Glow", (wp.x, wp.y, RZ + 7), 1.4, 1.4, 1.0, 8, rx=math.pi / 2, rz=wa + math.pi / 2)
        for sgn in (-1, 1):  # posts with lanterns at the platform mouth
            lp = pc - d * 20 + V((-d.y, d.x, 0)) * sgn * 13
            a.cyl("Timber", (lp.x, lp.y, RZ), 0.6, 0.5, 8, 6)
            a.ico("Glow", (lp.x, lp.y, RZ + 8.8), 1.2, 1)
        posts(a, "Timber", [pc + V((math.cos(RAD(t)), math.sin(RAD(t)), 0)) * 17 for t in range(0, 360, 60)], -6, RZ - 2.6, r=1.6)
        out += a.finish()

    # limbs and the golden crown
    a = Asset("WtLimbs")
    bl = a.bm("Bark")
    tips = []
    spec = [(2, 3, 0.55, 0.6, 0.05, 4, 10), (2, 3, 0.5, 0.65, 0.07, 3, 7), (2, 2, 0.5, 0.7, 0.1, 3, 5)]
    az0 = rng.uniform(0, TAU)
    for k in range(9):
        i = n - 2 * (k % 4)
        lp, ld, lr = limb(bl, pts[i], _dir(az0 + TAU * k / 9 + rng.uniform(-0.2, 0.2), rng.uniform(0.42, 0.8)),
                          440 * rng.uniform(0.85, 1.1), rad[i] * 0.55, 7, 14, rng, lift=0.04, wob=0.16, taper=0.4,
                          seed=9 + k, twist=0.3)
        tips.append((lp[-1], ld[-1], -1))
        fork(bl, lp, ld, lr, spec, rng, tips, 9 + 31 * k)
    lp, ld, lr = limb(bl, pts[-1], V((0.05, 0, 1)), 320, rad[-1] * 0.6, 6, 12, rng, wob=0.12, seed=99)
    fork(bl, lp, ld, lr, spec, rng, tips, 77)
    out += a.finish(shade_flat=False)

    a = Asset("WtCrown")
    canopy(a.bm("LeafGold"), tips, rng, 56, (1, 2), squash=(0.6, 0.8), seed=40, per=3)
    out += a.finish(shade_flat=False)

    a = Asset("WtLanterns")
    for i, (p, d, lvl) in enumerate(tips[::6]):
        q = p - V((0, 0, rng.uniform(40, 70)))
        a.cyl("Iron", (q.x, q.y, q.z + 3), 0.3, 0.3, p.z - q.z - 3, 4)
        a.ico("Glow", q, 3.2, 1)
    out += a.finish(shade_flat=False)
    return out, "WtTrunk_Bark", [("village", (0, -150, 40), 520, 22, 30), ("arch", (0, -300, 50), 300, 6, 90)]


def curve_through(path, k):
    """Catmull-Rom through the points, k samples per span (smooth root arcs)."""
    P = [path[0]] + list(path) + [path[-1]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for j in range(k):
            t = j / k
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(path[-1])
    return out


def interp(vals, k):
    out = []
    for a_, b_ in zip(vals, vals[1:]):
        out += [a_ + (b_ - a_) * j / k for j in range(k)]
    return out + [vals[-1]]


# ---------------------------------------------------------------- shared architecture pieces (new builders)
def oct_path(ap, z, gap=0.0, front=-math.pi / 2):
    """Counter-clockwise octagon (flat face toward `front`) at apothem ap; with gap > 0 it starts and ends at the two
    edges of an opening of half-width gap centred on the front face."""
    rc = ap / math.cos(RAD(22.5))
    vs = [V((rc * math.cos(front + RAD(22.5 + 45 * k)), rc * math.sin(front + RAD(22.5 + 45 * k)), z)) for k in range(8)]
    if gap <= 0:
        return vs
    f, t = V((math.cos(front), math.sin(front), 0)), V((-math.sin(front), math.cos(front), 0))
    return [f * ap + t * gap + V((0, 0, z))] + vs + [f * ap - t * gap + V((0, 0, z))]


def win(a, c, phi, w, h, face=0.8, frame="Gold", pane="Glass"):
    """Round-headed window on a wall whose outward normal points at angle phi; c is the sill centre on the wall face."""
    n, rz = V((math.cos(phi), math.sin(phi), 0)), phi - math.pi / 2
    p = V(c) + n * face
    a.box(pane, (p.x, p.y, c[2] + h / 2), (w, 0.8, h), bevel=0, rz=rz)
    a.cyl(pane, (p.x, p.y, c[2] + h), w / 2, w / 2, 0.8, 10, rx=math.pi / 2, rz=rz)
    q = V(c) + n * (face + 0.3)
    a.box(frame, (q.x, q.y, c[2] - 0.5), (w + 2.0, 1.2, 1.0), bevel=0, rz=rz)
    for s in (-1, 1):
        r = q + V((-n.y, n.x, 0)) * s * (w / 2 + 0.5)
        a.box(frame, (r.x, r.y, c[2] + h / 2), (1.0, 1.2, h), bevel=0, rz=rz)


def dome(a, suf, c, r, rise, segs=40, top=0.18):
    """Hemispherical dome (squashed to `rise`) on c; open ring at the top of radius r*top is capped. Returns the
    profile so ribs can follow it."""
    prof = []
    for i in range(9):
        th = math.acos(top) * i / 8 if top > 0 else math.pi / 2 * i / 8
        prof.append((r * math.cos(th), rise * math.sin(th)))
    geo.lathe(a, suf, c, prof, segs)
    return prof


def ribs(a, suf, c, prof, n, w=1.6, t=1.2, out=0.5, phase=0.0):
    for k in range(n):
        phi = phase + TAU * k / n
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            dr, dz = r1 - r0, z1 - z0
            L = math.hypot(dr, dz)
            nr, nz = dz / L, -dr / L  # outward normal of the profile segment
            mr, mz = (r0 + r1) / 2 + nr * out, (z0 + z1) / 2 + nz * out
            a.box(suf, (c[0] + mr * math.cos(phi), c[1] + mr * math.sin(phi), c[2] + mz), (L + 0.6, w, t), bevel=0,
                  ry=math.atan2(-dz, dr), rz=phi)


def angel(a, c, rz, s=1.0):
    """Original guardian statue: robed lathe body, swept three-blade wings, gold halo, sword planted at its feet.
    Faces local -Y, turned by rz; c = foot of the pedestal."""
    cs, sn = math.cos(rz), math.sin(rz)

    def at(x, y, z):
        return (c[0] + x * cs - y * sn, c[1] + x * sn + y * cs, c[2] + z)

    a.box("Marble", at(0, 0, 2.2), (7.5 * s, 7.5 * s, 4.4), bevel=0, rz=rz)
    a.box("Gold", at(0, 0, 4.6), (8.2 * s, 8.2 * s, 0.6), bevel=0, rz=rz)
    z0 = 4.9
    geo.lathe(a, "Marble", at(0, 0, z0), [(3.3 * s, 0), (3.1 * s, 2.5 * s), (2.4 * s, 7 * s), (1.8 * s, 10.5 * s),
                                          (2.3 * s, 12.4 * s), (1.5 * s, 13.9 * s), (0.8 * s, 14.5 * s)], 12, rz=rz)
    a.ico("Marble", at(0, -0.2 * s, z0 + 15.9 * s), 1.5 * s, 2)
    lathe_rot(a, "Gold", at(0, 1.1 * s, z0 + 16.3 * s), [(2.1 * s, -0.2 * s), (2.6 * s, -0.2 * s), (2.6 * s, 0.2 * s), (2.1 * s, 0.2 * s)],
              16, Matrix.Rotation(rz, 3, 'Z') @ Matrix.Rotation(math.pi / 2, 3, 'X'), closed=True)
    for sg in (-1, 1):
        root = V((sg * 1.5 * s, 1.3 * s, z0 + 12.2 * s))
        for L, el, sw in ((11.5, 62, 28), (9.5, 40, 22), (7.0, 18, 16)):
            L *= s
            d = V((sg * math.cos(RAD(sw)) * math.cos(RAD(el)), math.sin(RAD(sw)) * math.cos(RAD(el)), math.sin(RAD(el))))
            m = root + d * (L / 2)
            a.box("Marble", at(m.x, m.y, m.z), (L, 0.6 * s, 2.6 * s), bevel=0, ry=-RAD(el), rz=rz + math.atan2(d.y, d.x))
    a.box("Gold", at(0, -3.6 * s, z0 + 4.6 * s), (1.2 * s, 0.4 * s, 9.2 * s), bevel=0, rz=rz)  # blade, point down
    a.box("Gold", at(0, -3.6 * s, z0 + 9.4 * s), (4.4 * s, 0.8 * s, 0.8 * s), bevel=0, rz=rz)  # guard
    a.box("Gold", at(0, -3.6 * s, z0 + 10.6 * s), (0.6 * s, 0.6 * s, 2.0 * s), bevel=0, rz=rz)  # grip
    a.ico("Gold", at(0, -3.6 * s, z0 + 11.9 * s), 0.7 * s, 1)


def arcade(a, suf, c, span, rise, depth, ztop, th=3.0, rz=0.0, segs=14):
    """One bay of an arcade: arch ring (span along local Y, turned by rz; c = centre of the springing line) plus the
    solid spandrel from its extrados up to ztop, so the deck above never floats on bare arch rings."""
    geo.arch(a, suf, c, span, rise, depth, th, rz=rz + math.pi / 2, segs=segs)
    hs = span / 2
    R = (rise * rise + hs * hs) / (2 * rise)
    cz, zt = rise - R, ztop - c[2]
    rings = []
    for i in range(segs + 1):
        y = -hs + span * i / segs
        ze = min(cz + math.sqrt(max(0.0, (R + th) ** 2 - y * y)), zt - 0.4)
        rings.append([V((-depth / 2, y, ze)), V((depth / 2, y, ze)), V((depth / 2, y, zt)), V((-depth / 2, y, zt))])
    bm = a.bm(suf)
    geo._loft(bm, rings)
    geo._done(bm, 0, c, Matrix.Rotation(rz, 3, 'Z'))
    a.commit(suf)


# ---------------------------------------------------------------- Solarian Sanctum
def solarian():
    """Solarian Sanctum: white marble temple on a three-step octagonal plinth (top z 24). A colonnaded rotunda with a
    gold-ribbed dome and lantern, a pedimented portico facing -Y, four gold-domed corner towers and braziers. Above the
    dome float three nested gold astrolabe rings and a sun orb, each its own mesh centred on one point so the game can
    spin them without collisions (disjoint radius shells). A 24-wide arcaded viaduct runs 246 out along -Y lined with
    angel statues on corbels, ends at a sun gate and ramps down to the ground (15 deg)."""
    out = []
    PZ, AP, RC = 24.0, 104.0, V((0, 10, 0))
    oc = 1 / math.cos(RAD(22.5))
    AST = V((0, 10, 198))

    a = Asset("DeckSolPlinth")
    for i, (ap, z0, z1) in enumerate(((AP + 16, -2, 8), (AP + 8, 8, 16), (AP, 16, PZ))):
        a.cyl("Marble", (0, 0, z0), ap * oc, ap * oc, z1 - z0, 8, rz=RAD(22.5))
        a.cyl("Gold", (0, 0, z1 - 1.4), ap * oc + 0.5, ap * oc + 0.5, 0.9, 8, rz=RAD(22.5))
    bal = oct_path(AP, PZ, gap=13.6)
    kerb(a, "Marble", bal, -2.6, -0.4, 3.4)
    _sw(a, "Gold", bal, [(-2.9, 3.4), (-0.1, 3.4), (-0.1, 4.0), (-2.9, 4.0)])
    for p in bal:  # newel posts at the corners and at the gap
        a.box("Marble", (p.x * (1 - 1.5 / p.xy.length), p.y * (1 - 1.5 / p.xy.length), PZ + 2.6), (3.6, 3.6, 5.2), bevel=0,
              rz=math.atan2(p.y, p.x))
    DECKS.append((a.name, 2 * AP, 0.0))
    out += a.finish()

    # rotunda: podium, drum with windows, entablature, dome with gold ribs, lantern; portico and doors
    a = Asset("SolRotunda")
    a.cyl("Marble", (RC.x, RC.y, PZ), 61, 61, 3, 40)
    a.cyl("Gold", (RC.x, RC.y, PZ + 2.4), 61.4, 61.4, 0.7, 40)
    a.cyl("Marble", (RC.x, RC.y, PZ + 3), 42, 42, 61, 40)
    a.cyl("Marble", (RC.x, RC.y, PZ + 45), 58, 58, 6, 40)  # entablature on the colonnade
    a.cyl("Gold", (RC.x, RC.y, PZ + 47.2), 58.5, 58.5, 1.8, 40)
    a.cyl("Marble", (RC.x, RC.y, PZ + 51), 60, 59, 1.6, 40)  # cornice
    a.cyl("Gold", (RC.x, RC.y, PZ + 62.4), 42.8, 42.8, 1.6, 40)
    for k in range(12):
        phi = TAU * (k + 0.5) / 12
        win(a, (RC.x + 42 * math.cos(phi), RC.y + 42 * math.sin(phi), PZ + 53.5), phi, 3.4, 6.5)
    dz = PZ + 64
    prof = dome(a, "Marble", (RC.x, RC.y, dz), 44, 40)
    ribs(a, "Gold", (RC.x, RC.y, dz), prof, 12)
    lz = dz + prof[-1][1]
    a.cyl("Marble", (RC.x, RC.y, lz - 1), 8.5, 8, 11, 16)
    for k in range(8):
        phi = TAU * k / 8
        win(a, (RC.x + 8 * math.cos(phi), RC.y + 8 * math.sin(phi), lz + 1.5), phi, 1.6, 5, face=0.2)
    geo.lathe(a, "Gold", (RC.x, RC.y, lz + 10), [(9.2, 0), (8.6, 2.5), (6.4, 4.8), (3.5, 6.3), (0.01, 7)], 16)
    a.cyl("Gold", (RC.x, RC.y, lz + 16), 0.9, 0.15, 12, 8)
    a.ico("Gold", (RC.x, RC.y, lz + 21), 1.6, 2)
    # portico: floor, entablature, pediment with a gold sun, gable roof, steps, gold doors in the drum
    py0, py1 = -66.0, -44.0
    a.box("Marble", (0, (py0 + py1) / 2, PZ + 1.5), (66, py1 - py0, 3), bevel=0)
    a.box("Marble", (0, py0 - 2.5, PZ + 0.75), (44, 5, 1.5), bevel=0)
    a.box("Marble", (0, (py0 + py1) / 2 - 0.5, PZ + 48), (64, py1 - py0 + 1, 6), bevel=0)
    a.box("Gold", (0, py0 - 0.2, PZ + 48.6), (64.4, 1.0, 1.8), bevel=0)
    geo.prism(a, "Marble", (0, py0 + 1, PZ + 51), [(-32, 0), (32, 0), (0, 14)], 2.0)
    geo.gable_roof(a, "Marble", (0, (py0 + py1) / 2, PZ + 51), py1 - py0, 64, 14, overhang=1.4, thickness=1.0, rz=math.pi / 2)
    a.cyl("Gold", (0, py0 - 0.2, PZ + 57.5), 4.2, 4.2, 0.8, 16, rx=math.pi / 2)
    for k in range(12):
        phi = TAU * k / 12
        a.box("Gold", (2 * math.cos(phi) * 3.2, py0 - 0.4, PZ + 57.5 + 2 * math.sin(phi) * 3.2), (3.4, 0.4, 0.6), bevel=0,
              ry=-phi)
    dy = RC.y - 42
    a.box("Gold", (0, dy - 0.4, PZ + 3 + 13), (14, 1.2, 26), bevel=0)
    a.cyl("Gold", (0, dy - 0.4, PZ + 3 + 26), 7, 7, 1.2, 16, rx=math.pi / 2)
    a.box("Glow", (0, dy - 1.1, PZ + 3 + 13), (1.0, 0.4, 24), bevel=0)
    out += a.finish()

    a = Asset("SolColonnade")
    for k in range(18):
        phi = TAU * (k + 0.5) / 18
        geo.column(a, "Marble", (RC.x + 54 * math.cos(phi), RC.y + 54 * math.sin(phi), PZ + 3), 42, 2.5, 10, fluted=True)
    for x in (-27, -16.2, -5.4, 5.4, 16.2, 27):
        geo.column(a, "Marble", (x, py0 + 3.5, PZ + 3), 42, 2.5, 10, fluted=True)
    out += a.finish()

    a = Asset("SolTowers")
    for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        x, y = sx * 60.8, sy * 60.8
        a.cyl("Marble", (x, y, PZ), 12, 11, 6, 16)
        a.cyl("Marble", (x, y, PZ + 6), 10, 9, 54, 16)
        for zb in (PZ + 24, PZ + 44):
            a.cyl("Gold", (x, y, zb), 10.1, 10.0, 1.2, 16)
        a.cyl("Marble", (x, y, PZ + 58), 9, 12, 4, 16)  # corbel
        a.cyl("Marble", (x, y, PZ + 62), 12, 12, 2, 16)
        for k in range(8):  # open belvedere: piers under the dome
            phi = TAU * k / 8
            a.box("Marble", (x + 9.5 * math.cos(phi), y + 9.5 * math.sin(phi), PZ + 69), (2.4, 2.4, 10), bevel=0, rz=phi)
        a.cyl("Glow", (x, y, PZ + 64), 3, 3, 8, 10)
        a.cyl("Marble", (x, y, PZ + 74), 11.5, 11.5, 2, 16)
        geo.lathe(a, "Gold", (x, y, PZ + 76), [(10.5, 0), (10, 3.5), (8, 7), (4.6, 9.4), (0.01, 10.4)], 16)
        a.cyl("Gold", (x, y, PZ + 85.5), 0.7, 0.1, 9, 6)
        for k in range(4):
            phi = math.atan2(-y, -x) + TAU * k / 4 + math.pi / 4
            win(a, (x + 9.4 * math.cos(phi), y + 9.4 * math.sin(phi), PZ + 30), phi, 2.6, 8)
    out += a.finish()

    a = Asset("SolBraziers")
    for k in range(8):
        phi = -math.pi / 2 + RAD(22.5 + 45 * k)
        p = V((math.cos(phi), math.sin(phi), 0)) * (AP * oc - 9)
        a.cyl("Marble", (p.x, p.y, PZ), 2.2, 1.6, 7, 8)
        a.cyl("Gold", (p.x, p.y, PZ + 7), 1.6, 3.6, 2.6, 10)
        a.ico("Glow", (p.x, p.y, PZ + 10.2), 2.4, 1, scale=(1, 1, 1.5))
    out += a.finish()

    # astrolabe: nested rings on disjoint radius shells, ticks in opposite pairs so each bbox centre = AST
    for name, r, rot, ticks in (("SolRingA", 34, Matrix.Rotation(RAD(23), 3, 'X'), 16),
                                ("SolRingB", 28, Matrix.Rotation(RAD(90), 3, 'Y') @ Matrix.Rotation(RAD(30), 3, 'Z'), 12),
                                ("SolRingC", 22, Matrix.Rotation(RAD(45), 3, 'Z') @ Matrix.Rotation(RAD(62), 3, 'X'), 8)):
        a = Asset(name)
        lathe_rot(a, "Gold", AST, [(r - 1.5, -1.1), (r + 1.5, -1.1), (r + 1.5, 1.1), (r - 1.5, 1.1)], 64, rot, closed=True)
        bm = a.bm("Gold")
        for k in range(ticks):
            big = k % (ticks // 4) == 0
            rk = rot @ Matrix.Rotation(TAU * k / ticks, 3, 'Z')
            geo._box(bm, rk @ V((r + 1.4, 0, 0)) + AST, (3.2 if big else 2.0, 1.0, 3.0 if big else 2.6), 0.0, rk)
            a.commit("Gold")
        out += a.finish()
    a = Asset("SolOrb")
    a.ico("Glow", AST, 10, 3)
    out += a.finish()

    # viaduct (flat at PZ from the plinth edge to the sun gate), ramp to the ground, arcade, angels, gate
    VY0, VY1, RY = -(AP - 2.0), -350.0, -440.0
    a = Asset("DeckSolViaduct")
    deck(a, "Marble", [V((0, VY0, PZ)), V((0, VY1, PZ))], 24, t=2.5, kw=1.8, kh=3.2)
    for s in (-1, 1):
        x0 = s * 12
        _sw(a, "Gold", [V((0, VY0, PZ)), V((0, VY1, PZ))], sorted([(x0, 3.2), (x0 + s * 2.1, 3.2)]) + sorted([(x0 + s * 2.1, 3.7), (x0, 3.7)], reverse=True))
    out += a.finish()
    a = Asset("DeckSolRamp")
    deck(a, "Marble", [V((0, VY1, PZ)), V((0, RY, 0))], 24, t=2.5, kw=1.8, kh=3.2)
    out += a.finish()

    a = Asset("SolArcade")
    piers = [-124 + (VY1 + 124) * k / 5 for k in range(6)]
    for y in piers:
        a.box("Marble", (0, y, (PZ - 2.5) / 2 - 1), (29, 8, PZ - 0.5), bevel=0)
        a.box("Marble", (0, y, -1), (32, 11, 2), bevel=0)
        a.box("Gold", (0, y, 5.0), (29.6, 8.6, 0.8), bevel=0)  # impost band
    for y0, y1 in zip(piers, piers[1:]):
        arcade(a, "Marble", (0, (y0 + y1) / 2, 5.4), abs(y1 - y0) - 8, 13, 27, PZ - 2.5, th=2.4)
    for s in (-1, 1):  # gold string course under the deck edge
        _sw(a, "Gold", [V((0, VY0, PZ - 2.5)), V((0, VY1, PZ - 2.5))], sorted([(s * 13.9, -1.0), (s * 14.5, -1.0)]) + sorted([(s * 14.5, 0), (s * 13.9, 0)], reverse=True))
    geo.prism(a, "Marble", (0, (VY1 + RY) / 2, 0), [(-(VY1 - RY) / 2, -1), ((VY1 - RY) / 2, -1), ((VY1 - RY) / 2, PZ - 2.6)], 27,
              rz=math.pi / 2)
    out += a.finish()

    a = Asset("SolAngels")
    for y in piers[1:-1] + [(p + q) / 2 for p, q in zip(piers, piers[1:])]:
        for s in (-1, 1):
            a.box("Marble", (s * 18.4, y, PZ - 1.25), (9.4, 9.4, 2.5), bevel=0)  # corbel outside the parapet
            a.cyl("Marble", (s * 18.4, y, PZ - 9), 3.6, 1.2, 6.5, 8, rz=0)
            angel(a, (s * 18.4, y, PZ), RAD(90) if s < 0 else RAD(-90))
    out += a.finish()

    a = Asset("SolGate")
    gy = VY1
    for s in (-1, 1):
        a.box("Marble", (s * 18.4, gy, PZ - 1.25), (9.4, 9.4, 2.5), bevel=0)
        a.box("Marble", (s * 18.4, gy, PZ + 15), (7, 7, 30), bevel=0)
        a.box("Gold", (s * 18.4, gy, PZ + 24), (7.4, 7.4, 1.2), bevel=0)
        a.box("Marble", (s * 18.4, gy, PZ + 30.8), (8.4, 8.4, 1.6), bevel=0)
    geo.arch(a, "Marble", (0, gy, PZ + 31.6), 29.8, 9, 6, 3.2, segs=14)
    a.cyl("Gold", (0, gy - 1, PZ + 31.6 + 9 + 3.2 + 6.5), 6.5, 6.5, 1.0, 20, rx=math.pi / 2)
    for k in range(16):
        phi = TAU * k / 16
        a.box("Gold", (math.cos(phi) * 9.6, gy - 1.2, PZ + 31.6 + 9 + 3.2 + 6.5 + math.sin(phi) * 9.6), (5 if k % 2 else 3, 0.5, 1.0),
              bevel=0, ry=-phi)
    out += a.finish()
    return out, "SolRotunda_Marble", [("viaduct", (0, -230, PZ + 6), 230, 12, 35), ("astrolabe", (0, 10, 160), 170, 8, 25)]


# ---------------------------------------------------------------- Gothic helpers (Noctis)
def parch_pts(span, rise, th, n=6):
    """(intrados, extrados) (u, z) pairs of a pointed arch from the left springer over the apex to the right one.
    Two circle arcs whose centres sit at +-xc on the springing line (rise > span / 2)."""
    hs = span / 2
    xc = (rise * rise - hs * hs) / span
    R = hs + xc
    t1 = math.acos(-xc / R)
    left = []
    for i in range(n + 1):
        t = math.pi + (t1 - math.pi) * i / n
        left.append(((xc + R * math.cos(t), R * math.sin(t)), (xc + (R + th) * math.cos(t), (R + th) * math.sin(t))))
    left[-1] = ((0.0, rise), (0.0, math.sqrt((R + th) ** 2 - xc * xc)))
    return left + [((-i[0], i[1]), (-e[0], e[1])) for i, e in reversed(left[:-1])], R, xc


def parch(a, suf, c, span, rise, depth, th, rz=0.0, n=6):
    """Pointed arch ring in the local XZ plane (span along x, depth along y), springing line at c.z, turned by rz."""
    pts, _, _ = parch_pts(span, rise, th, n)
    d = depth / 2
    rings = [[V((i[0], d, i[1])), V((e[0], d, e[1])), V((e[0], -d, e[1])), V((i[0], -d, i[1]))] for i, e in pts]
    bm = a.bm(suf)
    geo._loft(bm, rings)
    geo._done(bm, 0, c, Matrix.Rotation(rz, 3, 'Z'))
    a.commit(suf)


def parcade(a, suf, c, span, rise, depth, ztop, th=2.4, rz=0.0, n=6):
    """One pointed bay of a bridge arcade: arch ring plus the solid spandrel from its extrados up to ztop."""
    parch(a, suf, c, span, rise, depth, th, rz, n)
    _, R, xc = parch_pts(span, rise, th, n)
    hs, zt, d = span / 2, ztop - c[2], depth / 2
    rings = []
    for i in range(4 * n + 1):
        u = -hs + span * i / (4 * n)
        ze = min(math.sqrt(max(0.0, (R + th) ** 2 - (abs(u) + xc) ** 2)), zt - 0.4)
        rings.append([V((u, -d, ze)), V((u, d, ze)), V((u, d, zt)), V((u, -d, zt))])
    bm = a.bm(suf)
    geo._loft(bm, rings)
    geo._done(bm, 0, c, Matrix.Rotation(rz, 3, 'Z'))
    a.commit(suf)


def pwin(a, c, phi, w, h, frame="DarkStone", pane="Glass", face=0.5, mull="Iron"):
    """Lancet window on a wall whose outward normal points at angle phi; c = sill centre on the wall face, h = height
    to the point. Pane, stone frame with a pointed hood, iron mullion."""
    rise = w * 0.9
    hb = h - rise
    pts, _, _ = parch_pts(w, rise, 0.0, 4)
    outline = [(-w / 2, 0), (w / 2, 0)] + [(i[0], hb + i[1]) for i, _ in reversed(pts)]
    n, rz = V((math.cos(phi), math.sin(phi), 0)), phi - math.pi / 2
    p = V(c) + n * face
    geo.prism(a, pane, (p.x, p.y, c[2]), outline, 0.8, rz=rz)
    q = V(c) + n * (face + 0.35)
    parch(a, frame, (q.x, q.y, c[2] + hb), w, rise, 1.1, 0.9, rz, 4)
    for s in (-1, 1):
        r = q + V((-n.y, n.x, 0)) * s * (w / 2 + 0.45)
        a.box(frame, (r.x, r.y, c[2] + hb / 2), (0.9, 1.1, hb), bevel=0, rz=rz)
    a.box(frame, (q.x, q.y, c[2] - 0.5), (w + 2.2, 1.6, 1.0), bevel=0, rz=rz)
    m = V(c) + n * (face + 0.45)
    a.box(mull, (m.x, m.y, c[2] + hb / 2 + rise * 0.3), (0.45, 0.5, hb + rise * 0.6), bevel=0, rz=rz)


def rose(a, c, phi, r, frame="DarkStone", pane="Glass", tracery="Iron"):
    """Rose window: glass disc, stone frame ring, iron spokes and hub; outward normal phi, c = centre on the wall face."""
    n, rz = V((math.cos(phi), math.sin(phi), 0)), phi - math.pi / 2
    p = V(c) + n * 0.3
    a.cyl(pane, (p.x, p.y, p.z), r, r, 0.8, 24, rz=rz, rx=math.pi / 2)
    rot = Matrix.Rotation(rz, 3, 'Z') @ Matrix.Rotation(math.pi / 2, 3, 'X')
    q = V(c) + n * 0.9
    lathe_rot(a, frame, q, [(r - 0.4, -0.8), (r + 1.8, -0.8), (r + 1.8, 0.8), (r - 0.4, 0.8)], 24, rot, closed=True)
    lathe_rot(a, tracery, q, [(r * 0.38, -0.5), (r * 0.48, -0.5), (r * 0.48, 0.5), (r * 0.38, 0.5)], 16, rot, closed=True)
    for k in range(12):
        t = TAU * k / 12
        m = q + V((math.cos(rz), math.sin(rz), 0)) * (math.cos(t) * r * 0.72) + V((0, 0, math.sin(t) * r * 0.72))
        a.box(tracery, (m.x, m.y, m.z), (r * 0.52, 0.5, 0.45), bevel=0, rz=rz, ry=-t)
    a.ico(tracery, (q.x, q.y, q.z), r * 0.16, 1)


def flyer(a, suf, p0, p1, w=2.6, th=2.6, drop=12.0, n=8):
    """Flying buttress strut from pier top p0 to the wall p1: straight top, quarter-arch underside."""
    p0, p1 = V(p0), V(p1)
    h = V((p1.x - p0.x, p1.y - p0.y, 0))
    side = V((-h.y, h.x, 0)).normalized() * (w / 2)
    rings = []
    for i in range(n + 1):
        t = i / n
        q = p0.lerp(p1, t)
        zb = min(p0.z - drop + (p1.z - 1.0 - (p0.z - drop)) * math.sin(t * math.pi / 2), q.z - 1.0)
        b = V((q.x, q.y, 0))
        rings.append([b - side + V((0, 0, zb)), b + side + V((0, 0, zb)), b + side + V((0, 0, q.z + th)), b - side + V((0, 0, q.z + th))])
    bm = a.bm(suf)
    geo._loft(bm, rings)
    geo._done(bm)
    a.commit(suf)


def pinnacle(a, suf, c, r, h, seed=0):
    ico_spire(a, suf, c, r, h, segs=6, rings=4, notch=0.35, seed=seed)


def gargoyle(a, c, rz, s=1.0, suf="Stone"):
    """Original crouching gargoyle on a corbel; faces local -Y (outward) after rz; c = top centre of the corbel."""
    cs, sn = math.cos(rz), math.sin(rz)

    def at(x, y, z):
        return (c[0] + x * cs - y * sn, c[1] + x * sn + y * cs, c[2] + z)

    a.box(suf, at(0, -0.5 * s, -2.4 * s), (5.5 * s, 8 * s, 4.8 * s), bevel=0, rz=rz)  # corbel
    a.ico(suf, at(0, 1.2 * s, 2.6 * s), 2.8 * s, 2, scale=(1, 1, 0.95))  # haunches
    a.ico(suf, at(0, -1.6 * s, 4.4 * s), 2.3 * s, 2)  # chest
    a.box(suf, at(0, -4.0 * s, 5.6 * s), (2.8 * s, 3.4 * s, 2.6 * s), bevel=0, rz=rz, rx=RAD(-8))  # head
    a.box(suf, at(0, -6.2 * s, 5.0 * s), (2.0 * s, 2.6 * s, 1.4 * s), bevel=0, rz=rz, rx=RAD(-18))  # snout, gaping down
    for sg in (-1, 1):
        a.cyl(suf, at(sg * 1.0 * s, -3.4 * s, 6.6 * s), 0.55 * s, 0.05, 3.4 * s, 5, rz=rz, rx=RAD(-40), ry=RAD(sg * 14))  # horns
        a.box(suf, at(sg * 1.5 * s, -3.0 * s, 1.6 * s), (1.1 * s, 1.2 * s, 3.2 * s), bevel=0, rz=rz, rx=RAD(10))  # forelegs
        root = V((sg * 1.6 * s, 1.0 * s, 5.0 * s))
        for L, el, sw in ((8.0, 58, 40), (6.2, 34, 52)):
            L *= s
            d = V((sg * math.cos(RAD(sw)) * math.cos(RAD(el)), math.sin(RAD(sw)) * math.cos(RAD(el)), math.sin(RAD(el))))
            m = root + d * (L / 2)
            a.box(suf, at(m.x, m.y, m.z), (L, 0.5 * s, 2.4 * s), bevel=0, ry=-RAD(el), rz=rz + math.atan2(d.y, d.x))
    a.cyl(suf, at(0, 3.2 * s, 1.0 * s), 0.8 * s, 0.1, 5 * s, 5, rz=rz, rx=RAD(-100))  # tail


def gtower(a, c, w, h1, h2, sh, seed=0):
    """Gothic west tower: buttressed base, belfry with lancets, pinnacled parapet, ribbed slate spire, iron finial."""
    x, y, z = c
    a.box("DarkStone", (x, y, z + h1 / 2), (w, w, h1), bevel=0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.box("DarkStone", (x + sx * (w / 2 - 0.5), y + sy * (w / 2 - 0.5), z + h1 / 2 - 4), (4, 4, h1 - 8), bevel=0)
    a.box("DarkStone", (x, y, z + h1), (w + 2.4, w + 2.4, 2.0), bevel=0)
    w2 = w - 5
    a.box("DarkStone", (x, y, z + h1 + h2 / 2), (w2, w2, h2), bevel=0)
    for phi in (0, math.pi / 2, math.pi, -math.pi / 2):
        for o in (-1, 1):
            t = V((-math.sin(phi), math.cos(phi), 0)) * o * w2 * 0.22
            pwin(a, (x + math.cos(phi) * w2 / 2 + t.x, y + math.sin(phi) * w2 / 2 + t.y, z + h1 + 5), phi, 4.2, h2 - 12)
    zt = z + h1 + h2
    a.box("DarkStone", (x, y, zt), (w2 + 2, w2 + 2, 2.4), bevel=0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pinnacle(a, "DarkStone", (x + sx * (w2 / 2 - 0.4), y + sy * (w2 / 2 - 0.4), zt), 2.0, 13, seed + sx + 3 * sy)
            pinnacle(a, "DarkStone", (x + sx * (w / 2 + 0.6), y + sy * (w / 2 + 0.6), z + h1), 2.4, 15, seed + 7 * sx + sy)
    ico_spire(a, "Roof", (x, y, zt + 1), w2 / 2 * 0.95, sh, segs=8, rings=10, notch=0.18, seed=seed)
    a.box("Iron", (x, y, zt + sh + 6), (0.7, 0.7, 10), bevel=0)
    a.box("Iron", (x, y, zt + sh + 8), (5, 0.7, 0.7), bevel=0)


def gdoor(a, c, phi, w, h, rings=2):
    """Pointed portal: iron door leaf and receding stone arch rings; c = threshold centre on the wall face."""
    n, rz = V((math.cos(phi), math.sin(phi), 0)), phi - math.pi / 2
    rise = w * 0.85
    pts, _, _ = parch_pts(w, rise, 0.0, 4)
    p = V(c) + n * 0.3
    geo.prism(a, "Iron", (p.x, p.y, c[2]), [(-w / 2, 0), (w / 2, 0)] + [(i[0], h - rise + i[1]) for i, _ in reversed(pts)], 0.8, rz=rz)
    for k in range(rings):
        ww = w + 2.6 * (k + 1)
        q = V(c) + n * (0.6 + 0.9 * k)
        parch(a, "DarkStone", (q.x, q.y, c[2] + h - rise), ww, rise + 1.3 * (k + 1), 1.2, 1.3, rz, 5)
        for s in (-1, 1):
            r = q + V((-n.y, n.x, 0)) * s * (ww / 2 + 0.65)
            a.box("DarkStone", (r.x, r.y, c[2] + (h - rise) / 2), (1.3, 1.2, h - rise), bevel=0, rz=rz)


def crect(x0, y0, x1, y1, ch):
    """Counter-clockwise rectangle with chamfered corners."""
    return [(x0 + ch, y0), (x1 - ch, y0), (x1, y0 + ch), (x1, y1 - ch), (x1 - ch, y1), (x0 + ch, y1), (x0, y1 - ch), (x0, y0 + ch)]


def mesa(a, suf, poly, z0, z1, step=7.0, rows=6, amp=5.0, flare=0.3, seed=0):
    """Cliff-walled rock plinth under a flat deck: the counter-clockwise outline poly is resampled every `step` and
    lofted from z1 down to z0 in noisy rings that lean outward toward the base (talus); top and bottom capped."""
    pts = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        p, q = V((p[0], p[1], 0)), V((q[0], q[1], 0))
        n = max(1, round((q - p).length / step))
        pts += [p.lerp(q, i / n) for i in range(n)]
    N = len(pts)
    nrm = [V(((pts[(i + 1) % N] - pts[i - 1]).normalized().y, -(pts[(i + 1) % N] - pts[i - 1]).normalized().x, 0)) for i in range(N)]
    off = V((seed * 3.7, seed * 1.9, seed * 5.3))
    rings = []
    for r in range(rows + 1):
        t = r / rows
        ring = []
        for p, nv in zip(pts, nrm):
            z = z1 + (z0 - z1) * t + (0 if r in (0, rows) else 2.0 * noise.noise(p * 0.07 + off))
            w = p + V((0, 0, z))
            nz = noise.noise(w * 0.05 + off) + 0.5 * noise.noise(w * 0.13 + off * 1.7)
            o = 0.4 + (z1 - z) * flare + amp * nz * min(1.0, 0.25 + 1.5 * t)
            ring.append(w + nv * max(0.2, o))
        rings.append(ring)
    bm = a.bm(suf)
    geo._loft(bm, rings)
    geo._done(bm)
    a.commit(suf)


def slab(a, suf, poly, z0, z1):
    """Flat slab with the outline poly [(x, y)] from z0 to z1."""
    bm = a.bm(suf)
    geo._loft(bm, [[V((x, y, z0)) for x, y in poly], [V((x, y, z1)) for x, y in poly]])
    geo._done(bm)
    a.commit(suf)


def tomb(a, c, rz, w, d, h, spire=0.0):
    """Gothic mausoleum facing local -Y: stepped base, walls, slate gable roof, pinnacles, pointed iron door."""
    cs, sn = math.cos(rz), math.sin(rz)

    def at(x, y, z=0.0):
        return (c[0] + x * cs - y * sn, c[1] + x * sn + y * cs, c[2] + z)

    a.box("DarkStone", at(0, 0, 0.6), (w + 6, d + 6, 1.2), bevel=0, rz=rz)
    a.box("DarkStone", at(0, 0, 1.6), (w + 3, d + 3, 0.8), bevel=0, rz=rz)
    a.box("DarkStone", at(0, 0, 2 + h / 2), (w, d, h), bevel=0, rz=rz)
    a.box("DarkStone", at(0, 0, 2 + h), (w + 1.6, d + 1.6, 1.2), bevel=0, rz=rz)
    rr = w * 0.55
    geo.gable_roof(a, "Roof", at(0, 0, 2.6 + h), d, w, rr, overhang=1.0, thickness=0.6, rz=rz + math.pi / 2)
    for sy in (-1, 1):
        geo.prism(a, "DarkStone", at(0, sy * (d / 2 + 0.3), 2.6 + h), [(-w / 2, 0), (w / 2, 0), (0, rr)], 1.2, rz=rz)
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.box("DarkStone", at(sx * w / 2, sy * d / 2, 2 + (h + 2) / 2), (2.4, 2.4, h + 2), bevel=0, rz=rz)
            pinnacle(a, "DarkStone", at(sx * w / 2, sy * d / 2, 3 + h), 1.4, 7, int(w) + sx + 2 * sy)
    gdoor(a, at(0, -d / 2, 2), rz - math.pi / 2, w * 0.32, h * 0.72, 1)
    if spire:
        ico_spire(a, "Roof", at(0, 0, 2 + h + rr * 0.6), w * 0.16, spire, segs=8, rings=6, notch=0.2, seed=int(d))


# ---------------------------------------------------------------- Noctis Cathedral
def noctis():
    """Noctis Cathedral: a dark Gothic precinct on a rock crag (deck top z 32). Nave with aisles and flying
    buttresses, transept, polygonal apse, twin west towers with slate spires (z ~214), crossing spire (z ~265), rose
    windows, lancets; a side chapel. A gargoyle-lined pointed-arch bridge leads south (-Y) to a gatehouse and a 16 deg
    ramp to the ground; a second bridge leads east to the graveyard crag with mausoleums, headstones and an iron
    fence. Walkable: DeckNocPrecinct, DeckNocBridgeS, DeckNocRamp, DeckNocBridgeE, DeckNocGraveyard."""
    out = []
    PZ = 32.0
    PY0, PY1, PX0, PX1 = -150.0, 195.0, -185.0, 135.0
    GX0, GX1, GY0, GY1 = 270.0, 440.0, -45.0, 125.0
    EY = 40.0  # east bridge axis

    # crags: lumpy rock mesas, tops flattened just under the paving
    a = Asset("NocCrag")
    mesa(a, "Rock", crect(PX0, PY0, PX1, PY1, 30), -6, PZ - 0.6, seed=1)
    mesa(a, "Rock", crect(GX0, GY0, GX1, GY1, 20), -6, PZ - 0.6, seed=2)
    rng = random.Random(7)
    for k in range(26):  # boulders at the cliff foot
        poly = crect(PX0, PY0, PX1, PY1, 30) if k < 18 else crect(GX0, GY0, GX1, GY1, 20)
        p, q = V(poly[k % 8] + (0,)), V(poly[(k + 1) % 8] + (0,))
        m = p.lerp(q, rng.uniform(0.15, 0.85))
        d = (q - p).normalized()
        m += V((d.y, -d.x, 0)) * rng.uniform(10, 16)
        if abs(m.x) < 22 and m.y < PY0 + 10 or abs(m.y - EY) < 22 and m.x > PX1 - 10 and m.x < GX0 + 10:
            continue  # keep the bridge feet clear
        rock(a, "Rock", (m.x, m.y, -2), rng.uniform(7, 13), scale=(1.2, 1, 0.8), sub=3, amp=0.35, seed=k + 20)
    out += a.finish()

    a = Asset("DeckNocPrecinct")
    slab(a, "DarkStone", crect(PX0, PY0, PX1, PY1, 30), PZ - 3, PZ)
    p1 = [V((12, PY0, PZ)), V((PX1 - 30, PY0, PZ)), V((PX1, PY0 + 30, PZ)), V((PX1, EY - 12, PZ))]
    p2 = [V((PX1, EY + 12, PZ)), V((PX1, PY1 - 30, PZ)), V((PX1 - 30, PY1, PZ)), V((PX0 + 30, PY1, PZ)), V((PX0, PY1 - 30, PZ)),
          V((PX0, PY0 + 30, PZ)), V((PX0 + 30, PY0, PZ)), V((-12, PY0, PZ))]
    for p in (p1, p2):
        kerb(a, "DarkStone", p, -2.0, 0.0, 3.4)
        for q in (p[0], p[-1]):
            a.box("DarkStone", (q.x, q.y, PZ + 3), (3.4, 3.4, 6), bevel=0)
    DECKS.append((a.name, PX1 - PX0, 0.0))
    out += a.finish()

    # cathedral (front faces -Y)
    a = Asset("NocCathedral")
    NY0, NY1, NW, NH, AW, AH = -80.0, 70.0, 25.5, 70.0, 43.5, 38.0
    a.box("DarkStone", (0, (NY0 + NY1) / 2, PZ + NH / 2), (2 * NW, NY1 - NY0, NH), bevel=0)
    for s in (-1, 1):
        a.box("DarkStone", (s * (AW - 1.5), (NY0 + NY1) / 2, PZ + AH / 2), (3, NY1 - NY0, AH), bevel=0)
        a.box("Roof", (s * (NW + AW) / 2, (NY0 + NY1) / 2, PZ + AH + 5.6), (math.hypot(AW - NW, 10) + 2, NY1 - NY0, 1.2), bevel=0,
              ry=s * math.atan2(10, AW - NW))
    geo.gable_roof(a, "Roof", (0, (NY0 + NY1) / 2, PZ + NH), NY1 - NY0, 2 * NW, 30, overhang=1.5, thickness=1.0, rz=math.pi / 2)
    for k in range(10):
        y = NY0 + 7.5 + 15 * k
        for s, phi in ((1, 0.0), (-1, math.pi)):
            pwin(a, (s * NW, y, PZ + AH + 11), phi, 5.5, 19)
            pwin(a, (s * AW, y, PZ + 7), phi, 5.5, 22)
    # transept, choir, polygonal apse
    a.box("DarkStone", (0, 90, PZ + NH / 2), (124, 40, NH), bevel=0)
    geo.gable_roof(a, "Roof", (0, 90, PZ + NH), 124, 40, 24, overhang=1.5, thickness=1.0)
    for s, phi in ((1, 0.0), (-1, math.pi)):
        geo.prism(a, "DarkStone", (s * 62.2, 90, PZ + NH), [(-20, 0), (20, 0), (0, 24)], 2.4, rz=math.pi / 2)
        rose(a, (s * 62, 90, PZ + 45), phi, 11)
        gdoor(a, (s * 62, 90, PZ), phi, 9, 20)
        for y, ph in ((70, -math.pi / 2), (110, math.pi / 2)):
            pwin(a, (s * 53, y, PZ + 12), ph, 5.5, 26)
    a.box("DarkStone", (0, 125, PZ + NH / 2), (2 * NW, 30, NH), bevel=0)
    geo.gable_roof(a, "Roof", (0, 125, PZ + NH), 30, 2 * NW, 30, overhang=1.5, thickness=1.0, rz=math.pi / 2)
    a.cyl("DarkStone", (0, 140, PZ), NW / math.cos(math.pi / 12), NW / math.cos(math.pi / 12), NH, 12, rz=math.pi / 12)
    geo.cone_roof(a, "Roof", (0, 140, PZ + NH), NW / math.cos(math.pi / 12), 30, segs=12, overhang=1.5, thickness=1.0, rz=math.pi / 12)
    for k in range(5):
        phi = RAD(30 + 30 * k)
        pwin(a, (NW * math.cos(phi), 140 + NW * math.sin(phi), PZ + 22), phi, 5, 34)
    # crossing tower and spire
    a.box("DarkStone", (0, 90, PZ + NH + 30), (30, 30, 60), bevel=0)
    for phi in (0, math.pi / 2, math.pi, -math.pi / 2):
        for o in (-1, 1):
            t = V((-math.sin(phi), math.cos(phi), 0)) * o * 6.5
            pwin(a, (math.cos(phi) * 15 + t.x, 90 + math.sin(phi) * 15 + t.y, PZ + NH + 32), phi, 5, 22)
    zt = PZ + NH + 60
    a.box("DarkStone", (0, 90, zt), (33, 33, 2.4), bevel=0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pinnacle(a, "DarkStone", (sx * 15.5, 90 + sy * 15.5, zt), 2.6, 20, 40 + sx + 2 * sy)
    ico_spire(a, "Roof", (0, 90, zt + 1), 15, 118, segs=8, rings=12, notch=0.2, seed=5)
    a.box("Iron", (0, 90, zt + 128), (0.9, 0.9, 14), bevel=0)
    a.box("Iron", (0, 90, zt + 131), (7, 0.9, 0.9), bevel=0)
    # west front: screen wall, gable, rose window, porch with the main portal
    a.box("DarkStone", (0, NY0 - 2, PZ + NH / 2), (44, 4, NH), bevel=0)
    geo.prism(a, "DarkStone", (0, NY0 - 2, PZ + NH), [(-NW, 0), (NW, 0), (0, 30)], 4)
    rose(a, (0, NY0 - 4, PZ + 47), -math.pi / 2, 12)
    a.box("DarkStone", (0, NY0 - 8, PZ + 15), (26, 8, 30), bevel=0)
    geo.prism(a, "DarkStone", (0, NY0 - 8, PZ + 30), [(-13, 0), (13, 0), (0, 13)], 8)
    gdoor(a, (0, NY0 - 12, PZ), -math.pi / 2, 11, 22, 2)
    for s in (-1, 1):
        gtower(a, (s * 34, -92, PZ), 26, 72, 42, 64, seed=s + 2)
        gdoor(a, (s * 34, -105, PZ), -math.pi / 2, 7, 15, 1)
    out += a.finish()

    a = Asset("NocButtress")
    for k in range(1, 10):
        y = NY0 + 15 * k
        for s in (-1, 1):
            a.box("DarkStone", (s * (AW + 3), y, PZ + 26), (6, 5, 52), bevel=0)
            a.box("DarkStone", (s * (AW + 4.2), y, PZ + 6), (8.4, 6, 12), bevel=0)
            pinnacle(a, "DarkStone", (s * (AW + 3), y, PZ + 52), 2.8, 15, k * s)
            flyer(a, "DarkStone", (s * (AW + 2.5), y, PZ + 44), (s * NW, y, PZ + 60), drop=8)
    for k in range(6):
        phi = RAD(15 + 30 * k)
        cph, sph = math.cos(phi), math.sin(phi)
        a.box("DarkStone", (36 * cph, 140 + 36 * sph, PZ + 24), (6, 5, 48), bevel=0, rz=phi)
        pinnacle(a, "DarkStone", (36 * cph, 140 + 36 * sph, PZ + 48), 2.6, 14, 20 + k)
        flyer(a, "DarkStone", (35 * cph, 140 + 35 * sph, PZ + 42), (24.5 * cph, 140 + 24.5 * sph, PZ + 60), drop=10)
    out += a.finish()

    # side chapel west of the nave, front -Y
    a = Asset("NocChapel")
    cx, cy = -130.0, 64.0
    a.box("DarkStone", (cx, cy, PZ + 15), (26, 48, 30), bevel=0)
    geo.gable_roof(a, "Roof", (cx, cy, PZ + 30), 48, 26, 16, overhang=1.2, thickness=0.8, rz=math.pi / 2)
    for sy in (-1, 1):
        geo.prism(a, "DarkStone", (cx, cy + sy * 24.3, PZ + 30), [(-13, 0), (13, 0), (0, 16)], 1.6)
    gdoor(a, (cx, cy - 24, PZ), -math.pi / 2, 7, 15, 2)
    rose(a, (cx, cy - 24.3, PZ + 22), -math.pi / 2, 3.6)
    for y in (cy - 12, cy, cy + 12):
        for s, phi in ((1, 0.0), (-1, math.pi)):
            pwin(a, (cx + s * 13, y, PZ + 7), phi, 4, 17)
    for y in (cy - 18, cy - 6, cy + 6, cy + 18):
        for s in (-1, 1):
            a.box("DarkStone", (cx + s * 14.5, y, PZ + 11), (3, 3.2, 22), bevel=0)
            pinnacle(a, "DarkStone", (cx + s * 14.5, y, PZ + 22), 1.5, 9, int(y) + s)
    ico_spire(a, "Roof", (cx, cy - 12, PZ + 38), 4.2, 34, segs=8, rings=8, notch=0.2, seed=9)
    out += a.finish()

    # bridges: decks, pointed arcades, piers with pinnacles, gargoyles on corbels
    a = Asset("DeckNocBridgeS")
    deck(a, "DarkStone", [V((0, PY0 + 4, PZ)), V((0, -314, PZ))], 20, kw=1.8, kh=3.4)
    out += a.finish()
    a = Asset("DeckNocRamp")
    deck(a, "DarkStone", [V((0, -314, PZ)), V((0, -424, 0))], 20, kw=1.8, kh=3.4)
    out += a.finish()
    a = Asset("DeckNocBridgeE")
    deck(a, "DarkStone", [V((PX1 - 4, EY, PZ)), V((GX0 + 4, EY, PZ))], 20, kw=1.8, kh=3.4)
    out += a.finish()

    a = Asset("NocArcades")
    g = Asset("NocGargoyles")
    hw = 11.8
    sp = [-152.0 - 36 * k for k in range(5)]  # south piers
    ep = [141.0 + (GX0 - 141.0) * k / 4 for k in range(5)]  # east piers
    for axis, piers in (("S", sp), ("E", ep)):
        P = (lambda u, v: (v, u)) if axis == "S" else (lambda u, v: (u, EY + v))
        for i, u in enumerate(piers):
            x, y = P(u, 0)
            a.box("DarkStone", (x, y, (PZ - 2.5) / 2 - 1), (24, 7, PZ - 0.5) if axis == "S" else (7, 24, PZ - 0.5), bevel=0)
            a.box("DarkStone", (x, y, -1), (27, 10, 2) if axis == "S" else (10, 27, 2), bevel=0)
            for s in (-1, 1):
                px, py = P(u, s * (hw - 0.9))
                a.box("DarkStone", (px, py, PZ + 3.4), (2.6, 2.6, 2.4), bevel=0)
                pinnacle(a, "DarkStone", (px, py, PZ + 4.6), 1.5, 8, i * 3 + s)
                if i % 2 == 0 or axis == "E":
                    gx, gy = P(u, s * (hw + 3.0))
                    gargoyle(g, (gx, gy, PZ - 1.2), (math.pi / 2 if s > 0 else -math.pi / 2) if axis == "S" else (math.pi if s > 0 else 0.0))
        for u0, u1 in zip(piers, piers[1:]):
            um = (u0 + u1) / 2
            x, y = P(um, 0)
            parcade(a, "DarkStone", (x, y, 3), abs(u1 - u0) - 7, 23, 22, PZ - 2.5, th=2.2, rz=math.pi / 2 if axis == "S" else 0.0)
    # gatehouse at the south end, then the ramp wedge
    for s in (-1, 1):
        a.box("DarkStone", (s * 18, -307, (PZ + 44) / 2), (12, 14, PZ + 44), bevel=0)
        a.box("DarkStone", (s * 18, -307, PZ + 44), (14, 16, 2.4), bevel=0)
        ico_spire(a, "Roof", (s * 18, -307, PZ + 45), 6.2, 30, segs=8, rings=8, notch=0.2, seed=12 + s)
        pwin(a, (s * 18, -314, PZ + 18), -math.pi / 2, 3.2, 12)
    parcade(a, "DarkStone", (0, -307, PZ + 12), 24, 21, 14, PZ + 40, th=2.4)
    geo.prism(a, "DarkStone", (0, -307, PZ + 40), [(-12, 0), (12, 0), (0, 9)], 10)
    geo.prism(a, "DarkStone", (0, -369, 0), [(-55, -0.5), (55, -0.5), (55, PZ - 2.6)], 22, rz=math.pi / 2)
    out += a.finish() + g.finish()

    # graveyard crag: paving, low wall with an iron fence, mausoleums, headstones, lanterns
    a = Asset("DeckNocGraveyard")
    slab(a, "DarkStone", crect(GX0, GY0, GX1, GY1, 20), PZ - 3, PZ)
    gp = [V((GX0, EY - 12, PZ)), V((GX0, GY0 + 20, PZ)), V((GX0 + 20, GY0, PZ)), V((GX1 - 20, GY0, PZ)), V((GX1, GY0 + 20, PZ)),
          V((GX1, GY1 - 20, PZ)), V((GX1 - 20, GY1, PZ)), V((GX0 + 20, GY1, PZ)), V((GX0, GY1 - 20, PZ)), V((GX0, EY + 12, PZ))]
    kerb(a, "DarkStone", gp, -1.6, 0.0, 1.4)
    DECKS.append((a.name, GX1 - GX0, 0.0))
    out += a.finish()

    a = Asset("NocFence")
    for z in (PZ + 4.0, PZ + 6.4):
        _sw(a, "Iron", gp, [(-1.05, z - PZ), (-0.55, z - PZ), (-0.55, z - PZ + 0.4), (-1.05, z - PZ + 0.4)])
    for p, q in zip(gp, gp[1:]):
        L = (q - p).length
        n = max(1, int(L / 5))
        for i in range(n + 1):
            m = p.lerp(q, i / n)
            d = (q - p).normalized()
            m = m - V((d.y, -d.x, 0)) * 0.8
            a.cyl("Iron", (m.x, m.y, PZ + 1.3), 0.3, 0.3, 6.0, 4)
            a.cyl("Iron", (m.x, m.y, PZ + 7.3), 0.45, 0.02, 1.4, 4)
    for q in (gp[0], gp[-1]):
        a.box("DarkStone", (q.x, q.y, PZ + 4), (3.2, 3.2, 8), bevel=0)
        a.ico("Iron", (q.x, q.y, PZ + 8.6), 1.2, 1)
    out += a.finish()

    a = Asset("NocTombs")
    tomb(a, (408, EY, PZ), -math.pi / 2, 24, 30, 20, spire=26)
    tomb(a, (330, 104, PZ), 0.0, 14, 18, 13)
    tomb(a, (330, -24, PZ), math.pi, 14, 18, 13)
    tomb(a, (410, 106, PZ), -math.pi / 2, 12, 15, 11)
    tomb(a, (410, -26, PZ), -math.pi / 2, 12, 15, 11)
    out += a.finish()

    a = Asset("NocGraves")
    rng = random.Random(31)
    for x in range(292, 388, 12):
        for y in range(-30, 120, 11):
            if abs(y - EY) < 17 or (abs(x - 330) < 16 and (y > 86 or y < -6)):
                continue
            rz = rng.uniform(-0.12, 0.12)
            lean = rng.uniform(-0.1, 0.1)
            gx, gy = x + rng.uniform(-1.5, 1.5), y + rng.uniform(-1.5, 1.5)
            a.box("Stone", (gx, gy, PZ + 0.4), (5, 7, 0.8), bevel=0, rz=rz)
            if rng.random() < 0.35:
                a.box("Stone", (gx, gy + 3, PZ + 3.8), (0.9, 0.9, 7), bevel=0, rz=rz, rx=lean)
                a.box("Stone", (gx, gy + 3, PZ + 5.4), (3.8, 0.9, 0.9), bevel=0, rz=rz, rx=lean)
            else:
                a.box("Stone", (gx, gy + 3, PZ + 2.6), (3.6, 0.8, 4.4), bevel=0, rz=rz, rx=lean)
                a.cyl("Stone", (gx - 0.4 * math.sin(rz), gy + 3 + 0.4 * math.cos(rz), PZ + 4.8), 1.8, 1.8, 0.8, 8, rz=rz, rx=math.pi / 2)
    for x in (292, 322, 352, 382):
        for s in (-1, 1):
            y = EY + s * 11
            a.cyl("Iron", (x, y, PZ), 0.4, 0.3, 9, 6)
            a.box("Iron", (x, y, PZ + 9.6), (1.8, 1.8, 0.4), bevel=0)
    out += a.finish()
    a = Asset("NocLamps")
    for x in (292, 322, 352, 382):
        for s in (-1, 1):
            a.box("Glow", (x, EY + s * 11, PZ + 8.4), (1.2, 1.2, 1.8), bevel=0)
    for x, y in ((40, PY0 + 10), (-40, PY0 + 10), (PX1 - 12, EY - 18), (PX1 - 12, EY + 18)):
        a.box("Glow", (x, y, PZ + 8.4), (1.2, 1.2, 1.8), bevel=0)
    out += a.finish()
    a = Asset("NocLampPosts")
    for x, y in ((40, PY0 + 10), (-40, PY0 + 10), (PX1 - 12, EY - 18), (PX1 - 12, EY + 18)):
        a.cyl("Iron", (x, y, PZ), 0.4, 0.3, 9, 6)
        a.box("Iron", (x, y, PZ + 9.6), (1.8, 1.8, 0.4), bevel=0)
    out += a.finish()
    return out, "NocCathedral_DarkStone", [("west", (0, -60, PZ + 70), 360, 8, 25),
                                           ("bridges", (180, -120, PZ), 380, 22, 60),
                                           ("graveyard", (360, EY, PZ + 8), 190, 32, 240)]


# ---------------------------------------------------------------- shared pieces (Ashfall, Abyss, Sky)
def ngon(r, n, phase=0.0, c=(0.0, 0.0)):
    """Counter-clockwise regular polygon [(x, y)]."""
    return [(c[0] + r * math.cos(phase + TAU * k / n), c[1] + r * math.sin(phase + TAU * k / n)) for k in range(n)]


def frustum(a, suf, c, s0, s1, z0, z1, rz=0.0):
    """Battered block: rectangle s0=(w, d) at z0 to s1 at z1 around c=(x, y); s1=(0, 0) closes it to a point."""
    rings = [[V((sx * w / 2, sy * d / 2, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for (w, d), z in ((s0, z0), (s1, z1))]
    bm = a.bm(suf)
    geo._loft(bm, rings)
    geo._done(bm, 0, (c[0], c[1], 0), Matrix.Rotation(rz, 3, 'Z'))
    a.commit(suf)


def bone(a, suf, pts, radii, segs=8, relief=0.05, seed=0):
    """Tapered tube along pts (bones, horns, fangs, chains), both ends closed."""
    bm = a.bm(suf)
    pts = [V(p) for p in pts]
    rings = tube(bm, pts, radii, segs, relief=relief, seed=seed)
    base = bm.verts.new(pts[0] - (pts[1] - pts[0]).normalized() * radii[0] * 0.3)
    for k in range(segs):
        bm.faces.new((rings[0][(k + 1) % segs], rings[0][k], base))
    a.commit(suf)


def snout(a, suf, specs, n=10):
    """Muzzle lofted through elliptical sections (x, y, zc, w, h) that run along Y; ends capped."""
    bm = a.bm(suf)
    geo._loft(bm, [[V((x + w / 2 * math.cos(TAU * k / n), y, zc + h / 2 * math.sin(TAU * k / n))) for k in range(n)]
                   for x, y, zc, w, h in specs])
    geo._done(bm)
    a.commit(suf)


def horn(a, suf, p0, out, up, length, r0, seed=0):
    """Curved spike from p0: starts along `up`, bends toward `out`."""
    p0, out, up = V(p0), V(out).normalized(), V(up).normalized()
    pts = [p0 + up * (length * t) + out * (length * 0.55 * t * t) for t in (0, 0.35, 0.7, 1.0)]
    bone(a, suf, pts, [r0, r0 * 0.7, r0 * 0.4, r0 * 0.08], 6, 0.0, seed)


# ---------------------------------------------------------------- Ashfall Caldera
def cinder():
    """Ashfall Caldera: a dragon forge fortress on a rock island (deck top z 24) in a lava moat, ringed by a broken
    volcanic caldera rim. Octagonal basalt curtain wall with eight spiked fire towers, a stepped forge keep with a
    furnace mouth and five chimneys, lava channels that pour off the island as lavafalls. The gate is the open jaw of a
    dragon skull. A round-arched lava viaduct with lava gutters crosses the moat south (-Y) and ramps down at 15 deg.
    East on the ash plain a dragon skeleton lies with a raised wing; its ribcage is a walk-through (46 clear, 24 high).
    Six rune obelisks stand on a ring. Walkable: DeckAshKeep, DeckAshViaduct, DeckAshRamp."""
    out = []
    PZ = 24.0
    AP = 128.0  # apothem of the octagonal island / deck (flat sides face the axes)
    oct8 = ngon(AP / math.cos(math.pi / 8), 8, math.pi / 8)
    rng = random.Random(11)

    # caldera rim: broken ring of lumpy rock with jagged spires, open to the south
    a = Asset("AshRim")
    sd = 0
    for k in range(18):
        ang = RAD(20 * k + 5)
        if abs(math.degrees(ang) - 270) < 24:
            continue
        sd += 1
        r = 455 + rng.uniform(-12, 12)
        rock(a, "Rock", (r * math.cos(ang), r * math.sin(ang), 0), 1, scale=(80, 50, 100 + rng.uniform(-15, 35)), sub=4,
             amp=0.42, seed=sd, rz=ang + math.pi / 2, floor=-2)
        ico_spire(a, "Rock", ((r - 10) * math.cos(ang + 0.07), (r - 10) * math.sin(ang + 0.07), 40), 15, 90 + rng.uniform(0, 50),
                  segs=6, rings=6, notch=0.35, seed=sd)
    out += a.finish()

    # island crag, lava moat with a basalt bank, crust plates on the lava
    a = Asset("AshIsland")
    mesa(a, "Rock", oct8, -4, PZ - 0.6, seed=4)
    out += a.finish()
    a = Asset("AshMoat")
    slab(a, "Lava", ngon(216, 48), -2, 0.8)
    kerb(a, "Basalt", [V((x, y, 0)) for x, y in ngon(216, 48)], 0, 5, 3.2, closed=True)
    n = 0
    while n < 12:
        ang, r = rng.uniform(0, TAU), rng.uniform(158, 200)
        x, y = r * math.cos(ang), r * math.sin(ang)
        if abs(x) < 24 and y < 0:
            continue
        n += 1
        rock(a, "Rock", (x, y, 0.4), 1, scale=(rng.uniform(5, 9), rng.uniform(3, 6), 1.2), sub=2, amp=0.25, seed=40 + n, rz=ang)
    out += a.finish()

    # keep deck and curtain wall (open at the south gate), spikes along the wall top
    a = Asset("DeckAshKeep")
    slab(a, "Basalt", oct8, PZ - 3, PZ)
    DECKS.append((a.name, 2 * AP - 16, 0.0))
    out += a.finish()
    a = Asset("AshWall")
    path = [V((14, -AP, PZ))] + [V((x, y, PZ)) for x, y in oct8[6:] + oct8[:6]] + [V((-14, -AP, PZ))]
    kerb(a, "Basalt", path, -8, 0, 26)
    for p, q in zip(path, path[1:]):
        d = (q - p)
        L = d.length
        d.normalize()
        inw = V((-d.y, d.x, 0))
        for i in range(int(L // 10)):
            s = p + d * (5 + 10 * i) + inw * 4
            ico_spire(a, "Basalt", (s.x, s.y, PZ + 26), 1.8, 7, segs=4, rings=2, seed=i)
    out += a.finish()

    # eight fire towers on the octagon corners: battered octagonal shafts, lava slits, spiked crowns, fire basins
    a = Asset("AshTowers")
    prof = [(14.5, -2), (13, PZ), (11, 70), (13.5, 73), (13.5, 80), (11.5, 80), (11.5, 78.5)]
    for i, (x, y) in enumerate(oct8):
        geo.lathe(a, "Basalt", (x, y, 0), prof, 8, rz=math.pi / 8)
        a.cyl("Lava", (x, y, 78.4), 9.5, 9.5, 1.2, 12)
        phi0 = math.atan2(y, x)
        for k in range(8):
            phi = math.pi / 8 + TAU * k / 8
            horn(a, "Basalt", (x + 12.4 * math.cos(phi), y + 12.4 * math.sin(phi), 79.5), (math.cos(phi), math.sin(phi), 0.2),
                 (0, 0, 1), 9 if k % 2 else 6, 1.8, seed=i * 8 + k)
        for k in (-3, -1, 1, 3):  # facet centres are multiples of 45 deg, the corner itself sits at 22.5 + 45n
            phi = phi0 + k * math.pi / 8
            for zc in (40, 58):
                ap_ = (13 + (11 - 13) * (zc - PZ) / (70 - PZ)) * math.cos(math.pi / 8)
                a.box("Lava", (x + (ap_ + 0.1) * math.cos(phi), y + (ap_ + 0.1) * math.sin(phi), zc), (1.2, 2.0, 9), bevel=0, rz=phi)
    out += a.finish()

    # forge keep: three battered tiers, furnace portal, lava slits, four stacks and a great chimney
    a = Asset("AshKeep")
    KY = 25.0
    frustum(a, "Basalt", (0, KY), (110, 84), (100, 74), PZ - 1, 50)
    frustum(a, "Basalt", (0, KY), (78, 58), (70, 50), 50, 80)
    frustum(a, "Basalt", (0, KY), (50, 38), (44, 32), 80, 104)
    for z0, z1, w in ((50, 52, 104), (80, 82, 74), (104, 106, 48)):  # cornice bands
        a.box("Basalt", (0, KY, (z0 + z1) / 2), (w, w * (0.74 if w > 100 else 0.72), z1 - z0), bevel=0)
    a.box("Basalt", (0, KY - 44, 41), (40, 12, 34), bevel=0)  # furnace portal
    for s in (-1, 1):
        a.box("Basalt", (s * 14.3, KY - 51.5, 31), (2.8, 4, 14), bevel=0)
        horn(a, "Basalt", (s * 18, KY - 44, 58), (s, -0.4, 0), (s * 0.3, 0, 1), 14, 2.6, seed=60 + s)
    geo.arch(a, "Basalt", (0, KY - 51.5, 38), 26, 13, 4, 2.6, segs=12)
    geo.prism(a, "Lava", (0, KY - 50.2, PZ), [(-13, 0), (13, 0)] + [(13 * math.cos(math.pi * t / 8), 14 + 13 * math.sin(math.pi * t / 8)) for t in range(9)], 1.0)
    for x in range(-28, 29, 8):  # lava slit windows on the middle tier
        a.box("Lava", (x, KY - 27.3, 66), (2.0, 1.2, 10), bevel=0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * 29, KY + sy * 19
            geo.lathe(a, "Basalt", (cx, cy, 80), [(5.6, 0), (4.6, 58), (6.2, 61), (6.2, 68), (4.4, 68)], 8)
            a.cyl("Lava", (cx, cy, 80 + 67.6), 4.0, 4.0, 0.8, 8)
            a.box("Iron", (cx, cy, 80 + 30), (10.4, 10.4, 1.6), bevel=0, rz=math.pi / 8)
    geo.lathe(a, "Basalt", (0, KY, 104), [(14, 0), (10, 56), (13.5, 62), (13.5, 72), (11, 72)], 12)
    a.cyl("Lava", (0, KY, 175.6), 10.4, 10.4, 0.8, 12)
    for z in (124, 144):
        lathe_rot(a, "Iron", (0, KY, z), [(13.6 - (z - 104) / 56 * 4, -1), (14.6 - (z - 104) / 56 * 4, -1),
                                          (14.6 - (z - 104) / 56 * 4, 1), (13.6 - (z - 104) / 56 * 4, 1)], 12, Matrix.Identity(3), closed=True)
    out += a.finish()

    # lava channels east and west from the keep to the walls, pouring off the island
    a = Asset("AshChannels")
    for s in (-1, 1):
        x0, x1 = s * 55, s * AP
        xm, L = (x0 + x1) / 2, abs(x1 - x0)
        a.box("Lava", (xm, KY, PZ + 0.1), (L, 6, 0.6), bevel=0)
        for e in (-1, 1):
            a.box("Basalt", (xm, KY + e * 4, PZ + 0.6), (L, 2, 1.8), bevel=0)
        dx, dz = 16.0, PZ - 0.5
        ang = math.atan2(dz, dx)
        a.box("Lava", (s * (AP + dx / 2), KY, PZ / 2), (math.hypot(dx, dz), 8, 2.5), bevel=0, ry=ang, rz=0 if s > 0 else math.pi)
    out += a.finish()

    # anvil and quench cauldron in the courtyard
    a = Asset("AshForge")
    a.box("Basalt", (-62, -72, PZ + 4), (16, 10, 8), bevel=0)
    geo.prism(a, "Iron", (-62, -72, PZ + 8), [(-12, 7), (-4, 4), (-4, 0), (6, 0), (6, 4), (13, 5), (9, 7.5), (-12, 7.5)], 7)
    geo.lathe(a, "Iron", (62, -72, PZ), [(5, 0), (8, 3), (10, 8), (10.5, 10), (9.5, 10), (9, 8.5)], 12)
    a.cyl("Lava", (62, -72, PZ + 8.2), 9.2, 9.2, 0.8, 12)
    out += a.finish()

    # dragon-skull gate: gate towers, round arch with a wall above, skull with glowing eyes, fangs, jaws, horns
    a = Asset("AshGate")
    for s in (-1, 1):
        a.box("Basalt", (s * 21, -AP + 2, PZ + 20), (14, 16, 48), bevel=0)
        for k in range(4):
            phi = TAU * k / 4 + math.pi / 4
            horn(a, "Basalt", (s * 21 + 5 * math.cos(phi), -AP + 2 + 5 * math.sin(phi), PZ + 44), (math.cos(phi), math.sin(phi), 0),
                 (0, 0, 1), 10, 2.2, seed=70 + k + 4 * s)
    arcade(a, "Basalt", (0, -AP + 2, PZ), 28, 14, 12, PZ + 40, th=2.6, rz=math.pi / 2)
    SK = V((0, -AP - 10, PZ + 34))
    rock(a, "WhiteStone", SK, 1, scale=(13, 13, 10), sub=2, amp=0.12, seed=3)
    snout(a, "WhiteStone", [(0, -AP - 14, PZ + 31, 21, 12), (0, -AP - 26, PZ + 29, 16, 8.5), (0, -AP - 35, PZ + 28, 11, 5.5),
                            (0, -AP - 38, PZ + 28, 6, 3)])
    for s in (-1, 1):  # brow ridges and cheek spikes
        horn(a, "WhiteStone", (s * 8, -AP - 16, PZ + 40), (s * 0.3, 1, 0), (0, -0.2, 1), 7, 1.6, seed=84 + s)
        horn(a, "WhiteStone", (s * 12, -AP - 12, PZ + 30), (s, 0.6, 0), (s, 0.4, -0.3), 9, 1.8, seed=86 + s)
    for s in (-1, 1):
        a.ico("Lava", (s * 6.5, -AP - 21.2, PZ + 37), 2.6, 1)
        horn(a, "WhiteStone", (s * 10, -AP - 6, PZ + 40), (s, 1.2, 0.2), (s * 0.4, 0.3, 1), 34, 3.4, seed=80 + s)
        bone(a, "WhiteStone", [(s * 11, -AP - 12, PZ + 30), (s * 17, -AP - 14, PZ + 20), (s * 20, -AP - 10, PZ + 9), (s * 20.5, -AP - 6.5, PZ + 2)],
             [2.6, 2.4, 2.1, 2.0], 8)
        for k in range(3):
            z = PZ + 8 + 6 * k
            bone(a, "WhiteStone", [(s * 18.5, -AP - 9, z), (s * 15.5, -AP - 10, z + 1.5)], [0.9, 0.1], 5)
    for k in range(6):
        x = -8 + 3.2 * k
        y = -AP - 18 - 3 * abs(k - 2.5)
        L = 7 if k in (0, 5) else 4.5
        bone(a, "WhiteStone", [(x, y, PZ + 27), (x, y - 0.5, PZ + 27 - L)], [1.1, 0.1], 5)
    out += a.finish()

    # viaduct over the moat: deck, round arches on piers with cutwaters, lava gutters, horn spikes; ramp to the ground
    VY1, RY1 = -262.0, -352.0
    a = Asset("DeckAshViaduct")
    deck(a, "Basalt", [V((0, -AP + 4, PZ)), V((0, VY1, PZ))], 20, kw=1.8, kh=3.2)
    out += a.finish()
    a = Asset("DeckAshRamp")
    deck(a, "Basalt", [V((0, VY1, PZ)), V((0, RY1, 0))], 20, kw=1.8, kh=3.2)
    out += a.finish()
    a = Asset("AshViaduct")
    piers = [-132.0 - 26 * k for k in range(6)]
    for i, y in enumerate(piers):
        a.box("Basalt", (0, y, (PZ - 2.5 - 1) / 2), (33, 8, PZ - 2.5 + 1), bevel=0)
        a.box("Basalt", (0, y, 1), (36, 12, 4), bevel=0)
        for s in (-1, 1):
            a.box("Basalt", (s * 16.5, y, 7.5), (5.66, 5.66, 17), bevel=0, rz=math.pi / 4)
            frustum(a, "Basalt", (s * 16.5, y), (5.66, 5.66), (0, 0), 16, 21, math.pi / 4)
            horn(a, "Basalt", (s * 10.9, y, PZ + 3), (s, 0, 0), (0, 0, 1), 8, 1.6, seed=90 + i * 2 + s)
    for y0, y1 in zip(piers, piers[1:]):
        arcade(a, "Basalt", (0, (y0 + y1) / 2, 10), 18, 9, 24, PZ - 2.5, th=2.2)
    geo.prism(a, "Basalt", ((0, (VY1 + RY1) / 2, 0)), [(-45, -0.5), (45, -0.5), (45, PZ - 2.6)], 23.6, rz=math.pi / 2)
    out += a.finish()
    a = Asset("AshGutters")
    y0, y1 = -AP - 2, VY1 + 4
    for s in (-1, 1):
        a.box("Basalt", (s * 14.0, (y0 + y1) / 2, PZ - 1.8), (4.4, abs(y1 - y0), 1.6), bevel=0)
        a.box("Basalt", (s * 16.0, (y0 + y1) / 2, PZ - 1.3), (0.8, abs(y1 - y0), 2.6), bevel=0)
        a.box("Basalt", (s * 14.0, y1 - 1, PZ - 0.6), (4.4, 2, 1.6), bevel=0)
        a.box("Lava", (s * 13.9, (y0 + y1) / 2, PZ - 0.85), (3.2, abs(y1 - y0), 0.5), bevel=0)
    out += a.finish()

    # rune obelisks on a ring, faced to the centre
    a = Asset("AshObelisks")
    for i, deg in enumerate((45, 90, 135, 180, 225, 315)):
        ang = RAD(deg)
        cx, cy = 262 * math.cos(ang), 262 * math.sin(ang)
        frustum(a, "Basalt", (cx, cy), (16, 16), (16, 16), -1, 2, ang)
        frustum(a, "Basalt", (cx, cy), (12, 12), (11, 11), 2, 4, ang)
        frustum(a, "Basalt", (cx, cy), (8, 8), (5.2, 5.2), 4, 46, ang)
        frustum(a, "Basalt", (cx, cy), (5.2, 5.2), (0, 0), 46, 53, ang)
        for f in range(4):
            phi = ang + f * math.pi / 2
            for j, z in enumerate((12, 21, 30, 39)):
                hw = (8 + (5.2 - 8) * (z - 4) / 42) / 2 + 0.15
                px, py = cx + hw * math.cos(phi), cy + hw * math.sin(phi)
                a.box("Rune", (px, py, z), (0.5, 2.8 if j % 2 else 0.7, 0.7 if j % 2 else 4.2), bevel=0, rz=phi)
                a.box("Rune", (px, py, z + 2.6), (0.5, 1.6, 0.6), bevel=0, rz=phi)
        a.ico("Crystal", (cx, cy, 58), 2.4, 1)
    out += a.finish()

    # dragon skeleton on the east ash plain: skull to the south, ribcage walk-through along +Y, one wing raised
    a = Asset("AshSkeleton")
    X = 300.0
    spine = [(X, -62, 10), (X + 1, -46, 19), (X, -30, 25), (X, -12, 28), (X, 10, 29), (X, 32, 28), (X, 54, 26), (X - 1, 74, 22),
             (X - 2, 90, 18), (X - 8, 110, 12), (X - 20, 130, 6), (X - 38, 148, 3), (X - 60, 160, 2), (X - 84, 164, 1.5)]
    bone(a, "WhiteStone", spine, [2.6, 3.0, 3.4, 3.8, 4.0, 4.0, 3.8, 3.6, 3.4, 2.8, 2.2, 1.6, 1.1, 0.5], 8)
    for i, p in enumerate(spine[1:-1]):
        bone(a, "WhiteStone", [p, (p[0], p[1] + 2, p[2] + 6 + 4 * (2 < i < 9))], [1.4, 0.15], 5)
    for k, y in enumerate((-16, -4, 8, 20, 32, 44, 56)):
        zt = 27 if k < 5 else 25
        for s in (-1, 1):
            bone(a, "WhiteStone", [(X + s * 3, y, zt), (X + s * 16, y + 1, zt - 2), (X + s * 24, y + 2, zt - 10), (X + s * 27, y + 3, 8),
                                   (X + s * 25.5, y + 3.5, 1), (X + s * 23.5, y + 4, -1)], [1.7, 1.6, 1.4, 1.2, 1.0, 0.8], 7)
    SKD = V((X, -76, 7))
    rock(a, "WhiteStone", SKD, 1, scale=(9, 11, 7), sub=2, amp=0.12, seed=5)
    snout(a, "WhiteStone", [(X, -82, 6.4, 15, 8), (X, -95, 4.8, 11, 5.5), (X, -105, 3.8, 7, 3.6), (X, -108, 3.6, 3, 1.8)])
    for k in range(3):
        horn(a, "WhiteStone", (X, -74 + 5 * k, 13 - k), (0, 1, 0), (0, 0.5, 1), 6 - k, 1.4, seed=110 + k)
    for s in (-1, 1):
        a.ico("Basalt", (X + s * 4.6, -84.6, 10), 1.8, 1)
        bone(a, "WhiteStone", [(X + s * 6, -72, 4), (X + s * 6, -90, 1.4), (X + s * 3, -104, 0.8)], [1.6, 1.3, 0.9], 6)
        horn(a, "WhiteStone", (X + s * 6, -70, 11), (s, 1.4, 0), (s * 0.3, 0.6, 1), 18, 2.2, seed=100 + s)
        for k in range(4):  # front teeth along the snout
            bone(a, "WhiteStone", [(X + s * (5 - k), -88 - 5 * k, 3.4 - 0.4 * k), (X + s * (5 - k), -88.4 - 5 * k, 0.6)], [0.7, 0.1], 4)
        # front and hind legs, folded under the body, outside the ribcage walkway
        bone(a, "WhiteStone", [(X + s * 20, -20, 20), (X + s * 31, -12, 8), (X + s * 33, -26, 1)], [2.4, 2.0, 1.4], 7)
        bone(a, "WhiteStone", [(X + s * 8, 90, 16), (X + s * 24, 100, 6), (X + s * 20, 118, 1)], [2.6, 2.2, 1.5], 7)
        for t in (-1, 0, 1):
            bone(a, "WhiteStone", [(X + s * 33, -26, 1), (X + s * 33 + 4 * t, -32, 0.6)], [0.9, 0.15], 4)
    # wings: east one raised with fingers fanned to the ground, west one collapsed
    bone(a, "WhiteStone", [(X + 4, -6, 27), (X + 20, -14, 40), (X + 32, -18, 48)], [2.8, 2.4, 2.2], 8)
    bone(a, "WhiteStone", [(X + 32, -18, 48), (X + 38, -6, 52), (X + 42, 4, 52)], [2.2, 1.9, 1.7], 8)
    for tip in ((370, -40, 1), (380, -6, 1), (374, 30, 1), (358, 62, 1)):
        mid = ((X + 42 + tip[0]) / 2 + 3, (4 + tip[1]) / 2, 34)
        bone(a, "WhiteStone", [(X + 42, 4, 52), mid, tip], [2.1, 1.5, 0.6], 6)
        a.ico("WhiteStone", mid, 2.2, 1)
    bone(a, "WhiteStone", [(X - 4, -6, 26), (X - 20, -14, 12), (X - 34, -6, 3), (X - 48, 4, 2.4)], [2.6, 2.2, 2.0, 1.6], 8)
    for tip in ((X - 66, -32, 0.8), (X - 72, 2, 0.8), (X - 64, 36, 0.8)):
        bone(a, "WhiteStone", [(X - 48, 4, 2.4), ((X - 48 + tip[0]) / 2, (4 + tip[1]) / 2, 2.2), tip], [1.3, 1.0, 0.4], 6)
    out += a.finish()

    return out, "AshKeep_Basalt", [("gate", (0, -150, PZ + 22), 170, 10, 25), ("forge", (0, 10, 70), 320, 28, 35),
                                   ("skeleton", (X + 10, 10, 18), 170, 30, 250), ("viaduct", (0, -200, 14), 210, 8, 75)]


# ---------------------------------------------------------------- Starlight Abyss
def shard(a, suf, c, r, h, tilt=0.0, az=0.0, segs=6):
    """Hexagonal crystal (prism ending in a point) on base centre c, tilted by `tilt` toward azimuth az."""
    lathe_rot(a, suf, c, [(r, -1.0), (r, h * 0.72), (0, h)], segs, Matrix.Rotation(az, 3, 'Z') @ Matrix.Rotation(tilt, 3, 'Y'))


def cluster(a, c, n, size, seed, suf="Crystal"):
    """Crystal growth: one upright shard ringed by n shorter ones leaning outward."""
    rng = random.Random(seed)
    shard(a, suf, c, size * 0.5, size * 2.6)
    for k in range(n):
        az = TAU * k / n + rng.uniform(-0.3, 0.3)
        d = size * rng.uniform(0.35, 0.6)
        shard(a, suf, (c[0] + d * math.cos(az), c[1] + d * math.sin(az), c[2]), size * rng.uniform(0.22, 0.38),
              size * rng.uniform(1.0, 1.9), rng.uniform(0.35, 0.75), az)


def chain(a, suf, p0, p1, pitch=3.2, r=1.0, t=0.4):
    """Chain of interlocking links from p0 to p1: each link a stadium loop of triangular section, alternate links
    turned 90 degrees about the chain axis."""
    p0, p1 = V(p0), V(p1)
    d = p1 - p0
    L = d.length
    d.normalize()
    u = d.cross(V((0, 0, 1)) if abs(d.z) < 0.9 else V((1, 0, 0))).normalized()
    w = d.cross(u)
    hl = pitch * 0.62
    for i in range(max(1, int(L / pitch)) + 1):
        c = p0 + d * min(L, pitch * i)
        s = u if i % 2 == 0 else w
        b = d.cross(s)
        rings = []
        for k in range(6):
            th = TAU * k / 6
            pos = c + d * (hl * math.cos(th)) + s * (r * math.sin(th))
            n = (d * (math.cos(th) / hl) + s * (math.sin(th) / r)).normalized()
            rings.append([pos + n * x + b * z for x, z in ((t, 0), (-t * 0.5, t * 0.87), (-t * 0.5, -t * 0.87))])
        bm = a.bm(suf)
        geo._loft(bm, rings, True, True)
        geo._done(bm)
        a.commit(suf)


def fall(a, x0, y, z0, s, z1=0.6, w0=8.0, w1=11.0, t=1.2):
    """Water sheet pouring off a broken channel end at x0 (s = +1 east, -1 west) from z0 down to z1, widening."""
    pts = []
    for dz in (0, 0.5, 1.5, 3, 5, 8, 12, 18, 26, 36, 48, 62, 80):
        if dz >= z0 - z1:
            break
        pts.append(V((x0 + s * min(11.0, 3.2 * math.sqrt(dz)), y, z0 - dz)))
    pts.append(V((x0 + s * min(11.0, 3.2 * math.sqrt(z0 - z1)), y, z1)))
    rings = []
    for i, p in enumerate(pts):
        tg = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = V((tg.z, 0, -tg.x)) * s
        w = w0 + (w1 - w0) * (z0 - p.z) / (z0 - z1)
        rings.append([p + n * (sa * t / 2) + V((0, sb * w / 2, 0)) for sa, sb in ((-1, -1), (-1, 1), (1, 1), (1, -1))])
    bm = a.bm("Water")
    geo._loft(bm, rings)
    geo._done(bm)
    a.commit("Water")


def abyss():
    """Starlight Abyss floor (the game sets it at Y -600; the mesh sits on ground 0). A round rune dais (deck top z 6,
    r 52) on three ring steps, a kerb ring open at the four compass points, four crystal pylons and a floating star
    crystal in two rune orbits. South (-Y) the well-elevator arrives in a stone collar under an iron headframe 84 high
    with a sheave wheel, a counterweight and chains that climb the shaft; the lift car (DeckAbyLift, its own object so
    the game can move it) stops level with the landing and path (DeckAbyPath) that run north to the dais. North at
    y 140 the ruins of a two-tier aqueduct cross from cavern wall to cavern wall with a water channel on top; two bays
    have collapsed, the water pours off the broken ends into pools, crystals grow on the stumps. Stalagmites and crystal
    clusters frame the floor. Walkable: DeckAbyDais, DeckAbyPath, DeckAbyLift."""
    out = []
    rng = random.Random(23)
    DZ, DR = 6.0, 52.0
    LY = -110.0

    # dais: three ring steps, marble deck, kerb ring open at N/E/S/W, gap posts, four crystal pylons
    a = Asset("AbyDais")
    for k, r in enumerate((64, 60, 56)):
        slab(a, "Stone", ngon(r, 48), -1, 1.5 * (k + 1))
    g = math.asin(9 / DR)
    for q in range(4):
        path = arc((0, 0), DR, q * math.pi / 2 + g, (q + 1) * math.pi / 2 - g, 10, DZ)
        kerb(a, "Stone", path, -2.4, 0, 3.0)
        _sw(a, "Rune", path, [(-1.6, 2.9), (-0.8, 2.9), (-0.8, 3.15), (-1.6, 3.15)])
        for ang in (q * math.pi / 2 + g, (q + 1) * math.pi / 2 - g):
            px, py = (DR - 1.2) * math.cos(ang), (DR - 1.2) * math.sin(ang)
            frustum(a, "Stone", (px, py), (3.6, 3.6), (2.8, 2.8), DZ, DZ + 8, ang)
            shard(a, "Crystal", (px, py, DZ + 8), 1.0, 5.5)
        ang = math.pi / 4 + q * math.pi / 2
        px, py = 60 * math.cos(ang), 60 * math.sin(ang)
        frustum(a, "DarkStone", (px, py), (11, 11), (8.5, 8.5), -1, 9, ang)
        frustum(a, "Stone", (px, py), (6.4, 6.4), (4.6, 4.6), 9, 34, ang)
        frustum(a, "DarkStone", (px, py), (8, 8), (7.2, 7.2), 34, 36.5, ang)
        for j in range(4):
            phi = ang + j * math.pi / 2
            a.box("Rune", (px + 2.7 * math.cos(phi), py + 2.7 * math.sin(phi), 21.5), (0.8, 1.0, 18), bevel=0, rz=phi)
            cd = V((math.cos(phi + math.pi / 4), math.sin(phi + math.pi / 4), 0))
            horn(a, "Stone", (px + 4.4 * cd.x, py + 4.4 * cd.y, 36), -cd, (0, 0, 1), 10, 1.2, seed=q * 4 + j)
        shard(a, "Crystal", (px, py, 35.5), 2.6, 19)
    out += a.finish()
    a = Asset("DeckAbyDais")
    slab(a, "Marble", ngon(DR, 48), -1, DZ)
    DECKS.append((a.name, 2 * DR - 4.8, 0.0))
    out += a.finish()

    # runes on the deck, star sigil, floating star crystal in two tilted orbits, starlight motes
    a = Asset("AbyStar")
    for r in (21, 36):
        kerb(a, "Rune", [V((x, y, DZ)) for x, y in ngon(r, 48)], -0.8, 0.8, 0.12, closed=True)
    for k in range(8):
        ang = TAU * k / 8 + math.pi / 8
        a.box("Rune", (28.5 * math.cos(ang), 28.5 * math.sin(ang), DZ), (13, 1.0, 0.4), bevel=0, rz=ang)
    slab(a, "Rune", [((15 if k % 2 == 0 else 6.5) * math.cos(TAU * k / 16 + math.pi / 2),
                      (15 if k % 2 == 0 else 6.5) * math.sin(TAU * k / 16 + math.pi / 2)) for k in range(16)], DZ - 0.4, DZ + 0.15)
    geo.lathe(a, "Crystal", (0, 0, DZ + 18), [(0, 0), (4.8, 9), (0, 25)], 6)
    for rot in (Matrix.Rotation(0.45, 3, 'X'), Matrix.Rotation(-0.5, 3, 'Y') @ Matrix.Rotation(0.2, 3, 'X')):
        lathe_rot(a, "Rune", (0, 0, DZ + 27), [(10.6, -0.35), (11.4, -0.35), (11.4, 0.35), (10.6, 0.35)], 28, rot, closed=True)
    for k in range(16):
        ang, r = rng.uniform(0, TAU), rng.uniform(14, 48)
        a.ico("Glow", (r * math.cos(ang), r * math.sin(ang), rng.uniform(20, 52)), rng.uniform(0.6, 1.1), 1)
    out += a.finish()

    # well collar with its north opening, iron headframe, sheave wheel, counterweight, chains up the shaft
    a = Asset("AbyWell")
    gw = math.asin(11 / 26)
    path = arc((0, LY), 26, math.pi / 2 + gw, math.pi / 2 + TAU - gw, 28, 0)
    kerb(a, "DarkStone", path, -0.6, 4.8, 1.4)
    kerb(a, "Stone", path, 0, 4, 6)
    _sw(a, "Stone", path, [(-0.5, 6), (4.5, 6), (4.5, 7.2), (-0.5, 7.2)])
    _sw(a, "Rune", path, [(3.9, 3.0), (4.3, 3.0), (4.3, 4.1), (3.9, 4.1)])
    corners = [(1, 1), (-1, 1), (-1, -1), (1, -1)]
    legs = []
    for sx, sy in corners:
        b0, b1 = V((sx * 20, LY + sy * 20, 11)), V((sx * 10, LY + sy * 10, 84))
        legs.append((b0, b1))
        frustum(a, "DarkStone", (b0.x, b0.y), (7, 7), (5, 5), 6.5, 12, math.pi / 4)
        bone(a, "Iron", [b0, b1], [1.7, 1.2], 6)

    def at(i, z):
        b0, b1 = legs[i]
        return b0.lerp(b1, (z - 11) / 73)

    levels = (11, 30, 52, 72)
    for i in range(4):
        j = (i + 1) % 4
        for z in levels[1:]:
            bone(a, "Iron", [at(i, z), at(j, z)], [0.8, 0.8], 5)
        for z0, z1 in zip(levels, levels[1:]):
            if i == 0 and z0 == 11:  # north face, lowest level: left open over the path
                continue
            bone(a, "Iron", [at(i, z0 + 1), at(j, z1 - 1)], [0.6, 0.6], 4)
            bone(a, "Iron", [at(j, z0 + 1), at(i, z1 - 1)], [0.6, 0.6], 4)
    for s in (-1, 1):
        a.box("Iron", (0, LY + s * 10, 84), (22, 1.8, 1.8), bevel=0)
        a.box("Iron", (s * 10, LY, 84), (1.8, 22, 1.8), bevel=0)
        a.box("Iron", (0, LY + s * 10.2, 89.5), (2.4, 1.6, 11), bevel=0)
        a.cyl("Iron", (0, LY + s * 10.2 - 1, 95), 2.0, 2.0, 2, 10, rx=-math.pi / 2)
    WZ = 95.0
    lathe_rot(a, "Iron", (0, LY, WZ), [(6.6, -1), (8, -1), (8, 1), (6.6, 1)], 24, Matrix.Rotation(math.pi / 2, 3, 'X'), closed=True)
    a.cyl("Iron", (0, LY - 11, WZ), 1.2, 1.2, 22, 10, rx=-math.pi / 2)
    a.cyl("Iron", (0, LY - 1.5, WZ), 2.4, 2.4, 3, 10, rx=-math.pi / 2)
    for k in range(6):
        th = TAU * k / 6
        a.box("Iron", (3.6 * math.cos(th), LY, WZ + 3.6 * math.sin(th)), (6.6, 1.0, 1.0), bevel=0, ry=-th)
    for k in range(20):
        th = TAU * (k + 0.5) / 20
        a.box("Iron", (8.5 * math.cos(th), LY, WZ + 8.5 * math.sin(th)), (1.4, 2.4, 1.4), bevel=0, ry=-th)
    for sx, sy in corners:
        shard(a, "Crystal", (sx * 10, LY + sy * 10, 85), 1.1, 6)
        chain(a, "Iron", (sx * 10, LY + sy * 10, 85.5), (sx * 7, LY + sy * 7, 190))
    chain(a, "Iron", (0, LY, 29), (-8, LY, WZ))
    chain(a, "Iron", (8, LY, WZ), (8, LY, 45))
    frustum(a, "Iron", (8, LY), (4.4, 4.4), (5.4, 5.4), 33, 45)
    a.box("Iron", (8, LY, 31.5), (4.6, 4.6, 3), bevel=0)
    out += a.finish()

    # landing inside the collar plus the path north to the dais steps
    a = Asset("DeckAbyPath")
    slab(a, "Stone", ngon(25.6, 32, c=(0, LY)), -1, 0.6)
    deck(a, "Stone", [V((0, LY + 23, 0.6)), V((0, -62, 0.6))], 18, kw=1.6, kh=2.4, ksuf="DarkStone")
    out += a.finish()

    # lift car: wooden floor, iron rails and corner posts, open north; bridle chains to a shackle
    a = Asset("DeckAbyLift")
    deck(a, "Wood", [V((0, LY - 10, 0.8)), V((0, LY + 10, 0.8))], 18, t=2.0, kw=1.4, kh=3.4, ksuf="Iron")
    a.box("Iron", (0, LY - 10.6, 2.4), (20.8, 1.2, 3.4), bevel=0)
    for sx, sy in corners:
        a.cyl("Iron", (sx * 9.7, LY + sy * 9.7, 0.8), 0.7, 0.7, 14.6, 8)
        chain(a, "Iron", (sx * 9.7, LY + sy * 9.7, 15.4), (0, LY, 28), pitch=2.6, r=0.8, t=0.32)
    for s in (-1, 1):
        a.box("Iron", (0, LY + s * 9.7, 15.4), (20.8, 1.0, 1.0), bevel=0)
        a.box("Iron", (s * 9.7, LY, 15.4), (1.0, 20.8, 1.0), bevel=0)
    a.ico("Iron", (0, LY, 28.6), 1.6, 1)
    out += a.finish()

    # aqueduct ruins at y 140: piers every 40, two arcaded tiers, channel on top; bays 4-5 and 10-11 collapsed
    AQY = 140.0
    xs = [-300.0 + 40 * k for k in range(16)]
    gone = {4, 5, 10, 11}
    stumps = {5: 22.0, 11: 14.0}
    a = Asset("AbyAqueduct")
    for k, x in enumerate(xs):
        frustum(a, "DarkStone", (x, AQY), (14, 20), (12, 18), -1, 3)
        if k in stumps:
            h = stumps[k]
            frustum(a, "DarkStone", (x, AQY), (10, 16), (10 - 2 * h / 27, 16 - 2 * h / 27), 3, h)
            rock(a, "DarkStone", (x, AQY, h), 1, scale=(4.6, 7.4, 2.8), sub=1, amp=0.35, seed=60 + k)
            continue
        frustum(a, "DarkStone", (x, AQY), (10, 16), (8, 14), 3, 30)
        frustum(a, "DarkStone", (x, AQY), (8, 14), (8, 14), 30, 46)
        frustum(a, "DarkStone", (x, AQY), (7, 12), (6.5, 11.5), 46.5, 58)
        frustum(a, "DarkStone", (x, AQY), (6.5, 11.5), (6.5, 11.5), 58, 72)
    for b in range(15):
        if b in gone:
            continue
        xm = (xs[b] + xs[b + 1]) / 2
        arcade(a, "DarkStone", (xm, AQY, 30), 32, 16, 14, 46, 3.2, rz=math.pi / 2)
        arcade(a, "DarkStone", (xm, AQY, 58), 33.5, 12, 11.5, 72, 2.6, rz=math.pi / 2)
    runs = [(xs[0] - 16, xs[4] + 3.25), (xs[6] - 3.25, xs[10] + 3.25), (xs[12] - 3.25, xs[15] + 16)]
    for x0, x1 in runs:
        top = [V((x0, AQY, 72)), V((x1, AQY, 72))]
        mid = [V((max(x0, xs[0] - 5), AQY, 46)), V((min(x1, xs[15] + 5), AQY, 46))]
        _sw(a, "Stone", top, [(-7, -1.8), (7, -1.8), (7, 0), (-7, 0)])
        kerb(a, "Stone", top, -6.5, -4, 5)
        kerb(a, "Stone", top, 4, 6.5, 5)
        _sw(a, "Water", top, [(-4, -0.3), (4, -0.3), (4, 3.4), (-4, 3.4)])
        _sw(a, "Stone", mid, [(-8.4, -1.6), (8.4, -1.6), (8.4, 0.8), (-8.4, 0.8)])
    for x, s in ((runs[0][1], 1), (runs[1][0], -1), (runs[1][1], 1), (runs[2][0], -1)):
        rock(a, "DarkStone", (x, AQY, 73.5), 1, scale=(2.4, 7.6, 3.8), sub=1, amp=0.35, seed=int(x))
        fall(a, x + s * 1.5, AQY, 75.2, s)
    for k in (5, 11):  # pools in the collapsed bays, broken stone rims, rubble
        cx = xs[k]
        slab(a, "Water", [(cx + 37 * math.cos(TAU * i / 32), AQY + 25 * math.sin(TAU * i / 32)) for i in range(32)], -1, 0.8)
        rim = [V((cx + 37 * math.cos(TAU * i / 32), AQY + 25 * math.sin(TAU * i / 32), 0)) for i in range(33)]
        for i0, i1 in ((1, 9), (11, 20), (22, 31)):
            kerb(a, "Stone", rim[i0:i1 + 1], 0, 3, 1.8)
        for j in range(10):
            ang, r = rng.uniform(0, TAU), rng.uniform(0.75, 1.15)
            rock(a, "DarkStone", (cx + 37 * r * math.cos(ang), AQY + 25 * r * math.sin(ang), 0.6), 1,
                 scale=(rng.uniform(3, 6.5), rng.uniform(2.5, 5), rng.uniform(1.8, 3.6)), sub=1, amp=0.3, seed=70 + k * 10 + j,
                 rz=rng.uniform(0, TAU))
    out += a.finish()

    # crystal growths on the ruins, cavern walls the aqueduct runs into, stalagmites and crystal clusters
    a = Asset("AbyCrystals")
    cluster(a, (xs[5], AQY, stumps[5] + 1.5), 6, 6, 1)
    cluster(a, (xs[11], AQY, stumps[11] + 1.5), 5, 5, 2)
    for x, s in ((runs[0][1], 1), (runs[1][0], -1), (runs[1][1], 1), (runs[2][0], -1)):
        cluster(a, (x - s * 4, AQY + 5.2, 77), 3, 2.2, int(x) + 3)
    for k, sy in ((2, -1), (8, 1), (13, -1)):
        for j in range(3):
            shard(a, "Crystal", (xs[k] + 2 * (j - 1), AQY + sy * 6.6, 16 + 5 * j), 1.4 - 0.2 * j, 9 - j, 1.15, sy * math.pi / 2 + 0.3 * (j - 1))
    placed = 0
    while placed < 9:
        ang, r = rng.uniform(0, TAU), rng.uniform(85, 260)
        x, y = r * math.cos(ang), r * math.sin(ang)
        if abs(y - AQY) < 34 or math.hypot(x, y - LY) < 48 or (abs(x) < 26 and LY < y < 0):
            continue
        placed += 1
        cluster(a, (x, y, 0), rng.randint(4, 7), rng.uniform(3, 6.5), 20 + placed)
    out += a.finish()
    a = Asset("AbyCavern")
    for s in (-1, 1):
        rock(a, "Rock", (s * 322, AQY + s * 6, 0), 1, scale=(36, 50, 118), sub=4, amp=0.34, seed=s + 5, floor=-2)
        ico_spire(a, "Rock", (s * 316, AQY - 30, 0), 16, 70, segs=6, rings=6, notch=0.3, seed=s + 9)
    placed = 0
    while placed < 24:
        ang, r = rng.uniform(0, TAU), rng.uniform(180, 330)
        x, y = r * math.cos(ang), r * math.sin(ang)
        if abs(y - AQY) < 36 or math.hypot(x, y - LY) < 52 or abs(x) > 300:
            continue
        placed += 1
        h = rng.uniform(22, 75)
        ico_spire(a, "Rock", (x, y, -1), h * 0.22, h, segs=6, rings=6, notch=0.3, seed=40 + placed)
        rock(a, "Rock", (x, y, 0), 1, scale=(h * 0.32, h * 0.28, h * 0.14), sub=2, amp=0.4, seed=40 + placed, floor=-1,
             rz=rng.uniform(0, TAU))
        if placed % 3 == 0:
            ico_spire(a, "Rock", (x + 9, y + 4, -1), h * 0.12, h * 0.5, segs=6, rings=4, notch=0.3, seed=80 + placed)
    out += a.finish()

    return out, "DeckAbyDais_Marble", [("dais", (0, 0, 12), 150, 28, 30), ("lift", (0, -100, 40), 170, 14, 160),
                                       ("aqueduct", (0, 140, 38), 360, 10, 38), ("falls", (-100, 140, 34), 140, 12, 330)]
# ---------------------------------------------------------------- Sky islands
def outline(c, R, seed, n=64):
    """Counter-clockwise noisy island outline [(x, y)] around c and its radius-by-angle function."""
    def rad(th):
        p = V((math.cos(th), math.sin(th), seed * 0.37))
        return R * (1 + 0.08 * noise.noise(p * 1.3 + V((seed, 0, 0))) + 0.04 * noise.noise(p * 3.1 + V((0, seed, 0))))
    return [(c[0] + rad(TAU * k / n) * math.cos(TAU * k / n), c[1] + rad(TAU * k / n) * math.sin(TAU * k / n))
            for k in range(n)], rad


def floater(a, suf, poly, z1, depth, seed, rows=16, step=6.0, amp=6.0, tip=(0.0, 0.0)):
    """Floating-island underside: the outline lofted down from z1 in noisy rings that pull in to a point `depth`
    below (shifted by tip): cliff-steep under the rim, a spike at the bottom."""
    pts = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        p, q = V((p[0], p[1], 0)), V((q[0], q[1], 0))
        n = max(1, round((q - p).length / step))
        pts += [p.lerp(q, i / n) for i in range(n)]
    N = len(pts)
    cen = sum(pts, V((0, 0, 0))) / N
    nrm = [V(((pts[(i + 1) % N] - pts[i - 1]).normalized().y, -(pts[(i + 1) % N] - pts[i - 1]).normalized().x, 0)) for i in range(N)]
    off = V((seed * 3.7, seed * 1.9, seed * 5.3))
    rng = random.Random(seed)
    band = [1.0] + [rng.uniform(0.86, 1.0) for _ in range(rows)]  # whole-ring insets read as rock strata
    rings = []
    for r in range(rows + 1):
        t = r / rows
        s = math.cos(t * math.pi / 2) ** 1.4 * band[r]
        ring = []
        for p, nv in zip(pts, nrm):
            z = z1 - depth * t + (0 if r in (0, rows) else 2.0 * noise.noise(p * 0.05 + off))
            w = cen + (p - cen) * s + V((tip[0], tip[1], 0)) * t * t + V((0, 0, z))
            nz = noise.noise(w * 0.03 + off) + 0.5 * noise.noise(w * 0.09 + off * 1.7)
            o = 0.6 + amp * 0.1 * (nz + 1.0) if r == 0 else min(s * amp * (nz - 0.2), (1 - s) * (p - cen).length * 0.6)
            ring.append(w + nv * o)
        rings.append(ring)
    bm = a.bm(suf)
    geo._loft(bm, rings)
    geo._done(bm)
    a.commit(suf)


def runs(ok):
    """Cyclic runs of True flags as index lists, in order; None when every flag is True."""
    if all(ok):
        return None
    n, start = len(ok), ok.index(False)
    out, cur = [], []
    for j in range(1, n + 1):
        i = (start + j) % n
        if ok[i]:
            cur.append(i)
        elif cur:
            out.append(cur)
            cur = []
    return out + ([cur] if cur else [])


def island(key, c, R, top, depth, seed, gaps=(), deck=True, rows=16, tip=(0.0, 0.0)):
    """Floating island SkyIsl<key>: rock underside, grass top (its own DeckSkyIsl<key> asset when walkable) with a
    stone rim kerb broken by `gaps` [(angle, half-width)] and posts at each break. Returns (objects, radius fn)."""
    poly, rad = outline(c, R, seed)
    ar = Asset("SkyIsl" + key)
    floater(ar, "Rock", poly, top - 0.8, depth, seed, rows, amp=R * 0.12, tip=tip)
    rng = random.Random(seed)
    for j in range(2 if R < 50 else 3):  # secondary hanging spikes out of the lower body
        ang, rr = TAU * j / 3 + rng.uniform(-0.5, 0.5), R * rng.uniform(0.55, 0.68)
        rock(ar, "Rock", (c[0] + rr * math.cos(ang), c[1] + rr * math.sin(ang), top - depth * 0.32), 1,
             scale=(R * 0.17, R * 0.15, R * 0.2), sub=2, amp=0.3, seed=seed * 7 + j, bottom=2.2, rz=rng.uniform(0, TAU))
    ad = Asset("DeckSkyIsl" + key) if deck else ar
    slab(ad, "Grass", poly, top - 2.5, top)
    n = 96
    hws = [(g, math.asin(min(0.9, hw / R))) for g, hw in gaps]
    ok = [all(abs((TAU * k / n - g + math.pi) % TAU - math.pi) > h for g, h in hws) for k in range(n)]

    def P(k, inset=0.0):
        th = TAU * k / n
        return V((c[0] + (rad(th) - inset) * math.cos(th), c[1] + (rad(th) - inset) * math.sin(th), top))
    rr = runs(ok)
    if rr is None:
        kerb(ad, "Stone", [P(k) for k in range(n)], -2.4, 0, 2.2, closed=True)
    for run in rr or []:
        if len(run) >= 2:
            kerb(ad, "Stone", [P(k) for k in run], -2.4, 0, 2.2)
        for k in (run[0], run[-1]):
            q = P(k, 1.2)
            frustum(ad, "Stone", (q.x, q.y), (3.8, 3.8), (3.0, 3.0), top - 0.5, top + 4.2, TAU * k / n)
    if deck:
        DECKS.append((ad.name, 2 * R * 0.8, 0.0))
    return ar.finish() + (ad.finish() if deck else []), rad


def feather(a, suf, pts, widths, th):
    """Flat diamond-section blade through pts (half-widths `widths`, broad faces toward +-Y): stone wing feathers."""
    pts = [V(p) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        tg = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        sd = tg.cross(V((0, 1, 0))).normalized()
        w, t = widths[i], th * widths[i] / max(widths)
        rings.append([p + sd * w, p + V((0, t, 0)), p - sd * w, p - V((0, t, 0))])
    bm = a.bm(suf)
    geo._loft(bm, rings)
    geo._done(bm)
    a.commit(suf)


def tome_bridge(ad, ax, ai, p0, p1, W=20.0, seed=0, cover="Cloth"):
    """Giant open tome laid as a bridge from p0 to p1. The page spread is the walkway (deck asset ad): three stacked
    leaves whose outer edges curl up into kerbs W apart. Under it (asset ax) the stone covers with gold edge trims and
    corners, a rounded spine with gold bands, gold clasp bands over the curls, a red ribbon in the gutter; ink lines
    on the pages (asset ai)."""
    rng = random.Random(seed)
    p0, p1 = V(p0), V(p1)
    d = p1 - p0
    L, dn = d.length, d.normalized()
    yaw, pitch = math.atan2(d.y, d.x), math.atan2(d.z, d.xy.length)
    u = V((math.sin(yaw), -math.cos(yaw), 0))  # right of travel
    hw = W / 2 + 2.2
    path = [p0, p1]
    _sw(ad, "Paper", path, [(-hw, -0.76), (hw, -0.76), (hw, 0), (1.6, 0), (0, -0.7), (-1.6, 0), (-hw, 0)])  # gutter groove
    for i in range(1, 5):
        ins = 0.3 if i % 2 else 0.0
        _sw(ad, "Paper", path, [(-hw + ins, -0.76 * (i + 1)), (hw - ins, -0.76 * (i + 1)), (hw - ins, -0.76 * i), (-hw + ins, -0.76 * i)])
    curl = [(W / 2, -0.3), (hw, -0.3), (hw, 1.7), (hw - 0.7, 2.3), (W / 2 + 0.9, 1.9)]
    _sw(ad, "Paper", path, curl)
    _sw(ad, "Paper", path, [(-x, z) for x, z in reversed(curl)])
    DECKS.append((ad.name, W, math.degrees(abs(pitch))))

    cp = [p0 - dn * 1.6, p1 + dn * 1.6]
    _sw(ax, cover, cp, [(-hw - 2.0, -6.6), (hw + 2.0, -6.6), (hw + 2.0, -3.8), (-hw - 2.0, -3.8)])
    for sg in (1, -1):
        prof = [(hw + 0.9, -4.1), (hw + 2.3, -4.1), (hw + 2.3, -3.3), (hw + 0.9, -3.3)]
        _sw(ax, "Gold", cp, prof if sg > 0 else [(-x, z) for x, z in reversed(prof)])
    _sw(ax, cover, cp, [(4.5 * math.cos(math.pi * (1 + k / 8)), -6.6 + 3.2 * math.sin(math.pi * (1 + k / 8))) for k in range(9)])
    s = 7.0
    while s < L - 4:  # spine bands and clasp bands
        q = p0 + dn * s
        _sw(ax, "Gold", [q - dn * 0.9, q + dn * 0.9],
            [(5.1 * math.cos(math.pi * (1 + k / 8)), -6.4 + 3.8 * math.sin(math.pi * (1 + k / 8))) for k in range(9)])
        for sg in (1, -1):
            ax.box("Gold", q + u * (sg * (hw - 0.6)) + V((0, 0, 0.6)), (2.4, 3.2, 3.8), bevel=0, rz=yaw, ry=-pitch)
            ax.box("Gold", q + u * (sg * (hw + 2.4)) + V((0, 0, -3.4)), (2.4, 0.8, 6.0), bevel=0, rz=yaw, ry=-pitch)
            ax.ico("Gold", q + u * (sg * (hw + 3.0)) + V((0, 0, -5.8)), 1.1, 1)
        s += 17.0
    for e in cp:
        for sg in (1, -1):
            inward = -dn if e is cp[1] else dn
            ax.box("Gold", e + inward * 2.0 + u * (sg * (hw + 0.2)) + V((0, 0, -5.2)), (5.0, 5.0, 3.4), bevel=0, rz=yaw, ry=-pitch)
    ax.box("Cloth", p0 + dn * (L / 2) + V((0, 0, -0.45)), (L - 2, 1.6, 0.2), bevel=0, rz=yaw, ry=-pitch)
    for sg in (1, -1):  # ink: paragraphs of lines across each page, a gold initial at each paragraph
        s = 4.0 + rng.uniform(0, 2)
        while s < L - 5:
            for i in range(rng.randint(3, 5)):
                if s >= L - 4:
                    break
                ln = W / 2 - 3.2 if i else W / 2 - 6.0
                ln -= rng.uniform(0, 2.5) if i else 0
                lat = 1.6 + (3.0 if i == 0 else 0) + ln / 2
                ai.box("DarkStone", p0 + dn * s + u * (sg * lat) + V((0, 0, 0.06)), (0.55, ln, 0.12), bevel=0, rz=yaw, ry=-pitch)
                if i == 0:
                    ax.box("Gold", p0 + dn * (s - 0.6) + u * (sg * 2.9) + V((0, 0, 0.08)), (2.2, 2.2, 0.16), bevel=0, rz=yaw, ry=-pitch)
                s += 1.8
            s += 3.4


def tome(a, c, w, d, h, rz, cover):
    """Closed giant book lying flat at c (base centre): cover boards, page block inset on three sides, rounded spine
    on local -x, gold corners and a gold strap over the fore-edge."""
    x, y, z = c
    cs, sn = math.cos(rz), math.sin(rz)

    def at(lx, ly):
        return (x + lx * cs - ly * sn, y + lx * sn + ly * cs)
    frustum(a, cover, (x, y), (w, d), (w, d), z, z + 1.4, rz)
    frustum(a, cover, (x, y), (w, d), (w, d), z + h - 1.4, z + h, rz)
    frustum(a, "Paper", at(0.9, 0), (w - 2.6, d - 2.2), (w - 2.6, d - 2.2), z + 1.4, z + h - 1.4, rz)
    sx, sy = at(-w / 2 + 0.8, -d / 2)
    a.cyl(cover, (sx, sy, z + h / 2), h / 2, h / 2, d, 10, rz=rz, rx=-math.pi / 2)
    for lx in (-1, 1):
        for ly in (-1, 1):
            a.box("Gold", at(lx * (w / 2 - 1.8), ly * (d / 2 - 1.8)) + (z + h - 0.7,), (4.2, 4.2, 1.8), bevel=0, rz=rz)
    a.box("Gold", at(w / 2 + 0.2, 0) + (z + h / 2,), (0.9, 4.0, h + 0.5), bevel=0, rz=rz)


def sky_tree(a, base, h, seed, leaf="Leaf"):
    """Small wind-bent island tree: tapered trunk and four lumpy leaf masses."""
    rng = random.Random(seed)
    b = V(base)
    lean = V((rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), 1)).normalized()
    pts = [b + V((0, 0, -1.5)), b + lean * h * 0.35, b + lean * h * 0.7 + V((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)), b + lean * h]
    bone(a, "Bark", pts, [h * 0.075, h * 0.05, h * 0.035, h * 0.022], 7, 0.12, seed)
    bm = a.bm(leaf)
    top = pts[-1]
    blob(bm, top + V((0, 0, h * 0.06)), h * 0.3, h * 0.28, h * 0.18, 2, 0.3, seed, 0.3)
    for k in range(3):
        ang = TAU * k / 3 + rng.uniform(-0.4, 0.4)
        blob(bm, top + V((math.cos(ang) * h * 0.22, math.sin(ang) * h * 0.22, -h * 0.07)), h * 0.19, h * 0.18, h * 0.13,
             2, 0.3, seed + k + 1, 0.3)
    geo._done(bm)
    a.commit(leaf)


def sky():
    """Sky islands (the game hangs them high above the continent; the mesh keeps island A's grass at z 0). Four
    floating rock islands with grass decks and stone rim kerbs: A (main, centre-south), B west and 20 higher, C east and
    15 lower, D north-east and 40 higher (decorative, not reachable). Two giant open tomes bridge A-B and A-C: their page
    spreads are the walkways, the page edges curl up into kerbs, gold clasps band the curls. On A a winged rift gate
    faces south (-Y): a stone ring 96 across on a cradle, its crystal seal split by a frozen golden tear, bound by an X
    of iron chains with a lock and by chains to four bollards; stone feather wings fan from its sides, a crystal crown
    on top, a heptagram rune sigil on the plaza in front. B carries a stack of five giant tomes, C a ring of broken
    columns round a lectern, D a lone tree; roots hang from the rims, rock shards and loose pages float between.
    Walkable: DeckSkyIslA/B/C, DeckSkyBookW/E, DeckSkyPlaza."""
    out = []
    rng = random.Random(41)
    ISL = {"A": ((15.0, -45.0), 110.0, 0.0, 150.0, 11, (12, -8)), "B": ((-245.0, -125.0), 74.0, 20.0, 110.0, 12, (-6, 10)),
           "C": ((245.0, -105.0), 68.0, -15.0, 100.0, 13, (8, 6)), "D": ((135.0, 155.0), 44.0, 40.0, 80.0, 14, (-4, -5))}
    rads = {k: outline(v[0], v[1], v[4])[1] for k, v in ISL.items()}

    def landing(i, j, inset=3.0):
        ci, cj = V(ISL[i][0] + (0.0,)), V(ISL[j][0] + (0.0,))
        dr = (cj - ci).normalized()
        th = math.atan2(dr.y, dr.x)
        return ci + dr * (rads[i](th) - inset) + V((0, 0, ISL[i][2] + 0.4)), th
    wA, thAW = landing("A", "B")
    wB, thBW = landing("B", "A")
    eA, thAE = landing("A", "C")
    eC, thCE = landing("C", "A")
    gaps = {"A": [(thAW, 16), (thAE, 16)], "B": [(thBW, 16)], "C": [(thCE, 16)], "D": []}
    for k, (c, R, top, depth, seed, tip) in ISL.items():
        objs, _ = island(k, c, R, top, depth, seed, gaps[k], deck=k != "D", rows=20 if k == "A" else 16, tip=tip)
        out += objs

    # tome bridges
    ax, ai = Asset("SkyBooks"), Asset("SkyInk")
    for key, p0, p1, sd, cov in (("W", wA, wB, 3, "Cloth"), ("E", eA, eC, 4, "ClothBlue")):
        ad = Asset("DeckSkyBook" + key)
        tome_bridge(ad, ax, ai, p0, p1, 20.0, sd, cov)
        out += ad.finish()
    out += ax.finish() + ai.finish()

    # plaza, paths and the heptagram sigil on A; path to the tome stack on B and to the lectern on C
    A, B, C, D = (V(ISL[k][0] + (0.0,)) for k in "ABCD")
    PC = A + V((0, 14, 0))
    ap = Asset("DeckSkyPlaza")
    slab(ap, "Paving", ngon(30, 32, c=PC.xy), -0.4, 0.25)
    for p, q, z in ((wA, PC, 0.15), (eA, PC, 0.15), (wB, B + V((4, 8, 0)), 20.15), (eC, C, -14.85)):
        _sw(ap, "Paving", [V((p.x, p.y, z)), V((q.x, q.y, z))], [(-8, -0.55), (8, -0.55), (8, 0), (-8, 0)])
    DECKS.append((ap.name, 48.0, 0.0))
    out += ap.finish()

    # rift gate
    a = Asset("SkyGate")
    G = A + V((0, 52, 0))
    gx, gy, gz = G.x, G.y, 52.0
    RO, RI = 48.0, 40.0
    rx = Matrix.Rotation(math.pi / 2, 3, 'X')  # lathe axis -> -Y: the ring faces south
    lathe_rot(a, "Stone", (gx, gy, gz), [(RI, -5), (RO, -5), (RO, 5), (RI, 5)], 48, rx, closed=True)
    lathe_rot(a, "Stone", (gx, gy, gz), [(RI - 0.8, -6), (RI + 1.6, -6), (RI + 1.6, 6), (RI - 0.8, 6)], 48, rx, closed=True)
    for sg in (1, -1):
        zf = 5.0 * sg
        lathe_rot(a, "Stone", (gx, gy, gz), [(RO - 2.2, zf), (RO + 0.6, zf), (RO + 0.6, zf + sg * 1.2), (RO - 2.2, zf + sg * 1.2)], 48, rx, closed=True)
        lathe_rot(a, "Rune", (gx, gy, gz), [(43.2, zf), (45.0, zf), (45.0, zf + sg * 0.35), (43.2, zf + sg * 0.35)], 48, rx, closed=True)
    for k in range(9):
        phi = math.pi / 2 + k * TAU / 9
        a.box("DarkStone", (gx + 46.5 * math.cos(phi), gy, gz + 46.5 * math.sin(phi)), (11, 13, 7.5), bevel=0, ry=-phi)
        for yf in (-6.6, 6.6):
            a.box("Rune", (gx + 47 * math.cos(phi), gy + yf, gz + 47 * math.sin(phi)), (6, 0.3, 2.4), bevel=0, ry=-phi)
    frustum(a, "Stone", (gx, gy), (9, 9), (6, 6), gz + 51, gz + 57)
    shard(a, "Crystal", (gx, gy, gz + 56.5), 3.4, 22)
    for az in (0.0, math.pi):
        shard(a, "Crystal", (gx, gy, gz + 56), 2.0, 13, 0.5, az)
    frustum(a, "Stone", (gx, gy), (54, 26), (50, 23), -0.5, 2.2)
    frustum(a, "DarkStone", (gx, gy), (44, 20), (34, 16), 2.0, 9.0)
    for sx in (-1, 1):
        cluster(a, (gx + sx * 25, gy - 9, 2.0), 5, 3.6, 60 + sx)
    # crystal seal with a frozen golden tear down the middle, iron lock and chains
    lathe_rot(a, "Crystal", (gx, gy, gz), [(0, -2.8), (RI + 0.6, -0.9), (RI + 0.6, 0.9), (0, 2.8)], 24, rx)
    crack = [(0, 39.5), (-3, 30), (2.5, 22), (-2, 12), (3.5, 2), (-1.5, -8), (2.5, -18), (-2.5, -28), (1, -39.5)]
    for (x0, z0), (x1, z1) in zip(crack, crack[1:]):
        mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
        ht = 2.8 - 1.9 * math.hypot(mx, mz) / 40.6
        a.box("Glow", (gx + mx, gy, gz + mz), (math.hypot(x1 - x0, z1 - z0) + 1.2, 2 * ht + 0.5, 1.4), bevel=0,
              ry=-math.atan2(z1 - z0, x1 - x0))
    for phi, yo in ((math.pi / 4, -7.0), (3 * math.pi / 4, -8.6)):
        pa = V((gx + 44 * math.cos(phi), gy + yo, gz + 44 * math.sin(phi)))
        pb = V((gx - 44 * math.cos(phi), gy + yo, gz - 44 * math.sin(phi)))
        chain(a, "Iron", pa, pb, pitch=4.2, r=1.3, t=0.55)
        for p in (pa, pb):
            a.box("Iron", (p.x, gy - 5.8, p.z), (5.0, 1.8, 5.0), bevel=0, ry=-phi)
    lathe_rot(a, "Iron", (gx, gy - 10.5, gz), [(0, -2.2), (7, -2.2), (7, 2.2), (0, 2.2)], 10, rx)
    lathe_rot(a, "Gold", (gx, gy - 10.5, gz), [(6.6, -2.6), (8.0, -2.6), (8.0, 2.6), (6.6, 2.6)], 20, rx, closed=True)
    lathe_rot(a, "Rune", (gx, gy - 10.5, gz), [(0, 2.1), (3.2, 2.1), (3.2, 2.6), (0, 2.6)], 10, rx)
    for sx in (-1, 1):
        for sy, oy in ((-1, -26), (1, 20)):
            b = V((gx + sx * 50, gy + oy, 0))
            frustum(a, "DarkStone", (b.x, b.y), (7, 7), (5, 5), -0.5, 7.5, math.pi / 4)
            a.cyl("Iron", (b.x, b.y, 7.4), 2.4, 2.2, 1.6, 8)
            phi = -math.pi / 6 if sx > 0 else math.pi + math.pi / 6
            chain(a, "Iron", (gx + 49 * math.cos(phi), gy + sy * 3.0, gz + 49 * math.sin(phi)), (b.x, b.y, 8.6),
                  pitch=4.2, r=1.3, t=0.55)
    # stone wings: an arm from a shoulder on the ring up and out to a wrist; feathers hang from it fanning from
    # down-and-out at the shoulder to up-and-out at the wrist, longest at the wrist; white coverts over the arm
    for sg in (1, -1):
        S = V((gx + sg * 44 * math.cos(RAD(28)), gy + 2.0, gz + 44 * math.sin(RAD(28))))
        Wr = S + V((sg * 30, 3, 34))
        M = S.lerp(Wr, 0.5) + V((sg * 5, 0, -3))

        def arm(u):
            return S * (1 - u) ** 2 + M * 2 * u * (1 - u) + Wr * u * u
        bone(a, "Stone", [S - V((sg * 4, 0, 2)), arm(0.33), arm(0.66), Wr, Wr + V((sg * 5, 1, 5))], [5.0, 4.4, 3.8, 3.0, 0.8], 8, 0.05, 70)
        n = 8
        for k in range(n):
            u = k / (n - 1)
            al, L = RAD(-62 + 102 * u), 30 + 34 * u ** 0.8
            dv = V((sg * math.cos(al), 0, math.sin(al)))
            r0 = arm(u) + V((0, 1.5 + 0.4 * (k % 2), 0))
            feather(a, "Stone", [r0 + dv * (L * t) + V((0, L * 0.06 * t, L * 0.1 * t * t)) for t in (0, 0.3, 0.68, 1.0)],
                    [3.4, 5.2, 3.8, 0.0], 1.4)
        for k in range(6):
            u = (k + 0.3) / 6
            al, L = RAD(-50 + 96 * u), 16 + 12 * u
            dv = V((sg * math.cos(al), 0, math.sin(al)))
            r0 = arm(u) + V((0, -2.2, 0))
            feather(a, "WhiteStone", [r0 + dv * (L * t) for t in (0, 0.4, 0.75, 1.0)], [3.0, 4.2, 3.0, 0.0], 1.2)
    # heptagram sigil on the plaza
    zt = 0.25
    for r in (21, 14):
        kerb(a, "Rune", [V((x, y, zt)) for x, y in ngon(r, 48, c=PC.xy)], -0.6, 0.6, 0.1, closed=True)
    hv = ngon(14, 7, math.pi / 2, PC.xy)
    for k in range(7):
        (x0, y0), (x1, y1) = hv[k], hv[(k + 3) % 7]
        a.box("Rune", ((x0 + x1) / 2, (y0 + y1) / 2, zt + 0.05), (math.hypot(x1 - x0, y1 - y0), 0.9, 0.2), bevel=0,
              rz=math.atan2(y1 - y0, x1 - x0))
    for x, y in ngon(21, 7, math.pi / 2 + math.pi / 7, PC.xy):
        a.cyl("Rune", (x, y, zt - 0.1), 1.6, 1.6, 0.35, 8)
    out += a.finish()

    # ruins: broken columns round the plaza and on C, the lectern on C; the tome stack on B
    a = Asset("SkyRuins")
    for ctr, rr, angs, top, sd in ((PC, 36, (165, 235, 262, 290, 312, 20), 0.0, 1), (C, 27, (30, 85, 125, 215, 265, 315), -15.0, 2)):
        for i, ang in enumerate(angs):
            ang = RAD(ang)
            x, y = ctr.x + rr * math.cos(ang), ctr.y + rr * math.sin(ang)
            frustum(a, "DarkStone", (x, y), (6.4, 6.4), (5.4, 5.4), top - 0.5, top + 1.6, ang)
            whole = i % 3 == 0
            h = 24.0 if whole else rng.uniform(7, 17)
            a.cyl("Stone", (x, y, top + 1.5), 2.4, 2.2, h, 10)
            if whole:
                frustum(a, "Stone", (x, y), (5.0, 5.0), (6.4, 6.4), top + 1.5 + h, top + 3.5 + h, ang)
                a.ico("Glow", (x, y, top + 5.0 + h), 1.4, 1)
            else:
                rock(a, "Rock", (x + 4 * math.cos(ang + 1), y + 4 * math.sin(ang + 1), top), 1, scale=(3.2, 2.4, 1.6),
                     sub=1, amp=0.3, seed=sd * 10 + i, floor=-0.2)
    frustum(a, "Stone", (C.x, C.y), (7, 7), (4.4, 4.4), -15.5, -6.5, 0.3)
    a.box("Stone", (C.x, C.y, -5.6), (12, 9, 1.2), bevel=0, rz=0.3, rx=0.35)
    a.box("Paper", (C.x, C.y + 0.2, -4.75), (10, 7.4, 0.7), bevel=0, rz=0.3, rx=0.35)
    cluster(a, (C.x + 12, C.y - 8, -15), 5, 3.2, 71)
    bx, by = B.x + 4, B.y + 8
    z = 20.0
    for w, d, h, rz, cover in ((44, 32, 8, 0.15, "Stone"), (38, 28, 7.5, -0.35, "ClothBlue"), (33, 25, 7, 0.5, "DarkStone"),
                               (28, 21, 6.5, 0.05, "Cloth"), (23, 17, 6, -0.4, "Stone")):
        tome(a, (bx, by, z), w, d, h, rz, cover)
        z += h
    cluster(a, (bx, by, z), 6, 3.8, 72)
    out += a.finish()

    # trees and hanging roots
    a = Asset("SkyTrees")
    for p, h, sd in (((-70, 40), 26, 1), ((75, 35), 24, 2), ((-82, 18), 22, 3), ((-20, -85), 20, 4), ((40, -80), 21, 10)):
        sky_tree(a, A + V((p[0], p[1], 0)), h, sd)
    for p, h, sd in (((-40, 30), 22, 5), ((35, -35), 19, 6)):
        sky_tree(a, B + V((p[0], p[1], 20)), h, sd)
    for p, h, sd in (((-26, -40), 20, 7), ((28, 34), 18, 8)):
        sky_tree(a, C + V((p[0], p[1], -15)), h, sd)
    sky_tree(a, D + V((4, 2, 40)), 34, 9, "LeafGold")
    for k, (c, R, top, depth, seed, tip) in ISL.items():
        nroot = {"A": 14, "B": 9, "C": 9, "D": 7}[k]
        for j in range(nroot):
            th = TAU * (j + rng.uniform(-0.3, 0.3)) / nroot
            if any(abs((th - g + math.pi) % TAU - math.pi) < 0.35 for g, _ in gaps[k]):
                continue
            o = V((math.cos(th), math.sin(th), 0))
            p = V(c + (top - 1.5,)) + o * (rads[k](th) + 2.0)
            Lr = rng.uniform(18, 42)
            pts = [p - o * 3 + V((0, 0, 1.0)), p, p + o * 1.5 + V((0, 0, -Lr * 0.3)),
                   p + o * 1.0 + V((rng.uniform(-2, 2), rng.uniform(-2, 2), -Lr * 0.65)), p + V((rng.uniform(-3, 3), rng.uniform(-3, 3), -Lr))]
            bone(a, "Bark", pts, [2.6, 2.2, 1.6, 0.9, 0.2], 6, 0.15, 90 + j)
    out += a.finish()

    # floating shards of rock (some crystal-crowned) and loose pages
    a = Asset("SkyDebris")
    segs = [(wA, wB), (eA, eC)]

    def seg_d(p, s0, s1):
        v = (s1 - s0).xy
        t = max(0.0, min(1.0, (p.xy - s0.xy).dot(v) / v.length_squared))
        return (p.xy - (s0.xy + v * t)).length
    placed = tries = 0
    while placed < 18 and tries < 2000:
        tries += 1
        k = rng.choice("AABBCCD")
        c, R, top = ISL[k][0], ISL[k][1], ISL[k][2]
        ang, dist = rng.uniform(0, TAU), R + rng.uniform(16, 60)
        p = V((c[0] + dist * math.cos(ang), c[1] + dist * math.sin(ang), top + rng.uniform(-45, 35)))
        if any((p.xy - V(v[0])).length < v[1] + 12 for v in ISL.values()) or min(seg_d(p, *s) for s in segs) < 40:
            continue
        if (p.xy - G.xy).length < 110 and p.z > 20:  # keep clear of the gate wings
            continue
        placed += 1
        r = rng.uniform(4, 11)
        rock(a, "Rock", p, 1, scale=(r, r * rng.uniform(0.7, 1.1), r * 0.8), sub=2 if r < 7 else 3, amp=0.35, seed=100 + placed,
             top=r * 0.25, bottom=1.5, rz=rng.uniform(0, TAU))
        if placed % 3 == 0:
            cluster(a, (p.x, p.y, p.z + r * 0.2 - 0.6), 4, r * 0.3, 300 + placed)
    for i in range(12):
        s0, s1 = segs[i % 2]
        q = s0.lerp(s1, rng.uniform(0.15, 0.85))
        side = rng.choice((-1, 1)) * rng.uniform(18, 38)
        dr = (s1 - s0).normalized()
        a.box("Paper", q + V((-dr.y * side, dr.x * side, rng.uniform(6, 30))), (5.5, 7.5, 0.25), bevel=0,
              rz=rng.uniform(0, TAU), rx=rng.uniform(-0.6, 0.6), ry=rng.uniform(-0.6, 0.6))
    out += a.finish()

    mW, mE = (wA + wB) / 2, (eA + eC) / 2
    return out, "DeckSkyIslA_Grass", [("gate", (G.x, G.y, 55), 230, 8, 0), ("bookW", tuple(mW), 120, 16, 197),
                                      ("pages", tuple(mE), 85, 22, 255), ("stack", (B.x, B.y, 32), 120, 14, 40),
                                      ("under", (A.x, A.y + 25, -50), 560, -8, 30), ("ruinsC", (C.x, C.y, 0), 130, 22, 60)]

# ---------------------------------------------------------------- main
BUILDERS = {"tree": worldtree, "solarian": solarian, "noctis": noctis, "cinder": cinder, "abyss": abyss, "sky": sky, "castle": castle, "waterfall": waterfall, "glass": glass}

if __name__ == "__main__":
    reset()
    res = BUILDERS[LM]()
    objs, ref, extra = res if isinstance(res, tuple) else (res, res[0].name, [])
    objs = finalize(objs)
    names = {o.name for o in objs}
    if ref not in names:  # the reference mesh was split: take its first part
        asset, suf = ref.rsplit("_", 1)
        ref = sorted(n for n in names if n.startswith(asset) and n.endswith("_" + suf))[0]
    fails = check(objs) + gates(objs)
    luau(LM, objs, ref)
    for o in objs:
        o.select_set(False)
    shots(LM, objs, extra)
    if not fails:  # renders first; a landmark that fails a check is not exported
        export_glb(objs, f"lm_{LM}.glb")
    sys.exit(1 if fails else 0)

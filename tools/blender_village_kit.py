"""Sanctuary Village kit (track B): five enterable buildings, townhouses, terrace pieces and props for the hillside
castle-town hub, built headless in Blender.
Run: blender -b --python tools/blender_village_kit.py -- buildings|houses|terrace|props|all [AssetName]
1 Blender unit = 1 stud, Z up, front = +Y (Roblox local -Z), every asset's origin at its base centre, assets in a row
along x. Writes art/export/village_<group>.glb, renders art/renders/sanct_village_<asset>.png (front | side | 45
degrees, plus an interior cutaway panel for enterable buildings), prints the triangles per mesh and the Luau KitSpec
origin table for tools/world/MapBuilder/HubHeroKit.luau, and merges tools/world/MapBuilder/VillageCollision.json.
VILLAGE_LIGHT=1 (opt-in light build): finish() skips the Bevel modifier (the modelled chamfers stay) and Decimates
(ratio >= LIGHT_MIN_RATIO, UVs kept) any mesh still above LIGHT_TRIS. Without it the output is unchanged.
VILLAGE_LIGHT=2 (the phone build, village_<group>_phone.glb): no chamfers at all (stone blocks taper to a smaller front
face instead), half the roof segments and no Decimate. Same silhouette, origins and collision.
A second argument (an asset name) builds and renders only that asset and skips the GLB and JSON (for iteration).

village_collision.json = { "<Asset>": [ {name, cx, cy, cz, sx, sy, sz, yawDeg, pitchDeg}, ... ] }: boxes in
asset-local studs on Roblox axes (X right, Y up, -Z = Blender +Y = front). Build each as
    CFrame.new(cx, cy, cz) * CFrame.Angles(0, math.rad(yawDeg), 0) * CFrame.Angles(math.rad(pitchDeg), 0, 0)
with Size = Vector3.new(sx, sy, sz). Ramps (stairs, roof planes, bridge decks) climb toward their local -Z. The boxes
cover walls (door gaps open), floors, upper slabs, stairs and roof shells, so the meshes can stay CanCollide = false;
each enterable building is checked by a walk test (outside -> door -> stair -> upper floor) printed as WALK PASS/FAIL."""
import bpy, bmesh, json, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix, noise

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "art", "lib"))
from common import Asset, reset, check, export_glb, render, PALETTE  # noqa: E402
import geo  # noqa: E402

RAD, S, C, PI = math.radians, math.sin, math.cos, math.pi
PALETTE.update({"Thatch": (190, 160, 100), "Brick": (150, 70, 50)})
COLLISION = os.path.join(ROOT, "tools", "world", "MapBuilder", "VillageCollision.json")  # Rojo syncs it as a module
RENDERS = os.path.join(ROOT, "art", "renders")
TMP = os.path.join(os.environ.get("TEMP", ROOT), "village_kit_views")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = ARGS[1] if len(ARGS) > 1 else None
GROUPS, COLS, SHOTS, WALKS = {}, {}, [], []
PREFIX, VIEWS = "village", "sanct_village"  # file names; art/capital/build.py sets its own
LIGHT = os.environ.get("VILLAGE_LIGHT") == "1"
PHONE = os.environ.get("VILLAGE_LIGHT") == "2"
if PHONE:
    geo._bevel = lambda *_: None
    _box = Asset.box
    Asset.box = lambda s, suf, c, size, bevel=0.0, **kw: _box(s, suf, c, size, 0.0, **kw)


# ------------------------------------------------------------------ core helpers
def _seal(bm, M):
    """Places every not-yet-placed vert of bm with matrix M and marks it placed (Asset and geo skip it from now on)."""
    dn = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
    g = geo._lay(bm)
    vs = [v for v in bm.verts if v[dn] == 0]
    bmesh.ops.transform(bm, matrix=M, verts=vs)
    for v in vs:
        v[dn], v[g] = 1, 1
    return vs


class Fr:
    """Local frame: u = local x (along a wall), v = local y (out of a wall), z up; placed at c, turned rz about Z."""

    def __init__(s, a, c=(0, 0, 0), rz=0.0):
        s.a, s.c, s.rz, s.R = a, Vector(c), rz, Matrix.Rotation(rz, 3, 'Z')

    def p(s, q):
        return s.c + s.R @ Vector(q)

    def sub(s, q, rz=0.0):
        return Fr(s.a, s.p(q), s.rz + rz)

    def M(s):
        return Matrix.Translation(s.c) @ Matrix.Rotation(s.rz, 4, 'Z')

    def box(s, suf, q, size, bev=0.2, rz=0.0, rx=0.0, ry=0.0):
        s.a.box(suf, s.p(q), size, bev, rz=s.rz + rz, rx=rx, ry=ry)

    def cyl(s, suf, q, r1, r2, h, segs=8, rz=0.0, rx=0.0, ry=0.0, cap=True):
        s.a.cyl(suf, s.p(q), r1, r2, h, segs, rz=s.rz + rz, rx=rx, ry=ry, cap=cap)

    def loft(s, suf, rings, cyc_r=False, cyc_p=True, bev=0.0):
        bm = s.a.bm(suf)
        geo._loft(bm, [[Vector(p) for p in r] for r in rings], cyc_r, cyc_p)
        if bev:
            geo._bevel(bm, geo._fresh(bm), bev)
        return _seal(bm, s.M())

    def prism(s, suf, pts, v0, v1, bev=0.05):
        """Polygon [(u, z)] extruded along v from v0 to v1."""
        return s.loft(suf, [[(u, v1, z) for u, z in pts], [(u, v0, z) for u, z in pts]], bev=bev)

    def ico(s, suf, q, radius, subdiv=1, scale=(1, 1, 1), jit=0.0, seed=0):
        """Noise-jittered icosphere blob (rocks, coals, hay heaps), scaled on the frame's axes."""
        bm = s.a.bm(suf)
        dn = bm.verts.layers.int.get("done") or bm.verts.layers.int.new("done")
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
        off = Vector((seed * 7.31, seed * 3.17, seed * 5.71))
        for v in bm.verts:
            if v[dn] == 0:
                if jit:
                    v.co *= 1 + jit * noise.noise(v.co * (1.6 / radius) + off)
                v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
        return _seal(bm, s.M() @ Matrix.Translation(Vector(q)))

    def lathe(s, suf, q, profile, segs=12, closed=False):
        geo.lathe(s.a, suf, s.p(q), profile, segs, rz=s.rz, closed=closed)


WALKK = ("door", "adoor", "pass")  # walk-through openings (collision gap)
DOORK = WALKK + ("cdoor", "gap")  # openings that start at their own z instead of a course line


def op(k, u, z, w, h):
    """Wall opening: k in door (open, walk-through, leaves + threshold), adoor (arched door), pass (walk-through
    doorway, no leaves), cdoor (closed plank door), win, awin (arched), slit, open (plain hole); gap (plinth cut, set by
    body); u = centre along the wall, z = sill (door: threshold), w x h clear size."""
    return {"k": k, "u": u, "z": z, "w": w, "h": h}


def split(L0, L1, Z0, Z1, holes):
    """Rectangle [L0,L1]x[Z0,Z1] minus hole rects (u0,u1,z0,z1) -> solid rects, merged into as few as possible."""
    us = sorted({L0, L1} | {min(max(h[i], L0), L1) for h in holes for i in (0, 1)})
    zs = sorted({Z0, Z1} | {min(max(h[i], Z0), Z1) for h in holes for i in (2, 3)})
    out, live = [], {}
    for z0, z1 in zip(zs, zs[1:]):
        if z1 - z0 < 1e-4:
            continue
        zm, runs = (z0 + z1) / 2, []
        for u0, u1 in zip(us, us[1:]):
            um = (u0 + u1) / 2
            if u1 - u0 < 1e-4 or any(h[0] < um < h[1] and h[2] < zm < h[3] for h in holes):
                continue
            if runs and abs(runs[-1][1] - u0) < 1e-6:
                runs[-1][1] = u1
            else:
                runs.append([u0, u1])
        nxt = {}
        for u0, u1 in runs:
            k = (round(u0, 4), round(u1, 4))
            if k in live and abs(live[k][3] - z0) < 1e-6:
                r = live[k]
                r[3] = z1
            else:
                r = [u0, u1, z0, z1]
                out.append(r)
            nxt[k] = r
        live = nxt
    return [tuple(r) for r in out]


def free(L0, L1, cuts, minlen=0.3):
    """[L0, L1] minus the intervals in cuts."""
    segs = [(L0, L1)]
    for c0, c1 in cuts:
        nxt = []
        for a, b in segs:
            if c1 <= a or c0 >= b:
                nxt.append((a, b))
                continue
            if c0 > a:
                nxt.append((a, c0))
            if c1 < b:
                nxt.append((c1, b))
        segs = nxt
    return [q for q in segs if q[1] - q[0] > minlen]


def block(F, suf, u0, u1, z0, z1, v0, depth, ch=0.35, jit=0.1, rng=random):
    """Chamfered wall block: back face at v0, front face at v0 + depth (chamfer ch), front corners jittered."""
    ch = max(0.05, min(ch, (u1 - u0) * 0.3, (z1 - z0) * 0.3, depth * 0.6)) * (0.6 if PHONE else 1.0)
    jt = min(jit, ch * 0.45)
    j = lambda: rng.uniform(-jt, jt)
    fv, mv = v0 + depth, v0 + depth - ch
    rect = lambda v: [(u0, v, z0), (u1, v, z0), (u1, v, z1), (u0, v, z1)]
    front = [(u0 + ch + j(), fv + j(), z0 + ch + j()), (u1 - ch + j(), fv + j(), z0 + ch + j()),
             (u1 - ch + j(), fv + j(), z1 - ch + j()), (u0 + ch + j(), fv + j(), z1 - ch + j())]
    F.loft(suf, [rect(v0), front] if PHONE else [rect(v0), rect(mv), front])


def tile(F, suf, x0, x1, y0, y1, z0, z1, ch=0.3, jit=0.08, rng=random):
    """Chamfered floor slab/flagstone with its face up."""
    ch = max(0.05, min(ch, (x1 - x0) * 0.3, (y1 - y0) * 0.3, (z1 - z0) * 0.6))
    jt = min(jit, ch * 0.45)
    j = lambda: rng.uniform(-jt, jt)
    rect = lambda z: [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
    top = [(x0 + ch + j(), y0 + ch + j(), z1 + j()), (x1 - ch + j(), y0 + ch + j(), z1 + j()),
           (x1 - ch + j(), y1 - ch + j(), z1 + j()), (x0 + ch + j(), y1 - ch + j(), z1 + j())]
    F.loft(suf, [rect(z0), top] if PHONE else [rect(z0), rect(z1 - ch), top])


def row(F, suf, a, b, z0, z1, rng, bw, depth=(0.65, 1.05), gap=0.12):
    """Fills [a, b] of one course with chamfered blocks of random width (the last block takes the remainder)."""
    x = a
    while b - x > 0.3:
        w = rng.uniform(*bw)
        if b - x - w < bw[0] * 0.6:
            w = b - x
        block(F, suf, x + gap, x + w - gap, z0 + gap, z1 - gap, -0.2, rng.uniform(*depth), rng=rng)
        x += w


def bar(F, suf, p0, p1, th, depth, bev=0.12, v=None, both=False):
    """Timber member in the (u, z) plane of F from p0 to p1 (u, z), thickness th, depth along v centred at v. Only the
    face(s) that show are chamfered: the front (+v) one, or both with both=True (free-standing beams): 20/28 tris
    instead of the 44 of a fully bevelled box."""
    du, dz = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(du, dz)
    if PHONE:  # a plain box: 12 tris
        return F.box(suf, ((p0[0] + p1[0]) / 2, depth / 2 if v is None else v, (p0[1] + p1[1]) / 2), (L, depth, th),
                     ry=-math.atan2(dz, du))
    tu, tz = du / L, dz / L
    mu, mz = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
    vc = depth / 2 if v is None else v
    v0, v1 = vc - depth / 2, vc + depth / 2
    ch = max(0.05, min(bev * 1.3, th * 0.3, depth * 0.4, L * 0.3))

    def ring(vv, i):
        return [(mu + tu * a_ * (L / 2 - i) - tz * b_ * (th / 2 - i), vv, mz + tz * a_ * (L / 2 - i) + tu * b_ * (th / 2 - i))
                for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))]

    rings = [ring(v0, ch), ring(v0 + ch, 0.0)] if both else [ring(v0, 0.0)]
    F.loft(suf, rings + [ring(v1 - ch, 0.0), ring(v1, ch)])


def spandrel(F, suf, uc, zs, R, ua, ub, ztop, v0, v1, segs=8):
    """Fills the two corners between an arc of radius R (centre uc, springing zs) and the rect [ua, ub] x [zs, ztop]."""
    for sgn, ue in ((-1, ua), (1, ub)):
        arc = [(uc + sgn * R * C(PI / 2 * i / segs), zs + R * S(PI / 2 * i / segs)) for i in range(segs + 1)]
        pts = [(ue, zs)] + arc + [(uc, ztop), (ue, ztop)]
        if sgn > 0:
            pts = pts[::-1]
        F.prism(suf, pts, v0, v1, 0.04)


CAP = 10000  # tris per exported mesh (lead's gate)
LIGHT_TRIS, LIGHT_MIN_RATIO = 2500, 0.6
ROUGH = {"Stone": 0.14, "DarkStone": 0.1, "Cobble": 0.12, "Paving": 0.08, "Rock": 0.25, "WhiteStone": 0.12,
         "Brick": 0.06}
NOBEV = {"Glow", "Water", "Lava", "Glass", "Leaf", "LeafDark", "LeafGold", "Grass", "Cloth", "ClothBlue", "Canvas",
         "Paper", "Thatch", "Rune", "Crystal"}


def etris(o):
    """Triangles of the mesh as exported (modifiers applied)."""
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    m = e.to_mesh()
    n = sum(len(p.vertices) - 2 for p in m.polygons)
    e.to_mesh_clear()
    return n


def finish(a, seed=0):
    """Asset -> objects: organic noise on stone, smooth shading with sharp edges above 35 degrees, a Bevel modifier on
    architectural meshes (dropped if it would pass CAP: the pieces already carry modelled chamfers), a UV-preserving
    Decimate only if a mesh is still over CAP, and Weighted Normals last. Modifiers are applied on export."""
    for suf, bm in a.parts.items():
        if suf in ROUGH:
            geo.jitter(bm.verts, ROUGH[suf], seed=seed + len(suf))
        if PHONE:  # the roughness pushes a square foot lower than a chamfered one
            for v in bm.verts:
                if -0.1 < v.co.z < -0.045:
                    v.co.z = -0.045
            # without bevels, two boxes that meet exactly keep the wall between them
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
            walls = [f for f in bm.faces if all(len(e.link_faces) > 2 for e in f.edges)]
            bmesh.ops.delete(bm, geom=walls, context='FACES_ONLY')
    objs = a.finish(shade_flat=False)
    for o in objs:
        suf = o.name.rsplit("_", 1)[1]
        o.data.set_sharp_from_angle(angle=RAD(35))
        if suf not in NOBEV and not LIGHT and not PHONE:
            b = o.modifiers.new("Bevel", 'BEVEL')
            b.limit_method, b.angle_limit, b.width, b.segments = 'ANGLE', RAD(60), 0.06, 1
            if etris(o) > CAP:
                o.modifiers.remove(b)
                print(f"NOTE {o.name}: Bevel modifier dropped (would pass {CAP}); modelled chamfers only")
        n = etris(o)
        if LIGHT and n > LIGHT_TRIS:
            d = o.modifiers.new("DecimateLight", 'DECIMATE')
            d.ratio = max(LIGHT_MIN_RATIO, LIGHT_TRIS / n)
            n = etris(o)
        if n > CAP:
            d = o.modifiers.new("Decimate", 'DECIMATE')
            d.ratio = CAP * 0.95 / n
            print(f"DECIMATE {o.name} {n} -> {etris(o)}")
        m = o.modifiers.new("WN", 'WEIGHTED_NORMAL')
        m.keep_sharp, m.weight, m.mode = True, 50, 'FACE_AREA'
    return objs


# ------------------------------------------------------------------ collision + walk test
def _r(x):
    return round(x, 3) + 0.0


class Col:
    """Collision boxes of one asset, given in Blender asset-local coords, stored on Roblox axes."""

    def __init__(s, name):
        s.name, s.boxes = name, []
        COLS[name] = s.boxes

    def box(s, tag, c, size, rz=0.0):
        yaw = (math.degrees(rz) + 180) % 360 - 180
        s.boxes.append({"name": tag, "cx": _r(c[0]), "cy": _r(c[2]), "cz": _r(-c[1]), "sx": _r(size[0]),
                        "sy": _r(size[2]), "sz": _r(size[1]), "yawDeg": _r(yaw), "pitchDeg": 0.0})

    def fbox(s, F, tag, q, size, rz=0.0):
        s.box(tag, F.p(q), size, F.rz + rz)

    def ramp(s, tag, p0, p1, width, th=1.0, ext0=0.0):
        """Slab whose top face runs from p0 (low) to p1 (high), centred on that line, `width` across; ext0 carries the
        low end on below the surface it starts from (no seam where a stair leaves a landing)."""
        p0, p1 = Vector(p0), Vector(p1)
        p0 = p0 - (p1 - p0).normalized() * ext0
        d = p1 - p0
        run = math.hypot(d.x, d.y)
        pit = math.atan2(d.z, run)
        n = Vector((-d.x / run * S(pit), -d.y / run * S(pit), C(pit)))
        c = (p0 + p1) / 2 - n * (th / 2)
        s.boxes.append({"name": tag, "cx": _r(c.x), "cy": _r(c.z), "cz": _r(-c.y), "sx": _r(width), "sy": _r(th),
                        "sz": _r(d.length), "yawDeg": _r(math.degrees(math.atan2(-d.x, d.y))),
                        "pitchDeg": _r(math.degrees(pit))})


def inside(b, P, eps=0.01):
    """Is Roblox-space point P inside box b (CFrame = Ry(yaw) * Rx(pitch))?"""
    y, p = RAD(b["yawDeg"]), RAD(b.get("pitchDeg", 0.0))
    Ry = Matrix(((C(y), 0, S(y)), (0, 1, 0), (-S(y), 0, C(y))))
    Rx = Matrix(((1, 0, 0), (0, C(p), -S(p)), (0, S(p), C(p))))
    loc = (Ry @ Rx).transposed() @ (Vector(P) - Vector((b["cx"], b["cy"], b["cz"])))
    return abs(loc.x) < b["sx"] / 2 - eps and abs(loc.y) < b["sy"] / 2 - eps and abs(loc.z) < b["sz"] / 2 - eps


def walk(name, pts):
    """Walks a character (feet on the path) along Blender-local waypoints: body samples at +0.6/+2.5/+4.5 must be
    clear of every box, and off the bare ground (z > 0.6) a point 0.3 under the feet must be inside one."""
    boxes, bad = COLS[name], []
    for a_, b_ in zip(pts, pts[1:]):
        a_, b_ = Vector(a_), Vector(b_)
        n = max(1, int((b_ - a_).length / 0.5))
        for i in range(n + 1):
            p = a_.lerp(b_, i / n)
            for h in (0.6, 2.5, 4.5):
                hit = next((x["name"] for x in boxes if inside(x, (p.x, p.z + h, -p.y))), None)
                if hit:
                    bad.append(f"body ({p.x:.1f},{p.y:.1f},{p.z:.1f})+{h} in {hit}")
            if p.z > 0.6 and not any(inside(x, (p.x, p.z - 0.3, -p.y), -0.02) for x in boxes):
                bad.append(f"no floor under ({p.x:.1f},{p.y:.1f},{p.z:.1f})")
    print(f"WALK {'PASS' if not bad else 'FAIL'} {name}: {len(pts)} waypoints, {len(boxes)} boxes"
          + ("" if not bad else f", {len(bad)} problems: " + " | ".join(bad[:8])))
    return len(bad)


def save_collision():
    old = {}
    if os.path.exists(COLLISION):
        with open(COLLISION) as f:
            old = json.load(f)
    old.update(COLS)
    with open(COLLISION + ".tmp", "w", newline="\n") as f:  # replaced in one step, so a failed write never leaves half a file
        f.write("{\n" + ",\n".join(f' "{k}": [\n' + ",\n".join("  " + json.dumps(b) for b in v) + "\n ]"
                                    for k, v in sorted(old.items())) + "\n}\n")
    os.replace(COLLISION + ".tmp", COLLISION)
    print("COLLISION", COLLISION, {k: len(v) for k, v in COLS.items()})


# ------------------------------------------------------------------ walls
def stone_wall(F, col, Lc, z0, z1, ops=(), wrap=(None, None), Lb=None, t=2.0, ch=3.2, plinth=True, seed=0,
               stone='Stone', dark='DarkStone', core='Plaster', bw=(4.0, 7.0), cut=True, gable=0.0, tag="Wall",
               glass='Glow'):
    """Coursed stone wall on frame F: core v in [-t, 0] (plaster inside, dark mortar skin outside) over u in
    [-Lc/2, Lc/2], chamfered blocks on the outer face over [-Lb/2, Lb/2] in courses of ~ch from the dark plinth up.
    Openings snap to course lines and get block-and-start jambs, a voussoir lintel or arch, glazing or door leaves.
    wrap = quoin parity at the -u / +u end (None = no quoins); quoins on courses of that parity are long and wrap the
    corner. gable > 0 makes a triangle from z0 rising `gable` (courses of exactly ch). Returns the course height."""
    rng = random.Random(seed)
    Lb = Lb or Lc
    a = F.a
    if gable:
        zb, n = z0, int(gable / ch)
        chh = ch
    else:
        zb = z0 + 1.6 if plinth else z0
        n = max(1, round((z1 - zb) / ch))
        chh = (z1 - zb) / n
    lines = [zb + k * chh for k in range(n + 1)]
    snap = lambda z: min(lines, key=lambda q: abs(q - z))
    snap_up = lambda z: min([q for q in lines if q >= z - 0.01] or [lines[-1]])
    holes, cholds, excl, pcut = [], [], [], []
    for o in ops:
        k, u, w = o["k"], o["u"], o["w"]
        u0, u1 = u - w / 2, u + w / 2
        arched = k in ("adoor", "awin")
        if k in DOORK:
            zb_ = o["z"]
            zs = snap(o["z"] + o["h"] - w / 2) if arched else snap_up(o["z"] + o["h"])
            pcut.append((u0 - 0.2, u1 + 0.2))
        else:
            zb_ = snap(o["z"])
            zs = snap(o["z"] + o["h"] - w / 2) if arched else max(snap(o["z"] + o["h"]), zb_ + chh)
        top = zs + w / 2 if arched else zs
        o.update(z=zb_, h=top - zb_, zs=zs)
        if cut and k != "cdoor":
            holes.append((u0, u1, zb_, zs))
        if k in WALKK or (k == "gap" and o.get("walk")):
            cholds.append((u0, u1, zb_, zs))
        if k == "gap":  # plain cut through a plinth under a door of the wall above
            excl.append((u0, u1, zb_, zs))
            continue
        Lj = (1.4, 2.0) if k == "slit" else (2.2, 3.2)
        for kc in range(n):
            za, zc = lines[kc], lines[kc + 1]
            if za >= zb_ - 0.01 and zc <= zs + 0.01:
                L_ = Lj[kc % 2]
                block(F, dark, u0 - L_ + 0.12, u0 - 0.12, za + 0.12, zc - 0.12, -0.2, 1.15, rng=rng)
                block(F, dark, u1 + 0.12, u1 + L_ - 0.12, za + 0.12, zc - 0.12, -0.2, 1.15, rng=rng)
                excl.append((u0 - L_, u1 + L_, za, zc))
        if arched:
            th = 1.8
            R = w / 2 + th
            ztop = snap_up(zs + R + 0.3)
            geo.arch(a, dark, F.p((u, 0.45, zs)), w, w / 2, 1.3, th, F.rz, 12, 9 if w < 10 else 11)
            spandrel(F, stone, u, zs, R - 0.1, u - R - 0.6, u + R + 0.6, ztop - 0.1, -0.2, 0.7)
            excl.append((u - R - 0.6, u + R + 0.6, zs, ztop))
            if k == "adoor":
                F.prism('Wood', [(u + (w / 2) * C(PI * i / 12), zs + (w / 2) * S(PI * i / 12)) for i in range(13)],
                        -0.4, 0.1)
                F.cyl('Gold', (u, 0.1, zs + w * 0.22), 1.6, 1.6, 0.3, 10, rx=-PI / 2)
        elif top < lines[-1] - 0.01:
            zc = min(top + chh, lines[-1])
            if w > 6.5:
                geo.arch(a, dark, F.p((u, 0.45, top)), w, 0.9, 1.3, zc - top - 0.2, F.rz, 10, 9)
                excl.append((u0 - 1.4, u1 + 1.4, top, zc + 1.0))
            else:
                block(F, dark, u0 - 1.5, u1 + 1.5, top + 0.12, zc - 0.12, -0.2, 1.25, rng=rng)
                excl.append((u0 - 1.6, u1 + 1.6, top, zc))
        if k in ("win", "awin"):
            geo.window(a, F.p((u, 0.0, zb_)), w, top - zb_, F.rz, frame='Timber', sill=dark, glass=glass,
                       shutters=None, arched=arched)
        elif k == "slit":
            F.box(glass, (u, -0.6, (zb_ + zs) / 2), (w, 0.3, zs - zb_), 0.05)
        elif k in ("door", "adoor"):
            leaves(F, u0, u1, zb_, zs - zb_, t)
            threshold(F, col, u, w, zb_, t, dark, tag)
        elif k == "cdoor":
            geo.door(a, F.p((u, 0.0, zb_)), w, top - zb_, F.rz, wood='Wood', iron='Iron', arched=False, surround=None)
            F.box(dark, (u, 0.6, zb_ / 2), (w + 1.5, 1.6, max(zb_, 0.4)), 0.12)
    # core: plaster inside, dark mortar skin outside
    if gable:
        apex = z0 + gable
        F.prism(core, [(-Lc / 2, z0), (Lc / 2, z0), (0, apex)], -t, -0.25)
        F.prism(dark, [(-Lc / 2 + 0.1, z0), (Lc / 2 - 0.1, z0), (0, apex - 0.1)], -0.25, 0.0)
    else:
        for u0, u1, za, zc in split(-Lc / 2, Lc / 2, z0, z1, holes):
            F.box(core, ((u0 + u1) / 2, -t / 2 - 0.125, (za + zc) / 2), (u1 - u0, t - 0.25, zc - za), 0.1)
            F.box(dark, ((u0 + u1) / 2, -0.125, (za + zc) / 2), (u1 - u0, 0.25, zc - za), 0.03)
        if col is not None:
            for u0, u1, za, zc in split(-Lc / 2, Lc / 2, z0, z1, cholds):
                col.fbox(F, tag, ((u0 + u1) / 2, (1.0 - t) / 2, (za + zc) / 2), (u1 - u0, t + 1.0, zc - za))
    # plinth
    if plinth and not gable:
        lo, hi = -Lb / 2 - (1.4 if wrap[0] == 0 else 0), Lb / 2 + (1.4 if wrap[1] == 0 else 0)
        for a_, b_ in free(lo, hi, pcut):
            row(F, dark, a_, b_, z0, zb, rng, (6.0, 9.0), (1.3, 1.5))
    # courses
    for kc in range(n):
        za, zc = lines[kc], lines[kc + 1]
        if gable:
            hl = (Lb / 2) * (1 - (zc - z0) / gable) - 0.4
            if hl < 1.5:
                break
            lo, hi = -hl, hl
        else:
            lo, hi = -Lb / 2, Lb / 2
            for end, q in ((-1, wrap[0]), (1, wrap[1])):
                if q is None:
                    continue
                lng = kc % 2 == q
                Lq, ext = (5.5, 1.05) if lng else (3.2, 0.0)
                if end < 0:
                    a_, b_ = -Lb / 2 - ext, -Lb / 2 + Lq
                    lo = b_
                else:
                    a_, b_ = Lb / 2 - Lq, Lb / 2 + ext
                    hi = a_
                block(F, dark, a_ + 0.12, b_ - 0.12, za + 0.12, zc - 0.12, -0.2, 1.2, rng=rng)
        cuts = [(e[0], e[1]) for e in excl if e[2] < zc - 0.05 and e[3] > za + 0.05]
        for a_, b_ in free(lo, hi, cuts):
            row(F, stone, a_, b_, za, zc, rng, bw)
    return chh


def leaves(F, u0, u1, z, h, t):
    """Two plank door leaves swung 90 degrees inward at the jambs (decor, no collision)."""
    lw = (u1 - u0) / 2 - 0.6
    for ue, sg in ((u0, 1), (u1, -1)):
        x = ue + sg * 0.45
        for i in range(4):
            F.box('Wood', (x, -t - 0.25 - lw * (i + 0.5) / 4, z + (h - 0.6) / 2), (0.5, lw / 4 - 0.08, h - 0.6), 0.06)
        for zf in (0.2, 0.75):
            F.box('Iron', (x - sg * 0.3, -t - 0.2 - lw * 0.45, z + (h - 0.6) * zf), (0.12, lw * 0.85, 0.5), 0.04)
        F.cyl('Iron', (x - sg * 0.35, -t - lw * 0.8, z + h * 0.45), 0.45, 0.45, 0.15, 10, rz=sg * PI / 2, rx=-PI / 2)


SLOPE = 18.0  # steepest walking surface (SANCTUARY_VILLAGE_PLAN.md: at most 18 degrees)


def threshold(F, col, u, w, z, t, dark, tag):
    """Stone threshold under a walk-through door at floor level z, and a sloped apron down to the ground outside
    (17.5 degrees) instead of a step. Collision: the threshold box and an apron ramp."""
    F.box(dark, (u, (1.9 - t) / 2, z / 2), (w + 1.2, t + 1.9, z), 0.15)
    run = z / math.tan(RAD(17.5))
    u0, u1 = u - w / 2 - 0.6, u + w / 2 + 0.6
    F.loft(dark, [[(u0, 1.9, 0.0), (u0, 1.9 + run, 0.0), (u0, 1.9, z)], [(u1, 1.9, 0.0), (u1, 1.9 + run, 0.0),
                                                                          (u1, 1.9, z)]], bev=0.08)
    for i in range(1, int(w // 4) + 1):  # joints between the apron flags
        uu = u0 + (u1 - u0) * i / (int(w // 4) + 1)
        F.box(dark, (uu, 1.9 + run * 0.45, z * 0.55 - 0.1), (0.25, run * 0.9, 0.3), 0.05, rx=-math.atan2(z, run))
    if col is not None:
        col.fbox(F, "Step", (u, (1.9 - t) / 2, z / 2), (w + 1.2, t + 1.9, z))
        col.ramp("Step", F.p((u, 1.9 + run, 0.0)), F.p((u, 1.9, z)), w + 1.2)


def timber_wall(F, col, Lc, z0, z1, ops=(), Lm=None, ends=(True, True), t=1.6, post=7.0, seed=0, core='Plaster',
                tim='Timber', cut=True, braces=True, tag="Wall", glass='Glow', shutters='Wood'):
    """Half-timbered wall on frame F: plaster core v in [-t, 0] over [-Lc/2, Lc/2]; timber members proud at
    v 0..0.55 over [-Lm/2, Lm/2]: sill and head beams, corner posts (ends), posts at opening edges and every ~post,
    mid rails, chevron braces in plain panels, oak pegs at the joints."""
    rng = random.Random(seed)
    Lm = Lm or Lc
    d = 0.55
    holes, cholds, dcuts = [], [], []
    for o in ops:
        u0, u1 = o["u"] - o["w"] / 2, o["u"] + o["w"] / 2
        if cut and o["k"] != "cdoor":
            holes.append((u0, u1, o["z"], o["z"] + o["h"]))
        if o["k"] in DOORK:
            dcuts.append((u0, u1))
            if o["k"] in WALKK:
                cholds.append((u0, u1, o["z"], o["z"] + o["h"]))
    for u0, u1, za, zc in split(-Lc / 2, Lc / 2, z0, z1, holes):
        F.box(core, ((u0 + u1) / 2, -t / 2, (za + zc) / 2), (u1 - u0, t, zc - za), 0.1)
    if col is not None:
        for u0, u1, za, zc in split(-Lc / 2, Lc / 2, z0, z1, cholds):
            col.fbox(F, tag, ((u0 + u1) / 2, (d - t) / 2, (za + zc) / 2), (u1 - u0, t + d, zc - za))
    # beams
    for a_, b_ in free(-Lm / 2, Lm / 2, dcuts):
        bar(F, tim, (a_, z0 + 0.45), (b_, z0 + 0.45), 0.9, d)
    hx = (Lm + (1.1 if any(ends) else 0)) / 2
    bar(F, tim, (-hx, z1 - 0.45), (hx, z1 - 0.45), 0.9, d + 0.1)
    # posts
    edges = [-Lm / 2 + 0.6, Lm / 2 - 0.6]
    spans = []
    for o in ops:
        u0, u1 = o["u"] - o["w"] / 2, o["u"] + o["w"] / 2
        edges += [u0 - 0.5, u1 + 0.5]
        spans.append((u0 - 0.5, u1 + 0.5, o))
    edges = sorted(edges)
    posts = list(edges)
    panels = []
    for p, q in zip(edges, edges[1:]):
        if q - p < 1.2 or any(abs(p - s0) < 1e-6 and abs(q - s1) < 1e-6 for s0, s1, _ in spans):
            continue
        k = int((q - p) // post)
        xs = [p + (q - p) * i / (k + 1) for i in range(k + 2)]
        posts += xs[1:-1]
        panels += list(zip(xs, xs[1:]))
    zc0, zc1 = z0 + 0.9, z1 - 0.9
    for i, x in enumerate(sorted(set(round(x, 4) for x in posts))):
        end = abs(abs(x) - (Lm / 2 - 0.6)) < 1e-3
        if end and not ends[0 if x < 0 else 1]:
            continue
        door_post = any(abs(x - (o["u"] - o["w"] / 2 - 0.5)) < 1e-3 or abs(x - (o["u"] + o["w"] / 2 + 0.5)) < 1e-3
                        for o in ops if o["k"] in DOORK)
        zb_ = z0 if door_post else zc0
        if end:
            xe = x + (0.6 if x > 0 else -0.6)
            F.box(tim, (xe - (0.0275 if x > 0 else -0.0275), (d - 0.55) / 2 - 0.3, (z0 + z1) / 2), (1.2, 1.7, z1 - z0),
                  0.15)
        else:
            bar(F, tim, (x, zb_), (x, zc1), 1.0, d)
        for zp in (zc0 + 0.25, zc1 - 0.25):
            F.box(tim, (x + (0.25 if x < 0 else -0.25) * end, d + 0.05, zp), (0.34, 0.2, 0.34), 0.0)
    zm = (z0 + z1) / 2
    for i, (p, q) in enumerate(panels):
        if q - p < 2.0:
            continue
        bar(F, tim, (p + 0.45, zm), (q - 0.45, zm), 0.75, d * 0.95)
        if braces and q - p > 2.6:
            lo = (p + 0.5, zc0) if i % 2 == 0 else (q - 0.5, zc0)
            hi = (q - 0.5, zm - 0.4) if i % 2 == 0 else (p + 0.5, zm - 0.4)
            bar(F, tim, lo, hi, 0.65, d * 0.85)
            bar(F, tim, (lo[0], zc1), (hi[0], zm + 0.4), 0.65, d * 0.85)
    for s0, s1, o in spans:
        u0, u1, zb_, zt = o["u"] - o["w"] / 2, o["u"] + o["w"] / 2, o["z"], o["z"] + o["h"]
        if o["k"] in ("win", "slit", "open"):
            for zz, ok in ((zb_ - 0.4, zb_ > zc0 + 1.2), (zt + 0.4, zt < zc1 - 1.2)):
                if ok:
                    bar(F, tim, (u0 - 0.05, zz), (u1 + 0.05, zz), 0.8, d)
            if o["k"] == "win":
                geo.window(F.a, F.p((o["u"], 0.0, zb_)), o["w"], o["h"], F.rz, frame=tim, sill='Wood', glass=glass,
                           shutters=shutters)
        else:
            bar(F, tim, (u0 - 1.5, zt + 0.6), (u1 + 1.5, zt + 0.6), 1.2, d + 0.2)
            for sg in (-1, 1):
                bar(F, tim, (o["u"] + sg * (o["w"] / 2 - 1.6), zt + 0.1), (o["u"] + sg * (o["w"] / 2 + 0.1), zt - 1.6),
                    0.6, d * 0.9, v=d / 2 + 0.05)
            if o["k"] == "door":
                leaves(F, u0, u1, zb_, o["h"], t)
                threshold(F, col, o["u"], o["w"], zb_, t, 'DarkStone', tag)
            elif o["k"] == "cdoor":
                geo.door(F.a, F.p((o["u"], 0.0, zb_)), o["w"], o["h"], F.rz, wood='Wood', iron='Iron', arched=False,
                         surround=None)


# ------------------------------------------------------------------ roofs
def roof(F, col, suf, w, d, rise, ov=2.0, rows=9, th=0.8, rs=0.15, sag=0.5, n=10, seed=0, span=None, cap=True,
         sides=(1, -1), cap_suf=None, tag="Roof"):
    """Slate/thatch gable roof on frame F: ridge along u at z=rise, eaves at z=0 on the w x d plan, overhang ov.
    Rows of tiles lap upward (each lifted rs), their lower edges ragged, the whole roof sagging `sag` mid-span.
    span=(ua, ub) builds only that stretch along u (mixed roofs). Returns the top height at the ridge."""
    rng = random.Random(seed)
    s, X, ye = rise / (d / 2), w / 2 + ov, d / 2 + ov
    ze = -s * ov
    ua, ub = span or (-X, X)
    n = (n + 1) // 2 if PHONE else n
    xs = [ua + (ub - ua) * i / n for i in range(n + 1)]
    sg = lambda x: sag * (1 - (x / X) ** 2)
    for sy in sides:
        for k in range(rows):
            t0, t1 = k / rows, min(1.0, (k + 1.4) / rows)
            lift = k * rs

            def P(x, t, dz=0.0):
                return (x, sy * ye * (1 - t), ze + (rise - ze) * t + lift - sg(x) * t + dz)  # eaves stay straight

            dr = [-rng.uniform(0.0, 0.3) for _ in xs]
            a_ = [P(x, t0, e) for x, e in zip(xs, dr)]
            b_ = [P(x, t1) for x in xs]
            F.loft(suf, [a_, b_, [(p[0], p[1], p[2] - th) for p in b_], [(p[0], p[1], p[2] - th) for p in a_]],
                   cyc_r=True, cyc_p=False, bev=0.07)
        if col is not None:
            col.ramp(tag, F.p(((ua + ub) / 2, sy * ye, ze)), F.p(((ua + ub) / 2, 0.0, rise + (rows - 1) * rs)),
                     ub - ua, 1.0)
    ztop = rise + (rows - 1) * rs
    if cap:
        prof = [(-1.2, -0.45), (0.0, 0.55), (1.2, -0.45), (0.0, -0.7)]
        F.loft(cap_suf or suf, [[(x, py, ztop - sg(x) + pz) for x in xs] for py, pz in prof], cyc_r=True,
               cyc_p=False, bev=0.05)
    return ztop


def barge(F, suf, w, d, rise, ov=2.0, th=0.8):
    """Bargeboards under both gable-end roof edges (ridge along u)."""
    s, X, ye = rise / (d / 2), w / 2 + ov, d / 2 + ov
    ze = -s * ov
    L = math.hypot(ye, rise - ze)
    for ux in (-X + 0.35, X - 0.35):
        for sy in (1, -1):
            F.box(suf, (ux, sy * ye / 2, (ze + rise) / 2 - th - 0.55), (0.45, L, 1.3), 0.12, rx=-sy * math.atan(s))


def timber_gable(F, L, z0, rise, t=1.6, core='Plaster', tim='Timber', win=True):
    """Plaster gable triangle with tie beam, king post, collar, struts and pegs (+ a small glowing window)."""
    F.prism(core, [(-L / 2, z0), (L / 2, z0), (0, z0 + rise)], -t, 0.0)
    d = 0.55
    bar(F, tim, (-L / 2, z0 + 0.5), (L / 2, z0 + 0.5), 1.0, d)
    zc = z0 + rise * 0.45
    hc = L / 2 * (1 - 0.45) - 0.6
    bar(F, tim, (-hc, zc), (hc, zc), 0.8, d)
    bar(F, tim, (0, z0 + rise * 0.02), (0, z0 + rise * 0.92), 0.9, d)
    for sg in (-1, 1):
        bar(F, tim, (sg * L * 0.36, z0 + 1.0), (sg * 0.5, zc - 0.4), 0.6, d * 0.85)
        bar(F, tim, (sg * hc * 0.8, zc + 0.4), (sg * 0.45, z0 + rise * 0.8), 0.55, d * 0.85)
        F.box(tim, (sg * L * 0.36, d + 0.05, z0 + 0.6), (0.34, 0.2, 0.34), 0.0)
    if win and rise > 10:
        geo.window(F.a, F.p((-hc * 0.45, 0.0, z0 + 2.2)), 2.6, 4.0, F.rz, frame=tim, sill='Wood', glass='Glow',
                   shutters=None)
        geo.window(F.a, F.p((hc * 0.45, 0.0, z0 + 2.2)), 2.6, 4.0, F.rz, frame=tim, sill='Wood', glass='Glow',
                   shutters=None)


# ------------------------------------------------------------------ floors and stairs
def deck(F, col, xa, xb, ya, yb, z, hole=None, suf='Wood', tim='Timber', rng=random, joists=True, tag="Slab"):
    """Plank floor, boards along x with top at z over [xa,xb]x[ya,yb]; hole=(x0,x1,y0,y1) stays open (with a header
    beam). Joists (1.6 deep) under it. Collision slab 1.2 thick around the hole."""
    bands = [(ya, yb)] if not hole else [q for q in ((ya, hole[2]), (hole[2], hole[3]), (hole[3], yb)) if q[1] - q[0] > 0.3]
    for y0, y1 in bands:
        nb = max(1, round((y1 - y0) / 2.4))
        bw = (y1 - y0) / nb
        inh = hole and y0 >= hole[2] - 1e-6 and y1 <= hole[3] + 1e-6
        for i in range(nb):
            ym = y0 + bw * (i + 0.5)
            for s0, s1 in (free(xa, xb, [(hole[0], hole[1])]) if inh else [(xa, xb)]):
                F.box(suf, ((s0 + s1) / 2, ym, z - 0.35 + rng.uniform(-0.05, 0.03)), (s1 - s0, bw - 0.14, 0.7), 0.1)
    if joists:
        nj = max(1, round((xb - xa) / 6))
        for i in range(nj + 1):
            x = xa + 0.6 + (xb - xa - 1.2) * i / nj
            spans = [(ya, yb)]
            if hole and hole[0] - 0.5 < x < hole[1] + 0.5:
                spans = free(ya, yb, [(hole[2], hole[3])])
            for y0, y1 in spans:
                F.box(tim, (x, (y0 + y1) / 2, z - 1.5), (1.0, y1 - y0, 1.6), 0.12)
        if hole:
            for x in (hole[0] - 0.5, hole[1] + 0.5):
                F.box(tim, (x, (hole[2] + hole[3]) / 2, z - 1.5), (1.0, hole[3] - hole[2], 1.6), 0.12)
    if col is not None:
        for x0, x1, y0, y1 in split(xa, xb, ya, yb, [hole] if hole else []):
            col.fbox(F, tag, ((x0 + x1) / 2, (y0 + y1) / 2, z - 0.6), (x1 - x0, y1 - y0, 1.2))


def flags(F, xa, xb, ya, yb, z, suf='Paving', rng=random, size=(3.6, 3.0)):
    """Stone flag floor with its top at z (a dark bed underneath fills the joints)."""
    F.box('DarkStone', ((xa + xb) / 2, (ya + yb) / 2, (z - 0.25) / 2), (xb - xa, yb - ya, z - 0.25), 0.05)
    ny = max(1, round((yb - ya) / size[1]))
    for j in range(ny):
        y0, y1 = ya + (yb - ya) * j / ny, ya + (yb - ya) * (j + 1) / ny
        x = xa - (size[0] * 0.5 if j % 2 else 0)
        while x < xb - 0.2:
            w = size[0] * rng.uniform(0.75, 1.25)
            a_, b_ = max(x, xa), min(x + w, xb)
            if xb - b_ < 1.0:
                b_ = xb
            tile(F, suf, a_ + 0.1, b_ - 0.1, y0 + 0.1, y1 - 0.1, z - 0.6, z + rng.uniform(-0.04, 0.04), rng=rng)
            x = b_


def flight(F, col, x0, yc, z0, rise, d=1, w=12.0, rails=(1,), tread='Wood', tim='Timber', tag="Stair"):
    """Straight stair at SLOPE degrees on frame F: foot line u=x0 on the floor z0, climbing +u (d=1) or -u (d=-1),
    centred on v=yc, w wide; balustrades on the F sides listed in rails (+1 = +v, -1 = -v). Plank treads on two
    stringers and a centre carriage, posts, sloped handrail, newels. Collision: one ramp through the nosings plus a
    rail slab per balustrade. Returns the top u."""
    G = F.sub((x0, yc, 0.0), 0.0 if d > 0 else PI)
    n = max(2, math.ceil(rise / 1.0 - 1e-6))
    r = rise / n
    g = r / math.tan(RAD(SLOPE)) * 1.001
    run = n * g
    ang, L = math.atan2(rise, run), math.hypot(run, rise)
    for k in range(1, n):
        G.box(tread, ((k + 0.5) * g + 0.1, 0.0, z0 + k * r - 0.3), (g + 0.15, w - 1.9, 0.6), 0.12)
    for yy, th in ((w / 2 - 0.45, 0.8), (-(w / 2 - 0.45), 0.8), (0.0, 1.1)):
        G.box(tim, (run / 2, yy, z0 + rise / 2 - 0.75 - (0.6 if yy == 0 else 0)), (L + 0.6, th, 1.9), 0.15, ry=-ang)
    for s in rails:
        yr = s * d * (w / 2 - 0.45)
        for k in range(2, n - 1, 3):
            G.cyl(tim, ((k + 0.5) * g, yr, z0 + k * r), 0.24, 0.24, 3.4, 6)
        G.box(tim, (run / 2 + 0.3, yr, z0 + rise / 2 + 3.7), (L, 0.6, 0.6), 0.14, ry=-ang)
        for u, z in ((0.6, z0), (run + 0.6, z0 + rise)):
            G.box(tim, (u, yr, z + 2.3), (1.0, 1.0, 4.6), 0.15)
            G.box(tim, (u, yr, z + 4.75), (1.3, 1.3, 0.4), 0.12)
            G.cyl(tim, (u, yr, z + 4.95), 0.45, 0.05, 0.7, 6)
        if col is not None:
            col.ramp(tag + "Rail", G.p((1.2, yr, z0 + 3.9 + 1.2 * r / g)), G.p((run, yr, z0 + rise + 3.9)), 0.6, 3.9)
    if col is not None:
        col.ramp(tag, G.p((0.0, 0.0, z0)), G.p((run, 0.0, z0 + rise)), w, ext0=0.6)
    return x0 + d * run



def railing(F, col, p0, p1, z, tim='Timber', tag="Rail"):
    """Straight balustrade on the floor at z from p0 to p1 (x, y): posts, balusters, top rail; collision 4 high."""
    p0, p1 = Vector((*p0, 0)), Vector((*p1, 0))
    dv = p1 - p0
    L = dv.length
    rz = math.atan2(dv.y, dv.x)
    m = (p0 + p1) / 2
    F.box(tim, (m.x, m.y, z + 3.6), (L + 0.6, 0.6, 0.5), 0.12, rz=rz)
    F.box(tim, (m.x, m.y, z + 0.5), (L, 0.5, 0.4), 0.1, rz=rz)
    nb = max(2, int(L / 1.6))
    for i in range(nb + 1):
        q = p0 + dv * (i / nb)
        if i in (0, nb):
            F.box(tim, (q.x, q.y, z + 2.0), (0.9, 0.9, 4.0), 0.12, rz=rz)
        else:
            F.cyl(tim, (q.x, q.y, z + 0.7), 0.2, 0.2, 2.9, 6)
    if col is not None:
        col.fbox(F, tag, (m.x, m.y, z + 2.0), (L + 0.6, 0.6, 4.0), rz)


# ------------------------------------------------------------------ the enterable body
def shell(a, col, c, W, D, Hs, He, rise, ops, lower='stone', upper='timber', jetty=0.0, ridge='x',
          roof_suf='Roof', roof2=None, t=2.0, plinth_h=2.4, open_front=False, rows=10, seed=0, ch=3.2,
          gable_mat=None):
    """Walls (lower 0..Hl, Hl = Hs with an upper storey else He; optional upper Hs..He jettied front/back), gables and
    roof of a W x D building centred at c. Returns the ground and upper wall frames, the course height and the upper
    depth."""
    c = Vector((c[0], c[1], 0.0))
    Hl = Hs if upper else He
    D2 = D + 2 * jetty
    gw, gd = (W, D2) if ridge == 'x' else (D2, W)
    s_ = rise / (gd / 2)
    ed = min(1.8, 1.1 * s_ + 0.05)  # wall tops sit this far under the eave line: blocks and beams proud of the wall
    Ht = He - ed  # face (up to ~1.05) stay inside the roof slab instead of poking through it
    fr = {"F": Fr(a, c + Vector((0, D / 2, 0)), 0.0), "B": Fr(a, c + Vector((0, -D / 2, 0)), PI),
          "L": Fr(a, c + Vector((-W / 2, 0, 0)), PI / 2), "R": Fr(a, c + Vector((W / 2, 0, 0)), -PI / 2)}
    Lc = {"F": W, "B": W, "L": D - 2 * t, "R": D - 2 * t}
    Lb = {"F": W, "B": W, "L": D, "R": D}
    wrap = {"F": (0, 0), "B": (0, 0), "L": (1, 1), "R": (1, 1)}
    chh = ch
    for i, (k, F) in enumerate(fr.items()):
        lo = [o for o in ops.get(k, []) if o["z"] < Hl - 1]
        if k == "F" and open_front:
            continue
        z1 = Hl if upper else Ht
        if lower == 'stone':
            chh = stone_wall(F, col, Lc[k], 0.0, z1, lo, wrap[k], Lb[k], t, ch, True, seed + 11 * i)
        else:
            gaps = [dict(o, k='gap', walk=o["k"] in WALKK) for o in lo if o["k"] in DOORK]
            stone_wall(F, col, Lc[k], 0.0, plinth_h, gaps, wrap[k], Lb[k], t, plinth_h, False, seed + 3 + i,
                       stone='DarkStone', bw=(5.0, 8.0))
            timber_wall(F, col, Lc[k], plinth_h, z1, lo, Lb[k] + (0.0 if k in "FB" else -1.2), (k in "FB", k in "FB"),
                        t, seed=seed + 5 + i)
    ufr = fr
    if upper:
        ufr = {"F": Fr(a, c + Vector((0, D / 2 + jetty, 0)), 0.0), "B": Fr(a, c + Vector((0, -D / 2 - jetty, 0)), PI),
               "L": fr["L"], "R": fr["R"]}
        for i, (k, F) in enumerate(ufr.items()):
            hi = [o for o in ops.get(k, []) if o["z"] >= Hl - 1]
            if upper == 'timber':
                timber_wall(F, col, W if k in "FB" else D2 - 2 * t, Hl, Ht, hi, W if k in "FB" else D2 - 1.2,
                            (k in "FB", k in "FB"), t, seed=seed + 7 + i)
            else:
                stone_wall(F, col, W if k in "FB" else D2 - 2 * t, Hl, Ht, hi, wrap[k], W if k in "FB" else D2, t, ch,
                           False, seed + 9 + i)
        if jetty:
            for sy in (1, -1):
                nj = int(W // 3.2)
                for i in range(nj + 1):
                    x = -W / 2 + 0.8 + (W - 1.6) * i / nj
                    Fr(a, c).box('Timber', (x, sy * (D / 2 + jetty / 2 - 0.2), Hl - 0.55), (0.9, jetty + 1.4, 1.1),
                                 0.12)
                    if i % 3 == 1:  # brackets under the jetty
                        L = math.hypot(jetty + 0.4, 2.6)
                        Fr(a, c).box('Timber', (x, sy * (D / 2 + jetty / 2 + 0.2), Hl - 2.4), (0.7, L, 0.7), 0.1,
                                     rx=sy * math.atan2(2.6, jetty + 0.4))
    # gables + roof
    gm = gable_mat or (upper or lower)
    gk = ("L", "R") if ridge == 'x' else ("F", "B")
    ztop_off = (rows - 1) * 0.15 - 0.8 - 0.25
    gl = gd - (1.2 - 2 * ed) / s_  # gable from the wall top Ht, its sloped edges 0.6 under the roof top
    for k in gk:
        F = ufr[k]
        if gm == 'timber':
            timber_gable(F, gl, Ht, rise + ztop_off + ed, t)
        else:
            stone_wall(F, None, gl, Ht, Ht, [], (None, None), gl, t, chh, False, seed + 13, gable=rise + ztop_off + ed)
    RF = Fr(a, c + Vector((0, 0, He)), 0.0 if ridge == 'x' else PI / 2)
    if roof2:
        X = gw / 2 + 2.0
        roof(RF, col, roof_suf, gw, gd, rise, rows=rows, seed=seed, span=(-X, 0.6))
        roof(RF, col, roof2, gw, gd, rise, rows=max(5, rows - 3), th=1.5, rs=0.35, sag=0.8, seed=seed + 1,
             span=(-0.6, X), cap_suf=roof_suf)
    else:
        thick = dict(th=1.5, rs=0.35, sag=0.8) if roof_suf == 'Thatch' else {}
        roof(RF, col, roof_suf, gw, gd, rise, rows=rows, seed=seed, **thick)
    if gm == 'timber':
        barge(RF, 'Timber', gw, gd, rise)
    return fr, ufr, chh, D2


def body(a, col, c, W, D, Hs, He, rise, ops, lower='stone', upper='timber', jetty=0.0, ridge='x', roof_suf='Roof',
         roof2=None, slab=None, floor='Wood', t=2.0, plinth_h=2.4, open_front=False, rows=10, seed=0, ch=3.2,
         stair='switch', gable_mat=None, entry_x=0.0, ai=None):
    """Two-level building on a W x D plan centred at c: lower walls 0..Hl (Hl = Hs with an upper storey, else He),
    optional upper storey Hs..He (jettied front/back), gables, roof, ground floor top at z=1, upper slab at Hs
    (slab=(ya, yb) limits it to a gallery/loft) reached by 18-degree stairs along the back wall: 'switch' = two flights
    and a landing (yA band climbing +x, yB band back -x), 'straight' = one flight; all with collision. Returns the
    walk path (outside -> front door -> stair -> across the upper floor) and layout facts."""
    rng = random.Random(seed)
    c = Vector((c[0], c[1], 0.0))
    fr, ufr, chh, D2 = shell(a, col, c, W, D, Hs, He, rise, ops, lower, upper, jetty, ridge, roof_suf, roof2, t,
                             plinth_h, open_front, rows, seed, ch, gable_mat)
    # ground floor
    xi0, xi1, yi0, yi1 = c.x - W / 2 + t, c.x + W / 2 - t, c.y - D / 2 + t, c.y + D / 2 - t
    A = Fr(ai or a)  # floors, stairs and railings go to the interior asset
    if floor == 'Wood':
        A.box('DarkStone', (c.x, c.y, 0.2), (W - 2 * t, D - 2 * t, 0.4), 0.05)
        deck(A, None, xi0, xi1, yi0, yi1, 1.0, rng=rng, joists=False)
    elif floor == 'Path':
        A.box('Path', (c.x, c.y, 0.5), (W - 2 * t, D - 2 * t, 1.0), 0.3)
    else:
        flags(A, xi0, xi1, yi0, yi1, 1.0, floor, rng)
    col.fbox(A, "Floor", (c.x, c.y, 0.5), (W, D, 1.0))
    # stairs + upper slab
    sy0, sy1 = slab or ((c.y - D2 / 2 + t), (c.y + D2 / 2 - t))
    x0, yA, yB = xi0 + 4.5, yi0 + 6.0, yi0 + 18.0
    Lh = 7.8 / math.tan(RAD(SLOPE)) + 1.5  # headroom: 5.2 player + 2.3 slab/joists + margin
    if stair == 'switch':
        zm = 1.0 + (Hs - 1.0) / 2
        xa = flight(A, col, x0, yA, 1.0, zm - 1.0, 1, rails=(1,))
        Lx = min(12.0, xi1 - xa - 0.3)
        deck(A, col, xa, xa + Lx, yi0, yi0 + 24.0, zm, rng=rng, tag="Landing")
        for px in (xa + 0.7, xa + Lx - 0.7):
            for py in (yi0 + 12.0, yi0 + 23.3):
                A.box('Timber', (px, py, (zm - 1.6) / 2 + 0.5), (1.2, 1.2, zm - 2.6), 0.15)
        railing(A, col, (xa + 0.9, yi0 + 23.7), (xa + Lx, yi0 + 23.7), zm)
        if xa + Lx < xi1 - 0.5:
            railing(A, col, (xa + Lx - 0.3, yi0 + 0.3), (xa + Lx - 0.3, yi0 + 23.7), zm)
        flight(A, col, xa, yB, zm, Hs - zm, -1, rails=(1, -1))
        hole = (x0, x0 + Lh, yi0 + 12.0, yi0 + 24.0)
        deck(A, col, xi0, xi1, sy0, sy1, Hs, hole, rng=rng)
        railing(A, col, (x0 + 0.5, hole[2]), (hole[1], hole[2]), Hs)
        railing(A, col, (x0 + 0.5, hole[3]), (hole[1], hole[3]), Hs)
        railing(A, col, (hole[1], hole[2]), (hole[1], hole[3]), Hs)
        top = [(x0 - 2.5, yA, 1.0), (x0, yA, 1.0), (xa, yA, zm), (xa + Lx / 2, yA, zm), (xa + Lx / 2, yB, zm),
               (xa, yB, zm), (x0, yB, Hs), (x0 - 3.0, yB, Hs), (x0 - 3.0, yi0 + 28.0, Hs), (c.x, yi0 + 28.0, Hs)]
        xt = x0
    else:
        xt = flight(A, col, x0, yA, 1.0, Hs - 1.0, 1, rails=(1,))
        hole = (xt - Lh, xt, yi0, yi0 + 12.0)
        deck(A, col, xi0, xi1, sy0, sy1, Hs, hole, rng=rng)
        railing(A, col, (hole[0], hole[3]), (hole[1], hole[3]), Hs)
        railing(A, col, (hole[0], yi0 + 0.3), (hole[0], hole[3]), Hs)
        top = [(x0 - 2.5, yA, 1.0), (x0, yA, 1.0), (xt, yA, Hs), (xt + 3.0, yA, Hs), (xt + 3.0, yi0 + 20.0, Hs)]
    if slab:
        railing(A, col, (xi0 + 0.3, sy1 - 0.3), (xi1 - 0.3, sy1 - 0.3), Hs)
    # entry: the first walk-through door on the front (or an apron across an open front)
    yf = c.y + D / 2
    if open_front:
        threshold(fr["F"], col, 0.0, W - 1.2, 1.0, t, 'DarkStone', "Wall")
        xd = c.x + entry_x
    else:
        dop = next(o for o in ops["F"] if o["k"] in WALKK)
        xd = c.x + dop["u"]
    run = 1.0 / math.tan(RAD(17.5))
    path = [(xd, yf + 1.9 + run + 4.0, 0.0), (xd, yf + 1.9 + run, 0.0), (xd, yf + 1.9, 1.0), (xd, yf - t - 3.0, 1.0),
            (x0 - 2.5, yf - t - 3.0, 1.0)] + top
    return path, {"fr": fr, "ufr": ufr, "xt": xt, "x0": x0, "yA": yA, "yB": yB, "hole": hole, "chh": chh,
                  "xi": (xi0, xi1), "yi": (yi0, yi1), "zr": He + rise + (rows - 1) * 0.15}



def shot(name, x, size, cut_y=None, zc=None):
    SHOTS.append((name, x, size, cut_y, zc))


def want(name):
    return ONLY is None or ONLY == name


# ------------------------------------------------------------------ props (frame F, local point q, turn rz)
def barrel(F, q, rz=0.0, h=4.2, r=1.7):
    G = F.sub(q, rz)
    G.lathe('Wood', (0, 0, 0), [(r * (0.84 + 0.16 * S(PI * i / 6)), h * i / 6) for i in range(7)], 10)
    for zf in (0.12, 0.5, 0.88):
        rr = r * (0.84 + 0.16 * S(PI * zf)) - 0.05
        G.lathe('Iron', (0, 0, h * zf - 0.2), [(rr, 0.0), (rr + 0.18, 0.2), (rr, 0.4)], 10, closed=True)


def crate(F, q, rz=0.0, s=3.2, h=None):
    h = h or s
    G = F.sub(q, rz)
    G.box('Wood', (0, 0, h / 2), (s - 0.3, s - 0.3, h - 0.3), 0.1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            G.box('Timber', (sx * (s / 2 - 0.3), sy * (s / 2 - 0.3), h / 2), (0.6, 0.6, h), 0.1)
    for sy in (-1, 1):
        for z in (0.3, h - 0.3):
            G.box('Timber', (0, sy * (s / 2 - 0.3), z), (s - 1.0, 0.6, 0.6), 0.1)
        G.box('Timber', (0, sy * (s / 2 - 0.15), h / 2), (math.hypot(s - 1.2, h - 1.2), 0.4, 0.5), 0.08,
              ry=-sy * math.atan2(h - 1.2, s - 1.2))


def anvil(F, q, rz=0.0):
    G = F.sub(q, rz)
    G.lathe('Bark', (0, 0, 0), [(2.0, 0.0), (1.9, 0.4), (1.65, 2.4), (1.75, 2.8)], 10)
    G.box('Iron', (0, 0, 3.15), (3.4, 2.4, 0.7), 0.15)
    G.loft('Iron', [[(x, y, 3.5) for x, y in ((-1.3, -0.9), (1.3, -0.9), (1.3, 0.9), (-1.3, 0.9))],
                    [(x, y, 4.4) for x, y in ((-0.8, -0.55), (0.8, -0.55), (0.8, 0.55), (-0.8, 0.55))],
                    [(x, y, 5.0) for x, y in ((-2.2, -0.85), (1.6, -0.85), (1.6, 0.85), (-2.2, 0.85))]], bev=0.08)
    G.box('Iron', (-0.3, 0, 5.4), (4.4, 1.8, 0.9), 0.15)
    G.cyl('Iron', (1.9, 0, 5.4), 0.85, 0.06, 2.8, 8, ry=PI / 2)
    G.box('Iron', (-2.8, 0, 5.55), (1.2, 1.3, 0.6), 0.12)
    G.box('Iron', (-0.6, 1.0, 5.9), (1.6, 0.3, 0.2), 0.05, rz=0.4)  # hammer resting on the face
    G.cyl('Wood', (-0.6, 1.0, 5.95), 0.16, 0.16, 2.6, 6, rz=0.4 + PI / 2, ry=PI / 2)


def pedestal(F, q, rz=0.0):
    """Stone pedestal with a rune ring and a sword driven point-down into it."""
    G = F.sub(q, rz)
    G.lathe('Stone', (0, 0, 0), [(2.6, 0.0), (2.6, 0.7), (2.0, 1.0), (1.5, 1.3), (1.3, 3.4), (1.8, 3.8), (2.3, 4.2),
                                 (2.3, 4.8)], 8)
    G.lathe('Rune', (0, 0, 4.75), [(1.8, 0.0), (1.95, 0.12), (1.8, 0.24)], 8, closed=True)
    G.loft('Iron', [[(0.05, 0, 3.9), (0, 0.03, 3.9), (-0.05, 0, 3.9), (0, -0.03, 3.9)],
                    [(0.5, 0, 6.5), (0, 0.16, 6.5), (-0.5, 0, 6.5), (0, -0.16, 6.5)],
                    [(0.55, 0, 9.0), (0, 0.18, 9.0), (-0.55, 0, 9.0), (0, -0.18, 9.0)]])
    G.box('Gold', (0, 0, 9.2), (3.0, 0.6, 0.45), 0.12)
    for sx in (-1, 1):
        G.cyl('Gold', (sx * 1.5, 0, 9.0), 0.3, 0.12, 0.7, 6)
    G.cyl('Wood', (0, 0, 9.4), 0.26, 0.26, 1.7, 8)
    G.lathe('Gold', (0, 0, 11.1), [(0.25, 0.0), (0.5, 0.25), (0.35, 0.6), (0.0, 0.75)], 8)


def enchant_table(F, q, rz=0.0):
    """Purple enchanting table: carved dark plinth, crystal top, rune glyphs, crystal clusters, open tome, floating
    crystal."""
    G = F.sub(q, rz)
    G.lathe('DarkStone', (0, 0, 0), [(3.4, 0.0), (3.4, 0.6), (2.7, 0.9), (2.2, 2.8), (3.0, 3.3), (3.4, 3.8)], 8)
    G.lathe('Crystal', (0, 0, 3.8), [(3.3, 0.0), (3.1, 0.35), (0.0, 0.4)], 8)
    for i in range(8):
        ang = 2 * PI * (i + 0.5) / 8
        H = G.sub((2.35 * C(ang), 2.35 * S(ang), 0), ang + PI / 2)
        H.box('Rune', (0, 0.12, 1.9), (0.3, 0.25, 1.4), 0.05)
        H.box('Rune', (0, 0.12, 2.3), (0.9, 0.25, 0.25), 0.05)
    for i, (x, y, hh) in enumerate(((2.6, 2.4, 2.4), (-2.8, -2.2, 1.9), (2.9, -2.0, 1.6), (-2.3, 2.7, 1.3))):
        for j in range(3):
            G.cyl('Crystal', (x + 0.4 * C(j * 2.1), y + 0.4 * S(j * 2.1), 0), 0.45 - 0.1 * j, 0.02, hh - 0.4 * j, 5,
                  rz=j, rx=0.25 * C(j * 2.1 + i), ry=0.25 * S(j * 2.1 + i))
    for sx in (-1, 1):  # open tome
        G.box('Wood', (sx * 0.85, 0, 4.35), (1.8, 2.4, 0.2), 0.05, ry=sx * 0.12)
        G.box('Paper', (sx * 0.8, 0, 4.55), (1.6, 2.2, 0.25), 0.05, ry=sx * 0.12)
    G.cyl('Crystal', (0, 0, 6.6), 0.7, 0.02, 1.6, 6)
    G.cyl('Crystal', (0, 0, 6.6), 0.7, 0.02, 1.1, 6, rx=PI)


def dummy(F, q, rz=0.0):
    G = F.sub(q, rz)
    G.box('Wood', (0, 0, 0.35), (3.4, 0.9, 0.7), 0.12)
    G.box('Wood', (0, 0, 0.35), (0.9, 3.4, 0.7), 0.12)
    G.cyl('Wood', (0, 0, 0.5), 0.45, 0.38, 7.6, 8)
    G.lathe('Canvas', (0, 0, 2.6), [(0.6, 0.0), (1.4, 0.5), (1.65, 1.6), (1.5, 2.7), (0.8, 3.3), (0.4, 3.4)], 8)
    G.lathe('Canvas', (0, 0, 6.2), [(0.3, 0.0), (0.95, 0.35), (1.05, 1.0), (0.75, 1.6), (0.0, 1.85)], 8)
    G.box('Wood', (0, 0, 5.3), (5.6, 0.6, 0.6), 0.12)
    for sx in (-1, 1):
        G.cyl('Thatch', (sx * 2.8, 0, 5.3), 0.45, 0.85, 1.1, 6, ry=sx * PI / 2)
        G.lathe('Cloth', (0, 0, 3.4 + sx * 1.1), [(1.5, 0.0), (1.62, 0.15), (1.5, 0.3)], 8, closed=True)
    G.cyl('Thatch', (0, 0, 7.9), 0.7, 0.05, 0.9, 6)


def target(F, q, rz=0.0):
    """Archery butt on an easel: straw boss with painted rings, facing +v, two arrows in it."""
    G = F.sub(q, rz)
    for sx in (-1, 1):
        G.box('Wood', (sx * 1.6, 0.4, 3.0), (0.55, 0.55, 6.4), 0.1, ry=sx * 0.18)
    G.box('Wood', (0, -1.4, 2.8), (0.5, 0.5, 6.0), 0.1, rx=-0.45)
    G.box('Wood', (0, 0.45, 1.7), (3.8, 0.5, 0.5), 0.1)
    G.cyl('Thatch', (0, 0.6, 4.4), 2.6, 2.6, 1.1, 12, rx=-PI / 2)
    for i, (rr, suf) in enumerate(((2.2, 'Paper'), (1.6, 'Cloth'), (1.0, 'Paper'), (0.45, 'Gold'))):
        G.cyl(suf, (0, 1.68 + 0.04 * i, 4.4), rr, rr, 0.06, 12, rx=-PI / 2)
    for x, z, ang in ((0.5, 4.8, 0.15), (-0.9, 3.9, -0.2)):
        G.cyl('Wood', (x, 1.2, z), 0.07, 0.07, 2.4, 4, rx=-PI / 2 + 0.2, rz=ang)
        G.box('Paper', (x + ang * 2.2, 3.3, z + 0.45), (0.05, 0.6, 0.35), 0.0, rz=ang)


def wind_shrine(F, q, rz=0.0):
    """Cyan Wind Shrine: octagonal stepped base, a leaning standing stone with a spiral rune glyph and a floating rune
    ring."""
    G = F.sub(q, rz)
    G.lathe('Stone', (0, 0, 0), [(4.6, 0.0), (4.6, 0.8), (3.6, 0.8), (3.6, 1.6), (2.6, 1.6), (2.6, 2.1)], 8)
    rings = []
    for i, (hw, hd, z) in enumerate(((1.9, 1.3, 1.9), (2.0, 1.35, 4.5), (1.7, 1.15, 8.0), (1.2, 0.85, 10.4),
                                     (0.45, 0.35, 11.4))):
        rings.append([(hw * C(2 * PI * j / 6) + 0.12 * i, hd * S(2 * PI * j / 6), z) for j in range(6)])
    G.loft('Stone', rings, bev=0.06)
    for k in range(13):  # spiral glyph on the front face
        ang = k * 0.62
        rr = 0.25 + 0.11 * k
        G.box('Rune', (rr * C(ang) + 0.2, 1.38 - 0.03 * k, 5.6 + rr * S(ang)), (0.42, 0.3, 0.42), 0.05)
    G.lathe('Rune', (0, 0, 7.2), [(3.2, 0.0), (3.35, 0.12), (3.2, 0.24), (3.05, 0.12)], 14, closed=True)
    for i in range(3):
        ang = 2 * PI * i / 3
        G.box('Rune', (3.2 * C(ang), 3.2 * S(ang), 7.3), (0.7, 0.7, 0.7), 0.1, rz=ang + PI / 4)


def wheel(G, suf, c, r, th=0.6, n=8):
    """Spoked wheel in the y-z plane of G (axle along u)."""
    x, y, z = c
    for i in range(12):
        ang = 2 * PI * i / 12
        G.box(suf, (x, y + r * C(ang), z + r * S(ang)), (th, 2 * PI * r / 12 + 0.15, 0.6), 0.08, rx=ang + PI / 2)
    for i in range(n):
        ang = 2 * PI * i / n
        G.box(suf, (x, y + r / 2 * C(ang), z + r / 2 * S(ang)), (th * 0.6, r, 0.28), 0.05, rx=ang)
    G.cyl('Iron', (x - th, y, z), 0.5, 0.5, th * 2, 8, ry=PI / 2)


def cart(F, q, rz=0.0):
    G = F.sub(q, rz)
    G.box('Wood', (0, 0, 2.6), (5.0, 8.0, 0.5), 0.12)
    for sx in (-1, 1):
        G.box('Wood', (sx * 2.4, 0, 3.5), (0.4, 8.0, 1.5), 0.1)
        G.box('Timber', (sx * 1.4, 6.2, 2.3), (0.45, 6.0, 0.45), 0.1, rx=-0.12)
        wheel(G, 'Wood', (sx * 2.9, -1.0, 2.0), 1.9)
    G.box('Wood', (0, -3.8, 3.5), (5.0, 0.4, 1.5), 0.1)
    G.box('Timber', (0, -1.0, 2.1), (6.4, 0.5, 0.5), 0.1)
    for i, (x, y) in enumerate(((-1.0, -2.0), (1.0, 1.5))):
        crate(G, (x, y, 2.85), 0.3 * i, 2.4)
    G.ico('Thatch', (0.8, -1.5, 3.2), 1.6, 1, (1.0, 1.3, 0.5), 0.15, 3)
    G.box('Wood', (0, 0, 1.1), (0.6, 0.6, 1.4), 0.1)


def bench(F, q, rz=0.0, L=8.0):
    G = F.sub(q, rz)
    for sx in (-1, 1):
        for sy in (-1, 1):
            G.box('Timber', (sx * (L / 2 - 0.9), sy * 0.55, 1.0), (0.5, 0.5, 2.2), 0.1, rx=sy * 0.18)
        G.box('Timber', (sx * (L / 2 - 0.9), 0, 0.6), (0.4, 1.6, 0.4), 0.08)
    G.box('Wood', (0, 0, 2.15), (L, 1.9, 0.45), 0.15)
    G.box('Timber', (0, 0, 0.6), (L - 1.8, 0.4, 0.4), 0.08)


def lantern(G, q, h=1.8):
    x, y, z = q
    G.cyl('Iron', (x, y, z - 0.3), 0.08, 0.08, 0.6, 4)
    G.cyl('Iron', (x, y, z - 0.75), 0.75, 0.15, 0.5, 6)
    G.box('Glow', (x, y, z - 0.75 - h / 2), (0.9, 0.9, h - 0.3), 0.05)
    for sx in (-1, 1):
        for sy in (-1, 1):
            G.box('Iron', (x + sx * 0.5, y + sy * 0.5, z - 0.75 - h / 2), (0.16, 0.16, h), 0.03)
    G.cyl('Iron', (x, y, z - 0.9 - h), 0.65, 0.65, 0.25, 6)


def lantern_post(F, q, rz=0.0):
    G = F.sub(q, rz)
    G.lathe('Iron', (0, 0, 0), [(0.9, 0.0), (0.9, 0.5), (0.45, 0.8), (0.3, 1.4), (0.26, 9.0), (0.4, 9.3), (0.0, 9.6)], 8)
    G.lathe('Stone', (0, 0, 0), [(1.3, 0.0), (1.3, 0.3), (1.0, 0.4)], 8)
    G.box('Iron', (1.2, 0, 8.6), (2.6, 0.25, 0.3), 0.05)
    G.box('Iron', (0.7, 0, 7.9), (1.6, 0.2, 0.2), 0.03, ry=-0.7)
    G.cyl('Iron', (2.2, 0, 8.75), 0.18, 0.18, 0.15, 6, ry=PI)
    lantern(G, (2.2, 0, 8.6))


def signpost(F, q, rz=0.0):
    G = F.sub(q, rz)
    G.cyl('Stone', (0, 0, 0), 1.0, 0.8, 0.6, 8)
    G.box('Wood', (0, 0, 4.2), (0.7, 0.7, 8.4), 0.12)
    G.cyl('Wood', (0, 0, 8.4), 0.55, 0.05, 0.6, 4, rz=PI / 4)
    for i, (z, ang) in enumerate(((7.2, 0.3), (6.0, 2.6), (4.8, -0.9))):
        H = G.sub((0, 0, 0), ang)
        H.prism('Wood', [(0.4, z - 0.45), (3.3, z - 0.45), (4.0, z), (3.3, z + 0.45), (0.4, z + 0.45)], -0.18, 0.18)
        H.box('Paper', (2.0, 0.2, z), (1.8, 0.05, 0.2), 0.0)


def cauldron(F, q, rz=0.0, r=3.4):
    """Iron cauldron with a gold rim over a fire, brimming with cyan brew."""
    G = F.sub(q, rz)
    for i in range(9):
        ang = 2 * PI * i / 9
        G.ico('DarkStone', (r * 1.05 * C(ang), r * 1.05 * S(ang), 0.35), 0.75, 1, (1.2, 1.0, 0.7), 0.2, i)
    G.cyl('Lava', (0, 0, 0), r * 0.7, r * 0.6, 0.3, 8)
    for i in range(5):
        G.cyl('Glow', (0.9 * C(i * 1.3), 0.9 * S(i * 1.3), 0.2), 0.45, 0.05, 1.3, 5, rz=i)
    for i in range(3):
        ang = 2 * PI * i / 3 + 0.5
        G.cyl('Iron', (r * 0.7 * C(ang), r * 0.7 * S(ang), 0.0), 0.3, 0.25, 1.8, 6)
    G.lathe('Iron', (0, 0, 1.4), [(0.0, 0.0), (r * 0.6, 0.15), (r * 0.92, 0.9), (r, 2.0), (r * 0.94, 3.0),
                                  (r * 0.88, 3.4)], 12)
    G.lathe('Gold', (0, 0, 4.7), [(r * 0.86, 0.0), (r * 1.0, 0.2), (r * 0.86, 0.4), (r * 0.78, 0.2)], 12,
            closed=True)
    G.cyl('Rune', (0, 0, 4.75), r * 0.82, r * 0.82, 0.12, 12)
    for i, (x, y, rr) in enumerate(((0.6, 0.4, 0.45), (-1.1, -0.3, 0.32), (0.2, -1.2, 0.25), (1.4, -0.7, 0.2))):
        G.ico('Rune', (x, y, 4.95 + rr * 0.4), rr, 1)
    for sx in (-1, 1):
        G.lathe('Iron', (sx * r * 0.98, 0, 3.6), [(0.5, 0.0), (0.62, 0.12), (0.5, 0.24), (0.38, 0.12)], 8, closed=True)


def herb_rack(F, q, rz=0.0, L=8.0):
    G = F.sub(q, rz)
    for sx in (-1, 1):
        for sy in (-1, 1):
            G.box('Timber', (sx * L / 2, sy * 0.9, 3.4), (0.5, 0.5, 7.0), 0.1, rx=-sy * 0.25)
    G.box('Timber', (0, 0, 6.8), (L + 0.8, 0.5, 0.5), 0.1)
    G.box('Timber', (0, 0, 4.0), (L, 0.4, 0.4), 0.08)
    for i in range(7):
        x = -L / 2 + 0.9 + (L - 1.8) * i / 6
        suf = ('Leaf', 'LeafDark', 'LeafGold')[i % 3]
        for zr, zz in ((6.55, 6.8), (3.75, 4.0)):
            G.cyl(suf, (x, 0, zr - 1.7), 0.18, 0.55, 1.5, 5, rz=i)
            G.cyl('Canvas', (x, 0, zr - 0.25), 0.1, 0.1, 0.3, 4)


def potion_shelf(F, q, rz=0.0, L=8.0, H=9.0):
    """Wall shelf unit against its -v side: back, sides, four shelves of stoppered bottles."""
    G = F.sub(q, rz)
    G.box('Wood', (0, -0.9, H / 2), (L, 0.3, H), 0.06)
    for sx in (-1, 1):
        G.box('Timber', (sx * (L / 2 - 0.25), 0, H / 2), (0.5, 2.1, H), 0.1)
    rng = random.Random(int(q[0] * 7 + q[1] * 13))
    for k in range(4):
        z = 0.4 + k * (H - 0.6) / 4
        G.box('Wood', (0, 0, z), (L - 0.9, 2.0, 0.35), 0.06)
        if k == 0:
            continue
        x = -L / 2 + 1.0
        while x < L / 2 - 1.0:
            rr, hh = rng.uniform(0.3, 0.5), rng.uniform(0.9, 1.6)
            liq = rng.choice(('Rune', 'Crystal', 'Glow', 'Rune', 'LeafGold'))
            G.lathe('Glass', (x, rng.uniform(-0.3, 0.3), z + 0.17), [(rr * 0.8, 0.0), (rr, 0.2), (rr, hh * 0.6),
                                                                      (rr * 0.35, hh * 0.8), (rr * 0.35, hh)], 6)
            G.lathe(liq, (x, 0, z + 0.2), [(rr * 0.82, 0.0), (rr * 0.82, hh * 0.45)], 6)
            x += rr * 2 + rng.uniform(0.2, 0.5)
    G.box('Wood', (0, 0, H + 0.2), (L + 0.6, 2.4, 0.4), 0.12)


def crystal_box(F, q, rz=0.0):
    G = F.sub(q, rz)
    crate(G, (0, 0, 0), 0.0, 3.4, 2.4)
    for j in range(5):
        G.cyl('Crystal', (0.7 * C(j * 1.4), 0.7 * S(j * 1.4), 1.6), 0.45, 0.02, 2.2 - 0.25 * j, 5, rz=j,
              rx=0.3 * C(j * 2.0), ry=0.3 * S(j * 2.0))


def table(F, q, rz=0.0, L=10.0, Wd=3.6):
    G = F.sub(q, rz)
    for i in range(3):
        G.box('Wood', (0, -Wd / 2 + Wd * (i + 0.5) / 3, 3.3), (L, Wd / 3 - 0.08, 0.4), 0.1)
    for sx in (-1, 1):
        G.box('Timber', (sx * (L / 2 - 1.2), 0, 1.6), (0.6, 0.6, 3.1), 0.1)
        G.box('Timber', (sx * (L / 2 - 1.2), 0, 0.3), (0.6, Wd - 0.6, 0.6), 0.1)
        G.box('Timber', (sx * (L / 2 - 1.2), 0, 2.9), (0.5, Wd - 0.8, 0.5), 0.1)
    G.box('Timber', (0, 0, 1.0), (L - 2.4, 0.4, 0.4), 0.08)


def hay(F, q, rz=0.0, s=(4.0, 2.6, 2.4)):
    G = F.sub(q, rz)
    G.box('Thatch', (0, 0, s[2] / 2), s, 0.45)
    for x in (-s[0] * 0.28, s[0] * 0.28):
        G.box('Canvas', (x, 0, s[2] / 2), (0.25, s[1] + 0.08, s[2] + 0.08), 0.05)


def trough(F, q, rz=0.0, L=7.0):
    G = F.sub(q, rz)
    for sy in (-1, 1):
        G.box('Wood', (0, sy * 1.1, 1.4), (L, 0.4, 1.9), 0.1, rx=sy * 0.12)
    for sx in (-1, 1):
        G.box('Wood', (sx * (L / 2 - 0.2), 0, 1.4), (0.4, 2.4, 1.9), 0.1)
        G.box('Timber', (sx * (L / 2 - 1.0), 0, 0.3), (0.6, 3.0, 0.6), 0.1)
    G.box('Wood', (0, 0, 0.6), (L - 0.4, 2.2, 0.4), 0.06)
    G.box('Water', (0, 0, 1.75), (L - 0.8, 1.9, 0.3), 0.0)


def saddle_rack(F, q, rz=0.0):
    G = F.sub(q, rz)
    for sx in (-1, 1):
        for sy in (-1, 1):
            G.box('Timber', (sx * 1.6, sy * 0.6, 1.7), (0.45, 0.45, 3.6), 0.08, rx=-sy * 0.3)
    G.box('Timber', (0, 0, 3.4), (4.2, 0.5, 0.5), 0.1)
    G.loft('Canvas', [[(x, -1.4, 2.4), (x, -0.9, 3.4), (x, 0, 3.75 + (0.4 if abs(x) > 1 else 0)), (x, 0.9, 3.4),
                       (x, 1.4, 2.4), (x, 1.2, 2.3), (x, 0.7, 3.25), (x, 0, 3.55 + (0.4 if abs(x) > 1 else 0)),
                       (x, -0.7, 3.25), (x, -1.2, 2.3)] for x in (-1.5, -0.4, 0.5, 1.5)], cyc_p=True)
    G.box('Iron', (0, -1.2, 1.6), (0.15, 0.3, 1.4), 0.03)
    G.box('Iron', (0, 1.2, 1.6), (0.15, 0.3, 1.4), 0.03)


def spit_roast(F, q, rz=0.0):
    G = F.sub(q, rz)
    for i in range(10):
        ang = 2 * PI * i / 10
        G.ico('DarkStone', (3.0 * C(ang), 2.2 * S(ang), 0.4), 0.8, 1, (1.2, 1.0, 0.8), 0.2, i)
    G.cyl('Lava', (0, 0, 0), 2.4, 2.0, 0.35, 8)
    for i in range(6):
        G.cyl('Glow', (1.2 * C(i * 1.1), 0.8 * S(i * 1.1), 0.2), 0.5, 0.05, 1.6 - 0.15 * i, 5, rz=i)
    for sx in (-1, 1):
        G.box('Iron', (sx * 3.6, 0, 2.5), (0.3, 0.3, 5.0), 0.05)
        for sy in (-1, 1):
            G.box('Iron', (sx * 3.6, sy * 0.35, 5.0), (0.25, 0.25, 1.0), 0.04, rx=sy * 0.5)
    G.cyl('Iron', (-4.2, 0, 5.0), 0.12, 0.12, 8.4, 6, ry=PI / 2)
    G.box('Iron', (4.3, 0.5, 5.0), (0.15, 1.2, 0.15), 0.03)
    G.ico('Bark', (0, 0, 5.0), 1.2, 1, (2.0, 1.0, 1.0), 0.12, 4)


def chandelier(F, q, rz=0.0, r=3.0, n=8):
    G = F.sub(q, rz)
    G.lathe('Iron', (0, 0, 0), [(r, 0.0), (r + 0.25, 0.2), (r, 0.4), (r - 0.25, 0.2)], 12, closed=True)
    for i in range(n):
        ang = 2 * PI * i / n
        G.cyl('Paper', (r * C(ang), r * S(ang), 0.4), 0.2, 0.2, 0.8, 5)
        G.cyl('Glow', (r * C(ang), r * S(ang), 1.2), 0.17, 0.02, 0.5, 4)
    for i in range(3):
        ang = 2 * PI * i / 3
        G.box('Iron', (r * 0.5 * C(ang), r * 0.5 * S(ang), 2.3), (0.15, 0.15, math.hypot(r, 4.4)), 0.02,
              rx=-S(ang) * math.atan2(r, 4.4), ry=C(ang) * math.atan2(r, 4.4))
    G.cyl('Iron', (0, 0, 4.4), 0.12, 0.12, 6.0, 4)


def quest_board(F, q, rz=0.0):
    G = F.sub(q, rz)
    for sx in (-1, 1):
        G.box('Timber', (sx * 3.6, 0, 4.6), (0.8, 0.8, 9.2), 0.12)
    G.box('Wood', (0, 0, 5.2), (6.6, 0.4, 5.0), 0.1)
    G.box('Timber', (0, 0.1, 7.9), (8.4, 0.7, 0.6), 0.12)
    G.box('Timber', (0, 0.1, 2.6), (7.6, 0.6, 0.5), 0.1)
    rng = random.Random(5)
    for i in range(7):
        x, z = -2.4 + (i % 4) * 1.6 + rng.uniform(-0.2, 0.2), 6.3 - (i // 4) * 2.2 + rng.uniform(-0.2, 0.2)
        G.box('Paper', (x, 0.25, z), (1.2, 0.08, 1.6), 0.0, ry=rng.uniform(-0.15, 0.15))
        G.cyl('Iron', (x, 0.28, z + 0.6), 0.1, 0.1, 0.1, 4, rx=-PI / 2)
    G.loft('Roof', [[(-4.6, -1.4, 8.1), (-4.6, 0.0, 9.2), (-4.6, 1.4, 8.1)],
                    [(4.6, -1.4, 8.1), (4.6, 0.0, 9.2), (4.6, 1.4, 8.1)]], cyc_p=False)


def banner(F, q, rz=0.0, w=4.0, h=10.0, suf='ClothBlue'):
    """Banner hanging from a bracketed pole on a wall face (+v = out), top at q."""
    G = F.sub(q, rz)
    G.cyl('Iron', (-w / 2 - 0.5, 0.7, 0), 0.15, 0.15, w + 1.0, 6, ry=PI / 2)
    for sx in (-1, 1):
        G.lathe('Gold', (sx * (w / 2 + 0.6), 0.7, 0), [(0.0, -0.3), (0.3, 0.0), (0.0, 0.3)], 6)
        G.box('Iron', (sx * (w / 2 - 0.3), 0.35, 0), (0.2, 0.8, 0.2), 0.03)
    G.prism(suf, [(-w / 2, -0.2), (w / 2, -0.2), (w / 2, -h), (0, -h + 1.4), (-w / 2, -h)], 0.55, 0.8, 0.03)
    G.prism('Gold', [(-w / 2 - 0.05, -0.1), (w / 2 + 0.05, -0.1), (w / 2 + 0.05, -0.7), (-w / 2 - 0.05, -0.7)], 0.5,
            0.85, 0.02)
    G.prism('Gold', [(0, -h * 0.3), (w * 0.28, -h * 0.47), (0, -h * 0.64), (-w * 0.28, -h * 0.47)], 0.82, 0.92, 0.02)


def weapon_rack(F, q, rz=0.0, L=7.0):
    G = F.sub(q, rz)
    for sx in (-1, 1):
        G.box('Timber', (sx * L / 2, 0, 3.2), (0.6, 0.9, 6.4), 0.1)
    for z in (1.0, 5.2):
        G.box('Timber', (0, 0, z), (L, 0.5, 0.5), 0.1)
    for i in range(5):
        x = -L / 2 + 1.2 + (L - 2.4) * i / 4
        if i % 2:
            G.cyl('Wood', (x, 0.5, 0.4), 0.12, 0.12, 6.6, 5)
            G.cyl('Iron', (x, 0.5, 7.0), 0.35, 0.02, 1.2, 4)
        else:
            G.box('Iron', (x, 0.5, 3.6), (0.5, 0.12, 4.6), 0.04)
            G.box('Gold', (x, 0.5, 1.2), (1.4, 0.3, 0.3), 0.06)
            G.cyl('Wood', (x, 0.5, 0.1), 0.16, 0.16, 1.1, 5)


def grindstone(F, q, rz=0.0):
    G = F.sub(q, rz)
    for sx in (-1, 1):
        G.box('Timber', (sx * 1.0, 0, 1.8), (0.5, 3.0, 0.5), 0.08)
        for sy in (-1, 1):
            G.box('Timber', (sx * 1.0, sy * 1.0, 0.9), (0.5, 0.5, 1.9), 0.08)
    G.cyl('Stone', (-0.45, 0, 3.4), 1.6, 1.6, 0.9, 12, ry=PI / 2)
    G.cyl('Iron', (-1.4, 0, 3.4), 0.15, 0.15, 2.8, 6, ry=PI / 2)
    G.box('Wood', (1.6, 0, 4.0), (0.25, 0.25, 1.4), 0.04)


def bed(F, q, rz=0.0, L=9.0, Wd=5.0):
    G = F.sub(q, rz)
    for sx in (-1, 1):
        G.box('Timber', (sx * (L / 2 - 0.4), 0, 2.0 if sx < 0 else 1.5), (0.8, Wd, 4.0 if sx < 0 else 3.0), 0.15)
    for sy in (-1, 1):
        G.box('Timber', (0, sy * (Wd / 2 - 0.3), 1.2), (L - 0.8, 0.5, 0.9), 0.1)
    G.box('Canvas', (0.2, 0, 2.0), (L - 1.6, Wd - 0.8, 1.0), 0.35)
    G.box('Cloth', (1.2, 0, 2.55), (L - 3.6, Wd - 0.5, 0.35), 0.15)
    G.box('Paper', (-L / 2 + 1.8, 0, 2.7), (1.6, Wd - 1.6, 0.6), 0.25)


# ------------------------------------------------------------------ building details
def rect(x0, x1, y0, y1, z):
    return [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]


def chimney(F, x0, x1, y0, y1, ztop, suf='Brick', z0=0.0):
    """Brick stack on a stone footing: staggered courses with a proud band every fifth, a sloped stone shoulder, a
    corbelled cap and two pots. Returns the smoke point (top centre)."""
    xc, yc, w, d = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
    F.box('DarkStone', (xc, yc, z0 + 2.5), (w + 1.4, d + 1.4, 5.0), 0.3)
    zsh = z0 + 5.0 + (ztop - z0 - 5.0) * 0.4
    nw, nd = w - 1.6, d - 1.2

    def shaft(za, zb, ww, dd):
        F.box('DarkStone', (xc, yc, (za + zb) / 2), (ww - 0.3, dd - 0.3, zb - za), 0.05)
        n = max(1, round((zb - za) / 2.0))
        h = (zb - za) / n
        for k in range(n):
            band = 0.4 if k % 5 == 2 else 0.0
            o = 0.1 if k % 2 else -0.1
            F.box(suf, (xc + o, yc - o * 0.8, za + h * (k + 0.5)), (ww + band, dd + band, h - 0.14), 0.14)

    shaft(z0 + 5.0, zsh, w, d)
    F.loft('Stone', [rect(xc - w / 2 - 0.25, xc + w / 2 + 0.25, yc - d / 2 - 0.25, yc + d / 2 + 0.25, zsh),
                     rect(xc - w / 2 - 0.25, xc + w / 2 + 0.25, yc - d / 2 - 0.25, yc + d / 2 + 0.25, zsh + 0.5),
                     rect(xc - nw / 2, xc + nw / 2, yc - nd / 2, yc + nd / 2, zsh + 2.4)], bev=0.06)
    shaft(zsh + 2.4, ztop - 3.0, nw, nd)
    F.box('Stone', (xc, yc, ztop - 2.6), (nw + 1.4, nd + 1.4, 0.8), 0.15)
    F.box(suf, (xc, yc, ztop - 1.6), (nw + 0.6, nd + 0.6, 1.2), 0.15)
    F.box('Stone', (xc, yc, ztop - 0.6), (nw + 1.2, nd + 1.2, 0.8), 0.15)
    for sx in (-1, 1):
        F.lathe(suf, (xc + sx * nw * 0.22, yc, ztop - 0.2), [(0.95, 0.0), (0.75, 1.5), (0.95, 2.0), (0.7, 2.0)], 8)
    return (xc, yc, ztop + 2.0)


def forge_hearth(F, q, rz=0.0, w=12.0, d=6.0, flue=(8.0, 5.0, 17.0)):
    """Raised forge hearth (back at v=-d/2) with glowing coals, brick cheeks, a mantel beam and a lofted brick hood
    that narrows back into the chimney breast behind it (fw x fd, top at z ft); bellows on the +u side."""
    G = F.sub(q, rz)
    G.box('DarkStone', (0, 0, 2.0), (w, d, 4.0), 0.25)
    G.box('Stone', (0, 0.15, 4.15), (w + 0.6, d + 0.3, 0.5), 0.15)
    G.box('Lava', (0, 0.2, 4.35), (w - 3.2, d - 2.4, 0.4), 0.08)
    for i in range(9):
        G.ico('DarkStone', ((i % 3 - 1) * (w - 5.0) / 2 + 0.3 * (i // 3 - 1), (i // 3 - 1) * 0.9 + 0.2, 4.6), 0.55, 1,
              (1.3, 1.0, 0.6), 0.25, i)
    for i in range(5):
        G.cyl('Glow', ((i - 2) * 1.3, 0.3 + 0.4 * (i % 2), 4.5), 0.55, 0.05, 1.6 + 0.4 * (i % 2), 5, rz=i)
    for sx in (-1, 1):
        G.box('Brick', (sx * (w / 2 - 0.7), -0.3, 7.75), (1.4, d - 0.6, 7.5), 0.15)
    G.box('Timber', (0, d / 2 - 0.5, 11.6), (w + 1.0, 1.2, 1.4), 0.15)
    fw, fd, ft = flue
    G.loft('Brick', [rect(-w / 2 - 0.3, w / 2 + 0.3, -d / 2, d / 2 + 0.1, 12.3),
                     rect(-w / 2 - 0.3, w / 2 + 0.3, -d / 2, d / 2 + 0.1, 13.4),
                     rect(-fw / 2, fw / 2, -d / 2 - fd + 0.3, -d / 2 + 0.3, ft)], bev=0.08)
    H = G.sub((w / 2 + 2.6, 0.4, 0.0), 0.0)  # bellows on a stand, nozzle into the fire
    for sx in (-1, 1):
        H.box('Timber', (sx * 0.9, 0, 1.7), (0.5, 3.0, 3.4), 0.1)
    H.loft('Canvas', [[(-1.3, y, 3.6 + 0.0), (1.3, y, 3.6), (1.3, y, 3.6 + hh), (-1.3, y, 3.6 + hh)]
                      for y, hh in ((-2.4, 2.2), (-0.6, 1.8), (0.6, 1.3), (1.6, 0.4))], bev=0.0)
    H.box('Wood', (0, -0.3, 6.0), (3.0, 4.4, 0.3), 0.08, rx=-0.25)
    H.box('Wood', (0, -0.3, 3.5), (3.0, 4.4, 0.3), 0.08)
    H.cyl('Iron', (-0.0, 1.6, 3.8), 0.35, 0.18, 2.6, 6, rx=-PI / 2, rz=PI / 2 - 0.4)
    H.box('Wood', (0, -3.6, 6.6), (0.4, 2.6, 0.4), 0.06, rx=0.2)


def hang_sign(F, q, rz=0.0, icon=(), icon_suf='Iron', board='Wood'):
    """Wall bracket sign at q on a wall face (+v = out): iron arm and strut, a board hanging on two chains
    perpendicular to the wall, an icon outline [(v, z)] relative to the board centre on both faces."""
    G = F.sub(q, rz)
    G.box('Iron', (0, 2.4, 0), (0.35, 4.8, 0.45), 0.06)
    G.box('Iron', (0, 1.1, -1.2), (0.25, 0.25, 3.3), 0.03, rx=-math.atan2(2.2, 2.4))
    G.cyl('Iron', (0, 4.7, -0.1), 0.25, 0.05, 0.6, 5)
    for v in (1.0, 4.0):
        G.box('Iron', (0, v, -0.65), (0.15, 0.15, 1.3), 0.02)
    G.box(board, (0, 2.5, -2.9), (0.45, 4.6, 3.2), 0.2)
    G.box('Timber', (0, 2.5, -1.25), (0.6, 4.9, 0.4), 0.1)
    H = G.sub((0, 2.5, -2.9), PI / 2)  # u = along the board (G v), v = across (-G u)
    for v0, v1 in ((0.2, 0.32), (-0.32, -0.2)):
        H.prism(icon_suf, icon, v0, v1, 0.02)


ANVIL_ICON = [(-1.3, -1.1), (1.3, -1.1), (0.9, -0.6), (0.5, -0.6), (0.7, -0.1), (1.7, 0.1), (1.2, 0.6), (-1.4, 0.6),
              (-1.5, 0.1), (-0.5, -0.1), (-0.4, -0.6), (-0.8, -0.6)]
FLASK_ICON = [(-0.3, 1.1), (0.3, 1.1), (0.3, 0.4), (1.2, -0.3), (1.0, -1.1), (-1.0, -1.1), (-1.2, -0.3), (-0.3, 0.4)]
MUG_ICON = [(-1.0, 1.0), (0.6, 1.0), (0.6, 0.6), (1.4, 0.6), (1.4, -0.5), (0.6, -0.5), (0.6, -1.1), (-1.0, -1.1)]
SHOE_ICON = [(-1.1, 1.0), (-0.5, 1.0), (-0.5, -0.2), (0.0, -0.6), (0.5, -0.2), (0.5, 1.0), (1.1, 1.0), (1.1, -0.4),
             (0.0, -1.2), (-1.1, -0.4)]
SHIELD_ICON = [(-1.0, 1.1), (1.0, 1.1), (1.0, 0.0), (0.0, -1.2), (-1.0, 0.0)]


# ------------------------------------------------------------------ the five enterable buildings
def b_blacksmith(a, ai, col):
    """88 x 72: stone ground storey, jettied half-timber upper storey, slate roof; open-front forge bay with a lean-to
    roof, hearth, hood and brick chimney on the left; flagged forge yard in front."""
    rng = random.Random(1)
    c = (12.0, -10.0)
    ops = {"F": [op("door", -4, 1, 18, 22), op("win", 16, 7, 6, 10)] + [op("win", u, 31, 6, 8) for u in (-20, -7, 6, 19)],
           "B": [op("win", u, 8, 6, 10) for u in (-12, 12)] + [op("win", u, 31, 6, 8) for u in (-18, 0, 18)],
           "L": [op("pass", 6, 1, 12, 16), op("win", 0, 31, 6, 8)],
           "R": [op("win", -10, 8, 6, 10), op("win", 0, 31, 6, 8)]}
    path, L = body(a, col, c, 60.0, 44.0, 27.0, 43.0, 14.0, ops, jetty=1.5, floor='Paving', seed=1, ai=ai)
    A, I = Fr(a), Fr(ai)
    # forge bay: x -43..-18, y -32..6, open to the yard at y = 6
    bx0, bx1, by0, by1 = -43.0, -18.0, -32.0, 6.0
    flags(I, bx0 + 2.0, bx1, by0 + 2.0, by1 - 2.0, 1.0, 'Paving', rng, (4.0, 3.4))
    col.box("Floor", ((bx0 + bx1) / 2, (by0 + by1) / 2, 0.5), (bx1 - bx0, by1 - by0, 1.0))
    Fo = Fr(a, (bx0, (by0 + by1) / 2, 0.0), PI / 2)
    stone_wall(Fo, col, by1 - by0, 0.0, 16.0, [op("win", -2, 6, 6, 7)], (1, 1), by1 - by0, 2.0, 3.2, True, 31)
    Fb = Fr(a, ((bx0 + 2.0 + bx1) / 2, by0, 0.0), PI)
    stone_wall(Fb, col, bx1 - bx0 - 2.0, 0.0, 16.0, [], (None, None), bx1 - bx0 - 2.0, 2.0, 3.2, True, 32)
    hw = (bx1 - bx0 - 2.0) / 2
    Fb.prism('Plaster', [(hw, 16.0), (-hw, 16.0), (-hw, 25.6), (hw, 17.0)], -2.0, -0.3, 0.05)
    bar(Fb, 'Timber', (hw, 16.4), (-hw, 16.4), 0.9, 0.55, v=-0.05)
    bar(Fb, 'Timber', (hw - 0.4, 17.0), (-hw, 25.2), 0.8, 0.55, v=-0.05)
    for u in (-hw + 6, 0.0, hw - 6):
        Fb.box('Timber', (u, -0.05, 16.4 + (25.2 - 17.0) * (hw - u) / (2 * hw) / 2 + 0.3),
               (0.8, 0.55, (25.2 - 17.0) * (hw - u) / (2 * hw) + 0.4), 0.1)
    RL = Fr(a, (bx1 - 0.5, (by0 + by1) / 2, 17.0), PI / 2)
    roof(RL, col, 'Roof', by1 - by0, 48.0, 9.0, ov=1.5, rows=7, seed=5, sides=(1,), cap=False)
    A.box('Timber', (bx1 - 0.9, (by0 + by1) / 2, 25.4), (1.2, by1 - by0 + 3.0, 1.2), 0.15)
    Ff = Fr(a, (0.0, by1, 0.0), 0.0)
    bar(Ff, 'Timber', (bx0 + 1.0, 16.2), (bx1 - 0.6, 25.3), 1.3, 1.4, v=-0.4)
    Ff.box('Timber', (bx1 - 1.2, -0.4, 12.9), (1.4, 1.4, 23.8), 0.15)
    bar(Ff, 'Timber', (bx1 - 1.2, 18.0), (bx1 - 6.0, 23.4), 0.8, 1.0, v=-0.4)
    bar(Ff, 'Timber', (bx0 + 2.5, 13.0), (bx0 + 7.0, 18.4), 0.8, 1.0, v=-0.4)
    threshold(Fr(a, ((bx0 + 2.0 + bx1) / 2, by1, 0.0), 0.0), col, 0.0, bx1 - bx0 - 3.2, 1.0, 2.0, 'DarkStone', "Wall")
    smoke = chimney(A, -34.0, -26.0, -30.0, -25.0, 52.0)
    print(f"SMOKE Blacksmith local (Roblox axes) = ({smoke[0]:.1f}, {smoke[2]:.1f}, {-smoke[1]:.1f})")
    forge_hearth(A, (-30.0, -22.0, 0.0), 0.0, 12.0, 6.0, (8.0, 5.0, 17.0))
    anvil(I, (-35.0, -9.0, 1.0), 0.3)
    anvil(I, (-25.0, -12.0, 1.0), -0.4)
    trough(I, (-40.0, -18.0, 1.0), PI / 2, 6.0)
    grindstone(I, (-38.5, 0.5, 1.0), 0.2)
    weapon_rack(I, (-40.8, -6.0, 1.0), -PI / 2, 7.0)
    for i, (x, y) in enumerate(((-21.5, -27.5), (-24.5, -28.0))):
        barrel(I, (x, y, 1.0), i)
    crate(I, (-21.0, -23.5, 1.0), 0.2)
    lantern(I, (-30.0, 5.6, 20.3))
    # hall
    pedestal(I, (22.0, -1.0, 1.0), 0.3)
    enchant_table(I, (33.0, 2.0, 1.0), 0.2)
    table(I, (-4.0, 2.0, 1.0), 0.0, 10.0, 3.6)
    weapon_rack(I, (-9.0, 9.0, 1.0), PI, 7.0)
    for i, (x, y) in enumerate(((36.0, -2.0), (33.0, -3.5))):
        barrel(I, (x, y, 1.0), i)
    lantern(I, (6.0, 0.0, 24.6))
    lantern(I, (26.0, 4.0, 24.6))
    # upper floor
    bed(I, (-6.0, 7.0, 27.0), 0.0)
    table(I, (26.0, -22.0, 27.0), 0.0, 9.0, 3.4)
    bench(I, (26.0, -18.0, 27.0), 0.0, 8.0)
    for i, (x, y) in enumerate(((36.0, 8.0), (33.0, 9.6), (36.4, 4.8))):
        crate(I, (x, y, 27.0), 0.3 * i)
    barrel(I, (38.0, -2.0, 27.0))
    # yard and signs
    flags(A, -43.0, 42.0, 11.5, 34.0, 0.35, 'Cobble', rng, (5.0, 4.2))
    trough(I, (-6.0, 22.0, 0.35), 0.0, 7.0)
    for i, (x, y) in enumerate(((-41.0, 13.5), (-38.2, 15.0), (39.0, 15.0))):
        barrel(I, (x, y, 0.35), i)
    crate(I, (39.0, 19.0, 0.35), 0.4)
    crate(I, (38.6, 19.2, 3.55), 1.0, 2.4)
    cart(I, (26.0, 27.0, 0.35), 0.5)
    hang_sign(Fr(ai, L["fr"]["F"].c), (-20.0, 0.6, 21.0), 0.0, ANVIL_ICON)
    bay = [(-30.0, 18.0, 0.0), (-30.0, by1 + 1.9 + 1.0 / math.tan(RAD(17.5)), 0.0), (-30.0, by1 + 1.9, 1.0),
           (-30.0, -4.0, 1.0), (-12.0, -4.0, 1.0)]
    return [path, bay], 2.0


def ivy(F, u0, u1, z1, avoid=(), seed=0, stems=3, z0=0.0):
    """Ivy climbing wall face F (+v = out) over u in [u0, u1] up to ~z1: bark stems wandering up from z0 with
    flattened leaf clumps whose backs sink into the stone (v 0.1..1.5), thinning with height; clumps skip openings."""
    rng = random.Random(seed)
    hit = lambda u, z, r: any(o["u"] - o["w"] / 2 - r * 0.5 < u < o["u"] + o["w"] / 2 + r * 0.5
                              and o["z"] - r * 0.5 < z < o["z"] + o["h"] + r * 0.5 for o in avoid)
    k = 0
    for s in range(stems):
        u, z = u0 + (u1 - u0) * (s + rng.uniform(0.3, 0.7)) / stems, z0
        top = rng.uniform(0.65, 1.0) * z1
        while z < top:
            nz, nu = z + rng.uniform(1.8, 2.8), min(max(u + rng.uniform(-1.6, 1.6), u0 + 0.5), u1 - 0.5)
            if not hit(nu, nz, 0.5) and not hit(u, z, 0.5):
                bar(F, 'Bark', (u, z), (nu, nz), 0.35, 0.3, v=0.7)
            for j in range(2):
                cu, cz = nu + rng.uniform(-1.8, 1.8), nz + rng.uniform(-1.0, 1.0)
                r = rng.uniform(1.0, 1.6) * (1.15 - 0.45 * (cz - z0) / max(1.0, z1 - z0))
                if u0 - 1 < cu < u1 + 1 and not hit(cu, cz, r):
                    F.ico(('Leaf', 'LeafDark')[(k + j) % 2], (cu, 0.8, cz), r, 1, (1.0, 0.42, 0.85), 0.25, k * 2 + j)
            u, z, k = nu, nz, k + 1


def bay(F, col, o, dep=4.5, rng=random):
    """Three-sided stone bay window on wall face F (+v = out) in front of opening o (after the wall snapped it):
    coursed stone base, glowing panes in a timber frame, stone sill, timber cornice and a slate cap."""
    u, w, zs, zt = o["u"], o["w"], o["z"], o["z"] + o["h"]
    hw, fw = w / 2 + 1.0, w / 2 - 2.5
    P = [(u - hw, 0.0), (u - fw, dep), (u + fw, dep), (u + hw, 0.0)]

    def plan(z, e=0.0):
        return [(P[0][0] - e, P[0][1], z), (P[1][0] - e * 0.6, P[1][1] + e, z), (P[2][0] + e * 0.6, P[2][1] + e, z),
                (P[3][0] + e, P[3][1], z)]

    F.loft('DarkStone', [plan(0.0, 0.2), plan(zs - 0.4)])
    for i in range(3):
        (ua, va), (ub, vb) = P[i], P[i + 1]
        L = math.hypot(ub - ua, vb - va)
        G = F.sub(((ua + ub) / 2, (va + vb) / 2, 0.0), math.atan2(vb - va, ub - ua))
        n = max(1, round((zs - 0.6) / 1.7))
        for kc in range(n):
            row(G, 'Stone', -L / 2 + 0.3, L / 2 - 0.3, kc * (zs - 0.6) / n, (kc + 1) * (zs - 0.6) / n, rng, (2.2, 3.6),
                (0.45, 0.7))
        G.box('Glow', (0.0, -0.35, (zs + zt) / 2), (L - 0.6, 0.3, zt - zs - 0.4), 0.05)
        for zz in (zs + 0.35, (zs + zt) * 0.5 + 1.5, zt - 0.35):
            bar(G, 'Timber', (-L / 2 + 0.3, zz), (L / 2 - 0.3, zz), 0.6, 0.6, v=-0.1)
        for uu in ((0.0,) if L < 7 else (-L / 6, L / 6)):
            bar(G, 'Timber', (uu, zs + 0.3), (uu, zt - 0.3), 0.5, 0.55, v=-0.1)
    for p in P[1:3]:
        F.box('Timber', (p[0], p[1] - 0.2, (zs + zt) / 2), (1.0, 1.0, zt - zs + 0.4), 0.15)
    F.loft('Stone', [plan(zs - 0.6, 0.45), plan(zs, 0.55)], bev=0.06)
    F.loft('Timber', [plan(zt, 0.3), plan(zt + 0.9, 0.7)], bev=0.06)
    F.loft('RoofBlue', [plan(zt + 0.9, 1.0), plan(zt + 1.5, 1.0),
                        [(u - hw - 0.6, 0.0, zt + 5.0), (u - fw * 0.7, 0.8, zt + 5.0), (u + fw * 0.7, 0.8, zt + 5.0),
                         (u + hw + 0.6, 0.0, zt + 5.0)]], bev=0.05)
    if col is not None:
        col.fbox(F, "Bay", (u, dep / 2, zs / 2), (2 * hw, dep, zs))


def flask(G, q, r=0.6, h=1.6, liq='Rune'):
    G.lathe('Glass', q, [(r * 0.8, 0.0), (r, 0.25), (r, h * 0.55), (r * 0.35, h * 0.8), (r * 0.35, h)], 6)
    G.lathe(liq, (q[0], q[1], q[2] + 0.05), [(r * 0.82, 0.0), (r * 0.82, h * 0.45)], 6)


def herb_crate(F, q, rz=0.0, seed=0):
    G = F.sub(q, rz)
    crate(G, (0, 0, 0), 0.0, 3.2, 2.2)
    for j in range(4):
        G.ico(('Leaf', 'LeafDark', 'LeafGold', 'Leaf')[j], ((j % 2 - 0.5) * 1.3, (j // 2 - 0.5) * 1.3, 2.3), 0.9, 1,
              (1.0, 1.0, 0.7), 0.3, seed + j)


def garden_bed(F, q, rz=0.0, L=10.0, Wd=4.0, seed=0):
    """Raised herb bed: timber kerb, earth, rows of leafy and golden herbs."""
    G = F.sub(q, rz)
    for sy in (-1, 1):
        G.box('Timber', (0, sy * (Wd / 2 - 0.3), 0.7), (L, 0.6, 1.4), 0.12)
    for sx in (-1, 1):
        G.box('Timber', (sx * (L / 2 - 0.3), 0, 0.7), (0.6, Wd - 1.2, 1.4), 0.12)
    G.box('Path', (0, 0, 0.6), (L - 1.2, Wd - 1.2, 1.2), 0.2)
    rng = random.Random(seed)
    for i in range(int(L // 2)):
        x = -L / 2 + 1.4 + (L - 2.8) * i / max(1, int(L // 2) - 1)
        G.ico(rng.choice(('Leaf', 'LeafDark', 'LeafGold')), (x, rng.uniform(-0.4, 0.4), 1.5), rng.uniform(0.7, 1.0), 1,
              (1.0, 1.0, 1.1), 0.3, seed + i)


def b_alchemy(a, ai, col):
    """68 x 60: two-storey stone cottage with a blue slate roof, ivy on the walls, a three-sided bay window and a
    gable chimney; cauldron, potion shelves, herb racks and crates, crystal boxes; herb beds in the front yard."""
    rng = random.Random(2)
    c = (-3.0, -6.0)
    bayop = op("open", 13, 6, 14, 12)
    ops = {"F": [op("door", -12, 1, 18, 22), bayop] + [op("win", u, 31, 6, 7) for u in (-18, 0, 18)],
           "B": [op("win", u, 9, 6, 9) for u in (-14, 14)] + [op("win", u, 31, 6, 7) for u in (-12, 12)],
           "L": [op("win", 4, 9, 6, 9), op("win", 0, 31, 6, 7)],
           "R": [op("win", 12, 9, 6, 9), op("win", -12, 31, 6, 7), op("win", 12, 31, 6, 7)]}
    path, L = body(a, col, c, 58.0, 44.0, 26.0, 37.0, 18.0, ops, upper='stone', roof_suf='RoofBlue', floor='Paving',
                   seed=2, ai=ai)
    A, I = Fr(a), Fr(ai)
    fr = L["fr"]
    bay(fr["F"], col, bayop, 4.5, rng)
    smoke = chimney(A, 26.6, 31.6, -8.6, -3.4, 60.0, 'Stone')
    print(f"SMOKE Alchemy local (Roblox axes) = ({smoke[0]:.1f}, {smoke[2]:.1f}, {-smoke[1]:.1f})")
    # ivy on the front corners, the left wall and the back of the right wall
    ivy(fr["F"], -29.0, -22.5, 34.0, ops["F"], seed=21, stems=2)
    ivy(fr["F"], 21.5, 29.0, 30.0, ops["F"], seed=22, stems=2)
    ivy(fr["L"], -20.0, 18.0, 36.0, ops["L"], seed=23, stems=5)
    ivy(fr["R"], 6.0, 20.0, 26.0, ops["R"], seed=24, stems=2)
    # ground floor (z 1): cauldron, work table in the bay, shelves, racks, crates, crystals
    cauldron(I, (-6.0, 5.0, 1.0), 0.0, 3.6)
    table(I, (13.0, 10.5, 1.0), 0.0, 10.0, 3.6)
    for i, x in enumerate((9.5, 11.5, 14.0, 16.5)):
        flask(I, (x, 10.0 + 0.6 * (i % 2), 4.4), 0.5 + 0.1 * (i % 2), 1.4 + 0.3 * (i % 3),
              ('Rune', 'Crystal', 'LeafGold', 'Glow')[i])
    I.lathe('Stone', (17.5, 11.5, 4.3), [(0.9, 0.0), (1.0, 0.6), (0.8, 0.9), (0.6, 0.5)], 8)  # mortar
    potion_shelf(I, (-2.0, 12.9, 1.0), PI, 7.0, 9.0)
    potion_shelf(I, (22.9, 6.0, 1.0), PI / 2, 8.0, 9.5)
    potion_shelf(I, (22.9, -10.0, 1.0), PI / 2, 8.0, 9.0)
    herb_rack(I, (-12.0, -4.0, 1.0), 0.0, 9.0)
    herb_rack(I, (-1.0, -4.0, 1.0), 0.0, 8.0)
    for i, (x, y) in enumerate(((-21.0, 10.5), (-17.5, 11.0), (4.5, -8.0))):
        herb_crate(I, (x, y, 1.0), 0.3 * i, 40 + i)
    for i, (x, y) in enumerate(((18.0, -20.0), (15.0, -15.5), (19.5, -15.0))):
        crystal_box(I, (x, y, 1.0), 0.4 * i)
    barrel(I, (-24.0, -0.5, 1.0), 0.0)
    lantern(I, (-6.0, 5.0, 24.6))
    lantern(I, (10.0, 4.0, 24.6))
    # upper floor (z 26)
    bed(I, (12.0, 9.0, 26.0), 0.0)
    table(I, (12.0, -18.0, 26.0), 0.0, 9.0, 3.4)
    bench(I, (12.0, -14.5, 26.0), 0.0, 7.0)
    potion_shelf(I, (22.9, -4.0, 26.0), PI / 2, 8.0, 8.5)
    herb_rack(I, (-14.0, 10.0, 26.0), 0.0, 8.0)
    for i, (x, y) in enumerate(((20.0, -22.5), (-26.5, 10.5), (-23.0, 11.2))):
        crystal_box(I, (x, y, 26.0), 0.5 * i) if i == 0 else crate(I, (x, y, 26.0), 0.3 * i)
    lantern(I, (0.0, 6.0, 36.4))
    # yard: paving, herb beds, a crystal crate, barrels
    flags(A, -34.0, 34.0, 18.0, 30.0, 0.35, 'Paving', rng, (4.2, 3.6))
    garden_bed(I, (25.0, 24.0, 0.35), 0.0, 12.0, 4.4, 60)
    garden_bed(I, (-25.0, 24.5, 0.35), 0.0, 10.0, 4.0, 70)
    crystal_box(I, (31.0, 19.8, 0.35), 0.5)
    for i, (x, y) in enumerate(((-31.5, 19.6), (-28.6, 20.2))):
        barrel(I, (x, y, 0.35), i, 3.8, 1.5)
    hang_sign(Fr(ai, fr["F"].c), (-24.0, 0.6, 19.0), 0.0, FLASK_ICON, 'Gold')
    return [path], 2.0


def fireplace(F, q, rz=0.0, w=10.0, top=20.0):
    """Stone fireplace with its back on a wall (+v = into the room): hearth slab, block cheeks, timber mantel, a hood
    narrowing into a breast up to `top`, a log fire and a kettle on a chain."""
    G = F.sub(q, rz)
    rng = random.Random(int(abs(q[0]) * 3 + abs(q[1]) * 7))
    G.box('DarkStone', (0, 2.0, 0.35), (w + 1.6, 4.0, 0.7), 0.15)
    for sx in (-1, 1):
        for k in range(4):
            uc = sx * (w / 2 - 1.0)
            block(G, 'Stone', uc - 1.0, uc + 1.0, 0.75 + k * 1.95, 0.7 + (k + 1) * 1.95, 0.0, 2.7 + 0.2 * (k % 2), rng=rng)
    G.box('DarkStone', (0, 0.4, 4.6), (w - 3.0, 0.8, 7.8), 0.1)
    G.box('Timber', (0, 1.7, 8.9), (w + 1.2, 2.8, 1.2), 0.15)
    G.loft('Stone', [rect(-w / 2 - 0.4, w / 2 + 0.4, 0.0, 3.0, 9.5), rect(-w / 2 - 0.4, w / 2 + 0.4, 0.0, 3.0, 10.5),
                     rect(-w / 2 + 1.8, w / 2 - 1.8, 0.0, 1.8, 15.0)], bev=0.06)
    G.box('Stone', (0, 0.9, (15.0 + top) / 2), (w - 3.6, 1.8, top - 15.0), 0.1)
    G.cyl('Lava', (0, 2.0, 0.7), 2.2, 1.8, 0.3, 8)
    for i in range(3):
        G.cyl('Bark', (-2.1, 1.4 + i * 0.75, 1.3 + 0.35 * (i % 2)), 0.45, 0.45, 4.2, 6, rz=0.25 * (i - 1), ry=PI / 2)
    for i in range(5):
        G.cyl('Glow', ((i - 2) * 0.9, 1.9 + 0.3 * (i % 2), 1.0), 0.5, 0.05, 2.2 + 0.5 * (i % 2), 5, rz=i)
    G.box('Iron', (1.2, 2.0, 6.6), (0.15, 0.15, 3.2), 0.02)
    G.lathe('Iron', (1.2, 2.0, 3.6), [(0.0, 0.0), (1.0, 0.3), (1.2, 1.2), (0.9, 1.9), (0.5, 2.0)], 8)


def truss(F, L, z0, rise, th=1.2):
    """Free-standing roof truss in F's (u, z) plane across a hall L wide: tie beam at z0, king post, principal rafters
    under the roof slope and two struts."""
    bar(F, 'Timber', (-L / 2, z0), (L / 2, z0), th + 0.4, th + 0.2, v=0.0, both=True)
    bar(F, 'Timber', (0, z0 + 0.6), (0, z0 + rise - 1.0), th, th, v=0.0, both=True)
    for s in (-1, 1):
        bar(F, 'Timber', (s * (L / 2 - 1.0), z0 + 0.3), (0, z0 + rise - 0.3), th + 0.2, th, v=0.0, both=True)
        bar(F, 'Timber', (s * 0.5, z0 + 1.4), (s * L * 0.25, z0 + rise * 0.5 + 0.2), th * 0.8, th * 0.9, v=0.0,
            both=True)


def buttress(F, col, u, H, d=4.5, w=3.4, rng=random, tag="Wall"):
    """Stepped stone buttress on wall face F (+v = out) at u: coursed blocks in three set-backs, each topped by a
    sloped dark weathering cap, on a dark plinth."""
    steps = [(2.2, H * 0.42, d), (H * 0.42 + 1.4, H * 0.76, d * 0.66), (H * 0.76 + 1.4, H, d * 0.38)]
    G = F.sub((u, 0, 0), PI / 2)  # u = F's v (out), v = -F's u
    F.box('DarkStone', (u, d / 2 + 0.2, 1.1), (w + 1.0, d + 1.2, 2.2), 0.2)
    for i, (za, zb, dd) in enumerate(steps):
        n = max(1, round((zb - za) / 2.6))
        h = (zb - za) / n
        for k in range(n):
            block(F, 'Stone', u - w / 2 + 0.08, u + w / 2 - 0.08, za + k * h + 0.08, za + (k + 1) * h - 0.08, -0.2,
                  dd + 0.2 + 0.15 * (k % 2), rng=rng)
        nd = steps[i + 1][2] if i < 2 else 0.0
        G.prism('DarkStone', [(-0.2, zb), (dd + 0.45, zb), (dd + 0.45, zb + 0.3), (nd + 0.1, zb + 1.4), (-0.2, zb + 1.4)],
                -w / 2 - 0.15, w / 2 + 0.15, 0.06)
    if col is not None:
        col.fbox(F, tag, (u, d / 2, H * 0.21), (w, d, H * 0.42))


def b_inn(a, ai, col):
    """74 x 64: The Unwritten Inn. Half-timbered on a stone plinth, jettied upper storey, terracotta roof, a gable
    chimney, a balcony over the entrance (reached from the upper floor) hung with banners; inside a bar, long tables
    and benches, a fireplace, guest beds upstairs; in the yard a spit-roast pit and a trestle table."""
    rng = random.Random(3)
    c = (0.0, -12.0)
    W, D, Hs, He, jet = 60.0, 40.0, 26.0, 42.0, 1.5
    ops = {"F": [op("door", -12, 1, 18, 22), op("win", 8, 8, 6, 10), op("win", 21, 8, 6, 10),
                 op("pass", -12, Hs, 12, 13), op("win", 6, 30, 6, 8), op("win", 20, 30, 6, 8)],
           "B": [op("win", u, 8, 6, 10) for u in (-14, 0, 14)] + [op("win", u, 30, 6, 8) for u in (-18, 0, 18)],
           "L": [op("win", 0, 8, 6, 10), op("win", 0, 30, 6, 8)],
           "R": [op("win", 10, 8, 6, 10), op("win", 10, 30, 6, 8)]}
    path, L = body(a, col, c, W, D, Hs, He, 16.0, ops, lower='timber', jetty=jet, roof_suf='RoofRed', seed=3, ai=ai)
    A, I = Fr(a), Fr(ai)
    fr, ufr = L["fr"], L["ufr"]
    xi0, xi1 = L["xi"]
    yfu = c[1] + D / 2 + jet  # outer face of the jettied upper front wall
    # balcony over the entrance: deck x -26..2, out to y = yfu + 6.5, on four posts; sill box through the wall gap
    bx0, bx1, by1 = -26.0, 2.0, yfu + 6.5
    deck(I, col, bx0, bx1, yfu, by1, Hs, rng=rng, tag="Balcony")
    I.box('Timber', (-12.0, yfu - 1.0, Hs - 0.5), (13.0, 2.6, 1.0), 0.12)
    col.box("Balcony", (-12.0, yfu - 1.2, Hs - 0.6), (12.6, 3.0, 1.2))
    railing(I, col, (bx0 + 0.3, by1 - 0.3), (bx1 - 0.3, by1 - 0.3), Hs)
    for x in (bx0 + 0.3, bx1 - 0.3):
        railing(I, col, (x, yfu + 0.2), (x, by1 - 0.3), Hs)
    PF = Fr(ai, (0.0, by1 - 0.8, 0.0), 0.0)
    for x in (bx0 + 0.8, bx1 - 0.8):
        PF.box('DarkStone', (x, 0, 0.6), (2.2, 2.2, 1.2), 0.2)
        PF.box('Timber', (x, 0, (Hs - 1.6 + 1.2) / 2), (1.4, 1.4, Hs - 1.6 - 1.2), 0.18)
        col.fbox(PF, "Post", (x, 0, (Hs - 1.6) / 2), (1.4, 1.4, Hs - 1.6))
        sg = 1 if x < 0 else -1
        bar(PF, 'Timber', (x + sg * 0.6, Hs - 7.0), (x + sg * 4.0, Hs - 3.2), 0.6, 0.8, v=0.0, both=True)
    bar(PF, 'Timber', (bx0, Hs - 2.8), (bx1, Hs - 2.8), 0.9, 1.2, v=0.0, both=True)
    BF = Fr(ai, (0.0, by1, 0.0), 0.0)
    banner(BF, (-19.0, -0.1, Hs + 3.4), 0.0, 4.0, 8.0, 'Cloth')
    banner(BF, (-5.0, -0.1, Hs + 3.4), 0.0, 4.0, 8.0, 'ClothBlue')
    banner(Fr(ai, ufr["F"].c), (13.0, 0.5, He - 1.2), 0.0, 4.0, 9.5, 'Cloth')
    hang_sign(Fr(ai, fr["F"].c), (1.5, 0.6, 20.0), 0.0, MUG_ICON, 'Gold')
    # fireplace on the right wall, its chimney up the gable outside
    fireplace(I, (xi1, -12.0, 1.0), PI / 2, 10.0, 22.5)
    smoke = chimney(A, W / 2 + 0.6, W / 2 + 5.6, -14.5, -9.5, 62.0, 'Stone')
    print(f"SMOKE Inn local (Roblox axes) = ({smoke[0]:.1f}, {smoke[2]:.1f}, {-smoke[1]:.1f})")
    # ground floor: bar counter with barrels behind it, long tables and benches, chandeliers
    I.box('Timber', (20.5, -1.0, 2.9), (13.0, 2.4, 3.8), 0.15)
    I.box('Wood', (20.5, -1.2, 5.05), (14.0, 3.4, 0.5), 0.12)
    for x in (15.0, 20.5, 26.0):
        I.box('Timber', (x, -2.25, 2.9), (0.6, 0.3, 3.6), 0.05)
    for i, x in enumerate((15.5, 18.0, 22.5, 25.5)):
        I.cyl('Wood', (x, -1.0 + 0.4 * (i % 2), 5.3), 0.35, 0.4, 0.8, 6)
    for i, x in enumerate((16.0, 20.0, 24.0)):
        barrel(I, (x, 3.4, 1.0), i)
    table(I, (-2.0, -1.0, 1.0), 0.0, 16.0, 3.6)
    bench(I, (-2.0, -3.6, 1.0), 0.0, 15.0)
    bench(I, (-2.0, 1.6, 1.0), 0.0, 15.0)
    table(I, (12.0, -16.0, 1.0), PI / 2, 12.0, 3.6)
    bench(I, (9.4, -16.0, 1.0), PI / 2, 11.0)
    bench(I, (14.6, -16.0, 1.0), PI / 2, 11.0)
    chandelier(I, (-2.0, -1.0, 15.5), 0.0, 3.0)
    chandelier(I, (12.0, -16.0, 15.5), 0.0, 2.6, 6)
    # upper floor: guest beds, a table, chests
    for x in (8.0, 21.0):
        bed(I, (x, -26.5, Hs), 0.0)
    bed(I, (24.0, -6.0, Hs), PI / 2)
    table(I, (14.0, 2.0, Hs), 0.0, 8.0, 3.2)
    bench(I, (14.0, -0.8, Hs), 0.0, 7.0)
    for i, (x, y) in enumerate(((-24.5, 3.0), (-21.5, 4.0))):
        crate(I, (x, y, Hs), 0.4 * i)
    lantern(I, (4.0, -12.0, He - 1.0))
    lantern(I, (16.0, -2.0, He - 1.0))
    # yard: cobbles, spit-roast pit, trestle table, barrels, a lantern post
    flags(A, -35.0, 35.0, yfu + 3.7, 31.0, 0.35, 'Cobble', rng, (5.0, 4.2))
    spit_roast(I, (21.0, 24.0, 0.35), 0.0)
    table(I, (-20.0, 25.5, 0.35), 0.0, 12.0, 3.6)
    bench(I, (-20.0, 22.9, 0.35), 0.0, 11.0)
    bench(I, (-20.0, 28.1, 0.35), 0.0, 11.0)
    for i, (x, y) in enumerate(((31.5, 18.5), (33.0, 21.5), (29.0, 19.0))):
        barrel(I, (x, y, 0.35), i)
    lantern_post(I, (6.0, 27.5, 0.35), 0.0)
    bal = path[:-1] + [(-12.0, path[-1][1], Hs), (-12.0, by1 - 2.0, Hs)]
    return [path, bal], 2.0


def b_guild(a, ai, col):
    """100 x 80: Guild Hall. A tall stone hall with its gable to the front, buttressed side walls, arched door and
    windows, a gold shield on the gable and blue banners; inside a timber-trussed hall with a council table,
    chandeliers, a back gallery on a long 18-degree stair, bookshelves; a quest board in the front court."""
    rng = random.Random(4)
    c = (0.0, -6.0)
    W, D, Hs, He, rise = 72.0, 56.0, 18.0, 34.0, 30.0
    ops = {"F": [op("adoor", 0, 1, 22, 28), op("awin", -25, 6, 6, 16), op("awin", 25, 6, 6, 16)],
           "B": [op("awin", u, 20, 6, 10) for u in (-14, 0, 14)],
           "L": [op("awin", 2, 6, 6, 18), op("awin", 18, 6, 6, 18), op("awin", -17, 20, 6, 10)],
           "R": [op("awin", -2, 6, 6, 18), op("awin", -18, 6, 6, 18), op("awin", 17, 20, 6, 10)]}
    yi0 = c[1] - D / 2 + 2.0
    path, L = body(a, col, c, W, D, Hs, He, rise, ops, upper=None, ridge='y', floor='Paving', slab=(yi0, yi0 + 22.0),
                   stair='straight', seed=4, rows=12, ai=ai)
    A, I = Fr(a), Fr(ai)
    fr = L["fr"]
    for k, us in (("L", (-26.3, -9.0, 10.0, 26.3)), ("R", (-26.3, -10.0, 9.0, 26.3))):
        for u in us:
            buttress(fr[k], col, u, He - 4.0, 4.5, 3.4, rng)
    # gable shield
    G = fr["F"]
    G.prism('Gold', [(x * 3.4, He + 10.0 + z * 3.4) for x, z in SHIELD_ICON], 0.6, 1.4, 0.08)
    G.prism('Rune', [(x * 2.2, He + 10.0 + z * 2.2) for x, z in SHIELD_ICON], 1.4, 1.6, 0.04)
    FI = Fr(ai, G.c, G.rz)
    for u in (-16.0, 16.0):
        banner(FI, (u, 0.5, He - 1.5), 0.0, 4.5, 13.0, 'ClothBlue')
    # trusses, chandeliers, banners inside
    for y in (-22.0, -6.0, 10.0):
        truss(Fr(ai, (c[0], y, 0.0), 0.0), W - 2.0, He - 0.7, rise - 2.6)
    for y in (-6.0, 10.0):
        chandelier(I, (0.0, y, 25.5), 0.0, 3.4, 10)
    xi0, xi1 = L["xi"]
    for x, rz in ((xi0, -PI / 2), (xi1, PI / 2)):
        for y, h in ((4.0, 13.0), (-14.0, 9.0)):
            banner(Fr(ai, (x, y, 0.0), rz), (0.0, 0.0, 31.0), 0.0, 4.5, h, 'ClothBlue')
    table(I, (0.0, 2.0, 1.0), PI / 2, 22.0, 4.6)
    for x in (-3.7, 3.7):
        bench(I, (x, 2.0, 1.0), PI / 2, 20.0)
    table(I, (0.0, -15.0, 1.0), 0.0, 10.0, 4.0)
    weapon_rack(I, (-24.0, -18.5, 1.0), 0.0, 7.0)
    for i, (x, y) in enumerate(((22.0, -17.0), (25.5, -17.5))):
        crate(I, (x, y, 1.0), 0.3 * i)
    # gallery: bookshelves on the back wall, a reading table, chests
    for x in (-27.0, -18.0, -9.0):
        potion_shelf(I, (x, yi0 + 1.1, Hs), 0.0, 8.0, 9.0)
    table(I, (-18.0, -15.0, Hs), 0.0, 9.0, 3.4)
    bench(I, (-18.0, -12.2, Hs), 0.0, 8.0)
    for i, (x, y) in enumerate(((29.0, -14.0), (30.5, -17.5))):
        crate(I, (x, y, Hs), 0.4 * i)
    # front court: paving, quest board, lantern posts
    yf = c[1] + D / 2
    flags(A, -34.0, 34.0, yf + 5.2, 39.0, 0.35, 'Paving', rng, (4.4, 3.8))
    quest_board(I, (-22.0, 31.0, 0.35), 0.0)
    for x in (-14.0, 14.0):
        lantern_post(I, (x, 34.0, 0.35), 0.0 if x < 0 else PI)
    return [path], 2.0


def stall(F, col, x, y0, y1, h=5.5, z0=1.0):
    """Plank stall partition along y at x: end posts, stacked boards, a top rail; collision."""
    L = y1 - y0
    G = F.sub((x, (y0 + y1) / 2, 0.0), PI / 2)
    for u in (-L / 2 + 0.5, L / 2 - 0.5):
        G.box('Timber', (u, 0, z0 + (h + 1.5) / 2), (1.0, 1.0, h + 1.5), 0.15)
    for k in range(5):
        G.box('Wood', (0, 0, z0 + 0.55 + k * h / 5.6), (L - 1.4, 0.45, h / 5.6 - 0.1), 0.08)
    bar(G, 'Timber', (-L / 2 + 1.0, z0 + h + 0.2), (L / 2 - 1.0, z0 + h + 0.2), 0.6, 0.7, v=0.0, both=True)
    if col is not None:
        col.fbox(G, "Stall", (0, 0, z0 + (h + 1.0) / 2), (L, 0.8, h + 1.0))


def b_stable(a, ai, col):
    """66 x 48: Mount Stable. Timber frame on a stone plinth, open front on posts with knee braces, half slate and half
    thatch roof, a hay loft at the back on an 18-degree stair; three open stalls with troughs and hay, saddle racks."""
    rng = random.Random(5)
    c = (0.0, -3.0)
    W, D, Hs, He = 58.0, 38.0, 14.0, 24.0
    yi0 = c[1] - D / 2 + 2.0
    ops = {"B": [op("win", u, 16, 5, 5) for u in (-14, 0, 14)],
           "L": [op("win", 6, 6, 6, 8), op("win", -8, 16, 5, 5)],
           "R": [op("win", -6, 6, 6, 8), op("win", 8, 16, 5, 5)]}
    path, L = body(a, col, c, W, D, Hs, He, 14.0, ops, lower='timber', upper=None, roof_suf='Roof', roof2='Thatch',
                   slab=(yi0, yi0 + 22.0), floor='Path', open_front=True, entry_x=-20.0, stair='straight', seed=5,
                   ai=ai)
    A, I = Fr(a), Fr(ai)
    xi0, xi1 = L["xi"]
    yf = c[1] + D / 2
    FF = Fr(a, (c[0], yf, 0.0), 0.0)
    posts = (-W / 2 + 0.8, -14.0, -2.0, 10.0, 22.0, W / 2 - 0.8)
    for x in posts:
        FF.box('DarkStone', (x, -0.8, 0.7), (2.4, 2.4, 1.4), 0.2)
        FF.box('Timber', (x, -0.8, (He - 1.2 + 1.4) / 2), (1.6, 1.6, He - 1.2 - 1.4), 0.18)
        col.fbox(FF, "Post", (x, -0.8, He / 2), (1.6, 1.6, He))
        for sg in (-1, 1):
            if abs(x + sg * 3.0) < W / 2:
                bar(FF, 'Timber', (x + sg * 0.7, He - 5.0), (x + sg * 3.6, He - 1.4), 0.6, 0.9, v=-0.8, both=True)
    bar(FF, 'Timber', (-W / 2, He - 0.7), (W / 2, He - 0.7), 1.3, 1.8, v=-0.9, both=True)
    # stalls under and in front of the loft, posts carrying the loft edge
    stall(Fr(ai, (0, 0, 0), -PI / 2), col, -(yi0 + 12.0), -14.0, 22.0)  # back boards along x
    for x in (-14.0, -2.0, 10.0, 22.0):
        stall(I, col, x, yi0 + 12.5, yi0 + 29.0)
        I.box('Timber', (x, yi0 + 21.4, (Hs - 1.6 + 1.0) / 2), (1.2, 1.2, Hs - 1.6 - 1.0), 0.15)
    for i, x in enumerate((-8.0, 4.0, 16.0)):
        trough(I, (x, yi0 + 14.2, 1.0), 0.0, 7.0)
        hay(I, (x + 3.0 * (1 if i % 2 else -1), yi0 + 24.0, 1.0), 0.3 * i)
        I.ico('Thatch', (x - 2.0, yi0 + 19.0, 1.2), 1.8, 1, (1.6, 1.3, 0.45), 0.3, 80 + i)
    for y in (-4.0, 4.5):
        saddle_rack(I, (xi1 - 1.6, y, 1.0), PI / 2)
    weapon_rack(I, (xi1 - 0.6, 10.0, 1.0), PI / 2, 6.0)
    lantern(I, (-8.0, yi0 + 22.6, Hs - 2.2))
    lantern(I, (16.0, yi0 + 22.6, Hs - 2.2))
    # loft: hay bales and sacks
    for i, (x, y) in enumerate(((-22.0, -8.0), (-17.5, -8.5), (-20.0, -11.5), (-24.0, -2.0), (24.0, -2.0),
                                (23.0, -6.0), (-12.0, -1.0))):
        hay(I, (x, y, Hs), 0.4 * (i % 3))
    hay(I, (-20.0, -9.0, Hs + 2.4), 0.2)
    crate(I, (6.0, -1.5, Hs), 0.3)
    # yard: earth pad, trough, hitching rail, hay, a cart, the shoe sign
    A.box('Path', (0.0, yf + 5.2, 0.15), (W + 4.0, 6.0, 0.3), 0.25)
    trough(I, (-27.0, yf + 5.0, 0.3), 0.0, 7.0)
    H = Fr(ai, (24.0, yf + 6.0, 0.3), 0.0)
    for x in (-3.5, 3.5):
        H.box('Timber', (x, 0, 2.2), (0.9, 0.9, 4.4), 0.12)
    H.box('Timber', (0, 0, 3.9), (8.6, 0.7, 0.6), 0.1)
    hay(I, (31.0, yf + 2.5, 0.3), 1.1)
    hang_sign(Fr(ai, (-14.0, yf, 0.0), 0.0), (0.0, 0.0, 17.0), 0.0, SHOE_ICON, 'Iron')
    return [path], 2.0


BUILDINGS = [("Blacksmith", b_blacksmith), ("Alchemy", b_alchemy), ("Inn", b_inn), ("GuildHall", b_guild),
             ("Stable", b_stable)]


# ------------------------------------------------------------------ groups, report, renders
def build_buildings():
    """Each building is two assets with the same origin: <Name> (shell: walls, roofs, chimney, yard) and <Name>Int
    (floors, stairs, railings, furniture and props), so no mesh passes CAP; place both at the same CFrame."""
    reset()
    objs, origins = [], {}
    for i, (name, fn) in enumerate(BUILDINGS):
        if not want(name):
            continue
        x = 160.0 * i
        a, ai = Asset(name, (x, 0, 0)), Asset(name + "Int", (x, 0, 0))
        col = Col(name)
        paths, cut = fn(a, ai, col)
        objs += finish(a, seed=i) + finish(ai, seed=i + 50)
        origins[name] = origins[name + "Int"] = x
        WALKS.extend((name, p) for p in paths)
        shot(name, x, None, cut)
    return objs, origins


GROUPS["buildings"] = build_buildings


# ------------------------------------------------------------------ townhouses (closed doors: collision = walls, roof)
def canopy(a, u, yf, z, w=8.0, dep=3.2, suf='RoofBlue'):
    """Lean-to hood over a door in the front wall (face at y = yf): a slate pitch from the wall at z + 1.8 down to the
    eave at z, on two braced timber brackets."""
    roof(Fr(a, (u, yf + 0.6, z)), None, suf, w, 2 * dep, 1.8, ov=0.6, rows=4, th=0.6, sag=0.15, n=6, cap=False,
         sides=(1,))
    for x in (u - w / 2 + 0.6, u + w / 2 - 0.6):
        G = Fr(a, (x, yf, 0.0), PI / 2)  # u -> out of the wall (+y)
        bar(G, 'Timber', (0.0, z - 0.2), (dep + 0.5, z - 0.2), 0.7, 0.7, v=0.0, both=True)
        bar(G, 'Timber', (0.0, z - 2.8), (dep - 0.2, z - 0.5), 0.55, 0.6, v=0.0, both=True)


def bands(ufr, W, D2, z):
    """Floor beam round an upper storey (the floor line between its two levels)."""
    for k, F in ufr.items():
        L = W if k in "FB" else D2 - 1.2
        bar(F, 'Timber', (-L / 2, z), (L / 2, z), 0.9, 0.8)


def h_a(a, col):
    """Stone ground floor, jettied half-timbered upper storey, slate roof, brick chimney up the right gable."""
    W, D, Hs, He, rise = 26.0, 18.0, 13.0, 25.0, 11.0
    ops = {"F": [op("cdoor", -6, 1.0, 6, 8), op("win", 5.5, 4, 5, 5), op("win", -7, 15.5, 4.5, 6),
                 op("win", 6, 15.5, 4.5, 6)],
           "B": [op("win", -6, 4, 5, 5), op("win", 6, 4, 5, 5), op("win", 0, 15.5, 4.5, 6)],
           "L": [op("win", 0, 4, 4, 5), op("win", 0, 15.5, 4, 5)],
           "R": [op("win", -4.5, 4, 3, 5), op("win", -4.5, 15.5, 3, 5)]}
    shell(a, col, (0, 0), W, D, Hs, He, rise, ops, jetty=1.2, roof_suf='Roof', rows=8, seed=21)
    A = Fr(a)
    zt = He + rise + 4.5
    chimney(A, W / 2 + 0.8, W / 2 + 5.0, -2.2, 2.2, zt)
    col.box("Chimney", (W / 2 + 2.9, 0.0, zt / 2), (5.6, 5.8, zt))
    bench(A, (5.5, D / 2 + 3.2, 0.0), 0.0, 6.0)
    barrel(A, (-11.0, D / 2 + 2.6, 0.0))
    barrel(A, (-13.0, D / 2 + 5.2, 0.0), 1.0, 3.6, 1.5)
    col.box("Prop", (-11.8, D / 2 + 3.9, 2.1), (5.4, 6.4, 4.2))
    col.box("Prop", (5.5, D / 2 + 3.2, 1.2), (6.0, 1.9, 2.4))


def h_b(a, col):
    """Three storeys: stone ground floor, two jettied timber floors under a front gable, red tile roof, a brick chimney
    through the roof, crates by the door."""
    W, D, Hs, He, rise = 24.0, 20.0, 12.0, 33.0, 12.0
    ops = {"F": [op("cdoor", -5, 1.0, 6, 7.5), op("win", 5, 4, 5, 5)]
                + [op("win", u, z, 4.5, 6 if z < 20 else 5) for u in (-6, 6) for z in (14.5, 25.0)],
           "B": [op("win", -5, 4, 4.5, 5), op("win", 5, 4, 4.5, 5), op("win", 0, 14.5, 4.5, 6), op("win", 0, 25, 4.5, 5)],
           "L": [op("win", 0, 4, 4, 5), op("win", 3, 14.5, 4, 5), op("win", -3, 25, 4, 5)],
           "R": [op("win", 0, 4, 4, 5), op("win", -3, 14.5, 4, 5), op("win", 3, 25, 4, 5)]}
    fr, ufr, chh, D2 = shell(a, col, (0, 0), W, D, Hs, He, rise, ops, jetty=1.5, ridge='y', roof_suf='RoofRed',
                             rows=9, seed=22, ch=2.6)
    bands(ufr, W, D2, 22.6)
    A = Fr(a)
    zt = He + rise + 4.0
    chimney(A, -9.0, -5.0, -2.0, 2.0, zt, 'Brick', z0=Hs)
    col.box("Chimney", (-7.0, 0.0, (He + zt) / 2), (5.4, 5.4, zt - He))
    crate(A, (-11.0, D / 2 + 2.8, 0.0), 0.3)
    crate(A, (-11.3, D / 2 + 2.7, 3.2), 0.9, 2.4)
    crate(A, (-13.6, D / 2 + 5.4, 0.0), 0.1, 2.6)
    col.box("Prop", (-12.0, D / 2 + 3.8, 2.8), (5.6, 6.2, 5.6))


def h_c(a, col):
    """Half-timbered on a dark stone plinth, jettied, deep thatch, a stone chimney up the left gable, a lantern post."""
    W, D, Hs, He, rise = 27.0, 18.0, 12.0, 23.0, 10.0
    ops = {"F": [op("cdoor", 4, 1.0, 6, 8), op("win", -6, 5, 5, 5), op("win", -7, 14.5, 4.5, 5.5),
                 op("win", 7, 14.5, 4.5, 5.5)],
           "B": [op("win", -6, 5, 5, 5), op("win", 6, 5, 5, 5), op("win", 0, 14.5, 5, 5.5)],
           "L": [op("win", -5, 5, 3, 4.5), op("win", 4.5, 14.5, 3, 5)],
           "R": [op("win", 0, 5, 4, 5), op("win", 0, 14.5, 4, 5)]}
    shell(a, col, (0, 0), W, D, Hs, He, rise, ops, lower='timber', jetty=1.2, roof_suf='Thatch', rows=7, seed=23)
    A = Fr(a)
    A.box('DarkStone', (4.0, D / 2 + 0.8, 0.5), (7.5, 1.6, 1.0), 0.12)  # doorstep
    zt = He + rise + 4.0
    chimney(A, -W / 2 - 5.0, -W / 2 - 0.8, -2.2, 2.2, zt, 'Stone')
    col.box("Chimney", (-W / 2 - 2.9, 0.0, zt / 2), (5.6, 5.8, zt))
    lantern_post(A, (10.0, D / 2 + 3.6, 0.0), PI)
    col.box("Prop", (10.0, D / 2 + 3.6, 4.8), (1.2, 1.2, 9.6))
    barrel(A, (-11.5, D / 2 + 2.4, 0.0), 0.5)
    col.box("Prop", (-11.5, D / 2 + 2.4, 2.1), (3.4, 3.4, 4.2))


def h_d(a, col):
    """All stone, three storeys, blue slate roof gabled to the front, a slate hood on brackets over the door, ivy."""
    W, D, Hs, He, rise = 24.0, 20.0, 12.0, 32.0, 12.0
    ops = {"F": [op("cdoor", -4, 1.0, 6, 7.5), op("win", 6, 4, 4.5, 5)]
                + [op("win", u, z, 4.5, 5) for u in (-6, 6) for z in (14.5, 24.5)],
           "B": [op("win", u, z, 4.5, 5) for u in (-5, 5) for z in (4, 14.5, 24.5)],
           "L": [op("win", 0, z, 4, 5) for z in (4, 14.5, 24.5)],
           "R": [op("slit", 0, 4, 1.4, 5), op("win", 0, 14.5, 4, 5), op("win", 0, 24.5, 4, 5)]}
    fr, ufr, chh, D2 = shell(a, col, (0, 0), W, D, Hs, He, rise, ops, upper='stone', ridge='y', roof_suf='RoofBlue',
                             rows=9, seed=24, ch=2.6)
    A = Fr(a)
    canopy(a, -4.0, D / 2, 10.6)
    col.box("Hood", (-4.0, D / 2 + 2.0, 11.2), (9.2, 4.0, 1.6))
    ivy(fr["L"], -7.0, 7.0, 22.0, ops["L"], seed=5, stems=3)
    ivy(fr["F"], 8.0, 11.5, 20.0, ops["F"], seed=6, stems=1)
    barrel(A, (3.0, D / 2 + 2.4, 0.0), 0.2)
    crate(A, (6.5, D / 2 + 2.6, 0.0), 0.4, 2.8)
    col.box("Prop", (4.8, D / 2 + 2.5, 2.1), (7.4, 3.6, 4.2))


HOUSES = [("HouseA", h_a), ("HouseB", h_b), ("HouseC", h_c), ("HouseD", h_d)]


def build_houses():
    """Four closed townhouses (about 30 x 24 with roof and chimney, 2-3 storeys); collision: walls, roof slopes,
    chimney, door props."""
    reset()
    objs, origins = [], {}
    for i, (name, fn) in enumerate(HOUSES):
        if not want(name):
            continue
        x = 60.0 * i
        a = Asset(name, (x, 0, 0))
        fn(a, Col(name))
        objs += finish(a, seed=20 + i)
        origins[name] = x
        shot(name, x, None)
    return objs, origins


GROUPS["houses"] = build_houses


# ------------------------------------------------------------------ terrace kit
def ret_wall(F, col, H, blk, core, cope, wrap=(None, None), t=3.0, seed=0, cuts=(), ccuts=(), pl=None, ivy_on=False,
             spouts=(), tag="Wall"):
    """Retaining wall on frame F: face at v = 0 looking +v onto the low ground, top (the upper terrace) at z = H.
    blk / core / cope = u ranges of the coursed face, the dark core (v in [-t, 0]) and the cap course (v in [-t-0.2,
    1.4]); wrap = quoin parity at the -u / +u end as in stone_wall; cuts / ccuts = u ranges left open in the face / the
    cap (stairs); pl = plinth u range (default blk plus the corner wrap); a dark string course halfway up walls >= 12.
    Collision: one box per cap stretch over z 0..H."""
    rng = random.Random(seed)
    ba, bb = blk
    F.box('DarkStone', ((core[0] + core[1]) / 2, -t / 2, (H - 1.0) / 2), (core[1] - core[0], t, H - 1.0), 0.1)
    pa, pb = pl or (ba - (1.4 if wrap[0] == 0 else 0.0), bb + (1.4 if wrap[1] == 0 else 0.0))
    for a_, b_ in free(pa, pb, cuts):
        row(F, 'DarkStone', a_, b_, 0.0, 1.6, rng, (6.0, 9.0), (1.3, 1.5))
    n = max(1, round((H - 2.6) / 2.1))
    chh = (H - 2.6) / n
    for kc in range(n):
        za, zc = 1.6 + kc * chh, 1.6 + (kc + 1) * chh
        lo, hi = ba, bb
        for end, q in ((-1, wrap[0]), (1, wrap[1])):
            if q is None:
                continue
            Lq, ext = (5.5, 1.05) if kc % 2 == q else (3.2, 0.0)
            a_, b_ = (ba - ext, ba + Lq) if end < 0 else (bb - Lq, bb + ext)
            lo, hi = (b_, hi) if end < 0 else (lo, a_)
            block(F, 'DarkStone', a_ + 0.12, b_ - 0.12, za + 0.12, zc - 0.12, -0.2, 1.2, rng=rng)
        band = H >= 12 and kc == n // 2
        for a_, b_ in free(lo, hi, cuts):
            row(F, 'DarkStone' if band else 'Stone', a_, b_, za, zc, rng, (5.0, 8.0) if band else (3.5, 6.5),
                (1.2, 1.35) if band else (0.65, 1.05))
    for a_, b_ in free(cope[0], cope[1], ccuts):
        x = a_
        while b_ - x > 0.3:
            w = rng.uniform(3.4, 4.6)
            if b_ - x - w < 2.0:
                w = b_ - x
            tile(F, 'Paving', x + 0.06, x + w - 0.06, -t - 0.2, 1.4, H - 1.0, H + rng.uniform(-0.04, 0.04), ch=0.25,
                 rng=rng)
            x += w
        if col is not None:
            col.fbox(F, tag, ((a_ + b_) / 2, (1.2 - t) / 2, H / 2), (b_ - a_, t + 1.6, H))
        for i in range(int((b_ - a_) // 5)):  # moss creeping over the cap's lip
            F.ico('Moss', (rng.uniform(a_ + 1.0, b_ - 1.0), 1.15, H - 1.05), rng.uniform(0.6, 1.0), 1, (1.9, 0.75, 0.6),
                  0.3, seed + i)
    for u in spouts:  # drain spout with a damp streak under it
        F.box('DarkStone', (u, 0.9, H - 3.4), (1.1, 2.2, 0.9), 0.15)
        F.box('Iron', (u, 2.0, H - 3.3), (0.5, 0.1, 0.35), 0.0)
        for k in range(3):
            F.ico('Moss', (u + rng.uniform(-0.3, 0.3), 0.85, H - 4.5 - 1.4 * k), 0.75 - 0.15 * k, 1, (1.0, 0.4, 1.4),
                  0.3, seed + k)
    if ivy_on:
        ivy(F, ba + 2.0, bb - 2.0, H - 1.5, seed=seed, stems=2)


def t_straight(a, col, H):
    """Straight retaining wall, 24 long (x in [-12, 12]), face at y = 0 toward +y (low side), upper terrace at y < 0."""
    ret_wall(Fr(a), col, H, (-12, 12), (-12, 12), (-12, 12), seed=H, ivy_on=H == 16, spouts=(-5.0, 7.0))


def t_outer(a, col, H):
    """Outer (convex) corner: upper terrace in x < 0, y < 0; legs along y = 0 (x in [-12, 0]) and x = 0 (y in [-12, 0])."""
    ret_wall(Fr(a, (-6, 0, 0), 0.0), col, H, (-6, 6), (-6, 6), (-6, 7.4), wrap=(None, 0), seed=H + 1, spouts=(-2.0,))
    ret_wall(Fr(a, (0, -6, 0), -PI / 2), col, H, (-6, 6), (-6, 6), (-2.8, 6), wrap=(1, None), seed=H + 2,
             ivy_on=H == 8)


def t_inner(a, col, H):
    """Inner (concave) corner: low ground in x > 0, y > 0; legs along y = 0 (x in [0, 12]) and x = 0 (y in [0, 12])."""
    ret_wall(Fr(a, (6, 0, 0), 0.0), col, H, (-6, 6), (-9.2, 6), (-9.2, 6), seed=H + 3, spouts=(1.0,))
    ret_wall(Fr(a, (0, 6, 0), -PI / 2), col, H, (-6, 5.0), (-6, 9.0), (-6, 4.6), seed=H + 4, pl=(-6, 4.5))


def pier(F, x, y, z0, h, rng, w=3.0):
    """Free-standing stone pier at (x, y) from z0, h high: dark plinth, chamfered courses, a cap and a pyramid.
    Returns the apex height."""
    F.box('DarkStone', (x, y, z0 + 0.6), (w + 0.6, w + 0.6, 1.2), 0.2)
    n = max(1, round((h - 1.2) / 1.5))
    hh = (h - 1.2) / n
    for k in range(n):
        s = w if k % 2 == 0 else w - 0.18
        F.box('Stone', (x + rng.uniform(-0.04, 0.04), y + rng.uniform(-0.04, 0.04), z0 + 1.2 + hh * (k + 0.5)),
              (s, s, hh - 0.1), 0.22)
    zt = z0 + h
    F.box('Paving', (x, y, zt + 0.25), (w + 0.5, w + 0.5, 0.5), 0.15)
    F.cyl('DarkStone', (x, y, zt + 0.5), (w + 0.2) * 0.7071, 0.3, 0.9, 4, rz=PI / 4)
    return zt + 1.4


def t_stair(a, col, H):
    """Wall stair: a 24-long retaining wall H high (face y = 0, low ground +y) with a 12-wide stone stair projecting
    onto the low ground and climbing to the top of the wall. Flights of 8 rise at SLOPE degrees (1-stud risers), an
    8-deep landing between flights, stone cheek walls with parapets 3.4 above the walk, newels at the foot and lantern
    piers at the top. The top of the flight is at y = 1.4 (the wall's cap edge), the top landing runs to y = -6.6."""
    rng = random.Random(int(H) * 13)
    g = 1.0 / math.tan(RAD(SLOPE)) * 1.001
    run, LAND = 8 * g, 8.0
    prof = [(0.0, 0.0)]
    for j in range(int(H // 8)):
        s0, z0 = prof[-1]
        if j:
            prof.append((s0 + LAND, z0))
            s0 += LAND
        prof.append((s0 + run, z0 + 8.0))
    U = prof[-1][0]
    SE = U + 1.4  # the wall face, s from the foot
    yf = SE
    brks = [s for s, _ in prof]

    def walkz(s):
        if s <= 0:
            return 0.0
        for (s0, z0), (s1, z1) in zip(prof, prof[1:]):
            if s <= s1:
                return z0 + (z1 - z0) * (s - s0) / (s1 - s0)
        return float(H)

    def inv_lo(z):  # first s where the walk reaches z
        if z <= 0:
            return 0.0
        for (s0, z0), (s1, z1) in zip(prof, prof[1:]):
            if z1 >= z:
                return s0 + (s1 - s0) * (z - z0) / (z1 - z0)
        return math.inf

    def inv_hi(z):  # last s where the walk is still at or under z
        if z < 0:
            return -math.inf
        for (s0, z0), (s1, z1) in zip(prof, prof[1:]):
            if z1 > z:
                return s0 + (s1 - s0) * (z - z0) / (z1 - z0)
        return math.inf

    LT = lambda s: walkz(s) + 2.75  # top of the cheek blocks (the coping sits 2.8 .. 3.4 above the walk)
    W = Fr(a)
    G = Fr(a, (0, yf, 0), -PI / 2)  # u = s (toward the wall), v = +x
    M = Fr(a, (0, yf, 0), PI / 2)  # u = -s, v = -x (the faces looking -x)

    def slabs(s0, s1, z):
        ns = max(1, round((s1 - s0) / 3.6))
        for i in range(ns):
            a_, b_ = s0 + (s1 - s0) * i / ns, s0 + (s1 - s0) * (i + 1) / ns
            k = 3 if i % 2 == 0 else 2
            for j in range(k):
                tile(G, 'Paving', a_ + 0.06, b_ - 0.06, -6.9 + 13.8 * j / k + 0.06, -6.9 + 13.8 * (j + 1) / k - 0.06,
                     z - 1.5, z + rng.uniform(-0.03, 0.03), ch=0.22, rng=rng)

    def cheek_row(Fm, sg, vf, suf, sa, sb, za, zc, bw, dep):
        x = sa
        while sb - x > 0.6:
            w = rng.uniform(*bw)
            if sb - x - w < bw[0] * 0.6:
                w = sb - x
            s0, s1, z0, z1 = x + 0.12, x + w - 0.12, za + 0.12, zc - 0.12
            x += w
            d = rng.uniform(*dep)
            if LT(s0) >= z1:
                block(Fm, suf, *((s0, s1) if sg > 0 else (-s1, -s0)), z0, z1, vf - 0.2, d, rng=rng)
                continue
            s0 = max(s0, inv_lo(z0 + 0.4 - 2.75))  # trimmed under the sloping coping
            if s1 - s0 < 0.4:
                continue
            ss = {s0, s1} | {b for b in brks if s0 < b < s1}
            sx_ = inv_lo(z1 - 2.75)
            if s0 < sx_ < s1:
                ss.add(sx_)
            pts = [(s0, z0), (s1, z0)] + [(s, min(z1, LT(s))) for s in sorted(ss)[::-1]]
            Fm.prism(suf, [(sg * s, z) for s, z in pts], vf - 0.2, vf - 0.2 + d, 0.1)

    # the wall, open behind the stair
    ret_wall(W, col, H, (-12, 12), (-12, 12), (-12, 12), seed=H + 5, cuts=[(-8.6, 8.6)], ccuts=[(-6.9, 6.9)])
    # fill under the treads
    sa = inv_lo(1.3)
    G.prism('DarkStone', [(sa, 0.0), (SE + 0.2, 0.0), (SE + 0.2, H - 1.3)]
            + [(s, z - 1.3) for s, z in prof[::-1] if z - 1.3 > 0], -6.9, 6.9, 0.05)
    # foot slab, treads, landings
    for j in range(3):
        tile(G, 'Paving', -1.4, g - 0.1, -6.9 + 4.6 * j + 0.06, -6.9 + 4.6 * (j + 1) - 0.06, -0.6, 0.06, rng=rng)
    for (s0, z0), (s1, z1) in zip(prof, prof[1:]):
        if z1 == z0:
            slabs(s0, s1, z0)
            col.fbox(G, "Landing", ((s0 + s1) / 2, 0, z0 - 0.6), (s1 - s0, 13.8, 1.2))
            continue
        for k in range(0 if z0 > 0 else 1, round(z1 - z0)):  # k = 0 of an upper flight finishes the landing
            zt_ = z0 + k
            ns = rng.choice((2, 3))
            edges = [-6.9] + [-6.9 + 13.8 * i / ns + rng.uniform(-0.8, 0.8) for i in range(1, ns)] + [6.9]
            for v0, v1 in zip(edges, edges[1:]):
                tile(G, 'Paving', s0 + k * g - 0.15, s0 + (k + 1) * g + 0.05, v0 + 0.06, v1 - 0.06, zt_ - 1.5, zt_,
                     ch=0.22, rng=rng)
        col.ramp("Stair", G.p((s0, 0, z0)), G.p((s1, 0, z1)), 13.8, ext0=0.6)
    slabs(U, U + 8.0, H)
    col.fbox(G, "Landing", (U + 4.0, 0, H - 0.6), (8.0, 13.8, 1.2))
    G.box('DarkStone', (U + 6.0, 0, H - 2.8), (4.0, 13.8, 2.6), 0.1)  # bed of the top landing behind the wall
    # cheek walls: dark core, coursed faces (outer from the ground, inner above the treads), sloping coping
    cp = [(-0.2, 0.0), (SE + 0.2, 0.0), (SE + 0.2, H + 2.8)] + [(s, z + 2.8) for s, z in prof[::-1]] + [(-0.2, 2.8)]
    for sd in (1, -1):
        G.prism('DarkStone', cp, 6.9 if sd > 0 else -8.6, 8.6 if sd > 0 else -6.9, 0.05)
    nC = max(1, round((H + 1.2) / 2.1))
    chh = (H + 1.2) / nC
    courses = [(0.0, 1.6)] + [(1.6 + k * chh, 1.6 + (k + 1) * chh) for k in range(nC)]
    for Fm, sg in ((G, 1), (M, -1)):
        for vf, outer in ((8.6, True), (-6.9, False)):
            for kc, (za, zc) in enumerate(courses):
                s_a = max(0.0, inv_lo(za + 0.45 - 2.75))
                s_b = (SE - 0.9 if za < H - 1.5 else U - 0.3) if outer else min(U + 0.6, inv_hi(zc - 0.1))
                if s_b - s_a < 0.8:
                    continue
                dep = (1.3, 1.5) if outer and kc == 0 else (0.65, 1.05)
                cheek_row(Fm, sg, vf, 'DarkStone' if kc == 0 else 'Stone', s_a, s_b, za, zc,
                          (5.0, 8.0) if kc == 0 else (3.5, 6.5), dep)
    for sd in (1, -1):
        for (s0, z0), (s1, z1) in zip(prof, prof[1:]):
            ang = math.atan2(z1 - z0, s1 - s0)
            ns = max(1, round((s1 - s0) / 4.2))
            for i in range(ns):
                a_, b_ = s0 + (s1 - s0) * i / ns, s0 + (s1 - s0) * (i + 1) / ns
                sm = (a_ + b_) / 2
                G.box('Paving', (sm, sd * 7.8, walkz(sm) + 3.1), ((b_ - a_) / C(ang) - 0.08, 3.6, 0.6), 0.15, ry=-ang)
            col.fbox(G, "Cheek", ((s0 + s1) / 2, sd * 7.35, (z0 + 3.4) / 2), (s1 - s0, 2.5, z0 + 3.4))
            if z1 > z0:
                col.ramp("Cheek", G.p((s0, sd * 7.35, z0 + 3.4)), G.p((s1, sd * 7.35, z1 + 3.4)), 2.5, th=z1 - z0)
        G.ico('Moss', (rng.uniform(4, U * 0.6), sd * 9.2, 0.1), 1.2, 1, (2.2, 0.9, 0.7), 0.3, sd + 3)
        # newel at the foot, lantern pier at the top
        x = sd * 7.75
        pier(W, x, yf + 0.3, 0.0, 5.2, rng, w=2.9)
        col.box("Pier", (x, yf + 0.3, 3.2), (3.5, 3.5, 6.4))
        top = pier(W, x, -0.05, H - 1.0, 6.2, rng, w=2.6)
        W.cyl('Iron', (x, -0.05, top - 0.1), 0.35, 0.35, 0.4, 6)
        lantern(W, (x, -0.05, top + 0.3 + 2.7), 1.8)
        col.box("Pier", (x, -0.05, H + 2.4), (3.2, 3.2, 6.8))
    return [[(0, yf + 4.0, 0.0), (0, yf, 0.0)] + [(0, yf - s, z) for s, z in prof[1:]] + [(0, -6.0, float(H))]]


def ring_course(a, suf, R, N, za, zc, rng, off=0.0, dep=(0.65, 1.05), skip=None, slits=()):
    """One course of N chamfered blocks round a tower core of radius R (each block flat on the tangent plane);
    off turns the course by a fraction of a block (running bond); slits = block indices split by a glowing slit."""
    hw = R * math.tan(PI / N)
    for i in range(N):
        th = 2 * PI * (i + off) / N
        if skip and skip(th):
            continue
        T = Fr(a, (R * C(th), R * S(th), 0), th - PI / 2)
        d = rng.uniform(*dep)
        if i in slits:
            for u0, u1 in ((-hw + 0.1, -0.35), (0.35, hw - 0.1)):
                block(T, suf, u0, u1, za + 0.1, zc - 0.1, -0.2, d, rng=rng)
            T.box('Glow', (0, -0.1, (za + zc) / 2), (0.75, 0.3, zc - za - 0.3), 0.03)
        else:
            block(T, suf, -hw + 0.1, hw - 0.1, za + 0.1, zc - 0.1, -0.2, d, rng=rng)


def t_tower(a, col, kind):
    """Round terrace tower, ~18 across at the plinth, ~51 to the finial: battered dark plinth, coursed shaft with
    glowing slits, a gabled door porch at the front (+y), a corbel ring, and either a stone belvedere with four arched
    windows (A) or a timber hoarding with shuttered windows on twelve facets (B), under a conical slate roof."""
    rng = random.Random(31 if kind == 'A' else 37)
    R, N, PH = 7.6, 14, 4.8
    W = Fr(a)
    W.cyl('DarkStone', (0, 0, 0), R, R, 28.0, 28)
    hw = R * math.tan(PI / N)
    porch = lambda th: S(th) > 0 and abs(R * C(th)) - hw * S(th) < 3.1  # blocks reaching the door recess
    rows = [(0.0, 2.8, 'DarkStone', (1.5, 1.7)), (2.8, 5.2, 'DarkStone', (1.15, 1.3))]
    ch = (26.0 - 5.2) / 9
    rows += [(5.2 + k * ch, 5.2 + (k + 1) * ch, 'Stone', (0.65, 1.05)) for k in range(9)]
    for k, (za, zc, suf, dep) in enumerate(rows):
        sl = (0, 7) if k in (4, 8) else ((3, 10) if k == 7 else ())
        ring_course(a, suf, R, N, za, zc, rng, 0.5 * (k % 2), dep, skip=porch if za < 14.0 else None, slits=sl)
    ring_course(a, 'DarkStone', R, 21, 26.0, 27.0, rng, 0.0, (1.3, 1.45))
    ring_course(a, 'DarkStone', R, 21, 27.0, 28.0, rng, 0.5, (1.85, 2.0))
    # door porch
    T = Fr(a, (0, R, 0), 0.0)
    w, zs = 5.6, 6.6
    T.prism('DarkStone', [(-PH, 0), (PH, 0), (PH, 13.0), (0, 15.2), (-PH, 13.0)], -2.8, 0.0, 0.08)
    for k in range(8):
        za, zc = 13.0 * k / 8, 13.0 * (k + 1) / 8
        for u0, u1, z0, z1 in split(-PH, PH, za, zc, [(-w / 2, w / 2, 0.0, 13.0)]):
            block(T, 'Stone', u0 + 0.08, u1 - 0.08, z0 + 0.08, z1 - 0.08, -0.2, rng.uniform(1.0, 1.15), rng=rng)
    spandrel(T, 'Stone', 0.0, zs, w / 2, -w / 2, w / 2, 12.92, -0.2, 0.9)
    T.prism('Stone', [(-PH, 13.0), (PH, 13.0), (0, 15.2)], 0.0, 0.85, 0.06)
    geo.arch(a, 'DarkStone', T.p((0, 0.95, zs)), w, w / 2, 1.0, 1.2, T.rz, 12, 9)
    geo.door(a, T.p((0, 0.0, 0.0)), w, zs + w / 2, T.rz, wood='Wood', iron='Iron', arched=True, surround=None)
    sl_ = math.atan2(2.2, PH)
    for sd in (1, -1):
        T.box('Paving', (sd * PH / 2, -0.95, 14.4), (math.hypot(PH, 2.2) + 0.5, 4.2, 0.6), 0.15, ry=sd * sl_)
    T.box('DarkStone', (0, 1.6, 0.25), (w + 3.0, 2.0, 0.5), 0.12)
    col.fbox(T, "Wall", (0, -1.0, 7.6), (2 * PH, 3.6, 15.2))
    eave = 35.2
    if kind == 'A':
        R2, N2 = 8.6, 16
        W.cyl('DarkStone', (0, 0, 27.6), R2, R2, 7.8, 32)
        wins = [PI / 4 + PI / 2 * i for i in range(4)]
        hw2 = R2 * math.tan(PI / N2)
        near = lambda th: any(C(th - q) > 0 and R2 * abs(S(th - q)) < 1.1 + hw2 for q in wins)
        stage = ((28.0, 30.4), (30.4, 32.8), (32.8, 35.2))
        for k, (za, zc) in enumerate(stage):
            ring_course(a, 'Stone', R2, N2, za, zc, rng, 0.5 * (k % 2), (0.6, 0.9), skip=near)
        for q in wins:
            Tw = Fr(a, (R2 * C(q), R2 * S(q), 0), q - PI / 2)
            for za, zc in stage:
                for u0, u1, z0, z1 in split(-3.4, 3.4, za, zc, [(-1.1, 1.1, 29.0, 35.2)]):
                    block(Tw, 'Stone', u0 + 0.08, u1 - 0.08, z0 + 0.08, z1 - 0.08, -0.2, 1.1, rng=rng)
            spandrel(Tw, 'Stone', 0.0, 31.9, 1.1, -1.1, 1.1, 35.12, -0.2, 0.9)
            geo.arch(a, 'DarkStone', Tw.p((0, 0.75, 31.9)), 2.2, 1.1, 0.5, 0.6, Tw.rz, 10, 7)
            geo.window(a, Tw.p((0, 0.0, 29.0)), 2.2, 4.0, Tw.rz, frame='Timber', sill='DarkStone', glass='Glow',
                       shutters=None, arched=True)
        rsuf = 'Roof'
    else:
        a2, NF = 9.0, 12
        L = 2 * a2 * math.tan(PI / NF)
        W.cyl('Wood', (0, 0, 27.4), a2 / C(PI / NF) + 0.5, a2 / C(PI / NF) + 0.5, 0.6, NF)
        for i in range(NF):
            th = 2 * PI * (i + 0.5) / NF
            Tf = Fr(a, (a2 * C(th), a2 * S(th), 0), th - PI / 2)
            ops = [op('win', 0, 29.6, 1.8, 3.0)] if i % 2 == 0 else []
            timber_wall(Tf, None, L + 0.1, 28.0, 35.2, ops, t=1.2, seed=40 + i)
            Rr = Fr(a, (0, 0, 0), 2 * PI * i / NF)  # u = radial, under each corner of the hoarding
            Rr.box('Timber', (8.9, 0, 27.0), (2.8, 0.7, 0.8), 0.1)
            bar(Rr, 'Timber', (8.1, 23.6), (9.8, 26.7), 0.5, 0.55, v=0.0, both=True)
        rsuf = 'RoofBlue'
    geo.cone_roof(a, rsuf, (0, 0, eave), 9.6, 12.0, segs=16, overhang=0.9, thickness=0.5, rows=7, row_step=0.25)
    top = eave + 12.75
    W.lathe('Iron', (0, 0, top - 1.2), [(0.55, 0.0), (0.7, 0.5), (0.25, 1.0), (0.18, 3.6), (0.0, 4.4)], 8)
    W.ico('Gold', (0, 0, top + 1.6), 0.45, 1)
    W.prism('Cloth', [(0.2, top + 1.9), (3.0, top + 2.5), (0.2, top + 3.1)], -0.05, 0.05, 0.0)
    for yaw in (0.0, PI / 4):
        col.box("Wall", (0, 0, 2.6), (18.4, 18.4, 5.2), yaw)
        col.box("Wall", (0, 0, 15.6), (16.6, 16.6, 20.8), yaw)
        col.box("Wall", (0, 0, 30.6), (19.0, 19.0, 9.2), yaw)
        for zc_, s_ in ((37.2, 16.0), (41.2, 9.5), (45.2, 3.5)):
            col.box("Roof", (0, 0, zc_), (s_, s_, 4.0), yaw)


def t_fence(a, col):
    """Fence, 12 long on x (posts at -5.6, 0, 5.6 on stone footings), rails at 1.6 and 3.6 with pegs, X braces."""
    rng = random.Random(5)
    W = Fr(a)
    for x in (-5.6, 0.0, 5.6):
        W.box('DarkStone', (x, 0, 0.25), (1.6, 1.6, 0.7), 0.15)
        W.box('Timber', (x, 0, 2.55), (0.85, 0.85, 4.1), 0.15)
        W.cyl('Timber', (x, 0, 4.6), 0.62, 0.05, 0.6, 4, rz=PI / 4)
        for z in (1.6, 3.6):
            W.box('Wood', (x, 0.95, z), (0.3, 0.2, 0.3), 0.0)
    for z in (1.6, 3.6):
        bar(W, 'Wood', (-6.0, z + rng.uniform(-0.1, 0.1)), (6.0, z + rng.uniform(-0.1, 0.1)), 0.55, 0.45, v=0.65,
            both=True)
    for x0, x1 in ((-5.6, 0.0), (0.0, 5.6)):
        bar(W, 'Wood', (x0 + 0.5, 0.9), (x1 - 0.5, 4.1), 0.4, 0.35, v=0.0, both=True)
        bar(W, 'Wood', (x0 + 0.5, 4.1), (x1 - 0.5, 0.9), 0.4, 0.35, v=-0.05, both=True)
    col.box("Fence", (0, 0.15, 2.4), (12.0, 1.3, 4.8))


def t_gate(a, col):
    """Yard gate: a 12-wide opening between stone piers at x = +-7.8 (3.6 square, 8.4 high, hanging lanterns), two
    plank leaves swung open 90 degrees toward +y, no head beam. Fence12 pieces attach at x = +-9.6."""
    rng = random.Random(6)
    W = Fr(a)
    for sx in (-1, 1):
        x = sx * 7.8
        pier(W, x, 0.0, 0.0, 7.0, rng, w=3.0)
        W.box('Iron', (x, 1.9, 6.2), (0.25, 1.4, 0.25), 0.03)
        W.box('Iron', (x, 1.45, 5.8), (0.2, 0.2, 0.9), 0.03)
        lantern(W, (x, 2.5, 6.2), 1.6)
        col.box("Wall", (x, 0, 3.7), (3.6, 3.6, 7.4))
        L = Fr(a, (sx * 6.3, 1.8, 0), PI / 2)  # u = +y, v = -x
        for i in range(8):
            u = 0.4 + 0.72 * (i + 0.5)
            h = 4.4 + 0.5 * S(PI * (i + 0.5) / 8)
            L.box('Wood', (u, 0, 0.5 + h / 2), (0.68, 0.35, h), 0.08)
        for z in (1.4, 4.0):
            bar(L, 'Timber', (0.3, z), (6.2, z), 0.6, 0.8, v=0.0, both=True)
            L.box('Iron', (0.9, 0, z), (1.8, 0.95, 0.35), 0.04)
        bar(L, 'Timber', (0.8, 1.7), (5.8, 3.7), 0.5, 0.7, v=0.0, both=True)
        W.cyl('Iron', (sx * 6.3, 1.8, 0.6), 0.22, 0.22, 4.6, 6)
        col.box("Gate", (sx * 6.3, 5.0, 2.7), (0.6, 6.0, 5.4))
    return [[(0, 8.0, 0.0), (0, -6.0, 0.0)]]


def t_bridge(a, col):
    """Footbridge over a stream: 12 wide, 24 span (x in [-12, 12]); the deck arches 1.9 (17.6 degrees at the ends) and
    meets the banks (z = 0) by 17.5-degree aprons; three lofted beams on two timber arch ribs with struts, railings
    with braces on both sides, lantern posts at the ends, stone abutments x in +-[11, 15]."""
    rng = random.Random(9)
    W = Fr(a)
    zt = lambda x: 0.6 + 1.9 * (1 - (x / 12) ** 2)
    zr = lambda x: -2.6 + 2.6 * (1 - (x / 11) ** 2)
    for sx in (-1, 1):
        W.box('DarkStone', (sx * 13.0, 0, -2.0), (4.0, 15.4, 4.0), 0.1)
        Fa = Fr(a, (sx * 11.0, 0, 0), PI / 2 if sx > 0 else -PI / 2)
        for za, zc in ((-4.0, -2.6), (-2.6, -1.2)):
            row(Fa, 'Stone', -7.7, 7.7, za, zc, rng, (2.6, 4.4))
        for i in range(4):
            tile(Fa, 'Paving', -7.7 + 3.85 * i + 0.06, -7.7 + 3.85 * (i + 1) - 0.06, -1.2, 0.6, -1.2, 0.06, rng=rng)
        W.loft('Paving', [[(sx * 12.0, y, 0.0), (sx * 13.9, y, 0.0), (sx * 12.0, y, 0.6)] for y in (-6.1, 6.1)],
               bev=0.06)
    for i in range(20):
        xc = -12 + 1.2 * (i + 0.5)
        W.box('Wood', (xc, rng.uniform(-0.12, 0.12), zt(xc) - 0.3 + rng.uniform(-0.04, 0.02)),
              (1.1, 12.2 + rng.uniform(-0.3, 0.2), 0.6), 0.1, ry=-math.atan(-3.8 * xc / 144))
    xs = [-12.4 + 24.8 * i / 16 for i in range(17)]
    for y in (-5.6, 0.0, 5.6):
        W.loft('Timber', [[(x, y - 0.5, zt(x) - 0.6), (x, y + 0.5, zt(x) - 0.6), (x, y + 0.5, zt(x) - 2.0),
                           (x, y - 0.5, zt(x) - 2.0)] for x in xs], bev=0.08)
    xr = [-11.2 + 22.4 * i / 16 for i in range(17)]
    for y in (-5.6, 5.6):
        W.loft('Timber', [[(x, y - 0.4, zr(x) + 0.45), (x, y + 0.4, zr(x) + 0.45), (x, y + 0.4, zr(x) - 0.45),
                           (x, y - 0.4, zr(x) - 0.45)] for x in xr], bev=0.08)
        for x in (-8.0, -5.5, -2.5, 2.5, 5.5, 8.0):
            z0, z1 = zr(x) + 0.3, zt(x) - 1.9
            W.box('Timber', (x, y, (z0 + z1) / 2), (0.6, 0.6, z1 - z0), 0.1)
    xs2 = [-12.8 + 25.6 * i / 20 for i in range(21)]
    for sy in (-1, 1):
        y = sy * 6.5
        for x in (-8.0, -4.0, 0.0, 4.0, 8.0):
            W.box('Timber', (x, y, zt(x) + 1.05), (0.8, 0.8, 5.9), 0.12)
            W.cyl('Timber', (x, y, zt(x) + 4.0), 0.5, 0.05, 0.6, 4, rz=PI / 4)
        for sx in (-1, 1):
            x = sx * 12.8
            W.box('DarkStone', (x, y, 0.3), (1.8, 1.8, 0.8), 0.15)
            W.box('Timber', (x, y, 3.3), (1.1, 1.1, 6.0), 0.15)
            W.box('Timber', (x, y, 6.45), (1.5, 1.5, 0.3), 0.1)
            W.cyl('Iron', (x, y, 6.5), 0.35, 0.35, 0.4, 6)
            lantern(W, (x, y, 6.9 + 2.7), 1.8)
        for dz, th in ((3.7, 0.55), (1.9, 0.4)):
            W.loft('Timber', [[(x, y - th / 2, zt(x) + dz + th / 2), (x, y + th / 2, zt(x) + dz + th / 2),
                               (x, y + th / 2, zt(x) + dz - th / 2), (x, y - th / 2, zt(x) + dz - th / 2)]
                              for x in xs2], bev=0.06)
        Fy = Fr(a, (0, y, 0), 0.0)
        for x0, x1 in zip((-12.8, -8.0, -4.0, 0.0, 4.0, 8.0), (-8.0, -4.0, 0.0, 4.0, 8.0, 12.8)):
            bar(Fy, 'Timber', (x0 + 0.6, zt(x0) + 0.4), (x1 - 0.6, zt(x1) + 1.6), 0.35, 0.3, v=0.0, both=True)
    pts = [(-13.9, 0.0), (-12.0, 0.6)] + [(x, zt(x)) for x in (-8.0, -4.0, 0.0, 4.0, 8.0)] + [(12.0, 0.6), (13.9, 0.0)]
    for p, q in zip(pts, pts[1:]):
        lo, hi = (p, q) if p[1] < q[1] else (q, p)
        col.ramp("Deck", (lo[0], 0, lo[1]), (hi[0], 0, hi[1]), 12.2, 1.0, 0.6 if lo[1] == 0.0 else 0.0)
        for y in (-6.5, 6.5):
            col.ramp("Rail", (lo[0], y, lo[1] + 3.9), (hi[0], y, hi[1] + 3.9), 0.8, 4.4)
    for sx in (-1, 1):
        for sy in (-1, 1):
            col.box("Rail", (sx * 12.8, sy * 6.5, 3.2), (1.4, 1.4, 6.4))
    return [[(-17.0, 0, 0.0)] + [(x, 0, z) for x, z in pts] + [(17.0, 0, 0.0)]]


TERRACE = [("WallStraight8", lambda a, c: t_straight(a, c, 8)), ("WallStraight16", lambda a, c: t_straight(a, c, 16)),
           ("WallOuter8", lambda a, c: t_outer(a, c, 8)), ("WallOuter16", lambda a, c: t_outer(a, c, 16)),
           ("WallInner8", lambda a, c: t_inner(a, c, 8)), ("WallInner16", lambda a, c: t_inner(a, c, 16)),
           ("StairWall8", lambda a, c: t_stair(a, c, 8)), ("StairWall16", lambda a, c: t_stair(a, c, 16)),
           ("TowerA", lambda a, c: t_tower(a, c, 'A')), ("TowerB", lambda a, c: t_tower(a, c, 'B')),
           ("Fence12", t_fence), ("Gate", t_gate), ("Footbridge", t_bridge)]


def build_terrace():
    """Retaining walls (8 / 16 high: straight, outer and inner corner), wall stairs, round towers, fence, gate and
    footbridge. Walls: origin at the foot of the face line, low ground +y (Roblox -Z), the top at z = H."""
    reset()
    objs, origins = [], {}
    for i, (name, fn) in enumerate(TERRACE):
        if not want(name):
            continue
        x = 90.0 * i
        a = Asset(name, (x, 0, 0))
        paths = fn(a, Col(name))
        objs += finish(a, seed=90 + i)
        origins[name] = x
        WALKS.extend((name, p) for p in paths or ())
        shot(name, x, None)
    return objs, origins


GROUPS["terrace"] = build_terrace

PROPS = [("Dummy", dummy, [((0, 0, 4.4), (3.4, 3.4, 8.8))]),
         ("Target", target, [((0, -0.2, 3.5), (5.4, 3.0, 7.0))]),
         ("WindShrine", wind_shrine, [((0, 0, 1.05), (9.2, 9.2, 2.1)), ((0, 0, 6.75), (4.0, 2.8, 9.3))]),
         ("Barrel", barrel, [((0, 0, 2.1), (3.4, 3.4, 4.2))]),
         ("Crate", crate, [((0, 0, 1.6), (3.2, 3.2, 3.2))]),
         ("Cart", cart, [((0, 0, 2.15), (6.8, 8.4, 4.3)), ((0, 6.2, 2.3), (3.4, 6.0, 1.0))]),
         ("Bench", bench, [((0, 0, 1.2), (8.0, 1.9, 2.4))]),
         ("LanternPost", lantern_post, [((0, 0, 4.8), (1.8, 1.8, 9.6))]),
         ("Signpost", signpost, [((0, 0, 4.4), (2.0, 2.0, 8.8))])]


def build_props():
    """Free-standing props, each its own asset with its origin at its base centre, front = +y."""
    reset()
    objs, origins = [], {}
    for i, (name, fn, boxes) in enumerate(PROPS):
        if not want(name):
            continue
        x = 25.0 * i
        a = Asset(name, (x, 0, 0))
        fn(Fr(a), (0, 0, 0))
        col = Col(name)
        for c, s in boxes:
            col.box("Prop", c, s)
        objs += finish(a, seed=70 + i)
        origins[name] = x
        shot(name, x, None)
    return objs, origins


GROUPS["props"] = build_props
VIEW = (520, 640)


def report(group, objs, origins):
    bad, per, top = 0, {}, {}
    for o in objs:
        raw = sum(len(p.vertices) - 2 for p in o.data.polygons)
        n = etris(o)
        asset, suf = o.name.rsplit("_", 1)
        per[asset] = per.get(asset, 0) + n
        top[asset] = max(top.get(asset, (0, "")), (n, suf))
        ok = 0 < n <= CAP and len(o.data.uv_layers) > 0
        mods = "+".join(m.type[:5] for m in o.modifiers)
        print(f"{'PASS' if ok else 'FAIL'} {o.name}: tris={n} raw={raw} [{mods}]")
        bad += not ok
    print(f"---- {group} TRIS per asset:", per, "TOTAL", sum(per.values()))
    print(f"---- {group} MAX TRIS per mesh:", {k: f"{v[0]} {v[1]}" for k, v in top.items()})
    print(f"---- {group} MAX TRIS per mesh, shell+Int:", {k: max(v[0], top.get(k + "Int", (0,))[0]) for k, v in top.items()
                                                       if not k.endswith("Int")})
    ref = objs[0]
    pts = [ref.matrix_world @ v.co for v in ref.data.vertices]
    mn = Vector([min(p[i] for p in pts) for i in range(3)])
    mx = Vector([max(p[i] for p in pts) for i in range(3)])
    cc = (mn + mx) / 2
    print(f'LUAU {group} ref="{ref.name}" centre=Vector3.new({cc.x:.3f}, {cc.z:.3f}, {-cc.y:.3f}) origins=', origins)
    return bad


def _grab(f):
    im = bpy.data.images.load(f)
    px = np.empty(len(im.pixels), dtype=np.float32)
    im.pixels.foreach_get(px)
    bpy.data.images.remove(im)
    os.remove(f)
    return px.reshape(VIEW[1], VIEW[0], 4)


def strip(objs, name, x, size, cut_y, zc):
    """front | side | 45 degrees (+ a front cutaway through y = cut_y for enterable buildings) on a temporary ground
    plane, composited into art/renders/sanct_village_<asset>.png."""
    from common import material
    mine = [o for o in objs if o.name.rsplit("_", 1)[0] in (name, name + "Int")]
    for o in bpy.context.scene.objects:
        if o.type == 'MESH':
            o.hide_render = o not in mine
    pts = [o.matrix_world @ Vector(b) for o in mine for b in o.bound_box]
    mn = Vector([min(p[i] for p in pts) for i in range(3)])
    mx = Vector([max(p[i] for p in pts) for i in range(3)])
    c, r = (mn + mx) / 2, (mx - mn).length / 2
    gm = bpy.data.meshes.new("zzGround")
    g = 3.0 * r
    gm.from_pydata([(c.x - g, c.y - g, -0.02), (c.x + g, c.y - g, -0.02), (c.x + g, c.y + g, -0.02),
                    (c.x - g, c.y + g, -0.02)], [], [(0, 1, 2, 3)])
    gm.materials.append(material('Grass'))
    ground = bpy.data.objects.new("zzGround", gm)
    bpy.context.scene.collection.objects.link(ground)
    arrs = []
    for k, (az, el) in enumerate(((180, 8), (90, 8), (135, 28))):
        f = f"{VIEWS}__tmp_{k}.png"
        render(f, target=c, distance=r * 2.95, elev_deg=el, azim_deg=az, size=VIEW)
        arrs.append(_grab(os.path.join(RENDERS, f)))
    if cut_y is not None:
        dg = bpy.context.evaluated_depsgraph_get()
        cuts = []
        for o in mine:
            bm = bmesh.new()
            bm.from_object(o, dg)
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, cut_y, 0),
                                   plane_no=(0, 1, 0), clear_outer=True)
            for f_ in bm.faces:
                f_.smooth = False
            me = bpy.data.meshes.new(o.name + "Cut")
            bm.to_mesh(me)
            bm.free()
            me.materials.append(o.data.materials[0])
            oc = bpy.data.objects.new(o.name + "Cut", me)
            bpy.context.scene.collection.objects.link(oc)
            oc.location = o.location
            cuts.append(oc)
            o.hide_render = True
        f = f"{VIEWS}__tmp_cut.png"
        render(f, target=(c.x, c.y, mn.z + (mx.z - mn.z) * 0.4), distance=r * 2.6, elev_deg=14, azim_deg=180,
               size=VIEW)
        arrs.append(_grab(os.path.join(RENDERS, f)))
        for oc in cuts:
            me = oc.data
            bpy.data.objects.remove(oc)
            bpy.data.meshes.remove(me)
    bpy.data.objects.remove(ground)
    bpy.data.meshes.remove(gm)
    out = np.concatenate(arrs, axis=1)
    im = bpy.data.images.new(f"strip_{name}", out.shape[1], out.shape[0], alpha=True)
    im.pixels.foreach_set(out.ravel())
    path = os.path.join(RENDERS, f"{VIEWS}_{name}.png")
    im.filepath_raw, im.file_format = path, 'PNG'
    im.save()
    bpy.data.images.remove(im)
    print("STRIP", path, f"size={tuple(round(v, 1) for v in (mx - mn))}")
    for o in bpy.context.scene.objects:
        o.hide_render = False


def main():
    grp = ARGS[0] if ARGS else "all"
    bad = 0
    for g in (list(GROUPS) if grp == "all" else [grp]):
        SHOTS.clear()
        WALKS.clear()
        objs, origins = GROUPS[g]()
        if not objs:
            print("NOTHING BUILT for", g, ONLY)
            bad += 1
            continue
        failed = report(g, objs, origins)
        for name, p in WALKS:
            failed += walk(name, p) > 0
        for s in SHOTS:
            strip(objs, *s)
        bad += failed
        if ONLY is None and not failed:  # renders first; a group that fails a check is not exported
            export_glb(objs, f"{PREFIX}_{g}{'_phone' if PHONE else ''}.glb")
    if ONLY is None and COLS and not bad:
        save_collision()
    print("RESULT", "FAIL" if bad else "OK", bad)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()

"""ARENA kit: Giants' Rest arena (Gameeee): SleepingGiant_A (static body), SleepingGiantHead_A, SleepingGiantArm_A,
ArenaWall_A/B/C, ArenaPillar_A, BossGate_A, ArcherPerch_A. Run:
blender -b --python art/arena_kit/build.py  ->  art/export/arena_kit.glb + art/renders/arena_kit_*.png
Every part is a rounded, noise-displaced block (blob) built in Roblox axes, converted to Blender axes
(Roblox (x,y,z) = Blender (x,z,-y)) and boolean-unioned per material, so there is no hidden interior geometry."""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

D = math.radians


class Fr:
    """Roblox coordinates -> Blender local coordinates around origin o (Roblox axes)."""
    def __init__(s, o=(0, 0, 0)):
        s.o = Vector(o)

    def v(s, p):
        return Vector((p[0] - s.o.x, -(p[2] - s.o.z), p[1] - s.o.y))

    def back(s, co):
        return (co.x + s.o.x, co.z + s.o.y, -co.y + s.o.z)


def to_blender(bm, fr):
    for v in bm.verts:
        v.co = fr.v(v.co)
    return bm


def blob(fr, c, size, r=0.5, edge=2.0, amp=0.0, seed=0, freq=0.15, yaw=0.0, rz=0.0, mask=None):
    """Rounded box, centre c, size in Roblox axes; vertices pushed along their normal by noise."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    for ax in range(3):
        n = max(1, round(size[ax] / edge))
        if n > 1:
            es = [e for e in bm.edges if abs(e.verts[0].co[ax] - e.verts[1].co[ax]) > 1e-4]
            bmesh.ops.subdivide_edges(bm, edges=es, cuts=n - 1, use_grid_fill=True)
    h = [s / 2 for s in size]
    r = min(r, *h)
    for v in bm.verts:
        q = Vector([max(-(h[i] - r), min(h[i] - r, v.co[i])) for i in range(3)])
        d = v.co - q
        if d.length > 1e-6:
            v.co = q + d.normalized() * r
    rot = Matrix.Rotation(D(yaw), 3, 'Y') @ Matrix.Rotation(D(rz), 3, 'Z')
    for v in bm.verts:
        v.co = rot @ v.co + Vector(c)
    if amp:
        bm.normal_update()
        off = Vector((seed * 7.31, seed * 3.17, seed * 5.71))
        moves = []
        for v in bm.verts:
            m = mask(v.co) if mask else 1.0
            moves.append(v.normal * amp * m * noise.noise(v.co * freq + off))
        for v, mv in zip(bm.verts, moves):
            v.co += mv
    return to_blender(bm, fr)


def box(fr, c, size, yaw=0.0, rz=0.0):
    return blob(fr, c, size, r=0.0, edge=1e9, yaw=yaw, rz=rz)


def prism(fr, poly, ext, bevel=0.0):
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new(Vector(p)) for p in poly])
    res = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=Vector(ext), verts=[g for g in res["geom"] if isinstance(g, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect='EDGES')
    return to_blender(bm, fr)


def frustum(fr, y0, y1, h0, h1):
    """Square frustum, half size h0 at y0 and h1 at y1, centred on the origin axis."""
    bm = bmesh.new()
    lo = [bm.verts.new(Vector((sx * h0, y0, sz * h0))) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    hi = [bm.verts.new(Vector((sx * h1, y1, sz * h1))) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    bm.faces.new(lo)
    bm.faces.new(hi)
    for i in range(4):
        bm.faces.new([lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.2, segments=1, affect='EDGES')
    return to_blender(bm, fr)


def to_obj(bm, nm):
    me = bpy.data.meshes.new(nm)
    bm.to_mesh(me)
    o = bpy.data.objects.new(nm, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def kill(o):
    me = o.data
    bpy.data.objects.remove(o)
    bpy.data.meshes.remove(me)


def bool_apply(base, other, op):
    m = base.modifiers.new("b", "BOOLEAN")
    m.operation, m.object, m.solver = op, other, 'EXACT'
    bpy.context.view_layer.objects.active = base
    bpy.ops.object.modifier_apply(modifier=m.name)


def solid(bms, cuts=()):
    """Union every bmesh, then subtract the union of the cutters; returns one bmesh."""
    objs = [to_obj(b, "u") for b in bms]
    base = objs[0]
    for o in objs[1:]:
        bool_apply(base, o, 'UNION')
        kill(o)
    if cuts:
        co = [to_obj(b, "c") for b in cuts]
        cb = co[0]
        for o in co[1:]:
            bool_apply(cb, o, 'UNION')
            kill(o)
        bool_apply(base, cb, 'DIFFERENCE')
        kill(cb)
    out = bmesh.new()
    out.from_mesh(base.data)
    kill(base)
    return out


def moss(fr, a, stone, prints, seed=1, nmin=0.45, up=0.22, down=0.3):
    """Skin the up-facing faces of `stone` inside the footprints (cx, cz, hx, hz, y0, y1; Roblox axes) with a Moss shell."""
    stone.normal_update()
    sel = set()
    for f in stone.faces:
        if f.normal.z < nmin:
            continue
        rx, ry, rz = fr.back(f.calc_center_median())
        for cx, cz, hx, hz, y0, y1 in prints:
            if not (y0 <= ry <= y1):
                continue
            dx, dz = (rx - cx) / hx, (rz - cz) / hz
            if dx * dx + dz * dz < 1 + 0.45 * noise.noise(Vector((rx, ry, rz)) * 0.35 + Vector((seed, 0, 0))):
                sel.add(f)
                break
    bm = a.bm("Moss")
    tb = {}
    for f in sel:
        for v in f.verts:
            if v not in tb:
                tb[v] = (bm.verts.new(v.co + v.normal * up), bm.verts.new(v.co - v.normal * down))
    for f in sel:
        vs = list(f.verts)
        try:
            bm.faces.new([tb[v][0] for v in vs])
            bm.faces.new([tb[v][1] for v in reversed(vs)])
        except ValueError:
            pass
        for l in f.loops:
            if sum(1 for g in l.edge.link_faces if g in sel) == 1:
                v0, v1 = l.vert, l.link_loop_next.vert
                try:
                    bm.faces.new([tb[v0][1], tb[v1][1], tb[v1][0], tb[v0][0]])
                except ValueError:
                    pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return len(sel)


# ---------------------------------------------------------------- Sleeping Giant (world coordinates)
BODY_O = (70, -1.06, -430)   # Torso centre projected to the Torso bottom
HEAD_O = (40, 10, -430)      # HeadGroup:GetPivot() position
ARM_O = (86, 10, -410)       # RightArm:GetPivot() position (the pivot is turned 90 deg about Y; mesh stays world aligned)
GIANT_AMP, GIANT_FREQ = 0.4, 0.12


def giant_body(a):
    fr = Fr(BODY_O)
    S = [  # (centre, size, radius, seed)
        ((70, 8.94, -431), (50, 20, 30), 3.0, 1),          # Torso (z trimmed to -416: clear of the animated arm)
        ((66, 20.94, -430), (36, 8, 28), 2.5, 2),          # Chest
        ((43.9, 9.94, -430), (7.4, 10, 14), 1.8, 3),       # Neck (front end at x 40.2: gap to the head)
        ((104, 6.94, -430), (22, 14, 28), 2.5, 4),         # Pelvis
        ((100, 7.2, -430), (4, 14.6, 28.6), 1.2, 5),       # belt band
        ((130.5, 5.94, -438), (35, 11, 12), 2.2, 6),       # LegL
        ((128, 5.94, -421), (44, 11, 12), 2.2, 7),         # LegR
        ((150, 4.94, -438), (10, 7, 14), 1.8, 8),          # FootL
        ((152, 4.94, -421), (10, 7, 14), 1.8, 9),          # FootR
        ((72, 9.94, -450.55), (40, 9, 9.9), 2.2, 10),      # ArmL
        ((48, 7.94, -452), (10, 6, 10), 1.6, 11),          # HandL
        ((82, 12.3, -424.5), (7, 3.5, 9), 1.4, 12),        # broken shoulder slab for variety on the torso side
    ]
    bms = [blob(fr, c, s, r=r, edge=2.0, amp=GIANT_AMP, seed=sd, freq=GIANT_FREQ) for c, s, r, sd in S]
    cuts = []
    # chest crack: zigzag groove, the Neon part ChestCrack (66,25.24,-428, yaw 20, 10 x 0.6 x 1.4) lies along it
    for i, (off, jy, lat) in enumerate(((-3.4, -10, 0.3), (0, 8, -0.3), (3.4, -6, 0.2))):
        y = D(20)
        cx, cz = 66 + off * math.cos(y) - lat * math.sin(y), -428 - off * math.sin(y) - lat * math.cos(y)
        cuts.append(box(fr, (cx, 24.94, cz), (4.2, 2.0, 2.4), yaw=20 + jy))
    for ex, ez in ((150, -438), (152, -421)):   # toe grooves on the +X end of both feet
        for dz in (-4.2, -1.4, 1.4, 4.2):
            cuts.append(box(fr, (ex + 4.5, 5.2, ez + dz), (2.4, 6.5, 0.7)))
    for dz in (-3.2, 0, 3.2):                    # finger grooves of the left hand (fingers point -X)
        cuts.append(box(fr, (44.1, 8, -452 + dz), (2.4, 5, 0.6)))
    stone = solid(bms, cuts)
    a.parts["Rock"] = stone
    pr = [(115, -433, 3.5, 3, 20, 40), (112, -425, 5.5, 5.5, 5, 40), (86.75, -427, 1.25, 3, 20, 40), (58, -439, 3.5, 6, 15, 40),
          (97, -437, 3.5, 4.5, 5, 40), (63, -425, 5, 3.5, 15, 40), (98, -439, 3.5, 4, 5, 40), (94, -425, 6, 5, 5, 40),
          (101, -427, 4, 6, 5, 40)]
    n = moss(fr, a, stone, pr, seed=3)
    return n


def giant_head(a):
    fr = Fr(HEAD_O)
    S = [
        ((27.4, 10.94, -430), (22.8, 18, 22), 3.2, 21),    # skull (rear face at x 38.8: gap to the neck at 40.2)
        ((22.4, 4.9, -430), (16.4, 5.9, 17), 1.8, 22),     # jaw
        ((16, 10.94, -430), (6, 6, 6), 1.4, 23),           # Nose
        ((16.5, 15.5, -430), (4.4, 6, 4.2), 1.2, 24),      # nose bridge
        ((18, 17.94, -430), (6, 5, 22.34), 1.6, 25),       # Brow
        ((19.5, 9.4, -438), (9, 3.0, 5.5), 1.2, 26),       # cheekbones
        ((19.5, 9.4, -422), (9, 3.0, 5.5), 1.2, 27),
    ]
    bms = [blob(fr, c, s, r=r, edge=1.6, amp=0.3, seed=sd, freq=0.18) for c, s, r, sd in S]
    cuts = [box(fr, (15.2, 13.2, ez), (6, 3.6, 3.6)) for ez in (-435, -425)]    # sockets, open toward -X
    cuts.append(box(fr, (15, 5.4, -430), (5.2, 1.1, 10)))                         # mouth line
    cuts.append(box(fr, (38.4, 19.6, -440.6), (3, 2.5, 3), yaw=30, rz=20))      # chipped corner
    cuts.append(box(fr, (30, 20.0, -428), (6, 1.0, 0.5), yaw=15))                # forehead crack
    stone = solid(bms, cuts)
    a.parts["Rock"] = stone
    return moss(fr, a, stone, [(35, -433, 6, 6, 10, 25)], seed=5)


def giant_arm(a):
    fr = Fr(ARM_O)
    S = [
        ((73.5, 10.94, -410), (24, 9, 8.4), 2.2, 31),      # upper arm (shoulder end at x 85.5)
        ((60.5, 10.74, -410), (20, 9.2, 8.6), 2.2, 32),    # forearm
        ((56.6, 10.9, -410), (2.2, 9.8, 8.8), 0.8, 33),    # wrist band
        ((50, 8.94, -409), (10, 6, 9.6), 1.6, 34),         # HandR
    ]
    bms = [blob(fr, c, s, r=r, edge=1.6, amp=0.3, seed=sd, freq=0.18) for c, s, r, sd in S]
    cuts = [box(fr, (46.1, 9, -409 + dz), (2.4, 5, 0.6)) for dz in (-2.4, 0, 2.4)]
    stone = solid(bms, cuts)
    a.parts["Rock"] = stone
    return moss(fr, a, stone, [(68, -410, 8, 3, 10, 20)], seed=7)


# ---------------------------------------------------------------- arena wall (local frame: X thickness, Y up, Z along)
def wall(a, variant):
    fr = Fr()
    sd = {"A": 41, "B": 42, "C": 43}[variant]
    mask = lambda p: 0.0 if abs(p[2]) > 6.3 else 1.0   # ends stay flat so neighbours abut
    bms = [blob(fr, (0, 7.2, 0), (4.8, 14.4, 14.2), r=0.35, edge=2.2, amp=0.1, seed=sd, freq=0.3, mask=mask)]
    bms.append(prism(fr, [(-4.1, 0, -7.0), (-2.2, 4.25, -7.0), (-1.5, 4.25, -7.0), (-1.5, 0, -7.0)], (0, 0, 14.0), bevel=0.2))  # talus skirt
    bms.append(box(fr, (-2.75, 13.4, 0), (1.7, 1.0, 14.0)))                  # ledge
    bms.append(box(fr, (-2.35, 4.62, 0), (0.55, 0.65, 13.8)))                 # band
    teeth = {
        "A": [(-5.6, 2.4, 2.0), (-3.3, 1.2, 1.8), (-1.0, 3.0, 2.2), (1.5, 1.8, 2.0), (4.0, 2.6, 2.2), (6.0, 1.4, 1.6)],
        "B": [(-5.8, 3.2, 2.2), (-3.9, 2.0, 1.8), (4.0, 1.0, 1.8), (5.8, 2.6, 2.0)],
        "C": [(-5.5, 0.9, 2.0), (-3.5, 0.4, 1.8), (-1.5, 1.1, 2.0), (1.0, 0.6, 2.2), (3.0, 1.0, 1.8), (5.2, 0.5, 2.0)],
    }[variant]
    rnd = random.Random(sd)
    for i, (z, h, w) in enumerate(teeth):
        x = rnd.uniform(-0.5, -0.1)
        bms.append(blob(fr, (x, 13.6 + (0.8 + h) / 2, z), (rnd.uniform(2.6, 3.6), 0.8 + h, w), r=0.3, edge=2.0,
                        amp=0.1, seed=sd + i, yaw=rnd.uniform(-8, 8)))
    if variant == "C":   # fallen blocks at the foot, inside the 14-long footprint
        bms.append(blob(fr, (3.9, 1.4, -2.0), (3.4, 2.8, 4.4), r=0.5, edge=2.0, amp=0.1, seed=50, yaw=20))
        bms.append(blob(fr, (4.4, 0.9, 3.6), (2.6, 1.8, 2.8), r=0.4, edge=2.0, amp=0.1, seed=51, yaw=-25, rz=6))
    cuts = []
    for sx, courses in ((1, (3.6, 7.2, 10.8)), (-1, (7.6, 10.6))):
        for y in courses:
            cuts.append(box(fr, (sx * 2.4, y, 0), (0.5, 0.22, 14.8)))
        edges = [0.0, *courses, 14.4] if sx == 1 else [4.4, *courses, 14.4]
        for lo, hi in zip(edges, edges[1:]):
            for z in rnd.sample([-5.0, -2.2, 0.6, 3.4, 5.8], 2):
                cuts.append(box(fr, (sx * 2.4, (lo + hi) / 2, z), (0.5, hi - lo - 0.3, 0.22)))
    stone = solid(bms, cuts)
    a.parts["Stone"] = stone
    pr = {"A": [(0, -1.5, 1.8, 1.4, 12, 20)], "B": [(0, -4.5, 1.6, 1.2, 12, 20), (0, 5.2, 1.5, 1.0, 12, 20)],
          "C": [(0.5, 0.5, 2.2, 3.0, 12, 20), (3.9, -2.0, 1.4, 1.8, 0, 5)]}[variant]
    moss(fr, a, stone, pr, seed=sd)


# ---------------------------------------------------------------- pillar (origin = plinth bottom centre; collider is local y 0.6 .. 20.6)
def pillar(a):
    fr = Fr()
    bms = [
        blob(fr, (0, 0.8, 0), (10.8, 1.6, 10.8), r=0.4, edge=2.2, amp=0.08, seed=61, freq=0.3),
        blob(fr, (0, 2.1, 0), (10.0, 1.0, 10.0), r=0.3, edge=2.2, amp=0.08, seed=62, freq=0.3),
        blob(fr, (0, 11.3, 0), (9.1, 17.8, 9.1), r=1.3, edge=2.2, amp=0.08, seed=63, freq=0.3),
        blob(fr, (0, 18.3, 0), (9.6, 0.8, 9.6), r=0.3, edge=2.2, amp=0.05, seed=64),
        blob(fr, (0, 20.65, 0), (10.0, 1.5, 10.0), r=0.5, edge=2.2, amp=0.08, seed=65, freq=0.3),
        blob(fr, (0, 22.1, 0), (10.6, 1.4, 10.6), r=0.4, edge=2.2, amp=0.08, seed=66, freq=0.3),
    ]
    cuts = []
    for off in (-2.7, 0, 2.7):
        for s in (-1, 1):
            cuts.append(box(fr, (s * 4.6, 10.4, off), (0.6, 14.8, 0.8)))
            cuts.append(box(fr, (off, 10.4, s * 4.6), (0.8, 14.8, 0.6)))
    cuts.append(box(fr, (5.0, 22.6, 4.6), (2.6, 1.8, 2.6), yaw=25, rz=15))    # chipped abacus corner
    cuts.append(box(fr, (-5.2, 0.6, -4.9), (2.4, 1.6, 2.4), yaw=20))           # chipped plinth corner
    stone = solid(bms, cuts)
    a.parts["Stone"] = stone
    moss(fr, a, stone, [(-3.0, 3.0, 2.6, 2.2, 1.0, 2.0), (3.5, -3.0, 2.0, 2.0, 21.5, 23.5), (-3.2, -3.2, 1.8, 1.8, 2.0, 3.0)], seed=9)


# ---------------------------------------------------------------- boss gate (local frame = BossGateTop's CFrame lowered to the L post bottom)
# local +Z -> L post, -Z -> R post, +X = arena side (outer side is -X, away from the arena). y 0 = L post bottom (world 3.45).
def gate(a):
    fr = Fr()
    ZL, ZR, XP = 13.55, -13.54, 1.19
    posts = []
    for z, y0 in ((ZL, 0.0), (ZR, 0.0)):
        posts += [blob(fr, (XP, (y0 + 18.8) / 2, z), (4.8, 18.8 - y0, 4.8), r=1.8, edge=1.5, amp=0.1, seed=71 + int(z), freq=0.3),
                  blob(fr, (XP, 0.7, z), (5.0, 1.4, 5.0), r=1.6, edge=1.5, amp=0.05, seed=75),
                  blob(fr, (XP, 17.9, z), (5.0, 1.2, 5.0), r=1.6, edge=1.5, amp=0.05, seed=76)]
    bms = posts + [
        blob(fr, (0, 19.32, 0), (3.6, 3.6, 28.4), r=0.8, edge=1.5, amp=0.1, seed=77, freq=0.3),
        blob(fr, (0, 19.32, 0), (4.1, 3.9, 4.0), r=0.6, edge=1.5, amp=0.05, seed=78),               # keystone
        blob(fr, (0, 19.32, 12.4), (4.0, 4.0, 2.6), r=0.6, edge=1.5, amp=0.05, seed=79),            # end caps
        blob(fr, (0, 19.32, -12.4), (4.0, 4.0, 2.6), r=0.6, edge=1.5, amp=0.05, seed=80),
    ]
    cuts = [box(fr, (XP + 2.5, 18.2, ZR - 0.5), (2.8, 2.2, 2.6), yaw=25, rz=30)]          # broken corner of the R post capital
    for z in (ZL, ZR):
        for s in (-1, 1):
            for dz in (-0.9, 0.9):
                cuts.append(box(fr, (XP + s * 2.45, 8.8, z + dz), (0.5, 12.0, 0.6)))
    stone = solid(bms, cuts)
    a.parts["Stone"] = stone
    rings = [blob(fr, (XP, y, z), (5.2, 0.8, 5.2), r=1.8, edge=1.5) for z in (ZL, ZR) for y in (6.0, 12.5)]
    a.parts["Iron"] = solid(rings)
    moss(fr, a, stone, [(0, 6.0, 1.4, 5.0, 20, 24), (0, -8.0, 1.4, 3.0, 20, 24), (XP, ZR, 1.8, 1.8, 17, 19.5)], seed=12)


# ---------------------------------------------------------------- archer perch (local y 0 = collider bottom; deck walk surface at y 19.0)
def perch(a):
    fr = Fr()
    timber = [blob(fr, (0, 9.0, 0), (10.5, 18.0, 10.5), r=0.2, edge=3.0)]
    posts = [blob(fr, (sx * 5.3, 22.2, sz * 5.3), (0.8, 6.8, 0.8), r=0.15, edge=3.0) for sx in (-1, 1) for sz in (-1, 1)]
    rails = []
    for y in (20.4, 21.7):
        for s in (-1, 1):
            rails.append(box(fr, (s * 5.3, y, 0), (0.4, 0.4, 10.6)))
            rails.append(box(fr, (0, y, s * 5.3), (10.6, 0.4, 0.4)))
    a.parts["Timber"] = solid(timber + posts + rails)
    wood = [blob(fr, (0, 18.5, 0), (11.4, 1.0, 11.4), r=0.25, edge=2.0), blob(fr, (0, 17.55, 0), (11.7, 1.1, 11.7), r=0.25, edge=2.0)]
    for z in [-4.55 + 1.3 * k for k in range(8)]:
        for s in (-1, 1):
            wood.append(box(fr, (s * 5.375, 10.4, z), (0.5, 14.2, 1.15)))
            wood.append(box(fr, (z, 10.4, s * 5.375), (1.15, 14.2, 0.5)))
    a.parts["Wood"] = solid(wood)
    a.parts["Iron"] = solid([box(fr, (0, y, 0), (11.5, 0.8, 11.5)) for y in (6.0, 14.0)])
    a.parts["Stone"] = solid([frustum(fr, 0.0, 3.0, 6.6, 5.45)])
    pts = [(-6.9, 24.9, -6.8), (-6.9, 29.2, 0), (-6.9, 24.9, 6.8), (-6.9, 24.3, 6.8), (-6.9, 28.5, 0), (-6.9, 24.3, -6.8)]
    a.parts["Roof"] = solid([prism(fr, pts, (13.8, 0, 0), bevel=0.1)])


# ---------------------------------------------------------------- main
LAYOUT = [("SleepingGiant_A", 0), ("SleepingGiantHead_A", 210), ("SleepingGiantArm_A", 270), ("ArenaWall_A", 330),
          ("ArenaWall_B", 370), ("ArenaWall_C", 410), ("ArenaPillar_A", 450), ("BossGate_A", 500), ("ArcherPerch_A", 560)]
BUILD = {"SleepingGiant_A": giant_body, "SleepingGiantHead_A": giant_head, "SleepingGiantArm_A": giant_arm,
         "ArenaWall_A": lambda a: wall(a, "A"), "ArenaWall_B": lambda a: wall(a, "B"), "ArenaWall_C": lambda a: wall(a, "C"),
         "ArenaPillar_A": pillar, "BossGate_A": gate, "ArcherPerch_A": perch}
FR = {"SleepingGiant_A": Fr(BODY_O), "SleepingGiantHead_A": Fr(HEAD_O), "SleepingGiantArm_A": Fr(ARM_O)}


def tri_tree(o):
    from mathutils.bvhtree import BVHTree
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    return BVHTree.FromBMesh(bm)


def verify(info):
    def world_verts(name):
        return [Vector(FR[name].back(v.co)) for o in info[name] for v in o.data.vertices]
    bw, aw, hw = world_verts("SleepingGiant_A"), world_verts("SleepingGiantArm_A"), world_verts("SleepingGiantHead_A")
    side = max(p.z for p in bw if 44 <= p.x <= 92)
    print(f"VERIFY body max z (x 44..92) = {side:.2f}; arm min z = {min(p.z for p in aw):.2f}; clearance {min(p.z for p in aw) - side:.2f}")
    neck = min(p.x for p in bw if abs(p.z + 430) < 8 and p.y > 4 and p.x < 50)
    print(f"VERIFY head rear x = {max(p.x for p in hw):.2f}; neck front x = {neck:.2f}; gap {neck - max(p.x for p in hw):.2f}")
    print(f"VERIFY arm max x = {max(p.x for p in aw):.2f} (pivot x 86)")
    t = tri_tree(next(o for o in info["SleepingGiantHead_A"] if o.name.endswith("Rock")))
    for ez in (-435, -425):
        d = t.find_nearest(FR["SleepingGiantHead_A"].v((16.4, 13.2, ez)))[3]
        print(f"VERIFY eye z={ez}: nearest head surface {d:.2f}, clearance beyond the 1.5 sphere {d - 1.5:.2f}")
    t = tri_tree(next(o for o in info["ArcherPerch_A"] if o.name.endswith("Wood")))
    for x, z in ((1.0, 0.0), (-2.0, 3.0), (3.0, -4.0)):
        hit = t.ray_cast(Vector((x, -z, 25.0)), Vector((0, 0, -1)))[0]
        print(f"VERIFY perch deck top at local (x={x}, z={z}) = {hit.z if hit else None}")
    fr = FR["SleepingGiant_A"]
    o = next(o for o in info["SleepingGiant_A"] if o.name.endswith("Rock"))
    worst = {"chest": 0.0, "torso": 0.0}
    for p in o.data.polygons:
        c = Vector(fr.back(p.center))
        if p.normal.z <= 0.3:
            continue
        ang = math.degrees(math.acos(min(1.0, p.normal.z)))
        if 51 <= c.x <= 81 and -441 <= c.z <= -419 and 23.5 <= c.y <= 26:
            worst["chest"] = max(worst["chest"], ang)
        if 48 <= c.x <= 92 and -443 <= c.z <= -418 and 17.5 <= c.y <= 20 and not (48 <= c.x <= 84 and -444 <= c.z <= -416):
            worst["torso"] = max(worst["torso"], ang)
    print(f"VERIFY worst top slope (inset 3 from edges): chest {worst['chest']:.1f} deg, torso {worst['torso']:.1f} deg")


def main():
    reset()
    allobjs, info = [], {}
    for name, x in LAYOUT:
        a = Asset(name, (x, 0, 0))
        BUILD[name](a)
        objs = a.finish()
        for o in objs:
            print(f"  {o.name}: tris={sum(len(p.vertices) - 2 for p in o.data.polygons)}")
        allobjs += objs
        info[name] = objs
    check(allobjs)
    for name, objs in info.items():
        fr = FR.get(name, Fr())
        pts = [fr.back(o.data.vertices[i].co) for o in objs for i in range(len(o.data.vertices))]
        lo = [min(p[k] for p in pts) for k in range(3)]
        hi = [max(p[k] for p in pts) for k in range(3)]
        print(f"BBOX {name} tris={sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)} "
              f"min=({lo[0]:.2f},{lo[1]:.2f},{lo[2]:.2f}) max=({hi[0]:.2f},{hi[1]:.2f},{hi[2]:.2f}) size=({hi[0]-lo[0]:.2f},{hi[1]-lo[1]:.2f},{hi[2]-lo[2]:.2f})")
        for o in objs:
            wp = [o.matrix_world @ Vector(c) for c in o.bound_box]
            bl = [min(p[k] for p in wp) for k in range(3)]
            bh = [max(p[k] for p in wp) for k in range(3)]
            c = [(bl[k] + bh[k]) / 2 for k in range(3)]
            print(f"GLBCENTRE {o.name}: roblox ({c[0]:.2f}, {c[2]:.2f}, {-c[1]:.2f})")
    verify(info)
    export_glb(allobjs, "arena_kit.glb")
    render("arena_kit_overview.png", target=(300, 0, 20), distance=700, elev_deg=45, azim_deg=0, lens=40, size=(2000, 800))
    views = {"SleepingGiant_A": (35, 20), "SleepingGiantHead_A": (-70, 15), "SleepingGiantArm_A": (30, 20),
             "ArenaWall_A": (70, 15), "ArenaWall_B": (70, 15), "ArenaWall_C": (70, 15), "ArenaPillar_A": (35, 15),
             "BossGate_A": (70, 15), "ArcherPerch_A": (35, 18)}
    for name, objs in info.items():
        for o in allobjs:
            o.hide_render = o not in objs
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector([min(p[k] for p in pts) for k in range(3)])
        hi = Vector([max(p[k] for p in pts) for k in range(3)])
        dim = max((hi - lo).x, (hi - lo).y, (hi - lo).z * 1.3)
        az, el = views[name]
        render(f"arena_kit_{name}.png", target=(lo + hi) / 2, distance=dim * 1.6 + 6, elev_deg=el, azim_deg=az, lens=40, size=(1000, 800))


main()

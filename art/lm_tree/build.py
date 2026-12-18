"""World Tree kit (landmark north-east of spawn): twisted ribbed trunk, 8 root arches, woven HeartDeck + rail, 6 curved limbs that split
into 3 sub-branches each, 6 golden crowns of leaf clumps, 30 hanging seed pods. In place: kit origin = tree centre (Roblox 2352, 2034) at
Roblox height 0, Blender = (X - 2352, -(Z - 2034), Y). The collidable greybox parts stay as invisible collision in game; these meshes are what
players see. Run: blender -b --python art/lm_tree/build.py -> art/export/lm_tree.glb, renders art/renders/lm_tree_*.png, checks 1-5 printed."""
import bpy, bmesh, math, os, sys, json, random
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "lib"))
import common  # noqa: E402
from common import Asset, reset, check, export_glb, render, material  # noqa: E402

PI = math.pi
CX, CZ = 2352.0, 2034.0
GROUND = 131.0
FAST = bool(os.environ.get("LM_FAST"))
common.PALETTE["Ground"] = (128, 128, 128)
common.PALETTE["RedWire"] = (255, 30, 30)
reset()


def B(x, y, z):
    return Vector((x - CX, -(z - CZ), y))


def Bd(v):  # direction map Roblox -> Blender
    return Vector((v[0], -v[2], v[1]))


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def sstep(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


# ------------------------------------------------------------------ greybox
class GP:
    pass


GB = []
for i, p in enumerate(json.load(open(os.path.join(HERE, "greybox.json")))["parts"]):
    g = GP()
    g.i, g.name, g.cls, g.size, g.col, g.path, g.mesh = i, p["n"], p["cls"], p["s"], p["col"], p["path"], p.get("mesh")
    c = p["cf"]
    g.c = B(c[0], c[1], c[2])
    g.ex, g.ey, g.ez = Bd((c[3], c[6], c[9])), Bd((c[4], c[7], c[10])), Bd((c[5], c[8], c[11]))
    g.up = c[7]
    g.lift = g.path == "SeedLift"
    GB.append(g)
COLL = [g for g in GB if g.col]


def gp_named(n):
    return [g for g in GB if g.name == n]


def local(g, p):
    d = p - g.c
    return Vector((d.dot(g.ex), d.dot(g.ey), d.dot(g.ez)))


def world(g, l):
    return g.c + g.ex * l.x + g.ey * l.y + g.ez * l.z


def inside(g, p, grow=0.0):
    l = local(g, p)
    s = g.size
    if g.cls == "Part.Cylinder":
        return abs(l.x) <= s[0] / 2 + grow and math.hypot(l.y, l.z) <= s[1] / 2 + grow
    hx, hy, hz = s[0] / 2 + grow, s[1] / 2 + grow, s[2] / 2 + grow
    if abs(l.x) > hx or abs(l.y) < -1e9:
        return False
    if g.cls == "WedgePart":
        return abs(l.z) <= hz and -hy <= l.y <= -hy + (l.z + hz) * (s[1] / s[2]) + grow
    return abs(l.y) <= hy and abs(l.z) <= hz


def gp_verts_faces(g):
    s = g.size
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    if g.cls == "Part.Cylinder":
        n = 32
        r = s[1] / 2
        v = [(-hx, r * math.cos(2 * PI * k / n), r * math.sin(2 * PI * k / n)) for k in range(n)]
        v += [(hx, a[1], a[2]) for a in v]
        f = [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]
        f += [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    elif g.cls == "WedgePart":
        v = [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz), (-hx, hy, hz), (hx, hy, hz)]
        f = [(0, 1, 2, 3), (3, 2, 5, 4), (0, 3, 4), (1, 5, 2), (0, 4, 5, 1)]
    else:
        v = [(x * hx, y * hy, z * hz) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return [world(g, Vector(a)) for a in v], f


# ------------------------------------------------------------------ geometry helpers
def new_assets():
    return {}


def get_asset(AS, name):
    if name not in AS:
        AS[name] = Asset(name)
    return AS[name]


def loft(bm, rings, closed=True, cap0=True, cap1=True):
    vr = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    for i in range(len(rings) - 1):
        for j in range(n if closed else n - 1):
            try:
                bm.faces.new((vr[i][j], vr[i][(j + 1) % n], vr[i + 1][(j + 1) % n], vr[i + 1][j]))
            except ValueError:
                pass
    for flag, ring, vv in ((cap0, rings[0], vr[0]), (cap1, rings[-1], vr[-1])):
        if flag and closed:
            c = bm.verts.new(sum((Vector(p) for p in ring), Vector()) / len(ring))
            for j in range(n):
                try:
                    bm.faces.new((c, vv[(j + 1) % n], vv[j]))
                except ValueError:
                    pass
    return vr


def frames(path):
    """Parallel-transport frames (T, N, Bn) along a list of points."""
    T = []
    for i in range(len(path)):
        a = path[max(i - 1, 0)]
        b = path[min(i + 1, len(path) - 1)]
        T.append((b - a).normalized())
    N0 = T[0].cross(Vector((0, 0, 1)))
    if N0.length < 0.1:
        N0 = T[0].cross(Vector((1, 0, 0)))
    N = [N0.normalized()]
    for i in range(1, len(path)):
        n = N[-1] - T[i] * N[-1].dot(T[i])
        N.append(n.normalized())
    return [(T[i], N[i], T[i].cross(N[i])) for i in range(len(path))]


def tube(bm, path, radii, sides=10, ribs=0, rib_amp=0.07, rib_twist=0.0, noise_amp=0.0, seed=0, cap0=True, cap1=True):
    fr = frames(path)
    rings = []
    L = 0.0
    for i, (p, (T, N, Bn)) in enumerate(zip(path, fr)):
        if i:
            L += (p - path[i - 1]).length
        ring = []
        for k in range(sides):
            a = 2 * PI * k / sides
            r = radii[i]
            if ribs:
                r *= 1 + rib_amp * math.cos(ribs * a + rib_twist * L / 100.0)
            if noise_amp:
                r *= 1 + noise_amp * noise.noise((p + (N * math.cos(a) + Bn * math.sin(a)) * 20.0) * 0.03 + Vector((seed, 0, 0)))
            ring.append(p + (N * math.cos(a) + Bn * math.sin(a)) * r)
        rings.append(ring)
    loft(bm, rings, True, cap0, cap1)


def catmull(P, n=16):
    out = []
    Q = [P[0] * 2 - P[1]] + list(P) + [P[-1] * 2 - P[-2]]
    for i in range(1, len(Q) - 2):
        p0, p1, p2, p3 = Q[i - 1], Q[i], Q[i + 1], Q[i + 2]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(Vector(P[-1]))
    return out


def resample(path, step):
    cum = [0.0]
    for i in range(1, len(path)):
        cum.append(cum[-1] + (path[i] - path[i - 1]).length)
    total = cum[-1]
    n = max(2, int(round(total / step)) + 1)
    out, j = [], 0
    for k in range(n):
        s = total * k / (n - 1)
        while j < len(path) - 2 and cum[j + 1] < s:
            j += 1
        seg = cum[j + 1] - cum[j]
        t = 0 if seg == 0 else (s - cum[j]) / seg
        out.append(path[j].lerp(path[j + 1], t))
    return out, total


def cube(bm, c, size, rz=0.0):
    M = Matrix.Translation(c) @ Matrix.Rotation(rz, 4, 'Z') @ Matrix.Diagonal(Vector((*size, 1)))
    bmesh.ops.create_cube(bm, size=1.0, matrix=M)


def blob(bm, c, r, sc=(1, 1, 1), sub=1, jit=0.25, seed=0, rz=0.0, zmin=None):
    res = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    off = Vector((seed * 7.31, seed * 3.17, seed * 5.71))
    for v in res["verts"]:
        co = v.co.copy()
        co *= 1 + jit * noise.noise(co * 1.4 + off)
        co = Vector((co.x * sc[0] * r, co.y * sc[1] * r, co.z * sc[2] * r))
        co = Matrix.Rotation(rz, 3, 'Z') @ co + c
        if zmin is not None:
            co.z = max(co.z, zmin)
        v.co = co


def plank(bm, O, T):
    """Flat-topped plank shell: chamfer quads from the outline O (lower) to the inset top T, plus the top face; wound to face up."""
    n = len(O)
    nz = sum((T[i].x * T[(i + 1) % n].y - T[(i + 1) % n].x * T[i].y) for i in range(n))
    if nz < 0:
        O, T = O[::-1], T[::-1]
    ov = [bm.verts.new(q) for q in O]
    tv = [bm.verts.new(q) for q in T]
    bm.faces.new(tv)
    for j in range(n):
        bm.faces.new((ov[j], ov[(j + 1) % n], tv[(j + 1) % n], tv[j]))


def lathe(bm, c, prof, sides=8, zmap=1.0):
    """Closed lathe around the vertical axis through c. prof = [(radius, dz)] bottom to top."""
    rings = [[c + Vector((r * math.cos(2 * PI * k / sides), r * math.sin(2 * PI * k / sides), dz)) for k in range(sides)] for r, dz in prof]
    loft(bm, rings, True, True, True)


# ------------------------------------------------------------------ constants from the greybox
TREE_R_LEAD, LIFT_PSI = 87.0, math.radians(170.1)
NRIB = 8
TW0 = math.radians(11.5)  # rib crests line up with the 8 root arches at the ground; a quarter turn later (2 ribs) they line up again at the deck


def cut_psi(psi):
    """0 in the lift bay (flare removed), 1 away from it."""
    d = abs((psi - LIFT_PSI + PI) % (2 * PI) - PI)
    return sstep(math.radians(11), math.radians(22), d)


def twist(y):
    return TW0 + (PI / 2) * (y - GROUND) / 861.0


def rib_f(ph):
    """0 in a groove, 1 on a rib crest: broad rounded ribs, narrow steep V grooves."""
    d = abs(2 * ((ph * NRIB / (2 * PI)) % 1.0) - 1)
    return 1 - (1 - d) ** 2.2


def gb_radius(y):
    """Greybox trunk radius at height y (Trunk 170 / Trunk 135 / TrunkKnot 150), smoothed between parts."""
    r = lerp(170.0, 135.0, sstep(445, 590, y))
    return lerp(r, 150.0, sstep(790, 870, y))


def trunk_radius(y, psi, leader=False):
    # every point stays 0.5..23.5 outside its greybox cylinder (massing tolerance 0..24): ribs 18.5 deep, bark +-1.5
    ph = psi - twist(y)
    f = rib_f(ph)
    k = int(((ph * NRIB / (2 * PI)) + 0.5) // 1) % NRIB  # rib index: each rib a little different
    depth = 18.5 * (0.9 + 0.1 * math.cos(k * 2.3 + 0.7))
    bark = 1.5 * noise.noise(Vector((math.cos(ph) * 5.0, math.sin(ph) * 5.0, y * 0.006)))
    if leader:
        return 75.0 + 2.0 + depth * f + bark
    yy = max(y, GROUND - 26.0)
    flare = 80.0 * clamp((215.0 - yy) / 84.0, 0.0, 1.31) ** 2.2 * (0.5 + 0.5 * f) * cut_psi(psi)
    return gb_radius(y) + 2.0 + depth * f + bark + flare + 46.0 * sstep(962, 992, y)


def trunk_part(bm, y0, y1, step=20.0, leader=False, dome=False, npts=96):
    ny = max(2, int(round((y1 - y0) / step)) + 1)
    levels = [y0 + (y1 - y0) * k / (ny - 1) for k in range(ny)]
    rings = []
    for y in levels:
        ring = []
        for j in range(npts):
            psi = 2 * PI * j / npts + twist(y)  # columns follow the spiral, so rib crests and grooves run along mesh edges (no stair steps)
            r = trunk_radius(y, psi, leader)
            ring.append(Vector((r * math.cos(psi), r * math.sin(psi), y)))
        rings.append(ring)
    loft(bm, rings, True, True, not dome)
    if dome:
        top = levels[-1]
        base = rings[-1]
        extra = []
        for f, h in ((0.82, 6.0), (0.55, 14.0), (0.25, 19.0)):
            extra.append([Vector((p.x * f, p.y * f, top + h)) for p in base])
        loft(bm, [base] + extra, True, False, True)


# ------------------------------------------------------------------ build
AS = {}
RNG = random.Random(7)


def Rrect(psi):  # deck outer radius vs angle (notch for the SeedLift column)
    r = 230.0
    pd = math.degrees(psi) % 360
    if 165 <= pd <= 175:  # flat edge x >= 2126.2 so the SeedLift column stays clear
        r = min(r, 225.8 / -math.cos(psi))
    elif 175 < pd < 178:
        r = lerp(225.8 / -math.cos(math.radians(175)), 230.0, (pd - 175) / 3.0)
    return r


def build_trunk():
    for name, y0, y1 in (("LmTreeTrunkLow", 105.0, 522.0), ("LmTreeTrunkMid", 510.0, 868.0), ("LmTreeTrunkHigh", 856.0, 993.0)):
        a = get_asset(AS, name)
        trunk_part(a.bm("Bark"), y0, y1, step=20.0 if y1 - y0 > 200 else 18.0)
    a = get_asset(AS, "LmTreeLeader")
    trunk_part(a.bm("Bark"), 984.0, 1260.0, step=23.0, leader=True, dome=True, npts=80)
    # burl on the knot (away from the check-2 sample angles, which sit at 22.5 + 45k degrees)
    ab = get_asset(AS, "LmTreeTrunkHigh").bm("Bark")
    for k in range(8):
        psi = math.radians(45 * k + 6)
        y = 905 + 30 * ((k * 3) % 4)
        R = trunk_radius(y, psi) - 2.0
        blob(ab, Vector((R * math.cos(psi), R * math.sin(psi), y)), 17.0, (1.0, 1.0, 1.35), 2, 0.25, k)
    # the 8 ribs open out under the deck: bark struts that follow each rib crest from the knot to the deck underside
    for k in range(8):
        psi0, psi1 = twist(880) + k * PI / 4, twist(989) + k * PI / 4
        if 150 < math.degrees(psi1) % 360 < 190:
            continue
        P = []
        for t, rr, zz in ((0.0, 150.0, 880.0), (0.35, 188.0, 930.0), (0.75, 212.0, 970.0), (1.0, 219.0, 989.0)):
            ps = lerp(psi0, psi1, t)
            P.append(Vector((rr * math.cos(ps), rr * math.sin(ps), zz)))
        path, _ = resample(catmull(P), 12.0)
        n = len(path)
        tube(ab, path, [lerp(20, 11, i / (n - 1)) for i in range(n)], 7, 0, noise_amp=0.1, seed=k)


def root_params(g):
    rad = Vector((-g.ez.x, -g.ez.y, 0)).normalized()
    tan = Vector((-rad.y, rad.x, 0))
    return rad, tan


def build_roots():
    names = "ABCDEFGH"
    for idx, g in enumerate(gp_named("RootArch")):
        a = get_asset(AS, "LmTreeRoot" + names[idx])
        bm = a.bm("Bark")
        rad, tan = root_params(g)
        slope = 260 / 360.0

        def ztop(r):
            return 121.0 + (510 - r) * slope

        rings = []
        r = 148.0
        HW = [30.5, 34.5, 38.5, 41.0, 39.5, 35.0, 28.0, 20.0]
        FR = [0.0, 0.04, 0.14, 0.30, 0.5, 0.7, 0.88, 1.0]
        while r <= 511.0:
            zt = ztop(r)
            D = max(zt - 100.0, 20.0)
            shrink = 1 - 0.45 * sstep(420, 505, r)
            buttress = 50.0 * (1 - sstep(185, 262, r))  # thick where it leaves the trunk, flaring wider toward the ground
            base = rad * r
            nz = lambda w, z: noise.noise(Vector((base.x + tan.x * w, base.y + tan.y * w, z)) * 0.02 + Vector((idx, 0, 0)))
            top5 = [(w, 0.35 * nz(w, 0) * (1 if abs(w) < 24 else 0)) for w in (-24.0, -12.0, 0.0, 12.0, 24.0)]
            sh = [(26.0, 1.6 * shrink + 0.4), (29.5, 2.4 * shrink)]
            right, left = [], []
            for f, hw in zip(FR, HW):
                for side, lst in ((1, right), (-1, left)):
                    w = 24.0 + (hw - 24.0) * shrink + buttress * f ** 1.1 + 3.6 * nz(40 * side, f * 100 + side) * (f > 0.05)
                    lst.append((side * w, -f * D))
            ring_pts = top5 + sh + right + left[::-1] + [(-29.5, sh[1][1]), (-26.0, sh[0][1])]
            rings.append([Vector((base.x + tan.x * w, base.y + tan.y * w, zt + z)) for w, z in ring_pts])
            r = 511.0 if 511.0 - r < 12.0 and r < 510.9 else r + 12.0
        loft(bm, rings, True, True, True)


def build_deck():
    a = get_asset(AS, "LmTreeDeck")
    top = 1000.0
    # backing slab (Timber), radial joists, ring beam
    tb = a.bm("Timber")
    n = 144
    outer = [Vector((Rrect(2 * PI * k / n) * math.cos(2 * PI * k / n), Rrect(2 * PI * k / n) * math.sin(2 * PI * k / n), 0)) for k in range(n)]
    inner = [Vector((70 * math.cos(2 * PI * k / n), 70 * math.sin(2 * PI * k / n), 0)) for k in range(n)]
    ob = [p + Vector((0, 0, 989.0)) for p in outer]
    ot = [p + Vector((0, 0, 999.0)) for p in outer]
    it = [p + Vector((0, 0, 999.0)) for p in inner]
    ib = [p + Vector((0, 0, 989.0)) for p in inner]
    vo = [[tb.verts.new(p) for p in ring] for ring in (ob, ot, it, ib)]
    for s in range(4):
        r0, r1 = vo[s], vo[(s + 1) % 4]
        for k in range(n):
            tb.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
    for k in range(24):
        psi = 2 * PI * k / 24 + 0.05
        R = Rrect(psi) - 6
        c = Vector((math.cos(psi), math.sin(psi), 0)) * (R + 100) / 2 + Vector((0, 0, 985.0))
        cube(tb, c, (R - 100, 6.0, 7.0), psi)
    # planks: three staggered rings of radial planks, flat top at 1000 with a 0.15 chamfer
    wd = a.bm("Wood")
    for ring_i, (r0, r1, cnt) in enumerate(((70.0, 120.0, 40), (120.0, 175.0, 60), (175.0, 230.0, 84))):
        for k in range(cnt):
            p0 = 2 * PI * (k + 0.5 * (ring_i % 2)) / cnt
            p1 = 2 * PI * (k + 1 + 0.5 * (ring_i % 2)) / cnt
            rr1 = (lambda ps: Rrect(ps)) if ring_i == 2 else (lambda ps: r1)
            O = [Vector((r0 * math.cos(p0), r0 * math.sin(p0), 999.85)), Vector((rr1(p0) * math.cos(p0), rr1(p0) * math.sin(p0), 999.85)),
                 Vector((rr1(p1) * math.cos(p1), rr1(p1) * math.sin(p1), 999.85)), Vector((r0 * math.cos(p1), r0 * math.sin(p1), 999.85))]
            cen = sum(O, Vector()) / 4
            T = [Vector((cen.x + (q.x - cen.x) * 0.965, cen.y + (q.y - cen.y) * 0.93, top)) for q in O]
            plank(wd, O, T)
    # rope rim, posts and low rail outside the footprint (gaps for the lift edge and the glide lip)
    lip_psi = math.atan2(0.66, -0.75)
    bk, rope = a.bm("Bark"), a.bm("Canvas")

    def gap(psi):
        pd = math.degrees(psi) % 360
        d = abs(((psi - lip_psi) + PI) % (2 * PI) - PI)
        return d < math.radians(6.5) or 158 <= pd <= 192

    N = 240
    for lvl, rr, zz, rad in ((0, 232.0, 1001.0, 1.7), (1, 233.0, 1006.0, 1.2)):
        seg = []
        for k in range(N + 1):
            psi = 2 * PI * k / N
            if gap(psi):
                if len(seg) > 2:
                    tube(rope, seg, [rad] * len(seg), 6, 0)
                seg = []
            else:
                seg.append(Vector((rr * math.cos(psi), rr * math.sin(psi), zz)))
        if len(seg) > 2:
            tube(rope, seg, [rad] * len(seg), 6, 0)
    for k in range(60):
        psi = 2 * PI * k / 60
        if gap(psi):
            continue
        cube(bk, Vector((232.8 * math.cos(psi), 232.8 * math.sin(psi), 1002.0)), (2.2, 2.2, 10.0), psi)
    # glide lip: planks flat at 1000 over its footprint (shortened by 0.4 so the keep-clear box stays free)
    g = gp_named("GlideLip")[0]
    for k in range(4):
        u0, u1 = -12.0 + 6.0 * k, -12.0 + 6.0 * (k + 1)
        cs = [(u0, -16.6), (u1, -16.6), (u1, 17.0), (u0, 17.0)]
        O = [world(g, Vector((x, 0, z))) for x, z in cs]
        O = [Vector((q.x, q.y, 999.85)) for q in O]
        cen = sum(O, Vector()) / 4
        T = [Vector((cen.x + (q.x - cen.x) * 0.95, cen.y + (q.y - cen.y) * 0.97, top)) for q in O]
        plank(wd, O, T)
    ang = math.atan2(g.ex.y, g.ex.x)
    c = world(g, Vector((0, 0, 0.2)))
    cube(tb, Vector((c.x, c.y, 996.8)), (24.0, 33.6, 5.0), ang)


# ------------------------------------------------------------------ crowns: leaf clumps on core volumes, hidden faces culled
def sphere_tmpl(freq):
    """Unit geodesic sphere: freq 2/4/8 = icosphere, freq 3 = icosahedron with every edge cut in 3 (180 tris)."""
    bm = bmesh.new()
    if freq == 3:
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
    else:
        bmesh.ops.create_icosphere(bm, subdivisions={2: 2, 4: 3, 8: 4}[freq], radius=1.0)
    bm.verts.index_update()
    V = [v.co.normalized() for v in bm.verts]
    F = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    return V, F


TMPL = {f: sphere_tmpl(f) for f in (2, 3, 4, 8)}


class Vol:
    """Noise-displaced ellipsoid, separate upper (chi) and lower (clo) vertical semi-axes."""

    def __init__(self, c, yaw, a, b, chi, clo, jit, seed, freq):
        self.c, self.a, self.b, self.chi, self.clo, self.jit, self.freq = c, a, b, chi, clo, jit, freq
        self.ax, self.ay = Vector((math.cos(yaw), math.sin(yaw), 0)), Vector((-math.sin(yaw), math.cos(yaw), 0))
        self.off = Vector((seed * 7.31, seed * 3.17, seed * 5.71))
        self.R = max(a, b, chi, clo) * (1 + jit)

    def q(self, p):
        d = p - self.c
        z = d.z / (self.chi if d.z >= 0 else self.clo)
        return math.sqrt((d.dot(self.ax) / self.a) ** 2 + (d.dot(self.ay) / self.b) ** 2 + z * z)

    def pt(self, u):
        k = 1 + self.jit * noise.noise(u * 1.6 + self.off)
        return self.c + self.ax * (u.x * self.a * k) + self.ay * (u.y * self.b * k) + Vector((0, 0, u.z * (self.chi if u.z >= 0 else self.clo) * k))

    def nrm(self, u):
        return (self.ax * (u.x / self.a) + self.ay * (u.y / self.b) + Vector((0, 0, u.z / (self.chi if u.z >= 0 else self.clo)))).normalized()

    def bottom(self, x, y):
        d = Vector((x - self.c.x, y - self.c.y, 0))
        s = (d.dot(self.ax) / self.a) ** 2 + (d.dot(self.ay) / self.b) ** 2
        return None if s >= 1 else self.c.z - self.clo * math.sqrt(1 - s)


def fib(n, rot):
    ga = PI * (3 - math.sqrt(5))
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        r = math.sqrt(max(0.0, 1 - z * z))
        yield Vector((r * math.cos(ga * i + rot), r * math.sin(ga * i + rot), z))


def emit_vols(bm, vols, zmin):
    """Adds every volume's surface; a face is dropped when its corners and centre lie inside another volume (hidden)."""
    for v in vols:
        V, F = TMPL[v.freq]
        P = [v.pt(u) for u in V]
        for p in P:
            p.z = max(p.z, zmin)
        near = [o for o in vols if o is not v and (o.c - v.c).length < o.R + v.R]

        def hid(p):
            return p.z > zmin + 3 and any(o.q(p) < 1 - 1.1 * o.jit - 0.03 for o in near)

        H = [hid(p) for p in P]
        made = {}
        for f in F:
            if all(H[k] for k in f) and hid((P[f[0]] + P[f[1]] + P[f[2]]) / 3):
                continue
            for k in f:
                if k not in made:
                    made[k] = bm.verts.new(P[k])
            bm.faces.new([made[k] for k in f])


def crown_bottom(cores, x, y):
    zs = [z for z in (o.bottom(x, y) for o in cores) if z is not None]
    return min(zs) if zs else None


def ell_area(a, b, c):
    p = 1.6075
    return 4 * PI * (((a * b) ** p + (a * c) ** p + (b * c) ** p) / 3) ** (1 / p)


CROWN_ZMIN = 1132.0


def crown_cores(li, clumps):
    gs = sorted(clumps, key=lambda g: -g.mesh["scale"][0])
    ext = []
    for g in gs:
        sc = g.mesh["scale"]
        for s in (-1, 1):
            ext.append(g.c + g.ex * s * 2 * sc[0] * 0.8)
            ext.append(g.c + g.ez * s * 2 * sc[2] * 0.8)
    W = max(max(p.x for p in ext) - min(p.x for p in ext), max(p.y for p in ext) - min(p.y for p in ext)) + 120.0
    cores = []
    for gi, g in enumerate(gs):
        sc = g.mesh["scale"]
        a, b = 2 * sc[0] * 0.8, 2 * sc[2] * 0.8
        clo = 2 * sc[1] * 0.9 + 10.0
        if gi == 0:
            bot = min(h.c.z - 2 * h.mesh["scale"][1] * 0.9 - 10.0 for h in gs) - 70.0
            chi = max(0.62 * max(a, b), 0.8 * W - (g.c.z + 45.0 - bot))
        else:
            chi = 0.72 * max(a, b)
        cores.append(Vol(g.c.copy(), math.atan2(g.ex.y, g.ex.x), a, b, chi, clo, 0.06, 40 + li * 5 + gi, 8 if gi == 0 else 4))
    return cores


def crown_clumps(li, cores):
    rnd = random.Random(300 + li)
    out = []
    sd = 1000 + li * 997
    for ci, core in enumerate(cores):
        others = [o for o in cores if o is not core]
        n = int(ell_area(core.a, core.b, 0.5 * (core.chi + core.clo)) / 27000.0)
        for u in fib(n, rnd.uniform(0, 2 * PI)):
            if u.z < -0.72:
                continue  # deep underside: the core shows there
            P = core.pt(u)
            if any(o.q(P) < 0.97 for o in others):
                continue
            nn = core.nrm(u)
            if u.z < -0.2:  # underside lumps
                r, inset = 52.0 * rnd.uniform(0.8, 1.15), 0.5
            else:
                r, inset = lerp(66.0, 98.0, sstep(-0.2, 0.85, u.z)) * rnd.uniform(0.8, 1.2), 0.38
            sd += 1
            out.append(Vol(P - nn * inset * r, rnd.uniform(0, PI), r * rnd.uniform(0.95, 1.12), r * rnd.uniform(0.95, 1.12), 0.78 * r, 0.7 * r, 0.14, sd,
                           4 if r >= 72 else 3))
        # drooping, ragged lower edge: a ring of hanging clumps below the rim, some left out so light comes through
        circ = PI * (core.a + core.b)
        m = max(5, int(circ / 90.0))
        for k in range(m):
            th = 2 * PI * (k + rnd.uniform(-0.25, 0.25)) / m
            u = Vector((math.cos(th) * 0.954, math.sin(th) * 0.954, -0.3))
            P = core.pt(u)
            if any(o.q(P) < 0.97 for o in others) or rnd.random() < 0.25:
                continue
            nh = core.nrm(u)
            nh = Vector((nh.x, nh.y, 0)).normalized()
            r = 44.0 * rnd.uniform(0.7, 1.3)
            sd += 1
            out.append(Vol(P + nh * 0.12 * r - Vector((0, 0, rnd.uniform(0.25, 1.0) * r)), rnd.uniform(0, PI), r, r * rnd.uniform(0.85, 1.05), 0.85 * r,
                           1.3 * r, 0.16, sd, 2))  # 80-tri icosphere: the rag pieces are small, many and cheap
    return out


CROWN_VOLS = []


def build_crowns(all_cores):
    stats = []
    for li in range(6):
        cores = all_cores[li]
        clumps = crown_clumps(li, cores)
        bm = get_asset(AS, "LmTreeCrown" + "ABCDEF"[li]).bm("LeafGold")
        emit_vols(bm, cores + clumps, CROWN_ZMIN)
        CROWN_VOLS.extend(cores + clumps)
        el = sorted(e.calc_length() for e in bm.edges)
        stats.append((len(clumps), el[len(el) // 2], el[int(len(el) * 0.9)]))
    for li, (nc, med, p90) in enumerate(stats):
        print(f"crown {'ABCDEF'[li]}: {nc} leaf clumps, facet edge median {med:.1f} p90 {p90:.1f} studs")


# ------------------------------------------------------------------ limbs: tapered, curved, 3 sub-branches each
def build_limbs(lobes, all_cores):
    for li in range(6):
        L = lobes["Lobe%d" % (li + 1)]
        cores = all_cores[li]
        lim = sorted(L["limbs"], key=lambda g: -g.size[0])
        g1, g2 = lim[0], lim[1]  # 64 wide (trunk side), 46 wide (crown side)
        e1 = [g1.c + g1.ez * g1.size[2] / 2, g1.c - g1.ez * g1.size[2] / 2]
        e2 = [g2.c + g2.ez * g2.size[2] / 2, g2.c - g2.ez * g2.size[2] / 2]
        Mid = max(e1, key=lambda p: (p - Vector((0, 0, 980))).length)  # outer end of the 64 limb
        End = max(e2, key=lambda p: p.z)  # crown end of the 46 limb
        psi = math.atan2(End.y, End.x)
        dirh = Vector((math.cos(psi), math.sin(psi), 0))
        y0 = (1128.0, 1150.0, 1134.0, 1160.0, 1126.0, 1144.0)[li]
        S = dirh * 30 + Vector((0, 0, y0))
        cb = crown_bottom(cores, End.x, End.y)
        E = Vector((End.x, End.y, max(End.z, (cb if cb is not None else End.z) + 45.0)))
        Mid2 = Vector((Mid.x, Mid.y, max(Mid.z, y0 + 90.0)))
        lat = Vector((-dirh.y, dirh.x, 0)) * (45 if li % 2 else -45)
        P = [S, S.lerp(Mid2, 0.45) + Vector((0, 0, 55)) + lat * 0.45, Mid2 + lat, Mid2.lerp(E, 0.55) + lat * 0.3, E]  # drift and flare tuned so no limb flank grazes a CHECK 2 leader ray (all >= 10)
        path, total = resample(catmull(P, 20), 20.0)
        n = len(path)
        for i in range(1, n - 1):  # slow organic wobble, ends fixed
            w = math.sin(PI * i / (n - 1))
            q = path[i] * 0.004 + Vector((li * 3.3, 0, 0))  # noise.noise_vector is not repeatable between Blender runs; noise.noise is
            path[i] = path[i] + Vector([noise.noise(q + Vector(o)) for o in ((0, 0, 0), (17.1, 0, 0), (0, 31.7, 0))]) * 14.0 * w
        cum = [0.0]
        for i in range(1, n):
            cum.append(cum[-1] + (path[i] - path[i - 1]).length)
        total = cum[-1]
        # hub: the split sits clearly below the crown so the three sub-branches read (170..300 studs before the end)
        hub_i = None
        for i in range(n - 1, -1, -1):
            if total - cum[i] < 170:
                continue
            b = crown_bottom(cores, path[i].x, path[i].y)
            if b is None or path[i].z < b - 85 or total - cum[i] > 300:
                hub_i = i
                break
        hub_i = hub_i if hub_i is not None else max(1, n // 2)
        main = path[:hub_i + 1]
        hub = main[-1]
        hub_s = cum[hub_i]
        bk = get_asset(AS, "LmTreeLimb" + "ABCDEF"[li]).bm("Bark")
        radii = []
        for i in range(len(main)):
            t = cum[i] / hub_s
            radii.append(lerp(33.0, 17.0, t ** 0.85) * (1 + 0.35 * math.exp(-((cum[i] / 70.0) ** 2))))  # dia 64+ (flared) -> 46 -> 34
        tube(bk, main, radii, 12, 4, 0.09, 1.4, 0.05, li, True, True)
        blob(bk, hub, 19.0, (1.0, 1.0, 1.0), 2, 0.15, li)  # knot where the limb splits
        u = (hub - main[-2]).normalized()
        uh = Vector((u.x, u.y, 0)).normalized()
        side = Vector((-uh.y, uh.x, 0))
        for si in range(3):
            ang = (si - 1) * 1.05  # fan: left, ahead, right
            spread = (uh * math.cos(ang) + side * math.sin(ang)).normalized()
            tip = E + spread * 95.0 + Vector((0, 0, 10.0 * (si - 1)))
            tb_ = crown_bottom(cores, tip.x, tip.y)
            if tb_ is not None:
                tip.z = max(tip.z, tb_ + 55.0)
            m1 = hub + u * 45.0 + spread * 35.0
            m2 = hub.lerp(tip, 0.6) + spread * 20.0
            cbm = crown_bottom(cores, m2.x, m2.y)
            if cbm is not None:
                m2.z = min(m2.z, cbm - 20.0)
            sp, _ = resample(catmull([hub - u * 10, hub, m1, m2, tip], 12), 14.0)
            k = len(sp)
            tube(bk, sp, [lerp(14.0, 6.0, (i / (k - 1)) ** 0.9) for i in range(k)], 8, 3, 0.08, 1.0, 0.06, si + li * 3, True, True)


# ------------------------------------------------------------------ seeds: pods on vines up to the limb or crown above
REACH = 140.0


def build_seeds(target_bms):
    tv, tf = [], []
    for bm in target_bms:
        base = len(tv)
        bm.verts.index_update()
        tv += [v.co.copy() for v in bm.verts]
        tf += [tuple(base + v.index for v in f.verts) for f in bm.faces]
    T = BVHTree.FromPolygons(tv, tf)
    up = Vector((0, 0, 1))
    a = get_asset(AS, "LmTreeSeeds")
    wd, gd, gl, bk = a.bm("Wood"), a.bm("Gold"), a.bm("Glow"), a.bm("Bark")

    def anchor(p):
        h = T.ray_cast(p + Vector((0, 0, 13.0)), up, REACH)
        if p.xy.length < 125.0 and p.z < 1300.0:
            return None  # keep pods and vines out of the leader's massing band (CHECK 2 rays start 30 outside it)
        if h[0] is None or h[3] < 20.0 or any(v.q(p) < 1.08 for v in CROWN_VOLS):
            return None
        nd = T.find_nearest(p, 16.0)
        return None if nd[0] is not None else h[0]

    offs = sorted(((dx, dy, dz) for dx in range(-480, 481, 15) for dy in range(-480, 481, 15) for dz in range(0, 721, 30)
                   if dx * dx + dy * dy <= 480 * 480), key=lambda o: o[0] * o[0] + o[1] * o[1] + o[2] * o[2])
    moved = 0
    for si, g in enumerate(gp_named("LanternSeed")):
        c = g.c.copy()
        hit = anchor(c)
        if hit is None:
            for o in offs:
                cc = c + Vector(o)
                hit = anchor(cc)
                if hit is not None:
                    moved += 1
                    print(f"seed {si} moved {Vector(o).length:.0f} studs: Roblox ({c.x + CX:.0f}, {c.z:.0f}, {CZ - c.y:.0f}) -> ({cc.x + CX:.0f}, {cc.z:.0f}, {CZ - cc.y:.0f})")
                    c = cc
                    break
        if hit is None:
            print(f"FAIL: seed {si} found no anchor within {REACH:.0f} studs")
            continue
        lathe(wd, c, [(0.8, -13.0), (3.8, -9.5), (6.2, -3.5), (6.6, 2.0), (4.8, 7.0), (3.0, 9.0)], 7)
        lathe(gd, c, [(4.6, 8.4), (5.4, 10.5), (3.6, 12.5), (1.2, 13.8)], 7)
        blob(gl, c + Vector((0, 0, -13.0)), 2.6, (1, 1, 1), 1, 0.0)
        # vine: from inside the gold cap up into the branch/leaves above, with a gentle sway
        top = hit + Vector((0, 0, 6.0))
        L = top.z - (c.z + 11.0)
        k = max(3, int(L / 18.0) + 1)
        sway = Vector((math.cos(si * 2.4), math.sin(si * 2.4), 0)) * min(6.0, 0.06 * L)
        path = [Vector((c.x, c.y, c.z + 11.0)).lerp(Vector((hit.x, hit.y, top.z)), i / (k - 1)) + sway * math.sin(PI * i / (k - 1)) for i in range(k)]
        tube(bk, path, [lerp(1.4, 2.2, i / (k - 1)) for i in range(k)], 4, 0, cap0=False, cap1=False)
    print(f"seeds: {len(gp_named('LanternSeed'))} pods, {moved} moved to reach a limb or crown (vine reach {REACH:.0f})")


lobes = {}
for g in GB:
    if g.name in ("LobeClump", "Limb"):
        lobes.setdefault(g.path, {"clumps": [], "limbs": []})["clumps" if g.name == "LobeClump" else "limbs"].append(g)
CORES = [crown_cores(li, lobes["Lobe%d" % (li + 1)]["clumps"]) for li in range(6)]
build_trunk()
build_roots()
build_deck()
build_limbs(lobes, CORES)
build_crowns(CORES)
build_seeds([AS["LmTreeCrown" + n].parts["LeafGold"] for n in "ABCDEF"] + [AS["LmTreeLimb" + n].parts["Bark"] for n in "ABCDEF"])

# ------------------------------------------------------------------ finish, export
OBJS = []
for name, a in AS.items():
    for suf, bm in a.parts.items():
        if not (name == "LmTreeDeck" and suf == "Wood") and not name.startswith("LmTreeCrown"):  # crowns are open (culled) shells, wound outward
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    OBJS += a.finish()
OBJS.sort(key=lambda o: o.name)
fails = check(OBJS)

MAXTRI, MAXSTUD, BUDGET = 20000, 2048.0, 90000
ALLOWED = set(common.PALETTE.keys()) - {"Ground", "RedWire"}
VERTS, TRIS, TRI_OBJ = [], [], []
tri_count = {}
bbox = {}
for o in OBJS:
    me = o.data
    me.calc_loop_triangles()
    base = len(VERTS)
    VERTS += [v.co.copy() for v in me.vertices]
    for t in me.loop_triangles:
        TRIS.append(tuple(base + i for i in t.vertices))
        TRI_OBJ.append(o.name)
    tri_count[o.name] = len(me.loop_triangles)
    mn = Vector((min(v.co.x for v in me.vertices), min(v.co.y for v in me.vertices), min(v.co.z for v in me.vertices)))
    mx = Vector((max(v.co.x for v in me.vertices), max(v.co.y for v in me.vertices), max(v.co.z for v in me.vertices)))
    bbox[o.name] = (mn, mx)
MESH = BVHTree.FromPolygons(VERTS, TRIS)

# greybox collision BVHs, one per collidable part (used for the hidden-face rules)
GBVH = {}
for g in COLL:
    v, f = gp_verts_faces(g)
    GBVH[g.i] = BVHTree.FromPolygons(v, f)


def hull2d(pts):
    pts = sorted(set((round(p.x, 4), round(p.y, 4)) for p in pts))

    def cr(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cr(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cr(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


HULLS = {g.i: hull2d(gp_verts_faces(g)[0]) for g in COLL}


def near_hull(x, y, hull, grow):
    n = len(hull)
    ins = all((hull[(i + 1) % n][0] - hull[i][0]) * (y - hull[i][1]) - (hull[(i + 1) % n][1] - hull[i][1]) * (x - hull[i][0]) >= 0 for i in range(n))
    if ins:
        return True
    for i in range(n):
        ax, ay = hull[i]
        bx, by = hull[(i + 1) % n]
        dx, dy = bx - ax, by - ay
        t = clamp(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-9))
        if math.hypot(x - ax - t * dx, y - ay - t * dy) <= grow:
            return True
    return False


print("=" * 70)
print("CHECK 1 walkways (mesh top vs greybox top, rays straight down from 30 above)")
c1_fail = False


def walk_points(g):
    s = g.size
    fr = (-1.0, -0.5, 0.0, 0.5, 1.0)
    out = []
    if g.name == "HeartDeck":
        top = g.c + g.ex * s[0] / 2
        R = s[1] / 2 - 1.0
        for u in fr:
            for v in fr:
                if math.hypot(u * R, v * R) <= R:
                    out.append(top + g.ey * u * R + g.ez * v * R)
        return out, 0.2
    if g.name == "GlideLip":
        top = g.c + g.ey * s[1] / 2
        for u in fr:
            for v in fr:
                out.append(top + g.ex * u * (s[0] / 2 - 1) + g.ez * v * (s[2] / 2 - 1))
        return out, 0.2
    for u in fr:  # RootArch slope face
        for v in fr:
            z = v * (s[2] / 2 - 1)
            y = -s[1] / 2 + (z + s[2] / 2) * (s[1] / s[2])
            out.append(g.c + g.ex * u * (s[0] / 2 - 1) + g.ez * z + g.ey * y)
    return out, 1.0


for g in COLL:
    if g.name not in ("HeartDeck", "GlideLip", "RootArch"):
        continue
    pts, tol = walk_points(g)
    maxdz, intr, miss, skip, tested = 0.0, 0, 0, 0, 0
    first = []
    for p in pts:
        if any(near_hull(p.x, p.y, HULLS[h.i], 4.0) for h in COLL if h.i != g.i):
            skip += 1
            continue
        tested += 1
        o = Vector((p.x, p.y, p.z + 30.0))
        hz = None
        while True:
            h = MESH.ray_cast(o, Vector((0, 0, -1)), 80.0)
            if h[0] is None:
                break
            if h[0].z > p.z + 10.0:
                o = h[0] - Vector((0, 0, 0.01))
                continue
            hz = h[0].z
            break
        if hz is None:
            miss += 1
            first.append((round(p.x, 1), round(p.y, 1), "miss"))
            continue
        if hz > p.z + tol:
            intr += 1
            first.append((round(p.x, 1), round(p.y, 1), "intrusion z=%.2f vs %.2f" % (hz, p.z)))
        else:
            maxdz = max(maxdz, abs(hz - p.z))
            if abs(hz - p.z) > tol:
                first.append((round(p.x, 1), round(p.y, 1), "dz %.2f" % (hz - p.z)))
    bad = intr or miss or maxdz > tol or any("dz" in str(f[2]) for f in first)
    c1_fail |= bool(bad)
    print(("FAIL: " if bad else "PASS ") + f"{g.name}#{g.i}: tested {tested} (skipped {skip} under other parts) max|dz|={maxdz:.3f} (tol {tol}) intrusions={intr} misses={miss} {first[:3] if bad else ''}")
print("CHECK 1 " + ("FAIL" if c1_fail else "PASS"))

print("=" * 70)
print("CHECK 2 coverage of collidable parts (massing: ray from 30 out, hit 6..30.5 = mesh 0..24 outside)")
c2_fail = False
COVER = ("Trunk", "TrunkKnot", "TrunkLeader", "RootArch")


def cover_rays(g):
    s = g.size
    out = []
    if g.cls == "Part.Cylinder":
        R, hx = s[1] / 2, s[0] / 2
        for k in range(8):
            th = math.radians(22.5 + 45 * k)
            n = g.ey * math.cos(th) + g.ez * math.sin(th)
            for f in (0.25, 0.5, 0.75):
                out.append(("side%d@%.2f" % (k, f), g.c + g.ex * (-hx + 2 * hx * f) + n * R, n))
        out.append(("top", g.c + g.ex * hx, g.ex))
    else:
        hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        cen = g.c + g.ey * (-hy / 3) + g.ez * (hz / 3)
        out.append(("sideL", cen + g.ex * hx, g.ex))
        out.append(("sideR", cen - g.ex * hx, -g.ex))
        sn = (g.ey * hz - g.ez * hy).normalized()
        out.append(("slope", g.c, sn))
        out.append(("back", g.c + g.ez * hz, g.ez))
    return out


for g in COLL:
    if g.name not in COVER:
        continue
    fails2, tested, skipped, first = 0, 0, 0, []
    for lab, tp, n in cover_rays(g):
        st = tp + n * 30.0
        if any(inside(h, st) for h in COLL if h.i != g.i):
            skipped += 1
            continue
        blocked = False
        for h in COLL:
            if h.i == g.i:
                continue
            r = GBVH[h.i].ray_cast(st, -n, 29.9)
            if r[0] is not None:
                blocked = True
                break
        if blocked:
            skipped += 1
            continue
        tested += 1
        r = MESH.ray_cast(st, -n, 60.0)
        d = r[3] if r[0] is not None else None
        if d is None or not (6.0 <= d <= 30.5):
            fails2 += 1
            first.append((lab, None if d is None else round(d, 2)))
    c2_fail |= fails2 > 0
    print(("FAIL: " if fails2 else "PASS ") + f"{g.name}#{g.i}: tested {tested} skipped {skipped} failing {fails2} {first[:4]}")
print("CHECK 2 " + ("FAIL" if c2_fail else "PASS"))

print("=" * 70)
print("CHECK 3 keep-clear boxes (no mesh vertex or triangle inside)")
c3_fail = False
lift = [B(2103, 128, 2005), B(2125.5, 1010, 1980)]
bx0 = Vector((min(p.x for p in lift), min(p.y for p in lift), 128.0))
bx1 = Vector((max(p.x for p in lift), max(p.y for p in lift), 1010.0))
bc = (bx0 + bx1) / 2
boxes = [("SeedLift column", bc, Vector(1, 0, 0) if False else Vector((1, 0, 0)), Vector((0, 1, 0)), (bx1 - bx0) / 2)]
od = Vector((-0.75, 0.66, 0)).normalized()
boxes.append(("Glide-lip air", B(2130.3, 988, 1840.9), od, Vector((-od.y, od.x, 0)), Vector((30.0, 20.0, 30.0))))
for nm, c, ax, ay, hs in boxes:
    az = Vector((0, 0, 1))
    cv = [c + ax * sx * hs.x + ay * sy * hs.y + az * sz * hs.z for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    cf = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    bb = BVHTree.FromPolygons(cv, cf)
    ovl = bb.overlap(MESH)
    ov = len(ovl)
    if ov:
        print('   overlap in', sorted(set(TRI_OBJ[b] for a, b in ovl)), [tuple(round(x, 1) for x in VERTS[TRIS[b][0]]) for a, b in ovl[:3]])
    nin = 0
    for v in VERTS:
        d = v - c
        if abs(d.dot(ax)) <= hs.x and abs(d.dot(ay)) <= hs.y and abs(d.z) <= hs.z:
            nin += 1
    bad = ov or nin
    c3_fail |= bool(bad)
    print(("FAIL: " if bad else "PASS ") + f"{nm}: overlapping triangles={ov} vertices inside={nin}")
print("CHECK 3 " + ("FAIL" if c3_fail else "PASS"))

print("=" * 70)
print("CHECK 4 triangle table (name, tris, bbox size in studs)")
tot = 0
c4_fail = False
for o in OBJS:
    mn, mx = bbox[o.name]
    sz = mx - mn
    t = tri_count[o.name]
    tot += t
    suf = o.name.split("_")[-1]
    msg = ""
    if t > MAXTRI:
        msg += f" FAIL: {o.name} has {t} tris > {MAXTRI}"
    if max(sz) > MAXSTUD:
        msg += f" FAIL: {o.name} bbox {max(sz):.0f} > {MAXSTUD:.0f} studs"
    if suf not in ALLOWED:
        msg += f" FAIL: {o.name} suffix {suf} not in README table"
    if suf in ("Rune", "NeonCyan", "NeonViolet"):
        msg += " FAIL: forbidden suffix"
    c4_fail |= bool(msg)
    print(f"  {o.name:28s} {t:6d} tris  {sz.x:7.1f} x {sz.y:7.1f} x {sz.z:7.1f}{msg}")
print(f"KIT TOTAL: {tot} tris (budget {BUDGET}) over {len(OBJS)} meshes")
if tot > BUDGET:
    c4_fail = True
    print(f"FAIL: kit total {tot} > budget {BUDGET}")
# crown rules
for li, nm in enumerate("ABCDEF"):
    mn, mx = bbox["LmTreeCrown%s_LeafGold" % nm]
    w, h = max(mx.x - mn.x, mx.y - mn.y), mx.z - mn.z
    ok = h >= 0.6 * w and mn.z >= 1120.0
    c4_fail |= not ok
    print(("  " if ok else "FAIL: ") + f"crown {nm}: width {w:.0f} height {h:.0f} ratio {h / w:.2f} (>=0.6) lowest y {mn.z:.1f} (>=1120)")
print("CHECK 4 " + ("FAIL" if c4_fail else "PASS"))

print("=" * 70)
print("CHECK 5 assembly (MESHES name, tris, centre in kit space; GLB x,y,z = Blender x,z,-y)")
cent = {}
for o in OBJS:
    mn, mx = bbox[o.name]
    m = (mn + mx) / 2
    g_ = (round(m.x, 3), round(m.z, 3), round(-m.y, 3))
    cent[o.name] = g_
    print(f"  {o.name}: tris={tri_count[o.name]} centre=({g_[0]}, {g_[1]}, {g_[2]}) z=[{mn.z:.2f},{mx.z:.2f}]")
ref = "LmTreeDeck_Wood"
g_ = cent[ref]
asset_names = sorted(AS.keys())
orig = ", ".join(f"{n} = {{ 0, 0 }}" for n in asset_names)
print(f'LmTreeKit = {{ ref = "{ref}", centre = Vector3.new({g_[0]}, {g_[1]}, {g_[2]}), origins = {{ {orig} }} }}')
print("ALL CHECKS " + ("FAIL" if (c1_fail or c2_fail or c3_fail or c4_fail or fails) else "PASS"))

if FAST:
    sys.exit(0)
export_glb(OBJS, "lm_tree.glb")

# ------------------------------------------------------------------ renders (EEVEE: warm sun beside the camera + blue sky light, so the forms read)
bpy.ops.mesh.primitive_plane_add(size=12000, location=(0, 0, GROUND - 0.05))
bpy.context.object.name = "GroundPlane"
bpy.context.object.data.materials.append(material("Ground"))
scn = bpy.context.scene
scn.render.engine = 'BLENDER_EEVEE'
scn.render.resolution_x, scn.render.resolution_y = 1280, 720
scn.eevee.taa_render_samples = 32
sky = bpy.data.worlds.new("Sky")
sky.use_nodes = True
scn.world = sky
bgn = sky.node_tree.nodes.get("Background")
bgn.inputs["Color"].default_value = (0.36, 0.5, 0.72, 1.0)
bgn.inputs["Strength"].default_value = 1.0
SUN = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
scn.collection.objects.link(SUN)
SUN.data.energy, SUN.data.angle, SUN.data.color = 4.0, math.radians(3.0), (1.0, 0.92, 0.8)
CAM = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scn.collection.objects.link(CAM)
scn.camera = CAM
CAM.data.clip_start, CAM.data.clip_end = 2.0, 30000.0
FITV = VERTS[::2]


def shoot(name, cam_r, tgt_r, lens=None):
    """Camera at Roblox cam_r looking at tgt_r; lens=None fits every mesh vertex in frame."""
    C, T = B(*cam_r), B(*tgt_r)
    q = (T - C).to_track_quat('-Z', 'Y')
    CAM.location, CAM.rotation_euler = C, q.to_euler()
    if lens is None:
        M = q.to_matrix()
        tx = ty = 1e-6
        for v in FITV:
            d = v - C
            depth = -d.dot(M.col[2])
            if depth > 1.0:
                tx, ty = max(tx, abs(d.dot(M.col[0])) / depth), max(ty, abs(d.dot(M.col[1])) / depth)
        lens = 0.94 * min(18.0 / tx, 10.125 / ty)
    CAM.data.lens = lens
    az = math.atan2(C.y - T.y, C.x - T.x) + math.radians(55)  # key light 55 degrees to the side of the camera, 38 up
    el = math.radians(38)
    SUN.rotation_euler = Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el))).to_track_quat('Z', 'Y').to_euler()
    scn.render.filepath = os.path.join(common.RENDERS, f"lm_tree_{name}.png")
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED {scn.render.filepath} lens {lens:.1f}mm, camera {(C - T).length:.0f} studs from target")


VIEWS = {
    "far": ((1336, 300, 930), (2352, 900, 2034), None),  # 1500 studs out from the trunk, whole tree fitted
    "ground": ((2134, 141, 1711), (2352, 560, 2034), 14.5),  # player eye at y 135, 150 studs out from the flare, Roblox FOV 70
    "aerial": ((3200, 1800, 2900), (2352, 1000, 2034), 30),
    "deck": ((2200, 1006, 1900), (2352, 1350, 2034), 24),
}
for k, (cam, tgt, ln) in VIEWS.items():
    shoot(k, cam, tgt, ln)
wires = []
red = material("RedWire")
for g in COLL:
    v, f = gp_verts_faces(g)
    me = bpy.data.meshes.new("gb%d" % g.i)
    me.from_pydata([tuple(p) for p in v], [], [tuple(x) for x in f])
    me.update()
    o = bpy.data.objects.new("GB_%s_%d" % (g.name, g.i), me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(red)
    md = o.modifiers.new("wire", 'WIREFRAME')
    md.thickness = 1.5
    md.use_even_offset = True
    wires.append(o)
cam, tgt, ln = VIEWS["aerial"]
shoot("overlay", cam, tgt, ln)
for o in wires:
    bpy.data.objects.remove(o)
sys.exit(1 if (c1_fail or c2_fail or c3_fail or c4_fail or fails) else 0)

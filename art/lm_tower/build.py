"""Spawn Tower kit (landmark phase 2): detailed stylized gothic spire built over art/lm_tower/greybox.json.
Origin = (0, -260) at Roblox height 0; Blender = (X, -(Z + 260), Y). Collidable greybox parts stay as invisible collision in game,
these meshes are what the player sees. Runs checks 1-4 (fit to the greybox, keep-clear boxes, triangles, assembly table) and renders.
Run: blender -b --python art/lm_tower/build.py -> art/export/lm_tower.glb + art/renders/lm_tower_*.png"""
import bpy, bmesh, json, math, os, sys, time
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "lib"))
from common import Asset, reset, export_glb, render, material, HARD_TRIS  # noqa: E402

T0 = time.time()
PI = math.pi
cos, sin, rad = math.cos, math.sin, math.radians
CX, CZ = 0.0, -260.0
reset()

# ------------------------------------------------------------------ greybox
Pm = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox (x,y,z) -> Blender (x,-z,y), a rotation


def rbp(x, y, z):
    return Vector((x - CX, -(z - CZ), y))


GP = []
for i, p in enumerate(json.load(open(os.path.join(HERE, "greybox.json")))["parts"]):
    c = p["cf"]
    R = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11])))
    GP.append(dict(i=i, n=p["n"], path=p["path"], cls=p["cls"], s=Vector(p["s"]), c=rbp(*c[:3]), R=Pm @ R, col=p["col"]))


def gpart(name, path=None):
    return [g for g in GP if g["n"] == name and (path is None or g["path"] == path)]


def alpha_of(v):  # direction angle (deg) of a Blender xy vector in the kit's convention (0 = spawn side = Blender -Y)
    return math.degrees(math.atan2(v.x, -v.y))


# ------------------------------------------------------------------ primitives (bmesh, absolute Blender coords)
ASSETS = {}


def A(name):
    if name not in ASSETS:
        ASSETS[name] = Asset(name)
    return ASSETS[name]


def F(bm, vs):
    try:
        return bm.faces.new(vs)
    except ValueError:
        return None


def loft(bm, rings, closed=False, caps=True):
    """Skins rings (lists of Vector, or a single Vector = apex). Normals are fixed per asset by prep()."""
    vs = [[bm.verts.new(r)] if isinstance(r, Vector) else [bm.verts.new(p) for p in r] for r in rings]
    m = len(vs)
    for k in range(m if closed else m - 1):
        a, b = vs[k], vs[(k + 1) % m]
        if len(a) == 1 and len(b) == 1:
            continue
        n = max(len(a), len(b))
        for i in range(n):
            j = (i + 1) % n
            F(bm, (a[0], b[j], b[i]) if len(a) == 1 else (a[i], a[j], b[0]) if len(b) == 1 else (a[i], a[j], b[j], b[i]))
    if caps and not closed:
        for r in (vs[0], vs[-1]):
            if len(r) > 2:
                F(bm, r)


def ringpts(cx, cy, r, n, rot, z):
    return [Vector((cx + r * cos(rot + 2 * PI * i / n), cy + r * sin(rot + 2 * PI * i / n), z)) for i in range(n)]


def lathe(bm, prof, n, cx=0.0, cy=0.0, rot=0.0, apo=True, closed=False):
    """Revolves [(r, z)...]; r given as apothem (apo) or circumradius; r < 0.005 = apex. closed joins last to first (ring)."""
    k = 1 / cos(PI / n) if apo else 1.0
    loft(bm, [Vector((cx, cy, z)) if r < 0.005 else ringpts(cx, cy, r * k, n, rot, z) for r, z in prof], closed=closed)


def lathe_arc(bm, prof, a0, a1, nseg, cx=0.0, cy=0.0):
    """Closed-profile ring over the angular interval a0..a1 (kit alpha degrees); end faces are capped."""
    rings = []
    for i in range(nseg + 1):
        al = rad(a0 + (a1 - a0) * i / nseg)
        nrm = Vector((sin(al), -cos(al), 0))
        rings.append([Vector((cx, cy, z)) + nrm * r for r, z in prof])
    loft(bm, rings)


def poly_rot(alpha0, n):  # lathe rot so polygon flat centres sit at alpha0 + k*360/n
    return rad(alpha0 - 90 + 180.0 / n)


def box(bm, c, size, R=None):
    R = R or Matrix.Identity(3)
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    loft(bm, [[Vector(c) + R @ Vector((x * hx, y * hy, -hz)) for x, y in q], [Vector(c) + R @ Vector((x * hx, y * hy, hz)) for x, y in q]])


class Fr:
    """Local frame: origin = (cx,cy) + r outward along alpha, height y; p(u,v,w) = tangent u, up v, outward w."""

    def __init__(s, a, r=0.0, y=0.0, cx=0.0, cy=0.0):
        t = rad(a)
        s.a, s.n, s.t = a, Vector((sin(t), -cos(t), 0)), Vector((cos(t), sin(t), 0))
        s.o = Vector((cx, cy, y)) + s.n * r

    def p(s, u, v, w=0.0):
        return s.o + s.t * u + Vector((0, 0, v)) + s.n * w


def fbox(bm, f, u0, u1, v0, v1, w0, w1):
    loft(bm, [[f.p(u0, v, w0), f.p(u1, v, w0), f.p(u1, v, w1), f.p(u0, v, w1)] for v in (v0, v1)])


def floft(bm, f, secs, closed=False):  # secs: [(v, [(u, w), ...])]
    loft(bm, [[f.p(u, v, w) for u, w in pts] for v, pts in secs], closed=closed)


def fprism(bm, f, pts, w0, w1):  # polygon of (u, v) extruded along w
    loft(bm, [[f.p(u, v, w) for u, v in pts] for w in (w0, w1)])


def fring(bm, f, outer, inner, w0, w1):  # closed loops (same length) of (u, v): frame solid with a hole
    n = len(outer)
    V = {(k, d): [bm.verts.new(f.p(u, v, w)) for u, v in pts] for k, pts in (("o", outer), ("i", inner)) for d, w in ((0, w0), (1, w1))}
    for i in range(n):
        j = (i + 1) % n
        for a, b in ((("o", 1), ("i", 1)), (("o", 0), ("i", 0)), (("o", 0), ("o", 1)), (("i", 0), ("i", 1))):
            F(bm, (V[a][i], V[a][j], V[b][j], V[b][i]))


def arch(hw, hs, f=1.0, k=3):
    """Pointed arch from the left springing (-hw, hs) over the apex to (hw, hs); f=1 equilateral, larger = more drawn out."""
    R = 2 * hw * f
    cx = -hw + R
    ta = math.acos((hw - R) / R)
    left = [(cx + R * cos(PI - (PI - ta) * i / k), hs + R * sin(PI - (PI - ta) * i / k)) for i in range(k + 1)]
    return left + [(-x, y) for x, y in reversed(left[:-1])]


def arch_rise(hw, f=1.0):
    R = 2 * hw * f
    return math.sqrt(R * R - (R - hw) ** 2)


def lancet(A_, f, hw, H, t=1.5, depth=1.6, mull=True, k=2, dark="DarkStone", stone="Stone"):
    """Recessed lancet window standing on v=0 of frame f: dark back, stone surround, centre mullion."""
    hs = H - arch_rise(hw)
    inner = [(-hw, 0)] + arch(hw, hs, 1.0, k) + [(hw, 0)]
    outer = [(-hw - t, -t)] + arch(hw + t, hs, 1.0, k) + [(hw + t, -t)]
    fprism(A_.bm(dark), f, inner, -0.6, 0.35)
    fring(A_.bm(stone), f, outer, inner, -0.6, depth)
    if mull:
        fbox(A_.bm(stone), f, -0.4, 0.4, 0.0, hs * 0.78, -0.4, 0.9)


def course(A_, suf, y, r_in, r_out, n, rot, cx=0.0, cy=0.0, apo=True, h=1.8):
    """Stepped moulding ring around a polygon (r_in embedded, r_out projecting)."""
    prof = [(r_in, y - h), (r_out, y - h), (r_out, y - h * 0.2), (r_out - 1.1, y + h * 0.3), (r_out - 1.1, y + h), (r_in, y + h)]
    lathe(A_.bm(suf), prof, n, cx, cy, rot, apo, closed=True)


def cone(A_, suf, cx, cy, y, r, h, n, rot, rows=4, over=2.4, apo=True):
    """Stepped steep roof (pyramid/cone): eave at y, apex at y+h; r = apothem at the eave before overhang."""
    r0 = r + over
    prof = [(r0, y - 1.4), (r0, y + 0.2)]
    for i in range(rows):
        rt = r0 * (1 - (i + 1) / rows)
        yt = y + 0.2 + (h - 0.2) * (i + 1) / rows
        prof += [(rt + 0.55, yt)] + ([(rt, yt + 0.3)] if i < rows - 1 else [(0, yt)])
    lathe(A_.bm(suf), prof, n, cx, cy, rot, apo)


def tetra(bm, p0, p1, p2, apex):
    loft(bm, [[p0, p1, p2], apex])


def crockets(A_, f, v0, v1, step, w, size=1.8, suf="Stone", u=0.0):
    """Little leaf crockets up an edge: tetrahedra on frame f (edge at w), every `step` studs."""
    bm = A_.bm(suf)
    v = v0
    while v < v1:
        tetra(bm, f.p(u - size * 0.6, v, w), f.p(u + size * 0.6, v, w), f.p(u, v + size * 0.2, w - size * 0.3), f.p(u, v + size * 1.5, w + size * 1.0))
        v += step


def lat_posts(A_, suf, cx, cy, y0, y1, alpha, r, apo_, base=3.0, cap=4.0):
    """Slender column with base and capital at polar position (alpha, r)."""
    n = 8
    pos = Vector((cx, cy, 0)) + Vector((sin(rad(alpha)), -cos(rad(alpha)), 0)) * r
    a2 = apo_ * 1.28
    prof = [(a2 * 1.1, y0), (a2 * 1.1, y0 + base * 0.6), (a2 * 0.8, y0 + base), (apo_, y0 + base + 1.5), (apo_, y1 - cap - 1.5), (a2 * 0.8, y1 - cap), (a2 * 1.1, y1 - cap * 0.5), (a2 * 1.1, y1)]
    lathe(A_.bm(suf), prof, n, pos.x, pos.y, poly_rot(alpha, n))


def prep(a):
    for k in [k for k, b in a.parts.items() if not b.faces]:
        a.parts.pop(k).free()
    for bm in a.parts.values():
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method='BEAUTY', ngon_method='EAR_CLIP')


# ------------------------------------------------------------------ shared detail helpers
def arcs_between(gaps):
    """gaps [(alpha, halfwidth)] -> list of (a0, a1) arcs covering the circle outside the gaps."""
    g = sorted(((a % 360) - h, (a % 360) + h) for a, h in gaps)
    out = []
    for i in range(len(g)):
        a0 = g[i][1]
        a1 = g[(i + 1) % len(g)][0] + (360 if i + 1 == len(g) else 0)
        out.append((a0, a1))
    return out


def balustrade(a, cx, cy, r, y, gaps, step=5.5, arcs=None, wall=2.4, bal=6.0):
    """Stone balustrade OUTSIDE radius r on the walkway at height y: base wall, balusters, cap rail; open at the gaps."""
    S = a.bm("Stone")
    for a0, a1 in (arcs or arcs_between(gaps)):
        nseg = max(2, int((a1 - a0) / 5))
        lathe_arc(S, [(r, y), (r + 2.4, y), (r + 2.4, y + wall), (r, y + wall)], a0, a1, nseg, cx, cy)
        lathe_arc(S, [(r - 0.3, y + wall + bal), (r + 2.7, y + wall + bal), (r + 2.7, y + wall + bal + 2.0), (r - 0.3, y + wall + bal + 2.0)], a0, a1, nseg, cx, cy)
        L = rad(a1 - a0) * (r + 1.2)
        nb = max(1, int(L / step))
        for i in range(nb + 1):
            al = a0 + (a1 - a0) * i / nb
            pos = Vector((cx, cy, 0)) + Vector((sin(rad(al)), -cos(rad(al)), 0)) * (r + 1.2)
            box(S, (pos.x, pos.y, y + wall + bal / 2), (1.9, 1.9, bal + 0.6), Matrix.Rotation(rad(al), 3, "Z"))


def pinnacle(a, f, v, u, w, s=2.2, h1=9.0, h2=8.0, suf="Stone"):
    """Small square pinnacle on frame f standing on height v."""
    S = a.bm(suf)
    sq = lambda k: [f.p(u - k, vv, w - k) for vv in ()]  # noqa: E731 (unused helper kept tiny)
    ring = lambda k, vv: [f.p(u - k, vv, w - k), f.p(u + k, vv, w - k), f.p(u + k, vv, w + k), f.p(u - k, vv, w + k)]  # noqa: E731
    loft(S, [ring(s, v), ring(s, v + h1), ring(s * 1.3, v + h1), ring(s * 1.3, v + h1 + 0.8), ring(s * 0.95, v + h1 + 0.8), f.p(u, v + h1 + h2, w)])


def needle(a, cx, cy, y0, apo_, y_sh, y_tip, n, rot, gold=True, crock=True, ribs=True):
    """Pinnacle/spire: short shaft (own closed solid, so the top cap exists) + octagonal needle + gold finial and crockets on the edges."""
    lathe(a.bm("Stone"), [(apo_, y0), (apo_, y_sh)], n, cx, cy, rot)
    lathe(a.bm("Stone"), [(apo_ * 1.12, y_sh), (apo_ * 1.12, y_sh + 1.2), (apo_ * 0.9, y_sh + 1.2), (0, y_tip)], n, cx, cy, rot)
    if gold:
        lathe(a.bm("Gold"), [(0.9, y_tip - 1.0), (1.8, y_tip + 1.0), (0.9, y_tip + 2.4), (0, y_tip + 5.0)], 6, cx, cy, 0.0, apo=False)
    if crock:
        k = apo_ / cos(PI / n)  # vertex radius at the shaft
        for j in range(n):
            al = math.degrees(rot) + 90 + 360.0 / n * j
            f = Fr(al, 0, 0, cx, cy)
            v = y_sh + 3.0
            while v < y_tip - 5:
                t = (v - y_sh) / (y_tip - y_sh)
                rr = k * 1.12 * (1 - t) if t < 0.97 else 0.0
                crockets(a, f, v, v + 0.1, 99, rr, size=1.5, u=0.0) if rr > 1.2 else None
                v += 5.5


# ------------------------------------------------------------------ core shaft
SN = 32
SROT = poly_rot(0, SN)
BASE_APO = 88.6
# (y0, y1, core apothem, windows per bay)
STAGES = [(216, 350, 97.0, 2), (350, 490, 95.0, 1), (490, 625, 93.0, 2), (625, 803, 91.5, 1), (803, 940, 90.0, 2), (940, 1075, 89.2, 1), (1075, 1170, 88.8, 2), (1170, 1250, 88.4, 1)]
BUTT = [(216, 350, 20, 13), (350, 490, 18, 11), (490, 625, 16, 10), (625, 775, 14, 9), (835, 945, 12, 7), (945, 1075, 11, 6), (1075, 1170, 10, 5), (1170, 1250, 9, 4)]
DRUM_APO = 86.5


def shaft_asset(y):
    return A("LmTowerShaft1" if y < 480 else "LmTowerShaft2" if y < 800 else "LmTowerShaft3")


def buttress(a, alpha, y0, y1, w, p, apo_):
    f = Fr(alpha, apo_ - 2.5, y0)
    S = a.bm("Stone")
    h = y1 - y0
    fbox(S, f, -w / 2, w / 2, 0, h - 9, 0, p + 2.5)
    floft(S, f, [(h - 9, [(-w / 2, 0), (w / 2, 0), (w / 2, p + 2.5), (-w / 2, p + 2.5)]), (h, [(-w / 2 + 1.6, 0), (w / 2 - 1.6, 0), (w / 2 - 1.6, p - 0.2), (-w / 2 + 1.6, p - 0.2)])])
    for k in (-1, 1) if w >= 14 else ():  # pinnacles on the outer shoulders of the big buttresses
        pinnacle(a, f, h, k * (w / 2 - 3.0), p - 1.2, s=1.9, h1=8, h2=9)
    # slender blind lancet on the front face
    if w >= 14 and h > 90:
        fb = Fr(alpha, apo_ + p - 0.1, y0 + 14)
        lancet(a, fb, 2.3 if w < 17 else 3.0, min(h - 40, 80), t=1.0, depth=1.0, mull=False)


def build_shaft():
    a = shaft_asset(150)
    # base zone (y 124..216): everything stays inside r <= 90 (lobby)
    lathe(a.bm("Stone"), [(BASE_APO, 124), (BASE_APO, 216)], SN, rot=SROT)
    lathe(a.bm("Stone"), [(BASE_APO + 0.6, 124), (BASE_APO - 0.2, 142)], SN, rot=SROT)  # foot chamfer (fills the gap under the core)
    for y in (130, 172, 210):
        course(a, "Stone", y, BASE_APO - 1.5, 89.2, SN, SROT, h=1.6)
    for k in range(16):  # blind lancets, two stacked on every other flat of the base
        for y0, H in ((142, 26), (176, 30))[: 2 if k % 2 == 0 else 1]:
            lancet(a, Fr(k * 22.5, BASE_APO - 0.1, y0), 3.4, H, t=0.9, depth=0.85, mull=False, k=2)
    # stages
    for i, (y0, y1, apo_, mode) in enumerate(STAGES):
        a = shaft_asset((y0 + y1) / 2)
        lathe(a.bm("Stone"), [(apo_, y0), (apo_, y1)], SN, rot=SROT)
        nxt = STAGES[i + 1][2] if i + 1 < len(STAGES) else DRUM_APO
        course(a, "Stone", y1 - 1.0, nxt - 1.5, apo_ + 2.6, SN, SROT, h=2.4)
        course(a, "Stone", y0 + 2.4, apo_ - 2.0, apo_ + 1.2, SN, SROT, h=1.4)
        yt = min(y1, 757) if i == 3 else y1
        H = yt - y0 - 46
        hw = 4.8 if mode == 2 else 7.0
        for bay in range(8):
            for al in ([bay * 45 - 11.25, bay * 45 + 11.25] if mode == 2 else [bay * 45]):
                lancet(a, Fr(al, apo_ - 0.1, y0 + 24), hw, H, t=1.6, depth=1.7)
    for y0, y1, w, p in BUTT:
        apo_ = next(s[2] for s in STAGES if s[0] <= y0 + 1 < s[1] + 1)
        a = shaft_asset((y0 + y1) / 2)
        for k in range(8):
            buttress(a, 22.5 + 45 * k, y0, y1, w, p, apo_)
    # shaft crown cornice below the drum
    a = A("LmTowerShaft3")
    course(a, "Stone", 1250.5, DRUM_APO - 1.5, 91.4, SN, SROT, h=2.5)


# ------------------------------------------------------------------ satellites
SAT = {}
for nm in ("SatBack", "SatWest", "SatEast"):
    tiers = []
    for t in "ABC":
        ps = gpart("Tier" + t, nm)
        p0 = ps[0]
        tiers.append((p0["c"].z - p0["s"].y / 2, p0["c"].z + p0["s"].y / 2, p0["s"].x / 2))
    p0 = gpart("TierA", nm)[0]
    posts = sorted(gpart("BelfryPost", nm), key=lambda g: alpha_of(g["c"] - p0["c"]))
    bal = gpart("Balcony", nm)[0]
    SAT[nm] = dict(
        name=nm, cx=p0["c"].x, cy=p0["c"].y, tiers=tiers, phi=alpha_of(p0["R"] @ Vector((1, 0, 0))) % 45,
        posts=[(alpha_of(g["c"] - p0["c"]), (g["c"] - p0["c"]).xy.length, g["c"].z - g["s"].y / 2, g["c"].z + g["s"].y / 2) for g in posts],
        bal_r=bal["s"].y / 2, bal_y=bal["c"].z + bal["s"].x / 2, alpha=alpha_of(p0["c"]), roof_y=gpart("BelfryRoof", nm)[0]["c"].z - 4,
        roof_tip=gpart("BelfryRoof", nm)[0]["s"].x / 2, fin_top=max(g["c"].z + g["s"].y / 2 for g in gpart("Finial", nm)))


def belfry(a, sd, open_):
    """Eight slim posts at the octagon corners, pointed arches between them (open or closed with a dark back), parapets, floor."""
    cx, cy = sd["cx"], sd["cy"]
    posts = sd["posts"]
    y0, y1 = posts[0][2], posts[0][3]
    S, D = a.bm("Stone"), a.bm("DarkStone")
    apoC = sd["tiers"][2][2]
    lathe(S, [(apoC + 1.8, y0 - 3), (apoC + 1.8, y0 + 1.0)], 8, cx, cy, poly_rot(sd["phi"], 8))
    for al, r, _, _ in posts:
        lat_posts(a, "Stone", cx, cy, y0, y1, al, r, 3.5, base=3.5, cap=5.0)
    n = len(posts)
    for i in range(n):
        a0, r0 = posts[i][0], posts[i][1]
        a1 = posts[(i + 1) % n][0] + (360 if i + 1 == n else 0)
        am = (a0 + a1) / 2
        chord = 2 * r0 * sin(rad((a1 - a0) / 2))
        rc = r0 * cos(rad((a1 - a0) / 2))
        f = Fr(am, rc, y0, cx, cy)
        hw = chord / 2 - 3.5
        top = y1 - y0
        apex = top - 5
        hs = apex - arch_rise(hw)
        t = 1.8
        fbox(S, f, -hw - 1.5, hw + 1.5, 0, 11, -1.7, 1.7)
        inner = arch(hw, hs, 1.0, 3)
        outer = arch(hw + t, hs, 1.0, 3)
        fprism(S, f, inner + [(x, y) for x, y in reversed(outer)], -2.0, 2.0)
        fprism(S, f, outer + [(hw + t, top), (-hw - t, top)], -1.7, 1.7)
        if not open_:
            fprism(D, f, [(-hw, 11)] + inner + [(hw, 11)], -1.0, 0.0)
    if not open_:
        lathe(S, [(rc - 2.0, y0), (rc - 2.0, y1)], 8, cx, cy, poly_rot(sd["phi"], 8))


def sat_windows(a, cx, cy, phi, y0, y1, apo_, n, per_flat=1, row=125.0, hw=None):
    rows = max(1, round((y1 - y0) / row))
    h = (y1 - y0) / rows
    flat = 2 * apo_ * math.tan(PI / n)
    for r_ in range(rows):
        for k in range(0, n, 2 if n == 16 else 1):  # the 16-gon gets a window on every other flat
            al = phi + k * 360.0 / n
            offs = [0.0] if per_flat == 1 else [-flat * 0.24, flat * 0.24]
            for u in offs:
                f = Fr(al, apo_ - 0.1, y0 + h * r_ + h * 0.14, cx, cy)
                f.o += f.t * u
                w_ = hw or min(5.2, flat * (0.2 if per_flat == 1 else 0.13))
                lancet(a, f, w_, h * 0.66, t=1.5, depth=1.6, mull=h > 90, k=3)
        if r_:
            course(a, "Stone", y0 + h * r_, apo_ - 1.5, apo_ + 1.5, n, poly_rot(phi, n), cx, cy, h=1.4)


def sat_pilasters(a, cx, cy, phi, y0, y1, apo_, nxt_apo, n=8, w=5.0):
    kv = 1 / cos(PI / n)
    for k in range(n):
        al = phi + 180.0 / n + k * 360.0 / n
        f = Fr(al, apo_ * kv - 2.2, y0, cx, cy)
        S = a.bm("Stone")
        h = y1 - y0
        fbox(S, f, -w / 2, w / 2, 0, h - 8, 0, 4.6)
        floft(S, f, [(h - 8, [(-w / 2, 0), (w / 2, 0), (w / 2, 4.6), (-w / 2, 4.6)]), (h, [(-w / 2 + 1.2, 0), (w / 2 - 1.2, 0), (w / 2 - 1.2, 2.6), (-w / 2 + 1.2, 2.6)])])


def balcony(a, sd, top=803.0):
    cx, cy, r = sd["cx"], sd["cy"], sd["bal_r"]
    S = a.bm("Stone")
    lathe(S, [(22, top - 6), (r + 3.8, top - 6), (r + 3.8, top), (22, top)], 48, cx, cy, 0.0, apo=False, closed=True)
    lathe(S, [(22, top - 22), (r - 12, top - 22), (r - 12, top - 17.5), (r - 8, top - 17.5), (r - 8, top - 13), (r - 4, top - 13), (r - 4, top - 9), (r - 0.4, top - 9), (r - 0.4, top - 6), (22, top - 6)], 32, cx, cy, 0.0, apo=False, closed=True)
    balustrade(a, cx, cy, r + 0.9, top, [(sd["alpha"] + 180, 19)])


def build_sat(nm):
    sd = SAT[nm]
    cx, cy, phi = sd["cx"], sd["cy"], sd["phi"]
    tA, tB, tC = sd["tiers"]
    n = 16 if nm == "SatEast" else 8
    rot = poly_rot(phi, n)
    a = A("LmTower" + nm)
    S = a.bm("Stone")
    y_start = tA[0]
    if nm == "SatWest":  # heavy battered plinth over the star of 4 slabs (tips at 65), y 98..152
        lathe(S, [(75, 40), (71, 70), (66.4, 98), (65.4, 152)], 8, cx, cy, poly_rot(phi, 8))
        course(a, "Stone", 98, 62, 67.6, 8, poly_rot(phi, 8), cx, cy, h=2.0)
        course(a, "Stone", 152.6, tA[2] - 1.5, 67.8, 8, poly_rot(phi, 8), cx, cy, h=2.2)
        y_start = 152
    elif nm == "SatEast":
        lathe(S, [(52, 40), (44.4 + 1.0, 62)], 16, cx, cy, rot)
    else:  # SatBack hangs from y 233: inverted stepped pendant
        lathe(S, [(tA[2] + 0.4, tA[0]), (tA[2] - 3, tA[0] - 9), (tA[2] - 11, tA[0] - 21), (tA[2] - 22, tA[0] - 34), (tA[2] - 34, tA[0] - 47), (tA[2] - 42, tA[0] - 62), (0, tA[0] - 90)], 8, cx, cy, rot)
        for k, rr in enumerate((tA[2] - 3, tA[2] - 11, tA[2] - 22)):
            course(a, "Stone", tA[0] - 9 - k * 12, rr - 3, rr + 1.4, 8, rot, cx, cy, h=1.4)
    for i, (y0, y1, ap) in enumerate(sd["tiers"]):
        ys = max(y0, y_start) if i == 0 else y0
        aa = A(f"LmTower{nm}")
        lathe(aa.bm("Stone"), [(ap + 0.4, ys), (ap + 0.4, y1)], n, cx, cy, rot)
        nxt = sd["tiers"][i + 1][2] if i < 2 else ap - 3
        course(aa, "Stone", y1 - 1.0, nxt - 1.5, ap + 3.0, n, rot, cx, cy, h=2.4)
        course(aa, "Stone", ys + 2.0, ap - 1.0, ap + 1.6, n, rot, cx, cy, h=1.6)
        per = 1
        sat_windows(aa, cx, cy, phi, ys + 8, y1 - 10, ap + 0.4, n, per, row=190)
        sat_pilasters(aa, cx, cy, phi, ys + 4, y1 - 2, ap + 0.4, nxt, 8)
    balcony(a, sd)
    # belfry + roof
    open_ = nm != "SatEast"
    belfry(a, sd, open_)
    ry = sd["roof_y"]
    if nm == "SatWest":
        cone(a, "Roof", cx, cy, ry, sd["roof_tip"] + 0.9, 50, 8, poly_rot(phi, 8), rows=6)
        r_top = ry + 50
        lathe(a.bm("Gold"), [(1.0, r_top - 1.0), (2.3, r_top + 1.0), (1.0, r_top + 3.0), (0, r_top + 8.5)], 6, cx, cy, 0.0, apo=False)
        for k in range(4):  # corner pinnacles
            al = phi + 22.5 + 90 * k
            pos = Vector((cx, cy, 0)) + Vector((sin(rad(al)), -cos(rad(al)), 0)) * 38
            needle(a, pos.x, pos.y, ry - 6, 3.0, ry + 22, ry + 44, 8, poly_rot(al, 8))
        # bell
        lathe(a.bm("Gold"), [(0.1, 1110), (1.0, 1109), (2.0, 1106), (3.6, 1099), (4.6, 1093), (4.8, 1091.6), (4.0, 1091.6), (3.4, 1093)], 12, cx, cy, 0.0, apo=False, closed=False)
        box(a.bm("Iron"), (cx, cy, 1113), (30, 2.4, 2.4), Matrix.Rotation(rad(phi + 30), 3, "Z"))
    elif nm == "SatBack":
        h = 50
        cone(a, "Roof", cx, cy, ry, sd["roof_tip"] + 0.8, h, 8, poly_rot(phi, 8), rows=8, over=2.0)
        for k in range(8):  # crocketed ribs up the hips
            f = Fr(phi + 22.5 + 45 * k, 0, 0, cx, cy)
            rv = (sd["roof_tip"] + 0.8 + 2.0) / cos(rad(22.5))
            v = ry + 4
            while v < ry + h - 8:
                tt = (v - ry) / h
                tetra(a.bm("Stone"), f.p(-1.0, v, rv * (1 - tt) + 0.2), f.p(1.0, v, rv * (1 - tt) + 0.2), f.p(0, v + 0.6, rv * (1 - tt) - 0.4), f.p(0, v + 3.6, rv * (1 - tt) + 2.2))
                v += 12
        lathe(a.bm("Gold"), [(1.3, ry + h - 1.0), (3.0, ry + h + 1.0), (1.3, ry + h + 5.0), (0, ry + h + 15.0)], 6, cx, cy, 0.0, apo=False)
    else:  # SatEast: cone from the belfry top, open lantern cupola, gold finial
        cone(a, "Roof", cx, cy, ry, sd["roof_tip"] + 1.0, 30, 16, poly_rot(phi, 16), rows=5, over=4.0)
        yt = ry + 30
        lathe(S, [(7.4, yt), (7.4, yt + 3)], 8, cx, cy, poly_rot(phi, 8))
        for k in range(8):
            lat_posts(a, "Stone", cx, cy, yt + 3, yt + 12, phi + 22.5 + 45 * k, 5.6, 0.9, base=1.2, cap=1.6)
        cone(a, "Roof", cx, cy, yt + 12, 6.2, 8, 8, poly_rot(phi, 8), rows=3, over=1.2)
        lathe(a.bm("Gold"), [(0.9, yt + 19), (2.0, yt + 21), (0.9, yt + 24), (0, yt + 29)], 6, cx, cy, 0.0, apo=False)


# ------------------------------------------------------------------ mid ring and skybridges
def build_midring():
    a = A("LmTowerMidRing")
    S = a.bm("Stone")
    lathe(S, [(88, 797), (115.4, 797), (115.4, 803), (88, 803)], 48, 0, 0, 0.0, apo=False, closed=True)
    lathe(S, [(88, 779), (100.6, 779), (100.6, 784), (104.4, 784), (104.4, 788.5), (108.0, 788.5), (108.0, 793), (111.4, 793), (111.4, 797), (88, 797)], 32, 0, 0, 0.0, apo=False, closed=True)
    gaps = [(SAT[n]["alpha"], 9.5) for n in SAT]
    balustrade(a, 0, 0, 112.8, 803, gaps)




def fprof(bm, f, pts, u0, u1):
    """Profile of (w, v) points (closed loop) extruded across u0..u1."""
    loft(bm, [[f.p(u, v, w) for w, v in pts] for u in (u0, u1)])


def build_bridges():
    for nm in ("SatWest", "SatEast", "SatBack"):
        sd = SAT[nm]
        a = A(f"LmTowerBridge{nm[3:]}")
        S, G = a.bm("Stone"), a.bm("Gold")
        f = Fr(sd["alpha"], 0, 0)
        s0, s1 = 111.0, (sd["cx"] ** 2 + sd["cy"] ** 2) ** 0.5 - sd["bal_r"] + 1.0
        L = s1 - s0
        rise = 17.0
        Rr = (L * L / 4 + rise * rise) / (2 * rise)
        n = 12
        yc = lambda s: 794.0 - (Rr - math.sqrt(max(Rr * Rr - (s - s0 - L / 2) ** 2, 0))) * -1 - rise  # noqa: E731 soffit: crown 794, springs 794 - rise... see below
        # soffit rises from 794-rise at the ends to 794 at mid-span
        soff = lambda s: 794.0 - rise + (Rr - math.sqrt(max(Rr * Rr - (s - s0 - L / 2) ** 2, 0))) * -1 + rise  # noqa: E731
        ss = [s0 + L * i / n for i in range(n + 1)]
        sf = lambda s: 794.0 - ((s - s0 - L / 2) / (L / 2)) ** 2 * rise  # noqa: E731 parabola: 794 mid, 794 - rise at the ends
        # deck slab 797..803 (24 wide) + shaped haunch under it
        fbox(S, f, -12, 12, 797, 803, s0, s1)
        top = [(s, sf(s)) for s in ss]
        fprof(S, f, [(s, v) for s, v in top] + [(s1, 797.2), (s0, 797.2)], -10.5, 10.5)
        for sg in (-1, 1):
            u0, u1 = sorted((sg * 9.8, sg * 12.6))
            fbox(S, f, u0, u1, 803, 807.4, s0, s1)
            c0, c1 = sorted((sg * 9.4, sg * 13.0))
            fbox(S, f, c0, c1, 807.4, 808.2, s0, s1)
            g0, g1 = sorted((sg * 10.4, sg * 12.0))
            fbox(G, f, g0, g1, 808.2, 808.7, s0 + 1, s1 - 1)
            sx = s0 + 12
            while sx < s1 - 10:
                p0, p1 = sorted((sg * 9.1, sg * 13.3))
                fbox(S, f, p0, p1, 803, 811.0, sx - 2.0, sx + 2.0)
                pinnacle(a, f, 811.0, sg * 11.2, sx, s=1.5, h1=2, h2=3.5)
                sx += 24
        # side string course under the deck edge
        for sg in (-1, 1):
            e0, e1 = sorted((sg * 12.0, sg * 12.9))
            fbox(S, f, e0, e1, 796.2, 797.4, s0, s1)


def sat_all():
    for nm in SAT:
        build_sat(nm)


# ------------------------------------------------------------------ flying buttresses
def build_flyers():
    for al in (110, 150, 210, 250):
        nm = f"FlyingButtress{al}"
        a = A(f"LmTowerFlyer{al}")
        S, D, G = a.bm("Stone"), a.bm("DarkStone"), a.bm("Gold")
        pier, setb, pin = gpart("Pier", nm)[0], gpart("PierSetback", nm)[0], gpart("Pinnacle", nm)[0]
        f = Fr(al, 210.0, 0)
        yb, yt = pier["c"].z - pier["s"].y / 2, pier["c"].z + pier["s"].y / 2
        # pier: flared foot, shaft with corner pilasters and string courses, blind lancets, gabled aedicules on the faces
        floft(S, f, [(yb, [(-22.4, -22.4), (22.4, -22.4), (22.4, 22.4), (-22.4, 22.4)]), (yb + 14, [(-20.1, -20.1), (20.1, -20.1), (20.1, 20.1), (-20.1, 20.1)])])
        fbox(S, f, -20.1, 20.1, yb + 14, yt, -20.1, 20.1)
        for yy in range(int(yb) + 60, int(yt) - 20, 70):
            fbox(S, f, -21.6, 21.6, yy, yy + 3.0, -21.6, 21.6)
        for su in (-1, 1):
            for sw in (-1, 1):
                fbox(S, f, su * 19.6 - 2.6, su * 19.6 + 2.6, yb + 14, yt - 6, sw * 19.6 - 2.6, sw * 19.6 + 2.6)
                pinnacle(a, f, yt - 6, su * 19.6, sw * 19.6, s=2.4, h1=6, h2=8)
        fbox(S, f, -23.2, 23.2, yt - 6, yt, -23.2, 23.2)
        for k in range(4):  # blind lancets on the four faces, two rows
            ff = Fr(al + 90 * k, 210.0 + 0, 0)
            for yy in (yb + 40, yb + (yt - yb) * 0.5):
                fr = Fr(al + 90 * k, 0, 0)
                fr.o = f.o + fr.n * 20.0
                fr.o.z = yy
                lancet(a, fr, 5.0, 74.0 if yy < yb + 100 else 60.0, t=1.4, depth=1.2, mull=False)
        # setback, pinnacle shaft + needle
        fbox(S, f, -15.3, 15.3, setb["c"].z - 30, setb["c"].z + 30, -15.3, 15.3)
        fbox(S, f, -17.4, 17.4, setb["c"].z - 30, setb["c"].z - 27, -17.4, 17.4)
        for su in (-1, 1):
            for sw in (-1, 1):
                pinnacle(a, f, setb["c"].z + 30, su * 12.5, sw * 12.5, s=2.6, h1=7, h2=9)
        y0p, y1p = pin["c"].z - 30, pin["c"].z + 30
        lathe(S, [(5.3, y0p), (5.3, y1p)], 4, f.o.x, f.o.y, rad(al - 90 + 45))
        lathe(S, [(7.4, y1p), (7.4, y1p + 2.0), (5.2, y1p + 2.0), (0, y1p + 62)], 4, f.o.x, f.o.y, rad(al - 90 + 45))
        lathe(G, [(1.0, y1p + 58), (2.0, y1p + 60), (1.0, y1p + 64), (0, y1p + 72)], 6, f.o.x, f.o.y, 0.0, apo=False)
        for k in range(4):
            fk = Fr(al + 45 + 90 * k, 0, 0)
            fk.o = f.o.copy()
            v = y1p + 6
            while v < y1p + 54:
                t = (v - y1p) / 62
                crockets(a, fk, v, v + 0.1, 99, 7.4 * 1.414 * (1 - t) * 0.8, size=1.6)
                v += 8
        # flyers: oriented beams (local z along length)
        for nmf in ("FlyerUpper", "FlyerLower"):
            g = gpart(nmf, nm)[0]
            sx, sy, sz = g["s"]
            R, c = g["R"], g["c"]
            P = lambda x, y, z: c + R @ Vector((x, y, z))  # noqa: E731
            hx, hy, hz = sx / 2 + 0.3, sy / 2 + 0.3, sz / 2 + 0.3
            loft(S, [[P(-hx, -hy, z), P(hx, -hy, z), P(hx, hy, z), P(-hx, hy, z)] for z in (-hz, hz)])
            # gable ridge on top (own solid) and blind arcade panels on the sides
            loft(S, [[P(-hx, hy - 0.2, z), P(hx, hy - 0.2, z), P(hx * 0.6, hy + 2.6, z), P(-hx * 0.6, hy + 2.6, z)] for z in (-hz, hz)])
            nbay = int(sz // 14)
            for i in range(nbay):
                z0 = -sz / 2 + (i + 0.5) * sz / nbay
                for sgn in (-1, 1):
                    if sy > 11:
                        pts = [(z0 - 3.2, -hy + 3.0), (z0 + 3.2, -hy + 3.0), (z0 + 3.2, hy - 5.0), (z0, hy - 2.0), (z0 - 3.2, hy - 5.0)]
                        loft(D, [[P(sgn * (hx + 0.1 + d), y, z) for z, y in pts] for d in (0, 0.5)])
            # bottom string
            loft(S, [[P(-hx - 0.6, -hy - 0.5, z), P(hx + 0.6, -hy - 0.5, z), P(hx + 0.6, -hy + 0.8, z), P(-hx - 0.6, -hy + 0.8, z)] for z in (-hz, hz)])


# ------------------------------------------------------------------ upper drum, gallery, crown
DN = 24
DROT = poly_rot(0, DN)
D_APO = 86.4


def build_drum():
    a = A("LmTowerDrum")
    S, G = a.bm("Stone"), a.bm("Gold")
    segs = [(1250, 1414), (1488, 1741)]
    for y0, y1 in segs:
        lathe(S, [(D_APO, y0), (D_APO, y1)], DN, rot=DROT)
    course(a, "Stone", 1252.0, D_APO - 1.5, D_APO + 3.0, DN, DROT, h=2.4)
    course(a, "Stone", 1411.0, D_APO - 1.5, D_APO + 3.0, DN, DROT, h=2.0)
    course(a, "Stone", 1491.0, D_APO - 1.5, D_APO + 3.0, DN, DROT, h=2.0)
    course(a, "Stone", 1738.0, D_APO - 1.5, D_APO + 3.4, DN, DROT, h=2.4)
    for y in (1350, 1550):  # gold bands (Gold only on trims), with stone fillets
        lathe(G, [(86.0, y - 4), (89.3, y - 4), (89.3, y + 4), (86.0, y + 4)], 48, 0, 0, 0.0, apo=False, closed=True)
        course(a, "Stone", y - 6.2, D_APO - 1.5, D_APO + 2.2, DN, DROT, h=1.4)
        course(a, "Stone", y + 6.2, D_APO - 1.5, D_APO + 2.2, DN, DROT, h=1.4)
    for k in range(12):  # 12 ribs
        f = Fr(30 * k, D_APO - 2.0, 0)
        for y0, y1 in segs:
            fbox(S, f, -2.7, 2.7, y0 + 3, y1 - 3, 0, 4.6)
        pinnacle(a, f, 1735.0, 0, 3.0, s=2.2, h1=5, h2=6)
    for k in range(12):  # lancets at the flats between the ribs
        al = 15 + 30 * k
        lancet(a, Fr(al, D_APO - 0.1, 1264), 7.2, 134, t=1.8, depth=1.8, mull=True)
        lancet(a, Fr(al, D_APO - 0.1, 1532), 8.6, 188, t=2.0, depth=2.0, mull=True)
        lancet(a, Fr(al, D_APO - 0.1, 1496), 5.0, 26, t=1.2, depth=1.2, mull=False)


GN = 64
G_POSTS = [11.25 + 22.5 * k for k in range(16)]


def build_gallery():
    a = A("LmTowerGallery")
    S, G, R_ = a.bm("Stone"), a.bm("Gold"), a.bm("Roof")
    top = 1422.0
    # deck annulus (flat top at 1422) with a moulded edge below
    lathe(S, [(80, 1414), (148.2, 1414), (148.2, top), (80, top)], GN, 0, 0, 0.0, apo=False, closed=True)
    lathe(S, [(80, 1414), (146.0, 1414), (146.0, 1411.4), (143.0, 1411.4), (143.0, 1409.4), (80, 1409.4)], GN, 0, 0, 0.0, apo=False, closed=True)
    # carved corbels: stepped solids that cover the 12 x 40 x 60 wedge (wedge: 40 tall at the shaft end, 0 at r 148)
    for g in gpart("Corbel", "CrownGallery"):
        al = alpha_of(g["c"])
        f = Fr(al, 0, 0)
        for r0, r1, hh in ((88, 100, 40), (100, 112, 33.5), (112, 124, 26.8), (124, 136, 20.2), (136, 148, 13.5)):
            fbox(S, f, -6.4, 6.4, 1414 - hh - 0.4, 1414, r0 - (0.4 if r0 == 88 else 0), r1)
        fbox(S, f, -7.6, 7.6, 1409.0, 1414, 130, 148.2)
        fbox(S, f, -5.0, 5.0, 1372.5, 1376.0, 86.6, 94)
        # scroll bead under each corbel
        fbox(S, f, -2.4, 2.4, 1406.0, 1414, 144.0, 148.0)
    # posts as clustered columns + bases
    for al in G_POSTS:
        lat_posts(a, "Stone", 0, 0, 1422.0, 1480.0, al, 144.0, 3.1, base=5.0, cap=6.0)
        S2 = S
        pos = Vector((sin(rad(al)), -cos(rad(al)), 0)) * 144.0
        for dr in (-1, 1):  # slender attached shafts
            q = Fr(al, 0, 0)
            q.o = Vector((pos.x, pos.y, 1422.0)) + q.n * dr * 4.4
            lathe(S2, [(0.9, 1423.0), (0.9, 1478.0)], 6, q.o.x, q.o.y, 0.0, apo=False)
    # pointed arch bays between posts
    for m in range(16):
        am = 22.5 * m
        f = Fr(am, 141.4, 1422.0)
        hw = 22.2
        spring = 14.0
        apex = 55.0
        hs = spring + 0.0
        t = 3.0
        inner = arch(hw, hs, 1.0, 4)
        # clamp apex height to ~55 by scaling the rise
        rise = arch_rise(hw)
        sc = (apex - hs) / rise
        inner = [(x, hs + (y - hs) * sc) for x, y in inner]
        outer = [(x * (1 + t / hw), hs + (y - hs) * sc + t) for x, y in inner]
        fprism(S, f, [(-hw, 10.0)] + inner[:1] + inner + inner[-1:] + [(hw, 10.0)] if False else inner, -1.2, 1.2) if False else None
        fring(S, f, outer + [(0, 0)] * 0, inner, -1.2, 1.2) if False else None
        # arch band: solid ring between inner and outer arc, plus spandrel fill to the cornice
        ring_o = [(x, y) for x, y in outer]
        loft(S, [[f.p(x, y, w) for x, y in (inner + list(reversed(ring_o)))] for w in (-1.2, 1.2)])
        fprism(S, f, [(-hw - t, apex + t + 0.5), (-hw - t, 57.9), (hw + t, 57.9), (hw + t, apex + t + 0.5)] + [(x, y) for x, y in reversed(outer)][1:-1] if False else [(-hw - t, 57.9), (hw + t, 57.9), (0, apex + t)], -1.2, 1.2)
        # dark tympanum inside each arch (recessed, not a hole)
        fprism(a.bm("DarkStone"), f, [(-hw + 0.3, 8.0)] + inner + [(hw - 0.3, 8.0)], -0.4, 0.5)
    # balustrade (chords) r 142.5..145.5, top 1429.4
    for k in range(16):
        am = 22.5 * k
        f = Fr(am, 144.0, 1422.0)
        fbox(S, f, -28.2, 28.2, 0, 3.7, -1.5, 1.5)
        fbox(S, f, -28.2, 28.2, 6.0, 7.5, -1.7, 1.7)
        for i in range(-4, 5):
            u = i * 6.0
            fbox(S, f, u - 0.8, u + 0.8, 3.7, 6.0, -0.8, 0.8)
    # roof: cornice at r 152.4 (y 1480..1488), sloped slate cap up to the drum
    lathe(S, [(80, 1478.0), (152.5, 1478.0), (152.5, 1488.0), (80, 1488.0)], GN, 0, 0, 0.0, apo=False, closed=True)
    lathe(R_, [(150.0, 1487.6), (150.0, 1489.0), (88.5, 1498.0), (88.5, 1487.6)], GN, 0, 0, 0.0, apo=False, closed=True)
    lathe(S, [(152.8, 1480.0), (153.6, 1481.6), (153.6, 1484.4), (152.8, 1486.0), (152.8, 1480.0)], GN, 0, 0, 0.0, apo=False, closed=True) if False else None
    course(a, "Stone", 1479.0, 148.0, 154.0, GN, 0.0, 0, 0, apo=False, h=1.4)
    # lift landing and glide lip: flagstone slabs, trimmed at the outer end so they clear the keep-clear boxes (check 3)
    for nmx in ("LiftLanding", "GlideLip"):
        g = gpart(nmx, "CrownGallery")[0]
        sx, sy, sz = g["s"]
        Rm, c = g["R"], g["c"]
        P = lambda x, y, z: c + Rm @ Vector((x, y, z))  # noqa: E731
        hx, hy, hz = sx / 2, sy / 2, sz / 2
        zl = P(0, 0, -hz).xy.length
        zh = P(0, 0, hz).xy.length
        sgn = 1 if zh > zl else -1  # the radially outer end
        def in_box(v):  # glide-lip keep-clear box (same numbers as check 3), with a 0.02 margin
            if nmx != "GlideLip":
                return False
            ax_ = Vector((0.38, -0.92, 0)).normalized()
            r_ = v - Vector((81.28, -196.12, 0))  # box moved 1 stud outward so the greybox lip clears it
            return abs(r_.dot(ax_)) < 30.0 + 0.02 and abs(r_.dot(Vector((-ax_.y, ax_.x, 0)))) < 20.0 + 0.02 and 1380 < v.z < 1440

        ends = {}  # per outer-end corner: smallest trim that leaves the box
        for x in (-hx, hx):
            for y in (-hy, hy):
                t = 0.0
                while in_box(P(x, y, sgn * (hz - t))) and t < 3.0:
                    t += 0.01
                ends[(x, y)] = t
        if nmx == "LiftLanding":
            trim = 0.15  # box edge is at Roblox z -100; the landing must end by -100.1
            ends = {k: 0.15 for k in ends}
        if nmx == "GlideLip":
            print(f"  note: GlideLip outer-end corner trims {sorted(round(t, 2) for t in ends.values())}")
        z0 = -sgn * hz
        sec0 = [P(-hx, -hy, z0), P(hx, -hy, z0), P(hx, hy, z0), P(-hx, hy, z0)]
        sec1 = [P(x, y, sgn * (hz - ends[(x, y)])) for x, y in ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy))]
        secs = [sec0, sec1]
        loft(S, secs)


def build_crown():
    a = A("LmTowerCrown")
    S, D, G, R_ = a.bm("Stone"), a.bm("DarkStone"), a.bm("Gold"), a.bm("Roof")
    # Girdle4 (r102, y1740..1765): vertical band, corbels below, balustrade ring on top
    lathe(S, [(80, 1740), (102.3, 1740), (102.3, 1765), (80, 1765)], 48, 0, 0, 0.0, apo=False, closed=True)
    lathe(S, [(80, 1740), (98.0, 1740), (98.0, 1736.0), (92.0, 1736.0), (92.0, 1732.0), (80, 1732.0)], 48, 0, 0, 0.0, apo=False, closed=True)
    lathe(G, [(100.8, 1752.0), (102.7, 1752.0), (102.7, 1753.6), (100.8, 1753.6)], 48, 0, 0, 0.0, apo=False, closed=True)
    balustrade(a, 0, 0, 94.0, 1765.0, [], arcs=[(0, 360)], wall=2.0, bal=5.0)
    # Belfry cylinder r72, y1765..1965: 32-gon, dark arched openings, colonettes, cornice
    BN = 32
    brot = poly_rot(0, BN)
    lathe(S, [(72.4, 1765), (72.4, 1965)], BN, rot=brot)
    course(a, "Stone", 1768.0, 70.0, 76.0, BN, brot, h=3.0)
    course(a, "Stone", 1962.0, 70.0, 77.0, BN, brot, h=3.2)
    course(a, "Stone", 1965.4, 60.0, 77.0, BN, brot, h=0.4)
    for k in range(8):
        al = 45 * k
        f = Fr(al, 72.3, 1790)
        fprism(D, f, [(-7.6, 0)] + arch(7.6, 120.0 - arch_rise(7.6), 1.0, 4) + [(7.6, 0)], -0.5, 0.4)
        fring(S, f, [(-10.2, -2.0)] + arch(10.2, 120.0 - arch_rise(7.6), 1.0, 4) + [(10.2, -2.0)], [(-7.6, 0)] + arch(7.6, 120.0 - arch_rise(7.6), 1.0, 4) + [(7.6, 0)], -0.5, 2.0) if False else None
        for u in (-9.2, 9.2):
            lat_posts(a, "Stone", 0, 0, 1790, 1946, al, 74.0, 1.2, base=3.0, cap=4.0)
            break
    # CrownSpire: 5 stacked octagonal stages, setbacks, ribs, crockets, lucarnes
    for i in range(5):
        r = 60 - 12 * i
        y0 = 1965 + 128 * i
        y1 = y0 + 128
        ap = r + 0.4
        lathe(S, [(ap, y0), (ap, y1)], 8, rot=poly_rot(0, 8))
        course(a, "Stone", y0 + 3.0, ap - 1.5, ap + 3.2, 8, poly_rot(0, 8), h=3.0)
        course(a, "Stone", y1 - 0.8, ap - 1.5, ap + 3.0, 8, poly_rot(0, 8), h=2.0)
        for k in range(8):  # corner buttress ribs + crockets
            al = 22.5 + 45 * k
            f = Fr(al, ap / cos(rad(22.5)) - 2.0, y0 + 6)
            fbox(S, f, -1.8, 1.8, 0, 110, 0, 3.2)
            pinnacle(a, f, 116.0, 0, 1.6, s=1.8, h1=5, h2=6)
        for k in range(8):  # slim lancet per face
            lancet(a, Fr(45 * k, ap - 0.1, y0 + 26), max(2.2, r * 0.13), 70, t=1.0, depth=1.0, mull=False, k=2)
        if i < 4:
            for k in range(4):  # gabled lucarnes (dormer) with gold finial
                f = Fr(90 * k + 45, ap + 0.2, y1 - 40)
                fbox(S, f, -4.5, 4.5, 0, 18, 0, 4.0)
                loft(R_, [[f.p(-5.5, 18, -0.4), f.p(5.5, 18, -0.4), f.p(5.5, 18, 4.4), f.p(-5.5, 18, 4.4)], [f.p(0, 26, -0.4), f.p(0, 26, 4.4)]]) if False else None
    # spire top: cup at 2605..2606.4 and gold finial + armillary (3 rings, none through the axis)
    lathe(G, [(8.0, 2603.0), (11.0, 2606.0), (11.0, 2606.8), (6.0, 2606.8), (6.0, 2606.0)], 12, 0, 0, 0.0, apo=False, closed=False)
    lathe(G, [(0.8, 2606.8), (1.6, 2608.0), (0.8, 2612.0), (0, 2616)], 6, 0, 0, 0.0, apo=False)
    for ax in range(3):
        rot = [Matrix.Rotation(rad(0), 3, "X"), Matrix.Rotation(rad(60), 3, "X") @ Matrix.Rotation(rad(40), 3, "Z"), Matrix.Rotation(rad(-60), 3, "Y") @ Matrix.Rotation(rad(15), 3, "Z")][ax]
        ring = []
        nn = 24
        ring_loops = []
        for q in (0.0, 0.6):
            ring_loops.append([Vector((0, 0, 2615)) + rot @ Vector((13.0 * cos(2 * PI * i / nn) * (1 + q * 0.0), 13.0 * sin(2 * PI * i / nn), (0.0))) + rot @ Vector((0, 0, 0)) for i in range(nn)])
        pts_in = lambda rr, hh: [Vector((0, 0, 2615)) + rot @ Vector((rr * cos(2 * PI * i / nn), rr * sin(2 * PI * i / nn), hh)) for i in range(nn)]  # noqa: E731
        loft(G, [pts_in(12.4, -0.6), pts_in(13.6, -0.6), pts_in(13.6, 0.6), pts_in(12.4, 0.6)], closed=True)


def build_pages():
    a = A("LmTowerPages")
    P_ = a.bm("Paper")
    for g in gpart("FloatingPage"):
        sx, sy, sz = g["s"]
        Rm, c = g["R"], g["c"]
        rows, cols = 8, 6
        for rows_i in (0,):
            ringsl = []
            for i in range(rows + 1):
                v = -sy / 2 + sy * i / rows
                ring = []
                for j in range(cols + 1):
                    w = -sz / 2 + sz * j / cols
                    ring.append((w, v))
                loopf = [Vector(c) + Rm @ Vector((2.0 * math.sin(w * 0.07 + v * 0.04) + 0.5 * (v / (sy / 2)) ** 2 * 6 + 0.9, v, w)) for w, v in ring]
                loopb = [Vector(c) + Rm @ Vector((2.0 * math.sin(w * 0.07 + v * 0.04) + 0.5 * (v / (sy / 2)) ** 2 * 6 - 0.9, v, w)) for w, v in reversed(ring)]
                ringsl.append(loopf + loopb)
            loft(P_, ringsl)


# ------------------------------------------------------------------ build everything
def stamp(msg):
    print(f"[{time.time() - T0:6.1f}s] {msg}", flush=True)


build_shaft()
build_midring()
for _nm in SAT:
    build_sat(_nm)
build_bridges()
build_flyers()
build_drum()
build_gallery()
build_crown()
build_pages()
stamp("geometry built")

objs = []
for _a in ASSETS.values():
    prep(_a)
    objs += _a.finish()
stamp(f"{len(objs)} meshes finished")
objs_by_name = {o.name: o for o in objs}


def tris_of(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


# ------------------------------------------------------------------ checks
def combined_bvh(os_):
    bm = bmesh.new()
    for o in os_:
        bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bvh = BVHTree.FromBMesh(bm)
    bm.free()
    return bvh


MINE = combined_bvh(objs)
COLL = [g for g in GP if g["col"] and g["path"] != "SkyLift" and g["n"] not in ("Beacon", "BeaconBeam", "CloudBelt1600")]
for g in GP:
    g["half"] = g["s"] / 2
    g["cyl"] = g["cls"] == "Part.Cylinder"
    g["wedge"] = g["cls"] == "WedgePart"


def local_of(g, p):
    return g["R"].transposed() @ (p - g["c"])


def inside(g, p, grow=0.0):
    q = local_of(g, p)
    h = g["half"]
    if g["cyl"]:
        return abs(q.x) <= h.x + grow and math.hypot(q.y, q.z) <= h.y + grow
    if g["wedge"]:
        if abs(q.x) > h.x + grow or abs(q.y) > h.y + grow or abs(q.z) > h.z + grow:
            return False
        return q.y <= -h.y + (q.z + h.z) / (2 * h.z) * 2 * h.y + grow
    return abs(q.x) <= h.x + grow and abs(q.y) <= h.y + grow and abs(q.z) <= h.z + grow


def part_mesh(g):
    bm = bmesh.new()
    h = g["half"]
    if g["cyl"]:
        vs = [[g["c"] + g["R"] @ Vector((sx * h.x, h.y * cos(2 * PI * i / 24), h.y * sin(2 * PI * i / 24))) for i in range(24)] for sx in (-1, 1)]
        loft(bm, vs)
    elif g["wedge"]:
        pts = [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1), (-1, 1, 1), (1, 1, 1)]
        v = [bm.verts.new(g["c"] + g["R"] @ Vector((a_ * h.x, b_ * h.y, c_ * h.z))) for a_, b_, c_ in pts]
        for idx in ((0, 1, 2, 3), (0, 3, 4), (1, 5, 2), (3, 2, 5, 4), (0, 4, 5, 1)):
            F(bm, [v[i] for i in idx])
    else:
        loft(bm, [[g["c"] + g["R"] @ Vector((x * h.x, y * h.y, z * h.z)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z in (-1, 1)])
    return bm


gb = bmesh.new()
tri_part = []
for gi, g in enumerate(COLL):
    pm = part_mesh(g)
    bmesh.ops.recalc_face_normals(pm, faces=pm.faces[:])
    bmesh.ops.triangulate(pm, faces=pm.faces[:])
    m = {v: gb.verts.new(v.co) for v in pm.verts}
    for f in pm.faces:
        gb.faces.new([m[v] for v in f.verts])
        tri_part.append(gi)
    pm.free()
GBVH = BVHTree.FromBMesh(gb)
gb.free()


def first_other(start, d, maxd, self_i):
    """(dist, part index) of the first greybox hit along the ray."""
    h = GBVH.ray_cast(start, d, maxd)
    if h[0] is None:
        return None, None
    return h[3], tri_part[h[2]]


fail_total = 0
fails_log = []
JIT = Vector((0.0137, 0.0071, 0.0113))  # ray starts are nudged off mesh edges/vertices


def check1():
    global fail_total
    print("CHECK 1 walkways: max |dz| (limit 0.2; slope parts 1.0) and intrusions (mesh within 10 above the top)")
    names = ("GalleryDeck", "LiftLanding", "GlideLip", "MidRing", "Balcony")
    walk = [g for g in COLL if g["n"] in names or (g["n"].endswith("Bridge") and g["s"].x > 10)]
    bad = 0
    for mode in ("literal", "strict"):
        print(f"  mode {mode} ({'skip points inside any other collidable footprint +4' if mode == 'literal' else 'skip only footprints of parts that reach the walkway zone (y range overlaps top..top+10)'})")
        for g in walk:
            R, c, h = g["R"], g["c"], g["half"]
            up = R @ Vector((0, 1, 0)) if not g["cyl"] else R @ Vector((1, 0, 0))
            if up.z < 0:
                up = -up
            top_c = c + up * (h.x if g["cyl"] else h.y)
            topz = top_c.z
            pts = []
            for i in range(5):
                for j in range(5):
                    a_, b_ = (i - 2) / 2, (j - 2) / 2
                    if g["cyl"]:
                        ra = h.y
                        lx, ly = a_ * ra, b_ * ra
                        if math.hypot(lx, ly) > ra - 1:
                            continue
                        p = top_c + R @ Vector((0, lx, ly))
                    else:
                        lx, lz = a_ * h.x, b_ * h.z
                        if abs(lx) > h.x - 1 or abs(lz) > h.z - 1:
                            continue
                        p = top_c + R @ Vector((lx, 0, lz))
                    pts.append(p)
            n = 0
            maxdz = 0.0
            intr = 0
            miss = 0
            for p in pts:
                skip = False
                for o in COLL:
                    if o is g:
                        continue
                    if mode == "strict":
                        lo = o["c"].z - max(o["s"]) / 2
                        hi = o["c"].z + max(o["s"]) / 2
                        zs = [(o["c"] + o["R"] @ Vector((sx * o["half"].x, sy * o["half"].y, sz * o["half"].z))).z for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
                        lo, hi = min(zs), max(zs)
                        if hi < topz + 0.01 or lo > topz + 10:
                            continue
                    q = Vector((p.x, p.y, o["c"].z))
                    if inside(o, q, 4.0) if not o["cyl"] and not o["wedge"] else (math.hypot(*(local_of(o, Vector((p.x, p.y, o["c"].z)))[1:3])) <= o["half"].y + 4.0 if o["cyl"] and abs((o["R"] @ Vector((1, 0, 0))).z) > 0.99 else inside(o, q, 4.0)):
                        skip = True
                        break
                if skip:
                    continue
                n += 1
                hit = MINE.ray_cast(Vector((p.x + JIT.x, p.y + JIT.y, topz + 10.0)), Vector((0, 0, -1)), 80.0)
                if hit[0] is None:
                    miss += 1
                    continue
                dz = hit[0].z - topz
                if dz > 0.2:
                    intr += 1
                maxdz = max(maxdz, abs(dz))
            lim = 1.0 if (g["wedge"] or up.z < 0.999) else 0.2
            ok = n > 0 and miss == 0 and intr == 0 and maxdz <= lim
            if mode == "literal" and not ok:
                bad += 1
                if n == 0:
                    bad -= 1  # fully skipped: reported below, no evidence either way
            tag = "PASS" if ok else ("n/a " if n == 0 else "FAIL")
            print(f"    {tag} {g['n']:12s} at ({c.x:7.1f},{c.y:7.1f},{topz:7.1f}) points={n:2d} max|dz|={maxdz:.3f} intrusions={intr} no-hit={miss}")
            if mode == "strict" and not ok and n:
                fails_log.append(f"check1-strict {g['n']} dz={maxdz:.2f} intr={intr} miss={miss}")
    print("CHECK 1", "PASS" if bad == 0 else f"FAIL ({bad} parts)")
    fail_total += bad


def faces_of(g):
    R, c, h = g["R"], g["c"], g["half"]
    out = []
    if g["cyl"]:
        ax = R @ Vector((1, 0, 0))
        u, v = R @ Vector((0, 1, 0)), R @ Vector((0, 0, 1))
        for k in range(8):
            t = 2 * PI * k / 8
            nrm = u * cos(t) + v * sin(t)
            for fz in (-0.375, 0.0, 0.375):
                out.append((c + ax * (fz * 2 * h.x) + nrm * h.y, nrm))
        top = ax if ax.z >= 0 else -ax
        out.append((c + top * h.x, top))
    elif g["wedge"]:
        nrm = (R @ Vector((0, h.z, -h.y))).normalized()
        out.append((c, nrm))
        out.append((c + R @ Vector((0, 0, h.z)), R @ Vector((0, 0, 1))))
        for sx in (-1, 1):
            out.append((c + R @ Vector((sx * h.x, -h.y / 3, h.z / 3)), R @ Vector((sx, 0, 0))))
    else:
        for ax, sgn in ((0, 1), (0, -1), (2, 1), (2, -1), (1, 1)):
            e = [0, 0, 0]
            e[ax] = sgn
            nl = Vector(e)
            out.append((c + R @ Vector((nl.x * h.x, nl.y * h.y, nl.z * h.z)), R @ nl))
    return out


def check2():
    global fail_total
    print("CHECK 2 cover: rays inward along face normals (precise 0..6 out: hit 6..12.5; massing 0..24 out: hit 6..30.5)")
    precise = lambda g: g["n"] in ("GalleryPost", "GalleryRail") or (g["n"].endswith("Bridge") and g["s"].x < 5)  # noqa: E731
    per = {}
    first = []
    total = skipped = 0
    for gi, g in enumerate(COLL):
        pr = precise(g)
        d0 = 12.0 if pr else 30.0
        hi = 12.5 if pr else 30.5
        for p, nrm in faces_of(g):
            start = p + nrm * d0 + JIT
            if any(inside(o, start) for o in COLL if o is not g) or any(inside(o, p, -0.05) for o in COLL if o is not g):
                skipped += 1  # ray starts inside another part, or the face itself lies inside another part
                continue
            dirv = -nrm
            hit = MINE.ray_cast(start, dirv, d0 + 10)
            md = hit[3] if hit[0] is not None else None
            gd, gj = first_other(start, dirv, d0 + 10, gi)
            if gj is not None and gj != gi and gd < d0 - 0.02:
                skipped += 1  # another greybox part is hit before this face: the face is hidden
                continue
            total += 1
            if md is None or not (6.0 <= md <= hi):
                per.setdefault(g["n"], 0)
                per[g["n"]] += 1
                if len(first) < 40:
                    first.append(f"    {g['n']} ({p.x:.1f},{p.y:.1f},{p.z:.1f}) n=({nrm.x:.2f},{nrm.y:.2f},{nrm.z:.2f}) hit={'none' if md is None else round(md, 2)} want 6..{hi}")
    print(f"  rays checked {total}, skipped (hidden) {skipped}")
    for n_, k in sorted(per.items()):
        print(f"  FAIL {n_}: {k} rays")
    for s in first:
        print(s)
    nbad = sum(per.values())
    print("CHECK 2", "PASS" if nbad == 0 else f"FAIL ({nbad} rays over {len(per)} part names)")
    fail_total += 1 if nbad else 0


def box_mesh(c, ax_, wd, ln, y0, y1):
    """Oriented keep-clear box: ln along unit horizontal ax_, wd across it, y range."""
    px = Vector((-ax_.y, ax_.x, 0))
    bm = bmesh.new()
    ring = lambda z: [bm.verts.new(c + ax_ * sa * ln / 2 + px * sb * wd / 2 + Vector((0, 0, z - c.z))) for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))]  # noqa: E731
    r0, r1 = ring(y0), ring(y1)
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    bm.faces.new(r0[::-1])
    bm.faces.new(r1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    return bm, c, ax_, wd, ln, y0, y1


def check3():
    global fail_total
    print("CHECK 3 keep-clear boxes (Roblox box -> Blender; BVH overlap + vertex test)")
    allv = [v.co.copy() for o in objs for v in o.data.vertices]
    boxes = []
    rb = lambda x, y, z: rbp(x, y, z)  # noqa: E731
    boxes.append(("SkyLift column", box_mesh(Vector((0, -(-86 + 260), 750)), Vector((1, 0, 0)), 26, 26, 40, 1460)))
    bm_, *_r = boxes[0][1]
    boxes[0] = ("SkyLift column", box_mesh(Vector((0, -(-86 + 260), 750.0)), Vector((1, 0, 0)), 28, 26, 40, 1460))
    boxes.append(("Lobby portal front", box_mesh(Vector((0, -(-151.5 + 260), 94.5)), Vector((1, 0, 0)), 37, 76, 36, 153)))
    ax_ = Vector((0.38, -0.92, 0)).normalized()
    boxes.append(("Glide-lip air", box_mesh(Vector((81.28, -196.12, 1410.0)), ax_, 40, 60, 1380, 1440)))
    for name, (bm, c, ax, wd, ln, y0, y1) in boxes:
        t = BVHTree.FromBMesh(bm)
        ov = MINE.overlap(t)
        px = Vector((-ax.y, ax.x, 0))
        nin = 0
        pen = 0.0
        for v in allv:
            r = v - Vector((c.x, c.y, 0))
            a_, b_ = r.dot(ax), r.dot(px)
            if abs(a_) < ln / 2 - 1e-6 and abs(b_) < wd / 2 - 1e-6 and y0 + 1e-6 < v.z < y1 - 1e-6:
                nin += 1
                pen = max(pen, ln / 2 - abs(a_))
        ok = not ov and nin == 0
        print(f"  {'PASS' if ok else 'FAIL'} {name}: overlapping triangle pairs={len(ov)} vertices inside={nin} max penetration along axis={pen:.3f}")
        if not ok:
            fail_total += 1
        bm.free()
    cx0, cy0 = 0.0, 0.0
    cnt = sum(1 for v in allv if -101 <= v.x <= 101 and -134 <= v.y <= 97 and -43 <= v.z <= 215 and math.hypot(v.x, v.y) > 90.0)
    cnt_max = max((math.hypot(v.x, v.y) for v in allv if -101 <= v.x <= 101 and -134 <= v.y <= 97 and -43 <= v.z <= 215), default=0)
    print(f"  {'PASS' if cnt == 0 else 'FAIL'} Lobby ring: vertices beyond r 90 inside the lobby box = {cnt} (max r there {cnt_max:.3f})")
    if cnt:
        fail_total += 1
    print("CHECK 3", "PASS" if fail_total == 0 else "see FAIL lines")


def check4():
    global fail_total
    print("CHECK 4 triangles / bbox (limits 20000 tris, 2048 studs per axis; kit 110000)")
    tot = 0
    bad = 0
    for o in sorted(objs, key=lambda o: o.name):
        vs = [v.co for v in o.data.vertices]
        sz = [max(v[i] for v in vs) - min(v[i] for v in vs) for i in range(3)]
        t = tris_of(o)
        tot += t
        flag = ""
        if t > HARD_TRIS:
            flag += "  FAIL: tris > 20000"
            bad += 1
        if max(sz) > 2048:
            flag += "  FAIL: bbox > 2048"
            bad += 1
        print(f"  {o.name:28s} tris={t:6d} bbox=({sz[0]:.1f}, {sz[1]:.1f}, {sz[2]:.1f}){flag}")
    print(f"  KIT TOTAL tris={tot}")
    if tot > 110000:
        print("  FAIL: kit total > 110000")
        bad += 1
    print("CHECK 4", "PASS" if bad == 0 else f"FAIL ({bad})")
    fail_total += bad


def check_extra():
    nm = [o for o in objs if "Neon" in o.name or "Rune" in o.name]
    print("EXTRA material suffixes used:", sorted({o.name.split("_")[-1] for o in objs}), "(no Neon/Rune)" if not nm else "FAIL: Neon/Rune present")


check1()
stamp("check1")
check2()
stamp("check2")
check3()
check4()
check_extra()

# ------------------------------------------------------------------ export + assembly table
export_glb(objs, "lm_tower.glb")
print("MESHES (name, tris, GLB bbox centre)")
cent = {}
for o in sorted(objs, key=lambda o: o.name):
    vs = [o.matrix_world @ v.co for v in o.data.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    m = (mn + mx) / 2
    g_ = (round(m.x, 3), round(m.z, 3), round(-m.y, 3))
    cent[o.name] = g_
    print(f"  {o.name}: tris={tris_of(o)} centre=({g_[0]}, {g_[1]}, {g_[2]}) z=[{mn.z:.2f},{mx.z:.2f}]")
ref = "LmTowerShaft1_Stone" if "LmTowerShaft1_Stone" in cent else sorted(cent)[0]
g_ = cent[ref]
orig = ", ".join(f"{n} = {{ 0, 0 }}" for n in sorted({o.name.rsplit('_', 1)[0] for o in objs}))
print(f'LmTowerKit = {{ ref = "{ref}", centre = Vector3.new({g_[0]}, {g_[1]}, {g_[2]}), origins = {{ {orig} }} }}')

# ------------------------------------------------------------------ renders
bpy.ops.mesh.primitive_plane_add(size=6000, location=(0, 0, 40))
_gm = bpy.data.materials.new("GroundGrey")
_gm.diffuse_color = (0.42, 0.42, 0.42, 1)
bpy.context.object.data.materials.append(_gm)
ground = bpy.context.object


def cam_args(cam, tgt):
    c = rbp(*cam)
    t = rbp(*tgt)
    d = c - t
    return dict(target=tuple(t), distance=d.length, elev_deg=math.degrees(math.asin(d.z / d.length)), azim_deg=math.degrees(math.atan2(d.x, -d.y)))


VIEWS = [("tower_spawn", (60, 45, 120), (0, 1100, -260), 18), ("tower_far", (300, 150, 1500), (0, 1000, -260), 30), ("tower_aerial", (900, 1700, 600), (0, 1000, -260), 30), ("tower_deck", (60, 1428, -120), (0, 1700, -260), 20)]
for nm_, cam_, tgt_, lens_ in VIEWS:
    render(f"lm_{nm_}.png", lens=lens_, size=(1280, 720), **cam_args(cam_, tgt_))
# overlay: collidable greybox as red wireframe
gm = bmesh.new()
for g in COLL:
    pm = part_mesh(g)
    m = {v: gm.verts.new(v.co) for v in pm.verts}
    for f in pm.faces:
        gm.faces.new([m[v] for v in f.verts])
    pm.free()
me = bpy.data.meshes.new("GreyboxWire")
gm.to_mesh(me)
gm.free()
wo = bpy.data.objects.new("GreyboxWire", me)
bpy.context.scene.collection.objects.link(wo)
mod = wo.modifiers.new("wf", "WIREFRAME")
mod.thickness = 1.5
red = bpy.data.materials.new("RedWire")
red.diffuse_color = (1, 0.05, 0.05, 1)
me.materials.append(red)
render("lm_tower_overlay.png", lens=30, size=(1280, 720), **cam_args((900, 1700, 600), (0, 1000, -260)))
stamp("renders done")
if fail_total:
    print(f"FAIL: {fail_total} check failures")
sys.exit(1 if fail_total else 0)

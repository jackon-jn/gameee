"""LANDMARK kit for Gameeee (wave 2D): White Royal Castle, Great Waterfall, Golden World Tree, Cinderhold Manor,
Noctis spires and stained-glass ruins. One GLB per landmark (one Model in Studio, parts named <Piece>_<Material>).
Run: "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --python tools/blender_landmark_kit.py -- castle
Landmarks: castle, waterfall, tree, cinder, noctis. Output: art/export/lm_<name>.glb, renders art/renders/wave2c_<name>_*.png.
1 unit = 1 stud, Z up, origin = centre of the footprint at ground level (pieces sink 2 studs)."""
import sys, math, random, os, json
sys.path.insert(0, r"C:\dev\gameee\art\lib")
sys.path.insert(0, r"C:\dev\gameee\tools")
from common import *
import bmesh
from blender_foliage_kit import tube, curve, limb, fork, canopy, _dir, stage, eye  # the foliage kit's tree skeleton

V = Vector
TAU = math.pi * 2
PALETTE.update({
    "Ivory": (236, 228, 208), "RoofSky": (92, 128, 176), "Gold": (222, 176, 76), "Win": (255, 214, 130),
    "Bark": (88, 70, 58), "GoldLeaf": (206, 150, 52), "Glow": (255, 220, 120),
    "Obsidian": (36, 26, 40), "Crimson": (190, 30, 60), "DarkStone": (70, 60, 64), "Lava": (255, 110, 30),
    "Water": (180, 220, 235), "Foam": (240, 246, 250), "MossyRock": (112, 112, 98), "Stone": (150, 142, 128),
})
LM = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "castle"


# ---------------------------------------------------------------- helpers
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


def ring_at(a, suf, c, r, z, h, segs=24):
    a.cyl(suf, (c[0], c[1], z), r, r, h, segs)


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


# ---------------------------------------------------------------- world tree
def worldtree():
    """Golden World Tree: the GnarledOak skeleton (blender_foliage_kit) at landmark scale. Lobed twisted trunk, four
    tall root arches a player walks under (r 60-100 from the axis, 25+ studs clear) between three low buttress roots,
    limbs forking three levels, small golden clumps on the twig tips, a few hanging lantern orbs. Each root is its own
    mesh so its collision keeps the arch open."""
    out = []
    rng = random.Random(9)
    R, FORK, n = 30.0, 120.0, 10
    a = Asset("Trunk", (0, 0, 0))
    pts = curve(V((0, 0, -3)), V((6, -4, FORK)), n, V((5, 3, 0)), 3.0, 9)
    rad = [R * (1.25 - 0.7 * (i / n) ** 0.7) for i in range(n + 1)]
    tube(a.bm("Bark"), pts, rad, segs=28, lobes=7, lobe_amp=0.55, lobe_len=3, relief=0.12, seed=9, twist=0.2)
    dirs = [(pts[min(i + 1, n)] - pts[max(i - 1, 0)]).normalized() for i in range(n + 1)]
    out += a.finish(shade_flat=False)

    a0 = rng.uniform(0, TAU)
    for k in range(7):
        ang = a0 + TAU * k / 7 + rng.uniform(-0.12, 0.12)
        o, s = V((math.cos(ang), math.sin(ang), 0)), V((-math.sin(ang), math.cos(ang), 0))
        w = rng.uniform(-0.25, 0.25) * R
        if k % 2 == 0:  # tall arch: leaves the trunk high, stays high to 3R, dives in past 4R
            hi = rng.uniform(70, 80)
            rz = ((0.3, hi + 25), (1.0, hi + 12), (1.9, hi), (2.9, hi * 0.82), (3.6, hi * 0.45), (4.05, 6), (4.4, -6))
            rr = (0.6, 0.46, 0.36, 0.3, 0.27, 0.25, 0.16)
        else:  # low buttress root, the oak's shape
            rz = ((0.3, 48), (1.0, 32), (1.7, 15), (2.5, 3), (3.1, -5))
            rr = (0.62, 0.46, 0.32, 0.19, 0.08)
        path = [o * R * r + s * w * math.sin(i * 0.9) + V((0, 0, z)) for i, (r, z) in enumerate(rz)]
        a = Asset(f"Root{k + 1}", (0, 0, 0))
        tube(a.bm("Bark"), path, [R * x for x in rr], segs=16, relief=0.16, seed=k + 3, twist=0.1)
        out += a.finish(shade_flat=False)

    a = Asset("Limbs", (0, 0, 0))
    bl = a.bm("Bark")
    tips = []
    spec = [(2, 3, 0.55, 0.65, 0.07, 4, 8), (2, 3, 0.5, 0.7, 0.1, 3, 6), (2, 2, 0.5, 0.7, 0.12, 3, 5)]
    az0 = rng.uniform(0, TAU)
    for k in range(7):
        i = n - (k % 3)  # limbs leave the top three trunk rings
        lp, ld, lr = limb(bl, pts[i], _dir(az0 + TAU * k / 7 + rng.uniform(-0.25, 0.25), rng.uniform(0.18, 0.4)),
                          125 * rng.uniform(0.85, 1.1), rad[i] * 0.62, 6, 12, rng, lift=0.07, wob=0.22, taper=0.4,
                          seed=9 + k, twist=0.3)
        tips.append((lp[-1], ld[-1], -1))
        fork(bl, lp, ld, lr, spec, rng, tips, 9 + 31 * k)
    lp, ld, lr = limb(bl, pts[-1], V((0.1, 0, 1)), 30, rad[-1] * 0.6, 5, 10, rng, wob=0.2, seed=99)
    fork(bl, lp, ld, lr, spec, rng, tips, 77)
    out += a.finish(shade_flat=False)

    for half, name in ((0, "CrownA"), (1, "CrownB")):  # clumps split over two meshes to stay under the tri cap
        a = Asset(name, (0, 0, 0))
        canopy(a.bm("GoldLeaf"), tips[half::2], rng, 21, (1, 2), squash=(0.6, 0.8), seed=40 + half, per=2)
        out += a.finish(shade_flat=False)

    a = Asset("Lanterns", (0, 0, 0))
    for i, (p, d, lvl) in enumerate(tips[::9]):
        a.ico("Glow", p - V((0, 0, rng.uniform(22, 40))), 2.2, 1)
    out += a.finish(shade_flat=False)
    mn = [min(v.co[i] for o in out for v in o.data.vertices) for i in range(3)]
    mx = [max(v.co[i] for o in out for v in o.data.vertices) for i in range(3)]
    print("TREE BOUNDS", [round(x) for x in mn], [round(x) for x in mx], "tips", len(tips))
    return out


# ---------------------------------------------------------------- cinderhold
def cinder():
    out = []
    a = Asset("Plinth", (0, 0, 0))
    rng = random.Random(5)
    for k in range(70):  # hex basalt columns forming the manor plinth
        ang = TAU * k / 70 + rng.uniform(-0.03, 0.03)
        if abs(ang - math.pi / 2) < 0.24:
            continue  # entrance gap facing +Y, in line with the curtain-wall gate and the bridge
        r = 126 + rng.uniform(-6, 6)
        h = rng.uniform(10, 24)
        a.cyl("Basalt", (math.cos(ang) * r, math.sin(ang) * r, -34), 7.5, 6.8, h + 34, 6, rz=ang)
    a.cyl("Basalt", (0, 0, -6), 124, 130, 6.6, 36)
    out += a.finish(shade_flat=True)
    a = Asset("Manor", (0, 0, 0))
    # great hall + wings, steep black roofs, crimson windows, ember vents
    a.box("DarkStone", (0, 0, 3), (96, 54, 6), bevel=0)
    a.box("DarkStone", (0, 0, 30), (84, 42, 52), bevel=0)
    gable(a, "Obsidian", (0, 0, 56), 92, 50, 34, 0)
    a.box("DarkStone", (-62, 6, 22), (34, 30, 34), bevel=0)
    gable(a, "Obsidian", (-62, 6, 38), 38, 34, 24, 0)
    a.box("DarkStone", (62, 6, 22), (34, 30, 34), bevel=0)
    gable(a, "Obsidian", (62, 6, 38), 38, 34, 24, 0)
    for sx, sy, r, h, rise in ((-52, -32, 10, 82, 40), (52, -32, 10, 82, 40), (-80, 30, 8, 62, 32), (80, 30, 8, 62, 32), (0, -34, 13, 104, 60)):
        a.cyl("DarkStone", (sx, sy, -2), r * 1.15, r * 0.95, h, 8)
        a.cyl("DarkStone", (sx, sy, h - 6), r * 0.95, r * 1.35, 6, 8)
        a.cyl("Obsidian", (sx, sy, h), r * 1.45, 0.3, rise, 8)
        for k in range(6):  # spikes around the roof foot
            ang = TAU * k / 6
            a.cyl("Obsidian", (sx + math.cos(ang) * r * 1.2, sy + math.sin(ang) * r * 1.2, h + 1), 1.4, 0.2, 9, 5)
        for zi in (h * 0.3, h * 0.62):
            for j in range(3):
                ang = TAU * j / 3 + sx
                a.box("Crimson", (sx + math.cos(ang) * (r * 1.0 + 0.3), sy + math.sin(ang) * (r * 1.0 + 0.3), zi), (1.2, 2.2, 6.5), bevel=0, rz=ang)
    for wx in range(-36, 40, 12):  # crimson windows on the great hall front
        a.box("Crimson", (wx, 21.3, 26), (3.4, 0.5, 15), bevel=0)
        a.box("Crimson", (wx, 21.3, 35), (3.4, 0.5, 3.4), bevel=0, ry=0.0)
        a.box("Obsidian", (wx, 21.5, 36.5), (4.4, 0.7, 1.0), bevel=0)
    a.box("Lava", (0, 22, 8), (10, 0.6, 14), bevel=0)  # glowing doorway
    a.box("Obsidian", (0, 22.4, 16), (14, 1.4, 2.4), bevel=0)
    for i, cx in enumerate((-30, 30, 14)):  # chimneys with ember glow
        a.box("DarkStone", (cx, 6, 70 + i * 2), (5, 5, 12), bevel=0)
        a.box("Lava", (cx, 6, 77 + i * 2), (3.4, 3.4, 0.8), bevel=0)
    # curtain wall, jagged
    for k in range(16):
        ang = TAU * (k - 0.5) / 16
        ang2 = TAU * (k + 0.5) / 16
        if k == 4:
            continue  # gate gap centred on +Y, in front of the glowing door
        p0 = V((math.cos(ang) * 118, math.sin(ang) * 118, 0))
        p1 = V((math.cos(ang2) * 118, math.sin(ang2) * 118, 0))
        d = p1 - p0
        c = (p0 + p1) / 2
        a.box("DarkStone", (c.x, c.y, 13), (d.length + 1, 6, 26), bevel=0, rz=math.atan2(d.y, d.x))
        for j in range(3):
            q = p0 + d * ((j + 0.5) / 3)
            a.cyl("Obsidian", (q.x, q.y, 26), 1.8, 0.2, 14, 5)
    out += a.finish(shade_flat=True)
    # obsidian bridge: 240 long along +Y, deck 16 wide, arched; glow strips on the edges
    a = Asset("Bridge", (0, 0, 0))
    L, n = 240.0, 24
    for i in range(n):
        y0, y1 = -L / 2 + L * i / n, -L / 2 + L * (i + 1) / n
        z0 = 14 * math.sin(math.pi * i / n)
        z1 = 14 * math.sin(math.pi * (i + 1) / n)
        zc, ln = (z0 + z1) / 2, math.hypot(y1 - y0, z1 - z0) + 0.4
        pitch = math.atan2(z1 - z0, y1 - y0)
        a.box("Obsidian", (0, (y0 + y1) / 2, zc - 2), (16, ln, 4), bevel=0, rx=-pitch)
        for sx in (-1, 1):
            a.box("Lava", (sx * 7.6, (y0 + y1) / 2, zc + 0.35), (0.7, ln, 0.5), bevel=0, rx=-pitch)
            a.box("Obsidian", (sx * 8.2, (y0 + y1) / 2, zc + 2.4), (1.4, ln, 4.4), bevel=0, rx=-pitch)
            if i % 3 == 0:
                a.cyl("Obsidian", (sx * 8.2, (y0 + y1) / 2, zc + 4), 1.5, 0.15, 8, 5)
    for k in range(5):  # undersides: thick tapering ribs
        y = -L / 2 + L * (k + 0.5) / 5
        z = 14 * math.sin(math.pi * (k + 0.5) / 5)
        a.cyl("Obsidian", (0, y, z - 24), 7.2, 7.2, 22, 6)
    for sy in (-1, 1):
        a.cyl("Obsidian", (0, sy * (L / 2 - 6), -20), 12, 9, 16, 6)  # pier top 4 below the deck end, clear of the walkway
        a.box("Obsidian", (0, sy * (L / 2 - 2), -6), (20, 4, 12), bevel=0)  # abutment under the deck end, top flush
    out += a.finish(shade_flat=True)
    # canyon wall: basalt column cliff, 96 long, 70 high, glowing seams
    a = Asset("Canyon", (0, 0, 0))
    r2 = random.Random(11)
    for i in range(34):
        x = -48 + i * 96 / 33 + r2.uniform(-1.5, 1.5)
        for j in range(3):
            y = j * 11 + r2.uniform(-2, 2)
            h = (60 - j * 16) * r2.uniform(0.7, 1.15)
            a.cyl("Basalt", (x, y, -6), 6.2, 5.4, h + 6, 6, rz=r2.uniform(0, 1), rx=r2.uniform(-0.06, 0.06), ry=r2.uniform(-0.06, 0.06))
    for i in range(7):
        a.box("Lava", (-40 + i * 13.5, -5.2, 14 + (i % 3) * 8), (0.7, 0.5, 18 + (i % 2) * 8), bevel=0)
    out += a.finish(shade_flat=True)
    return out


# ---------------------------------------------------------------- noctis
def noctis():
    out = []
    a = Asset("Spires", (0, 0, 0))
    rng = random.Random(21)  # spire bases reach 12 below the origin so they sit on rough ground (WorldLandmarks bury)
    ico_spire(a, "Obsidian", (0, 0, -12), 20, 220, segs=7, twist=1.4, rings=18, notch=0.35, seed=1)
    ico_spire(a, "Obsidian", (34, 12, -12), 12, 120, segs=6, twist=-1.0, rings=12, notch=0.3, seed=2)
    ico_spire(a, "Obsidian", (-30, 18, -12), 14, 150, segs=6, twist=0.8, rings=14, notch=0.3, seed=3)
    ico_spire(a, "Obsidian", (6, -34, -12), 9, 84, segs=6, twist=1.1, rings=10, notch=0.25, seed=4)
    for i in range(8):
        a.ico("Obsidian", (rng.uniform(-44, 44), rng.uniform(-40, 40), -2), rng.uniform(4, 8), 1, (1.2, 1, 1.1), 0.35, i)  # half buried
    for z in (60, 110, 160):  # crimson fissure strips up the tall spire
        ico_spire(a, "Crimson", (0.0, 0.0, z), 6.5 * (1 - z / 240) ** 1.2 + 1.0, 8, segs=6, twist=0.0, rings=2, seed=z)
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


BUILDERS = {"glass": glass, "castle": castle, "waterfall": waterfall, "tree": worldtree, "cinder": cinder, "noctis": noctis}
EYE_AZ = {"castle": 200, "cinder": 170}  # eye-level render azimuth (gate/door side); default 35
VIEWS = {  # extra renders after the eye-level one: (target, distance, elevation, azimuth, tag)
    "castle": [((0, 0, 70), 600, 28, 205, "wide")],
    "waterfall": [((0, -20, 50), 330, 25, 40, "wide")],
    "tree": [((0, 0, 150), 950, 22, 25, "wide"), ((0, 0, 30), 260, 2, 60, "roots")],
    "cinder": [((0, 0, 40), 560, 28, 160, "wide")],
    "glass": [((0, 0, 30), 230, 20, 150, "wide")],
    "noctis": [((0, 0, 60), 380, 24, 60, "wide")],
}
SEPARATE = ("Bridge", "Canyon")  # Cinderhold pieces WorldLandmarks places apart from the manor: hidden in renders

if __name__ == "__main__":
    reset()
    objs = BUILDERS[LM]()
    fails = check(objs)
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}
    print("TRIS", tris, "TOTAL", sum(tris.values()))
    for o in objs:
        o.select_set(False)
    export_glb(objs, f"lm_{LM}.glb")
    stage()
    for o in objs:
        o.hide_render = o.name.split("_")[0] in SEPARATE
    eye(f"wave2c_{LM}_eye.png", [o for o in objs if not o.hide_render], az=EYE_AZ.get(LM, 35))
    for tgt, dist, el, az, tag in VIEWS[LM]:
        render(f"wave2c_{LM}_{tag}.png", target=tgt, distance=dist, elev_deg=el, azim_deg=az, lens=35, size=(1400, 900))
    sys.exit(1 if fails else 0)

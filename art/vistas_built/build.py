"""VISTAS_BUILT kit: four far-vista landmarks (Solarian citadel, cyber spire, Noctis castle, harbour lighthouse). Run:
blender -b --python art/vistas_built/build.py  ->  art/export/vistas_built.glb + art/renders/vistas_built_*.png
Seen only from 2000-3300 studs through haze: bold silhouettes, layered tiers, bright Neon accents."""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

rnd = random.Random(5)
I4 = Matrix.Identity(4)
SP = 1500  # spacing between assets in the file (studs)


def D(x): return math.radians(x)


def ring_pos(n, r, off=0.0):
    """n (x, y, angle) positions on a circle of radius r."""
    return [(r * math.cos(off + 2 * math.pi * k / n), r * math.sin(off + 2 * math.pi * k / n), off + 2 * math.pi * k / n) for k in range(n)]


def lathe(a, sfx, prof, segs=16, c=(0, 0, 0), post=None):
    """Revolve (r, z) points about Z, profile goes up on the outside (outward normals). r=0 makes an apex."""
    bm = a.bm(sfx)
    rings = []
    for r, z in prof:
        if r < 1e-4:
            rings.append(bm.verts.new((0, 0, z)))
            continue
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / segs), r * math.sin(2 * math.pi * k / segs), z)) for k in range(segs)])
    if post:
        post(rings)
    for i, j in zip(rings, rings[1:]):
        for k in range(segs):
            k2 = (k + 1) % segs
            if isinstance(i, list) and isinstance(j, list):
                bm.faces.new((i[k], i[k2], j[k2], j[k]))
            elif isinstance(j, list):
                bm.faces.new((i, j[k2], j[k]))
            elif isinstance(i, list):
                bm.faces.new((i[k], i[k2], j))
    a._transform_new(bm, c, I4)


def annulus(a, sfx, c, ro, ri, t, segs=32, axis="z", rz=0.0):
    """Flat ring, thickness t. axis 'z' lies flat, axis 'y' stands upright in the XZ plane (axis along Y)."""
    bm = a.bm(sfx)
    h = t / 2
    ot = [bm.verts.new((ro * math.cos(2 * math.pi * k / segs), ro * math.sin(2 * math.pi * k / segs), h)) for k in range(segs)]
    ob = [bm.verts.new((v.co.x, v.co.y, -h)) for v in ot]
    it = [bm.verts.new((ri * math.cos(2 * math.pi * k / segs), ri * math.sin(2 * math.pi * k / segs), h)) for k in range(segs)]
    ib = [bm.verts.new((v.co.x, v.co.y, -h)) for v in it]
    for k in range(segs):
        k2 = (k + 1) % segs
        bm.faces.new((ot[k], ot[k2], it[k2], it[k]))
        bm.faces.new((ob[k2], ob[k], ib[k], ib[k2]))
        bm.faces.new((ob[k], ob[k2], ot[k2], ot[k]))
        bm.faces.new((ib[k2], ib[k], it[k], it[k2]))
    rot = Matrix.Rotation(D(90), 4, 'X') if axis == "y" else Matrix.Rotation(rz, 4, 'Z')
    a._transform_new(bm, c, rot)


def prism(a, sfx, pts, origin, U, V, N, depth):
    """Extrude the polygon pts (u, v) along N by depth; u along U, v along V, from origin."""
    bm = a.bm(sfx)
    o, U, V, N = Vector(origin), Vector(U), Vector(V), Vector(N)
    f = [bm.verts.new(o + U * u + V * v) for u, v in pts]
    b = [bm.verts.new(o + U * u + V * v + N * depth) for u, v in pts]
    faces = [bm.faces.new(f), bm.faces.new(b[::-1])]
    for k in range(len(pts)):
        k2 = (k + 1) % len(pts)
        faces.append(bm.faces.new((f[k], f[k2], b[k2], b[k])))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    a._transform_new(bm, (0, 0, 0), I4)


def pyramid(a, sfx, c, w, h, rz=0.0):
    """Square pyramid, base width w at c, apex h above."""
    a.cyl(sfx, c, w / math.sqrt(2), 0.01, h, segs=4, rz=D(45) + rz)


def teeth(a, sfx, z, r, n, size, rz_off=0.0):
    """Battlement boxes on a circle (tangential, radial, height), base at z."""
    for x, y, ang in ring_pos(n, r, rz_off):
        a.box(sfx, (x, y, z + size[2] / 2), size, bevel=0, rz=ang + D(90))


# ------------------------------------------------------------------ 1. Solarian citadel
def citadel(a):
    terr = [(256, 0, 78), (200, 78, 126), (136, 126, 174)]
    for i, (r, z0, z1) in enumerate(terr):
        a.cyl("WhiteStone", (0, 0, z0 - (0.2 if i else 0)), r, r - 3, z1 - z0 + (0.2 if i else 0), segs=48)
        a.cyl("Gold", (0, 0, z0 + (z1 - z0) * 0.35), r + 1.2, r - 1, 5, segs=48)           # mid trim band
        a.cyl("Gold", (0, 0, z1 - 9), r + 0.5, r - 3, 4, segs=48)                           # rim band
        teeth(a, "WhiteStone", z1 - 0.2, r - 4.5, int(2 * math.pi * r / 20), (11, 6, 10))
        # snow patch on the terrace top, scalloped by a second thinner ring
        annulus(a, "Snow", (0, 0, z1 + 0.1), r - 9, (terr[i + 1][0] + 3) if i < 2 else r * 0.55, 0.6, segs=48)
        annulus(a, "Snow", (0, 0, z1 + 0.1), r * 0.85, r * 0.8, 0.9, segs=24)
    # 8 ring towers + curtain walls
    for x, y, ang in ring_pos(8, 224, D(22.5)):
        a.cyl("WhiteStone", (x, y, 75), 21, 20, 243, segs=20)
        for z in (130, 205):
            a.cyl("WhiteStone", (x, y, z), 23, 23, 5, segs=20)
        a.cyl("Gold", (x, y, 100), 22.5, 22.5, 5, segs=20)
        a.cyl("Gold", (x, y, 312), 24.5, 22, 10, segs=20)                                    # corbel under the cage
        a.box("Glow", (x + 20 * math.cos(ang), y + 20 * math.sin(ang), 175), (3, 6, 36), bevel=0, rz=ang)  # arrow slit
        a.ico("Glow", (x, y, 336), 17.5, subdiv=3)
        for px, py, pa in ring_pos(4, 19.5, ang + D(45)):
            a.box("Gold", (x + px, y + py, 340), (3, 3, 38), bevel=0, rz=pa)
        a.cyl("Gold", (x, y, 356), 20, 1, 18, segs=8)
    for x, y, ang in ring_pos(8, 207, D(45)):                                                  # wall midpoints
        a.box("WhiteStone", (x, y, 102), (134, 12, 54), bevel=1.5, rz=ang + D(90))
        for t in range(-5, 6):
            tx = x + math.cos(ang + D(90)) * t * 11
            ty = y + math.sin(ang + D(90)) * t * 11
            a.box("WhiteStone", (tx, ty, 134.8), (7, 12, 9), bevel=0, rz=ang + D(90))
        a.box("Gold", (x, y, 118), (134, 13, 3), bevel=0, rz=ang + D(90))
    # keep
    a.box("WhiteStone", (0, 0, (173.8 + 446) / 2), (160, 160, 272.2), bevel=2)
    a.box("Gold", (0, 0, 452), (172, 172, 12.2), bevel=1.5)
    for zc in (270, 350):
        for off in (-44, 0, 44):
            for s in (1, -1):
                a.box("Glow", (off, s * 80, zc), (8, 2, 44), bevel=0)
                a.box("Glow", (s * 80, off, zc), (2, 8, 44), bevel=0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.box("WhiteStone", (sx * 80, sy * 80, 310), (14, 14, 272), bevel=1.5, rz=D(45))
    for t in range(-6, 7):                                                                      # keep crown teeth
        for s in (1, -1):
            a.box("WhiteStone", (t * 12, s * 82, 463), (7, 8, 10), bevel=0)
            a.box("WhiteStone", (s * 82, t * 12, 463), (8, 7, 10), bevel=0)
    # corner spires
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 122, sy * 122
            a.cyl("WhiteStone", (x, y, 125.8), 22.5, 21, 352.2, segs=20)
            for z in (190, 300, 400):
                a.cyl("Gold", (x, y, z), 24.5, 24.5, 5, segs=20)
            a.cyl("Gold", (x, y, 478), 26, 13, 16, segs=20)
            a.ico("Glow", (x, y, 507), 24, subdiv=3)
            for px, py, pa in ring_pos(4, 25, D(45)):
                a.box("Gold", (x + px, y + py, 510), (3, 3, 34), bevel=0, rz=pa)
            a.cyl("Gold", (x, y, 524), 18, 1, 20, segs=8)
    # central spire
    a.cyl("WhiteStone", (0, 0, 457.8), 36, 35, 6, segs=24)
    a.cyl("WhiteStone", (0, 0, 460), 35, 31, 415.2, segs=24)
    for z in (520, 600, 700, 800):
        a.cyl("Gold", (0, 0, z), 36.5 - (z - 460) * 0.0095, 36.5 - (z - 460) * 0.0095, 5, segs=24)
    for z in (560, 640, 750):
        rr = (35 - 4 * (z - 460) / 415) * 0.99
        for k in range(4):
            ang = k * D(90) + D(45)
            a.box("Glow", (rr * math.cos(ang), rr * math.sin(ang), z), (2.5, 7, 40), bevel=0, rz=ang)
    a.cyl("Gold", (0, 0, 874.8), 41.5, 41.5, 10.2, segs=24)
    a.cyl("WhiteStone", (0, 0, 884.8), 21, 6, 190.2, segs=12)
    for z in (930, 990):
        a.cyl("Gold", (0, 0, z), 17 - (z - 885) * 0.07, 17 - (z - 885) * 0.07, 3, segs=12)
    a.ico("Glow", (0, 0, 1099), 29, subdiv=4)
    # sun halo (axis along Y, behind the needle)
    annulus(a, "Glow", (0, 30, 980), 176, 162, 3, segs=64, axis="y")
    for k in range(16):
        ph = 2 * math.pi * k / 16
        by = math.atan2(-math.cos(ph), -math.sin(ph))
        a.cyl("Gold", (162.5 * math.cos(ph), 30, 980 + 162.5 * math.sin(ph)), 6, 0.5, 22, segs=4, ry=by)
    a.box("Gold", (0, 30, 812), (34, 6, 16), bevel=1)                                           # clamp where the halo meets the spire


# ------------------------------------------------------------------ 2. Cyber spire
def cyber(a):
    a.box("DarkMetal", (0, 0, 25), (300, 300, 50), bevel=3)
    tiers = [(150, 50, 390), (120, 390, 700), (95, 700, 970), (68, 970, 1190), (46, 1190, 1350)]
    for i, (w, z0, z1) in enumerate(tiers):
        rz = D(45) * i
        nxt = tiers[i + 1][0] if i < 4 else 0
        zs = z0 - 0.2
        a.box("DarkMetal", (0, 0, (zs + z1 - 3) / 2), (w, w, z1 - 3 - zs), bevel=1.5, rz=rz)
        lw = max(w + 10, nxt * 1.414 + 4)
        a.box("NeonViolet", (0, 0, z1 - 4), (lw, lw, 8), bevel=1.2, rz=rz)
        c, s = math.cos(rz), math.sin(rz)
        for sx in (-1, 1):
            for sy in (-1, 1):
                px, py = sx * w / 2, sy * w / 2
                a.box("NeonCyan", (px * c - py * s, px * s + py * c, (z0 + 4 + z1 - 9) / 2), (4, 4, z1 - 9 - z0 - 4), bevel=0.6, rz=rz)
        # panel ribs + window grid on every face
        for rz_f in range(4):
            fa = rz + rz_f * D(90)
            nx, ny = math.cos(fa), math.sin(fa)
            tx, ty = -ny, nx
            for z in range(int(z0 + 30), int(z1 - 20), 40):
                a.box("DarkMetal", (nx * w / 2, ny * w / 2, z), (3, w - 2, 5), bevel=0, rz=fa)
            cols = max(2, int(w / 24))
            rows = list(range(int(z0 + 14), int(z1 - 26), 22))
            for z in rows:
                for ci in range(cols):
                    t = (ci - (cols - 1) / 2) * (w * 0.7 / max(cols - 1, 1)) if cols > 1 else 0
                    if (ci + z // 22 + i) % 3 == 0:
                        continue
                    a.box("NeonCyan", (nx * (w / 2 + 0.6) + tx * t, ny * (w / 2 + 0.6) + ty * t, z), (2.4, 5.5, 9), bevel=0, rz=fa)
    a.cyl("DarkMetal", (0, 0, 1349.8), 5, 3.5, 240.2, segs=12)
    for z in (1420, 1480, 1540):
        a.cyl("DarkMetal", (0, 0, z), 9, 9, 4, segs=12)
    a.ico("NeonCyan", (0, 0, 1602), 15, subdiv=3)
    annulus(a, "NeonCyan", (0, 0, 835), 210, 198, 2, segs=64)
    for k in range(4):                                                                          # struts spoke ring to spire
        ang = k * D(90) + D(22.5)
        a.box("DarkMetal", (110 * math.cos(ang), 110 * math.sin(ang), 835), (180, 3, 3), bevel=0, rz=ang)
    for k in range(8):
        ang = k * D(45)
        a.box("NeonViolet", (204 * math.cos(ang), 204 * math.sin(ang), 835), (16, 16, 5), bevel=0.5, rz=ang)
    sats = [(-130, 120, 640), (90, -150, 530), (-60, 300, 510), (40, -330, 610), (-100, 470, 350), (60, -520, 400)]
    for rx, rzz, h in sats:
        x, y = rx, -rzz
        a.box("DarkMetal", (x, y, 7), (44, 44, 14), bevel=1.5)
        a.box("DarkMetal", (x, y, (13.8 + h - 4) / 2), (36, 36, h - 4 - 13.8), bevel=1.2)
        a.box("NeonViolet", (x, y, h - 4), (44, 44, 8), bevel=1.2)
        a.cyl("DarkMetal", (x, y, h - 0.2), 2, 1.2, 28, segs=8)
        for sx in (-1, 1):
            a.box("NeonCyan", (x + sx * 18, y + sx * 18, (22 + h - 12) / 2), (3, 3, h - 34), bevel=0.5, rz=D(45))
        for z in range(40, int(h - 24), 26):
            for s in (-1, 1):
                a.box("NeonCyan", (x + s * 18.6, y, z), (1.6, 12, 8), bevel=0)
                a.box("NeonCyan", (x, y + s * 18.6, z), (12, 1.6, 8), bevel=0)


# ------------------------------------------------------------------ 3. Noctis castle (faces +X)
def gothic(a, xface, yc, zb, w, h):
    pts = [(-w / 2, 0), (w / 2, 0), (w / 2, h * 0.62), (0, h), (-w / 2, h * 0.62)]
    prism(a, "NeonMagenta", pts, (xface - 0.4, yc, zb), (0, 1, 0), (0, 0, 1), (1, 0, 0), 1.6)


def spike_tower(a, x, y, z0, w, h, capH, trim=True):
    a.box("NightStone", (x, y, (z0 - 0.2 + z0 + h) / 2), (w, w, h + 0.2), bevel=0.8)
    a.box("NightTrim", (x, y, z0 + h - 3), (w + 3, w + 3, 6), bevel=0.6)
    pyramid(a, "NightTrim", (x, y, z0 + h + 2.8), w + 2, capH)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pyramid(a, "NightTrim", (x + sx * (w / 2 + 0.5), y + sy * (w / 2 + 0.5), z0 + h - 0.5), 4, 14)
    for z in range(int(z0 + 20), int(z0 + h - 20), 28):
        for s in (-1, 1):
            a.box("NightTrim", (x + s * w / 2, y, z), (2.4, w - 4, 3), bevel=0)
            a.box("NightTrim", (x, y + s * w / 2, z), (w - 4, 2.4, 3), bevel=0)


def blind(a, p, n, w, h, z):
    """Shallow NightTrim gothic arch on the face with outward normal n (unit, XY), centred at p, from z up."""
    t = (-n[1], n[0], 0)
    pts = [(-w / 2, 0), (w / 2, 0), (w / 2, h * 0.62), (0, h), (-w / 2, h * 0.62)]
    prism(a, "NightTrim", pts, (p[0] - n[0] * 0.4, p[1] - n[1] * 0.4, z), t, (0, 0, 1), (n[0], n[1], 0), 1.4)


def face_windows(a, hx, hy, z0, z1, cols, w, h, step, skip_px=False):
    """Rows of blind arches on the +-X / +-Y faces of a box with half sizes hx, hy."""
    for n in ((0, 1), (0, -1), (-1, 0), (1, 0)):
        if n == (1, 0) and skip_px:
            continue
        half = hy if n[0] else hx
        for z in range(int(z0), int(z1), step):
            for ci in range(cols):
                u = (ci - (cols - 1) / 2) * (2 * half - w - 4) / max(cols - 1, 1) if cols > 1 else 0
                t = (-n[1], n[0])
                blind(a, (n[0] * hx + t[0] * u, n[1] * hy + t[1] * u), n, w, h, z)


def face_windows_at(a, cx, cy, half, z0, z1, w, h, step):
    for n in ((0, 1), (0, -1), (-1, 0)):
        for z in range(int(z0), int(z1), step):
            blind(a, (cx + n[0] * half, cy + n[1] * half), n, w, h, z)


def noctis(a):
    # base hall, 200 along X, 124 body + 8 buttress depth each side = 140 along Y
    a.box("NightStone", (0, 0, 35.1), (200, 124, 70.2), bevel=1.5)
    for t in range(-9, 10):                                                                    # jagged battlements
        for s in (1, -1):
            a.box("NightStone", (t * 10.4, s * 58, 74.5), (5, 7, 8), bevel=0)
            pyramid(a, "NightTrim", (t * 10.4, s * 58, 78.3), 6, 12)
    for s in (1, -1):
        a.box("NightStone", (s * 97, 0, 74.5), (6, 124, 8), bevel=0)
    for bx in (-85, -57, -29, 29, 57, 85):                                                     # buttresses on the long faces
        for s in (1, -1):
            a.box("NightStone", (bx, s * 65.3, 30), (10, 8, 60), bevel=0.8)
            a.box("NightStone", (bx, s * 65.3, 63), (10, 8, 9), bevel=0.5, rx=0)
            pyramid(a, "NightTrim", (bx, s * 65.3, 66), 9, 24)
    for s in (1, -1):                                                                          # corner pinnacles of the hall
        for t in (-1, 1):
            pyramid(a, "NightTrim", (s * 96, t * 58, 78), 10, 38)
    # keep, tower, needle
    a.box("NightStone", (0, 0, 169.8), (80, 80, 200.4), bevel=1.2)
    a.box("NightTrim", (0, 0, 268), (88, 88, 8), bevel=0.8)
    for t in range(-4, 5):
        for s in (1, -1):
            a.box("NightStone", (t * 9.5, s * 41, 276.5), (5, 5, 9), bevel=0)
            a.box("NightStone", (s * 41, t * 9.5, 276.5), (5, 5, 9), bevel=0)
            pyramid(a, "NightTrim", (t * 9.5, s * 41, 281), 6, 13)
            pyramid(a, "NightTrim", (s * 41, t * 9.5, 281), 6, 13)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pyramid(a, "NightTrim", (sx * 40, sy * 40, 270), 10, 40)
    for z in (100, 125, 215, 245):
        a.box("NightTrim", (0, 0, z), (84, 84, 3), bevel=0.4)
    a.box("NightStone", (0, 0, 409.8), (34, 34, 280.4), bevel=1.0)
    for z in (300, 340, 380, 520):                                                              # rings skip the big window
        a.box("NightTrim", (0, 0, z), (38, 38, 3), bevel=0.4)
    a.box("NightTrim", (0, 0, 548), (42, 42, 6), bevel=0.6)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pyramid(a, "NightTrim", (sx * 17, sy * 17, 545), 6, 28)
    a.box("NightTrim", (0, 0, 589.8), (12, 12, 80.4), bevel=0.4)
    for z in (575, 600, 618):
        a.box("NightTrim", (0, 0, z), (15, 15, 3), bevel=0.3)
    pyramid(a, "NightTrim", (0, 0, 630), 14, 30)
    # flanking towers: (x, y_blender, height body, cap)
    flanks = [(-80, 50, 215, 50), (80, 50, 195, 45), (-80, -50, 180, 45), (80, -50, 205, 48)]
    for fx, fy, fh, cap in flanks:
        spike_tower(a, fx, fy, 69.8, 24, fh, cap)
    # flying buttresses: tilted slabs from flanking towers up to the keep
    for fx in (-80, 80):
        for fy in (-50, 50):
            tx, ty = fx * 0.55 / 80 * 80 * 0.9, fy * 0.5
            zx = 190
            dx, dy, dz = (0 - fx), (0 - fy), 0
            L = math.hypot(fx - 40 * (1 if fx > 0 else -1), 0)
            mx = (fx + 40 * (1 if fx > 0 else -1)) / 2
            ang = math.atan2(-100, abs(fx) - 40)
            a.box("NightStone", (mx, fy * 0.8, 215), (abs(fx) - 40 + 14, 6, 6), bevel=0.4, ry=(D(-24) if fx > 0 else D(24)))
            a.box("NightTrim", (mx, fy * 0.8, 215), (abs(fx) - 40 + 14, 2, 14), bevel=0, ry=(D(-24) if fx > 0 else D(24)))
    face_windows(a, 100, 62, 14, 60, 9, 7, 30, 40)                                             # hall
    face_windows(a, 40, 40, 90, 260, 4, 7, 26, 32, skip_px=True)                              # keep
    face_windows(a, 17, 17, 300, 540, 2, 6, 24, 28, skip_px=True)                              # spire tower
    for fx, fy, fh, cap in flanks:
        face_windows_at(a, fx, fy, 12, 69.8 + 14, 69.8 + fh - 20, 6, 24, 30)
    # gothic windows on the +X face
    for yc in (-20, 0, 20):
        gothic(a, 40, yc, 150 + (6 if yc == 0 else 0), 8, 40)
    gothic(a, 17, 0, 410, 12, 90)
    for fx, fy, fh, cap in flanks:
        gothic(a, fx + 12, fy, 69.8 + fh * 0.45, 6, 36)


# ------------------------------------------------------------------ 4. Harbour lighthouse
def rT(z): return 30 - 7 * (z - 66) / 344


def lighthouse(a):
    # lumpy rock outcrop: a lathe whose rings get noise, plus boulders around the foot
    prof = [(0, 0), (56, 0), (60, 4), (59, 14), (56, 26), (52, 38), (47, 50), (42, 60), (38, 66), (0, 66)]
    seed = Vector((3.1, 7.7, 1.3))

    def lump(rings):
        for ring in rings[1:-1]:
            for v in ring:
                d = noise.noise(Vector((v.co.x, v.co.y, v.co.z * 1.4)) * 0.045 + seed)
                f = 1 - 0.13 * (0.5 + 0.5 * d)
                v.co.x *= f
                v.co.y *= f
                if v.co.z > 5:
                    v.co.z += d * 3

    lathe(a, "Rock", prof, segs=28, post=lump)
    for k in range(9):
        ang = 2 * math.pi * k / 9 + 0.2
        rad = 11 + 2 * (k % 4)
        rr = 56 - 1.25 * rad                                                                    # keeps the footprint inside diameter 120
        a.ico("Rock", (rr * math.cos(ang), rr * math.sin(ang), rad * 0.9), rad, subdiv=3, scale=(1, 1, 0.75), jitter=0.2, seed=k)
    for k in range(5):
        ang = 2 * math.pi * k / 5 + 0.9
        a.ico("Rock", (30 * math.cos(ang), 30 * math.sin(ang), 62), 9, subdiv=3, scale=(1, 1, 0.55), jitter=0.2, seed=k + 20)
    # tower: plaster cone + red bands + collars
    a.cyl("Plaster", (0, 0, 65.8), rT(65.8), rT(410), 344.2, segs=28)
    for z0, z1 in ((196, 208), (328, 340)):
        a.cyl("PlasterRed", (0, 0, z0), rT(z0) + 0.9, rT(z1) + 0.9, z1 - z0, segs=28)
    for z in range(76, 400, 24):
        if 190 < z < 212 or 322 < z < 344:
            continue
        a.cyl("Plaster", (0, 0, z), rT(z) + 1.1, rT(z + 3) + 1.1, 3, segs=28)
    a.box("Iron", (rT(80) + 0.6, 0, 94), (3, 13, 30), bevel=0.8)                              # door
    for z, ang in ((150, 40), (230, 160), (270, 280), (310, 40), (370, 200)):
        r = rT(z) + 0.2
        a.box("Iron", (r * math.cos(D(ang)), r * math.sin(D(ang)), z), (3, 5, 14), bevel=0.4, rz=D(ang))
    # gallery, railing, corbels
    a.cyl("Plaster", (0, 0, 409.8), 36, 36, 8.4, segs=28)
    for x, y, ang in ring_pos(14, 29, 0):
        a.box("Plaster", (x, y, 405), (6, 4, 8), bevel=0.4, rz=ang)
    a.cyl("PlasterRed", (0, 0, 408), 36.5, 36.5, 2.5, segs=28)
    for x, y, ang in ring_pos(32, 31.6, 0):
        a.box("Iron", (x, y, 424.5), (1.4, 1.4, 12), bevel=0, rz=ang)
    annulus(a, "Iron", (0, 0, 431), 32.6, 30.4, 2.2, segs=32)
    a.cyl("Plaster", (0, 0, 417.8), 25, 24, 18.2, segs=24)
    # lantern room
    a.cyl("Glow", (0, 0, 435.8), 18, 18, 34.2, segs=20)
    for x, y, ang in ring_pos(10, 19.2, 0):
        a.box("Iron", (x, y, 453.5), (2.6, 2.6, 36), bevel=0.3, rz=ang)
    annulus(a, "Iron", (0, 0, 452), 20.3, 18.4, 2, segs=20)
    a.cyl("Iron", (0, 0, 469.8), 23, 22, 4.4, segs=24)
    lathe(a, "PlasterRed", [(0, 473.8), (21, 473.8), (21, 476.5), (19.6, 480.5), (16.5, 484.5), (11.5, 487.8), (5.5, 489.8), (0, 490.4)], segs=24)
    a.cyl("Iron", (0, 0, 489.5), 3, 0.5, 5.5, segs=8)
    a.ico("Iron", (0, 0, 491), 3.2, subdiv=2)


ASSETS = [
    ("Vista_SolarianCitadel", citadel, (512, 1156, 512), (15000, 25000), D(0)),
    ("Vista_CyberSpire", cyber, (420, 1617, 1030), (12000, 25000), D(-90)),
    ("Vista_NoctisCastle", noctis, (200, 660, 140), (10000, 20000), D(90)),
    ("Vista_HarbourLighthouse", lighthouse, (120, 495, 120), (5000, 12000), D(25)),
]


def bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def main():
    reset()
    allobjs, groups, bad = [], {}, 0
    for i, (name, fn, target, budget, _) in enumerate(ASSETS):
        a = Asset(name, (i * SP, 0, 0))
        fn(a)
        objs = a.finish()
        for o in objs:                                                                          # nothing below the ground plane
            for v in o.data.vertices:
                v.co.z = max(v.co.z, 0.0)
        groups[name] = objs
        allobjs += objs
    bad += check(allobjs)
    for i, (name, fn, target, budget, az) in enumerate(ASSETS):
        objs = groups[name]
        tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}
        lo, hi = bbox(objs)
        size = hi - lo
        got = (size.x, size.z, size.y)  # Roblox X, height, Z
        ok_box = all(abs(g - t) <= 0.08 * t for g, t in zip(got, target)) and abs(lo.z) < 0.01
        tot = sum(tris.values())
        ok_tri = budget[0] <= tot <= budget[1]
        print(f"ASSET {name}: tris={tot} {'OK' if ok_tri else 'OUT OF BUDGET'} {budget}; per mesh {tris}")
        print(f"  bbox X,H,Z = {got[0]:.1f}, {got[1]:.1f}, {got[2]:.1f} target {target} {'OK' if ok_box else 'OUT OF TOLERANCE'}; minZ={lo.z:.2f}")
        ref = max(objs, key=lambda o: tris[o.name])
        rlo, rhi = bbox([ref])
        c = (rlo + rhi) / 2
        print(f"  ASSEMBLE ref={ref.name} glb-bbox-centre Roblox (x,y,z) = ({c.x:.1f}, {c.z:.1f}, {-c.y:.1f}); origin Roblox (x,z) = ({i * SP}, 0)")
        bad += (not ok_box) + (not ok_tri)
    export_glb(allobjs, "vistas_built.glb")
    sh = bpy.context.scene.display.shading
    sh.background_type, sh.background_color = 'VIEWPORT', (0.62, 0.7, 0.78)                   # mid sky so dark castles show
    render("vistas_built_overview.png", target=(1.5 * SP, 0, 700), distance=9000, elev_deg=12, azim_deg=0, lens=40,
           size=(2400, 900), ortho_scale=5400)
    bpy.data.cameras["PreviewCam"].type = 'PERSP'
    for name, fn, target, budget, az in ASSETS:
        mine = groups[name]
        for o in allobjs:
            o.hide_render = o not in mine
        lo, hi = bbox(mine)
        dist = max(target[1] * 1.9, max(target[0], target[2]) * 1.5)
        render(f"vistas_built_{name.split('_')[1]}.png", target=(lo + hi) / 2, distance=dist, elev_deg=20, azim_deg=math.degrees(az), lens=40, size=(1000, 1000))
    if bad:
        print("KIT FAILED", bad)
        sys.exit(1)
    print("KIT OK")


main()

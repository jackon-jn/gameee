"""Hub landmark meshes (Gameeee): BookTower_A, GiantBook_A, LibrarySpire_A, Plinth_A, TrainingDummy_A.
Run: blender -b --python art/hub_landmarks/build.py   ->  art/export/hub_landmarks.glb + renders.
Sizes copy the Studio greybox (Roblox axes: Blender (x, y, z) = Roblox (x, -z, y))."""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render  # noqa: E402

S2 = math.sqrt(2)


def rb(p, o):
    """Roblox world point -> Blender coords relative to the asset origin o (Roblox xyz)."""
    return Vector((p[0] - o[0], -(p[2] - o[2]), p[1] - o[1]))


def rot_rbx(rx=0, ry=0, rz=0):
    """Roblox CFrame orientation (degrees, order Y X Z) as a Blender 3x3 matrix."""
    x, y, z = map(math.radians, (rx, ry, rz))
    Ry = Matrix(((math.cos(y), 0, math.sin(y)), (0, 1, 0), (-math.sin(y), 0, math.cos(y))))
    Rx = Matrix(((1, 0, 0), (0, math.cos(x), -math.sin(x)), (0, math.sin(x), math.cos(x))))
    Rz = Matrix(((math.cos(z), -math.sin(z), 0), (math.sin(z), math.cos(z), 0), (0, 0, 1)))
    C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    return C @ (Ry @ Rx @ Rz) @ C.transposed()


def bx(a, suf, c, size, bevel=0.2, M=None):
    """Box in Blender coords; centre c, size (x, y, z), optional 3x3 rotation M."""
    bm = a.bm(suf)
    verts = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    bmesh.ops.scale(bm, vec=Vector(size), verts=verts)
    if bevel > 0:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges + verts, offset=min(bevel, min(size) * 0.45), segments=1, affect='EDGES', profile=0.5)
    a._transform_new(bm, c, (M or Matrix.Identity(3)).to_4x4())


def rbx(a, suf, o, c, size, bevel=0.2, rot=None):
    """Box from Roblox world centre c and Roblox size (sx, sy, sz)."""
    bx(a, suf, rb(c, o), (size[0], size[2], size[1]), bevel, rot)


def cyl(a, suf, c, r1, r2, h, segs=10, **kw):
    a.cyl(suf, c, r1, r2, h, segs=segs, **kw)


def hip(a, suf, o, base_y, hw1, hw2, h, courses=4, over=0.35):
    """Square hipped roof from half-width hw1 at base_y to hw2 at base_y+h, built as stepped shingle courses."""
    for k in range(courses):
        t0, t1 = k / courses, (k + 1) / courses
        h0, h1 = hw1 + (hw2 - hw1) * t0 + over, hw1 + (hw2 - hw1) * (t1 + 0.0) + over
        cyl(a, suf, rb((0, base_y + h * t0, 0), o), h0 * S2, max(h1 * S2 - 0.0, 0.05), h / courses + 0.15, segs=4, rz=math.pi / 4)


# ---------------------------------------------------------------- BookTower_A
TOWER_ORIGIN = (-680.77, 0, -1503.12)
# (L, D, centre x, y, z, ry) copied from Workspace.Map.SpawnHub.Landmarks.BookTower "Book" parts
BOOKS = [(132, 96, -658, 18, -1506, -8), (137, 94, -655, 56, -1498, 0), (129, 97, -643, 93, -1492, -8), (130, 88, -651, 130, -1500, 13),
         (139, 84, -648, 168, -1503, -2), (130, 94, -655, 206, -1501, 1), (127, 86, -650, 243, -1503, 6), (131, 93, -658, 280, -1502, 5),
         (120, 92, -654, 318, -1506, -7), (139, 83, -643, 356, -1505, -2), (132, 91, -658, 393, -1503, 0), (131, 95, -658, 430, -1506, 11),
         (132, 85, -656, 468, -1495, 1), (123, 91, -648, 506, -1500, 0), (139, 91, -656, 543, -1494, -8), (134, 93, -658, 580, -1502, 4),
         (137, 84, -654, 618, -1492, 14), (126, 87, -649, 656, -1493, -12), (139, 83, -656, 693, -1495, -14), (128, 82, -656, 730, -1502, 8),
         (123, 86, -642, 768, -1506, 13), (122, 83, -644, 806, -1505, -4), (120, 91, -644, 843, -1502, 11), (135, 87, -650, 880, -1507, 12),
         (137, 83, -643, 918, -1502, -3)]
FLOATS = [((-599, 924, -1517), (-24, 147, 55)), ((-769, 302, -1541), (22, -66, 15)), ((-642, 726, -1477), (-27, -175, 28)),
          ((-714, 973, -1580), (-12, 152, 21)), ((-605, 310, -1518), (16, 52, 48)), ((-712, 368, -1444), (3, 3, 4))]
COVERS = ["Cloth", "ClothBlue", "Timber", "ClothGreen", "Canvas"]


def book(a, i, spec, rng):
    L, D, X, Y, Z, ry = spec
    H, t, sp = 36.0, 3.2, 3.0
    s = 1 if i % 2 == 0 else -1
    cov = COVERS[i % len(COVERS)]
    c0 = rb((X, Y, Z), TOWER_ORIGIN)
    R = Matrix.Rotation(math.radians(ry), 3, 'Z')

    def lb(suf, lc, size, bevel):
        bx(a, suf, c0 + R @ Vector(lc), size, bevel, R)

    lb(cov, (-s * sp / 2, 0, H / 2 - t / 2), (L - sp, D, t), 0.5)
    lb(cov, (-s * sp / 2, 0, -H / 2 + t / 2), (L - sp, D, t), 0.5)
    lb(cov, (s * (L / 2 - sp / 2), 0, 0), (sp, D, H), 0.7)
    x1, x2 = s * (L / 2 - sp + 0.2), -s * (L / 2 - 1.6)
    Lp, xc, Dp = abs(x1 - x2), (x1 + x2) / 2, D - 2.4
    for k in range(5):  # page layers: grooves from bevels, ragged edges
        shrink, side = rng.uniform(0, 0.7), rng.uniform(0, 0.5)
        lb("Paper", (xc + s * shrink / 2, 0, -12 + 6 * k), (Lp - shrink, Dp - side, 6.0), 0.3)
    for y in (-0.34 * D, 0.34 * D):
        lb("Gold", (s * (L / 2 - 0.1), y, 0), (1.2, 2.4, H - 1.0), 0.3)
    lb("Gold", (s * (L / 2 - 0.15), 0, 0), (0.9, D * 0.26, H * 0.5), 0.2)
    if i % 3 == 0:  # clasp strap on the fore edge
        lb("Gold", (-s * (L / 2 - 1.2), D * 0.18, 0), (1.2, 4.5, H - 6.4), 0.2)
        lb("Gold", (-s * (L / 2 - 0.5), D * 0.18, -3), (0.6, 3.0, 5.0), 0.2)
    elif i % 3 == 1:  # ribbon marker down the fore edge
        lb("Cloth", (-s * (L / 2 - 1.3), -D * 0.2, -2), (0.7, 3.5, 26), 0.15)


def booktower():
    a = Asset("BookTower_A", (0, 0, 0))
    rng = random.Random(7)
    for i, b in enumerate(BOOKS):
        book(a, i, b, rng)
    for p, r in FLOATS:
        rbx(a, "Paper", TOWER_ORIGIN, p, (24, 0.4, 32), 0.1, rot_rbx(*r))
    return a


# ---------------------------------------------------------------- GiantBook_A
GB_O = (0, 46.6, 225)
# (x centre, top y) for the four page stacks per side, as in the greybox; bottoms sink 0.2 into the cover (top 55.8)
STACKS = [(12.1, 56.8), (8.7, 57.65), (5.3, 58.35), (2.0, 58.9)]


def giantbook():
    a = Asset("GiantBook_A", (400, 0, 0))
    o = GB_O
    rng = random.Random(3)
    for sx in (-1, 1):
        rbx(a, "Cloth", o, (sx * 7.7, 55.4, 225), (15.4, 0.8, 20.4), 0.2)
        rbx(a, "Cloth", o, (sx * 7.6, 54.75, 225), (15.2, 0.5, 20.8), 0.15)
        for zc in (215.3, 234.7):
            rbx(a, "Gold", o, (sx * 7.7, 55.8, zc), (15.4, 0.2, 0.5), 0.05)
        rbx(a, "Gold", o, (sx * 15.1, 55.8, 225), (0.5, 0.2, 20.4), 0.05)
        for zc in (217.5, 220.0, 222.5, 225.0, 227.5, 230.0, 232.5):  # rivets along the outer margin
            rbx(a, "Gold", o, (sx * 14.35, 55.9, zc), (0.5, 0.4, 0.5), 0.1)
        for zc in (215.5, 234.5):
            rbx(a, "Gold", o, (sx * 14.6, 55.5, zc), (1.6, 1.1, 1.4), 0.25)
        for xc, top in STACKS:
            bot = 55.6
            n = max(3, int((top - bot) / 0.45))
            th = (top - bot) / n
            for k in range(n):
                zl = 18.6 if k == n - 1 else 18.6 - rng.uniform(0.0, 0.5)
                rbx(a, "Paper", o, (sx * xc, bot + th * (k + 0.5), 225), (3.5, th, zl), 0.07)
            for zr in (218.4, 222.6, 226.8):
                for wx in (-0.95, 0.0, 0.95):  # three "words" per line
                    rbx(a, "Iron", o, (sx * (xc + 0.1 + wx), top, zr), (0.7, 0.1, 0.2), 0.0)
    rbx(a, "Cloth", o, (0, 55.2, 225), (1.4, 1.2, 20.4), 0.5)
    # ribbon in the gutter, over the front edge, hanging with a swallowtail
    rbx(a, "Cloth", o, (0, 56.15, 218), (1.0, 0.2, 13.0), 0.04)
    rbx(a, "Cloth", o, (0, 51.4, 211.4), (1.0, 9.6, 0.2), 0.04)
    for sx in (-1, 1):
        rbx(a, "Cloth", o, (sx * 0.28, 47.8, 211.4), (0.55, 1.6, 0.2), 0.0, rot_rbx(0, 0, sx * 14))
    rbx(a, "Gold", o, (0, 49.4, 211.4), (1.1, 0.35, 0.3), 0.05)
    return a


# ---------------------------------------------------------------- LibrarySpire_A
SP_O = (0, 82, 366)
TIERS = [(56, 85, 135), (46, 135, 179), (36, 179, 217), (26, 217, 249)]  # width, bottom y, top y (greybox)
UPPER = [46, 36, 26, 16]


def spire():
    a = Asset("LibrarySpire_A", (700, 0, 0))
    o = (0, 82, 0)  # x/z handled with the centre at z=0; tower sits at z=366 only in Roblox
    # work in a local frame centred on the spire (z 0), so shift the facebox z by -366
    FACES = [(0, -1), (0, 1), (1, 0), (-1, 0)]

    def fb(suf, face, u, yc, d, w, h, th, bevel=0.15):
        nx, nz = face
        tx, tz = -nz, nx
        c = (nx * d + tx * u, yc, nz * d + tz * u)
        size = (th, h, w) if nx else (w, h, th)
        rbx(a, suf, o, c, size, bevel)

    def win(face, u, yc, w, h, hw):
        fb("Glow", face, u, yc, hw - 0.025, w, h, 0.35, 0.0)
        for sgn in (-1, 1):
            fb("Stone", face, u + sgn * (w / 2 + 0.45), yc, hw + 0.25, 0.9, h + 1.8, 0.9)
        fb("Stone", face, u, yc + h / 2 + 0.45, hw + 0.25, w + 1.8, 0.9, 0.9)
        fb("Stone", face, u, yc - h / 2 - 0.35, hw + 0.3, w + 2.4, 0.7, 1.0)

    rbx(a, "DarkStone", o, (0, 83.5, 0), (58, 3, 58), 0.4)
    for (w, yb, yt), wu in zip(TIERS, UPPER):
        hw = w / 2 + 0.2
        wt = yt - 2.4
        rbx(a, "Plaster", o, (0, (yb + wt) / 2, 0), (w + 0.4, wt - yb, w + 0.4), 0.15)
        for sx in (-1, 1):
            for sz in (-1, 1):
                rbx(a, "Stone", o, (sx * (hw - 0.9), (yb + wt) / 2, sz * (hw - 0.9)), (2.6, wt - yb, 2.6), 0.3)
        hip(a, "Roof", o, yt - 2.6, w / 2 + (0.4 if w == 56 else 1.2), wu / 2, 4.1)
    # windows
    for f in FACES:
        for u in ((-18, 18) if f == (0, -1) else (-12, 12)):
            win(f, u, 112, 5, 14, 28.2)
        win(f, 0, 158, 5, 14, 23.2)
        win(f, 0, 198, 5, 12, 18.2)
        win(f, 0, 233, 5, 10, 13.2)
        win(f, 0, 253.4, 3, 5, 8.2)
    # front door (greybox Door 12 x 18 at y 85..103)
    fb("Timber", (0, -1), 0, 94.1, 28.2 + 0.05, 11.4, 18.2, 0.5, 0.12)
    for yy in (88.5, 99.5):
        fb("Iron", (0, -1), 0, yy, 28.2 + 0.25, 11.4, 0.8, 0.2, 0.05)
    for sgn in (-1, 1):
        fb("Stone", (0, -1), sgn * 6.8, 95, 28.2 + 0.1, 1.6, 20.2, 1.4)
    fb("Stone", (0, -1), 0, 104.6, 28.2 + 0.1, 15.2, 1.8, 1.4)
    fb("Gold", (0, -1), 0, 94.1, 28.2 + 0.35, 0.3, 17.0, 0.2, 0.0)
    # cap: belfry shaft, hipped roof, finial
    rbx(a, "Plaster", o, (0, 252.6, 0), (16.4, 7.2, 16.4), 0.15)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rbx(a, "Stone", o, (sx * 7.3, 252.6, sz * 7.3), (2.4, 7.2, 2.4), 0.3)
    hip(a, "Roof", o, 255.4, 9.6, 0.6, 10.4, courses=5)
    cyl(a, "Gold", rb((0, 265.4, 0), o), 0.45, 0.3, 3.4, segs=8)
    for sx in (-1, 1):
        rbx(a, "Gold", o, (sx * 1.3, 269.0, 0), (2.8, 0.2, 2.0), 0.05, rot_rbx(0, 0, sx * 18))
        rbx(a, "Paper", o, (sx * 1.3, 269.25, 0), (2.5, 0.15, 1.8), 0.03, rot_rbx(0, 0, sx * 18))
    cyl(a, "Gold", rb((0.2, 269.3, 0), o), 0.2, 0.02, 2.6, segs=6, ry=math.radians(-14))
    return a


# ---------------------------------------------------------------- Plinth_A
def plinth():
    a = Asset("Plinth_A", (800, 0, 0))
    bx(a, "Stone", (0, 0, 0.4), (5.0, 5.0, 0.8), 0.15)
    bx(a, "Stone", (0, 0, 1.05), (4.6, 4.6, 0.5), 0.1)
    bx(a, "Marble", (0, 0, 2.925), (4.4, 4.4, 3.25), 0.12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(a, "Stone", (sx * 2.05, sy * 2.05, 2.925), (0.7, 0.7, 3.25), 0.1)
    bx(a, "Gold", (0, 0, 4.35), (4.7, 4.7, 0.3), 0.08)
    bx(a, "Marble", (0, 0, 4.825), (4.9, 4.9, 0.75), 0.1)  # top face at 5.2
    for ang in (0, 90):
        M = Matrix.Rotation(math.radians(45), 3, 'X' if ang == 0 else 'Y')
        for s in (-1, 1):
            c = (s * 2.2, 0, 2.9) if ang == 0 else (0, s * 2.2, 2.9)
            bx(a, "Gold", c, (0.45, 0.45, 0.45), 0.0, M if ang == 0 else Matrix.Rotation(math.radians(45), 3, 'Y'))
    return a


# ---------------------------------------------------------------- TrainingDummy_A
def dummy():
    a = Asset("TrainingDummy_A", (850, 0, 0))
    bx(a, "Wood", (0, 0, 0.25), (3.0, 0.8, 0.5), 0.12)
    bx(a, "Wood", (0, 0, 0.25), (0.8, 3.0, 0.5), 0.12)
    for sgn in (-1, 1):
        bx(a, "Timber", (sgn * 0.675, 0, 1.1), (0.25, 0.25, 1.4), 0.04, Matrix.Rotation(-sgn * math.radians(28), 3, 'Y'))
        bx(a, "Timber", (0, sgn * 0.675, 1.1), (0.25, 0.25, 1.4), 0.04, Matrix.Rotation(sgn * math.radians(28), 3, 'X'))
    cyl(a, "Wood", (0, 0, 0.5), 0.45, 0.4, 4.9, segs=10)
    cyl(a, "Timber", (0, 2.3, 4.5), 0.28, 0.28, 4.6, segs=8, rx=math.pi / 2)
    for sgn in (-1, 1):
        a.ico("Hay", (0, sgn * 1.9, 4.5), 0.4, subdiv=1, scale=(1, 1.1, 1), jitter=0.2, seed=2 + sgn)
    a.ico("Canvas", (0, 0, 3.6), 1.0, subdiv=2, scale=(0.7, 1.2, 1.5), jitter=0.06, seed=4)
    a.ico("Canvas", (0, 0, 5.8), 0.65, subdiv=2, jitter=0.05, seed=6)
    for k in range(7):  # straw tufts at the hem
        ang = k * 2 * math.pi / 7
        cyl(a, "Hay", (0.45 * math.cos(ang), 0.85 * math.sin(ang), 2.35), 0.2, 0.03, 0.75, segs=5, rx=math.pi)
    for r, x0, fr, suf in ((0.85, 0.40, 0.74, "Cloth"), (0.6, 0.6, 0.79, "Paper"), (0.3, 0.7, 0.84, "Cloth")):
        cyl(a, suf, (x0, 0, 3.9), r, r, fr - x0, segs=16, ry=math.pi / 2)
    return a


def bbox_rbx(objs, o):
    pts = [ob.matrix_world @ Vector(c) for ob in objs for c in ob.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    # Blender -> Roblox axes: (x, z, -y)
    return (lo.x, hi.x), (lo.z, hi.z), (-hi.y, -lo.y)


def main():
    reset()
    makers = [booktower, giantbook, spire, plinth, dummy]
    groups, allobjs = {}, []
    for mk in makers:
        a = mk()
        name = a.name
        objs = a.finish()
        groups[name] = (objs, a.origin)
        allobjs += objs
        print(f"== {name}: tris={sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)}")
        for o in objs:
            print(f"  {o.name}: tris={sum(len(p.vertices) - 2 for p in o.data.polygons)}")
        bpy.context.view_layer.update()
        (x0, x1), (y0, y1), (z0, z1) = bbox_rbx(objs, a.origin)
        x0, x1 = x0 - a.origin.x, x1 - a.origin.x
        print(f"  bbox Roblox rel origin: X {x0:.2f}..{x1:.2f} ({x1 - x0:.2f}), Y {y0:.2f}..{y1:.2f} ({y1 - y0:.2f}), Z {z0:.2f}..{z1:.2f} ({z1 - z0:.2f})")
    bpy.context.view_layer.update()
    check(allobjs)
    export_glb(allobjs, "hub_landmarks.glb")
    ref = [o for o in allobjs if o.name == "Plinth_A_Marble"]
    (x0, x1), (y0, y1), (z0, z1) = bbox_rbx(ref, (0, 0, 0))
    print(f"REF Plinth_A_Marble glb-space centre Roblox: {(x0 + x1) / 2:.3f}, {(y0 + y1) / 2:.3f}, {(z0 + z1) / 2:.3f}")

    def shot(fname, names, elev, azim, size=(1000, 800), k=1.5, extra=6):
        mine = [o for n in names for o in groups[n][0]]
        for o in allobjs:
            o.hide_render = o not in mine
        pts = [o.matrix_world @ Vector(c) for o in mine for c in o.bound_box]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        dim = max((hi - lo).x, (hi - lo).y * 0.7, (hi - lo).z * 1.25)
        render(fname, target=(lo + hi) / 2, distance=dim * k + extra, elev_deg=elev, azim_deg=azim, lens=40, size=size)

    shot("hub_landmarks_BookTower_A.png", ["BookTower_A"], 12, 45, (900, 1300), 1.5, 0)
    shot("hub_landmarks_GiantBook_A.png", ["GiantBook_A"], 22, 155)
    shot("hub_landmarks_LibrarySpire_A.png", ["LibrarySpire_A"], 14, 150, (900, 1100))
    shot("hub_landmarks_Plinth_A.png", ["Plinth_A"], 20, 35)
    shot("hub_landmarks_TrainingDummy_A.png", ["TrainingDummy_A"], 14, 65)
    shot("hub_landmarks_overview.png", ["GiantBook_A", "LibrarySpire_A", "Plinth_A", "TrainingDummy_A"], 24, 150, (1800, 700), 0.9, 0)


main()

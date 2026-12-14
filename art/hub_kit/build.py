"""HUB kit: forge pavilion, hearth + chimney, anvil on stump, quench barrel, tool rack, market stall (Gameeee). Run:
blender -b --python art/hub_kit/build.py  ->  art/export/hub_kit.glb + art/renders/hub_kit_*.png"""
import sys, math, random
sys.path.insert(0, r"C:\dev\gameee\art\lib")
from common import *

rnd = random.Random(23)
I4 = Matrix.Identity(4)
SP = 40


def D(x): return math.radians(x)


def lathe(a, sfx, prof, segs=16, closed=False, jit=0.0):
    """Revolve (r, z[, flute]) points about Z. Profile goes up on the outside (outward normals)."""
    bm = a.bm(sfx)
    rings = []
    for p in prof:
        r, z = p[0], p[1]
        if r < 1e-4:
            rings.append(bm.verts.new((0, 0, z)))
            continue
        ring = []
        for k in range(segs):
            th = 2 * math.pi * k / segs
            f = 1 - 0.04 * (0.5 + 0.5 * math.cos(12 * th)) if (len(p) > 2 and p[2]) else 1
            f *= 1 + rnd.uniform(-jit, jit)
            ring.append(bm.verts.new((r * f * math.cos(th), r * f * math.sin(th), z)))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for i, j in pairs:
        for k in range(segs):
            k2 = (k + 1) % segs
            if isinstance(i, list) and isinstance(j, list):
                bm.faces.new((i[k], i[k2], j[k2], j[k]))
            elif isinstance(j, list):
                bm.faces.new((i, j[k2], j[k]))
            elif isinstance(i, list):
                bm.faces.new((i[k], i[k2], j))
    a._transform_new(bm, (0, 0, 0), I4)


def beam(a, sfx, p1, p2, r1, r2=None, segs=8):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    m = Matrix.Translation(p1 + d / 2) @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
    bmesh.ops.create_cone(a.bm(sfx), cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2 or r1, depth=d.length, matrix=m)
    a._transform_new(a.bm(sfx), (0, 0, 0), I4)


def rows(a, sfx, axis, s, plane, t0, t1, z0, z1, n, prot=0.2, bev=0.1):
    """Stagger-bonded blocks on a wall face. axis 'y' = wall normal +-Y (spans x), 'x' = normal +-X (spans y); s = +-1; plane = wall coordinate."""
    h = (z1 - z0) / n
    for r in range(n):
        t = t0 - (h * 0.9 if r % 2 else 0) * rnd.uniform(0.3, 1.0)
        while t < t1 - 0.05:
            ln = rnd.uniform(2.0, 3.0)
            lo, hi = max(t, t0), min(t + ln, t1)
            if hi - lo > 0.5:
                tc, w = (lo + hi) / 2, hi - lo - 0.12
                c = (tc, plane + s * (prot - 0.15) / 2 + 0, z0 + h * (r + 0.5))
                zs = h - 0.14 + rnd.uniform(-0.1, 0.05)
                if axis == 'y':
                    a.box(sfx, (tc, plane + s * 0.05, z0 + h * (r + 0.5)), (w, 0.3 + prot - 0.2, zs), bevel=bev)
                else:
                    a.box(sfx, (plane + s * 0.05, tc, z0 + h * (r + 0.5)), (0.3 + prot - 0.2, w, zs), bevel=bev)
            t += ln


# ---------------------------------------------------------------- assets
def forge_pavilion(a):
    pts = [(10 * math.cos(D(30 + 60 * k)), 10 * math.sin(D(30 + 60 * k)), D(30 + 60 * k)) for k in range(6)]
    for px, py, th in pts:
        a.box("Stone", (px, py, 0.6), (3, 3, 1.2), bevel=0.22, rz=th)
        a.box("Timber", (px, py, 6.5), (2.2, 2.2, 11.0), bevel=0.35, rz=th)
        a.box("Wood", (px, py, 12.1), (3, 3, 0.8), bevel=0.18, rz=th)
    for k in range(6):
        (x1, y1, _), (x2, y2, _) = pts[k], pts[(k + 1) % 6]
        a.box("Timber", ((x1 + x2) / 2, (y1 + y2) / 2, 12.2), (10.0, 0.8, 0.8), bevel=0.14, rz=math.atan2(y2 - y1, x2 - x1))
    surf = lambda r: 12.3 + (14.5 - r) * 0.404 if r >= 10.5 else 13.916 + (10.5 - r) * 0.839  # flared eave, 40 deg upper
    n, L = 18, 0.45
    rr = [14.5 - i * 10.7 / n for i in range(n + 1)]
    prof = [(14.5, 11.9)]
    for i in range(n):
        j = rnd.uniform(-0.06, 0.06)
        prof += [(rr[i], surf(rr[i])), (rr[i + 1] + L, surf(rr[i + 1] + L)), (rr[i + 1] + j, surf(rr[i + 1] + L))]
    prof += [(3.8, surf(3.8)), (3.8, surf(3.8) - 0.5)] + [(r, surf(r) - 0.55) for r in (6, 8.5, 10.5, 12.5, 14.3)]
    lathe(a, "DarkStone", prof, segs=16, closed=True, jit=0.012)
    lathe(a, "Timber", [(14.75, 11.35), (14.75, 12.2), (14.05, 12.2), (14.05, 11.35)], segs=16, closed=True)
    lathe(a, "Iron", [(4.5, 18.95), (4.5, 19.95), (3.6, 19.95), (3.6, 18.95)], segs=16, closed=True)


def hearth(a):
    a.box("Stone", (0, 0, 0.5), (8, 8, 1.0), bevel=0.2)
    a.box("Stone", (0, -4.5, 0.5), (6.6, 1.2, 1.0), bevel=0.18)  # hearth lip
    for s in (-1, 1):
        a.box("Stone", (s * 3.4, 0, 1.25), (1.2, 8, 2.5), bevel=0.2)
        a.box("Cobble", (s * 3.4, 0, 4.6), (1.2, 8, 4.2), bevel=0.15)
        a.box("DarkStone", (s * 2.75, -1.2, 3.1), (0.5, 4.8, 4.7), bevel=0.05)
    a.box("Stone", (0, 2.6, 1.25), (8, 2.8, 2.5), bevel=0.2)
    a.box("Cobble", (0, 2.6, 4.6), (8, 2.8, 4.2), bevel=0.15)
    a.box("DarkStone", (0, 1.25, 3.1), (5.0, 0.5, 4.7), bevel=0.05)
    a.box("DarkStone", (0, -0.75, 6.0), (5.0, 4.5 + 0.0, 1.0), bevel=0.05)  # firebox ceiling
    a.box("Stone", (0, -3.6, 6.1), (6.6, 1.1, 1.2), bevel=0.15)  # lintel
    a.box("Cobble", (0, 0, 7.85), (8, 8, 2.3), bevel=0.2)
    for s in (-1, 1):
        rows(a, "Cobble", 'x', s, s * 4.0, -4.0, 4.0, 2.7, 6.7, 3)
        rows(a, "Cobble", 'x', s, s * 4.0, -4.0, 4.0, 6.8, 9.0, 2)
        rows(a, "Cobble", 'y', s, s * 4.0, -4.0, 4.0, 6.8, 9.0, 2)
    rows(a, "Cobble", 'y', 1, 4.0, -4.0, 4.0, 2.7, 6.7, 3)
    for s in (-1, 1):
        rows(a, "Cobble", 'y', -1, -4.0, s * 2.8, s * 4.0 if s > 0 else -4.0, 2.7, 6.7, 3) if False else None
    rows(a, "Cobble", 'y', -1, -4.0, 2.8, 4.0, 2.7, 6.7, 3)
    rows(a, "Cobble", 'y', -1, -4.0, -4.0, -2.8, 2.7, 6.7, 3)
    cz = 3 / math.sqrt(2) * 2 / 2
    a.cyl("Cobble", (0, 0, 9.0), 6 / math.sqrt(2), 5.52 / math.sqrt(2), 45, segs=4, rz=D(45))
    for z in (20.6, 32.6, 44.6):
        a.box("Stone", (0, 0, z + 0.4), (6.7, 6.7, 0.8), bevel=0.15)
    a.box("Stone", (0, 0, 55.0), (7.4, 7.4, 2.0), bevel=0.25)
    for s in (-1, 1):
        a.box("Cobble", (s * 2.7, 0, 56.5), (1.0, 6.4, 1.0), bevel=0.12)
        a.box("Cobble", (0, s * 2.7, 56.5), (4.4, 1.0, 1.0), bevel=0.12)
    a.box("DarkStone", (0, 0, 56.1), (4.4, 4.4, 0.4), bevel=0.05)


def anvil(a):
    a.cyl("Bark", (0, 0, 0), 2.25, 2.1, 2.3, segs=10)
    a.cyl("Wood", (0, 0, 2.2), 2.1, 2.1, 0.3, segs=10)
    for k in range(4):
        th = D(30 + 90 * k + rnd.uniform(-12, 12))
        c, s = math.cos(th), math.sin(th)
        beam(a, "Bark", (1.6 * c, 1.6 * s, 1.3), (3.5 * c, 3.5 * s, 0.25), 0.5, 0.25, segs=6)
    a.box("Iron", (-0.2, 0, 2.6), (2.8, 1.5, 0.6), bevel=0.12)
    a.box("Iron", (-0.2, 0, 3.4), (1.3, 1.0, 1.2), bevel=0.1)
    a.box("Iron", (-0.65, 0, 4.35), (3.1, 1.6, 0.9), bevel=0.14)  # face at z 4.8, x -2.2..0.9
    beam(a, "Iron", (0.7, 0, 4.1), (2.2, 0, 4.1), 0.7, 0.15, segs=8)  # horn +X
    a.box("Iron", (-2.2, 0, 4.25), (0.5, 1.2, 0.5), bevel=0.08)


def barrel(a):
    f = lambda r, z: (r, z, 1)
    lathe(a, "Wood", [(0, 0), (1.3, 0), f(1.52, 0.55), f(1.6, 1.55), f(1.52, 2.55), f(1.32, 3.1), (1.12, 3.1), (1.12, 0.35), (0, 0.35)], segs=24)
    for z in (0.7, 2.45):
        lathe(a, "Iron", [(1.63, z - 0.16), (1.63, z + 0.16), (1.43, z + 0.16), (1.43, z - 0.16)], segs=24, closed=True)
    a.cyl("Water", (0, 0, 2.6), 1.14, 1.14, 0.2, segs=24)


def tool_rack(a):
    for s in (-1, 1):
        a.box("Timber", (s * 2.0, 0, 0.2), (0.5, 2.0, 0.4), bevel=0.08)
        for y in (-0.75, 0.75):
            a.box("Timber", (s * 2.0, y, 2.5), (0.5, 0.5, 5.0), bevel=0.08)
    a.box("Timber", (0, 0, 4.85), (4.5, 2.0, 0.3), bevel=0.08)
    a.box("Timber", (0, 0.75, 4.3), (4.0, 0.4, 0.5), bevel=0.06)
    for z in (2.0, 3.0):
        a.box("Timber", (0, 0.78, z + 0.25), (4.0, 0.34, 0.8), bevel=0.06)
    for x in (-1.6, -0.5, 0.6, 1.6):
        beam(a, "Wood", (x, 0.6, 3.7), (x, -0.15, 3.7), 0.12, segs=6)
    for x, sc in ((-1.6, 1.0), (-0.5, 0.8)):  # hammers
        a.box("Wood", (x, 0.1, 2.45 + 0.0), (0.24, 0.24, 1.9 * sc), bevel=0)
        a.box("Iron", (x, 0.1, 3.75 + 0.0 - (1 - sc) * 0.3), (1.0 * sc, 0.4, 0.5 * sc), bevel=0)
    for dx in (-0.22, 0.22):  # tongs
        beam(a, "Iron", (0.6, 0.1, 3.9), (0.6 + dx * 1.2, 0.1, 2.9), 0.07, segs=5)
        beam(a, "Wood", (0.6 + dx * 1.2, 0.1, 2.9), (0.6 + dx * 1.9, 0.1, 2.0), 0.1, segs=5)
    a.box("Iron", (1.6, 0.1, 2.9), (0.35, 0.12, 1.7), bevel=0)  # file blade
    a.box("Wood", (1.6, 0.1, 4.15), (0.28, 0.28, 0.8), bevel=0)  # file handle (above, sits over the peg)


def market_stall(a):
    a.box("Timber", (0, 0, 0.2), (10, 7, 0.4), bevel=0.06)
    a.box("Wood", (0, -2.2, 1.85), (9, 1.6, 3.3), bevel=0.1)
    a.box("Timber", (0, -2.2, 3.55), (9.6, 2.2, 0.3), bevel=0.08)
    for i in range(5):
        a.box("Timber", (-3.6 + 1.8 * i, -3.05, 1.85), (0.3, 0.2, 2.6), bevel=0.04)
    a.box("Timber", (0, 3.0, 2.85), (8.6, 0.4, 5.3), bevel=0.06)
    for s in (-1, 1):
        a.box("Timber", (s * 4.55, 0.1, 2.7), (0.3, 5.6, 5.0), bevel=0.05)
        a.box("Wood", (s * 4.6, -2.9, 3.5), (0.6, 0.6, 6.6), bevel=0.08)
        a.box("Wood", (s * 4.6, 2.9, 4.0), (0.6, 0.6, 7.6), bevel=0.08)
    th = math.atan(1.0 / 5.8)
    ca = math.cos(th)
    for i in range(12):
        x = -5.7 + 0.95 * (i + 0.5)
        sfx = "Cloth" if i % 2 == 0 else "Paper"
        a.box(sfx, (x, -0.02, 7.4), (0.95, 8.4 / ca, 0.2), bevel=0.03, rx=th)
        fz = 7.3 - 4.2 * math.tan(th)
        a.box(sfx, (x, -4.22, fz - 0.15), (0.95, 0.12, 0.7), bevel=0.02)
        a.cyl(sfx, (x, -4.22, fz - 0.5), 0.475, 0.475, 0.12, segs=10, rx=D(90))
    a.box("Wood", (5.6, -2.9, 5.3), (1.6, 0.25, 0.25), bevel=0.04)
    beam(a, "Wood", (4.9, -2.9, 4.3), (5.6, -2.9, 5.2), 0.1, segs=6)
    for x in (5.0, 6.3):
        beam(a, "Iron", (x, -2.9, 5.15), (x, -2.9, 5.3), 0.05, segs=5)
    a.box("Timber", (5.65, -2.9, 4.4), (1.8, 0.2, 1.4), bevel=0.05)


NAMES = ["ForgePavilion_A", "Hearth_A", "Anvil_A", "QuenchBarrel_A", "ToolRack_A", "MarketStall_A"]
ASSETS = [forge_pavilion, hearth, anvil, barrel, tool_rack, market_stall]


def bbox(objs):
    pts = [o.location + Vector(c) for o in objs for c in o.bound_box]
    return Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))), Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))


def main():
    reset()
    allobjs, info = [], {}
    for i, (name, fn) in enumerate(zip(NAMES, ASSETS)):
        a = Asset(name, (i * SP, 0, 0))
        fn(a)
        objs = a.finish()
        allobjs += objs
        info[name] = objs
    fails = check(allobjs)
    for name, objs in info.items():
        lo, hi = bbox(objs)
        sz, ox = hi - lo, objs[0].location
        ref = max(objs, key=lambda o: (lambda l, h: (h - l).x * (h - l).y * (h - l).z)(*bbox([o])))
        rl, rh = bbox([ref])
        c = (rl + rh) / 2
        print(f"ASSET {name}: tris={sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)} "
              f"per_mesh={ {o.name.split('_')[-1]: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs} } "
              f"bbox(X,H,Z)=({sz.x:.1f},{sz.z:.1f},{sz.y:.1f}) origin(x,z)=({ox.x:.0f},{-ox.y:.0f}) "
              f"ref={ref.name} refcentre_glb(x,y,z)=({c.x - ox.x:.2f},{c.z - ox.z:.2f},{-(c.y - ox.y):.2f})")
    export_glb(allobjs, "hub_kit.glb")
    render("hub_kit_overview.png", target=(100, 0, 14), distance=340, elev_deg=20, azim_deg=0, lens=40, size=(2000, 800))
    for name, objs in info.items():
        for o in allobjs:
            o.hide_render = o not in objs
        lo, hi = bbox(objs)
        dim = max((hi - lo).x, (hi - lo).y * 0.7, (hi - lo).z * 1.25)
        render(f"hub_kit_{name}.png", target=(lo + hi) / 2, distance=dim * 1.55 + 6, elev_deg=20, azim_deg=24, lens=40, size=(1000, 800))
    if fails:
        sys.exit(1)


main()

"""Geometry-helper test kit: one Asset per art/lib/geo.py helper on a 30-stud grid, plus TestHouse composing them.
Run: blender -b --python art/aev_geotest/build.py  ->  art/export/aev_geotest.glb + renders in art/renders (aev_geotest_*.png)."""
import bpy, math, os, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib"))
from common import Asset, reset, check, export_glb, render  # noqa: E402
import geo  # noqa: E402

PI = math.pi
reset()
objs = []


def slot(i):
    return ((i % 4) * 30, -(i // 4) * 30, 0)


def new(i, name):
    return Asset(name, slot(i))


# 0 lathe: urn + dome + baluster
a = new(0, "TLathe")
geo.lathe(a, "Stone", (-6, 0, 0), [(2.0, 0), (2.2, .3), (1.4, 1.2), (2.6, 3.0), (3.0, 4.2), (2.0, 5.4), (1.4, 5.6), (1.9, 6.0), (2.0, 6.4)], 20)
geo.lathe(a, "Plaster", (5, 0, 0), [(4.0 * math.cos(PI / 2 * i / 6), 4.0 * math.sin(PI / 2 * i / 6)) for i in range(7)], 20)
objs += a.finish()
# 1 column, 2 fluted column
a = new(1, "TColumn")
geo.column(a, "Marble", (0, 0, 0), 14, 1.0)
objs += a.finish()
a = new(2, "TColumnFluted")
geo.column(a, "Marble", (0, 0, 0), 14, 1.0, segs=12, fluted=True)
objs += a.finish()
# 3 sweep: closed octagon cornice + open rectangle plinth run
a = new(3, "TSweep")
oct_path = [(7 * math.cos(PI / 8 + PI / 4 * i), 7 * math.sin(PI / 8 + PI / 4 * i), 0) for i in range(8)]
cornice = [(-0.5, 0), (1.2, 0), (1.2, .3), (.7, .5), (.8, .9), (-.5, 1.4)]
geo.sweep(a, "Stone", oct_path, cornice, closed=True)
geo.sweep(a, "Timber", [(-6, -12, 0), (6, -12, 0), (6, -12, 0.1), (6, -9, 0.1)], [(0, 0), (.5, 0), (.5, .4), (0, .8)])
objs += a.finish()
# 4 arch, 5 voussoir arch, 6 segmental voussoir arch
a = new(4, "TArch")
geo.arch(a, "Stone", (-9, 0, 0), 8, 4, 2.0, 1.2)
geo.arch(a, "Stone", (6, 0, 0), 6, 2, 2.0, 1.0, voussoirs=0)
objs += a.finish()
a = new(5, "TArchVous")
geo.arch(a, "Stone", (-6, 0, 0), 8, 4, 2.0, 1.4, voussoirs=9)
geo.arch(a, "Stone", (8, 0, 0), 6, 2, 2.0, 1.2, voussoirs=7)
objs += a.finish()
# 6 gable, 7 hip, 8 cone roofs
a = new(6, "TGable")
geo.gable_roof(a, "RoofRed", (0, 0, 0), 12, 8, 4, rows=6)
objs += a.finish()
a = new(7, "THip")
geo.hip_roof(a, "Roof", (0, 0, 0), 12, 8, 4, rows=6)
objs += a.finish()
a = new(8, "TCone")
geo.cone_roof(a, "Roof", (0, 0, 0), 5, 9, segs=12, rows=7)
geo.cone_roof(a, "RoofRed", (12, 0, 0), 3, 5, segs=10)
objs += a.finish()
# 9 stone wall
a = new(9, "TStoneWall")
geo.stone_wall(a, "Stone", (0, 0, 0), 14, 6, 1.2, seed=3)
objs += a.finish()
# 10 timber frame on a plaster wall
a = new(10, "TTimberFrame")
a.box("Plaster", (0, -0.2, 3), (12, 0.4, 6), bevel=0.1)
geo.timber_frame(a, "Timber", (0, 0, 0), 12, 6)
objs += a.finish()
# 11 windows, 12 arched windows, 13 door, 14 jittered rocks
a = new(11, "TWindow")
geo.window(a, (-5, 0, 0), 3, 4)
geo.window(a, (4, 0, 0), 2.4, 3.6, shutters=None)
objs += a.finish()
a = new(12, "TWindowArched")
geo.window(a, (-4, 0, 0), 3, 5, arched=True)
geo.window(a, (4, 0, 0), 2.4, 4.4, arched=True, shutters=None)
objs += a.finish()
a = new(13, "TDoor")
geo.door(a, (-5, 0, 0), 4, 7)
geo.door(a, (5, 0, 0), 3, 6, arched=False, surround='Timber')
objs += a.finish()
a = new(14, "TJitter")
for k, (x, r) in enumerate(((-5, 3), (4, 2))):
    geo.lathe(a, "Rock", (x, 0, r), [(r * math.sin(PI * i / 8), -r * math.cos(PI * i / 8)) for i in range(9)], 14)
    geo.jitter(list(a.bm("Rock").verts), 0.35, k + 1) if k == 0 else None
objs += a.finish()

# 15 TestHouse: stone ground floor, plaster + timber upper floor, windows, door, tiled gable roof
H = Asset("TestHouse", slot(15))
for y, rz in ((-2.5, 0), (2.5, 0)):
    geo.stone_wall(H, "Stone", (0, y, 0), 8, 4, 1.0, rz, seed=1 if y < 0 else 2)
for x in (-3.5, 3.5):
    geo.stone_wall(H, "Stone", (x, 0, 0), 4, 4, 1.0, PI / 2, seed=5)
H.box("Plaster", (0, 0, 5.5), (7.8, 5.8, 3.0), bevel=0.15)
geo.sweep(H, "Stone", [(-4, -3, 3.85), (4, -3, 3.85), (4, 3, 3.85), (-4, 3, 3.85)], [(-0.3, 0), (0.45, 0), (0.45, .15), (.3, .3), (-.3, .3)], closed=True)
for (x, y), rz in (((0, -2.9), PI), ((0, 2.9), 0), ((3.9, 0), -PI / 2), ((-3.9, 0), PI / 2)):
    geo.timber_frame(H, "Timber", (x, y, 4), 8 if x == 0 else 6, 3, rz)
geo.door(H, (0, -3.12, 0), 2.2, 3.4, PI)
geo.window(H, (-2.6, -3.12, 1.4), 1.5, 1.8, PI)
geo.window(H, (2.6, -3.12, 1.4), 1.5, 1.8, PI)
for x in (-2.67, 2.67):
    geo.window(H, (x, -3.2, 4.9), 1.3, 1.7, PI)
    geo.window(H, (x, 3.2, 4.9), 1.3, 1.7, 0)
for sx in (-1, 1):
    geo.prism(H, "Plaster", (sx * 3.85, 0, 7), [(-2.9, 0), (2.9, 0), (2.9, 0.6), (0, 3.5), (-2.9, 0.6)], 0.3, PI / 2)
geo.gable_roof(H, "RoofRed", (0, 0, 7.8), 8, 6, 3, overhang=0.8, thickness=0.5, rows=6)
objs += H.finish()

fails = check(objs)
export_glb(objs, "aev_geotest.glb")
render("aev_geotest_overview.png", target=(45, -45, 3), distance=150, elev_deg=48, azim_deg=15, lens=35, size=(1800, 1100))
render("aev_geotest_house.png", target=(90, -90, 5), distance=42, elev_deg=18, azim_deg=30)
render("aev_geotest_house_back.png", target=(90, -90, 5), distance=42, elev_deg=25, azim_deg=-140)
render("aev_geotest_row1.png", target=(45, 0, 4), distance=130, elev_deg=15, azim_deg=0, size=(1800, 800))
render("aev_geotest_row3.png", target=(45, -60, 3), distance=130, elev_deg=15, azim_deg=0, size=(1800, 800))
sys.exit(1 if fails else 0)

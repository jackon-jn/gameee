# Renders the WorldMap background (1024x1024, north up, -HALF..HALF) from the grid made by dump_heights.luau.
# Run: lune run tools/map/dump_heights ; py -3 tools/map/render_worldmap.py   -> art/renders/worldmap.png
import numpy as np
from PIL import Image, ImageFilter

OUT = 1024
rows = open("art/renders/world_grid.txt").read().split("\n")
N, HALF = map(int, rows[0].split())
h = np.zeros((N, N)); kind = np.zeros((N, N), int); realm = np.empty((N, N), "U2"); lvl = np.zeros((N, N))
for r in range(N):
    for c, cell in enumerate(rows[1 + r].split(" ")):
        a = cell.split(",")
        h[r, c], kind[r, c], lvl[r, c], realm[r, c] = float(a[0]), int(a[1]), float(a[3]), a[4]

def up(a, mode=Image.BICUBIC):
    return np.asarray(Image.fromarray(a.astype("float32")).resize((OUT, OUT), mode))

H = up(h)
water = up((kind == 1).astype(float)) > 0.5
lava = up((kind == 2).astype(float)) > 0.5
# hillshade, light from the north-west
step = 2 * HALF / OUT
gz, gx = np.gradient(H, step)
shade = np.clip(0.5 + 0.9 * (-gx - gz) / np.sqrt(2) * 3.0, 0, 1)
paper = np.array([226, 208, 168], float)
img = paper[None, None, :] * (0.62 + 0.5 * shade)[..., None]
# height tint: higher ground a little darker and warmer
t = np.clip(H / 320, 0, 1)[..., None]
img = img * (1 - 0.18 * t) + np.array([150, 120, 80]) * 0.18 * t
# kingdom tints
tints = {"me": (236, 190, 96), "so": (240, 220, 150), "sy": (94, 180, 120), "no": (150, 90, 200), "dr": (214, 92, 44)}
for k, col in tints.items():
    m = up((realm == k).astype(float))
    m = np.asarray(Image.fromarray((m * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(10))) / 255.0
    img = img * (1 - 0.30 * m[..., None]) + np.array(col, float) * 0.30 * m[..., None]
# water and lava
img[water] = img[water] * 0.35 + np.array([70, 120, 150]) * 0.65
img[lava] = img[lava] * 0.25 + np.array([225, 90, 30]) * 0.75
# contours every 40 studs
lv = np.floor(H / 40)
edge = (lv[:-1, :-1] != lv[1:, :-1]) | (lv[:-1, :-1] != lv[:-1, 1:])
e = np.zeros((OUT, OUT), bool); e[:-1, :-1] = edge
e &= ~(water | lava)
img[e] = img[e] * 0.72 + np.array([110, 80, 50]) * 0.28
im = Image.fromarray(np.clip(img, 0, 255).astype("uint8"))
# roads
from PIL import ImageDraw
d = ImageDraw.Draw(im)
for line in open("art/renders/world_roads.txt").read().split("\n"):
    w, *pts = line.split(" ")
    xy = [((int(p.split(",")[0]) + HALF) / (2 * HALF) * OUT, (int(p.split(",")[1]) + HALF) / (2 * HALF) * OUT) for p in pts]
    d.line(xy, fill=(96, 66, 40), width=2, joint="curve")
im.save("art/renders/worldmap.png")
print(im.size, "water %.3f lava %.3f" % (water.mean(), lava.mean()))

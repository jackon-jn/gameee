# Paints the world map from the grid made by dump_heights.luau: 4x4 land tiles (the whole coloured map) and 4x4 water
# tiles (lakes, rivers, sea and their ink shoreline on nothing), which stay on top of the blank paper over unfound land.
# Run: lune run tools/map/dump_heights ; python3 tools/map/render_worldmap.py   -> art/renders/{land,water}_<row><col>.png
import numpy as np
from PIL import Image, ImageDraw

OUT, TILE = 4096, 1024
rows = open("art/renders/world_grid.txt").read().split("\n")
N, HALF = map(int, rows[0].split())
cells = [cell.split(",") for row in rows[1 : N + 1] for cell in row.split(" ")]
height = np.array([float(c[0]) for c in cells], "float32").reshape(N, N)
kind = np.array([int(c[1]) for c in cells]).reshape(N, N)
surf = np.array([int(c[2]) for c in cells]).reshape(N, N)
realm = np.array([c[4] for c in cells]).reshape(N, N)
FOREST, BEACH = 2, 5
at = np.abs((np.arange(N) + 0.5) / N * 2 - 1) * HALF
kind[np.maximum(at[:, None], at[None, :]) > 3900] = 1  # thin sandbars off the corners would draw as stray lines
rng = np.random.default_rng(7)


def gauss(a, blur):  # Gaussian blur, edges repeated
    k = np.arange(-int(blur * 3 + 1), int(blur * 3 + 1) + 1)
    w = np.exp(-(k**2) / (2 * blur**2)).astype("float32")
    w /= w.sum()
    for axis in (0, 1):
        pad = [(0, 0), (0, 0)]
        pad[axis] = (len(k) // 2, len(k) // 2)
        b = np.pad(a, pad, mode="edge")
        size = a.shape[axis]
        a = sum(w[i] * (b[i : i + size] if axis == 0 else b[:, i : i + size]) for i in range(len(k)))
    return a


def full_size(a):
    return np.asarray(Image.fromarray(a).resize((OUT, OUT), Image.BICUBIC))


def soft(a, blur):  # grid field, blurred by `blur` grid cells, at full size
    return full_size(gauss(a.astype("float32"), blur))


def noise(n):  # smooth random field about 0, n cells across
    a = rng.random((n, n)).astype("float32") * 2 - 1
    return np.asarray(Image.fromarray(a).resize((OUT, OUT), Image.BICUBIC))


def ramp(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def wash(img, color, amount):
    img += (np.array(color, "float32") - img) * amount[..., None]


# liquid fields: 0.5 is the shore; the wobble makes the ink line look drawn
wobble = noise(420) * 0.05
wet = (kind == 1) & (gauss((kind == 1).astype("float32"), 4) > 0.06)  # a puddle of a few cells is only a dot of ink
brook = wet & (gauss(wet.astype("float32"), 2) < 0.5)  # one or two cells wide: drawn wider, or only its ink would show
wide = wet | (gauss(brook.astype("float32"), 1.0) > 0.12)
water = soft(wide, 1.1) + wobble
lava = soft(kind == 2, 0.9) + wobble

# land: one clean colour per realm, then forest, rock on the slopes, sand and one soft light from the north-west
GRASS = {"me": (128, 158, 62), "so": (160, 166, 76), "sy": (92, 142, 64), "no": (116, 122, 112), "dr": (156, 120, 84)}
img = np.zeros((OUT, OUT, 3), "float32")
total = np.zeros((OUT, OUT), "float32")
for code, color in GRASS.items():
    share = np.clip(soft(realm == code, 9), 0, 1)
    img += share[..., None] * np.array(color, "float32")
    total += share
img /= np.maximum(total, 1e-3)[..., None]
img *= (1 + 0.05 * noise(24) + 0.03 * noise(110))[..., None]
wash(img, (70, 104, 48), ramp(soft(surf == FOREST, 2.5), 0.25, 0.8) * 0.5)
level = np.maximum(height, -8)  # the sea bed is no mountain
smooth = gauss(level, 3.2)
gz, gx = np.gradient(smooth, 2 * HALF / N)
steep = soft(np.hypot(gx, gz), 1.5)
light = soft(-(gx + gz), 0.8)
rock = np.maximum(ramp(steep + 0.05 * noise(200), 0.42, 0.95), 0.75 * ramp(soft(smooth, 2), 260, 400))
wash(img, (142, 130, 106), rock * 0.62)
wash(img, (214, 192, 138), ramp(soft((surf == BEACH) & (kind == 0), 1.5), 0.3, 0.8) * 0.9)
img *= np.clip(1 + 0.3 * np.clip(light, -0.7, 0.7), 0.76, 1.2)[..., None]

# small strokes: trees in the forests, tufts on open grass, a peak mark on high ridges
land = Image.fromarray(np.clip(img, 0, 255).astype("uint8"))
pen = ImageDraw.Draw(land, "RGBA")
step = 2 * HALF / N
spots = rng.random((26000, 2)) * (N - 1)
for x, y in spots:
    r, c = int(y), int(x)
    if kind[r, c] != 0 or surf[r, c] not in (0, FOREST):
        continue
    px, py = x * OUT / N, y * OUT / N
    slope = float(np.hypot(gx[r, c], gz[r, c]))
    if surf[r, c] == FOREST:
        s = rng.uniform(5, 8)
        pen.ellipse([px - s + 2, py - s + 3, px + s + 2, py + s + 3], fill=(38, 54, 30, 120))
        pen.ellipse([px - s, py - s, px + s, py + s], fill=(82, 122, 52, 255))
        pen.ellipse([px - s * 0.7, py - s * 0.8, px + s * 0.2, py], fill=(128, 164, 78, 220))
    elif slope < 0.4 and rng.random() < 0.16:
        for d in (-4, 0, 4):
            pen.line([(px + d * 0.4, py), (px + d, py - 7)], fill=(206, 214, 134, 170), width=2)

# roads: a dark edge under a muted grey-brown track
tracks = []
for line in open("art/renders/world_roads.txt").read().split("\n"):
    _, *points = line.split(" ")
    tracks.append([tuple((int(v) + HALF) / (2 * HALF) * OUT for v in p.split(",")) for p in points])
for color, width in (((74, 58, 42, 150), 17), ((150, 128, 98, 255), 11)):
    for xy in tracks:
        pen.line(xy, fill=color, width=width, joint="curve")
        for x, y in (xy[0], xy[-1]):
            pen.ellipse([x - width / 2, y - width / 2, x + width / 2, y + width / 2], fill=color)

# water: pale at the shore, deeper out, inside a thick ink line
SHORE, DEEP, INK = (132, 184, 190), (74, 134, 152), (46, 34, 26)
far = soft(kind == 1, 16)
paint = np.empty((OUT, OUT, 3), "float32")
paint[:] = SHORE
wash(paint, DEEP, ramp(far, 0.55, 0.98))
paint *= (1 + 0.025 * noise(60))[..., None]
gy, gxw = np.gradient(water)
from_shore = (water - 0.5) / np.maximum(np.hypot(gy, gxw), 0.012)  # px from the shore, + in the water
line = 1 - ramp(np.abs(from_shore + 1.5), 3.2, 5.2)
wash(paint, INK, line)
ripple = (1 - ramp(np.abs(from_shore - 16), 1.0, 2.4)) * (far > 0.6)  # one thin line that follows the coast
wash(paint, (58, 104, 122), ripple * 0.55)
alpha = np.maximum(ramp(water, 0.46, 0.54), line)

full = np.asarray(land).astype("float32")
wash(full, (222, 104, 44), ramp(lava, 0.45, 0.55))
wash(full, (70, 30, 18), (1 - ramp(np.abs(lava - 0.5), 0.10, 0.2)) * (lava > 0.3))
shade = ramp(soft(kind == 1, 4), 0, 1)
wash(full, (92, 78, 54), shade * 0.35)  # damp ground beside the water
full += (paint - full) * alpha[..., None]
land = Image.fromarray(np.clip(full, 0, 255).astype("uint8"))
sheet = Image.fromarray(np.dstack([np.clip(paint, 0, 255), alpha * 255]).astype("uint8"), "RGBA")

for r in range(4):
    for c in range(4):
        box = (c * TILE, r * TILE, (c + 1) * TILE, (r + 1) * TILE)
        land.crop(box).save(f"art/renders/land_{r}{c}.png")
        sheet.crop(box).save(f"art/renders/water_{r}{c}.png")
land.resize((1024, 1024), Image.LANCZOS).save("art/renders/land.png")
edge = np.concatenate([alpha[4], alpha[-5], alpha[:, 4], alpha[:, -5]])
assert edge.mean() > 0.95, "the sea should reach every edge of the map"
print("land and water tiles ok, water %.3f, sea at the edge %s" % (alpha.mean(), full[4, 4].astype(int)))

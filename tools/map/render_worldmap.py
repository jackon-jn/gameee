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

# ---- illustrated parchment version (same pixel mapping; only the outer 24 px get a border) ----
import math
from PIL import ImageFont
rng = np.random.default_rng(7)
INK = (58, 38, 24)
HALO = (238, 226, 194)

def noise(cells):  # smooth random field 0..1 with about `cells` cells across
    a = rng.random((cells, cells)).astype("float32")
    return np.asarray(Image.fromarray(a).resize((OUT, OUT), Image.BICUBIC)).clip(0, 1)

def grow(mask, px):  # dilate a bool mask by ~px pixels
    return np.asarray(Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.MaxFilter(2 * px + 1))) > 127

# 1. aged paper: blotches, fibres, tea stains, warm cast
p = img.copy()
p *= (0.90 + 0.16 * noise(5) + 0.08 * noise(16))[..., None]
fib = np.asarray(Image.fromarray((rng.random((OUT, OUT)) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.7))) / 255.0
p *= (0.96 + 0.08 * fib)[..., None]
yy, xx = np.mgrid[0:OUT, 0:OUT]
for _ in range(4):
    cx, cy, r = rng.uniform(100, OUT - 100), rng.uniform(100, OUT - 100), rng.uniform(60, 130)
    dd = np.hypot(xx - cx, yy - cy) / r
    ring = np.exp(-((dd - 1) ** 2) / 0.02) * 0.5 + np.exp(-(dd**2) / 1.2) * 0.5
    p *= (1 - 0.07 * ring)[..., None] * np.array([1, 0.97, 0.9])[None, None, :] ** ring[..., None]
p *= np.array([1.02, 0.98, 0.92])
base = Image.fromarray(np.clip(p, 0, 255).astype("uint8"))
# 2. inked water edges and lava crust
arr = np.asarray(base).copy()
for m, col in ((water, (44, 62, 76)), (lava, (70, 24, 12))):
    ring = grow(m, 1) & ~(m & ~grow(~m, 1))
    arr[ring] = col
im2 = Image.fromarray(arr)
d2 = ImageDraw.Draw(im2)
liquid = water | lava
# roads, with viaducts (double line + arch ticks) wherever they cross water or lava
for line in open("art/renders/world_roads.txt").read().split("\n"):
    w, *pts = line.split(" ")
    xy = [((int(q.split(",")[0]) + HALF) / (2 * HALF) * OUT, (int(q.split(",")[1]) + HALF) / (2 * HALF) * OUT) for q in pts]
    d2.line(xy, fill=(86, 56, 32), width=2, joint="curve")
    n = 0
    for (x0, y0), (x1, y1) in zip(xy, xy[1:]):
        L = math.hypot(x1 - x0, y1 - y0)
        if L < 1:
            continue
        ux, uy = (x1 - x0) / L, (y1 - y0) / L
        nx, ny = -uy, ux
        inl, prev = [], None
        for s in range(int(L) + 1):
            x, y = x0 + ux * s, y0 + uy * s
            ok = 0 <= int(x) < OUT and 0 <= int(y) < OUT and liquid[int(y), int(x)]
            inl.append((x, y, ok))
        i = 0
        while i < len(inl):
            if not inl[i][2]:
                i += 1
                continue
            j = i
            while j + 1 < len(inl) and inl[j + 1][2]:
                j += 1
            a, b = inl[max(i - 2, 0)], inl[min(j + 2, len(inl) - 1)]
            d2.line([(a[0], a[1]), (b[0], b[1])], fill=HALO, width=7)
            for sg in (-3, 3):
                d2.line([(a[0] + nx * sg, a[1] + ny * sg), (b[0] + nx * sg, b[1] + ny * sg)], fill=INK, width=1)
            for k in range(i, j + 1, 5):  # arch ticks hang under the deck
                x, y = inl[k][0], inl[k][1]
                d2.line([(x + nx * 3, y + ny * 3), (x + nx * 6 + ux * 1.5, y + ny * 6 + uy * 1.5)], fill=INK, width=1)
            i = j + 1

# 3. vignette (scorched edges), before crests so the heraldry stays clean
edge = np.minimum.reduce([xx, yy, OUT - 1 - xx, OUT - 1 - yy]) / 150.0
burn = np.clip(1 - edge, 0, 1) ** 1.6 * (0.55 + 0.9 * noise(9))
a3 = np.asarray(im2).astype(float)
a3 = a3 * (1 - 0.55 * burn[..., None]) + np.array([60, 36, 18]) * 0.55 * burn[..., None] * 0.6
im2 = Image.fromarray(np.clip(a3, 0, 255).astype("uint8"))

# 4. crests at realm centroids
SS = 4
def crest(kind_, accent):
    S = 56 * SS
    c = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    g = ImageDraw.Draw(c)
    k = SS * 1.0
    def P(x, y): return (S / 2 + x * k, S / 2 + y * k)
    sh = [P(-20, -26), P(20, -26), P(20, 2), P(14, 14), P(0, 26), P(-14, 14), P(-20, 2)]
    g.polygon(sh, fill=HALO + (255,), outline=INK + (255,), width=3 * SS // 2)
    g.line([P(-17, -23), P(17, -23), P(17, 2), P(12, 12), P(0, 23), P(-12, 12), P(-17, 2), P(-17, -23)], fill=INK + (255,), width=SS // 2 + 1)
    ink, ac = INK + (255,), accent + (255,)
    if kind_ == "book":
        for s in (-1, 1):
            g.polygon([P(s * 1, -8), P(s * 13, -11), P(s * 13, 8), P(s * 1, 11)], fill=ac, outline=ink)
            for ly in (-5, 0, 5):
                g.line([P(s * 4, ly - 2), P(s * 10, ly - 3.5)], fill=ink, width=SS // 2 + 1)
        g.line([P(0, -9), P(0, 12)], fill=ink, width=SS)
    elif kind_ == "sun":
        for i in range(12):
            t = i * math.pi / 6
            w = 0.16
            g.polygon([P(math.cos(t - w) * 8, math.sin(t - w) * 8), P(math.cos(t) * 16, math.sin(t) * 16), P(math.cos(t + w) * 8, math.sin(t + w) * 8)], fill=ac, outline=ink)
        g.ellipse([P(-7, -7), P(7, 7)], fill=ac, outline=ink, width=SS // 2 + 1)
    elif kind_ == "leaf":
        top = [(0, -17), (6, -10), (10, -2), (8, 6), (0, 13)]
        g.polygon([P(x, y) for x, y in top] + [P(-x, y) for x, y in reversed(top)], fill=ac, outline=ink)
        g.line([P(0, -15), P(0, 19)], fill=ink, width=SS)
        for y in (-8, -2, 4):
            g.line([P(0, y + 4), P(6, y - 1)], fill=ink, width=SS // 2 + 1)
            g.line([P(0, y + 4), P(-6, y - 1)], fill=ink, width=SS // 2 + 1)
    elif kind_ == "moon":
        g.ellipse([P(-12, -13), P(8, 7)], fill=ink)
        g.ellipse([P(-6, -16), P(12, 2)], fill=HALO + (255,))
        cx, cy = 8, 7
        st = [(cx + (7 if i % 2 == 0 else 3) * math.sin(i * math.pi / 5), cy - (7 if i % 2 == 0 else 3) * math.cos(i * math.pi / 5)) for i in range(10)]
        g.polygon([P(x, y) for x, y in st], fill=ac, outline=ink)
    else:  # flame
        fl = [(0, -18), (5, -9), (11, -1), (9, 9), (0, 15), (-9, 9), (-10, 0), (-5, -5), (-3, -12)]
        g.polygon([P(x, y) for x, y in fl], fill=ac, outline=ink)
        g.polygon([P(x, y) for x, y in [(0, 1), (4, 7), (0, 12), (-4, 7)]], fill=HALO + (255,), outline=ink)
    return c.resize((56, 56), Image.LANCZOS)

KINGS = [("me", "Dawn Meadow", "book", (222, 150, 40)), ("so", "Solarian Sanctum", "sun", (232, 190, 60)),
         ("sy", "Sylvana Concordat", "leaf", (70, 150, 80)), ("no", "Noctis Dominion", "moon", (130, 70, 180)),
         ("dr", "Draconic Hegemony", "flame", (210, 70, 30))]
font = ImageFont.truetype("C:/Windows/Fonts/georgiab.ttf", 13)
centres = {}
for code, name, kd, accent in KINGS:
    rr, cc = np.nonzero(realm == code)
    cx = int(np.clip((cc.mean() + 0.5) / N * OUT, 60, OUT - 60)); cy = int(np.clip((rr.mean() + 0.5) / N * OUT, 60, OUT - 70))
    centres[code] = (cx, cy)
    cr = crest(kd, accent)
    im2.paste(cr, (cx - 28, cy - 28), cr)
    ImageDraw.Draw(im2).text((cx, cy + 31), name, font=font, fill=INK, anchor="ma", stroke_width=2, stroke_fill=HALO)

# 5. compass rose (bottom-left) and double-line border inside the outer 24 px
g2 = ImageDraw.Draw(im2)
ccx, ccy, R = 86, OUT - 96, 40
g2.ellipse([ccx - R, ccy - R, ccx + R, ccy + R], outline=INK, width=1)
g2.ellipse([ccx - R + 6, ccy - R + 6, ccx + R - 6, ccy + R - 6], outline=INK, width=1)
for ang, ln, wd in [(0, R + 8, 7), (90, R + 8, 7), (180, R + 8, 7), (270, R + 8, 7), (45, R - 8, 5), (135, R - 8, 5), (225, R - 8, 5), (315, R - 8, 5)]:
    t = math.radians(ang - 90)
    tip = (ccx + math.cos(t) * ln, ccy + math.sin(t) * ln)
    l, r = (ccx + math.cos(t - 1.57) * wd * 0.6 + math.cos(t) * 5, ccy + math.sin(t - 1.57) * wd * 0.6 + math.sin(t) * 5), (ccx + math.cos(t + 1.57) * wd * 0.6 + math.cos(t) * 5, ccy + math.sin(t + 1.57) * wd * 0.6 + math.sin(t) * 5)
    g2.polygon([tip, l, (ccx, ccy)], fill=INK if ang in (0, 90) or ang in (45, 135) else HALO, outline=INK)
    g2.polygon([tip, r, (ccx, ccy)], fill=HALO if ang in (0, 90) or ang in (45, 135) else INK, outline=INK)
g2.text((ccx, ccy - R - 10), "N", font=font, fill=INK, anchor="ms", stroke_width=2, stroke_fill=HALO)
for inset, wd in ((7, 2), (13, 1)):
    g2.rectangle([inset, inset, OUT - 1 - inset, OUT - 1 - inset], outline=INK, width=wd)
for ix, iy in ((7, 7), (OUT - 8, 7), (7, OUT - 8), (OUT - 8, OUT - 8)):
    g2.ellipse([ix - 5, iy - 5, ix + 5, iy + 5], fill=HALO, outline=INK)
im2.save("art/renders/WorldMapParchment.png")

# self-check
plain = np.asarray(Image.open("art/renders/worldmap.png").convert("RGB")).astype(float)
pa = np.asarray(im2).astype(float)
assert np.abs(pa - plain).mean() > 4, "parchment too close to plain map"
for code, (cx, cy) in centres.items():
    assert np.abs(pa[cy, cx] - paper).sum() > 12, "crest centre looks like plain paper: " + code
print("parchment ok", im2.size, "diff %.1f" % np.abs(pa - plain).mean(), centres)

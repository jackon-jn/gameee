# Draws the held map's own art: 16 small coloured icons (8x2 cells of 128 px, order = NAMES), the ornate sheet frame
# (512 px, 9-slice, corners 96 px), one bead of its inner line, and the soft puff of blank paper over unfound land.
# Run: python3 tools/map/render_map_ui.py   -> art/renders/{map_icons,map_frame,map_bead,map_puff}.png
import math

import numpy as np
from PIL import Image, ImageDraw

NAMES = "town castle ruin tree mine shrine well fall seal flag way hub boss blank compass you".split()
S = 4  # drawn this many times larger, then scaled down
INK = (48, 32, 22, 255)
RED, STONE, PALE, WOOD, GOLD = (178, 62, 40), (168, 158, 140), (232, 216, 180), (128, 84, 48), (214, 160, 62)
GREEN, BLUE, DARK, TEAL = (106, 142, 66), (110, 172, 194), (52, 44, 42), (74, 150, 156)


class Pen:
    def __init__(self, w, h=None):
        self.im = Image.new("RGBA", (w * S, (h or w) * S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def pts(self, p):
        return [(x * S, y * S) for x, y in p]

    def line(self, p, color=INK, w=4.5):
        self.d.line(self.pts(p), fill=color, width=round(w * S), joint="curve")
        for x, y in (p[0], p[-1]):
            self.dot(x, y, w / 2, color)

    def dot(self, x, y, r, color):
        self.d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=color)

    def disc(self, x, y, r, color, w=4.5):
        self.dot(x, y, r + w / 2, INK)
        self.dot(x, y, r - w / 2, color)

    def poly(self, p, color, w=4.5):
        self.d.polygon(self.pts(p), fill=color)
        self.line([*p, p[0]], w=w)

    def box(self, x0, y0, x1, y1, color, w=4.5):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], color, w)

    def out(self):
        return self.im.resize((self.im.width // S, self.im.height // S), Image.LANCZOS)


def arch(p, x0, x1, top, base, color):
    c, r = (x0 + x1) / 2, (x1 - x0) / 2
    ring = [(c - r * math.cos(a), top + r - r * math.sin(a)) for a in np.linspace(0, math.pi, 24)]
    p.poly([(x0, base), *ring, (x1, base)], color)


def icon(name):
    p = Pen(128)
    if name == "town":
        p.box(84, 26, 96, 50, STONE)
        p.box(28, 62, 100, 106, PALE)
        p.poly([(16, 66), (40, 28), (88, 28), (112, 66)], RED)
        for y in (41, 53):
            p.line([(36 - (y - 41) * 0.6, y), (92 + (y - 41) * 0.6, y)], (120, 36, 24, 255), 3)
        p.box(56, 78, 74, 106, WOOD)
        p.box(83, 76, 93, 88, GOLD, 3)
        p.box(36, 76, 46, 88, GOLD, 3)
    elif name == "castle":
        p.box(34, 60, 94, 106, PALE)
        for x in (18, 84):
            p.box(x, 46, x + 26, 106, STONE)
            p.poly([(x - 4, 48), (x + 13, 20), (x + 30, 48)], (70, 96, 140))
        p.poly([(48, 60), (48, 50), (56, 50), (56, 56), (72, 56), (72, 50), (80, 50), (80, 60)], STONE)
        arch(p, 52, 76, 74, 106, DARK)
    elif name == "ruin":
        p.box(18, 98, 110, 110, STONE)
        for x, top in ((26, 40), (56, 62), (86, 34)):
            p.poly([(x, 98), (x, top + 8), (x + 7, top), (x + 11, top + 7), (x + 16, top + 2), (x + 16, 98)], PALE)
            p.line([(x + 8, top + 18), (x + 8, 90)], (150, 136, 108, 255), 3)
        p.box(78, 24, 110, 34, STONE)
    elif name == "tree":
        p.poly([(56, 110), (59, 76), (69, 76), (72, 110)], WOOD)
        for x, y, r in ((40, 62, 22), (88, 62, 22), (64, 42, 27)):
            p.disc(x, y, r, GOLD)
        for x, y, r in ((42, 60, 17), (86, 60, 17), (64, 46, 22), (64, 64, 14)):
            p.dot(x, y, r, GOLD)
        for x, y in ((56, 34), (36, 54), (80, 54), (68, 54)):
            p.dot(x, y, 5, (244, 208, 116))
    elif name == "mine":
        p.poly([(12, 108), (34, 56), (50, 62), (68, 24), (90, 60), (116, 108)], STONE)
        p.line([(68, 34), (78, 58), (90, 72)], (120, 110, 98, 255), 4)
        arch(p, 44, 84, 66, 108, DARK)
        p.line([(44, 74), (84, 74)], WOOD, 6)
    elif name == "shrine":
        p.box(26, 98, 102, 108, STONE)
        for x in (34, 82):
            p.box(x, 56, x + 12, 98, PALE)
        p.poly([(18, 56), (64, 24), (110, 56)], TEAL)
        p.disc(64, 78, 9, GOLD, 4)
    elif name == "well":
        p.poly([(22, 44), (64, 18), (106, 44)], RED)
        p.box(32, 44, 40, 82, WOOD)
        p.box(88, 44, 96, 82, WOOD)
        p.line([(64, 44), (64, 66)], w=3)
        p.poly([(26, 78), (102, 78), (96, 110), (32, 110)], STONE)
        p.poly([(34, 78), (94, 78), (88, 86), (40, 86)], BLUE, 3)
    elif name == "fall":
        p.poly([(16, 34), (112, 34), (104, 106), (24, 106)], STONE)
        p.poly([(46, 30), (82, 30), (86, 100), (42, 100)], BLUE)
        for x in (56, 64, 72):
            p.line([(x, 42), (x, 88)], (226, 240, 240, 255), 3)
        for x in (38, 54, 74, 90):
            p.disc(x, 102, 10, (226, 240, 240), 4)
    elif name == "seal":  # a gate
        p.box(20, 36, 40, 108, STONE)
        p.box(88, 36, 108, 108, STONE)
        p.box(12, 22, 116, 38, STONE)
        for x in (52, 64, 76):
            p.line([(x, 42), (x, 106)], w=4)
        p.line([(42, 70), (86, 70)], w=4)
    elif name == "flag":
        p.line([(38, 18), (38, 112)], INK, 9)
        p.line([(38, 20), (38, 110)], WOOD, 4)
        p.poly([(42, 24), (104, 34), (84, 50), (104, 68), (42, 66)], RED)
    elif name in ("way", "hub"):
        if name == "hub":
            p.disc(64, 64, 54, GOLD)
            p.disc(64, 64, 43, (56, 84, 92))
        else:
            p.poly([(24, 110), (36, 94), (92, 94), (104, 110)], STONE)
        top, base = (24, 104) if name == "hub" else (12, 94)
        mid = (top + base) / 2
        p.poly([(64, top), (84, mid - 8), (76, base), (52, base), (44, mid - 8)], TEAL)
        p.d.polygon(p.pts([(64, top + 6), (64, base - 3), (54, base - 3), (48, mid - 7)]), fill=(156, 214, 208))
    elif name == "boss":
        p.disc(64, 64, 54, RED)
        p.disc(64, 56, 30, PALE)
        p.box(50, 76, 78, 96, PALE)
        p.d.rectangle([52 * S, 66 * S, 76 * S, 82 * S], fill=PALE)
        for x in (53, 75):
            p.dot(x, 58, 8, INK)
        p.poly([(64, 66), (68, 74), (60, 74)], INK, 1)
        for x in (59, 69):
            p.line([(x, 84), (x, 94)], w=3)
    elif name == "blank":
        p.box(18, 30, 110, 98, (196, 172, 130), 4)
        for x in (32, 52, 72):
            p.line([(x, 82), (x + 26, 48)], (120, 92, 60, 255), 4)
    elif name == "compass":
        p.disc(64, 72, 44, PALE, 3)
        for k in range(8):
            a = math.pi / 4 * k
            long, wide = (52, 11) if k % 2 == 0 else (32, 8)
            tip = (64 + math.sin(a) * long, 72 - math.cos(a) * long)
            for side, color in ((-1, INK), (1, (190, 150, 90))):
                b = a + side * math.pi / 4
                p.poly([(64, 72), tip, (64 + math.sin(b) * wide, 72 - math.cos(b) * wide)], color, 2)
        p.line([(56, 15), (56, 2), (72, 15), (72, 2)], w=4)
    elif name == "you":  # the pointer turns, the face is laid over the pale disc
        p.poly([(64, 1), (82, 30), (46, 30)], RED)
        p.disc(64, 68, 44, RED)
        p.disc(64, 68, 38, PALE, 3)
    return p.out()


sheet = Image.new("RGBA", (1024, 256), (0, 0, 0, 0))
for i, name in enumerate(NAMES):
    sheet.paste(icon(name), (i % 8 * 128, i // 8 * 128))
sheet.save("art/renders/map_icons.png")

# the frame: a worn dark rim, two ink lines and a rosette in each corner
W = 512
p = Pen(W)
rng = np.random.default_rng(3)
for inset, w in ((16, 3.2), (24, 1.8)):
    p.line([(inset, inset), (W - inset, inset), (W - inset, W - inset), (inset, W - inset), (inset, inset)], w=w)
for cx in (0, 1):
    for cy in (0, 1):
        at = lambda x, y: (W - x if cx else x, W - y if cy else y)
        for a, b in (((40, 40), (92, 40)), ((40, 40), (40, 92))):
            p.line([at(*a), at(*b)], w=1.8)
        for i in range(3):
            for x, y in ((62 + i * 12, 32), (32, 62 + i * 12)):
                p.dot(*at(x, y), 2.4, INK)
        c = at(32, 32)
        square = [at(32, 14), at(50, 32), at(32, 50), at(14, 32)]
        p.poly(square, (*PALE, 255), 2.6)
        p.disc(*c, 9, PALE, 2.6)
        p.dot(*c, 3.6, INK)
lines = np.asarray(p.out()).astype("float32")
edge = np.minimum.outer(np.arange(W), np.arange(W))
edge = np.minimum(edge, edge[::-1, ::-1])
edge = np.minimum(edge, np.minimum.outer(np.arange(W)[::-1], np.arange(W)))
rim = np.clip(1 - edge / 30, 0, 1) ** 1.7 * 0.62
a = lines[..., 3] / 255
alpha = a + rim * (1 - a)
rgb = (lines[..., :3] * a[..., None] + np.array((104, 66, 34)) * (rim * (1 - a))[..., None]) / np.maximum(alpha, 1e-4)[..., None]
Image.fromarray(np.dstack([rgb, alpha * 255]).astype("uint8"), "RGBA").save("art/renders/map_frame.png")

p = Pen(32)
p.d.rectangle([0, 0, 32 * S, 32 * S], fill=INK)
p.dot(16, 16, 9, PALE)
p.out().save("art/renders/map_bead.png")

# the puff: solid tan to about 0.37 of its width, a ragged soft edge, faint hatching
P = 256
y, x = (np.mgrid[0:P, 0:P] + 0.5) / P - 0.5
angle = np.arctan2(y, x)
ragged = sum(rng.uniform(0.004, 0.009) * np.sin(k * angle + rng.uniform(0, 6.3)) for k in (3, 5, 8, 11, 17))
t = np.clip((0.485 - np.hypot(x, y) + ragged * 1.0 - 0.02) / 0.1, 0, 1)
solid = t * t * (3 - 2 * t)
hatch = Image.new("L", (P * S, P * S), 0)
pen = ImageDraw.Draw(hatch)
for _ in range(9):
    hx, hy, long = rng.uniform(50, 206), rng.uniform(50, 206), rng.uniform(16, 42)
    pen.line([((hx - long / 2) * S, (hy + long / 2) * S), ((hx + long / 2) * S, (hy - long / 2) * S)], fill=52, width=7)
hatch = np.asarray(hatch.resize((P, P), Image.LANCZOS)).astype("float32")[..., None] / 255
tan = np.ones((P, P, 3)) * 255 * (1 - hatch * np.array((0.45, 0.55, 0.7)))  # white: the client tints it
Image.fromarray(np.dstack([tan, solid * 255]).astype("uint8"), "RGBA").save("art/renders/map_puff.png")
assert solid[P // 2, int(P * 0.14)] > 0.97, "the puff must cover its whole cell"
print("icons, frame, bead and puff ok")

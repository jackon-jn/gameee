"""Paints the tome menu's own art (parchment page, vines, ink plate, cloth cover, icons). Procedural, seeded, own work.

Run: python3 tools/book/paint_tome.py  ->  art/renders/tome_{page,plate,cover,torn,sheet}.png
Upload the PNGs, then put their ids in src/client/Systems/Intro/TomeArt.luau.
"""

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "art" / "renders"
S = 3  # supersampling of every drawn line
INK = (92, 62, 38)
GOLD = (222, 172, 92)
rng = np.random.default_rng(22)


def fbm(w, h, cell, octs=5):
    total, weight, a = np.zeros((h, w), np.float32), 0.0, 1.0
    for o in range(octs):
        c = max(cell >> o, 2)
        g = rng.random((h // c + 3, w // c + 3)).astype(np.float32)
        total += a * np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC))
        weight += a
        a *= 0.5
    return np.clip((total / weight - 0.5) * 2.4 + 0.5, 0, 1)


def smooth(points, steps=14):
    """Catmull-Rom curve through the points."""
    p = [points[0], *points, points[-1]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = (np.array(q, float) for q in p[i - 1 : i + 3])
        for t in np.linspace(0, 1, steps, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    out.append(np.array(points[-1], float))
    return out


class Canvas:
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
        s.d = ImageDraw.Draw(s.im)

    def line(s, pts, col, width=2.0, curve=False, taper=False):
        pts = smooth(pts) if curve else [np.array(p, float) for p in pts]
        n = max(len(pts) - 1, 1)
        for i in range(len(pts) - 1):
            k = 1 - 0.75 * i / n if taper else 1
            w = max(1, round(width * S * k))
            s.d.line([tuple(pts[i] * S), tuple(pts[i + 1] * S)], fill=col, width=w)
            r = w / 2
            x, y = pts[i + 1] * S
            s.d.ellipse([x - r, y - r, x + r, y + r], fill=col)

    def sketch(s, pts, col=INK, width=2.4, gaps=0.0):
        """A hand-drawn stroke: smoothed, a little shaky, pressed harder in the middle, sometimes lifted."""
        pts = smooth(pts)
        phase = rng.random(4) * 6.3
        n = len(pts) - 1
        for i in range(n):
            if gaps and math.sin(i * 0.33 + phase[0]) > 1 - gaps:
                continue
            j = [
                p + np.array([math.sin(k * 0.5 + phase[1]), math.cos(k * 0.43 + phase[2])]) * 0.9
                for k, p in ((i, pts[i]), (i + 1, pts[i + 1]))
            ]
            w = width * (0.65 + 0.35 * math.sin(math.pi * (i + 0.5) / n))
            s.line(j, col, w)

    def poly(s, pts, col):
        s.d.polygon([(x * S, y * S) for x, y in pts], fill=col)

    def disc(s, x, y, r, col):
        s.d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=col)

    def ring(s, x, y, r, col, width):
        s.d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], outline=col, width=round(width * S))

    def diamond(s, x, y, r, col):
        s.poly([(x - r, y), (x, y - r), (x + r, y), (x, y + r)], col)

    def done(s):
        return s.im.resize((s.w, s.h), Image.LANCZOS)


def leaf_shape(x, y, angle, length, width):
    dx, dy = math.cos(angle), math.sin(angle)
    side = []
    for sign in (1, -1):
        edge = []
        for t in np.linspace(0, 1, 12):
            w = math.sin(math.pi * t**0.8) * width / 2 * sign
            edge.append((x + dx * length * t - dy * w, y + dy * length * t + dx * w))
        side += edge if sign == 1 else edge[::-1]
    return side


def sprig(c, ox, oy, size, stem, fill, rim, flower=None):
    """A vine for a top-left corner: one arm runs right, one down, leaves on both sides, a curl at each tip."""
    k = size / 200
    arms = [
        [(4, 6), (50, 16), (100, 34), (150, 30), (176, 42), (186, 34), (180, 27)],
        [(4, 6), (14, 52), (32, 100), (28, 150), (40, 176), (32, 186), (25, 180)],
    ]
    for a, arm in enumerate(arms):
        pts = [(ox + x * k, oy + y * k) for x, y in arm]
        curve = smooth(pts)
        c.line(pts, stem, 4.2 * k, curve=True, taper=True)
        for i, at in enumerate((0.12, 0.26, 0.38, 0.5, 0.62, 0.73)):
            n = int(at * (len(curve) - 1))
            p, q = curve[n], curve[n + 1]
            way = math.atan2(q[1] - p[1], q[0] - p[0])
            turn = (0.85 if (i + a) % 2 else -0.85) + rng.uniform(-0.15, 0.15)
            length = (38 - i * 1.8) * k
            shape = leaf_shape(p[0], p[1], way + turn, length, length * 0.52)
            c.poly(shape, rim)
            inner = leaf_shape(
                p[0] + math.cos(way + turn) * 2.4 * k, p[1] + math.sin(way + turn) * 2.4 * k,
                way + turn, length - 5 * k, length * 0.52 - 4 * k,
            )
            c.poly(inner, fill)
            tip = (p[0] + math.cos(way + turn) * length * 0.8, p[1] + math.sin(way + turn) * length * 0.8)
            c.line([p, tip], rim, 1.3 * k)
    if flower:
        for i in range(8):
            a = i * math.pi / 4
            c.poly(leaf_shape(ox + 20 * k, oy + 20 * k, a, 26 * k, 14 * k), rim)
            c.poly(leaf_shape(ox + 20 * k, oy + 20 * k, a, 22 * k, 9 * k), flower)
        c.disc(ox + 20 * k, oy + 20 * k, 7 * k, rim)


def corners(im):
    """Draws the top-left quarter's art in all four corners."""
    out = im.copy()
    for flip in ((Image.FLIP_LEFT_RIGHT,), (Image.FLIP_TOP_BOTTOM,), (Image.FLIP_LEFT_RIGHT, Image.FLIP_TOP_BOTTOM)):
        m = im
        for f in flip:
            m = m.transpose(f)
        out = Image.alpha_composite(out, m)
    return out


def parchment(w, h):
    stain, fine = fbm(w, h, 260, 4), fbm(w, h, 24, 4)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rim = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) / 90
    rim = np.exp(-rim * 1.4)
    dark = 0.13 * np.clip(stain * 1.7 - 0.75, 0, 1) + 0.04 * fine + 0.2 * rim * (0.6 + 0.7 * stain)
    base = np.array([216, 184, 137], np.float32)
    img = base[None, None] * (1 - dark[..., None] * np.array([0.8, 1.05, 1.3], np.float32))  # brown stains, not olive
    img += rng.normal(0, 1.8, (h, w, 1))
    return np.clip(img, 0, 255).astype(np.uint8), stain, xx, yy


def page():
    """The left page; its spine side is on the right, where the paper dips into the gutter."""
    w, h = 820, 1024
    rgb, _, xx, yy = parchment(w, h)
    gutter = np.exp(-(w - xx) / 34)
    light = np.exp(-(((w - xx) - 120) / 70) ** 2) * 0.05
    rgb = np.clip(rgb * (1 - 0.5 * gutter + light)[..., None], 0, 255).astype(np.uint8)
    top = 6 + 14 * np.exp(-(w - xx) / 40) - 6 * np.exp(-(((w - xx) - 170) / 110) ** 2)
    alpha = np.clip(yy - top, 0, 1) * np.clip(h - 1 - yy, 0, 1) * np.clip(xx, 0, 1)
    im = Image.fromarray(np.dstack([rgb, (alpha * 255).astype(np.uint8)]), "RGBA")
    c = Canvas(w, h)
    for inset, width, col in ((34, 2.2, (150, 104, 62, 210)), (42, 1.3, (150, 104, 62, 150))):
        r = 26 if inset == 34 else 22
        a, b, x2, y2 = inset, inset, w - inset - 8, h - inset
        for x, y, start in ((a, b, 0), (x2, b, 90), (x2, y2, 180), (a, y2, 270)):
            c.d.arc([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], start, start + 90, col, round(width * S))
        c.line([(a + r, b), (x2 - r, b)], col, width)
        c.line([(a + r, y2), (x2 - r, y2)], col, width)
        c.line([(a, b + r), (a, y2 - r)], col, width)
        c.line([(x2, b + r), (x2, y2 - r)], col, width)
    for x in (42, w - 50):
        for y in (42, h - 42):
            c.diamond(x, y, 7, (150, 98, 48, 255))
    return Image.alpha_composite(im, c.done())


def torn():
    """A ragged paper rim laid over the portrait's edge; clear in the middle and fading out at its outer side."""
    w, h = 820, 1024
    rgb, _, xx, yy = parchment(w, h)
    d = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    # fine teeth on a slow wander, along both sides at once
    rag = 30 + 16 * (fbm(w, h, 90, 3) - 0.5) + 22 * (fbm(w, h, 16, 2) - 0.5)
    alpha = np.clip((rag - d) / 1.4 + 0.5, 0, 1)
    burnt = np.clip(1 - (rag - d) / 9, 0, 1) * 0.42
    out = rgb * 1.02 * (1 - burnt)[..., None]
    alpha *= np.clip(d / 14, 0, 1)
    return Image.fromarray(np.dstack([np.clip(out, 0, 255).astype(np.uint8), (alpha * 255).astype(np.uint8)]), "RGBA")


def arch(c, cx, top, half, bottom, col, width):
    """A round-topped window."""
    c.d.arc([(cx - half) * S, top * S, (cx + half) * S, (top + half * 2) * S], 180, 360, col, round(width * S))
    c.line([(cx - half, top + half), (cx - half, bottom), (cx + half, bottom), (cx + half, top + half)], col, width)


def tree(c, x, y, k):
    blobs = []
    for i in range(10):
        a = math.pi * (0.92 + i * 1.16 / 9)
        r = (62 if i % 2 else 50) * k
        blobs.append((x + math.cos(a) * r * 1.15, y - 92 * k + math.sin(a) * r * 0.95))
    blobs = [(x - 52 * k, y - 78 * k), *blobs, (x + 54 * k, y - 78 * k), (x + 20 * k, y - 66 * k), (x - 14 * k, y - 70 * k), (x - 52 * k, y - 78 * k)]
    c.sketch(blobs, gaps=0.05)
    c.sketch([(x - 26 * k, y - 112 * k), (x - 6 * k, y - 122 * k), (x + 12 * k, y - 110 * k)], width=1.8)
    c.sketch([(x + 4 * k, y - 92 * k), (x + 22 * k, y - 98 * k), (x + 36 * k, y - 86 * k)], width=1.8)
    c.sketch([(x - 7 * k, y - 68 * k), (x - 5 * k, y - 30 * k), (x - 12 * k, y)])
    c.sketch([(x + 8 * k, y - 66 * k), (x + 6 * k, y - 30 * k), (x + 14 * k, y - 2 * k)])
    c.sketch([(x - 5 * k, y - 48 * k), (x - 24 * k, y - 68 * k)], width=1.8)


def tuft(c, x, y, k=1.0):
    for dx, dy in ((-11, -11), (-3, -18), (6, -15), (13, -8)):
        c.sketch([(x, y), (x + dx * 0.4 * k, y + dy * 0.6 * k), (x + dx * k, y + dy * k)], width=1.8)


def plate():
    """Plate I: the great tower over the meadows, a waterfall, the road and a Waystone."""
    w, h = 720, 860
    c = Canvas(w, h)
    arch(c, 360, 14, 340, 838, (*INK, 215), 2.4)
    arch(c, 360, 24, 330, 829, (*INK, 150), 1.4)
    for x, y in ((360, 18), (20, 834), (700, 834)):
        c.diamond(x, y, 7, (*INK, 255))
    # the tower
    for x in (-1, 1):
        c.sketch([(360 + x * 44, 178), (360 + x * 47, 260), (360 + x * 54, 350), (360 + x * 68, 432)])
        c.sketch([(360 + x * 60, 158), (360 + x * 56, 172), (360 + x * 44, 180)])
        c.sketch([(360 + x * 60, 158), (360 + x * 60, 138)])
    c.sketch([(300, 158), (360, 166), (420, 158)])
    c.sketch([(300, 138), (360, 146), (420, 138)])
    for x in (316, 338, 360, 382, 404):
        c.sketch([(x, 142), (x, 160)], width=1.7)
    c.sketch([(308, 134), (334, 98), (360, 46)])
    c.sketch([(412, 134), (386, 98), (360, 46)])
    c.sketch([(360, 46), (360, 28)], width=1.8)
    for y, half in ((236, 46), (312, 51), (384, 60)):
        c.sketch([(360 - half, y), (360, y + 9), (360 + half, y)], width=1.9, gaps=0.12)
    for x, y in ((360, 214), (350, 286), (372, 360)):
        c.sketch([(x - 7, y), (x - 7, y - 16), (x, y - 25), (x + 7, y - 16), (x + 7, y)], width=2)
    for i in range(17):  # shade on the right side
        y = 188 + i * 14
        c.sketch([(388 + i * 0.4, y + 9), (402 + i * 1.1, y)], width=1.3)
    for x, y in ((330, 262), (336, 336), (324, 404), (344, 420)):
        c.sketch([(x, y), (x + 14, y + 1), (x + 14, y + 8)], width=1.4)
    # far ridges and birds
    c.sketch([(44, 414), (92, 372), (128, 392), (176, 338), (222, 384), (262, 372), (298, 404)], gaps=0.08)
    c.sketch([(430, 404), (470, 366), (506, 388), (566, 322), (612, 372), (642, 360), (676, 400)], gaps=0.08)
    for a, b in (((176, 338), (190, 392)), ((566, 322), (584, 384)), ((92, 372), (102, 402))):
        c.sketch([a, ((a[0] + b[0]) / 2 - 6, (a[1] + b[1]) / 2), b], width=1.5)
    for x, y in ((196, 232), (232, 206), (520, 220)):
        c.sketch([(x - 13, y - 5), (x - 5, y - 8), (x, y), (x + 5, y - 8), (x + 13, y - 5)], width=1.8)
    # the cliff under the tower and its waterfall
    c.sketch([(210, 470), (250, 442), (300, 432), (420, 432), (470, 446), (516, 474)])
    c.sketch([(210, 470), (216, 510), (206, 548), (214, 580)])
    c.sketch([(516, 474), (508, 512), (518, 548), (508, 584)])
    for x in (326, 342, 360, 378, 394):
        c.sketch([(x, 438), (x - 3, 490), (x + 2, 536), (x - 1, 578)], width=1.9, gaps=0.14)
    for x, y in ((252, 484), (272, 520), (444, 492), (470, 532), (246, 552)):
        c.sketch([(x, y), (x + 18, y + 3), (x + 20, y + 15)], width=1.6)
    c.sketch([(296, 588), (318, 574), (336, 586), (358, 574), (380, 587), (402, 575), (426, 590)], width=2)
    tree(c, 128, 600, 1.12)
    tree(c, 604, 592, 1.25)
    tree(c, 500, 566, 0.6)
    # the river and the road
    c.sketch([(330, 596), (300, 624), (338, 654), (296, 690), (214, 720), (150, 762), (128, 822)], gaps=0.06)
    c.sketch([(404, 596), (392, 628), (420, 656), (384, 700), (316, 736), (262, 776), (248, 822)], gaps=0.06)
    for x, y in ((344, 628), (366, 676), (300, 722), (222, 764), (188, 800)):
        c.sketch([(x - 14, y), (x, y - 3), (x + 14, y)], width=1.5)
    # the Waystone
    c.sketch([(486, 786), (490, 700), (500, 634), (524, 612), (552, 628), (562, 700), (568, 786)], width=2.8)
    c.sketch([(552, 628), (570, 640), (582, 706), (588, 778), (568, 786)], width=2.2)
    c.sketch([(462, 790), (520, 799), (610, 788)])
    c.ring(526, 672, 15, (*INK, 255), 2)
    c.diamond(526, 672, 6, (*INK, 255))
    c.sketch([(526, 692), (526, 744)], width=2)
    c.sketch([(514, 714), (526, 726), (538, 714)], width=2)
    for i in range(8):
        c.sketch([(568, 660 + i * 14), (580, 652 + i * 14)], width=1.3)
    for x, y, k in ((92, 690, 1), (446, 740, 1.1), (636, 700, 1), (340, 800, 1.1), (76, 806, 1), (640, 808, 1.1), (444, 640, 0.8)):
        tuft(c, x, y, k)
    return c.done()


def cover():
    """The front board: green cloth, gold double frame, sprigs, and our emblem (the tower in a compass)."""
    w, h = 880, 1200
    cloth = fbm(w, h, 220, 4)
    yy, xx = np.mgrid[0:h, 0:w]
    weave = (np.sin(xx * 1.9) + np.sin(yy * 1.9)) * 0.012
    tone = 0.92 + 0.14 * cloth + weave + rng.normal(0, 0.018, (h, w))
    base = np.clip(np.array([46, 68, 54], np.float32) * tone[..., None], 0, 255).astype(np.uint8)
    im = Image.fromarray(np.dstack([base, np.full((h, w), 255, np.uint8)]), "RGBA")
    c = Canvas(w, h)
    for inset, width in ((44, 4.4), (57, 1.8)):
        c.d.rectangle([inset * S, inset * S, (w - inset) * S, (h - inset) * S], outline=GOLD, width=round(width * S))
    for x, y in ((w / 2, 44), (w / 2, h - 44), (44, h / 2), (w - 44, h / 2)):
        c.diamond(x, y, 8, GOLD)
    cx, cy, r = w / 2, 420, 205
    c.ring(cx, cy, r, GOLD, 5)
    c.ring(cx, cy, r - 14, GOLD, 1.8)
    for i in range(8):  # the rose behind the ring
        a = i * math.pi / 4 - math.pi / 2
        reach, wide = (r + 56, 21) if i % 2 == 0 else (r + 26, 13)
        tip = (cx + math.cos(a) * reach, cy + math.sin(a) * reach)
        b1 = (cx + math.cos(a) * (r + 4) - math.sin(a) * wide, cy + math.sin(a) * (r + 4) + math.cos(a) * wide)
        b2 = (cx + math.cos(a) * (r + 4) + math.sin(a) * wide, cy + math.sin(a) * (r + 4) - math.cos(a) * wide)
        mid = (cx + math.cos(a) * (r + 4), cy + math.sin(a) * (r + 4))
        c.line([b1, tip, b2], GOLD, 3)
        c.poly([mid, tip, b2], GOLD)
    inside = Canvas(w, h)
    g = inside
    for sx in (-1, 1):
        g.line([(cx + sx * 30, 330), (cx + sx * 33, 440), (cx + sx * 46, 540)], GOLD, 5, curve=True)
        g.line([(cx + sx * 43, 296), (cx + sx * 43, 314), (cx + sx * 30, 330)], GOLD, 4.4)
        g.line([(cx + sx * 40, 294), (cx, 232)], GOLD, 4.4)
    g.line([(cx - 43, 296), (cx + 43, 296)], GOLD, 4.4)
    g.line([(cx - 43, 314), (cx + 43, 314)], GOLD, 2.4)
    for y in (386, 462):
        g.line([(cx - 33, y), (cx + 33, y)], GOLD, 2)
    g.poly([(cx - 9, 366), (cx - 9, 348), (cx, 336), (cx + 9, 348), (cx + 9, 366)], GOLD)
    g.poly([(cx - 9, 440), (cx - 9, 422), (cx, 410), (cx + 9, 422), (cx + 9, 440)], GOLD)
    for x in range(int(cx) + 6, int(cx) + 260, 7):  # engraved shade over the right half of the hills
        g.line([(x, 640), (x + 84, 536)], GOLD, 1.3)
    hills = [(cx - 220, 548), (cx - 120, 506), (cx - 46, 540), (cx + 46, 540), (cx + 130, 500), (cx + 220, 546)]
    g.line(hills, GOLD, 4.4, curve=True)
    g.line([(cx - 190, 590), (cx - 60, 566), (cx + 60, 594), (cx + 190, 566)], GOLD, 2.4, curve=True)
    for k in range(5):
        g.disc(cx + (-132, -96, 104, 140, -70)[k], (330, 268, 282, 356, 392)[k], (5, 3.4, 4.4, 3, 2.6)[k], GOLD)
    g.d.arc([(cx - 150) * S, 372 * S, (cx - 102) * S, 420 * S], 60, 300, GOLD, 4 * S)
    mask = Image.new("L", (w * S, h * S), 0)
    ImageDraw.Draw(mask).ellipse([(cx - r + 17) * S, (cy - r + 17) * S, (cx + r - 17) * S, (cy + r - 17) * S], fill=255)
    g.im.putalpha(ImageChops.multiply(g.im.getchannel("A"), mask))
    c.im = Image.alpha_composite(c.im, g.im)
    c.d = ImageDraw.Draw(c.im)
    for half, y in ((170, 720), (118, 734), (64, 748)):
        c.line([(cx - half, y), (cx + half, y)], GOLD, 2)
    for y in (800, 1050):  # the title goes between these two (text, set by TomeSet)
        for sx in (-1, 1):
            c.line([(cx + sx * 26, y), (cx + sx * 262, y)], GOLD, 2.6)
        c.diamond(cx, y, 11, GOLD)
    art = c.done()
    q = Canvas(w, h)
    sprig(q, 74, 74, 176, (178, 140, 74), (112, 112, 58), GOLD, flower=(150, 128, 66))
    art = Image.alpha_composite(art, corners(q.done()))
    dent = art.getchannel("A").filter(ImageFilter.GaussianBlur(2.2))  # pressed into the cloth
    shadow = Image.new("RGBA", (w, h), (14, 22, 17, 0))
    shadow.putalpha(ImageChops.offset(dent, 2, 3).point(lambda v: int(v * 0.65)))
    whole = Image.alpha_composite(Image.alpha_composite(im, shadow), art)
    return whole.resize((751, 1024), Image.LANCZOS)  # Roblox keeps at most 1024 px


def sheet():
    """1024 px sheet: vine (0,0,512), gold corner (512,0,256), leaf/curl/ring/scrap, and white icons to tint."""
    out = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))

    def put(c, x, y):
        out.paste(c.done(), (x, y))

    c = Canvas(512, 512)
    sprig(c, 46, 46, 430, (84, 78, 40), (88, 108, 56), (54, 70, 34))
    put(c, 0, 0)

    c = Canvas(256, 256)
    c.poly([(0, 0), (256, 0), (0, 256)], (166, 112, 44))
    c.poly([(5, 5), (242, 5), (5, 242)], (228, 178, 96))
    c.poly([(5, 5), (226, 5), (5, 226)], (214, 160, 78))
    c.disc(56, 56, 14, (150, 98, 38))
    c.disc(54, 54, 11, (244, 204, 130))
    put(c, 512, 0)

    c = Canvas(128, 128)
    c.poly(leaf_shape(12, 64, 0, 104, 52), (54, 78, 38))
    c.poly(leaf_shape(18, 64, 0, 92, 42), (108, 140, 70))
    c.line([(12, 64), (104, 64)], (54, 78, 38), 3)
    put(c, 768, 0)
    c = Canvas(128, 128)  # curl
    c.line([(64 + math.cos(t) * t * 5.2, 64 + math.sin(t) * t * 5.2) for t in np.linspace(0.6, 10, 90)], (96, 122, 62), 5)
    put(c, 896, 0)
    c = Canvas(128, 128)  # scrap of paper
    c.poly([(14, 34), (58, 18), (112, 30), (104, 74), (114, 104), (62, 110), (22, 98), (28, 64)], (196, 164, 114))
    c.poly([(20, 38), (58, 23), (106, 34), (98, 74), (106, 99), (62, 104), (28, 94), (34, 64)], (232, 208, 160))
    for y in (50, 66, 82):
        c.line([(44, y), (90, y - 3)], (150, 116, 74), 3)
    put(c, 768, 128)
    c = Canvas(256, 256)  # ring of light
    for i in range(12):
        c.ring(128, 128, 120 - i * 2, (255, 222, 140, int(255 * math.sin(math.pi * (i + 1) / 13))), 2.4)
    put(c, 512, 256)

    white = (255, 255, 255)
    c = Canvas(128, 128)  # body
    c.disc(64, 27, 15, white)
    c.d.rounded_rectangle([40 * S, 46 * S, 88 * S, 84 * S], 6 * S, fill=white)
    c.d.rounded_rectangle([24 * S, 46 * S, 37 * S, 82 * S], 5 * S, fill=white)
    c.d.rounded_rectangle([91 * S, 46 * S, 104 * S, 82 * S], 5 * S, fill=white)
    c.d.rounded_rectangle([42 * S, 82 * S, 62 * S, 116 * S], 4 * S, fill=white)
    c.d.rounded_rectangle([66 * S, 82 * S, 86 * S, 116 * S], 4 * S, fill=white)
    put(c, 0, 512)
    c = Canvas(128, 128)  # face
    c.disc(64, 64, 48, white)
    clear = (0, 0, 0, 0)
    c.disc(47, 52, 7, clear)
    c.disc(81, 52, 7, clear)
    c.d.arc([36 * S, 38 * S, 92 * S, 94 * S], 25, 155, clear, 8 * S)
    put(c, 128, 512)
    c = Canvas(128, 128)  # hair
    c.d.ellipse([22 * S, 14 * S, 106 * S, 106 * S], fill=white)
    c.d.rounded_rectangle([22 * S, 58 * S, 106 * S, 104 * S], 14 * S, fill=white)
    c.poly([(38, 62), (58, 56), (76, 42), (90, 62), (89, 86), (78, 103), (64, 108), (50, 103), (39, 86)], clear)
    put(c, 256, 512)
    c = Canvas(128, 128)  # shirt
    c.poly([(44, 20), (12, 40), (26, 64), (36, 58), (36, 110), (92, 110), (92, 58), (102, 64), (116, 40), (84, 20)], white)
    c.disc(64, 18, 15, clear)
    put(c, 384, 512)
    c = Canvas(128, 128)  # bloodline: a drop with a star cut out
    drop = [(64, 8), (78, 36), (96, 60), (100, 82), (88, 106), (64, 118), (40, 106), (28, 82), (32, 60), (50, 36), (64, 8)]
    c.poly([tuple(p) for p in smooth(drop)], white)
    star = []
    for i in range(8):
        r = 24 if i % 2 == 0 else 8
        star.append((64 + math.sin(i * math.pi / 4) * r, 80 - math.cos(i * math.pi / 4) * r))
    c.poly(star, clear)
    put(c, 512, 512)
    # clear pixels keep the colour of the paint next to them, so scaled edges do not go dark
    a = np.asarray(out).copy()
    a[512:640][a[512:640][..., 3] == 0] = (255, 255, 255, 0)
    return Image.fromarray(a, "RGBA")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for paint in (page, torn, plate, cover, sheet):
        im = paint()
        a = np.asarray(im)
        assert im.mode == "RGBA" and max(im.size) <= 1024, paint.__name__
        assert a[a[..., 3] > 200][:, :3].std() > 4 or paint is sheet, f"flat {paint.__name__}"
        im.save(OUT / f"tome_{paint.__name__}.png")
        print(paint.__name__, im.size)

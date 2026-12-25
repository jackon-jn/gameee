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
    blobs = crown(x, y, k)
    blobs.append(blobs[0])
    c.sketch(blobs, gaps=0.05)
    c.sketch([(x - 26 * k, y - 112 * k), (x - 6 * k, y - 122 * k), (x + 12 * k, y - 110 * k)], width=1.8)
    c.sketch([(x + 4 * k, y - 92 * k), (x + 22 * k, y - 98 * k), (x + 36 * k, y - 86 * k)], width=1.8)
    c.sketch([(x - 7 * k, y - 68 * k), (x - 5 * k, y - 30 * k), (x - 12 * k, y)])
    c.sketch([(x + 8 * k, y - 66 * k), (x + 6 * k, y - 30 * k), (x + 14 * k, y - 2 * k)])
    c.sketch([(x - 5 * k, y - 48 * k), (x - 24 * k, y - 68 * k)], width=1.8)


def tuft(c, x, y, k=1.0):
    for dx, dy in ((-11, -11), (-3, -18), (6, -15), (13, -8)):
        c.sketch([(x, y), (x + dx * 0.4 * k, y + dy * 0.6 * k), (x + dx * k, y + dy * k)], width=1.8)


PAPER = np.array([216, 184, 137], np.float64)
PLATE_W, PLATE_H = 720, 860


def dens(col):
    """Pigment density that turns the paper into this colour when laid on it once."""
    return -np.log(np.clip(np.array(col, float) / PAPER, 0.04, 1.0))


def box(a, b):
    p = np.pad(a, ((0, 0), (b + 1, b)), "edge")
    cs = np.cumsum(p, axis=1, dtype=np.float64)
    return (cs[:, 2 * b + 1 :] - cs[:, : -(2 * b + 1)]) / (2 * b + 1)


def blur(a, r):
    """Soft blur of a 2D float array (three box passes, both ways)."""
    b = max(1, int(r * 0.8))
    for _ in range(3):
        a = box(box(a, b).T, b).T
    return a


def shape(draw, soft=0.7):
    im = Image.new("L", (PLATE_W, PLATE_H), 0)
    draw(ImageDraw.Draw(im))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(soft)), np.float64) / 255


def ridge(base, amp):
    xs = np.arange(PLATE_W)
    p = rng.random(3) * 6.3
    return base + amp * (0.6 * np.sin(xs / 95 + p[0]) + 0.3 * np.sin(xs / 41 + p[1]) + 0.12 * np.sin(xs / 17 + p[2]))


def wash(D, M, target, pool=0.35):
    """Lays a wash over the mask, replacing what was under it; the pigment pools darker along its rim."""
    rim = np.clip(M - blur(M, 3.5), 0, 1) * 3
    t = target * (1 + pool * rim)[..., None]
    return D * (1 - M)[..., None] + M[..., None] * t


def crown(x, y, k):
    blobs = []
    for i in range(10):
        a = math.pi * (0.92 + i * 1.16 / 9)
        r = (62 if i % 2 else 50) * k
        blobs.append((x + math.cos(a) * r * 1.15, y - 92 * k + math.sin(a) * r * 0.95))
    return [(x - 52 * k, y - 78 * k), *blobs, (x + 54 * k, y - 78 * k), (x + 20 * k, y - 66 * k), (x - 14 * k, y - 70 * k)]


def plate():
    """Plate I as a watercolour on parchment; its own random stream, so the other pictures stay as they were."""
    global rng
    outer, rng = rng, np.random.default_rng(31)
    try:
        return watercolour()
    finally:
        rng = outer
        outer.bit_generator.advance(131 * 4)  # the old ink plate drew 131 strokes of 4 numbers; keeps cover and sheet byte-identical


def watercolour():
    w, h = PLATE_W, PLATE_H
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    grain = fbm(w, h, 5, 3).astype(np.float64)
    patchy = fbm(w, h, 120, 4).astype(np.float64)
    D = np.zeros((h, w, 3))
    ink = Canvas(w, h)
    gouache = Canvas(w, h)

    # sky: warm cream at the horizon to muted teal at the top, lifted into clouds
    t = np.clip((500 - yy) / 460, 0, 1) ** 1.15
    sky = dens((98, 148, 150))[None, None] * (0.95 * t)[..., None] + dens((236, 192, 118))[None, None] * (0.32 * (1 - t))[..., None]
    sky *= (0.8 + 0.4 * patchy)[..., None]
    clouds = shape(lambda d: [d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=255) for cx, cy, rx, ry in (
        (150, 150, 70, 26), (205, 132, 56, 30), (250, 158, 60, 22), (120, 168, 52, 16),
        (470, 112, 64, 24), (520, 98, 48, 26), (560, 124, 56, 20),
        (300, 290, 80, 20), (360, 276, 50, 22), (590, 300, 70, 18), (80, 330, 60, 16))], 2)
    lift = np.clip(blur(clouds, 4) + (fbm(w, h, 28, 3) - 0.5) * 0.5 * (blur(clouds, 14) > 0.05), 0, 1)
    pool = np.clip(blur(lift, 2) - blur(lift, 9), 0, 1)  # the pigment gathers just outside each bloom
    sky = sky * (1 - 0.72 * lift)[..., None] * (1 + 1.6 * pool)[..., None]
    D += sky

    far, mid, near = ridge(478, 26), ridge(528, 22), ridge(584, 20)
    meadow = ridge(640, 14)

    def hill(line, col, conc, fade=140):
        M = np.clip(yy - line[None] + 0.5, 0, 1)
        k = conc * (0.7 + 0.4 * np.clip((yy - line[None]) / fade, 0, 1)) * (0.88 + 0.24 * patchy)
        return M, dens(col)[None, None] * k[..., None]

    M, T = hill(far, (128, 164, 166), 0.62)
    D = wash(D, M, T)

    # the distant tower and its spire, pale in the haze
    def tower(d):
        d.polygon([(322, 540), (333, 250), (387, 250), (398, 540)], fill=255)
        d.polygon([(326, 250), (394, 250), (390, 226), (330, 226)], fill=255)
        d.polygon([(334, 226), (386, 226), (360, 110)], fill=255)
        d.polygon([(268, 520), (276, 340), (320, 340), (326, 520)], fill=255)
        d.polygon([(270, 340), (298, 282), (326, 340)], fill=255)
        d.polygon([(396, 520), (402, 366), (444, 366), (452, 520)], fill=255)
        d.polygon([(398, 366), (423, 318), (448, 366)], fill=255)

    M = shape(tower)
    D = wash(D, M, dens((120, 140, 158))[None, None] * (0.8 * (0.85 + 0.3 * np.clip((yy - 200) / 280, 0, 1)))[..., None])
    D = D * (1 - 0.42 * np.exp(-(((yy - 470) / 34) ** 2)))[..., None]  # haze over the ridge

    M, T = hill(mid, (104, 150, 126), 0.78)
    D = wash(D, M, T)
    M, T = hill(near, (88, 132, 76), 0.92)
    D = wash(D, M, T)
    # the meadow, gold patches in the green
    M, _ = hill(meadow, (0, 0, 0), 1)
    gold = np.clip((fbm(w, h, 70, 3).astype(np.float64) - 0.45) * 3, 0, 1)[..., None]
    meadow_col = dens((98, 134, 66))[None, None] * (1 - gold) + dens((178, 156, 76))[None, None] * gold
    fall = 0.8 + 0.5 * np.clip((yy - 640) / 200, 0, 1)
    D = wash(D, M, meadow_col * (fall * (0.85 + 0.3 * patchy))[..., None])

    # the road winds from the foot of the tower to the front edge
    cy = np.array([505, 545, 590, 650, 720, 790, 860.0])
    cx = np.array([362, 342, 392, 330, 404, 350, 376.0])
    ys = np.arange(505, 861)
    px, hw = np.interp(ys, cy, cx), 4 + (ys - 505) * 0.16
    px = np.convolve(np.pad(px, 8, "edge"), np.ones(17) / 17, "valid")
    left, right = list(zip(px - hw, ys)), list(zip(px + hw, ys))
    road = shape(lambda d: d.polygon(left + right[::-1], fill=255), 1.0)
    road_col = dens((214, 184, 120))[None, None] * (0.72 * (0.8 + 0.4 * grain))[..., None]
    D = wash(D, road * np.clip((yy - 500) / 20, 0, 1), road_col, 0.5)
    for i in range(3):  # ruts
        ink.sketch([(px[j] - hw[j] * (0.4 - i * 0.4), ys[j]) for j in range(40 + i * 17, len(ys) - 20, 6)], col=(120, 92, 56, 110), width=1.2, gaps=0.2)

    # the ruined arch, a pillar and a broken ring
    def ruin(d):
        d.pieslice([153, 532, 277, 656], 180, 262, fill=255)
        d.pieslice([177, 556, 253, 632], 180, 262, fill=0)
        d.rectangle([153, 594, 177, 668], fill=255)
        d.rectangle([253, 626, 277, 668], fill=255)
        d.polygon([(140, 668), (292, 668), (284, 678), (148, 678)], fill=255)
        d.polygon([(300, 656), (326, 652), (330, 670), (304, 672)], fill=255)
    M = shape(ruin)
    shade = np.clip((xx - 200) / 70, 0, 1) * 0.35
    D = wash(D, M, dens((158, 146, 126))[None, None] * ((0.95 + shade) * (0.85 + 0.3 * grain))[..., None])

    # trees: a painted crown a little off its ink outline, as washes do
    def treeline(x, y, k):
        trunk = shape(lambda d: d.polygon([(x - 9 * k, y), (x - 6 * k, y - 80 * k), (x + 8 * k, y - 80 * k), (x + 14 * k, y)], fill=255))
        D_ = wash(D, trunk, dens((92, 64, 44))[None, None] * 0.95)
        pts = [(px_ + 3 * k, py_ + 2 * k) for px_, py_ in crown(x, y, k)]
        M_ = shape(lambda d: d.polygon(pts, fill=255))
        v = np.clip((yy - (y - 150 * k)) / (90 * k), 0, 1)[..., None]
        col = dens((112, 156, 80))[None, None] * (1 - v) + dens((54, 100, 66))[None, None] * v
        D_ = wash(D_, M_, col * (0.95 + 0.25 * (grain - 0.5))[..., None], 0.55)
        rng_ = np.random.default_rng(int(x * 7 + y))
        dabs = shape(lambda d: [d.ellipse([a - r, b - r, a + r, b + r], fill=255) for a, b, r in zip(
            x + (rng_.random(26) - 0.5) * 110 * k, y - 92 * k + (rng_.random(26) - 0.3) * 70 * k, (3 + rng_.random(26) * 5) * k)], 0.6)
        D_ = D_ + (dabs * M_)[..., None] * dens((40, 78, 52))[None, None] * 0.45
        hi = shape(lambda d: d.ellipse([x - 36 * k, y - 140 * k, x + 4 * k, y - 112 * k], fill=255), 5) * M_
        return D_ * (1 - 0.35 * hi)[..., None]

    for x, y, k in ((276, 566, 0.26), (452, 552, 0.28), (506, 556, 0.22), (548, 604, 0.62), (660, 596, 0.5), (70, 664, 1.0), (606, 668, 1.2)):
        D = treeline(x, y, k)
        tree(ink, x, y, k) if k > 0.4 else ink.sketch(crown(x, y, k) + [crown(x, y, k)[0]], width=1.1, gaps=0.05)

    # grass: darker blades across the front, pooled in the hollows
    blades = Canvas(w, h)
    for _ in range(420):
        x, y = rng.uniform(10, w - 10), rng.uniform(660, h - 10)
        k = 0.6 + (y - 660) / 190
        blades.line([(x, y), (x + rng.uniform(-3, 3) * k, y - 9 * k)], (60, 98, 52, int(rng.uniform(70, 140))), 1.1)
    # flowers
    keep = road < 0.2
    for _ in range(190):
        x, y = rng.uniform(16, w - 16), rng.uniform(690, h - 18)
        if not keep[int(y), int(x)] or (x - 360) ** 2 / 340 ** 2 + max(0, y - 700) ** 2 / 150 ** 2 > 1.4:
            continue
        k = 0.7 + (y - 690) / 150
        petal = [(242, 230, 196), (222, 176, 76), (182, 88, 54), (232, 214, 150), (124, 168, 176)][int(rng.integers(5))]
        gouache.line([(x, y + 12 * k), (x + rng.uniform(-3, 3), y)], (68, 104, 56, 255), 1.4)
        for a in range(5):
            ang = a * 1.2566 + rng.uniform(0, 1)
            gouache.disc(x + math.cos(ang) * 3.2 * k, y + math.sin(ang) * 3.2 * k, 2.6 * k, (*petal, 255))
            gouache.disc(x + math.cos(ang) * 3.2 * k, y + math.sin(ang) * 3.2 * k, 1.9 * k, (*(int(v * 0.92) for v in petal), 255))
        gouache.disc(x, y, 1.7 * k, (196, 142, 48, 255))
    for x, y in ((196, 232), (232, 206), (520, 220)):
        ink.sketch([(x - 13, y - 5), (x - 5, y - 8), (x, y), (x + 5, y - 8), (x + 13, y - 5)], width=1.8)

    # ink: ridges, the tower, the arch, the road's edges, tufts
    for line in (far, mid, near, meadow):
        ink.sketch([(x, float(line[x])) for x in range(0, w, 45)] + [(w - 1, float(line[-1]))], width=1.7, gaps=0.1)
    for pts in ([(322, 520), (333, 250), (326, 250), (330, 226), (360, 110), (390, 226), (394, 250), (387, 250), (398, 490)], [(268, 486), (276, 340), (270, 340), (298, 282), (326, 340), (320, 340), (326, 486)], [(396, 486), (402, 366), (398, 366), (423, 318), (448, 366), (444, 366), (452, 486)]):
        ink.sketch(pts, width=1.6)
    for y in (260, 338, 418):
        ink.sketch([(338, y), (360, y + 6), (382, y)], width=1.2, gaps=0.1)
    for x, y in ((360, 306), (348, 380), (372, 384), (298, 420), (424, 430)):
        ink.sketch([(x - 5, y), (x - 5, y - 12), (x, y - 18), (x + 5, y - 12), (x + 5, y)], width=1.2)
    ink.sketch([(360, 110), (360, 90)], width=1.4)
    ink.sketch([(352, 226), (360, 190), (368, 226)], width=1.1)
    ink.sketch([(153, 668), (153, 594)] + [(215 - math.cos(a) * 62, 594 - math.sin(a) * 62) for a in np.linspace(0.1, 1.42, 7)], width=2.1)
    ink.sketch([(177, 668), (177, 594)] + [(215 - math.cos(a) * 38, 594 - math.sin(a) * 38) for a in np.linspace(0.0, 1.42, 6)], width=1.8)
    ink.sketch([(215 - math.cos(1.42) * 62, 594 - math.sin(1.42) * 62), (215 - math.cos(1.42) * 38, 594 - math.sin(1.42) * 38)], width=1.6)
    ink.sketch([(253, 668), (253, 626), (258, 622), (270, 628), (277, 624), (277, 668)], width=2)
    ink.sketch([(140, 669), (292, 669)], width=2.2)
    ink.sketch([(300, 656), (326, 652), (330, 670)], width=1.6)
    for x, y in ((161, 612), (160, 640), (262, 646), (176, 560), (196, 541), (166, 580)):
        ink.sketch([(x, y), (x + 9, y + 1), (x + 9, y + 6)], width=1.1)
    ink.sketch(list(zip(px - hw + 0, ys))[::5], width=1.5, gaps=0.12)
    ink.sketch(list(zip(px + hw + 0, ys))[::5], width=1.5, gaps=0.12)
    for x, y, k in ((72, 760, 1), (250, 790, 1.1), (470, 760, 1.1), (640, 790, 1), (560, 740, 0.8), (180, 730, 0.8)):
        tuft(ink, x, y, k)

    # the page: absorbance to colour and alpha over parchment, with paper grain and a ragged unpainted rim
    D *= (0.82 + 0.36 * grain)[..., None]
    T = np.exp(-D)
    a = 1 - T.min(axis=2)
    C = PAPER * np.clip((T - (1 - a)[..., None]) / np.maximum(a, 1e-3)[..., None], 0, 1)
    arch_shape = shape(lambda d: (d.pieslice([20, 14, 700, 694], 180, 360, fill=255), d.rectangle([20, 354, 700, 838], fill=255)), 0)
    edge = np.clip((blur(arch_shape, 22) - 0.5) * 7 + (fbm(w, h, 30, 4) - 0.5) * 3.4 + (fbm(w, h, 6, 2) - 0.5) * 1.6, 0, 1)
    wet = np.clip(edge * 1.0, 0, 1)
    A = np.clip(a * wet, 0, 1)
    base = Image.fromarray(np.dstack([np.clip(C, 0, 255), A * 255]).astype(np.uint8), "RGBA")
    top = Image.alpha_composite(Image.alpha_composite(base, blades.done()), gouache.done())
    ink_im = ink.done()
    ink_im.putalpha(ink_im.getchannel("A").point(lambda v: int(v * 0.84)))
    out = Image.alpha_composite(top, ink_im)
    out.putalpha(ImageChops.multiply(out.getchannel("A"), Image.fromarray((np.clip(edge * 1.6, 0, 1) * 255).astype(np.uint8))))
    return out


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

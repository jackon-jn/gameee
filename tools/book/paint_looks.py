"""Paints the character creator's faces (eyes, mouths, marks) and classic shirt and trousers detail overlays. Procedural, own work.

Run: python3 tools/book/paint_looks.py [--sheet]
  -> art/renders/look_{eyes,mouth,mark}_<Id>.png (512 px, transparent, decals for a blocky head's face)
  -> art/renders/look_{shirt,trousers}_<Id>.png (585x559 classic clothing templates, see-through detail only)
  --sheet also writes art/renders/look_sheet.png, a contact sheet to judge them by.
Upload the PNGs, then put their ids in src/shared/Looks.luau.
"""

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from paint_tome import OUT, S, Canvas, smooth

INK = (30, 24, 28)
WHITE = (255, 255, 255)
LEATHER, GOLD, LINEN = (74, 52, 36), (201, 164, 92), (216, 204, 176)

# ---------------------------------------------------------------- faces

K = 1.3  # eye features are drawn 1.3 times the size they are designed in, so they read at 60 px


def stroke(c, pts, width, col=INK, ends=0.35, curve=True):
    """A brush stroke, thickest in the middle."""
    pts = smooth(pts) if curve else [np.array(p, float) for p in pts]
    dense = []
    for a, b in zip(pts, pts[1:]):
        n = max(int(np.hypot(*(b - a)) * 2), 1)
        dense += [a + (b - a) * i / n for i in range(n)]
    dense.append(pts[-1])
    for i, p in enumerate(dense):
        r = width / 2 * (ends + (1 - ends) * math.sin(math.pi * (i + 0.5) / len(dense)))
        c.disc(p[0], p[1], max(r, 0.4), col)


def clipped(c, draw, poly):
    """Runs draw(canvas) on a fresh layer and keeps only what lies inside the polygon."""
    layer = Canvas(c.w, c.h)
    draw(layer)
    mask = Image.new("L", layer.im.size, 0)
    ImageDraw.Draw(mask).polygon([(x * S, y * S) for x, y in poly], fill=255)
    layer.im.putalpha(ImageChops.multiply(layer.im.getchannel("A"), mask))
    c.im = Image.alpha_composite(c.im, layer.im)
    c.d = ImageDraw.Draw(c.im)


def finish_face(ink, lit=None):
    """Ink under a light halo so it survives dark skin; the white glints go on last."""
    art = ink.done()
    a = art.getchannel("A")
    halo = a.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(1.2)).point(lambda v: int(v * 0.42))
    out = Image.alpha_composite(Image.merge("RGBA", (*Image.new("RGB", art.size, WHITE).split(), halo)), art)
    return Image.alpha_composite(out, lit.done()) if lit else out


def arc_pts(u0, u1, f, n=9):
    return [(u, f(u)) for u in np.linspace(u0, u1, n)]


def eyes(kind):
    ink, lit = Canvas(512, 512), Canvas(512, 512)
    for side in (-1, 1):  # -1: image left; out points away from the nose
        out = side
        cx, cy = 256 + side * 72, 215

        def X(u, v):
            return (cx + out * u * K, cy + v * K)

        def st(pts, w, **kw):
            stroke(ink, pts, w * K, **kw)

        def P(pts):
            return [X(u, v) for u, v in pts]

        def blob(rx, ry, u=0, v=0):
            ink.d.ellipse([(cx + out * u * K - rx * K) * S, (cy + (v - ry) * K) * S, (cx + out * u * K + rx * K) * S, (cy + (v + ry) * K) * S], fill=INK)

        def glint(u, v, r):
            lit.disc(*X(u, v), r * K, (*WHITE, 240))

        def brow(pts, width):
            st(P(pts), width)

        if kind == "Calm":
            blob(17, 21, 0, 3)
            glint(-5, -5, 5.5), glint(6, 9, 2.4)
            st(P(arc_pts(-31, 37, lambda u: -17 + 11 * (u / 34) ** 2 - 3)), 5.5, ends=0.5)
            st(P([(35, -17), (44, -24)]), 3.4, curve=False)
            brow([(-36, -50), (-10, -59), (18, -60), (38, -51)], 8)
        elif kind == "Bright":
            blob(24, 26, 0, 2)
            glint(-8, -9, 8.5), glint(8, 10, 3.6)
            st(P(arc_pts(-28, 34, lambda u: -26 + 9 * (u / 31) ** 2)), 4.2, ends=0.5)
            for u, v, e in ((30, -22, (40, -31)), (34, -14, (45, -19)), (-26, -23, (-33, -30))):
                st(P([(u, v), e]), 3, curve=False)
            brow([(-34, -60), (-6, -76), (22, -74), (40, -58)], 7)
        elif kind == "Keen":
            poly = P(arc_pts(-34, 38, lambda u: -3 - 15 * max(1 - (u / 36) ** 2, 0) ** 0.6 + 0.12 * u, 13) + arc_pts(38, -34, lambda u: -3 + 11 * max(1 - (u / 36) ** 2, 0) ** 0.8 + 0.12 * u, 13))
            ink.poly(poly, INK)
            glint(-12, -9, 3.6)
            st(P([(-32, -4), (-38, -6)]), 3.6, curve=False)
            brow([(-38, -44), (0, -53), (40, -60)], 10)
        elif kind == "Soft":
            blob(21, 22, 0, 4)
            glint(-6, -4, 8), glint(8, 11, 3)
            st(P(arc_pts(-28, 30, lambda u: -19 + 7 * (u / 29) ** 2)), 3.6, ends=0.4)
            st(P(arc_pts(-17, 17, lambda u: 29 - 5 * (u / 17) ** 2)), 2.8, ends=0.2)
            brow([(-36, -68), (-8, -63), (18, -56), (38, -48)], 6)
        elif kind == "Sly":
            lid = -3  # flat lid, a little low
            clipped(ink, lambda g: g.d.ellipse([(cx - 22 * K) * S, (cy - 18 * K) * S, (cx + 22 * K) * S, (cy + 22 * K) * S], fill=INK), [(cx - 60, cy + lid * K), (cx + 60, cy + lid * K), (cx + 60, cy + 90), (cx - 60, cy + 90)])
            st(P([(-33, 1), (0, -4), (36, -2)]), 8, ends=0.6)
            glint(-6, 4, 3.4)
            if side == -1:
                brow([(-36, -58), (-6, -78), (24, -78), (40, -64)], 7)
            else:
                brow([(-36, -46), (0, -50), (38, -58)], 9)
        elif kind == "Weary":
            clipped(ink, lambda g: g.d.ellipse([(cx - 18 * K) * S, (cy - 14 * K) * S, (cx + 18 * K) * S, (cy + 24 * K) * S], fill=INK), [X(-40, -9), X(40, 8), X(40, 60), X(-40, 60)])
            st(P([(-31, -9), (0, -2), (35, 8)]), 6, ends=0.5)
            glint(-4, 8, 3.2)
            for v, k in ((27, 1), (35, 0.6)):
                st(P(arc_pts(-24, 24, lambda u: v - 3 + 6 * (u / 24) ** 2 * k, 7)), 2.8, ends=0.2)
            brow([(-36, -60), (0, -58), (38, -42)], 7)
        elif kind == "Fierce":
            clipped(ink, lambda g: g.d.ellipse([(cx - 18 * K) * S, (cy - 20 * K) * S, (cx + 18 * K) * S, (cy + 20 * K) * S], fill=INK), [X(-40, -2), X(40, -26), X(40, 60), X(-40, 60)])
            st(P([(-32, -3), (0, -12), (36, -23)]), 8, ends=0.55, curve=False)
            glint(-4, 3, 3)
            brow([(-38, -34), (0, -54), (42, -68)], 12)
        elif kind == "Closed":
            st(P(arc_pts(-33, 33, lambda u: -6 + 17 * (1 - (u / 33) ** 2), 11)), 8, ends=0.5)
            for u, v, e in ((22, 6, (30, 17)), (12, 9, (16, 21)), (30, 0, (40, 8))):
                st(P([(u, v), e]), 3, curve=False)
            brow([(-36, -50), (-6, -59), (22, -58), (38, -48)], 7)
        else:
            raise ValueError(kind)
    return finish_face(ink, lit)


def mouth(kind):
    ink, lit = Canvas(512, 512), Canvas(512, 512)
    cx, cy = 256, 348

    def P(pts):
        return [(cx + u, cy + v) for u, v in pts]

    if kind == "Level":
        stroke(ink, P([(-33, 1), (0, 3), (33, 1)]), 9)
    elif kind == "Smile":
        stroke(ink, P(arc_pts(-46, 46, lambda u: 16 - 22 * (u / 46) ** 2)), 9)
        for s in (-1, 1):
            stroke(ink, P([(s * 48, -6), (s * 54, -15)]), 4.6, curve=False)
    elif kind == "Grin":
        poly = P(arc_pts(-60, 60, lambda u: -8 + 3 * (u / 60) ** 2, 9) + arc_pts(60, -60, lambda u: -8 + 40 * max(1 - (u / 60) ** 2, 0) ** 0.7, 13))
        ink.poly(poly, INK)
        clipped(lit, lambda g: g.poly(P([(-62, -9), (62, -9), (62, 5), (-62, 5)]), (250, 246, 236, 255)), poly)
        stroke(ink, P([(-64, -12), (-70, -20)]), 4, curve=False)
        stroke(ink, P([(64, -12), (70, -20)]), 4, curve=False)
        stroke(ink, P([(0, -9), (0, 5)]), 2.4, curve=False)
    elif kind == "Smirk":
        stroke(ink, P([(-34, 8), (-2, 10), (26, 2), (46, -12)]), 9)
        stroke(ink, P([(48, -10), (54, -16)]), 4.8, curve=False)
    elif kind == "Frown":
        stroke(ink, P(arc_pts(-40, 40, lambda u: 12 - 20 * (1 - (u / 40) ** 2), 9)), 9)
        for s in (-1, 1):
            stroke(ink, P([(s * 41, 12), (s * 45, 5)]), 4.6, curve=False)
    elif kind == "Open":
        ink.d.ellipse([(cx - 21) * S, (cy - 27) * S, (cx + 21) * S, (cy + 27) * S], fill=INK)
        clipped(lit, lambda g: g.d.ellipse([(cx - 14) * S, (cy + 2) * S, (cx + 14) * S, (cy + 25) * S], fill=(170, 74, 74, 255)), [(cx - 21, cy + 3), (cx + 21, cy + 3), (cx + 21, cy + 27), (cx - 21, cy + 27)])
        lit.disc(cx - 7, cy - 14, 3.2, (*WHITE, 230))
    else:
        raise ValueError(kind)
    return finish_face(ink, lit)


def scar(c, pts, width=8.5):
    """A pale raised scar: dark rim, light core."""
    stroke(c, pts, width + 3.4, (140, 66, 66, 150), ends=0.5)
    stroke(c, pts, width, (244, 204, 192, 255), ends=0.5)


def mark(kind):
    ink = Canvas(512, 512)
    r = np.random.default_rng(5)
    if kind == "Freckles":
        spots = [(x, y) for x, y, n in ((178, 278, 12), (334, 278, 12), (256, 262, 7)) for x, y in zip(x + r.normal(0, 22, n), y + r.normal(0, 9, n))]
        for x, y in spots:
            ink.disc(x, y, r.uniform(3.6, 6.2), (112, 66, 40, 245))
        art = ink.done().filter(ImageFilter.GaussianBlur(0.8))
        a = art.getchannel("A")
        halo = a.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1)).point(lambda v: int(v * 0.42))
        return Image.alpha_composite(Image.merge("RGBA", (*Image.new("RGB", art.size, WHITE).split(), halo)), art)
    if kind == "BrowScar":
        scar(ink, [(154, 122), (176, 158), (196, 196)])
        for t in (0.3, 0.62):
            x, y = 154 + 42 * t, 122 + 74 * t
            stroke(ink, [(x - 9, y - 6), (x + 9, y + 6)], 3.4, (140, 66, 66, 220), curve=False)
    elif kind == "CheekScar":
        scar(ink, [(302, 250), (336, 286), (368, 322)])
        for t in (0.34, 0.68):
            x, y = 302 + 66 * t, 250 + 72 * t
            stroke(ink, [(x - 9, y + 9), (x + 9, y - 9)], 3.6, (244, 204, 192, 255), curve=False)
    elif kind == "WarPaint":
        for s in (-1, 1):
            for dy in (0, 21):
                stroke(ink, [(256 + s * 128, 248 + dy), (256 + s * 88, 262 + dy), (256 + s * 54, 258 + dy)], 11, (58, 140, 138, 240), ends=0.3)
    elif kind == "Stitches":
        stroke(ink, [(132, 268), (160, 284), (196, 292), (226, 308)], 5, INK)
        for i, t in enumerate(np.linspace(0.08, 0.95, 6)):
            x, y = 132 + 94 * t, 268 + 40 * math.sin(t * 1.5) * 1.0
            stroke(ink, [(x - 3, y - 14), (x + 3, y + 14)], 5, INK, curve=False)
    else:
        raise ValueError(kind)
    return finish_face(ink)


# ---------------------------------------------------------------- clothing templates

TORSO = {"R": (165, 74, 64, 128), "F": (231, 74, 128, 128), "L": (361, 74, 64, 128), "B": (427, 74, 128, 128)}
TTOP, TBOT = (231, 8, 128, 64), (231, 204, 128, 64)
LIMBS = (  # right limb: left, back, right, front; left limb: front, left, back, right
    (19, 85, 151, 217, 289, 485),
    (308, 374, 440, 506, 289, 485),
)
LEG = {"RL": (19, 355, 64, 128), "RB": (85, 355, 64, 128), "RR": (151, 355, 64, 128), "RF": (217, 355, 64, 128),
       "LF": (308, 355, 64, 128), "LL": (374, 355, 64, 128), "LB": (440, 355, 64, 128), "LR": (506, 355, 64, 128)}
LTOP, LBOT = ((217, 289, 64, 64), (308, 289, 64, 64)), ((217, 485, 64, 64), (308, 485, 64, 64))


class Cloth:
    """Five layers (soft and crisp shade, soft and crisp light, solid), mixed at the end and cut to the template's regions."""

    def __init__(s, regions):
        s.regions = regions
        s.layers = {k: Canvas(585, 559) for k in ("sd", "sl", "d", "l", "o")}

    def dark(s, pts, a=0.2, w=2.0, soft=False, curve=False):
        s.layers["sd" if soft else "d"].line(pts, (0, 0, 0, int(a * 255)), w, curve=curve)

    def light(s, pts, a=0.12, w=2.0, soft=False, curve=False):
        s.layers["sl" if soft else "l"].line(pts, (255, 255, 255, int(a * 255)), w, curve=curve)

    def solid(s, pts, col, w=2.0, curve=False):
        s.layers["o"].line(pts, (*col, 255), w, curve=curve)

    def fill(s, pts, col, layer="o"):
        s.layers[layer].poly(pts, col)

    def dots(s, pts, col, r, layer="o"):
        for x, y in pts:
            s.layers[layer].disc(x, y, r, col)

    def done(s):
        out = Image.new("RGBA", (585, 559), (0, 0, 0, 0))
        for k, blur in (("sd", 2.2), ("sl", 2.2), ("d", 0.5), ("l", 0.5), ("o", 0)):
            im = s.layers[k].done()
            out = Image.alpha_composite(out, im.filter(ImageFilter.GaussianBlur(blur)) if blur else im)
        mask = Image.new("L", out.size, 0)
        for x, y, w, h in s.regions:
            ImageDraw.Draw(mask).rectangle([x, y, x + w - 1, y + h - 1], fill=255)
        out.putalpha(ImageChops.multiply(out.getchannel("A"), mask))
        return out


def dashes(c, x0, x1, y, col=GOLD, on=6, off=3, w=2.2, phase=0):
    x = x0 - phase
    while x < x1:
        c.solid([(max(x, x0), y), (min(x + on, x1), y)], col, w)
        x += on + off


def around(c, fn, faces=TORSO):
    """Calls fn(x0, x1, y0, face) for each torso face so a line runs round at one height."""
    for name, (x, y, w, h) in faces.items():
        fn(x, x + w, y, name)


def folds(c, face, xs, y0=14, y1=108, a=0.22):
    """Soft fold lines hanging down a face, each with a light twin beside it."""
    x, y, w, h = face
    for i, f in enumerate(xs):
        fx = x + f * w
        bend = 5 * (1 if i % 2 else -1)
        pts = [(fx, y + y0), (fx + bend, y + (y0 + y1) / 2), (fx - bend * 0.4, y + y1)]
        c.dark(pts, a, 3.2, soft=True, curve=True)
        c.light([(px + 3.5, py) for px, py in pts], a * 0.6, 2.6, soft=True, curve=True)


def hem_stitch(c, y, col=GOLD):
    ph = 0
    for name, (x, y0, w, h) in TORSO.items():
        dashes(c, x, x + w, y0 + y, col, phase=ph)
        ph += w


def lacing(c, x, y0, y1, step=7, half=5):
    c.solid([(x, y0), (x, y1)], LEATHER, 1.6)
    for y in np.arange(y0 + 2, y1 - 2, step):
        c.solid([(x - half, y), (x + half, y + step - 2)], LEATHER, 1.8)
        c.solid([(x + half, y), (x - half, y + step - 2)], LEATHER, 1.8)
        c.dots([(x - half, y), (x + half, y)], (36, 24, 16), 1.6)


def torso_basics(c, hem=116):
    """Shading every shirt shares: a hem fold line round all four sides and a soft shade under the arms."""
    around(c, lambda x0, x1, y0, n: (c.dark([(x0, y0 + hem + 6), (x1, y0 + hem + 6)], 0.22, 1.8), c.light([(x0, y0 + hem + 2), (x1, y0 + hem + 2)], 0.12, 1.6)))
    for n in "RL":
        x, y, w, h = TORSO[n]
        c.dark([(x + w * 0.5, y + 6), (x + w * 0.5, y + h - 4)], 0.2, 2.0)  # the side seam
        c.light([(x + w * 0.5 + 2.2, y + 6), (x + w * 0.5 + 2.2, y + h - 4)], 0.14, 1.4)
    for n in "FB":
        folds(c, TORSO[n], (0.22, 0.5, 0.78))
    x, y, w, h = TTOP
    c.dark([(x + 20, y + 40), (x + 64, y + 52), (x + w - 20, y + 40)], 0.1, 3, soft=True, curve=True)
    x, y, w, h = TBOT
    c.dark([(x + 6, y + 6), (x + w - 6, y + 6), (x + w - 6, y + h - 6), (x + 6, y + h - 6), (x + 6, y + 6)], 0.1, 3, soft=True)


def tunic():
    c = Cloth([*TORSO.values(), TTOP, TBOT])
    torso_basics(c)
    fx, fy = 231 + 64, 74
    c.fill([(fx - 4, fy), (fx + 4, fy), (fx + 2, fy + 30), (fx - 2, fy + 30)], (0, 0, 0, 90), "d")
    lacing(c, fx, fy + 3, fy + 30)
    c.dark([(fx - 16, fy), (fx - 4, fy + 5), (fx - 3, fy + 32)], 0.18, 2, curve=True)
    c.dark([(fx + 16, fy), (fx + 4, fy + 5), (fx + 3, fy + 32)], 0.18, 2, curve=True)
    hem_stitch(c, 118)
    for sx in (231, 427):  # a yoke seam over the shoulders, stitched, on front and back
        c.dark([(sx + 4, 74 + 30), (sx + 64, 74 + 38), (sx + 124, 74 + 30)], 0.26, 1.8, curve=True)
    for dx in (-26, 26):
        c.dark([(fx + dx, fy + 52), (fx + dx * 1.2, fy + 100)], 0.2, 3.6, soft=True)
    x, y, w, h = TTOP
    c.dark([(x + 34, y + 32), (x + 64, y + 44), (x + 94, y + 32)], 0.2, 2.4, curve=True)
    return c.done()


def coat():
    c = Cloth([*TORSO.values(), TTOP, TBOT])
    torso_basics(c, hem=118)
    fx, fy = 231, 74
    for s in (0, 1):
        m = (lambda px: px) if s == 0 else (lambda px: 128 - px)
        lap = [(fx + m(26), fy), (fx + m(60), fy), (fx + m(66), fy + 64), (fx + m(46), fy + 44)]
        c.fill(lap, (255, 255, 255, 30), "l")
        c.dark([(fx + m(26), fy), (fx + m(46), fy + 44), (fx + m(66), fy + 66)], 0.32, 2.2)
        c.light([(fx + m(24), fy), (fx + m(44), fy + 42)], 0.2, 1.6)
        c.dark([(fx + m(44), fy + 36), (fx + m(60), fy + 36)], 0.2, 1.6)
    for bx in (50, 78):
        for by in (70, 86, 102, 118):
            c.dots([(fx + bx, fy + by + 1)], (0, 0, 0, 90), 4.0, "d")
            c.dots([(fx + bx, fy + by)], GOLD, 3.3)
            c.dots([(fx + bx - 1, fy + by - 1)], (244, 214, 140), 1.2)
    c.dark([(fx + 64, fy + 66), (fx + 64, fy + 124)], 0.3, 1.8)
    c.light([(fx + 66, fy + 66), (fx + 66, fy + 124)], 0.14, 1.4)
    for px in (10, 92):
        c.fill([(fx + px, fy + 88), (fx + px + 26, fy + 88), (fx + px + 26, fy + 98), (fx + px, fy + 98)], (255, 255, 255, 22), "l")
        c.dark([(fx + px, fy + 98), (fx + px + 26, fy + 98)], 0.34, 2.0)
        c.light([(fx + px, fy + 88), (fx + px + 26, fy + 88)], 0.16, 1.4)
        c.dots([(fx + px + 13, fy + 93)], GOLD, 2.2)
    bx, by = 427, 74
    c.dark([(bx + 64, by), (bx + 64, by + 124)], 0.3, 1.8)
    c.light([(bx + 66, by), (bx + 66, by + 124)], 0.14, 1.4)
    c.fill([(bx + 64, by + 80), (bx + 57, by + 126), (bx + 71, by + 126)], (0, 0, 0, 80), "d")
    c.dark([(bx + 64, by + 80), (bx + 57, by + 126)], 0.36, 1.8)
    c.light([(bx + 64, by + 80), (bx + 71, by + 126)], 0.18, 1.4)
    x, y, w, h = TTOP
    c.dark([(x + 22, y + 28), (x + 40, y + 46), (x + 64, y + 50), (x + 88, y + 46), (x + 106, y + 28)], 0.24, 2.6, curve=True)
    return c.done()


def vest():
    c = Cloth([*TORSO.values(), TTOP, TBOT])
    torso_basics(c, hem=118)
    fx, fy = 231, 74
    v = [(fx + 20, fy), (fx + 108, fy), (fx + 64, fy + 76)]
    c.fill(v, LINEN)
    for dx in (-10, 8, 22):  # gathers in the linen
        c.dark([(fx + 64 + dx * 0.6, fy + 6), (fx + 64 + dx * 0.2, fy + 36)], 0.16, 1.8, soft=True, curve=False)
    c.dark([(fx + 38, fy + 2), (fx + 64, fy + 32), (fx + 90, fy + 2)], 0.2, 2.0, curve=True)
    c.dark([(fx + 18, fy), (fx + 64, fy + 80), (fx + 110, fy)], 0.4, 2.6)
    c.light([(fx + 14, fy), (fx + 60, fy + 78)], 0.2, 1.6)
    c.dark([(fx + 64, fy + 76), (fx + 64, fy + 124)], 0.22, 1.6)
    lacing(c, fx + 64, fy + 74, fy + 118, step=8, half=6)
    for n, sx in (("R", 1), ("L", -1)):  # the armhole's edge on the torso's sides
        x, y, w, h = TORSO[n]
        c.dark([(x + 2, y + 54), (x + 20, y + 54), (x + w - 6, y + 40), (x + w - 2, y)], 0.16, 2.0, curve=True)
    x, y, w, h = TTOP
    c.dark([(x + 30, y + 40), (x + 64, y + 52), (x + 98, y + 40)], 0.24, 2.2, curve=True)
    return c.done()


def gambeson():
    c = Cloth([*TORSO.values(), TTOP, TBOT])
    around(c, lambda x0, x1, y0, n: (c.dark([(x0, y0 + 122), (x1, y0 + 122)], 0.3, 2.2), c.light([(x0, y0 + 118), (x1, y0 + 118)], 0.16, 1.6)))
    step = 16
    pts = []
    for name, (x, y, w, h) in (*TORSO.items(), ("T", TTOP), ("U", TBOT)):
        # lattice anchored to each face so the diamonds meet at its edges
        for k in range(-int(h / step), int((w + h) / step) + 1):
            o = k * step
            if (lo := max(0, -o)) < (hi := min(h, w - o)):  # "\\": x - y = o
                c.dark([(x + lo + o, y + lo), (x + hi + o, y + hi)], 0.34, 1.8)
                c.light([(x + lo + o + 2.2, y + lo), (x + hi + o + 2.2, y + hi)], 0.2, 1.4)
            if (lo := max(0, o - w)) < (hi := min(h, o)):  # "/": x + y = o
                c.dark([(x + o - lo, y + lo), (x + o - hi, y + hi)], 0.34, 1.8)
                c.light([(x + o - lo + 2.2, y + lo), (x + o - hi + 2.2, y + hi)], 0.2, 1.4)
        half = step // 2  # the two diagonals cross at every second point of a grid of half a step
        pts += [(x + i * half, y + j * half) for i in range(int(w / half) + 1) for j in range(int(h / half) + 1) if (i + j) % 2 == 0]
    for px, py in pts:
        c.dots([(px, py)], (0, 0, 0, 100), 2.3, "d")
        c.dots([(px - 0.4, py - 0.4)], (255, 255, 255, 120), 1.2, "l")
    c.dark([(231 + 64, 74), (231 + 64, 74 + 124)], 0.4, 2.2)
    x, y, w, h = TTOP
    c.dark([(x + 24, y + 30), (x + 64, y + 48), (x + 104, y + 30)], 0.26, 2.6, curve=True)
    return c.done()


def tabard():
    c = Cloth([*TORSO.values(), TTOP, TBOT])
    torso_basics(c, hem=120)
    for n in "RL":
        x, y, w, h = TORSO[n]
        c.fill([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], (0, 0, 0, 22), "d")
    for fx in (231, 427):
        fy = 74
        c.fill([(fx + 28, fy), (fx + 100, fy), (fx + 100, fy + 122), (fx + 28, fy + 122)], (255, 255, 255, 18), "l")
        for x0 in (28, 97):
            c.fill([(fx + x0, fy), (fx + x0 + 3.2, fy), (fx + x0 + 3.2, fy + 123), (fx + x0, fy + 123)], GOLD)
        c.fill([(fx + 28, fy + 120), (fx + 100, fy + 120), (fx + 100, fy + 123.2), (fx + 28, fy + 123.2)], GOLD)
        c.dark([(fx + 31.5, fy), (fx + 31.5, fy + 120)], 0.25, 1.4)
        c.dark([(fx + 93.5, fy), (fx + 93.5, fy + 120)], 0.25, 1.4)
        c.dark([(fx + 28, fy + 127), (fx + 100, fy + 127)], 0.2, 2)
        for t in range(32, 100, 6):
            c.solid([(fx + t, fy + 124), (fx + t, fy + 128)], GOLD, 1.6)
        cx = fx + 64
        star = [(cx, fy + 26), (cx + 4.4, fy + 40), (cx + 18, fy + 44), (cx + 4.4, fy + 48), (cx, fy + 62), (cx - 4.4, fy + 48), (cx - 18, fy + 44), (cx - 4.4, fy + 40)]
        c.fill(star, GOLD)
        for s in (-1, 1):
            page = [(cx, fy + 100), (cx + s * 24, fy + 94), (cx + s * 24, fy + 74), (cx, fy + 80)]
            c.fill(page, GOLD)
            c.fill([(cx + s * 1.5, fy + 97), (cx + s * 21.5, fy + 91.5), (cx + s * 21.5, fy + 77), (cx + s * 1.5, fy + 82.5)], LINEN)
            for k in range(3):
                c.solid([(cx + s * 4, fy + 86 + k * 4.2), (cx + s * 18, fy + 82 + k * 4.2)], (170, 134, 70), 1.0)
        c.solid([(cx - 26, fy + 100), (cx, fy + 106), (cx + 26, fy + 100)], GOLD, 2.4, curve=True)
    x, y, w, h = TTOP
    c.dark([(x + 30, y + 34), (x + 64, y + 50), (x + 98, y + 34)], 0.22, 2.4, curve=True)
    return c.done()


def waistband(c, hh=14):
    for n, (x, y, w, h) in TORSO.items():
        c.fill([(x, y + h - hh), (x + w, y + h - hh), (x + w, y + h), (x, y + h)], (0, 0, 0, 52), "d")
        c.light([(x, y + h - hh + 1.5), (x + w, y + h - hh + 1.5)], 0.22, 1.6)
        c.dark([(x, y + h - hh), (x + w, y + h - hh)], 0.34, 1.6)
        c.dark([(x, y + h - 1), (x + w, y + h - 1)], 0.3, 1.8)
    x, y, w, h = TORSO["F"]
    c.dots([(x + 64, y + h - 7)], GOLD, 3.0)
    c.dots([(x + 63, y + h - 8)], (244, 214, 140), 1.0)
    c.dark([(x + 64, y + h - hh - 20), (x + 64, y + h - hh)], 0.22, 1.6)
    x, y, w, h = TORSO["B"]
    c.dark([(x + 34, y + h - hh - 14), (x + 64, y + h - hh), (x + 94, y + h - hh - 14)], 0.22, 1.8)
    for k in (-1, 1):  # belt loops
        for n in "F":
            x, y, w, h = TORSO[n]
            c.fill([(x + 64 + k * 38 - 2, y + h - hh - 1), (x + 64 + k * 38 + 2, y + h - hh - 1), (x + 64 + k * 38 + 2, y + h - 1), (x + 64 + k * 38 - 2, y + h - 1)], (0, 0, 0, 80), "d")


def leg_basics(c, cuff=True, seam=True):
    for key, (x, y, w, h) in LEG.items():
        folds(c, (x, y, w, h), (0.3, 0.68), y0=18, y1=100, a=0.14)
        if seam and key[1] in "LR" and len(key) == 2 and key not in ("LF", "RF", "LB", "RB"):
            c.dark([(x + 32, y + 4), (x + 32, y + 122)], 0.2, 1.8)
            c.light([(x + 34.2, y + 4), (x + 34.2, y + 122)], 0.12, 1.3)
        if key in ("RF", "LF"):  # knee creases
            c.dark([(x + 12, y + 60), (x + 32, y + 66), (x + 52, y + 60)], 0.14, 2.4, soft=True, curve=True)
    for fx, fy, fw, fh in (*LTOP, *LBOT):
        c.dark([(fx + 6, fy + 6), (fx + fw - 6, fy + 6), (fx + fw - 6, fy + fh - 6), (fx + 6, fy + fh - 6), (fx + 6, fy + 6)], 0.1, 3, soft=True)


def trousers_regions():
    return [*TORSO.values(), *LEG.values(), *LTOP, *LBOT]


def trousers_plain():
    c = Cloth(trousers_regions())
    waistband(c)
    leg_basics(c)
    for key, (x, y, w, h) in LEG.items():
        c.fill([(x, y + 106), (x + w, y + 106), (x + w, y + h), (x, y + h)], (255, 255, 255, 24), "l")
        c.dark([(x, y + 106), (x + w, y + 106)], 0.36, 2.0)
        c.light([(x, y + 108.5), (x + w, y + 108.5)], 0.2, 1.4)
        c.dark([(x, y + 125.5), (x + w, y + 125.5)], 0.3, 2.0)
        for sx in range(x + 2, x + w, 7):
            c.dark([(sx, y + 116), (sx + 3.4, y + 116)], 0.3, 1.3)
    return c.done()


def boot(c, x, y, w, front):
    """One face of a knee-high leather boot on a leg face."""
    top = 58
    c.fill([(x, y + top), (x + w, y + top), (x + w, y + 128), (x, y + 128)], LEATHER)
    c.fill([(x, y + top), (x + w, y + top), (x + w, y + top + 14), (x, y + top + 14)], (100, 72, 50))  # the folded top
    c.dark([(x, y + top), (x + w, y + top)], 0.4, 1.8)
    c.dark([(x, y + top + 14), (x + w, y + top + 14)], 0.5, 2.4)
    c.light([(x, y + top + 2), (x + w, y + top + 2)], 0.2, 1.4)
    c.fill([(x, y + 86), (x + w, y + 86), (x + w, y + 93), (x, y + 93)], (52, 36, 24))  # strap
    c.light([(x, y + 87), (x + w, y + 87)], 0.14, 1.2)
    if front:
        c.fill([(x + 25, y + 84), (x + 39, y + 84), (x + 39, y + 95), (x + 25, y + 95)], GOLD)
        c.fill([(x + 28, y + 86.5), (x + 36, y + 86.5), (x + 36, y + 92.5), (x + 28, y + 92.5)], (52, 36, 24))
        for k in range(3):
            c.dark([(x + 10, y + 104 + k * 5), (x + 32, y + 110 + k * 5), (x + 54, y + 104 + k * 5)], 0.34, 1.6, curve=True)
    c.light([(x + 14, y + 74), (x + 12, y + 118)], 0.16, 3.2, soft=True)
    c.dark([(x + 50, y + 74), (x + 52, y + 118)], 0.24, 3.2, soft=True)
    c.fill([(x, y + 120), (x + w, y + 120), (x + w, y + 128), (x, y + 128)], (46, 32, 22))
    c.light([(x, y + 120), (x + w, y + 120)], 0.2, 1.3)


def trousers_booted():
    c = Cloth(trousers_regions())
    waistband(c)
    leg_basics(c, cuff=False)
    for key, (x, y, w, h) in LEG.items():
        boot(c, x, y, w, key in ("RF", "LF"))
    for fx, fy, fw, fh in LBOT:
        c.fill([(fx, fy), (fx + fw, fy), (fx + fw, fy + fh), (fx, fy + fh)], (46, 32, 22))
        c.light([(fx + 6, fy + 6), (fx + fw - 6, fy + 6), (fx + fw - 6, fy + fh - 6), (fx + 6, fy + fh - 6), (fx + 6, fy + 6)], 0.18, 1.6)
        for k in range(6):
            c.light([(fx + 8, fy + 14 + k * 8), (fx + fw - 8, fy + 14 + k * 8)], 0.16, 1.4)
    return c.done()


def trousers_wrapped():
    c = Cloth(trousers_regions())
    waistband(c)
    leg_basics(c)
    for limb in (("RL", "RB", "RR", "RF"), ("LF", "LL", "LB", "LR")):
        x0 = LEG[limb[0]][0]
        y0 = 355
        spacing = 16
        for ring, name in enumerate(limb):
            fx, fy, fw, fh = LEG[name]
            for k in range(-4, 12):
                u0 = (fx - x0)  # unwrapped distance along the leg's circumference
                yb = y0 + 62 + k * spacing + (u0 + 0) * 0.25
                band = [(fx, yb), (fx + fw, yb + fw * 0.25), (fx + fw, yb + fw * 0.25 + 12.5), (fx, yb + 12.5)]
                if yb + 12 < y0 + 62 or yb > y0 + 128:
                    continue
                c.fill(band, LINEN)
                c.dark([(fx, yb + 12.5), (fx + fw, yb + fw * 0.25 + 12.5)], 0.36, 1.8)
                c.light([(fx, yb + 1.2), (fx + fw, yb + fw * 0.25 + 1.2)], 0.28, 1.4)
                c.dark([(fx + 8, yb + 5), (fx + 22, yb + 5 + 3.5)], 0.12, 1.2)
        straps = Canvas(585, 559)  # thin cross straps the other way, over the wraps, kept to the shin
        for name in limb:
            fx, fy, fw, fh = LEG[name]
            for k in range(-3, 6):
                yb = 66 + 355 + k * 32 - (fx - x0) * 0.5
                strap = [(fx, yb), (fx + fw, yb - fw * 0.5), (fx + fw, yb - fw * 0.5 + 5.5), (fx, yb + 5.5)]
                straps.poly(strap, (176, 162, 130, 255))
                straps.line([strap[3], strap[2]], (120, 108, 86, 255), 1.4)
                straps.line([strap[0], strap[1]], (206, 194, 164, 255), 1.2)
        keep = Image.new("L", (585 * S, 559 * S), 0)
        ImageDraw.Draw(keep).rectangle([x0 * S, 413 * S, (x0 + 260) * S, 483 * S], fill=255)
        straps.im.putalpha(ImageChops.multiply(straps.im.getchannel("A"), keep))
        c.layers["o"].im = Image.alpha_composite(c.layers["o"].im, straps.im)
        c.layers["o"].d = ImageDraw.Draw(c.layers["o"].im)
    for fx, fy, fw, fh in LBOT:  # bands must not spill under the legs
        c.layers["o"].d.rectangle([fx * S, fy * S, (fx + fw) * S, (fy + fh) * S], fill=(0, 0, 0, 0))
    for key, (x, y, w, h) in LEG.items():  # the tied-off top with a loose end
        c.fill([(x, y + 58), (x + w, y + 58), (x + w, y + 66), (x, y + 66)], (190, 176, 146))
        c.dark([(x, y + 66), (x + w, y + 66)], 0.4, 1.8)
        c.dark([(x, y + 58), (x + w, y + 58)], 0.3, 1.6)
        if key in ("RF", "LF"):
            c.fill([(x + 40, y + 62), (x + 50, y + 62), (x + 48, y + 86), (x + 42, y + 82)], LINEN)
            c.dark([(x + 42, y + 82), (x + 48, y + 86), (x + 50, y + 62)], 0.35, 1.4)
    return c.done()


def trousers_patched():
    c = Cloth(trousers_regions())
    waistband(c)
    leg_basics(c)
    places = {"RF": ((10, 44, 36, 34),), "RR": ((14, 84, 34, 30),), "LB": ((12, 22, 38, 32),), "LF": ((16, 80, 32, 32),), "LL": ((10, 56, 28, 26),)}
    for key, rects in places.items():
        x, y, w, h = LEG[key]
        for px, py, pw, ph in rects:
            r = [(x + px, y + py), (x + px + pw, y + py + 1.5), (x + px + pw - 1.5, y + py + ph), (x + px + 1, y + py + ph - 1.5)]
            c.fill(r, (*LINEN, 150), "o")
            c.dark([r[0], r[1]], 0.22, 1.2), c.dark([r[3], r[2]], 0.3, 1.6), c.dark([r[1], r[2]], 0.25, 1.4)
            for a, b in ((r[0], r[1]), (r[1], r[2]), (r[2], r[3]), (r[3], r[0])):
                a, b = np.array(a), np.array(b)
                n = max(int(np.hypot(*(b - a)) / 5), 2)
                for t in np.linspace(0.04, 0.96, n):
                    p = a + (b - a) * t
                    inward = np.array([np.sign(x + px + pw / 2 - p[0]), np.sign(y + py + ph / 2 - p[1])])
                    d = (b - a) / np.hypot(*(b - a))
                    e = p + np.array([-d[1], d[0]]) * np.dot(np.array([-d[1], d[0]]), inward) * 2.2
                    c.solid([tuple(e - d * 1.2), tuple(e + d * 1.2)], LEATHER, 1.3)
    return c.done()


# ---------------------------------------------------------------- main

FACES = {
    "eyes": (eyes, ("Calm", "Bright", "Keen", "Soft", "Sly", "Weary", "Fierce", "Closed")),
    "mouth": (mouth, ("Level", "Smile", "Grin", "Smirk", "Frown", "Open")),
    "mark": (mark, ("Freckles", "BrowScar", "CheekScar", "WarPaint", "Stitches")),
}
CLOTHES = {
    "shirt": {"Tunic": tunic, "Coat": coat, "Vest": vest, "Gambeson": gambeson, "Tabard": tabard},
    "trousers": {"Plain": trousers_plain, "Booted": trousers_booted, "Wrapped": trousers_wrapped, "Patched": trousers_patched},
}
SKINS = ((247, 224, 200), (190, 140, 104), (74, 48, 34))
CLOTH_COLOURS = ((33, 55, 110), (142, 104, 66), (62, 92, 58), (112, 46, 34), (198, 180, 146))


def sheet(made):
    """Contact sheet: faces over three skins at 128 and 60 px, clothing over cloth colours (trousers with the waistband above)."""
    out = Image.new("RGB", (8 * 140 + 6, 3 * 3 * 200 + 3 * 200 + 5 * 140 + 4 * 150 + 700), (60, 56, 52))
    y = 6
    for kind, (_, ids) in FACES.items():
        for skin in SKINS:
            for i, n in enumerate(ids):
                face = Image.new("RGBA", (512, 512), (*skin, 255))
                for part in (("eyes_Calm", "mouth_Level") if kind == "mark" else ("eyes_Calm",) if kind == "mouth" else ()) + (f"{kind}_{n}",):
                    face = Image.alpha_composite(face, made[part])
                out.paste(face.resize((128, 128), Image.LANCZOS).convert("RGB"), (6 + i * 140, y))
                out.paste(face.resize((60, 60), Image.LANCZOS).convert("RGB"), (6 + i * 140 + 34, y + 132))
            y += 200
    for kind, regions in (("shirt", ((231, 74, 128, 128), (231, 74, 128, 128), (427, 74, 128, 128), (165, 74, 64, 128))), ("trousers", ((231, 162, 128, 40), (217, 355, 64, 128), (85, 355, 64, 128), (151, 355, 64, 128)))):
        for n in CLOTHES[kind]:
            x = 6
            for j, (rx, ry, rw, rh) in enumerate(regions):
                col = CLOTH_COLOURS[(j + len(n)) % 5]
                tile = Image.alpha_composite(Image.new("RGBA", (rw, rh), (*col, 255)), made[f"{kind}_{n}"].crop((rx, ry, rx + rw, ry + rh)))
                out.paste(tile.convert("RGB"), (x, y))
                x += rw + 8
            y += 140 if kind == "shirt" else 150
    return out.crop((0, 0, out.width, y))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    made = {}
    for kind, (paint, ids) in FACES.items():
        for n in ids:
            made[f"{kind}_{n}"] = paint(n)
    for kind, items in CLOTHES.items():
        for n, paint in items.items():
            made[f"{kind}_{n}"] = paint()
    made["mark_None"] = None
    for key, im in made.items():
        if im is None:
            continue
        assert im.mode == "RGBA" and np.asarray(im)[..., 3].max() > 0, key
        im.save(OUT / f"look_{key}.png")
        print(f"look_{key}.png", im.size)
    if "--sheet" in sys.argv:
        sheet({k: v for k, v in made.items() if v is not None}).save(OUT / "look_sheet.png")

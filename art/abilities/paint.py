"""Paints every ability effect texture (original art, white with straight alpha so the engine tints it).

Usage: python3 art/abilities/paint.py <output folder> [name ...]     (needs numpy and Pillow)
Same script, same pictures: every random number comes from a fixed seed.
Greys are the cel tones: 1.0 core, about 0.8 body, about 0.55 rim. A tint multiplies them.
"""

import math
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

TAU = math.tau
PI = math.pi
CORE, BODY, RIM, DEEP = 1.0, 0.82, 0.58, 0.4


# ---------------------------------------------------------------- noise and small maths


def perlin(x, y, seed=0, px=256, py=256):
    """Gradient noise, about -1..1. px and py are whole-number periods, so strips can tile."""
    ang = np.random.default_rng(seed).random((256, 256), dtype=np.float32) * TAU
    gx, gy = np.cos(ang), np.sin(ang)
    x, y = np.asarray(x, np.float32), np.asarray(y, np.float32)
    xi, yi = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
    fx, fy = x - xi, y - yi
    u, v = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)

    def corner(dx, dy):
        i, j = (xi + dx) % px, (yi + dy) % py
        return gx[i, j] * (fx - dx) + gy[i, j] * (fy - dy)

    a = corner(0, 0) * (1 - u) + corner(1, 0) * u
    b = corner(0, 1) * (1 - u) + corner(1, 1) * u
    return (a * (1 - v) + b * v) * 1.5


def fbm(x, y, seed=0, octaves=3, px=256, py=256):
    total, amp = 0, 1.0
    for o in range(octaves):
        k = 2**o
        total = total + amp * perlin(x * k, y * k, seed + o, min(256, px * k), min(256, py * k))
        amp *= 0.5
    return total


def clamp(v, lo=0.0, hi=1.0):
    return np.clip(v, lo, hi)


def smooth(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def polar(r, a):
    return np.stack([np.cos(a) * r, np.sin(a) * r], -1)


def arc(r, a0, a1, n=64, cx=0.0, cy=0.0):
    return polar(r, np.linspace(a0, a1, n)) + (cx, cy)


def bez(*p, n=28):
    t = np.linspace(0, 1, n)[:, None]
    p = [np.array(q, float) for q in p]
    if len(p) == 3:
        return (1 - t) ** 2 * p[0] + 2 * t * (1 - t) * p[1] + t * t * p[2]
    return (1 - t) ** 3 * p[0] + 3 * t * (1 - t) ** 2 * p[1] + 3 * t * t * (1 - t) * p[2] + t**3 * p[3]


def both(n, w, p=1.0):
    """Width along a stroke that is pointed at both ends."""
    return w * np.sin(np.linspace(0, PI, n)) ** p


def tail(n, w, peak=0.25):
    """Teardrop width: a full belly near the start, a long clean point at the end."""
    t = np.linspace(0, 1, n)
    a = peak / (1 - peak) if peak < 1 else 9
    f = t**a * (1 - t)
    return w * f / f.max()


# ---------------------------------------------------------------- canvas


class Paint:
    """A picture at `ss` times its final size. Units: -1..1 over the height, y goes down."""

    def __init__(self, w, h=None, ss=4):
        self.w, self.h, self.ss = w, h or w, ss
        self.W, self.H = self.w * ss, self.h * ss
        self.tone = Image.new("L", (self.W, self.H), 255)
        self.alpha = Image.new("L", (self.W, self.H), 0)
        self.dt, self.da = ImageDraw.Draw(self.tone), ImageDraw.Draw(self.alpha)
        self.m = np.eye(3)

    # placing
    def at(self, x=0.0, y=0.0, rot=0.0, sx=1.0, sy=None):
        """A view on the same picture, moved, turned and scaled."""
        v = object.__new__(Paint)
        v.__dict__.update(self.__dict__)
        sy = sx if sy is None else sy
        c, s = math.cos(rot), math.sin(rot)
        v.m = self.m @ np.array([[c * sx, -s * sy, x], [s * sx, c * sy, y], [0, 0, 1]])
        return v

    def spin(self, n, start=0.0):
        for i in range(n):
            yield i, self.at(rot=start + TAU * i / n)

    def _px(self, pts):
        pts = np.asarray(pts, float).reshape(-1, 2) @ self.m[:2, :2].T + self.m[:2, 2]
        return pts * self.H / 2 + (self.W / 2, self.H / 2)

    @property
    def scale(self):
        return math.sqrt(abs(np.linalg.det(self.m[:2, :2]))) * self.H / 2

    # drawing: v is the tone, a the opacity; a=0 cuts a hole
    def _fill(self, name, xy, v, a):
        getattr(self.dt, name)(xy, fill=int(round(v * 255)))
        getattr(self.da, name)(xy, fill=int(round(a * 255)))

    def poly(self, pts, v=1.0, a=1.0):
        self._fill("polygon", [tuple(p) for p in self._px(pts)], v, a)

    def stroke(self, pts, w, v=1.0, a=1.0, closed=False):
        """A brush line. w is the half width, one number or one per point."""
        pts = np.asarray(pts, float)
        w = np.broadcast_to(np.asarray(w, float), (len(pts),))
        if closed:
            pts, w = np.concatenate([pts, pts[:1]]), np.concatenate([w, w[:1]])
        p, r = self._px(pts), w * self.scale
        d = np.diff(p, axis=0)
        length = np.maximum(np.hypot(d[:, 0], d[:, 1]), 1e-6)
        n = np.stack([-d[:, 1], d[:, 0]], -1) / length[:, None]
        for i in range(len(d)):
            q = [p[i] + n[i] * r[i], p[i + 1] + n[i] * r[i + 1], p[i + 1] - n[i] * r[i + 1], p[i] - n[i] * r[i]]
            self._fill("polygon", [tuple(k) for k in q], v, a)
        for (x, y), k in zip(p, r):
            if k > 0.7:
                self._fill("ellipse", (x - k, y - k, x + k, y + k), v, a)

    def dot(self, x, y, r, v=1.0, a=1.0):
        self.poly(arc(r, 0, TAU, 72, x, y), v, a)

    def ring(self, r, w, v=1.0, a=1.0, a0=0.0, a1=TAU, x=0.0, y=0.0):
        n = max(24, int(240 * (a1 - a0) / TAU))
        self.poly(np.concatenate([arc(r + w, a0, a1, n, x, y), arc(r - w, a0, a1, n, x, y)[::-1]]), v, a)

    def glint(self, x, y, r, n=4, waist=0.09, v=1.0, a=1.0, rot=-PI / 2):
        """A sparkle whose sides curve in to fine points."""
        p = []
        for i in range(n):
            b, step = rot + TAU * i / n, PI / n
            hub = polar(r * waist, b + step)
            p += [bez(polar(r, b), polar(r * waist * 0.9, b + step * 0.35), hub, n=16)]
            p += [bez(hub, polar(r * waist * 0.9, b + step * 1.65), polar(r, b + 2 * step), n=16)]
        self.poly(np.concatenate(p) + (x, y), v, a)

    # leaving vector work
    def arrays(self):
        return np.asarray(self.tone, np.float32) / 255, np.asarray(self.alpha, np.float32) / 255

    def done(self, glow=0.0, spread=0.02):
        t, a = self.arrays()
        return finish(t, a, self.ss, glow, spread)


def finish(tone, alpha, ss, glow=0.0, spread=0.02):
    """Shrinks to final size without a dark fringe; glow adds a soft halo under the line work."""
    h, w = alpha.shape[0] // ss, alpha.shape[1] // ss

    def small(m):
        return m[: h * ss, : w * ss].reshape(h, ss, w, ss).mean((1, 3))

    a = small(alpha)
    t = np.where(a > 1e-4, small(tone * alpha) / np.maximum(a, 1e-4), 1.0)
    if glow:
        im = Image.fromarray((a * 255).astype(np.uint8))
        halo = sum(np.asarray(im.filter(ImageFilter.GaussianBlur(h * spread * k)), np.float32) for k in (1, 3)) / 510
        out = a + (1 - a) * clamp(halo * glow)
        t = np.where(out > 1e-4, (t * a + (out - a)) / np.maximum(out, 1e-4), 1.0)
        a = out
    if glow and h == w:  # no halo may reach the border of a picture (strips join, so they keep theirs)
        y, x = np.mgrid[0:h, 0:w]
        a = a * clamp(np.minimum(np.minimum(x, y), np.minimum(w - 1 - x, h - 1 - y)) / (h * 0.03))
    a = (clamp(a) * 255 + 0.5).astype(np.uint8)
    rgb = np.where(a > 0, clamp(t) * 255 + 0.5, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, rgb, rgb, a]), "RGBA")


def field(w, h=None, ss=4):
    """x, y grids in the same units as Paint."""
    h = h or w
    y, x = np.mgrid[0 : h * ss, 0 : w * ss].astype(np.float32)
    return (x + 0.5) / (h * ss) * 2 - w / h, (y + 0.5) / (h * ss) * 2 - 1


def bands(*pairs):
    """Cel tones: (field, tone) from the outside in; a pixel takes the last field above zero."""
    tone, alpha = np.ones_like(pairs[0][0]), np.zeros_like(pairs[0][0])
    for f, v in pairs:
        tone = np.where(f > 0, v, tone)
        alpha = np.where(f > 0, 1.0, alpha)
    return tone.astype(np.float32), alpha.astype(np.float32)


def book(frame, cell=256, ss=4):
    """A 4x4 flipbook. frame(i, t) gives a cell picture; a clear margin stops neighbours bleeding in."""
    sheet = Image.new("RGBA", (cell * 4, cell * 4), (255, 255, 255, 0))
    y, x = np.mgrid[0:cell, 0:cell]
    edge = np.minimum(np.minimum(x, y), np.minimum(cell - 1 - x, cell - 1 - y))
    for i in range(16):
        im = np.array(frame(i, i / 15))
        im[..., 3] = (im[..., 3] * clamp((edge - 2) / 6)).astype(np.uint8)
        im[im[..., 3] == 0] = (255, 255, 255, 0)
        sheet.paste(Image.fromarray(im, "RGBA"), (i % 4 * cell, i // 4 * cell))
    return sheet


# ---------------------------------------------------------------- shared drawings


def rune(c, rng, r=1.0, w=0.09, v=1.0):
    """One invented mark: a stem, a curl or bar, and a dot. Not taken from any script."""
    lean = rng.uniform(-0.25, 0.25)
    kind = rng.integers(0, 5)
    c.stroke(bez((lean * r, -r), (-lean * r, 0), (lean * r * 0.5, r)), tail(28, w * r * 1.5, 0.4) + w * r * 0.3, v)
    side = 1 if rng.random() < 0.5 else -1
    y = rng.uniform(-0.55, 0.1) * r
    if kind == 0:
        c.stroke(arc(0.38 * r, -PI / 2, PI * 0.75, 24, 0, y + 0.38 * r) * (side, 1), w * r * 0.8, v)
    elif kind == 1:
        c.stroke(bez((0, y), (side * 0.7 * r, y - 0.35 * r), (side * 0.62 * r, y + 0.45 * r)), tail(28, w * r * 1.4, 0.3), v)
    elif kind == 2:
        for k in (0, 0.42):
            c.stroke(bez((-0.45 * r, y + k * r), (0, y + (k + 0.16) * r), (0.45 * r, y + (k - 0.1) * r)), both(28, w * r, 0.5), v)
    elif kind == 3:
        c.ring(0.27 * r, w * r * 0.6, v, x=side * 0.38 * r, y=y + 0.2 * r)
    else:
        c.stroke(bez((0, y), (side * 0.6 * r, y), (side * 0.5 * r, y + 0.7 * r)), w * r * 0.8, v)
        c.stroke(bez((0, y + 0.5 * r), (-side * 0.5 * r, y + 0.4 * r), (-side * 0.5 * r, y - 0.2 * r)), w * r * 0.7, v)
    c.dot(-side * 0.42 * r, (0.62 if y < -0.2 else -0.6) * r, w * r * 1.25, v)


def rune_ring(c, r, n, size, seed, w=0.1):
    rng = np.random.default_rng(seed)
    for _, k in c.spin(n):
        rune(k.at(0, -r), rng, size, w)


def leaf(c, length=1.0, wide=0.3, v=1.0, vein=True, bend=0.0):
    """A leaf from the origin pointing up (-y), with a cut midrib."""
    s = bez((0, 0), (bend * length, -0.5 * length), (0, -length), n=40)
    t = np.linspace(0, 1, 40)
    w = wide * length * np.sin(PI * t**0.75) ** 0.9 * (1 - 0.25 * t)
    c.poly(np.concatenate([s + np.stack([w, 0 * w], -1), (s - np.stack([w, 0 * w], -1))[::-1]]), v)
    if vein:
        c.stroke(s[2:34], np.linspace(0.03, 0.006, 32) * length, v, 0)
        for k in (9, 15, 21, 27):
            for sd in (-1, 1):
                p = s[k]
                c.stroke(
                    bez(p, p + (sd * w[k] * 0.4, -0.05 * length), p + (sd * w[k] * 0.72, -0.14 * length), n=8),
                    np.linspace(0.014, 0.004, 8) * length, v, 0,
                )  # fmt: skip


def tongue(c, length=1.0, wide=0.3, sway=0.3, v=1.0, peak=0.22):
    """A flame lick from the origin going up, belly low, S-curved to a fine point."""
    s = bez((0, 0), (-sway * length, -0.35 * length), (sway * length * 1.3, -0.6 * length), (sway * 0.5 * length, -length), n=44)
    c.stroke(s, tail(44, wide * length, peak), v)


def curl(c, size=1.0, w=0.09, turns=1.35, v=1.0, flip=1):
    """A wave crest that rolls into a spiral."""
    n = 70
    t = np.linspace(0, 1, n)
    r = size * (1 - 0.86 * t**0.8)
    s = polar(r, -PI * 0.9 + t * turns * TAU) * (flip, 1)
    c.stroke(s, size * w * (0.25 + 1.5 * np.sin(PI * clamp(t * 0.9 + 0.05)) ** 0.8), v)


def zigzag(p0, p1, rng, rough=0.22, depth=5):
    pts = [np.array(p0, float), np.array(p1, float)]
    amp = rough * np.hypot(*(pts[1] - pts[0]))
    for _ in range(depth):
        out = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            d = b - a
            n = np.array([-d[1], d[0]]) / max(np.hypot(*d), 1e-6)
            out += [(a + b) / 2 + n * rng.uniform(-1, 1) * amp, b]
        pts, amp = out, amp * 0.5
    return np.array(pts)


def bolt(c, p0, p1, rng, w=0.03, rough=0.16, depth=4, forks=2, v=1.0, taper=True, rim=0.0):
    """Angular lightning: straight runs, hard corners, thin forks. rim paints a darker edge first."""
    s = zigzag(p0, p1, rng, rough, depth)
    n = len(s)
    width = w * (np.linspace(1.25, 0.12, n) if taper else 0.5 + 0.7 * np.sin(np.linspace(0, PI, n)) ** 0.6)
    parts = [(s, width)]
    span = np.array(p1, float) - p0
    for _ in range(forks):
        i = int(rng.integers(n // 6, n * 3 // 4))
        ang = rng.choice([-1, 1]) * rng.uniform(0.35, 0.9)
        d = span @ np.array([[math.cos(ang), math.sin(ang)], [-math.sin(ang), math.cos(ang)]])
        f = zigzag(s[i], s[i] + d * rng.uniform(0.18, 0.36), rng, 0.2, 3)
        parts.append((f, np.linspace(width[i] * 0.65, 0, len(f))))
    if rim:
        for q, k in parts:
            c.stroke(q, k + rim * np.minimum(1, k / w * 2), RIM)
    for q, k in parts:
        c.stroke(q, k, v)


def petal(c, length=1.0, wide=0.32, v=1.0, notch=0.12):
    """A blossom petal pointing up, with a small notch in its tip."""
    r = bez((0, 0), (wide * 1.5 * length, -0.28 * length), (wide * 1.25 * length, -length), (wide * 0.32 * length, -length))
    tip = np.array([[0, -length * (1 - notch)]])
    c.poly(np.concatenate([r, tip, (r * (-1, 1))[::-1]]), v)


def flower(c, r=1.0, n=5, v=1.0, wide=0.34, notch=0.12):
    for _, k in c.spin(n):
        petal(k.at(0, -0.12 * r), 0.88 * r, wide, v, notch)
        k.stroke([(0, -0.24 * r), (0, -0.62 * r)], np.array([0.028, 0.004]) * r, v, 0)
    c.dot(0, 0, 0.19 * r, v, 0)
    c.dot(0, 0, 0.12 * r, 1)
    for _, k in c.spin(n, PI / n):
        k.dot(0, -0.27 * r, 0.03 * r, 1)


# ---------------------------------------------------------------- slashes and impacts


def slash(kind, core=False, full=False):
    """A sweep around the picture's centre, thin at its tail (left) and full near its point (right)."""
    ss = 3
    x, y = field(1024, ss=ss)
    r, a = np.hypot(x, y), np.arctan2(x, -y)
    span = PI * (0.985 if full else 0.62)
    t = (a + span) / (2 * span)
    inside = (t > 0) & (t < 1)
    t = clamp(t)
    if full:
        w = 0.36 * smooth(0, 0.9, t) ** 1.25 * (1 - smooth(0.74, 1.0, t)) ** 0.7 * 1.15
    else:
        w = 0.42 * t**1.15 * (1 - smooth(0.6, 1.0, t)) ** 0.62 * 1.3
    outer = 0.955 - 0.05 * (1 - t) ** 2
    q = (outer - r) / np.maximum(w, 1e-4)  # 0 on the cutting edge, 1 on the inner edge
    if kind == "clean":
        body = np.minimum(q, 1 - q)
        rim = q - 0.05
        hot = np.minimum(q - 0.09, 0.42 - q - 0.12 * t)
        streak = np.minimum(q - 0.56, 0.62 - q)
        cut = np.minimum(q - 0.7, 0.735 - q)
        body = np.where((cut > 0) & (t > 0.18) & (t < 0.8), -1, body)
        layers = [(body, RIM), (np.minimum(body, 0.86 - q), BODY), (np.minimum(streak, 0.8 - t), 1), (np.minimum(hot, rim), 1)]
    elif kind == "flame":
        lick = fbm(t * 9 - q * 1.6, q * 1.3 + 3, 11, 3)
        tooth = 0.72 + 0.62 * lick
        body = np.minimum(q + 0.1 * np.maximum(0, perlin(t * 26 - q * 2, q, 5)), tooth - q)
        hole = perlin(t * 13 - q * 3.2, q * 2.2, 21) - 0.42 - 0.5 * (1 - q)
        body = np.where((hole > 0) & (q > 0.3), -1, body)
        layers = [(body, RIM), (np.minimum(body, tooth * 0.74 - q), BODY), (np.minimum(q - 0.03, tooth * 0.44 - q), 1)]
    else:  # wind: separate dry-brush streaks
        lane = perlin(q * 13, t * 2.2, 31) + 0.45 * perlin(q * 31, t * 4, 32)
        keep = lane + 0.62 - 1.0 * q - 0.55 * (1 - t) - 0.5 * smooth(0.85, 1, t)
        body = np.minimum(np.minimum(q, 1.05 - q), keep)
        layers = [(body, RIM), (np.minimum(body, keep - 0.16), BODY), (np.minimum(body - 0.01, np.minimum(keep - 0.4, 0.55 - q)), 1)]
    if core:
        layers = layers[-1:]
    tone, alpha = bands(*[(np.where(inside, f, -1), v) for f, v in layers])
    return finish(tone, alpha, ss, 0.0 if core else 0.25, 0.008)


def stab():
    c = Paint(1024, 256, 4)
    t = np.linspace(0, 1, 90)
    w = t**1.6 * (1 - t) ** 0.85
    w /= w.max()
    s = np.stack([-3.85 + 7.7 * t, 0 * t], -1)
    for off, x0, x1, k in ((-0.6, -2.6, 2.2, 0.05), (0.56, -3.0, 2.6, 0.06), (-0.4, -1.4, 3.0, 0.035), (0.36, -0.9, 2.9, 0.03)):
        c.stroke(np.stack([x0 + (x1 - x0) * t, off * (1 - 0.35 * t)], -1), k * w, BODY)
    c.stroke(s, 0.44 * w, RIM)
    c.stroke(s * (0.97, 1) + (0.06, 0), 0.32 * w, BODY)
    c.stroke(s * (0.92, 1) + (0.2, 0), 0.16 * w, CORE)
    return c.done(0.3, 0.02)


def glint4():
    c = Paint(512)
    c.glint(0, 0, 0.5, 4, 0.2, BODY, rot=PI / 4)
    c.glint(0, 0, 0.94, 4, 0.13, CORE)
    return c.done(0.6, 0.03)


def burst8():
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(4)
    for layer, (n, v) in enumerate(((16, RIM), (8, BODY), (8, CORE))):
        for i in range(n):
            a = TAU * i / n + (0.2 if layer == 0 else 0) + rng.uniform(-0.05, 0.05)
            ln = (0.72, 0.96, 0.7)[layer] * (1 if i % 2 == 0 else 0.76) * rng.uniform(0.9, 1)
            s = np.linspace(polar(0.03, a), polar(ln, a), 40)
            c.stroke(s, (0.05, 0.11, 0.055)[layer] * np.linspace(1, 0, 40) ** 1.9, v)
    c.dot(0, 0, 0.17, BODY)
    c.dot(0, 0, 0.125, CORE)
    return c.done(0.45, 0.02)


def manga_impact():
    """Ink-like hit: a torn star of brush wedges, thrown drops and an empty heart."""
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(12)
    n = 22
    for i in range(n):
        a = TAU * (i + rng.uniform(-0.3, 0.3)) / n
        ln = rng.uniform(0.62, 0.97) if i % 2 else rng.uniform(0.42, 0.66)
        bend = rng.uniform(-0.07, 0.07)
        s = bez(polar(0.2, a), polar(ln * 0.55, a + bend), polar(ln, a + bend * 0.4), n=40)
        c.stroke(s, rng.uniform(0.07, 0.13) * np.linspace(1, 0, 40) ** 1.8 + both(40, 0.012), CORE if i % 3 else BODY)
        if rng.random() < 0.65:
            q = polar(min(0.95, ln + rng.uniform(0.04, 0.12)), a + bend * 0.4)
            c.stroke(np.linspace(q, q * 1.035, 6), tail(6, rng.uniform(0.008, 0.02), 0.5) + 0.004)
    m = 200
    th = np.linspace(0, TAU, m, endpoint=False)
    c.poly(polar(0.31 + 0.05 * perlin(np.cos(th) * 3 + 9, np.sin(th) * 3 + 9, 3), th))
    c.poly(polar(0.17 + 0.07 * perlin(np.cos(th) * 2.6 + 5, np.sin(th) * 2.6 + 5, 8) + 0.03 * np.cos(9 * th), th), 1, 0)
    return c.done()


def speed_lines():
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(3)
    a = 0.0
    while a < TAU:
        r0 = rng.uniform(0.42, 0.7)
        s = np.linspace(polar(r0, a), polar(1.5, a), 20)
        c.stroke(s, np.linspace(0, rng.choice([0.006, 0.012, 0.03], p=[0.5, 0.35, 0.15]), 20))
        a += rng.uniform(0.02, 0.085)
    t, al = c.arrays()
    x, y = field(1024, ss=3)
    return finish(t, al * (1 - smooth(0.86, 0.99, np.hypot(x, y))), 3)


def soft(kind):
    x, y = field(512, ss=1)
    r = np.hypot(x, y)
    if kind == "glow":
        a = np.exp(-((r / 0.36) ** 2)) * 0.75 + 0.25 * clamp(1 - r) ** 2
    else:
        a = np.exp(-(((r - 0.7) / np.where(r > 0.7, 0.085, 0.17)) ** 2))
    return finish(np.ones_like(r), (a * smooth(1.0, 0.9, r)).astype(np.float32), 1)


def ring_art(kind):
    c = Paint(1024, ss=3)
    if kind == "thin":
        c.ring(0.95, 0.011)
    elif kind == "double":
        c.ring(0.93, 0.026)
        c.ring(0.83, 0.007, BODY)
    else:
        rng = np.random.default_rng(9)
        a = 0.0
        while a < TAU - 0.25:
            ln = min(rng.uniform(0.25, 1.15), TAU - 0.06 - a)
            c.stroke(arc(0.92, a, a + ln, 60), both(60, rng.uniform(0.014, 0.036), 0.45))
            if rng.random() < 0.8:
                q = a + rng.uniform(0, 0.2)
                c.stroke(arc(rng.uniform(0.8, 0.86), q, q + ln * 0.6, 40), both(40, 0.007, 0.5), BODY)
            a += ln + rng.uniform(0.05, 0.12)
    return c.done(0.35, 0.01)


# ---------------------------------------------------------------- flipbooks


def flame_cell(i, t, loop=False, seed=40):
    """Cel fire: a tongue with noise pulled through it. loop scrolls whole periods so frame 16 meets frame 1."""
    x, y = field(256)
    x, y = x * 1.12, y * 1.12 + 0.06  # room for the tips
    up = (0.88 - y) / 1.75  # 0 at the foot, 1 at the tip
    if loop:
        tall, wide, eat, s = 0.93, 0.36, 0.0, i / 16
    else:
        tall = 0.42 + 0.58 * math.sin(min(1, t * 1.8) * PI / 2)
        wide, eat, s = 0.6 * (0.55 + 0.45 * min(1, t * 3)), max(0, t - 0.45) * 1.45, t * 1.1
    h = up / tall
    lift = clamp(h, 0, 1.3)
    sway = (0.2 if loop else 0.3) * lift**1.3 * perlin(x * 0 + 3.5, h * 1.5 - s * 4, seed, py=4)
    sway = sway + 0.09 * lift * perlin(x * 2.2, h * 3 - s * 8, seed + 1, py=8)
    cx = x - sway
    belly = np.where(h < 0.24, np.sqrt(clamp(1 - ((0.24 - h) / 0.24) ** 2)), clamp((1 - h) / 0.76) ** 0.85)
    q = np.abs(cx) / wide
    rough = (0.34 if loop else 0.75) * perlin(cx * 4.2, h * 2.4 - s * 8, seed + 2, py=8) * smooth(0.1, 0.55, h)
    f = belly - q + rough - eat * (1.05 - 0.55 * q + 0.8 * perlin(cx * 3, h * 3.5 - s * 8, seed + 3, py=8))
    f = np.where((h < 0) | (h > 1.15), -1, f)
    return x, y, h, f


def fire_frame(i, t):
    _, _, h, f = flame_cell(i, t)
    tone, alpha = bands((f, RIM), (f - 0.2, BODY), (f - 0.42 - 0.25 * clamp(h), CORE))
    return finish(tone, alpha, 4)


def wisp_frame(i, t):
    x, y, h, f = flame_cell(i, t, True, 70)
    d = np.hypot(x * 1.0, y - 0.42)
    tone, alpha = bands((f, RIM), (f - 0.17, BODY), (np.minimum(f - 0.4, 0.62 - h), CORE), (0.2 - d, CORE))
    return finish(tone, alpha, 4, 0.35, 0.05)


def puffs(p, x, y, t, eat, seed):
    """Cartoon smoke from (cx, cy, r) balls: one silhouette, lit from the upper left, eaten by soft holes."""
    wob = 0.05 * perlin(x * 3 + t, y * 3, seed, 24)

    def lump(dx, dy, k):
        return np.max([(r * k - np.hypot(x - cx + r * dx, y - cy + r * dy)) / 1 for cx, cy, r in p], axis=0) - wob

    f = lump(0, 0, 1)
    if eat > 0:
        f = np.minimum(f, perlin(x * 2.3 + 7, y * 2.3 + t * 0.8, seed + 5) * 0.55 + 0.55 - eat * 1.25 + 0.5 * np.minimum(f, 0.3))
    tone, alpha = bands((f, RIM), (np.minimum(f - 0.012, lump(0.13, 0.17, 0.9)), BODY), (np.minimum(f - 0.02, lump(0.24, 0.3, 0.62)), CORE))
    for cx, cy, r in p[len(p) // 2 :]:  # a few inner folds
        d = np.hypot(x - cx, y - cy) + wob
        fold = (np.abs(d - r * 0.93) < r * 0.05 * clamp((x - cx + y - cy) / r)) & (f > 0.05)
        tone = np.where(fold, RIM, tone)
    return tone.astype(np.float32), alpha


def smoke_frame(i, t):
    x, y = field(256)
    rng = np.random.default_rng(6)
    grow = 0.42 + 0.58 * (1 - (1 - t) ** 2.4)
    p = []
    for k in range(9):
        a, d = k * 2.4 + 0.5, 0.52 * math.sqrt((k + 0.3) / 9)
        r = rng.uniform(0.24, 0.37) * (1.05 - 0.3 * d)
        p.append((math.cos(a) * d * grow, math.sin(a) * d * grow - 0.06 * t, r * grow * (1 - 0.12 * t)))
    p.sort(key=lambda q: q[1])
    return finish(*puffs(p, x, y, t, max(0, (t - 0.34) / 0.66) ** 1.15, 60), 4)


def dust_frame(i, t):
    x, y = field(256)
    rng = np.random.default_rng(16)
    out = 1 - (1 - t) ** 2.6
    p = []
    for k in range(13):
        s = (k / 12) * 2 - 1
        size = rng.uniform(0.13, 0.22) * (0.5 + 0.8 * out) * (1 - 0.25 * t)
        height = rng.uniform(0.02, 0.36) * (1 - s * s * 0.6)
        p.append((s * 0.72 * out, 0.66 - height * out * 1.6 - size * 0.3, size))
    p.sort(key=lambda q: q[1])
    tone, alpha = puffs(p, x, y, t, max(0, (t - 0.3) / 0.7) ** 1.1, 90)
    c = Paint(256)
    for _ in range(12):
        a, sp = rng.uniform(-PI * 0.93, -PI * 0.07), rng.uniform(0.6, 1.15)
        px, py = math.cos(a) * sp * out * 0.85, 0.62 + math.sin(a) * sp * out + 0.75 * t * t
        c.dot(px, min(py, 0.9), 0.034 * (1 - t) * rng.uniform(0.6, 1.3), BODY)
    t2, a2 = c.arrays()
    return finish(np.where(a2 > 0, t2, tone), np.maximum(alpha, a2), 4)


def arc_frame(i, t):
    rng = np.random.default_rng(500 + i)
    c = Paint(256)
    strength = (0.6, 1, 1, 0.85)[i % 4]
    y0, y1 = rng.uniform(-0.3, 0.3, 2)
    bolt(c, (-0.92, y0), (0.92, y1), rng, 0.05 * strength, 0.15, 4, 4 if i % 4 else 2, CORE, False, 0.032)
    if i % 4 != 3:
        bolt(c, (-0.6, -y0), (0.7, -y1 * 1.4), rng, 0.02 * strength, 0.17, 4, 1, BODY, False)
    return c.done(0.5, 0.03)


def splash_frame(i, t):
    c = Paint(256)
    rng = np.random.default_rng(22)
    rise = math.sin(min(1, t * 1.55 + 0.1) * PI)
    rx = 0.22 + 0.4 * (1 - (1 - t) ** 2)
    ry, base = rx * 0.27, 0.6
    n = 11
    order = sorted(range(n), key=lambda k: math.sin(TAU * k / n))
    wall = max(0, rise) * 0.5
    for k in order:
        a = TAU * k / n + 0.12
        size, sp = rng.uniform(0.8, 1.2), 1.0
        bx, by = math.cos(a) * rx, base + math.sin(a) * ry
        front = math.sin(a) > 0
        v = BODY if front else RIM
        ln = wall * size * (1.05 if front else 1.25)
        if ln > 0.03:
            tip = (bx * (1.3 + 0.45 * t), by - ln * 1.35)
            s = bez((bx, by), (bx * 0.98, by - ln * 0.75), tip, n=26)
            w = 0.02 + rx * 0.42 * np.linspace(1, 0, 26) ** 1.7
            c.stroke(s, w, v)
            c.dot(*tip, 0.043 * size, v)
            if front:
                c.stroke(s[3:20] + (-0.02, 0), both(17, 0.013, 0.6), CORE)
        fly = max(0, t - 0.16)
        px = bx * (1.2 + 1.0 * fly * sp)
        py = by - 1.55 * size * fly + 2.05 * fly * fly - 0.32
        if 0.2 < t < 0.93 and py < 0.75:
            r = 0.042 * size * (1.1 - t)
            c.stroke([(px, py - r * 1.5), (px, py)], np.array([0.1, 1]) * r, v)
            c.dot(px - r * 0.25, py - r * 0.1, r * 0.4, CORE)
    fade = 1 - smooth(0.7, 1.0, t)
    e = arc(1, 0, TAU, 80)
    if fade > 0.02:
        k = 1 + 0.25 * t
        c.stroke(e * (rx * k, ry * k) + (0, base), 0.034 * fade, BODY, closed=True)
        c.stroke(e[42:76] * (rx * k * 0.98, ry * k * 0.98) + (0, base), both(34, 0.014 * fade, 0.5), CORE)
        c.stroke(e * (rx * k * 1.3, ry * k * 1.3) + (0, base), 0.012 * fade, RIM, closed=True)
    return c.done()


def flutter(shape):
    def frame(i, t):
        a = TAU * i / 16
        c = Paint(256)
        turn = math.cos(a)
        k = c.at(0.14 * math.sin(a), 0.08 * math.cos(2 * a), 0.55 * math.sin(a) + 0.4)
        flat = 0.16 + 0.84 * abs(turn)
        back = turn < 0
        k = k.at(0, 0, 0, flat, 1)
        if shape == "petal":
            petal(k.at(0, 0.62), 1.3, 0.36, RIM if back else BODY)
            petal(k.at(-0.05, 0.42), 0.92, 0.25, BODY if back else CORE)
            k.stroke(bez((0, 0.55), (0.05, 0.1), (0.02, -0.3)), np.linspace(0.02, 0.004, 28), RIM)
        else:
            leaf(k.at(0, 0.66), 1.36, 0.27, RIM if back else BODY, False, 0.18)
            half = bez((0, 0.66), (0.18 * 1.36, -0.02), (0, -0.7), n=40)
            th = np.linspace(0, 1, 40)
            w = 0.27 * 1.36 * np.sin(PI * th**0.75) ** 0.9 * (1 - 0.25 * th)
            k.poly(np.concatenate([half, (half - np.stack([w * 0.94, 0 * w], -1))[::-1]]), BODY if back else CORE)
            k.stroke(half[:36], np.linspace(0.024, 0.005, 36), DEEP)
            k.stroke([(0, 0.64), (-0.05, 0.88)], [0.025, 0.018], RIM)
        return c.done()

    return frame


def drops_field(x, y, balls):
    """Liquid: balls that melt together where they touch."""
    f = np.zeros_like(x)
    for cx, cy, r in balls:
        f += (r * r) / ((x - cx) ** 2 + (y - cy) ** 2 + 1e-5)
    return f - 1


def splat_balls(seed, n, reach, size, grow=1.0):
    rng = np.random.default_rng(seed)
    out = [(0.0, 0.0, size * grow)]
    for k in range(n):
        a = TAU * (k + rng.uniform(-0.35, 0.35)) / n
        far = max(size * 1.15, reach * rng.uniform(0.55, 1.0)) * grow
        r = rng.uniform(0.028, 0.062) * (0.4 + 0.6 * grow)
        for s in np.linspace(size * 0.8 / reach, 1, 9):  # a thinning neck, then the drop
            out.append((math.cos(a) * far * s, math.sin(a) * far * s, r * (0.42 if s < 0.99 else 1.0)))
        if rng.random() < 0.6:
            q = min(0.93, far + rng.uniform(0.09, 0.17) * grow)
            out.append((math.cos(a) * q, math.sin(a) * q, r * 0.4))
    return out


def ink_frame(i, t):
    x, y = field(256)
    g = (1 - (1 - min(1, t * 1.35 + 0.08)) ** 3) ** 0.9
    f = drops_field(x, y, splat_balls(33, 13, 0.8, 0.27, g))
    dry = max(0, t - 0.72) / 0.28
    if dry:
        f = np.where(perlin(x * 7, y * 7, 3) * 0.5 + 0.5 < dry * 0.95 - 0.1 * clamp(f, 0, 2), -1, f)
    shine = np.minimum(0.03 - np.abs(np.hypot(x, y) - 0.2 * g), -(x + y) - 0.12 * g)
    tone, alpha = bands((f, BODY), (np.minimum(f - 0.5, 1), CORE), (np.where(f > 0, shine, -1), RIM))
    return finish(tone, alpha, 4)


def orb_frame(i, t):
    x, y = field(256)
    r, a = np.hypot(x, y) / 0.86, np.arctan2(y, x)
    turn = TAU * i / 16
    arms = 3
    p = (a * arms + 5.2 * r**0.7 - turn) / TAU % 1
    n = perlin(p * 0 + r * 3, np.cos(a * arms + 5.2 * r**0.7 - turn) * 1.5 + 5, 4) * 0.12
    s = 0.5 - np.abs(p - 0.5) * 2 * 0.5 + n
    body = 1 - r
    swirl = np.minimum(s - 0.27 + 0.1 * r, 0.95 - r)
    hot = np.minimum(s - 0.385 + 0.03 * r, 0.88 - r)
    rim = 0.05 - np.abs(r - 0.93)
    tone, alpha = bands((body, RIM), (swirl, BODY), (rim, BODY), (hot, CORE), (0.27 + n - r, CORE))
    return finish(tone, alpha, 4, 0.4, 0.04)


def shatter_frame(i, t):
    c = Paint(256)
    rng = np.random.default_rng(77)
    n = 9
    ang = np.sort((np.arange(n) + rng.uniform(-0.28, 0.28, n)) / n * TAU)
    hull = polar(1, ang) * (0.44, 0.66)
    hub = np.array([0.04, -0.08])
    mid = hub + (hull - hub) * rng.uniform(0.42, 0.62, n)[:, None]
    out = 1 - (1 - max(0, t - 0.06)) ** 2.4
    pieces = []
    for k in range(n):
        j = (k + 1) % n
        pieces += [[hub, mid[k], mid[j]], [mid[k], hull[k], hull[j], mid[j]]]
    for p in pieces:
        p = np.array(p)
        ctr = p.mean(0)
        d = ctr / max(np.hypot(*ctr), 0.12)
        spin, sp = rng.uniform(-2.4, 2.4), rng.uniform(0.35, 0.75)
        size = 1 - 0.75 * t**2.2
        pos = ctr + d * out * sp + (0, 0.35 * t * t)
        pos = np.clip(pos, -0.92, 0.92)
        k = c.at(pos[0], pos[1], spin * out, size * (1 - 0.55 * out * abs(math.sin(spin * 2 + t * 5))), size)
        q = (p - ctr) * (0.985 if t > 0 else 1)
        tones = rng.permutation([RIM, BODY, CORE])
        k.poly(q, tones[0])
        k.poly([q[0], q[1], (0, 0)], tones[1])
        k.poly([q[1], q[2], (0, 0)], tones[2])
        if t < 0.35:
            k.stroke(q, 0.008, CORE, closed=True)
    if 0 < i < 5:
        c.glint(0, 0, (0.55, 0.95, 0.7, 0.35)[i - 1], 4, 0.07, CORE)
    return c.done(0.25, 0.03)


# ---------------------------------------------------------------- strips, seamless left to right


def strip_field(ss=4):
    x, y = field(512, 128, ss)
    return (x + 4) / 8, y  # u 0..1 along, v -1..1 across


def strip_done(tone, alpha, ss=4, **k):
    """Halo has to wrap round too, so finish three copies and keep the middle one."""
    im = finish(np.tile(tone, (1, 3)), np.tile(alpha, (1, 3)), ss, **k)
    return im.crop((512, 0, 1024, 128))


def strip_paint(draw):
    c = Paint(512, 128)
    for s in (-8, 0, 8):
        draw(c.at(s))
    return strip_done(*c.arrays())


def strip_flame():
    u, v = strip_field()
    n = perlin(u * 8 - 0, v * 1.6 + 4, 1, 8) * 0.5 + perlin(u * 16, v * 2.6, 2, 16) * 0.32
    f = 0.62 - np.abs(v + 0.14 * perlin(u * 4, v * 0 + 0.5, 7, 4)) + n * (0.35 + 0.6 * np.abs(v))
    f = np.minimum(f, 0.97 - np.abs(v))
    return strip_done(*bands((f, RIM), (f - 0.2, BODY), (f - 0.42, CORE)))


def strip_lightning():
    rng = np.random.default_rng(8)

    def wire(amp, w, rim, knots, seed):
        r = np.random.default_rng(seed)
        ys = r.uniform(-amp, amp, knots)
        ys[-1] = ys[0]
        xs = np.linspace(-4, 4, knots)
        xs[1:-1] += r.uniform(-0.12, 0.12, knots - 2)
        return np.stack([xs, ys], -1), w, rim

    wires = [wire(0.62, 0.03, 0, 15, 2), wire(0.7, 0.024, 0, 12, 3), wire(0.36, 0.085, 0.07, 17, 4)]
    forks = [(rng.integers(1, 15), rng.choice([-1, 1]), rng.uniform(0.35, 0.6)) for _ in range(6)]

    def draw(c):
        for pts, w, rim in wires:
            if rim:
                c.stroke(pts, w + rim, RIM)
                for k, sd, ln in forks:
                    f = zigzag(pts[k], pts[k] + (0.6, sd * ln), np.random.default_rng(int(k)), 0.15, 2)
                    c.stroke(np.clip(f, (-99, -0.92), (99, 0.92)), np.linspace(0.05, 0, len(f)), BODY)
            c.stroke(pts, w, CORE if rim else BODY)

    return strip_paint(draw)


def strip_water():
    u, v = strip_field()
    lane = v + 0.1 * np.sin(TAU * (2 * u + 0.12 * v)) + 0.06 * np.sin(TAU * 3 * u + 2)
    n = perlin(u * 5, lane * 4.2, 12, 5) + 0.35 * perlin(u * 10, lane * 9, 13, 10)
    edge = 0.84 + 0.09 * np.sin(TAU * 4 * u + 1) * np.sign(v) - np.abs(v)
    foam = np.minimum(edge, 0.09 - edge + 0.05 * np.sin(TAU * 6 * u))
    return strip_done(*bands((edge, RIM), (np.minimum(edge, n + 0.12), BODY), (np.minimum(edge - 0.06, n - 0.42), CORE), (foam, CORE)))


def strip_wind():
    u, v = strip_field()
    n = perlin(u * 3, v * 7.5, 14, 3) + 0.4 * perlin(u * 5, v * 17, 15, 5)
    f = np.minimum(n - 0.18 - 0.25 * v * v, 0.95 - np.abs(v))
    return strip_done(*bands((f, RIM), (f - 0.1, BODY), (f - 0.26, CORE)))


def strip_rope():
    u, v = strip_field()
    k = 12
    edge = 0.62 + 0.09 * np.abs(np.sin(PI * (u * k + v * 0.55 * np.sign(v)))) - np.abs(v)
    p = (u * k + v * 0.62 + 0.12 * np.sin(v * PI)) % 1
    groove = 0.07 - np.minimum(p, 1 - p)
    hair = np.sin(TAU * (p * 3 + v * 0.4)) - 0.86
    tone, alpha = bands((edge, BODY), (np.minimum(edge, 0.2 - np.abs(p - 0.36)), CORE), (np.minimum(edge, hair), RIM), (np.minimum(edge, groove), DEEP))
    return strip_done(tone, alpha)


def strip_thread():
    def draw(c):
        x = np.linspace(-4, 4, 240)
        for k, (amp, m, ph, w, v) in enumerate(
            ((0.62, 2, 0.4, 0.022, RIM), (0.5, 3, 2.2, 0.026, BODY), (0.68, 2, 3.6, 0.018, RIM), (0.36, 3, 5.2, 0.03, CORE), (0.2, 1, 1.0, 0.04, CORE))
        ):
            c.stroke(np.stack([x, amp * np.sin(TAU * m * (x + 4) / 8 + ph)], -1), w * (1 + 0.35 * np.sin(TAU * (x + 4) / 8 * 4 + k)), v)

    return strip_paint(draw)


def strip_ink():
    u, v = strip_field()
    n = perlin(u * 3, v * 9, 41, 3) + 0.5 * perlin(u * 6, v * 24, 42, 6)
    edge = 0.8 - np.abs(v) + 0.09 * perlin(u * 9, v * 0 + np.sign(v) * 3 + 5.5, 43, 9)
    dry = n + 0.95 - 1.15 * np.abs(v - 0.05) ** 1.3
    f = np.minimum(edge, dry - 0.42)
    return strip_done(*bands((f, BODY), (np.minimum(f, dry - 0.62), CORE)))


def strip_energy():
    u, v = strip_field()
    a, b = 0.42 * np.sin(TAU * 2 * u), -0.42 * np.sin(TAU * 2 * u)
    wob = 0.05 * perlin(u * 14, v * 3, 51, 14)
    w = 0.09 + 0.05 * np.cos(TAU * 2 * u)
    f1, f2 = w - np.abs(v - a + wob), 0.14 - w + 0.05 - np.abs(v - b - wob)
    core = 0.13 + 0.04 * np.sin(TAU * 6 * u) - np.abs(v + wob)
    halo = 0.66 + 0.16 * np.abs(np.sin(TAU * 2 * u)) - np.abs(v) + wob
    line = np.minimum(halo, 0.045 - halo)
    return strip_done(*bands((f1 + 0.05, RIM), (f2 + 0.05, RIM), (line, BODY), (f1, BODY), (f2, BODY), (core + 0.08, BODY), (core, CORE)), glow=0.5, spread=0.05)


def strip_chain():
    def draw(c):
        n = 6
        step = 8 / n
        for k in range(n):  # links seen edge-on
            x = -4 + step * (k + 1)
            for w, v in ((0.15, DEEP), (0.11, BODY), (0.035, CORE)):
                c.stroke([(x - 0.36, 0), (x + 0.36, 0)], w, v)
        for k in range(n):  # links seen from the front, open in the middle
            x = -4 + step * (k + 0.5)
            t = np.linspace(0, TAU, 90, endpoint=False)
            s = np.stack([x + 0.3 * np.sign(np.cos(t)) + 0.27 * np.cos(t), 0.4 * np.sin(t)], -1)
            for w, v in ((0.15, DEEP), (0.115, BODY)):
                c.stroke(s, w, v, closed=True)
            c.stroke(s[50:80] * (1, 1) + (0, -0.02), both(30, 0.045, 0.5), CORE)

    return strip_paint(draw)


def strip_vine():
    def draw(c):
        x = np.linspace(-4, 4, 200)
        y = 0.26 * np.sin(TAU * 2 * (x + 4) / 8)
        c.stroke(np.stack([x, -y * 0.9 + 0.05], -1), 0.03, RIM)
        for k in range(12):
            px = -4 + 8 * (k + 0.5) / 12
            py = 0.26 * math.sin(TAU * 2 * (px + 4) / 8)
            up = k % 2 == 0
            v = c.at(px, py, (0.75 if up else PI - 0.75))
            leaf(v, 0.62 if k % 3 else 0.74, 0.3, BODY if k % 3 else CORE)
        c.stroke(np.stack([x, y], -1), 0.062, RIM)
        c.stroke(np.stack([x, y - 0.02], -1), 0.024, CORE)
        for k in range(4):
            curl(c.at(-3.3 + 2 * k, 0.56 if k % 2 else -0.56), 0.2, 0.12, 1.2, BODY, 1 if k % 2 else -1)

    return strip_paint(draw)


def strip_sound():
    def draw(c):
        n = 56
        for k in range(n):
            u = (k + 0.5) / n
            h = 0.09 + 0.8 * abs(math.sin(TAU * u * 1.5)) ** 1.3 * (0.35 + 0.65 * abs(math.sin(TAU * u * 9.5 + 1)))
            c.stroke([(-4 + 8 * u, -h), (-4 + 8 * u, h)], 0.034, CORE if h > 0.4 else BODY)

    return strip_paint(draw)


def strip_ray():
    u, v = strip_field(1)
    beam = np.exp(-((v / 0.42) ** 2))
    n = 0.5 + 0.5 * perlin(u * 2, v * 9, 61, 2)
    a = clamp(beam * (0.5 + 0.55 * n) + np.exp(-((v / 0.09) ** 2)) * 0.6) * smooth(1, 0.8, np.abs(v))
    return strip_done(np.ones_like(u), a.astype(np.float32), 1)


def strip_ribbon():
    """Silk: two edges that cross, so the band turns over and shows its darker back."""
    u, v = strip_field()
    p = TAU * u * 2
    a = 0.68 * np.sin(p)
    b = 0.68 * np.sin(p + 1.9) * 0.9
    top, bot = np.minimum(a, b), np.maximum(a, b)
    f = np.minimum(v - top + 0.03, bot - v + 0.03)
    w = np.maximum(bot - top, 1e-3)
    q = (v - top) / w
    front = b > a
    fold = np.sin(TAU * (q * 1.6 + u * 2)) + 0.35 * np.sin(TAU * (q * 3.1 - u * 4))
    tone = np.where(front, np.where(fold > 0.75, CORE, BODY), np.where(fold > 0.7, 0.66, RIM * 0.9))
    tone = np.where((f < 0.05) & (f > 0), CORE, tone)
    return strip_done(tone.astype(np.float32), (f > 0).astype(np.float32))


def strip_stars():
    def draw(c):
        rng = np.random.default_rng(66)
        for k in range(120):
            x, y = rng.uniform(-4, 4), np.clip(rng.normal(0, 0.3), -0.85, 0.85)
            c.dot(x, y, rng.choice([0.016, 0.026, 0.045], p=[0.55, 0.32, 0.13]), rng.choice([RIM, BODY, CORE]))
        for k in range(11):
            x, y = -4 + 8 * (k + rng.uniform(0.2, 0.8)) / 11, rng.uniform(-0.5, 0.5)
            c.glint(x, y, rng.uniform(0.18, 0.42), 4, 0.1)

    return strip_paint(draw)


def strip_smoke():
    x, y = field(512, 128)
    rng = np.random.default_rng(71)
    balls = []
    for k in range(34):
        cx, r = -4 + 8 * k / 34, rng.uniform(0.3, 0.46)
        cy = 0.42 * (-1) ** k * rng.uniform(0.2, 1)
        balls += [(cx + s, cy, r) for s in (-8, 0, 8) if abs(cx + s) < 4.6]
    balls.sort(key=lambda b: b[1])
    balls = balls[::2] + balls[1::2]
    return strip_done(*puffs(balls, x, y, 0, 0, 72))


# ---------------------------------------------------------------- the 21 magic circles


def ticks(c, n, r0, r1, w, v=1.0, start=0.0, skip=0):
    for i, k in c.spin(n, start):
        if not skip or i % skip:
            k.stroke([(0, -r0), (0, -r1)], w, v)


def frame_rings(c, r=0.95, thick=0.012, gap=0.03):
    c.ring(r, thick)
    c.ring(r - gap, thick * 0.35)


def circle_fire(c):
    for i, k in c.spin(18):
        big = i % 2 == 0
        tongue(k.at(0, -0.7), 0.29 if big else 0.2, 0.2, 0.3)
        if big:
            k.stroke(bez((0, -0.735), (-0.03, -0.78), (0.03, -0.85)), tail(28, 0.016, 0.3), 1, 0)
    c.ring(0.7, 0.012)
    c.ring(0.665, 0.004)
    rune_ring(c, 0.585, 18, 0.045, 101)
    c.ring(0.505, 0.006)
    for i, k in c.spin(9):  # licks that lean round the hearth
        s = bez((0, -0.2), (0.2, -0.24), (0.22, -0.42), (0.02, -0.485), n=44)
        k.stroke(s, tail(44, 0.038, 0.4))
    c.ring(0.185, 0.008)
    tongue(c.at(0, 0.12), 0.27, 0.27, 0.28)
    c.stroke(bez((0, 0.085), (-0.05, 0.04), (0.02, -0.04)), tail(28, 0.03, 0.3), 1, 0)


def circle_water(c):
    c.ring(0.955, 0.006)
    for i, k in c.spin(12):  # crests chasing each other
        curl(k.at(0, -0.79, 0.25), 0.125, 0.13, 1.25)
        k.stroke(arc(0.69, -PI / 2 - 0.02, -PI / 2 + 0.5, 30), tail(30, 0.02, 0.35))
    for r, amp, n, w in ((0.625, 0.016, 16, 0.009), (0.585, 0.016, 16, 0.005)):
        t = np.linspace(0, TAU, 480, endpoint=False)
        c.stroke(polar(r + amp * np.sin(n * t), t), w, closed=True)
    rune_ring(c, 0.49, 14, 0.042, 102)
    c.ring(0.415, 0.005)
    for i, k in c.spin(5):  # currents that meet in the middle
        t = np.linspace(0, 1, 60)
        k.stroke(polar(0.39 * (1 - t) ** 0.8 + 0.02, -PI / 2 + 2.3 * t), tail(60, 0.05, 0.3))
        k.dot(0.0 + 0.16, -0.32, 0.017)
    c.dot(0, 0, 0.05)


def dendrite(k, r0, r1, w, n=5, spread=0.2):
    k.stroke([(0, -r0), (0, -r1)], np.array([w, w * 0.35]))
    for j in range(n):
        y = r0 + (r1 - r0) * (0.25 + 0.62 * j / n)
        ln = spread * (r1 - r0) * (1 - 0.6 * abs(j / n - 0.35) * 1.6)
        for s in (-1, 1):
            k.stroke([(0, -y), (s * ln * 0.87, -y - ln * 0.5)], np.array([w * 0.8, w * 0.15]))
            m = (s * ln * 0.5, -y - ln * 0.29)
            k.stroke([m, (m[0], m[1] - ln * 0.34)], np.array([w * 0.5, w * 0.12]))


def circle_ice(c):
    frame_rings(c)
    hexa = polar(1, np.arange(6) * TAU / 6 - PI / 2)
    c.stroke(hexa * 0.9, 0.006, closed=True)
    for i, k in c.spin(6):
        dendrite(k, 0.1, 0.76, 0.017, 6, 0.36)
        k.poly([(0, -0.885), (0.03, -0.825), (0, -0.77), (-0.03, -0.825)])
    for i, k in c.spin(6, PI / 6):
        k.stroke([(0, -0.3), (0, -0.56)], [0.004, 0.012])
        q = np.array([(0, -0.735), (0.052, -0.65), (0, -0.565), (-0.052, -0.65)])
        k.stroke(q, 0.007, closed=True)
        k.poly([(0, -0.735), (0.052, -0.65), (0, -0.65)])
        for s in (-1, 1):
            rune(k.at(s * 0.235, -0.71, s * 0.32), np.random.default_rng(10 + i), 0.036, 0.11)
    c.stroke(hexa * 0.24, 0.008, closed=True)
    c.stroke(hexa * 0.1, 0.014, closed=True)


def circle_lightning(c):
    frame_rings(c)
    rng = np.random.default_rng(6)
    for r, w, m in ((0.83, 0.013, 42), (0.79, 0.005, 42)):
        t = np.arange(m) * TAU / m
        c.stroke(polar(r + 0.03 * np.where(np.arange(m) % 2, 1, -1) * (1 + (np.arange(m) % 3 == 0)), t), w, closed=True)
    for i, k in c.spin(7):
        z = np.array([(0.02, -0.16), (-0.045, -0.36), (0.035, -0.4), (-0.02, -0.72)])
        k.stroke(z, np.array([0.006, 0.03, 0.028, 0.0]))
        k.stroke([z[1], (-0.12, -0.5)], [0.012, 0])
        k.stroke([z[2], (0.115, -0.56)], [0.012, 0])
    for i, k in c.spin(7, PI / 7):
        rune(k.at(0, -0.66), rng, 0.05, 0.1)
        k.stroke(arc(0.53, -PI / 2 - 0.26, -PI / 2 + 0.26, 24), both(24, 0.011, 0.6))
        k.dot(0, -0.47, 0.012)
    c.ring(0.155, 0.009)
    c.glint(0, 0, 0.13, 7, 0.32)


def circle_wind(c):
    for i, k in c.spin(3):
        k.stroke(arc(0.94, 0.05, 1.85, 90), tail(90, 0.022, 0.8))
        k.stroke(arc(0.885, 0.35, 1.6, 70), tail(70, 0.009, 0.8))
    for i, k in c.spin(9):  # gusts that wind in to the still middle
        t = np.linspace(0, 1, 80)
        k.stroke(polar(0.84 - 0.62 * t**0.85, 2.5 * t), tail(80, 0.036, 0.35))
        k.stroke(polar(0.8 - 0.5 * t, 0.16 + 2.0 * t), tail(80, 0.008, 0.4))
    c.ring(0.19, 0.006)
    curl(c.at(0.01, 0.0), 0.15, 0.1, 1.6)


def circle_earth(c):
    rng = np.random.default_rng(31)
    a = 0.0
    n = 14
    for i in range(n):  # a ring of fitted stones
        ln = TAU / n
        a0, a1 = a + 0.018, a + ln - 0.018
        o = 0.955 - rng.uniform(0, 0.035)
        p = np.concatenate([arc(o, a0 + 0.03, a1 - 0.03, 10), [polar(o - 0.035, a1)], arc(0.77, a1, a0, 10), [polar(o - 0.035, a0)]])
        c.poly(p)
        mid = (a0 + a1) / 2
        k = c.at(*polar(0.855, mid), mid + PI / 2)
        k.poly(np.array([(-0.13, -0.05), (0.13, -0.05), (0.125, 0.05), (-0.125, 0.05)]), 1, 0)
        rune(k, rng, 0.04, 0.12)
        a += ln
    c.ring(0.72, 0.007)
    hept = polar(1, np.arange(7) * TAU / 7 - PI / 2)
    c.stroke(hept * 0.69, 0.016, closed=True)
    for i, k in c.spin(7):  # strata
        for j, r in enumerate((0.6, 0.545, 0.49, 0.435)):
            h = math.tan(PI / 7) * r * 0.9 * (1 - 0.14 * j)
            y = -r * math.cos(PI / 7)
            kk = k.at(rot=PI / 7)
            kk.stroke([(-h, y), (-h * 0.2, y), (-h * 0.1, y - 0.016), (h * 0.35, y - 0.016), (h * 0.45, y), (h, y)], 0.013 - 0.0025 * j)
    for i, k in c.spin(5):  # the heart stone, split in five
        k.poly([(0, -0.055), (0.145, -0.215), (0.055, -0.3), (-0.09, -0.285), (-0.12, -0.2)])
        k.stroke([(0.01, -0.13), (0.03, -0.22), (-0.03, -0.26)], [0.004, 0.009, 0.0], 1, 0)


def circle_nature(c):
    t = np.linspace(0, TAU, 500, endpoint=False)
    for ph in (0, PI):  # two stems plaited into a wreath
        c.stroke(polar(0.79 + 0.028 * np.sin(12 * t + ph), t), 0.011, closed=True)
    for i, k in c.spin(24):
        out = i % 2 == 0
        leaf(k.at(0, -0.8 if out else -0.77, 0.55 if out else PI - 0.6), 0.17 if out else 0.14, 0.27)
        if i % 4 == 1:
            k.dot(0, -0.9, 0.018)
            k.stroke([(0, -0.8), (0, -0.89)], 0.005)
    for i, k in c.spin(6):  # roots reach in, forking
        s = bez((0, -0.6), (0.08, -0.5), (-0.07, -0.38), (0.02, -0.24))
        k.stroke(s, np.linspace(0.02, 0.003, 28))
        for j, sd in ((7, 1), (13, -1), (18, 1)):
            k.stroke(bez(s[j], s[j] + (sd * 0.05, 0.01), s[j] + (sd * 0.075, 0.09)), np.linspace(0.01, 0.0015, 28))
        k.stroke(arc(0.62, -PI / 2 - 0.44, -PI / 2 + 0.44, 40), both(40, 0.013, 0.5))
    for i, k in c.spin(6, PI / 6):
        leaf(k.at(0, -0.4), 0.17, 0.25)
    c.ring(0.225, 0.006)
    flower(c, 0.2, 5)


def circle_light(c):
    c.ring(0.6, 0.012)
    c.ring(0.565, 0.004)
    for i, k in c.spin(36):
        ln = (0.965, 0.76, 0.85, 0.76)[i % 4]
        s = np.linspace((0, -0.63), (0, -ln), 24)
        k.stroke(s, tail(24, 0.02 if i % 4 == 0 else 0.011, 0.12))
    for i, k in c.spin(9, PI / 9):
        k.ring(0.028, 0.006, x=0, y=-0.905)
    for i, k in c.spin(9):  # lenses
        s = bez((0, -0.16), (0.13, -0.34), (0, -0.535), n=40)
        k.stroke(np.concatenate([s, (s * (-1, 1))[::-1]]), 0.007, closed=True)
        k.glint(0, -0.37, 0.09, 4, 0.14)
        k.at(rot=PI / 9).stroke(np.linspace((0, -0.52), (0, -0.2), 20), tail(20, 0.013, 0.2))
    c.ring(0.125, 0.007)
    c.glint(0, 0, 0.125, 9, 0.35)


def circle_time(c):
    frame_rings(c, 0.955, 0.013, 0.032)
    ticks(c, 120, 0.865, 0.895, 0.0028)
    ticks(c, 24, 0.835, 0.895, 0.0075)
    c.ring(0.815, 0.005)
    for i, k in c.spin(12):  # hour marks as drops of sand, no numbers
        k.stroke(np.linspace((0, -0.795), (0, -0.7), 20), tail(20, 0.018, 0.3))
    c.ring(0.67, 0.011)
    for (x, y, r, n) in ((0.0, -0.36, 0.255, 30), (0.312, 0.18, 0.255, 24), (-0.312, 0.18, 0.255, 20)):
        k = c.at(x, y)
        k.ring(r, 0.008)
        ticks(k, n, r - 0.05, r - 0.02, 0.004)
        k.ring(r * 0.66, 0.0035)
        a = x * 5 + y * 3 + 0.6
        for ang, ln, w in ((a, 0.19, 0.012), (a + 2.1, 0.125, 0.016)):
            k.at(rot=ang).stroke(np.linspace((0, 0.035), (0, -ln), 20), tail(20, w, 0.5))
        k.dot(0, 0, 0.022)
        k.dot(0, 0, 0.009, 1, 0)
    for i, k in c.spin(3, PI):
        k.stroke(arc(0.59, -PI / 2 - 0.36, -PI / 2 + 0.36, 40), both(40, 0.014, 0.5))
        k.glint(0, -0.5, 0.05)
    c.dot(0, 0, 0.03)


def circle_space(c):
    frame_rings(c)
    e = arc(1, 0, TAU, 220)
    ticks(c, 60, 0.87, 0.895, 0.003)
    for i, k in c.spin(24):  # space sagging into the well
        t = np.linspace(0, 1, 40)
        k.stroke(polar(0.84 - 0.58 * t, -PI / 2 + 0.95 * t**2.2), np.linspace(0.0028, 0.0045, 40))
    for j in range(6):
        c.ring(0.27 + 0.57 * (j / 5) ** 0.72, 0.0032)
    for r, a, m, tilt in ((0.7, 0.5, 0.075, 0.4), (0.585, 2.7, 0.052, -0.5), (0.74, 4.1, 0.045, 0.2), (0.47, 5.3, 0.036, 0.9)):
        p = polar(r, a)
        c.dot(*p, m * 1.75, 1, 0)
        k = c.at(*p, tilt)
        k.stroke(e * (m * 1.65, m * 0.42), 0.0055, closed=True)
        k.dot(0, 0, m * 1.05, 1, 0)
        k.dot(0, 0, m * 0.86)
        k.stroke(e[2:109] * (m * 1.65, m * 0.42), 0.012, 1, 0)
        k.stroke(e[:111] * (m * 1.65, m * 0.42), 0.0055)
    c.dot(0, 0, 0.245, 1, 0)
    for r, w in ((0.24, 0.004), (0.215, 0.007), (0.18, 0.012)):
        c.ring(r, w)
    for i, k in c.spin(6):  # light pulled in
        t = np.linspace(0, 1, 40)
        k.stroke(polar(0.165 - 0.12 * t, 1.9 * t), tail(40, 0.013, 0.2))
    rng = np.random.default_rng(5)
    for i, k in c.spin(10, 0.31):
        k.glint(0, -rng.uniform(0.62, 0.8), rng.uniform(0.02, 0.045))


def circle_shadow(c):
    rng = np.random.default_rng(12)
    c.poly(np.concatenate([arc(0.95, 0, TAU, 200), arc(0.83, TAU, 0, 200, 0.045, -0.05)]))
    for i, k in c.spin(28):  # fingers of dark reaching in
        ln = rng.uniform(0.1, 0.27)
        s = bez((0, -0.8), (0.05, -0.8 + ln * 0.5), (rng.uniform(-0.05, 0.12), -0.8 + ln), n=30)
        k.stroke(s, np.linspace(0.032, 0, 30) * rng.uniform(0.6, 1))
    c.ring(0.5, 0.006)
    rune_ring(c, 0.435, 11, 0.04, 111)
    c.ring(0.37, 0.004)
    c.dot(0, 0, 0.3)  # eclipse: a dark disc with light only at its rim
    c.dot(0.022, -0.022, 0.268, 1, 0)
    for i, k in c.spin(5):
        t = np.linspace(0, 1, 40)
        k.stroke(polar(0.25 - 0.21 * t, 1.6 * t) * 0.9 + (0.012, -0.012), tail(40, 0.02, 0.3))
    for i, k in c.spin(7, 0.2):
        k.dot(0, -0.54, 0.011)


def circle_blood(c):
    n = 420
    t = np.linspace(0, TAU, n, endpoint=False)
    c.ring(0.95, 0.006)
    for m, base, amp, w, ph in ((9, 0.77, 0.115, 0.024, 0.0), (9, 0.77, 0.115, 0.011, PI)):  # silk ribbons woven round
        c.stroke(polar(base + amp * np.sin(m * t + ph), t), w * (0.42 + 0.58 * np.cos(m * t + ph) ** 2), closed=True)
    for i, k in c.spin(9, PI / 18):
        k.stroke(np.linspace((0, -0.745), (0, -0.815), 16)[::-1], tail(16, 0.02, 0.65))
    c.ring(0.6, 0.004)
    for i, k in c.spin(7):  # looping bows
        s = bez((0, -0.1), (0.33, -0.35), (0.17, -0.62), (0, -0.55), n=50)
        k.stroke(s, 0.004 + both(50, 0.022, 1.2))
        k.stroke(bez((0, -0.55), (-0.11, -0.5), (-0.09, -0.34), n=30), tail(30, 0.018, 0.25))
    c.ring(0.115, 0.006)
    c.stroke(np.concatenate([[(0, -0.085)], arc(0.045, -0.5, PI + 0.5, 30, 0, 0.025)]), 0.004, closed=True)
    c.dot(0, 0.025, 0.028)


def circle_sound(c):
    t = np.linspace(0, TAU, 1600, endpoint=False)
    c.ring(0.955, 0.005)
    for r, amp, f, env, w in ((0.8, 0.105, 96, 6, 0.0065), (0.49, 0.06, 60, 5, 0.006)):
        c.stroke(polar(r + amp * np.sin(f * t) * (0.18 + 0.82 * np.abs(np.cos(env * t / 2)) ** 2), t), w, closed=True)
    c.ring(0.655, 0.013)
    c.ring(0.615, 0.004)
    for i, k in c.spin(72):
        h = 0.02 + 0.075 * abs(math.sin(i * PI / 12)) * (0.6 + 0.4 * abs(math.sin(i * 1.7)))
        k.stroke([(0, -0.27), (0, -0.27 - h)], 0.0062)
    c.ring(0.245, 0.006)
    for r, w in ((0.05, 0.05), (0.11, 0.009), (0.165, 0.006)):
        c.ring(r / 1 if r > 0.06 else 0.025, w if r > 0.06 else 0.025)


def circle_illusion(c):
    frame_rings(c)
    for j in range(11):  # turning frames that seem to breathe
        s = 0.9 * 0.885**j
        q = polar(s, np.arange(5) * TAU / 5 + j * 0.135)
        mids = np.concatenate([bez(q[k], (q[k] + q[(k + 1) % 5]) * 0.56, q[(k + 1) % 5], n=20) for k in range(5)])
        c.stroke(mids, 0.012 - 0.0008 * j, closed=True)
    c.dot(0, 0, 0.29, 1, 0)
    c.ring(0.285, 0.006)
    lid = bez((-0.24, 0), (0, -0.24), (0.24, 0), n=50)
    c.poly(np.concatenate([lid, (lid * (1, -1))[::-1]]))
    lid = lid * 0.88
    c.poly(np.concatenate([lid, (lid * (1, -1))[::-1]]), 1, 0)
    t = np.linspace(0, 1, 120)
    c.stroke(polar(0.092 * (1 - t) + 0.004, 3.2 * TAU * t), 0.0095)
    for i, k in c.spin(5, 0.35):
        k.glint(0, -0.79, 0.05)


def circle_spirit(c):
    c.ring(0.95, 0.005)
    for i, k in c.spin(36):  # bead string
        k.dot(0, -0.9, 0.021 if i % 6 == 0 else 0.0115)
    for i, k in c.spin(9):  # ghost flames, all leaning one way
        tongue(k.at(0, -0.545, 0.32), 0.33, 0.21, 0.36)
        k.at(0, -0.575, 0.32).stroke(bez((0, 0), (-0.03, -0.06), (0.03, -0.12)), tail(28, 0.026, 0.3), 1, 0)
        k.at(rot=PI / 9).stroke(bez((0, -0.56), (-0.03, -0.65), (0.04, -0.76)), tail(28, 0.012, 0.3))
    c.ring(0.5, 0.009)
    c.ring(0.465, 0.0035)
    for i, k in c.spin(6):
        k.stroke(bez((0, -0.2), (0.12, -0.26), (0.02, -0.42)), tail(28, 0.02, 0.35))
        k.stroke(bez((0, -0.2), (-0.12, -0.26), (-0.02, -0.42)), tail(28, 0.012, 0.35))
        k.dot(0, -0.31, 0.016)
    c.ring(0.15, 0.006)
    tongue(c.at(0, 0.085), 0.21, 0.28, 0.25)


def circle_stars(c):
    frame_rings(c)
    ticks(c, 72, 0.875, 0.9, 0.003)
    c.ring(0.86, 0.004)
    rng = np.random.default_rng(29)
    pts = [polar(rng.uniform(0.62, 0.79), TAU * (i + rng.uniform(-0.25, 0.25)) / 17) for i in range(17)]
    inner = [polar(rng.uniform(0.38, 0.5), TAU * (i + rng.uniform(-0.3, 0.3)) / 9) for i in range(9)]
    links = [(pts[i], pts[(i + 1) % 17]) for i in range(17) if i % 5 != 4]
    links += [(inner[i], min(pts, key=lambda p: np.hypot(*(p - inner[i])))) for i in range(9)]
    links += [(inner[i], inner[(i + 1) % 9]) for i in range(9) if i % 3]
    for a, b in links:
        d = (b - a) / np.hypot(*(b - a))
        c.stroke([a + d * 0.035, b - d * 0.035], 0.0042)
    for i, p in enumerate(pts + inner):
        if i % 3 == 0:
            c.glint(*p, 0.062, 4, 0.12)
        else:
            c.dot(*p, 0.013 + 0.006 * (i % 2))
    c.ring(0.29, 0.005)
    c.glint(0, 0, 0.275, 7, 0.24)
    c.dot(0, 0, 0.05, 1, 0)
    c.dot(0, 0, 0.026)


def circle_threads(c):
    frame_rings(c)
    n = 48
    p = polar(0.88, np.arange(n) * TAU / n)
    for skip, w in ((19, 0.0024), (13, 0.0024)):  # strung like a loom
        for i in range(n):
            c.stroke([p[i], p[(i + skip) % n]], w)
    for q in p:
        c.dot(*q, 0.0125)
    c.dot(0, 0, 0.275, 1, 0)
    t = np.linspace(0, TAU, 600, endpoint=False)
    for ph, w in ((0, 0.011), (TAU / 3, 0.011), (2 * TAU / 3, 0.011)):  # a plait
        c.stroke(polar(0.235 + 0.03 * np.sin(8 * t + ph), t), w * 0.62, closed=True)
    s = polar(0.15 * np.cos(2.5 * np.linspace(0, 2 * TAU, 500)), np.linspace(0, 2 * TAU, 500))
    c.stroke(s, 0.0075, closed=True)
    for i, k in c.spin(6, PI / 6):  # needles
        k.stroke(np.linspace((0, -0.585), (0, -0.83), 30), tail(30, 0.024, 0.18), 1, 0)
        k.stroke(np.linspace((0, -0.6), (0, -0.82), 30), tail(30, 0.013, 0.18))
        k.stroke([(0, -0.632), (0, -0.655)], 0.0045, 1, 0)


def circle_mirrors(c):
    frame_rings(c)
    n = 10
    h = math.tan(PI / n)
    for i, k in c.spin(n):  # outer panes with a slanting shine
        p = np.array([(-h * 0.885, -0.885), (h * 0.885, -0.885), (h * 0.62, -0.62), (-h * 0.62, -0.62)]) * (0.93, 1)
        k.stroke(p, 0.008, closed=True)
        k.poly([(-0.12, -0.855), (-0.03, -0.855), (-0.11, -0.655), (-0.16, -0.655)])
        k.poly([(0.0, -0.855), (0.022, -0.855), (-0.058, -0.655), (-0.08, -0.655)])
    for i, k in c.spin(n, PI / n):
        q = np.array([(0, -0.6), (0.085, -0.45), (0, -0.27), (-0.085, -0.45)])
        k.stroke(q, 0.0065, closed=True)
        if i % 2:
            k.poly([(0, -0.58), (0.07, -0.45), (0, -0.45)])
            k.poly([(0, -0.3), (-0.07, -0.45), (0, -0.45)])
        else:
            k.poly([(0, -0.58), (-0.07, -0.45), (0, -0.45)])
    dec = polar(1, np.arange(n) * TAU / n - PI / 2)
    c.stroke(dec * 0.25, 0.009, closed=True)
    for i in range(0, n, 2):
        c.poly([(0, 0), dec[i] * 0.225, dec[(i + 1) % n] * 0.225], 1)
        c.stroke([(0, 0), dec[i] * 0.23], 0.005, 1, 0)
    c.glint(0, 0, 0.13, 4, 0.1, 1, 0)
    c.glint(0, 0, 0.1, 4, 0.1)


def gear(c, r, teeth, depth, v=1.0, a=1.0):
    p, step = [], TAU / teeth
    for i in range(teeth):
        b = i * step
        for f, k in ((0.04, 0), (0.14, 1), (0.42, 1), (0.52, 0)):
            p.append(polar(r + depth * k, b + f * step))
        p += list(arc(r, b + 0.56 * step, b + step, 4))
    c.poly(p, v, a)


def circle_metal(c):
    gear(c, 0.86, 28, 0.095)
    c.dot(0, 0, 0.785, 1, 0)
    c.ring(0.755, 0.006)
    rng = np.random.default_rng(55)
    for i, k in c.spin(7):  # riveted plates with hammer marks
        k.poly(np.concatenate([arc(0.72, -PI / 2 - 0.4, -PI / 2 + 0.4, 30), arc(0.47, -PI / 2 + 0.36, -PI / 2 - 0.36, 30)]))
        k.poly(np.concatenate([arc(0.7, -PI / 2 - 0.375, -PI / 2 + 0.375, 30), arc(0.49, -PI / 2 + 0.335, -PI / 2 - 0.335, 30)]), 1, 0)
        for s in (-1, 1):
            for r in (0.665, 0.525):
                k.dot(*polar(r, -PI / 2 + s * 0.3), 0.014)
        for j in range(9):
            q = polar(rng.uniform(0.53, 0.66), -PI / 2 + (-0.2 + 0.05 * j) + rng.uniform(-0.02, 0.02))
            b = rng.uniform(0, 1)
            k.stroke(arc(rng.uniform(0.018, 0.032), b, b + 1.9, 16, *q), both(16, 0.0065, 0.6))
    gear(c, 0.36, 14, 0.055)
    c.dot(0, 0, 0.3, 1, 0)
    for i, k in c.spin(7):
        k.stroke([(0, -0.12), (0, -0.31)], [0.03, 0.018])
    c.ring(0.12, 0.028)
    c.stroke(polar(0.055, np.arange(6) * TAU / 6), 0.008, closed=True)


def circle_poison(c):
    t = np.linspace(0, TAU, 700, endpoint=False)
    c.ring(0.95, 0.005)
    c.stroke(polar(0.86 + 0.012 * np.sin(7 * t), t), 0.02 + 0.008 * np.sin(14 * t), closed=True)
    rng = np.random.default_rng(19)
    for i, k in c.spin(21):  # the ring drips inward
        ln = rng.uniform(0.05, 0.17)
        k.stroke(np.linspace((0, -0.86), (0, -0.86 + ln), 24), np.linspace(0.024, 0.007, 24))
        k.dot(0, -0.86 + ln, 0.0155)
    for i, k in c.spin(9, 0.17):
        k.ring(rng.uniform(0.02, 0.042), 0.0055, x=rng.uniform(-0.06, 0.06), y=-rng.uniform(0.59, 0.66))
    c.ring(0.53, 0.006)
    for i, k in c.spin(7):  # a hooked bloom
        s = bez((0, -0.12), (0.18, -0.24), (0.15, -0.44), (-0.05, -0.5), n=40)
        q = bez((0, -0.12), (-0.05, -0.27), (0.03, -0.4), (-0.05, -0.5), n=40)
        k.poly(np.concatenate([s, q[::-1]]))
        k.stroke(bez((0.02, -0.19), (0.08, -0.32), (0.02, -0.44)), both(28, 0.0065, 0.7), 1, 0)
        k.stroke(bez((-0.03, -0.21), (-0.09, -0.31), (-0.075, -0.4)), tail(28, 0.008, 0.4))
        k.dot(-0.078, -0.415, 0.0135)
    c.ring(0.115, 0.011)
    for x, y, r in ((-0.03, 0.015, 0.032), (0.037, -0.022, 0.024), (0.028, 0.045, 0.014)):
        c.dot(x, y, r)


def circle_ink():
    """One breath of a wet brush, closed with drops and a few loose marks."""
    ss = 3
    x, y = field(1024, ss=ss)
    r, a = np.hypot(x + 0.012, y - 0.01), (np.arctan2(y, x) + PI * 0.62) % TAU
    t = a / (TAU * 0.965)
    n = perlin(r * 24, a * 0.9, 80) + 0.55 * perlin(r * 62, a * 1.6, 81)
    w = 0.125 * (1 - 0.62 * t) * smooth(-0.012, 0.05, t) * (1 - smooth(0.95, 1, t)) ** 0.5 + 0.0001
    mid = 0.8 - 0.045 * t + 0.012 * np.sin(a * 2)
    q = np.abs(r - mid) / w
    edge = 1 - q + 0.08 * perlin(a * 9, r * 3, 82)
    f = np.where(t < 1, np.minimum(edge, n + 1.32 - 1.45 * t**0.9 - 0.32 * q), -1)
    tone, alpha = bands((f, BODY), (np.minimum(f, n + 1.05 - 1.5 * t), CORE))
    c = Paint(1024, ss=ss)
    rng = np.random.default_rng(44)
    for _ in range(46):
        b, d = rng.normal(-PI * 0.62, 0.55), rng.normal(0.8, 0.12)
        if d < 0.955:
            c.dot(*polar(d, b), abs(rng.normal(0, 0.009)) + 0.002)
    for i, k in c.spin(7):
        s = bez((0, -0.6), (0.06, -0.53), (0.01, -0.42))
        k.stroke(s, tail(28, 0.024, 0.3))
        k.at(rot=PI / 7).dot(0, -0.52, 0.011)
    s = polar(0.05 + 0.27 * np.linspace(0, 1, 140) ** 0.9, np.linspace(0, 2.1 * TAU, 140))
    c.stroke(s, tail(140, 0.034, 0.7))
    t2, a2 = c.arrays()
    return finish(np.where(a2 > 0, t2, tone), np.maximum(alpha, a2), ss, 0.15, 0.008)


CIRCLES = "fire water ice lightning wind earth nature light time space shadow blood sound illusion spirit stars ink threads mirrors metal poison".split()


def magic(kind):
    if kind == "ink":
        return circle_ink()
    c = Paint(1024, ss=3)
    globals()["circle_" + kind](c)
    return c.done(0.4, 0.009)


# ---------------------------------------------------------------- ground marks


def fade_out(im, r0=0.8, r1=0.98):
    px = np.array(im)
    x, y = field(im.width, ss=1)
    px[..., 3] = (px[..., 3] * smooth(r1, r0, np.hypot(x, y))).astype(np.uint8)
    return Image.fromarray(px, "RGBA")


def mark_crack():
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(91)
    arms = 11
    tips = []
    for i in range(arms):
        a = TAU * (i + rng.uniform(-0.28, 0.28)) / arms
        s = zigzag(polar(0.05, a), polar(rng.uniform(0.72, 0.96), a + rng.uniform(-0.12, 0.12)), rng, 0.085, 4)
        tips.append(s)
        c.stroke(s, np.linspace(0.032, 0.0, len(s)) * rng.uniform(0.7, 1.1))
        for _ in range(4):
            j = int(rng.integers(3, len(s) - 3))
            b = math.atan2(*(s[j + 1] - s[j])[::-1]) + rng.choice([-1, 1]) * rng.uniform(0.45, 0.95)
            f = zigzag(s[j], s[j] + polar(rng.uniform(0.1, 0.26), b), rng, 0.11, 3)
            c.stroke(f, np.linspace(0.014, 0, len(f)) * (1.2 - j / len(s)))
    for frac, w in ((0.24, 0.013), (0.46, 0.009), (0.7, 0.006)):  # rings between the arms, some missing
        for i in range(arms):
            if rng.random() < 0.72:
                p, q = tips[i], tips[(i + 1) % arms]
                f = zigzag(p[int(frac * (len(p) - 1))], q[int(frac * (len(q) - 1) * rng.uniform(0.85, 1.1))], rng, 0.07, 3)
                c.stroke(f, w * (0.45 + 0.55 * np.abs(np.linspace(-1, 1, len(f)))))
    for i in range(arms):
        c.stroke([(0, 0), tips[i][0]], 0.03)
    return c.done(0.25, 0.008)


def mark_scorch():
    """Burnt ground: a charred heart with flung brush streaks and a few glowing seams."""
    c = Paint(1024, ss=2)
    rng = np.random.default_rng(95)
    for i in range(64):
        a, ln = TAU * (i + rng.uniform(-0.4, 0.4)) / 64, rng.uniform(0.6, 0.96) if i % 2 else rng.uniform(0.5, 0.68)
        s = bez(polar(0.2, a), polar(ln * 0.6, a + 0.05), polar(ln, a + rng.uniform(-0.02, 0.08)), n=30)
        c.stroke(s, rng.uniform(0.035, 0.07) * np.linspace(1, 0, 30) ** 1.3, 0.7 if i % 3 else RIM)
    for _ in range(40):
        c.dot(*polar(rng.uniform(0.6, 0.93), rng.uniform(0, TAU)), rng.uniform(0.003, 0.011), 0.7)
    tone, alpha = c.arrays()
    x, y = field(1024, ss=2)
    r = np.hypot(x, y)
    n = perlin(x * 3 + 9, y * 3 + 9, 96) + 0.4 * perlin(x * 8, y * 8, 97)
    heart = 0.42 + 0.12 * n - r
    seam = 0.035 * smooth(0.52, 0.1, r) - np.abs(perlin(x * 4 + 3, y * 4, 99) + 0.25 * perlin(x * 10, y * 10, 98))
    tone = np.where(heart > 0, DEEP, tone)
    tone = np.where((heart > 0.03) & (seam > 0), CORE, tone)
    return finish(tone.astype(np.float32), np.where(heart > 0, 1, alpha * 0.9).astype(np.float32), 2, 0.3, 0.015)


def mark_frost():
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(35)
    for i in range(16):
        k = c.at(rot=TAU * (i + rng.uniform(-0.2, 0.2)) / 16)
        ln = 0.96 if i % 2 == 0 else rng.uniform(0.55, 0.72)
        spine = bez((0, -0.04), (rng.uniform(-0.09, 0.09), -ln * 0.5), (0, -ln), n=40)
        k.stroke(spine, np.linspace(0.012, 0.002, 40))
        for j in range(4, 38, 2):  # feathered like window frost
            side = 0.2 * ln * math.sin(PI * j / 40) ** 0.7 * rng.uniform(0.75, 1.1) * (1 if i % 2 == 0 else 0.7)
            for s in (-1, 1):
                p = spine[j]
                e = p + (s * side * 0.62, -side * 0.62)
                k.stroke(bez(p, p + (s * side * 0.4, -side * 0.24), e, n=10), np.linspace(0.0065, 0.001, 10))
                for q in (0.45, 0.7):
                    b = p + (e - p) * q
                    k.stroke([b, b + (s * side * 0.02, -side * 0.26)], [0.0038, 0.0008])
    for r in (0.2,):
        c.stroke(polar(r, np.arange(6) * TAU / 6), 0.006, closed=True)
    t, a = c.arrays()
    x, y = field(1024, ss=3)
    r = np.hypot(x, y) + 0.09 * perlin(x * 4, y * 4, 36)
    sheet = 0.26 * smooth(0.92, 0.3, r)
    return finish(np.where(a > 0, 1, 0.85).astype(np.float32), np.maximum(a, sheet).astype(np.float32), 3, 0.35, 0.008)


def mark_ripple():
    x, y = field(1024, ss=3)
    a = np.arctan2(y, x)
    r = np.hypot(x, y)
    r = r * (1 + 0.016 * np.sin(3 * a + 1) + 0.01 * np.sin(5 * a + 3))
    tone, alpha = np.full_like(x, RIM), (0.3 * smooth(0.95, 0.88, r)).astype(np.float32)
    for k, (c0, w) in enumerate(((0.9, 0.026), (0.7, 0.03), (0.49, 0.026), (0.3, 0.02), (0.13, 0.016))):
        swell = w * (0.42 + 0.58 * (0.5 + 0.5 * np.sin(a * 2 + k * 1.9)))
        on = np.abs(r - c0) < swell
        tone, alpha = np.where(on, BODY, tone), np.where(on, 0.92, alpha)
        on = np.abs(r - c0 - swell * 0.25) < swell * 0.36 - 0.002
        tone, alpha = np.where(on, CORE, tone), np.where(on, 1, alpha)
    return finish(tone.astype(np.float32), alpha.astype(np.float32), 3)


def mark_ink():
    x, y = field(1024, ss=2)
    balls = splat_balls(14, 17, 0.84, 0.4)
    wob = 0.015
    xx, yy = x + wob * perlin(x * 6, y * 6, 1), y + wob * perlin(x * 6, y * 6, 2)
    f = drops_field(xx, yy, balls)
    lit = drops_field(xx + 0.022, yy + 0.028, balls)
    gloss = np.where((lit > 0.35) & (f > 0) & (f < 0.95), 1, 0)
    n = perlin(x * 2.2, y * 2.2 + 5, 3)
    tone, alpha = bands((f, BODY), (f - 0.55, 0.7), (np.where(np.abs(n) < 0.05, f - 0.9, -1), 0.8))
    tone = np.where((gloss > 0) & (x + y < 0.1), CORE, tone)
    return finish(tone.astype(np.float32), alpha, 2)


def mark_shadow():
    x, y = field(1024, ss=2)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    tw = a + 1.5 * r
    ca, sa = np.cos(tw), np.sin(tw)
    edge = 0.62 + 0.26 * perlin(ca * 3.4 + 9, sa * 3.4 + 9, 7) + 0.2 * np.maximum(0, perlin(ca * 9 + 30, sa * 9 + 30, 8))
    f = edge - r
    s = a + 3.2 * r
    sw = perlin(np.cos(s) * 2.6 + 9, np.sin(s) * 2.6 + 9 + r * 2.5, 9)
    tone, alpha = bands((f, DEEP), (f - 0.07, 0.55), (np.minimum(f - 0.1, 0.055 - np.abs(sw)), CORE), (0.15 - r, 0.55))
    alpha = np.maximum(alpha * 0.96, 0.5 * smooth(0.98, 0.62, r))
    return finish(tone.astype(np.float32), alpha.astype(np.float32), 2)


def mark_flowers():
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(23)
    spots = []
    for _ in range(4000):
        p = polar(0.93 * math.sqrt(rng.random()), rng.uniform(0, TAU))
        s = rng.uniform(0.055, 0.135) * (1.1 - 0.45 * np.hypot(*p))
        if np.hypot(*p) + s < 0.97 and all(np.hypot(*(p - q)) > (s + k) * 0.93 for q, k in spots):
            spots.append((p, s))
    for p, s in spots:
        for _ in range(3):
            leaf(c.at(*p, rng.uniform(0, TAU)), s * 1.55, 0.2, RIM)
    for p, s in spots:
        k = c.at(*p, rng.uniform(0, TAU))
        flower(k.at(0, 0, 0, 1.09), s, int(rng.choice([5, 5, 6])), DEEP)
        flower(k, s, 5 if s > 0.075 else 6, CORE if rng.random() < 0.55 else BODY, 0.36)
    return c.done()


def mark_stars():
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(64)
    c.ring(0.95, 0.006)
    ticks(c, 90, 0.91, 0.935, 0.003)
    for r in (0.3, 0.6):
        for k in range(40):
            c.ring(r, 0.0028, BODY, a0=TAU * k / 40, a1=TAU * (k + 0.55) / 40)
    pts = []
    while len(pts) < 30:
        p = polar(0.86 * math.sqrt(rng.random()), rng.uniform(0, TAU))
        if all(np.hypot(*(p - q)) > 0.16 for q in pts):
            pts.append(p)
    used = [0] * len(pts)
    for i, p in enumerate(pts):  # each star joins its nearest free neighbours
        for j in sorted(range(len(pts)), key=lambda j: np.hypot(*(p - pts[j])))[1:3]:
            if used[i] < 2 and used[j] < 2 and i < j:
                d = (pts[j] - p) / np.hypot(*(pts[j] - p))
                c.stroke([p + d * 0.03, pts[j] - d * 0.03], 0.0045, BODY)
                used[i] += 1
                used[j] += 1
    for i, p in enumerate(pts):
        c.glint(*p, rng.uniform(0.035, 0.09), 4, 0.12)
    for _ in range(170):
        c.dot(*polar(0.9 * math.sqrt(rng.random()), rng.uniform(0, TAU)), rng.uniform(0.0015, 0.0045), rng.choice([RIM, BODY]))
    t, a = c.arrays()
    x, y = field(1024, ss=3)
    n = fbm(x * 2 + 5, y * 2 + x, 65)
    mist = 0.24 * smooth(-0.1, 0.6, n) * smooth(0.95, 0.6, np.hypot(x, y))
    return finish(t, np.maximum(a, mist).astype(np.float32), 3, 0.4, 0.008)


def mark_runes():
    """Glowing floor: paving stones, each with its own invented mark, denser light to the middle."""
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(88)
    c.ring(0.95, 0.009)
    c.ring(0.92, 0.0035)
    for r0, r1, n in ((0.2, 0.42, 7), (0.44, 0.66, 12), (0.68, 0.89, 18)):
        off = rng.uniform(0, 1)
        for i in range(n):
            a0, a1 = TAU * (i + off) / n + 0.022 / r1, TAU * (i + 1 + off) / n - 0.022 / r1
            p = np.concatenate([arc(r1, a0, a1, 14), arc(r0, a1, a0, 14)])
            c.stroke(p, 0.0045, BODY, closed=True)
            m = (a0 + a1) / 2
            k = c.at(*polar((r0 + r1) / 2, m), m + PI / 2)
            rune(k, rng, 0.082, 0.085, CORE)
    c.ring(0.17, 0.007)
    c.glint(0, 0, 0.15, 7, 0.36)
    return c.done(0.75, 0.014)


def mark_poison():
    x, y = field(1024, ss=3)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    edge = 0.86 + 0.045 * np.sin(8 * a + 0.8 * np.sin(3 * a)) + 0.05 * perlin(np.cos(a) * 4 + 9, np.sin(a) * 4 + 9, 3)
    f = edge - r
    tone, alpha = bands((f, RIM), (f - 0.035, DEEP))
    alpha = alpha * 0.85
    c = Paint(1024, ss=3)
    rng = np.random.default_rng(24)
    for layer, (n, ln, v) in enumerate(((8, 0.68, RIM), (8, 0.52, BODY), (5, 0.33, CORE))):
        for i, k in c.spin(n, layer * PI / 8):
            s = bez((0, 0), (0.42 * ln, -0.35 * ln), (0.3 * ln, -0.85 * ln), (-0.08 * ln, -ln), n=40)
            q = bez((0, 0), (-0.32 * ln, -0.4 * ln), (-0.1 * ln, -0.75 * ln), (-0.08 * ln, -ln), n=40)
            k.poly(np.concatenate([s, q[::-1]]) * 1.0, DEEP)
            k.poly((np.concatenate([s, q[::-1]]) - (0, -0.5 * ln)) * 0.91 + (0, -0.5 * ln), v)
            k.stroke(bez((0.02, -0.2 * ln), (0.1 * ln, -0.55 * ln), (-0.03 * ln, -0.86 * ln)), both(28, 0.007, 0.7), DEEP)
    c.dot(0, 0, 0.09, DEEP)
    for i, k in c.spin(9):
        k.dot(0, -0.055, 0.015)
    for _ in range(34):
        p, s = polar(rng.uniform(0.62, 0.84), rng.uniform(0, TAU)), rng.uniform(0.012, 0.042)
        c.dot(*p, s, BODY)
        c.dot(*p, s * 0.72, RIM)
        c.dot(p[0] - s * 0.3, p[1] - s * 0.3, s * 0.26, CORE)
    t2, a2 = c.arrays()
    return finish(np.where(a2 > 0, t2, tone), np.maximum(alpha, a2).astype(np.float32), 3, 0.25, 0.01)


# ---------------------------------------------------------------- small particles (256)


def small(draw, glow=0.0):
    c = Paint(256, ss=6)
    draw(c)
    return c.done(glow, 0.03)


def p_feather(c):
    k = c.at(0, 0, 0.5)
    s = bez((0.02, 0.92), (-0.16, 0.2), (0.12, -0.92), n=60)
    t = np.linspace(0, 1, 60)
    for sd, v, m in ((-1, BODY, 0.26), (1, CORE, 0.32)):
        w = m * np.sin(PI * clamp((t - 0.16) / 0.84) ** 0.8) ** 0.75
        e = s + np.stack([sd * w, 0.16 * w / m], -1)
        k.poly(np.concatenate([s, e[::-1]]), v)
        for j in (20, 31, 43):  # parted barbs
            k.poly([s[j] + (sd * 0.03, 0), e[j] + (sd * 0.03, 0.0), e[j + 3] + (sd * 0.03, 0)], 1, 0)
        for j in range(14, 56, 5):
            k.stroke([s[j], s[j] + (e[j] - s[j]) * 0.8], [0.009, 0.002], RIM if sd < 0 else BODY)
    k.stroke(s, np.linspace(0.03, 0.006, 60), RIM)


def p_petal(c):
    petal(c.at(0, 0.88), 1.76, 0.3, BODY, 0.07)
    petal(c.at(-0.06, 0.6), 1.2, 0.19, CORE, 0.05)
    c.stroke(bez((0, 0.75), (0.08, 0.2), (0.02, -0.4)), np.linspace(0.025, 0.004, 28), RIM)


def p_leaf(c):
    k = c.at(0.0, 0.8, 0.12)
    leaf(k, 1.62, 0.29, BODY, False, 0.12)
    s = bez((0, 0), (0.12 * 1.62, -0.81), (0, -1.62), n=40)
    t = np.linspace(0, 1, 40)
    w = 0.29 * 1.62 * np.sin(PI * t**0.75) ** 0.9 * (1 - 0.25 * t)
    k.poly(np.concatenate([s, (s - np.stack([w, 0 * w], -1))[::-1]]), CORE)
    for j in range(7, 34, 6):
        for sd in (-1, 1):
            k.stroke([s[j], s[j] + (sd * w[j] * 0.68, -0.11)], [0.016, 0.003], RIM)
    k.stroke(np.concatenate([[(-0.02, 0.14)], s[:38]]), np.linspace(0.036, 0.006, 39), RIM)


def p_snow(c):
    for _, k in c.spin(6):
        k.stroke([(0, 0), (0, -0.93)], [0.055, 0.04])
        for y, ln in ((0.38, 0.25), (0.64, 0.21)):
            for s in (-1, 1):
                k.stroke([(0, -y), (s * ln * 0.87, -y - ln * 0.5)], [0.042, 0.028])
    c.stroke(polar(0.25, np.arange(6) * TAU / 6), 0.036, closed=True)


def p_shard(c):
    p = np.array([(-0.12, -0.94), (0.33, -0.3), (0.2, 0.45), (-0.1, 0.94), (-0.38, 0.1)])
    m = np.array([0.0, -0.12])
    for i, v in enumerate((BODY, RIM, BODY, RIM, CORE)):
        c.poly([p[i], p[(i + 1) % 5], m], v)
    c.stroke([m, p[3]], [0.02, 0.004], CORE)
    c.stroke(p, 0.02, CORE, closed=True)
    c.stroke([(-0.2, -0.05), (-0.09, -0.6)], [0.028, 0.008], CORE)


def p_spark(c):
    s = np.linspace((0, 0.95), (0, -0.95), 60)
    c.stroke(s, both(60, 0.12, 1.4), BODY)
    c.stroke(s * (1, 0.8) - (0, 0.1), both(60, 0.06, 1.4), CORE)


def p_drop(c):
    r = bez((0, -0.93), (0.1, -0.45), (0.56, -0.05), (0.54, 0.38), n=40)
    b = arc(0.54, 0, PI / 2, 24, 0, 0.38)
    side = np.concatenate([r, b])
    c.poly(np.concatenate([side, (side * (-1, 1))[::-1]]), RIM)
    c.poly(np.concatenate([side, (side * (-1, 1))[::-1]]) * 0.86 + (-0.04, 0.02), BODY)
    c.stroke(arc(0.33, PI * 0.72, PI * 1.25, 30, 0, 0.36), both(30, 0.075, 0.6), CORE)
    c.dot(0.2, 0.55, 0.075, CORE)


def p_pulse(c):
    """Our own sign for sound: a struck drop with three waves leaving it."""
    c.stroke(bez((-0.55, 0.62), (-0.62, 0.1), (-0.36, -0.5)), tail(28, 0.13, 0.25))
    c.dot(-0.52, 0.55, 0.2)
    for r, w, v in ((0.42, 0.075, CORE), (0.74, 0.062, BODY), (1.06, 0.05, RIM)):
        c.stroke(arc(r, -1.12, 0.42, 40, -0.42, 0.3), both(40, w, 0.45), v)


def p_butterfly(c):
    for s in (-1, 1):
        k = c.at(0, 0, 0, s, 1)
        up = np.concatenate([bez((0.05, -0.05), (0.2, -0.75), (0.75, -0.98), (0.93, -0.72), n=30), bez((0.93, -0.72), (1.0, -0.3), (0.5, 0.06), (0.05, 0.05), n=30)])
        lo = np.concatenate([bez((0.05, 0.02), (0.5, 0.06), (0.82, 0.3), (0.62, 0.58), n=30), bez((0.62, 0.58), (0.56, 0.75), (0.5, 0.95), (0.4, 0.9), n=20), bez((0.4, 0.9), (0.36, 0.66), (0.1, 0.42), (0.05, 0.05), n=30)])
        for p, ctr in ((up, (0.42, -0.42)), (lo, (0.36, 0.36))):
            k.poly(p, RIM)
            k.poly((p - ctr) * 0.8 + ctr, BODY)
            k.poly((p - ctr) * 0.48 + ctr - (0.05, 0), CORE)
        for q in ((0.8, -0.72), (0.84, -0.52), (0.7, -0.34)):
            k.dot(*q, 0.035, CORE)
        k.stroke(bez((0.02, -0.3), (0.08, -0.6), (0.24, -0.72)), 0.016, BODY)
    c.stroke(np.linspace((0, -0.36), (0, 0.5), 30), both(30, 0.075, 0.6), CORE)


def p_coin(c):
    e = arc(1, 0, TAU, 80)
    k = c.at(0, 0, 0.35)
    k.poly(e * (0.62, 0.8) + (0.1, 0), RIM)
    k.poly(e * (0.62, 0.8), BODY)
    k.stroke(e * (0.47, 0.63), 0.035, RIM, closed=True)
    k.stroke(e[42:68] * (0.55, 0.72), both(26, 0.05, 0.5), CORE)
    k.glint(0, 0, 0.36, 4, 0.2, CORE)
    c.glint(-0.42, -0.5, 0.42, 4, 0.08, CORE)


def p_cog(c):
    gear(c, 0.7, 9, 0.24, RIM)
    gear(c.at(-0.02, -0.03), 0.66, 9, 0.22, BODY)
    c.stroke(arc(0.54, PI * 0.95, PI * 1.75, 40), both(40, 0.05, 0.5), CORE)
    c.ring(0.36, 0.045, RIM)
    c.dot(0, 0, 0.3, 1, 0)


def p_eye(c):
    lid = np.concatenate([bez((-0.95, 0.12), (-0.4, -0.66), (0.35, -0.62), (0.95, -0.1), n=50), bez((0.95, -0.1), (0.45, 0.52), (-0.35, 0.56), (-0.95, 0.12), n=50)])
    c.poly(lid, CORE)
    inner = lid * (0.84, 0.76) + (0.0, 0.03)
    c.poly(inner, DEEP)
    c.dot(0.02, -0.03, 0.29, BODY)
    c.dot(0.02, -0.03, 0.2, CORE)
    c.poly(np.concatenate([bez((0.02, -0.26), (0.11, -0.03), (0.02, 0.2)), bez((0.02, 0.2), (-0.07, -0.03), (0.02, -0.26))]), DEEP)
    c.stroke(bez((-0.5, -0.62), (0.05, -0.95), (0.62, -0.62)), both(28, 0.055, 0.6), BODY)


def p_moon(c):
    c.dot(-0.02, 0, 0.92, RIM)
    c.dot(-0.05, -0.03, 0.87, BODY)
    c.dot(-0.1, -0.08, 0.78, CORE)
    c.dot(0.13, 0.05, 0.71, BODY)
    c.dot(0.3, 0.02, 0.74, 1, 0)


def p_star(c):
    def star(r, k, v, dx=0.0):
        t = np.linspace(0, TAU, 200, endpoint=False)
        m = np.abs(((t * 5 / TAU + 0.5) % 1) - 0.5) * 2
        c.poly(polar(r * (k + (1 - k) * (1 - m) ** 1.35), t - PI / 2) + (dx, 0.05), v)

    star(0.95, 0.42, RIM)
    star(0.84, 0.42, BODY)
    star(0.55, 0.45, CORE, -0.03)


def p_ghost(c):
    tongue(c.at(0.0, 0.62), 1.55, 0.27, 0.3, RIM, 0.2)
    tongue(c.at(-0.01, 0.58), 1.2, 0.26, 0.28, BODY, 0.2)
    c.dot(-0.13, 0.36, 0.16, CORE)
    c.stroke(bez((-0.12, 0.3), (-0.16, -0.02), (0.02, -0.28)), tail(28, 0.1, 0.15), CORE)


def p_knot(c):
    """A tied thread: a tight wrap, two loops and two loose ends."""
    parts = []
    for s in (-1, 1):
        parts.append((bez((0, 0), (s * 1.0, -1.15), (s * 1.25, 0.1), (0, 0.02), n=50), 1))
        parts.append((bez((0, 0), (s * 0.12, 0.45), (s * 0.62, 0.42), (s * 0.55, 0.9), n=40), np.linspace(1, 0.35, 40)))
    for p, k in parts:
        c.stroke(p, 0.115 * k, DEEP)
        c.stroke(p, 0.082 * k, BODY)
        c.stroke(p - 0.02, 0.026 * k, CORE)
    for y in (-0.13, 0.0, 0.13):
        q = bez((-0.17, y + 0.04), (0, y - 0.05), (0.17, y - 0.02), n=20)
        c.stroke(q, 0.095, DEEP)
        c.stroke(q, 0.065, BODY)
        c.stroke(q[3:14] - (0, 0.02), 0.02, CORE)


def p_bubble(c):
    c.ring(0.84, 0.05, BODY)
    c.stroke(arc(0.66, PI * 0.98, PI * 1.5, 40), both(40, 0.075, 0.5), CORE)
    c.stroke(arc(0.68, 0.2, 0.95, 30), both(30, 0.04, 0.5), BODY)
    c.dot(-0.3, 0.42, 0.055, CORE)
    t, a = c.arrays()
    c.alpha.paste(Image.fromarray((np.maximum(a, 0.16 * (np.hypot(*field(256, ss=6)) < 0.84)) * 255).astype(np.uint8)))


def p_ember(c):
    for k, v, dy in ((1, RIM, 0), (0.72, BODY, 0.05), (0.42, CORE, 0.1)):
        s = bez((-0.1, 0.62), (-0.55, 0.1), (0.5, -0.1), (0.16, -0.85), n=50)
        c.stroke(s * k + (0, dy), tail(50, 0.36 * k, 0.24), v)


# ---------------------------------------------------------------- list, sheet and entry


def jobs():
    j = {
        "slashClean": lambda: slash("clean"),
        "slashCleanCore": lambda: slash("clean", True),
        "slashFlame": lambda: slash("flame"),
        "slashFlameCore": lambda: slash("flame", True),
        "slashWind": lambda: slash("wind"),
        "slashFull": lambda: slash("clean", full=True),
        "slashFullWind": lambda: slash("wind", full=True),
        "stabStreak": stab,
        "glint": glint4,
        "impactBurst": burst8,
        "impactInk": manga_impact,
        "speedLines": speed_lines,
        "glow": lambda: soft("glow"),
        "ringSoft": lambda: soft("ring"),
        "ringThin": lambda: ring_art("thin"),
        "ringDouble": lambda: ring_art("double"),
        "ringBroken": lambda: ring_art("broken"),
        "bookFire": lambda: book(fire_frame),
        "bookSmoke": lambda: book(smoke_frame),
        "bookArc": lambda: book(arc_frame),
        "bookSplash": lambda: book(splash_frame),
        "bookDust": lambda: book(dust_frame),
        "bookPetal": lambda: book(flutter("petal")),
        "bookLeaf": lambda: book(flutter("leaf")),
        "bookInk": lambda: book(ink_frame),
        "bookOrb": lambda: book(orb_frame),
        "bookShatter": lambda: book(shatter_frame),
        "bookWisp": lambda: book(wisp_frame),
        "markCrack": mark_crack,
        "markScorch": mark_scorch,
        "markFrost": mark_frost,
        "markRipple": mark_ripple,
        "markInk": mark_ink,
        "markShadow": mark_shadow,
        "markFlowers": mark_flowers,
        "markStars": mark_stars,
        "markRunes": mark_runes,
        "markPoison": mark_poison,
    }
    for k in "flame lightning water wind rope thread ink energy chain vine sound ray ribbon stars smoke".split():
        j["strip" + k.title()] = globals()["strip_" + k]
    for k in CIRCLES:
        j["circle" + k.title()] = lambda k=k: magic(k)
    for k in "feather petal leaf snow shard spark drop pulse butterfly coin cog eye moon star ghost knot bubble ember".split():
        j[k] = lambda k=k: small(globals()["p_" + k])
    return j


def paint_one(task):
    name, folder = task
    jobs()[name]().save(Path(folder) / f"{name}.png", optimize=True)
    return name


def sheet(folder, names, out, cols=8, cell=250):
    rows = -(-len(names) // cols)
    im = Image.new("RGB", (cols * cell, rows * (cell + 16)), (42, 44, 50))
    d = ImageDraw.Draw(im)
    for i, n in enumerate(names):
        p = Image.open(folder / f"{n}.png")
        p.thumbnail((cell - 10, cell - 10), Image.LANCZOS)
        x, y = i % cols * cell, i // cols * (cell + 16)
        im.paste(p, (x + (cell - p.width) // 2, y + (cell - p.height) // 2), p)
        d.text((x + 6, y + cell), n, fill=(200, 200, 205))
    im.save(folder / out)


def check(folder, names):
    """What the engine needs: size, no dark fringe, clear edges, strips that join."""
    for n in names:
        px = np.asarray(Image.open(folder / f"{n}.png").convert("RGBA")).astype(int)
        assert max(px.shape[:2]) <= 1024, n
        assert px[..., 3].max() > 200 and px[..., 3].min() < 40, f"{n}: empty or solid"
        assert (px[..., 0][px[..., 3] == 0] > 200).all(), f"{n}: dark fringe"
        if n.startswith("strip"):
            seam = np.abs(px[:, 0] - px[:, -1])[:, 3].mean()
            inner = np.abs(np.diff(px[..., 3], axis=1)).mean(0).max()
            assert seam <= inner + 4, f"{n}: seam {seam:.0f} over {inner:.0f}"
        else:
            edge = np.concatenate([px[0, :, 3], px[-1, :, 3], px[:, 0, 3], px[:, -1, 3]])
            assert edge.max() < 26, f"{n}: touches the picture edge ({edge.max()})"


if __name__ == "__main__":
    target = Path(sys.argv[1])
    target.mkdir(parents=True, exist_ok=True)
    everything = list(jobs())
    wanted = sys.argv[2:] or everything
    with Pool(5) as pool:
        for done in pool.imap_unordered(paint_one, [(n, str(target)) for n in wanted]):
            print(done, end=" ", flush=True)
    if not sys.argv[2:]:
        sheet(target, everything, "_contact.png")
    check(target, wanted)
    print(f"\n{len(wanted)} pictures, checks passed")

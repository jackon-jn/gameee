"""Paints the pictures of Constellation's effects (needs numpy and Pillow):
    python art/constellation/paint.py <out folder>
star: a four-pointed star. thrust: the streak a stab leaves, head at the right. night: a band of night sky whose upper
edge is a line of starlight, for sweeps (right end = head). veil: the same sky without the line, tiles along its length.
link: the line between two stars. They are painted lying down but saved standing: a Beam lays the height of a picture along
its way, the top at Attachment0. Colours are straight, not premultiplied: every see-through pixel keeps its colour."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(5)
INK = np.array([20, 24, 74]) / 255
BLUE = np.array([58, 84, 200]) / 255
CYAN = np.array([120, 205, 255]) / 255
GOLD = np.array([255, 206, 110]) / 255
PALE = np.array([255, 246, 220]) / 255


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return (x + 0.5) / w, (y + 0.5) / h


def save(name, colour, alpha):
    rgba = np.dstack([np.clip(colour, 0, 1), np.clip(alpha, 0, 1)])
    rgba = rgba.transpose(1, 0, 2)
    Image.fromarray((rgba * 255).round().astype(np.uint8), "RGBA").save(out / f"{name}.png")


def mix(a, b, k):
    return a * (1 - k[..., None]) + b * k[..., None]


def smooth(k):
    k = np.clip(k, 0, 1)
    return k * k * (3 - 2 * k)


def noise(w, h, cells):
    """Soft clouds, 0 to 1, that repeat along the width."""
    total, weight = np.zeros((h, w)), 0
    for i, (cx, cy) in enumerate(cells):
        knots = rng.random((cy + 1, cx))
        x, y = np.arange(w) / w * cx, np.arange(h) / h * cy
        xi, yi = x.astype(int), y.astype(int)
        fx, fy = smooth(x - xi), smooth(y - yi)[:, None]
        left, right = xi % cx, (xi + 1) % cx
        top = knots[yi][:, left] * (1 - fx) + knots[yi][:, right] * fx
        low = knots[yi + 1][:, left] * (1 - fx) + knots[yi + 1][:, right] * fx
        total += (top * (1 - fy) + low * fy) / 2**i
        weight += 1 / 2**i
    return total / weight


def glint(x, y, cx, cy, size):
    """A small four-pointed star at (cx, cy), all in pixels."""
    dx, dy = np.abs(x - cx) / size, np.abs(y - cy) / size
    return np.clip(1 - (np.sqrt(dx) + np.sqrt(dy)) ** 2, 0, 1) ** 1.2 + np.exp(-((dx**2 + dy**2) * 40))


def star():
    x, y = grid(512, 512)
    dx, dy = np.abs(x - 0.5) * 2, np.abs(y - 0.5) * 2
    arms = np.clip(1 - (dx**0.52 + dy**0.52), 0, 1)  # long, thin and closing to points
    turn = (dx + dy) / 2**0.5, np.abs(dx - dy) / 2**0.5
    small = np.clip(0.62 - (turn[0] ** 0.6 + turn[1] ** 0.6), 0, 1)
    body = smooth(arms * 5) + smooth(small * 5) * 0.75
    r = np.hypot(dx, dy)
    halo = np.exp(-((r / 0.2) ** 2)) * 0.55 * (1 - smooth(r))
    heart = smooth(np.maximum(arms * 2.6, small * 2))
    save("star", mix(GOLD, PALE, heart), np.maximum(body, halo))


def thrust():
    w, h = 1024, 256
    x, y = grid(w, h)
    d = np.abs(y - 0.5) * 2
    wide = x**1.6 * (1 - x**7) ** 0.9 * 1.25  # a lance head: thin tail, widest just behind the point
    streaks = 0.75 + 0.25 * np.sin(y * 90 + np.sin(x * 9) * 1.5)
    outer = smooth((wide * 0.95 - d) / 0.12)
    core = smooth((wide * 0.24 - d) / 0.07)
    line = smooth((wide * 0.72 - d) / 0.05) - smooth((wide * 0.6 - d) / 0.05)
    colour = mix(INK * 1.3, BLUE, smooth(1 - d / np.maximum(wide, 1e-3)))
    colour = mix(colour, CYAN, np.clip(line, 0, 1) * 0.8)
    colour = mix(colour, GOLD, smooth((wide * 0.38 - d) / 0.12))
    colour = mix(colour, PALE, core)
    save("thrust", colour, outer * np.maximum(core, streaks * 0.8) * smooth(x / 0.3))


def sky(w, h, stars):
    x, y = np.arange(w)[None, :].repeat(h, 0), np.arange(h)[:, None].repeat(w, 1)
    clouds = smooth((noise(w, h, [(5, 2), (11, 4), (23, 7)]) - 0.3) / 0.45)
    colour = mix(INK, BLUE, clouds * 0.75)
    light = np.zeros((h, w))
    for _ in range(stars):
        cx, cy, size = rng.uniform(0, w), rng.uniform(0.24, 0.84) * h, rng.choice([7, 9, 12, 26, 34], p=[0.3, 0.3, 0.2, 0.14, 0.06])
        for wrap in (-w, 0, w):
            light = np.maximum(light, np.clip(glint(x, y, cx + wrap, cy, size), 0, 1))
    return mix(colour, PALE, light), light, clouds


def night():
    w, h = 1024, 256
    x, y = grid(w, h)
    colour, light, clouds = sky(w, h, 46)
    edge = np.exp(-(((y - 0.13) / 0.035) ** 2))
    glow = np.exp(-(np.clip(y - 0.13, 0, None) / 0.13) * 1.0) * (y > 0.13)
    colour = mix(colour, CYAN, glow * 0.45)
    colour = mix(colour, GOLD, smooth(edge * 1.6))
    colour = mix(colour, PALE, smooth((edge - 0.55) * 3))
    # the inner side ends in torn wisps, longer towards the tail
    wisps = noise(w, h, [(9, 1), (31, 2), (70, 3)])
    inner = smooth((0.98 - y - wisps * (0.75 - 0.35 * x)) / 0.2)
    alpha = np.maximum(edge, inner * (0.86 + 0.14 * clouds) * smooth((y - 0.1) / 0.05))
    alpha = np.maximum(alpha, light * smooth((0.95 - y) / 0.1) * smooth(y / 0.1) * smooth(inner * 3))
    save("night", colour, alpha)


def veil():
    w, h = 1024, 256
    x, y = grid(w, h)
    colour, light, clouds = sky(w, h, 34)
    d = np.abs(y - 0.5) * 2
    wisps = noise(w, h, [(7, 2), (19, 4), (43, 7)])
    body = smooth((1.0 - d - wisps * 0.62) / 0.3)
    rim = np.clip(smooth(body * 2.2) - smooth((body - 0.4) * 2.2), 0, 1)
    colour = mix(colour, CYAN, rim * 0.5)
    save("veil", colour, np.maximum(body * (0.62 + 0.38 * clouds), light * smooth((0.9 - d) / 0.2)))


def link():
    w, h = 512, 64
    x, y = grid(w, h)
    d = np.abs(y - 0.5) * 2
    wide = np.sin(np.pi * x) ** 0.6
    core, soft = smooth((wide * 0.4 - d) / 0.22), smooth((wide * 0.95 - d) / 0.7)
    save("link", mix(mix(BLUE, CYAN, soft), PALE, core), np.maximum(core, soft * 0.6))


for paint in (star, thrust, night, veil, link):
    paint()

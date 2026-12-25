"""Paints the pictures of Constellation's effects (needs numpy and Pillow):
    python art/constellation/paint.py <out folder>
star, star2, star3: three stars. lance: the way of a stab, head at the right. night: a band of night sky whose upper
edge is a line of starlight, for sweeps (right end = head). veil: the same sky without the line, tiles along its length.
link: the line between two stars. chain: a thread with small stars, tiles. crack: broken ground in the shape of a star.
ring: torn rays round an empty middle. They are painted lying down but saved standing: a Beam lays the height of a picture along
its way, the top at Attachment0. Colours are straight, not premultiplied: every see-through pixel keeps its colour."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(5)
INK = np.array([20, 24, 74]) / 255
BLUE = np.array([76, 78, 214]) / 255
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


def star(name, arms):
    """`arms`: for each ray its angle (0 is right), its length and its width. A white heart, thin rays, a soft blue halo."""
    x, y = grid(512, 512)
    dx, dy = (x - 0.5) * 2, (0.5 - y) * 2
    r = np.hypot(dx, dy)
    rays = np.zeros_like(r)
    for angle, long, wide in arms:
        a = np.radians(angle)
        along, off = dx * np.cos(a) + dy * np.sin(a), np.abs(dy * np.cos(a) - dx * np.sin(a))
        s = np.clip(along / long, 0, 1)
        rays = np.maximum(rays, smooth(1.4 - off / (wide * (1 - s) ** 1.7 + 1e-4)) * (along > -0.02) * (1 - s**3))
    heart = np.exp(-((r / 0.085) ** 2))
    halo = np.exp(-((r / 0.24) ** 1.4)) * 0.5 * (1 - smooth(r * 1.05))
    white = smooth(np.maximum(heart * 1.6, rays * (1.1 - r * 1.3)))
    save(name, mix(mix(BLUE * 1.2, CYAN, smooth(1 - r * 1.5)), np.array([1, 1, 1]), white), np.maximum(np.maximum(rays, heart * 1.3), halo))


def lance():
    """The way of a stab: a long blade of night sky with a sharp front, bright rims and a hot line inside."""
    w, h = 1024, 256
    x, y = grid(w, h)
    d = np.abs(y - 0.5) * 2
    colour, light, clouds = sky(w, h, 40)
    wide = np.minimum(0.16 + 0.8 * x**1.3, 1) * np.clip((1 - x) / 0.2, 0, 1) ** 0.8  # long shoulders, then the point
    torn = noise(w, h, [(9, 3), (27, 6)]) * (1 - x) ** 0.7 * 0.8
    body = smooth((wide - d - torn * wide) / 0.12)
    rim = np.exp(-(((d - wide * 0.86) / 0.06) ** 2)) * smooth((x - 0.35) / 0.3)
    core = smooth((wide * 0.2 * smooth(x / 0.7) - d) / 0.05)
    colour = mix(colour, CYAN, np.clip(rim, 0, 1) * 0.9)
    colour = mix(colour, np.array([1, 1, 1]), core)
    save("lance", colour, np.maximum(np.maximum(body * (0.75 + 0.25 * clouds), core), rim * body) * smooth(x / 0.25))


def chain():
    """A thin thread with small stars on it; it repeats."""
    w, h = 512, 64
    x, y = np.arange(w)[None, :].repeat(h, 0), np.arange(h)[:, None].repeat(w, 1)
    d = np.abs(y - 31.5) / 32
    light = np.zeros((h, w))
    for cx, size in ((70, 30), (205, 18), (330, 26), (440, 15)):
        light = np.maximum(light, np.clip(glint(x, y, cx, 31.5, size), 0, 1))
    line = np.exp(-((d / 0.07) ** 2))
    save("chain", mix(mix(BLUE, CYAN, line), np.array([1, 1, 1]), smooth(light * 1.6)), np.maximum(np.maximum(line * 0.8, light), np.exp(-((d / 0.3) ** 2)) * 0.25))


def jagged(points, seed):
    """A closed outline of radius over angle with `points` torn rays of uneven length, for every pixel of a square."""
    pick = np.random.default_rng(seed)
    x, y = grid(1024, 1024)
    dx, dy = (x - 0.5) * 2, (0.5 - y) * 2
    turn = (np.arctan2(dy, dx) / (2 * np.pi) % 1) * points
    long = pick.uniform(0.5, 1, points)
    long[:: max(points // 5, 1)] = 1
    near = np.abs(turn % 1 - 0.5) * 2  # 0 on a ray, 1 between two
    return np.hypot(dx, dy), near, long[turn.astype(int) % points], dx, dy


def crack():
    """The ground breaks open in the shape of a star, with night sky under it."""
    r, near, long, dx, dy = jagged(10, 11)
    pick = np.random.default_rng(3)
    wobble = noise(1024, 1024, [(13, 13), (41, 41)]) - 0.5
    reach = 0.2 + 0.78 * long * (1 - near) ** 2.2
    inside = reach + wobble * 0.13 - r
    colour, light, _ = sky(1024, 1024, 60)
    rim = np.exp(-((inside / 0.022) ** 2))
    fine = np.zeros_like(r)
    for _ in range(26):  # hair cracks
        a, start, end = pick.uniform(0, 2 * np.pi), pick.uniform(0.15, 0.4), pick.uniform(0.5, 0.95)
        off = np.abs(dy * np.cos(a) - dx * np.sin(a) + wobble * 0.16)
        along = dx * np.cos(a) + dy * np.sin(a)
        fine = np.maximum(fine, smooth(1.3 - off / (0.009 * np.clip((end - along) / (end - start), 0, 1) + 1e-4)) * (along > start))
    colour = mix(mix(colour, INK * 0.6, fine * (inside < 0)), CYAN, rim)
    save("crack", mix(colour, np.array([1, 1, 1]), smooth(rim * 1.5 - 0.6)), np.maximum(smooth(inside / 0.02 + 0.5), np.maximum(rim, fine * 0.8)) * (1 - smooth((r - 0.9) / 0.1)))


def ring():
    """Torn star rays that fly out of an empty middle."""
    r, near, long, *_ = jagged(23, 8)
    start = 0.3 + 0.1 * near
    s = np.clip((r - start) / np.maximum(long * 0.98 - start, 0.05), 0, 1)
    ray = smooth(1.5 - near / (0.75 * (1 - s) ** 1.3 + 1e-4)) * smooth((r - start) / 0.05)
    white = smooth(ray * (1.15 - s * 1.2))
    save("ring", mix(mix(BLUE, CYAN, smooth(1.2 - s)), np.array([1, 1, 1]), white), ray * (1 - s**2))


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
    colour, light, clouds = sky(w, h, 80)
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


star("star", [(90, 1, 0.05), (-90, 1, 0.05), (0, 0.62, 0.045), (180, 0.62, 0.045)])
star("star2", [(a, 0.95 if a % 90 == 0 else 0.42, 0.035) for a in range(0, 360, 45)])
star("star3", [(70, 1, 0.04), (-110, 0.7, 0.04), (160, 0.5, 0.035), (-20, 0.85, 0.035), (115, 0.3, 0.03), (-60, 0.35, 0.03)])
for paint in (lance, night, veil, link, chain, crack, ring):
    paint()

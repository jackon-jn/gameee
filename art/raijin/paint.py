"""Paints the pictures of Raijin's effects (needs numpy and OpenCV):
    python art/raijin/paint.py <out folder>
bolt, bolt2, bolt3: lightning with hard corners, its strike at the end of the way. slash: a crescent band whose upper edge is a
line of gold with torn tongues (right end = head). burst, burst2: a star of torn streaks. scorch: zigzag cracks in the ground.
wave: a beat of the drum, a ring broken into teeth. cloud: a puff of storm cloud. shard: one spark. Bolts and slash are painted
lying down but saved standing: a Beam lays the height of a picture along its way, the top at Attachment0. Colours are straight,
not premultiplied: every see-through pixel keeps its colour."""
import sys
from pathlib import Path

import cv2
import numpy as np

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(8)
S = 3  # drawn this many times larger, then made small
DARK = np.array([38, 14, 82]) / 255
VIOLET = np.array([122, 74, 232]) / 255
GOLD = np.array([255, 196, 84]) / 255
PALE = np.array([255, 240, 190]) / 255
WHITE = np.array([1.0, 1.0, 0.97])


def save(name, colour, alpha, stand=False):
    rgba = np.dstack([np.clip(colour, 0, 1), np.clip(alpha, 0, 1)])
    if stand:
        rgba = rgba.transpose(1, 0, 2)
    bgra = (rgba[..., [2, 1, 0, 3]] * 255).round().astype(np.uint8)
    cv2.imwrite(str(out / f"{name}.png"), bgra)


def smooth(k):
    k = np.clip(k, 0, 1)
    return k * k * (3 - 2 * k)


def mix(a, b, k):
    return a * (1 - k[..., None]) + b * k[..., None]


def small(a):
    return cv2.resize(a, None, fx=1 / S, fy=1 / S, interpolation=cv2.INTER_AREA)


def blade(points, widths):
    """A line with hard corners as one polygon; `widths` is half its thickness at every point."""
    p = np.array(points, float)
    way = np.diff(p, axis=0)
    way /= np.linalg.norm(way, axis=1)[:, None]
    side = np.stack([-way[:, 1], way[:, 0]], 1)
    edge = np.vstack([side[:1], side[:-1] + side[1:], side[-1:]])
    edge /= np.linalg.norm(edge, axis=1)[:, None]
    reach = 1 / np.clip((edge * np.vstack([side[:1], side])).sum(1), 0.45, 1)
    off = edge * (np.array(widths) * reach)[:, None]
    return np.vstack([p + off, (p - off)[::-1]])


def fill(w, h, shapes, rim=0.0):
    """Blades, each (points, widths) in pixels of the finished picture, as one mask drawn large, `rim` wider except at the tips."""
    mask = np.zeros((h * S, w * S), np.uint8)
    for points, widths in shapes:
        widths = np.array(widths, float)
        shape = blade(points, widths + rim * np.minimum(widths / 5, 1))
        cv2.fillPoly(mask, [np.round(shape * S * 16).astype(np.int32)], 255, cv2.LINE_AA, 4)
    return mask


def lit(w, h, shapes, rim, gold, halo):
    """Colours blades by their depth: a dark violet rim outside, gold at the edge, white within; and a tight violet halo."""
    mask = fill(w, h, shapes)
    rims = small(fill(w, h, shapes, rim).astype(np.float32) / 255)
    solid = (mask > 127).astype(np.uint8)
    inside = small(cv2.distanceTransform(solid, cv2.DIST_L2, 5).astype(np.float32)) / S
    outside = small(cv2.distanceTransform(1 - solid, cv2.DIST_L2, 5).astype(np.float32)) / S
    body = small(mask.astype(np.float32) / 255)
    colour = mix(mix(np.broadcast_to(GOLD, (*body.shape, 3)), PALE, smooth(inside / gold)), WHITE, smooth(inside / gold - 0.7))
    glow = np.exp(-outside / halo) * 0.5
    under = mix(np.broadcast_to(VIOLET, colour.shape), DARK * 1.3, rims)
    return mix(under, colour, body), np.maximum(np.maximum(body, rims * 0.92), glow)


def zigzag(a, b, corners, swing, jitter=0.35):
    """Points from a to b that jump from side to side, the corners not evenly spaced."""
    a, b = np.array(a, float), np.array(b, float)
    way = b - a
    side = np.array([-way[1], way[0]]) / np.linalg.norm(way)
    k = np.linspace(0, 1, corners + 2)
    k[1:-1] += rng.uniform(-jitter, jitter, corners) / (corners + 1)
    sign = rng.choice([-1, 1])
    points = [a]
    for i in range(1, corners + 1):
        points.append(a + way * k[i] + side * sign * swing * rng.uniform(0.6, 1) * (1 - 0.3 * abs(2 * k[i] - 1)))
        sign = -sign
    return np.array(points + [b])


def bolt(name, corners):
    w, h = 1024, 256
    main = zigzag((14, h / 2), (w - 12, h / 2), corners, 70)
    k = np.linspace(0, 1, len(main))
    thick = 5 + 15 * np.sin(np.pi * np.clip(k * 0.86 + 0.1, 0, 1)) ** 0.8
    thick[0], thick[-1] = 1.5, 0.5
    shapes = [(main, thick)]
    for i in range(1, len(main) - 1):  # forks leave at the corners, the way the line was going
        way = main[i] - main[i - 1]
        way /= np.linalg.norm(way)
        tip = main[i] + way * rng.uniform(70, 120)
        tip[1] = np.clip(tip[1], 14, h - 14)
        fork = zigzag(main[i], tip, 1, 12)
        shapes.append((fork, [thick[i] * 0.55, thick[i] * 0.4, 0.3]))
    colour, alpha = lit(w, h, shapes, 6, 9, 9)
    y = np.abs(np.arange(h) - h / 2) / (h / 2)
    save(name, colour, alpha * smooth((1 - y) / 0.06)[:, None], True)


def slash():
    w, h = 1024, 256
    y, x = np.mgrid[0:h, 0:w].astype(float)
    k = x / w
    edge = 74.0  # the hard line; above it only tongues
    tongues = []
    at = 60.0
    while at < w - 150:
        long, tall = rng.uniform(70, 150), rng.uniform(26, 62)
        base = np.array([at, edge + 6])
        tip = np.array([at - long, edge - tall])  # they lag behind the head
        middle = (base + tip) / 2 + np.array([rng.uniform(4, 22), rng.uniform(-14, -4)])
        tongues.append(([base + [16, 0], middle, tip], [9, 6, 0.3]))
        at += rng.uniform(46, 120)
    rim = ([(0, edge), (w * 0.5, edge), (w, edge)], [3.5, 7, 9])
    colour, alpha = lit(w, h, tongues + [rim], 4, 8, 7)
    deep = np.clip((y - edge) / (h - edge - 8), 0, 1)
    streaks = cv2.GaussianBlur(cv2.resize(rng.random((h // 3, 14)), (w, h), interpolation=cv2.INTER_CUBIC), (0, 0), 1.2)
    torn = smooth((1.02 - deep * (0.75 + 0.75 * streaks) - (1 - k) ** 2 * 0.4) / 0.2)
    body = (y > edge) * torn
    violet = mix(np.broadcast_to(VIOLET * 1.05, (h, w, 3)), DARK, smooth(deep * 1.5 + 0.1 - (streaks - 0.5)))
    lines = smooth((streaks - 0.74) / 0.08) * (deep < 0.72) * 0.55  # a few pale scratches in the band
    violet = mix(violet, PALE, lines)
    top = alpha > body * 0.9
    save("slash", np.where(top[..., None], colour, violet), np.maximum(alpha, body * 0.88), True)


def burst(name, arms):
    n = 512
    c = np.array([n / 2, n / 2])
    shapes = []
    for i in range(arms):
        a = 2 * np.pi * (i + rng.uniform(-0.32, 0.32)) / arms
        long = rng.choice([0.5, 0.68, 0.95], p=[0.4, 0.35, 0.25]) * rng.uniform(0.88, 1) * (n / 2 - 8)
        way, side = np.array([np.cos(a), np.sin(a)]), np.array([-np.sin(a), np.cos(a)])
        thick = rng.uniform(11, 19)
        knee = c + way * long * rng.uniform(0.4, 0.55) + side * rng.choice([-1, 1]) * rng.uniform(6, 14)
        shapes.append(([c - way * 10, knee, c + way * long], [thick, thick * 0.62, 0.3]))
    colour, alpha = lit(n, n, shapes, 6, 11, 10)
    save(name, colour, alpha)


def scorch():
    n = 1024
    c = np.array([n / 2, n / 2])
    shapes = []
    for i in range(7):
        a = 2 * np.pi * (i + rng.uniform(-0.25, 0.25)) / 7
        long = rng.uniform(0.62, 0.96) * n / 2
        end = c + np.array([np.cos(a), np.sin(a)]) * long
        line = zigzag(c, end, 4, 46)
        shapes.append((line, np.linspace(17, 0.4, len(line))))
        for j in (2, 3):
            way = line[j] - line[j - 1]
            fork = zigzag(line[j], line[j] + way / np.linalg.norm(way) * rng.uniform(60, 120), 1, 14)
            shapes.append((fork, [8, 5, 0.3]))
    colour, alpha = lit(n, n, shapes, 13, 9, 16)
    y, x = np.mgrid[0:n, 0:n]
    r = np.hypot(x - c[0], y - c[1]) / (n / 2)
    save("scorch", colour, alpha * smooth((1 - r) / 0.1))


def wave():
    n = 512
    shapes = []
    turn = 0.0
    while turn < 2 * np.pi - 0.25:
        long = rng.uniform(0.35, 0.95)
        steps = max(int(long / 0.16), 2)
        angles = turn + np.linspace(0, long, steps + 1)
        radii = 205 + np.where(np.arange(steps + 1) % 2 == 0, -13, 13) * rng.uniform(0.6, 1.2, steps + 1)
        points = np.stack([n / 2 + np.cos(angles) * radii, n / 2 + np.sin(angles) * radii], 1)
        thick = 1 + 8 * np.sin(np.linspace(0, np.pi, steps + 1))
        shapes.append((points, thick))
        turn += long + rng.uniform(0.02, 0.2)
    colour, alpha = lit(n, n, shapes, 5, 8, 9)
    save("wave", colour, alpha)


def cloud():
    """A flat, drawn puff: many round lobes, violet below, a hard gold edge where the light falls."""
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(float)

    def field(dx, dy):
        lobes = [(128, 134, 58)] + [
            (128 + np.cos(a) * r, 136 + np.sin(a) * r * 0.8, size)
            for a, r, size in zip(np.linspace(0, 2 * np.pi, 10)[:-1] + 0.3, [66, 58, 70, 60, 66, 56, 70, 62, 58], [30, 36, 26, 38, 28, 40, 30, 36, 32])
        ]
        return np.max([r - np.hypot(x - dx - cx, y - dy - cy) for cx, cy, r in lobes], axis=0)

    alpha = smooth(field(0, 0) / 3 + 0.5)
    lit_edge = 1 - smooth(field(7, 9) / 3 + 0.5)
    middle = smooth(field(16, 24) / 4 + 0.5)
    colour = mix(np.broadcast_to(VIOLET, (n, n, 3)), DARK * 1.9, middle)
    save("cloud", mix(colour, GOLD, lit_edge), alpha)


def shard():
    colour, alpha = lit(128, 128, [([(64, 4), (64, 48), (64, 124)], [0.3, 9, 0.3])], 4, 6, 5)
    save("shard", colour, alpha)


bolt("bolt", 3)
bolt("bolt2", 4)
bolt("bolt3", 5)
slash()
burst("burst", 11)
burst("burst2", 9)
scorch()
wave()
cloud()
shard()
# all of them on grass green and on night blue, to look at
sheet = []
for back in ([96, 150, 104], [70, 34, 22]):
    row = []
    for name in ("bolt", "bolt2", "bolt3", "slash", "burst", "burst2", "scorch", "wave", "cloud", "shard"):
        picture = cv2.imread(str(out / f"{name}.png"), -1).astype(float)
        picture = cv2.resize(picture, (int(512 * picture.shape[1] / picture.shape[0]), 512), interpolation=cv2.INTER_AREA)
        a = picture[..., 3:] / 255
        row.append(picture[..., :3] * a + np.array(back) * (1 - a))
    sheet.append(np.hstack(row))
cv2.imwrite(str(out / "sheet.jpg"), np.vstack(sheet))

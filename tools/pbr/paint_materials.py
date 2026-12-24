# Paints the royal capital's building materials (issue #171): tileable colour, normal and roughness maps in a
# hand-painted webtoon style. Our own drawing, fixed seeds, no photo sources. Light is painted in from the top left, so
# the maps still read on phones, where normal maps are weak.
# Usage: python paint_materials.py <out folder> [name ...]
#   -> <Name>_color.png, <Name>_normal.png, <Name>_roughness.png and sheet.png (each tile shown 2 x 2)
#   (needs numpy and Pillow; on the PC: uvx --from pillow --with numpy python tools/pbr/paint_materials.py ...)
# Wood grain and roof courses run along the image's vertical: build beams long in Y, and roof slabs falling along Z.
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Canvas:
    """A square periodic image: every helper wraps, so every map tiles."""

    def __init__(self, size, seed):
        self.n = size * 2  # painted at twice the size, then halved
        self.rng = np.random.default_rng(seed)
        y, x = np.mgrid[0 : self.n, 0 : self.n]
        self.u, self.v = (x + 0.5) / self.n, (y + 0.5) / self.n

    def noise(self, fx, fy=None):
        """Smooth periodic noise in 0..1; fx, fy = how many blobs fit across and down the tile."""
        fy = fy or fx
        f = np.fft.fftfreq(self.n) * self.n
        gx, gy = np.meshgrid(f, f)
        spec = np.fft.fft2(self.rng.standard_normal((self.n, self.n)))
        out = np.fft.ifft2(spec * np.exp(-((gx / fx) ** 2) - (gy / fy) ** 2)).real
        return np.clip(0.5 + 0.22 * (out - out.mean()) / out.std(), 0, 1)

    def pull(self, img, du, dv):
        """img read at (u + du, v + dv), wrapped."""
        x = np.floor((self.u + du) * self.n).astype(int) % self.n
        y = np.floor((self.v + dv) * self.n).astype(int) % self.n
        return img[y, x]

    def slope(self, h, reach=2):
        """Slope of the height map, per tile width."""
        k = self.n / (2 * reach)
        return (np.roll(h, -reach, 1) - np.roll(h, reach, 1)) * k, (np.roll(h, -reach, 0) - np.roll(h, reach, 0)) * k

    def light(self, h, strength):
        """-1..1: how much a height map faces the painted light at the top left."""
        gx, gy = self.slope(h)
        return np.tanh((gx * 0.45 + gy * 0.9) * strength)


def steps(t, count, soft=0.22):
    """Flat painted tones with soft borders, instead of a smooth photo gradient."""
    x = np.clip(t, 0, 0.9999) * count
    f = np.floor(x)
    return (f + smooth(0.5 - soft, 0.5 + soft, x - f)) / count


def ramp(t, colors):
    """Tone 0..1 -> colour along a list of (r, g, b)."""
    at = np.linspace(0, 1, len(colors))
    c = np.array(colors, float)
    return np.dstack([np.interp(t, at, c[:, i]) for i in range(3)])


def mix(a, b, m):
    m = np.asarray(m)
    m = m[..., None] if m.ndim == 2 else m
    return a * (1 - m) + np.asarray(b, float) * m


def brush(cv, img, passes, jitter=5.0, along=None):
    """Repaints img with brush dabs that follow its shapes. passes = [(length px, width px, dabs, opacity)]."""
    n, rng = cv.n, cv.rng
    lum = img.mean(axis=2)
    gx, gy = cv.slope(lum, 3)
    f = np.fft.fftfreq(n) * n
    blur = np.exp(-(f[None, :] ** 2 + f[:, None] ** 2) / 50**2)
    soften = lambda a: np.fft.ifft2(np.fft.fft2(a) * blur).real
    angle = 0.5 * np.arctan2(soften(2 * gx * gy), soften(gx * gx - gy * gy)) + np.pi / 2
    out = img.copy()
    for length, width, count, opacity in passes:
        r = int(length) + 2
        yy, xx = np.mgrid[-r : r + 1, -r : r + 1]
        px, py = rng.integers(0, n, count), rng.integers(0, n, count)
        bristle = rng.random((16, 64))
        for x, y in zip(px, py):
            a = (angle[y, x] if along is None else along) + rng.normal(0, 0.18)
            s, c = np.sin(a), np.cos(a)
            lx, ly = xx * c + yy * s, -xx * s + yy * c
            d = (lx / length) ** 2 + (ly / width) ** 2
            row = bristle[(x + y) % 16][np.clip((ly / width * 32 + 32).astype(int), 0, 63)]
            m = smooth(1.0, 0.72, d) * opacity * (0.65 + 0.35 * row)
            iy, ix = np.ix_(np.arange(y - r, y + r + 1) % n, np.arange(x - r, x + r + 1) % n)
            tone = img[y, x] + rng.normal(0, jitter) + rng.normal(0, jitter * 0.35, 3)
            out[iy, ix] = mix(out[iy, ix], tone, m)
    return out


def rounded(cv, cx, cy, hw, hh, radius):
    """Signed distance (tile widths) to rounded rectangles given per pixel; negative inside."""
    dx = np.abs((cv.uu - cx + 0.5) % 1 - 0.5) - hw + radius
    dy = np.abs((cv.vv - cy + 0.5) % 1 - 0.5) - hh + radius
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - radius


def warp(cv, amount, freq):
    cv.uu = (cv.u + (cv.noise(freq) - 0.5) * amount) % 1
    cv.vv = (cv.v + (cv.noise(freq) - 0.5) * amount) % 1


def blocks(cv, cells, gap, radius):
    """cells = [(x, y, w, h)] covering the tile (0..1, may wrap). Returns per pixel: cell index, signed distance."""
    idx = np.zeros((cv.n, cv.n), int)
    for i, (x, y, w, h) in enumerate(cells):
        idx[((cv.uu - x) % 1 < w) & ((cv.vv - y) % 1 < h)] = i
    c = np.array(cells)[idx]
    d = rounded(cv, c[..., 0] + c[..., 2] / 2, c[..., 1] + c[..., 3] / 2, c[..., 2] / 2 - gap, c[..., 3] / 2 - gap, radius)
    return idx, d


def stone_paint(cv, idx, d, count, colors, joint, *, bevel, accents, tone_spread=0.34, chips=0.35):
    """Shared look of cut stone: flat tones per stone, a lit top-left edge, a shaded lower edge, a cool dark joint."""
    rng = cv.rng
    face = smooth(0, bevel, -d)
    pits = smooth(0.66, 0.8, cv.noise(46)) * chips
    lift = rng.random(count)[idx]
    h = face * (0.75 + 0.25 * lift) - pits * 0.06 * face
    big, fine = cv.noise(5), cv.noise(22, 16)
    tone = 0.5 + (rng.random(count)[idx] - 0.5) * tone_spread + (big - 0.5) * 0.25 + (fine - 0.5) * 0.3
    tone += cv.light(h, 0.016) * 0.42 - pits * 0.16
    img = ramp(steps(tone, 6), colors)
    pick = rng.random(count)
    for k, (color, share, amount) in enumerate(accents):
        lo = sum(a[1] for a in accents[:k])
        img = mix(img, img * 0.45 + np.array(color) * 0.55, ((pick >= lo) & (pick < lo + share))[idx] * amount)
    img = brush(cv, img, [(30, 11, 9000, 0.55), (15, 5, 16000, 0.5)])
    edge = smooth(bevel * 0.95, bevel * 0.45, -d) * smooth(0, bevel * 0.35, -d) * np.clip(cv.light(face, 0.02), 0, 1)
    img = mix(img, np.minimum(np.array(colors[-1]) * 1.06, 255), edge * 0.75)
    img = mix(img, joint, smooth(-bevel * 0.3, bevel * 0.12, d))
    return img, h


# ---- the eight materials: each returns colour (0..255), height (0..1), roughness (0..1) and the normal strength ----


def plaster(cv):
    big, mid, fine = cv.noise(3), cv.noise(9, 7), cv.noise(40, 30)
    tone = 0.56 + (big - 0.5) * 0.45 + (mid - 0.5) * 0.4 + (fine - 0.5) * 0.12
    img = ramp(steps(tone, 5), [(196, 178, 158), (222, 206, 182), (237, 224, 200), (246, 236, 215), (252, 245, 229)])
    stain = smooth(0.66, 0.86, cv.noise(4, 7))
    img = mix(img, (214, 184, 150), stain * 0.35)
    img = brush(cv, img, [(64, 20, 2600, 0.5), (34, 11, 7000, 0.5), (18, 6, 7000, 0.35)], 4.0)
    ridge = np.abs(cv.pull(cv.noise(7), (mid - 0.5) * 0.08, 0) - 0.5)
    crack = smooth(0.007, 0.002, ridge) * smooth(0.6, 0.72, cv.noise(5))
    img = mix(img, (150, 126, 108), crack * 0.6)
    h = 0.5 + (tone - 0.56) * 0.5 + (fine - 0.5) * 0.16 - crack * 0.25
    return img, h, 0.92 - (tone - 0.5) * 0.06, 0.012


def timber(cv):
    sway = (cv.noise(3, 2) - 0.5) * 0.05
    grain = cv.pull(cv.noise(26, 1.6), sway, 0)
    vein = cv.pull(cv.noise(60, 2.4), sway, 0)
    adze = cv.noise(5, 11)
    split = smooth(0.24, 0.16, cv.pull(cv.noise(18, 1.3), sway, 0))
    tone = 0.48 + (grain - 0.5) * 0.7 + (vein - 0.5) * 0.35 + (adze - 0.5) * 0.45
    img = ramp(steps(tone, 5), [(48, 32, 32), (72, 48, 40), (98, 68, 50), (126, 90, 62), (158, 118, 80)])
    img = brush(cv, img, [(60, 7, 7000, 0.55), (34, 4, 11000, 0.5)], 4.0, np.pi / 2)
    img = mix(img, (36, 24, 28), split * 0.8)
    h = 0.55 + (adze - 0.5) * 0.5 + (grain - 0.5) * 0.35 - split * 0.4
    return img, h, 0.84 - (tone - 0.5) * 0.1, 0.012


def roof(cv, *, rows, cols, stagger, scallop, power, barrel, colors, accents, gap_color):
    rng = cv.rng
    wob = (cv.noise(cols * 2) - 0.5) * 0.10
    y = cv.v * rows
    row = np.floor(y).astype(int)
    f = y - row

    def edge(r):
        """Column index, position across the tile (-0.5..0.5) and how far down the tile of row r ends."""
        r = r % rows
        x = (cv.u * cols + (r % 2) * stagger) % cols
        col = np.floor(x).astype(int) % cols
        across = x % 1 - 0.5
        # never past 1: a lip that crossed into the next row would be cut off flat
        low = 0.88 - scallop * np.abs(2 * across) ** power + wob + (drop[r, col] - 0.5) * 0.14
        return col, across, low

    drop = rng.random((rows, cols))
    col0, x0, low0 = edge(row)
    col1, x1, low1 = edge(row + 1)
    over = f <= low0  # this row's tile covers the pixel; otherwise the next row's tile shows from under it
    r_id = np.where(over, row, row + 1) % rows
    col, across = np.where(over, col0, col1), np.where(over, x0, x1)
    _, _, low_up = edge(row - 1)
    under = np.where(over, f - (low_up - 1), f - low0)  # distance below the tile above
    to_lip = np.where(over, low0 - f, low1 + 1 - f)
    idx = r_id * cols + col
    side = smooth(0.5, 0.45, np.abs(across))
    lip = smooth(0.0, 0.10, to_lip)
    round_ = np.sqrt(np.clip(1 - (2 * across) ** 2 * 0.97, 0, 1)) if barrel else 1 - 0.18 * (2 * across) ** 2
    h = (0.25 + 0.5 * np.clip(under, 0, 1.2) / 1.2) * (0.3 + 0.7 * lip) * (0.45 + 0.55 * side) * (round_ if barrel else 1)
    shade = np.exp(-np.clip(under, 0, None) / 0.13)
    streak = cv.noise(48, 9)
    tone = 0.56 + (rng.random(rows * cols)[idx] - 0.5) * 0.42 + (streak - 0.5) * 0.35 + (cv.noise(4) - 0.5) * 0.2
    tone += (round_ - 0.75) * (0.75 if barrel else 0.3) - across * (0.3 if barrel else 0.12)
    tone -= shade * 0.5
    img = ramp(steps(tone, 6), colors)
    pick = rng.random(rows * cols)
    lo = 0.0
    for color, share, amount in accents:
        img = mix(img, img * 0.5 + np.array(color) * 0.5, ((pick >= lo) & (pick < lo + share))[idx] * amount)
        lo += share
    img = brush(cv, img, [(24, 8, 9000, 0.5), (13, 4, 16000, 0.45)], 4.0)
    glint = smooth(0.03, 0.06, to_lip) * smooth(0.15, 0.09, to_lip) * side
    img = mix(img, np.minimum(np.array(colors[-1]) * 1.05, 255), glint * 0.6)
    img = mix(img, gap_color, np.maximum(1 - side, smooth(0.07, 0.0, under)) * 0.85)
    return img, h, 0.74 - (tone - 0.5) * 0.12, 0.030


def slate_roof(cv):
    return roof(
        cv,
        rows=8, cols=8, stagger=0.5, scallop=0.30, power=2.4, barrel=False,
        colors=[(34, 42, 70), (52, 68, 102), (74, 95, 130), (98, 122, 156), (128, 154, 184), (170, 192, 212)],
        accents=[((96, 92, 140), 0.16, 0.8), ((88, 134, 142), 0.12, 0.8), ((120, 124, 132), 0.10, 0.7)],
        gap_color=(26, 30, 54),
    )  # fmt: skip


def terracotta_roof(cv):
    return roof(
        cv,
        rows=6, cols=8, stagger=0.0, scallop=0.16, power=2.0, barrel=True,
        colors=[(92, 34, 40), (134, 54, 46), (174, 82, 58), (204, 108, 72), (226, 140, 94), (246, 184, 134)],
        accents=[((206, 128, 70), 0.18, 0.8), ((150, 58, 58), 0.14, 0.8), ((190, 146, 112), 0.08, 0.7)],
        gap_color=(66, 24, 36),
    )  # fmt: skip


def ashlar(cv):
    warp(cv, 0.006, 14)
    rng, cells, y = cv.rng, [], 0.0
    heights = np.array([1.0, 0.8, 1.15, 0.9, 1.05, 0.8, 1.1, 0.95])
    for r, height in enumerate(heights / heights.sum()):
        widths = rng.uniform(0.7, 1.45, 4)
        x = (r % 2) * 0.125 + rng.uniform(-0.02, 0.02)
        for w in widths / widths.sum():
            cells.append((x % 1, y, w, height))
            x += w
        y += height
    idx, d = blocks(cv, cells, 0.0035, 0.008)
    img, h = stone_paint(
        cv, idx, d, len(cells),
        [(104, 102, 118), (134, 131, 140), (160, 156, 156), (182, 177, 170), (204, 198, 186), (228, 221, 205)],
        (78, 74, 94), bevel=0.011,
        accents=[((186, 166, 140), 0.22, 0.6), ((140, 146, 168), 0.18, 0.6)],
    )  # fmt: skip
    return img, h, 0.88 - h * 0.05, 0.016


def paving(cv):
    warp(cv, 0.010, 10)
    rng, grid, free = cv.rng, 8, np.ones((8, 8), bool)
    cells = []
    for j, i in [(j, i) for j in range(grid) for i in range(grid)]:
        if not free[j, i]:
            continue
        for w, h in rng.permutation([(2, 2), (2, 1), (1, 2), (2, 1), (1, 1)]).tolist() + [[1, 1]]:
            js, is_ = np.arange(j, j + h) % grid, np.arange(i, i + w) % grid
            if free[np.ix_(js, is_)].all():
                free[np.ix_(js, is_)] = False
                cells.append((i / grid, j / grid, w / grid, h / grid))
                break
    idx, d = blocks(cv, cells, 0.0055, 0.020)
    img, h = stone_paint(
        cv, idx, d, len(cells),
        [(112, 102, 110), (142, 131, 130), (168, 156, 146), (190, 178, 162), (210, 199, 180), (230, 221, 202)],
        (92, 82, 88), bevel=0.012,
        accents=[((198, 170, 134), 0.24, 0.6), ((150, 152, 164), 0.18, 0.6), ((176, 146, 130), 0.10, 0.6)],
        tone_spread=0.28, chips=0.5,
    )  # fmt: skip
    moss = smooth(-0.004, 0.004, d) * smooth(0.52, 0.66, cv.noise(7))
    img = mix(img, (112, 128, 84), moss * 0.6)  # a little grass in the joints
    return img, h, 0.86 - h * 0.08, 0.014


def planks(cv):
    rng, cells, x = cv.rng, [], 0.0
    cv.uu, cv.vv = cv.u, cv.v
    widths = rng.uniform(0.85, 1.2, 6)
    for w in widths / widths.sum():
        cut = rng.random()
        long = rng.uniform(0.42, 0.58)
        cells += [(x, cut, w, long), (x, (cut + long) % 1, w, 1 - long)]
        x += w
    idx, d = blocks(cv, cells, 0.004, 0.006)
    offs = rng.random((len(cells), 2))[idx]
    sway = (cv.noise(5, 2) - 0.5) * 0.04
    grain = cv.pull(cv.noise(34, 1.8), offs[..., 0] + sway, offs[..., 1])
    vein = cv.pull(cv.noise(70, 3), offs[..., 0] + sway, offs[..., 1])
    face = smooth(0, 0.012, -d)
    tone = 0.52 + (rng.random(len(cells))[idx] - 0.5) * 0.36 + (grain - 0.5) * 0.6 + (vein - 0.5) * 0.3
    tone += cv.light(face, 0.018) * 0.3
    img = ramp(steps(tone, 5), [(86, 54, 44), (122, 82, 58), (156, 110, 74), (186, 138, 94), (214, 170, 122)])
    img = brush(cv, img, [(48, 7, 8000, 0.5), (26, 4, 13000, 0.5)], 4.0, np.pi / 2)
    c = np.array(cells)[idx]
    along = np.minimum((cv.v - c[..., 1]) % 1, (c[..., 1] + c[..., 3] - cv.v) % 1) - 0.028
    off = np.abs((cv.u - c[..., 0] - c[..., 2] / 2 + 0.5) % 1 - 0.5) - c[..., 2] * 0.26
    nail = np.hypot(along, off)
    img = mix(img, (60, 46, 48), smooth(0.0085, 0.006, nail))
    img = mix(img, (150, 132, 118), smooth(0.004, 0.002, np.hypot(along + 0.002, off + 0.002)))
    img = mix(img, (52, 34, 36), smooth(-0.0035, 0.001, d))
    h = face * (0.8 + 0.2 * rng.random(len(cells))[idx]) + (grain - 0.5) * 0.2 * face
    return img, h, 0.82 - (tone - 0.5) * 0.1, 0.014


def cliff(cv):
    """Big painted planes: each cell of a stretched Voronoi pattern is a tilted flat face, with moss on the ledges."""
    warp(cv, 0.05, 6)
    rng, count = cv.rng, 26
    px, py = rng.random(count), rng.random(count)
    best, second = np.full((cv.n, cv.n), 9.0), np.full((cv.n, cv.n), 9.0)
    idx = np.zeros((cv.n, cv.n), int)
    for i in range(count):
        dx = ((cv.uu - px[i] + 0.5) % 1 - 0.5) * 1.35  # tall cells, like cliff columns
        dy = (cv.vv - py[i] + 0.5) % 1 - 0.5
        dist = np.hypot(dx, dy)
        closer = dist < best
        second = np.where(closer, best, np.minimum(second, dist))
        idx = np.where(closer, i, idx)
        best = np.where(closer, dist, best)
    lx = (cv.uu - px[idx] + 0.5) % 1 - 0.5
    ly = (cv.vv - py[idx] + 0.5) % 1 - 0.5
    crease = second - best
    tilt = rng.uniform(-1, 1, (count, 2))[idx]
    crack = np.abs(cv.pull(cv.noise(9, 6), (cv.noise(12) - 0.5) * 0.05, 0) - 0.5)
    line = smooth(0.012, 0.003, crack) * smooth(0.45, 0.6, cv.noise(6))
    h = 0.45 + rng.random(count)[idx] * 0.25 + (lx * tilt[..., 0] + ly * tilt[..., 1]) * 1.1
    h = h * smooth(0, 0.05, crease) + (cv.noise(18, 14) - 0.5) * 0.12 - line * 0.12
    face = rng.random(count)[idx] - 0.5
    tone = 0.5 + face * 0.45 + (cv.noise(14, 8) - 0.5) * 0.4 + (cv.noise(4) - 0.5) * 0.2 - ly * 1.0
    img = ramp(steps(tone, 5), [(70, 72, 90), (98, 99, 112), (128, 126, 130), (160, 154, 148), (194, 186, 170)])
    img = mix(img, (62, 60, 80), np.maximum(smooth(0.022, 0.0, crease), line) * 0.8)
    shelf = smooth(0.02, 0.05, crease) * smooth(0.0, -0.09, ly + (cv.noise(16) - 0.5) * 0.12)  # the top of each face
    moss = np.clip(shelf * smooth(0.38, 0.55, cv.noise(5)), 0, 1)
    moss = smooth(0.35, 0.6, moss)
    green = ramp(steps(0.5 + (cv.noise(30) - 0.5) * 1.1, 4), [(52, 74, 50), (80, 106, 56), (116, 140, 70), (156, 172, 96)])
    img = mix(img, green, moss)
    img = brush(cv, img, [(40, 13, 6000, 0.55), (20, 7, 12000, 0.5)])
    rim = np.clip(cv.light(moss, 0.01), 0, 1) * 0.5
    img = mix(img, (186, 198, 122), rim * 0.6)
    return img, h + moss * 0.08, 0.92 - moss * 0.02, 0.020


# name -> (painter, output pixels, seed)
MATERIALS = {
    "CreamPlaster": (plaster, 512, 11),
    "DarkTimber": (timber, 512, 12),
    "SlateRoof": (slate_roof, 512, 13),
    "TerracottaRoof": (terracotta_roof, 512, 14),
    "CastleAshlar": (ashlar, 1024, 15),
    "PlazaPaving": (paving, 1024, 16),
    "WoodPlanks": (planks, 512, 17),
    "MossyCliff": (cliff, 512, 18),
}


def seam(img):
    """Jump across the tile border over the strongest line inside the tile: above 1 the border would be the most visible
    line. (Roof rows and plank gaps are strong lines themselves, so the average jump is no measure.)"""
    a = img.astype(float)
    rows = np.abs(a - np.roll(a, 1, axis=0)).mean(axis=(1, 2))
    cols = np.abs(a - np.roll(a, 1, axis=1)).mean(axis=(0, 2))
    return max(rows[0] / rows[1:].max(), cols[0] / cols[1:].max())


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    names = sys.argv[2:] or list(MATERIALS)
    sheet = []
    for name in names:
        paint, size, seed = MATERIALS[name]
        cv = Canvas(size, seed)
        img, h, rough, strength = paint(cv)
        gx, gy = cv.slope(h)
        nrm = np.dstack([-gx * strength * 2, gy * strength * 2, np.ones_like(h)])  # OpenGL: green points up
        nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
        maps = {"color": img, "normal": nrm * 127.5 + 127.5, "roughness": np.clip(rough, 0, 1) * 255}
        for kind, data in maps.items():
            pic = Image.fromarray(np.clip(data, 0, 255).astype("uint8")).reduce(2)
            pic.save(out / f"{name}_{kind}.png", optimize=True)
            if kind == "color":
                ratio = seam(np.asarray(pic))
                mean = np.asarray(pic).reshape(-1, 3).mean(axis=0).round()
                print(f"{name}: seam {ratio:.2f}, mean colour {mean.tolist()}")
                assert ratio < 1.15, f"{name} shows a seam"
                small = pic.resize((400, 400), Image.LANCZOS)
                tile = Image.new("RGB", (800, 800))
                for k in range(4):
                    tile.paste(small, (k % 2 * 400, k // 2 * 400))
                sheet.append(tile.resize((640, 640), Image.LANCZOS))
    board = Image.new("RGB", (640 * min(4, len(sheet)), 640 * ((len(sheet) + 3) // 4)))
    for k, tile in enumerate(sheet):
        board.paste(tile, (k % 4 * 640, k // 4 * 640))
    board.save(out / "sheet.png")


main()

"""Paints the skins of the Dawnbreaker and cuts its blade into pieces.

Everything starts from height maps drawn on the outlines: the colour, the normal map and the mesh lines come from the same maps.
Writes <sheet>-{color,normal,metal,rough,glow}.png blade-dawn.png and cuts.json (outline and inner lines of every piece, for build.py).
Needs a python3 with numpy, scipy and opencv.
"""
import json
import math
import pathlib
import sys

import cv2
import numpy as np
from scipy import ndimage as nd

import outlines as o

OUT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).parent.parent / "renders/dawnbreaker")
OUT.mkdir(parents=True, exist_ok=True)
R = 4  # raster dots for one unit of the drawing
FRAMES = {"blade": (55, 50, 535, 1080), "hilt": (50, 895, 560, 1725)}
SIZE = (1024, 2048)
rng = np.random.default_rng(7)


def rgb(*c):
    return np.array(c, np.float32) / 255


INDIGO, BLUE, DAWN, PALE = rgb(22, 30, 96), rgb(44, 104, 226), rgb(98, 176, 255), rgb(214, 238, 255)
DARK, STEEL, EDGE = rgb(30, 33, 48), rgb(74, 80, 104), rgb(168, 178, 204)
BROWN, BRONZE, GOLD, SHINE = rgb(40, 27, 26), rgb(112, 76, 50), rgb(196, 146, 72), rgb(255, 226, 158)
LEATHER, ROSE, SUN = rgb(44, 34, 46), rgb(255, 150, 128), rgb(255, 226, 196)


class Sheet:
    def __init__(self, name):
        self.name = name
        self.x0, self.y0, x1, y1 = FRAMES[name]
        self.w, self.h = (x1 - self.x0) * R, (y1 - self.y0) * R
        self.X, self.Y = np.meshgrid(self.x0 + (np.arange(self.w) + 0.5) / R, self.y0 + (np.arange(self.h) + 0.5) / R)
        self.X, self.Y = self.X.astype(np.float32), self.Y.astype(np.float32)
        self.color = np.zeros((self.h, self.w, 3), np.float32)
        self.height = np.zeros((self.h, self.w), np.float32)
        self.metal, self.rough, self.glow = (np.zeros((self.h, self.w), np.float32) for _ in range(3))
        self.cover = np.zeros((self.h, self.w), bool)

    def px(self, line):
        return np.round((np.array([(p[0], p[1]) for p in line]) - (self.x0, self.y0)) * R * 16 - 8).astype(np.int32)

    def fill(self, *lines):
        m = np.zeros((self.h, self.w), np.uint8)
        cv2.fillPoly(m, [self.px(l) for l in lines], 1, shift=4)
        return m > 0

    def stroke(self, line, width, closed=False):
        m = np.zeros((self.h, self.w), np.uint8)
        cv2.polylines(m, [self.px(line)], closed, 1, max(1, int(width * R)), cv2.LINE_AA, 4)
        return m > 0

    def deep(self, mask):
        """How far inside the mask, in units."""
        return (cv2.distanceTransform(mask.astype(np.uint8), cv2.DIST_L2, 5) / R).astype(np.float32)

    def noise(self, size, stretch=1):
        a = rng.standard_normal((max(4, int(self.h / R / size / stretch) + 3), max(4, int(self.w / R / size) + 3))).astype(np.float32)
        a = cv2.resize(a, (self.w, self.h), interpolation=cv2.INTER_CUBIC)
        return a / (a.std() + 1e-6)

    def lay(self, mask, height, color, metal, rough, glow=0.0):
        """Puts a part on top of what is there."""
        self.cover |= mask
        self.height[mask] = height[mask]
        self.color[mask] = color[mask] if color.ndim == 3 else color
        for map_, v in ((self.metal, metal), (self.rough, rough), (self.glow, glow)):
            map_[mask] = v[mask] if isinstance(v, np.ndarray) else v

    def tint(self, share, color):
        share = np.clip(share, 0, 1)[..., None]
        self.color += (color - self.color) * share

    def finish(self):
        """Light from the upper left, dark corners, worn edges; then writes the maps."""
        h = self.height
        soft = cv2.GaussianBlur(h, (0, 0), 0.7 * R)
        gy, gx = np.gradient(soft * R)
        lit = np.clip((gx * 0.75 + gy * 0.66) / np.sqrt(1 + gx * gx + gy * gy), -1, 1) * (1 - self.glow)
        near = cv2.GaussianBlur(h, (0, 0), 3 * R)
        far = cv2.GaussianBlur(h, (0, 0), 10 * R)
        hollow = np.clip((near - soft) / 2.2, 0, 1) * 0.5 + np.clip((far - soft) / 7, 0, 1) * 0.45
        worn = np.clip((soft - near) / 1.1 - 0.35, 0, 1) * np.clip(0.75 + 0.3 * self.noise(9), 0, 1)
        c = self.color * (1 + 0.55 * np.clip(lit, 0, 1) - 0.5 * np.clip(-lit, 0, 1))[..., None]
        c *= (1 - np.clip(hollow, 0, 0.75) * (1 - self.glow))[..., None]
        shine = np.where(self.color[..., 2:] > self.color[..., :1], EDGE, SHINE)
        c += (shine - c) * (worn * self.metal * 0.62)[..., None]
        # colours run on past the outline, so that no edge catches an empty dot
        if not self.cover.all():
            i = nd.distance_transform_edt(~self.cover, return_distances=False, return_indices=True)
            c, soft2 = c[i[0], i[1]], h[i[0], i[1]]
            self.metal, self.rough, self.glow = self.metal[i[0], i[1]], self.rough[i[0], i[1]], self.glow[i[0], i[1]]
        else:
            soft2 = h
        fine = cv2.GaussianBlur(soft2, (0, 0), 0.6 * R) - cv2.GaussianBlur(soft2, (0, 0), 14 * R)
        gy, gx = np.gradient(fine * R)
        n = np.dstack([-gx * 0.8, gy * 0.8, np.ones_like(gx)])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        self.save("color", c)
        self.save("normal", n * 0.5 + 0.5)
        for name, m in (("metal", self.metal), ("rough", self.rough), ("glow", self.glow)):
            self.save(name, np.dstack([m] * 3))
        look = np.where(self.cover[..., None], c, 0.93)
        cv2.imwrite(str(OUT / f"{self.name}-look.jpg"), cv2.resize((np.clip(look, 0, 1)[..., ::-1] * 255).astype(np.uint8), None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA))

    def save(self, kind, image):
        image = cv2.resize(np.clip(image, 0, 1).astype(np.float32), SIZE, interpolation=cv2.INTER_AREA)
        cv2.imwrite(str(OUT / f"{self.name}-{kind}.png"), (image[..., ::-1] * 255 + 0.5).astype(np.uint8))


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bevel(d, wide, high):
    """A flat top with one clean slope to the edge."""
    return np.minimum(d / wide, 1) * high


def paintBlade():
    s = Sheet("blade")
    X, Y = s.X, s.Y
    whole, fork, slot = s.fill(o.BLADE), s.fill(o.FORK), s.fill(o.SLOT)
    dw, df, ds = s.deep(whole), s.deep(fork), s.deep(slot)
    light = whole & ~fork

    # the light: long crystal faces that lean outward, each cut at its own angle
    n = 60
    seeds = np.stack([rng.uniform(60, 530, n), rng.uniform(50, 1080, n)], 1)
    best = np.full(X.shape, 1e9, np.float32)
    second, which = best.copy(), np.zeros(X.shape, np.int32)
    for i, (sx, sy) in enumerate(seeds):
        a = (X - sx) + 0.32 * (Y - sy) * (1 if sx < 330 else -1)
        d = np.hypot(a * 1.7, (Y - sy) * 0.3)
        closer = d < best
        second = np.where(closer, best, np.minimum(second, d))
        which[closer], best = i, np.where(closer, d, best)
    seam = second - best
    lean = rng.uniform(-1, 1, (n, 2)) * (0.16, 0.05)
    shade = rng.uniform(-1, 1, n)
    face = (X - seeds[which, 0]) * lean[which, 0] + (Y - seeds[which, 1]) * lean[which, 1]
    toSteel = nd.distance_transform_edt(~fork) / R
    height = bevel(dw, 13, 13) + np.minimum(dw / 40, 1) * 6 + np.clip(face, -4, 4) * step(4, 14, dw)
    t = step(0, 1, toSteel / (toSteel + dw * 1.0 + 1))  # 0 at the steel, 1 at the edge
    c = INDIGO + (BLUE - INDIGO) * step(0.0, 0.5, t)[..., None]
    c = c + (DAWN - c) * step(0.45, 0.98, t)[..., None] * 0.9
    c = c * (1 + 0.24 * shade[which])[..., None]
    flow = np.clip(s.noise(7, 16) - 0.75, 0, 1) * step(2, 12, toSteel)
    c += (DAWN - c) * (flow * 0.45)[..., None]
    line = 1 - step(0.4, 2.6, seam)
    c += (PALE - c) * (line * 0.3)[..., None]
    rim = 1 - step(1, 6.5, dw)
    c += (PALE - c) * (rim * 0.92)[..., None]
    glow = np.clip(0.16 + 0.5 * step(0.5, 1, t) + 0.7 * rim + 0.2 * line + 0.3 * flow, 0, 1)
    s.lay(light, height, c, 0.0, 0.24, glow)
    dark = 1 - step(0, 9, toSteel)
    s.color[light] *= (1 - 0.6 * dark[light])[:, None]
    s.glow[light] *= 1 - 0.8 * dark[light]

    # the steel fork: two slopes, a groove along the rim, runes along the prongs
    h = 20 + bevel(df, 7, 9) + step(7, 9, df) * -2.2 + step(12, 15, df) * 1.6
    grain = s.noise(1.3, 26) * 0.5 + s.noise(5, 5) * 0.5
    c = DARK + (STEEL - DARK) * np.clip(0.62 + 0.13 * grain, 0, 1)[..., None]
    rimmed = (df > 1.2) & (df < 6.2)
    c = np.where(rimmed[..., None], c * 1.25, c)
    s.lay(fork & ~slot, h, c, 0.9, np.clip(0.42 + 0.05 * grain, 0, 1))
    marks = np.zeros_like(fork)
    for y in range(612, 900, 26):
        for x, side in ((303, 1), (369, -1)) if y < 780 else ((322, 1),):
            marks |= s.stroke([(x - 4, y), (x, y - 7), (x + 4, y), (x, y + 6)], 1.3, True)
            marks |= s.stroke([(x, y - 11), (x, y + 11)], 1.0)
    marks &= fork & ~slot & (df > 9)
    s.height[marks] -= 2.4
    s.tint(marks * 0.85, GOLD)
    # the slot of light
    s.lay(slot, 12 + np.minimum(ds, 8) * 0.7, BLUE + (PALE - BLUE) * step(1, 11, ds)[..., None], 0.0, 0.25, 0.35 + 0.65 * step(0, 8, ds))
    toSlot = nd.distance_transform_edt(~slot) / R
    s.tint((fork & ~slot) * (1 - step(0, 9, toSlot)) * 0.55, DAWN)

    # the cracks: pale along both lips
    cut = np.zeros_like(fork)
    for k in o.CRACKS:
        cut |= s.stroke(k, 1.4)
    toCut = nd.distance_transform_edt(~cut) / R
    lip = (1 - step(0.4, 3.4, toCut)) * whole
    s.tint(lip * 0.85, DAWN * 0.55 + PALE * 0.45)
    s.glow = np.maximum(s.glow, lip * 0.7)
    s.metal *= 1 - lip
    s.height -= (1 - step(0, 4, toCut)) * 5 * whole
    s.finish()

    pieces, count = nd.label(whole & ~cut)
    found = [(np.count_nonzero(pieces == i), i) for i in range(1, count + 1)]
    found = [i for size, i in sorted(found, reverse=True) if size > 200 * R * R]
    result = []
    for i in found:
        mask = nd.binary_dilation(pieces == i, iterations=int(0.5 * R)) & whole
        lines = contour(s, mask)
        cy = (np.nonzero(mask)[0].mean() / R) + s.y0
        result.append({"outer": max(lines, key=len), "y": float(cy)})
    result.sort(key=lambda p: -p["y"])
    # the shape of the mesh: steel stands out of the light, the slot lies in the steel
    shape = 2 + bevel(dw, 13, 9) + np.minimum(dw / 40, 1) * 6
    shape = np.where(fork, 21 + bevel(df, 7, 6), shape)
    shape = np.where(slot, 18 + np.minimum(ds, 8) * 0.8, shape)
    shape = shape - (1 - step(0, 5, toCut)) * 4
    np.save(OUT / "shape.npy", shape[::2, ::2].astype(np.float16))
    near = nd.distance_transform_edt(~fork) / R
    ways = [loop for m in (dw > 5, dw > 13, near < 0.8, df > 0.8, df > 7, nd.binary_dilation(slot, iterations=3), ds > 0.8) for loop in contour(s, m)]
    return {"pieces": result, "ways": ways}


def contour(s, mask, slack=0.45):
    lines, _ = cv2.findContours(mask.astype(np.uint8), cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    out = []
    for l in lines:
        p = nd.gaussian_filter1d(l[:, 0, :].astype(np.float32), 2, axis=0, mode="wrap")
        p = cv2.approxPolyDP(p[:, None, :], slack * R, True)[:, 0, :]
        if len(p) > 2:
            out.append([(round(float(x + 0.5) / R + s.x0, 2), round(float(y + 0.5) / R + s.y0, 2)) for x, y in p])
    return out


def paintHilt():
    s = Sheet("hilt")
    X, Y = s.X, s.Y
    grain = s.noise(1.6, 3) * 0.5 + s.noise(7) * 0.5

    def metal(mask, height, low, high, share, rough=0.38):
        c = low + (high - low) * np.clip(share + 0.07 * grain, 0, 1)[..., None]
        s.lay(mask, height, c, 0.92, np.clip(rough + 0.05 * grain, 0, 1))

    # grip: dark leather, wound slanting, with thin gold wire
    grip = s.fill(o.GRIP)
    d = s.deep(grip)
    wind = (Y + (X - 322) * 0.62) / 21
    turn = wind - np.floor(wind)
    h = np.sqrt(np.clip(1 - (1 - np.clip(d / 23, 0, 1)) ** 2, 0, 1)) * 20 + np.sin(turn * math.pi) ** 0.6 * 3.4
    c = LEATHER * (0.72 + 0.5 * np.sin(turn * math.pi)[..., None] + 0.09 * s.noise(1.1)[..., None])
    s.lay(grip, h, c, 0.0, 0.78)
    wire = grip & (np.abs(turn - 0.02) < 0.05)
    s.tint(wire * 1.0, GOLD)
    s.metal[wire] = 0.9

    # pommel: a gold wing around a dark keel
    pommel = s.fill(o.POMMEL)
    d = s.deep(pommel)
    metal(pommel, bevel(d, 5, 9) - (step(5.5, 7, d) - step(8.5, 10, d)) * 2.5 + d * 0.35, BROWN, GOLD, 0.72)

    # horns of the guard, a ridge along the middle, gold toward the point
    for horn, tip in ((o.HORN_LEFT, (66, 968)), (o.HORN_RIGHT, (552, 1244)), (o.SPUR, (176, 902))):
        m = s.fill(horn)
        d = s.deep(m)
        far = np.hypot(X - tip[0], Y - tip[1])
        metal(m, d * 0.95 + 2, BROWN, BRONZE, 0.7)
        s.tint(m * (1 - step(18, 60, far)) * 0.8, GOLD)
        for r in (52, 62, 72):
            s.height[m & (np.abs(far - r) < 1.7)] -= 3

    # teeth of steel inside the ring
    for tooth in (o.TOOTH, o.FOOT):
        m = s.fill(tooth)
        metal(m, s.deep(m) * 0.8 + 5, DARK, STEEL, 0.75, 0.42)

    # the ring: bronze, two gold rims, a dark band between them with cut signs
    ring = s.fill(o.RING, o.HOLE)
    gap = s.fill(o.GAP)
    ring &= ~gap
    outer = s.deep(s.fill(o.RING))
    inner = (nd.distance_transform_edt(~s.fill(o.HOLE)) / R).astype(np.float32)
    band = np.minimum(outer / 11, inner / 9)
    h = 12 + np.minimum(band, 1) * 8 - (step(1.0, 1.15, band) - 0) * 4.5
    metal(ring, h, BROWN, BRONZE, 0.62)
    rims = ring & (band < 1.05)
    s.tint(rims * 0.78, GOLD)
    dark = ring & (band > 1.12)
    s.tint(dark * 0.55, BROWN)
    a = np.degrees(np.arctan2(Y - 1092, X - 320))
    for k in range(-24, 170, 11):
        turnBy = math.radians(k)
        line = o.oval(314, 1087, 160, 119, 35, 360)
        x, y = line[k]
        ux, uy = math.cos(math.atan2(y - 1092, x - 320)), math.sin(math.atan2(y - 1092, x - 320))
        signs = [(-7, 0, 7, 0), (0, -5, 5, 0), (0, 5, 5, 0)] if k % 2 else [(-6, -4, 6, -4), (-6, 4, 6, 4), (-3, 0, 3, 0)]
        for ax, ay, bx, by in signs:
            m = s.stroke([(x + ux * ax - uy * ay, y + uy * ax + ux * ay), (x + ux * bx - uy * by, y + uy * bx + ux * by)], 1.7) & dark
            s.height[m] -= 3
            s.tint(m * 0.9, SHINE)
    warm = 1 - step(0, 11, inner)  # dawn on the inner lip
    s.tint(ring * warm * 0.55, ROSE)
    s.glow = np.maximum(s.glow, ring * warm * 0.35)

    toGap = nd.distance_transform_edt(~gap) / R
    warm = ring * (1 - step(0, 7, toGap))
    s.tint(warm * 0.9, SUN)
    s.glow = np.maximum(s.glow, warm * 0.9)
    s.metal *= 1 - warm
    for turn, half in o.CLASPS:
        m = s.fill(o.clasp(turn, half))
        d = s.deep(m)
        metal(m, 21 + bevel(d, 5, 7) - (step(6, 7, d) - step(9, 10, d)) * 2.5, BROWN, GOLD, 0.7)

    # collar over the top of the grip
    m = s.fill(o.COLLAR)
    d = s.deep(m)
    metal(m, 21 + bevel(d, 5, 8) - (step(6, 7.5, d) - step(10, 11.5, d)) * 3, BROWN, GOLD, 0.68)
    s.finish()

    # the solid parts: lines at several depths inside each outline, each with its height
    def part(mask, *levels):
        d = s.deep(mask)
        return [{"line": l, "high": high} for deep, high in levels for l in contour(s, mask if deep == 0 else d > deep)]

    parts = [
        part(grip, (0, 3), (1.5, 9), (5, 16), (11, 21), (17, 23)),
        part(pommel, (0, 6), (5, 15), (10, 17)),
        part(ring, (0, 14), (4, 25), (10, 28), (11.5, 24)),
        part(s.fill(o.COLLAR), (0, 24), (5, 34)),
        *[part(s.fill(h), (0, 3), (4, 9), (9, 15), (15, 20)) for h in (o.HORN_LEFT, o.HORN_RIGHT, o.SPUR)],
        *[part(s.fill(t), (0, 6), (6, 14), (14, 20)) for t in (o.TOOTH, o.FOOT)],
        *[part(s.fill(o.clasp(*c)), (0, 24), (5, 33)) for c in o.CLASPS],
    ]
    return parts


def paintSlash(name, white, body, dark):
    """The skin of a cut of light: along the cut from left to right, from the white front edge down to a torn dark hem."""
    w, h = 1024, 256
    v = np.linspace(0, 1, h, dtype=np.float32)[:, None].repeat(w, 1)
    u = np.linspace(0, 1, w, dtype=np.float32)[None].repeat(h, 0)
    lines = cv2.resize(rng.standard_normal((40, 9)).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC)
    c = white + (body - white) * step(0.05, 0.3, v)[..., None]
    c = c + (dark - c) * step(0.4, 0.95, v)[..., None]
    streak = np.clip(lines - 0.7, 0, 1) * step(0.15, 0.4, v)
    c = c + (white - c) * (streak * 0.5)[..., None]
    faces = np.sort(rng.uniform(0, 1.1, 17))  # uneven faces, as in the blade
    face = np.searchsorted(faces, (u + v * 0.06).ravel()).reshape(u.shape)
    c = c * (1 + rng.uniform(-0.2, 0.12, 18)[face] * step(0.12, 0.3, v))[..., None]
    alpha = np.clip(1 - step(0.5, 1, v + lines * 0.13), 0, 1)
    glow = np.clip(1 - step(0.1, 0.8, v) * 0.75 + streak * 0.4, 0, 1)
    out = (np.clip(np.dstack([c[..., ::-1], alpha]), 0, 1) * 255).astype(np.uint8)
    cv2.imwrite(str(OUT / f"{name}-color.png"), out)
    cv2.imwrite(str(OUT / f"{name}-glow.png"), np.dstack([(glow * 255).astype(np.uint8)] * 3))


def paintDawn():
    """The blade while it is whole: its blue light turned to dawn, the steel and the gold as they are."""
    c = cv2.imread(str(OUT / "blade-color.png"))[..., ::-1].astype(np.float32) / 255
    top, low = c.max(2), c.min(2)
    grey = np.interp(top, [0.45, 0.7], [0.4, 0.16])  # steel is a little blue too; the seams of light are pale
    blue = step(0, 1, ((c[..., 2] - c[..., 0]) / np.maximum(top, 1e-3) - grey) / 0.15).astype(np.float32)
    light = np.where(low > 0.6, 1, blue)  # the palest light has no hue left
    k = c @ np.array([0.3, 0.59, 0.11], np.float32)
    ramp = np.stack([rgb(84, 14, 62), rgb(214, 58, 74), rgb(255, 122, 82), rgb(255, 190, 140), rgb(255, 250, 236)])
    d = np.stack([np.interp(k, [0.08, 0.28, 0.45, 0.66, 0.92], ramp[:, i]) for i in range(3)], -1)
    c = c + (d - c) * light[..., None]
    cv2.imwrite(str(OUT / "blade-dawn.png"), (np.clip(c[..., ::-1], 0, 1) * 255).astype(np.uint8))


paintSlash("slash", rgb(244, 250, 255), BLUE, INDIGO)
paintSlash("dawn", rgb(255, 252, 244), rgb(255, 120, 92), rgb(120, 24, 70))
cuts = paintBlade()
paintDawn()
cuts["hilt"] = paintHilt()
cuts["frames"] = FRAMES
(OUT / "cuts.json").write_text(json.dumps(cuts))
print("pieces", len(cuts["pieces"]), "parts", len(cuts["hilt"]))

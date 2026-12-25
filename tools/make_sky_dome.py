"""Paints the cumulus sky that stands round the horizon (client Cumulus.luau): one seamless panorama in layers, cut
into upright panels, plus the soft disc of the low sun. Our own picture: noise and brush rules, no source image.

    python3 tools/make_sky_dome.py <out folder> [panorama width, 5120] [seed] [day|golden|night|storm]

Upload dome_1..8.png and sun_veil.png and put the ids in CloudAtmosphereConfig.TEXTURES. Needs numpy and Pillow."""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

TOP = 68  # degrees of elevation at the panorama's upper edge; 0 at the lower one
PANELS = 8  # CloudAtmosphereConfig.HERO_CLOUDS.panels
RISE = 2.0  # a panel's height as a share of its distance (HERO_CLOUDS.rise)
PIXELS = 1024
RAMP = [0.0, 0.3, 0.5, 0.68, 0.86, 1.0]
PAINT = np.array([(122,166,212),(150,188,222),(186,206,228),(232,222,222),(253,240,226),(255,253,246)], float)
FAR = np.array([222, 214, 224], float)
# Colours along RAMP (shade to lit), the far haze, the two kinds of strokes, the colour under clear pixels and the
# preview's sky (top, horizon). `swell` thickens every layer's body (fuller cover), `soft`
# scales the smoothing of the folds.
MOODS = {
    "day": dict(paint=PAINT, far=FAR, high=(252, 252, 250), low=(240, 230, 230), clear=(225, 228, 236),
                sky=((10, 140, 205), (90, 200, 220)), swell=0, soft=1),
    "golden": dict(paint=np.array([(132,118,168),(160,134,178),(198,154,176),(244,180,150),(255,208,154),(255,237,201)], float),
                   far=np.array([236, 190, 176], float), high=(255, 226, 190), low=(252, 208, 172), clear=(240, 198, 176),
                   sky=((88, 128, 188), (250, 196, 138)), swell=0, soft=1),
    "night": dict(paint=np.array([(34,44,74),(42,54,86),(52,66,100),(68,84,120),(88,104,140),(110,126,160)], float),
                  far=np.array([52, 66, 102], float), high=(72, 86, 122), low=(76, 92, 128), clear=(60, 74, 108),
                  sky=((8, 13, 34), (30, 46, 86)), swell=0, soft=1),
    "storm": dict(paint=np.array([(49,57,72),(58,67,83),(70,80,96),(87,98,114),(111,122,137),(143,153,166)], float),
                  far=np.array([108, 119, 135], float), high=(84, 94, 110), low=(116, 127, 143), clear=(100, 110, 126),
                  sky=((62, 74, 94), (132, 144, 158)), swell=.22, soft=2.2),
}

def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

class Sky:
    def __init__(s, seed, w, mood="day"):
        s.mood = MOODS[mood]
        s.rng = np.random.default_rng(seed); s.w, s.h = w, round(w * TOP / 360)
        s.y, s.x = np.mgrid[0:s.h, 0:w].astype(np.float32); s.d = 360 / w
        s.x = s.x * s.d; s.y = TOP - (s.y + .5) * s.d
        s.rgb = np.zeros((s.h, w, 3), np.float32); s.a = np.zeros((s.h, w), np.float32)
    def noise(s, cell, x=None, y=None):
        """Smooth value noise about `cell` degrees across, joined at 360."""
        x = s.x if x is None else x; y = s.y if y is None else y
        n = round(360 / cell); m = int(TOP / cell) + 8
        g = s.rng.random((m, n)).astype(np.float32)
        u, v = x / 360 * n, y / cell + 3
        i, j = np.floor(u).astype(int), np.floor(v).astype(int); fu, fv = u - i, v - j
        fu = fu * fu * (3 - 2 * fu); fv = fv * fv * (3 - 2 * fv)
        j = np.clip(j, 0, m - 2); i0, i1 = i % n, (i + 1) % n
        return ((g[j, i0] * (1 - fu) + g[j, i1] * fu) * (1 - fv) + (g[j + 1, i0] * (1 - fu) + g[j + 1, i1] * fu) * fv) * 2 - 1
    def puffs(s, cell, x, y):
        """Round heads: 1 at a head's middle, 0 in the crease between heads."""
        n = round(360 / cell); m = int(TOP / cell) + 8; r = s.rng
        px, py, size = (r.random((m, n)).astype(np.float32) for _ in range(3))
        u, v = x / 360 * n, y / cell + 3
        i, j = np.floor(u).astype(int), np.floor(v).astype(int)
        best = np.full(u.shape, 9, np.float32)
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                a, b = np.clip(j + dj, 0, m - 1), (i + di) % n
                q = ((i + di + px[a, b] - u) ** 2 + (j + dj + py[a, b] - v) ** 2) / (.55 + .9 * size[a, b])
                np.minimum(best, q, out=best)
        return np.clip(1 - best, 0, 1)
    def blur(s, a, deg):
        """Gaussian by FFT; wraps sideways, mirrors up and down."""
        b = np.concatenate([a, a[::-1]]); k = np.fft.rfft2(b); q = deg / s.d
        fy = np.fft.fftfreq(b.shape[0])[:, None]; fx = np.fft.rfftfreq(b.shape[1])[None]
        return np.fft.irfft2(k * np.exp(-2 * (np.pi * q) ** 2 * (fx * fx + fy * fy)), b.shape)[:s.h].astype(np.float32)
    def layer(s, body, head, haze=0., cover=1., rough=1.5):
        """`body` is about 1 deep inside the clouds, 0 on their outline and negative outside; `head` the size of the heads."""
        wx, wy = s.noise(head * 2), s.noise(head * 2)
        fx, fy = s.noise(head * .5), s.noise(head * .5)
        x, y = s.x + wx * head * .3 + fx * head * .07, s.y + wy * head * .3 + fy * head * .07
        big, mid, small = s.puffs(head * 1.9, x, y), s.puffs(head * .85, x, y), s.puffs(head * .36, x, y)
        bumps = .62 * big + .33 * mid + .13 * small
        f = body + s.mood["swell"] + rough * (bumps - .62)
        ragged = .06 + .4 * smooth(-.1, .7, s.noise(head * 3))  # crisp here, melting there
        alpha = smooth(0, ragged, f) * cover
        relief = np.sqrt(np.clip(f, 0, 1.3)) * head * 1.5 + (1.25 * np.sqrt(big) + .5 * np.sqrt(mid) + .05 * np.sqrt(small)) * head * .8
        relief = s.blur(relief, head * .13 * s.mood["soft"])  # smooth folds: sharper ones read as rock
        gy, gx = np.gradient(relief, s.d); gy = -gy
        near = (-gx * -.62 + -gy * .78) / np.sqrt(1 + gx * gx + gy * gy)
        soft = s.blur(alpha, head * .9); sh = int(head * .9 / s.d)
        rim = 1 - np.roll(soft, (sh, sh), (0, 1))  # little cloud toward the light: a lit edge
        rim[:sh] = 1 - soft[:sh]
        alpha = alpha * (1 - .75 * smooth(.45, .1, rim) * smooth(.9, 0, f + .5 * fx))  # the shaded side melts into the sky
        wash = s.noise(head * 4) * .10
        edge = smooth(.12, .85, rim)
        lit = .30 + (.24 + .2 * edge) * near + .60 * edge + wash  # the shade side stays calm
        rgb = np.dstack([np.interp(lit, RAMP, s.mood["paint"][:, i]) for i in range(3)]).astype(np.float32)
        h = np.clip(haze + .35 * smooth(14, 3, s.y), 0, 1)[..., None]
        s.over(rgb * (1 - h) + s.mood["far"] * h, alpha)
    def over(s, rgb, alpha):
        out = alpha + s.a * (1 - alpha)
        s.rgb = (rgb * alpha[..., None] + s.rgb * (s.a * (1 - alpha))[..., None]) / np.maximum(out, 1e-4)[..., None]; s.a = out
    def away(s, az): return (s.x - az + 180) % 360 - 180
    def heaps(s, spots):
        """Union of cumulus outlines: (azimuth, foot, half width, height)."""
        f = np.full(s.x.shape, -2, np.float32)
        for az, foot, half, tall in spots:
            for k in range(6):
                c = 0 if k == 0 else s.rng.uniform(-.75, .75)
                t = tall if k == 0 else tall * s.rng.uniform(.3, .8)
                w = half * (s.rng.uniform(.38, .55) if k == 0 else s.rng.uniform(.3, .5))
                u = (s.away(az + c * half)) / w; v = (s.y - foot) / t
                e = 1 - np.abs(u) ** 2.4 / np.clip(1.25 - .75 * np.clip(v, 0, 1), .2, 2) - np.clip(v, 0, None) ** 3
                np.maximum(f, np.minimum(e, 1 + v * t / 3), out=f)
        return np.clip(f * .8, -2, .75)
    def strokes(s, n, el, long, thick, slant, colour, strength):
        r = s.rng; hair = s.noise(.5, s.x, s.y * 1 + s.x * 0)
        a = np.zeros_like(s.x)
        for _ in range(n):
            u0 = s.away(r.uniform(0, 360)); v0 = s.y - r.uniform(*el); q = r.uniform(*slant)
            L, T = r.uniform(*long), r.uniform(*thick)
            u = (u0 * np.cos(q) + v0 * np.sin(q)) / L; v = (-u0 * np.sin(q) + v0 * np.cos(q)) / T - r.uniform(-.8, .8) * u * u + .35 * np.sin(u * 5 + r.uniform(0, 6))
            np.maximum(a, smooth(0, .5, 1 - np.abs(u) ** 1.5 - np.abs(v) + .35 * hair) * r.uniform(*strength), out=a)
        s.over(np.broadcast_to(np.array(colour, np.float32), s.rgb.shape), a)

def paint(job):
    """One layer of the picture on its own, so the layers can be painted at the same time."""
    kind, seed, w, mood = job
    s = Sky(seed * 100 + kind, w, mood)
    r = s.rng

    def ring(n, j):
        return [(i + r.uniform(-j, j)) * 360 / n for i in range(n)]

    if kind == 0:  # thin slanted strokes in the gaps, and wide broken banks leaning with the wind
        s.strokes(34, (24, 54), (3, 9), (.25, .7), (.45, .8), s.mood["high"], (.5, .95))
        lean = s.x + s.y * .9
        bank = s.noise(24, lean % 360) * .7 + s.noise(11, lean % 360) * .45
        s.layer(bank + .02 - 1.6 * smooth(42, 58, s.y) - 1.2 * smooth(30, 16, s.y), 4.6, .08, .95, 1.2)
    elif kind == 4:  # storm only: a broken deck that closes most of the gaps
        deck = s.noise(30) * .5 + s.noise(12) * .4
        s.layer(deck + .1 - 1.4 * smooth(40, 58, s.y) - 1.2 * smooth(18, 6, s.y), 6, .12, .96, 1.1)
    elif kind == 1:
        s.layer(s.heaps([(a, r.uniform(8, 13), r.uniform(20, 30), r.uniform(12, 22)) for a in ring(9, .35)]), 5, .25)
    elif kind == 2:  # the towers
        tall = (38, 24, 33, 27, 40, 22)
        s.layer(s.heaps([(a, r.uniform(5, 8), r.uniform(17, 24), t) for a, t in zip(ring(6, .22), tall)]), 6.5)
    else:  # low banks, and flat streaks over their feet
        s.layer(s.heaps([(a, r.uniform(3, 6), r.uniform(14, 24), r.uniform(6, 13)) for a in ring(14, .4)]), 3.2, .3)
        s.strokes(60, (3, 15), (9, 24), (.4, 1.1), (-.06, .06), s.mood["low"], (.4, .85))
    return s.rgb, s.a


def panorama(seed, w, mood="day"):
    s = Sky(seed, w, mood)
    with ProcessPoolExecutor(4) as pool:
        for rgb, alpha in pool.map(paint, [(k, seed, w, mood) for k in ([4] if mood == "storm" else []) + [0, 1, 2, 3]]):
            s.over(rgb, alpha)
    s.a = s.a * smooth(0, 5, s.y) * smooth(61, 55, s.y)
    return kuwahara(np.dstack([s.rgb, s.a * 255]), max(2, round(w / 2000)))


def kuwahara(a, r):
    """Each spot takes the calmest of its four neighbourhoods: strokes with edges in place of airbrush."""
    pre = a.copy(); pre[..., :3] *= a[..., 3:] / 255
    H, W = a.shape[:2]; k = r + 1
    def box(v):
        v = np.pad(np.pad(v, ((k, r), (0, 0)), "edge"), ((0, 0), (k, r)), "wrap").astype(np.float64)
        c = v.cumsum(0).cumsum(1); return ((c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / k**2).astype(np.float32)
    lum = pre[..., :3] @ np.array([.3, .55, .15], np.float32) + 110 * (1 - a[..., 3] / 255)
    var = box(lum * lum) - box(lum) ** 2
    at = [(0, 0), (0, r), (r, 0), (r, r)]
    best = np.stack([var[y:y + H, x:x + W] for y, x in at]).argmin(0); out = np.empty_like(pre)
    for c in range(4):
        b = box(pre[..., c]); out[..., c] = np.choose(best, [b[y:y + H, x:x + W] for y, x in at])
    out[..., :3] /= np.maximum(out[..., 3:] / 255, 1e-3)
    return np.clip(out, 0, 255)

def panel(pano, k):
    """What an upright panel at azimuth step `k` must carry for the seen picture to be the panorama."""
    h, w = pano.shape[:2]
    side = np.tan(np.pi / PANELS)
    x = ((np.arange(PIXELS) + .5) / PIXELS * 2 - 1)[None] * side
    up = (1 - (np.arange(PIXELS) + .5) / PIXELS)[:, None] * RISE
    u = (np.degrees(np.arctan(x)) + k * 360 / PANELS) / 360 * w - .5
    v = (1 - np.degrees(np.arctan(up / np.sqrt(1 + x * x))) / TOP) * h - .5
    u, v = np.broadcast_to(u, v.shape), np.clip(v, 0, h - 1.001)
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    fu, fv = (u - i)[..., None], (v - j)[..., None]
    a, b = i % w, (i + 1) % w
    return (pano[j, a] * (1 - fu) + pano[j, b] * fu) * (1 - fv) + (pano[j + 1, a] * (1 - fu) + pano[j + 1, b] * fu) * fv


def fill(a, clear):
    """Clear pixels take the cloud's pale colour, or filtering draws dark rims."""
    k = smooth(0, 40, a[..., 3:])
    return np.dstack([a[..., :3] * k + np.array(clear) * (1 - k), a[..., 3]])


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    mood = sys.argv[4] if len(sys.argv) > 4 else "day"
    look = MOODS[mood]
    pano = panorama(int(sys.argv[3]) if len(sys.argv) > 3 else 23, int(sys.argv[2]) if len(sys.argv) > 2 else 5120, mood)
    for k in range(PANELS):
        Image.fromarray(np.clip(fill(panel(pano, k), look["clear"]), 0, 255).astype("uint8")).save(out / f"dome_{k + 1}.png")
    if mood == "day":  # one veil, for the low sun of the default sky
        yy, xx = np.mgrid[-1:1:256j, -1:1:256j]
        disc = np.clip(1 - np.hypot(xx, yy), 0, 1)
        veil = np.dstack([np.full((256, 256, 3), 255), 255 * disc**1.6])
        Image.fromarray(veil.astype("uint8")).save(out / "sun_veil.png")
    e = np.linspace(TOP, 0, pano.shape[0])[:, None, None]
    m, k = smooth(5, 55, e), pano[..., 3:] / 255
    sky = np.array(look["sky"][0]) * m + np.array(look["sky"][1]) * (1 - m)
    Image.fromarray((pano[..., :3] * k + sky * (1 - k)).astype("uint8")).save(out / "preview.jpg", quality=92)

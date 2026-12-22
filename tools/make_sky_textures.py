# Draws the sky's own textures (see src/shared/CloudAtmosphereConfig.luau, TEXTURES). Fixed seeds.
# Usage: python3 make_sky_textures.py <out folder>
#   -> star_face.png, planet_clouds.png, horizon_ring.png, aurora.png, cumulus_1.png to cumulus_3.png
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

N = 1024
RING_RADIUS = 0.8  # of half the image: the planet's edge; the glow fades out between it and the border


def stars(rng):
    img = np.zeros((N, N, 3)) + np.array([15, 24, 66])  # deep blue, not black: the sky just over the clouds
    yy, xx = np.mgrid[-6:7, -6:7]
    tints = [(255, 255, 255), (190, 210, 255), (255, 226, 190)]
    for _ in range(420):
        x, y = rng.integers(8, N - 8, 2)
        glow = np.exp(-(xx**2 + yy**2) / (0.5 + 2.6 * rng.random() ** 6))[..., None]
        img[y - 6 : y + 7, x - 6 : x + 7] += glow * np.array(tints[rng.integers(0, 3)]) * (0.3 + 0.7 * rng.random())
    return img


def noise(rng, cells):
    small = Image.fromarray((rng.random((cells, cells)) * 255).astype("uint8"))
    return np.asarray(small.resize((N, N), Image.BICUBIC)).astype(float) / 255


def clouds(rng):
    f = sum(noise(rng, 7 * 2**k) * 0.6**k for k in range(6))
    f = (f - f.min()) / (f.max() - f.min())
    # domain warp: drags the noise into swirls
    yy, xx = np.mgrid[0:N, 0:N]
    wx = ((noise(rng, 6) - 0.5) * 90 + xx).astype(int).clip(0, N - 1)
    wy = ((noise(rng, 6) - 0.5) * 90 + yy).astype(int).clip(0, N - 1)
    f = f[wy, wx]
    cover = np.clip((f - 0.47) / 0.12, 0, 1)
    light = np.clip(0.72 + (f - np.roll(f, 5, axis=0)) * 7, 0.5, 1)[..., None]
    r = np.hypot(xx - N / 2, yy - N / 2) / (N / 2)
    alpha = cover * np.clip((1 - r) / 0.12, 0, 1) * 235  # round, so the square decal leaves no edge on the globe
    rgb = np.array([178, 188, 232]) * (1 - light) + np.array([255, 253, 250]) * light
    return np.dstack([rgb, alpha])


def ring():
    yy, xx = np.mgrid[0:N, 0:N] + 0.5
    r = np.hypot(xx - N / 2, yy - N / 2) / (N / 2)
    out = (r - RING_RADIUS) / (1 - RING_RADIUS)
    alpha = np.where(out < 0, np.clip(1 + out / 0.4, 0, 1), np.exp(-out * 7) * np.clip((1 - out) / 0.3, 0, 1))
    hot = np.exp(-np.abs(out) * 22)[..., None]
    rgb = np.array([70, 135, 255]) * (1 - hot) + np.array([225, 242, 255]) * hot
    return np.dstack([rgb, alpha * 255])


def aurora(rng, w=256, h=256):
    """One curtain fold, white (the Beam tints it): fine upright rays that fade out to all sides, slowly to the top."""
    x = np.linspace(-1, 1, w)
    rays = np.convolve(rng.random(w), np.hanning(9) / np.hanning(9).sum(), "same")
    rays = (rays - rays.min()) / (rays.max() - rays.min())
    alpha = np.cos(x * np.pi / 2) ** 2 * (0.45 + 0.55 * rays) * 255
    up = np.linspace(1, 0, h)[:, None]  # 0 at the foot
    fade = np.clip(up / 0.15, 0, 1) * (1 - up) ** 1.3
    return np.dstack([np.full((h, w, 3), 255.0), alpha * fade])


def cumulus(rng, w=1024, h=512):
    """One painted cumulus, w x h: balls on balls on balls, lit from the upper left, then brushed over."""
    peaks = [(rng.uniform(0.3, 0.7), rng.uniform(0.8, 0.95))] + [(rng.uniform(0.15, 0.85), rng.uniform(0.4, 0.7)) for _ in range(2)]
    base = h * 0.86
    balls = []
    for x in np.linspace(0.1, 0.9, 26):
        top = max(p * np.exp(-(((x - c) / 0.17) ** 2)) for c, p in peaks) * min(1, (0.5 - abs(x - 0.5)) / 0.2)
        r = h * (0.075 + 0.12 * top) * rng.uniform(0.8, 1.15)
        height = max(top * h * 0.78 - r, r * 0.4)
        for up in np.arange(0, height + 1, r * 0.75):
            balls.append((x * w + rng.normal(0, r * 0.25), base - up - r * 0.3, rng.uniform(-0.5, 0.5) * r, r))
    level = balls
    for count, share in ((8, 0.45), (4, 0.42)):  # smaller heads on the upper, near side of each ball
        nxt = []
        for x, y, z, r in level:
            for _ in range(count):
                a, b = rng.uniform(-np.pi, 0.15 * np.pi), rng.uniform(0, 1.2)
                q = r * share * rng.uniform(0.6, 1.2)
                nxt.append((x + np.cos(a) * np.cos(b) * r, y + np.sin(a) * np.cos(b) * r, z + np.sin(b) * r, q))
        balls = balls + nxt
        level = nxt
    depth = np.full((h, w), -1e9)
    normal = np.zeros((h, w, 3))
    for x, y, z, r in balls:
        x0, x1, y0, y1 = int(max(x - r, 0)), int(min(x + r + 1, w)), int(max(y - r, 0)), int(min(y + r + 1, h))
        if x0 >= x1 or y0 >= y1:
            continue
        yy, xx = np.mgrid[y0:y1, x0:x1]
        dx, dy = (xx - x) / r, (yy - y) / r
        up2 = 1 - dx**2 - dy**2
        dz = np.sqrt(np.clip(up2, 0, 1))
        win = (up2 > 0) & (z + dz * r > depth[y0:y1, x0:x1])
        depth[y0:y1, x0:x1][win] = (z + dz * r)[win]
        normal[y0:y1, x0:x1][win] = np.dstack([dx, dy, dz])[win]
    solid = depth > -1e8
    yy = np.mgrid[0:h, 0:w][0]
    lit = normal @ np.array([-0.38, -0.8, 0.46])
    tall = np.clip((base - yy) / (h * 0.6), 0, 1)  # the lower body lies in the shade of the upper one
    light = np.clip(0.34 + 0.42 * lit + 0.42 * tall, 0, 1)

    def soft(a, px):
        return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(px))) / 255

    mass = np.maximum(soft(solid.astype(float), 9), 1e-3)
    light = 0.4 * soft(light * solid, 9) / mass + 0.6 * light  # big shapes first, small heads over them
    stops = [0, 0.3, 0.52, 0.72, 1]
    paint = np.array([(132, 150, 208), (164, 180, 226), (206, 212, 238), (250, 244, 236), (255, 254, 250)])
    rgb = np.dstack([np.interp(light, stops, paint[:, i]) for i in range(3)])
    fill = np.array([206, 212, 238])
    rgb = np.where(solid[..., None], rgb, fill)
    img = Image.fromarray(rgb.astype("uint8")).filter(ImageFilter.ModeFilter(9)).filter(ImageFilter.GaussianBlur(1))
    foot = np.clip((base + h * 0.05 - yy) / (h * 0.14), 0, 1)  # the flat base melts into the haze
    alpha = soft(solid.astype(float), 1.2) * foot * 255
    return np.dstack([np.asarray(img).astype(float), alpha])


out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(20261222)
for name, img in {"star_face": stars(rng), "planet_clouds": clouds(rng), "horizon_ring": ring()}.items():
    Image.fromarray(np.clip(img, 0, 255).astype("uint8")).save(out / f"{name}.png")
for i in range(1, 4):
    img = cumulus(np.random.default_rng(40 + i))
    Image.fromarray(np.clip(img, 0, 255).astype("uint8")).save(out / f"cumulus_{i}.png")
Image.fromarray(np.clip(aurora(np.random.default_rng(7)), 0, 255).astype("uint8")).save(out / "aurora.png")

# Draws the sky's own textures (see src/shared/CloudAtmosphereConfig.luau, TEXTURES). Fixed seeds.
# Usage: python3 make_sky_textures.py <out folder>
#   -> star_face.png, planet_clouds.png, horizon_ring.png, aurora.png
import sys
from pathlib import Path

import numpy as np
from PIL import Image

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


out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(20261222)
for name, img in {"star_face": stars(rng), "planet_clouds": clouds(rng), "horizon_ring": ring()}.items():
    Image.fromarray(np.clip(img, 0, 255).astype("uint8")).save(out / f"{name}.png")
Image.fromarray(np.clip(aurora(np.random.default_rng(7)), 0, 255).astype("uint8")).save(out / "aurora.png")

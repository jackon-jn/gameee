"""Draws the weather sprites (white on transparent) used by src/shared/WeatherConfig.luau.

    python3 art/weather/make_sprites.py [out_dir]

Rain and snow put many drops in one sprite, so few particles fill the air. The seed is fixed: same files every run.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 256
rng = np.random.default_rng(7)
yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)


def save(alpha: np.ndarray, path: Path) -> None:
    rgba = np.full((SIZE, SIZE, 4), 255, np.uint8)
    rgba[..., 3] = np.clip(alpha * 255, 0, 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(path)


def rain() -> np.ndarray:
    alpha = np.zeros((SIZE, SIZE), np.float32)
    for i in range(11):
        x = 14 + i * 22.5 + rng.uniform(-7, 7)
        length = rng.uniform(50, 105)
        y = rng.uniform(length / 2 + 6, SIZE - length / 2 - 6)
        along = np.clip(1 - np.abs(yy - y) / (length / 2), 0, 1) ** 0.7
        across = np.exp(-(((xx - x) / rng.uniform(0.9, 1.5)) ** 2))
        alpha = np.maximum(alpha, along * across * rng.uniform(0.45, 1))
    return alpha


def snow() -> np.ndarray:
    alpha = np.zeros((SIZE, SIZE), np.float32)
    for _ in range(16):
        x, y = rng.uniform(16, SIZE - 16, 2)
        radius = rng.uniform(2.2, 5.5)
        d = np.hypot(xx - x, yy - y) / radius
        alpha = np.maximum(alpha, np.clip(1.4 - d, 0, 1) * rng.uniform(0.55, 1))
    return alpha


def splash() -> np.ndarray:
    d = np.hypot(xx - SIZE / 2, yy - SIZE / 2) / (SIZE / 2)
    ring = np.exp(-(((d - 0.74) / 0.07) ** 2)) + 0.45 * np.exp(-(((d - 0.4) / 0.05) ** 2))
    return ring * 0.9


def mist() -> np.ndarray:
    noise = np.zeros((SIZE, SIZE), np.float32)
    for cells, gain in ((4, 1.0), (8, 0.5), (16, 0.25)):
        grid = Image.fromarray(rng.random((cells, cells)).astype(np.float32))
        noise += gain * np.asarray(grid.resize((SIZE, SIZE), Image.BICUBIC))
    noise = (noise - noise.min()) / (noise.max() - noise.min())
    d = np.hypot(xx - SIZE / 2, yy - SIZE / 2) / (SIZE / 2)
    edge = np.clip(1 - d, 0, 1)
    return edge * edge * (3 - 2 * edge) * (0.35 + 0.65 * noise)


def fogbank() -> np.ndarray:
    """A fog band for beams, which run a texture's height along their length: tiles top to bottom, soft at both sides."""
    fx = np.fft.fftfreq(SIZE)[None, :] * SIZE
    fy = np.fft.fftfreq(SIZE)[:, None] * SIZE
    power = 1 / np.maximum(1, np.hypot(fx, fy * 0.6)) ** 1.9
    noise = np.fft.ifft2(np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * power).real
    noise = (noise - noise.min()) / (noise.max() - noise.min())
    height = np.linspace(-1, 1, SIZE)[:, None]
    return ((np.cos(height * np.pi / 2) ** 1.5) * (0.25 + 0.75 * noise)).T


out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent
for sprite in (rain, snow, splash, mist, fogbank):
    save(sprite(), out / f"weather_{sprite.__name__}.png")

"""The picture on the trail of Magma Heart: lava thrown by the edge. White hot along the edge, orange behind it with dark
crust in it, torn into strands on the inner side. Repeats along its length. Every number comes from noise made here.
<Blender's python> -I art/magmaheart/trail.py <out.png>"""
import struct
import sys
import zlib

import numpy as np

W, H = 1024, 256
rng = np.random.default_rng(5)


def noise(across, along):
    """Smooth noise that repeats, `across` and `along` = size of its spots in pixels."""
    fy, fx = np.meshgrid(np.fft.fftfreq(H), np.fft.fftfreq(W), indexing="ij")
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((H, W))) * np.exp(-((fy * across) ** 2 + (fx * along) ** 2) * 8)).real
    n -= n.min()
    return n / n.max()


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


v = np.linspace(0, 1, H)[:, None] + (noise(60, 160) - 0.5) * 0.07  # 0 = the edge of the axe, 1 = near the hand
strands = noise(17, 230) * 0.7 + noise(5, 150) * 0.3
crust = noise(9, 110)
hot = np.exp(-((v - 0.09) / 0.055) ** 2)
glow = np.clip(1.15 - v * 1.25 + (strands - 0.5) * 0.9, 0, 1)
dark = step(0.6, 0.7, crust) * step(0.14, 0.3, v) * 0.85
colour = np.array([0.62, 0.07, 0.02]) * (1 - glow[..., None]) + np.array([1.0, 0.46, 0.08]) * glow[..., None]
colour = colour * (1 - dark[..., None]) + np.array([0.13, 0.05, 0.05]) * dark[..., None]
colour = colour * (1 - hot[..., None]) + np.array([1.0, 0.93, 0.62]) * hot[..., None]
alpha = step(0.0, 0.035, v) * step(0.0, 0.1, strands + 0.22 - v * 0.85)
alpha *= np.linspace(1, 0, H)[:, None] ** 0.15
rgba = (np.clip(np.dstack([colour, alpha]), 0, 1) * 255).astype(np.uint8)
rgba[-2:, :, 3] = 0

raw = b"".join(b"\0" + row.tobytes() for row in rgba)


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


with open(sys.argv[1], "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))

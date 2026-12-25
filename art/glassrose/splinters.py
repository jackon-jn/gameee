# Sixteen splinters of glass on one sheet, for particles: white facets, coloured by the emitter.
# Usage: python3 art/glassrose/splinters.py <out.png>
import sys
import numpy as np
from PIL import Image, ImageDraw

CELL, UP = 128, 4
rng = np.random.default_rng(7)
sheet = Image.new("RGBA", (CELL * 4, CELL * 4), (255, 255, 255, 0))
for i in range(16):
    size = CELL * UP
    cell = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    draw = ImageDraw.Draw(cell)
    long = rng.uniform(0.40, 0.46) if i % 4 else rng.uniform(0.3, 0.36)
    wide = long * (rng.uniform(0.16, 0.3) if i % 4 else rng.uniform(0.5, 0.7))
    # an uneven kite: a long point, a short point and two unequal shoulders
    pts = np.array([[rng.uniform(-0.1, 0.1) * wide, -long],
                    [wide, rng.uniform(-0.05, 0.25) * long],
                    [rng.uniform(-0.4, 0.4) * wide, long * rng.uniform(0.6, 0.95)],
                    [-wide * rng.uniform(0.5, 1), rng.uniform(-0.3, 0.1) * long]])
    ridge = np.array([rng.uniform(-0.3, 0.3) * wide, rng.uniform(-0.25, 0.2) * long])
    at = lambda p: tuple((p + 0.5) * size)
    shades = rng.permutation([255, 214, 150, 104])
    for k in range(4):
        s = int(shades[k])
        draw.polygon([at(pts[k]), at(pts[(k + 1) % 4]), at(ridge)], fill=(s, s, s, 235))
    draw.line([at(p) for p in [*pts, pts[0]]], fill=(255, 255, 255, 255), width=6)
    cell = cell.resize((CELL, CELL), Image.LANCZOS)
    sheet.paste(cell, (i % 4 * CELL, i // 4 * CELL))
# the colour runs on under the clear parts, so that small mip levels get no dark rim
data = np.array(sheet)
data[data[..., 3] == 0, :3] = 200
Image.fromarray(data).save(sys.argv[1])

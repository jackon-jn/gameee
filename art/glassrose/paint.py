"""Paints the one sheet all glass of the Glass Rose takes its colour from: four kinds of glass, each from its root (bottom)
to its rim (top) and from a facet in shadow (left) to a facet in light (right). Needs numpy, scipy and pillow.
Usage: python3 paint.py. Writes art/renders/glassrose/{glass,glow}.png"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../renders/glassrose"); os.makedirs(OUT, exist_ok=True)
N = 512
rng = np.random.default_rng(23)
u, v = np.meshgrid(np.linspace(0, 1, N), np.linspace(1, 0, N))
# place on the sheet (column, row), colours from root to rim, light a facet gives by itself from root to rim
KINDS = {
    "rose": ((0, 0), [(0, (58, 3, 24)), (.3, (150, 22, 66)), (.62, (238, 84, 124)), (.88, (255, 140, 168)), (1, (255, 214, 222))], (.0, .5)),
    "wine": ((1, 0), [(0, (20, 1, 10)), (.45, (70, 5, 31)), (.8, (118, 14, 54)), (.93, (190, 48, 90)), (1, (255, 150, 176))], (0, .3)),
    "clear": ((0, 1), [(0, (120, 16, 56)), (.3, (190, 62, 106)), (.65, (226, 132, 166)), (1, (246, 206, 218))], (.02, .3)),
    "stem": ((1, 1), [(0, (3, 20, 15)), (.5, (12, 62, 46)), (.85, (30, 104, 78)), (1, (120, 214, 170))], (0, .16)),
}


def streaks():
    """Light that breaks inside the glass: slanted bands of uneven width with a sharp and a soft side."""
    s = np.zeros((N, N))
    for _ in range(26):
        k, at, wide, power = rng.uniform(-.9, .9), rng.uniform(-.6, 1.6), rng.uniform(.012, .09), rng.uniform(-.8, 1)
        d = (u + k*(v - .5) - at)/wide
        s += power*np.where((d > 0) & (d < 1), 1 - d, 0)
    return gaussian_filter(s, .8)


colour, glow = np.zeros((2*N, 2*N, 3)), np.zeros((2*N, 2*N, 3))
for (col, row), stops, (low, high) in KINDS.values():
    at, cs = [s[0] for s in stops], np.array([s[1] for s in stops])/255
    base = np.stack([np.interp(v, at, cs[:, i]) for i in range(3)], -1)
    if (col, row) == (0, 1):  # clear glass: rose where it is deep, icy with a breath of green where it takes the light
        ice = np.stack([np.interp(v, (0, .3, .7, 1), c) for c in ((.86, .9, .88, 1), (.5, .84, .95, 1), (.62, .87, .93, 1))], -1)
        base = base + (ice - base)*np.clip((u - .3)/.55, 0, 1)[..., None]
    light = .42 + .72*u**.9
    img = base*light[..., None]
    img += (np.clip(u - .72, 0, 1)*1.1)[..., None]*(1 - img)*.8  # the facet that faces the light
    s = streaks()[..., None]
    img = img + np.where(s > 0, (1 - img)*s*.5, img*s*.45)
    speck = gaussian_filter(rng.random((N, N)), 5); speck = (speck - speck.min())/(speck.max() - speck.min())
    img *= (.94 + .12*speck)[..., None]
    y, x = row*N, col*N
    colour[y:y + N, x:x + N] = np.clip(img, 0, 1)
    glow[y:y + N, x:x + N] = np.clip((low + (high - low)*v**1.6)*(.35 + .9*u), 0, 1)[..., None]
for name, a in (("glass", colour), ("glow", glow)):
    Image.fromarray((a*255).astype("uint8")).save(f"{OUT}/{name}.png")

"""Drumming Heart: a heart forged of coal, gold hoops like a drum's, fire in its veins and at its open vessels."""
import math

import numpy as np

from hound import FIRE, GOLD, GOLD_DARK, HOT, lock

FACES = 2600
MIRROR = False
VIEW = (0.1, 4.2)  # height of the middle, height of the picture


def onto(k, c, p):
    """lays points on the skin"""
    p = np.array(p, float)
    for _ in range(40):
        p -= k.gradient(c, p) * np.clip(k.field(c, p), -0.2, 0.2)[:, None] * 0.8
    return p


def seam(k, c, path, wide, color=FIRE):
    p = onto(k, c, path)
    n = len(p)
    return k.tube(p, [wide * math.sin(math.pi * (0.04 + 0.92 * i / (n - 1))) ** 0.6 for i in range(n)], (0.2, 0.3, 1), 1, 5, color)


def make(k):
    c = k.Creature()
    c.bone("Base", None, (0, 0.55, 0))
    c.bone("Left", "Base", (-0.3, 0.1, 0))
    c.bone("Right", "Base", (0.35, 0.1, 0))
    c.bone("Apex", "Base", (-0.12, -0.6, 0))
    c.bone("AtriumL", "Base", (-0.5, 0.85, 0))
    c.bone("AtriumR", "Base", (0.6, 0.8, 0))
    c.cone("Base", (-0.2, 0.55, 0), (0.25, 0.55, 0), 0.55, 0.55, 0.25)
    c.cone("Left", (-0.32, 0.2, 0.05), (-0.2, -0.55, 0), 0.68, 0.42, 0.18)
    c.cone("Right", (0.38, 0.2, -0.08), (0.05, -0.5, -0.05), 0.62, 0.38, 0.14)
    c.cone("Apex", (-0.12, -0.6, 0), (-0.22, -1.08, -0.05), 0.4, 0.17, 0.25)
    c.cone("AtriumL", (-0.55, 0.85, 0.05), (-0.75, 0.95, -0.15), 0.36, 0.24, 0.1)
    c.cone("AtriumR", (0.6, 0.8, 0), (0.75, 1.0, -0.1), 0.4, 0.28, 0.1)
    # great vessels: an arch over the top and two that lean outward
    arch = [(0.05, 0.9, 0), (0.12, 1.4, 0), (-0.1, 1.68, 0.05), (-0.42, 1.68, 0.12), (-0.6, 1.42, 0.16)]
    for a, b in zip(arch, arch[1:]):
        c.cone("Base", a, b, 0.22, 0.2, 0.08)
    c.cone("Base", (-0.15, 0.95, -0.25), (-0.42, 1.42, -0.42), 0.2, 0.17, 0.12)
    c.cone("Base", (0.45, 0.95, 0.1), (0.58, 1.62, 0.12), 0.18, 0.16, 0.1)

    add = lambda made, kind, bone: c.extra.append((made, kind, bone))
    for root, way in (((-0.45, 1.45, -0.45), (-0.5, 0.8, -0.3)), ((0.58, 1.65, 0.12), (0.25, 1, 0)), ((-0.1, 1.8, 0.05), (0, 1, 0.1))):
        for i in range(3):
            q = i * 2.1
            lean = np.array([math.cos(q) * 0.3, 0, math.sin(q) * 0.3])
            add(lock(k, np.array(root) - np.array(way) * 0.1, np.array(way) + lean, 0.8 - 0.14 * i, 0.17, (0.12, 0.1, 0.1), flat=0.6), "glow", "Base")
    # veins: they branch from the groove between the two halves, on both faces
    for z in (-1, 1):
        groove = [(0.3 - 0.45 * t + 0.05 * math.sin(t * 9), 0.75 - 1.75 * t, z) for t in np.linspace(0, 1, 18)]
        add(seam(k, c, groove, 0.07, HOT), "glow", None)
        for t0, x, y in ((0.12, -0.75, -0.25), (0.35, -0.55, -0.55), (0.6, -0.35, -0.4), (0.1, 0.55, -0.35), (0.35, 0.6, -0.45)):
            x0, y0 = 0.3 - 0.45 * t0, 0.75 - 1.75 * t0
            twig = [(x0 + x * t, y0 + y * t * t + 0.05 * math.sin(t * 8), z * (1 - 0.35 * t)) for t in np.linspace(0, 1, 12)]
            add(seam(k, c, twig, 0.045), "glow", None)
    # a gold hoop round the crown, like the rim of a drum
    q = np.linspace(0, 2 * math.pi, 41)
    ring = onto(k, c, np.stack([np.cos(q) * 1.1, 0.5 + 0.08 * np.cos(q * 2), np.sin(q) * 0.9], 1))
    ring[:, 1] = 0.5
    ring[-1] = ring[0]
    add(k.tube(ring, [0.085] * 41, (0, 1, 0), 1.5, 8, lambda t: k.mix(GOLD, GOLD_DARK, 0.5 + 0.5 * math.sin(t * 75))), "body", "Base")
    return c


def coat(k, c, v, n):
    out = np.array([k.mix((46, 14, 20), (120, 34, 36), 0.3 + 0.6 * q) for q in n[:, 1]])
    hot = np.clip((-0.45 - v[:, 1]) / 0.8, 0, 1) ** 1.3
    return out + (np.array([220, 78, 24]) - out) * hot[:, None] * 0.8

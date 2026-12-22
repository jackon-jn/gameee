"""Cautery: a healer's right hand of cooled coal, white-hot at the fingertips, a sun branded in the palm. Palm faces -Z."""
import math

import numpy as np

from heart import seam
from hound import FIRE, GOLD, GOLD_DARK, HOT, lock

FACES = 4200
MIRROR = False
VIEW = (1.6, 5.2)
# name, x of the knuckle, height of the knuckle, length, thickness
FINGERS = (("Index", -0.6, 1.85, 1.6, 0.215), ("Middle", -0.19, 1.98, 1.78, 0.225), ("Ring", 0.21, 1.9, 1.62, 0.21), ("Little", 0.58, 1.66, 1.25, 0.175))


def make(k):
    c = k.Creature()
    c.bone("Wrist", None, (0, 0, 0))
    c.bone("Palm", "Wrist", (0, 0.35, 0))
    c.bone("Thumb1", "Palm", (-0.5, 0.65, -0.12))
    c.bone("Thumb2", "Thumb1", (-0.98, 1.2, -0.3))
    c.bone("Thumb3", "Thumb2", (-1.22, 1.68, -0.36))
    joints = {}
    for name, x, y, long, _ in FINGERS:
        way = np.array([x * 0.16, 1, -0.05])
        at = [np.array([x, y, 0]) + way * long * t for t in (0, 0.45, 0.74, 1)]
        joints[name] = at
        for i in range(3):
            c.bone(f"{name}{i + 1}", "Palm" if i == 0 else f"{name}{i}", at[i])

    c.cone("Wrist", (0, -0.75, 0), (0, 0.15, 0), 0.4, 0.36, 0.2, 1.15)
    for name, x, y, _, r in FINGERS:
        c.cone("Palm", (x * 0.62, 0.45, 0.02), (x, y - 0.08, 0.02), 0.31, r + 0.06, 0.2)
    c.cone("Palm", (0.42, 0.5, -0.1), (0.5, 1.2, -0.08), 0.28, 0.26, 0.2)  # heel under the little finger
    c.cone("Thumb1", (-0.42, 0.6, -0.14), (-0.95, 1.18, -0.29), 0.36, 0.25, 0.22)
    c.cone("Thumb2", (-0.98, 1.2, -0.3), (-1.22, 1.68, -0.36), 0.24, 0.205, 0.06)
    c.cone("Thumb3", (-1.22, 1.68, -0.36), (-1.36, 2.02, -0.38), 0.205, 0.15, 0.06)
    for name, _, _, _, r in FINGERS:
        at = joints[name]
        for i in range(3):
            c.cone(f"{name}{i + 1}", at[i], at[i + 1], r * (1 - 0.1 * i), r * (0.88 - 0.1 * i), 0.05)

    add = lambda made, kind, bone: c.extra.append((made, kind, bone))
    # the brand: a ring with rays that curl, on the palm and on the back
    for z in (-1, 1):
        middle = np.array([0.0, 1.12, z * 0.8])
        turn = lambda q, r: middle + np.array([math.cos(q) * r, math.sin(q) * r, 0])
        add(seam(k, c, [turn(q, 0.27) for q in np.linspace(0.1, 6.35, 26)], 0.055, HOT), "glow", "Palm")
        for i in range(8):
            q = i * math.pi / 4
            add(seam(k, c, [turn(q + 0.45 * t * t, 0.35 + 0.24 * t) for t in np.linspace(0, 1, 8)], 0.045), "glow", None)
        # a line of fire up every finger
        for name, *_ in FINGERS:
            a, b = joints[name][0], joints[name][3]
            add(seam(k, c, [a + (b - a) * t + np.array([0.03 * math.sin(t * 11), 0, z * 0.4]) for t in np.linspace(0.08, 0.9, 16)], 0.04), "glow", None)
    # gold bracelet, and flames where the arm would be
    q = np.linspace(0, 2 * math.pi, 33)
    for y in (-0.18, -0.4):
        ring = np.stack([np.cos(q) * 0.48, q * 0 + y, np.sin(q) * 0.42], 1)
        add(k.tube(ring, [0.09] * 33, (0, 1, 0), 1.0, 8, lambda t: k.mix(GOLD, GOLD_DARK, 0.5 + 0.5 * math.sin(t * 60))), "body", "Wrist")
    for i in range(9):
        a = i * 2 * math.pi / 9
        out = np.array([math.cos(a), 0, math.sin(a)])
        side = (-out[2], 0, out[0])
        add(lock(k, out * 0.33 + np.array([0, -0.42, 0]), out * 0.28 + np.array([0, -1, 0]), 1.25 + 0.35 * (i % 2), 0.24, out * 0.3, side, 1.0 if i % 2 else 0.8), "glow", "Wrist")
    return c


def coat(k, c, v, n):
    out = np.array([k.mix((30, 22, 30), (86, 66, 84), 0.3 + 0.6 * q) for q in n[:, 1]])
    heat = np.clip((v[:, 1] - 2.3) / 1.3, 0, 1) ** 1.2
    heat = np.maximum(heat, np.clip((-0.9 - v[:, 0]) / 0.5, 0, 1) * np.clip((v[:, 1] - 1.1) / 0.8, 0, 1))
    out += (np.array([236, 92, 30]) - out) * heat[:, None]
    return out + (np.array([255, 214, 130]) - out) * (heat[:, None] ** 4) * 0.8

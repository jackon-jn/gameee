"""The outlines of the Sun Spear staff, in studs: x across, z up, hand at 0. Model, pictures and collision use these.
Pieces of the right side only (x > 0); build.py mirrors them. The design follows Azir's staff (docs/CREDITS.md)."""
import math

GLASS = (0, 2.82)     # the waist of the hourglass
CUT = (.455, .7)      # half width and height of the round cut of the blade halves around it
# right side of the glass, from the foot to the top: (distance from the middle, height above the waist)
BULB = [(.2, -.46), (.265, -.36), (.27, -.25), (.2, -.12), (.07, -.035), (.036, 0), (.07, .035), (.2, .12), (.27, .25), (.265, .36), (.2, .46)]


def curve(P, step=.07):
    """A smooth line through the points (Catmull-Rom); two points make a straight one."""
    if len(P) == 2:
        return list(P)
    Q = [tuple(2*a - b for a, b in zip(P[0], P[1])), *P, tuple(2*a - b for a, b in zip(P[-1], P[-2]))]
    out = []
    for a, b, c, d in zip(Q, Q[1:], Q[2:], Q[3:]):
        n = max(2, round(math.dist(b, c)/step))
        for i in range(n):
            t = i/n
            out.append(tuple(.5*(2*q + (r - p)*t + (2*p - 5*q + 4*r - s)*t*t + (3*q - p - 3*r + s)*t**3) for p, q, r, s in zip(a, b, c, d)))
    return out + [P[-1]]


def shape(*parts, step=.07):
    """A closed outline: every part is smooth, corners are where parts meet."""
    return [p for part in parts for p in curve(part, step)[:-1]]


def arc(middle, r, a, b, n=9):
    rx, rz = r if isinstance(r, tuple) else (r, r)
    return [(middle[0] + rx*math.cos(math.radians(a + (b - a)*i/n)), middle[1] + rz*math.sin(math.radians(a + (b - a)*i/n))) for i in range(n + 1)]


def blade(top):
    """One half of the floating blade; `top` is where its point ends."""
    cut = arc(GLASS, CUT, 82, -50, 12)
    return shape([(.035, top), (.045, 4.0), cut[0]], cut, [cut[-1], (.39, 2.13)], [(.39, 2.13), (.66, 2.36)],
                 [(.66, 2.36), (.745, 2.82), (.65, 3.36), (.36, top - .72), (.035, top)])


def blade_band(top):
    """The line between the inner band, which follows the cut, and the outer plates."""
    wide = (CUT[0] + .115, CUT[1] + .13)
    return curve([(.1, top - .42), (.17, top - .85), *arc(GLASS, wide, 62, -50, 6), (.52, 2.0)])


def blade_cuts(top):
    return [[(.05, top - .98), (.7, top - .72)], [(.4, 3.24), (.9, 3.42)], [(.5, 2.58), (.9, 2.5)]]


BLOCK = shape([(0, 2.2), (.16, 2.03)], [(.16, 2.03), (.27, 1.84)], [(.27, 1.84), (.235, 1.5)], [(.235, 1.5), (.13, 1.12)], [(.13, 1.12), (0, 1.02)],
              [(0, 1.02), (-.13, 1.12)], [(-.13, 1.12), (-.235, 1.5)], [(-.235, 1.5), (-.27, 1.84)], [(-.27, 1.84), (-.16, 2.03)], [(-.16, 2.03), (0, 2.2)])
BLOCK_CUTS = [[(-.4, 1.42), (0, 1.27), (.4, 1.42)], [(-.4, 1.98), (-.12, 2.07), (0, 2.13), (.12, 2.07), (.4, 1.98)]]

ARM = shape([(.1, 1.9), (.36, 1.95), (.66, 2.02), (.95, 2.17)], [(.95, 2.17), (1.12, 1.86)], [(1.12, 1.86), (.86, 1.8), (.55, 1.66), (.36, 1.52), (.1, 1.46)])
ARM_LINE = curve([(.1, 1.72), (.4, 1.76), (.7, 1.87), (1.1, 2.06)])
ARM_CUTS = [[(.52, 1.5), (.43, 2.1)]]

HORN = shape([(.86, 2.86), (1.1, 2.62), (1.25, 2.3), (1.29, 1.94), (1.22, 1.56), (1.06, 1.24), (.8, .98)],
             [(.8, .98), (.93, 1.3), (.95, 1.6), (.9, 1.79)], [(.9, 1.79), (.86, 2.0), (.9, 2.16)], [(.9, 2.16), (1.0, 2.4), (.97, 2.62), (.86, 2.86)])
HORN_LINE = curve([(.8, 3.0), (1.03, 2.62), (1.135, 2.3), (1.165, 1.94), (1.11, 1.58), (.97, 1.27), (.74, .9)])
HORN_CUTS = [[(1.14, 2.36), (1.4, 2.5)], [(1.12, 1.55), (1.4, 1.42)]]
HORN_GEM = shape([(1.105, 2.24), (1.125, 1.97)], [(1.125, 1.97), (1.075, 1.68)], [(1.075, 1.68), (.93, 2.0)], [(.93, 2.0), (1.105, 2.24)])

HOOK = shape([(.12, 1.52), (.42, 1.51), (.62, 1.33), (.68, .88)], [(.68, .88), (.55, 1.14), (.4, 1.24), (.14, 1.2)], [(.14, 1.2), (.12, 1.52)])
GEM = [(0, 2.0), (.115, 1.8), (.095, 1.62), (0, 1.42), (-.095, 1.62), (-.115, 1.8)]
FIN = shape([(.1, 1.36), (.3, 1.34), (.43, 1.18), (.47, .82)], [(.47, .82), (.36, 1.04), (.25, 1.12), (.1, 1.08)], [(.1, 1.08), (.1, 1.36)])
SPIKE = shape([(0, -2.98), (.06, -2.6), (.17, -2.33)], [(.17, -2.33), (.1, -2.12)], [(.1, -2.12), (-.1, -2.12)], [(-.1, -2.12), (-.17, -2.33)], [(-.17, -2.33), (-.06, -2.6), (0, -2.98)])
SPIKE_WING = shape([(.06, -2.16), (.2, -2.14), (.31, -1.93)], [(.31, -1.93), (.32, -2.22), (.2, -2.42), (.06, -2.5)], [(.06, -2.5), (.06, -2.16)])

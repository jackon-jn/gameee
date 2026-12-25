"""The outlines of the Sun Spear staff, in studs: x across, z up, hand at 0. Model, pictures and collision use these.
The head is drawn large here; `head` gives where it sits on the finished staff.
Pieces of the right side only (x > 0); build.py mirrors them. The design follows Azir's staff (docs/CREDITS.md)."""
import math

SMALL, NECK, TOP = .85, .9, 1.5  # size of the head, and its foot: height in this drawing, height on the staff
DROP = .55                       # how much further down the pointed foot sits than drawn


def head(x, y, z):
    return x*SMALL, y*SMALL, TOP + (z - NECK)*SMALL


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
    return shape([(.035, top), (.045, 4.0), cut[0]], cut, [cut[-1], (.4, 2.14)], [(.4, 2.14), (.57, 2.33)],
                 [(.57, 2.33), (.65, 2.82), (.565, 3.36), (.315, top - .76), (.035, top)])


def blade_band(top):
    """The line between the inner band, which follows the cut, and the outer plates."""
    wide = (CUT[0] + .07, CUT[1] + .085)
    return curve([(.085, top - .5), (.13, top - .9), *arc(GLASS, wide, 62, -50, 6), (.47, 2.0)])


def blade_cuts(top):
    return [[(.4, 3.22), (.9, 3.4)]]


BLOCK = shape([(0, 2.2), (.13, 2.02)], [(.13, 2.02), (.215, 1.82)], [(.215, 1.82), (.185, 1.48)], [(.185, 1.48), (.11, 1.12)], [(.11, 1.12), (0, 1.02)],
              [(0, 1.02), (-.11, 1.12)], [(-.11, 1.12), (-.185, 1.48)], [(-.185, 1.48), (-.215, 1.82)], [(-.215, 1.82), (-.13, 2.02)], [(-.13, 2.02), (0, 2.2)])

ARM = shape([(.1, 1.86), (.36, 1.87), (.7, 1.93), (1.1, 2.06)], [(1.1, 2.06), (1.12, 1.85)], [(1.12, 1.85), (.8, 1.735), (.5, 1.65), (.1, 1.61)])
HORN = shape([(.9, 2.88), (1.12, 2.6), (1.25, 2.28), (1.285, 1.94), (1.23, 1.58), (1.08, 1.25), (.8, .94)],
             [(.8, .94), (.98, 1.28), (1.075, 1.6), (1.095, 1.94), (1.08, 2.28), (1.02, 2.58), (.9, 2.88)])
HORN_GEM = [(1.155, 2.16), (1.2, 1.95), (1.15, 1.73), (1.06, 1.94)]

HOOK = shape([(.1, 1.5), (.36, 1.47), (.54, 1.3), (.61, .84)], [(.61, .84), (.49, 1.13), (.34, 1.29), (.1, 1.32)], [(.1, 1.32), (.1, 1.5)])
GEM = [(0, 1.98), (.09, 1.79), (.075, 1.63), (0, 1.44), (-.075, 1.63), (-.09, 1.79)]
FIN = shape([(.1, 1.36), (.3, 1.34), (.43, 1.18), (.47, .82)], [(.47, .82), (.36, 1.04), (.25, 1.12), (.1, 1.08)], [(.1, 1.08), (.1, 1.36)])
SPIKE = shape([(0, -2.98), (.06, -2.6), (.17, -2.33)], [(.17, -2.33), (.1, -2.12)], [(.1, -2.12), (-.1, -2.12)], [(-.1, -2.12), (-.17, -2.33)], [(-.17, -2.33), (-.06, -2.6), (0, -2.98)])
SPIKE_WING = shape([(.06, -2.16), (.2, -2.14), (.31, -1.93)], [(.31, -1.93), (.32, -2.22), (.2, -2.42), (.06, -2.5)], [(.06, -2.5), (.06, -2.16)])

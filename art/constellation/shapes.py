"""The outlines of the Constellation spear, in studs: x across, z up, hand at 0. Model, pictures and collision use these.
The head is the sign of Taurus: a ring with two horns on it, and the blade between the horns. Horn, ear and hook are drawn for the right side."""
import math

FOOT, NECK, TIP = -3.3, 2.42, 5.55
RING, WIDE, OPEN = (0, 3.0), .43, .275  # middle of the ring, its outer and inner radius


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


def both(half):
    """Closes a right-hand line that runs from foot to tip with its mirror image."""
    return [*half, *[(-x, z) for x, z in half[::-1] if x > 1e-6]]


# blade: a narrow waist between the horns, a full leaf above them, a long point
BLADE = both([*curve([(.13, 3.3), (.17, 3.5), (.235, 3.68)])[:-1], *curve([(.235, 3.68), (.34, 3.86), (.375, 4.08), (.33, 4.42), (.225, 4.85), (.1, 5.25), (0, TIP)])])
SKY = both([(.0, 3.52), *curve([(.085, 3.7), (.15, 3.95), (.158, 4.15), (.12, 4.45), (.06, 4.78), (0, 5.05)])])  # the window of night in the blade
STARS = [(.015, 3.72, .05), (-.07, 3.97, .062), (.07, 4.16, .078), (-.035, 4.42, .055), (.01, 4.72, .045)]  # x, z, size; linked in this order

# horn: (x, y, z, half thickness), out of the ring, forward and up
HORN = [(.25, 0, 3.2, .16), (.56, 0, 3.2, .18), (.88, 0, 3.34, .165), (1.09, 0, 3.66, .13), (1.13, 0, 4.05, .09), (1.02, 0, 4.42, .048), (.85, 0, 4.7, .004)]
EAR = shape([(.3, 2.86), (.52, 2.92), (.86, 2.8)], [(.86, 2.8), (.74, 2.66), (.54, 2.6), (.3, 2.7)], [(.3, 2.7), (.3, 2.86)])
FACE = both([(.0, 2.2), *curve([(.07, 2.26), (.13, 2.4), (.13, 2.55), (.24, 2.76)]), (.2, 2.86), (0, 2.8)])  # the long face below the ring
SPIKE = both([(0, FOOT - .32), *curve([(.05, FOOT + .02), (.135, FOOT + .3), (.15, FOOT + .42)]), (.09, FOOT + .6)])
HOOK = shape([(.07, FOOT + .62), (.26, FOOT + .66), (.4, FOOT + .92)], [(.4, FOOT + .92), (.42, FOOT + .6), (.3, FOOT + .38), (.07, FOOT + .34)], [(.07, FOOT + .34), (.07, FOOT + .62)])

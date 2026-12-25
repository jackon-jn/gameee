"""The outlines of the Moth Queen daggers, their wings and the panel their slashes are made of, in studs: x across (the
cutting edge is +x), z up along the blade, hand at 0. paint.py draws the pictures from them and build.py the meshes.
Wings are the right one, root at 0, x away from the body. The dagger follows a Katarina skin picture (docs/CREDITS.md)."""
import math


def curve(P, step=.05):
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


def shape(*parts, step=.05):
    """A closed outline: every part is smooth, corners are where parts meet."""
    return [p for part in parts for p in curve(part, step)[:-1]]


# ---- the dagger
BACK = [(-.13, .6), (-.27, 1.05), (-.32, 1.6), (-.27, 2.15), (-.11, 2.7), (.2, 3.25), (.72, 3.78)]   # the thick side
EDGE = [(.72, 3.78), (.52, 3.3), (.37, 2.8), (.265, 2.25), (.21, 1.65), (.19, 1.1), (.17, .6)]
BLADE = shape(BACK, EDGE, [(.17, .6), (-.13, .6)])
# the stone sits in the front two thirds and is the cutting edge itself; it runs out to a point inside the dark tip
SEAM = [(-.05, .84), (-.115, 1.3), (-.13, 1.75), (-.07, 2.25), (.07, 2.72), (.27, 3.1), (.5, 3.36)]
STONE = shape(SEAM, [(.5, 3.36), (.44, 3.05), (.385, 2.75), (.29, 2.25), (.235, 1.65), (.215, 1.1), (.2, 1.0)], [(.2, 1.0), (.08, .8), (-.05, .84)])
THORNS = [  # small hooks on the back
    shape([(-.25, 1.0), (-.36, 1.2), (-.43, 1.46)], [(-.43, 1.46), (-.36, 1.36), (-.28, 1.34)], [(-.28, 1.34), (-.25, 1.0)]),
    shape([(-.29, 1.42), (-.36, 1.64), (-.39, 1.88)], [(-.39, 1.88), (-.33, 1.78), (-.27, 1.76)], [(-.27, 1.76), (-.29, 1.42)]),
]
TAIL = shape([(.1, -.62), (.2, -.9), (.2, -1.2), (.08, -1.5), (-.2, -1.78)], [(-.2, -1.78), (-.1, -1.45), (-.09, -1.15), (-.13, -.9), (-.1, -.62)], [(-.1, -.62), (.1, -.62)])  # the second blade below the hand
TAIL_STONE = shape([(.09, -.8), (.15, -.98), (.145, -1.2), (.03, -1.48), (-.13, -1.68)], [(-.13, -1.68), (-.055, -1.42), (-.04, -1.15), (-.075, -.95), (.09, -.8)])
# the guard: a folded moth wing on the back side, a short thorn on the edge side
GUARD = shape([(.12, .5), (-.12, .47), (-.4, .5), (-.75, .68), (-1.05, 1.06), (-1.2, 1.62)], [(-1.2, 1.62), (-1.02, 1.36), (-.84, 1.2)],
              [(-.84, 1.2), (-.74, 1.08), (-.58, 1.0)], [(-.58, 1.0), (-.48, .9), (-.31, .84)], [(-.31, .84), (-.1, .76), (.12, .72)], [(.12, .72), (.12, .5)])
GUARD_CELLS = [
    shape([(-1.03, 1.2), (-.85, .86), (-.64, .69)], [(-.64, .69), (-.72, .9), (-.82, 1.08)], [(-.82, 1.08), (-.93, 1.14), (-1.03, 1.2)]),
    shape([(-.6, .67), (-.41, .585)], [(-.41, .585), (-.47, .76), (-.57, .91)], [(-.57, .91), (-.66, .93), (-.72, .98)], [(-.72, .98), (-.655, .83), (-.6, .67)]),
    shape([(-.37, .575), (-.2, .56)], [(-.2, .56), (-.23, .68), (-.31, .77)], [(-.31, .77), (-.4, .78), (-.47, .83)], [(-.47, .83), (-.41, .7), (-.37, .575)]),
]
PRONG = shape([(.08, .5), (.3, .5), (.5, .62), (.62, .86)], [(.62, .86), (.46, .76), (.3, .73), (.08, .75)], [(.08, .75), (.08, .5)])

# ---- the wings: rim, and the veins as lines from the root to the rim
FORE_ENDS = [(3.62, 2.92), (3.5, 2.38), (3.22, 1.86), (2.86, 1.38), (2.42, .95), (1.9, .55), (1.3, .2)]  # where veins reach the outer rim
FORE_FRONT = [(0, .06), (.42, .58), (1.1, 1.3), (1.95, 2.05), (2.8, 2.62), (3.3, 2.88), (3.62, 2.92)]


def scallops(ends, deep):
    """The rim between vein ends sinks inward (deep > 0) by a share of the gap."""
    parts = []
    for a, b in zip(ends, ends[1:]):
        w = math.dist(a, b); n = ((b[1] - a[1])/w, -(b[0] - a[0])/w)
        parts.append([a, ((a[0] + b[0])/2 + n[0]*w*deep, (a[1] + b[1])/2 + n[1]*w*deep), b])
    return parts


FORE = shape(FORE_FRONT, *scallops(FORE_ENDS, .13), [(1.3, .2), (.7, -.08), (0, -.16)], [(0, -.16), (0, .06)])
FORE_CELL = [(.55, .32), (1.25, .92), (1.92, 1.42), (2.1, 1.22), (1.75, .82), (1.15, .42), (.55, .32)]  # the closed middle cell
FORE_VEINS = [
    [(0, 0), (.6, .55), (1.4, 1.27), (2.4, 2.02), (3.62, 2.92)],
    [(1.92, 1.42), (2.6, 1.88), (3.5, 2.38)],
    [(2.04, 1.33), (2.6, 1.57), (3.22, 1.86)],
    [(2.1, 1.22), (2.5, 1.28), (2.86, 1.38)],
    [(1.9, .97), (2.2, .95), (2.42, .95)],
    [(1.45, .6), (1.7, .56), (1.9, .55)],
    [(0, 0), (.6, .13), (1.3, .2)],
    [(0, 0), (.55, .32)],
]
FORE_EYE = ((2.12, 1.62), .2)
HIND_ENDS = [(2.08, -.3), (2.38, -.78), (2.36, -1.3), (2.05, -1.72), (1.72, -2.02)]
HIND = shape([(0, .05), (.7, .12), (1.5, -.02), (2.08, -.3)], *scallops(HIND_ENDS, .12),
             [(1.72, -2.02), (1.6, -2.5), (1.74, -3.0), (2.15, -3.42), (2.22, -3.78)], [(2.22, -3.78), (1.85, -3.72), (1.46, -3.25), (1.3, -2.7), (1.26, -2.1)],
             [(1.26, -2.1), (.98, -1.85), (.88, -1.62)], [(.88, -1.62), (.62, -1.4), (.5, -1.12)], [(.5, -1.12), (.2, -.7), (0, -.2)], [(0, -.2), (0, .05)])
HIND_VEINS = [
    [(0, 0), (1.0, -.1), (2.08, -.3)], [(0, 0), (1.1, -.38), (2.38, -.78)], [(.5, -.24), (1.3, -.72), (2.36, -1.3)], [(.5, -.34), (1.2, -1.0), (2.05, -1.72)],
    [(0, -.05), (.75, -.85), (1.4, -1.9), (1.46, -2.6), (1.68, -3.2), (2.18, -3.74)], [(0, -.1), (.45, -.8), (.88, -1.62)],
]
HIND_EYE = ((1.42, -1.02), .24)

# ---- where each drawing sits in the wing picture (2048 square): pixels a stud, left, top (of x = 0, z = its top)
SHEET = 2048
PLACE = {"fore": (330, 14, 14, 2.96), "hind": (330, 1236, 14, .16)}  # scale, left px, top px, z at the top
LONG = 2.0  # studs along the middle of a cut of radius 1


def depth(q):
    """How wide a cut of radius 1 is at q, 0 at its start and 1 at its head: widest at two thirds, a point at both ends."""
    q = min(max(q, 0), 1)
    return .006 + .47*math.sin(math.pi*q**1.55)**1.1 if 0 < q < 1 else .006


SWATCH = {"fur": (760, 1040, 1000, 1300), "dark": (1010, 1330, 1180, 1590), "gold": (1010, 1600, 1180, 1860), "eye": (760, 1320, 1000, 1560)}


def uv(sheet, x, z):
    k, left, top, high = PLACE[sheet]
    return (left + x*k)/SHEET, 1 - (top + (high - z)*k)/SHEET


STONE_BOX = (-1.1, .7, -1.9, 3.6)  # x0 x1 z0 z1 of the picture on the stones

"""The outlines of Raijin, in studs: x across (the cutting edge is on the +x side), z up, hand at 0. Model, pictures and collision use these."""
import math
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

FOOT, NECK, TIP = -3.45, 1.72, 5.85
RING, WIDE, OPEN = (0, 2.76), .47, .335  # middle of the ring, its outer and inner radius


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


def swoosh(P, step=.035):
    """A stroke through (x, z, half width): the clouds, flames and commas are made of these."""
    L = curve(P, step); left, right = [], []
    for i, (x, z, r) in enumerate(L):
        a, b = L[max(i - 1, 0)], L[min(i + 1, len(L) - 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]; d = math.hypot(dx, dz) or 1; r = max(r, .001)
        left.append((x - dz/d*r, z + dx/d*r)); right.append((x + dz/d*r, z - dx/d*r))
    body = Polygon(left + right[::-1]).buffer(0)
    return unary_union([body, *(Point(x, z).buffer(r, 8) for x, z, r in (L[0], L[-1]) if r > .012)])


def spiral(x, z, r0, r1, a0, a1, w0, w1, n=9):
    """Points of a swoosh that turns round (x, z) from angle a0 to a1 (degrees), radius r0 to r1, half width w0 to w1."""
    q = [i/(n - 1) for i in range(n)]
    return [(x + (r0 + (r1 - r0)*t)*math.cos(math.radians(a0 + (a1 - a0)*t)), z + (r0 + (r1 - r0)*t)*math.sin(math.radians(a0 + (a1 - a0)*t)), w0 + (w1 - w0)*t) for t in q]


def commas(x, z, r, turn=90):
    """The sign of thunder: three commas that chase each other in a circle of radius r."""
    out = []
    for k in range(3):
        a = turn + 120*k
        head = Point(x + .5*r*math.cos(math.radians(a)), z + .5*r*math.sin(math.radians(a))).buffer(.29*r, 12)
        tail = swoosh([(x + d*r*math.cos(math.radians(a + g)), z + d*r*math.sin(math.radians(a + g)), w*r) for g, d, w in ((8, .56, .235), (32, .7, .17), (56, .81, .115), (80, .88, .065), (104, .92, .004))])
        out.append(unary_union([head, tail]).buffer(0))
    return out


# blade: one long curve, the point leans back over the spine
SPINE = [(-.1, 3.12), (-.045, 3.6), (-.06, 4.2), (-.17, 4.8), (-.42, 5.38), (-.8, TIP)]
EDGE = [(-.8, TIP), (-.3, 5.52), (.1, 5.0), (.33, 4.4), (.4, 3.8), (.34, 3.36), (.27, 3.12)]
BLADE = shape(SPINE, EDGE, [(.27, 3.12), (-.1, 3.12)])
# temper line: storm clouds roll along the bright edge
_e = curve(EDGE[::-1], .05)
_at = lambda q: _e[int(q*(len(_e) - 1))]
_roll = [(.03, .1, .1), (.1, .2, .12), (.165, .13, .1), (.25, .24, .13), (.33, .15, .1), (.42, .23, .13), (.5, .14, .1), (.59, .21, .12), (.67, .12, .09), (.76, .15, .09), (.85, .09, .07)]
CLOUDS = unary_union([LineString(_e).buffer(.085), *(Point(_at(q)[0] - deep + r, _at(q)[1] - .3*r).buffer(r, 12) for q, deep, r in _roll),
    *(Point(_at(q)[0] - deep*.45, _at(q)[1]).buffer(r*1.15, 12) for q, deep, r in _roll)]).buffer(.05).buffer(-.09).buffer(.04)
# the hooks behind the ring
HOOK = shape([(-.2, 3.08), (-.5, 3.36), (-.86, 3.36), (-1.1, 3.06), (-1.18, 2.7)], [(-1.18, 2.7), (-1.0, 2.94), (-.78, 3.06), (-.54, 3.0), (-.3, 2.8)], [(-.3, 2.8), (-.2, 3.08)])
CLAW = shape([(-.3, 2.72), (-.6, 2.68), (-.86, 2.52), (-1.0, 2.24), (-1.0, 1.96)], [(-1.0, 1.96), (-.86, 2.16), (-.66, 2.28), (-.46, 2.3), (-.2, 2.42)], [(-.2, 2.42), (-.3, 2.72)])
# gold: the tongue in front, the clouds that hold the blade
HORN = swoosh([(.02, 2.04, .1), (.3, 2.16, .13), (.55, 2.42, .115), (.67, 2.78, .075), (.66, 3.14, .003)])
BARB = swoosh([(.42, 2.24, .07), (.66, 2.3, .06), (.84, 2.5, .003)])
_out = Point(*RING).buffer(WIDE - .03, 24)  # the clouds end at the ring, they never lie on it
SCROLL = unary_union([
    swoosh([(.3, 3.0, .11), (.4, 3.2, .095), (.35, 3.42, .08), (.27, 3.66, .07), (.34, 3.92, .05), (.47, 4.16, .003)]),
    swoosh([(-.3, 3.0, .12), (-.27, 3.24, .1), (-.15, 3.44, .085), (-.12, 3.7, .06), (-.24, 4.04, .003)]),
    swoosh([(.0, 3.16, .1), (.1, 3.3, .085), (.09, 3.48, .055), (.15, 3.68, .003)]),
    swoosh([(.4, 3.02, .07), (.56, 3.1, .065), (.66, 3.26, .045), (.62, 3.46, .003)]),
]).difference(_out).buffer(-.012).buffer(.012)
EDDY = unary_union([swoosh([(.02, 1.98, .08), (-.2, 2.08, .085), (-.34, 2.28, .06), (-.33, 2.5, .04), (-.47, 2.7, .003)]), swoosh(spiral(-.02, 2.2, .13, .05, 250, 20, .045, .025))]).difference(_out)
WING = swoosh([(.06, -2.72, .09), (.22, -2.62, .085), (.31, -2.42, .055), (.27, -2.2, .003)])  # at the foot, one a side
LICK = swoosh([(.02, 2.02, .06), (.12, 1.88, .05), (.13, 1.66, .042), (.07, 1.45, .03), (.13, 1.22, .003)])

# drum, its middle at 0: radius of the skin and half the depth of the body
SKIN, DEEP = .8, .34
def _flame(a, long, w, lean, bend):
    """A tongue of thunder fire that grows out of the rim at angle a: a belly, a bend, a tip that turns back."""
    out = [(q, a - lean*q**1.35 + bend*math.sin(5.6*q)*q**.6, w*k) for q, k in ((0, 1.0), (.12, 1.12), (.28, 1.2), (.45, 1.0), (.62, .68), (.78, .38), (.91, .15), (1, .012))]
    return swoosh([((1 + long*q)*math.cos(math.radians(g)), (1 + long*q)*math.sin(math.radians(g)), k) for q, g, k in out])


CROWN = unary_union([  # fire over the drum, the lower side is free
    swoosh(spiral(0, 0, 1.0, .99, -4, 184, .06, .06, 17)), _flame(90, 1.2, .155, 4, 8),
    *(_flame(90 - s*a, long, w, s*lean, -s*bend) for s in (1, -1) for a, long, w, lean, bend in ((25, .55, .09, 4, 8), (51, .75, .125, 6, 9), (78, .5, .1, 6, 9))),
]).buffer(.05).buffer(-.05)

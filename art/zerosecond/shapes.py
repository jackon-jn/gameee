"""The outlines of Zero Second in studs: x across (the cutting edge is +x), z up along the blade, hand at 0.
The sword is a stroboscope picture of itself: one blade that was cut twice and whose parts stand a moment apart, and three
older moments of it, dark and shorter, that hang behind its back. The hilt follows a Master Yi skin picture (docs/CREDITS.md)."""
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


def turned(P, deg):
    """Turned round the hand toward the back of the blade."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [(x*c - z*s, x*s + z*c) for x, z in P]


# ---- the blade: long, slim, a slow curve
TIP = (-.4, 6.1)
BACK = [(-.16, .72), (-.125, 1.6), (-.105, 2.6), (-.12, 3.6), (-.18, 4.6), (-.285, 5.5), TIP]
EDGE = [(-.135, 5.68), (.03, 5.05), (.115, 4.4), (.18, 3.5), (.215, 2.6), (.22, 1.6), (.2, .72)]
BLADE = shape(BACK, [TIP, EDGE[0]], EDGE, [EDGE[-1], BACK[0]])
RIDGE = [(-.015, .72), (.01, 1.6), (.02, 2.6), (0, 3.6), (-.07, 4.6), (-.19, 5.4), (-.27, 5.75)]  # thickest line; the light runs beside it
# two clean cuts: height on the back, slope; everything above a cut stands STEP further
CUTS, SLOPE, STEP = [2.62, 4.28], .75, (-.055, .06)

# ---- three older moments of the blade: turned round the hand, shorter each time, bent outward like horns.
# Each is its outline and its front, ridge and back line
def moment(top, wide, bend, deg):
    way = lambda z: -bend*(z - 1)**2
    zs = [1.12 + (top - 1.12)*i/6 for i in range(7)]
    line = lambda k: [(way(z) - .03 - k*wide*(1 - ((z - 1.12)/(top - 1.12))**2.2), z - k*.22*(1 - (z - 1.12)/(top - 1.12))) for z in zs]
    front, back = line(0), line(1)
    return turned(shape(front, back[::-1], [back[0], front[0]]), deg), [turned(curve(line(k)), deg) for k in (0, .55, 1)]

MOMENTS = [moment(3.75, .19, .035, 11.5), moment(2.95, .17, .06, 21.5), moment(2.25, .15, .1, 32)]


# ---- the hilt: a star with four hollow sides, its lower point runs into the grip, its front point is the longest
def star(mid, up, front, down, back, hollow=.24):
    x, z = mid
    P = [(x, z + up), (x + front, z), (x, z - down), (x - back, z)]
    H = [(front*hollow, up*hollow), (front*hollow, -down*hollow), (-back*hollow, -down*hollow), (-back*hollow, up*hollow)]
    return shape(*([a, (x + h[0], z + h[1]), b] for a, h, b in zip(P, H, P[1:] + P[:1])))

GUARD_MID = (0, .66)
GUARD = star(GUARD_MID, .82, .98, .42, .74, .27)
NEBULA = star(GUARD_MID, .52, .62, .26, .46, .29)
POMMEL = star((0, -1.62), .3, .3, .62, .22, .24)
GRIP = [(.1, -1.42), (.1, -1.2), (.118, -.8), (.125, -.35), (.112, .1), (.112, .36)]

# ---- worn on the shoulder: three slivers of the same steel, each a moment behind the other (z up, x outward): front and back line
def sliver(x, z, k):
    at = lambda P: [(x + a*k, z + b*k) for a, b in curve(P)]
    return at([(0, 0), (.46, .24), (.78, .68), (.92, 1.4)]), at([(0, 0), (.16, .38), (.5, .84), (.92, 1.4)])

SHOULDER = [sliver(0, 0, 1), sliver(.42, -.16, .78), sliver(.78, -.26, .58)]

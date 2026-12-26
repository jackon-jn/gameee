"""The outlines of the Inkdragon katana, in studs: x across (+x is the cutting edge), z up, hand at 0.
Model, pictures and collision use these. The design follows Riot's Yasuo splash picture (docs/CREDITS.md)."""
import math

GUARD, FOOT, SPLIT, TIP = .78, .92, 2.95, 5.72  # height of the guard, foot of the blade, where the brush end opens, the point
WIDE = .6


def lean(z):
    """How far the middle of the blade sits towards the back at height z."""
    return .02 - .8*max((z - FOOT)/(TIP - FOOT), 0)**1.9


def _band(lo, hi, end, taper, peel=0., swell=0.):
    """One bristle: a strip of the blade from lo to hi (shares of its width) that runs out to a point at `end`."""
    left, right, n = [], [], 60
    for i in range(n + 1):
        z = FOOT + (end - FOOT)*i/n
        w = WIDE*(1 + .1*math.sin(math.pi*min((z - FOOT)/(TIP - FOOT), 1)))
        a, b = lean(z) + lo*w, lean(z) + hi*w
        open_ = max(z - SPLIT, 0)
        a, b = a - peel*open_**2, b - peel*open_**2
        m = min(max((end - z)/taper, 0), 1); m = math.sin(m*math.pi/2)**.8
        tip = b if swell else (a + b)/2
        a, b = tip + (a - tip)*m, tip + (b - tip)*m
        left.append((a, z)); right.append((b, z))
    return left[:-1] + [right[-1]] + right[-2::-1]


EDGE = _band(.09, .5, TIP, 1.5, -.012, 1)           # the cutting part
MIDDLE = _band(-.2, -.045, 5.0, 1.15, .012)           # behind the ink channel
BACK = _band(-.5, -.17, 4.28, 1.1, .055)            # the back, which peels away


def channel():
    """The ink between edge and middle: full below, a thread where the brush end opens."""
    left, right, n = [], [], 60
    for i in range(n + 1):
        z = FOOT + .06 + (4.75 - FOOT)*i/n
        w = WIDE*(1 + .1*math.sin(math.pi*(z - FOOT)/(TIP - FOOT)))
        m = lean(z) + .022*w + .012*max(z - SPLIT, 0)**2*.3
        h = .067*w*(1 if z < SPLIT else max(1 - (z - SPLIT)/(4.81 - SPLIT), 0)**.7)*(1 + .16*math.sin(z*5.1))
        left.append((m - h, z)); right.append((m + h, z))
    return left + right[::-1]


# the guard: two square spirals, the long one on the back of the blade
STEP_BACK = [(-.1, GUARD), (-1.12, GUARD), (-1.12, GUARD - .56), (-.56, GUARD - .56), (-.56, GUARD - .2), (-.92, GUARD - .2), (-.92, GUARD - .37), (-.74, GUARD - .37)]
STEP_EDGE = [(.1, GUARD), (.86, GUARD), (.86, GUARD + .44), (.44, GUARD + .44), (.44, GUARD + .17), (.67, GUARD + .17), (.67, GUARD + .28)]


def hamon():
    """The polished edge: small waves like the rim of drying ink, running out to nothing below the point."""
    right = sorted((z, x) for x, z in EDGE[len(EDGE)//2:])
    P = []
    for i in range(171):
        z = FOOT + (TIP - .12 - FOOT)*i/170
        (z0, x0), (z1, x1) = next((a, b) for a, b in zip(right, right[1:]) if b[0] >= z - 1e-9)
        x = x0 + (x1 - x0)*(z - z0)/max(z1 - z0, 1e-9)
        q = min((TIP - .12 - z)/1.6, 1)
        P.append((x - (.068 + .02*math.sin(z*5.3) + .012*math.sin(z*12.1 + 1))*max(q, 0)**.7, z))
    return P

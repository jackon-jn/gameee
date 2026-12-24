"""The shapes of the soul sword "Psyche" (Greek: soul, and moth), as lines of (x, z) points, counter-clockwise.
One unit is four studs. Used by build.py (the model) and export.py (the souls and the light it forms from).
python3 art/soulsword/outlines.py <out.svg>  draws them, to judge the shape before building."""
import math, sys
import numpy as np


def curve(points, step=.006):
    """A smooth line through the points (centripetal Catmull-Rom)."""
    P = [np.array(p, float) for p in points]
    P = [2*P[0] - P[1], *P, 2*P[-1] - P[-2]]
    out = [tuple(P[1])]
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        t0, t1 = 0, math.dist(a, b)**.5
        t2 = t1 + math.dist(b, c)**.5
        t3 = t2 + math.dist(c, d)**.5
        n = max(2, math.ceil(math.dist(b, c)/step))
        for i in range(1, n + 1):
            t = t1 + (t2 - t1)*i/n
            A, B, C = (a*(t1-t) + b*(t-t0))/(t1-t0), (b*(t2-t) + c*(t-t1))/(t2-t1), (c*(t3-t) + d*(t-t2))/(t3-t2)
            D, E = (A*(t2-t) + B*(t-t0))/(t2-t0), (B*(t3-t) + C*(t-t1))/(t3-t1)
            out.append(tuple((D*(t2-t) + E*(t-t1))/(t2-t1)))
    return out


def shape(*parts):
    """A closed outline from smooth lines; a corner stands where one ends and the next begins."""
    out = []
    for p in parts:
        out += curve(p)[:-1]
    return out


TIP = (.118, 1.1)
# the back sweeps out low, the cutting side swells near the point: one slow S, drawn out to a long point
RIGHT = curve([(.034, -.02), (.038, .05), (.046, .13), (.04, .25), (.028, .38), (.03, .5), (.052, .63), (.084, .76), (.107, .87), (.119, .98), TIP])
LEFT = curve([TIP, (.082, .985), (.042, .88), (.005, .77), (-.026, .66), (-.052, .54), (-.076, .41), (-.089, .29), (-.087, .2), (-.073, .13), (-.052, .075), (-.039, .03), (-.035, -.02)])
BLADE = RIGHT + LEFT[1:]

side = lambda line: (lambda z, a=np.array(sorted(line, key=lambda p: p[1])): np.interp(z, a[:, 1], a[:, 0]))
right, left = side(RIGHT), side(LEFT)

SPANS = [(.11, .24), (.257, .425), (.442, .615), (.632, .8), (.817, .95)]  # the five cells of the wing, guard to point
LEAN = .55  # their ends slope like the veins of a wing


def cell(z0, z1, n=30):
    """A window: a drop with a pointed upper end, leaning with the blade."""
    R, L = [], []
    for i in range(n + 1):
        v = (1 - math.cos(math.pi*i/n))/2
        w = math.sin(math.pi*min(1, v**.7))**.72 if 0 < v < 1 else 0
        z = z0 + (z1 - z0)*v
        mid, half = (right(z) + left(z))/2, max((right(z) - left(z))/2 - .024, .011)
        for out, s in ((R, 1), (L, -1)):
            out.append((mid + s*half*w, z + s*half*w*LEAN))
    return R + L[-2:0:-1]


CELLS = [cell(*s) for s in SPANS]

# a forewing that sweeps up beside the blade, a hindwing whose tail runs down past the hand
GUARD = shape(
    [(0, -.074), (.026, -.06), (.07, -.05), (.122, -.026), (.168, .018), (.197, .08), (.203, .158)],
    [(.203, .158), (.18, .112), (.146, .068), (.106, .036), (.068, .024), (.034, .033), (0, .05), (-.03, .034), (-.062, .03), (-.1, .026), (-.134, .004), (-.156, -.036), (-.163, -.088), (-.157, -.14), (-.162, -.19), (-.19, -.236)],
    [(-.19, -.236), (-.15, -.206), (-.136, -.16), (-.139, -.112), (-.132, -.072), (-.108, -.046), (-.07, -.044), (-.03, -.056), (0, -.074)],
)


def drop(x0, z0, x1, z1, w, n=16):
    """A pierced cell of the wing: round at its first end, pointed at the other."""
    long = math.dist((x0, z0), (x1, z1))
    ux, uz = (x1 - x0)/long, (z1 - z0)/long
    R, L = [], []
    for i in range(n + 1):
        v = (1 - math.cos(math.pi*i/n))/2
        h = w*math.sin(math.pi*v**.6)**.8 if 0 < i < n else 0
        for out, s in ((R, 1), (L, -1)):
            out.append((x0 + ux*long*v + uz*h*s, z0 + uz*long*v - ux*h*s))
    return R + L[-2:0:-1]


VEINS = [drop(.139, .016, .191, .102, .0078)]
# the eyespots of the wings: long drops that point outwards. A bed of silver, a stone in it.
SPOTS = [(.052, -.018, .122, .01, .0145), (-.05, -.006, -.12, -.022, .0125)]
EYES = [drop(*e, n=12) for e in SPOTS]
BEDS = [drop(x0 - (x1 - x0)*.09, z0 - (z1 - z0)*.09, x1 + (x1 - x0)*.12, z1 + (z1 - z0)*.12, w + .006, n=12) for x0, z0, x1, z1, w in SPOTS]
TOP, LENGTH = -.06, .2  # the wrapped grip
PUPA = [(0, 0), (.02, .02), (.07, .0245), (.13, .023), (.17, .0195), (.24, .024), (.36, .029), (.5, .0285), (.64, .0235), (.78, .016), (.9, .009), (.97, .005), (1, 0)]  # share of its length, radius
END = -.385  # the lowest point

if __name__ == "__main__":
    line = lambda P: "M" + " L".join(f"{x*1000:.1f},{-z*1000:.1f}" for x, z in P) + "Z"
    body = f'<path d="{line(BLADE)} {" ".join(line(c) for c in CELLS)}" fill="#33485c" fill-rule="evenodd"/>'
    body += "".join(f'<path d="{line(c)}" fill="#6fe8d2" opacity="{.25 + .15*i}"/>' for i, c in enumerate(CELLS))
    body += f'<rect x="-20" y="{-TOP*1000}" width="40" height="{LENGTH*1000}" fill="#222"/><path d="{line(GUARD)} {" ".join(line(c) for c in VEINS)}" fill-rule="evenodd" fill="#8d979c"/>'
    body += "".join(f'<path d="{line(e)}" fill="#1b8f80"/>' for e in EYES)
    z0 = TOP - LENGTH
    P = [(r, z0 + (END - z0)*v) for v, r in PUPA]
    body += f'<path d="{line(P + [(-x, z) for x, z in reversed(P)])}" fill="#8d979c"/>'
    open(sys.argv[1], "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-750 -1120 1520 1520" width="1520" height="1520"><rect x="-750" y="-1120" width="1520" height="1520" fill="#dfe5e2"/>{body}</svg>')

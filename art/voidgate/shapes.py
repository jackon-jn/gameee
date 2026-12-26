"""The outlines of the Void Gate scythe in studs: x across (the long point of the blade is at +x), z up along the haft, the
upper hand at 0. build.py makes the meshes from them. The head follows Kayn's scythe (docs/CREDITS.md)."""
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


def move(P, at, turn=0., k=1.):
    c, s = math.cos(turn)*k, math.sin(turn)*k
    return [(at[0] + c*x - s*z, at[1] + s*x + c*z) for x, z in P]


EYE = (.1, 4.05)      # the middle of the head
LEAN = -.12           # the head looks a little to the front


def head(P):
    return move(P, EYE, LEAN)


# ---- the blade: one crescent, short point behind, long point in front
OUTER = head([(-1.42, 1.02), (-.85, 1.56), (-.05, 1.86), (.85, 1.76), (1.7, 1.27), (2.4, .43), (2.82, -.62), (2.92, -1.85)])
INNER = head([(2.92, -1.85), (2.5, -.9), (1.98, -.18), (1.36, .38), (.72, .8), (.05, 1.05), (-.66, 1.13), (-1.42, 1.02)])
BLADE = shape(OUTER, INNER)
SLOT = shape(head([(.98, 1.2), (1.45, .95), (1.88, .45), (2.16, -.2)]), head([(2.16, -.2), (2.0, .38), (1.6, .98), (.98, 1.2)]))
# ---- the plate between the eye and the blade, with one step in it
SADDLE = shape(head([(-.62, .3), (-.72, .72), (-.78, 1.2)]), head([(-.78, 1.2), (-.3, 1.32), (.3, 1.26), (.86, .94), (1.28, .6)]),
               head([(1.28, .6), (1.02, .42)]), head([(1.02, .42), (1.0, .18), (.78, .1)]), head([(.78, .1), (.6, -.3)]), head([(.6, -.3), (-.62, .3)]))
# ---- the eye
def almond(w, h, p=1.45, tip=.12):
    """An upright eye: corners at the top and the bottom."""
    out = []
    for i in range(72):
        a = 2*math.pi*i/72; c, s = math.cos(a), math.sin(a)
        out.append((w*math.copysign(abs(c)**p, c)*(1 + .1*s), h*s + tip*w*s*abs(s)**6))
    return out
FRAME = head(almond(.74, 1.1))
RIM = head(almond(.55, .87))
HOLE = head(almond(.47, .78))
BROW = shape(head([(-.3, -1.02), (-.62, -.62), (-.82, -.1), (-.84, .45)]), head([(-.84, .45), (-.98, -.12), (-.86, -.76), (-.3, -1.02)]))
# ---- two pieces of an outer frame that float behind the eye
SHARD_A = shape(head([(-1.18, 1.0), (-1.13, .5), (-1.1, .1), (-1.0, -.42)]), head([(-1.0, -.42), (-1.26, .02), (-1.33, .5), (-1.18, 1.0)]))
SHARD_B = shape(head([(-1.02, -.62), (-.84, -.98), (-.42, -1.4)]), head([(-.42, -1.4), (-.92, -1.24), (-1.02, -.62)]))
# ---- neck and butt
NECK = shape([(-.13, 2.1), (-.2, 2.45), (-.19, 2.8), (-.2, 3.08)], [(-.2, 3.08), (.28, 3.08)], [(.28, 3.08), (.26, 2.85), (.27, 2.5), (.13, 2.1)])
HOOK = shape([(.12, -2.3), (.22, -2.62), (.02, -2.95), (-.38, -3.12), (-.86, -2.98)], [(-.86, -2.98), (-.44, -2.88), (-.18, -2.66), (-.12, -2.3)], [(-.12, -2.3), (.12, -2.3)])


def depth(q):
    """How wide a cut of radius 1 is at q, 0 at its start and 1 at its end: widest just past the middle, a point at both ends."""
    return .006 + (.42*math.sin(math.pi*q**1.25)**1.1 if 0 < q < 1 else 0)

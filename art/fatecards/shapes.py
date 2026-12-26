"""Outlines of the Fate Cards in studs. A card is 1 wide and 1.7 high, its middle at 0; the book is measured from its spine.
paint.py draws the pictures from them, build.py the meshes."""
import math

HALF, TALL = .5, .85


def arc(cx, cy, r, a, b, n):
    return [(cx + r*math.cos(math.radians(a + (b - a)*i/n)), cy + r*math.sin(math.radians(a + (b - a)*i/n))) for i in range(n + 1)]


def card(shrink=0., n=8):
    """Counterclockwise from the right side: hollow corners, and a small point in the middle of each side."""
    x, y, r, s = .47 - shrink, .815 - shrink, .15 + shrink*.4, shrink
    right = [(x, -.13), (x + .012, -.06), (.5 - s, 0), (x + .012, .06), (x, .13)]
    corner = [(x, y - r - .02), (x - .022, y - r)] + arc(x, y, r, 263, 187, n)[1:-1] + [(x - r, y - .022), (x - r - .02, y)]
    top = [(.13, y), (.06, y + .014), (0, .85 - s), (-.06, y + .014), (-.13, y)]
    half = right + corner + top + [(-a, b) for a, b in corner[::-1]]
    return half + [(-a, -b) for a, b in half]


def almond(w, h, n=24):
    """The opening of the eye: w and h from its middle to its corners."""
    up = [(w*math.cos(math.pi*i/n), h*math.sin(math.pi*i/n)**1.35) for i in range(n + 1)]
    return up + [(x, -y) for x, y in up[-2:0:-1]]


# rays of the emblem: angle, inner radius factor, length, half width, bend. The one on top is the longest, as in a crown.
RAYS = [(90, .47, .034, 0)] + [(90 + s*a, l, w, s*b) for s in (-1, 1) for a, l, w, b in (
    (22, .3, .026, .05), (43, .38, .032, .06), (63, .25, .024, .05), (113, .25, .024, -.05), (134, .33, .03, -.06), (157, .24, .024, -.05))] + [(270, .4, .032, 0)]
EYE_W, EYE_H = .3, .165


def ray(a, long, wide, bend, n=8):
    """A flame-like spike round the eye as a closed line; it starts under the rim."""
    a = math.radians(a); d, s = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    r0 = 1/math.hypot(d[0]/EYE_W, d[1]/(EYE_H*1.02))*.97
    at = lambda q, o: (d[0]*(r0 + long*q) + s[0]*(o + bend*math.sin(q*math.pi*1.2)*q), d[1]*(r0 + long*q) + s[1]*(o + bend*math.sin(q*math.pi*1.2)*q))
    w = lambda q: wide*(1 + .5*math.sin(q*math.pi)*(1 - q))*(1 - q**1.6)
    return [at(i/n, -w(i/n)) for i in range(n)] + [at(1, 0)] + [at(i/n, w(i/n)) for i in range(n - 1, -1, -1)]


# ---- the book, one half: x from the spine outward
COVER_W, COVER_H, COVER_T = 1.3, 1.86, .07
PAGE_W, PAGE_H = 1.16, 1.68

# ---- where the drawings sit: atlas 0 is the hand set (2048), atlas 1 the great card. x, y of the top left, pixels a stud
SHEET = 2048
CARD_AT = {name: (0, 482*(i % 3) + 241, 818*(i//3) + 409, 470) for i, name in enumerate(("back", "Sun", "Moon", "Star", "Tower", "Wheel"))}
CARD_AT["Great"] = (1, 512, 868, 1000)
CARD_AT["GreatBack"] = (1, 1536, 868, 1000)
COVER_AT = (0, 1450, 4, 420)      # pixels a stud, top left of the cover
PAGE_AT = (0, 1450, 800, 480)
SWATCH = {"gold": (0, 20, 1660, 220, 1860), "leather": (0, 250, 1660, 640, 2030), "edge": (0, 670, 1660, 1060, 2030), "crimson": (0, 1090, 1660, 1200, 2030),
          "eye": (0, 1210, 1660, 1430, 1880), "goldB": (1, 20, 1760, 260, 2030), "eyeB": (1, 300, 1760, 560, 2020), "indigoB": (1, 600, 1760, 860, 2030)}


def card_uv(name, x, y, mirror=False):
    a, cx, cy, k = CARD_AT[name]
    return (cx + (-x if mirror else x)*k)/SHEET, 1 - (cy - y*k)/SHEET


def swatch(name, u, v):
    _, x0, y0, x1, y1 = SWATCH[name]
    return (x0 + (x1 - x0)*u)/SHEET, 1 - (y0 + (y1 - y0)*v)/SHEET

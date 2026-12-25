"""Paints the two atlases of the Fate Cards: colour, normal, metalness, roughness and light. Gold is drawn as a height, so its
relief and shading come from the same lines. Usage: python3 -B paint.py <out folder>. Needs numpy and opencv."""
import math, os, sys
import cv2, numpy as np
import shapes as S

OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
SS, N = 2, S.SHEET
rng = np.random.default_rng(5)
INDIGO, DEEP, GOLD, CRIMSON, PAPER = (np.array(c, np.float32)/255 for c in ((44, 36, 108), (20, 16, 50), (255, 192, 84), (190, 30, 44), (255, 226, 160)))


def clouds(n, first=4, octaves=6):
    out = np.zeros((n, n), np.float32)
    for o in range(octaves):
        k = first*2**o
        if k < n: out += cv2.resize(rng.random((k, k), np.float32), (n, n), interpolation=cv2.INTER_CUBIC)*.5**o
    return (out - out.min())/(out.max() - out.min())


class Sheet:
    def __init__(self):
        n = N*SS; z = lambda: np.zeros((n, n), np.float32)
        self.gold, self.red, self.lit, self.high = z(), z(), z(), z()  # masks 0..1, and extra height
        self.base = np.ones((n, n, 3), np.float32)*DEEP; self.rough = np.full((n, n), .42, np.float32)
        self.at = (0, 0, 1)

    def to(self, x, y, k): self.at = (x*SS, y*SS, k*SS)
    def px(self, pts):
        x, y, k = self.at; return np.round(np.array([(x + a*k, y - b*k) for a, b in pts])*16).astype(np.int32)
    def _put(self, how, *layers):
        m = np.zeros(self.gold.shape, np.uint8); how(m); m = m.astype(np.float32)/255
        for name, v in layers:
            a = getattr(self, name)
            if v < 0: a *= 1 - m*(-v)
            else: np.maximum(a, m*v, out=a)
    def fill(self, pts, *layers): self._put(lambda m: cv2.fillPoly(m, [self.px(pts)], 255, cv2.LINE_AA, 4), *layers)
    def line(self, pts, w, *layers, closed=False):
        t = max(1, round(w*self.at[2])); self._put(lambda m: cv2.polylines(m, [self.px(pts)], closed, 255, t, cv2.LINE_AA, 4), *layers)
    def ring(self, c, r, w, *layers): self.line(S.arc(*c, r, 0, 360, 96), w, *layers, closed=True)
    def dot(self, c, r, *layers): self.fill(S.arc(*c, r, 0, 360, 48), *layers)
    def star(self, c, r, points, inner, *layers, turn=90):
        self.fill([(c[0] + math.cos(math.radians(turn + 180*i/points))*(r if i % 2 == 0 else inner), c[1] + math.sin(math.radians(turn + 180*i/points))*(r if i % 2 == 0 else inner))
                   for i in range(points*2)], *layers)


G, L = ("gold", 1), ("lit", 1)
CUT = (("gold", -1), ("lit", -1), ("red", -1))
wave = lambda x0, x1, y, h, n, k: [(x0 + (x1 - x0)*i/60, y + h*math.sin(i/60*math.pi*2*n + k)) for i in range(61)]


def field(p, name):
    """The enamel ground of a card: deep at the rim, lighter in the middle, with clouds."""
    x, y, k = p.at; w, h = int(.505*k), int(.855*k); x, y = int(x), int(y)
    yy, xx = np.mgrid[-h:h, -w:w]; q = np.clip(np.hypot(xx/w, yy/h), 0, 1)[..., None]
    c = CL[y - h:y + h, x - w:x + w][..., None]
    ground = {"Tower": np.array((74, 26, 62), np.float32)/255, "Sun": np.array((70, 44, 110), np.float32)/255}.get(name, INDIGO)
    p.base[y - h:y + h, x - w:x + w] = DEEP*(.55 + .5*c) + (ground*1.25 - DEEP)*(1 - q**1.4)*(.45 + .75*c)
    p.rough[y - h:y + h, x - w:x + w] = .3 + .12*c[..., 0]


def frame(p, back):
    p.line(S.card(.0), .094, G, closed=True); p.line(S.card(.075), .008, G, ("lit", .5), closed=True)
    if not back: p.line(S.card(.1), .004, G, closed=True)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.star((sx*.352, sy*.70), .045, 4, .014, G, L); p.dot((sx*.41, sy*.6), .007, G); p.dot((sx*.265, sy*.755), .007, G)


def numeral(p, text, y=-.665, h=.062):
    """Roman numerals as strokes on a banner."""
    p.fill([(-.2, y - .055), (.2, y - .055), (.235, y), (.2, y + .055), (-.2, y + .055), (-.235, y)], *CUT, ("high", 0))
    p.line([(-.2, y - .055), (.2, y - .055), (.235, y), (.2, y + .055), (-.2, y + .055), (-.235, y)], .009, G, closed=True)
    wide = {"X": .05, "V": .05, "I": .024}; x = -sum(wide[c] + .008 for c in text)/2
    for c in text:
        w = wide[c]; a, b, lo, hi = x + .006, x + w - .002, y - h/2, y + h/2
        for s in {"X": [[(a, lo), (b, hi)], [(a, hi), (b, lo)]], "V": [[(a, hi), ((a + b)/2, lo)], [((a + b)/2, lo), (b, hi)]], "I": [[((a + b)/2, lo), ((a + b)/2, hi)]]}[c]:
            p.line(s, .01, G, L)
        x += w + .008


def sparkle(p, spots):
    for x, y, r in spots: p.star((x, y), r, 4, r*.22, G, L)


def sun(p):
    c = (0, .16)
    for i in range(24):
        a = math.radians(90 + 15*i); d, s = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a)); long = .30 if i % 2 == 0 else .235
        n = 10; w = lambda q: .026*(1 - q)**.8; o = lambda q: (0 if i % 2 == 0 else .02*math.sin(q*7))
        side = lambda q, k: (c[0] + d[0]*(.165 + long*q) + s[0]*(o(q) + k*w(q)), c[1] + d[1]*(.165 + long*q) + s[1]*(o(q) + k*w(q)))
        p.fill([side(j/n, 1) for j in range(n + 1)] + [side(j/n, -1) for j in range(n, -1, -1)], G, ("lit", .75))
    p.dot(c, .15, G, L); p.ring(c, .15, .012, *CUT); p.ring(c, .125, .004, ("gold", -1))
    for s in (-1, 1):
        p.line([(c[0] + s*(.055 + .032*math.cos(t)), c[1] + .02 - .018*math.sin(t)) for t in np.linspace(0, math.pi, 12)], .009, ("gold", -1), ("lit", -1))
        p.line([(c[0] + s*.09, c[1] + .055), (c[0] + s*.05, c[1] + .066), (c[0] + s*.022, c[1] + .05), (c[0] + s*.014, c[1] - .03)], .006, ("gold", -1), ("lit", -1))
    p.line([(-.04, c[1] - .066), (-.015, c[1] - .073), (0, c[1] - .069), (.015, c[1] - .073), (.04, c[1] - .066)], .009, ("gold", -1), ("red", 1))
    for i, y in enumerate((-.38, -.44, -.5)): p.line(wave(-.36, .36, y, .014, 5, i*1.6), .007 - i*.001, G)
    for x in (-.24, 0, .24):  # wheat
        p.line([(x, -.56), (x*1.05, -.3)], .007, G)
        for j in range(5):
            for s in (-1, 1): p.fill([(x*1.03, -.42 + j*.03), (x*1.03 + s*.028, -.395 + j*.03), (x*1.04 + s*.004, -.375 + j*.03)], G, ("lit", .5))


def moon(p):
    c = (0, .2)
    out = S.arc(*c, .25, 58, 302, 60); inn = S.arc(c[0] + .115, c[1], .2, 288, 72, 50)
    p.fill(out + inn, G, L); p.line(S.arc(*c, .225, 75, 285, 40), .005, ("gold", -1))
    p.dot((-.12, .245), .014, ("gold", -1), ("lit", -1)); p.line([(-.09, .16), (-.115, .15), (-.12, .13)], .008, ("gold", -1))
    for i in range(14):
        a = math.radians(70 + 220*i/13); p.fill([(c[0] + math.cos(a + d)*r, c[1] + math.sin(a + d)*r) for d, r in ((-.05, .27), (0, .33 + .03*(i % 2)), (.05, .27))], G, ("lit", .6))
    sparkle(p, ((.16, .22, .06), (.27, .37, .035), (.23, .06, .03), (.05, .26, .022)))
    for s in (-1, 1):  # two towers and the road between them
        p.fill([(s*.36, -.5), (s*.36, -.16), (s*.38, -.16), (s*.38, -.1), (s*.345, -.1), (s*.345, -.12), (s*.315, -.12), (s*.315, -.1), (s*.28, -.1), (s*.28, -.12), (s*.25, -.12), (s*.25, -.1), (s*.215, -.1), (s*.215, -.16), (s*.235, -.16), (s*.235, -.5)], G)
        p.fill([(s*.282, -.3), (s*.282, -.23), (s*.297, -.21), (s*.313, -.23), (s*.313, -.3)], ("gold", -1), ("red", 1), ("lit", .7))
        for y in (-.36, -.42): p.line([(s*.24, y), (s*.355, y)], .005, ("gold", -1))
        p.line([(s*.03, -.2), (s*.02, -.28), (s*.07, -.36), (s*.05, -.45), (s*.14, -.56)], .008, G)
    for i, (x, y) in enumerate(((0, -.02), (-.1, -.05), (.1, -.05), (-.19, -.02), (.19, -.02))): p.fill([(x, y), (x - .013, y - .035), (x, y - .05), (x + .013, y - .035)], G, L)


def curve(line, n=5):
    """A smooth closed line through the points."""
    out = []; k = len(line)
    for i in range(k):
        a, b, c, d = (np.array(line[(i + j) % k]) for j in (-1, 0, 1, 2))
        out += [tuple(.5*(2*b + (c - a)*t + (2*a - 5*b + 4*c - d)*t*t + (3*b - a - 3*c + d)*t**3)) for t in np.arange(n)/n]
    return out


def star_(p):
    c = (0, .17)
    p.star(c, .36, 4, .06, G, L); p.star(c, .25, 4, .07, G, ("lit", .8), turn=45); p.dot(c, .075, *CUT); p.dot(c, .06, G, L); p.dot(c, .025, ("gold", -1), ("red", 1))
    p.ring(c, .285, .005, G); p.ring(c, .3, .003, G)
    for i in range(7):
        a = math.radians(90 + 360/7*(i + .5)); p.star((c[0] + .335*math.cos(a), c[1] + .335*math.sin(a)*1.05), .045, 8, .017, G, L)
    p.fill(curve([(.045, -.27), (.0, -.245), (-.05, -.26), (-.08, -.225), (-.16, -.22), (-.2, -.28), (-.175, -.35), (-.11, -.375), (-.055, -.345), (-.03, -.3), (.03, -.3)]), G, ("lit", .5))  # the jug, tipped
    p.line(curve([(-.09, -.225), (-.06, -.17), (-.0, -.175), (.0, -.235)])[:-3], .012, G); p.line([(-.155, -.24), (-.1, -.36)], .007, ("gold", -1)); p.line([(-.125, -.232), (-.075, -.35)], .007, ("gold", -1))
    for i in range(4): p.line([(.02, -.27 - i*.008), (.09 + .02*i, -.32), (.1 + .03*i, -.42), (.09 + .05*i, -.5)], .006, G, ("lit", .6))
    for i, y in enumerate((-.47, -.51, -.55)): p.line(wave(-.36, .36, y, .011, 6, i*2.1), .006, G)


def tower(p):
    p.fill([(-.13, -.56), (-.1, .16), (-.14, .16), (-.14, .25), (-.09, .25), (-.09, .21), (-.045, .21), (-.045, .25), (0, .22), (.05, .19), (.1, .12), (.09, 0), (.13, -.56)], G, ("lit", .35))
    for i in range(9):
        y = -.5 + i*.075; w = .125 - i*.003; p.line([(-w, y), (w, y)], .004, ("gold", -1))
        for x in ((-.06, .06) if i % 2 else (0,)): p.line([(x, y), (x, y + .075)], .004, ("gold", -1))
    for x, y in ((-.045, -.02), (.045, -.02), (0, -.24)):
        p.fill([(x - .022, y), (x - .022, y + .06), (x, y + .09), (x + .022, y + .06), (x + .022, y)], ("gold", -1), ("red", 1), L)
    bolt = [(.3, .62), (.12, .4), (.2, .39), (.05, .2), (.13, .21), (-.02, .06), (.24, .27), (.15, .275), (.31, .45), (.215, .455)]
    p.line(bolt, .022, *CUT, closed=True); p.fill(bolt, G, L)
    for s, k in ((-1, 0), (1, 1)):  # flames that leave the broken top
        for j in range(3):
            x0, y0, k_ = s*(.085 + .02*j), .17 - .13*j, 1.15 - .2*j  # a tongue: it leaves flat and curls up to a point
            q = [(0, 0), (.09, .0), (.16, .05), (.185, .13), (.17, .23), (.145, .16), (.115, .12), (.1, .17), (.075, .11), (.04, .08), (0, .07)]
            p.fill(curve([(x0 + s*x*k_, y0 + y*k_) for x, y in q]), ("red", 1), ("lit", .8))
    for x, y, t in ((-.25, .33, 20), (-.32, .1, 50), (.3, -.05, 10), (-.27, -.18, 70), (.27, -.3, 35), (.22, .08, 80)): p.star((x, y), .036, 2, .024, G, turn=t)
    for i in range(6): p.line([(-.38 + .02*i, -.585 + .012*i), (-.2 + .01*i, -.57 + .02*i)], .005, G); p.line([(.38 - .02*i, -.585 + .012*i), (.2 - .01*i, -.57 + .02*i)], .005, G)


def wheel(p):
    c = (0, .1)
    p.dot(c, .3, G, ("lit", .5)); p.dot(c, .275, *CUT); p.ring(c, .225, .01, G, L); p.ring(c, .105, .016, G); p.dot(c, .045, G, L); p.dot(c, .02, ("gold", -1), ("red", 1))
    for i in range(8):
        a = math.radians(45*i + 22.5); d = (math.cos(a), math.sin(a)); s = (-d[1], d[0]); at = lambda r, o: (c[0] + d[0]*r + s[0]*o, c[1] + d[1]*r + s[1]*o)
        p.fill([at(.05, .004), at(.13, .017), at(.225, .006), at(.225, -.006), at(.13, -.017), at(.05, -.004)], G, ("lit", .5))
        p.fill([at(.29, .025), at(.37 if i % 2 else .345, 0), at(.29, -.025)], G)
        b = math.radians(45*i); q = (c[0] + math.cos(b)*.25, c[1] + math.sin(b)*.25); p.star(q, .021, 4, .008, G, L, turn=45*i)
    for sx in (-1, 1):
        sparkle(p, ((sx*.32, .56, .04), (sx*.32, -.36, .04)))
        p.line([(sx*.06, -.33), (sx*.1, -.42), (sx*.05, -.48), (sx*.12, -.55), (sx*.22, -.5), (sx*.27, -.56)], .008, G)
    p.fill([(0, .62), (-.05, .52), (0, .47), (.05, .52)], G, L); p.fill([(0, -.42), (-.035, -.5), (0, -.56), (.035, -.5)], G)


def emblem(p, c=(0, 0), k=1., turn=0.):
    """The eye in the sun, drawn: rays, rim, white, iris and slit."""
    m = lambda pts: [(c[0] + x*k, c[1] + y*k) for x, y in pts]
    for r in S.RAYS: p.fill(m(S.ray(*r)), G, ("lit", .6))
    p.fill(m(S.almond(S.EYE_W*1.12, S.EYE_H*1.16)), G, ("lit", .5)); p.fill(m(S.almond(S.EYE_W*.92, S.EYE_H*.88)), *CUT)
    p.dot(m([(0, 0)])[0], .118*k, ("red", 1), L); p.ring(m([(0, 0)])[0], .118*k, .012*k, G, ("red", -1), L)
    for i in range(18):
        a = math.radians(20*i); p.line(m([(math.cos(a)*.05, math.sin(a)*.05), (math.cos(a)*.1, math.sin(a)*.1)]), .006*k, G, ("red", -1))
    p.fill(m(S.almond(.025, .1)), ("red", -1), ("lit", -1), ("gold", -1))


def lattice(p, clear):
    """Diamonds with small stars, left out inside `clear` round the eye."""
    for i in range(-14, 15):
        for s in (-1, 1): p.line([(-.45, s*(-.45) + i*.13), (.45, s*.45 + i*.13)], .0045, ("gold", .8))
    for i in range(-8, 9):
        for j in range(-13, 14):
            if (i + j) % 2 == 0: p.dot((i*.065, j*.065), .008, G, ("lit", .5))
    # keep it inside the frame
    inside = np.zeros(p.gold.shape, np.uint8); cv2.fillPoly(inside, [p.px(S.card(.08))], 255, cv2.LINE_AA, 4)
    hole = np.zeros(p.gold.shape, np.uint8); cv2.fillPoly(hole, [p.px(clear)], 255, cv2.LINE_AA, 4)
    keep = (inside/np.float32(255))*(1 - hole/np.float32(255))  # drawn first, so everything outside may go
    for m in (p.gold, p.lit): m *= keep


def back(p, great=False):
    oval = [(x*1.2, y*1.35) for x, y in S.arc(0, 0, .34, 0, 360, 60)]
    field(p, "back"); lattice(p, oval); p.line(oval, .012, G, ("lit", .5), closed=True); p.line([(x*.95, y*.96) for x, y in oval], .004, G, closed=True)
    emblem(p, k=.86); frame(p, True)
    for s in (-1, 1):  # moons above and below
        p.dot((0, s*.62), .055, G, L); p.dot((.02, s*.625), .045, *CUT); sparkle(p, ((-.13, s*.6, .035), (.13, s*.6, .035)))


def great(p):
    """The ground of the great card: rings and long rays behind the modelled eye, stars, and the five signs at its foot."""
    field(p, "Sun")
    for i in range(48):
        a = math.radians(7.5*i); d = (math.cos(a), math.sin(a)); r1 = (.40, .33, .37, .33)[i % 4]*1.12
        e = .012 if i % 4 == 0 else .006; s = (-d[1]*e, d[0]*e); y0 = .1
        p.fill([(d[0]*.2 + s[0], y0 + d[1]*.2 + s[1]), (d[0]*r1, y0 + d[1]*r1*1.25), (d[0]*.2 - s[0], y0 + d[1]*.2 - s[1])], ("gold", .9), ("lit", .45))
    c = (0, .1)
    for r, w in ((.2, .006), (.215, .003)): p.ring(c, r, w, G, ("lit", .5))
    for i in range(12):
        a = math.radians(30*i + 15); q = (c[0] + .3*math.cos(a)*1.12, c[1] + .3*math.sin(a)*1.5)
        if abs(q[0]) < .36: p.star(q, .022, 4, .006, G, L)
    p.line([(-.36, -.42), (-.15, -.44), (0, -.47), (.15, -.44), (.36, -.42)], .008, G)
    for i, x in enumerate((-.264, -.132, 0, .132, .264)):
        y = -.555 - .02*(2 - abs(i - 2)); p.ring((x, y), .055, .006, G); 
        if i == 0: p.star((x, y), .046, 12, .024, G, L)
        elif i == 1: p.dot((x, y), .036, G, L); p.dot((x + .016, y + .004), .03, *CUT)
        elif i == 2: p.star((x, y), .046, 8, .014, G, L)
        elif i == 3: p.fill([(x - .02, y - .035), (x - .016, y + .02), (x - .026, y + .036), (x + .026, y + .036), (x + .016, y + .02), (x + .02, y - .035)], G, L)
        else:
            p.dot((x, y), .012, G, L); [p.line([(x, y), (x + .04*math.cos(t), y + .04*math.sin(t))], .006, G, L) for t in np.arange(8)*math.pi/4]
    p.star((0, -.72), .05, 4, .012, G, L)
    sparkle(p, ((-.33, .56, .05), (.33, .56, .05), (-.2, .68, .03), (.2, .68, .03), (0, .73, .045), (-.37, .33, .02), (.37, .33, .02)))
    frame(p, False)


def cover(p, box):
    """Leather with stamped gold: a border that follows the book, a sun of thin rays round the middle."""
    x0, y0, k = S.COVER_AT[1:]; w, h = S.COVER_W, S.COVER_H; p.to(x0, y0 + h*k, k); at = lambda pts: pts
    X, Y = int(x0*SS), int(y0*SS); W_, H_ = int(w*k*SS), int(h*k*SS)
    leather(p, X - 6, Y - 6, W_ + 12, H_ + 12)
    r = .13; inner = .1; L_, R_, B_, T_ = inner, w - inner, inner, h - inner
    border = S.arc(R_, T_, r, 270, 180, 8) + S.arc(L_, T_, r, 0, -90, 8) + S.arc(L_, B_, r, 90, 0, 8) + S.arc(R_, B_, r, 180, 90, 8)
    p.line(border, .02, G, closed=True); p.line([(w/2 + (a - w/2)*.93, h/2 + (b - h/2)*.95) for a, b in border], .007, G, closed=True)
    c = (w/2, h/2)
    for i in range(40):
        a = math.radians(9*i); d = (math.cos(a), math.sin(a)); q = .42 + (.16 if i % 4 == 0 else .08 if i % 2 == 0 else .04)
        p.line([(c[0] + d[0]*.33, c[1] + d[1]*.33*1.2), (c[0] + d[0]*q, c[1] + d[1]*q*1.25)], .009 if i % 4 == 0 else .005, G)
    p.line([(c[0] + x, c[1] + y*1.2) for x, y in S.arc(0, 0, .33, 0, 360, 60)], .01, G, closed=True)
    under = np.zeros(p.gold.shape, np.uint8); on = lambda q, m=1.12: [(c[0] + x*m, c[1] + y*m) for x, y in q]
    for q in [on(S.ray(*r)) for r in S.RAYS] + [on(S.almond(S.EYE_W, S.EYE_H))]: cv2.fillPoly(under, [p.px(q)], 255, cv2.LINE_AA, 4)
    p.base *= 1 - .75*cv2.GaussianBlur(under.astype(np.float32)/255, (0, 0), 7*SS)[..., None]  # the raised eye darkens the leather round it


def leather(p, x, y, w, h):
    c = CL[y:y + h, x:x + w][..., None]; g = GRAIN[y:y + h, x:x + w]
    p.base[y:y + h, x:x + w] = np.array((34, 26, 78), np.float32)/255*(.55 + .8*c)*(1 - .4*g[..., None]); p.high[y:y + h, x:x + w] = (1 - g)*.18; p.rough[y:y + h, x:x + w] = .55 + .2*g


def page(p):
    """An open page: old gold paper, a drawn sky chart above and lines of writing below."""
    x0, y0, k = S.PAGE_AT[1:]; w, h = S.PAGE_W, S.PAGE_H; p.to(x0, y0 + h*k, k)
    X, Y, W_, H_ = int(x0*SS) - 6, int(y0*SS) - 6, int(w*k*SS) + 12, int(h*k*SS) + 12
    yy, xx = np.mgrid[0:H_, 0:W_]; gutter = np.clip(xx/W_/.22, 0, 1)[..., None]; c = CL[Y:Y + H_, X:X + W_][..., None]
    p.base[Y:Y + H_, X:X + W_] = PAPER*(.72 + .28*gutter)*(.84 + .22*c); p.rough[Y:Y + H_, X:X + W_] = .7
    p.lit[Y:Y + H_, X:X + W_] = (.22 + .25*(1 - gutter[..., 0]))
    ink = lambda pts, t, **q: p.line(pts, t, ("red", .0), ("ink", 1), **q)
    p.ink = np.zeros_like(p.gold); c = (w/2, h*.66)
    for r, t in ((.4, .012), (.375, .004), (.28, .006), (.14, .006)): ink(S.arc(*c, r, 0, 360, 90), t, closed=True)
    ink([(c[0] + x*1.0, c[1] + y*.45) for x, y in S.arc(0, 0, .375, 0, 360, 80)], .005, closed=True); ink([(c[0] + x*.45, c[1] + y) for x, y in S.arc(0, 0, .375, 0, 360, 80)], .005, closed=True)
    for i in range(24): a = math.radians(15*i); ink([(c[0] + math.cos(a)*.375, c[1] + math.sin(a)*.375), (c[0] + math.cos(a)*.4, c[1] + math.sin(a)*.4)], .005)
    p.star(c, .13, 8, .05, ("ink", 1)); p.star((c[0] + .24, c[1] + .15), .05, 4, .014, ("red", 1), ("lit", 1)); p.star((c[0] - .2, c[1] - .17), .04, 4, .012, ("red", 1), ("lit", 1))
    r2 = np.random.default_rng(3)
    for i in range(8):
        x = .14; y = h*.36 - i*.062
        while x < w - .16:
            q = r2.uniform(.03, .11); ink([(x, y), (x + q*.4, y + .012), (x + q*.7, y - .008), (x + q, y + .004)], .009); x += q + .03


def finish(p, name):
    k = np.ones((3, 3), np.uint8)
    dist = cv2.distanceTransform((p.gold > .5).astype(np.uint8), cv2.DIST_L2, 3)/SS
    red = cv2.distanceTransform((p.red > .5).astype(np.uint8), cv2.DIST_L2, 3)/SS
    dome = lambda d, r: 1 - (1 - np.clip(d/r, 0, 1))**2
    high = np.maximum(dome(dist, 5.), dome(red, 7.)*.7) + p.high
    soft = cv2.GaussianBlur(high, (0, 0), 1.2*SS)
    shade = np.clip(1 + (high - cv2.GaussianBlur(high, (0, 0), 7*SS))*.55, .55, 1.35)[..., None]
    worn = CL2[..., None]; gold = GOLD*(.70 + .42*worn)*np.array((1, .97 + .0, .9), np.float32)
    col = p.base*(1 - p.gold[..., None]) + gold*p.gold[..., None]; col = col*(1 - p.red[..., None]) + CRIMSON*1.1*p.red[..., None]
    if hasattr(p, "ink"): col = col*(1 - .82*p.ink[..., None]) + np.array((96, 40, 30), np.float32)/255*.82*p.ink[..., None]
    col = np.clip(col*shade, 0, 1)
    gx = cv2.Sobel(soft, cv2.CV_32F, 1, 0, ksize=3)/8*SS; gy = cv2.Sobel(soft, cv2.CV_32F, 0, 1, ksize=3)/8*SS
    nrm = np.dstack([-gx*3.2, gy*3.2, np.ones_like(gx)]); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    metal = p.gold; rough = p.rough*(1 - p.gold) + (.22 + .22*CL2)*p.gold
    lit = np.clip(p.lit, 0, 1)
    down = lambda a: cv2.resize(a, (N, N), interpolation=cv2.INTER_AREA)
    save = lambda s, a: cv2.imwrite(f"{OUT}/{name}_{s}.png", np.clip(down(a)*255 + .5, 0, 255).astype(np.uint8)[..., ::-1] if a.ndim == 3 else np.clip(down(a)*255 + .5, 0, 255).astype(np.uint8))
    save("color", col); save("normal", nrm*.5 + .5); save("metal", metal); save("rough", rough); save("light", lit)


def swatches(p, sheet):
    for name, (a, x0, y0, x1, y1) in S.SWATCH.items():
        if a != sheet: continue
        X, Y, W_, H_ = x0*SS, y0*SS, (x1 - x0)*SS, (y1 - y0)*SS
        if name.startswith("gold"): p.gold[Y:Y + H_, X:X + W_] = 1
        elif name == "leather": leather(p, X, Y, W_, H_)
        elif name == "edge":  # the cut side of the pages: many thin sheets, across v
            rows = np.repeat(rng.random((H_//5 + 1, 1), np.float32), 5, axis=0)[:H_]; p.base[Y:Y + H_, X:X + W_] = PAPER*np.array((1, .86, .62), np.float32)*(.45 + .6*cv2.GaussianBlur(np.repeat(rows, W_, 1), (0, 0), 1.1))[..., None]; p.lit[Y:Y + H_, X:X + W_] = .16
        elif name == "crimson": p.base[Y:Y + H_, X:X + W_] = CRIMSON*(.45 + .5*CL2[Y:Y + H_, X:X + W_, None])*np.repeat(np.repeat(.8 + .3*rng.random((1, W_//6 + 1), np.float32), 6, 1)[:, :W_], H_, 0)[..., None]; p.rough[Y:Y + H_, X:X + W_] = .45
        elif name.startswith("indigo"): p.base[Y:Y + H_, X:X + W_] = INDIGO*.7
        elif name.startswith("eye"):
            c = (.0, .0); p.to((x0 + x1)/2, (y0 + y1)/2, (x1 - x0)); p.base[Y:Y + H_, X:X + W_] = np.array((255, 214, 150), np.float32)/255; p.lit[Y:Y + H_, X:X + W_] = .35
            p.dot(c, .27, ("red", 1), L); p.ring(c, .27, .03, G, ("red", -1), L)
            for i in range(24): a = math.radians(15*i); p.line([(math.cos(a)*.13, math.sin(a)*.13), (math.cos(a)*(.24 if i % 2 else .2), math.sin(a)*(.24 if i % 2 else .2))], .012, G, ("red", -1), L)
            slit = S.almond(.05, .23); p.fill(slit, ("red", -1), ("gold", -1), ("lit", -1)); m = np.zeros(p.gold.shape, np.uint8); cv2.fillPoly(m, [p.px(slit)], 255, cv2.LINE_AA, 4); p.base[m > 128] = DEEP*.4


CL, CL2 = clouds(N*SS, 6), clouds(N*SS, 24, 5)
cells = cv2.resize(clouds(N, 160, 3), (N*SS, N*SS)); GRAIN = np.clip(1 - np.abs(cells - .5)*14, 0, 1)
FACES = {"Sun": (sun, "XIX"), "Moon": (moon, "XVIII"), "Star": (star_, "XVII"), "Tower": (tower, "XVI"), "Wheel": (wheel, "X")}


def small():
    p = Sheet()
    p.to(*S.CARD_AT["back"][1:]); back(p)
    for name, (draw, text) in FACES.items(): p.to(*S.CARD_AT[name][1:]); field(p, name); draw(p); frame(p, False); numeral(p, text)
    cover(p, None); page(p); swatches(p, 0); finish(p, "hand")


def large():
    p = Sheet(); p.to(*S.CARD_AT["GreatBack"][1:]); back(p); p.to(*S.CARD_AT["Great"][1:]); great(p); swatches(p, 1); finish(p, "great")


if len(sys.argv) < 3 or sys.argv[2] == "small": small()
if len(sys.argv) < 3 or sys.argv[2] == "large": large()

"""Paints the two pictures of the soul sword straight from its outlines: hilt.png and blade.png in art/renders/soulsword.
The sword lights itself in the game, so all its shape has to be in the paint: bright rims, bevels lit from one side,
green depths, dark engraved lines. Needs numpy, scipy and pillow. python3 -B art/soulsword/paint.py"""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from outlines import BLADE, DIAMOND, GEM, GUARD, POMMEL, TIP, at, line, wing

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../renders/soulsword")
MORE = 3  # painted this many times larger, then made smaller
# low x, high x, low z, high z in studs, and the size in pixels: build.py reads the same numbers
FRAMES = {"hilt": (-1.74, 1.74, -1.32, 1.8, 1024, 1024), "blade": (-.5, .5, .74, 5.8, 512, 1024)}
C = {k: np.array(v)/255 for k, v in dict(
    rim=(186, 255, 232), light=(74, 236, 200), face=(20, 202, 166), low=(10, 152, 126), green=(14, 158, 78),
    leaf=(40, 214, 120), deep=(6, 92, 74), dark=(4, 50, 42)).items()}
R = np.random.default_rng(4)


class Sheet:
    def __init__(self, name):
        self.x0, self.x1, self.z0, self.z1, self.w, self.h = FRAMES[name]
        self.fine = 1  # how wide lines and rims are drawn
        self.name, self.W, self.H = name, self.w*MORE, self.h*MORE
        self.sx, self.sz = self.W/(self.x1 - self.x0), self.H/(self.z1 - self.z0)
        self.col = np.tile(C["face"], (self.H, self.W, 1))
        self.solid = np.zeros((self.H, self.W), bool)
        self.X = self.x0 + (np.arange(self.W) + .5)/self.sx
        self.Z = self.z1 - (np.arange(self.H) + .5)/self.sz
        self.cloud = self.noise(.28) + .5*self.noise(.1)

    def noise(self, size):
        n = nd.gaussian_filter(R.standard_normal((self.H//6, self.W//6)), (size*self.sz/6, size*self.sx/6))
        return nd.zoom(n/n.std(), 6, order=1)[:self.H, :self.W] if self.H % 6 == 0 and self.W % 6 == 0 else np.asarray(Image.fromarray((n/n.std()).astype(np.float32)).resize((self.W, self.H), 2))

    def px(self, P):
        return [((x - self.x0)*self.sx, (self.z1 - z)*self.sz) for x, z in P]

    def mask(self, P):
        im = Image.new("L", (self.W, self.H))
        ImageDraw.Draw(im).polygon(self.px(P), fill=255)
        return np.asarray(im) > 0

    def away(self, mask):
        """Distance in studs from every point to the nearest one that is not in the mask, and the way to it."""
        d, (i, j) = nd.distance_transform_edt(mask, (1/self.sz, 1/self.sx), return_indices=True)
        dx, dz = self.X[j] - self.X[None], self.Z[i] - self.Z[:, None]
        n = np.maximum(np.hypot(dx, dz), 1e-6)
        return d, dx/n, dz/n

    def near(self, *lines):
        """Distance in studs to the nearest of the lines."""
        im = Image.new("L", (self.W, self.H))
        for P in lines:
            ImageDraw.Draw(im).line(self.px(P), fill=255, width=2)
        return nd.distance_transform_edt(np.asarray(im) == 0, (1/self.sz, 1/self.sx))

    def mix(self, colour, share):
        self.col += (C[colour] - self.col)*np.clip(share, 0, 1)[..., None]

    def groove(self, *lines, width=.012, where=None, dark="deep", lip=True):
        """A cut line with a lit lip beside it."""
        d, width = self.near(*lines), width*self.fine
        where = self.solid if where is None else where
        if lip:
            self.mix("light", .7*np.exp(-((d - width*1.7)/(width*.6))**2)*where)
        self.mix(dark, .95*np.exp(-(d/width)**2)*where)

    def ridge(self, *lines, width=.012, where=None, power=.9):
        d, width = self.near(*lines), width*self.fine
        where = self.solid if where is None else where
        self.mix("rim", power*np.exp(-(d/width)**2)*where)
        self.mix("light", .5*np.exp(-(d/(width*3.5))**2)*where)

    def plate(self, P, bevel, rim=.014, inside="face", within=True):
        """One raised piece: rim, a bevel lit from the upper left, a fine step, then the flat."""
        m = self.mask(P) & within
        bevel, rim = bevel*self.fine, rim*self.fine
        self.solid |= m
        d, nx, nz = self.away(m)
        lit = np.clip(.5 + .5*(nx*.75 + nz*.65), 0, 1)
        base = C["low"] + (C["light"] - C["low"])*(lit**1.3)[..., None]
        flat = C[inside] + (C["low"] - C[inside])*np.clip(.35 + .3*self.cloud, 0, 1)[..., None]
        s = np.clip((d - bevel)/(bevel*.12), 0, 1)[..., None]
        self.col[m] = (base + (flat - base)*s)[m]
        self.mix("rim", np.exp(-((d - bevel)/(rim*.55))**2)*m*(.25 + .5*lit))
        self.mix("deep", .55*np.exp(-((d - bevel - rim*1.3)/(rim*.8))**2)*m*(1.1 - lit))
        self.mix("rim", np.clip(1.5 - d/rim, 0, 1)*m*.95)
        return m, d

    def save(self):
        # spread the colours past the outline, so that no dark line shows at the edge
        i = nd.distance_transform_edt(~self.solid, return_distances=False, return_indices=True)
        a = self.col[tuple(i)].reshape(self.h, MORE, self.w, MORE, 3).mean((1, 3))
        im = Image.fromarray((np.clip(a, 0, 1)*255).round().astype(np.uint8))
        im.save(os.path.join(OUT, self.name + ".png"))
        on = self.solid.reshape(self.h, MORE, self.w, MORE).mean((1, 3))[..., None]
        back = np.array((92, 110, 132))/255
        Image.fromarray(((a*on + back*(1 - on)).clip(0, 1)*255).astype(np.uint8)).save(os.path.join(OUT, self.name + "-look.png"))


both = lambda pts: [line(*pts), line(*[(u, 1180 - v) for u, v in pts])]


def blade():
    s = Sheet("blade")
    m, d = s.plate(BLADE, .05)
    z = s.Z[:, None]
    ax = np.abs(s.X[None])
    # green light near the guard and the middle, paler towards the point
    s.mix("green", m*np.clip(.55*np.exp(-(ax/.09)**2) + .16*s.cloud*np.clip(1.3 - ax/.2, 0, 1), 0, .7)*np.interp(z, (.8, 1.6, 3.8, 5.2), (.3, 1, .75, .15)))
    s.mix("light", m*np.interp(z, (3.4, 5.75), (0, .5)))
    # one thin dark line that dies out towards the tip, between soft pale bands
    half = np.interp(z, (1.45, 2.6, 3.6, 4.6, 5.5), (.125, .1, .075, .045, .012))
    fade = np.clip((z - 1.42)/.12, 0, 1)*np.clip((5.55 - z)/.9, 0, 1)
    s.mix("light", m*fade*.75*np.exp(-((ax - half*.62)/(half*.3))**2))
    s.mix("low", m*fade*.6*np.exp(-((ax - half*1.12)/.014)**2))
    s.mix("rim", m*fade*.55*np.exp(-((ax - half)/.006)**2))
    thin = np.interp(z, (1.5, 3.4, 5.2), (.021, .013, .003))
    s.mix("green", m*fade*.8*np.exp(-(ax/(thin*2.4))**2))
    s.mix("dark", m*np.clip((z - 1.46)/.05, 0, 1)*np.interp(z, (2.6, 5.2), (.95, 0))*np.exp(-(ax/thin)**4))
    # the step where the blade gets narrow
    s.ridge(line((-508, 526), (-480, 540), (-430, 552)), line((-508, 654), (-480, 640), (-430, 628)), width=.007, power=.5)
    # barbs: ribs that run from every thorn into the middle
    s.ridge(*both([(205, 447), (196, 500), (160, 540), (90, 556), (-60, 560)]), *both([(205, 447), (228, 520), (262, 566)]),
            *both([(372, 494), (352, 540), (300, 570), (262, 583)]), width=.009)
    s.groove(line((60, 589), (160, 588), (262, 589)), width=.015, dark="dark", lip=False)
    s.ridge(line((236, 589), (348, 548), (408, 589), (350, 650), (236, 589)), width=.009)
    s.plate(GEM, .04, .008, "deep")
    s.mix("dark", .55*(s.mask(GEM) & (s.X[None] < 0)))
    s.save()


def spiral(u, v, r, turns=2.6, tall=.86):
    """A square spiral that stands on its point, from the outside in."""
    P, n = [], int(turns*4)
    for i in range(n + 1):
        k = r*(1 - i/(n + 1.6))
        du, dv = ((-1, 0), (0, -tall), (1, 0), (0, tall))[i % 4]
        P.append(at(u + du*k, v + dv*k))
    return P


def swirl(u, v, r, way, turns=1.6, start=0.):
    """A round curl, from the outside in."""
    t = np.linspace(0, 1, 40)
    a = start + way*t*turns*2*np.pi
    return [at(u + r*(1 - .85*q)*np.cos(b), v + r*(1 - .85*q)*np.sin(b)) for q, b in zip(t, a)]


def hilt():
    s = Sheet("hilt")
    # the grip: rings that lean, brighter in the middle
    top, low = at(0, 556)[0], at(0, 626)[0]
    grip = s.mask([(low, -.62), (top, -.62), (top, .6), (low, .6)])
    s.solid |= grip
    x, z = s.X[None], s.Z[:, None]
    round_ = np.clip(1 - (x/.1)**2, 0, 1)
    turn = ((z + .55*(x + .03)**2*8 + x*.25)/.115) % 1
    s.col[grip] = (C["deep"]*.6 + (C["low"]*.7 - C["deep"]*.6)*(.2 + .8*round_)[..., None]*np.ones((s.H, 1, 1)))[grip]
    s.mix("light", grip*np.exp(-((turn - .45)/.3)**2)*(.05 + .2*round_))
    s.mix("rim", grip*.8*np.exp(-((turn - .82)/.05)**2))
    s.mix("deep", grip*.6*np.exp(-((turn - .95)/.05)**2))
    s.mix("leaf", grip*np.exp(-((x - top + .012)/.012)**2)*.8)
    # pommel
    s.fine = .6
    m, d = s.plate(POMMEL, .052)
    # green depth inside the arms and the crescents
    mid = [p for p in both([(958, 210), (956, 300), (950, 400), (936, 480), (934, 520)])]
    s.mix("green", m*.9*np.exp(-(s.near(*mid)/.05)**2))
    s.mix("leaf", m*.5*np.exp(-(s.near(*[[(x + .02, z) for x, z in p] for p in mid])/.016)**2))
    s.groove(*both([(985, 236), (972, 300), (968, 380), (976, 440), (988, 500), (1010, 540)]), width=.008, where=m)
    s.ridge(*both([(935, 236), (942, 300), (938, 360), (936, 420), (926, 480), (905, 520), (868, 546)]), width=.007, where=m)
    fan = np.zeros_like(m)
    for P in ([(838, 158), (886, 98), (950, 66), (1012, 56), (1072, 74), (1122, 108), (1068, 128), (1036, 176), (962, 168), (900, 180), (872, 160)],):
        for Q in both(P):
            fan |= s.mask(Q)
    df, *_ = s.away(fan)
    s.mix("green", fan*np.clip(df/.05, 0, 1)*np.clip(.75 + .2*s.cloud, .3, 1))
    s.mix("rim", fan*.8*np.exp(-(df/.011)**2))
    # bands that follow the crescent, then the curls inside it
    s.groove(*both([(846, 146), (894, 88), (952, 54), (1012, 42), (1080, 62), (1132, 98)]), width=.007, where=m)
    s.ridge(*both([(862, 152), (904, 104), (958, 80), (1012, 72), (1066, 90), (1106, 112)]), width=.011, where=fan, power=.8)
    for P in both([(888, 152), (930, 112), (984, 100), (1026, 120), (1034, 150), (1008, 132), (972, 128), (930, 138), (906, 160)]):
        s.mix("deep", (s.mask(P) & fan)*.55)
        s.ridge(P + P[:1], width=.007, where=fan, power=.8)
    curls = [swirl(u, 1180 - v if flip else v, k, -way if flip else way, n, -a if flip else a) for flip in (False, True)
             for u, v, k, way, n, a in ((992, 146, 24, 1, 1.1, 2.6), (948, 152, 17, -1, 1., .4), (1064, 116, 20, -1, 1.1, 3.4), (912, 142, 11, 1, 1., 5.), (960, 96, 13, 1, .9, 1.))]
    s.groove(*curls, width=.013, where=fan, dark="deep", lip=False)
    s.ridge(*[[(x + .016, z + .013) for x, z in c] for c in curls], width=.007, where=fan, power=.85)
    s.ridge(*both([(890, 204), (920, 196), (965, 194), (1010, 198), (1050, 214)]), *both([(806, 176), (852, 160), (890, 178), (960, 176), (1046, 186)]), width=.01, where=m)
    s.groove(*both([(888, 214), (925, 208), (965, 206), (1010, 210), (1048, 220)]), width=.008, where=m)
    # the hooks that cross the arms
    for P in both([(862, 312), (934, 370), (990, 426), (1022, 480), (962, 452), (906, 402)]):
        s.plate(P, .03, .009, "light")
    # the square spiral on the plate and the lozenge round it
    loz = [at(822, 590), at(934, 500), at(1068, 590), at(934, 680)]
    k, _ = s.plate(loz, .035, .009)
    s.mix("leaf", k*.35)
    s.groove(spiral(934, 590, 92, 2.1), width=.0095, where=k, dark="green")
    for i in range(3):  # arrowheads that climb the arms from the lozenge
        s.groove(*both([(892 + i*7, 520 - i*30), (934, 482 - i*34), (984 - i*8, 526 - i*30)]), width=.0095, where=m & ~k, dark="green")
    s.groove(*both([(1068, 588), (1130, 584), (1236, 589)]), width=.009, where=m)
    # guard
    s.fine = 1.4
    wide = lambda pts: [[wing(p) for p in P] for P in both(pts)]
    m, d = s.plate(GUARD, .05)
    arms = wide([(470, 372), (468, 440), (466, 540)])
    s.mix("green", m*.75*np.exp(-(s.near(*[[(x, z + .03) for x, z in p] for p in wide([(452, 400), (452, 470), (450, 530)])])/.028)**2))
    s.ridge(*arms, *wide([(470, 372), (430, 346), (372, 334), (338, 322)]), *wide([(470, 372), (500, 344), (536, 346), (566, 364)]),
            *wide([(466, 420), (440, 392), (394, 398)]), width=.009, where=m)
    for P in ([(338, 566), (356, 540), (474, 642), (456, 668)], [(338, 614), (356, 640), (474, 538), (456, 512)]):
        s.plate([wing(at(*q)) for q in P], .02, .009, within=m)
    s.fine = 1
    k, _ = s.plate(DIAMOND, .036, .01)
    right = k & (s.mask([at(462, 535), at(592, 590), at(462, 650)]))
    s.mix("green", right*.55)
    s.ridge(line((466, 542), (461, 646)), width=.007, where=k)
    s.save()


def tendril():
    """The dark strands: glossy black that runs along them, with green light in the creases. Repeats both ways."""
    h, w = 512, 256
    x, z = np.arange(w)[None]/w, np.arange(h)[:, None]/h
    wave = lambda n, k, a: np.sin(2*np.pi*(n*x + a*np.sin(2*np.pi*k*z) + .1))
    a = np.tile(np.array((20, 13, 22))/255, (h, w, 1))
    for colour, n, k, bend, sharp, power in (("face", 3, 1, .22, 14, .5), ("leaf", 1, 2, .16, 40, .95), ("dark", 5, 1, .3, 5, .6), ("light", 2, 1, .3, 90, .5)):
        a += (C[colour] - a)*(np.clip(wave(n, k, bend), 0, 1)**sharp*power*(.55 + .45*np.sin(2*np.pi*(k*z + .2*n))))[..., None]
    Image.fromarray((a.clip(0, 1)*255).astype(np.uint8)).save(os.path.join(OUT, "tendril.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    from multiprocessing import Process
    for job in [Process(target=f) for f in (blade, hilt, tendril)]:
        job.start()

"""Paints the ink pictures of the Inkdragon: brush.py <out folder>. Needs numpy, scipy and cv2.
wet, dry, torn: one stroke of a wide brush along the picture, white with a mask, so that code gives the colour. blot, ring, splash: ink that lies on the floor or flies."""
import sys
import cv2
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, zoom

OUT = sys.argv[1]
W, H = 1024, 256
rng = np.random.default_rng(7)
step = lambda a, b, x: np.clip((x - a)/(b - a), 0, 1)**2*(3 - 2*np.clip((x - a)/(b - a), 0, 1))


def noise(h, w, y, x, seed):
    """Smooth noise 0..1 with y by x cells."""
    g = np.random.default_rng(seed).random((y + 3, x + 3))
    return np.clip(zoom(g, (h/y, w/x), order=3)[:h, :w], 0, 1)


def save(name, mask, grey=None):
    m = np.clip(mask, 0, 1)
    c = np.full(m.shape, 1.) if grey is None else np.clip(grey, 0, 1)
    c = np.where(m > .002, c, 1)
    cv2.imwrite(f"{OUT}/{name}.png", (np.dstack([c, c, c, m])*255).astype(np.uint8))


def stroke(name, dry, torn):
    """Bristles run along x (0 = where the brush lifts, 1 = where it lands). `dry`: how early they run out of ink."""
    s = 2; h, w = H*s, W*s
    x, y = np.meshgrid(np.linspace(0, 1, w), np.linspace(-1, 1, h))
    n = 110
    ink = gaussian_filter1d(rng.random(n), 1.1); ink = (ink - ink.min())/(ink.max() - ink.min())  # each bristle's load
    wander = (noise(h, w, 1, 5, 3) - .5)*.10 + (noise(h, w, 2, 16, 4) - .5)*.035
    v = y/(.06 + .94*np.sin(np.pi*np.clip(x, 0, 1)**1.55)**.62) + wander  # thin where it lifts, widest at two thirds, closing again
    lane = np.clip((v + 1)/2*n, 0, n - 1.001); i = lane.astype(int); f = lane - i
    load = ink[i]*(1 - f) + ink[np.minimum(i + 1, n - 1)]*f
    fine = noise(h, w, 170, 5, 5)*.6 + noise(h, w, 60, 9, 6)*.4
    left = load*.62 + fine*.38
    # the tail is where the ink runs out; the wet core stays whole
    core = np.exp(-(v/.55)**4)
    need = dry*(1.15 - x)**1.5 + .10*(1 - core) - .22*core*(1 - dry)
    body = step(-.03, .035, left - need)
    edge = .93 - .05*noise(h, w, 1, 40, 8) - .14*(1 - x)*ink[i]*dry
    out = step(0, .02, edge - np.abs(v))
    a = body*out
    if torn:
        holes = noise(h, w, 46, 7, 11)*.6 + noise(h, w, 120, 15, 12)*.4  # long threads along the stroke
        a *= step(-.02, .03, holes - torn*(.58 + .3*(1 - x)))
    # each bristle stops at its own place at both ends
    stop = .015 + .16*(1 - load)**1.6*(.4 + dry); start = .985 - .035*fine - .02*np.abs(v)
    a *= step(0, .012, x - stop)*step(0, .010, start - x)
    a = cv2.resize(a, (W, H), interpolation=cv2.INTER_AREA)
    save(name, a)


def edge():
    """The thin line of light on the inner side of a stroke: sharp outside, breaking up towards the tail."""
    h, w = 128, W
    x, y = np.meshgrid(np.linspace(0, 1, w), np.linspace(-1, 1, h))
    c = (noise(h, w, 1, 7, 21) - .5)*.25
    a = np.exp(-((y - c)/(.10 + .10*x))**2) + .35*np.exp(-((y - c)/.42)**2)
    a *= step(-.05, .12, noise(h, w, 14, 9, 22) - .5*(1 - x))*step(0, .1, x)*step(0, .03, 1 - x)
    save("edge", a)


def blot(name, seed, spikes, reach, hole=0.):
    """Ink that fell: a torn body with bristle marks, many thin thrown threads and fine drops, more to one side."""
    N = 1024; r = np.random.default_rng(seed)
    y, x = np.meshgrid(np.linspace(-1, 1, N), np.linspace(-1, 1, N), indexing="ij")
    R, T = np.hypot(x, y), np.arctan2(y, x)
    lean = r.uniform(0, 6.283)
    f = (.30 + .09*np.cos(T - lean) + .30*(noise(N, N, 7, 7, seed + 2) - .5) + .12*(noise(N, N, 34, 34, seed + 3) - .5) - R)*12
    for _ in range(spikes):
        t = lean + r.normal(0, 1.25); far = (r.uniform(.2, 1)**1.6*.62 + .30)*reach/.8*(.75 + .25*np.cos(t - lean)); thick = r.uniform(.006, .034)
        bend = r.uniform(-.16, .16); along = x*np.cos(t) + y*np.sin(t); q = np.clip(along/far, 0, 1); off = np.abs(-x*np.sin(t) + y*np.cos(t) - bend*q*q*far)
        f = np.maximum(f, np.where((along > 0) & (along < far), (thick*(2.2*(1 - q)**1.4 + .12) - off)*40, -9))
    for _ in range(spikes*4):
        t = lean + r.normal(0, 1.1); q = r.uniform(.42, .93)*reach/.8; d = r.uniform(.003, .017)*(1.4 - q); u = x*np.cos(t) + y*np.sin(t) - q; w = -x*np.sin(t) + y*np.cos(t)
        f = np.maximum(f, (d - np.hypot(u/r.uniform(1, 3.2), w))*40)
    f = gaussian_filter(np.clip(f, -1, 1), 2)
    a = step(-.1, .1, f)*step(.99, .95, R)
    if hole:  # a dry brush turned once: a ring of bristle lines
        lines = noise(N, N, 1, 1, 1)*0 + np.interp(R*90, np.arange(91), r.random(91))*.7 + noise(N, N, 14, 14, seed + 1)*.3
        turn = ((T/6.283 + .3) % 1)
        a = step(-.04, .05, lines - .25 - .62*(1 - turn)**1.6)*step(0, .02, R - hole - .05*lines)*step(0, .03, hole + .30 + .05*lines*turn - R)
    save(name, cv2.resize(a, (512, 512), interpolation=cv2.INTER_AREA))


def drops():
    """Four by four flying drops: long thrown ones, torn sheets, and round ones, for particles."""
    C = 256; sheet = np.zeros((C*4, C*4))
    for n in range(16):
        r = np.random.default_rng(100 + n); y, x = np.meshgrid(np.linspace(-1, 1, C), np.linspace(-1, 1, C), indexing="ij")
        a = np.zeros((C, C)) - 1
        for k in range(1 + n % 3 + (n > 9)*2):
            cx, cy = r.uniform(-.35, .35), r.uniform(-.25, .25); long = r.uniform(.4, .72); fat = r.uniform(.10, .24)
            u = (y - cy)/long; bend = .12*np.sin(u*2 + r.uniform(0, 6))
            half = fat*np.sqrt(np.clip(1 - u*u, 0, 1))*(.35 + .65*step(-1, .9, u))
            a = np.maximum(a, np.where(np.abs(u) < 1, (half - np.abs(x - cx - bend*.5))*12, -1))
        a = gaussian_filter(np.clip(a, -1, 1), 3)
        sheet[n//4*C:(n//4 + 1)*C, n % 4*C:(n % 4 + 1)*C] = step(-.12, .12, a)
    save("drops", sheet)


stroke("wet", .28, 0)
stroke("dry", .78, 0)
stroke("torn", .74, .74)
edge()
blot("blot", 5, 34, .8)
blot("blot2", 12, 26, .78)
blot("ring", 9, 0, 0, hole=.58)
drops()

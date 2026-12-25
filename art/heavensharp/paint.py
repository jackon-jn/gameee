"""Paints the pictures of Heaven's Harp into art/renders/heavensharp. Needs numpy and pillow.
glass, glass_glow: one face of a glass bar (up = along the bar). wall: the curtain of sound. figure1..4: Chladni figures, the shapes that
sand draws on a plate that rings; one for every note."""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../renders/heavensharp"); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
DEEP, TEAL, CYAN, PALE = (np.array(c, float) for c in ((6, 52, 84), (10, 110, 150), (52, 214, 238), (214, 252, 255)))


def save(name, colour, alpha=None):
    a = np.clip(colour, 0, 255)
    if alpha is not None:
        a = np.dstack([a, np.clip(alpha, 0, 1)*255])
    Image.fromarray(a.astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def ramp(q, stops):
    """Colour at q (0..1) between the stops."""
    at = np.array([s[0] for s in stops]); col = np.array([s[1] for s in stops])
    return np.dstack([np.interp(q, at, col[:, k]) for k in range(3)])


def smooth(x, a, b):
    t = np.clip((x - a)/(b - a), 0, 1); return t*t*(3 - 2*t)


# glass: dark inside, bright along its edges, a wave running up the middle
N = 512; y, x = np.mgrid[0:N, 0:N]/(N - 1.); up = 1 - y
edge = smooth(np.abs(x - .5)*2, .72, .97); ends = smooth(np.abs(up - .5)*2, .93, 1)
wave = np.exp(-((x - .5 - .26*np.sin(up*np.pi*5)*np.sin(up*np.pi))/.035)**2) + np.exp(-((x - .5 + .26*np.sin(up*np.pi*5)*np.sin(up*np.pi))/.035)**2)
inner = ramp(up, [(0, CYAN), (.45, TEAL), (1, DEEP)])
bright = np.clip(edge*.95 + ends + wave*.75, 0, 1)
save("glass", inner*(1 - bright[..., None]) + (CYAN*.55 + PALE*.45)*bright[..., None])
save("glass_glow", np.dstack([np.clip(bright*.9 + .22*(1 - up), 0, 1)*255]*3))

# the curtain: many upright strings, each with its own standing wave, dense and white at the foot, torn at the top
W, H = 1024, 1024; y, x = np.mgrid[0:H, 0:W]; u, up = x/W, 1 - y/(H - 1.)
line, body = np.zeros((H, W)), np.zeros((H, W)); tall = np.zeros((H, W))
for i in range(64):
    c = (i + .5 + rng.uniform(-.28, .28))/64; top = rng.uniform(.5, .98); n = rng.integers(3, 9); wide = rng.uniform(.0012, .003)
    amp = rng.uniform(.002, .0085)*np.sin(np.clip(up/top, 0, 1)*np.pi*n)
    for sgn in (-1, 1):
        d = np.abs((u - c - sgn*amp + .5) % 1 - .5); fade = smooth(top - up, 0, .3)
        line = np.maximum(line, np.exp(-(d/wide)**2)*fade*(.55 + .45*rng.random()))
    d = np.abs((u - c + .5) % 1 - .5)
    body = np.maximum(body, np.exp(-(d/(np.abs(amp)*1.1 + .004))**2)*smooth(top - up, 0, .45))
bands = .5 + .5*np.cos(up*np.pi*2*7 + np.sin(u*np.pi*2*3)*1.2)  # the wave fronts climbing through it
foot = np.exp(-up/.09); alpha = np.clip(line*.95 + body*(.3 + .22*bands) + foot*.55, 0, 1)
col = ramp(up, [(0, CYAN*.5 + PALE*.5), (.12, CYAN), (.5, TEAL*.5 + CYAN*.5), (1, DEEP*.4 + TEAL*.6)])
white = np.clip(line**2*(.35 + .65*(1 - up)) + foot*.5, 0, 1)[..., None]
save("wall", col*(1 - white) + PALE*white, alpha)

# Chladni figures: the still lines of a round plate, broken into grains, brighter toward the rim
N = 512; y, x = (np.mgrid[0:N, 0:N] - (N - 1)/2)/(N/2); r, a = np.hypot(x, y), np.arctan2(y, x)
for k, (n, q, m) in enumerate(((3, 7.5, .55), (5, 9.5, .6), (6, 12.5, .7), (8, 15.5, .7))):
    f = np.cos(q*r - n*.4)*np.cos(n*a) + m*np.sin(q*.72*r + .6)*np.cos(2*n*a + np.pi)*r + .28*np.cos(q*1.4*r)
    gy, gx = np.gradient(f, 2/N); d = np.abs(f)/np.maximum(np.hypot(gx, gy), 2.2)
    rim = .86 + .07*np.cos(2*n*a)
    ink = np.exp(-(d/(.011 + .012*r))**2)*smooth(rim - r, 0, .05)*smooth(r, .04, .2)
    halo = np.exp(-(d/.05)**2)*.28*smooth(rim - r, 0, .1)
    lobes = np.exp(-((r - rim)/(.012 + .02*(.5 + .5*np.cos(2*n*a))))**2)*(.25 + .75*(.5 + .5*np.cos(2*n*a)))
    save(f"figure{k + 1}", np.full((N, N, 3), 255.), np.clip(ink + halo + lobes, 0, 1)*smooth(1 - r, 0, .04))

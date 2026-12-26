"""Paints the two pictures of the Void Gate's effects into art/renders/voidgate (python3 with numpy and opencv).
cut: eight moments of a slash, two across and four down; u along the cut, v from its front edge to its rear.
door: four rims of a door that are shown in turn (rows 0 to 3 of 8), below them the sky inside, left, and flat colours, right.
Each has a -glow picture: what shines by itself."""
import os

import cv2
import numpy as np

import shapes as S

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "renders", "voidgate")
rng = np.random.default_rng(7)
hex_ = lambda c: np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)/255
NIGHT, HAZE, DEEP, TEAL, PALE, VIOLET, ROSE = map(hex_, ("0a0b2b", "4a2a86", "140f3a", "12bdbd", "d6fff4", "6f55e6", "ff7fc6"))
mix = lambda a, b, t: a + (b - a)*np.clip(t, 0, 1)[..., None]
step = lambda x, a, b: (lambda t: t*t*(3 - 2*t))(np.clip((x - a)/(b - a), 0, 1))


def noise(h, w, nh, nw, wrap=True):
    """Soft noise 0 to 1 that repeats along u."""
    g = rng.random((nh + 3, nw)); g = np.concatenate([g[:, -2:], g, g[:, :3]], 1) if wrap else rng.random((nh + 3, nw + 5))
    y, x = np.mgrid[0:h, 0:w].astype(np.float32); return cv2.remap(g.astype(np.float32), 2 + x/w*nw, 1 + y/h*nh, cv2.INTER_CUBIC)


def cloud(h, w, nh, nw, n=4):
    return sum(noise(h, w, nh*2**i, nw*2**i)/2**i for i in range(n))/sum(.5**i for i in range(n))


def sky(h, w, k):
    """Night, a little haze, stars of three sizes. Gives the colours and what shines."""
    a, b = cloud(h, w, k, k), cloud(h, w, k, k)
    c = mix(mix(np.broadcast_to(NIGHT, (h, w, 3)), HAZE, step(a, .48, .78)*.9), TEAL*.55, step(b, .6, .85)*.55)
    s = np.zeros((h, w), np.float32)
    for n, size, power in ((h*w//2600, .8, .75), (h*w//14000, 1.7, 1), (h*w//60000, 3, 1)):
        for x, y in zip(rng.integers(6, w - 6, n), rng.integers(6, h - 6, n)):
            cv2.circle(s, (int(x*8), int(y*8)), int(size*8), float(power*rng.uniform(.5, 1)), -1, cv2.LINE_AA, 3)
    s = np.maximum(s, cv2.GaussianBlur(s, (0, 0), 2.2)*1.3).clip(0, 1)
    return mix(c, PALE, s), np.maximum(s, .3*step(a, .5, .8) + .14)


def edge(d, side, lobes, along):
    """The burning rim. d: pixels outside (+) or inside (-) of the hole's edge. lobes 0..1: how far its tongues reach there.
    along 0..1: 0 is turquoise, 1 is rose. Gives colour, cover, shine."""
    reach = side*(.12 + .88*lobes)
    out = np.clip(d/reach, 0, 2)
    hot = mix(np.broadcast_to(TEAL, (*d.shape, 3)), ROSE, along)
    c = mix(np.broadcast_to(PALE, (*d.shape, 3)), hot, step(np.abs(d)/side, .0, .13))
    c = mix(c, mix(np.broadcast_to(VIOLET, c.shape), ROSE*.85, along), step(out, .35, .85))
    c = mix(c, DEEP, step(out, .84, .94)*(d > 0))  # a thin dark line round the tongues keeps them readable in daylight
    cover = np.where(d > 0, 1 - step(out, .96, 1.0), 1 - step(-d/side, .1, .34))
    return c, cover, cover*(1 - step(out, .8, .93)*(d > 0))


def tongues(h, w, nw, lean):
    """Lobes that lean along u, sharp at their tips."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    big, small = (noise(1, w, 1, nw*k)[0].clip(0, 1) for k in (1, 3))
    ridge = (1 - np.abs(2*big - 1))**1.7*.85 + (1 - np.abs(2*small - 1))**2*.2
    return ridge[((x - lean*np.abs(y - h/2)).astype(int)) % w].clip(0, 1)


def save(name, c, a, glow):
    pad = c.copy(); known = (a > .02).astype(np.uint8)  # colour runs on under the clear parts, so that no dark seam shows
    for _ in range(5):
        k = cv2.blur(known.astype(np.float32), (9, 9)); b = cv2.blur(pad*known[..., None], (9, 9))/np.maximum(k, 1e-3)[..., None]
        pad = np.where(known[..., None] > 0, pad, b); known = np.maximum(known, (k > .01).astype(np.uint8))
    img = np.dstack([pad[..., ::-1], a]); cv2.imwrite(os.path.join(OUT, name + "-colour.png"), (img.clip(0, 1)*255).round().astype(np.uint8))
    cv2.imwrite(os.path.join(OUT, name + "-glow.png"), (glow.clip(0, 1)*255).round().astype(np.uint8))


def cut():
    H, W = 512, 1024; sheet = np.zeros((2048, 2048, 3)); A, G = np.zeros((2048, 2048)), np.zeros((2048, 2048))
    y, x = np.mgrid[0:H, 0:W]; q, v = x/(W - 1), y/(H - 1); wide = np.array([S.depth(t) for t in q[0]])/.42
    # from, to: the part of the length that is there; open: how wide; tongue: how far the rim burns
    moments = ((0, .5, .16, .5), (0, 1, .62, .9), (0, 1, 1, 1), (.02, .98, .92, .8), (.1, .93, .7, .75), (.24, .84, .46, .7), (.4, .75, .24, .6), (.5, .66, .08, .5))
    stars, shine = sky(H, W, 5)
    for i, (lo, hi, open_, burn) in enumerate(moments):
        t = np.clip((q - lo)/(hi - lo), 0, 1); there = np.sin(np.pi*t**(1.0 if i > 3 else 1.4))**(.8 if i > 3 else .6)*((q > lo) & (q < hi))
        half = .27*open_*there; mid = .40
        real = np.maximum(wide, .05)[None]*H  # pixels of v that are as long as one pixel at the widest place
        d = (np.abs(v - mid) - half)*real
        lobes = tongues(H, W, 9, .8)*burn
        side = 118*np.clip(there, .02, 1)**.7*(.45 + .55*burn)*np.where(v < mid, .62, 1.1)
        c, a, g = edge(d, side, lobes, step(np.abs(q - .5)*2, .35, .95))
        a = a*(there > 0); inside = (d < 0) & (there > 0)
        col = np.where(inside[..., None], mix(stars, c, a), c); al = np.where(inside, 1, a); gl = np.where(inside, np.maximum(shine, g), g)
        Y, X = i//2*H, i % 2*W; sheet[Y:Y + H, X:X + W], A[Y:Y + H, X:X + W], G[Y:Y + H, X:X + W] = col, al, gl
    save("cut", sheet, A, G)


def door():
    sheet = np.zeros((2048, 2048, 3)); A, G = np.zeros((2048, 2048)), np.zeros((2048, 2048)); H, W = 256, 2048
    y, x = np.mgrid[0:H, 0:W]
    for i in range(4):  # v 0 is outside, 1 is inside
        d = (.72 - y/H)*H; k = np.abs(((x/W*2 + .5) % 1) - .5)*2  # rose at the two points of the eye
        c, a, g = edge(d, 170, tongues(H, W, 15, .7 + .2*i), 1 - step(k, .06, .42))
        sheet[i*H:i*H + H], A[i*H:i*H + H], G[i*H:i*H + H] = c, a, g
    c, g = sky(1024, 1024, 5); sheet[1024:, :1024], A[1024:, :1024], G[1024:, :1024] = c, 1, g
    for i, c in enumerate((TEAL, ROSE, VIOLET, PALE)):
        n = cloud(1024, 256, 6, 2); sheet[1024:, 1024 + i*256:1280 + i*256] = mix(np.broadcast_to(c*.55, (1024, 256, 3)), c, step(n, .3, .7))
    A[1024:, 1024:], G[1024:, 1024:] = 1, .8
    save("door", sheet, A, G)


os.makedirs(OUT, exist_ok=True)
cut(); door()

"""Paints the pictures of the wings and stones into art/renders/mothqueen: wing.png (colour, see-through), wing-glow.png,
stone.png, stone-glow.png. A python3 with numpy, scipy and pillow."""
import os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as blur, map_coordinates
import shapes as S

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../renders/mothqueen"); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(5)
WHITE, PALE, PERI, LILAC, INDIGO, NIGHT, BRONZE, GOLD = (np.array(c, float) for c in (
    (244, 250, 255), (178, 226, 255), (122, 142, 255), (176, 138, 255), (56, 44, 138), (22, 16, 58), (58, 42, 50), (206, 160, 86)))


def step(a, b, v):
    t = np.clip((v - a)/(b - a), 0, 1)
    return t*t*(3 - 2*t)


def lerp(a, b, t):
    return a + (b - a)*np.asarray(t)[..., None]


def noise(h, w, size):
    n = blur(rng.standard_normal((h, w)), size, mode="wrap")
    return n/n.std()


def fill(shape, *lines):
    im = Image.new("L", (shape[1], shape[0])); d = ImageDraw.Draw(im)
    for l in lines:
        d.polygon([tuple(p) for p in l], fill=255)
    return np.array(im) > 127


def strokes(shape, lines, wide):
    """Distance in pixels to the lines, less the half width, which shrinks to the end of each."""
    best = np.full(shape, 1e6); yy, xx = np.mgrid[:shape[0], :shape[1]]
    for l in lines:
        n = len(l)
        for i, ((ax, ay), (bx, by)) in enumerate(zip(l, l[1:])):
            r = wide*(1.25 - .7*i/n); pad = 60
            x0, x1 = int(max(min(ax, bx) - pad, 0)), int(max(ax, bx) + pad); y0, y1 = int(max(min(ay, by) - pad, 0)), int(max(ay, by) + pad)
            X, Y = xx[y0:y1, x0:x1], yy[y0:y1, x0:x1]
            t = np.clip(((X - ax)*(bx - ax) + (Y - ay)*(by - ay))/max((bx - ax)**2 + (by - ay)**2, 1e-6), 0, 1)
            best[y0:y1, x0:x1] = np.minimum(best[y0:y1, x0:x1], np.hypot(X - ax - t*(bx - ax), Y - ay - t*(by - ay)) - r)
    return best


sheet = np.zeros((S.SHEET, S.SHEET, 3)); alpha = np.zeros(sheet.shape[:2]); glow = np.zeros_like(alpha)


def wing(name, rim, veins, eye, size):
    """Cells of moonlight between dark veins: palest in the middle of a cell, lilac to the root, dark along the outer rim with
    a row of light half moons, an eye, and dust."""
    global sheet, alpha, glow
    k, left, top, high = S.PLACE[name]
    w, h = int(size[0]*k) + 28, int(size[1]*k) + 28
    px = lambda p: (p[0]*k + 14, (high - p[1])*k + 14)
    x0, y0 = left - 14, top - 14
    w, h = min(w, S.SHEET - x0), min(h, S.SHEET - y0)
    inside = fill((h, w), [px(p) for p in rim])
    deep = edt(inside); vein = strokes((h, w), [[px(p) for p in S.curve(v, .08)] for v in veins], 5.2)
    yy, xx = np.mgrid[:h, :w]; X, Z = (xx - 14)/k, high - (yy - 14)/k
    far = np.hypot(X, Z)/np.hypot(size[0], size[1])*1.25
    near = np.minimum(deep*1.0, np.maximum(vein, 0))
    col = lerp(PERI, PALE, step(8, 58, near))
    col = lerp(col, LILAC, step(.55, .1, far)*.75)
    col = lerp(col, WHITE, step(30, 80, near)*.45*step(.2, .6, far))
    # fine lines that fan out from the veins, as on real wings
    ang = np.arctan2(Z + .4, X + .3); fan = np.sin(ang*190 + noise(h, w, 14)*.7)*.5 + .5
    col = lerp(col, PERI*.82, fan**3*.34*step(6, 26, near))
    # dark outer band with half moons
    outer = step(.42, .62, far + noise(h, w, 24)*.012)
    band = outer*step(74, 40, deep)
    col = lerp(col, INDIGO, band*.92)
    moons = outer*step(50, 40, deep)*step(16, 24, deep)*step(15, 27, vein)
    col = lerp(col, PALE, moons)
    # the eye: rings and one crescent, as on a real moth; no pupil, or it turns into a cartoon
    (ex, ez), r = eye; d = np.hypot((X - ex), (Z - ez)*1.18)/r; e2 = np.hypot(X - ex - r*.3, (Z - ez)*1.18 - r*.3)/r
    ring = step(1.5, 1.36, d); col = lerp(col, NIGHT, ring); col = lerp(col, GOLD, step(1.3, 1.24, d)*step(1.12, 1.18, d))
    iris = step(1.0, .94, d)*step(.66, .8, e2); col = lerp(col, lerp(PERI, WHITE, step(.7, 1.25, e2)), iris)
    dust = noise(h, w, 1.1); specks = step(2.7, 3.3, dust)*step(6, 14, near)
    col = lerp(col, WHITE, specks*.9)
    body = step(3.0, -1.5, vein); edge = step(13, 7, deep)
    metal = lerp(BRONZE, GOLD, step(-2, -5.5, vein)*.6*(1 - edge) + step(9, 3, deep)*edge*.35)
    dark = np.maximum(body, edge); col = lerp(col, metal, dark)
    a = .50 + .16*step(40, 8, near) + .3*band + .12*moons
    a = np.maximum(a, np.maximum(ring*.92, specks*.9)); a = np.maximum(a, dark*.98)
    g = (.62 + .38*step(20, 70, near))*(1 - band*.8)*(1 - ring); g = np.maximum(g, np.maximum(moons, np.maximum(iris, specks)))*(1 - dark)
    soft = np.clip(deep/2, 0, 1)
    bleed = edt(~inside, return_distances=False, return_indices=True)  # colour runs on past the rim, so no dark fringe
    sheet[y0:y0 + h, x0:x0 + w] = col[tuple(bleed)]
    alpha[y0:y0 + h, x0:x0 + w] = np.where(deep > 0, a*soft, 0) + (deep <= 0)*0
    glow[y0:y0 + h, x0:x0 + w] = np.where(deep > 0, g, 0)


wing("fore", S.FORE, S.FORE_VEINS + [S.FORE_CELL], S.FORE_EYE, (3.65, 3.14))
wing("hind", S.HIND, S.HIND_VEINS, S.HIND_EYE, (2.42, 3.98))

# the panel a slash is made of: white cutting edge at the top, dark sides (two of them make one vein), a point at the bottom
x0, y0, x1, y1 = S.PANEL; h, w = y1 - y0, x1 - x0
yy, xx = np.mgrid[:h, :w]; u, v = (xx + .5)/w*2 - 1, (yy + .5)/h
side = 1 - np.abs(u); end = .98 - .3*np.abs(u)**1.6; rear = end - v  # the scalloped rear edge
col = lerp(PALE, PERI, step(.05, .24, v)); col = lerp(col, PERI*.55 + LILAC*.3, step(.22, .6, v)*.8)
fan = np.sin(u*46*(1 + v*.3) + noise(h, w, 16)*.5)*.5 + .5; col = lerp(col, INDIGO, fan**2*.38*step(.1, .4, v))
band = step(.34, .2, rear); col = lerp(col, INDIGO, band); moon = step(.045, .03, np.abs(rear - .15))*step(.16, .4, side); col = lerp(col, PALE, moon*.95)
col = lerp(col, INDIGO*.8, step(.09, .045, side)*step(.05, .16, v)); col = lerp(col, WHITE, step(.13, .075, v))
torn = noise(h, w, 7)*.012
a = (.9 - .2*step(.1, .45, v) + .3*band)*step(0, .02, rear + torn); a = np.maximum(a, step(.13, .075, v)); a = np.maximum(a, step(.09, .045, side)*.95*step(0, .02, rear + torn))*step(0, .012, v)
sheet[y0:y1, x0:x1] = col; alpha[y0:y1, x0:x1] = np.clip(a, 0, 1); glow[y0:y1, x0:x1] = np.clip(1 - .75*band - .4*step(.2, .6, v) + moon, 0, 1)

for name, (x0, y0, x1, y1) in S.SWATCH.items():
    h, w = y1 - y0, x1 - x0; yy, xx = np.mgrid[:h, :w]; v = yy/h  # 0 at the tip, 1 at the root
    streak = noise(1, w, 2)*np.ones((h, 1))*.5
    if name == "fur":
        col = lerp(WHITE, PERI, step(.1, .6, v + streak*.12)); col = lerp(col, INDIGO, step(.55, 1, v + streak*.12)); g = 1 - step(.35, .8, v)
    elif name == "dark":
        col = lerp(INDIGO, NIGHT, step(.1, .9, v + streak*.1)); g = np.full((h, w), .12)
    elif name == "gold":
        col = lerp(GOLD*1.1, BRONZE, step(.1, 1, v + streak*.1)); g = np.full((h, w), .1)
    else:
        col = lerp(PERI, INDIGO, step(.02, .2, v)); col = lerp(col, NIGHT, step(.2, .45, v)); g = 1 - step(.1, .4, v)
    sheet[y0:y1, x0:x1] = np.clip(col, 0, 255); alpha[y0:y1, x0:x1] = 1; glow[y0:y1, x0:x1] = g

Image.fromarray(np.dstack((np.clip(sheet, 0, 255), alpha*255)).astype("uint8"), "RGBA").save(f"{OUT}/wing.png")
Image.fromarray((np.clip(glow, 0, 1)*255).astype("uint8")).convert("RGB").save(f"{OUT}/wing-glow.png")

# the stone: one large calm crystal, lit from the edge, with the veins of a wing inside it
x0, x1, z0, z1 = S.STONE_BOX; k = 2048/(z1 - z0); w, h = int((x1 - x0)*k), 2048
px = lambda p: ((p[0] - x0)*k, (z1 - p[1])*k)
yy, xx = np.mgrid[:h, :w]; X, Z = xx/k + x0, z1 - yy/k
lines = [S.STONE, S.TAIL_STONE, *S.GUARD_CELLS]
inside = fill((h, w), *[[px(p) for p in l] for l in lines]); deep = edt(inside)/k
along = step(.8, 3.0, Z)
col = lerp(LILAC*.86, PERI, step(0, .4, along)); col = lerp(col, PALE*np.array((.62, .95, 1.)), step(.4, 1, along)); col = lerp(col, LILAC*.9, step(-.7, -1.7, Z)*.2 + step(-.3, -.5, X)*.4)
veins = []
spine = S.curve(S.SEAM, .05)
for i in range(3, len(spine) - 3, 6):  # they leave the seam and bend toward the tip, as in a wing
    (ax, az), t = spine[i], i/len(spine); L = .55*(1 - t*.5)
    veins.append([px((ax + .34*q*(1 - .25*t), az + L*q**1.35 + .02)) for q in np.linspace(0, 1, 9)])
for i in range(4):
    z = -.92 - .2*i; veins.append([px((-.12 + .3*q, z - .3*(1 - q)**1.4 + .12)) for q in np.linspace(0, 1, 7)])
v = strokes((h, w), veins, 1.7)/k
mist = noise(h, w, 34)*.5 + noise(h, w, 11)*.2
col = lerp(col, WHITE, step(.35, 1.5, mist)*.34); col = lerp(col, INDIGO*1.25, step(.2, -1.4, mist)*.42)
col = lerp(col, INDIGO*1.15, step(.016, .0, v)*.5); col = lerp(col, WHITE, step(.02, .006, np.abs(v - .024))*.22)
front = step(.075, .012, deep)*step(-.02, .1, X - np.interp(Z, [p[1] for p in S.SEAM], [p[0] for p in S.SEAM]) - .12)
col = lerp(col, WHITE, front*.85)
specks = step(3.0, 3.6, noise(h, w, 1.5)); col = lerp(col, WHITE, specks*.9)
bleed = edt(~inside, return_distances=False, return_indices=True)
g = np.clip(.55 + .25*step(.2, 1.4, mist) - .4*step(.02, 0, v) + front*.45 + specks, 0, 1)
Image.fromarray(np.clip(col[tuple(bleed)], 0, 255).astype("uint8")).save(f"{OUT}/stone.png")
Image.fromarray((g[tuple(bleed)]*255).astype("uint8")).convert("RGB").save(f"{OUT}/stone-glow.png")

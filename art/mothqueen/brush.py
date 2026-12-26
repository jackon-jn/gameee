"""What the painting scripts share: the colours of the Moth Queen, noise, filled outlines and distances to lines."""
import os, sys
sys.dont_write_bytecode = True
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as blur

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


def save(name, colour, clear=None):
    """Writes a picture: colour 0 to 255 or a glow 0 to 1, with an own see-through channel if one is given."""
    colour = np.asarray(colour)
    if colour.ndim == 2:
        colour = np.repeat(np.clip(colour, 0, 1)[..., None]*255, 3, 2)
    colour = np.clip(colour, 0, 255)
    if clear is not None:
        colour = np.dstack((colour, np.clip(clear, 0, 1)*255))
    Image.fromarray(colour.astype("uint8")).save(f"{OUT}/{name}.png")

"""Paints the six Memory Book chapter illustrations (watercolor look, fully procedural, seeded).

Washes = blurred noise-edged masks applied as transmittance (pigment multiplies the paper),
with wet edges, granulation, bleeding, paper grain and a deckled alpha edge. Own work, no assets.
Run: py -3 tools/book/paint_chapters.py  ->  art/renders/chapter_1..6.png (640x400 RGBA)
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

W, H = 640, 400
OUT = Path(__file__).resolve().parents[2] / "art" / "renders"
PAPER = np.array([238, 224, 188], np.float32) / 255
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
F2 = np.fft.fftfreq(W)[None, :] ** 2 + np.fft.fftfreq(H)[:, None] ** 2
SEPIA = (0.28, 0.17, 0.09)


def blur(a, s):
    return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * np.pi**2 * s * s * F2)).real.astype(np.float32)


def M(*ops):
    """Union mask of ('p',pts) polygon, ('e',box) ellipse, ('r',box) rect, ('l',pts,width) line."""
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    for k, a, *r in ops:
        if k == "l":
            d.line(a, fill=255, width=r[0])
        else:
            {"p": d.polygon, "e": d.ellipse, "r": d.rectangle}[k](a, fill=255)
    return np.asarray(im, np.float32) / 255


def grad(stops):
    """Vertical colour gradient from [(y, (r,g,b)), ...]."""
    ys = [p[0] for p in stops]
    return np.stack([np.interp(yy, ys, [p[1][i] for p in stops]) for i in range(3)], -1).astype(np.float32)


class P:
    def __init__(s, seed):
        s.r = np.random.default_rng(seed)
        s.c = np.ones((H, W, 3), np.float32) * PAPER

    def fbm(s, cell=96, octs=5):
        t = w = 0
        a = 1.0
        for o in range(octs):
            cs = max(cell >> o, 2)
            g = s.r.random((H // cs + 3, W // cs + 3)).astype(np.float32)
            t = t + a * np.asarray(Image.fromarray(g, "F").resize((W, H), Image.BICUBIC))
            w += a
            a *= 0.5
        return np.clip((t / w - 0.5) * 2.2 + 0.5, 0, 1)

    def paint(s, m, col, st=0.8, edge=1.0, jag=0.3, gran=0.12):
        """One translucent wash. Returns the final (noisy-edged) mask."""
        m = blur(m, 1.2)
        m = blur(np.clip((m + (s.fbm(24, 4) - 0.5) * jag - 0.5) * 5 + 0.5, 0, 1), 0.8)
        wet = np.clip(m - blur(m, 5), 0, 1)
        blotch = 0.92 + 0.16 * s.fbm(128, 3)
        p = st * blotch * (m * (1 - gran + 2 * gran * s.fbm(5, 2)) + 0.15 * blur(m, 4)) + st * edge * 1.3 * wet
        s.c *= 1 - np.clip(p, 0, 1)[..., None] * (1 - np.asarray(col, np.float32))
        return m

    def mix(s, m, col, k=1.0):
        m = (m * k)[..., None]
        s.c[:] = s.c * (1 - m) + np.asarray(col, np.float32) * m

    def glow(s, cx, cy, r, col, k=0.6):
        s.mix(np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / (2 * r * r)), col, k)

    def ink(s, m, k=2.6, a=0.8):
        gy, gx = np.gradient(blur(m, 0.8))
        line = np.clip(np.hypot(gx, gy) * k, 0, 1) * (s.fbm(10, 2) > 0.3) * a
        s.c *= 1 - line[..., None] * (1 - np.array(SEPIA, np.float32))

    def ridge(s, base, amp, cell=110):
        return (yy > base + (s.fbm(cell, 4)[200][None, :] - 0.5) * amp).astype(np.float32)

    def sky(s, stops, st=0.8):
        s.paint(np.ones((H, W), np.float32), grad(stops), st, jag=0.1)

    def dots(s, n, ymin, ymax, rmin, rmax):
        ops = []
        for _ in range(n):
            x, y, r = s.r.uniform(0, W), s.r.uniform(ymin, ymax), s.r.uniform(rmin, rmax)
            ops.append(("e", (x - r, y - r, x + r, y + r)))
        return M(*ops)

    def finish(s, name):
        grain = blur(s.r.standard_normal((H, W)).astype(np.float32), 0.7) * 0.5
        fib = s.fbm(3, 2) - 0.5
        c = np.clip(s.c * (1 + 0.025 * grain[..., None] + 0.02 * fib[..., None]), 0, 1)
        d = np.minimum(np.minimum(xx, yy), np.minimum(W - 1 - xx, H - 1 - yy)) + (s.fbm(30, 4) - 0.5) * 22
        a = np.clip((d - 8) / 26, 0, 1)
        img = np.dstack([c, a]) * 255
        Image.fromarray(np.round(img).astype(np.uint8), "RGBA").save(OUT / name)


def ch1(s):  # sunrise over the hillside castle-town and Book Tower
    s.sky([(0, (0.55, 0.55, 0.82)), (170, (0.95, 0.72, 0.62)), (300, (1.0, 0.82, 0.5))])
    s.glow(440, 250, 70, (1, 0.93, 0.6), 0.8)
    s.paint(M(("e", (415, 225, 465, 275))), (1, 0.8, 0.35), 0.6)
    s.paint(s.ridge(235, 70), (0.6, 0.62, 0.85), 0.5)
    s.paint(s.ridge(265, 50, 80), (0.5, 0.58, 0.75), 0.5)
    gx = [0, 90, 200, 300, 400, 470]
    gy = [305, 275, 235, 195, 155, 145]
    hill = M(("p", [(0, 400), *zip(gx, gy), (560, 165), (640, 205), (640, 400)]))
    s.paint(hill, (0.55, 0.62, 0.35), 0.7)
    cliff = M(("p", [(425, 400), (452, 205), (470, 150), (500, 120), (548, 132), (580, 210), (612, 400)]))
    s.paint(cliff, (0.6, 0.48, 0.42), 0.8)
    walls, roofs = [], []
    for _ in range(46):
        x = s.r.uniform(15, 430)
        w, h = s.r.uniform(13, 26), s.r.uniform(12, 22)
        y = np.interp(x, gx, gy) + s.r.uniform(8, 60) - 4
        walls.append(("r", (x, y - h, x + w, y)))
        roofs.append(("p", [(x - 3, y - h), (x + w + 3, y - h), (x + w / 2, y - h - s.r.uniform(8, 14))]))
    keep = [("r", (300, 105, 360, 190)), ("r", (290, 85, 312, 190)), ("r", (350, 85, 372, 190))]
    wm = s.paint(M(*walls, *keep), (0.95, 0.82, 0.6), 0.55)
    s.paint(M(*roofs, ("p", [(286, 85), (316, 85), (301, 55)]), ("p", [(346, 85), (376, 85), (361, 55)])), (0.78, 0.36, 0.26), 0.8)
    s.ink(wm)
    tower = M(("r", (481, 40, 509, 120)), ("p", [(474, 42), (516, 42), (495, 8)]))
    tm = s.paint(tower, (0.85, 0.72, 0.58), 0.8)
    s.paint(M(("p", [(474, 42), (516, 42), (495, 8)])), (0.35, 0.45, 0.65), 0.8)
    s.glow(495, 70, 12, (1, 0.9, 0.5), 0.9)
    s.ink(tm, 3)
    s.ink(M(("p", [(425, 400), (452, 205), (470, 150), (500, 120), (548, 132), (580, 210), (612, 400)])), 2)
    s.paint(s.ridge(355, 30, 70), (0.3, 0.48, 0.3), 0.8)
    s.paint(M(("e", (-30, 290, 90, 400)), ("e", (540, 300, 680, 410)), ("r", (40, 300, 44, 360))), (0.2, 0.38, 0.25), 0.85)


def ch2(s):  # four glowing waystones at dusk
    s.sky([(0, (0.2, 0.17, 0.45)), (200, (0.55, 0.38, 0.62)), (300, (0.97, 0.62, 0.45))], 0.9)
    s.paint(np.clip(1 - yy / 220, 0, 1), (0.15, 0.12, 0.4), 0.7, jag=0.1)
    stars = s.dots(80, 5, 220, 0.8, 2.0) * (1 - yy / 240).clip(0, 1)
    s.mix(blur(stars, 0.7), (1, 0.95, 0.8), 1.4)
    s.paint(s.ridge(270, 50), (0.45, 0.38, 0.62), 0.6)
    s.paint(s.ridge(305, 40, 90), (0.28, 0.32, 0.45), 0.8)
    s.paint(s.ridge(340, 35, 80), (0.14, 0.2, 0.25), 0.9)
    for x, b, h, w in [(110, 310, 120, 20), (240, 330, 165, 25), (390, 318, 135, 22), (520, 340, 175, 26)]:
        ob = M(("p", [(x - w, b), (x - w * 0.7, b - h), (x, b - h - w * 0.9), (x + w * 0.7, b - h), (x + w, b)]))
        om = s.paint(ob, (0.38, 0.38, 0.55), 0.85)
        s.glow(x, b - h * 0.5, 70, (0.6, 1, 0.95), 0.45)
        runes = []
        for i in range(5):
            y = b - h * (0.15 + 0.17 * i)
            runes += [("l", [(x - 6, y), (x + 5, y + s.r.uniform(-5, 5))], 2), ("l", [(x, y - 5), (x + s.r.uniform(-5, 5), y + 4)], 2)]
        s.mix(blur(M(*runes), 0.6), (0.8, 1, 0.95), 1.0)
        s.ink(om, 3)
    s.paint(s.ridge(375, 25, 60), (0.07, 0.12, 0.15), 0.9)


def ch3(s):  # living meadow with the World Tree far away
    s.sky([(0, (0.5, 0.72, 0.95)), (230, (0.95, 0.9, 0.72))], 0.7)
    s.mix(blur(M(*[("e", (x, y, x + w, y + 22)) for x, y, w in [(60, 50, 150), (300, 30, 180), (420, 90, 140), (150, 110, 120)]]), 8), (1, 0.98, 0.93), 0.8)
    s.paint(s.ridge(250, 40), (0.58, 0.72, 0.7), 0.45)
    s.glow(470, 170, 90, (1, 0.9, 0.5), 0.35)
    ops = [("p", [(458, 262), (466, 190), (480, 190), (488, 262)]), ("l", [(470, 200), (430, 170)], 5), ("l", [(476, 200), (520, 168)], 5)]
    canopy = []
    for r in s.r.uniform(18, 42, 28):
        cx, cy = 470 + s.r.normal(0, 40), 165 + s.r.normal(0, 22)
        canopy.append(("e", (cx - r, cy - r * 0.8, cx + r, cy + r * 0.8)))
    tm = s.paint(M(*canopy), (0.92, 0.72, 0.22), 0.65, jag=0.5)
    s.paint(M(*ops), (0.5, 0.38, 0.28), 0.6)
    s.mix(blur(M(("e", (440, 140, 490, 170))), 10), (1, 0.93, 0.6), 0.6)
    s.ink(tm, 2, 0.5)
    s.paint(s.ridge(285, 40, 90), (0.5, 0.72, 0.42), 0.65)
    s.paint(s.ridge(330, 40, 70), (0.32, 0.6, 0.3), 0.75)
    nm = s.paint(s.ridge(368, 30, 60), (0.24, 0.48, 0.25), 0.8)
    s.ink(nm, 2, 0.5)
    for col in [(0.85, 0.2, 0.2), (0.95, 0.8, 0.2), (0.6, 0.4, 0.8), (0.98, 0.95, 0.9)]:
        s.paint(s.dots(55, 300, 395, 1.5, 3.2), col, 0.95, edge=0.5, jag=0.5)
    ops = []
    for _ in range(140):
        x, y = s.r.uniform(0, W), s.r.uniform(300, 400)
        ops.append(("l", [(x, y), (x + s.r.uniform(-4, 4), y - s.r.uniform(6, 13))], 1))
    s.paint(M(*ops), (0.15, 0.35, 0.18), 0.8, jag=0.1)


def ch4(s):  # the Dawn Giant of crystal and stone
    s.sky([(0, (0.38, 0.52, 0.72)), (160, (0.95, 0.65, 0.6)), (290, (1, 0.86, 0.5))])
    s.glow(320, 120, 110, (1, 0.9, 0.55), 0.7)
    s.paint(s.ridge(265, 50), (0.6, 0.6, 0.78), 0.5)
    body = [
        ("r", (283, 215, 315, 305)), ("r", (327, 215, 359, 305)),
        ("p", [(265, 112), (375, 112), (357, 228), (283, 228)]),
        ("e", (248, 95, 305, 145)), ("e", (335, 95, 392, 145)),
        ("p", [(255, 125), (232, 215), (252, 225), (278, 140)]), ("p", [(385, 125), (408, 215), (388, 225), (362, 140)]),
        ("e", (298, 55, 342, 108)), ("r", (236, 205, 258, 235)), ("r", (382, 205, 404, 235)),
    ]
    gm = s.paint(M(*body), (0.22, 0.26, 0.4), 0.92, jag=0.4)
    s.paint(M(("e", (270, 125, 370, 200))), (0.4, 0.4, 0.55), 0.4)
    spikes = []
    for x, y, h, lean in [(262, 98, 55, -14), (285, 90, 40, -6), (378, 98, 55, 14), (355, 90, 40, 6), (308, 56, 45, -8), (320, 52, 58, 0), (333, 56, 42, 8), (320, 150, 28, 0)]:
        spikes.append(("p", [(x - 7, y), (x + 7, y), (x + lean, y - h)]))
    cm = s.paint(M(*spikes), (0.45, 0.88, 0.95), 0.75)
    s.glow(320, 70, 60, (0.7, 1, 1), 0.35)
    s.mix(blur(M(("e", (312, 80, 328, 88))), 2), (1, 0.9, 0.5), 1)
    s.ink(gm, 2.4)
    s.ink(cm, 3)
    s.paint(s.ridge(305, 35, 70), (0.28, 0.3, 0.4), 0.85)
    rk = M(*[("p", [(x, 372), (x + 10, 350 - s.r.uniform(0, 20)), (x + 38, 355), (x + 52, 385)]) for x in (30, 520, 450)])
    s.ink(s.paint(rk, (0.2, 0.2, 0.28), 0.9), 2)
    s.paint(s.ridge(372, 25, 60), (0.12, 0.17, 0.2), 0.9)


def ch5(s):  # three wardens on a ridge, banners
    s.sky([(0, (0.62, 0.62, 0.68)), (200, (0.9, 0.78, 0.55)), (290, (0.98, 0.84, 0.55))], 0.75)
    s.paint(blur(M(*[("e", (x, y, x + 200, y + 40)) for x, y in [(20, 40), (330, 70), (180, 110)]]), 10), (0.45, 0.45, 0.58), 0.5)
    s.paint(s.ridge(235, 40), (0.62, 0.66, 0.8), 0.5)
    s.paint(s.ridge(280, 40, 100), (0.38, 0.44, 0.45), 0.8)
    for x, yb, sc, flag in [(170, 322, 1.0, (0.72, 0.14, 0.14)), (320, 335, 1.3, (0.78, 0.6, 0.15)), (470, 322, 1.0, (0.2, 0.25, 0.6))]:
        u = lambda a, b: (x + a * sc, yb + b * sc)
        fig = [
            ("r", (*u(-9, -50), *u(9, 0))), ("p", [u(-14, -50), u(14, -50), u(10, -120), u(-10, -120)]),
            ("p", [u(-12, -118), u(12, -118), u(26, -52), u(-26, -52)]), ("e", (*u(-9, -142), *u(9, -118))),
            ("p", [u(0, -142), u(-4, -158), u(8, -150), u(6, -140)]),
            ("l", [u(22, 0), u(22, -190)], max(2, int(3 * sc))), ("e", (*u(-30, -112), *u(-14, -76))),
        ]
        fm = s.paint(M(*fig), (0.18, 0.18, 0.26), 0.92, jag=0.2)
        s.ink(fm, 3)
        px, top = x + 22 * sc, yb - 190 * sc
        wave = [(px + t * 38 * sc, top + 4 + 6 * np.sin(t * 5) * sc + t * 4) for t in np.linspace(0, 1, 8)]
        wave2 = [(a, b + 34 * sc) for a, b in reversed(wave)]
        bm = s.paint(M(("p", wave + wave2)), flag, 0.85, jag=0.2)
        s.ink(bm, 3)
    s.paint(s.ridge(362, 30, 60), (0.2, 0.25, 0.22), 0.9)


def ch6(s):  # the four kingdom seals on the horizon
    s.sky([(0, (0.55, 0.7, 0.9)), (200, (0.9, 0.85, 0.75)), (290, (1, 0.9, 0.7))], 0.7)
    s.paint(np.clip((xx - 380) / 260, 0, 1) * np.clip(1 - yy / 330, 0, 1), (0.4, 0.33, 0.5), 0.8, jag=0.1)
    s.glow(90, 200, 100, (1, 0.9, 0.55), 0.5)
    s.paint(s.ridge(278, 15, 90), (0.62, 0.7, 0.8), 0.5)
    city = [("r", (40, 215, 140, 280)), ("e", (60, 160, 120, 230)), ("e", (45, 195, 75, 225)), ("e", (110, 195, 138, 225)),
            ("r", (30, 190, 42, 280)), ("r", (140, 185, 152, 280)), ("p", [(26, 190), (46, 190), (36, 160)]), ("p", [(136, 185), (156, 185), (146, 156)]),
            ("p", [(88, 160), (92, 128), (96, 160)])]
    cm = s.paint(M(*city), (0.96, 0.86, 0.58), 0.6)
    s.paint(M(("e", (60, 160, 120, 230))), (0.95, 0.75, 0.3), 0.5)
    s.ink(cm, 2.4, 0.7)
    cs = []
    for r in s.r.uniform(14, 30, 22):
        cx, cy = 250 + s.r.normal(0, 28), 170 + s.r.normal(0, 14)
        cs.append(("e", (cx - r, cy - r * 0.8, cx + r, cy + r * 0.8)))
    canopy = M(*cs)
    s.paint(M(("p", [(242, 282), (247, 175), (257, 175), (262, 282)])), (0.4, 0.3, 0.25), 0.7)
    s.ink(s.paint(canopy, (0.3, 0.52, 0.32), 0.75, jag=0.5), 2, 0.6)
    s.paint(s.ridge(284, 12, 80), (0.5, 0.6, 0.62), 0.55)
    vol = M(("p", [(335, 288), (392, 178), (450, 178), (520, 288)]))
    s.glow(420, 176, 40, (1, 0.55, 0.15), 0.8)
    vm = s.paint(vol, (0.45, 0.34, 0.32), 0.8)
    s.mix(blur(M(("e", (395, 172, 448, 184))), 3), (1, 0.5, 0.12), 0.9)
    s.paint(M(*[("e", (415 + i * 12 - r, 150 - i * 24 - r, 415 + i * 12 + r, 150 - i * 24 + r)) for i, r in enumerate([16, 22, 28, 36, 44])]), (0.5, 0.48, 0.52), 0.6, jag=0.5)
    s.ink(vm, 2.6)
    sp = []
    for x, h, w in [(555, 190, 10), (578, 140, 8), (598, 215, 12), (620, 150, 9), (538, 120, 7)]:
        sp += [("p", [(x - w, 290), (x - w * 0.6, 290 - h), (x, 290 - h - 40), (x + w * 0.6, 290 - h), (x + w, 290)]), ("p", [(x - w - 5, 290 - h * 0.6), (x - w, 290 - h * 0.6 - 25), (x - w + 4, 290 - h * 0.6)])]
    s.ink(s.paint(M(*sp), (0.17, 0.12, 0.22), 0.92, jag=0.2), 2.6)
    s.paint(s.ridge(298, 12, 70), (0.4, 0.5, 0.4), 0.7)
    s.paint(M(("r", (-20, 325, 700, 420))), (0.38, 0.6, 0.72), 0.65, jag=0.3)
    s.glow(90, 335, 50, (1, 0.95, 0.7), 0.3)
    s.paint(s.ridge(375, 30, 60), (0.34, 0.48, 0.3), 0.85)


SCENES = [ch1, ch2, ch3, ch4, ch5, ch6]

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for i, fn in enumerate(SCENES, 1):
        p = P(1000 + i)
        fn(p)
        p.finish(f"chapter_{i}.png")
    ims = [np.asarray(Image.open(OUT / f"chapter_{i}.png"), np.float32) for i in range(1, 7)]
    for i, a in enumerate(ims, 1):
        assert a.shape == (H, W, 4), (i, a.shape)
        assert Image.open(OUT / f"chapter_{i}.png").mode == "RGBA"
        assert all(a[y, x, 3] < 40 for y in (0, H - 1) for x in (0, W - 1)), f"corner alpha {i}"
        assert a[H // 2, W // 2, 3] > 200, f"centre alpha {i}"
        sd = a[a[..., 3] > 200][:, :3].std()
        assert sd > 18, f"flat {i}: {sd}"
        print(f"chapter_{i}: rgb std {sd:.1f}")
    for i in range(6):
        for j in range(i + 1, 6):
            d = np.abs(ims[i][..., :3] - ims[j][..., :3]).mean()
            assert d > 12, f"{i + 1} vs {j + 1} too similar: {d}"
    print("self-check OK")

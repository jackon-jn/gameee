"""Draws the HUD's line icons (white on transparent) into one sheet: 128 px cells, three to a row.

Original art, so no credit is owed. Run: python3 tools/ui/make_hud_icons.py <out.png>
The uploaded sheet's id and the cell order live in src/client/Icons.luau (Icons.hud).
"""
import math
import sys

from PIL import Image, ImageDraw

S = 512  # drawing size of one cell; shrunk to 128 for smooth edges
W = 26  # line width at that size
WHITE = (255, 255, 255, 255)


class Pen:
    def __init__(self):
        self.image = Image.new("RGBA", (S, S), (255, 255, 255, 0))
        self.draw = ImageDraw.Draw(self.image)

    def line(self, points, width=W, closed=False):
        points = list(points)
        if closed:
            points.append(points[0])
        for a, b in zip(points, points[1:]):
            self.draw.line([a, b], fill=WHITE, width=width)
        for x, y in points:
            r = width / 2
            self.draw.ellipse([x - r, y - r, x + r, y + r], fill=WHITE)

    def arc(self, cx, cy, rx, ry, start, end, width=W):
        steps = 40
        angles = [math.radians(start + (end - start) * i / steps) for i in range(steps + 1)]
        self.line([(cx + rx * math.cos(a), cy + ry * math.sin(a)) for a in angles], width)

    def box(self, x0, y0, x1, y1, radius, width=W):
        self.draw.rounded_rectangle([x0, y0, x1, y1], radius, outline=WHITE, width=width)

    def dot(self, x, y, r):
        self.draw.ellipse([x - r, y - r, x + r, y + r], fill=WHITE)


def satchel(p):
    p.box(82, 176, 430, 436, 44)
    p.arc(256, 176, 92, 100, 180, 360)
    p.line([(94, 196), (150, 300), (362, 300), (418, 196)])
    p.box(222, 272, 290, 350, 14)


def sword(p):
    p.line([(196, 270), (384, 82), (430, 82), (430, 128), (242, 316)], closed=True)
    p.line([(250, 262), (360, 152)], 16)
    p.line([(148, 246), (266, 364)])
    p.line([(200, 312), (112, 400)], 34)
    p.dot(98, 414, 30)


def folded_map(p):
    p.line([(76, 132), (196, 84), (316, 132), (436, 84), (436, 380), (316, 428), (196, 380), (76, 428)], closed=True)
    p.line([(196, 84), (196, 380)], 18)
    p.line([(316, 132), (316, 428)], 18)


def scroll(p):
    p.line([(150, 120), (150, 392)])
    p.line([(370, 120), (370, 330)])
    p.arc(114, 120, 36, 40, 180, 360)
    p.line([(78, 120), (78, 160), (150, 160)])
    p.line([(114, 80), (334, 80)])
    p.arc(334, 120, 36, 40, 270, 360)
    p.line([(150, 392), (186, 432), (400, 432)])
    p.line([(222, 332), (436, 332), (436, 392), (400, 432)])
    p.line([(222, 332), (222, 392), (186, 432)])
    for y in (160, 212, 264):
        p.line([(204, y), (316, y)], 16)


def dots(p):
    for x in (128, 256, 384):
        p.dot(x, 256, 38)


def lantern(p):
    p.arc(256, 116, 62, 60, 180, 360)
    p.line([(170, 140), (342, 140)])
    p.line([(170, 140), (138, 200), (374, 200), (342, 140)])
    p.line([(160, 200), (160, 390)])
    p.line([(352, 200), (352, 390)])
    p.line([(130, 400), (382, 400)], 34)
    p.line([(256, 244), (296, 312), (256, 350), (216, 312)], 20, closed=True)


def compass(p):
    p.arc(256, 256, 176, 176, 0, 360)
    p.line([(336, 176), (286, 286), (176, 336), (226, 226)], 22, closed=True)
    p.dot(256, 256, 16)


def pin(p):
    p.arc(256, 200, 120, 120, 160, 380)
    p.line([(143, 241), (256, 440), (369, 241)])
    p.arc(256, 200, 42, 42, 0, 360, 22)


def dash(p):
    for x in (150, 270):
        p.line([(x, 136), (x + 120, 256), (x, 376)], 34)
    for y, x in ((196, 72), (256, 112), (316, 72)):
        p.line([(x, y), (x + 70, y)], 18)


def wave(p):
    for y in (170, 270, 370):
        p.line([(76 + 360 * i / 60, y - 34 * math.sin(i / 60 * 4 * math.pi)) for i in range(61)])


CELLS = [satchel, sword, folded_map, scroll, dots, lantern, compass, pin, dash, wave]

if __name__ == "__main__":
    sheet = Image.new("RGBA", (384, 512), (255, 255, 255, 0))
    for i, make in enumerate(CELLS):
        pen = Pen()
        make(pen)
        cell = pen.image.resize((128, 128), Image.LANCZOS)
        white = Image.new("RGBA", cell.size, WHITE)  # keep the colour white under soft edges
        white.putalpha(cell.getchannel("A"))
        sheet.paste(white, (i % 3 * 128, i // 3 * 128))
    sheet.save(sys.argv[1])

# Paints the hero stage's rune circle as two layers that turn against each other, white on clear so the game can
# tint them in the bloodline's colour: art/renders/stage_circle_outer.png and stage_circle_inner.png; and the soft
# round glow under the character's feet, stage_glow.png.
# Run: uvx --with pillow python tools/book/paint_circle.py
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE, SS = 1024, 3
OUT = Path(__file__).resolve().parents[2] / "art" / "renders"
N = SIZE * SS
C = N / 2


def layer():
    image = Image.new("L", (N, N), 0)
    return image, ImageDraw.Draw(image)


def ring(draw, radius, width, value=255):
    r, w = radius * C, width * SS
    draw.ellipse((C - r - w / 2, C - r - w / 2, C + r + w / 2, C + r + w / 2), outline=value, width=round(w))


def at(angle, radius):
    return C + math.sin(angle) * radius * C, C - math.cos(angle) * radius * C


def line(draw, a, b, width, value=255):
    draw.line((*a, *b), fill=value, width=round(width * SS))
    for x, y in (a, b):
        r = width * SS / 2
        draw.ellipse((x - r, y - r, x + r, y + r), fill=value)


def glyph(draw, rng, angle, low, high):
    """An invented sign: a stave with two or three twigs, drawn in the ring's own frame."""
    half = 0.022
    span = high - low

    def spot(u, v):  # u across, v up the band
        return at(angle + u * half / ((low + high) / 2), low + span * v)

    side = rng.choice((-1, 1))
    line(draw, spot(0, 0.08), spot(0, 0.92), 3.4)
    for _ in range(rng.choice((2, 2, 3))):
        v = rng.choice((0.2, 0.4, 0.6, 0.8))
        line(draw, spot(0, v), spot(side * 1.1, v + rng.choice((-0.2, 0.0, 0.2))), 3)
        side = -side if rng.random() < 0.6 else side


def save(image, name):
    small = image.resize((SIZE, SIZE), Image.LANCZOS)
    soft = small.filter(ImageFilter.GaussianBlur(9)).point(lambda v: min(255, int(v * 1.3)))
    white = Image.new("RGBA", small.size, (255, 255, 255, 0))
    white.putalpha(ImageChops.lighter(small, soft.point(lambda v: int(v * 0.55))))
    white.save(OUT / name)


def outer():
    image, draw = layer()
    rng = random.Random(156)
    for radius, width in ((0.955, 5), (0.925, 2), (0.775, 2.5), (0.75, 4)):
        ring(draw, radius, width)
    for i in range(28):
        glyph(draw, rng, i / 28 * math.tau, 0.795, 0.905)
    for i in range(112):
        angle = i / 112 * math.tau
        line(draw, at(angle, 0.93), at(angle, 0.95), 1.6, 200)
    for i in range(8):  # small moons on the rim
        x, y = at((i + 0.5) / 8 * math.tau, 0.7)
        r = 0.018 * C
        draw.ellipse((x - r, y - r, x + r, y + r), outline=230, width=round(3 * SS))
    save(image, "stage_circle_outer.png")


def inner():
    image, draw = layer()
    for radius, width in ((0.64, 3.5), (0.615, 1.8), (0.3, 3), (0.275, 1.6)):
        ring(draw, radius, width)
    for turn in (0, 1):  # two squares make the eight-point star
        points = [at((i / 4 + turn / 8) * math.tau, 0.615) for i in range(4)]
        for i in range(4):
            line(draw, points[i], points[(i + 1) % 4], 2.6)
    for i in range(8):
        angle = i / 8 * math.tau
        line(draw, at(angle, 0.3), at(angle, 0.435), 2, 220)
        x, y = at(angle + math.tau / 16, 0.52)
        r = 0.012 * C
        draw.ellipse((x - r, y - r, x + r, y + r), fill=230)
    save(image, "stage_circle_inner.png")


def glow():
    size = 256
    image = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    fall = Image.radial_gradient("L").resize((size, size))  # 0 in the middle, 255 at the corners
    image.putalpha(fall.point(lambda v: int(255 * max(0.0, 1 - v / 180) ** 2)))
    image.save(OUT / "stage_glow.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    outer()
    inner()
    glow()

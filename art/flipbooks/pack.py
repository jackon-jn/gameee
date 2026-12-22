"""Packs the cel flipbooks in this folder into src/client/AbilityFx/Books/Frames.luau.

    python3 art/flipbooks/pack.py        (needs ffmpeg and Python 3.14 or newer)

The pictures were drawn by our own Blender script (white and grey on transparent, hard bands). Each kept frame is
reduced to five levels (0 clear, 1 dark edge, 2, 3, 4 white heart), run-length coded, zstd packed and written as
base64 text, so the game needs no uploaded picture. Books/init.luau unpacks and colours them.
"""
import base64
import subprocess
from compression import zstd
from pathlib import Path

HERE = Path(__file__).parent
OUT = HERE.parents[1] / "src/client/AbilityFx/Books/Frames.luau"

# name: file, columns and rows of the sheet, kept frames, columns and rows of the packed sheet, one-shot or loop
def spread(first, last, n):
    return [round(first + (last - first) * i / (n - 1)) for i in range(n)]

BOOKS = {
    "flame": ("flame_loop", 8, 8, range(0, 64, 4), 4, 4, True),
    "burst": ("fire_burst", 8, 8, spread(3, 55, 16), 4, 4, False),
    "smoke": ("smoke_toon", 8, 8, spread(2, 54, 16), 4, 4, False),
    "wave": ("shockwave", 8, 8, spread(1, 52, 16), 4, 4, False),
    "column": ("fire_column_loop", 8, 4, range(0, 32, 4), 4, 2, True),
    "slash": ("slash_arc", 8, 8, spread(9, 51, 16), 4, 4, False),
    "spark": ("spark_burst", 8, 8, spread(1, 54, 16), 4, 4, False),
}

LEVEL = [0] * 256  # brightness to level
for v in range(256):
    LEVEL[v] = 1 if v < 120 else 2 if v < 175 else 3 if v < 232 else 4


def levels(path):
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-f", "rawvideo", "-pix_fmt", "rgba", "-"],
        capture_output=True, check=True).stdout
    bright, alpha = raw[0::4], raw[3::4]
    return bytes(LEVEL[b] if a > 127 else 0 for b, a in zip(bright, alpha))


def pack(name):
    file, cols, rows, frames, _, _, _ = BOOKS[name]
    grid = levels(HERE / f"{file}.png")
    wide, high = 2048 // cols, 2048 // rows
    out = bytearray()
    for f in frames:
        x0, y0 = f % cols * wide, f // cols * high
        cell = b"".join(grid[(y0 + y) * 2048 + x0:(y0 + y) * 2048 + x0 + wide] for y in range(high))
        i, n = 0, 0
        while i < len(cell):  # one byte a run: length - 1 in the high five bits, level in the low three
            j = i
            while j < len(cell) and cell[j] == cell[i] and j - i < 32:
                j += 1
            out.append((j - i - 1) << 3 | cell[i])
            n += j - i
            i = j
        assert n == wide * high
    return base64.b64encode(zstd.compress(bytes(out), 19)).decode(), wide, high


lines = ["-- Made by art/flipbooks/pack.py; do not edit.", "--!strict", "-- stylua: ignore start", "return {"]
for name, (_, _, _, frames, cols, rows, loop) in BOOKS.items():
    text, wide, high = pack(name)
    print(name, len(frames), "frames", len(text) // 1024, "KB")
    lines.append(f'\t{name} = {{ wide = {wide}, high = {high}, cols = {cols}, rows = {rows}, '
                 f'loop = {str(loop).lower()}, data = "{text}" }},')
lines += ["}", "-- stylua: ignore end", ""]
OUT.parent.mkdir(exist_ok=True)
OUT.write_text("\n".join(lines))
print(OUT.stat().st_size // 1024, "KB in all")

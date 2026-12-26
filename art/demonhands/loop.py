"""Makes a breathing loop of a generated motion: the frames from A to B run forward and back again, slow at both ends.

    python3 art/demonhands/loop.py <in.bvh> <out.bvh> <first frame> <last frame> <frames of the loop>
"""
import math
import sys

source, target, first, last, count = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:6])
lines = open(source).read().split("\n")
start = next(i for i, line in enumerate(lines) if line.startswith("Frame Time")) + 1
rows = [list(map(float, line.split())) for line in lines[start:] if line.strip()]


def between(a, b, t):
    return [x + ((y - x + 180) % 360 - 180 if i > 2 else y - x) * t for i, (x, y) in enumerate(zip(a, b))]


out = []
for i in range(count + 1):
    at = first + (last - first) * (0.5 - 0.5 * math.cos(2 * math.pi * i / count))
    low = min(int(at), len(rows) - 2)
    out.append(" ".join(f"{v:.5f}" for v in between(rows[low], rows[low + 1], at - low)))
lines[start - 2] = f"Frames: {len(out)}"
open(target, "w").write("\n".join(lines[:start] + out) + "\n")

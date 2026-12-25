"""The gauntlets are worn, not held: gives every clip a grip that never turns, and prints where both fists go.

    $PY -I art/demonhands/fix.py <Motion.luau> [Clips.luau]      (any Python with numpy; run after retarget.py and style_solve)
"""
import re
import sys

import numpy as np

path = sys.argv[1]
text = open(path).read()


def matrix(row):
    m = np.eye(4)
    a = np.linalg.norm(row[4:7])
    if a > 1e-9:
        x, y, z = row[4:7] / a
        k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
        m[:3, :3] += np.sin(a) * k + (1 - np.cos(a)) * k @ k
    m[:3, 3] = row[1:4]
    return m


def fixed(match):
    length = re.search(r"length = ([\d.]+)", match.group(1)).group(1)
    row = "\t\t\t\t{}, 0, 0, 0, -3.1416, 0, 0,\n"
    return match.group(1) + "\t\t\tGrip = {\n" + row.format(0) + row.format(length) + "\t\t\t},"


text = re.sub(r"(^\t\w+ = \{\n\t\tlength = (?:(?!^\t\},).)*?)^\t\t\tGrip = \{\n.*?^\t\t\t\},", fixed, text, flags=re.S | re.M)


def lowered(rows, side):
    """The guard of the source clip holds bare fists to the cheeks; big gauntlets need room before the face."""
    down, out = (np.radians(10), np.radians(-10)) if side > 0 else (np.radians(-15), np.radians(9))
    turn = matrix(np.array([0, 0, 0, 0, 0, out, 0])) @ matrix(np.array([0, 0, 0, 0, down, 0, 0]))
    lines = []
    for line in rows.strip().splitlines():
        row = np.array([float(x) for x in line.strip(" \t,").split(",")])
        if side > 0:
            row[3] *= 0.1  # the source pulls this shoulder far back
        m = (turn @ matrix(np.r_[0, 0, 0, 0, row[4:7]]))[:3, :3]
        angle = np.arccos(np.clip((np.trace(m) - 1) / 2, -1, 1))
        axis = np.array([m[2, 1] - m[1, 2], m[0, 2] - m[2, 0], m[1, 0] - m[0, 1]]) / (2 * np.sin(angle))
        lines.append("\t\t\t\t" + ", ".join(f"{x:.4g}" for x in [*row[:4], *(axis * angle)]) + ",\n")
    return "".join(lines)


block = re.search(r"^\tDemonHandsBlock = \{\n.*?^\t\},", text, re.S | re.M)
if "-- gauntlets lowered" not in block.group(0):
    body = block.group(0).replace("loop = false,", "loop = false, -- gauntlets lowered (fix.py)", 1)
    for joint, side in (("RightShoulder", 1), ("LeftShoulder", -1)):
        body = re.sub(r"(^\t\t\t" + joint + r" = \{\n)(.*?)(^\t\t\t\},)",
                      lambda m, side=side: m[1] + lowered(m[2], side) + m[3], body, flags=re.S | re.M)
    text = text.replace(block.group(0), body)
open(path, "w").write(text)
if len(sys.argv) > 2:  # the fifth number of a pose row is the wrist: 90 degrees lays the piece along the arm
    clips = open(sys.argv[2]).read()
    clips = re.sub(r"(idle|run) = \{ ([^,]+), ([^,]+), ([^,]+), [^,]+,", r"\1 = { \2, \3, \4, 90,", clips)
    clips = re.sub(r"^(\t+)\{ ([^,]+), ([^,]+), ([^,]+), ([^,]+), [^,]+,(?=(?: [^,]+,?){10} \},$)", r"\1{ \2, \3, \4, \5, 90,", clips, flags=re.M)
    open(sys.argv[2], "w").write(clips)


def at(track, t):
    return matrix(np.array([np.interp(t, track[:, 0], track[:, i]) for i in range(7)]))


def move(*p):
    m = np.eye(4)
    m[:3, 3] = p
    return m


for name, length, body in re.findall(r"^\t(\w+) = \{\n\t\tlength = ([\d.]+),(.*?)^\t\},", text, re.S | re.M):
    tracks = {j: np.array([float(x) for x in re.findall(r"-?[\d.]+", rows)]).reshape(-1, 7)
              for j, rows in re.findall(r"^\t\t\t(\w+) = \{\n(.*?)^\t\t\t\},", body, re.S | re.M)}
    print(name, length)
    for side, s in (("Right", 1), ("Left", -1)):
        points = []
        for t in np.arange(0, float(length), 0.05):
            m = at(tracks["Root"], t) @ move(s, 0.5, 0) @ at(tracks[side + "Shoulder"], t) @ move(s * 0.5, -0.5, 0)
            points.append((m @ np.array([0, -1.2, 0, 1]))[:3])
        points = np.array(points)
        print(" ", side[0], "ahead", " ".join(f"{-p[2]:.1f}" for p in points), "| up", " ".join(f"{p[1]:.1f}" for p in points))

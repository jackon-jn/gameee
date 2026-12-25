"""The gauntlets are worn, not held: gives every clip a grip that never turns, and prints where both fists go.

    $PY -I art/demonhands/fix.py <Motion.luau> [Clips.luau]      (any Python with numpy; run after retarget.py and style_solve)
"""
import re
import sys

import numpy as np

path = sys.argv[1]
text = open(path).read()


def fixed(match):
    length = re.search(r"length = ([\d.]+)", match.group(1)).group(1)
    row = "\t\t\t\t{}, 0, 0, 0, -3.1416, 0, 0,\n"
    return match.group(1) + "\t\t\tGrip = {\n" + row.format(0) + row.format(length) + "\t\t\t},"


text = re.sub(r"(^\t\w+ = \{\n\t\tlength = (?:(?!^\t\},).)*?)^\t\t\tGrip = \{\n.*?^\t\t\t\},", fixed, text, flags=re.S | re.M)
open(path, "w").write(text)
if len(sys.argv) > 2:  # the fifth number of a pose row is the wrist: 90 degrees lays the piece along the arm
    clips = open(sys.argv[2]).read()
    clips = re.sub(r"(idle|run) = \{ ([^,]+), ([^,]+), ([^,]+), [^,]+,", r"\1 = { \2, \3, \4, 90,", clips)
    clips = re.sub(r"^(\t+)\{ ([^,]+), ([^,]+), ([^,]+), ([^,]+), [^,]+,(?=(?: [^,]+,?){10} \},$)", r"\1{ \2, \3, \4, \5, 90,", clips, flags=re.M)
    open(sys.argv[2], "w").write(clips)


def matrix(row):
    m = np.eye(4)
    a = np.linalg.norm(row[4:7])
    if a > 1e-9:
        x, y, z = row[4:7] / a
        k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
        m[:3, :3] += np.sin(a) * k + (1 - np.cos(a)) * k @ k
    m[:3, 3] = row[1:4]
    return m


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

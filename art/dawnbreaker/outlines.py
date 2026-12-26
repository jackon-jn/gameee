"""Outlines of the Dawnbreaker, as points in the space of the drawing (x to the right, y down, the tip on top).

A point is (x, y) or (x, y, 1) for a sharp corner; between two corners the line is one smooth curve.
paint.py and build.py both read this file, so the skin and the mesh cannot drift apart.
The design follows Riot's Dawnbringer Riven (docs/CREDITS.md): swap it before a public release.
"""
import math

SCALE = 0.0046  # studs for one unit of the drawing
HAND = (322, 1380)  # where the upper hand holds


def at(x, y):
    """Drawing to studs: x to the right, z along the blade."""
    return (x - HAND[0]) * SCALE, (HAND[1] - y) * SCALE


def smooth(points, step=3.0):
    """Closed line through the points: curves between the sharp corners."""
    first = next((i for i, p in enumerate(points) if len(p) > 2), 0)
    points = points[first:] + points[:first]
    runs, run = [], [points[0]]
    for p in points[1:] + points[:1]:
        run.append(p)
        if len(p) > 2:
            runs.append(run)
            run = [p]
    if len(run) > 1:
        runs.append(run)
    line = []
    for run in runs:
        run = [(p[0], p[1]) for p in run]
        for i in range(len(run) - 1):
            b, c = run[i], run[i + 1]
            a = run[i - 1] if i else (2 * b[0] - c[0], 2 * b[1] - c[1])
            d = run[i + 2] if i + 2 < len(run) else (2 * c[0] - b[0], 2 * c[1] - b[1])
            n = max(1, int(math.dist(b, c) / step))
            for k in range(n):
                line.append(knot(a, b, c, d, k / n) if len(run) > 2 else (b[0] + (c[0] - b[0]) * k / n, b[1] + (c[1] - b[1]) * k / n))
    return line


def knot(a, b, c, d, t):
    """Centripetal Catmull-Rom between b and c."""
    ta = 0.0
    tb = ta + max(math.dist(a, b), 1e-6) ** 0.5
    tc = tb + max(math.dist(b, c), 1e-6) ** 0.5
    td = tc + max(math.dist(c, d), 1e-6) ** 0.5
    t = tb + (tc - tb) * t
    out = []
    for i in (0, 1):
        p = (tb - t) / (tb - ta) * a[i] + (t - ta) / (tb - ta) * b[i]
        q = (tc - t) / (tc - tb) * b[i] + (t - tb) / (tc - tb) * c[i]
        r = (td - t) / (td - tc) * c[i] + (t - tc) / (td - tc) * d[i]
        u = (tc - t) / (tc - ta) * p + (t - ta) / (tc - ta) * q
        v = (td - t) / (td - tb) * q + (t - tb) / (td - tb) * r
        out.append((tc - t) / (tc - tb) * u + (t - tb) / (tc - tb) * v)
    return tuple(out)


def oval(cx, cy, long, short, lean, n=120):
    """A leaning oval; lean in degrees, clockwise on the drawing."""
    c, s = math.cos(math.radians(lean)), math.sin(math.radians(lean))
    turn = [i / n * math.tau for i in range(n)]
    return [(cx + long * math.cos(a) * c - short * math.sin(a) * s, cy + long * math.cos(a) * s + short * math.sin(a) * c) for a in turn]


# ---- the whole blade of light, thorns included
BLADE = smooth([
    (322, 60, 1), (352, 140), (372, 190), (402, 300), (414, 400), (421, 500), (432, 600), (455, 700), (472, 800), (492, 890),
    (524, 985, 1), (478, 962), (462, 985, 1), (470, 1012), (498, 1052, 1), (440, 1046), (330, 1075), (200, 1040),
    (166, 985), (148, 915), (120, 872), (66, 846, 1), (124, 838), (150, 800, 1), (128, 768), (62, 738, 1),
    (112, 706), (143, 640), (162, 540), (170, 470), (178, 385), (196, 275), (224, 188), (272, 112),
])
# ---- the steel heart of the blade: a fork with a slot of light
FORK = smooth([
    (322, 140, 1), (352, 200), (366, 290), (371, 400), (377, 590), (383, 745), (404, 832, 1), (372, 866), (350, 905), (346, 985, 1),
    (298, 985, 1), (298, 905), (286, 858), (250, 748, 1), (270, 690), (282, 500), (291, 300), (302, 195),
])
SLOT = smooth([(337, 215, 1), (351, 300), (355, 450), (359, 640), (363, 740), (344, 790), (325, 742), (323, 640), (322, 450), (326, 300)])
# ---- where the light broke: the lines between the pieces
CRACKS = [
    [(100, 560), (176, 548), (214, 596), (252, 520), (290, 566), (318, 474), (352, 530), (384, 452), (412, 492), (470, 430)],  # above it the pieces float
    [(214, 596), (222, 470), (262, 410), (318, 474)],
    [(120, 396), (222, 470)],
    [(262, 410), (296, 330), (352, 392), (384, 452)],
    [(352, 392), (460, 330)],
    [(150, 300), (228, 318), (262, 410)],
    [(228, 318), (268, 214), (296, 330)],
    [(268, 214), (330, 226), (430, 190)],
    [(330, 226), (352, 392)],
]

# ---- the ring guard, its hole, its horns
RING = oval(320, 1092, 194, 152, 34, 360)
HOLE = oval(303, 1078, 118, 77, 38)
GAP = [(146, 1158), (232, 1118), (222, 1140), (244, 1152), (168, 1200)]  # the ring is broken here too
CLASPS = [  # gold plates that hold the ring together: angle on RING, half width
    (18, 9), (96, 8), (198, 9), (262, 8),
]


def clasp(turn, half):
    """A plate across the ring, wider on its outer side."""
    import numpy as np
    a = np.array(RING)
    b = np.array([[318 + (x - 318) * 0.6, 1088 + (y - 1088) * 0.6] for x, y in RING])
    p = lambda line, k: line[int(turn + k) % 360]
    out, inn = (a - (320, 1092)) * 1.035 + (320, 1092), b
    return [(*p(out, -half), 1), (*(p(a, 0) + (p(a, 0) - (320, 1092)) * 0.075), 1), (*p(out, half), 1), (*p(inn, half * 0.8), 1), (*p(inn, -half * 0.8), 1)]
HORN_LEFT = smooth([(66, 968, 1), (108, 984), (150, 990), (196, 972, 1), (226, 1040, 1), (178, 1082, 1), (152, 1050), (112, 1010)])
HORN_RIGHT = smooth([(552, 1244, 1), (512, 1184), (478, 1140), (462, 1106, 1), (420, 1150, 1), (404, 1216, 1), (446, 1224), (496, 1226)])
SPUR = smooth([(176, 902, 1), (206, 926), (236, 936), (262, 922, 1), (250, 978, 1), (196, 982, 1), (188, 944)])
TOOTH = smooth([(286, 960, 1), (358, 960, 1), (350, 1006), (324, 1062, 1), (296, 1006)])  # steel fang that comes down into the ring
FOOT = smooth([(286, 1206, 1), (296, 1158), (316, 1132, 1), (338, 1146, 1), (358, 1132, 1), (374, 1164), (388, 1206, 1)])  # and the steel that rises to meet it
SUN = [(300, 1072), (324, 1066), (352, 1086), (366, 1112), (352, 1128), (326, 1124), (300, 1106), (288, 1086)]  # the light caught in the ring

# ---- grip and pommel
COLLAR = smooth([(284, 1240, 1), (322, 1224), (364, 1240, 1), (356, 1282), (342, 1304, 1), (322, 1314), (302, 1304, 1), (290, 1282)])
GRIP = smooth([(299, 1280, 1), (345, 1280, 1), (348, 1360), (343, 1440), (345, 1560, 1), (299, 1560, 1), (301, 1440), (296, 1360)])
POMMEL = smooth([
    (322, 1536), (288, 1520, 1), (290, 1552), (262, 1580), (216, 1586, 1), (258, 1606), (294, 1608, 1), (300, 1660), (322, 1722, 1),
    (342, 1660), (348, 1604, 1), (374, 1634), (396, 1706, 1), (408, 1650), (390, 1598), (356, 1560), (346, 1522, 1),
])

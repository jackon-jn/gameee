"""The shapes of the soul sword, traced from the picture the user chose, as lines of (x, z) points in studs.
The hand holds it at (0, 0); z runs to the tip, x across. Used by paint.py (pictures) and build.py (mesh).
The numbers are (along, across) in pixels of the straightened picture: across 590 is the middle of the sword."""
import math
import numpy as np

SCALE = 360  # pixels of the picture in one stud
FRONT, REAR = .5, -.5  # the free grip between guard and pommel, longer than in the picture: a hand is 1 stud wide
TIP = 5.75


def at(u, v):
    x = (590 - v)/SCALE
    # the pommel is half as wide as in the picture (the user swapped the sizes of the two winged pieces)
    x -= math.copysign(max(abs(x) - .12, 0), x)*.54*min(max(u - 640, 0)/140, 1)
    if u >= 803:
        return x, REAR - (u - 803)/SCALE*.6
    if u >= 575:
        return x, FRONT + (REAR - FRONT)*(u - 575)/228
    z = FRONT + (575 - u)/SCALE
    if u < 60:  # the long blade beyond the barbs, a little shorter than the picture
        z0 = FRONT + 515/SCALE
        z = z0 + (60 - u)/1510*(TIP - z0)
    return x, z


def wing(p):
    """Spreads a point of the guard into the big pair of wings that sweeps up beside the blade."""
    x, z = p
    k = min(max(abs(x) - .2, 0)/.4, 1)
    out = max(abs(x) - .2, 0)
    return x*(1 + k), .62 + (z - .62)*(1 + .5*k) + .75*out*out


def curve(points, step=6):
    """A smooth line through the points (centripetal Catmull-Rom)."""
    P = [np.array(p, float) for p in points]
    P = [2*P[0] - P[1], *P, 2*P[-1] - P[-2]]
    out = [tuple(P[1])]
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        t1 = math.dist(a, b)**.5
        t2 = t1 + math.dist(b, c)**.5
        t3 = t2 + math.dist(c, d)**.5
        n = max(1, math.ceil(math.dist(b, c)/step))
        for i in range(1, n + 1):
            t = t1 + (t2 - t1)*i/n
            A, B, C = (a*(t1-t) + b*t)/t1, (b*(t2-t) + c*(t-t1))/(t2-t1), (c*(t3-t) + d*(t-t2))/(t3-t2)
            D, E = (A*(t2-t) + B*t)/t2, (B*(t3-t) + C*(t-t1))/(t3-t1)
            out.append(tuple((D*(t2-t) + E*(t-t1))/(t2-t1)))
    return out


def shape(*parts):
    """A closed outline from smooth lines; a corner stands where one ends and the next begins."""
    line = []
    for p in parts:
        line += curve(p)[:-1]
    P = [at(*p) for p in line]
    area = sum(a[0]*b[1] - b[0]*a[1] for a, b in zip(P, P[1:] + P[:1]))
    return P if area > 0 else P[::-1]


def line(*points):
    return [at(*p) for p in curve(points)]


down = lambda pts: [(u, 1180 - v) for u, v in pts]  # the other side of the middle
b = lambda x, h: (x - 1100, 590 - h)  # a point of the blade, h pixels off the middle

BLADE = shape(
    [(480, 552), (430, 540), (410, 535), (390, 515), (372, 492)],
    [(372, 492), (345, 530), (310, 545), (265, 535), (235, 510), (215, 475), (205, 445)],
    [(205, 445), (180, 466), (150, 480), (110, 488), (60, 494), b(1000, 87), b(860, 80), b(720, 73), b(660, 70)],
    [b(660, 70), b(640, 64), b(610, 52)],
    [b(610, 52), b(400, 45), b(200, 40), b(60, 34), b(-90, 27), b(-210, 18), b(-350, 0)],
    [b(-350, 0), b(-210, -18), b(-90, -27), b(60, -34), b(200, -38), b(400, -44), b(610, -52)],
    [b(610, -52), b(640, -62), b(670, -73)],
    [b(670, -73), b(720, -76), b(860, -81), b(1000, -90), (60, 688), (90, 700), (125, 716), (160, 735), (188, 757)],
    [(188, 757), (193, 730), (205, 700), (230, 668), (270, 652), (310, 662), (335, 690), (350, 718)],
    [(350, 718), (368, 690), (385, 675), (405, 655), (430, 645), (480, 628)],
    [(480, 628), (480, 552)],
)
GUARD = shape(
    [(560, 555), (530, 548), (504, 530), (498, 495)],
    [(498, 495), (519, 466)],
    [(519, 466), (506, 455), (499, 420), (502, 388), (518, 367), (545, 360), (571, 368)],
    [(571, 368), (548, 337), (515, 324), (485, 330), (463, 350)],
    [(463, 350), (440, 330), (400, 318), (330, 318)],
    [(330, 318), (350, 345), (376, 368)],
    [(376, 368), (400, 358), (428, 362)],
    [(428, 362), (405, 372), (388, 402)],
    [(388, 402), (412, 396), (432, 407), (440, 430), (440, 500), (433, 530), (400, 550)],
    [(400, 550), (350, 590), (400, 632)],
    [(400, 632), (430, 655), (437, 690), (437, 740), (430, 780), (410, 797), (379, 796)],
    [(379, 796), (388, 820), (412, 832)],
    [(412, 832), (365, 836), (330, 858), (307, 884)],
    [(307, 884), (360, 892), (415, 884), (458, 857)],
    [(458, 857), (475, 876), (500, 884), (535, 873), (569, 833)],
    [(569, 833), (540, 838), (515, 825), (497, 790), (495, 750), (518, 712)],
    [(518, 712), (493, 702)],
    [(493, 702), (490, 680), (504, 650), (530, 634), (560, 626)],
    [(560, 626), (560, 555)],
)
GUARD = [wing(p) for p in GUARD]
DIAMOND = shape([(385, 590), (470, 540)], [(470, 540), (590, 591)], [(590, 591), (460, 648)], [(460, 648), (385, 590)])
GEM = shape([(258, 589), (348, 560)], [(348, 560), (392, 589)], [(392, 589), (350, 636)], [(350, 636), (258, 589)])
ARM = [  # the upper half of the pommel, from its front hook to the tail
    [(840, 590), (832, 560), (803, 525)],
    [(803, 525), (850, 536), (888, 524), (911, 495), (917, 450), (912, 400), (895, 362), (863, 312)],
    [(863, 312), (895, 340), (926, 370)],
    [(926, 370), (928, 300), (918, 242), (885, 218)],
    [(885, 218), (893, 203)],
    [(893, 203), (882, 186), (850, 174), (800, 178)],
    [(800, 178), (830, 115), (880, 60), (940, 22), (1010, 8), (1080, 28), (1135, 70), (1175, 112)],
    [(1175, 112), (1120, 118), (1075, 140), (1048, 182)],
    [(1048, 182), (1052, 223)],
    [(1052, 223), (1018, 236), (998, 265), (989, 310), (985, 380), (988, 420), (1022, 477)],
    [(1022, 477), (1003, 470)],
    [(1003, 470), (1006, 505), (1026, 535), (1060, 547), (1130, 553), (1245, 590)],
]
POMMEL = shape(*ARM, *[down(p[::-1]) for p in ARM[::-1]])
ROOT, END, WIDE = at(803, 0)[1], at(1245, 0)[1], at(0, 8)[0]

if __name__ == "__main__":
    for n, s in dict(BLADE=BLADE, GUARD=GUARD, DIAMOND=DIAMOND, POMMEL=POMMEL).items():
        P = np.array(s)
        print(n, len(P), P.min(0).round(2), P.max(0).round(2))

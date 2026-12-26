"""The outlines of Heaven's Harp in studs: x to the archer (string side), z up, the middle of the grip at (0, 0).
From the side it is a bow, from behind it is a lyre: every wing plate exists twice and the two halves open like a V."""
import math

TILT, SCALE = math.radians(12), .0058


def at(x, y):
    """A point of the drawing (enlarged 3 times), turned so that the strings stand upright."""
    x, z = (110 + x/3 - 197)*SCALE, (520 - 90 - y/3)*SCALE
    return x*math.cos(TILT) - z*math.sin(TILT), z*math.cos(TILT) + x*math.sin(TILT)


def trace(*p):
    return [at(*q) for q in p]


def curve(points, step=.04):
    """A smooth line through the points."""
    out = []; P = [points[0], *points, points[-1]]
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        n = max(2, int(math.dist(b, c)/step))
        for i in range(n):
            t = i/n
            out.append(tuple(.5*(2*b[k] + (c[k] - a[k])*t + (2*a[k] - 5*b[k] + 4*c[k] - d[k])*t*t + (3*b[k] - a[k] - 3*c[k] + d[k])*t**3) for k in range(len(b))))
    return out + [tuple(points[-1])]


HUB = at(210, 710)

# One wing: plates from the top one down. (outline, half thickness, how far it lies outside, grooves)
WING = [
    (trace((250, 640), (330, 590), (450, 530), (700, 402), (1040, 225), (962, 368), (838, 418), (780, 436), (640, 500), (604, 520), (596, 552), (450, 612), (446, 640), (330, 664), (290, 690)),
     .05, .03, [trace((470, 560), (800, 398), (930, 338)), trace((880, 345), (905, 372))]),
    (trace((320, 672), (452, 646), (455, 618), (602, 560), (612, 528), (790, 446), (838, 424), (770, 530), (690, 560), (590, 606), (500, 650), (455, 684), (330, 704)),
     .045, 0., [trace((470, 636), (625, 566), (636, 540), (770, 480)), trace((360, 680), (440, 662))]),
    (trace((330, 712), (460, 692), (505, 658), (596, 614), (770, 538), (716, 618), (600, 652), (560, 690), (520, 700), (505, 722), (400, 742), (345, 738)),
     .04, .03, [trace((420, 716), (520, 676), (690, 604))]),
    (trace((340, 746), (410, 750), (520, 728), (612, 658), (545, 742), (474, 762), (446, 800), (400, 792), (345, 768)),
     .04, 0., [trace((400, 768), (470, 746), (540, 716))]),
    (trace((330, 776), (392, 800), (498, 838), (436, 884), (372, 846), (352, 890), (318, 850)),
     .036, .03, [trace((350, 806), (440, 850))]),
    (trace((262, 862), (300, 846), (318, 872), (366, 922), (296, 1030), (272, 940)),
     .036, 0., [trace((292, 876), (302, 930), (300, 990))]),
]
BIG = 1.16
grow = lambda p: (HUB[0] + (p[0] - HUB[0])*BIG, HUB[1] + (p[1] - HUB[1])*BIG)
WING = [([grow(p) for p in line], half*1.1, lie, [[grow(p) for p in g] for g in grooves]) for line, half, lie, grooves in WING]
# where the four outer strings are tied (two on each wing) and the middle one
PINS = [grow(at(596, 660)), grow(at(470, 800))]
MIDDLE_PIN = at(330, 905)

# The hood that sweeps up over the hub: three folds, each on top of the one before
HOOD = [
    curve(trace((112, 748), (112, 650), (190, 545), (300, 432), (392, 262))) + curve(trace((392, 262), (392, 380), (335, 510), (262, 596), (180, 640), (112, 748)))[1:],
    curve(trace((116, 742), (138, 655), (232, 590), (322, 512), (356, 440))) + curve(trace((356, 440), (344, 520), (290, 588), (214, 622), (156, 668), (116, 742)))[1:],
    curve(trace((120, 742), (160, 670), (240, 620), (318, 566))) + curve(trace((318, 566), (276, 616), (210, 640), (166, 684), (120, 742)))[1:],
]
HORN = trace((26, 628), (74, 588), (92, 604), (134, 612), (150, 640), (128, 700), (96, 660), (44, 646))

# The bars of glass over the hub, like the pipes of an organ: root, tip, half width, the floating lengths
def ray(angle, near, far):
    a = math.radians(angle); return [(HUB[0] + r*math.cos(a), HUB[1] + r*math.sin(a)) for r in (near, far)]


GLASS = [(*ray(104, .56, 1.1), .046, [(0, .6), (.7, 1)]), (*ray(90, .62, 1.5), .06, [(0, .5), (.57, .8), (.87, 1)]),
         (*ray(75, .56, 1.34), .052, [(0, .56), (.63, .85), (.92, 1)]), (*ray(61, .54, 1.08), .044, [(0, .6), (.7, 1)])]

# The spine from the hub through the hand to the lower joint: x, z, half width, half depth
SPINE = [(HUB[0] + .02, HUB[1] - .1, .15, .11), (-.3, .84, .15, .11), (-.2, .66, .1, .09), (-.05, .5, .08, .08), (0, .3, .08, .08), (0, 0, .088, .088), (0, -.3, .08, .08), (-.03, -.5, .08, .08), (-.08, -.68, .1, .09), (-.06, -.95, .09, .07)]

# The lower limb, also twice
LOW = [
    ([(-.2, -.62), (-.02, -.6), (.05, -.84), (.1, -1.1), (.24, -1.32), (.3, -1.6), (.12, -1.46), (.06, -1.52), (-.02, -1.32), (-.08, -1.34), (-.14, -1.02)],
     .045, .0, [[(-.08, -.74), (-.03, -1.02), (.05, -1.24), (.16, -1.42)]]),
    ([(.12, -1.1), (.34, -1.16), (.52, -1.08), (.46, -1.3), (.42, -1.62), (.36, -2.06), (.26, -1.78), (.26, -1.34)],
     .042, .03, [[(.3, -1.26), (.36, -1.3), (.36, -1.6), (.34, -1.8)], [(.36, -1.3), (.44, -1.22)]]),
]
KEEL = curve([(-.16, -.66), (-.3, -.86), (-.42, -1.12)]) + curve([(-.42, -1.12), (-.24, -1.12), (-.1, -1.28)])[1:] + [(-.06, -1.0), (-.06, -.7)]
LOW_PINS = [(.5, -1.07), (.3, -1.14)]
LOW_MIDDLE = (.08, -1.06)
LOW_GLASS = [((.42, -1.78), (.5, -2.62), .05, [(0, .6), (.68, 1)]), ((.55, -1.5), (.68, -2.3), .044, [(0, .55), (.64, 1)]), ((.29, -1.92), (.3, -2.4), .036, [(0, 1)])]

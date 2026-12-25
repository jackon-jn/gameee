# The shapes of the sound: read by build.py. All of them are solid, and every line runs out to a point.
def strand(piece, path, thick, mat=CYAN, around=4):
    """A line that is thickest in its middle and pointed at both ends."""
    tube(piece, path, lambda q: max(thick*math.sin(math.pi*q)**.6, .0015), mat, around)


def belly(piece="Belly", n=7):
    """One belly of a standing wave, 1 long (y) and 1 wide: strings that part at one node and meet again at the next."""
    for k in range(n):
        a = 2*math.pi*k/n; wide = .5 if k % 2 == 0 else .3
        strand(piece, [(math.sin(math.pi*q)*wide*math.cos(a + .9*(q - .5)), q - .5, math.sin(math.pi*q)*wide*math.sin(a + .9*(q - .5))) for q in np.linspace(0, 1, 13)], .05 if k % 2 == 0 else .03)


def fork(piece="Fork"):
    """The head of a shot: a tuning fork of glass that flies with its two points ahead (+y), 1 long."""
    for s in (-1, 1):
        line = [(0, -.5), (s*.03, -.3), (s*.13, -.12), (s*.2, .08), (s*.17, .3), (s*.07, .62)]; path = S.curve(line, .08); vs = []; m = len(path); uv = []
        for i, (x, y) in enumerate(path):
            q = i/(m - 1); w = max(.075*math.sin(math.pi*min(q*1.05 + .08, 1))**.7, .002)
            for dx, dz in ((-w, 0), (0, w*1.25), (w, 0), (0, -w*1.25)):
                vs.append((x + dx, y, dz)); uv.append((.5 + dx/w*.48, 1 - q))
        add(piece, vs, [(i*4 + j, i*4 + (j + 1) % 4, i*4 + 4 + (j + 1) % 4, i*4 + 4 + j) for i in range(m - 1) for j in range(4)] + [(3, 2, 1, 0), tuple(range(m*4 - 4, m*4))], GLASS, 20, uv, weld=False)


def pleats(u):
    """Depth of the folded curtain at u (-1..1): folds, and both ends sweep back."""
    return .055*math.sin(u*19) + .02*math.sin(u*47 + 1) - .3*abs(u)**2.2


def wall(piece="Wall"):
    """The curtain of sound, 2 wide and 1 high; it leans forward (+y) at the top like a breaking wave."""
    cols, rows = 97, 9; vs, uv, fs = [], [], []
    for face in (0, 1):
        for j in range(rows):
            v = j/(rows - 1)
            for i in range(cols):
                u = -1 + 2*i/(cols - 1); vs.append((u*(1 - .06*v), pleats(u)*(.45 + .75*v) + .2*v**2.4 + face*.004, v)); uv.append(((u + 1)*1.5, v*.985 + .005))
    for j in range(rows - 1):
        for i in range(cols - 1):
            a = j*cols + i; f = (a, a + 1, a + cols + 1, a + cols); fs += [f, tuple(k + rows*cols for k in f[::-1])]
    add(piece, vs, fs, WALL, 60, uv, weld=False)


def strings_of_wall(piece="Chords", n=25):
    """The strings that stand in the curtain: thick in the middle, some of them swinging, tops at uneven heights."""
    rnd = np.random.default_rng(3)
    for k in range(n):
        u = -1 + 2*(k + .5 + rnd.uniform(-.3, .3))/n; tall = (1.12 - .42*abs(u)**1.5)*rnd.uniform(.72, 1.05); w = rnd.uniform(.0035, .0085)
        loops = rnd.integers(2, 5); swing = rnd.uniform(.004, .016); two = (-1, 1) if k % 3 == 0 else (1,)
        for s in two:
            path = [(u*(1 - .06*q) + s*swing*math.sin(math.pi*loops*q), pleats(u)*(.45 + .75*q) + .2*q**2.4 + .012, q*tall) for q in np.linspace(0, 1, 13)]
            tube(piece, path, lambda q, w=w: max(w*(1 - q)**.6*(1 if q > 0 else .6), .0008), CYAN, 4)


def post(piece="Post"):
    """What holds a string of the great harp in the ground: a peg of ivory and gold with a split collar, about 1 high."""
    lathe(piece, [(.05, -.3), (.24, -.12), (.3, .02), (.22, .1), (.2, .22), (.25, .28), (.25, .33), (.15, .4), (.1, .6), (.13, .66), (.12, .74), (.03, .98)], IVORY, 8)
    lathe(piece, [(.2, .115), (.245, .13), (.245, .185), (.2, .2)], GOLD, 8)
    lathe(piece, [(.1, .665), (.15, .68), (.15, .71), (.1, .725)], GOLD, 8)
    for k in range(3):  # three blades hold it like roots
        a = 2*math.pi*k/3; old = MOVE[0]; MOVE[0] = lambda p, a=a: old(V((p.x*math.cos(a) - p.y*math.sin(a), p.x*math.sin(a) + p.y*math.cos(a), p.z)))
        plate(piece, [(.16, .24), (.3, .34), (.42, .2), (.62, -.2), (.34, -.12), (.2, .0)], .05, 0, []); MOVE[0] = old


def plectrum(piece="Plectrum"):
    """What the right hand plucks with: one curved claw on the back of the hand, without a skin of its own."""
    old = MOVE[0]; MOVE[0] = lambda p: old(V((p.y, p.x + .56, p.z)))
    plate(piece, [(0, -.12), (.07, -.02), (.09, .12), (.02, .34), (-.03, .5), (-.03, .2), (-.05, .02)], .05, 0, []); MOVE[0] = old


def cord(piece, path, size, mat=CYAN, plane="xz", around=6):
    """A line whose cross-section always lies in `plane`, so that it keeps its thickness when the piece is stretched along the third way."""
    n = len(path); vs = []
    for i, p in enumerate(path):
        r = size(i/(n - 1))
        for k in range(around):
            a = 2*math.pi*k/around; c, s = r*math.cos(a), r*math.sin(a)
            vs.append({"xz": (p[0] + c, p[1], p[2] + s), "xy": (p[0] + c, p[1] + s, p[2]), "yz": (p[0], p[1] + c, p[2] + s)}[plane])
    fs = [(i*around + k, i*around + (k + 1) % around, (i + 1)*around + (k + 1) % around, (i + 1)*around + k) for i in range(n - 1) for k in range(around)]
    add(piece, vs, fs, mat, 60, weld=False)


def swing(piece, n):
    """One struck string from end to end: 1 long (y), 1 wide (x), bent 1 high (z), with `n` bellies. Both extremes and two faint ones."""
    steps = 16*n + 17
    for side, thick in ((.5, .085), (-.5, .085), (.2, .03), (-.24, .03)):
        path = [(side*math.sin(n*math.pi*q), q - .5, math.sin(math.pi*q)) for q in np.linspace(0, 1, steps)]
        cord(piece, path, lambda q, t=thick: max(t*math.sin(math.pi*q)**.6*(.5 + .5*abs(math.sin(n*math.pi*q))), .002))


def arc(piece="Arc"):
    """A piece of a ring of sound, strung like a small harp: 1 wide (x), its back .35 high (z)."""
    curve = lambda q: (q - .5, 0, .35*math.sin(math.pi*q))
    cord(piece, [curve(q) for q in np.linspace(0, 1, 33)], lambda q: max(.05*math.sin(math.pi*q)**.8, .001))
    cord(piece, [(q - .5, 0, 0) for q in np.linspace(0, 1, 9)], lambda q: max(.012*math.sin(math.pi*q)**.6, .001), plane="yz")
    for q in (.2, .34, .5, .66, .8):
        x, _, z = curve(q); strand(piece, [(x, 0, z*k) for k in np.linspace(0, 1, 5)], .011)


def ring(piece, radius, high, mat, wide, tall, steps=192):
    """A closed band with a cross-section of 6 corners, `radius`, `high`, `wide` and `tall` at every angle."""
    vs = []; six = ((1, .45), (1, -.45), (0, -1), (-1, -.45), (-1, .45), (0, 1))
    for i in range(steps):
        a = 2*math.pi*i/steps; r, z, w, t = radius(a), high(a), wide(a), tall(a)
        vs += [((r + w*c)*math.cos(a), (r + w*c)*math.sin(a), z + t*s) for c, s in six]
    add(piece, vs, [(i*6 + k, (i + 1) % steps*6 + k, (i + 1) % steps*6 + (k + 1) % 6, i*6 + (k + 1) % 6) for i in range(steps) for k in range(6)], mat, 35, weld=False)


def hoop():
    """The crown that the strings of the great harp hang from: radius 1, eight points of uneven height, the strings hang from the points."""
    tops = (.34, .17, .26, .15, .38, .18, .24, .16); step = 2*math.pi/8
    def high(a):
        k = a/step; near = int(round(k)) % 8; d = abs(k - round(k))*2  # 0 at a point, 1 half way
        return tops[near]*(1 - d)**2.2 - .05*math.sin(math.pi*d)
    near = lambda a: 1 - abs(a/step - round(a/step))*2
    ring("Hoop", lambda a: 1 + .03*(1 - near(a)), high, IVORY, lambda a: .026 + .02*near(a)**2, lambda a: .06 + .035*(1 - near(a)))
    ring("HoopTrim", lambda a: 1.045 + .03*(1 - near(a)), lambda a: high(a) - .015, GOLD, lambda a: .016, lambda a: .016)
    for k in range(8):  # a peg under every point
        a = k*step; old = MOVE[0]; MOVE[0] = lambda p, a=a: old(p + V((math.cos(a), math.sin(a), 0)))
        lathe("HoopTrim", [(.005, -.16), (.032, -.1), (.04, -.06), (.03, -.02), (.034, .02), (.012, .05)], GOLD, 8); MOVE[0] = old


def yoke(piece="Yoke"):
    """The bar that holds the upper ends of the strings while the bow guards: 1 long (x), bent like a pair of wings."""
    line = lambda q: (q - .5, 0, .1*math.sin(math.pi*q)**.7 - .06*math.exp(-((q - .5)/.07)**2))
    cord(piece, [line(q) for q in np.linspace(0, 1, 49)], lambda q: max(.034*math.sin(math.pi*q)**.45, .001), IVORY, "yz", 8)
    for k in range(7):
        x, _, z = line(.14 + .12*k); lathe_at(piece, (x, 0, z - .05), [(.003, -.035), (.014, -.015), (.011, .02), (.016, .035)], IVORY, 8)


def crest(u):
    """Height of the breaking wave at u (-1..1): highest off the middle, uneven, nothing at the ends."""
    return max((1 - abs(u)**2.6)*(.86 + .12*math.sin(3.1*u + .9) + .05*math.sin(11*u)), .02)


def surf_at(u, v):
    """A place on the breaking wave: bowed forward (+y) in the middle, both ends sweep back, the top curls over."""
    h = crest(u); a = max(0., v - .72)/.28*1.9; r = .2*h
    y = .16*v**2 if v < .72 else .083 + r*math.sin(a) + .06*(v - .72)
    z = v/.72*.8 if v < .72 else .8 + .2*math.sin(min(a, 1.6)) - (.16*(a - 1.2) if a > 1.2 else 0)
    return (u*(1 - .05*v), .5*(1 - abs(u)**2) - .25 + y*h*1.6 + .018*math.sin(u*23), z*h)


def surf():
    """The wall of sound: a faint body of glass, and strong strings that stand out of it on both sides and curl over with the crest."""
    cols, rows = 97, 17; vs, uv, fs = [], [], []
    for face in (0, 1):
        for j in range(rows):
            for i in range(cols):
                u, v = -1 + 2*i/(cols - 1), j/(rows - 1); x, y, z = surf_at(u, v); vs.append((x, y + face*.004, z)); uv.append(((u + 1)*.5, v))
        for j in range(rows - 1):
            for i in range(cols - 1):
                a = j*cols + i + face*rows*cols; f = (a, a + 1, a + cols + 1, a + cols); fs.append(f[::-1] if face else f)
    add("Surf", vs, fs, WALL, 60, uv, weld=False)
    rnd = np.random.default_rng(5)
    front = lambda u, v, more=.0: (surf_at(u, v)[0], surf_at(u, v)[1] + more, surf_at(u, v)[2])
    for k in range(17):
        u = -.93 + 1.86*k/16; top = rnd.uniform(.86, 1.); w = rnd.uniform(.012, .024)*(1 - .4*abs(u)); s = rnd.uniform(.01, .03)*(1 if k % 2 else -1)
        path = [front(u + s*math.sin(math.pi*2*v), v) for v in np.linspace(0, top, 29)]
        tube("SurfStrings", path, lambda q, w=w: max(w*(math.sin(math.pi*min(q*1.6 + .12, 1)*.5) if q < .55 else (1 - ((q - .55)/.45)**2)), .001), CYAN, 5)
    for a, b, v in ((-.97, .1, .8), (-.3, .62, .86), (.2, .97, .78), (-.7, -.1, .52), (.05, .75, .45)):  # broken lines along the crest
        strand("SurfStrings", [front(u, v + .03*math.sin(u*9)) for u in np.linspace(a, b, 33)], .02 if v > .7 else .011, CYAN, 5)


def waves():
    belly(); fork(); wall(); strings_of_wall(); plectrum(); arc(); hoop(); yoke(); surf()
    for n in range(1, 5):
        swing(f"Strand{n}", n)

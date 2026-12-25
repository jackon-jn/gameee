# The shapes of the sound: read by build.py. All of them are solid, and every line runs out to a point.
def strand(piece, path, thick, mat=CYAN, around=4):
    """A line that is thickest in its middle and pointed at both ends."""
    tube(piece, path, lambda q: max(thick*math.sin(math.pi*q)**.6, .0015), mat, around)


def belly(piece="Belly", n=7):
    """One belly of a standing wave, 1 long (y) and 1 wide: strings that part at one node and meet again at the next."""
    for k in range(n):
        a = 2*math.pi*k/n; wide = .5 if k % 2 == 0 else .3
        strand(piece, [(math.sin(math.pi*q)*wide*math.cos(a + .9*(q - .5)), q - .5, math.sin(math.pi*q)*wide*math.sin(a + .9*(q - .5))) for q in np.linspace(0, 1, 13)], .034 if k % 2 == 0 else .02)


def crown(piece, n, high=.16, seed=0):
    """A ring of sound as big as radius 1, lying flat: not a hoop but `n` waves chasing each other, each a crescent with two points."""
    rnd = np.random.default_rng(seed)
    for k in range(n):
        for level, (r0, long, w) in enumerate(((1., 1.32, .105), (.8, .82, .05))):
            mid = 2*math.pi*(k + level*.5)/n; span = 2*math.pi/n*long*rnd.uniform(.88, 1.1); vs, fs = [], []; m = 13
            for i in range(m):
                q = i/(m - 1); a = mid + span*(q - .5); b = math.sin(math.pi*q)
                r = r0 + .09*math.cos(n*(a - mid)) - .1*(1 - q)  # it climbs outward, so the next one starts under it
                z = high*(.5*b + .35*q) + level*.03; t = max(w*b**.8, .002)
                for dr, dz in ((-.8*t, 0), (0, t*.9), (.55*t, t*.15), (0, -.35*t)):
                    vs.append(((r + dr)*math.cos(a), (r + dr)*math.sin(a), z + dz))
            fs = [(i*4 + j, i*4 + (j + 1) % 4, i*4 + 4 + (j + 1) % 4, i*4 + 4 + j) for i in range(m - 1) for j in range(4)] + [(3, 2, 1, 0), tuple(range(m*4 - 4, m*4))]
            add(piece, vs, fs, CYAN, 30)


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
    """What the right hand plucks with: a ring round the hand and one curved claw."""
    tube(piece, [(.53*math.cos(math.pi*k/12), .53*math.sin(math.pi*k/12), 0) for k in range(25)], .045, GOLD, 6)
    old = MOVE[0]; MOVE[0] = lambda p: old(V((p.y, p.x + .52, p.z)))
    plate(piece, [(0, -.12), (.07, -.02), (.09, .12), (.02, .34), (-.03, .5), (-.03, .2), (-.05, .02)], .05, 0, []); MOVE[0] = old


def waves():
    belly(); fork(); wall(); strings_of_wall()
    for k, n in enumerate((3, 5, 6, 8)):
        crown(f"Crown{k + 1}", n, .2 - .02*k, k)

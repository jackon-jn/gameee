"""Builds what the anchor calls up. SET=beast: the leviathan (Head looks along +Y, Jaw with its hinge at 0, Eyes, Body along -Z with its back to -Y, Fluke
that stands on the floor). SET=water: the wave as a strip that bends (Crest), as a wall that curls over (Wall), a Splash, a Spout, a Whirl and a Drop.
SET=beast SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/leviathansanchor/beast.py -- <views> <out folder> [samples] [threads]"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "kit.py")).read())
SET = os.environ.get("SET", "beast")
SEAS = material("seas", None, None, (.002, .012, .02), 0., .3, grain=.05)
mirror = lambda P: Polygon([*P, *[(-x, z) for x, z in reversed(P)]]).buffer(0)
blend = lambda a, b, k: a + (b - a)*np.asarray(k)[..., None]


def print_lines(across, bold=1., foam=0.):
    """The lines of a woodblock print. `across`: one unit from line to line; every third is a bold pale one."""
    f = abs((across + .5) % 1 - .5); g = abs((across/3 + .5) % 1 - .5)*3
    c = blend(SEA*.8, ICE*.3, .5 + .5*np.sin(across*2*np.pi/3 + .8)); c = blend(c, DEEP, sat((.13 - abs(f - .3))/.05)*.8)
    return blend(c, ICE*.8, sat((.15*bold - g)/.05)*.9)


def soft(shape, r=.035):
    """Round fingers and filled corners: foam, not torn paper."""
    return shape.buffer(r).buffer(-2*r).buffer(r).buffer(0)


def froth(P, shape, far=.24):
    """Foam as a print shows it: white at its rim, a blue line that follows the rim, blue shade inside."""
    d = shapely.distance(shapely.points(P[:, 0], P[:, 2]), shape.boundary); c = blend(np.tile(FOAM, (len(P), 1)), ICE*.55 + FOAM*.25, sat((d - .05)/far)*.75)
    return blend(c, SEA + ICE*.35, np.maximum(sat((.013 - abs(d - .085))/.008), sat((.011 - abs(d - .17))/.008)*.8)*.85)


if SET == "beast":
    import openvdb
    HIDE = material("hide", None, None, (.002, .01, .018), 0., .44, grain=.12, scale=9)
    TOOTH = material("tooth", (.72, .82, .8), (.95, 1, 1), (.03, .08, .09), 0., .3, .02, grain=.05)
    MAW = material("maw", (.16, .008, .015), (.5, .04, .05), (.01, .0, .002), 0., .35, .05, grain=.3, scale=6)
    RED = material("red", (.8, .012, .02), (1, .3, .25), (.2, .0, .004), 0., .15, .012, light=(1, .03, .04), strength=1.5, grain=0)

    def smin(a, b, k):
        h = sat(.5 + .5*(b - a)/k); return b*(1 - h) + a*h - k*h*(1 - h)

    def cone(p, a, b, ra, rb, squash=(1, 1, 1)):
        s = np.array(squash); q = p/s; a, b = np.array(a)/s, np.array(b)/s; d = b - a; t = sat(((q - a)@d)/(d@d))
        return np.linalg.norm(q - a - t[..., None]*d, axis=-1) - (ra + (rb - ra)*t)

    def path(p, P, R, k=.12, squash=(1, 1, 1)):
        out = None
        for i in range(len(P) - 1):
            d = cone(p, P[i], P[i + 1], R[i], R[i + 1], squash); out = d if out is None else smin(out, d, k)
        return out

    def sculpt(piece, field, low, high, step, mat, paint):
        """The surface where `field` is 0; its left half mirrors the right one."""
        low, high = np.array(low, float), np.array(high, float); n = np.ceil((high - low)/step).astype(int)
        g = np.stack(np.meshgrid(*[low[i] + np.arange(n[i])*step for i in range(3)], indexing="ij"), -1).astype(np.float32); g[..., 0] = abs(g[..., 0])
        grid = openvdb.FloatGrid(4*step); grid.copyFromArray(np.clip(field(g), -4*step, 4*step).astype(np.float32)); grid.gridClass = openvdb.GridClass.LEVEL_SET
        pts, quads = grid.convertToQuads(0.)
        return add(piece, pts*step + low, [tuple(int(i) for i in q) for q in quads], mat, 180, paint)

    def tooth(piece, at, tip, r):
        a, b = np.array(at, float), np.array(tip, float); c = (a + b)/2 + (0, .1, 0)
        for s in (1, -1):
            tube(piece, [(x*s, y, z) for x, y, z in curve([a, c, b], .12)], lambda q: r*(1 - q**1.5*.95), TOOTH, 8)

    def fin(piece, shape, thick, place=lambda P: P, lines=.16, step=.05, white=.22, mirrored=False):
        """A flat fin (x, z), ribbed like a wave and white at its trailing edge, then bent into place."""
        before = len(PIECE.get(piece, [])); rim = shape.boundary
        def high(x, z):
            return .01 + thick*sat(shapely.distance(shapely.points(x, z), rim)/(thick*3))**.7
        def paint(P):
            Q = shapely.points(P[:, 0], P[:, 2]); d = shapely.distance(Q, rim); c = print_lines(P[:, 0]/lines*.5 + d/lines*.25 + .25, .8)
            jag = white*(1 + .55*np.sin(P[:, 0]*5.1 + P[:, 2]*3.3)*np.sin(P[:, 2]*7.7)); return blend(c, FOAM, sat((jag - d)/.05)*sat((P[:, 0]**2)/.2))
        slab(piece, shape, high, HIDE, step, paint, sharp=50)
        for o in PIECE[piece][before:]:
            me = o.data; n = len(me.vertices); P = np.empty(n*3); me.vertices.foreach_get("co", P); P = place(P.reshape(-1, 3)); me.vertices.foreach_set("co", P.ravel())
            if mirrored:
                m = me.copy(); P = P*(-1, 1, 1); m.vertices.foreach_set("co", P.ravel()); m.flip_normals(); q = bpy.data.objects.new(piece, m); scene.collection.objects.link(q); PIECE[piece].append(q)
            me.update()

    # ------------------------------------------------------------ head: blunt and broad like a whale's, armed like a sea lizard's
    lip = lambda y: -.42 + .3*np.sin(np.clip(y - .4, -1.4, 6)*.8) + .02*np.clip(y, 0, 6)

    def skin(P, back=0.):
        """Dark above with lines that run along the body, white below; between them the edge is torn like foam."""
        x, y, z = P.T; round_ = np.arctan2(z - .1, abs(x)); along = y
        c = print_lines(round_*2.6 + .16*np.sin(along*1.1) + along*.1, .8)
        c = blend(c, DEEP, sat((round_ - .7)/.8)*.75); edge = -.34 + .16*np.sin(along*2.1) + .1*np.sin(along*5.3 + 1)
        return blend(c, FOAM*.92, sat((edge - round_)/.06))

    def head(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = cone(p, (0, -1.2, .35), (0, .8, .4), 2.2, 2.05, (1.05, 1, .92))
        d = smin(d, cone(p, (0, .8, .3), (0, 4.5, .12), 1.85, 1.2, (1.12, 1, .82)), .8)
        d = smin(d, cone(p, (.5, 4.7, .1), (.45, 5.2, .15), .72, .6), .5)
        d = smin(d, path(p, [(.3, 4.9, .95), (.45, 3.2, 1.45), (.7, 1.6, 1.95), (.6, -.2, 2.3), (.4, -2.2, 2.0), (.3, -3.6, 1.6)], [.16, .22, .3, .3, .26, .1]), .35)  # two ridges to the brow
        d = smin(d, path(p, [(1.05, 2.7, 1.1), (1.75, 1.75, 1.35), (2.3, .5, 1.35), (2.5, -.9, 1.6)], [.12, .42, .44, .08]), .25)  # brow
        d = smin(d, path(p, [(1.2, 3.5, .0), (1.85, 1.6, -.1), (2.35, .0, -.2), (2.6, -1.6, .1)], [.2, .34, .5, .1]), .35)  # cheek
        d = -smin(-d, cone(p, (1.85, 1.4, .74), (2.7, 1.75, .7), .4, .55, (1, 1.25, .62)), .1)  # eye
        d = -smin(-d, cone(p, (.42, 4.75, .8), (.62, 4.2, 1.1), .05, .13), .06)  # nostril
        d = d + .035*np.sin(y*3.1 + x*2)*np.sin(z*3.7 + y)*sat((-y + 2)/2)
        return -smin(-d, z - lip(y), .1)

    def jaw(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = path(p, [(1.95, -1.0, -.55), (1.75, 1.0, -.95), (1.25, 3.2, -.75), (.7, 4.75, -.35)], [.75, .75, .62, .5], .5, (1, 1, .95))
        d = smin(d, cone(p, (0, .0, -1.1), (0, 4.4, -.62), 1.35, .75, (1, 1, .62)), .5)
        d = smin(d, path(p, [(0, 4.7, -.7), (0, 5.2, -1.1), (0, 5.1, -1.6)], [.4, .22, .03]), .3)
        d = d + .075*np.cos(np.arctan2(x, -z + .4)*17)*sat((-z - .75)/.3)*sat((4.6 - y)/1.2)  # the pleats of the throat
        d = -smin(-d, cone(p, (0, -.4, -.05), (0, 4.0, .05), 1.35, .55, (1, 1, .5)), .15)
        return np.maximum(d, z - lip(y) - .02)

    sculpt("Head", head, (-3.3, -3.8, -1.7), (3.3, 6.2, 3.1), .055, HIDE, skin)
    sculpt("Jaw", jaw, (-3, -2.1, -2.7), (3, 6, .9), .055, HIDE, skin)
    tube("Head", curve([(0, -1.6, -.75), (0, 1, -.62), (0, 3, -.4), (0, 4.4, -.35)], .3), lambda q: 1.0 + .3*math.sin(math.pi*q) - .35*q, MAW, 16, 1)
    tube("Jaw", curve([(0, .7, -.6), (0, 1.5, -.52), (0, 3.0, -.35), (0, 4.0, -.05), (0, 4.5, -.15)], .25), lambda q: (.85 - .25*q)*(1 - q**6*.9)*(.45 + .55*min(q*5, 1)), MAW, 14, 1)
    for i in range(13):
        y = 5.1 - i*.42; w = float(np.interp(y, [0, 2.4, 4.2, 5.4], [2.0, 1.72, 1.32, .75])); big = 1.7 if i in (1, 5) else 1.2 if i in (3, 8) else .85
        tooth("Head", (w, y, lip(y) + .16), (w*.98, y - .12*big, lip(y) - .6*big), .17*big**.5)
        if i not in (0, 1, 5, 12):
            tooth("Jaw", (w*.86, y - .22, lip(y) - .2), (w*.88, y - .3, lip(y) + .42*(1.5 if i in (2, 6) else 1)), .13)
    tooth("Jaw", (.45, 4.95, lip(4.9) - .2), (.55, 4.9, lip(4.9) + .95), .19)
    for s in (1, -1):  # eyes: a red ball deep under a heavy brow
        N, M = 9, 18; vs = [(s*1.86 + .3*math.sin(t)*math.cos(u), 1.5 + .56*math.sin(t)*math.sin(u) , .74 + .3*math.cos(t) - .16*math.sin(t)*math.sin(u)) for t in np.linspace(.02, math.pi - .02, N) for u in np.linspace(0, 2*math.pi, M, endpoint=False)]
        add("Eyes", vs, [(i*M + j, i*M + (j + 1) % M, i*M + M + (j + 1) % M, i*M + M + j) for i in range(N - 1) for j in range(M)], RED, 180)
    # its crown: horns that are hooks of foam, swept back
    hook = Polygon([*curve([(-.55, 0), (-.5, 1.4), (.1, 2.9), (1.5, 3.7)], .1), *curve([(1.5, 3.7), (.75, 2.6), (.5, 1.3), (.6, 0)], .1)]).buffer(0)
    for at, size, lean, out in (((1.05, -.7, 1.6), 1., .5, .32), ((1.95, -.9, 1.1), .82, .15, .75), ((2.3, -1.2, .5), .62, -.25, 1.15)):
        def place(P, at=at, size=size, lean=lean, out=out):
            t, up = P[:, 0]*size, P[:, 2]*size; y = -up*.93 - t*.0; z = up*lean + t*.8*math.cos(out); x = up*.24 + t*.8*math.sin(out) + P[:, 1]*size*math.cos(out)
            return np.column_stack([at[0] + x, at[1] + y, at[2] + z - P[:, 1]*size*math.sin(out)])
        fin("Head", hook, .24, place, .15, .05, .2, True)

    # ------------------------------------------------------------ body: 24 long, a whale's, with the fins of a sea lizard
    LONG = 24.
    girth = lambda q: 2.45*np.interp(q, [0, .035, .12, .28, .5, .72, .88, 1], [.66, .84, 1, 1.06, .82, .46, .2, .05])
    def trunk(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]; q = sat(-z/LONG); a = np.arctan2(x, y)  # 0 at the belly
        d = (np.hypot(x, y*1.06) - girth(q))*.92
        d = d + .09*np.cos(a*19)*sat((1.05 - a)/.2)*sat((.5 - q)/.12)*sat(q/.03)
        d = smin(d, np.maximum(np.hypot(x, np.maximum(-y - girth(q)*.6, 0)*.55) - .34*(1 - q), y), .5*(1 - .9*q))  # the ridge of the back
        return np.maximum(d, np.maximum(z, -z - LONG))

    def coat(P):
        x, y, z = P.T; a = np.arctan2(abs(x), y); q = -z/LONG
        c = print_lines(a*3. + .3*np.sin(z*.55) + z*.05, .8); c = blend(c, DEEP, sat((a - 1.9)/.9)*.75)
        edge = 1.08 + .17*np.sin(z*1.25) + .1*np.sin(z*3.1 + 1) - .45*sat((q - .55)/.4); return blend(c, FOAM*.92, sat((edge - a)/.05))
    sculpt("Body", trunk, (-3, -3.6, -LONG - .3), (3, 3, .3), .085, HIDE, coat)
    flipper = Polygon([*curve([(1.4, -2.2), (3.2, -2.5), (5.4, -4.2), (6.6, -6.9)], .2), *curve([(6.6, -6.9), (5.0, -6.2), (3.4, -5.5), (1.4, -5.6)], .2)]).buffer(0)
    fin("Body", flipper, .3, lambda P: P + np.column_stack([0*P[:, 0], .55 + .05*(P[:, 0] - 1.4)**2, 0*P[:, 0]]), .3, .08, .35, True)
    small = Polygon([*curve([(.6, -14.2), (1.9, -14.6), (3.0, -16.4)], .15), *curve([(3.0, -16.4), (2.0, -16.1), (.6, -16.2)], .15)]).buffer(0)
    fin("Body", small, .18, lambda P: P + np.column_stack([0*P[:, 0], .3 + .05*P[:, 0]**2, 0*P[:, 0]]), .22, .07, .24, True)
    TAIL = [(0, .4), (0, .4), (.42, -.2), (1.4, -.55), (2.9, -1.5), (3.9, -3.3), (3.9, -3.3), (2.8, -2.75), (1.5, -2.5), (.45, -2.75), (0, -2.2), (0, -2.2)]
    tail = mirror(curve(TAIL, .12))
    fin("Body", tail, .26, lambda P: P + np.column_stack([0*P[:, 0], -.04*P[:, 0]**2, 0*P[:, 0] - LONG + 1.1]), .26, .07, .32)
    crest = Polygon([*curve([(-.9, 0), (-.5, .9), (.45, 1.5), (1.9, 1.75)], .08), *curve([(1.9, 1.75), (1.2, 1.1), (.95, .5), (1.1, 0)], .08)]).buffer(0)
    for i in range(9):  # a comb of hooks down the back
        q = .03 + i*.092; size = 1.5*(1 - .55*q)*(1 if i else .8)
        fin("Body", crest, .17, lambda P, q=q, size=size: np.column_stack([P[:, 1]*size, -girth(q)*.92 + .1 - P[:, 2]*size, -q*LONG - P[:, 0]*size]), .16, .05, .2)

    # ------------------------------------------------------------ the tail alone, as it stands out of the water before it slaps
    def stock(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]; q = sat(z/6.); r = 1.9*(1 - q)**1.5 + .3 - .14*q
        return np.maximum((np.hypot(x, y*1.1) - r)*.9, np.maximum(-z, z - 6.1))
    sculpt("Fluke", stock, (-2.4, -2.4, -.2), (2.4, 2.4, 6.4), .06, HIDE, lambda P: coat(np.column_stack([P[:, 0], P[:, 1], -LONG*.6 - P[:, 2]])))
    fin("Fluke", shapely.affinity.scale(tail, 1, -1, origin=(0, 0)), .26, lambda P: np.column_stack([P[:, 0]*1.4, P[:, 1]*1.4 + .09*(P[:, 2])**2 - .05*P[:, 0]**2, P[:, 2]*1.4 + 5.6]), .26, .06, .3)
    for o in PIECE["Fluke"]:
        for v in o.data.vertices:
            v.co.y += .9*math.sin(v.co.z*.42)
else:
    # ------------------------------------------------------------ water. Crest: runs along +Z (0 is its tail), foam breaks out of its +X side
    OUTER = curve([(-.1, 0), (.12, .5), (.5, 1.6), (.86, 3.0), (1.0, 4.6), (.86, 5.9), (.35, 6.7), (-.15, 7.0), (-.15, 7.0)], .05)
    INNER = curve([(-.15, 7.0), (-.15, 7.0), (-.55, 6.2), (-.85, 4.9), (-.8, 3.2), (-.5, 1.5), (-.1, 0), (-.1, 0)], .05)
    outer = LineString(OUTER[::-1])
    side = LineString([(z, x) for x, z in OUTER]); foam = shapely.ops.transform(lambda x, z: (z, x), claws(side, .14, .97, 9, 1.05, .27, (.1, .5), (.75, .62)).union(claws(side, .2, .95, 15, .5, .17, (.1, .5), (.75, .6))))
    body = Polygon([*OUTER, *INNER]).buffer(0); STRIP = body.union(soft(body.union(foam)).difference(shapely.box(-2, -1, 2, .4))).buffer(0)
    def strip(P):
        x, z = P[:, 0], P[:, 2]; Q = shapely.points(x, z); d = shapely.distance(Q, outer); a = np.interp(z, [p[1] for p in OUTER], [p[0] for p in OUTER]); b = np.interp(z, [p[1] for p in INNER[::-1]], [p[0] for p in INNER[::-1]])
        c = print_lines(sat((a - x)/np.maximum(a - b, .05))*6.2 + .35); c = blend(c, DEEP, sat((x*-1 + .05)/.8)*.5)
        jag = (.13 + .07*np.sin(z*6.3) + .04*np.sin(z*14.1))*sat(z/1.2)*sat((7 - z)/.8); return blend(c, froth(P, STRIP), np.where(shapely.distance(Q, body) < .012, sat((jag - d)/.03), 1))
    def flow(shape, thick, lines, wide=.05):
        rim = shape.boundary; return lambda x, z: .012 + thick*sat(shapely.distance(shapely.points(x, z), rim)/wide)**.6 + .012*lines(x, z)
    slab("Crest", STRIP, flow(STRIP, .05, lambda x, z: np.cos(x*22)), SEAS, .022, strip, loops=(.012, .03), sharp=70)

    # ------------------------------------------------------------ Wall: a hollow sheet, 6.6 wide, that its bones roll over to the front (+Y); its lip carries foam before and behind
    top = curve([(-3.3, .1), (-3.0, .95), (-2.3, 2.0), (-1.3, 2.75), (-.1, 3.1), (1.2, 2.95), (2.2, 2.25), (2.9, 1.15), (3.3, .1)], .05)
    ridge = LineString(top); sheet = Polygon([*top, (3.3, 0), (-3.3, 0)]).buffer(0)
    low = lambda k: LineString([(x*(1 - .06*k), z - .42*k*sat(z/1.2)) for x, z in top])
    lump = lambda line, a, b, n, r: unary_union([line.interpolate(a + (b - a)*i/(n - 1), True).buffer(r*(.75 + .5*((i*5) % 7)/6)) for i in range(n)])
    LIP = soft(sheet.union(claws(ridge, .05, .93, 7, 1.15, .36, (.1, .5), (.85, .5))).union(claws(ridge, .07, .97, 13, .55, .2, (.1, .5), (.85, .5))).union(lump(ridge, .12, .92, 15, .2)), .05).union(sheet)
    WALL = LIP.difference(shapely.box(-9, -3, 9, 0)).buffer(0)
    BANKS = [(soft(claws(low(k), a, b, n, long, .34, (.1, .5), (.95, .3)).union(lump(low(k), a, b, n*2, .24)), .05), off) for k, a, b, n, long, off in ((1., .16, .9, 7, .95, .34), (2.1, .26, .82, 5, .8, .62), (.7, .12, .94, 8, .9, -.34))]
    def wall(P):
        x, z = P[:, 0], P[:, 2]; Q = shapely.points(x, z); d = shapely.distance(Q, ridge); u = (x + .75*np.sin(z*.95 - .2))/(1.35 - .24*z)
        c = print_lines(u*2.5 + .35*np.sin(z*2.1 + x*1.3) + .2, .55 + .55*sat(z/2.2)); c = blend(c, DEEP, sat((1.1 - z)/1.1)*.75); c = blend(c, ICE*.42 + SEA*.5, sat(1 - abs(d - .95)/.7)*.4)
        jag = .3 + .13*np.sin(x*4.6) + .07*np.sin(x*10.7 + 1); return blend(c, froth(P, WALL, .3), np.where(shapely.distance(Q, sheet) < .012, sat((jag - d)/.03), 1))
    bank = lambda shape: lambda x, z: .015 + .13*sat(shapely.distance(shapely.points(x, z), shape.boundary)/.2)**.6
    def hollow(obs):
        for o in obs:
            for v in o.data.vertices:
                v.co.y += .13*v.co.x**2 - .02*v.co.z
    def banks(step, loops, rim=None, paint=True):
        for shape, off in BANKS:
            n = len(PIECE.get("Wall", [])); slab("Wall", shape, bank(shape), SEAS, step, (lambda P, shape=shape: froth(P, shape)) if paint else None, loops=loops, sharp=70, rim=rim)
            for o in PIECE["Wall"][n:]:
                for v in o.data.vertices:
                    v.co.y += off
    slab("Wall", WALL, flow(WALL, .09, lambda x, z: 0*x, .12), SEAS, .025, wall, loops=(.015, .04), sharp=70); banks(.025, (.015, .04, .08)); hollow(PIECE["Wall"])

    # ------------------------------------------------------------ Splash and Spout: sheets of hooks rolled into a ring
    def ring(piece, W, H, count, base, long, wide, bend, hook=((.02, .55), (.42, .95)), step=.024):
        line = LineString([(0, base), (W, base)]); one = soft(claws(line, 0, 1, count, long, wide, *hook).union(claws(line, .04, 1.04, count, long*.5, wide*.9, *hook)).union(shapely.box(0, base - .3, W, base + .02)), .06)
        shape = shapely.box(0, 0, W, base + .01).union(one)
        rim = shape.boundary
        def paint(P):
            x, z = P[:, 0], P[:, 2]; Q = shapely.points(x, z); d = np.minimum(shapely.distance(Q, rim), np.where(z < .3, .3, 9)); c = print_lines(x/W*count*3 + .4)
            c = blend(c, DEEP, sat((base*.5 - z)/base)*.6); return blend(c, froth(P, shape), np.maximum(sat((.09 + .05*np.sin(z*9) - d)/.02)*(z > .12)*(x > .15)*(x < W - .15), sat((z - base - long*(.22 + .1*np.sin(x*5)))/.06)))
        first = len(PIECE.get(piece, [])); slab(piece, shape, flow(shape, .1, lambda x, z: np.cos(x/W*count*3*2*np.pi), .2), SEAS, step, paint, loops=(.012, .03), sharp=70)
        for o in PIECE[piece][first:]:
            me = o.data; P = np.empty(len(me.vertices)*3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3); r, up, turn = bend(np.maximum(P[:, 2], 0)); a = P[:, 0]/W*2*np.pi + turn; r = r + P[:, 1]
            me.vertices.foreach_set("co", np.column_stack([r*np.cos(a), r*np.sin(a), up]).ravel()); me.update()
    ring("Splash", 9., 3., 9, .55, 1.75, .5, lambda z: (1.35 + .3*z**1.5, z*(1 - .06*z), z*.12), ((.0, .5), (.62, 1.)))
    ring("Splash", 5.4, 3., 5, .8, 2.2, .5, lambda z: (.55 + .13*z**1.5, z*1.05, .6 - z*.1), ((.0, .5), (.5, 1.)))  # a crown inside, so that it is no bare ring
    ring("Spout", 6.6, 6., 6, 2.2, 3.6, .55, lambda z: (.72 + .33*(1 - z/3)**2*(z < 3) + .11*np.maximum(z - 3, 0)**1.8, z, z*.42), ((.0, .5), (.3, 1.)), .03)

    # ------------------------------------------------------------ Whirl: a flat eddy of radius 3, five arms that run in
    arms, foams = [], []
    for j in range(5):
        spin = lambda r, a: ((r)*math.cos(a + 1.25*math.log(r + .3)), r*math.sin(a + 1.25*math.log(r + .3)))
        R = np.linspace(.12, 3, 40); lead = [spin(r, j*2*math.pi/5) for r in R]; trail = [spin(r, j*2*math.pi/5 - (.78*math.sin(min((r/3)**.5, 1)*math.pi*.93) + .03)) for r in R]
        arms.append(Polygon([*lead, *trail[::-1]]).buffer(0)); foams.append(claws(LineString(lead), .3, .93, 6, .5, .13, (.1, .45), (.95, .45)))
    ARMS = unary_union(arms); WHIRL = ARMS.union(unary_union(foams)).buffer(.004)
    def eddy(P):
        x, z = P[:, 0], P[:, 2]; r = np.hypot(x, z); a = (np.arctan2(z, x) - 1.25*np.log(r + .3))/(2*np.pi/5); k = a % 1  # 0 behind the front of an arm, 1 before it
        c = print_lines(k*7 + .3, .9); c = blend(c, DEEP, sat((1.1 - r)/1.1)*.8); d = shapely.distance(shapely.points(x, z), WHIRL.boundary)
        return blend(c, FOAM, np.maximum(sat((.05 - d)/.02), shapely.distance(shapely.points(x, z), ARMS) > .01))
    slab("Whirl", WHIRL, flow(WHIRL, .05, lambda x, z: 0*x), SEAS, .024, eddy, loops=(.012, .03), sharp=70)
    for o in PIECE["Whirl"]:
        for v in o.data.vertices:
            v.co.y -= .32*(math.hypot(v.co.x, v.co.z)/3)**2
    # a drop, pointed behind
    tube("Drop", [(0, 0, z) for z in np.linspace(-.5, .22, 24)], lambda q: max(.17*math.sin(math.pi*min(q**1.7, .999))**.8, .004), SEAS, 20, 1, 180, paint=lambda P: blend(np.tile(ICE*.8, (len(P), 1)), FOAM, sat((P[:, 2] - .02)/.05)))
    # light copies of the two pieces that bend: an even net
    for name, shape, step, rim in (("Crest", STRIP, .3, .13), ("Wall", WALL, .34, .16)):
        keep = PIECE.pop(name); before = set(PIECE)
        slab(name, shape, lambda x, z: .02 + .045*sat(shapely.distance(shapely.points(x, z), shape.boundary)/.1), SEAS, step, None, loops=(.1,), sharp=60, rim=rim)
        if name == "Wall":
            banks(.3, (.09,), .17, False); hollow(PIECE["Wall"])
        LIGHT[name] = PIECE.pop(name); PIECE[name] = keep
        for o in LIGHT[name]:
            o.hide_render = True
    GROW.update({"Wall": 4, "Whirl": 2, "Splash": 2, "Spout": 2})

for name, obs in PIECE.items():
    box = np.array([v.co for o in obs for v in o.data.vertices]); print("MESH", name, sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons), box.min(0).round(3), box.max(0).round(3), "light", [len(o.data.polygons) for o in LIGHT.get(name, [])], flush=True)

if SET == "beast":
    CAM = {"face": ((-13, 14, 5), (0, .4, .2), 11, 1300, 1000), "front": ((0, 30, 2), (0, 0, .4), 9, 900, 900), "side": ((40, -8, 2), (0, -9, 0), 38, 1700, 700), "tail": ((-9, -30, -4), (0, -12, -4), 13, 900, 1000), "below": ((-22, 10, -24), (0, -9, 0), 34, 1500, 900)}
    MOST = {"Head": 7500, "Jaw": 3200, "Eyes": 120, "Body": 9000, "Fluke": 2200}
    PLACES = [-i*26.8/13 for i in range(14)]
    if VIEWS == "game":
        game("beast.glb", MOST, 4096, lambda o: chain(o["Body"], PLACES), .12, .4, 1.)
    elif VIEWS == "check":
        check(CAM, "face,side")
    else:
        for o in PIECE["Jaw"]:
            o.matrix_world = Matrix.Translation((0, -1.2, -.4)) @ Matrix.Rotation(math.radians(-30), 4, "X") @ Matrix.Translation((0, 1.2, .4))
        for o in PIECE["Body"]:
            o.matrix_world = Matrix.Translation((0, -1.4, .2)) @ Matrix.Rotation(math.radians(-90), 4, "X")
        for o in PIECE["Fluke"]:
            o.matrix_world = Matrix.Translation((0, -12, -9))
        pictures(CAM)
else:
    CAM = {"wall": ((14, 26, 6), (2.2, .6, 1.5), 8.6, 1100, 800), "back": ((-10, -26, 6), (2.2, .6, 1.5), 8.6, 1100, 800), "all": ((0, -30, 2.4), (6.4, 0, 2.4), 21, 1900, 950), "rings": ((14, -26, 18), (11.5, 0, 3), 13, 1300, 900)}
    MOST = {"Splash": 4200, "Spout": 3000, "Whirl": 2400, "Drop": 120}
    if VIEWS == "game":
        game("water.glb", MOST, 4096, lambda o: (chain(o["Crest"], [7*i/21 for i in range(22)], 2, (-1., 1.)), chain(o["Wall"], [16*i/8 for i in range(9)])), .05, .16, 1.)
    elif VIEWS == "check":
        GRID = {"Crest": (-2.6, 0), "Wall": (0, 0), "Whirl": (9, 3), "Splash": (13, -.5), "Spout": (13, 3), "Drop": (6.8, 5)}  # grown pieces are twice as big in the game
        check({"all": ((0, -30, 7), (6, 0, 7), 44, 1900, 950)}, "all", {n: (x*2, z*2) for n, (x, z) in GRID.items()})
    else:
        for name, x, z in (("Crest", -2.6, 0), ("Wall", 2.2, 0), ("Whirl", 9, 3), ("Splash", 13, -.5), ("Spout", 13, 3), ("Drop", 6.8, 5)):
            for o in PIECE[name]:
                o.matrix_world = Matrix.Translation((x, 0, z))
        for o in PIECE["Wall"]:  # rolled over as the game does it
            for v in o.data.vertices:
                k = max(v.co.z, 0)/.5; at = [0., 0.]; turn = 0.
                for i in range(int(k) + 1):
                    turn = 1.5*(min(k, 8)/8)**1.5 if i == int(k) else 1.5*(i/8)**1.5; w = min(k - i, 1); at[0] += math.sin(turn)*.5*w; at[1] += math.cos(turn)*.5*w
                y = v.co.y; v.co.y = at[0] + y*math.cos(turn); v.co.z = at[1] - y*math.sin(turn)
        pictures(CAM)

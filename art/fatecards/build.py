"""Builds the Fate Cards from shapes.py on the pictures of paint.py: the book, five cards, the great card and its broken pieces.
Blender -b --factory-startup --python-exit-code 1 -P art/fatecards/build.py -- <view> <out.png> [samples] [threads]
Views: see VIEWS; `game` writes one .glb a set into the folder <out>. In the game x stays x, z becomes up (y) and y becomes ahead (-z).
The book lies open, the tops of its pages ahead; a card stands, its face ahead."""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.dont_write_bytecode = True
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import tessellate_polygon
import shapes as S

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
SKIN = os.path.join(HERE, "../renders/fatecards")
random.seed(3)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
PIECE, MATS = {}, {}
HINGE, PAGES = .13, .24


def skin(name):
    if name in MATS: return MATS[name]
    m = MATS[name] = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    def tex(k, raw=True):
        n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(f"{SKIN}/{name}_{k}.png")
        if raw: n.image.colorspace_settings.name = "Non-Color"
        return n.outputs[0]
    c = tex("color", False); t.links.new(c, b.inputs["Base Color"]); t.links.new(tex("metal"), b.inputs["Metallic"]); t.links.new(tex("rough"), b.inputs["Roughness"])
    n = t.nodes.new("ShaderNodeNormalMap"); t.links.new(tex("normal"), n.inputs[1]); t.links.new(n.outputs[0], b.inputs["Normal"])
    v = t.nodes.new("ShaderNodeVectorMath"); v.operation = "MULTIPLY"; t.links.new(c, v.inputs[0]); t.links.new(tex("light"), v.inputs[1])
    t.links.new(v.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .8
    return m


def add(piece, verts, faces, uvs, mat="hand", sharp=40):
    me = bpy.data.meshes.new(piece); me.from_pydata([tuple(v) for v in verts], [], faces)
    layer = me.uv_layers.new(name="UVMap")
    for l in me.loops: layer.data[l.index].uv = uvs[l.vertex_index]
    me.materials.append(skin(mat)); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
    o = bpy.data.objects.new(piece, me); scene.collection.objects.link(o); PIECE.setdefault(piece, []).append(o)
    return o


def rings(piece, rows, uvs, mat="hand", closed=True, caps=(True, True), sharp=40):
    """Rows of the same number of points, joined; caps close the first and the last row. Points run counterclockwise seen from the end."""
    n = len(rows[0]); vs = [p for r in rows for p in r]; uv = [u for r in uvs for u in r]; fs = []
    for r in range(len(rows) - 1):
        for i in range(n if closed else n - 1):
            j = (i + 1) % n; fs.append((r*n + i, r*n + j, r*n + n + j, r*n + n + i))
    for on, r in zip(caps, (0, len(rows) - 1)):
        if not on: continue
        base = len(vs); vs += rows[r]; uv += uvs[r]; tri = tessellate_polygon([[V(p) for p in rows[r]]])
        for t in tri:
            a, b, c = (V(rows[r][i]) for i in t); want = V(rows[-1][0]) - V(rows[0][0]) if len(rows) > 1 else V((0, 0, 1))
            f = [base + i for i in t]; g = (b - a).cross(c - a)
            axis = AXIS if AXIS is not None else want
            if (g.dot(axis) < 0) == (r != 0): f = f[::-1]
            fs.append(tuple(f))
    return add(piece, vs, fs, uv, mat, sharp)


AXIS = None
gold = lambda x, y, B="": S.swatch("gold" + B, .1 + .8*(abs(x*1.7 + .13) % 1), .1 + .8*(abs(y*1.7 + .37) % 1))


def solid(piece, line, place, levels, uv, mat="hand", caps=(True, True), sharp=40):
    """A plate from an outline: levels are (height, shrink function of the line)."""
    global AXIS
    AXIS = place(0, 0, 1) - place(0, 0, 0)
    a, b, c = place(1, 0, 0) - place(0, 0, 0), place(0, 1, 0) - place(0, 0, 0), AXIS
    flip = a.cross(b).dot(c) < 0
    rows, uvs = [], []
    for h, f in levels:
        L = f(line); L = L[::-1] if flip else L; rows.append([place(x, y, h) for x, y in L]); uvs.append([uv(x, y) for x, y in L])
    return rings(piece, rows, uvs, mat, True, caps, sharp)


def inset(d):
    """Moves a counterclockwise line inward by d (corners stay corners)."""
    def f(line):
        out = []; n = len(line)
        for i in range(n):
            p, a, b = V(line[i]), V(line[i - 1]), V(line[(i + 1) % n]); u, w = (p - a).normalized(), (b - p).normalized()
            m = V((-u.y - w.y, u.x + w.x)); m = m.normalized() if m.length > 1e-6 else V((-u.y, u.x)); k = max(m.dot(V((-u.y, u.x))), .4)
            out.append(tuple(p + m*d/k))
        return out
    return f


def ridge(piece, line, place, high, uv, mat, base=0.):
    """A flame spike: its outline rises to a sharp ridge along the middle."""
    n = (len(line) + 1)//2; L = line[:n]; R = [line[-1 - i] if i else line[-1] for i in range(n - 1)] + [line[n - 1]]
    R = [line[len(line) - 1 - i] for i in range(n - 1)] + [line[n - 1]]
    vs, uvs = [], []
    for i, (a, b) in enumerate(zip(L, R)):
        m = ((a[0] + b[0])/2, (a[1] + b[1])/2); h = high*(1 - (i/(n - 1))**2.5)
        for p, z in ((a, base), (m, base + h), (b, base)): vs.append(place(*p, z)); uvs.append(uv(*p))
    fs = [f for i in range(n - 1) for f in ((3*i, 3*i + 1, 3*i + 4, 3*i + 3), (3*i + 1, 3*i + 2, 3*i + 5, 3*i + 4))]
    a, b, c = place(1, 0, 0) - place(0, 0, 0), place(0, 1, 0) - place(0, 0, 0), place(0, 0, 1) - place(0, 0, 0)
    p, q, r = (V(vs[i]) for i in fs[0][:3])
    if (q - p).cross(r - p).dot(c) < 0: fs = [f[::-1] for f in fs]
    add(piece, vs, fs, uvs, mat, 25)


def rim(piece, line, place, wide, high, uv, mat, base=0.):
    """A half-round moulding along a closed line."""
    prof = [(-1, 0), (-.8, .55), (-.35, .95), (.2, .95), (.7, .6), (1, 0)]
    solid(piece, line, place, [(base + h*high, inset(o*wide)) for o, h in prof], uv, mat, (False, False), 50)


def dome(piece, line, place, high, uv, mat, base=0., steps=5):
    solid(piece, line, place, [(base + high*math.sin(math.pi/2*i/steps), lambda L, q=math.cos(math.pi/2*i/steps): [(x*max(q, .02), y*max(q, .02)) for x, y in L]) for i in range(steps + 1)], uv, mat, (False, True), 60)


def eye(piece, place, k, mat="hand", ball=True, relief=1., rays=True, parts=("rays", "rim")):
    """The emblem: a crown of flame spikes, a heavy rim, a bulging eye."""
    B = "" if mat == "hand" else "B"; at = lambda x, y, z: place(x*k, y*k, z*k); g = lambda x, y: gold(x*k, y*k, B)
    if "rays" in parts:
        for r in S.RAYS: ridge(piece, S.ray(*r, n=10), at, .05*relief, g, mat)
    if "rim" in parts: rim(piece, S.almond(S.EYE_W, S.EYE_H), at, .036, .075*relief, g, mat)
    if ball: dome(piece, S.almond(S.EYE_W*.93, S.EYE_H*.92), at, .07*relief, lambda x, y: S.swatch("eye" + B, .5 + x*1.55, .5 - y*1.55), mat)


def plate(piece, face, back, thick, mat="hand"):
    """A card: raised gold frame round a sunk picture, on both sides."""
    t = thick/2
    for side, name in ((1, face), (-1, back)):
        place = lambda u, v, w, s=side: V((-u*s, w*s, v)); uv = lambda x, y: S.card_uv(name, x, y)
        L = S.card()
        rows = [(0, lambda _: S.card(0)), (t*.7, lambda _: S.card(.0)), (t, lambda _: S.card(.009)), (t, lambda _: S.card(.034)), (t*.45, lambda _: S.card(.046))]
        solid(piece, L, place, rows, uv, mat, (False, True), 30)


# ---------------------------------------------------------------- the book
def board(w, h, r=.05):
    return S.arc(w - r, r, r, -90, 0, 4) + S.arc(w - r, h - r, r, 0, 90, 4) + [(0, h), (0, 0)]


CORNER = [(0, 0), (.44, 0), (.5, .035), (.42, .075), (.3, .085), (.245, .13), (.27, .2), (.37, .37), (.2, .27), (.13, .245), (.085, .3), (.075, .42), (.035, .5), (0, .44)]


def cover(piece, s):
    """s = -1 the front (left) cover, 1 the back one. Drawn as seen from outside: u from the spine outward, v up."""
    w, h, t = S.COVER_W, S.COVER_H, S.COVER_T
    place = lambda u, v, z: V((s*(HINGE + u), v - h/2, -z))  # z = 0 the inner side
    _, x0, y0, k = S.COVER_AT
    pic = lambda u, v: ((x0 + u*k)/S.SHEET, 1 - (y0 + (h - v)*k)/S.SHEET); lea = lambda u, v: S.swatch("leather", u/w*.7, v/h)
    solid(piece, board(w, h), place, [(0, inset(.012)), (.012, inset(0)), (t - .02, inset(0)), (t - .006, inset(.006)), (t, inset(.02))], pic, "hand", (False, True), 30)
    inner = lambda u, v, z: V((s*(HINGE + u), v - h/2, z)); solid(piece, board(w, h), inner, [(0, inset(.012)), (.0005, inset(.03))], lea, "hand", (False, True), 30)
    for cu, cv, mu, mv in ((w, 0, -1, 1), (w, h, -1, -1)):
        at = lambda a, b, z, cu=cu, cv=cv, mu=mu, mv=mv: place(cu + .022*-mu + a*mu, cv - .022*mv + b*mv, z)
        g = lambda a, b: gold(a, b)
        solid(piece, CORNER, at, [(-.022, inset(0)), (t + .012, inset(0)), (t + .03, inset(.012)), (t + .03, inset(.022)), (t + .022, inset(.03))], g, "hand", (True, True), 30)
        dome(piece, [(x, y) for x, y in S.arc(0, 0, .05, 0, 345, 15)], lambda a, b, z, at=at: at(a + .125, b + .125, t + .022 + z), .045, g, "hand", 0, 4)
    for v in (.02, h - .02):  # gold at the ends of the spine side
        solid(piece, [(0, -.11), (.16, -.11), (.2, -.06), (.13, 0), (.2, .06), (.16, .11), (0, .11)], lambda a, b, z, v=v: place(a, v + (b + .11 if v < 1 else b - .11), t + z), [(-.005, inset(0)), (.014, inset(0)), (.02, inset(.01))], lambda a, b: gold(a, b), "hand", (False, True), 30)
    eye(piece, lambda x, y, z: place(w/2 + x, h/2 + y, t + z), 1.12)


def spine():
    h = S.COVER_H; n = 14
    prof = [(-HINGE - .02, .012)] + [(-(HINGE + .015)*math.cos(math.pi*i/n), -.05 - .1*math.sin(math.pi*i/n)) for i in range(n + 1)] + [(HINGE + .02, .012)]
    def band(y0, y1, more_, mat_uv, cuts=((0, 0),)):
        rows = []; uvs = []
        for y, o in ((y0, 0), (y0 + .012, more_), (y1 - .012, more_), (y1, 0)):
            rows.append([V((x*(1 + o*1.2), y, z - (o if z < 0 else 0))) for x, z in prof]); uvs.append([mat_uv(i/len(prof), y) for i in range(len(prof))])
        rings("Spine", rows, uvs, "hand", False, (False, False), 35)
    band(-h/2, h/2, .001, lambda q, y: S.swatch("leather", .7 + q*.3, .5 + y/h))
    for y in (-.86, -.46, 0, .46, .86): band(y - (.055 if abs(y) > .8 else .035), y + (.055 if abs(y) > .8 else .035), .022, lambda q, y_: gold(q*.5, y_))
    inner = [V((x, y, .004)) for x, y in ((-HINGE - .02, -h/2), (HINGE + .02, -h/2), (HINGE + .02, h/2), (-HINGE - .02, h/2))]
    add("Spine", inner, [(0, 1, 2, 3)], [S.swatch("leather", .7 + .3*(i in (1, 2)), i//2) for i in range(4)])


def page_uv(u, v):
    _, x0, y0, k = S.PAGE_AT; return (x0 + min(max(u, .004), S.PAGE_W - .004)*k)/S.SHEET, 1 - (y0 + (S.PAGE_H/2 - v)*k)/S.SHEET


def bow(q):
    """Height of the top of an open stack from the gutter (0) to the outer edge (1)."""
    return .03 + PAGES*(math.sin(min(q/.42, 1)*math.pi/2)**.8 - .42*max(q - .42, 0)**1.3/.58**1.3)


def sheet(piece, s, curl, lift, turn=0., n=16):
    """One loose page: it follows the stack, then its outer edge curls up; the corner curls more."""
    vs, uvs = [], []; m = 6
    for up in (0, 1):
        x = z = None
        for j in range(m):
            v = S.PAGE_H*(j/(m - 1) - .5); x, z, a0 = 0., bow(0), None; near = 0
            for i in range(n):
                q = i/(n - 1); d = S.PAGE_W/(n - 1)
                a = math.atan2(bow(min(q + .02, 1)) - bow(q), .02*S.PAGE_W) + (curl*(1 + .5*(j/(m - 1))))*max(q - .35, 0)**1.6*2 + lift*min(q*4, 1) + turn
                if i: x += math.cos(a)*d; z += math.sin(a)*d
                vs.append(V((s*x, v, z + (.004 if up else 0)))); uvs.append(page_uv(q*S.PAGE_W, v))
    fs = [(j*n + i, j*n + i + 1, j*n + n + i + 1, j*n + n + i) for j in range(m - 1) for i in range(n - 1)]
    fs = fs if s > 0 else [f[::-1] for f in fs]; o = m*n
    add(piece, vs, [f[::-1] for f in fs] + [tuple(i + o for i in f) for f in fs], uvs, sharp=80)


def pages(piece, s):
    n = 18; w = S.PAGE_W; h = S.PAGE_H/2; xs = [i/(n - 1) for i in range(n)]
    top = lambda q, v: V((s*(q*w), v, bow(q)))
    vs = [top(q, v) for v in (-h, h) for q in xs]; fs = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]; uv = [page_uv(q*w, v) for v in (-h, h) for q in xs]
    add(piece, vs, fs if s > 0 else [f[::-1] for f in fs], uv, sharp=80)
    for v in (-h, h):  # the cut edges
        vs = [V((s*q*w, v, z)) for q in xs for z in (0, bow(q))]; f2 = [(2*i, 2*i + 2, 2*i + 3, 2*i + 1) for i in range(n - 1)]
        uv = [S.swatch("edge", .1 + q*.8, .95 if k else .95 - bow(q)*2.6) for q in xs for k in (1, 0)]
        add(piece, vs, f2 if (s > 0) == (v < 0) else [f[::-1] for f in f2], uv)
    vs = [V((s*w, v, z)) for v in (-h, h) for z in (0, bow(1))]; f = (0, 2, 3, 1)
    add(piece, vs, [f if s > 0 else f[::-1]], [S.swatch("edge", .05 + .9*(i//2), .95 - .4*(i % 2)) for i in range(4)])
    for curl, lift in ((.55, .015), (1.15, .035), (1.9, .06)): sheet(piece, s, curl, lift)


def block():
    """The pages of the closed book: they stand between the closed covers."""
    x, y, z0, z1 = HINGE - .008, S.PAGE_H/2, .02, S.PAGE_W + .02
    for quad, f in (([(x, -y, z0), (x, -y, z1), (-x, -y, z1), (-x, -y, z0)], 1), ([(-x, y, z0), (-x, y, z1), (x, y, z1), (x, y, z0)], 1), ([(x, -y, z1), (x, y, z1), (-x, y, z1), (-x, -y, z1)], 1)):
        a, b, c, d = map(V, quad); vs = [a, b, c, d]; uv = [S.swatch("edge", u, v) for u, v in ((.05, .05), (.95, .05), (.95, .7), (.05, .7))]
        o = (b - a).cross(c - a); out = (a + b + c + d)/4 - V((0, 0, .6)); add("Block", vs, [(0, 1, 2, 3) if o.dot(out) > 0 else (3, 2, 1, 0)], uv)


def band():
    """The crimson bookmark: down the gutter, over the lower edge, and hanging in a wave."""
    path = [(.0, .8, .09), (.03, .4, .12), (.05, 0, .13), (.06, -.4, .13), (.05, -.72, .14), (.05, -.88, .1), (.06, -.96, -.05), (.03, -1.0, -.3), (.08, -1.06, -.55), (.04, -1.02, -.8), (.1, -1.08, -1.05)]
    P = []
    for a, b, c, d in zip([path[0]] + path, path, path[1:], path[2:] + [path[-1]]):
        for i in range(4):
            t = i/4; P.append(V([.5*(2*q + (r - p)*t + (2*p - 5*q + 4*r - s)*t*t + (3*q - p - 3*r + s)*t**3) for p, q, r, s in zip(a, b, c, d)]))
    P.append(V(path[-1])); vs, uvs = [], []; n = len(P)
    for face in (0, 1):
        for i, p in enumerate(P):
            d = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized(); side = V((1, 0, 0)); up = side.cross(d); q = i/(n - 1)
            for e in (-1, 0, 1): vs.append(p + side*e*.06 + d*(.1 if e and i == n - 1 else 0) + up*(.006 if face else -.006)); uvs.append(S.swatch("crimson", .5 + .4*e, .05 + .9*q))
    fs = [(3*i + j, 3*i + j + 1, 3*i + j + 4, 3*i + j + 3) for i in range(n - 1) for j in (0, 1)]; o = 3*n
    add("Ribbon", vs, fs + [tuple(k + o for k in f[::-1]) for f in fs], uvs, sharp=70)


def leaf(): sheet("Leaf", 1, .5, 0.)


def book(half=False):
    cover("Front", -1); cover("Rear", 1); spine(); pages("PagesLeft", -1); pages("PagesRight", 1); band()


# ---------------------------------------------------------------- the cards
FACES = ("Sun", "Moon", "Star", "Tower", "Wheel")


def cards():
    for name in FACES: plate(name, name, "back", .05)


FRONT = lambda x, y, z: V((-x, z, y))  # on the face of a card, seen from ahead


def great():
    """The great card. Its eye is modelled: a lid above and below that the game turns open round the corners of the eye."""
    plate("Great", "Great", "GreatBack", .05, "great")
    at = lambda x, y, z: FRONT(x, y + .1, z + .012)
    eye("Great", at, .92, "great", ball=False, relief=1.1)
    for sx in (-1, 1):
        for sy in (-1, 1): dome("Great", S.arc(0, 0, .02, 0, 330, 11), lambda a, b, z, sx=sx, sy=sy: FRONT(sx*.352 + a, sy*.7 + b, .024 + z), .018, lambda a, b: gold(a, b, "B"), "great", 0, 3)
    k = .92; dome("Eyeball", S.almond(S.EYE_W*.95*k, S.EYE_H*.97*k), at, .075, lambda x, y: S.swatch("eyeB", .5 + x*1.6, .5 - y*1.6), "great")
    # the lids: half the opening each, a little more curved than the ball, with a heavy lash edge
    for name, s in (("LidTop", 1), ("LidLow", -1)):
        w, h = S.EYE_W*.95*k, S.EYE_H*k; n = 20; vs, uvs = [], []; rows = 6
        for r in range(rows + 1):
            q = r/rows  # 0 at the rim, 1 at the closing edge
            for i in range(n + 1):
                a = math.pi*i/n; x = w*math.cos(a); y = s*h*math.sin(a)**1.35*(1 - q) - s*.0; z = .085*math.sqrt(max(1 - (x/w)**2, 0))*math.sqrt(max(1 - ((1 - q)*.92)**2, 0)) + .008 + (.012*math.sin(a) if r == rows else 0)
                vs.append(at(x, y, z)); uvs.append(gold(x, y, "B") if r > rows - 2 else S.swatch("goldB", .1 + .8*i/n, .1 + .7*q))
        m = n + 1; fs = [(r*m + i, r*m + i + 1, r*m + m + i + 1, r*m + m + i) for r in range(rows) for i in range(n)]
        o = len(vs); add(name, vs + vs, [f if s > 0 else f[::-1] for f in fs] + [tuple(j + o for j in (f[::-1] if s > 0 else f)) for f in fs], uvs*2, "great", 35)


def broken(prefix, seeds, build, mat):
    """The pieces a plate breaks into: cells round the seeds, with gold in the cracks."""
    for i, a in enumerate(seeds):
        build("tmp"); obs = PIECE.pop("tmp"); bm = bmesh.new()
        for o in obs: bm.from_mesh(o.data); bpy.data.objects.remove(o)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); uv = bm.loops.layers.uv.active
        for j, b in enumerate(seeds):
            if i == j: continue
            a3, b3 = V((a[0], 0, a[1])), V((b[0], 0, b[1]))
            cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(a3 + b3)/2, plane_no=b3 - a3, clear_outer=True)
            edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            new = bmesh.ops.triangle_fill(bm, edges=edges, use_beauty=True)["geom"] if edges else []
            for f in new:
                if isinstance(f, bmesh.types.BMFace):
                    for l in f.loops: l[uv].uv = gold(l.vert.co.x + l.vert.co.y, l.vert.co.z, "" if mat == "hand" else "B")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new(prefix); bm.to_mesh(me); bm.free()
        me.materials.append(skin(mat)); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(30))
        o = bpy.data.objects.new(f"{prefix}{i + 1}", me); scene.collection.objects.link(o); PIECE[f"{prefix}{i + 1}"] = [o]


def pieces():
    broken("Shard", [(-.3, .6), (.22, .66), (-.33, .16), (.02, .2), (.36, .24), (-.2, -.22), (.25, -.2), (-.3, -.64), (.12, -.62)], lambda p: plate(p, "Great", "GreatBack", .05, "great"), "great")
    broken("Chip", [(-.22, .5), (.25, .3), (-.2, -.1), (.2, -.5)], lambda p: plate(p, "back", "back", .05), "hand")


def brow():
    eye("Brow", FRONT, 1.)


exec(compile(open(os.path.join(HERE, "show.py")).read(), "show.py", "exec"))

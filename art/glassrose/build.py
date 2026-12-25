"""Builds the Glass Rose: the dagger (thorn stems, crystal blade with three fins, the rose in its guard) and every piece of
its effects (the thorn of a stab in chunks, stems, roses, petals, shards, the rose window). All of it is cut glass: flat
facets that take their colour from the sheet of paint.py.
Blender -b --factory-startup --python-exit-code 1 -P art/glassrose/build.py -- <view> <out.png> [samples] [threads]
Views: front side back three hilt small (the dagger), thorn, roses, window, or game / effects: <out> is then a folder
for the .glb and the baked skin of the dagger."""
import math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector as V

VIEW, OUT, *more = sys.argv[sys.argv.index("--") + 1:]
SAMPLES, THREADS = int(more[0]) if more else 24, int(more[1]) if len(more) > 1 else 4
SKIN = os.path.join(HERE, "../renders/glassrose")
R = random.Random(5)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
KIND = {"rose": (0, 1), "wine": (1, 1), "clear": (0, 0), "stem": (1, 0)}  # column and row (from below) on the sheet
SUN = V((-.45, -.75, .5)).normalized()


# ---------------------------------------------------------------- glass
def glass(name, power, rough=.12, worn=False, metallic=0.):
    """The sheet as a skin. `worn`: with dark corners and bright edges, to be baked."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; N, L = t.nodes, t.links; b = N["Principled BSDF"]
    a, g = N.new("ShaderNodeTexImage"), N.new("ShaderNodeTexImage")
    a.image, g.image = (bpy.data.images.load(f"{SKIN}/{f}.png", check_existing=True) for f in ("glass", "glow")); g.image.colorspace_settings.name = "Non-Color"
    col = a.outputs[0]
    def mix(x, y, fac, kind="MIX"):
        n = N.new("ShaderNodeMix"); n.data_type = "RGBA"; n.blend_type = kind
        for i, q in ((0, fac), (6, x), (7, y)):
            if hasattr(q, "links"):
                L.new(q, n.inputs[i])
            else:
                n.inputs[i].default_value = q
        return n.outputs[2]
    def span(q, *k):
        n = N.new("ShaderNodeMapRange"); L.new(q, n.inputs[0])
        for i, x in enumerate(k):
            n.inputs[i + 1].default_value = x
        return n.outputs[0]
    if worn:
        ao = N.new("ShaderNodeAmbientOcclusion"); ao.samples = 8; ao.inputs["Distance"].default_value = .12
        bev = N.new("ShaderNodeBevel"); bev.samples = 6; bev.inputs["Radius"].default_value = .006
        geo, dot = N.new("ShaderNodeNewGeometry"), N.new("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"
        L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs["Normal"], dot.inputs[1])
        col = mix(mix(col, (.16, .02, .07, 1), .8, "MULTIPLY"), col, span(ao.outputs["AO"], .25, .85, 0, 1))
        edge = mix(col, (1, .93, .95, 1), .42, "SCREEN")
        col = mix(col, edge, span(dot.outputs["Value"], .95, .78, 0, 1))
        cloud = N.new("ShaderNodeTexNoise"); cloud.inputs["Scale"].default_value = 14; cloud.inputs["Detail"].default_value = 4
        where = N.new("ShaderNodeTexCoord"); L.new(where.outputs["Object"], cloud.inputs["Vector"])
        bump = N.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = .06; bump.inputs["Distance"].default_value = .02
        L.new(cloud.outputs[0], bump.inputs["Height"]); L.new(bev.outputs[0], bump.inputs["Normal"]); L.new(bump.outputs[0], b.inputs["Normal"])
        L.new(span(cloud.outputs[0], .3, .7, rough, rough + .16), b.inputs["Roughness"])
    else:
        b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    L.new(col, b.inputs["Base Color"])
    if power:
        L.new(mix(a.outputs[0], g.outputs[0], 1., "MULTIPLY"), b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = power
    return m


HELD = glass("held", 0, .1, True, .1)   # crystal of the dagger
THORN = glass("thorn", 0, .2, True, .35)  # its stems
THORN_LIT = glass("window", .6, .2)
LIT = glass("lit", 1.2)                # everything that belongs to an effect, and the heart of the guard's rose

# ---------------------------------------------------------------- building
PIECE = {}  # name of a piece -> its objects


def cut(piece, verts, faces, kind, mat, along, tone=None):
    """Flat facets. `along(i)`: 0 to 1, from the root of the glass to its rim, for the vertex `i`. How light a facet is
    comes from where it looks, so the cut can be read in any light; or `tone(face number)` says it."""
    verts = [V(p) for p in verts]; c, r = KIND[kind]; vs, fs, uv = [], [], []
    edges = [(f[i], f[(i + 1) % len(f)]) for f in faces for i in range(len(f))]; seen = set(edges)
    odd = sum((b, a) not in seen for a, b in edges) + len(edges) - len(seen)
    if odd:
        print("Error: open or twisted", piece, kind, odd, "of", len(edges))
    if sum(verts[f[0]].dot(verts[f[i]].cross(verts[f[i + 1]])) for f in faces for i in range(1, len(f) - 1)) < 0:
        faces = [f[::-1] for f in faces]  # inside out: the game draws only the outer side
    for j, f in enumerate(faces):
        n = (verts[f[1]] - verts[f[0]]).cross(verts[f[-1]] - verts[f[0]])
        if n.length < 1e-9:
            continue
        lit = min(max(.46 + .36*n.normalized().dot(SUN) + R.uniform(-.2, .2), .04), .93)
        if tone:
            lit = tone(j)
        k = len(vs); mid = sum((verts[i] for i in f), V())/len(f)
        side = (verts[f[1]] - verts[f[0]]).normalized(); wide = max(max(abs((verts[i] - mid).dot(side)) for i in f), 1e-6)
        for i in f:
            u = min(max(lit + (.13 if tone else .06)*(verts[i] - mid).dot(side)/wide, .02), .98)
            uv.append(((c + .01 + .98*u)/2, (r + .012 + .976*min(max(along(i), 0), 1))/2)); vs.append(verts[i])
        fs.append(tuple(range(k, k + len(f))))
    me = bpy.data.meshes.new(piece); me.from_pydata([tuple(p) for p in vs], [], fs); me.materials.append(mat)
    layer = me.uv_layers.new(name="UVMap")
    for l in me.loops:
        layer.data[l.index].uv = uv[l.vertex_index]
    me.validate(); me.shade_flat()
    ob = bpy.data.objects.new(piece, me); scene.collection.objects.link(ob); PIECE.setdefault(piece, []).append(ob)
    return ob


def frame(way, hint=V((0, 0, 1))):
    way = way.normalized(); a = hint - way*hint.dot(way)
    a = a.normalized() if a.length > 1e-3 else way.orthogonal().normalized()
    return a, way.cross(a)


def loft(piece, rows, kind, mat, along, caps=(True, True)):
    """Rings of points with the same number of corners, joined by triangles that lean one way and the other."""
    m = len(rows[0]); vs = [p for r in rows for p in r]; fs = []
    for i in range(len(rows) - 1):
        for k in range(m):
            a, b, c, d = i*m + k, i*m + (k + 1) % m, (i + 1)*m + (k + 1) % m, (i + 1)*m + k
            fs += [(a, b, c), (a, c, d)] if (i + k) % 2 else [(a, b, d), (b, c, d)]
    if caps[0]:
        fs.append(tuple(range(m))[::-1])
    if caps[1]:
        fs.append(tuple(range(len(vs) - m, len(vs))))
    return cut(piece, vs, fs, kind, mat, lambda i: along(i//m/(len(rows) - 1)))


def crystal(piece, root, way, side, long, wide, thick, kind, mat, low=.0, barb=0., root_wide=.5, shift=.18, dark=.2):
    """A long gem-cut point: two bright ground edges, a deep calm table between them that is broken once by a slanted cut, and
    a needle at the end. `side`: where its flat lies. `barb`: a hook on one edge near the root. `dark`: how deep the table is."""
    way = way.normalized(); a, b = frame(way, side); out = []
    for t, w, h, lean in ((0, root_wide, .8, 0), (.07, 1, 1, .1), (.36, .8, .92, -shift), (.62, .56, .7, shift*.6), (.84, .27, .42, 0), (1, .012, .02, 0)):
        c = root + way*long*t; w *= wide; h *= thick; hook = barb*(t == .07)
        table = .5 if t < .6 else .38
        out.append([c + a*(w + hook) - way*hook*.7, c + a*w*(table + lean) + b*h, c + a*w*(lean - table*.8) + b*h, c - a*w*.92, c + a*w*(-lean - table) - b*h, c + a*w*(table*.8 - lean) - b*h])
    m, vs, fs, tones = 6, [p for r in out for p in r], [], []
    light = (.9, dark, .62, .78, dark + .06, .55)
    for i in range(len(out) - 1):
        for k in range(m):
            q = (i*m + k, i*m + (k + 1) % m, (i + 1)*m + (k + 1) % m, (i + 1)*m + k)
            cuts = [q] if k not in (1, 4) else ([(q[0], q[1], q[2]), (q[0], q[2], q[3])] if i % 2 else [(q[0], q[1], q[3]), (q[1], q[2], q[3])])
            for n, f in enumerate(cuts):
                fs.append(f); tones.append(min(max(light[k] + (.24*((i + n) % 2) if len(cuts) > 1 else 0) + R.uniform(-.07, .07), .04), .95))
    fs += [tuple(range(m))[::-1], tuple(range(len(vs) - m, len(vs)))]; tones += [.3, .9]
    cut(piece, vs, fs, kind, mat, lambda i: low + (1 - low)*out_t[i//m], tone=lambda j: tones[j])


out_t = (0, .07, .36, .62, .84, 1)


def stem(piece, path, size, mat=None, corners=6, thorns=(), low=.15, high=.85, kind="stem"):
    """A stem of glass along `path` with `thorns`: (place 0-1, angle round the stem, length)."""
    P = [V(p) for p in path]; n = len(P); mat = mat or LIT; rows, frames = [], []; a = None
    for i, p in enumerate(P):
        way = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized()
        a = (a - way*a.dot(way)).normalized() if a else way.orthogonal().normalized()
        b = way.cross(a); t = i/(n - 1); r = max(size(t) if callable(size) else size, .003); frames.append((p, way, a, b, r))
        rows.append([p + (a*math.cos(2*math.pi*k/corners + i*.5) + b*math.sin(2*math.pi*k/corners + i*.5))*r*(1 + .12*((i*3 + k*5) % 4 - 1.5)/1.5) for k in range(corners)])
    loft(piece, rows, kind, mat, lambda t: low + (high - low)*(.5 + .5*math.sin(t*9)))
    for at, turn, long in thorns:
        p, way, a, b, r = frames[min(int(at*(n - 1)), n - 1)]; out = a*math.cos(turn) + b*math.sin(turn); side = way.cross(out)
        base = p + out*r*.55; wide = min(r*1.25, long*.42); rows = []
        for t, w in ((0, 1.), (.32, .62), (.7, .28), (1, .02)):
            c = base + out*long*t + way*long*(.42*t*t)
            rows.append([c + way*wide*w*1.35, c + side*wide*w*.7, c - way*wide*w*1.35, c - side*wide*w*.7])
        loft(piece, rows, kind, mat, lambda t: .4 + .6*t)


def petal(root, axis, out, long, wide, tilt, cup, curl, thick, cols=4, rows=5, wave=0., cells=None):
    """One petal as a solid shell. `tilt`: how far it leans outward (radians), `cup`: how much it hugs the middle, `curl`: how
    far its rim turns over. `cells`: only these (column, row) of it, to break it into parts that fit. Returns points, faces, and 0-1 from root to rim."""
    side = axis.cross(out).normalized(); mid = []; lean = tilt; p = root.copy(); spine = []
    for j in range(rows + 1):
        t = j/rows; ang = tilt*(.55 + .75*t) + curl*max(t - .6, 0)/.4
        spine.append((p.copy(), (axis*math.cos(ang) + out*math.sin(ang)), (out*math.cos(ang) - axis*math.sin(ang)))); p = p + spine[-1][1]*long/rows
    for j, (q, up, back) in enumerate(spine):
        t = j/rows; w = wide*(.34 + .66*math.sin(min(t*1.35, 1)*math.pi/2))*(1 if j < rows else .74)
        for i in range(cols + 1):
            s = 2*i/cols - 1
            mid.append((q + side*w*s*.5 - back*cup*wide*(s*s)*(.55 + .45*t) - up*(long*.13*s*s*(1 if j == rows else .25*t)) + up*long*(.07*(1 - abs(s)) if j == rows else 0) + back*wave*math.sin(i*2.6 + j)*t, back))
    m = cols + 1; n = len(mid); vs = [q + b*thick*(1 - .75*(k//m)/rows) for k, (q, b) in enumerate(mid)] + [q for q, b in mid]; fs = []
    edges = {}
    for i, j in cells or [(i, j) for j in range(rows) for i in range(cols)]:
        a, b, c, d = j*m + i, j*m + i + 1, (j + 1)*m + i + 1, (j + 1)*m + i
        two = [(a, b, c), (a, c, d)] if (i + j) % 2 else [(a, b, d), (b, c, d)]
        fs += two + [tuple(k + n for k in f[::-1]) for f in two]
        for x, y in ((a, b), (b, c), (c, d), (d, a)):
            if (y, x) in edges:
                del edges[y, x]
            else:
                edges[x, y] = 1
    fs += [(x + n, y + n, y, x) for x, y in edges]  # the walls all round
    return vs, fs, lambda i: ((i % n)//m)/rows


def rose(piece, at, axis, size, open_, mat, kinds=("rose", "rose", "wine"), fine=True, turn=0., layers=None):
    """`open_`: 0 is a closed bud, 1 a full rose. Each layer: petals, start, length, width, how far it leans at 0 and at 1, cup, curl."""
    axis = axis.normalized(); a, b = frame(axis, V((1, .2, .1))); at = V(at)
    for k, (n, far, long, wide, shut, wide_open, cup, curl) in enumerate(layers or (
            (3, .03, .74, .46, .02, .12, .5, .05), (4, .08, .8, .62, .05, .36, .42, .35), (5, .13, .86, .74, .1, .72, .3, .7), (6, .16, .92, .8, .14, 1.18, .2, .8))):
        kind = kinds[min(k*len(kinds)//4, len(kinds) - 1)] if len(kinds) < 4 else kinds[k]
        for i in range(n):
            ang = 2*math.pi*(i + .5*(k % 2))/n + k*.6 + turn; out = a*math.cos(ang) + b*math.sin(ang)
            tilt = shut + (wide_open - shut)*open_ + R.uniform(-.05, .05)*open_
            thick = (.1, .085, .06, .045)[min(k, 3)]*size
            vs, fs, along = petal(at + out*far*size - axis*size*.1*k*open_, axis, out, long*size*R.uniform(.94, 1.06), wide*size, tilt, cup, curl*open_, thick,
                                  *((4, 5) if fine else (2, 3)), wave=.02*size*open_)
            low = (.42, .34, .16, .1)[min(k, 3)]
            cut(piece, vs, fs, kind, mat, lambda i: low + (1 - low)*along(i))


# ---------------------------------------------------------------- the dagger
def spiral(z0, z1, r0, r1, turns, start, n, squash=1.):
    return [((r0 + (r1 - r0)*i/n)*math.cos(start + 2*math.pi*turns*i/n), (r0 + (r1 - r0)*i/n)*squash*math.sin(start + 2*math.pi*turns*i/n), z0 + (z1 - z0)*i/n) for i in range(n + 1)]


def curve(P, n=10):
    """Smooth line through the points."""
    P = [V(p) for p in P]; Q = [P[0]*2 - P[1], *P, P[-1]*2 - P[-2]]; out = []
    for i in range(1, len(Q) - 2):
        a, b, c, d = Q[i - 1:i + 3]
        out += [.5*((2*b) + (c - a)*t + (2*a - 5*b + 4*c - d)*t*t + (3*b - a - 3*c + d)*t**3) for t in (k/n for k in range(n))]
    return out + [P[-1]]


HEART = V((-.1, -.13, .52)); FACE = V((-.28, -.9, .22))


def dagger():
    # the blade, broad at the root, and three fins that stand back from the guard like feathers
    crystal("Dagger", V((.05, 0, .5)), V((.015, 0, 1)), V((1, 0, 0)), 2.5, .26, .1, "clear", HELD, low=.02, barb=.13)
    crystal("Dagger", V((-.07, .0, .62)), V((-.05, 0, 1)), V((1, 0, 0)), 1.25, .1, .06, "rose", HELD, low=.25, dark=.3)
    for ang, long, wide, z in ((24, 1.32, .15, .5), (43, 1.05, .125, .56), (64, .72, .1, .62)):
        a = math.radians(ang); way = V((-math.sin(a), 0, -math.cos(a)))
        crystal("Dagger", V((-.2, .02, z)) + way*.02, way, V((-math.cos(a), 0, math.sin(a))), long, wide, .06, "clear", HELD, low=.05)
    # grip: a dark core with two stems wound round it, thorns only where no finger lies
    prof = [(-.62, .07), (-.45, .1), (-.2, .118), (.05, .122), (.25, .108), (.42, .12)]
    loft("Dagger", [[V((r*math.cos(2*math.pi*k/10 + i*.3), r*.84*math.sin(2*math.pi*k/10 + i*.3), z)) for k in range(10)] for i, (z, r) in enumerate(prof)], "wine", THORN, lambda t: .3)
    for start, turns, size in ((0, 3.2, .036), (math.pi, 3.2, .028), (1.3, -2.1, .018)):
        stem("Dagger", spiral(-.6, .4, .1, .13, turns, start, 44, .86), size, THORN, 5, [(.05, 1.2, .07), (.95, 2., .1)])
    # the claw: stems rise out of the grip, close round the rose and end in long thorns
    claws = (
        [(.1, -.05, .32), (.27, -.12, .42), (.36, -.22, .62), (.24, -.36, .84), (.02, -.4, .93)],
        [(-.1, -.06, .3), (-.34, -.12, .3), (-.52, -.24, .44), (-.5, -.4, .66), (-.32, -.46, .84)],
        [(.02, -.1, .3), (.1, -.28, .24), (.02, -.44, .27), (-.12, -.52, .36)],
        [(.1, .05, .32), (.29, .12, .44), (.34, .2, .66), (.2, .22, .86), (.04, .17, .98)],
        [(-.1, .06, .3), (-.34, .13, .34), (-.44, .2, .56), (-.3, .24, .8), (-.12, .18, .94)],
        [(.12, 0, .34), (.36, 0, .36), (.52, 0, .5), (.6, 0, .74)],
        [(-.1, 0, .36), (-.3, 0, .5), (-.36, 0, .78), (-.3, 0, 1.08)],
    )
    for k, P in enumerate(claws):
        n = len(P); path = curve(P, 6)
        stem("Dagger", path, lambda t: .052*(1 - t)**.7 + .004, THORN, 6, [(.38, 1. + k*2.1, .13), (.62, 3.2 + k*1.7, .11), (.8, .4 + k, .07)])
    # the open rose in the claw, half a bud on the other face, a closed bud at the end of the grip
    rose("Dagger", HEART, FACE, .43, .9, HELD, ("rose", "rose", "wine", "wine"))
    rose("Dagger", V((-.04, .1, .54)), V((-.2, .9, .3)), .27, .5, HELD, ("rose", "rose", "wine", "wine"), fine=False)
    rose("Dagger", V((0, 0, -.6)), V((0, 0, -1)), .31, .16, HELD, ("rose", "rose", "rose", "wine"), fine=False)
    for i in range(4):
        a = 2*math.pi*i/4 + .4; stem("Dagger", curve([(.05*math.cos(a), .05*math.sin(a), -.56), (.12*math.cos(a), .12*math.sin(a), -.66), (.1*math.cos(a), .1*math.sin(a), -.86)], 4), lambda t: .032*(1 - t) + .003, THORN, 5)
    # the accent: a small light shut in by the inner petals
    rose("Heart", HEART + FACE.normalized()*.1, FACE, .27, .35, LIT, ("rose",)*4, layers=((3, .02, .8, .5, .02, .1, .5, .05), (4, .1, .85, .62, .05, .5, .4, .3)))


# ---------------------------------------------------------------- the effects
LANCE = 5.   # length of the thorn a stab leaves in the air
BREAKS = (0, .13, .3, .47, .66, .84, 1)


def lance():
    """The thorn of a stab, already broken: chunks whose torn faces fit each other, some with a side thorn."""
    rows = []
    for i, t in enumerate(BREAKS):
        w = .3*(.45 + .55*min(t/.13, 1))*(1 - max(t - .13, 0)/.87)**.8 + .004; torn = 0 if i in (0, len(BREAKS) - 1) else .3
        rows.append([V((w*q*math.cos(2*math.pi*k/7 + .3*i), w*.8*q*math.sin(2*math.pi*k/7 + .3*i), LANCE*t + torn*R.uniform(-1, 1)*(1 - .5*t))) for k in range(7) for q in (R.uniform(.82, 1.14),)])
    for i in range(len(rows) - 1):
        name, (a, b) = f"Lance{i + 1}", rows[i:i + 2]; ca, cb = (sum(r, V())/7 for r in (a, b)); vs = a + b + [ca, cb]; fs = []
        for k in range(7):
            n = (k + 1) % 7
            fs += [(k, n, 7 + n), (k, 7 + n, 7 + k)] if (i + k) % 2 else [(k, n, 7 + k), (n, 7 + n, 7 + k)]
            fs += [(n, k, 14), (7 + k, 7 + n, 15)]
        cut(name, vs, fs, "rose", LIT, lambda j: BREAKS[i] + (BREAKS[i + 1] - BREAKS[i])*(j >= 7 and j != 14) + .1)
        if 0 < i < 5:
            ang = i*2.3; out = V((math.cos(ang), math.sin(ang)*.8, 0)); at = (ca + cb)/2 + out*.08; long = (1.05, .85, .75, .5)[i - 1]
            crystal(name, at, out*.8 + V((0, 0, 1)), V((0, 0, 1)), long*1.15, .1*(1.25 - .14*i), .08, "rose", LIT, low=.35, dark=.35)
            crystal(name, at - out*.16 - V((0, 0, .1)), V((0, 0, 1)) - out*(.6 + .1*i) + V((out.y, -out.x, 0))*.5, V((0, 0, 1)), long*.7, .08*(1.25 - .14*i), .06, "rose", LIT, low=.4, dark=.35)


PETAL = (  # which cells of the giant petal belong to which chunk: (column, row)
    [(0, 0), (1, 0), (2, 0), (3, 0), (1, 1), (2, 1), (3, 1), (3, 2)],
    [(0, 1), (0, 2), (1, 2), (0, 3), (1, 3), (0, 4), (1, 4), (0, 5)],
    [(2, 2), (2, 3), (3, 3), (2, 4), (3, 4), (1, 5), (2, 5), (3, 5)])


def window():
    """A round church window: eight pointed arches of thorn stems round a small rosette, and the glass that stands in them."""
    ring = lambda r, a, y=0.: V((r*math.cos(a), y, r*math.sin(a)))
    n, step = 8, math.pi/4
    outer = []
    for k in range(n):
        a = k*step
        outer += [ring(1.5, a - step/2), ring(1.68, a - step*.34), ring(1.82, a - step*.16), ring(1.98, a), ring(1.82, a + step*.16), ring(1.68, a + step*.34)]
    stem("Frame", outer + outer[:1], .062, THORN_LIT, 5, [((k*6 + 3)/48, 1.57*(k % 2)*2, .17) for k in range(n)])
    stem("Frame", [ring(.78 + .05*math.cos(i*step*2), i*step/2, -.02) for i in range(17)], .05, THORN_LIT, 5)
    for k in range(n):
        a = (k - .5)*step
        stem("Frame", [ring(.3, a), ring(.75, a + .05, -.03), ring(1.15, a - .04), ring(1.5, a)], .045, THORN_LIT, 5, [(.7, k*1.3, .12)])
    def pane(name, P, kind, low, high):
        mid = sum(P, V())/len(P); m = len(P); vs = [p + V((0, y, 0)) for y in (-.03, .03) for p in P] + [mid + V((0, y, 0)) for y in (-.075, .075)]
        far = max((p - V()).length for p in P); near = min(p.length for p in P); fs = []
        for i in range(m):
            j = (i + 1) % m; fs += [(i, j, 2*m), (m + j, m + i, 2*m + 1), (j, i, m + i, m + j)]
        cut(name, vs, fs, kind, LIT, lambda i: low + (high - low)*(vs[i].length - near)/max(far - near, 1e-3))
    out = [ring(.84, -step*.42), ring(1.17, -step*.45), ring(1.46, -step*.43), ring(1.63, -step*.32), ring(1.77, -step*.15), ring(1.9, 0), ring(1.77, step*.15), ring(1.63, step*.32), ring(1.46, step*.43), ring(1.17, step*.45), ring(.84, step*.42)]
    pane("PaneRose", out, "rose", .3, .95); pane("PaneWine", out, "wine", .4, .97)
    pane("PaneClear", [ring(.3, -step*.36), ring(.74, -step*.42), ring(.76, 0), ring(.74, step*.42), ring(.3, step*.36)], "clear", .3, .9)


def effects():
    lance(); window()
    stem("Stem", [(.07*math.sin(math.pi*t), .03*math.sin(2*math.pi*t), t) for t in (i/7 for i in range(8))], .085, None, 6, [(.25, .4, .42), (.75, 3.3, .36)], .2, .8)
    stem("StemTip", [(.16*t*t, 0, t) for t in (i/7 for i in range(8))], lambda t: .085*(1 - t)**.8 + .004, None, 6, [(.35, 2.6, .34)], .2, .95)
    up = V((0, 0, 1))
    rose("Bud", (0, 0, 0), up, 1, .08, LIT, fine=False, layers=((3, .02, .8, .5, .02, .1, .5, 0), (4, .07, .95, .7, .1, .3, .4, .1)), kinds=("rose", "rose", "rose", "wine"))
    rose("Bloom", (0, 0, 0), up, 1, .95, LIT, fine=False, kinds=("rose", "rose", "rose", "wine"))
    for name, cells in zip(("PetalA", "PetalB", "PetalC"), PETAL):
        vs, fs, along = petal(V(), up, V((0, -1, 0)), 1, .9, .1, .28, .7, .05, 4, 6, .015, cells)
        cut(name, vs, fs, "rose", LIT, lambda i: .12 + .88*along(i))
    for name, k, long in (("ShardA", 3, 1.), ("ShardB", 4, .8), ("ShardC", 5, .6)):
        rim = [V((math.cos(2*math.pi*i/k + R.uniform(-.3, .3))*.32*R.uniform(.7, 1.2), 0, math.sin(2*math.pi*i/k)*.5*long*R.uniform(.8, 1.2))) for i in range(k)]
        vs = rim + [V((.04, -.07, .06)), V((-.03, .06, -.05))]
        cut(name, vs, [f for i in range(k) for f in ((i, (i + 1) % k, k), ((i + 1) % k, i, k + 1))], "clear" if k == 4 else "rose", LIT, lambda i: .55 + .4*(i < k))


def extras():
    """What came after the first upload: the bright bevel and the veins of the giant petal, and the splinters it breaks into."""
    up = V((0, 0, 1)); vs, _, _ = petal(V(), up, V((0, -1, 0)), 1, .9, .1, .28, .7, .05, 4, 6, .015)
    mid = [(a + b)/2 for a, b in zip(vs, vs[len(vs)//2:])]; at = lambda i, j: mid[j*5 + i]
    rim = [at(0, j) for j in range(7)] + [at(i, 6) for i in (1, 2, 3)] + [at(4, j) for j in range(6, -1, -1)]
    stem("PetalEdge", rim, .017, None, 4, (), .8, 1, "clear")
    for path in ([at(2, j) for j in range(7)], [at(2, 1), at(1, 2), at(1, 3), at(0, 4)], [at(2, 2), at(3, 3), at(3, 4), at(4, 5)]):
        stem("PetalEdge", path, .009, None, 4, (), .7, .95, "rose")
    for name, kind in (("Splinter", "rose"), ("SplinterClear", "clear")):
        for way, long in ((up, .64), (-up, .36)):
            crystal(name, V((0, 0, -.14)), way, V((0, 1, 0)), long, .1, .06, kind, LIT, .35, 0, 1, .2, .3)


def spread(view):
    """The pieces as they stand together in the game."""
    effects(); extras(); shown = []
    def put(piece, at=(0, 0, 0), turn=Matrix(), size=1.):
        for o in PIECE[piece]:
            c = o.copy(); scene.collection.objects.link(c); c.matrix_world = Matrix.Translation(at) @ turn @ Matrix.Scale(size, 4); shown.append(c)
    lie = Matrix.Rotation(math.pi/2, 4, "Y")
    if view == "thorn":
        for i in range(6):
            put(f"Lance{i + 1}", (-3, 0, 1.4), lie); put(f"Lance{i + 1}", (-3.4 + i*.28, 0, -.2 + .1*(i % 2)), lie)
        for i, n in enumerate(("Stem", "Stem", "StemTip")):
            put(n, (-3 + i, 0, -1.5), lie)
        for i, n in enumerate(("ShardA", "ShardB", "ShardC")):
            put(n, (1 + i, 0, -1.5))
        put("Splinter", (.3, 0, -1.5)); put("SplinterClear", (3.6, 0, -1.5))
    elif view == "roses":
        put("Bud", (-3, 0, -.5), size=1.2); put("Bloom", (-1.2, 0, -.5), size=1.2)
        for n, lean, far, long in ((3, -.05, .1, 1.9), (5, .12, .3, 2.1), (6, .5, .45, 2.3), (7, .95, .5, 2.4)):
            for i in range(n):
                t = Matrix.Rotation(2*math.pi*i/n + n, 4, "Z")
                for piece in ("PetalA", "PetalB", "PetalC", "PetalEdge"):
                    put(piece, V((1.9, 0, -1)) + t @ V((0, -far, 0)), t @ Matrix.Rotation(lean, 4, "X"), long)
    else:
        put("Frame"); put("Bloom", (0, -.1, 0), Matrix.Rotation(math.pi/2, 4, "X"), .3)
        for k in range(8):
            t = Matrix.Rotation(-k*math.pi/4, 4, "Y"); put("PaneRose" if k % 2 else "PaneWine", turn=t); put("PaneClear", turn=t)
    for o in [o for obs in PIECE.values() for o in obs]:
        o.hide_render = True


exec(compile(open(os.path.join(HERE, "show.py")).read(), "show.py", "exec"))

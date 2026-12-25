"""Builds the Leviathan's Anchor: an anchor as long as a man, ground to a greatsword. Great waves are carved into its blade, a red
eye sits in the crown, the hilt is a breaking wave with a whale's tail as its pommel. Blade and hilt part, a chain joins them.
SHAPELY=<folder with shapely> Blender -b --factory-startup --python-exit-code 1 -P art/leviathansanchor/build.py -- <views> <out folder> [samples] [threads]
Views (with commas): front three back side head hilt small, or game: anchor.glb with its skin, then check: pictures of that.
Sword space: grip at the origin, tip along +Z, edges along X."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "kit.py")).read())
import shapely.affinity

STEEL = material("steel", (.16, .22, .28), (.8, .92, .97), (.008, .025, .04), 1., .27, .016)
KEEN = material("keen", (.5, .74, .82), (.95, 1, 1), (.05, .12, .16), .9, .2, .012, grain=.04)
IRON = material("iron", (.05, .085, .11), (.42, .56, .62), (.006, .012, .016), 1., .42, .022, grain=.22)
SEAS = material("seas", None, None, (.002, .012, .02), .25, .3, grain=.05)
ENAMEL = material("enamel", (.012, .13, .19), (.25, .7, .78), (.002, .014, .024), .3, .26, .014, grain=.04)
ROPE = material("rope", (.40, .43, .40), (.72, .76, .72), (.05, .06, .06), 0., .8, .02, grain=.3, scale=60)
SHELL = material("shell", (.36, .42, .4), (.8, .86, .82), (.02, .03, .035), 0., .85, .02, grain=.4, scale=60)
RED = material("red", (.7, .012, .02), (1, .3, .25), (.12, .0, .004), .1, .1, .012, light=(1, .03, .04), strength=.35, grain=0)

FINE = .009  # how fine the waves are cut

# ---------------------------------------------------------------- outlines, (x, z), right half from the hilt to the tip
SIDE = curve([(.0, .82), (.0, .82), (.62, .86), (.98, 1.22), (.98, 1.22), (.86, 1.5), (.8, 1.86), (.8, 1.86), (.98, 2.02), (1.12, 1.86), (1.12, 1.86), (1.18, 2.12), (1.04, 2.42), (1.04, 2.42), (.93, 2.36), (.78, 2.5), (.78, 2.5), (.7, 3.1), (.6, 3.72), (.56, 4.12), (.56, 4.12),
              (.62, 4.34), (.8, 4.44), (1.0, 4.36), (1.1, 4.16), (1.1, 4.16), (1.32, 3.84), (1.78, 3.42), (1.78, 3.42), (1.82, 3.98), (1.66, 4.6), (1.3, 5.2), (.72, 5.86), (.0, 6.62), (.0, 6.62)], .04)
mirror = lambda P: Polygon([*P, *[(-x, z) for x, z in reversed(P)]]).buffer(0)
BODY = mirror(SIDE)
PANEL = mirror(curve([(0, 1.02), (0, 1.02), (.52, 1.04), (.68, 1.3), (.6, 1.8), (.58, 2.5), (.52, 3.1), (.43, 3.72), (.36, 4.2), (.36, 4.2), (.0, 4.42), (.0, 4.42)], .04))
CROWN = mirror(curve([(0, 4.62), (0, 4.62), (.44, 4.6), (.86, 4.72), (1.2, 4.5), (1.46, 4.06), (1.46, 4.06), (1.4, 4.56), (1.06, 5.08), (.56, 5.62), (0, 6.12), (0, 6.12)], .04))
CREST_BAR = mirror(curve([(0, 4.34), (0, 4.34), (.32, 4.18), (.56, 4.1), (.56, 4.1), (.6, 4.36), (.4, 4.52), (.0, 4.72), (.0, 4.72)], .04))
FIELDS = PANEL.union(CROWN).buffer(-.03)
edge = BODY.boundary
KEEN_ZONE = BODY.difference(BODY.buffer(-.085))


def thick(x, z):
    """Half the thickness: a long bevel from the edge up to a ridge, thickest in the crown."""
    d = shapely.distance(shapely.points(x, z), edge); body = .15 + .085*np.exp(-((z - 4.6)/.75)**2) + .03*np.exp(-((z - 1.1)/.35)**2)
    return .008 + (body - .008)*np.minimum(sat(d/.085)*.42 + .58*sat((d - .1)/.2)**.8, 1)


slab("Blade", BODY.buffer(-.08), lambda x, z: np.where(shapely.contains(FIELDS, shapely.points(x, z)), .05, thick(x, z)), STEEL, .03)
slab("Blade", KEEN_ZONE, thick, KEEN, .03, loops=(.012, .035))
# a raised line runs round both fields
for field in (PANEL, CROWN):
    slab("Blade", field.buffer(.035, join_style=2).difference(field.buffer(-.012)), lambda x, z: thick(x, z) + .012, IRON, .025, loops=(.012,))

# the great waves run up the blade, one behind the other
WAVES = [(.02*(-1)**i, 4.0 - i*.43, .52 + .035*i, (-1)**i) for i in range(8)]
seen = {}
def waves(which):
    def high(x, z):
        return .085 + carve(x, z, which)[0]
    return high
def wet(which):
    return lambda P: carve(P[:, 0], P[:, 2], which)[1]
slab("Blade", PANEL, waves(WAVES), SEAS, FINE, wet(WAVES), loops=(.01,), sharp=60)
CROWN_WAVES = [(.1, 5.62, .3, -1), (-.34, 5.42, .42, 1), (.34, 5.42, .42, -1), (-.62, 4.86, .5, 1), (.62, 4.86, .5, -1)]
slab("Blade", CROWN, lambda x, z: .15 + carve(x, z, CROWN_WAVES)[0], SEAS, FINE, wet(CROWN_WAVES), loops=(.01,), sharp=60)
slab("Blade", CREST_BAR, lambda x, z: .16 + .1*sat(shapely.distance(shapely.points(x, z), CREST_BAR.boundary)/.12)**.7, STEEL, .025)
# the eye in the crown: heavy lids of steel, a slit of red
LID = mirror(curve([(0, 5.62), (0, 5.62), (.17, 5.3), (.36, 5.02), (.36, 5.02), (.2, 4.82), (.0, 4.6), (.0, 4.6)], .03)); HOLE = mirror(curve([(0, 5.36), (0, 5.36), (.11, 5.14), (.17, 5.0), (.11, 4.88), (.0, 4.72), (.0, 4.72)], .03))
slab("Blade", LID.difference(HOLE), lambda x, z: .19 + .1*np.minimum(sat(shapely.distance(shapely.points(x, z), LID.boundary)/.1)**.7, .35 + .65*sat(shapely.distance(shapely.points(x, z), HOLE)/.05)), STEEL, .02)
slab("Gem", HOLE.buffer(.02), lambda x, z: .19 + .085*sat(1 - np.maximum(abs(x)/.19 + abs(z - 5.03)/.4, 0))**.7, RED, .02, sharp=20)
# the foot of the blade: a tang with an eye for the chain
slab("Blade", mirror([(0, .5), (.2, .5), (.26, .7), (.34, .95), (0, .95)]).difference(Point(0, .66).buffer(.075)), lambda x, z: .02 + .09*sat(shapely.distance(shapely.points(x, z), Point(0, .7).buffer(.24).boundary)/.05), IRON, .03, loops=(.01,))

# ---------------------------------------------------------------- the hilt: a wave that breaks to both sides
HORN = curve([(0, .3), (0, .3), (.3, .32), (.42, .52), (.78, .62), (1.16, .58), (1.5, .78), (1.62, 1.16), (1.5, 1.5), (1.5, 1.5), (1.42, 1.2), (1.2, 1.06), (.98, 1.1), (.82, 1.0), (.5, 1.02), (.26, 1.2), (.0, 1.3), (.0, 1.3)], .04)
GUARD = mirror(HORN); INNER = GUARD.buffer(-.1, join_style=2).intersection(shapely.box(-1.36, 0, 1.36, 2))
def guard_high(x, z):
    """Chiselled like a roof: straight faces that meet in a sharp ridge, low where the waves are let in."""
    d = shapely.distance(shapely.points(x, z), GUARD.boundary); return .015 + .62*np.minimum(d, .5)*(1 - .3*sat(abs(x)/1.5)) + .1*np.exp(-(x/.45)**2)*sat(d/.1)
slab("Hilt", GUARD, guard_high, STEEL, .022, sharp=22)
# a wave lies on each arm: its body runs out to the horn, its crest curls back over the blade
for side in (1, -1):
    ARM = [(side*1.2, .84, .36, side), (side*.86, .8, .46, side), (side*.48, .74, .5, side)]
    shape = unary_union([shapely.affinity.translate(shapely.affinity.scale(WAVE.union(FINGERS), s*q, s, origin=(0, 0)), cx, cz) for cx, cz, s, q in ARM]).intersection(GUARD.buffer(-.02).union(shapely.affinity.translate(GUARD.buffer(.02), 0, .13))).intersection(shapely.affinity.scale(Point(0, .8).buffer(1, 64), 1.4, 1.1)).buffer(-.004)
    slab("Hilt", shape, lambda x, z: np.maximum(guard_high(x, z), .06) + .045 + carve(x, z, ARM)[0]*1.3, SEAS, FINE, wet(ARM), loops=(.01,), sharp=60)
BOSS = mirror(curve([(0, .34), (0, .34), (.2, .6), (.32, .86), (.32, .86), (.16, 1.12), (0, 1.42), (0, 1.42)], .03))
slab("Hilt", BOSS, lambda x, z: .3 + .1*sat(shapely.distance(shapely.points(x, z), BOSS.boundary)/.07)**.7, IRON, .025)
STONE = mirror([(0, .62), (.15, .86), (0, 1.12)])
slab("Hilt", STONE, lambda x, z: .39 + .08*sat(1 - abs(x)/.15 - abs(z - .86)/.26), ENAMEL, .025, sharp=15)

# what grew on it in the deep: barnacles on one shoulder of the crown and at the foot
for x, z, r in ((-1.2, 4.62, .1), (-1.33, 4.42, .075), (-1.08, 4.83, .07), (-1.36, 4.6, .055), (-1.18, 4.42, .05), (.62, 1.62, .08), (.7, 1.78, .055), (.71, 1.52, .05)):
    for face in (1, -1):
        y = float(thick(np.array([x]), np.array([z]))[0]) - .02
        prof = ((1, 0), (.86, .5), (.6, 1.0), (.42, 1.02), (.36, .55), (.02, .45)); A = 14; vs = []
        for q, up in prof:
            vs += [(x + r*q*math.cos(2*math.pi*k/A)*(1 + .05*(-1)**k*(q > .5)), face*(y + r*.95*up), z + r*q*math.sin(2*math.pi*k/A)*(1 + .05*(-1)**k*(q > .5))) for k in range(A)]
        add("Blade", vs, [(i*A + k, i*A + (k + 1) % A, i*A + A + (k + 1) % A, i*A + A + k) for i in range(len(prof) - 1) for k in range(A)], SHELL, 50)

# grip: a core, rope wound round it, bands of iron
LOW = -1.95
tube("Hilt", [(0, 0, LOW + .1), (0, 0, .4)], .115, IRON, 12)
turns = 25
tube("Hilt", [(.125*math.cos(2*math.pi*q*turns), .125*math.sin(2*math.pi*q*turns), -1.62 + 1.82*q) for q in np.linspace(0, 1, turns*18)], .05, ROPE, 8, .8)
for z, r, h in ((.27, .21, .07), (-.72, .19, .05), (-1.68, .2, .07)):
    tube("Hilt", [(0, 0, z - h), (0, 0, z - h*.6), (0, 0, z + h*.6), (0, 0, z + h)], lambda q, r=r: r*(.86 if q in (0, 1) else 1), STEEL, 24)
# pommel: the tail of a whale, bent as it is before it slaps, and the shackle for the chain
TAIL = mirror(curve([(0, -2.28), (0, -2.28), (.16, -2.46), (.42, -2.6), (.78, -2.62), (1.0, -2.46), (1.0, -2.46), (.86, -2.24), (.6, -2.04), (.3, -1.92), (.14, -1.72), (0, -1.66), (0, -1.66)], .03))
def tail_high(x, z):
    d = shapely.distance(shapely.points(x, z), TAIL.boundary); return .012 + .14*sat(d/.2)**.75*np.exp(-(x/.8)**2)
slab("Hilt", TAIL, tail_high, STEEL, .025)
slab("Hilt", TAIL.buffer(-.075), lambda x, z: tail_high(x, z) + .012 + .008*np.cos(np.arctan2(z + 1.7, abs(x) + .02)*26), ENAMEL, .018, loops=(.012,))
for o in PIECE["Hilt"][-2:]:
    for v in o.data.vertices:
        v.co.y += .3*max(abs(v.co.x) - .15, 0)**1.6
# one link of the chain, lying along Z, 0.42 long: it is copied in the game
a, b, n = .105, .115, 14
ring = [(a*math.cos(t), 0, b + a*math.sin(t)) for t in np.linspace(0, math.pi, n)] + [(a*math.cos(t), 0, -b + a*math.sin(t)) for t in np.linspace(math.pi, 2*math.pi, n)]
tube("Link", ring, .042, IRON, 10, closed=True); tube("Link", [(-a, 0, 0), (a, 0, 0)], .03, IRON, 8)
if VIEWS not in ("game", "check"):
    for i in range(9):
        o = PIECE["Link"][0].copy(); scene.collection.objects.link(o); o.matrix_world = Matrix.Translation((0, 0, -1.9 - .32*(i + 1))) @ Matrix.Rotation(math.pi/2*(i % 2), 4, "Z")
    for o in PIECE["Link"]:
        o.hide_render = True
for name, obs in PIECE.items():
    box = np.array([v.co for o in obs for v in o.data.vertices]); print("MESH", name, sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons), box.min(0).round(3), box.max(0).round(3), flush=True)

CAM = {"front": ((0, -14, 1.9), (0, 0, 1.9), 9.8, 800, 1800), "three": ((-7, -11, 4), (0, 0, 1.9), 9.8, 900, 1800), "side": ((13, -2, 2), (0, 0, 1.9), 9.8, 420, 1800), "head": ((-3, -11, 6.5), (0, 0, 4.7), 4.6, 1500, 1500),
       "hilt": ((-3, -11, 2), (0, 0, .3), 5.4, 1200, 1600), "small": ((-3, -11, 2.5), (0, 0, 1.9), 9.8, 180, 380)}
if VIEWS == "game":
    game("anchor.glb", {"Blade": 9500, "Gem": 300, "Hilt": 9000, "Link": 420})
elif VIEWS == "check":
    check(CAM, "head,three,hilt")
else:
    pictures(CAM)

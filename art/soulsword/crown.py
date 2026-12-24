"""The broken king's crown that goes with the soul sword, in the sword's own paint. Two uses:
python3 -B crown.py                                   paints crown.png (needs numpy, scipy, pillow)
Blender -b --factory-startup --python-exit-code 1 -P crown.py -- [look]     builds soulcrown.glb"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import numpy as np
from outlines import curve

FRAME = (-1.1, 1.1, -1.1, 1.1)  # the picture in studs; every piece stands upright in it


def closed(x, *parts):
    P = [(u + x, v) for p in parts for u, v in curve(p)[:-1]]
    return P if sum(a[0]*b[1] - b[0]*a[1] for a, b in zip(P, P[1:] + P[:1])) > 0 else P[::-1]


def shard(x, wide, low, high):
    """Four-sided, with hollow flanks: longest above its widest place, which is at height 0."""
    return closed(x, [(0, high), (-wide*.3, high*.5), (-wide*.62, high*.16), (-wide, 0)], [(-wide, 0), (-wide*.55, low*.24), (0, low)],
                  [(0, low), (wide*.55, low*.24), (wide, 0)], [(wide, 0), (wide*.62, high*.16), (wide*.3, high*.5), (0, high)])


def thorned(x):
    """A splinter of the ring: pointed at both ends, thorns on its upper side (left here)."""
    left, z = [], -1.04
    half = lambda z: .085*max(1 - abs((z + .25)/1.32)**1.7, 0)
    parts, here = [], (0, -1.04)
    for z, tall in ((-.62, .1), (-.2, .15), (.12, .08), (.46, .12), (.72, .06)):
        foot, tip, next_ = (-half(z - .12), z - .12), (-half(z) - tall, z + .1), (-half(z + .06), z + .05)
        parts += [[here, foot], [foot, (-half(z) - tall*.35, z), tip], [tip, next_]]
        here = next_
    parts += [[here, (-half(.9), .9), (0, 1.05)], [(0, 1.05), (half(.6), .6), (half(.1), .1), (half(-.4), -.4), (half(-.8), -.8), (0, -1.04)]]
    return closed(x, *parts)


LONG, SHORT, RING = -.72, -.12, .55  # where the pieces stand in the picture
MID = -.33  # the widest place of the long shard
PIECES = {"long": [(u, v + MID) for u, v in shard(LONG, .2, -.72, 1.38)], "short": [(u, v - .3) for u, v in shard(SHORT, .15, -.62, 1.0)],
          "ring": thorned(RING)}
GEM = [(LONG, MID + .2), (LONG - .105, MID), (LONG, MID - .2), (LONG + .105, MID)]


def paint():
    import paint as sword
    sword.FRAMES["crown"] = (*FRAME, 1024, 1024)
    s = sword.Sheet("crown")
    for name, x, wide, mid in (("long", LONG, .2, MID), ("short", SHORT, .15, -.3)):
        P = PIECES[name]
        s.fine = .8 if name == "short" else 1
        m, d = s.plate(P, .045)
        ax, z = np.abs(s.X[None] - x), s.Z[:, None]
        lo, hi = min(p[1] for p in P), max(p[1] for p in P)
        # green depth where it is widest, pale towards both points, like the blade
        s.mix("green", m*.75*np.exp(-(ax/(wide*.4))**2)*np.interp(z, (lo, mid - .1, mid + .3, hi), (.1, 1, .8, 0)))
        s.mix("rim", m*np.interp(z, (lo, mid - .2, mid + .35, hi), (1, 0, .1, 1)))
        s.mix("low", m*.35*(s.X[None] > x)*np.interp(z, (mid, hi), (1, .2)))  # the side that looks away from the light
        s.ridge([(x, lo + .02), (x, hi - .02)], width=.011)
        thin = m*np.interp(z, (lo + .06, lo + .28*(mid - lo) + .1, hi - .55*(hi - mid), hi - .22*(hi - mid)), (0, 1, 1, 0))
        for q in (-1, 1):  # the cut step along the flanks, dying out towards both points
            s.groove([(x + q*wide*.03, hi - .2*(hi - mid)), (x + q*wide*.42, mid + .16), (x + q*wide*.55, mid)], width=.009, where=thin)
            s.groove([(x + q*wide*.55, mid), (x + q*wide*.06, lo + .12*(mid - lo))], width=.009, where=thin)
    s.fine = .8
    s.plate(GEM, .028, .009, "deep")
    P = []
    for i in range(9):  # the square spiral of the guard's gem
        k = .066*(1 - i/10)
        du, dv = ((-1, 0), (0, -1.9), (1, 0), (0, 1.9))[i % 4]
        P.append((LONG + du*k, MID + dv*k))
    s.ridge(P, width=.007)
    s.fine = .7
    m, d = s.plate(PIECES["ring"], .035)
    s.mix("rim", m*np.interp(np.abs(s.Z[:, None]), (.55, 1.05), (0, .8)))
    s.groove([(RING, -.95), (RING, .95)], width=.012, where=m*np.interp(np.abs(s.Z[:, None]), (.35, .9), (1, 0)))
    s.save()


def build():
    import bpy
    from mathutils import Vector
    code = open(os.path.join(HERE, "build.py")).read()
    kit = {"__file__": os.path.join(HERE, "build.py"), "__name__": "kit"}
    exec(code[:code.index("\ndef smooth(")], kit)  # only its tools: running all of it would build the sword
    kit["FRAMES"]["crown"] = FRAME
    bpy.ops.wm.read_factory_settings(use_empty=True)
    crown = kit["Mesh"]("Crown")
    R = 1.0

    def add(piece, thick, bevel, ridge, move):
        n = len(crown.v)
        crown.plate(PIECES[piece], thick, bevel, "crown", .06, ridge)
        crown.v[n:] = [move(*v) for v in crown.v[n:]]

    def stand(piece, turn, size=1., up=0., out=0., lean=0., tilt=0.):
        """An upright shard on the ring, `turn` degrees from the front, leaning out and to its side."""
        x0, z0 = (LONG, MID) if piece == "long" else (SHORT, -.3)
        a, b, c = math.radians(turn), math.radians(lean), math.radians(tilt)
        def move(x, y, z):
            x, z, away = (x - x0)*size, (z - z0)*size, -y*size
            x, z = x*math.cos(c) + z*math.sin(c), z*math.cos(c) - x*math.sin(c)
            away, z = away*math.cos(b) + z*math.sin(b), z*math.cos(b) - away*math.sin(b)
            r = R + out + away
            return (r*math.sin(a) + x*math.cos(a), -r*math.cos(a) + x*math.sin(a), z + up)
        add(piece, .075, .05, (z0 - .55, z0 + (1.2 if piece == "long" else .85), x0), move)

    def bend(start, way, size=1., up=0., flare=0., rise=0., out=0.):
        """A thorned splinter that follows the ring from `start` degrees, and leaves it by `flare` at its end."""
        def move(x, y, z):
            t = (z + 1.04)/2.09
            r = R + out + flare*t*t - y*size
            a = math.radians(start)*way + way*(z + 1.04)*size/R*(1 - .3*flare*t)
            return (r*math.sin(a), -r*math.cos(a), (RING - x)*size + up + rise*t*t)
        add("ring", .05, .035, None, move)

    stand("long", 0, 1.14, up=.1, lean=5)
    for way in (-1, 1):
        stand("short", 40*way, 1.04, up=.06, lean=9, tilt=5*way)
        stand("short", 98*way, .62, up=.05, lean=12, tilt=6*way)
        stand("short", 148*way, .5, up=.04, lean=12, tilt=4*way)
        bend(12, way, 1.0, flare=.62, rise=.2)
        bend(64 + 4*way, way, .42, up=.2, flare=.35, rise=.12, out=.26)
        bend(88, way, .8, up=-.02, flare=.08, rise=.05)
    crown.make("crown")
    bpy.ops.export_scene.gltf(filepath=os.path.join(kit["OUT"], "soulcrown.glb"), export_format="GLB", export_yup=True)
    if "look" in sys.argv:
        kit["sys"], kit["VIEWS"] = sys, (("crown-front", (0, -9, 1.5), (0, 0, .3), 3.6, 700, 560), ("crown-three", (5, -6, 3), (0, 0, .3), 3.6, 700, 560),
                                         ("crown-side", (9, 0, 1), (0, 0, .3), 3.6, 700, 560), ("crown-behind", (0, 8, 3.4), (0, 0, .3), 3.6, 700, 560))
        exec(code[code.index('if "look" in sys.argv:'):], kit)


if __name__ == "__main__":
    build() if "bpy" in sys.modules or "Blender" in sys.executable or "blender" in sys.argv[0].lower() else paint()

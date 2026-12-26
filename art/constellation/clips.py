"""Writes clips.json: which part of which source clip each move is made of (docs/anims/constellation.md)."""
import json, os

# kim30 to kim110 are kim.glb turned by turned.py: these lunges went sideways, the kneeling guard looked away.
RISE, LUNGES, DEEP, LOW, TURN = (f"../game-new/images/night-run/Constellation/motion/{f}.glb" for f in ("kim30", "kim75", "kim90", "kim110", "kim2"))
AHEAD = [0, 0, -1]


def part(file, a, b, speed=1, aim=1, toward=AHEAD, blend=.06, clip=None, **more):
    p = {"file": file, "from": a, "to": b, "speed": speed, "aim": aim, "toward": toward, "blend": blend, **more}
    if clip:
        p["clip"] = clip
    return p


def move(name, *parts, **more):
    first, *rest = parts
    first.pop("blend")
    return {"name": "Constellation" + name, **first, **more, **({"then": rest} if rest else {})}


THRUST, THROW, SPIN, JUMP = ("m2m/%s.glb" % f for f in ("spear-thrust", "spear-throw", "staff-spin", "jump-attack"))
clips = [
    move("Stab", part(RISE, 1.38, 1.62, 1.3, clip="s11_05", toward=[.05, -.08, -1]), part(RISE, 1.6, 1.88, 1.9, clip="s11_05", toward=[-.03, .04, -1]),
         part(RISE, 1.86, 1.99, .6, clip="s11_05", toward=[-.03, .05, -1])),
    move("Lunge", part(LUNGES, .2, .58, 1.5, clip="s11_01", toward=[.05, -.1, -1]),
         part(LUNGES, .55, .88, 1.9, clip="s11_01", toward=[-.04, .06, -1]), part(LUNGES, .86, 1.12, 1, clip="s11_01", toward=[-.04, .08, -1])),
    move("Sweep", part(TURN, .42, .72, 1.4, clip="t11_00", toward=[-1, .06, -.3]), part(TURN, .7, .9, 1.1, clip="t11_00", toward=[0, -.12, -1], blend=.1),
         part(TURN, .86, 1.12, 1.2, clip="t11_00", toward=[1, .1, -.1], blend=.1), part(TURN, 1.1, 1.36, 1, clip="t11_00", toward=[.8, .12, -.6], blend=.08)),
    move("Overhand", part(THROW, .12, .5, 1.15, toward=[-.05, -.04, -1]), part(THROW, .5, .78, 1.7, toward=[-.05, -.34, -1]), part(THROW, .76, 1.05, 1.1, toward=[-.05, -.3, -1])),
    move("Comet", part(SPIN, 0, .3, 1.3, aim=0), part(SPIN, .3, .62, 1.45, toward=[-1, .1, .25]),
         part(DEEP, .2, .62, 1.5, clip="s23_01", toward=[-.5, .05, -.9], blend=.2), part(DEEP, .58, .88, 2, clip="s23_01", toward=[0, .3, -1], blend=.1),
         part(DEEP, .86, 1.16, .9, clip="s23_01", toward=[0, .3, -1])),
    move("Taurus", part(JUMP, .4, 1.02, 1.05, toward=[.04, .1, -1]), part(JUMP, 1, 1.09, .9, toward=[.1, -1, -.7], blend=.08),
         part(JUMP, 1.08, 1.16, .14, toward=[.1, -1, -.7])),
    move("Idle", part(THRUST, 0, .1, .08, toward=[-.12, .2, -1]), part(THRUST, .1, 0, -.08, toward=[-.12, .2, -1], blend=.05), loop=True),
    move("Block", part(LOW, .97, 1.15, 1.2, clip="s11_05", toward=[-.8, .5, -.4]), part(LOW, 1.15, 1.35, .5, clip="s11_05", toward=[-.8, .5, -.4])),
]
here = os.path.dirname(os.path.abspath(__file__))
json.dump({"outline": [-3.62, 5.55, -.5, .5, -.1, .1, -.12, .12, -.2, .2, -1.32, 1.24, -1.2, 1.1], "deep": [.4, .1, .12, .15, .31, .15], "clips": clips},
          open(os.path.join(here, "clips.json"), "w"), indent=1)

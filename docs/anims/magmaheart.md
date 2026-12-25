# Magma Heart (R6, two-handed, tier 10)

A volcano in an axe. Plates of black basalt sit round a lump of living lava, and every hit cracks them further open. Cold, it is a heavy stone axe with a dull glow in its middle. Full, the plates stand apart and beat like a heart, and the sixth blow lets the lava out of the ground.

**Before a public release:** the outline follows a splash picture of Riot Games' Olaf. Its shape has to be changed first (`art/magmaheart/shapes.txt`, `build.py`). Two clips of the combo (the end of Rise, and Erupt) were made with Kimodo and are not CC0.

Motion: `art/magmaheart/clips.json` (which part of which source clip) through `art/magmaheart/motion.py`, which calls `scripts/retarget.py`, to `Motion.luau`; `art/magmaheart/design.luau` through `scripts/style_solve.luau` to `Clips.luau`; `scripts/guard_bake.luau` to `Turns.luau`. Model: `art/magmaheart/build.py`. Lava and stone of the effects: `art/magmaheart/effects.py`.

## Fighter

Someone who carries a mountain. At rest the axe stands upright at the right side, held in one hand, with the whole head beside and above the shoulder, so the lava is seen from behind too. The stance is the sword idle of Universal Animation Library 1 (CC0). Blows start in the hips and end late: the axe pulls the body after it. Both hands hold the haft in every blow.

## The combo

Six blows, each on its own plane. Seconds are at attack speed 1.

| Click | Move | Source | Blade cuts | Next blow from |
|---|---|---|---|---|
| 1 | Hew: from the shoulder down to the left | Mesh2Motion, two-handed horizontal swing | 0.30-0.55 | 0.68 |
| 2 | Reap: low, back to the right | Universal Animation Library 2, sword combo | 0.24-0.62 | 0.76 |
| 3 | Rise: scoops out of the ground and over the shoulder | lead-in from the sword combo of library 2, then Kimodo | 0.22-0.50 | 0.72 |
| 4 | Split: straight down over the head into the ground | Mesh2Motion, two-handed overhead slam | 0.38-0.62 | 0.86 |
| 5 | Wheel: one full low turn | Universal Animation Library 2, sword combo | 0.26-0.62 | 0.90 |
| 6 | Erupt: a jump, and the axe goes into the ground | Kimodo, ends in the start of the Mesh2Motion swing | 0.50-0.68 | 1.30 |

- The head draws one strip of lava (`Wave.luau`): a single mesh, bent by its bones along the real way of the head. It is a point at the axe and at its tail, is torn on its outer side, flies on outward and cools from yellow over red to black stone. The colder the axe, the darker the lava. In first person it is narrower and stays low, so that the enemy is seen over it.
- Split and Erupt leave a glowing gash that closes as cold stone.
- Three of the blows (Hew, Rise, Split) have too short a way before the hit to be seen. Their strip starts with a wide bow that leads into the head (`LEADS` in `init.luau`), not in first person.
- A hit is a splash that leaves the body to the side of the blow, past the wielder, drops of lava thrown on the same way, a four-pointed star and stones.
- The target cracks where it was hit. The cracks follow its body, get wider and hotter with every hit, up to six, and cool 2.4 s after the last one.
- Drops of lava within 4 studs of the camera are not shown.

## Full: the ground splits

1. 0.00 s: the axe lands. Cracks run out to 13 studs: as far as they go is the danger.
2. 0.35 s and 0.80 s: lava knocks from below under everyone who is held in the cracks. With the second knock basalt columns shoot out of the ground along the edge, one after another, leaning outward. The side of the wielder stays open.
3. 1.25 s: the lava shoots up, about 23 studs high, with smaller spouts round it. On a giant it is up to twice as high and a little wider, and the spouts stand outside its body.
4. 1.5-4 s: stones rain and cool, the cracks turn from yellow to red to black and close, the columns sink back.

## Block

The haft across the chest. A curved wall of basalt hexagons grows out of the ground in front of the player and turns with them. A struck wall glows and shakes, a parry bursts it outward with lava and the wall grows again after 0.4 s if the player still blocks, a broken guard lets it crumble dark.

## Draw and put away

- First draw (1.5 s): the ground cracks open, the haft is already in the hand and is pulled out of it, and glowing lumps of rock are torn loose and close round its head. A ring of basalt columns, open toward the camera, and spouts of lava rise round the player. At 1.1 s the lumps burst open with one flash, tall jets shoot up on both sides, the axe stands there, and it cools to stone.
- Later draws (0.4 s): the veins flush and throw a few sparks.
- Drawing and putting away go over the shoulder.
- On the back it is cold and quiet: the veins go dark.

## Worn while it is held

The three veins heat one after another with the charge, the plates move away from the heart, and embers and drops of lava fall from the edge. When it is full the plates and the light beat 1.5 times a second. The same stone grows over the right arm: two scales at first, seven when it is full.

## Sound

Layers, deep and short: the weight of the swing, the breath of flame, stone, then heat. Heavy blows add a crack and a slam. The eruption has a roar that comes 0.2 s early, a burst and falling rubble. Roles and seconds in `src/client/WeaponPacks/MagmaHeart/Sounds.luau`; ids and authors in `docs/CREDITS.md`.

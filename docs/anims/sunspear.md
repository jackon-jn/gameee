# Sun Spear (R6, two-handed staff, tier 10, ranged)

The second weapon of the new set, for mages: a long gold staff whose head is a sun split by an hourglass, with floating blade halves, running sand and two purple ribbons. Shape and power were chosen by the user on 2026-12-25.

**Before a public release:** the head follows Riot Games' design of Azir's staff (`docs/CREDITS.md`). The hourglass is our own.

Model: `art/sunspear/shapes.py` (outlines) and `build.py` (Blender). Motion: `scripts/sword_clips.json` rows `staff*`, converted by `scripts/retarget.py`. Draw and put away: `scripts/style_design.luau`. Timings: `StyleMoves` (`BODY.Staff`). Numbers: `WeaponStyles`, `WeaponPowers`. Moving sand: `WeaponFx/SandKit`. Moving ribbons: `Shared.Ribbon`. Shots: `Shared.Shots`, drawn by `WeaponFx/SandBolt`.

## The combo

Every blow throws a gold spear tip; nobody has to stand close (user, 2026-12-25: "the staff should be ranged"). Seconds are at attack speed 1.

| Click | Move | Shot leaves | Next blow from |
|---|---|---|---|
| 1 | `staffSweep` | 0.38 s | 0.56 s |
| 2 | `staffBack` | 0.32 s | 0.46 s |
| 3 | `staffTwirl`, two shots | 0.20 and 0.57 s | 0.68 s |
| 4 | `staffThrust`, a faster shot | 0.27 s | 0.52 s |
| 5 | `staffWheel` | 0.55 s | 0.72 s |
| 6 | `staffSlam`, giant spear | 0.62 s | 1.05 s |

## Shots
- Numbers are in `shotOf` in `StyleMoves`: 150 studs a second (thrust 190), range 120, first target only. The giant spear bursts over 12 studs. Damage is 0.8 of a blade's.
- Aim: the pointer. A foe within 5 degrees of it is aimed at instead (`Shots.pick`).
- The client sends only a direction (`Combat.Aim`) just before each shot. The server flies the shot from the body, stops it at walls and owns the damage. The thrower's client draws its own shot at once; everyone else gets `Combat.Shot`.
- The staff does not carry its owner forward and has no hit stop.
- Look: two gold blade halves round a thin white core, a gold streak, a dark tail, grains of sand. The giant one adds a ring, standing stones and dust. The core stays thin, or it hides the gold.

## Drawing it
- First time (`Sandstorm.reveal`, about 1.5 s): gold rings on the floor, a whirlwind closes round the owner, its streams run into the raised hand and stand there as the staff under a funnel; the staff is planted and the storm is thrown outward.
- Later (`Sandstorm.draw`, about 0.4 s): one gust climbs the body, a star on the head of the staff.

## Sounds
Roles `sand_*` in `FireballFx/Kit`. `Combat/Voice` plays them where the sword has souls (`OWN`). Judge loudness from behind the player: a side camera pans a blow hard to one ear, and that channel peaks up to 6 dB higher.

## Power
Hits fill the Tool attribute `Charge` (0 to 5), and the next blow is the Sandstorm. Its shot flies like the others; where it ends, the storm rises.

| Seconds after the shot ends | Server (`storm` in `Systems/Combat`) | Seen and heard (`WeaponFx/Sandstorm.storm`) |
|---|---|---|
| 0 | everyone within 13 studs is stunned and dragged to 2.5 studs from the middle in 0.35 s | tower of torn sand, 18 studs high, eight layers that turn at their own speed; wind and sand |
| 0.8 | the full blow hits everyone still inside and throws them outward | the giant spear falls into the eye; star, rings, stones, dust; strike, thump, rumble |

Numbers: `storm` in `WeaponPowers`. Creatures and bosses without a loose body are hit but not dragged.

Passives: Scouring Wind (30% more damage over 3 s), Oasis (heals 5% of the damage), Buried Alive (+50% on enemies under 30% health).

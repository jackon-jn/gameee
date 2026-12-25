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
- Numbers are in `shotOf` in `StyleMoves`: 150 studs a second (thrust 190, the last blow 260), range 120, first target only, and the shot ends at that target. The last blow is 4 studs wide near the thrower and 8 far out (`Shots.width`): the thrower aims at where a runner was a moment ago. The giant spear bursts over 12 studs. Damage is 0.8 of a blade's.
- Aim: the pointer. A foe within 5 degrees of it is aimed at instead (`Shots.pick`).
- The client sends only a direction (`Combat.Aim`) just before each shot. The server flies the shot from the body, stops it at walls and owns the damage. The thrower's client draws its own shot at once; everyone else gets `Combat.Shot`.
- The staff does not carry its owner forward and has no hit stop.
- Look: two gold blade halves round a thin white core, a gold streak, a dark tail, grains of sand. The giant one adds a ring, standing stones and dust. The core stays thin, or it hides the gold.

## Drawing it
- First time (`Sandstorm.reveal`, about 1.5 s): gold rings on the floor, a whirlwind closes round the owner, its streams run into the raised hand and stand there as the staff under a funnel; the staff is planted and the storm is thrown outward.
- Later (`Sandstorm.draw`, about 0.4 s): a low gust of sand turns round the legs and hands the staff over, with a star on its head. The owner stays in view.

## Solid body
Staff, sword and ribbons never pass through their owner: `WeaponGuard` turns the weapon in the hand, `Shared.Ribbon` pushes the ribbons off the same body blocks. Measured in both views, standing, running, in attacks, in the draw and on the back: no frame inside.

## Sounds
Roles `sand_*` in `FireballFx/Kit`. `Combat/Voice` plays them where the sword has souls (`OWN`). Judge loudness from behind the player: a side camera pans a blow hard to one ear, and that channel peaks up to 6 dB higher. All effect sounds run through one limiter (`getMix` in `Kit`), so layers beside the listener do not clip; measure a new sound close up and from range.

## Power
Hits fill the Tool attribute `Charge` (0 to 5), and the next blow is the Sandstorm. Its shot flies like the others; where it ends, a tornado throws everyone inside into the sky, and the giant staff falls and nails them to the ground (user, 2026-12-25).

| Seconds after the shot ends | Server (`storm` and `lift` in `Systems/Combat`) | Seen and heard (`WeaponFx/Sandstorm.storm`) |
|---|---|---|
| 0 | everyone within 13 studs goes limp, is stunned and dragged to the middle in 0.2 s, at 80 studs a second or more (`StormLift.DRAG`) so that a runner cannot get out; who comes in later is caught too | the funnel of sand stands at once; wind and sand |
| 0.2 | from the middle they are thrown up to 16.5 studs, tumbling, and held there | whoosh, sand and stones |
| 0.5 | | only now the giant staff forms above them (`StormLift.STAFF`): first the pull, then the staff (user, 2026-12-25) |
| 1.0 | they are turned flat, face to the staff | |
| 1.13 | | the staff falls, the wind stops for a breath of quiet |
| 1.2 | they are driven into the ground on its point | |
| 1.3 | the full blow hits everyone caught or still inside; they stay pinned for 0.55 s, then get up within 0.3 s and are free | star, ring, crater, stones; strike, thump, rumble; the staff stands 0.55 s, then falls apart as sand |

- Radius and delay: `storm` in `WeaponPowers`. Times and heights: `Shared.StormLift`, used by both sides. A low roof lowers the throw (`StormLift.room`).
- Bodies with physics are moved by the server. A practice dummy (anchored) and game creatures are moved by each client: the server only sets `Thrown`, the client sets `Lifted`, and `Ecosystem` obeys both. The whole model is moved with `PivotTo`: a dummy's visible parts are not joined to its root.
- A body moved by the client does not collide while it is carried. A solid one in the same storm pushed a caught player out of it.
- Too heavy to throw (`StormLift.heavy`): mini bosses, world bosses and guardians. They only take the damage.
- The storm grows with the body it throws, so a giant is not taller than its tornado.
- Look: layers of soft sand clouds in the shape of a funnel. No strips and no thin coils: the user rejected both.

## Carried by the sand
The staff always carries its owner (user, 2026-12-25), and a full one (`Charge` 5) carries higher, so both sides see that the next blow is the Sandstorm. Looks only: speed, jump and hitbox stay the same.

| State | Body (`AnimSets.hover`, `stepHover` in `Systems/CharacterAnims`) | Sand (`WeaponFx/SandFloat`) |
|---|---|---|
| Staff in hand | 1.3 studs up, breathing slowly | a disc under the soles; sand falls from its edge all round the feet and spreads on the ground |
| Full | 1.9 studs up | a denser curtain and disc, a wisp on each side |
| Moving | leans into the way, legs still | the curtain thins, a low trail stays behind |

- Off during dash, jump, fall, crouch, crawl, parkour and flips, when the staff is put away, and for the own body in first person. A low roof limits the lift.
- Disc, neck and curtain keep all their particles on every quality tier: with fewer, the body seems to hang in the air.
- `LightInfluence` of the sand is 0.8. At 0.4 it looks like grey smoke at night, at 0 it is white.

Passives: Scouring Wind (30% more damage over 3 s), Oasis (heals 5% of the damage), Buried Alive (+50% on enemies under 30% health).

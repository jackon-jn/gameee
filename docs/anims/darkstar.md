# Dark Star (R6, two-handed, tier 10)

A war hammer with a small black hole for a heart. Broken violet crystal hangs round the hole, a tilted ring of fire turns in the gap, and a staff of dark metal holds it all. One idea lives in everything it does: **whatever is near falls towards the head**. Light runs into it, struck enemies are dragged closer, and only then it bursts.

**Before a public release:** the look follows a design that belongs to Riot Games (Dark Star Mordekaiser, League of Legends). The user allowed the copy for now and will change the design later. Several sounds and effect pictures have no stated licence either (`docs/CREDITS.md`).

Motion: made with Kimodo (NVIDIA Open Model License, commercial use allowed) from a sentence each, chosen in `art/darkstar/clips.json` and converted to R6 by `scripts/retarget.py` into `Shared.WeaponPacks.DarkStar.Motion`. The block comes from Mesh2Motion `weapon-block` (CC0). The Kimodo files themselves are not in the repo; `art/darkstar/motion.py` holds what was cut from them. The body of the first draw follows another Kimodo clip of the same kind (a sledgehammer heaved overhead and brought to the ground) key by key; where the hammer points in it is aimed by hand. The short later draw and the put away are our own poses. All three stand in `art/darkstar/design.luau`, solved into `Clips`.

- **Silhouette:** a heavy C open to the front, with a dark ball in its mouth: three thick plates ahead, three thin ones trailing behind like torn matter, a crown on top. No other weapon has a hole in its head.
- **Three colours:** violet to magenta (crystal, dust), bright gold (ring, sparks), near-black violet (hole, underside of every trail). White-gold only in the frame of a hit.
- **One light:** the ring of fire. The rest of the hammer does not glow.

## Fighter
A big, patient carrier. The weight leads: hips first, the arms are pulled along, the head arrives last and the body has to catch it. Two hands, over the shoulder.

## The combo

Seconds are at attack speed 1. The plates of the head open wider and the ring turns faster with every blow, because the head eats.

| Click | Move | What it does | Head is fast | Hit | Next blow from |
|---|---|---|---|---|---|
| 1 | `DarkStarScoop` | from low in front up over the shoulder, step 4 | 0.20 to 0.42 s | 0.27 s | 0.60 s |
| 2 | `DarkStarSide` | round behind the head, then down and across, step 5 | 0.42 to 0.64 s | 0.58 s | 0.84 s |
| 3 | `DarkStarRound` | long wind-up, very wide level swing, hits all round, step 4 | 0.50 to 0.84 s | 0.71 s | 1.00 s |
| 4 | `DarkStarLeap` | leap of 7 studs and a slam that breaks the ground | 0.43 to 0.57 s | 0.54 s | 0.86 s |
| 5 | `DarkStarCollapse` | hammer held high while the head breathes in, then the greatest slam; with a full weapon the summon | 0.86 to 1.02 s | 0.99 s | 1.50 s |

- Every hit has two beats: for 0.07 s lines of light run into the struck place, then a star, short rays, violet dust and crystal splinters burst out of it. The big ones add dust that rolls out low over the ground.
- Every hit drags its target up to 3 studs nearer (`pull = 30`).
- One long crescent runs along the way the head took, pointed at both ends: dark violet under torn magenta streaks under a thin gold rim. Loose dust falls after the head. In first person the hammer swings round the eye, so the same cut is drawn whole before the eye, running the way the hammer runs.
- The slam of the fourth blow opens a wide violet crack with light from below; stones break out of the ground, hang for a moment and are drawn into the head.

## The full weapon: Stellar Collapse
Four hits fill it, the fifth blow lets the hole out. Radius 16, everyone near is dragged to the middle and held there until the end.

1. 0.00 s: the hole jumps out of the head and hangs over the middle, above those it holds. On a giant the hole grows less, so it still fits in the picture. It comes down as far as the picture needs, so the whole ball stays in view while it grows. The ground cracks violet, dust runs in over it on a spiral, and streams of dust rise from everyone it holds.
2. 0.35, 0.70, 1.05 s: three beats. With each the hole grows a step, light rushes in from all round, and stones of the real ground are torn up and swallowed.
3. 1.20 s: it falls in on itself, faster and faster.
4. 1.35 s: one small star is left. A tenth of a second of quiet.
5. 1.45 s: it explodes. White-gold star, long rays, a torn shell of crystal and violet gas in all directions, violet dust rolling out over the ground, crater. The marks on the ground fade within about a second and a half.

Over a tall creature the hole hangs above its head, so it is never hidden inside the body. Plates and stones that fly at the player's own camera fade before they reach it; so do stones that pass between the camera and the player's back, and in first person those at the height of the eyes. The stones are copies of the map's boulder mesh, squeezed into uneven lumps.

The screen never goes black, grey or white: only a short violet tint and a pull of the lens for the wielder.

Passives: **Tidal Force** (30 % of the damage to those beside the target), **Accretion** (hits in a row grow by 6 %), **Event Horizon** (more damage below 30 % health).

## Draw and put away
- **First draw (1.5 s):** the wielder crouches with the bare shaft and heaves it overhead. A star lights at its top and becomes the hole. The seven plates of the head come round it one after the other, each locks with a spark and a tick, the crown last (0.93 s). In that moment the weapon has its weight: it smashes into the ground (1.07 s), cracks it, and is heaved onto the shoulder.
- **Later draws (0.4 s):** the hole breathes in once and the plates snap open.
- **On the back:** visible and quiet; only the ring of fire turns, slowly.

## Worn while it is held
The plates breathe. Dust and thin lines of light fall into the hole. One to four crystal splinters are caught in its orbit, one for each quarter it has eaten. After 6 s without a blow it forgets them. A slow stream of gold and violet grains runs from the tip of every claw along the plate into the hole, at rest too, and shreds of violet gas come loose, and a few gold grains run down the arm that carries it. Three crystal shards hover over the free shoulder, point at the hole, and lose a thread of dust to it.

## Holding and block
Right mouse button. The head is held out in front, the ring turns to face the enemy and widens: the blow stops as light before the hole, bends into it and is gone, the wielder slides back a little and both arms give way (the recoil is a share of the sourced clip `hurt1`; in first person the head is driven down and to the left instead, away from the eye, so the enemy stays visible) (**Horizon**, 5 % gets through, 24 stamina). Met within 0.18 s it gives the blow back as a flat ring and a burst of splinters. Broken, the plates are thrown apart, everything it had caught is lost, and the hammer is knocked aside with the whole body behind it (the sourced clip `guardBreak`). In first person the head stands to one side, so the attacker stays in view.

## Sound
Low, slow anime swings, a sucked-in breath before the blow lands, then a deep boom. No steel and no bells. Ids and roles: `Client.WeaponPacks.DarkStar.Sounds`.

## Rules it keeps
- The weapon never grows and never glows as a whole. No bare rings, no grey smoke, no black pictures.
- No button skills: everything comes from left click and block.
- Nothing needs EditableImage or EditableMesh: all pieces and pictures are uploaded (`art/darkstar/build.py`).

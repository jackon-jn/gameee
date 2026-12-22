# Fighting styles of the recipe-tree weapons (R6)

One style per weapon type. The moves are strokes in `scripts/style_design.luau` (a cut on a tilted plane, a thrust, or free poses); `lune run scripts/style_solve` turns them into `Shared.StyleClips`. A weapon picks its moves by name in `Shared.WeaponStyles`, and `Shared.StyleMoves` works out timing, damage and hit boxes from tier and reach. Never edit `StyleClips` by hand.

## Rules

- Click only: no skill buttons. Passives work on every hit; the weapon's power goes off by itself after a set number of hits (`Shared.WeaponPowers`).
- Combos grow in steps. Tiers 1-3: short and plain. Tiers 4-6: a spin or a leap. Tiers 7-9: longer. Tier 10: moves of its own (`storm`, `eclipse`, `skyfall`).
- Every slash ends in a point. The enemy stays visible: upright slashes are at most 8 studs in radius, others 10, and none opens behind the wielder.
- The screen flash belongs to the tier 10 finisher only.

## Types

| Type | How it fights | Put away |
|---|---|---|
| Sword | One hand, flowing cuts from both sides, ends with the blade flicked out | On the back, hilt over the right shoulder |
| Daggers | A blade in each hand, low guard, short and quick | Crossed at the small of the back |
| Gauntlets | Boxing guard, jabs, straights and hooks | Stay worn; only the guard drops |
| Axe | Slow wind-up, heavy chops, rests on the shoulder | On the back, head up |
| Scythe | Two hands, wide low reaps, spins | On the back, blade up |
| Spear | Two hands, side-on, long thrusts and sweeps | On the back, point up |
| Warhammer | The slowest, whole-body swings that hit the ground | On the back, head up |
| Staff | A caster: aims with the staff, the open hand throws orbs; range 50 | On the back, head up |
| Katana | Every combo starts as a draw from the left hip, then a flick to clean the blade | On the back, hilt over the right shoulder |
| Bow | Side-on, draws and lets go; range 60 | Across the back |
| Book | Floats by the hand and sends out bolts while the hand casts; range 40 | Floats behind the right hip |
| Greatsword | Two hands, slow and wide, ends on the shoulder | On the back, hilt over the right shoulder |

## Placement

A weapon stays in the hand for 3.2 s after the last blow (1.1 s when moving). The arms then drop back into the stride, the weapon dissolves in sparkles, forms again on the back, and fades 5 s later. A click has it back in the hand at once. All of it is client looks in `Combat` (`stow`, `mountOf`, `hang`); the server knows nothing of it.

Long shafts slide forward through the hands when their end would go through the body (`WeaponAnims.buttRoom`), and the left hand then holds the shaft further ahead.

On the back the broad side lies flat against the body, high enough to stay off the ground, and moves aside when the head or a leg swings near.

A weapon never enters the body or the ground. `Shared.WeaponGuard` turns it away while a clip plays, following turns baked ahead in `Shared.GuardTurns`. Run `lune run scripts/guard_bake` after any change to a clip, a hold or a model outline. The heaviest weapons drag on the ground while running, with dust and a scrape.

A blow's step forward stops at weapon range from what is in front (`roomAhead` in `Combat`).

## First person

`Combat/FirstPerson.luau` keeps the weapon low on the right, and slashes near the eyes are drawn faint (`Strokes`).

## Sound

`Combat/Voice.luau` gives each type its own layers: an airy swish, a ring for metal, a shimmer for magic, a deeper layer on the finisher, and soft cues for drawing and putting away. Ids are in `FireballFx/Kit.luau`, all from the Pro Sound Effects catalogue on Roblox. No sound, animation or model is taken from another game.

## Tier 10

The model is plain on purpose. The show is light around the weapon only, never the player: a glowing skin, stars, dust and two ribbons that spiral the blade, with colours that shift between gold, rose, violet and blue (`legend` in `Combat/Look.luau`).

Its power, Dawnbreaker, is staged like an anime finishing blow: the world goes grey, cuts hang in the air, one frame of black and white, then they all break at once (`WeaponFx/Cinema.luau`). Only the player who strikes sees the camera work, and it is off with reduced motion.

## Weapons

| Weapon | Type | Tier | Combo | Passives | Power (every N hits) |
|---|---|---|---|---|---|
| Talos Shard (`talos`) | Sword | 1 | down, back, over | Molten Ichor | Bronze Stomp (8, ring) |
| Firebird Knives (`firebird`) | Daggers | 1 | right, left, scissor | Bright Feather | Feather Fan (10, wave) |
| Anansi Threads (`anansi`) | Gauntlets | 1 | jab, straight, hookLeft | Sticky Thread | Web Snare (10, pull) |
| Simurgh Saber (`simurgh`) | Sword | 2 | down, riseBack, lunge | Healing Feather | Wingbeat (8, wave) |
| Obsidian Butterfly (`butterfly`) | Axe | 2 | chop, reel, split | Obsidian Splinters | Night Swarm (6, rain) |
| Sunsnare Hook (`maui`) | Sword | 3 | back, level, over | Snared | Hauled Sun (9, pull) |
| Seven Gates Sickle (`sickle`) | Scythe | 3 | reap, reapBack, harvest | Gate Toll | Seventh Gate (7, ring) |
| Pike-Jaw Spear (`pike`) | Spear | 3 | peck, whirl, impale | Second Jaw | River Rush (8, wave) |
| Xibalba Edge (`xibalba`) | Sword | 4 | down, back, stab, spin | House of Knives | House of Bats (8, rain) |
| Thunder Duke's Drum (`leigong`) | Warhammer | 4 | swing, golf, whirl, thunder | Drum Spark | Duke's Drumbeat (5, ring) |
| Night Barque Khopesh (`barque`) | Sword | 5 | level, riseBack, down, spinRise | Weighed Heart, Night Deck | Night Crossing (9, wave) |
| World Tree Branch (`ygg`) | Staff | 5 | bolt, arc, arcBack, volley, bloom | Bark Skin, Living Sap | World Bloom (9, ring) |
| Naga Keris (`keris`) | Daggers | 5 | lowRight, left, fangs, cyclone, pounce | Naga Venom, Cold Coil | Naga Coil (12, pull) |
| Lightning Bird Edge (`impundulu`) | Sword | 6 | stab, rise, cross, leap | Arc Feather, Storm Thirst | Storm Nest (9, rain) |
| Tengu Gale (`tengu`) | Katana | 6 | draw, kesa, swallow, twin, whirlwind | Keen Wind, After-Cut | Gale Cutter (8, wave) |
| Nine Suns Bow (`houyi`) | Bow | 6 | shot, quick, twin, sunshot | Sun Fire, Archer's Eye | Nine Suns (9, rain) |
| Caladbolg (`caladbolg`) | Sword | 7 | down, riseBack, spin, flurry, flip | Hard Light, Hilltop | Rainbow Arc (10, wave) |
| Seeress's Prophecy (`volva`) | Book | 7 | point, wave, lift, wave, prophecy | Foretold, Last Page | Prophecy Fulfilled (8, chain) |
| Bakunawa, Moon Eater (`bakunawa`) | Greatsword | 7 | cleave, heave, tide, crush, moonfall | Deep Tide, Moon Hunger | Swallow the Moon (6, pull) |
| Heaven's Cave Tachi (`cave`) | Sword | 8 | rise, cross, lunge, spinRise, leap | Morning Light, Mirror Glare | The Cave Opens (9, ring) |
| Haetae Guardians (`hfist`) | Gauntlets | 8 | jab, straight, hookLeft, upper, barrage, backfist, quake | Guardian Hide, Fire Eater | Twin Guardian Roar (12, ring) |
| Surtr's Twilight (`surtr`) | Sword | 9 | over, cross, spin, lunge, storm, flip | Muspel Fire, End of Days, Second Dusk | Twilight of Fire (8, wave) |
| Samjogo, Crow of the First Sun (`samjogo`) | Sword | 10 | rise, back, flurry, eclipse, skyfall | Sun Core, Three Talons, Sunset | Dawnbreaker (10, cuts) |

Numbers are in `Shared.WeaponPowers`; every row above comes from the two data tables.

## Checked

Filmed in a local copy of the place, one or more weapons of all 12 types: combos against a dummy and the put-away pose from behind (8 types also idle from the front). No script errors, 60 fps. Weapon against body and ground, measured frame by frame in play: none in attacks (17 weapons), none while putting away and drawing (15), and one frame while running (19; the katana touches a leg as it fades). Bow, book and gauntlets were not measured; two swords only in part. Not checked: phone, gamepad, how other players see it, and the sound mix by ear.

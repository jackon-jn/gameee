# Fighting styles of the recipe-tree weapons (R6)

One style per weapon type. The moves are strokes in `scripts/style_design.luau` (a cut on a tilted plane, a thrust, or free poses); `lune run scripts/style_solve` turns them into `Shared.StyleClips`. A weapon picks its moves by name in `Shared.WeaponStyles`, and `Shared.StyleMoves` works out timing, damage and hit boxes from tier and reach. Never edit `StyleClips` by hand.

## Rules

- Click only: no skill buttons. Passives work on every hit; the weapon's power goes off by itself after a set number of hits (`Shared.WeaponPowers`).
- Combos grow in steps. Tiers 1-3: short and plain. Tiers 4-6: a spin or a leap. Tiers 7-9: longer. Tier 10: moves of its own (`storm`, `eclipse`, `skyfall`).
- Every slash ends in a point. The enemy stays visible: upright slashes are at most 8 studs in radius, others 10, and none opens behind the wielder.
- The screen flash belongs to the tier 10 finisher only.

## Types

| Type | Feel |
|---|---|
| Sword | One hand, full cuts from both sides |
| Daggers | A blade in each hand, short and quick |
| Gauntlets | Boxing guard, jabs, straights and hooks |
| Axe | Slow wind-up, heavy chops |
| Scythe | Two hands, wide low reaps |
| Spear | Two hands, side-on, long thrusts |
| Warhammer | The slowest, whole-body swings that hit the ground |
| Staff | Two hands, strikes, sweeps and twirls |
| Katana | Two hands, a fast cut and a long rest after it |
| Bow | Side-on, draws and lets go; range 60 |
| Book | Floats by the hand while the other casts; range 40 |
| Greatsword | Two hands, slow and wide |

## Weapons

| Weapon | Type | Tier | Combo | Passives | Power (every N hits) |
|---|---|---|---|---|---|
| Talos Shard (`talos`) | Sword | 1 | down, back, over | Molten Ichor | Bronze Stomp (8, ring) |
| Firebird Knives (`firebird`) | Daggers | 1 | right, left, scissor | Bright Feather | Feather Fan (10, wave) |
| Anansi Threads (`anansi`) | Gauntlets | 1 | jab, straight, hookLeft | Sticky Thread | Web Snare (10, pull) |
| Simurgh Saber (`simurgh`) | Sword | 2 | down, riseBack, lunge | Healing Feather | Wingbeat (8, wave) |
| Obsidian Butterfly (`butterfly`) | Axe | 2 | chop, hewBack, split | Obsidian Splinters | Night Swarm (6, rain) |
| Sunsnare Hook (`maui`) | Sword | 3 | back, level, over | Snared | Hauled Sun (9, pull) |
| Seven Gates Sickle (`sickle`) | Scythe | 3 | reap, reapBack, hook | Gate Toll | Seventh Gate (7, ring) |
| Pike-Jaw Spear (`pike`) | Spear | 3 | jab, sweep, impale | Second Jaw | River Rush (8, wave) |
| Xibalba Edge (`xibalba`) | Sword | 4 | down, back, stab, spin | House of Knives | House of Bats (8, rain) |
| Thunder Duke's Drum (`leigong`) | Warhammer | 4 | swing, golf, whirl, thunder | Drum Spark | Duke's Drumbeat (5, ring) |
| Night Barque Khopesh (`barque`) | Sword | 5 | level, riseBack, down, spinRise | Weighed Heart, Night Deck | Night Crossing (9, wave) |
| World Tree Branch (`ygg`) | Staff | 5 | strike, sweep, prod, twirl, bloom | Bark Skin, Living Sap | World Bloom (9, ring) |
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
| Samjogo, Crow of the First Sun (`samjogo`) | Sword | 10 | rise, back, flurry, eclipse, skyfall | Sun Core, Three Talons, Sunset | First Sunrise (10, sun) |

Numbers are in `Shared.WeaponPowers`; every row above comes from the two data tables.

## Checked

Filmed in a local copy of the place from behind the player, all 23 weapons against a dummy. Not checked: phone, gamepad, how other players see it, and the sound mix by ear.

# Fighting styles of the recipe-tree weapons (R6)

One style per weapon type. The moves are strokes in `scripts/style_design.luau` (a cut on a tilted plane, a thrust, or free poses); `lune run scripts/style_solve` turns them into `Shared.StyleClips`. A weapon picks its moves by name in `Shared.WeaponStyles`, and `Shared.StyleMoves` works out timing, damage and hit boxes from tier and reach. Never edit `StyleClips` by hand.

## Rules

- Click only: no skill buttons. Passives work on every hit; the weapon's power goes off by itself after a set number of hits (`Shared.WeaponPowers`).
- Combos grow in steps. Tiers 1-3: short and plain. Tiers 4-6: a spin or a leap. Tiers 7-9: longer. Tier 10: moves of its own (`storm`, `eclipse`, `skyfall`, `sunder`, `beheading`).
- The swing is the myth. Every slash is painted with its weapon's creature or sign (`WeaponFx/Skins.luau`), and the last blow of a combo finishes it: a dive, a bite, a swarm, a ring or a quake (`last` in the same table). No picture appears apart from a blow. Never plain shapes.
- Every slash ends in a point. The enemy stays visible: upright slashes are at most 8 studs in radius, others 10, and none opens behind the wielder.
- The screen flash belongs to the tier 10 finisher only.

## Remade weapons

Six weapons are remade so far: `doji`, `dyrnwyn`, `yuki`, `vasilisa`, `noon` and `baize`. They have no painted pictures or patterns in their attacks. Each has one main idea of its own (`WeaponPowers.IDEA`; the spec fails when two weapons share one), drawn in `WeaponFx/Shows.luau`, or in `WeaponFx/Powers.luau` for `doji`. Glowing 3D creatures (`WeaponFx/Spirits.luau`) belong to tiers 9 and 10 only. No attack darkens or greys the screen (user, 2026-12-23): `Cinema.hush` and `Cinema.impact` are kept for abilities. A power should take the enemy in (close over it, wrap it, swallow it) rather than only hit it. How each weapon type blocks: [block.md](block.md). The other weapons still use the older painted slashes until they are remade.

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

A weapon never enters the body or the ground. `Shared.WeaponGuard` turns it away while a clip plays, following turns baked ahead in `Shared.GuardTurns`. Run `lune run scripts/guard_bake` after any change to a clip, a hold or a model outline. A greatsword is carried in one hand while running and its blade drags on the ground behind, with dust and a scrape; it turns at a limited rate, so it cannot flap, and it stays in the hand for 6 s after the last blow. A guard turn must be checked for how far it moves from one frame to the next, not only for overlap.

A blow's step forward stops at weapon range from what is in front (`roomAhead` in `Combat`).

## First person

`Combat/FirstPerson.luau` keeps the weapon low on the right, and slashes near the eyes are drawn faint (`Strokes`).

## Sound

`Combat/Voice.luau` gives each type its own layers: an airy swish, a ring for metal, a shimmer for magic, a deeper layer on the finisher, and soft cues for drawing and putting away. The tier 10 sword has no metal in its voice, only air, fire, weight and wings. Ids are in `FireballFx/Kit.luau`, all from the Pro Sound Effects catalogue on Roblox. No sound, animation or model is taken from another game.

## Tier 10

The model is plain on purpose. The show is light around the weapon only, never the player: a glowing skin, stars, dust and two ribbons that spiral the blade, with colours that shift between gold, rose, violet and blue (`legend` in `Combat/Look.luau`).

Each legendary is summoned in full the first time it is equipped (about 1.5 s) and quickly on every later draw (about 0.4 s). Samjogo flies in as the sun crow. For Pangu, an egg of light threads closes round the axe and cracks into sky and ground. Dojigiri is drawn slowly before the eyes in falling maple leaves, then cuts once.

Samjogo's power, Dawnbreaker, is staged like an anime finishing blow: cuts hang in the air, then they all break at once (`WeaponFx/Cinema.luau`). Only the player who strikes sees the camera work, and it is off with reduced motion.

Pangu's power splits heaven from earth: two halves of a starry sky swing up and the ground opens under them. Its voice is air and earth, with no metal, fire or wings.

Dojigiri's power is one cut: a thin line across the field, then the demon king's head (a horned mask of red skin, gold eyes and tusks, half see-through) comes down with its jaw wide open, scoops the enemy up and shuts. The enemy is gone from the screen for about 0.9 s while the head gulps, then the head bursts and the enemy is back. Only the picture is hidden: the body, the damage and the timing stay with the server.

The first draw happens round the wielder: the ground splits and glows, broken stones lift and hang in the air, fire runs in to the blade, and the demon king's head rises 13 studs ahead and roars. The draw cuts the head in two and throws the stones outward. Later draws stay short (0.4 s).

Quetzalcoatl's power is the serpent itself: three rings of its feathered body wind down out of the sky round the foe, each lower and wider, and then its jaws shut. When the staff is first drawn, the serpent climbs it.

The Monkey King's power is his staff at its true size: a ring of pillars falls out of the sky round the foe, then the one that held the sea comes down in the middle. When it is first drawn, the staff grows up into the clouds and is small again.

Gan Jiang and Mo Ye are the two swords that became dragons: one dark, one light, wound round each other in every cut. For their power both dragons circle the foe in opposite directions, closing in until their jaws meet. When the pair is first drawn, a dragon leaves each sword, circles the hands and returns to the steel.

## Weapons

Six recipe trees, 73 weapons. The first ends in Samjogo, the second in Pangu, the third in Dojigiri, the fourth in Quetzalcoatl, the fifth in the Ruyi Jingu Bang, the sixth in Gan Jiang and Mo Ye.

| Weapon | Type | Tier | Combo | Passives | Power (every N hits) | Myth in the attack |
|---|---|---|---|---|---|---|
| Talos Shard (`talos`) | Sword | 1 | down, back, over | Molten Ichor | Bronze Stomp (8, ring) | The bronze giant of Crete |
| Firebird Knives (`firebird`) | Daggers | 1 | right, left, scissor | Bright Feather | Feather Fan (10, wave) | The Firebird itself |
| Anansi Threads (`anansi`) | Gauntlets | 1 | jab, straight, hookLeft | Sticky Thread | Web Snare (10, pull) | Anansi the spider |
| Simurgh Saber (`simurgh`) | Sword | 2 | down, riseBack, lunge | Healing Feather | Wingbeat (8, wave) | The great bird of Persian legend |
| Obsidian Butterfly (`butterfly`) | Axe | 2 | chop, reel, split | Obsidian Splinters | Night Swarm (6, rain) | The Obsidian Butterfly's night moths |
| Sunsnare Hook (`maui`) | Sword | 3 | back, level, over | Snared | Hauled Sun (9, pull) | The sun that Maui caught |
| Seven Gates Sickle (`sickle`) | Scythe | 3 | reap, reapBack, harvest | Gate Toll | Seventh Gate (7, ring) | The seven veils given up at the gates of the world below |
| Pike-Jaw Spear (`pike`) | Spear | 3 | peck, whirl, impale | Second Jaw | River Rush (8, wave) | The great pike of the river of the dead |
| Xibalba Edge (`xibalba`) | Sword | 4 | down, back, stab, spin | House of Knives | House of Bats (8, rain) | The House of Bats |
| Thunder Duke's Drum (`leigong`) | Warhammer | 4 | swing, golf, whirl, thunder | Drum Spark | Duke's Drumbeat (5, ring) | The duke's thunderheads and the bolt in them |
| Night Barque Khopesh (`barque`) | Sword | 5 | level, riseBack, down, spinRise | Weighed Heart, Night Deck | Night Crossing (9, wave) | The boat that carries the sun through the night |
| World Tree Branch (`ygg`) | Staff | 5 | bolt, arc, arcBack, volley, bloom | Bark Skin, Living Sap | World Bloom (9, ring) | The world tree |
| Naga Keris (`keris`) | Daggers | 5 | lowRight, left, fangs, cyclone, pounce | Naga Venom, Cold Coil | Naga Coil (12, pull) | The naga that lives in the blade |
| Lightning Bird Edge (`impundulu`) | Sword | 6 | stab, rise, cross, leap | Arc Feather, Storm Thirst | Storm Nest (9, rain) | The lightning bird |
| Tengu Gale (`tengu`) | Katana | 6 | draw, kesa, swallow, twin, whirlwind | Keen Wind, After-Cut | Gale Cutter (8, wave) | The crow of the mountain |
| Nine Suns Bow (`houyi`) | Bow | 6 | shot, quick, twin, sunshot | Sun Fire, Archer's Eye | Nine Suns (9, rain) | Every sun Hou Yi shot down carried a crow |
| Caladbolg (`caladbolg`) | Sword | 7 | down, riseBack, spin, flurry, flip | Hard Light, Hilltop | Rainbow Arc (10, wave) | Its swing drew a rainbow |
| Seeress's Prophecy (`volva`) | Book | 7 | point, wave, lift, wave, prophecy | Foretold, Last Page | Prophecy Fulfilled (8, chain) | The seer's runes |
| Bakunawa, Moon Eater (`bakunawa`) | Greatsword | 7 | cleave, heave, tide, crush, moonfall | Deep Tide, Moon Hunger | Swallow the Moon (6, pull) | The dragon that swallows the moon |
| Heaven's Cave Tachi (`cave`) | Sword | 8 | rise, cross, lunge, spinRise, leap | Morning Light, Mirror Glare | The Cave Opens (9, ring) | The sun goddess leaves her cave |
| Haetae Guardians (`hfist`) | Gauntlets | 8 | jab, straight, hookLeft, upper, barrage, backfist, quake | Guardian Hide, Fire Eater | Twin Guardian Roar (12, ring) | The twin fire-eating guardians |
| Surtr's Twilight (`surtr`) | Sword | 9 | over, cross, spin, lunge, storm, flip | Muspel Fire, End of Days, Second Dusk | Twilight of Fire (8, wave) | The fire giant |
| Samjogo, Crow of the First Sun (`samjogo`) | Sword | 10 | rise, back, flurry, eclipse, skyfall | Sun Core, Three Talons, Sunset | Dawnbreaker (10, cuts) | The three-legged crow of the sun |
| Labyrinth Labrys (`labrys`) | Axe | 2 | chop, hewBack, split | Wrong Turning | Walls of the Maze (9, ring) | The walls of the labyrinth |
| Arash's Border Bow (`arash`) | Bow | 2 | quick, shot, quick | True Border | Dawn to Noon (7, wave) | The mountains his arrow flew over |
| Kamaitachi (`kama`) | Scythe | 4 | hook, reapBack, reap, harvest | Third Weasel's Salve | Three on One Wind (6, chain) | Three sickle weasels riding the wind |
| Xingtian's Defiance (`xingtian`) | Axe | 5 | hew, chop, hewBack, fell | Headless Stand, Old Grudge | War Dance (8, ring) | The headless giant, eyes on his breast |
| Bai Ze Codex (`baize`) | Book | 5 | lift, point, wave, point, prophecy | Named Spirit, Known Weakness | Loose Pages (8, back) | The pages of the book of spirits fly out as 3D blades and cut again on the way back |
| Scylla's Hounds (`scylla`) | Daggers | 6 | right, left, scissor, fangs, rush, pounce | Salt Wound, Sailor's Toll | One for Each Head (12, chain) | The hounds at Scylla's waist |
| The Dagda's Club (`dagda`) | Warhammer | 7 | golf, swing, whirl, golf, thunder | Killing End, Cauldron's Fill | Nine Fall, One Rises (7, ring) | One end kills, the other brings back to life |
| Gae Bulg (`gae`) | Spear | 8 | jab, whirl, peck, jab, whirl, impale | Barbed Wound, Last Barb | Thirty Barbs (9, pull) | The barbs that open inside the wound |
| Gram, the Reforged (`gram`) | Greatsword | 9 | heave, cleave, crush, tide, heave, moonfall | Dragon-Blood Skin, Fafnir's Heart, Twice Forged | Dragon Furrow (8, wave) | The dragon Fafnir |
| Pangu, Splitter of Heaven and Earth (`pangu`) | Axe | 10 | hew, hewBack, reel, split, sunder | Weight of Earth, Rising Sky, First Light | Heaven and Earth Part (10, cuts) | Stars above, mountains below, one seam between |
| Copper Sword (`dyrnwyn`) | Sword | 1 | level, back, over | Honest Edge | Full Weight (8, wave) | None: a plain first sword, one heavy cut |
| Stymphalian Bow (`stymph`) | Bow | 2 | shot, quick, twin | Bronze Feather | Birds of the Lake (7, rain) | The bronze-feathered birds of the lake |
| Serket's Stings (`serket`) | Daggers | 3 | lowLeft, right, scissor, pounce | Tail Sting | Breath Withheld (10, ring) | The scorpion: pincers first, then the tail |
| Steel Katana (`yuki`) | Katana | 3 | draw, swallow, men | Still Water | Single Draw (7, line) | None: one draw, and the cut opens a moment later |
| Vasilisa's Lantern (`vasilisa`) | Staff | 4 | arc, bolt, volley, arcBack, bloom | Burning Eyes | The Fire Goes Looking (8, hunt) | The flame leaves the lantern and hunts foes by itself |
| Midday Scythe (`noon`) | Scythe | 5 | reapBack, reap, hook, reapBack, harvest | Highest Sun, Heatstroke | Stroke of Noon (8, fall) | The light of noon falls in one burning column |
| Sedna's Harpoon (`sedna`) | Spear | 6 | peck, jab, whirl, peck, impale | Drowning Cold, Seal Skin | Keeper of the Deep (8, pull) | The whale that keeps the deep |
| Tablet of Destinies (`destinies`) | Book | 7 | wave, point, point, lift, wave, prophecy | Written Down, Last Line | So It Is Written (8, rain) | The first written signs, pressed into clay |
| The Hundred-Handed (`hundred`) | Gauntlets | 9 | straight, hookRight, jab, hookLeft, barrage, upper, barrage, quake | Another Hand, Three Brothers, Fifty Heads | Three Hundred Rocks (12, ring) | Three brothers with a hundred arms each |
| Dojigiri, Oni-Cutter (`doji`) | Katana | 10 | draw, swallow, twin, whirlwind, beheading | Beheader, Demon Blood, Clean Cut | The Head Bites Back (5, cuts) | One cut, then the demon king's 3D ghost head comes down with its jaw open and swallows the enemy |
| Dokkaebi Club (`dokkae`) | Warhammer | 1 | swing, golf, thunder | Goblin Luck | Gold, Come Out (8, rain) | Blue goblin fires, and the quake of a club that strikes gold |
| Carnwennan (`carn`) | Daggers | 2 | left, right, fangs | Out of the Shadow | Little White Hilt (8, chain) | The shadow cloak that hides Arthur, closing like a mouth |
| Grendel's Claws (`grendel`) | Gauntlets | 3 | hookRight, hookLeft, backfist, upper | Hall Raider | The Torn Door (9, pull) | Four claws rake, and the great hand shuts |
| The Wonder Stag (`stag`) | Bow | 3 | quick, twin, quick, shot | The Long Chase | To the New Land (7, wave) | Antlers full of stars, the deer two brothers followed |
| Oak-Feller (`oakfell`) | Axe | 4 | hew, hewBack, chop, split, fell | Deeper Notch | The Great Oak Falls (8, ring) | Tree rings and flying splinters, then the oak falls |
| The Ankou's Harvest (`ankou`) | Scythe | 5 | reap, hook, reapBack, reap, harvest | Creaking Axle, Last of the Year | The Cart Comes By (8, wave) | The wheels of the death cart, and the souls that follow it |
| Naga Fire (`naga`) | Staff | 6 | arc, arcBack, bolt, pirouette, volley, bloom | River Fire, Pearl of the Naga | Lights on the Mekong (8, rain) | The serpent under the river, breathing red fire globes |
| Excalibur (`calibur`) | Sword | 8 | lunge, back, rise, flurry, spin, leap | The Scabbard, Thirty Torches | Two Golden Serpents (9, pull) | The two gold serpents of the hilt, breathing flame |
| Gungnir (`gungnir`) | Spear | 9 | peck, whirl, jab, peck, whirl, impale | Never Misses, Runes on the Point, Odin Owns You All | The Wild Hunt (12, wave) | Odin's hunt: horses, the one with eight legs, and the wolf |
| Quetzalcoatl, Feathered Serpent (`quetz`) | Staff | 10 | bolt, arc, arcBack, volley, pirouette, descent | Ninth Wind, Breath of Life, Rain Before Him | Down the Temple Steps (10, cuts) | The feathered serpent winds down out of the sky |
| Kalevipoeg's Board (`kalevi`) | Greatsword | 1 | cleave, heave, crush | The Hedgehog's Advice | Edge On (8, ring) | The planks he struck with, edge first |
| Kappa's Bargain (`kappa`) | Katana | 2 | draw, kesa, swallow | Pulled Under | The Spilled Bowl (8, pull) | The cut is the river it drags you into |
| Cat Sìth (`catsith`) | Daggers | 3 | scissor, lowRight, lowLeft, pounce | Ninth Life | King of the Cats (8, chain) | The black cat prowls along the blades and pounces |
| Hide of Nemea (`nemea`) | Gauntlets | 4 | jab, straight, hookRight, hookLeft, quake | No Blade Bites | The Lion's Roar (9, ring) | Each punch is the mane, the last is the lion's jaws |
| Book of Thoth (`thoth`) | Book | 5 | wave, point, lift, wave, prophecy | The First Page, The Second Page | Speech of the Birds (8, chain) | The scroll unrolls with an ibis at its head |
| The Moon Rabbit's Mallet (`rabbit`) | Warhammer | 6 | swing, golf, swing, golf, whirl, thunder | Full Moon, Elixir | Pounding the Mochi (9, ring) | The rabbit's moons and stretched mochi follow the head |
| Scythe of Cronus (`kronos`) | Scythe | 7 | hook, reap, reapBack, hook, reap, harvest | The Hours Stop, Every Second Counts | The Clock Runs Back (9, pull) | The reap drags the hours behind it |
| Durandal (`durandal`) | Greatsword | 8 | heave, cleave, tide, cleave, crush, moonfall | Relics in the Hilt, The Unbroken Edge | Oliphant (10, wave) | Roland's horn sounds along the cut |
| Hidesato's Last Arrow (`omukade`) | Bow | 9 | quick, shot, quick, twin, sunshot | The Third Arrow, Centipede Venom, Between the Eyes | Seven Times Round the Mountain (10, wave) | The giant centipede coils round the bow and flies with the arrow |
| Ruyi Jingu Bang (`wukong`) | Spear | 10 | jab, whirl, peck, jab, whirl, pillar | Longer, Longer, Hairs of the Monkey King, Gold-Banded Body | The Pillar That Holds the Sea (12, cuts) | The staff grows as it swings, over the Monkey King's cloud |
| Circe's Wand (`circe`) | Staff | 1 | bolt, arc, volley | The Drugged Cup | Swine, All of You (8, chain) | Her herd of boars runs along the cast |
| Skofnung (`skofnung`) | Greatsword | 2 | cleave, tide, crush | The Bear Fights Beside Him | The Bear of Hrolf's Hall (8, ring) | The cut is a bear's arm, the last is its jaws |
| The Sibyl's Last Three Books (`sibyl`) | Book | 3 | point, wave, lift | Burned Unread | The Price Stays the Same (8, ring) | The scroll burns as it unrolls |
| Bane of the Nue (`nue`) | Katana | 4 | draw, kesa, swallow, men | Arrow in the Black Cloud | The Cloud Over the Palace (8, rain) | Black cloud, tiger's claws and a snake for a tail |
| Hammer of the Sampo (`sampo`) | Warhammer | 5 | swing, golf, whirl, thunder | Flour, Salt and Gold, The Mill Turns | The Many-Coloured Lid (9, pull) | The head drags the rim of the starry mill |
| Nuada's Silver Hand (`nuada`) | Gauntlets | 6 | jab, hookLeft, straight, upper, backfist, quake | Every Joint Restored, The Hand Moves Alone | Knot Without End (9, chain) | Each punch weaves a silver knot |
| Ame-no-nuhoko (`nuhoko`) | Spear | 7 | whirl, peck, jab, whirl, impale | Brine, The Stirring | The First Island (9, pull) | The spear stirs the sea and islands rise in its wake |
| Ammit the Devourer (`ammit`) | Scythe | 8 | reap, hook, reapBack, reap, hook, harvest | Heavier Than the Feather, Eater of Hearts | The Scales Tip (10, ring) | The crocodile lunges with the blade and shuts its jaws |
| Kun and Peng (`kunpeng`) | Greatsword | 9 | tide, cleave, heave, tide, crush, moonfall | A Back Like a Mountain, Three Thousand Miles of Spray, Ninety Thousand Up | The Fish Becomes a Bird (10, wave) | The great fish swims along the cut and dives as a bird |
| Gan Jiang and Mo Ye (`moye`) | Daggers | 10 | right, left, scissor, fangs, cyclone, lowRight, lowLeft, dragons | Never One Without the Other, Yin and Yang, What Went Into the Furnace | Two Dragons in the River (12, cuts) | Two dragons, one dark and one light, follow the two blades |

Numbers are in `Shared.WeaponPowers`; every row above comes from the two data tables.

## Checked

Filmed in a local copy of the place, one or more weapons of all 12 types: combos against a dummy and the put-away pose from behind (8 types also idle from the front). No script errors, 60 fps. Weapon against body and ground, measured frame by frame in play: none in attacks (17 weapons), none while putting away and drawing (15), and one frame while running (19; the katana touches a leg as it fades). Bow, book and gauntlets were not measured; two swords only in part. Later round: the greatsword's run measured at most about 8 degrees of turn a frame once settled (it was up to 77), and the tier 10 combo filmed in third and first person at 60 fps. Not checked: phone, gamepad, how other players see it, and the sound mix by ear.

# Void Gate (Scythe, medium-heavy)

## One idea
The blade does not travel to the enemy, it takes a door. Each swing runs the scythe into a cut in space beside the wielder; the part of the blade that has gone in is gone from the weapon and comes out of a second cut behind the enemy, at the same moment and the same angle. It is the same blade, moved by the same rule in every blow (`far * near:Inverse() * blade`), never a picture of one. With a full weapon doors open all round the enemy and the blade comes out of every one.

## Silhouette
A long dark haft with a jointed neck. The head is an eye: an almond-shaped frame, open in the middle, with a gold orb in an iris hanging free inside. One very large crescent grows out of the eye to the front. Behind the eye two short broken pieces of frame float free, so the back is light and the front heavy. The butt ends in a small hook that repeats the crescent.

## Colours
| Part | Colour |
|---|---|
| Haft, frame | deep navy steel, worn edges |
| Rims, rivets, orb | old gold (the accent of the metal) |
| Blade, edge of every door | turquoise, turning rose at the points, like oil on water |
| Inside of every door | night blue with stars; it has depth, it is a bowl and not a disc |

Not used, because other weapons own it: black hole and orange (Dark Star), glass crescents (Dawnbreaker), indigo wings (Moth Queen), ink (Inkdragon), cracks in the ground (Magma Heart).

## Fighter
A reaper who hardly walks: wide, low stance, side-on, the blade behind the back before each blow, then one long pull. Two hands on the haft, the lower one steers. The scythe is dragged, never poked.

## Combo
| # | Name | Way | Doors | Source clip |
|---|---|---|---|---|
| 1 | Reap | flat, right to left, at the waist | one at the left, one behind the enemy | `Sword_Heavy_Combo`, first cut |
| 2 | Return | rising, over the head to the left | one at the right, one low behind the enemy | `Sword_Heavy_Combo`, second cut |
| 3 | Hook | out to the right, round to the front, then pulled in | one above the wielder, one above the enemy | `two-handed-horizontal-swing` |
| 4 | Wheel | full turn, flat, one hand | two doors, the blade comes out twice | `Sword_Heavy_Combo`, turn |
| 5 | Gallows | leap, steep cut | one in front of the feet, one under the enemy, the blade comes up out of the ground | `jump-attack` |
| 6 | All Doors | spin over the head, then one great cut | the summon | `staff-spin`, then `Sword_Heavy_Combo`, last cut |

Rhythm: slow, quick, slow, quick-quick, slow, long. Final numbers stand in `src/shared/WeaponPacks/VoidGate/init.luau`.

## A slash
The cut stays open for a moment: a crescent with stars inside and a turquoise edge, pointed at both ends. It does not fade. It closes like a seam from both ends to the middle, and a few star points fall out.

## A door
A line, 0.06 s. It opens to an eye, 0.08 s, a little too wide, then settles. Inside is the bowl of stars, the rim runs round it. The blade passes. The door closes to a line and the line pulls together to a point, 0.16 s.

## Full weapon: All Doors
| Second | What happens |
|---|---|
| 0.00 | The scythe spins over the head and opens the first door: flat under the enemy, it holds them in place |
| 0.05 to 0.35 | Seven doors open in an arch over and behind the enemy, all looking at the middle. The enemy stays free to see |
| 0.36, 0.54, 0.72 | The blade comes out of the two lowest doors, then the next two, then the top three: the strikes climb. The blades stay in |
| 0.95 | All seven blades drive deeper at once |
| 1.10 | The doors shut and the great cut stands alone in the air: one wide diagonal through the enemy, on the side the watcher sees. That is the last blow. Star points and rim splinters fly out, and what is left goes down into the floor door, which snaps shut |

Everyone else who is caught gets one door at the back and one blade out of it at 0.95. At a giant the arch grows with its height and width, at most to 2.2 times. In first person the doors and cuts are smaller, so that they never cover the enemy.

## Opening
First time, 1.5 s: a seam opens beside the wielder. The scythe shoots out of it turning, dives into a second door in front, comes out of a third above, round the wielder in one flat turn, and drops into the lifted hand, where the orb lights and the eye opens. A last door opens flat under the feet as the butt strikes the ground. All doors shut. Later times, 0.4 s: one door at the shoulder, the hand pulls the haft out of it.

## Worn
Held: a thin run of turquoise light along the cutting edge, star points that fall into the eye; the frame opens a little further with each hit until the weapon is full. On the person: a small gold bracelet door round the left wrist. On the back: blade down behind the shoulder, orb dim, no aura. In first person the scythe rests over the shoulder, outside the view, until a blow brings it in.

## Block
A door the height of the wielder opens in front with two navy and gold lids, half shut like an eye. What strikes it goes in; a small door opens beside the attacker and the light of the blow comes out there. Parry: the lids snap open and the blade comes out of the attacker's side of the door. Broken guard: the lids crack into their plates and the seam tears shut. The pose is `weapon-block`, 0 to 0.8 s: a shorter clip makes the body fall back to its stance between two blends.

## Sounds
Deep, soft and wide: an air pull before each door, a low anime swing with a whoosh that is cut off at the near door and comes back from the far one, a dull heavy cut, a closing "clap" of air. No steel ring, no bells. The combo is mixed under the summon, and there is a breath of quiet before the great cut. Roles and ids: `src/client/WeaponPacks/VoidGate/Voice.luau`.

## Numbers
Medium-heavy: gaps 0.6 to 0.9 s, about 600 to 750 damage in 5 s of combo. Passives: `splash` (the blade finds a second door), `execute` (closed on the weak), `haste` (short ways).

## References
Look and timing only; nothing of them is in the repo. DoubleCats, black hole portal (lobed bright rim, starry body); DoubleCats, black hole portal pack for Roblox (broken rim that runs round); CGHOW, rift portal (opens from a line, lights the ground); onetupthree, night elf scythe (thin pointed crescents, flat ring); Vergil's Judgement Cut End (many cuts at once, held as lines, then the break); the eye in the head of Kayn's scythe in League of Legends (Riot Games).

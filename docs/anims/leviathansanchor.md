# Leviathan's Anchor (R6, two-handed, tier 10)

A ship's anchor as tall as a man, swung as a greatsword by the shank. The one idea: **every swing is a wave, and
something lives in it.** The waves are drawn like an old woodblock print, deep teal with pale flow lines and white claws
of foam on the leading edge. The blade leaves the hilt on a chain, bites, and hauls the enemy back. When the weapon is
full, a wave rises out of the ground and the leviathan inside it falls on whoever the anchor holds.

**Before a public release:** the wave shape follows Hokusai's "Great Wave" (public domain). The effects were studied on
the reference videos named in `docs/CREDITS.md`; nothing was copied out of them.

Motion: body motion made with Kimodo (NVIDIA Open Model License, commercial use allowed), chosen in
`art/leviathansanchor/clips.json` and converted to R6 by `scripts/retarget.py` into
`Shared.WeaponPacks.LeviathansAnchor.Motion`. The Kimodo files are not in the repo. Block from the Mesh2Motion clip
`weapon-block` (CC0).

- **Silhouette:** a broad anchor head with two barbed flukes as the point of the sword, a ring for a pommel with a short
  hanging chain. No other weapon has a wide, two-armed end that points forward.
- **Three colours:** deep teal, foam white and silver, one red gem.
- **One light:** the red gem in the middle of the anchor head, the beast's eye.

## Fighter

A deckhand who fights with the weight of the thing: the feet are set wide, the hips pull first, the arms follow, and the
anchor arrives last. Nothing is quick except the moment it lands.

## The combo

Five blows, each on its own plane, made and measured from the clips (seconds at attack speed 1).

| Click | Move | What it does | Head is fast | Hit | Next blow from |
|---|---|---|---|---|---|
| 1 | `LeviathansAnchorHeave` | rising diagonal, dragged up from behind, step 4 | 0.18 to 0.36 s | 0.27 s | 0.60 s |
| 2 | `LeviathansAnchorSweep` | wide level cut back across, step 5 | 0.30 to 0.68 s | 0.47 s | 0.82 s |
| 3 | `LeviathansAnchorCast` | the head flies off the hilt on its chain, bites 20 studs ahead, and is hauled home | 0.28 to 0.56 s | 0.52 s | 1.02 s |
| 4 | `LeviathansAnchorMaelstrom` | one full turn, hits all round, step 3 | 0.15 to 0.80 s | 0.42 s | 0.96 s |
| 5 | `LeviathansAnchorBreach` | overhead slam, a column of water breaks out of the ground; with a full weapon the summon | 0.60 to 0.86 s | 0.80 s | 1.40 s |

- The wave of a cut is one solid piece of water that runs along the way the head took: thin at the start, tall at the
  leading edge, where white claws of foam curl over. It sinks into the ground as a whole, it is never faded as a sheet.
- In first person the same wave is drawn whole before the eye, lower and slimmer, so the enemy stays visible.
- A hit throws a crown of water off the struck body, a short star, and drops that fall back.
- Every hit drags its target in (`pull = 60`); on the third blow the chain visibly does it.

## The full weapon: The Beast Below

Four hits raise the tide, the fifth blow lets the anchor down. Radius 14; everyone in it is dragged to the middle and held
until the beast lands. The wielder can walk the whole time.

1. 0.00 s: the slam. Water runs out of the ground, chains of foam close round those it holds.
2. 0.05 to 0.7 s: the great wave rises beside the middle, 16 studs tall, and curls. The leviathan is inside it, seen
   through the water, and comes up with it.
3. 0.7 to 1.3 s: the crest breaks. The beast leaves the wave, jaws open, and falls on the held.
4. 1.3 s: the blow. A crown and columns of water; the beast goes on through the ground, its body follows its head down.
5. 2.05 s: the tail fluke comes out last, stands for a moment and slaps the ground.

A wave between the player's own camera and the fight thins out. The screen never goes black, grey or white.

Passives: **Ground Swell** (30 % of the damage to those beside the target), **Drowning** (25 % again over 3 s), **Rising
Tide** (hits in a row grow by 6 %).

## Draw and put away

- **First draw (1.5 s):** a whirlpool opens at the feet and the chain runs down into it, taut. Two hauls, hand over hand,
  and the anchor comes up out of the deep with water pouring off it. It locks onto the hilt; behind the wielder the tail
  of the beast rises and slaps the ground.
- **Later draws (0.4 s):** a swing off the back, a spray of drops, the gem lights up.
- **On the back:** visible, colder and darker, the gem almost out.

## Worn while it is held

The loose end of the chain is wound round the forearm and swings with it. Drops run along the blade and fall. A small,
see-through leviathan swims round the blade; it is faint when the weapon is empty and clear when it is full.

At night the water and the metal keep a faint light of their own (`Water.night`), by day none.

## Holding and block

Right mouse button, **Breakwater**: the anchor is held across the body and a small standing wave rises before the wielder
(6 % gets through, 22 guard). A blow makes the wave bow and spray and pushes the wielder back a little. Met within 0.16 s
the wave breaks outward over the attacker, with a crown of water, and pushes them 8 studs away. A broken guard throws the
wave back onto its owner, who is driven back.

## Sound

A deep slow swing, the rush of water over it and the chain under it. Hits are heavy things dropped in deep water plus one
low drum. The summon is a breaking wave with a whale's voice, whose loudest moment falls on the blow of the beast. Ids:
`Client.WeaponPacks.LeviathansAnchor.Sounds`.

## Rules it keeps

- No bare rings, no grey smoke, no wire, no flat picture standing for a thing: wave, crown, column, whirlpool, drop and
  beast are all models (`art/leviathansanchor`).
- The weapon never grows and never glows as a whole; its one light is the gem.
- No button skills. Nothing needs EditableImage or EditableMesh.

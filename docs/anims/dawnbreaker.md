# Dawnbreaker (R6, two-handed, tier 10)

A greatsword that snapped long ago. The hilt, a ring guard and a torn stub of steel are left; the rest of the blade floats in front of it as nine shards of blue light. Every blow pulls the shards nearer. For the last cut they join, the sword is whole for a moment, and the sun rises out of the cut.

**Before a public release:** the broken sword that becomes whole follows a design that belongs to Riot Games (Dawnbringer Riven, League of Legends). The user allowed such copies for now and will change them later. Several sounds have no stated licence either (`docs/CREDITS.md`).

Motion: real clips from two CC0 libraries (`docs/CREDITS.md`), chosen in `art/dawnbreaker/clips.json` and converted to R6 by `scripts/retarget.py`. Draw, put away and the first draw are our own poses in `art/dawnbreaker/design.luau`, solved by `lune run scripts/style_solve Dawnbreaker`. Run `lune run scripts/guard_bake Dawnbreaker` after any change to a clip. Everything of the weapon is in `src/shared/WeaponPacks/Dawnbreaker` and `src/client/WeaponPacks/Dawnbreaker`; the model is built by `art/dawnbreaker/make.sh`.

## Fighter
Heavy, both hands, over the shoulder. The hips turn first, the sword trails behind and comes round late.

## The combo
Seconds are at attack speed 1.

| Click | Move | Source | Blade cuts | Hit | Next blow from |
|---|---|---|---|---|---|
| 1 | `DawnbreakerFall`: down from the shoulder, step 4 studs | Quaternius `Sword_Attack` | 0.15 to 0.31 s | 0.23 s | 0.52 s |
| 2 | `DawnbreakerRise`: rising cut, step 4 studs | Quaternius `Sword_Attack`, second half | 0.25 to 0.42 s | 0.36 s | 0.56 s |
| 3 | `DawnbreakerWheel`: wide flat turn, step 5 studs | Mesh2Motion `two-handed-horizontal-swing` | 0.30 to 0.50 s | 0.41 s | 0.68 s |
| 4 | `DawnbreakerReap`: low rush, step 8 studs | starts in Mesh2Motion `two-handed-horizontal-swing` (where blow 3 ends), then Quaternius `Sword_Dash` | 0.28 to 0.47 s | 0.37 s | 0.70 s |
| 5 | `DawnbreakerSplit`: overhead slam that cracks the floor, step 5 studs | Mesh2Motion `two-handed-overhead-slam` | 0.40 to 0.56 s | 0.50 s | 0.84 s |
| 6 | `DawnbreakerWhole`: gathers the light, then one cut with the whole blade, step 8 studs | Mesh2Motion `attack-ground-pound`, Quaternius `Sword_Regular_Combo` | 0.94 to 1.12 s | 1.04 s | 1.50 s |

- The hit times are read off the speed of the blade's tip; `art/dawnbreaker/motion.py` prints it.
- A cut is a crescent of nine panes of light that light up one after the other along the swing, then break and fly off along the cut (`Panes.luau`). There is no soft trail.
- Attack speed (0.5 to 2.5) scales motion, damage windows and effects together. The player can walk while attacking.

## First Light, the last cut
Each blow that hits adds one charge. A full sword always goes straight to blow 6.

1. A broken ring of light closes round the body and runs into the blade. The shards join, and the edge turns from blue to the red of dawn.
2. The cut stays open in the air. Everyone within 14 studs of it is held and drawn to its middle.
3. After 0.5 and 0.8 s it cracks and tears wider.
4. At 1.15 s it breaks. The sun, a rim of nine panes with long rays, stands up out of the ground, stones fly, and everyone within 9 studs is hit.
5. The shards are thrown apart and drift back to the broken end.

The size follows the height of the target's body. Passives: Daybreak (30 % of a blow also hits those next to the target), Nearer Dawn (each blow in a row is 5 % stronger), Last Dusk (50 % more damage below 30 % health).

## Draw and put away
- First draw, 1.5 s: panes whirl up round the owner and rush into the blade, the horizon lights up behind, and the sword breaks again.
- Later draws, 0.34 s: off the back into the shoulder hold. An attack cuts it short.
- Put away, 0.62 s. On the back the shards sleep close to the broken edge, without haze or motes.

## Worn while it is held
A small broken ring of light round the sword arm that closes with the power. It is not shown in first person. The blade has a faint haze where the missing half was, and a few motes leave the broken edge.

## Block
The sword is held across the body, and the nine shards stand over it in a half circle, like the rays of a rising sun. The ring of the arm opens to the same half sun, so that it can be seen from behind. A blocked blow makes the rays shiver, a perfect block flashes them, and a broken guard throws them apart. Motion: Quaternius `Sword_Block`. Rules: [block.md](block.md).

## Sound
Deep, short anime swings without steel, with glass-like cracks for the light. Ids, pitch and cut points: `Sounds.luau`; ids by role in `docs/CREDITS.md`. All were chosen by measurement (swings 75 to 94 % of the energy below 200 Hz) and not yet judged by the user's ear. In the game the combo runs at about -20 dB and the last cut 4 to 6 dB louder; the peak is -2.9 dB.

## Measured in play
- Running and standing: blade never in the body, at most 89 degrees of turn in a frame, floor touched for one frame at the end of blow 1. Attack speed 2.5: at most 127 degrees, in one frame of blow 5.
- Damage about 757 per 5 s against a practice dummy.
- The number of parts is the same before and after 20 s of fighting.

## Open
- Swap the design and the unlicensed sounds before a public release.
- Not tested: phone, gamepad, the view of a second player, several wielders at once, attacks with an arm missing, the uploaded pieces in the live place.
- On the very first use after joining, the sword shows a few seconds late while its pieces load.

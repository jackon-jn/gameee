# Inkdragon

A katana of living ink. Every cut is one stroke of a wet brush: it stays in the air for a moment, dries, and breaks into drops. The sixth cut makes the ink that dripped to the ground run together into a dragon, and it rushes through the enemy.

**Before a public release:** the blade, the guard and the black strokes with a green edge follow Riot's splash picture of Yasuo. They have to be replaced or changed enough to be ours.

Motion: `src/shared/WeaponPacks/Inkdragon/{Motion,Clips,Turns}.luau`, from `art/inkdragon/clips.json`. Numbers: `src/shared/WeaponPacks/Inkdragon/init.luau`. Look and sound: `src/client/WeaponPacks/Inkdragon/`. Model: `art/inkdragon/`.

## Shape and colours
- One long, quiet curve. The last third of the blade is split like the end of a dry brush: three points of different length.
- A wide guard of bronze steps (a square spiral), longer on one side than on the other.
- A cord of green silk at the end of the grip, with a brush of black hair hanging from it.
- Three colours: ink black, acid jade, old bronze. Only the ink channel along the edge gives light.

## Fighter
Medium-light. Low, long steps, the body goes with the brush. Two quick strokes, a third that takes its time, a spin that paints a circle, a dash, and the last wide sweep.

## The combo
| Click | Move | Source clip | Stroke |
|---|---|---|---|
| 1 | short rising cut from a crouch | `ual2` Sword_Regular_A | rises from low left |
| 2 | flat cut back into a wide lunge | `ual2` Sword_Regular_B | flat, low |
| 3 | knee up, then down over the head into a deep lunge | `ual2` Sword_Regular_C | falling, steep |
| 4 | whole turn of the body | Mesh2Motion Kick_Spin, sped up | a full circle round the fighter |
| 5 | crouch, then a dash through the enemy | `ual2` Sword_Dash | one long stroke that bows round the enemy, rising |
| 6 | deep sweep across the whole front | Mesh2Motion Sword_Attack | the widest stroke, and the summon |

All CC0. None of these is used by the Soul Sword.

## The stroke
Hard shape first: black, dry-brush streaks, pointed at both ends, a thin jade edge on the inside. It follows the true path of the blade. It is drawn with the cut (0.1 s), stays wet for about 0.35 s, dries into streaks, and falls as drops. Drops leave blots on the floor for about 2 seconds.

Both ends run out to a point, and a stroke seen from its side is drawn thinner. No stroke is wider than 1.8 studs, and one near the camera is thinner still; a longer reach makes it longer only. A rim of teal light behind the black keeps the outline readable at night. Where a blow lands there is a four-pointed star for 0.2 s, and the struck body lights up for an instant. In first person strokes are a fifth as wide and dry twice as fast.

## The summon (sixth cut, after a full weapon)
| Second | What happens |
|---|---|
| 0.00 | the sweep hits; the enemy is held where it stands; a ring of blots spreads on the floor |
| 0.00 to 0.25 | small drops of ink run along the ground in three trails to the place behind the shoulder; nothing broad lies over the cut |
| 0.25 | the head of the dragon opens its mouth out of the ink, twice as tall as the fighter |
| 0.25 to 1.25 | it rushes forward in one long wave, body after it, through the enemy, closes round it and turns up |
| 1.25 | the blow: one star of light, all old strokes dry at once, and the dragon runs apart into falling ink over 0.45 s |
| to 2.4 | drops fall, blots dry, a little jade light goes out |

## Draw and put away
- First time (1.5 s): a blot opens on the floor, ink climbs in strokes round the body, a brush stroke is pulled along the empty hand and the blade is what stays when it dries. A small dragon circles the blade once and goes into it.
- Later (0.4 s): one short stroke along the blade.
- Put away: one flick, drops fly off, and the sword goes to the back.
- On the back: the sword alone, no light but its channel.

## Worn while held
Thin ink runs along the blade from the guard to the points and drips from the tip. A line of ink flows round the forearm of the sword hand.

## Block
Motion: `m2m/weapon-block.glb` (Mesh2Motion, CC0), the blade held across the body.

Two strokes wind about each other across the chest and keep flowing, like running water, while the button is down. A hit makes them splash and leaves a star of light; a perfect block leaves a bigger star.

## First person
During the block and at the end of the first draw the sword is drawn at its own place before the camera (`Sight.luau`): in the hand it would fill the view. Only the visible pieces move, never the handle, so the guard and the hits are not touched. It rises from under the view and sinks out of it again. A hit knocks it back, a guard break throws it out of view.

## Sound
Wet brush, heavy cloth and dark air, no steel. The dragon is a low breath and a wave.

## Open
See the pull request.

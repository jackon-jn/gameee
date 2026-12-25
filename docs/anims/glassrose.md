# Glass Rose (daggers, two hands)

**Idea:** the daggers plant glass. Every stab leaves a rose of real glass growing out of the wound, and it stays there. After a full weapon the last blow makes all of them bloom at once, and pulling the daggers out breaks every one of them.

## Silhouette
- A long, straight, slim crystal blade (2.3 studs), cut like a gem, that ends in a needle. Three crystal fins of falling length stand behind the guard on one side only.
- The guard is a claw of black-green thorn stems that grips one open glass rose, off the middle, so the outline is not symmetrical.
- The grip is wound with a thorn stem and ends in a closed bud.
- The left dagger is the same shape, mirrored and one fifth shorter.

## Colours
| Part | Colour |
|---|---|
| Rose glass (glow) | 255, 128, 160, with a near-white edge only at the start of a blow |
| Wine (deep) | 94, 9, 42, under every bright shape |
| Bottle-green glass (stems, thorns) | 12, 62, 46 |

One accent of light: the heart of the guard's rose. The blade is pale, clear glass and does not glow.

## Fighter
Quick, low and precise, like someone who gardens with knives: short stabs from a bent stance, a different height each time, and a long lunge that ends the sentence.

## Combo
Seven clicks. All attack motion is from clips made for this weapon with NVIDIA Kimodo (`kimodo_rose.glb`). Between attacks the wielder stands upright in guard (`Sword_Idle` in `ual1.glb`, CC0).

| Click | Move | Source clip | What is new |
|---|---|---|---|
| 1 | Left jab, chest high | `rose23_01`, first half | straight line, very short |
| 2 | Right cross-stab, shoulder turned in | `rose23_01`, second half | other hand, longer reach, step |
| 3 | Low thrust from a crouch, torn back out | `rose42_03` | two hits, knee height, body drops |
| 4 | Three stabs on a running lunge | `rose42_06` | three quick hits, left, right, right |
| 5 | Arms crossed, then ripped open | `rose11_07` | the only cut: two thorn stems tear outward |
| 6 | Deep lunge, the whole body behind one point | `rose11_00` | longest reach, one hard hit |
| 7 | **Full Bloom** (summon) | `rose11_04`, then `rose11_09` | leap, both daggers into the ground, rise and pull |

## Effects of a blow
- **Main:** a thorn of rose glass drives out along the line of the stab, straight through the target: thin, faceted, with side thorns. It is whole within 0.05 s.
- **Break:** it cracks from the hand to the point, and falls apart in shards that fly on along the stab. Gone after 0.4 s. It never fades as a whole.
- **Hit:** a small hot point, a four-pointed star, needles of glass, and a flat rose flash on the body for less than 0.2 s.
- **Leftover:** a glass rose opens at the wound and stays there. Up to seven on one target.
- **Every stab** also throws a small crown of thorns out of the wound.
- **Beside the wielder:** each stab sends a fan of long thorns past the shoulder of the stabbing hand, so that the blow can be read from behind. Click 3 runs a furrow of thorns over the ground, the third stab of click 4 opens a crown upward, click 6 a large crown.
- **Click 5:** two curved stems with thorns instead of a crescent, one to each side, and a low hedge of thorns that breaks out of the ground ahead.

## Opening (first draw, 1.5 s)
| Second | What happens |
|---|---|
| 0.00 | Two green glass stems break out of the ground beside the feet |
| 0.10 to 0.55 | They wind up around the person and carry one closed bud each to the hands |
| 0.60 | Both buds open, petal by petal, and a large open rose stands round the wielder's feet |
| 0.90 | The roses burst. The shards stop in the air, turn, and shoot together into two blades |
| 1.10 | The blades are whole, a bright edge runs up them, the stems crack and rain down as splinters |

Later draws take 0.4 s: shards close into the blade.

## Worn while held
- Along the blades: thorns of glass climb both edges, lean away and are gone at the point. Small splinters lift off, a soft rose shine runs up the cut faces.
- On the person: one glass rose on the left shoulder with a short stem. It opens a little with every rose planted and shuts when they break.
- On the back: both daggers crossed, quiet, without any effect.

## Block: Rose Window
The daggers cross, and a round gothic window of stained glass stands before them: green glass tracery with panes in rose, wine and clear. Every blow it takes breaks a few panes. A perfect block bursts all panes toward the attacker, while the frame stands a moment longer. It covers the whole upper body. In first person the raised daggers turn see-through, so the window is what one sees.

## Full Bloom, second by second
| Second | What happens |
|---|---|
| 0.00 | Leap. The daggers are raised, points down |
| 0.45 | Both daggers go into the ground. A flash, a dent of light, splinters |
| 0.45 to 0.60 | Thorn stems race over the ground to the target |
| 0.60 | They break out round it, wind up its body and hold it still |
| 0.70 to 1.10 | All planted roses grow. A giant glass rose opens behind the target and leans toward the wielder, petal by petal, with a dark heart and light edges, so it is seen whole from behind the player |
| 1.20 | Everything stands still. The wielder rises and pulls the daggers out |
| 1.25 | A crack runs through every petal, then all of it breaks at once: the blow |
| 1.25 to 2.20 | Large shards fly out and fall, small ones glitter, a few petals turn slowly down |

Everything grows with the height of the target.

## Damage
Bleeding from the thorns (dot), more damage with each rose (ramp), haste for the wielder. The seventh blow is the burst.

## Sounds
Light anime swings, short and dry. Glass is dark and thick, never a bell: a crack on a hit, creaking growth for the roses, one deep shatter with a low thud under it for Full Bloom.

## References looked at
- The picture of the weapon: official League of Legends skin art of Talon (thorn guard that holds a glass rose, fins behind the guard).
- DonutLee1, "Psychis ice eruption": real crystal that flashes, cools, shows its facets and breaks from one end to the other.
- O Eduh Dev, "Piercing Dagger": thin needles far through the target, stars left behind.
- Divergent VFX, Acheron ultimate: large solid petals and flying shards.

Before a public release: the guard with the rose follows the Talon picture closely and must be changed.

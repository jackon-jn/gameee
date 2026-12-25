# Zero Second (R6, katana, light, tier 10)

A dark, slender sword with a hooked split edge and a thin line of cold light. Its wielder steps out of time for one second. In that second everything stands still, and every cut that was made in it waits in the air. Then time moves on, and all of them land together.

**One idea:** the cut comes first, the wound comes later.

**Before a public release:** the sword follows a picture that belongs to Riot Games (Master Yi skin art, League of Legends). The user allowed copies for now (`docs/CREDITS.md`).

## Two states
Everything the weapon draws is in one of two states, and the change between them is always one instant.

| State | Look |
|---|---|
| Frozen | cold blue light `(150, 235, 255)`, hard edges, no movement at all; navy `(16, 30, 66)` under it so that it reads on bright grass |
| Landed | crimson `(255, 62, 104)` with a white core, wide for a blink, then torn into dashes along its own line |

Crimson is seen only at the moment a cut lands.

## Silhouette
A long single-edged blade that leans back at the tip, with a second, shorter edge split off near the guard. The guard is a pair of uneven hooks. Three dark fins of the same steel belong to the wielder's left shoulder.

## Fighter
Upright and calm, then gone. Every blow starts from a drawn stance and is over in a quarter of a second. The last blow is a real sword draw: one flat cut, a second of stillness on one knee, and the click of the sheath.

## The combo
Whole-body clips, seconds at attack speed 1. Rhythm: quick, quick, short stop, double, long, summon.

| Click | Move | Source | What is new |
|---|---|---|---|
| 1 | `ZeroSecond1`: down from the right shoulder | Mesh2Motion `one-hand-slash-combo`, first cut | falling plane |
| 2 | `ZeroSecond2`: back up from the left hip | Mesh2Motion `one-hand-slash-combo`, second cut | rising plane |
| 3 | `ZeroSecond3`: low lunge cut | Kimodo, made from words | flat and close to the floor, travels 7 studs |
| 4 | `ZeroSecond4`: from high down to the front, then low and up again | Kimodo, made from words | two cuts in one blow |
| 5 | `ZeroSecond5`: wide diagonal cut | Kimodo, made from words | the widest circle |
| 6 | `ZeroSecond6`: the drawn cut, the kneeling and the sheathing | Kimodo, two clips joined | the summon |

Stance: Quaternius `Sword_Idle`. Block: Mesh2Motion `sword-block`.

## Effects of a blow
| Beat | Time | Shape |
|---|---|---|
| Moments | during the cut | four or five copies of the blade stay where the blade was, for a blink each |
| Main | 0.08 s | one unbroken modelled crescent opens along the real path of the tip; it grows with a tall target |
| Stop | 0.15 s | the crescent stands completely still |
| Break | 0.15 s | the crescent breaks into six pointed shards that slide on and thin out |
| Hit | at once | a small star and a cut line that hangs through the enemy |
| Landing | 0.3 s later | the line turns crimson, opens wide and tears; a second, smaller hit sound |

## Opening
- First time, 1.5 s: seven copies of the sword tick into place round the player, one after the other, and stand there. Then all of them strike inwards at once, and where they meet is the sword.
- In first person the seven copies stand in a wide row before the eye, with the target free in the middle, and meet at the hand at the right.
- Later, 0.4 s: three late moments of the blade snap into the hand.
- Put away: it lies on the back, dim, with no effect.

## Worn while held
- On the blade: two moments of it that are always a tick late. They do not follow, they jump. They grow calm while the blade turns fast, so a run or a quick combo stays readable.
- At the guard: one small cold light, so the sword can be seen at night.
- On the person: the three fins at the left shoulder, which tick instead of floating.

## Block: Held Breath
Five moments of the blade stand before the wielder like an open fan.
- Hit: the blade that was struck goes out for a moment and comes back.
- Perfect block: all five swing at once, and two cuts land on the attacker a third of a second later.
- Guard broken: time gets hold of the blades again and they fall to the ground.

## Zero (summon)
Every blow of the combo remembers the pose of its stroke. The summon shows them again: the second that was taken out of time holds the whole combo.

| Second | What happens |
|---|---|
| 0.00 | One flat drawn cut. The enemy and everyone close to it are held. |
| 0.12 | The wielder is gone, with a clean white puff. The enemy turns cold blue. Stones hang above the ground. |
| 0.14 to 0.77 | Ten long cuts appear through the enemy in an uneven rhythm. Five blue moments of the wielder stand round it, each in the pose of one blow of the combo. |
| 0.86 | The wielder is back on one knee and slides the sword into its sheath. Nothing else moves. |
| 1.13 | The click. The cuts land one after the other, and each blue moment turns crimson and goes through the enemy. |
| 1.45 | The last cut: a large cross. The stones are thrown out and fall. |
| to 3 s | Five cuts in the ground cool from crimson to nothing. |

This blow always plays at normal speed, whatever the attack speed is, so that the click and the server's blows stay together.

## Damage
About 680 in 5 seconds on one target at normal attack speed, measured on a practice dummy.

## Sounds
Short dry anime cuts with weight under them. Landing is its own small sound. The summon falls quiet under a held tone, then the click, ten fast cuts, and one deep last hit. No bells and no ticking. Role names begin with `zerosecond_`.

## References looked at
Rokuh, Judgement Cut End (the order: cut, stillness, sheath, all cuts at once); Vergil in Devil May Cry 5 (the wielder kneels with the back to the enemy while the cuts land).

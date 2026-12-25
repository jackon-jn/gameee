# Moth Queen (R6, two daggers, light, tier 10)

Two long, gently S-curved daggers of dark steel and old gold, each with a blade of moonlit crystal veined like a moth's wing. Whoever holds them is the queen of a swarm. Every cut is a wing beat: the slash is a thin blade of wing membrane, bright at its front edge, that tears into scales and moths. Hits leave glowing wing dust on the enemy, and dust is what the moths feed on.

**One idea:** dust calls the moths.

**Before a public release:** the dagger follows a picture that belongs to Riot Games (Katarina skin art, League of Legends). The user allowed copies for now (`docs/CREDITS.md`).

## Silhouette
One long curve that leans forward and ends in a thin dark tip. The dark spine and the gold rim hold a large calm crystal. The guard is one half-open moth wing, on the outer side only. The pommel is a short second blade curved the other way.

## Colours
| Use | Colour |
|---|---|
| Light: crystal, wings, front edge of a slash | moonlight, pale cyan at the tip to periwinkle at the grip, `(150, 165, 255)` |
| Under the light, so it reads on bright grass | deep indigo `(52, 40, 120)` |
| Metal, wing veins | near-black steel with old gold `(176, 138, 74)` |

White only on the thinnest front edge.

## Fighter
Quick and close to the floor, never still, both hands at work. Short cuts in pairs, a turn on one foot, then a long flat lunge on open wings. She leaves the ground only once, for the summon.

## The combo
Whole-body clips, seconds at attack speed 1. Rhythm: quick, quick, quick, slow, long, summon.

| Click | Move | Source | What is new |
|---|---|---|---|
| 1 | `MothQueen1`: flat cut, right hand | Mesh2Motion `dual-wield-combo`, first half, with a held end so that a slow attack does not jump into the next cut | flat plane |
| 2 | `MothQueen2`: low cut back, left hand leads | Mesh2Motion `dual-wield-combo`, second half | rising from the knee |
| 3 | `MothQueen3`: two whirls, the arms flung open like wings | Quaternius `Sword_Regular_A`, `Sword_Regular_B` | two turns, two cuts |
| 4 | `MothQueen4`: both blades up, crossed cut down | Mesh2Motion `dual-wield-cross-slash` | two crossed planes |
| 5 | `MothQueen5`: long flat lunge, wings open | Quaternius `Sword_Dash` | travels, arms spread like wings |
| 6 | `MothQueen6`: the swarm | Mesh2Motion `dagger-stab`, `backflip`, `dual-wield-cross-slash`; Quaternius UAL1 `Swim_Idle_Loop` for the hover | leaves the ground |

## Effects of a blow
| Beat | Time | Shape |
|---|---|---|
| Main | 0.12 s | a thin 3D crescent that runs to a point at both ends: white front edge, periwinkle body, indigo under it; every stroke has its own tilt; 5.7 to 7 studs in radius, so it shows past the wielder's back |
| Break | 0.25 s | the crescent itself tears (its own modelled moments, no fading picture); one or two moths leave the end of the cut |
| Hit | 0.3 s | a short one-colour flash of the body, a star beside the wielder, sparks along the cut; scales stay on the body and thicken with every hit |
| Leftover | 1 s | dust sinks, two moths circle the enemy |

Blow 5 throws a dart of four twisted fins ahead and opens the fairy wings on the back: they snap open, beat once, and fold again while they let go of their dust.

## Opening
- First time, about 2 s: moths rise round the player and close over them in three shells that turn against each other. Inside, the daggers form. The shells burst, and wings of light twice as tall as the wielder open behind them. They beat once and come apart into dust and moths.
- Later, 0.4 s: the daggers come off the back and a few moths flutter up.
- Put away: both lie crossed on the lower back, without light.

## Worn while held
- On the blades: fine dust that falls from the crystal edge, along its curve. Light only in the crystal.
- On the person: small wings, folded, low between the shoulders; they breathe slowly and lift a little on the run. One moth sits near the hand.

## Block
The wings come round and hang closed in front of the player like those of a resting moth, with the eye spots toward the attacker. Their owner sees through them.
- Hit: the wings flare outward and dust is beaten out of them.
- Perfect block: the wings snap open and throw the light of the eyes at the attacker.
- Guard broken: the wings come apart into 22 moths that flee.

## The swarm (summon)
The enemy cannot move from the first stab to the last cut.

| Second | What happens |
|---|---|
| 0.00 to 0.25 | Both blades stab. The body flashes and all the dust on it lights up. |
| 0.24 to 0.52 | Three shells of moths close over the whole body, one after the other. Single moths keep coming in. Damage beats with them. |
| 0.25 to 0.9 | The player springs up and back off the enemy on open wings. |
| 0.84 to 1.05 | The Queen, a giant moth in deeper colours than the player's own wings, unfolds above and behind the enemy. |
| 1.05 to 1.3 | Quiet. She folds her wings round it. |
| 1.3 | The player lands out of the dive with a crossed cut, at the same moment as the server's blow. The shells burst, the Queen's wings fly open, and all the dust leaves the body. |
| to 2.0 | The Queen thins out upward; dust and a few moths sink down. |

Her size follows the height of the enemy. This blow always plays at normal speed, whatever the attack speed is, so that the dive and the server's blow stay together.

## Damage
About 550 in 5 seconds on one target at normal attack speed, measured on a practice dummy.

## Sounds
Light, quick anime swings with air in them; wings of cloth and leather, never bells. The swarm is one soft, dense flutter that grows, then a held breath, then one deep wing beat with a low burst. Role names begin with `mothqueen_`.

## References looked at
DoubleCats, butterfly attack after Elden Ring (wings that open at the start, moths carried on spiral ribbons, dust that hangs); Demon Slayer, Shinobu's Butterfly Dance (the body comes apart into moths that fill the picture); Wispy and coffee, Butterfly Slash (a dark band under the bright crescent, small moths thrown off the cut); Talefry, Moti and Kalz (rhythm of dagger combos).

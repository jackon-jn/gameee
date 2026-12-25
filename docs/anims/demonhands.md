# Demon Hands (R6, gauntlets, medium, two, tier 10)

Two claw gauntlets of crimson hide and obsidian. Whoever wears them has a demon at their back, and all that is ever seen of it are its two arms: as big as the wielder, torn off into tongues of flame at the elbow, with fingers that really open and close. They copy every punch a moment later and much larger.

**One idea:** you punch, the demon punches.

**Before a public release:** the gauntlets follow a picture that belongs to Riot Games (Vi skin art, League of Legends). The user allowed copies for now (`docs/CREDITS.md`).

## Silhouette
A blunt fist with a row of knuckle spikes, overlapping plates, and horns swept back along the forearm. Behind the wielder: two open claws left and right of the shoulders, like a pair of wings made of hands.

## Colours
| Use | Colour |
|---|---|
| Hide of the demon | crimson `(176, 18, 46)`, dark in the creases |
| Plates, horns, claws | blue-black obsidian `(20, 18, 31)` with a cold blue edge |
| The one light | the ember slit eye on the back of each hand `(255, 122, 46)`; rune rings on the knuckles in light crimson |
| Pressure of a blow | crimson to coral, a thin pale front edge only |

## Fighter
A brawler. Low guard, weight behind every blow, hips first. The feet go with the punches.

## The combo
Whole-body clips, seconds at attack speed 1. Rhythm: quick, quick, slow, quick, heavy, summon.

| Click | Move | Source | What is new |
|---|---|---|---|
| 1 | `DemonHands1`: left jab | Quaternius UAL1 `Punch_Jab` | straight, left |
| 2 | `DemonHands2`: right cross | Quaternius UAL1 `Punch_Cross` | straight, right, the hips turn over |
| 3 | `DemonHands3`: low hook on a long step | Quaternius UAL2 `Melee_Hook`, `Melee_Hook_Rec` | flat, travels |
| 4 | `DemonHands4`: uppercut out of a dip | Kimodo, own prompt | rises |
| 5 | `DemonHands5`: leap, both fists into the ground | Mesh2Motion `two-handed-overhead-slam`, with a hop | leaves the ground, comes down |
| 6 | `DemonHands6`: the hundred fists | five quick punches from Quaternius UAL1 and Kimodo, then UAL2 `OverhandThrow` with a slowed wind-up | barrage, then one haymaker |

## Effects of a blow
| Beat | Time | Shape |
|---|---|---|
| Wind-up | with the body | the demon arm of that side draws back and closes its fingers |
| Blow | 0.1 s after the wielder's own fist | the arm shoots over the shoulder and past the enemy's near side; a few short dark streaks of torn air stay along its path for 0.1 s |
| Hit | 0.25 s | three claw marks across the blow, obsidian splinters fly on; the star is kept for the heaviest blows |
| Leftover | 0.6 s | the arm opens its hand and swims back; splinters fall |

Blow 3 sweeps past the enemy and swings home round the outside, never across the player's back. Blow 4 comes up out of the ground beside the enemy. Blow 5 brings both fists down left and right of the enemy, wider than the player's back, so they show from behind: cracks and three obsidian teeth fan out from each fist, the star stands at the enemy.

## Opening
- First time, about 1.5 s: two claws break out of the ground left and right of the player, dig their fingers in and pull themselves up. They rise behind the back, reach over the shoulders and close round the player's fists. When they open again, the gauntlets are on. The player throws the arms wide, the demon hands do the same.
- Later, 0.4 s: the arms unfold from behind the back.
- Put away: the gauntlets lie flat side by side on the back; the demon arms are gone.

## Worn while held
- The two demon arms, slightly see-through, breathe behind the shoulders; the fingers move one after another. On the run they stream back.
- On the gauntlets: embers from the elbow end, the eye.

## Block
The demon hands come round and stand crossed in front of the player like a gate; the player crosses the forearms behind them.
- Hit: the hands are pushed back a little, splinters fly off the plates.
- Perfect block: both palms snap open and throw torn air at the attacker.
- Guard broken: the hands are thrown aside, fingers wide.

## Summon: a hundred fists (blow 6)
| Second | What happens |
|---|---|
| 0.0 | the wielder drops into the stance; under the target the ground cracks |
| 0.25 | a demon hand breaks out of the ground and closes its fingers round the target: this is what holds it |
| 0.45 to 1.05 | the wielder's fists blur; behind, a wide wall of demon fists appears, eight to ten at once at different depths, and all of them strike the same body; stars only where they land |
| 1.3 | everything stops for a breath, then one last fist, three times as big, rises out of a cracked hole behind the target, turns over towards the player and falls on it; obsidian splinters rain |
| to 2.0 | cracks cool down, the arms float back |

## Damage
See `powers` and `moves` in `src/shared/WeaponPacks/DemonHands/init.luau`.

## Sounds
Anime style, every one public on Roblox; roles and ids in `docs/CREDITS.md` and `Voice.luau`. Swing: deep air. Heavy blows: air, then a second deep layer. The demon growls under blows 3 and 5 and roars at the last fist.

## First person
The cuffs run out in torn tongues of stone (`Tail`), because the arm inside is not drawn there. The demon arms hover at both edges of the view and strike from there.

## References (looked at, never committed)
Stored in the vault: `fists/rotakanji`, `fists/fadewhizz-haymaker` (the user's pick), `fists/axel-serious-punch`. On YouTube: "[YBA] New Visual Effect for Stand Barrages!" by EtherealNinja, "Barrage VFX" by velcrawl.

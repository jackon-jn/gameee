# Constellation

A spear that draws on the night sky. Every blow leaves a star hanging in the air, and a band of light links it to the star before. After six blows the figure is complete: the stars fly together into Taurus, a bull made of night, and it charges through the enemy.

**Before a public release:** the crescent spearhead with a star in its opening follows Riot's splash picture of Nidalee. It has to be replaced or changed enough to be ours.

Motion: `src/shared/WeaponPacks/Constellation/{Motion,Clips,Turns}.luau`, from `art/constellation/clips.json`. Numbers: `src/shared/WeaponPacks/Constellation/init.luau`. Look and sound: `src/client/WeaponPacks/Constellation/`. Model: `art/constellation/`.

## Shape and colours
- A long leaf-shaped point that grows out of two bull horns. The horns bend forward round an opening, and a small star core sits in it. The head of the spear and the head of the bull are the same picture.
- The shaft is dark indigo with inlaid stars and links, held by bronze bands. The foot is a short bronze spike.
- Three colours: night indigo, star gold (a warm white), and a little cyan. The metal is dark bronze. Only the star core gives light.

## Fighter
Medium weight. Side-on, low and wide, with the point always toward the enemy. Stabs that shoot out and come back, one wide sweep to break the rhythm, and a leap at the end.

## The combo
| Click | Move | Source clip | Star |
|---|---|---|---|
| 1 | short stab from the hip | Mesh2Motion Spear_Thrust | chest height |
| 2 | low lunge | Mesh2Motion Staff_Combo, first part | low, to the left |
| 3 | wide sweep with the horns | Mesh2Motion Staff_Combo, second part | far right, a curved link |
| 4 | overhand stab, the spear stays in the hand | Mesh2Motion Spear_Throw | high |
| 5 | the spear whirls, then the longest lunge | Mesh2Motion Staff_Spin, then Spear_Thrust | behind the enemy |
| 6 | leap, and the spear is driven into the ground | Mesh2Motion Attack_Jump | the last star, and the summon |

These are the first choice. The table is corrected when the motion is measured.

## The star and the link
- A stab is one narrow streak along the shaft that runs out to a point. Where it ends a four-pointed star opens, large enough to be seen past the wielder, and settles to a small steady light.
- The link is a band of light, wide in the middle and pointed at both stars. It is drawn from the old star to the new one in 0.12 s.
- Stars follow the enemy they were left on. They wait for the end of the combo and go out softly if it is broken off.
- In first person the streak is a fifth as wide and the star opens smaller.

## The summon (sixth blow, after a full weapon)
| Second | What happens |
|---|---|
| 0.00 | the spear strikes the ground; the enemy is held where it stands; a piece of night sky spreads over the floor |
| 0.00 to 0.35 | the stars leave their places and fly behind the wielder, where the links draw the outline of a bull |
| 0.35 | the outline fills with night: head down, horns wide, twice as tall as the wielder |
| 0.35 to 1.25 | it gallops past the wielder and into the enemy, which stands inside its body |
| 1.25 | the blow: the horns are thrown up, one large star opens, the bull breaks into its stars |
| to 2.4 | the stars rise and go out one after another, the sky on the floor closes |

The server holds the enemies and deals the damage. Everything else is only seen.

## Draw and put away
- First time (1.5 s): stars light up in a line in front of the wielder, links join them, and the spear forms along the line from foot to point. The horns close round the core last, with one flash.
- Later (0.4 s): one link runs along the shaft.
- Put away: the core dims, and the spear goes to the back.
- On the back: the spear alone, without an aura.

## Worn while held
A narrow band of night with a few stars winds along the front of the shaft and follows it. Three small stars, linked, turn slowly round the left forearm.

## Block
The spear is held across the body, and a small constellation opens in front of it as a shield: seven stars with broad links and a thin film of night between them. A blocked hit lights the nearest star and the light runs along the links to the others. A perfect block makes all of them flash and throws the horns of the bull forward for an instant. A broken guard lets the links snap and the stars fall.

## Sound
Fast anime swings with a short airy tail, a soft deep pulse for each star, no bells. The bull is hooves, a heavy breath and one low blow with a clear crack on top.

## Rules it keeps
- No key of its own: left click attacks, right click blocks.
- No dark, grey or white screen. The weapon does not grow and does not glow as a whole.
- Not to be confused with DarkStar (violet black hole), Dawnbreaker (blue shards) or MothQueen (moth wings).

## Open
Nothing has been built or tested yet.

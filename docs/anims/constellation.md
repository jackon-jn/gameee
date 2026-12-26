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
| Click | Move | Source clip | Cut (s) | Hit (s) | Next blow (s) | Star |
|---|---|---|---|---|---|---|
| 1 | short stab from the hip | Kimodo, step and stab | 0.10-0.27 | 0.20 | 0.40 | tip of the near horn |
| 2 | low lunge | Kimodo, long lunge | 0.20-0.37 | 0.31 | 0.54 | brow |
| 3 | flat sweep from left to right | Kimodo, wide sweep | 0.12-0.33 | 0.26 | 0.52 | muzzle |
| 4 | overhand stab, the spear stays in the hand | Mesh2Motion Spear_Throw | 0.20-0.38 | 0.33 | 0.56 | other brow |
| 5 | the spear whirls once, then the longest lunge | Mesh2Motion Staff_Spin, then Kimodo lunge | 0.08-0.54 | 0.50 | 0.76 | tip of the far horn |
| 6 | the spear is swung up and driven into the ground | Mesh2Motion Attack_Jump | 0.48-0.64 | 0.61 | 1.10 | the summon |

The guard stance comes from Mesh2Motion Spear_Thrust, the block from a Kimodo clip. The exact pieces of every clip are in `art/constellation/clips.json`.

## The star and the link
- A stab is one narrow streak along the shaft that runs out to a point. Where it ends a four-pointed star opens, large enough to be seen past the wielder, and settles to a small steady light.
- The link is a band of light, wide in the middle and pointed at both stars. It is drawn from the old star to the new one in 0.12 s.
- The star does not stay in the wound. It glides to its place in the sign of the bull, five linked stars round the enemy that always face the viewer: horn, brow, muzzle, brow, horn.
- The sign follows the enemy. It goes out softly 1.5 s after the last blow. A blow into the air leaves its star too.
- In first person the streak is a fifth as wide, the star opens smaller, the sign is about half as large, and a stab draws no burst on the spear itself. The sign fades within 9 to 13 studs of the eye, so it never covers a running wielder.

## The summon (sixth blow, after a full weapon)
| Second | What happens |
|---|---|
| 0.00 | the spear strikes the ground; every enemy within 12 studs is dragged to the middle and held there (mini bosses, bosses and the big creatures of the world are too heavy for it and stay free); a piece of night sky spreads over the floor |
| 0.00 to 0.50 | the stars of the sign fly to the side of the enemy, and links draw a bull between them while its body fills with night |
| 0.55 to 1.25 | it gallops from the side into the enemy, which stands inside its body |
| 1.25 | the blow: the horns are thrown up, a flash opens, the bull breaks into its stars |
| to 2.5 | the stars rise and go out one after another, the sky on the floor closes |

It comes from the left of the wielder, or from the right when a wall stands there, so the wielder never hides it.

The server holds the enemies and deals the damage. Everything else is only seen.

## Draw and put away
- First time (1.5 s): stars light up in a line in front of the wielder, links join them, and the spear forms along the line from foot to point. The horns close round the core last, with one flash.
- Later (0.4 s): one link runs along the shaft.
- Put away: the core dims, and the spear goes to the back.
- On the back: the spear alone, without an aura.

## Worn while held
A narrow band of night with a few stars winds along the front of the shaft and follows it. Three small stars, linked, turn slowly round the left forearm.

## Block
The spear is held across the body, and the head of the star bull rises in front of it as a shield: a see-through 3D head with golden horns, a star on each horn tip, on the brow and on the muzzle, and links between them. A blocked hit lights a star and pushes the head back. A perfect block throws the head forward and opens a crown of rays. A broken guard lets the links snap and the stars fall. In first person the head is about half as large and stands in the middle, so the enemy stays visible through it.

## Sound
Fast anime swings with a short airy tail, a soft deep pulse for each star, no bells. The bull is hooves, a heavy breath and one low blow with a clear crack on top.

## Rules it keeps
- No key of its own: left click attacks, right click blocks.
- No dark, grey or white screen. The weapon does not grow and does not glow as a whole.
- Not to be confused with DarkStar (violet black hole), Dawnbreaker (blue shards) or MothQueen (moth wings).

## Open
Tested in a local test place with one player: the first draw by day, by night and in first person; the combo standing, running and with a dash, at attack speeds 0.5, 1 and 2.5; the summon on one dummy, three moving dummies, a dummy 3.2 times as large and a creature 22 studs tall; the block against the Sparring Bot (blocked hit, perfect block, broken guard) in both views; the Sparring Bot as wielder; the lowest graphics tier; ten rounds of drawing and putting away without leftovers.

Not tested: gamepad, phone, a second real player, the live place.

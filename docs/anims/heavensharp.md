# Heaven's Harp (R6, bow in the left hand, tier 10)

A bow strung like a harp. Every shot is one plucked note, and the shot itself is the string: its whole path hangs in the air as a standing wave, a chain of bellies that swing, thin to a thread and snap into dashes. Six blows play one phrase, and the last chord is a harp that grows round the target and a wall of sound that rolls through it.

**Before a public release:** the outline of the bow follows a bow icon of Genshin Impact (HoYoverse). The model, skin and pictures are our own work, but the design has to be changed. The bow motion was made with Kimodo.

## Silhouette
One long recurved bow, 6.2 studs tall, whose two limbs open into swept ivory wings with cyan glass along them. Five strings fan out between the limbs, so the side of the bow reads as a harp and not as a hunting bow. The one accent of light is the eye in the grip.

## Colours
| Use | Colour |
|---|---|
| Body, posts | ivory and pale rose |
| Sound | cyan 63, 224, 240 |
| Front edge of the sound | pale cyan 206, 250, 252 |
| Dark layer under every effect | deep teal 11, 90, 120 |

## Fighter
Side-on archer who dances: quick shot, low lunge, spin, backflip, leap, then one still, wide draw. The bow arm carries the bow, the right hand wears a small plectrum. The bow turns round its own long axis with the body, so that the camera behind the player sees its side and not its edge.

## The combo
| Click | Move | Source | Released at | Next blow from |
|---|---|---|---|---|
| 1 | quick side-on shot | Kimodo `bow11_00` | 0.28 s | 0.46 s |
| 2 | low lunge shot | Mesh2Motion `sword-dash-rm` | 0.30 s | 0.52 s |
| 3 | spin into two shots | Mesh2Motion `sword-regular-c`, Kimodo `bow23_08` | 0.48 and 0.68 s | 0.78 s |
| 4 | backflip shot | Mesh2Motion `backflip` | 0.50 s | 0.84 s |
| 5 | crouch, leap, shot from above | Kimodo `bow37_03` | 0.78 s | 1.08 s |
| 6 | bow raised, wide draw: The Last Chord | Kimodo `bow37_07` | 1.22 s | 1.80 s |

Idle: Mesh2Motion `one-hand-weapon-idle`. Block: Mesh2Motion `weapon-block`. Mesh2Motion clips are CC0.

## Effects of a blow
| Beat | Time | What is seen |
|---|---|---|
| Announce | draw | light swells run along the limbs, all five strings run to the plucking hand |
| Flash | release | dashes fly ahead, the strings of the bow swing |
| Main | flight | a two-pronged fork of light flies, the standing wave hangs behind it |
| Hit | contact | the body trembles between light and dark, loose arcs open behind it as if the note went through |
| Break | 0.5 s | bellies thin to a thread and snap into dashes |

Every blow has its own string: its own plane, number of bellies, width and arch, so a low broad note and a quick high one differ at a glance. Blow 5 is the lowest note: three strings together, and the ground cracks in a line from the player to the target. There is no closed ring anywhere; where sound spreads it does so in loose arcs.

## Opening
| Time | First draw |
|---|---|
| 0.1 s | bare strings of light stand up in front of the player |
| 0.34 s | first pluck: grip and eye fly in |
| 0.66 s | second pluck: the wings fly in |
| 0.84 s | the glass closes over them |
| 1.1 to 1.9 s | downward stroke: the bow is whole and one chord runs through it, string after string swinging out from tip to tip and snapping back |

Later draws take 0.36 s: the bow is torn from the back with one stroke. Put away in 0.62 s. On the back the bow is quiet, with thin strings and no aura.

## While it is held
Light swells travel along the limbs, small motes leave the strings, before the heavy shots strings swing out from tip to tip, and the floor answers each release.

In first person the arms are hidden, so the bow is held before the camera: aside at rest, ahead in a shot, turned another way for each blow.

## Block: Muted Strings
A curtain of strings hangs before the player. Through the own eyes it is a lyre: seven strings between two ivory bars.
- **Hit:** the curtain bends inward and shivers, a ring runs out of the place that was struck.
- **Perfect:** the chord answers: three great strings leap at the attacker.
- **Broken:** the strings snap.

## The Last Chord (every sixth charged hit)
| Time after the shot lands | What happens |
|---|---|
| 0 | eight strings shoot out of the floor round the target and lean outward under a hoop of ivory and rose, like the frame of a harp; it is held still |
| 0.40, 0.65, 0.90 s | three notes: strings swing and a ripple runs over the floor |
| 0.95 s | the strings tremble; the wall of sound rises ahead of the player |
| 1.35 s | the curved wall breaks over the target; all strings burst outward and tear, crater and cracks |
| to 2.1 s | the wall runs on, sinks and breaks into dashes |

Radius 12 studs for the hold. The drawing grows with the size of the target.

## Damage
Passives: Sympathetic String (ringing, 0.25 over 3 s), Crescendo (5 % more with every hit in a row), Overtone (25 % splash).

## Sounds
Deep plucked strings in one open scale (D, A, D, E, A, D), each with air behind it. The full list with ids and loudness is in the pull request.

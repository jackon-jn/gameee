# Walk + sprint (R6)

Move 1 of the R6 movement set. Reference for the feel only: the xtradevelop "Roblox R6 Movement System Showcase" video (sprint, directional tilt, strafing, head rotation). Every pose is our own code, no copied animations or assets.

Model: R6 `StarterCharacter` (blocky, six parts). Joints: RootJoint, Neck, Left/Right Shoulder, Left/Right Hip (Motor6D). R6 has no elbows or knees, so arms and legs swing as straight blocks; the look comes from swing size, lean and timing.

Start: from idle. Pressing W walks. Holding W (or the stick forward) for 1 s blends into a sprint over about 0.3 s.
Ends: letting go of W, stopping, walking backwards or running out of stamina goes back to a walk (or idle).
Speeds: walk 16 studs/s; sprint is `MovementConfig.SPRINT_MULT` (1.45 today) times the server's `BaseSpeed` (inside the hub the base is 24, so the sprint is 34.8). The sprint pose reads that multiplier, so the real sprint always gets the full sprint pose. Shift stays dash only.

Idle: standing still, slow breathing (one breath about every 3.4 s): the body rises a little, the arms rest about 4 degrees out and drift out and forward a few degrees on the in-breath, the feet stand a little apart and the body rocks about 1 degree side to side. Each player breathes out of step with the others. The idle fades out as the stride fades in.
Walk: upright body, small forward lean (about 3 degrees). Legs swing about 32 degrees forward and 40 back (the back foot kicks up, seen from behind). Arms hang close to the body (about 3 degrees out, flaring to about 5 at both ends of the swing) and swing about 26 degrees, opposite arm with leg. The torso turns about 6 degrees with the stride and rolls about 5 degrees toward the standing leg. Head level.
Sprint: the body drives low, leaning about 24 degrees and rocking from 20 (legs passing) to 28 (legs apart) with each step (user, 2026-12-21: more horizontal than the first 8 to 12). The limbs also move apart from their joints so the swings look bigger than R6 joints allow: each arm slides about 0.6 studs in front of the body, then behind it, and stays against the side of the torso; each leg slides about 0.3 studs with its swing, the forward leg lifts about 0.3 and the back leg stretches about 0.3 down, so it reads as pushing off the ground. A walk uses a small part of this (arms 0.1, legs 0.05). Legs swing about 48 degrees forward and kick about 84 back (the back leg comes up near flat and shows the sole of the foot from behind). Arms stay close to the body (about 2 degrees out) and pump about 65 forward and 75 back, so the back arm rises near shoulder height. Small torso twist (about 8 degrees, legs turn back) and a clear side-to-side rock of about 11 degrees toward the standing leg. Bounce of the torso, two per cycle. Tuned frame by frame against the reference, which is filmed from behind the character, from the same behind camera (2026-12-21; second pass the same day: arms tight to the body, higher back arm and back kick, more roll).

Tilt: the body leans toward where it is moving. Turning while running rolls the torso into the turn (up to about 12 degrees at a sprint, less at a walk). Starting to move tips it forward a little; stopping tips it back a little, then it settles. Smooth springs, no snaps.
Strafing (shift lock or first person): the body keeps facing the camera; the legs swing along the real move direction (sideways for A/D, diagonal for W+A, backwards stride for S), and the torso rolls a little toward the side it moves to.
Head: turns toward where the camera looks, up to about 70 degrees left/right and 40 up/down, beyond that the head stops at the limit. It eases there, it does not snap.
Other players: everyone sees each other's walk, sprint, tilt, strafe legs and head turn. Each client poses every character from that character's own movement; only the head look direction is sent (a few times a second, smoothed on arrival).

Chain: idle into walk into sprint and back, no pops. Jumping keeps the last leg swing and blends into the air pose (move 2 rebuilds the jump on R6).
Reacts to: the character's real velocity and the camera. No IK in this move (leg IK on stairs and slopes is its own move).
Feel: no hitstop, no shake. No sound or VFX in this move (footstep sounds and dust come after all animations, per the user's scope).

## Quality bar (from the approved R15 run)
- One smooth phase per cycle, driven by distance travelled; no flat spots, no pauses at the swing ends.
- Left and right the same, half a cycle apart; check side views both ways, front and back.
- No joint jumps more than 3 degrees in one frame at 60 fps during steady walk or sprint; blends and tilts stay under about 8.
- Feet do not slide: stride length matches speed at both walk and sprint.

## Changes outside our own files
- Sprint start (hold W 1 s instead of hold Shift) and any change to the sprint multiplier live in Jackson's `Movement` system and `MovementConfig`: a separate small PR for him to review.
- `StarterCharacter` goes from R15 to R6 in the live place (backup of the R15 one kept in `ServerStorage`).
- The head look direction needs one new remote (`CharacterAnims.Look`, checked and rate-limited, listed in the contract).

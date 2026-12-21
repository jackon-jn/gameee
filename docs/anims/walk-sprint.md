# Walk + sprint (R6)

Move 1 of the R6 movement set. Reference for the feel only: the xtradevelop "Roblox R6 Movement System Showcase" video (sprint, directional tilt, strafing, head rotation). Every pose is our own code, no copied animations or assets.

Model: R6 `StarterCharacter` (blocky, six parts). Joints: RootJoint, Neck, Left/Right Shoulder, Left/Right Hip (Motor6D). R6 has no elbows or knees, so arms and legs swing as straight blocks; the look comes from swing size, lean and timing.

Start: from idle. Pressing W walks. Holding W (or the stick forward) for 1 s blends into a sprint over about 0.3 s.
Ends: letting go of W, stopping, walking backwards or running out of stamina goes back to a walk (or idle).
Speeds: walk 16 studs/s, sprint 26 (sprint multiplier 1.625 on the server's `BaseSpeed`; inside the hub, where the base is 24, the sprint is 39). Shift stays dash only.

Walk: upright body, small forward lean (about 3 degrees). Legs swing about 36 degrees each way. Arms close to the body (about 5 degrees out) and swing about 22 degrees, opposite arm with leg. The torso turns about 4 degrees with the stride and rolls about 2 degrees toward the standing leg. Head level.
Sprint: strong forward lean (about 14 degrees). Knees drive high: the thigh comes up about 85 degrees (near level) and kicks about 51 back. Arms pump hard: the forward hand comes up past shoulder height (about 105 degrees) and the back arm goes about 55 behind, held about 10 degrees out from the body with a little extra flare at the ends. The torso twists about 24 degrees with the stride (the shoulder of the forward arm leads) while the legs turn back so the feet keep pointing ahead, and it rolls about 3 degrees toward the standing leg. Bounce of the torso, two per cycle (one per step). Tuned frame by frame against the reference from the same front three-quarter camera (2026-12-21).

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
- Sprint start (hold W 1 s instead of hold Shift) and the 1.625 multiplier live in Jackson's `Movement` system and `MovementConfig`: a separate small PR for him to review.
- `StarterCharacter` goes from R15 to R6 in the live place (backup of the R15 one kept in `ServerStorage`).
- The head look direction needs one new remote (`CharacterAnims.Look`, checked and rate-limited, listed in the contract).

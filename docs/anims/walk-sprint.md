# Walk + sprint (R6)

Move 1 of the R6 movement set. Reference for the feel only: the xtradevelop "Roblox R6 Movement System Showcase" video (sprint, directional tilt, strafing, head rotation). Since 2026-12-22 idle, walk and sprint play the keyframes of the "Ultimate R6 Movement System" pack (credit in `docs/CREDITS.md`), generated into `src/shared/MoveClips.luau` by `scripts/move_clips.luau` and played by `src/shared/MoveAnims.luau`. Tilt, strafing, head turn and speeds are our own code.

Model: R6 `StarterCharacter` (blocky, six parts). Joints: RootJoint, Neck, Left/Right Shoulder, Left/Right Hip (Motor6D). R6 has no elbows or knees, so arms and legs swing as straight blocks; the look comes from swing size, lean and timing.

Start: from idle. Pressing W walks. Holding W (or the stick forward) for 1 s blends into a sprint over about 0.3 s.
Ends: letting go of W, stopping, walking backwards or running out of stamina goes back to a walk (or idle).
Speeds: walk 16 studs/s; sprint is `MovementConfig.SPRINT_MULT` (1.45 today) times the server's `BaseSpeed` (inside the hub the base is 24, so the sprint is 34.8). The sprint pose reads that multiplier, so the real sprint always gets the full sprint pose. Shift stays dash only.
Ramp (2026-12-25): the speed climbs from walk to sprint in 0.65 s, most of it early, and falls back in 1 s (`SPRINT_UP`, `SPRINT_DOWN` and `sprintMult` in `MovementConfig`).
Sprint start and stop (2026-12-25): a push-off when the sprint begins and a skid when a sprint ends in standing still, `sprintStart` and `sprintStop` in `src/shared/FlowClips.luau`, made with Kimodo.

Idle: the pack's idle clip. It fades out as the stride fades in.
Walk and sprint: the pack's walk and run clips, played by distance travelled so the feet match the speed, and blended into each other by the sprint amount. The arms swing through more than 100 degrees at a sprint, close to the body.
Our changes to the clips (user, 2026-12-22: legs slightly ahead of the torso, limbs not off the body), all constants in `MoveAnims`:
- `FORWARD.legs`: both legs swing 0.25 rad further forward while moving forward. At a sprint the front leg reaches about 50 degrees ahead of straight down, before about 29.
- `FORWARD.lean`: only 40% of the added forward lean is used, so the body stays more upright.
- `HIP_SLIDE`: the legs keep 60% of the clip's slide off the hip. The biggest gap falls from about 1.4 studs to 0.83.
A run that starts tips the body forward for a moment (`PUNCH` in `CharacterAnims`).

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

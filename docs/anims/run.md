# Run (default class)

Base locomotion loop, played by the default R15 `Animate` script's `run` slot at walking speed (16 studs/s) and up.
Part of the default animation set; each class can override it later (`src/shared/AnimSets.luau`).

Feel: light, normal human. No anime lean, no heavy warrior stomp.

Start: from idle or walk; the Animate script blends walk into run by speed.
Hands: loose fists, arms bent about 90 degrees, swing forward and back opposite to the legs, hands pass the hips, do not cross the chest.
Hips/chest: slight forward lean (about 10 degrees), small natural hip turn with each step, chest steady, head level and looking ahead.
Feet/end: heel-to-midfoot landing under the hips, knees lift moderately, light bounce; seamless loop (last pose = first pose).
Reacts to: ground only. IK on: head looks toward the camera direction (shared head-look, built with idle). Foot IK on slopes is for standing/landing, not the run loop.
Chain: from walk / into sprint, jump, dash; momentum kept by the Humanoid, the clip stays in place.
Feel extras: none (no hitstop, no shake, no sound, no VFX).
Model: default R15 StarterCharacter.
Timing: about 0.7 s per stride cycle (two steps), in place (no root travel), looped.

## How it is built (2026-12-21)
The clip (`SETS.Default.run`) only tells the client that the character is running and sets the blend weight. Every
joint is posed in code from one smooth cycle, `AnimSets.runPose(phase)`, written in `RunService.PreSimulation` by
`Client.Systems.CharacterAnims`:
- The phase moves with distance run (`RUN.cycleLength` = 18 studs per two steps), so the cadence follows the real speed.
- Every joint is a sine wave of that phase, so nothing stops mid-swing; each joint turns around only at the ends of
  its swing (spec checks this). Right side = left side half a cycle later, so both sides look the same.
- Left arm swings with the right leg. Arm about 22 forward and 64 back (hand ends behind the body), elbow 77 to 94.
- Thigh 37 back to 47 forward, knee folds to 105 just after the thigh passes under the body (rear heel kicks up).
- Wrists straight (hands stay in line with the forearms). Head held level, facing ahead.
- Small hip/chest counter-twist and a 0.06-stud bob, lowest when the legs pass each other.

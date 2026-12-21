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

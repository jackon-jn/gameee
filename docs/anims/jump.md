# Jump (default class)

The whole jump: take-off and rise, top, fall, and landing. Played whenever the Humanoid is in the Jumping or Freefall
state, so it also covers walking off a ledge. Part of the default animation set; each class can override it later
(`src/shared/AnimSets.luau`). Double jump is not part of this move.

Feel: light, normal human.

Start: from idle or the run. From a run the legs blend from the stride into the jump over 0.15 s (no snap).
Hands: on take-off both arms swing up and forward, elbows bent; at the top they drift out a little; while falling they
lower and open out for balance.
Hips/chest: chest upright, small forward lean on the way up; head up and level, facing ahead.
Feet/end: rising, the knees tuck and the toes point down; the top is calm, with no stop; falling, the legs open and reach
down for the ground. On landing the knees bend to take the hit (deeper and slower after a long fall), with feet flat,
then the body blends back into idle or the run.
Reacts to: ground only. IK on: none yet (foot IK on slopes comes with idle).
Chain: from idle or run, into idle or run; the Humanoid keeps the momentum.
Feel extras: none (no hitstop, no shake, no sound, no VFX).
Model: default R15 StarterCharacter.
Timing: take-off blend 0.15 s; back to the ground pose 0.25 s; the landing bend settles in about 0.3 s after a normal
jump and about 0.45 s after a 40-stud fall.

## How it is built (2026-12-21)
No new clip. The `jump` and `fall` slots play Roblox's idle clip (`AnimSets.ROBLOX_IDLE`), so the default fall clip
(arms up) never shows through. `Client.Systems.CharacterAnims` poses every joint in code in `RunService.PreSimulation`:
- **Air pose** `AnimSets.airPose(vy)`: one smooth curve through three keys, rise, apex and fall (`JUMP.rise/apex/fall`),
  chosen by `s = tanh(vy / JUMP.speed)`. The pose follows the real vertical speed, so the top is a smooth turn, never a
  stop, and every joint moves at most about 10 degrees a frame. Left and right are mirrored.
- **Blend**: the air pose fades in over `JUMP.blend` (0.15 s) and out over `JUMP.blendOut` (0.25 s), eased. The run pose
  keeps its last ground weight in the air, so it does not fade out with the run clip faster than the air pose fades in.
  After touch-down the fading air pose keeps the last air speed (the ground speed, 0, would be the tucked top pose).
- **Landing bend**: a critically damped spring (`AnimSets.landStep`, exact solution, the same at any frame rate) starts
  from zero speed on touch-down, so the knees bend smoothly. `AnimSets.landing(downSpeed)` turns the fall speed into
  depth and rate: a normal jump gives a small bend, a 40-stud fall a deep, slower one. `AnimSets.landPose(bend)` bends
  hip, knee and ankle so the foot stays flat, drops the body by the leg geometry, leans the chest a little and lifts the
  arms a little.
- Head held level, facing ahead.

Measured in play (60 fps, largest joint turn per frame): standing jump 9.6 degrees; running jump 18 (shoulder at take-off,
arms swinging up); 40-stud fall landing 17 (knee). The run alone is 6. Clip: `images/base-anims/jump-v1.mp4` (outer
repo, not committed).

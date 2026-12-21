# Climb + swim (R6)

Move 3 of the R6 movement set. Reference for the feel only: the xtradevelop "Roblox R6 Movement System Showcase" video (truss climb about 196-204 s, swimming about 226-238 s). Every pose is our own code (`AnimSets.climb`, `AnimSets.swim`, driven by `Client.Systems.CharacterAnims`).

## Climb
Start: walking into a ladder or truss (Humanoid state Climbing). The pose fades in over 0.15 s and out over 0.2 s.
Hands: both arms high and out from the body (about 35 degrees out). They take turns: one near straight up (about 170 degrees), the other down to shoulder height (about 110). Two hand moves per 4 studs climbed, so the hands stop when the climb stops.
Hips/chest: body upright, tipped about 4 degrees toward the ladder, rocks about 4 degrees toward the high hand, small bounce on each reach.
Feet: the leg under the low hand steps up (about 18 degrees mean, 28 each way).
Head: looks up about 15 degrees.
Reacts to: the climb speed (vertical velocity). No IK on the rungs yet.

## Swim
Treading (still or slow, under 10 studs/s): body near upright (about 8 degrees forward), arms out to the sides (about 62 degrees) sculling front and back in turn, legs kicking in turn. 1.4 s per cycle.
Swimming: the Humanoid's Swimming state itself turns the HumanoidRootPart so the body points along the swim (level, head down for a dive, head up when rising), so the pose does not tip the body. The arms do a wide stroke: reach together past the head, sweep out to the sides into a T, come back. The legs flutter twice per stroke. 1.1 s per stroke.
The blend between treading and swimming follows the swim speed on a spring, so starting and stopping never snap.
Head: kept level with the body.

Chain: walk into climb, climb off the top into walk; walk or fall into the water into tread, tread into swim and back.
Feel: no hitstop, no shake, no sound or VFX in this move.
Hands off: dead or seated shows the default Animate. A held Tool keeps its right arm.

Tuned 2026-12-21 against the reference from behind and the side. A first pass tipped the body for the swim in code, which doubled the tip the engine already does; removed. Climb arms were moved further out and the low hand down to shoulder height to match the reference.

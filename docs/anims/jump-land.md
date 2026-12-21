# Jump, fall + land (R6)

Move 2 of the R6 movement set. Reference for the feel only: the xtradevelop "Roblox R6 Movement System Showcase" video (standing jump seen from the front about 52 s, running jump from the side about 50 s, landings 44-50 s). Every pose is our own code (`AnimSets.air`, `AnimSets.land`, driven by `Client.Systems.CharacterAnims`).

Start: Space from idle, walk or sprint, or walking off a ledge. The legs blend from the last stride into the air pose over about 0.15 s, so they never snap.
Air, standing jump: the leg that was forward at take-off lifts high (about 45 degrees at the top), the other stays near straight. Both arms spread out near level (about 70 degrees out rising, 78 falling) for balance. Body upright.
Air, running jump: the legs pull in under the body (lead about 22-28 degrees forward, the other about 10-14 back), arms stay front and back (one 50 forward, one 35 back), body near upright with a small forward tip as it falls (up to about 10 degrees).
Rising turns into falling smoothly over 40 studs/s of vertical speed around the top of the jump.
Land: a spring dip sized by the fastest fall since leaving the ground. No dip for a step down (under 12 studs/s); full dip at 50 studs/s. Running landings tip the body forward up to about 38 degrees with a wide leg split (about 30 degrees each way); standing landings dip about 12 degrees with a small split. Arms drop and swing forward. The dip peaks about 0.14 s after touchdown and is gone after about 0.6 s; the stride keeps going under it, so a running landing runs straight on.
Hands off: dead, seated, swimming and climbing are not posed by this code.

Chain: walk or sprint into jump into land into walk or sprint, at the same speed.
Reacts to: the character's real vertical speed and floor state. No IK.
Feel: no hitstop, no shake, no sound or VFX in this move.

Tuned 2026-12-21 against the reference from the side and the front: a first pass split the running air legs too wide and dipped too little on landing; fixed by pulling the legs in and moving the big lean into the landing.

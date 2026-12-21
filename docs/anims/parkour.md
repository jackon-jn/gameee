# Parkour: vault, ledge climb, wall run + wall jump, hard-landing roll (R6)

Move set 5 of the R6 movement set, first pass (2026-12-21). The feel follows the reference video only; every pose is our own code. The rules live in `src/shared/Parkour.luau` (checked by its spec). `Client.Systems.Parkour` does the raycasts and moves the local character by setting the root's velocity each Heartbeat, as Movement does for dash and glide. The poses are `AnimSets.vault`, `ledge`, `wallRun` and `roll`, played by `Client.Systems.CharacterAnims`. The client sends `CharacterAnims.Parkour` (a kind or "", at most 10 a second) and the server sets the character attribute `Parkour`, so other players see the pose.

## Vault (low wall)
Reacts to: a wall in the direction the player pushes whose flat top is 1 to 3.5 studs above the feet, with room above it, while running on the ground at 10 studs/s or more.
Motion: the body rises to clear the top by 0.6 studs and keeps at least 20 studs/s forward. After 0.5 s (or on landing) normal control returns.
Pose: a speed vault over the left hand. The left arm reaches forward and down to the top, the right arm goes out to the side, both legs swing forward 75 degrees and out to the right, and the body tips 25 degrees left over the planted hand.

## Ledge climb (head-high wall)
Reacts to: the same wall check in the air (after a jump at the wall), top 3.5 to 8 studs above the feet.
Motion: the hands hold the edge for 0.15 s, then the body pulls up in 0.42 s. It rises first and moves in only once the hips are near the edge, so the torso never hits the corner. It ends standing 1.4 studs past the edge.
Pose: arms straight up (172 degrees) while hanging, pushing down past the hips at the top; the right knee comes up onto the top mid-pull; the chest leans 28 degrees over the edge.

## Wall run (only from a jump)
Reacts to: a wall on the left or right side within 2.4 studs, at least 0.1 s after leaving the ground, at 14 studs/s or more, moving along the wall (the move direction is at least 60 degrees from the wall's normal). Running into a wall never starts one, and walking along a wall never starts one.
Motion: speed along the wall is at least 22 studs/s, the body holds 1.8 studs from the wall, and 70% of gravity is cancelled, so the run sinks slowly (never faster than 6 studs/s). The jump's rise is cut to 12 studs/s at the start, so the run follows the wall instead of climbing it (about 1.2 studs up, then down). It ends after 1.2 s, on the ground, when the wall ends or when the player stops pushing. After a run that ends without a jump, none starts again until the ground.
Pose: angled, not on the wall: the body tilts 30 degrees with the feet toward the wall and leans 12 degrees forward, legs and arms in a sprint cycle.

## Wall jump (Space during a wall run)
Motion: a push of 30 studs/s away from the wall plus 80% of the run speed along it and 45 studs/s up. The push is held for 0.25 s so the Humanoid's air control does not cancel it at once. A jump to a second wall may start a new run there.

## Hard-landing roll
Reacts to: landing at a fall speed of 72 studs/s or more (about a 13-stud drop) while moving at 6 studs/s or more. A straight drop lands normally with the knee spring.
Pose: one forward roll in 0.55 s. Legs tuck 100 degrees, arms 80, and the body's middle sinks 1.6 studs at mid-roll.

## Measured in play (2026-12-21, place v603)
- Vault, 2.5-stud wall at walk speed 24: attribute `vault` for about 0.25 s, the body peaks 5.9 studs above the floor, and the run goes on.
- Ledge, 6-stud block: grabbed 0.5 s into the jump, standing on the top (root 9.0 above the floor) after 0.56 s.
- Wall run, real Space: starts 0.2 s after the jump, peaks 5.2 studs above the floor, then sinks and lands after about 1 s. Before the rise cap it climbed 12 studs and flew over a 14-stud wall.
- Wall jump: up to 5 studs above the run, 10 studs out from the wall (before the held push: 3 studs).
- Roll: a 40-stud drop (124 studs/s) turns the torso a full roll (173 degrees measured); a 12-stud drop (69 studs/s) only bends the knees (39 degrees).

Known limits: the wall jump's Space may also count as Movement's air double jump; a wall run ending in mid-air with no ground near drops into the normal fall.

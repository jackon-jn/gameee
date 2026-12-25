# Parkour: ledge climb, wall run + wall jump, slide + slide jump (R6)

Move set 5 of the R6 movement set, first pass (2026-12-21). The vault and the hard-landing roll were removed on 2026-12-21 at the user's request: a low wall is jumped over by hand, and every landing uses the normal landing dip. The feel follows the reference video only; every pose is our own code. The rules live in `src/shared/Parkour.luau` (checked by its spec). `Client.Systems.Parkour` does the raycasts and moves the local character by setting the root's velocity each Heartbeat, as Movement does for the dash. The poses are `AnimSets.ledge` and `wallRun`, played by `Client.Systems.CharacterAnims`. The client sends `CharacterAnims.Parkour` (a kind or "", at most 10 a second) and the server sets the character attribute `Parkour`, so other players see the pose.

## Ledge climb (head-high wall)
Reacts to: the same wall check in the air (after a jump at the wall), top 3.5 to 8 studs above the feet.
Motion: the hands hold the edge for 0.15 s, then the body pulls up in 0.42 s. It rises first and moves in only once the hips are near the edge, so the torso never hits the corner. It ends standing 1.4 studs past the edge.
Pose: arms straight up (172 degrees) while hanging, pushing down past the hips at the top; the right knee comes up onto the top mid-pull; the chest leans 28 degrees over the edge.

## Wall run (only from a jump)
Reacts to: a wall on the left or right side within 2.4 studs, at least 0.1 s after leaving the ground, at 14 studs/s or more, moving along the wall (the move direction is at least 60 degrees from the wall's normal). Running into a wall never starts one, and walking along a wall never starts one.
Motion (changed 2026-12-25): speed along the wall is 22 to 32 studs/s, the body holds 1.8 studs from the wall and climbs 0.8 studs above its start, then keeps that height. Three rays on each side (ahead, middle, behind) find the wall, so a small gap does not end the run. It ends after 2.5 s, on the ground, when the wall ends or when the player stops pushing. With Space held at that moment the run ends in a wall jump. After a run that ends without a jump, none starts again until the ground.
Pose: angled, not on the wall: the body tilts 30 degrees with the feet toward the wall and leans 12 degrees forward, legs and arms in a sprint cycle.

## Wall jump (Space during a wall run)
Motion: a push of 30 studs/s away from the wall plus 80% of the run speed along it and 45 studs/s up. The push is held for 0.25 s so the Humanoid's air control does not cancel it at once. A jump to a second wall may start a new run there.

## Slide (C or ButtonR3 while sprinting)
Motion: starts at about 1.55 times the running speed and falls to 0.9 times in 1 s, then the sprint goes on. The move keys steer it. A way down makes it faster and up to about 3 times longer, a way up slows it. It ends in the air after 0.15 s, or when something blocks it.
Pose: `slideStart`, `slideLoop` and `slideExit` in `src/shared/FlowClips.luau` (Universal Animation Library 2). `MoveAnims.slide` lays the body along the slope, raised 0.35 studs so no limb goes under the floor. Dust comes from `MoveFx`.

## Slide jump (Space during a slide)
Motion: 1.7 times the running speed ahead, held for 0.3 s, and 56 studs/s up. Once every 1.5 s.

`FlowClips.luau` is generated: `scripts/retarget.py` with `scripts/flow_clips.json`.

## Measured in play (2026-12-25, local test place, not live)
- Slide on flat ground: 37 studs/s falling to about 21 in about 1 s, then 23 again. On a 20 degree way down: 43 at the start, 3.2 s long. Against a wall: it stops at the wall.
- Slide jump: 39 studs/s ahead, about 8 studs high, about 27 far. The run goes on at full speed after the landing.
- Wall run: height constant for 2.5 s at 23 studs/s, then the jump with Space held.
- Dash during a slide: the slide ends and the dash plays.

## Measured in play (2026-12-21, place v603)
- Ledge, 6-stud block: grabbed 0.5 s into the jump, standing on the top (root 9.0 above the floor) after 0.56 s.
- Wall run before the 2026-12-25 change, real Space: starts 0.2 s after the jump, peaks 5.2 studs above the floor, then sinks and lands after about 1 s. Before the rise cap it climbed 12 studs and flew over a 14-stud wall.
- Wall jump: up to 5 studs above the run, 10 studs out from the wall (before the held push: 3 studs).

Known limits: the wall jump's Space may also count as Movement's air double jump; a wall run ending in mid-air with no ground near drops into the normal fall. Leaving a wall onto ground more than 4 studs lower stops the feet for 0.5 s (`BodyConfig.SMALL_HOLD`, the same as any other drop). Touch has no crouch button, so phones cannot slide yet. Untested: gamepad and other players' view of the slide.

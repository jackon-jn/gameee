# Dash, double-jump flip, glide, crouch + feet on stairs (R6)

Move set 4 of the R6 movement set, first pass (2026-12-21). Reference for the feel only: the xtradevelop "Roblox R6 Movement System Showcase" video. Every pose is our own code (`AnimSets.dash`, `flip`, `glide`, `crouch`, `feetLift`), driven by `Client.Systems.CharacterAnims`. The gameplay (speeds, stamina, which press does what) belongs to `Movement`; these poses only read what the character is doing. Each move will be tuned again on its own later.

## Dash (Shift tap)
Start: the ground speed goes over the sprint speed by more than 8 studs/s (Movement's dash is 72 studs/s for 0.22 s).
Pose: body leans forward 34 degrees, both arms swing back (55 degrees, 22 out), the leading leg reaches 38 forward and the other 48 back.
Blend: in over 0.06 s, out over 0.2 s, so the walk or sprint picks up again without a snap.

## Double-jump flip (second Space in the air)
Start: in one frame the upward speed rises by more than 25 studs/s and ends upward by as much, after at least 0.1 s off the ground, and not while gliding. A hard landing (a big fall stopped in one frame) never counts.
Pose: one forward somersault in 0.5 s around the hips. Legs tuck up in front (95 degrees), arms reach forward around the knees (70, 18 out); the tuck fades in and out over the first and last 15% of the flip, and the body ends upright for the fall or landing pose.

## Glide (third Space in the air)
Start: in the air, the vertical speed holds steady (changes under 30 studs/s per second) for 0.2 s. Gravity never holds it, so only a glide (or a windstream) does.
Pose: body leans 62 degrees forward, arms spread out to the sides (82 out, 12 back) like wings, legs trail back 8 degrees; a slow 6-degree roll from side to side every 2.4 s.
Blend: in over 0.25 s, out over 0.2 s.

## Crouch (C key, R3 on a gamepad)
Input: InputAction "Crouch" in the `CharacterAnims` InputContext. The client sends `CharacterAnims.Crouch` (boolean, at most 4 a second); the server sets the character attribute `Crouching`, so every player sees it.
Still: body drops 0.8 studs and leans 18 forward, the legs split front and back 52 degrees from straight down so the feet still reach the floor, arms forward and ready (25, 12 out).
Moving: the legs swing 40 degrees about that split over a 6-stud cycle, arms swing 18.
Blend: in over 0.15 s, out over 0.2 s.
Limit today: Movement does not read `Crouching` yet, so a crouch walk still moves at walk speed and can sprint. Slowing it is a Movement change for its owner.

## Feet on stairs
Each frame a ray under each foot finds the floor. A foot over a higher step lifts up to 1.2 studs to stand on it; a foot over a lower step reaches down up to 0.5 studs. The lift follows with a spring (omega 18) so it never snaps. On flat ground nothing changes. A walking humanoid also counts as on the ground when it moves fast up or down a slope, so ramps never look like a fall or a glide.

## Measured in play (2026-12-21)
- Dash: torso tips about 34 degrees while the speed is 72, back upright within 0.3 s after.
- Flip: torso turns a full circle in about 0.4 s and comes back upright before the fall; no flip on a hard landing.
- Glide: torso settles at 62 degrees while falling at 7.4 studs/s.
- Crouch: torso drops 0.85 studs. The lowest corner of a tilted foot sinks about 0.5 studs into the floor (the middle of the foot about 0.15).
- Stairs: walking up, both feet sit on the step tops. Standing across a step edge, the upper foot is exact, the lower foot stops about 0.3 studs above its step.

Not done: prone and crawl (removed by the user), slope slide (needs physics in Movement).

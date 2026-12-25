# Dash, double-jump flip, crouch + feet on stairs (R6)

Move set 4 of the R6 movement set, first pass (2026-12-21). Reference for the feel only: the xtradevelop "Roblox R6 Movement System Showcase" video. The crouch and crouch walk play the clips of the "Ultimate R6 Movement System" pack (since 2026-12-22, credit in `docs/CREDITS.md`); the other poses are our own code (`AnimSets.flip`, `feetLift`), except the dash kick, driven by `Client.Systems.CharacterAnims`. The glide pose was removed on 2026-12-21 together with the glide itself. The gameplay (speeds, stamina, which press does what) belongs to `Movement`; these poses only read what the character is doing. Each move will be tuned again on its own later.

## Dash (Shift tap)
Start: the ground speed goes over the sprint speed by more than 8 studs/s (Movement's dash is 72 studs/s for 0.22 s).
Pose: one push-off kick, `dashKick` in `src/shared/FlowClips.luau` (made with Kimodo, clip `pushoff23_04`, 0.28 s), played by `MoveAnims.kick(t, yaw)`. The body turns and leans 35 degrees into the dash (`KICK_LEAN`) and the right leg shoots straight out behind, as if it pushed off the ground or the air. `yaw` turns the pose for dashes to the side and back; the spec checks that the leg points away from the dash.
Blend: in over 0.05 s, out over 0.2 s, so the walk or sprint picks up again without a snap.
Effect: a clean white puff of air (`move-fx.md`).

## Double-jump flip (second Space in the air)
Start: in one frame the upward speed rises by more than 25 studs/s and ends upward by as much, after at least 0.1 s off the ground, and not while gliding. A hard landing (a big fall stopped in one frame) never counts.
Pose: one forward somersault in 0.5 s around the hips. Legs tuck up in front (95 degrees), arms reach forward around the knees (70, 18 out); the tuck fades in and out over the first and last 15% of the flip, and the body ends upright for the fall or landing pose.

## Crouch (C key, R3 on a gamepad)
Input: InputAction "Crouch" in the `CharacterAnims` InputContext. The client sends `CharacterAnims.Crouch` (boolean, at most 4 a second); the server sets the character attribute `Crouching`, so every player sees it.
Still and moving: the pack's crouch and crouch walk clips; the crouch walk is played by distance travelled.
Blend: in over 0.15 s, out over 0.2 s.
Limit today: Movement does not read `Crouching` yet, so a crouch walk still moves at walk speed and can sprint. Slowing it is a Movement change for its owner.

## Feet on stairs
Each frame a ray under each foot finds the floor. A foot over a higher step lifts up to 1.2 studs to stand on it; a foot over a lower step reaches down up to 0.5 studs. The lift follows with a spring (omega 18) so it never snaps. On flat ground nothing changes. A walking humanoid also counts as on the ground when it moves fast up or down a slope, so ramps never look like a fall.

## Measured in play (2026-12-21)
- Flip: torso turns a full circle in about 0.4 s and comes back upright before the fall; no flip on a hard landing.
- Stairs: walking up, both feet sit on the step tops. Standing across a step edge, the upper foot is exact, the lower foot stops about 0.3 studs above its step.

Not done: prone and crawl (removed by the user), slope slide (needs physics in Movement).

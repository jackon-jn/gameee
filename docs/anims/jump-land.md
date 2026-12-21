# Jump, fall + land (R6)

Move 2 of the R6 movement set. Reference for the feel only: the xtradevelop "Roblox R6 Movement System Showcase" video (standing jump seen from the front about 52 s, running jump from the side about 50 s, landings 44-50 s). Since 2026-12-22 the jump, fall and landings play the keyframes of the "Ultimate R6 Movement System" pack (credit in `docs/CREDITS.md`) through `src/shared/MoveAnims.luau`, unchanged.

Start: Space from idle, walk or sprint, or walking off a ledge. The jump clip fades in over 0.1 s, as in the pack; walking off a ledge goes to the fall clip over 0.3 s.
Air: the jump clip once, then the fall loop.
Land: one of three clips by the height fallen (`MoveAnims.LAND`): under 4 studs a light one that leaves the arms alone, 4 to 15 studs the normal one, above that the long one. No landing for a touchdown slower than 12 studs/s.
Hands off: dead, seated, swimming and climbing are not posed by this code.

Chain: walk or sprint into jump into land into walk or sprint, at the same speed.
Reacts to: the character's real vertical speed and floor state. No IK.
Feel: no hitstop, no shake, no sound or VFX in this move.

Checked 2026-12-22 against the reference at 15 frames a second: arms and landing match. In the reference's walking jump the legs stay split for about 0.27 s after take-off, in ours about 0.13 s; the clip and its fade are the pack's own, so this was left as it is.

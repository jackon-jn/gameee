# Sword (R6): hold, 5-hit combo, E dash-slash

The template weapon for the weapon set (2026-12-22, first pass). Reference for the feel only: the xtradevelop R6 movement video (soft, fluid, anime timing). Every pose is our own code in `Shared.WeaponAnims`; numbers for hits and timing are in `Shared.Weapons`. `Client.Systems.Combat` plays the clips, `Server.Systems.Combat` owns every hit.

## How a weapon pose works
- Channels per key (degrees): right arm pitch (forward +), out (away from the body +), roll, wrist (blade tips toward the arm line +, toward the shoulder -); the same three for the left arm; body lean (forward +), twist (turn left +), roll (tip right +); stance (left leg forward, right leg back).
- A clip starts from the pose the body has at that moment and ends on the hold pose, so hits chain without a snap. Between keys a monotone cubic keeps the motion smooth and never overshoots a key.
- The legs keep walking or running under a swing; the body twist and lean are taken back out of the hips, so the feet stay facing the run.
- The wrist is faked on every client by turning the grip weld; the server never needs it (hit boxes do not depend on it).

## Hold
- Idle: sword low at the right side, blade forward and a little down and out; left arm loose. Light stance split (8).
- Run: sword arm back, blade trailing back and down; the left arm swings with the run.

## Combo (click; 5 hits)
Timing: gaps 0.55, 0.58, 0.40, 0.48 s between clicks, 0.6 s end lag, reset after 1.0 s. Damage 12, 12, 12, 15, 27. The finisher pushes the target back.
1. Diagonal down: high right to low left. Wind-up 0.06, strike at 0.11, follow-through to 0.32.
2. Rising: low left to high right. Strike at 0.12.
3. Flat sweep: right to left at chest height, 145 degrees. Strike at 0.09.
4. Thrust: shoulder pulled back, then the body twists and leans in. Strike at 0.16.
5. Finisher, plane change: overhead cleave from behind the head down to the front, body arching back then leaning 22 in. Strike at 0.27, hold the end.
Left arm: counter-swings each strike (goes back and out as the sword comes across), guides the overhead cleave.

## E skill: dash-slash
Wind-up 0.2 (sword drawn back low, body coiled), dash 0.15 s over 11 studs along the camera's flat look, one wide slash on arrival, recovery 0.35. 30 damage to every enemy along the path (5 studs wide). Cooldown 6 s on the E slot.

## Feel, light and sound
- Trail: gold glow over the whole blade and a thin ivory core near the tip, only on the strike frames (life 0.12 s).
- Hit: small gold-white spark star and 6 to 10 sparks; finisher 20 sparks, a thin gold ring and a soft flash.
- Hitstop 40 ms on hits 1 to 3, 50 on 4, 100 on the finisher; the clip clock pauses with it. Shake only on the finisher (0.25) and the skill (0.35), local player only.
- Sound: cloth at the wind-up, a light sword whoosh just before the strike (pitch 0.94 to 1.06), a quiet blade hit on contact, a soft chime on the finisher.

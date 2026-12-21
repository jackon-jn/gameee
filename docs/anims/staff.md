# Staff (R6): two-hand hold, 4-hit combo, E light orb

Second weapon set (2026-12-22, first pass), built on the Sword template ([sword.md](sword.md) explains the channels, blending and wrist). Feel reference only: the xtradevelop R6 movement video. Poses: `scripts/weapon_design.luau` (keys) solved into `Shared.WeaponClips`; numbers: `Shared.Weapons`; visuals: `Client.Systems.Combat`; hits: `Server.Systems.Combat`. Test Tool in StarterPack, hotbar slot 4.

## Hold
- Two hands on the shaft: right hand at the middle, left hand 1 stud toward the head. Idle: staff across the body, head up and forward. Run: staff carried low and back.

## Combo (click; 4 hits)
Gaps 0.5, 0.5, 0.5 s, end lag 0.7, reset 1.1. Damage 11, 11, 13, 24. Hit box 8 wide, 6 tall, 8 deep in front; the finisher is a 12 x 12 ring all round.
1. Overhead strike: the head comes down in front. Hit at 0.13.
2. Sweep left to right with the head. Hit at 0.14.
3. Rising sweep from low in front. Hit at 0.13.
4. Plant: lift the staff upright and thump the butt down; light pulses all round. Hit at 0.22, push 30.

## E skill: Light Orb
Wind-up 0.3 (staff drawn back, then the head thrusts forward). An ivory orb with a gold glow and a soft point light leaves the head along the camera look at 40 studs/s, up to 60 studs. It bursts on the first enemy or wall: 32 damage in a 6-stud radius, soft ivory ball, gold motes, gold floor ring, chime. Cooldown 7 s. The server simulates the orb; clients only draw it.

## Feel, light and sound
- Trail along the head end only on strike frames. Hit sparks as the Sword. Hitstop 40/40/50/90 ms, shake only on the plant (0.2) and the orb (0.3).
- Sound: cloth at the wind-up, air whoosh, blade-hit role for contact, chime on the plant.

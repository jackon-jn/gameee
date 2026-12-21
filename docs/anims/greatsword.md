# Greatsword (R6): two-hand hold, slow 4-hit combo, E ground slam

Second weapon set (2026-12-22, first pass), built on the Sword template ([sword.md](sword.md) explains the channels, blending and wrist). Feel reference only: the xtradevelop R6 movement video. Poses: `scripts/weapon_design.luau` (keys) solved into `Shared.WeaponClips`; numbers: `Shared.Weapons`; visuals: `Client.Systems.Combat`; hits: `Server.Systems.Combat`. Test Tool in StarterPack, hotbar slot 7.

## Hold
- Two hands: right at the guard, left 0.5 studs back toward the pommel. Idle: blade low in front, point down and forward. Run: blade trailing back.

## Combo (click; 4 hits, slow and heavy)
Gaps 0.8, 0.85, 0.9 s, end lag 1.0, reset 1.4. Damage 22, 22, 24, 45. Box 9 wide, 7 tall, 8 deep.
1. Heavy diagonal from high right. Hit at 0.32. 2. Rising backhand from low left. Hit at 0.32. 3. Flat sweep right to left. Hit at 0.3. 4. Overhead cleave into the ground. Hit at 0.48, push 60.

## E skill: Ground Slam
Wind-up 0.5 (blade high overhead), then straight down into the floor 4 studs ahead: 50 damage in a 10-stud radius, push 40. Gold floor ring, ivory dust dome, floor crack decal, dust and gold motes, rock and heavy-hit sounds. Cooldown 9 s.

## Feel, light and sound
- Wider trail life. Hitstop 80-140 ms (heavier weapon), small shake on every hit (0.1-0.12), 0.4 on the finisher, 0.5 on the slam.
- Sound: cloth, heavy whoosh, heavy-hit on contact, chime on the finisher.

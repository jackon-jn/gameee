# Spear (R6): one-hand hold, 4-hit combo, E lunge

Second weapon set (2026-12-22, first pass), built on the Sword template ([sword.md](sword.md) explains the channels, blending and wrist). Feel reference only: the xtradevelop R6 movement video. Poses: `scripts/weapon_design.luau` (keys) solved into `Shared.WeaponClips`; numbers: `Shared.Weapons`; visuals: `Client.Systems.Combat`; hits: `Server.Systems.Combat`. Test Tool in StarterPack, hotbar slot 6.

## Hold
- One hand at the back of the shaft, tip forward and a little up; the left arm balances free (it moves only during clips). Run: spear carried low, tip trailing forward.

## Combo (click; 4 hits)
Gaps 0.5, 0.5, 0.55 s, end lag 0.65, reset 1.0. Damage 12, 12, 14, 26. Thrusts reach 10 studs; the sweep is wide (10) and short (8).
1. Quick jab. Hit at 0.12. 2. High jab from the other shoulder turn. Hit at 0.12. 3. Wide sweep right to left. Hit at 0.16. 4. Long stepping thrust. Hit at 0.2, push 50.

## E skill: Lunge
Wind-up 0.3 (coil back), dash 0.18 s over 14 studs with the tip leading, 34 damage to every enemy on a 4-stud-wide path. Recovery 0.4, cooldown 6 s. Uses the same client dash as the Sword skill.

## Feel, light and sound
- Trail along the tip half on strike frames. Hitstop 40/40/50/90 ms, shake on the finisher (0.25) and the lunge (0.35).
- Sound: cloth, light whoosh, blade-hit on contact, chime on the finisher; heavy whoosh on the lunge.

## Known limit
- The solver misses the run hold by 22 degrees on the blade direction (the R6 arm cannot reach that angle); the spear points a bit lower than designed while running.

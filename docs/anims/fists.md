# Fists (R6): guard stance, 5-hit combo, E rush

Second weapon set (2026-12-22, first pass), built on the Sword template ([sword.md](sword.md) explains the channels, blending and wrist). Feel reference only: the xtradevelop R6 movement video. Poses: `scripts/weapon_design.luau` (keys) solved into `Shared.WeaponClips`; numbers: `Shared.Weapons`; visuals: `Client.Systems.Combat`; hits: `Server.Systems.Combat`. Test Tool in StarterPack, hotbar slot 8.

## Hold
- Both fists up in a guard; the stride swings them a little (arm angles set directly, no solver). The Tool has no Handle (RequiresHandle off).

## Combo (click; 5 hits, fast)
Gaps 0.3, 0.3, 0.32, 0.35 s, end lag 0.5, reset 0.8. Damage 7, 7, 7, 8, 18. Box 5 x 5 x 5.
1. Left jab. 2. Right cross. 3. Left hook. 4. Right uppercut. 5. Two-palm push (hit at 0.18, push 40).

## E skill: Rush
Wind-up 0.12, then 6 alternating blows over 0.7 s (5 damage each) and a two-palm push (14). 44 total on one target. Cooldown 7 s.

## Feel, light and sound
- A short gold-ivory trail on each fist (attachments made on the arms when the Fists are equipped, removed on unequip), only on strike frames.
- Hitstop 30 ms per jab, 90 on the finisher; shake only on the finisher (0.2) and the rush (0.3).
- Sound: punch swing for each blow, punch on contact, heavy hit and chime on the finisher.

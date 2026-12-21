# Book (R6): floating tome, 4-hit ranged combo, E page storm

Second weapon set (2026-12-22, first pass), built on the Sword template ([sword.md](sword.md) explains the channels, blending and wrist). Feel reference only: the xtradevelop R6 movement video. Poses: `scripts/weapon_design.luau` (keys) solved into `Shared.WeaponClips`; numbers: `Shared.Weapons`; visuals: `Client.Systems.Combat`; hits: `Server.Systems.Combat`. Test Tool in StarterPack, hotbar slot 5.

## Hold
- The tome floats by the right shoulder (1.7 right, 0.5 up, 0.5 forward of the Torso), bobbing 0.12 studs at 2.2 rad/s, tilted 25 degrees. While a clip plays it drifts in front of the chest (0.8, 0.6, -1.7) and opens toward the target. The hands are free and cast.

## Combo (click; 4 hits, ranged)
Gaps 0.48 s, end lag 0.7, reset 1.2. Damage 9, 9, 9, 20. Each click sends a page at the closest enemy in a 40-degree cone up to 30 studs (70 studs/s); damage lands when the page arrives. The finisher sends a fan of 3 pages.
1. Right palm sends a page. 2. Left palm. 3. Right hand sweeps across. 4. Both hands rise, then push forward.

## E skill: Page Storm
Wind-up 0.25, then 6 pages over 0.6 s, each at the closest enemy in a 35-degree cone (40 studs), 7 damage each (42 total). Cooldown 8 s.

## Feel, light and sound
- Page: small ivory sheet with a gold trail on a low arc, flutters, ends in a few gold motes and a quiet sparkle. Hand trails on the cast frames.
- Hitstop 30 ms (60 on the finisher), shake only on the finisher (0.15) and the storm (0.3).
- Sound: page rustle for each cast, quiet blade-hit role on contact, sparkle where a page lands.

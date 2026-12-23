# Soul Sword (R6, one-handed, tier 10)

The first weapon of the new set. A dark blue steel blade, open down the middle, with old silver and pale teal soul light. The owner's own soul becomes the sword, and the souls of the enemies fill it.

Poses: `scripts/style_design.luau`, solved by `lune run scripts/style_solve` into `Shared.StyleClips`; run `lune run scripts/guard_bake` after a change. Numbers: `WeaponStyles`, `WeaponPowers`, `WeaponBlocks`. Look: `Combat/Look.luau`, `WeaponFx/Souls.luau`. Sound: `Combat/Voice.luau`. Model: `art/soulsword/make.sh`, then `art/soulsword/export.py`.

## Fighter
A skilled duelist: quick flowing cuts with footwork, the free hand for balance, then one big heavy blow. The hips and chest lead, the hand follows, the blade comes last.

## The combo

| Click | Move | Damage window | Body |
|---|---|---|---|
| 1 | Fall: right shoulder to left hip | 0.13 to 0.31 s | right foot steps through |
| 2 | Rise: from low left up through the middle | 0.12 to 0.28 s | left foot passes |
| 3 | Turn: level cut in a full spin | 0.16 to 0.42 s | up on the toes in the middle |
| 4 | Pierce: thrust | 0.17 to 0.30 s | coils behind the hip, then goes long |
| 5 | Reap: heavy blow from above | 0.44 to 0.62 s | rises, hangs for a moment, falls with all its weight |

## Souls
- Each blow that hits an enemy pulls a soul out of them into the gap of the blade (Tool attribute `Charge`, 0 to 4). A miss fills nothing.
- With four souls the next click is always Reap, made as one huge blade of light: 1.6 times more damage in a box 14 by 14 studs. Then the blade is empty again.
- Passives: Soul Drinker (heals 8% of the damage), Torn Soul (25% more damage over 3 s), Last Breath (+50% on enemies under 30% health).

## Draw and put away
- First draw, 1.5 s: the hand goes to the chest, pulls out the soul as light, lifts it while it becomes a sword from handle to tip, souls circle the player and go into the blade, and it sweeps down to the side.
- Later draws, 0.34 s: heart, then straight out to the side. An attack cuts it short.
- Put away, 0.62 s: the sword comes up before the chest, breaks into light and goes home. Nothing hangs on the back, and the light is gone with it.

## Holding and block
- Standing and running: low at the right side, trailing the body in a run.
- Block: [block.md](block.md).

## Rules it keeps
- The sword is never inside the body (`WeaponGuard`), and it never turns more than 120 degrees while an attack fades out (`WeaponAnims.spec`).
- No dark screen, no pictures or patterns, light only round the sword and the souls.
- The blade does not cover the view in first person.

## Open
- The colours are baked into the points of the mesh. The sharper version with textures is ready in `art/renders/soulsword/` (not in git) and waits for an upload.
- Not tested: phone, gamepad, other players' view, sound by ear.

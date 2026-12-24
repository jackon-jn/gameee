# Soul Sword (R6, one-handed, tier 10)

The first weapon of the new set, remade on 2026-12-25. A curved dark blue steel blade with five openings rimmed in pale teal, a silver guard with teal gems, a wrapped grip and a ringed pommel. Lost souls gather and become the sword, and each enemy it cuts fills one opening.

Motion: real sword animations from two CC0 libraries (`docs/CREDITS.md`), chosen in `scripts/sword_clips.json` and converted to R6 by `scripts/retarget.py` into `Shared.SwordClips`. The script also keeps feet and blade above the floor and the blade out of the body. Draw and put away are our own poses: `scripts/style_design.luau`, solved by `lune run scripts/style_solve` into `Shared.StyleClips`; run `lune run scripts/guard_bake` after a change. Timings: `StyleMoves`. Numbers: `WeaponStyles`, `WeaponPowers`, `WeaponBlocks`. Look: `Combat/Look.luau`, `WeaponFx/Souls.luau`. Sound: `Combat/Voice.luau`. Model: `art/soulsword/make.sh`, then `art/soulsword/export.py`.

## Fighter
A skilled duelist: quick flowing cuts with footwork, the free hand for balance, then one big heavy blow, and the drain that ends it. The hips and chest lead, the hand follows, the blade comes last.

## The combo

Whole-body clips: hips, chest, head, both arms, legs and wrist all come from the source motion. Seconds are at attack speed 1 (`BODY` in `StyleMoves`). Every blow cuts in another plane and has its own trail.

| Click | Move | Source | Blade cuts | Next blow from |
|---|---|---|---|---|
| 1 | `swordRise`: rising cut, step 4 studs | Quaternius `Sword_Heavy_Combo` | 0.26 to 0.39 s | 0.50 s |
| 2 | `swordTurn`: turning cut, step 4 studs | Quaternius `Sword_Heavy_Combo` | 0.29 to 0.42 s | 0.58 s |
| 3 | `swordLeap`: leaping cut from above, step 4 studs | Mesh2Motion `jump-attack` | 0.42 to 0.55 s | 0.66 s |
| 4 | `swordSlide`: slide in 9 studs, then cut | Quaternius `Slide_Start`, `Sword_Heavy_Combo` | 0.47 to 0.61 s | 0.78 s |
| 5 | `swordFlip`: flip and heavy chop, no ground slam effect (user, 2026-12-25) | Mesh2Motion `sword-attack-air-vertical` | 0.58 to 0.69 s | 0.94 s |
| 6 | `swordDrain`: stab, rip out, heavy cut | Mesh2Motion `spear-thrust`, Quaternius `Sword_Heavy_Combo` | 0.12 to 0.29 s, then 1.35 to 1.47 s | 1.60 s |

- Attack speed is a player stat: character attribute `AttackSpeed`, set by the server, 0.5 to 2.5, normally 1. It scales motion, damage windows and gaps on both sides. Fists do not use it yet.
- Going from one motion to the next, the torso, the arms and the blade each follow one motion only. What is left of the old pose fades out in 0.16 to 0.25 s, and the blade goes round the body, never down through the floor (`follow` in `Systems/Combat`, floor rule `WeaponGuard.lift`).
- The player can walk and run at full speed while attacking. Walking legs return only after the gap of the blow.

## Souls
- Each blow that hits an enemy pulls a soul out of them into the gap of the blade (Tool attribute `Charge`, 0 to 5). A miss fills nothing.
- With five souls the next click is always the drain (`WeaponStyles`, `WeaponFx/Souls`):
  1. The full blade stabs the enemy and heals the player for half of that damage. If the stab misses, the blade stays full.
  2. The stab blasts a see-through glowing 3D copy of the enemy, with its face, out behind it. It hangs there above the enemy's head, so the player in front sees it. The enemy is stunned for about 0.5 s (attribute `Stunned`, server).
  3. The sword rips out at 0.9 s and pulls the soul back: it slams into the enemy's body and does damage again.
  4. A heavy cut at the normal size of the sword ends it, with 1.6 times more damage. Then the blade is empty again. The sword never grows or lights up as a whole (user, 2026-12-23: tacky).
- At most three soul copies exist at once. Creatures drawn by the client are found through the `ClientBody` link that `Systems/Ecosystem` sets. They have only a hidden `Root` part without collision and no `HumanoidRootPart`: test every weapon on one of them, not only on a dummy.
- Passives: Soul Drinker (heals 8% of the damage), Torn Soul (25% more damage over 3 s), Last Breath (+50% on enemies under 30% health).

## Draw and put away
- First draw, 1.5 s (`summon`): the open hand is held out, souls (Blender model, `art/soulsword/soul.py`) rush around the player and into the hand, and the sword forms from handle to tip. Then it sweeps down to the side. Nothing comes out of the player's own body.
- Later draws, 0.34 s (`draw`): the sword comes off the back. An attack cuts it short.
- Put away, 0.62 s (`away`): the sword turns flat and lies diagonal on the back, and it stays visible there. The aura and the souls go out, and the blade stays dim (`Combat/Back`, character attribute `BackWeapon` set by the server).

## Sound
Hard and dark: dry blows, torn breath, a low thump under heavy blows. No bells, no shimmer, no ringing steel (user, 2026-12-23: the old ones sounded like a fairy). Real recordings from Roblox's licensed library (Pro Sound Effects), played by id, so nothing had to be uploaded. Ids, pitch and cut points: the `soul_*` roles in `FireballFx/Kit.luau`.

- A light blow is two layers: the blade going in, and the body. A heavy blow adds weight. The last cut is the loudest and has a breath of souls behind it.
- A swing is loudest in the middle of its stroke (`PEAK` in `Voice`).
- Measured in the mix of a whole combo: true peak -1.1 dBFS. Measure again after any change: layers that are fine alone clipped together.
- `art/soulsword/sounds.py` renders 15 other sounds from CC0 recordings. The game does not use them.

## Holding and block
- Standing and running: low at the right side, trailing the body in a run.
- Block: a real guard motion, Quaternius `Sword_Block`, held at 0.34 s with a slow breath (`GUARD_HOLD` and `GUARD_BREATH` in `Systems/Combat`). Rules: [block.md](block.md).

## Rules it keeps
- The sword is never inside the body (`WeaponGuard`), and it never turns more than 120 degrees while an attack fades out (`WeaponAnims.spec`).
- No dark screen, no pictures or patterns, light only round the sword and the souls.
- The blade does not cover the view in first person, and there too it stays above the floor (`FirstPerson`).

## Open
- The colours are baked into the points of the mesh. A sharper version with textures would need an upload.
- Not tested: phone, gamepad, other players' view, ten enemies at once, sound by ear.
- From behind the player the guard is mostly hidden by the body. In first person the first cut is a thin line at head height.

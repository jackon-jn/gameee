# Soul Sword (R6, one-handed, tier 10)

The first weapon of the new set. A dark blue steel blade, open down the middle, with old silver and pale teal soul light. Lost souls gather and become the sword, and the souls of the enemies fill it.

Fight motion: real sword animations from a CC0 library (credits in `docs/CREDITS.md`), chosen in `scripts/sword_clips.json` and converted to R6 by `scripts/retarget.py` into `Shared.SwordClips`. The script also keeps feet and blade above the floor and the blade out of the body. Draw, put away and block are still our own poses: `scripts/style_design.luau`, solved by `lune run scripts/style_solve` into `Shared.StyleClips`; run `lune run scripts/guard_bake` after a change. Numbers: `WeaponStyles`, `WeaponPowers`, `WeaponBlocks`. Look: `Combat/Look.luau`, `WeaponFx/Souls.luau`. Sound: `Combat/Voice.luau`. Model: `art/soulsword/make.sh`, then `art/soulsword/export.py`.

## Fighter
A skilled duelist: quick flowing cuts with footwork, the free hand for balance, then one big heavy blow, and the drain that ends it. The hips and chest lead, the hand follows, the blade comes last.

## The combo

Whole-body clips: hips, chest, head, both arms, legs and wrist all come from the source motion. Seconds are at attack speed 1 (`BODY` in `StyleMoves`).

| Click | Move | Blade cuts | Next blow from |
|---|---|---|---|
| 1 | `swordCutA`: cut across | 0.20 to 0.32 s | 0.44 s |
| 2 | `swordCutB`: cut back | 0.20 to 0.34 s | 0.48 s |
| 3 | `swordOver`: overhead cut | 0.46 to 0.62 s | 0.72 s |
| 4 | `swordDash`: step in, 8 studs | 0.25 to 0.38 s | 0.58 s |
| 5 | `swordSlam`: heavy blow from above | 0.60 to 0.74 s | 0.86 s |
| 6 | `swordDrain`: stab (step in 4 studs), rip out, heavy cut | 0.14 to 0.28 s, then 1.27 to 1.38 s | 1.60 s |

`swordFlip` (flip and chop) is a spare that can replace click 5. The five older hand-made moves in `StyleClips` are no longer used. The user approved the new motion on 2026-12-23.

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
- At most three soul copies exist at once. Creatures drawn by the client are found through the `ClientBody` link that `Systems/Ecosystem` sets.
- Passives: Soul Drinker (heals 8% of the damage), Torn Soul (25% more damage over 3 s), Last Breath (+50% on enemies under 30% health).

## Draw and put away
- First draw, 1.5 s (`summon`): the open hand is held out, souls (Blender model, `art/soulsword/soul.py`) rush around the player and into the hand, and the sword forms from handle to tip. Then it sweeps down to the side. Nothing comes out of the player's own body.
- Later draws, 0.34 s (`draw`): the sword comes off the back. An attack cuts it short.
- Put away, 0.62 s (`away`): the sword turns flat and lies diagonal on the back, and it stays visible there. The aura and the souls go out, and the blade stays dim (`Combat/Back`, character attribute `BackWeapon` set by the server).

## Sound
Hard and dark: dull dry blows, torn breath, low beast howls. No bells, no shimmer, no ringing steel (user, 2026-12-23: the old ones sounded like a fairy). `art/soulsword/sounds.py` renders 15 sounds with Pedalboard from CC0 recordings (`docs/CREDITS.md`) into `art/renders/soulsword/sounds/` (not in git). They still have to be uploaded. Until then the `soul_*` roles in `FireballFx/Kit.luau` play dark library sounds as a stand-in.

## Holding and block
- Standing and running: low at the right side, trailing the body in a run.
- Block: [block.md](block.md).

## Rules it keeps
- The sword is never inside the body (`WeaponGuard`), and it never turns more than 120 degrees while an attack fades out (`WeaponAnims.spec`).
- No dark screen, no pictures or patterns, light only round the sword and the souls.
- The blade does not cover the view in first person, and there too it stays above the floor (`FirstPerson`).

## Open
- The colours are baked into the points of the mesh. The sharper version with textures is ready in `art/renders/soulsword/` (not in git) and waits for an upload.
- The rendered sounds wait for an upload too, then their ids replace the stand-ins in `Kit.SOUNDS`.
- Not tested: phone, gamepad, other players' view, sound by ear.

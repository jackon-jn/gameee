# Soul Sword (R6, one-handed, tier 10)

The first weapon of the new set, remade on 2026-12-25 after a picture the user chose. A long spectral blade in teal green, big thorned wings at the guard, small ones at the pommel, and black tendrils wound round the blade. Who holds it wears a broken crown in the same paint; a huge flame aura flashes round them when they draw it.

**Before a public release:** the sword and the crown follow a design that belongs to Riot Games (Viego, League of Legends). The user allowed the copy for now and will change the design later. Several sounds have no stated licence either (`docs/CREDITS.md`).

Motion: real sword animations from two CC0 libraries (`docs/CREDITS.md`), chosen in `scripts/sword_clips.json` and converted to R6 by `scripts/retarget.py` into `Shared.SwordClips`. The script also keeps feet and blade above the floor and the blade out of the body. Draw and put away are our own poses: `scripts/style_design.luau`, solved by `lune run scripts/style_solve` into `Shared.StyleClips`; run `lune run scripts/guard_bake` after a change. Timings: `StyleMoves`. Numbers: `WeaponStyles`, `WeaponPowers`, `WeaponBlocks`. Look: `Combat/Look.luau`, `WeaponFx/Souls.luau`, `WeaponFx/SoulKit.luau`. Sound: `Combat/Voice.luau`. Model: `art/soulsword/make.sh` builds and paints the sword and the crown in Blender; the pieces are uploaded and listed in `WeaponModels/init.luau`, and their skins are stored in the `.model.json` files beside it. Roblox turns an imported `.glb` half round, so read the middle of each piece from the uploaded model, not from Blender.

## Fighter
A skilled duelist: quick flowing cuts with footwork, the free hand for balance, then one big heavy blow, and the drain that ends it. The hips and chest lead, the hand follows, the blade comes last.

## The combo

Whole-body clips: hips, chest, head, both arms, legs and wrist all come from the source motion. Seconds are at attack speed 1 (`BODY` in `StyleMoves`). Every blow cuts in another plane and has its own trail.

| Click | Move | Source | Blade cuts | Next blow from |
|---|---|---|---|---|
| 1 | `swordRise`: rising cut, step 4 studs | Quaternius `Sword_Heavy_Combo` | 0.26 to 0.35 s | 0.50 s |
| 2 | `swordTurn`: turning cut, step 4 studs | Quaternius `Sword_Heavy_Combo` | 0.32 to 0.42 s | 0.58 s |
| 3 | `swordLeap`: leaping cut from above, step 4 studs | Mesh2Motion `jump-attack` | 0.42 to 0.55 s | 0.66 s |
| 4 | `swordSlide`: slide in 9 studs, then cut | Quaternius `Slide_Start`, `Sword_Heavy_Combo` | 0.45 to 0.55 s | 0.78 s |
| 5 | `swordFlip`: flip and heavy chop, no ground slam effect (user, 2026-12-25) | Mesh2Motion `sword-attack-air-vertical` | 0.58 to 0.69 s | 0.94 s |
| 6 | `swordDrain`: stab, hold while the soul is drunk, rip out, heavy cut | Mesh2Motion `spear-thrust`, Quaternius `Sword_Heavy_Combo` | 0.12 to 0.29 s, then 2.22 to 2.34 s | 2.47 s |

- Each cut has a slow wind-up, then runs at nearly twice the source speed, then slows down: that contrast gives the weight.
- Attack speed is a player stat: character attribute `AttackSpeed`, set by the server, 0.5 to 2.5, normally 1. It scales motion, damage windows and gaps on both sides. Fists do not use it yet.
- Going from one motion to the next, the torso, the arms and the blade each follow one motion only. What is left of the old pose fades out in 0.16 to 0.25 s, and the blade goes round the body, never down through the floor (`follow` in `Systems/Combat`, floor rule `WeaponGuard.lift`).
- The player can walk and run at full speed while attacking. Walking legs return only after the gap of the blow.

## Souls
- Each blow that hits an enemy pulls a soul out of them into the blade (Tool attribute `Charge`, 0 to 5). A miss fills nothing.
- A soul is smoke: a pale shroud round a dark heart with three thin tails (`SoulKit.wisp`). Never a solid model (user, 2026-12-25: too solid and realistic).
- With five souls the next click is always the drain (`WeaponStyles`, `WeaponFx/Souls`):
  1. The full blade stabs the enemy and heals the player for half of that damage. If the stab misses, the blade stays full.
  2. The stab throws the soul out behind the enemy, where it hangs above its head so that the player in front sees it. Tendrils out of the ground hold the body, smoke is torn out of its face, it darkens, and the strands to the blade beat faster and faster.
  3. The enemy can do nothing from the stab until just after the last cut, about 2 s (attribute `Stunned`; the server works the time out from the stroke times plus `HOLD_MARGIN`).
  4. The sword rips out at 1.77 s and pulls the soul back: it slams into the enemy's body and does damage again.
  5. A heavy cut ends it, with 1.6 times more damage. Then the blade is empty again. The sword never grows or lights up as a whole (user, 2026-12-23: tacky).
- The size of the drain follows the height of the body, or it is hidden at the feet of a giant.
- At most three soul copies exist at once. Creatures drawn by the client are found through the `ClientBody` link that `Systems/Ecosystem` sets. They have only a hidden `Root` part without collision and no `HumanoidRootPart`: test every weapon on one of them, not only on a dummy.
- Passives: Soul Drinker (heals 8% of the damage), Torn Soul (25% more damage over 3 s), Last Breath (+50% on enemies under 30% health).

## Draw and put away
- First draw, 1.5 s (`summon`): the open hand is held out, souls of smoke rush around the player and into the hand, and the sword forms from handle to tip. Then it sweeps down to the side. Nothing comes out of the player's own body.
- Later draws, 0.34 s (`draw`): the sword comes off the back. An attack cuts it short.
- Put away, 0.62 s (`away`): the sword turns flat and lies diagonal on the back, and it stays visible there. The crown and the souls go out, and the blade stays dim (`Combat/Back`, character attribute `BackWeapon` set by the server).

## Worn while it is held
- Crown (`SoulCrown`, `CROWN_AT` in `SoulKit`): floats a little above the head, 25 % smaller than the first version, with glints, a few sparks, and thin dark smoke, ribbons and rings. The smoke and the ribbons are drawn behind it, because bright ones in its own colour hid it (user, 2026-12-25). No tendrils on the player (user, 2026-12-25).
- Aura: none while the sword is held (user, 2026-12-25). On the draw one huge aura of pointed flames bursts up round the body (`SoulKit.flare`), with a ring over the floor, and is gone within a second. In first person only the ring, the lines and the sparks show.
- The crown and the light on the blade share one level from 0 to 1, so they come and go softly with the sword, and go out when it is put away. In first person the crown is not seen.

## Sound
Anime sword, not a real one (user, 2026-12-25: realistic recordings were "terrible"; 2026-12-23: bright ones sounded like a fairy). Deep, short swings with a burst of energy, no steel. Public sounds on Roblox, played by id. Ids, pitch and cut points: the `soul_*` roles in `FireballFx/Kit.luau`.

- Measured from anime swings: 70 to 90 % of the energy below 200 Hz, and 12 dB down after 0.16 to 0.23 s. The sounds were chosen for that.
- A light swing is a short dark slash. A heavy one swells for 0.28 s and is let go, with the souls behind it. A hit is a burst of energy and a low punch; a heavy blow adds weight.
- A swing is loudest in the middle of its stroke (`PEAK` in `Voice`).
- Measured in the game: peak 0.71 of full scale, combo -18 to -24 dB, drain -15 to -21 dB, rip and slam -14 to -16 dB. Measure again after any change: layers that are fine alone clipped together.

## Holding and block
- Standing: low at the right side. Running: low at the right side, blade pointing ahead (user, 2026-12-25).
- The sword has two edges, so the solver never rolls it half a turn to bring one of them round: that spun the arm (`scripts/style_solve.luau`).
- Block: a real guard motion, Quaternius `Sword_Block`, held at 0.34 s with a slow breath (`GUARD_HOLD` and `GUARD_BREATH` in `Systems/Combat`). Rules: [block.md](block.md).

## Rules it keeps
- The sword is never inside the body (`WeaponGuard`), and it never turns more than 120 degrees while an attack fades out (`WeaponAnims.spec`).
- No dark screen, no pictures or patterns, light only round the sword and the souls.
- In first person the sword is where the body holds it, with no placement of its own (user, 2026-12-25). Standing still, it is mostly below the view.
- Put away, it sweeps to the back at a limited turn rate, also on the run.

## Open
- Swap the design and the unlicensed sounds before a public release.
- Not tested: phone, gamepad, other players' view, ten enemies at once, the uploaded pieces in the live place, sound by ear.
- From behind the player the guard is mostly hidden by the body. In first person the first cut is a thin line at head height.

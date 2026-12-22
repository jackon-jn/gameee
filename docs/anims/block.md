# Weapon blocks (R6)

Hold the right mouse button (gamepad L2) to block with the weapon in hand. Every weapon type blocks in its own way. Bare hands: [fists.md](fists.md).

Numbers: `src/shared/WeaponBlocks.luau`. Poses: `block` in `scripts/style_design.luau`, solved into `Shared.StyleClips`. Effects: `src/client/WeaponFx/Blocks.luau`. Rules: `Weapons.takeHit`, called by the server's `Combat.enemyHit`.

## Rules
- The camera still turns while the button is held. F is an ability key (Q E R F) and never blocks.
- The server decides everything. The client only sends `Combat.Block(on)`.
- A blocked hit does the "through" share of its damage and costs guard, out of 100. Guard returns at 15 per second after 1.2 s without a blocked hit.
- A block raised just before the blow lands is a parry: no damage, no guard spent, and the attacker is thrown back at 45 studs/s. Tapping the key is no defence: the guard must be down for 0.5 s before it can parry again.
- No guard left: the guard breaks. That hit does full damage, and there is no attacking or blocking for 1.5 s.
- Struck without blocking, a weapon holder is not stunned. Bare hands are (0.4 s).
- Attributes on the character tell every client: `Blocking`, and `Guard` = "kind|seq" (`parry`, `blockHit`, `guardBreak`, `hurt`).

## The twelve ways

| Type | Block | Held | A blow that meets it | Through | Guard cost | Parry window | Pushes back |
|---|---|---|---|---|---|---|---|
| Sword | Parry | blade slanted across the face | knocked aside, up and to the right | 20% | 25 | 0.25 s | no |
| Katana | Deflect | hands high, blade across the shoulder | slides off along the blade | 20% | 25 | 0.35 s (widest) | no |
| Daggers | Cross Guard | blades crossed | caught in the cross | 25% | 20 | 0.25 s | no |
| Gauntlets | Iron Guard | both fists before the face | breaks on the fists | 15% | 22 | 0.2 s | no |
| Axe | Haft Shove | haft held out in both hands | shoved away | 20% | 25 | 0.2 s | 30 |
| Scythe | Reaper's Hook | upright in front, crescent at the top | hooked and swept aside | 20% | 25 | 0.2 s | 18 |
| Spear | Whirling Guard | spun like a wheel | thrown off the rim | 15% | 22 | 0.2 s | no |
| Warhammer | Stand Fast | head planted on the floor | shakes the ground | 5% | 30 | 0.15 s | 35 |
| Greatsword | Bulwark | flat of the blade, left hand behind it | stopped dead, a wall | 5% | 20 | 0.15 s | no |
| Staff | Ward | staff upright | stopped by rings of light | 15% | 25 | 0.2 s | no |
| Book | Page Ward | open book, pages circling | the pages close up | 25% | 22 | 0.2 s | no |
| Bow | Wind Guard | bow across the body | the wind parts round it | 40% | 25 | 0.2 s | no |

A parry draws the same effect larger. The colour is the weapon's own.

## Checks
- Weapon against body and floor, measured in play with the block held: no overlap for one weapon of each type with an outline (Sedna's harpoon touches the floor by 0.1 stud in a few frames).
- First person: the weapon stays in the lower part of the screen, and the lights are smaller and further out there, or they would cover the view.
- Live enemy test: the Counter dummy in the training yard strikes every 6 s.

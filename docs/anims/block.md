# Weapon blocks (R6)

Hold the right mouse button (gamepad L2) to block with the weapon in hand. Bare hands: [fists.md](fists.md).

Numbers: `src/shared/WeaponBlocks.luau`. Pose: `swordBlock` in `Shared.SwordClips`, from a real guard motion ([soulsword.md](soulsword.md)). Effects: `src/client/WeaponFx/Blocks.luau`. Rules: `Weapons.takeHit`, called by the server's `Combat.enemyHit`.

## Rules
- The camera still turns while the button is held. F is an ability key (Q E R F) and never blocks.
- The server decides everything. The client only sends `Combat.Block(on)`.
- A blocked hit does the "through" share of its damage and costs guard, out of 100. Guard returns at 15 per second after 1.2 s without a blocked hit.
- A block raised just before the blow lands is a parry: no damage, no guard spent, and the attacker is thrown back at 45 studs/s. Tapping the key is no defence: the guard must be down for 0.5 s before it can parry again.
- No guard left: the guard breaks. That hit does full damage, and there is no attacking or blocking for 1.5 s.
- Struck without blocking, a weapon holder is not stunned. Bare hands are (0.4 s).
- Attributes on the character tell every client: `Blocking`, and `Guard` = "kind|seq" (`parry`, `blockHit`, `guardBreak`, `hurt`).

## The weapons

| Weapon | Block | Held | Through | Guard cost | Parry window | Pushes back |
|---|---|---|---|---|---|---|
| Sword | Kingsguard | one hand low in front, blade diagonal across the body to the left shoulder, left hand out for balance | 15% | 25 | 0.25 s | 6 studs/s |
| Staff | Hourglass Ward | both hands, staff high across the head | 10% | 25 | 0.2 s | 14 studs/s |

The weapon packs bring blocks of their own ([../WEAPON-PACKS.md](../WEAPON-PACKS.md)).

| Moment | Kingsguard | Hourglass Ward |
|---|---|---|
| Raised | the blades of five dead kings rise from the ground as a crown | a giant hourglass grows before the wielder, sand winds round it; it runs for 4 s, then turns over |
| Blow | the struck blade passes it on to the others | the sand leaps, the ring at the waist is thrown wide |
| Parry | the blades lunge at the attacker, two souls fly out | the glass turns over |
| Guard broken | the blades topple and their souls leave | the glass breaks into shards, the sand falls |

In first person both are smaller, lower and clearer, so that the enemy stays in view. Everything is made of the uploaded pieces of the weapons, so nothing depends on the EditableImage setting.

## Checks
- `WeaponGuard.spec`: the block pose stays clear of the body, also with the legs in the walk, and is diagonal.
- Filmed in play, standing and walking: no contact with the body.
- Live enemy test: the Counter dummy in the training yard strikes every 6 s.

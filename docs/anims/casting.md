# Casting by weapon (R6)

How each kind of weapon calls an ability. Every ability shares these moves, so a new ability gets them for free. Data: `Shared.Abilities.Casting`; played by `Client.AbilityFx.Body` over whatever the body does. Damage never depends on the weapon, and no number is further than 15% from bare hands (`Casting.LIMIT`, checked by the spec).

## The four moves
| Move | Used by | Waits |
|---|---|---|
| `draw` | an ability that stays in hand (`Move.ready`) | until it is thrown, lobbed or put away |
| `throw` | left mouse button | no |
| `lob` | right mouse button | no |
| `raise` | an ability placed while held (`Move.channel`, `Move.place`), after `draw` when it also has `ready`; the rest of the clip pulls it down | until the attack button (or the key, without `ready`) comes up |

An ability with none of these plays its own move from `Shared.Abilities.Moves`.

## The weapons
| Weapon | Take out | Throw | Lob | Raise | Feel |
|---|---|---|---|---|---|
| Fists | fire gathers over the open palm | full turn, the arm whips over | hop, both arms over the head | one palm up, then pulled down | out first |
| Sword (Katana, Daggers) | fire runs up the blade | a cut flings it off the point | upward cut with a hop | point to the sky, then a chop | throws 12% faster |
| Greatsword (Axe, Warhammer, Scythe) | point into the ground, fire comes up around it | wide heave from the hip | heave from below, both hands | both hands lift the blade, then drive it down | 8% slower throw, 14% wider blast |
| Spear | fire sits on the point | thrust | hurled over the shoulder | point up, then the butt goes down | 15% faster, 12% narrower, a small ball passes through one enemy (a full one bursts on the first) |
| Staff | fire circles the head | the staff points | the head draws an arc | staff up, then the head sweeps down | aims 15% further |
| Book | the book floats and its pages turn, fire floats beside the reader | the free hand sends it | the free hand waves it over | the free hand conducts | aims 8% further |

Bows and gauntlets cast by hand.

## The dive (one set for everybody, `Casting.DIVE`)
- `rise`: legs together, arms swept back, 0.32 s up. Waits at the top, seen through the own eyes, while the look moves the landing circle. A click sends the body down.
- `fall`: tips over and falls head first as a meteor, arms back, still first person, fire at the edges of the view. Waits until the ground.
- `land`: one knee and one fist down, then up again.

Place and speed come from `Casting.divePlace` and `Casting.diveStep` (one speed until the ground, never slower), the same for the client that steers and the server that follows. The circle on the ground shows where it lands.

## Rules
- Legs keep their stride: walking, jumping and dashing work while something is out. A swing, a dodge or a new cast takes over at once.
- A held pose breathes.
- High or low: a ball that is thrown sits high and grows large (Ember Bolt, to 5.4 studs across). A ball that is thrown up into the sky (Kiln of the Sky) is held low by the hip, for every weapon, and swung up underhand (`Casting` low poses, `low` in `Forge.take`).
- A growing ball draws its energy from the place around it: glowing drops from the ground and the air, swirls of flame, dust. No string to the hand.
- The ball belongs to one ability (`Forge.out(caster, name)`): the server's word about the last one may arrive when the next is already in hand.
- An ability that is held or placed is driven with the mouse: the key only takes it out and puts it away, so every finger stays free to move.
- The mouse buttons belong to the ability until it is thrown or put away; the weapon works right after.
- The aim follows the mouse.
- A landing or aiming circle is drawn the whole time it can be used. `Kit.part` starts invisible: set `Transparency`.

# Golden Repair

A two-handed axe of white porcelain, painted in cobalt, that has been broken and mended with gold so often that the
gold now holds it together by itself. **Every hit breaks it.** The porcelain head bursts on the enemy and its shards
fly on through the body, while the gold seams stay on the haft as a bare golden axe. Then the gold calls the shards
home: they come back the way they went, through the enemy a second time, and close the head again. A blow that hits
nothing leaves the axe whole.

Before release: the outline follows a splash picture of another game (see `docs/CREDITS.md`) and has to be looked at
again.

## Look
- **Silhouette:** one great crescent whose two horns curl in like the handles of a vase, a small hooked crescent
  behind it, and a round neck ring. One corner of the edge is missing and has been replaced by a solid piece of gold.
- **Three colours:** porcelain white, cobalt blue, gold. Only the gold gives light, and it covers less than a tenth.
- **Pieces:** haft (cobalt glaze, gold fittings), seam (the golden lattice of the head), eleven porcelain shards that lie
  in the lattice. The shards are real pieces of the model, so the break shows the axe itself, not a picture of it.

## The combo
Five blows, slow and heavy, both hands on the haft. Each blow has a cut and a pull: the body follows the axe through,
then leans back against it, and the shards come home on that pull.

| Click | Move | Blade cuts | Shards on a hit | Next blow from | Source clips |
|---|---|---|---|---|---|
| 1 | Chip | high right to low left | three shards leave in a flat fan | low left | ual2 `TreeChopping_Loop`, cut on the full swing; tail of m2m `sword-regular-c` |
| 2 | Flake | low left to high right | five shards go up and drop back | high right | m2m `sword-regular-c`, `sword-regular-b`, ual2 `TreeChopping_Loop` |
| 3 | Crackle | round, waist high | all eleven leave as a turning crescent on gold | right hip | m2m `sword-regular-c`, at four speeds |
| 4 | Break | overhead into the ground | the head breaks on the ground and runs forward | ground, leaning back | Kimodo `s11_02` (made with Kimodo), ual2 `TreeChopping_Loop` |
| 5 | Mend | planted, then torn back | the summon | shoulder | Kimodo `s11_02`, a held pose, ual2 `TreeChopping_Loop` |

The one-handed sword clips are held with both hands here: the left hand is put on the haft by `motion.py` (`"hands": 2`).
Dawnbreaker and Heaven's Harp use parts of the same files at other speeds.

Full charge (blow 5), "Golden Repair":

| Seconds after the hit | What happens |
|---|---|
| 0.00 | The axe goes into the ground, the head is gone but for its gold. |
| 0.05 to 0.45 | Curved plates of a great vase leave the axe and rise round the target, foot first, then belly, then neck, and leave gaps. The target is held still. |
| 0.45 to 0.80 | Gold runs up through the gaps from the foot to the neck. |
| 0.80 to 1.10 | The gold draws the plates shut round the target while the wielder leans back and tears the axe out. |
| 1.10 | The vase bursts along all its seams: the damage falls. The plates fly a short way out and stop in the air. |
| 1.30 to 1.72 | Gold pulls every plate through the target, small and smaller, into the lattice of the axe. |
| 1.72 | The head is whole. |

## Block: Whole Vessel
Right mouse sets the front half of the same vase before the wielder: foot, belly and neck, painted, with open gold
seams. A blow against it knocks one plate loose and gold draws it back in. A blow stopped at the right moment throws
all plates out at the attacker and calls them back. A broken guard leaves the plates on the ground, where they fade.

## Draw and put away
- **First time (1.5 s):** a plain white axe falls in front of the wielder and breaks. Gold wells up between the shards,
  rises in three streams round the body and lifts them, the lattice grows out of the haft, the shards set into it from
  the ring to the edge, and the cobalt painting comes up under the glaze as the last one closes.
- **Later (0.4 s):** the head comes over the shoulder open and shuts with a click.
- **On the back:** whole, quiet, the gold without light.

## Worn
A slow light runs through the seams from the ring to the edge, as if the gold were still liquid. Three crumbs of
porcelain float beside the edge and never quite find their place. On the wielder's right forearm lies a mended crack
of gold.

## How it is made
- **Model:** `art/goldenrepair/build.py` (axe: haft, seam, eleven shards) and `effects.py` (crumbs, vase plates and seams,
  the glaze and gold strips of a swing), both run by Blender without a window; baked to one set of pictures each.
- **Motion:** `clips.json` lists the source rows, `motion.py` turns them into `Motion.luau`; then
  `lune run scripts/style_solve GoldenRepair` and `lune run scripts/guard_bake GoldenRepair`. Draw, put away and stance
  are in `design.luau`.
- **Effects:** `Shards.luau` moves pieces, `Body.luau` holds the shards of the axe itself, `Wave.luau` bends the swing
  strips along the real way of the blade, `Vase.luau` is the summon.

## Sound
Deep game swings, real pottery and plates for the shards, and a reversed whoosh with a click for the gold that calls
them home. Ids in `Sounds.luau`, origins in `docs/CREDITS.md`.

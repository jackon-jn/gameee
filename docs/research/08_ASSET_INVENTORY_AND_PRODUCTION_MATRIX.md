# 08 Asset inventory and production matrix

Scope: every asset the rebuild (docs/design/REBUILD_PLAN.md §3) needs, with the route that builds it. Written 2026-12-15. All numbers are **estimates** set before any module exists; they are budgets to build against, not measurements. Routes A-J are defined in docs/design/PROPOSED_ASSET_ROUTER.md. Material slots are the master materials in docs/design/PROPOSED_MATERIAL_AND_TEXTURE_STRATEGY.md.

## How to read the table

- **Count** = distinct meshes to author (variants included). Placements are many times higher and cost nothing extra; they are made by `tools/world` Luau.
- **Class**: hero (one-off, seen up close, may use baked maps and 0-1 UVs), kit (parametric module, tiles on shared materials, world-scale UVs), filler (repeated prop or foliage, cheap).
- **Size** = width x depth x height in studs of the largest variant (1 Blender unit = 1 stud; character about 5.5 studs tall). Door openings 6 x 9, walk speed 16 studs/s.
- **Tri budget** = per mesh, soft limit. Hard limit is 20,000 per mesh (06); soft limit 8,000 (art/lib/common.py `SOFT_TRIS`, REBUILD_PLAN §5).
- **Priority**: P0 = blockout-critical (the greybox cannot be replaced without it: hub centre, spine to the gate, first roofs and walls), P1 = needed for the hub to read as finished, P2 = Week-1 meadows, P3 = far landmarks and polish.
- Zones: Hub, Meadows (Central Meadows incl. farm, standing stones, grove), Camp (hunter camp), Arena (boss arena), Far (skyline).

## Stone modules (ivory carved stone, hub architecture)

| Asset | Zone | Count | Class | Size (studs) | Tris | Slots | Route | Pri |
|---|---|---|---|---|---|---|---|---|
| Wall segment (plain, 4/8/16 wide) | Hub | 3 | kit | 8x2x12 | 900 | M_IvoryStone, M_CarvedStone | B | P0 |
| Wall segment with window | Hub | 3 | kit | 8x2x12 | 1400 | M_IvoryStone, M_CarvedStone | B | P0 |
| Wall corner (outer, inner) | Hub | 2 | kit | 4x4x12 | 700 | M_IvoryStone | B | P0 |
| Pillar (square, buttress) | Hub | 3 | kit | 4x4x12 | 600 | M_IvoryStone | B | P0 |
| Column (plain, fluted, gazebo capital) | Hub | 3 | kit | 3x3x14 | 1500 | M_IvoryStone, M_AntiqueGold (capital) | B | P0 |
| Arch (gate 12 span, door 6, gazebo crossed) | Hub | 4 | kit | 12x3x14 | 2500 | M_IvoryStone, M_CarvedStone | B | P0 |
| Window frame (rect, arched, round, tall) | Hub | 4 | kit | 4x1x6 | 500 | M_CarvedStone | B | P1 |
| Door frame (single, double, arched) | Hub | 3 | kit | 6x1.5x10 | 800 | M_CarvedStone | B | P0 |
| Cornice (straight, in-corner, out-corner) | Hub | 3 | kit | 8x2x1.5 | 500 | M_CarvedStone | B | P1 |
| Plinth / base course (straight, corner, step) | Hub | 3 | kit | 8x2x2 | 400 | M_WeatheredStone | B | P0 |
| Balustrade (post, rail, corner) | Hub | 3 | kit | 4x1x4 | 700 | M_CarvedStone | B | P1 |
| Stairs (straight, wide, curved dais) | Hub | 3 | kit | 8x6x6 | 800 | M_IvoryStone | B | P0 |
| Gazebo base (3-step round dais, r 13) | Hub | 1 | hero | 26x26x3 | 3000 | M_IvoryStone, M_CarvedStone | B+H | P0 |
| Carved trim (frieze, rune band, moulding) | Hub | 6 | kit | 8x0.6x1 | 600 | M_CarvedStone | B+J | P1 |

## Timber modules (dark timber, half-timber houses)

| Asset | Zone | Count | Class | Size | Tris | Slots | Route | Pri |
|---|---|---|---|---|---|---|---|---|
| Beam (horizontal, tie, rafter) | Hub | 3 | kit | 8x0.8x0.8 | 300 | M_DarkTimber | B | P0 |
| Post (plain, carved, corner) | Hub | 3 | kit | 1.2x1.2x12 | 400 | M_DarkTimber | B | P0 |
| Brace (diagonal, curved) | Hub | 2 | kit | 4x0.8x4 | 250 | M_DarkTimber | B | P1 |
| Frame (timber wall bay with plaster infill) | Hub | 3 | kit | 8x0.6x12 | 900 | M_DarkTimber, M_PlasterWall | B | P0 |
| Plaster panel | Hub | 2 | kit | 8x0.5x12 | 200 | M_PlasterWall | B | P0 |
| Balcony (floor + brackets) | Hub | 2 | kit | 8x4x1 | 900 | M_DarkTimber | B | P1 |
| Railing (straight, corner, stair) | Hub | 3 | kit | 4x0.4x3.5 | 500 | M_DarkTimber | B | P1 |
| Sign frame (hanging bracket + board) | Hub | 4 | kit | 4x0.5x3 | 600 | M_DarkTimber, M_Iron | B | P1 |

## Roof modules

| Asset | Zone | Count | Class | Size | Tris | Slots | Route | Pri |
|---|---|---|---|---|---|---|---|---|
| Roof run, blue/slate tile (plain, hip end, valley) | Hub | 3 | kit | 8x8x5 | 1800 | M_BlueRoofTiles / M_SlateRoof | B | P0 |
| Roof run, terracotta tile (plain, hip end, valley) | Hub, Farm | 3 | kit | 8x8x5 | 1800 | M_TerracottaRoof | B | P1 |
| Ridge cap (straight, end, T) | Hub | 3 | kit | 8x1.5x1 | 300 | roof slot of the run | B | P0 |
| Roof corner / hip (inner, outer) | Hub | 2 | kit | 8x8x5 | 1200 | roof slot | B | P0 |
| Dormer | Hub | 2 | kit | 6x6x6 | 1500 | roof slot, M_DarkTimber | B | P1 |
| Chimney (square, round) | Hub | 2 | kit | 3x3x8 | 500 | M_WeatheredStone | B | P1 |
| Fascia / eave (straight, corner) | Hub | 2 | kit | 8x0.6x1 | 250 | M_DarkTimber | B | P1 |

## Royal and magic

| Asset | Zone | Count | Class | Size | Tris | Slots | Route | Pri |
|---|---|---|---|---|---|---|---|---|
| Banner, World-Tree (hanging, pole) | Hub | 2 | kit | 4x0.3x10 | 800 | M_RoyalBlueFabric, M_AntiqueGold | A | P0 |
| Emblem / crest plaque (tree, book) | Hub | 3 | kit | 3x0.5x3 | 700 | M_AntiqueGold, M_CarvedStone | A+J | P1 |
| Rune frame (door, arch) | Hub | 2 | kit | 6x0.5x6 | 900 | M_CarvedStone, M_RuneEmissive | B | P1 |
| Gold ornament (finial, rosette, crossed-arch gold) | Hub | 6 | kit | 2x2x3 | 600 | M_AntiqueGold | A | P0 |
| Magic pedestal (grimoire, enchanting) | Hub | 2 | kit | 3x3x4 | 1200 | M_CarvedStone, M_MagicalCrystal | A | P0 |
| Spawn pad (rune circle, light pillar base) | Hub | 1 | kit | 6x6x0.6 | 800 | M_CarvedStone, M_RuneEmissive | A | P0 |
| Waystone (stone with rune face) | Camp, Arena | 1 | hero | 4x4x9 | 2500 | M_WeatheredStone, M_RuneEmissive | A+J | P1 |

## Hero assets

| Asset | Zone | Count | Class | Size | Tris | Slots | Route | Pri |
|---|---|---|---|---|---|---|---|---|
| NarratorBook (open, floating, `Hover`) | Hub | 1 | hero | 6x4x1 | 4000 | M_AncientPaper, M_AntiqueGold | I+J | P0 |
| WaystoneBook (grimoire on pedestal) | Hub | 1 | hero | 3x2x0.6 | 2500 | M_AncientPaper, M_RoyalBlueFabric, M_AntiqueGold | I+J | P0 |
| Anvil (`ForgeAnvil` top marked) | Hub | 1 | hero | 5x2.5x3 | 2500 | M_Iron | I+J | P1 |
| TrainingDummy (parts, rig added at assembly) | Hub | 1 | hero | 3x3x6 | 2000 | M_DarkTimber, M_Iron, M_RoyalBlueFabric | A | P1 |
| ArcheryTarget | Hub | 1 | hero | 4x1.5x5 | 1500 | M_DarkTimber, M_RoyalBlueFabric | A | P1 |
| Map kiosk | Hub | 1 | hero | 6x6x10 | 4000 | M_DarkTimber, M_CarvedStone, M_AntiqueGold | H | P0 |
| Quest board (`Readable`) | Hub | 1 | hero | 8x1x7 | 2500 | M_DarkTimber, M_AncientPaper | H | P1 |

## Environment

| Asset | Zone | Count | Class | Size | Tris | Slots | Route | Pri |
|---|---|---|---|---|---|---|---|---|
| Oak (variants) | Hub, Meadows | 4 | filler | 24x24x30 | 2500 | bark, leaf | A | P1 |
| Pine (variants) | Meadows | 3 | filler | 14x14x36 | 2000 | bark, leaf | A | P2 |
| Golden World-Tree style tree (avenue size) | Hub | 2 | filler | 30x30x40 | 3500 | bark, golden leaf | A | P1 |
| Bush (round, flowering, low) | Hub, Meadows | 3 | filler | 5x5x4 | 500 | leaf | A | P1 |
| Hedge section (straight, end, gap-arch) | Hub | 3 | kit | 8x3x4 | 600 | leaf | B | P0 |
| Rock (small, medium, large, mossy) | all | 6 | filler | 12x12x8 | 800 | M_WeatheredStone | A | P1 |
| Cliff module (face, corner, cap) | Hub, Meadows | 4 | kit | 16x12x16 | 2500 | M_WeatheredStone | A | P1 |
| Flower patch | Hub, Meadows | 4 | filler | 3x3x1.5 | 300 | petal cards | A | P2 |
| Grass clump | Meadows | 3 | filler | 3x3x2 | 200 | leaf cards | A | P2 |
| Fence (section, post, gate) | Hub, Camp, Farm | 3 | kit | 8x0.6x4 | 300 | M_DarkTimber | B | P1 |
| Lantern (post, hanging, brazier) | Hub | 3 | filler | 1.5x1.5x8 | 600 | M_Iron, glow | A | P0 |
| Barrel | Hub, Camp | 2 | filler | 2.5x2.5x3 | 250 | M_DarkTimber, M_Iron | A or G | P2 |
| Crate (small, large, stack) | Hub, Camp | 3 | filler | 3x3x3 | 200 | M_DarkTimber | A or G | P2 |
| Tent (hunter, big) | Camp | 3 | filler | 10x10x7 | 800 | canvas, M_DarkTimber | A | P2 |
| Campfire (logs + stones) | Camp | 1 | filler | 4x4x1.5 | 500 | M_DarkTimber, M_WeatheredStone | A | P2 |
| Market stall (`MarketStall`), signpost, tables | Hub, Meadows | 5 | filler | 8x5x8 | 900 | M_DarkTimber, M_BlueRoofTiles cloth | H | P1 |
| Arena ruins (wall, broken arch, column, floor ring) | Arena | 6 | kit | 16x4x14 | 2500 | M_WeatheredStone | B | P2 |
| Bridge (hub bridge, broken castle bridge) | Hub, Meadows | 2 | hero | 40x12x10 | 6000 | M_IvoryStone, M_CarvedStone | B+H | P0 |
| Mill wheel, farmhouse extras | Farm | 2 | hero | 14x4x14 | 3000 | M_DarkTimber, M_Iron | A | P2 |
| Crystal cluster, ore node | Meadows | 5 | filler | 6x6x8 | 600 | M_MagicalCrystal, M_WeatheredStone | A | P2 |
| Standing stone (rune) | Meadows | 3 | filler | 4x3x10 | 700 | M_WeatheredStone, M_RuneEmissive | A | P2 |
| Gate tower (`LightningRod`), watchtower ruin | Hub, Meadows | 2 | hero | 16x16x40 | 8000 | M_IvoryStone, M_WeatheredStone | H | P1 |

## Far landmarks (`Skyline`, Persistent; each part under 20k tris, split by hand)

| Asset | Zone | Count | Class | Size | Tris | Slots | Route | Pri |
|---|---|---|---|---|---|---|---|---|
| Volcano (cone, crater rim, lava channels) | Far | 4 | hero | 600x600x500 | 12000 | M_WeatheredStone, lava (Neon) | A | P3 |
| Castle on cliff (towers, curtain wall, keep) | Far | 6 | hero | 300x150x200 | 15000 | M_IvoryStone, roof slots | H | P3 |
| Waterfall (sheet mesh; beams and particles are VFX) | Far | 1 | filler | 40x10x300 | 1000 | water (plain Material) | A | P3 |
| Book Tower (near landmark, ~170 tall, statues, warm door) | Hub edge | 8 | hero | 60x60x170 | 12000 | M_IvoryStone, M_CarvedStone, M_AntiqueGold | H | P1 |
| World Tree (trunk, roots, canopy parts) | Far | 5 | hero | 200x200x400 | 15000 | bark, golden leaf | A | P3 |
| Floating ruins (islands, arch, tower) | Far | 6 | filler | 60x60x40 | 4000 | M_WeatheredStone | A | P3 |

## Totals and what they mean

Sum of the Count column: **209 distinct meshes (estimate, 71 table rows)**. About 47 percent (99 of 209) are B (parametric) outputs and 75 more are A (procedural one-offs), so the work is a small set of module functions with many parameter sets, not 200 hand models. The stone, timber and roof families are all P0 or P1 and unlock the hub. Hero assets are where baked maps (route J) are spent; plan for 20 baked sets at most.

Tags the code reads (docs/MVP-SPEC.md) that land on these assets: `Waystone`, `Hover` (book), `Pulse` (rune pads), `ForgeAnvil` (anvil top), `TrainingDummy`+`Enemy`, `FinestPlinth` (plinths by the forge: stone pedestal variant of the plinth module), `Readable` (quest board, book tower door), `NightGlow` (window glass and lantern glow are their own meshes, one per material), `Skyline` (far landmarks), `LightningRod` (gate tower tip), `MarketStall`, `Bouncy` (tavern awning), `Zipline`/`Updraft` (watchtower), `BigBell` (guild hall), `HiddenRune` (standing stones, rune frames). The factory never writes tags; the assemble step does (architecture, step 16-17).

## Not verified

- All sizes, counts and tri budgets above are estimates.
- Whether 20,000 triangles is enforced for in-experience MeshParts or only for avatar items (06 §5, open question 5).
- Whether the arena and bridge need a collision proxy beyond mesh `CollisionFidelity`: decided in the standard (PROPOSED_MODELING_STANDARD.md), unproven until a Studio test.

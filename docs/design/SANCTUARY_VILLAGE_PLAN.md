# Sanctuary Village: plan, style contract and checks (2026-12-16)

The Spawn Hub becomes a large hillside castle-town ("Sanctuary Village"), replacing the flat plaza hub. The full reference descriptions live outside the repo (owner's private notes). This file is the working contract for the build.

## 1. Style contract

This section merges every direction the owner gave, 2026-12-09 to 2026-12-16.

- **Mood:** cozy dark high fantasy, set in golden hour.
  - Weathered stone, tarnished gold, carved dark timber.
  - Warm lit windows and lanterns against cool haze.
  - Elden Ring is a mood bar only. Never use its names, layouts or assets.
- **Shapes:** stylized, chunky, readable silhouettes, with real surface detail on top. Not flat low-poly, not photoreal geometry. Every module needs:
  - bevels on every visible edge;
  - stone courses and blocks with relief;
  - timber with braces and pegs;
  - small irregularities on long edges (sag, chipped corners);
  - weighted normals and a light displacement noise on stone.
  - Never a plain box or sphere as a final piece.
- **Surfaces:** CC0 photo-scanned PBR through MaterialVariants (the `Aev_*` set in MaterialService, via `tools/world/aev_materials.luau` suffixes), tinted by `Part.Color`.
- **Palette:**
  - Muted terrain: grass 118,114,72; rock 68,66,63; dark mirror water.
  - Gold and rune cyan only as accents.
  - Bloodline crystals: crimson, cyan, emerald, violet, gold.
- **Density:** the hub keeps its 1,100² footprint and must feel full, never empty.
  - Many buildings, terraces, walls, props and plants.
  - Something to look at within every 30 studs of a path.
- **Flow:** every quarter is readable from the Village Common.
  - The Book Tower is the north landmark.
  - The roads leave south, east and west.
- **Assets:** our own Blender meshes only (1 Blender unit = 1 stud).
  - No Creator Store, no Studio AI meshes.
  - Each mesh has at most 20,000 tris; aim for 8,000 or fewer.
- **Week 1 is pure myth:** 0% cyber. The only exceptions are the 3-5 hidden `UnwrittenError` anomalies.
- **Things the owner rejected before:**
  - boxy flat pieces without bevels or ornament;
  - unclear routes;
  - long empty walks;
  - vines or roots floating off walls;
  - straight stake roots;
  - colours off the concept.

## 2. Layout and heights (north = -Z, hub ±550, meadow at Y 0 at the hub edge)

The village sits on the south foot of a mountain that rises north of the hub.

| Zone | Ground Y | Notes |
|---|---|---|
| Village Common, r ≤ 150 around (0,0) | 40 | Round cobblestone common, CenterSpawn gazebo, spawn pads. The book floats 105 above the floor (Y 145). |
| North forecourt z -118..-176 | 40 | Broad steps up to the Book Tower lobby (floor 56). |
| Book Tower | lobby 56 | Built into a rocky cliff that rises behind it, from z ≈ -330 to Y ≈ 240 at the hub's north edge, and continues as the mountain north of the hub. |
| NW / NE upper terraces | 48-64 | Retaining walls, stairs, terrace towers. The NE road (toward Solarian) stays at 18° or less and passes east of the cliff. |
| West (Artisan) quarter | 40-48 | Blacksmith terrace 48; Alchemy and Stable at 40. The west road falls to 0 at x -550. |
| East (Adventurer) quarter | 28-40 | Inn at 40; Guild Hall, portal and training yard stepped down. The east road falls to 0 at x 550. |
| South lower town | 40 → 0 | Terraced house rows on both sides of the south road, which falls continuously at about 6°. The pond sits low in the SE. |
| Stream | | Springs from the cliff foot on the east side and runs through the east quarter to the pond. Wooden footbridges where paths cross. |

- **Walking surfaces:** at most 18° everywhere a player or mount walks.
- **Terrace faces:** vertical retaining walls (meshes) with stairs or ramps through them.
- **No closed wall:** no ring wall and no wall closing the south or east.

Building footprints (studs) that the kit meshes match, so they can replace the current box buildings in place:

| Building | Footprint |
|---|---|
| Blacksmith | 88 × 72 |
| Alchemy shop | 68 × 60 |
| The Unwritten Inn | 74 × 64 |
| Guild Hall | 100 × 80 |
| Mount Stable | 66 × 48 |

- **Doors:** at least 18 × 22.
- **Halls and stairs:** at least 12 wide.
- **Interiors:** walkable on both floors.

## 3. Work split (wave 1 runs in parallel; each track owns only its files; nobody runs git)

| Track | Model | Owns | Output |
|---|---|---|---|
| A Hero kit | Opus | `tools/blender_build_kit.py` | CenterSpawn gazebo with 8 fluted columns, gold dome arches, and the Narrator's Book with rune rings and pages; Book Tower entrance (Gothic arch in the cliff, 2 knight statues, leaderboard tablets, 4 queue rune circles); 5-crystal Bloodline Shrine; Waystone Plaza set (floating tome pedestal, rune obelisks, braziers, Impossible Ledger) |
| B Village kit | Opus | `tools/blender_village_kit.py` | Blacksmith, Alchemy shop, Inn, Guild Hall, Stable, 4 townhouses, 2 terrace towers, retaining walls, stairs, fences, footbridge, shop and yard props, plus collision boxes JSON |
| C Nature and creatures | Opus | `tools/blender_biome_kit.py`, `tools/blender_creature_kit.py` | 4 biome hero trees (Sapling Tree Gen), boulder clusters, ruined arch, stone lantern, signpost, crystals, campfire, well house; Golem "Shard of Oryndal", 2 horses, spirit stag (static) |
| D Terrain contract | Fable | `src/shared/HubLayout.luau`, `tools/world/MapBuilder/WorldHeight.luau`, `src/shared/HubGround.spec.luau` | `HubLayout.groundY(x,z)`, terrace edge list, north mountain, stream, slope spec |
| E CC0 PBR | Sonnet | `tools/pbr/fetch_pbr.py`, `C:\dev\references\cc0\` | Missing sets: thatch, basalt, birch bark, bark roughness redo |

Then (lead, in Studio, one at a time):
1. Import and assemble the kits.
2. Rewrite the terrain over the hub rows.
3. Lift the hub content onto `groundY`.
4. Swap the box buildings for kit buildings, keeping every tagged part.
5. Dress the paths.
6. Re-snap the ring props.

Wave 2: Fable QA gate (section 4) with fixes until it passes.

## 4. Checks (a check that was not run counts as failed)

1. **Code:** StyLua, Selene and luau-lsp analyze are clean, and `lune run test` is green (including the new slope spec).
2. **Meshes:** the tri count of every mesh is printed, at most 20,000 each. Front, side and 45° renders are reviewed by the lead before import.
3. **Overlap:** no two anchored, visible, colliding parts intersect by more than 0.2 studs, except the pairs listed as allowed (decals on walls, embedded foundations).
4. **Grounding:** every model and loose part in `Map.SpawnHub` and the ring around it sits within 0.5 studs of terrain or of a supporting part. Raycasts run down from 4 points of its base.
5. **Walkability:** raycast walks from the spawn at (0, y, 0) along the roads to the 5 kingdom entrances (Dawn Meadow field waystone, Sylvana, Solarian, Noctis, Ashfall), at 4-stud steps.
   - The slope stays at 18° or less.
   - Head room is at least 12 for a mount.
   - There are no gaps.
6. **Gameplay tags:** the counts of every CollectionService tag in `Map.SpawnHub` are the same before and after, apart from intended changes.
7. **Playtest:** a playtest in Studio shows zero client errors in the console, and screenshots are taken from the Common, the south road and the north steps.

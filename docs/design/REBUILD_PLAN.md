# Aevrathos rebuild plan: Spawn Hub + Week-1 map from scratch

Owner: jackon-jn. Written 2026-12-15 after the research phases (docs/research/01-09). The user's call the same day: rebuild the whole map design and every model from scratch, keep the code; scope is the spawn hub plus the Week-1 region (Central Meadows, hunter camp, boss arena) with the far landmarks (book tower, volcano, castle with waterfall, world tree); other kingdoms only as far silhouettes behind lore barriers. Reference: the spawn concept image (kept outside the repo). Process: [blockout → 3 audits → synthesis → Fable Gate 1 → zone-by-zone art → Fable Gate 2].

## 1. What was wrong with the old map (the user's four complaints, 2026-12-15)

| Complaint | Cause found in the audit (02) | Fix in this plan |
|---|---|---|
| Models look cheap: boxy, no bevels or ornament | Kits are boxes with one bevel; 0 SurfaceAppearance, 0 MaterialVariant, ~700 SmoothPlastic parts; Limestone reads white | Parametric module library with mouldings, lathe columns, real roof courses, timber joinery (§5); PBR master materials as MaterialVariants (§6) |
| Unclear where to go | The hub grew in 6 passes; exits, landmarks and the first region do not line up | One readable spine: spawn plaza → north-east gate → bridge → meadows → camp → arena, each step framed by the next landmark (§3) |
| Too big and empty, long walks | 8192-stud continent, hub ~300 across, POIs 500+ studs apart | Hub 230 across; Week-1 play area ~900 × 1050; a point of interest every 120-200 studs (§3) |
| Mood and colour differ from the concept | Light grey walls, mixed old-game palettes, no fixed art bible | Art bible from the concept (PROPOSED_ART_BIBLE.md): ivory stone, dark timber, slate and terracotta roofs, royal blue cloth, antique gold, golden-hour grade |

## 2. Old map: archive, never delete

Before the first new part: save a place version, then move `Map.SpawnHub`, `Map.Wilds`, `Map.Week1_MythWorld` and the empty week folders into `ServerStorage.MapArchive.PreAevrathos_20261215`; copy the terrain of the play area into a `TerrainRegion` there; then clear the terrain the new map uses. Old kits in `ServerStorage.GameeeKit` stay where they are (nothing new references them).

## 3. Layout (north = world -Z, the concept camera looks north)

Heights: hub plateau at y = 20; river at y = 4; meadows roll between y = 10 and y = 40. Walk speed 16 studs/s.

### Spawn hub (centre at the origin; v2 = place version 225)

Coordinates are the ones in `tools/world/aev_layout.luau` (`L.POI`), the source of truth; this table is a summary. v2 shrank the flat plateau to `HUB_FLAT = 96` (v1 was 118 and read as a small hub on an empty plateau) and pulled every building in.

| Piece | Position (x, z) | Notes |
|---|---|---|
| Gazebo + Narrator book + grimoire waystone | (0, 0) | 8 ivory columns on a round dais, gold entablature and crossed arches, floating open book, grimoire on a pedestal (`Waystone` Hub, landing (0, 19)), 4 blue World-Tree banners |
| Spawn pads (6) | 3 × 2 grid at z = 25 and 34, south of the gazebo | every SpawnLocation faces north, so the first view is the gazebo with the book tower behind it (the concept's camera); `Frontier` FALLBACK_SPAWN is (0, 24, 19) |
| Plaza | r = 40 | cobble, braziers, hedge ring with gaps for five avenues (`L.AVENUES`) |
| Map kiosk | (0, 52) | on the south avenue, faces the plaza |
| South overlook | (0, 88) | balustrade over the south cliff, `PhotoSpot`, intro camera looking north; the whole cliff top is fenced (the drop is a long swim back) |
| West: Forge | (-60, 4) | open-fronted timber forge, `ForgeAnvil`, enchanting pedestal; Finest plinths 1-3 by its door |
| West: Potion shop | (-48, -42) | `MarketStall` |
| West: Quest board | (-36, 48) | `Readable` |
| East: Tavern | (58, -36) | terracotta roof, terrace, `MarketStall` |
| East: Guild hall | (70, 12) | biggest building, `Readable`, `BigBell` |
| East: Training yard | (42, 58) | fenced yard, 3 `TrainingDummy`, archery targets |
| Book Tower | (-14, -86) | right behind the gazebo on a raised terrace, as in the concept; door sealed for Week 1 (`FrontierSeal` + `Readable`) |
| North-east gate + bridge | gate (40, -94); bridge (46, -108) → (80, -196) | the one exit to the meadows; a waymark at the bridge end |

Walking distances from the spawn grid (v2, measured): kiosk 22, gate 130, bridge end 240 studs.

### Central Meadows (Week 1)

| POI | Position (x, z) | Role |
|---|---|---|
| River + bridge | z ≈ -110 to -196 | the threshold out of the hub |
| Riverside farm | (230, -240) | red-roof farmhouses and a mill wheel (concept's right side) |
| Hunter camp | (170, -380) | tents, campfire, racks, `Waystone` Camp, quest spot |
| Standing stones | (-160, -420) | rune circle, `HiddenRune` puzzle, `Waystone` Stones at (-120, -440) (v2: tag-driven, no code change) |
| Watchtower ruin | (-250, -610) | climbable, `PhotoSpot` toward the volcano |
| Crystal grove + ore | (300, -560) | crystal clusters, ore nodes |
| Boss arena | (60, -760) | ruined ring colosseum in a hollow, flat floor 120 across, `Waystone` Arena outside its gate (60, -640) |
| Broken castle bridge | (260, -920) | `FrontierSeal` "Coming Soon": the castle beyond is Week 2 |

Edges: walls of `FrontierSeal` parts on every side of the play box plus 4 sign seals where a road or view invites players out (v2); west forest under twilight fog, east cliffs, south the fenced hub cliff. Path: one dirt road with stone kerbs from the gate to the arena, signposts at every fork, landmarks always ahead (castle and waterfall straight on, world tree to the right, volcano to the left).

### Far landmarks (`Skyline`, Persistent)

Volcano (-1500, -1500) back-left · Book Tower near (above) · Castle on a cliff with a waterfall feeding the river (450, -1350) centre-right · World Tree with floating ruins (1400, -1300) far right · mountain ring of terrain 1200-2000 studs out, bluish by atmosphere.

## 4. Tags carried over (docs/MVP-SPEC.md)

Every tag the code reads keeps a home: IntroCamera ×3 (overlook), ForgeAnvil, MarketStall ×2+, TrainingDummy+Enemy ×3, FinestPlinth ×3, Waystone ×4, Readable, FrontierSeal, Skyline, NightGlow (windows, lamps), PhotoSpot ×3, AmbientLoop, Hover/Pulse (book, rune pads), WeatherCentre, LightningRod (gate tower), StarLanding ×4, HiddenRune ×7 + RuneDoor, Bouncy (tavern awning), Updraft + Zipline (watchtower), BigBell (guild hall). Giant and FogBridge/FogShrine are dropped from Week 1 (their systems stay idle with no tagged parts).

## 5. Asset Factory (art/factory)

Procedural first; no generative AI in the core path. One Python package run by Blender headless:

```
art/factory/
  lib/geo.py        profiles, sweeps (mouldings), lathe (columns, balusters), arches, roofs, timber, stone courses, ornament
  lib/mat.py        master material slots → preview colour + Roblox Material + MaterialVariant name
  lib/kit.py        Asset builder, checks (tris, UVs, non-manifold, pivot, bounds, snap), GLB export, renders, manifest
  modules/*.py      one file per module family; each module is a function of named parameters
  build.py          blender -b --python art/factory/build.py -- <set> → art/export/<set>.glb + renders + manifest
  manifest/<set>.json  committed: module, params, source hash, tris per mesh, materials, uploaded asset id
```

Rules: 1 unit = 1 stud; pivot at the base centre; footprint snaps to a 2-stud grid (walls 4-stud multiples); every visible edge bevelled 0.15-0.4; silhouettes need a base, body and cap; ornament is geometry where it changes the silhouette and texture where it does not; ≤ 8k triangles per mesh (20k hard); one mesh per material slot; box-projected world-scale UVs (1 UV = 8 studs) for tiling materials.

## 6. Materials

Master materials (the 11 in the directive) become **MaterialVariants** in MaterialService with tileable PBR maps, so every mesh, part and terrain patch shares them by name. Sources, in order: Roblox's own material generator in Studio (free, makes the variant in place) or CC0 maps (ambientCG, Poly Haven) uploaded as images. **Spike S1 passed (2026-12-15, Studio Play screenshots):** MaterialVariants made with Studio's `generate_material` (Aev_IvoryStone, 4 variants in `MaterialService.AssistantMaterials`, StudsPerTile 10) tile on Parts and on box-projected-UV MeshParts, and `Part.Color` tints them. No SurfaceAppearance fallback is needed for tiling materials. **Library built (place version 226):** 15 variants, listed with verdicts in PROPOSED_MATERIAL_GUIDE §10; `tools/world/aev_materials.luau` maps each mesh suffix to its material, variant and tint.

## 7. Order of work

1. Archive the old map (§2). 2. Terrain + greybox of §3 with every tag (tools/world/aev_greybox.luau). 3. Three audits in parallel, synthesis, fixes, Fable Gate 1. 4. Spike S1, material library. 5. Factory lib + module families (stone/architecture, timber/houses, roofs, gazebo + hero props, nature). 6. Zone by zone: hub (terrain+light → buildings → props+foliage → VFX/SFX), then meadows, then far landmarks. 7. QA scan, playtests, Fable Gate 2, PR (merge only on the user's word).

## 8. Tool notes learned while building v1-v2

- Run world tools as `require(game.ServerStorage.WorldTools.<name>:Clone())`: Studio caches a required module across execute_luau calls, so a plain require runs the old code after Rojo syncs an edit.
- Terrain written by `FillBlock` has its walkable surface about 2 studs above the block top; `aev_terrain` uses `LIFT = 2` so buildings stand on the ground rather than in it.
- Rebuild order: `T.clear(); T.box(1,3); T.box(4,6); T.box(7,9); T.outer()`, then `aev_greybox`.

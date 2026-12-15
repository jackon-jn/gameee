# 02 Existing project audit (before the map rebuild)

Purpose: list what exists so the rebuild in `docs/design/REBUILD_PLAN.md` replaces the map and every model without touching game logic. Written 2026-12-15 on branch `jackon-jn/asset-factory-research`. Line counts were measured with `wc -l` on this checkout (`*.luau`, `*.py`, `*.md`; `src/server/Packages` excluded unless stated). Live-place numbers were read in Studio by the lead, not by this audit.

## 1. Folder structure

| Folder | Lines | Contents |
|---|---|---|
| `src/shared` | 1067 | 10 modules + 7 `.spec.luau` files: `Forge`, `Frontier`, `Market`, `Mutations`, `Readables`, `Waystones`, `WorldClock`, `Net` (121), `RateLimiter` (44), `Loader` (40) |
| `src/server` | 1699 | `Main.server.luau` (7, the only server Script) + 11 system folders; `Packages/ProfileStore.luau` (2246, vendored, not counted) |
| `src/client` | 5328 | `Main.client.luau` (7), `Theme.luau` (135), `Sounds.luau` (93) + 18 system folders |
| `tools/world` | 13717 | 40 Luau scripts run by hand through Studio `execute_luau` (see section 4) |
| `art` | 7053 | `lib/common.py` (242), 16 kit `build.py` files (6749 total), `README.md`; `export/*.glb` (19 files), `renders/*.png` (~190 images) |
| `docs` | 1034 | `MVP-SPEC.md`, `design/REBUILD_PLAN.md`, `research/01,03,04,05,06` |

Server systems (lines): Waystones 440, Forge 260, TrainingYard 174, WorldClock 161, Frontier 159, Starfall 143, Secrets 103, FogPaths 101, Playground 74, Readables 57, Giant 20.
Client systems (lines): Ambience 1039, Forge 729, Waystones 394, Playground 369, Banners 305, Intro 270, Starfall 222, TrainingYard 215, Giant 219, Finest 202, PhotoSpot 184, Market 178, Secrets 167, Frontier 165, FogPaths 160, Soundscape 87, HubFx 83, Readables 105.

Game logic (`src/`) is about 8.1k lines; map-building tools and art scripts are about 20.8k lines. The map code is 2.5x the game code, and it is the part being replaced.

## 2. Rojo, tools, CI

- `default.project.json` (name `Gameeee`, `servePlaceIds` `[92802777016008]`): maps `src/shared` to `ReplicatedStorage.Shared`, `src/server` to `ServerScriptService.Server`, `src/client` to `StarterPlayer.StarterPlayerScripts.Client`, sets two `SoundService` properties. No `$ignoreUnknownInstances`, no `ServerStorage`.
- `gameee.local.project.json` (same place id): same three mappings, each with `$ignoreUnknownInstances: true`; adds `ServerStorage` with `$ignoreUnknownInstances: true` and `WorldTools` from `tools/world` (also ignore-unknown). So Rojo syncs only code and tools; the Workspace map, Lighting and the other ServerStorage folders are never in the project and are not overwritten or deleted by sync.
- `rokit.toml`: rojo 7.7.1, StyLua 2.6.0, luau-lsp 1.70.1, selene 0.32.0, lune 0.11.1.
- `.github/workflows/ci.yml`: runs on push to `main` and on pull requests; installs Rokit 1.2.0 and the pinned tools; steps `stylua --check src`, `selene src`, luau-lsp analyze (downloads `globalTypes.d.luau`, builds the sourcemap, ignores `src/server/Packages/**`), `lune run test`. CI never sees `tools/` or `art/` (only `src` is checked), so map scripts have no CI gate.
- Not in any project file: `ReplicatedStorage.Assets.ForgeDisplay` (read by `src/client/Systems/Forge/init.luau:455,694` and `Finest/init.luau:194`). It exists only in the place. Where it is created could not be confirmed from the repo (`docs/MVP-SPEC.md` mentions it; no script in `src` or `tools` creates it).

## 3. Systems and the world contract

Boot: `Main.server.luau` and `Main.client.luau` call `Loader.startAll({ Systems })`; each system exports an optional `start()`. Server and client folders share names where a feature has both halves (FogPaths, Forge, Frontier, Giant, Playground, Readables, Secrets, Starfall, TrainingYard, Waystones). Client-only: Ambience, Banners, Finest, HubFx, Intro, Market, PhotoSpot, Soundscape. Server-only: WorldClock.

### Tags the code reads (checked against `GetTagged`/`GetInstanceAddedSignal` in `src/`)

| Tag | Read by (system) | Evidence |
|---|---|---|
| `IntroCamera` | Intro (client) | `Intro/init.luau` |
| `ForgeAnvil` | Forge (server, client), Intro | `server/Forge/init.luau:12` |
| `FinestPlinth` | Forge (server), Finest (client) | `server/Forge/init.luau:28`, `client/Finest/init.luau:15` |
| `MarketStall` | Market (client) | `Market/init.luau` |
| `TrainingDummy` (+`Enemy`) | TrainingYard (server, client) | `server/TrainingYard/init.luau` |
| `Waystone` | Waystones (server, client), Frontier (server), Intro | `server/Waystones/init.luau` |
| `FrontierSeal` | Frontier (server, client) | `server/Frontier/init.luau` |
| `Readable` | Readables (server prompt, client page) | `server/Readables/init.luau:10` |
| `WeatherCentre` | WorldClock, Starfall (server), Ambience (client); first tagged instance, else world origin | `server/WorldClock/init.luau:53`, `server/Starfall/init.luau:24` |
| `LightningRod` | WorldClock (server) | `server/WorldClock/init.luau:10` |
| `StarLanding`, `StarShard` | Starfall (server, client), Waystones (server) | `server/Starfall/init.luau` |
| `NightGlow` | Ambience (client) | `Ambience/init.luau` |
| `Skyline` | Ambience/Skyline (client) | `Ambience/Skyline.luau:15` |
| `Hover`, `Pulse` | HubFx (client) | `HubFx/init.luau:58-59` |
| `PhotoSpot` | PhotoSpot (client) | `PhotoSpot/init.luau` |
| `AmbientLoop` | Soundscape (client) | `Soundscape/init.luau:9` |
| `HiddenRune`, `RuneDoor` | Secrets (server, client) | `server/Secrets/init.luau` |
| `BigBell` | Playground (server) | `server/Playground/init.luau:45` |
| `Bouncy`, `Zipline`, `Updraft` | Playground (client) | `client/Playground/init.luau:353-355` |
| `FogBridge`, `FogShrine` | FogPaths (server, client) | `server/FogPaths/init.luau` |
| `GiantHand`, `GiantHead`, `GiantEye` | Giant (client) | `client/Giant/init.luau:22-24,196` |
| `ElementSource` | nobody yet (reserved for Combat) | `docs/MVP-SPEC.md:15` |

Attribute detail per tag is in `docs/MVP-SPEC.md` lines 9-39. Workspace attributes the server writes (`CycleStart`, `Weather`, `WeatherEndsAt`, `NextWeather`, `NextWeatherAt`, `GiantStirAt`, `GiantStir`) carry no map dependency.

### Code that finds objects by path or name (rebuild risks)

`grep` over `src/` for `Map`, `SpawnHub`, `Wilds`, `workspace.X`, `FindFirstChild`, `WaitForChild`: **no code references `workspace.Map` or any Map sub-folder by path.** Remaining name or path lookups:

| File:line | Lookup | Risk for the rebuild |
|---|---|---|
| `src/client/Systems/Ambience/init.luau:213` | `Lighting:FindFirstChild("Grade")` | Lighting must keep a ColorCorrection named `Grade`, else the colour grade is skipped. Lighting is not in the archive plan, so low risk. |
| `src/client/Systems/Ambience/init.luau:221` | `ensure(workspace.Terrain, "Clouds")` | Terrain object; always exists. |
| `src/client/Systems/Ambience/Skyline.luau:241` | `model:FindFirstChild("Impostor")` | Child Folder inside each `Skyline` model; if absent the model itself is flattened (fine). |
| `src/client/Systems/Forge/init.luau:455,694`, `Finest/init.luau:194` | `ReplicatedStorage.Assets.ForgeDisplay` | Not in the map, not in Rojo; must survive. If missing, the forge result display silently has no template. |
| `src/client/Systems/Forge/init.luau:415` | `model:FindFirstChild("Blade", true)` | Inside `ForgeDisplay`, not the map. |
| Prompt and glow children: `PhotoPrompt` (PhotoSpot:22), `RidePrompt`, `UpdraftWisps` (Playground:226,254), `RuneGlow`, `RuneAura` (Secrets:35,84), `ShardGlow`, `WaystonePrompt` (server Waystones:352), `RingPrompt`, `ReadPrompt`, `FrontierSign`, `GiantEyeLight`, `FinestLabel` | children the systems create on tagged parts | Not map dependencies; each is made by the system at runtime. |
| `src/server/Systems/TrainingYard/init.luau:57` | `script.Parent:FindFirstChild("Combat")` | Optional Combat system (not ported); no map dependency. |
| `src/client/Systems/TrainingYard/init.luau:92-93` | `dummy:WaitForChild("Head"/"Humanoid", 10)` | A `TrainingDummy` model must keep a Humanoid and Head. |
| `src/client/Systems/Frontier/init.luau:116,135` | raycast with an Include filter of `workspace.Terrain` only | Frontier signs ground to terrain, not parts; seals need terrain under them. |
| `src/shared/Readables.luau:28` | text "cross the bridge north into the Wilds" | Story text; update if the layout changes (`Intro` hint also says "cross the bridge north"). |

Two behaviours need the new map to keep a rule rather than a name: `WeatherCentre` is optional (falls back to origin), and `Waystones` default landing is 8 studs in front of the stone unless `Landing` is set.

## 4. Asset pipeline as it exists

**Blender side (`art/`).** `art/lib/common.py` (242 lines) conventions: 1 Blender unit = 1 stud, Z up (GLB exporter writes Y up); asset origin at base centre; one mesh per material suffix named `<Asset>_<Suffix>`; box-projected UVs at world scale (`UV_STUDS = 8`, so 1 UV = 8 studs); limits `HARD_TRIS = 20000`, `SOFT_TRIS = 8000`; `PALETTE` of about 50 suffix to preview colour entries; `Asset` class with `box()` (cube + one bevel), `cyl()` (tapered cone), `ico()` (noise-jittered icosphere), `raw()`/`commit()`; `finish()` merges doubles, box-UVs, flat shading by default, one Principled BSDF colour per suffix; `check()` (tris, UVs, duplicate names, non-manifold warning); `export_glb()`; `render()` (Workbench preview). Worth keeping: stud scale, pivot, suffix naming, tri limits, `check()`, `export_glb`. Replaced by the plan's `art/factory/lib`: the primitive set (`box`/`cyl`/`ico` only; no sweep, lathe, arch or course helpers).

Kit folders, each with one `build.py` (lines): `town` 918, `props` 608 (+`run.sh`), `nature` 550, `backdrop` 543, `vistas_built` 463, `arena_kit` 456, `wilds_features` 424, `frontier_kit` 397, `vistas_wild` 376, `district_props` 364, `gazebo_kit` 345, `hub_landmarks` 306, `field_kit` 302, `wilds_props` 261, `hub_kit` 238, `plaza_centre` 198. Output is `art/export/<kit>.glb` (19 files incl. `libtest`, `uvtest`, `backdrop_near/far`). Each `build.py` hard-codes `sys.path.insert(0, r"C:\dev\gameee\art\lib")`. `art/README.md` maps suffix to Roblox material (for example Stone to Limestone, Roof to ClayRoofTiles) and says the Studio script sets `Material` and `Color`; the GLB carries only a preview colour.

**Path to Studio.** Blender `build.py` -> `art/export/<kit>.glb` -> manual upload as a Model asset (asset ids are recorded in commit messages and script comments, not in a manifest) -> imported into `ServerStorage.GameeeKitRaw` -> `tools/world/assemble_kit.luau` (503) builds `ServerStorage.GameeeKit`: one Model per asset, upright, pivot at base centre, material/colour/collision from the suffix -> `swap_*.luau` replace greybox parts with `GameeeKit` clones, keep every tagged part as an invisible binding part, and move the greybox to `ServerStorage.GreyboxBackup`.

**`tools/world` groups** (all run by hand in Edit mode; synced to `ServerStorage.WorldTools` by the local project):

| Group | Scripts |
|---|---|
| Kit assembly | `assemble_kit` |
| Swap greybox for kit | `swap_hub`, `swap_hub_landmarks`, `swap_landmarks`, `swap_town`, `swap_gazebo`, `swap_arena`, `swap_frontier`, `swap_bridge`, `swap_nature`, `swap_props`, `swap_wilds`, `swap_wilds_features`, `swap_wilds_rest` |
| Greybox / layout (Unwritten hub) | `unwritten_archive`, `unwritten_greybox` (1447), `unwritten_dress` (1070), `unwritten_match_refs`, `unwritten_refs_pass2`, `unwritten_south_*` (3), `dress_b4`, `passes` |
| Re-theme / concept match | `gazebo_retheme` (1112), `hub_concept_match`, `hub_green_hills` |
| Place scatter | `place_backdrop`, `place_groundcover`, `place_ridges`, `place_vistas`, `vista_upgrade` |
| Terrain / ground | `continent_terrain`, `ground_hub`, `roads`, `rune_ground` |
| QA | `qa_scan` (1102: coplanar faces, floating/sunk props, clearance, binding counts; fixes only move or archive) |

Convention worth keeping: every archive script moves instead of deleting, writes the old tags into an `ArchivedTags` attribute and strips the live tag (so no system finds archived parts), and asserts "already archived" to stay single-run (`unwritten_archive.luau`).

## 5. Measured state of the live place (read in Studio by the lead, 2026-12-15, place version 196 from `game.PlaceVersion` in Edit)

| Folder | Parts | MeshParts (unique) | SurfaceAppearance | Unions | Lights | Particle/beam/trail | Top materials |
|---|---|---|---|---|---|---|---|
| `Map.SpawnHub` | 2262 | 865 (197) | 0 | 0 | 52 | 23 | Wood 334, LeafyGrass 258, Slate 244, SmoothPlastic 225, Metal 221, WoodPlanks 217 |
| `Map.Wilds` | 2630 | 2194 (191) | 0 | n/a | 32 | 89 | LeafyGrass 573, Grass 560, Wood 312, Rock 171, SmoothPlastic 160, Slate 134 |
| `Map.Week1_MythWorld` | 425 | 41 (29) | 0 | n/a | 0 | 9 | SmoothPlastic 260, Neon 60, Limestone 27 |
| `Map.Week3_HybridConvergence`, `Map.Week4_UnwrittenRift` | empty | | | | | | |

- MaterialService: 0 MaterialVariants. Lighting: ClockTime 7.5, Brightness 2.5, children Sky, SunRays, Bloom, DepthOfField, ColorCorrection `Grade`, Atmosphere. StreamingEnabled true, min radius 64, target 1024.
- ServerStorage descendants: `GameeeKitRaw` 1062, `GameeeKit` 663, `GreyboxBackup` 4945, `MapArchive` 4230, `BlockoutArchive` 165, `YasuTreePack` 1094, `ParkedAreas` 66, `WorldTools` 41, about 25 empty `TerrainBackup_*` objects, `__Rojo_SessionLock`.
- The `WorldTools` count of 41 matches 40 scripts in `tools/world` plus the folder.

## 6. Why the models look primitive

Evidence, not opinion:

1. **No surface detail data.** 0 SurfaceAppearance and 0 MaterialVariant in the place; the mesh UVs only tile a built-in material. Every surface is a flat colour over a stock Roblox material.
2. **Primitive generator.** `common.py` offers `box()` with one bevel (`segments=1` by default), `cyl()`, `ico()`. Nothing builds a moulding profile, a lathed column, a real arch, a roof course or a joint.
3. **Flat shading.** `Asset.finish(shade_flat=True)` sets `use_smooth = False` on every face, so even rounded forms read faceted.
4. **Built-in materials only, mapped by suffix.** Stone maps to Limestone, which the lead observed renders near-white; the README table pairs suffix to one material and one colour.
5. **Cheap fillers.** SmoothPlastic is 225 parts in the hub and 260 in Week1 (plain flat colour); Wilds has 2194 MeshParts from only 191 unique meshes, so repetition is visible.
6. **Style mixing from repeated passes.** `git log -- tools/world` shows 30 commits on 2026-12-14 and 2026-12-15 only, 9 of them subject lines with "pass", "re-theme", "match" or "second": greybox, kit swap, Gate 1 fixes, dress passes 1-4, concept match, second concept match, gazebo re-theme, green hills, Gate 2 polish. Each pass restyled part of the hub, so greybox parts, old kit meshes and re-themed parts coexist.

What the renders show (`art/renders/`):
- `town_A.png` (the best kit): a two-storey timber house with a stone ground floor, dormers, shuttered windows and an arched door. It has real structure, but: window and door surrounds are thin stacked boxes, the roof is flat slabs with no tile or ridge-cap detail, there are no corbels beyond small brackets, wall faces are flat planes with no stone or plaster texture, and the walls are one flat tint.
- `gazebo_kit_overview.png`: columns are tapered with a few flutes and a gold cap, but the arch is a thin two-colour ring with a flat gold bar, no entablature or cornice profile, banner and grimoire are small flat plates; stone is a single mid grey.
- `hub_kit_overview.png`: the forge pavilion is a stacked-ring roof on bare posts (no joinery, braces or rafters), the chimney is a tall box with three bands, the anvil, barrel and rack are only a few primitives each.
- Across all three: bevels are uniform, no profile mouldings, no brick or stone courses, no ornament, no wear; the Workbench preview hides how the Roblox material finally looks.

## 7. Preservation and migration strategy

**Kept (do not edit in the rebuild):**
- All of `src/` (shared, server, client, Packages). The rebuild changes the world, not the code. `Readables.luau:28` and the Intro hint text may need a wording update if the exit direction changes; that is the only expected code touch.
- The tag and attribute contract (`docs/MVP-SPEC.md` lines 9-39) and the binding-part pattern: a tagged part stays as the contract even when a mesh replaces its look.
- The Rojo setup: `gameee.local.project.json` with `$ignoreUnknownInstances` and `ServerStorage.WorldTools` from `tools/world`.
- `art/lib/common.py` conventions (stud scale, pivot, suffix-per-mesh, UV scale, tri limits, `check`, `export_glb`) as the base the new `art/factory/lib` extends.
- The archive-not-delete convention and `qa_scan.luau` as the post-build gate.

**Archived (moved, never deleted):**
- Save a place version first (this audit's baseline is version 196).
- `Map.SpawnHub`, `Map.Wilds`, `Map.Week1_MythWorld` and the two empty week folders move to `ServerStorage.MapArchive.PreAevrathos_20261215`; strip their tags into `ArchivedTags` (as `unwritten_archive.luau` does) so no system reads archived parts.
- Terrain of the play area is copied into `TerrainRegion` inside that archive, then cleared where the new map uses it.
- `GameeeKit`, `GameeeKitRaw` and `GreyboxBackup` stay where they are (the plan says nothing new references them).

**Retired:** hand-edited re-theme scripts (`gazebo_retheme`, `hub_concept_match`, `hub_green_hills`, the `unwritten_*` set, `swap_*` for old kits) as tools; they stay in git history. New greybox and placement scripts replace them (`tools/world/aev_greybox.luau` in the plan). The 16 old kit `build.py` files are superseded by the factory modules but kept until the new set passes its gates.

**Risks:**

| Risk | What happens | Guard |
|---|---|---|
| Tag missing in the new map | Feature silently does nothing: no `ForgeAnvil` = no forge prompt; no `Waystone` = no travel; no `IntroCamera` = no intro; no `TrainingDummy` = no dummies; no `FrontierSeal` = regions unlocked; no `HiddenRune` = no secrets | Tag count check in `qa_scan`; REBUILD_PLAN section 4 tag list; test from a cold join |
| `Waystone` with `Hub = true` missing | No always-unlocked travel point | Exactly one hub stone in the greybox |
| `WeatherCentre` missing | Lightning and starfall use world origin; works but is not centred on the new hub | Tag one part |
| `Skyline` model not Persistent | Landmark disappears with StreamingEnabled (target 1024) | Set `ModelStreamingMode = Persistent` (MVP-SPEC line 22) |
| `ReplicatedStorage.Assets.ForgeDisplay` lost | Forge result shows nothing | Not in the map; do not touch; confirm after sync |
| `Lighting.Grade` removed | Colour grade skipped | Lighting is not archived |
| Sync wipes the new map | Rojo deletes unknown instances | Use `gameee.local.project.json` only (ignore-unknown on every mapped node); `default.project.json` has no such flags, so do not serve it into the live place. Not tested in this audit. |
| Code finds by path | None found for the map in `src/`; only the `Grade`, `Assets.ForgeDisplay` and `Impostor` name lookups in section 3 | Keep those names |
| Frontier signs need terrain | `Frontier` raycasts only against `Terrain` | Seals sit over terrain |
| Streaming (min 64, target 1024) | Far tagged parts are absent on the client until near | Persistent for Waystone models and Skyline; one POI every 120-200 studs per plan |

## Not verified

- Live-place numbers in section 5 were supplied by the lead; this audit did not open Studio.
- Where `ReplicatedStorage.Assets.ForgeDisplay` is created, and whether Rojo would remove it on sync, were not found in the repo.
- Kit asset ids and upload steps were read from comments and commit subjects only; no upload was run.
- `art/renders` images are Blender Workbench previews, not Roblox screenshots.
- The graph at `graphify-out/` was not used; it showed files from an older layout.

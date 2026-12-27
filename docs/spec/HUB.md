# Spawn Hub: tags and attributes placed by the builders

Built by `tools/world/MapBuilder/HubAll.luau` (runs HubGround, HubLamps, HubCentre, HubBookTower, HubWest, HubEast, HubPlayground, HubSecrets) into `Workspace.Map.SpawnHub`. Folders: Streets, CenterSpawn, WorldMapKiosk, BookTowerEntrance, WestDistrict, EastDistrict, Playground, Secrets. Run one module with `require(game.ServerStorage.WorldTools.MapBuilder:Clone())("HubWest")`; each clears its own folder first. Part counts (descendants): Streets 415, CenterSpawn 397, WorldMapKiosk 24, WestDistrict 744, EastDistrict 678, BookTowerEntrance 915, Playground 387, Secrets 138.

`src/shared/HubLayout.luau`: no key changed or added.

Tags and attributes (all anchored; the tag sits on the part named, or the Model where noted):

| Tag | Where | Attributes |
|---|---|---|
| IntroCamera (x3) | hidden markers, CenterSpawn | Step 1 to 3 |
| WeatherCentre | hidden marker (0,30,0) | none |
| StarLanding | plaza, forge yard, training yard, overlook | Label |
| Waystone | Hub waystone octagon (Model Persistent) | WaystoneId "Hub", Label, Hub true, Landing Vector3 |
| Hover | NarratorBook, Grimoire, drifting pages | HoverAmp, HoverPeriod, Spin, Hover true on two |
| Pulse | rune rings, pins, portals, crystals, wind ring | PulseLow, PulseHigh, PulsePeriod |
| AmbientLoop | braziers, stalls | Loop (FireLoop, CrowdLoop), Range |
| MapKiosk | tilted kiosk top | none |
| ElementSource | forge hearth Pyro 26, trough Hydro 16, rooftop Electro 30, tavern Pyro 20 | Element, Radius |
| LightningRod | Blacksmith rooftop tip | none |
| ForgeAnvil | anvil top, forge yard | none |
| FinestPlinth (x3) | forge yard | Place 1 to 3 |
| AlchemyCauldron | Potion Shop | none |
| MountStable, HitchingPost | stable yard strip, rail | MountStable: `Mount` (the stable's window) and `StoryQuest` (step 4); HitchingPost: none |
| HallOfFame (x2) | civic ledger pedestals | Slot 1, 2 |
| BulletinBoard | civic board | none |
| CookingHearth | Tavern hearth | none |
| Merchant | Guild Hall counter | MerchantId "Guild" |
| Readable | ForgeRack, Bulletin, QuestBoard, YardRack, WindShrine | Page |
| BloodlineShrine | altar | none |
| IslandPortal | portal plane (non-collidable) | none |
| TrainingDummy + Enemy (x3) | Models with Humanoid (MaxHealth 5000) and HumanoidRootPart PrimaryPart | middle one has Counter true |
| ArcheryTarget (x2) | outer plate | none |
| LoadoutStand, WindShrine | training yard | none |
| BookTowerPortal | portal plane (non-collidable) | none |
| BookTowerFloor | test-floor room floor | Floor 1 |
| SealedDoor (extra, no reader) | gold door | Sealed true |
| Leaderboard (x2) | Models, PrimaryPart `Face` | Board "Depth" (west), "Gold" (east) |
| DungeonQueuePad (x2) | discs | Slot 1, 2; MaxPlayers 4 |
| Skyline | Map.SpawnHub.LandmarkGreybox.TowerGreybox Model, Persistent (kit meshes in Kit, hidden greybox in Impostor), and its FarShaftLow, FarShaftMiddle and FarShaftHigh Models, Persistent (hidden pieces for the far copy only) | none |
| BigBell | Bell Model, PrimaryPart BellDome | none |
| Bouncy (x6) | stall awnings | Power 90 to 110 |
| Zipline (x2) | start handles | EndAt Vector3 |
| Updraft | non-collidable volume 10x54x10 | Power 60 |
| HiddenRune (x7) | rune stones | Index 1 to 7; GoldenHour true on 7 (cliff ledge) |
| RuneDoor (x2) | gold leaves, overlook east gate | none |
| FogBridge (x9) | invisible, non-collidable planks to the islet | RevealTransparency 0.4 (set on each plank; Model itself untagged) |
| FogShrine | candle on the islet | none |
| PhotoSpot (x2) | plaza dais, pond dock dais | Label |

Notes for C: tags with no reader yet are MapKiosk, BookTowerPortal, BookTowerFloor, Leaderboard, DungeonQueuePad, AlchemyCauldron, HitchingPost, HallOfFame, BulletinBoard, CookingHearth, BloodlineShrine, IslandPortal, Merchant, ArcheryTarget, LoadoutStand, WindShrine, SealedDoor. Training dummies need no setup. FogBridge planks are CanCollide false at build; the server turns collision on in Fog.

## Sculpted hero architecture (wave 2)

- Blender generator `tools/blender_build_kit.py` (groups gazebo, tower, kit) exports GLBs; each is uploaded as a group-owned Model and loaded into `ServerStorage.HubHeroRaw`, then assembled by `tools/world/MapBuilder/HubHeroKit.luau` into `ServerStorage.HubHeroKit` (one Model per asset, one MeshPart per material suffix). Builders place assets with `HubHeroKit.place`.
- Uploaded assets: HubHeroGazebo 75767607778148, HubHeroTower2 97252578626688, HubHeroKit 71935917313709.
- Centre gazebo: dais, 8 columns, crown, 2 arches, Narrator's Book and 3 rune rings are meshes. Each ring mesh carries the tag `RuneRing` and attribute `SpinSpeed` (deg/s, signed); the client spins them.
- Book Tower: facade piers, portal arch, open doors, guardians and braziers are meshes; the 32 x 45 portal opening and the stair stay clear of collision. The test room has an open east doorway.
- Buildings (`HubParts.building`): lancet window surrounds, corner buttresses, shingled gable roof mesh over the invisible collision wedges, and a kingdom banner pair at the door. Mount Stable has 4 rune-stag props.
- `HubSafeZone` (server; speed only, player fights are `Shared.Pvp`): WalkSpeed 24 inside the hub square (`HubLayout.HALF`), 16 outside.

## Sanctuary Village pass (2026-12-16)

- Ground: the hub sits on a hillside (village ground at world Y 40). Builders work at Y 0 and `VillageLift` raises each rebuilt section by its `SanctuaryLift`; `HubGround`, `HubLamps` and `HubTerraces` follow the built terrain. `src/shared/HubGround.spec.luau` checks every avenue, world road and route for an 18 degree slope limit.
- Book Tower: the cliff face is a band of sculpted crags (asset 139454875160537) around the tower, with braziers on a plinth in the forecourt.
- Bloodline Shrine: the hero altar mesh (scale 0.9) on a dark stone footing, 5 bloodline crystals in tinted Glass on its corner pads (tag `Pulse`), a hovering orb, and the hidden `BloodlineShrine` marker over the rune circle.
- Impossible Ledgers (`HubLayout.HALL_OF_FAME`, z = +-37 at the west avenue mouth): open stone book monuments with rune obelisks either side and a brazier on the plaza side; the hidden `HallOfFame` board (attribute `Slot`) floats over the pages.
- Stable yard: two warhorses (`CreatureHorseA`/`B`) drink at the trough; the four rune-stag statues stay. Every yard piece sits on the ground.
- Dawn Meadow Camp: a field waystone (`DawnCamp`) beside the south road's bend at (-70, 1180) with a campfire and a grazing spirit stag; the golem's southern loop passes within view. Every world waystone now uses the rune obelisk mesh; a hidden part keeps the `Waystone` tag. On its gold cap four gold claws hold a smoky, matte crystal with a slim warm heart, the stone's one light (2026-12-27; before, a white Neon ball). `MapBuilder("WorldWaystones", "Tops")` sets it on stones that already stand.
- Creature kit (`tools/blender_creature_kit.py`): Sentinel Knight 85055713906628 and Obsidian Drake 83178149316680, assembled into `ServerStorage.HubHeroKit` as `CreatureKnight*` and `CreatureDrake*`. Every mesh is under 10,000 triangles (largest 8,000); the whole knight is 61,788 and the drake 81,210. They have no rig or AI yet.
- Light village kit (#71): `VILLAGE_LIGHT=1` in `tools/blender_village_kit.py`, uploaded as VillageHousesLight 120785826982079 and VillageTerraceLight 132625007757081. `tools/world/swap_light_meshes.luau` with `SET = "village"` puts its meshes on the placed village parts, on the same parts in `Map.OpenWorld.KitDress` and on `ServerStorage.HubHeroKit` (done in place v751, 1,541 parts), or puts the old ones back; run it again after a rebuild from `ServerStorage.VillageKitRaw`, which holds the old meshes.
- Phone village kit (#148): `VILLAGE_LIGHT=2` builds the same pieces without modelled bevels (houses 104,626 -> 32,730 triangles, terraces 95,802 -> 29,088, props 7,814 -> 3,000, hub buildings 296,950 -> 124,718; same outlines, same colours). Uploaded as VillageHousesPhone 138564873857907, VillageTerracePhone 124291489371224, VillagePropsPhone 90738599311479 and VillageBuildingsPhone 75163095462032, with PlantsLight 114653795264344 for bushes and grass. `swap_light_meshes.luau` with `SET = "phone"` puts them on the placed parts (3,609 parts, place v779); `MODE = "Revert"` puts the light kit back. A full kit run rewrites `MapBuilder/VillageCollision.json`: restore that file from git.

## Matte stone pass (2026-12-17)

- No glowing or cyan rune texture on floors, kerbs, pads or trims. Walkway, plaza, pad and trim looks come from `src/shared/PBRMaterialRegistry.luau` (pure data, checked by its `.spec`): four `Pbr_` MaterialVariants on CC0 photo maps (see `docs/CREDITS.md`), eight hand-painted `Cap_` ones for the royal capital's buildings (`tools/pbr/paint_materials.py`), and the looks built on them.
  - `Flagstone` (Slate, old_stone_wall, 32 studs per tile): plaza, forecourt, yards, wall walks, gazebo deck, shop paving.
  - `Cobble` (mossy setts, 12 studs per tile): avenues, ramps, roads. `Kerb` (`Cap_CastleAshlar`, warm pale tint; the dark setts it had until 2026-12-28 read as black): the two curved bands round the plaza and the six spawn pads.
  - `DarkAshlar` (Granite, volcanic_rock_tiles): pad rings, obelisks, pedestals, the 36-stud disc inside the gazebo colonnade.
  - `InlayGold` (tarnished Metal008): thin carved lines only (pad cores, rune marks, door sigils, one 0.35-stud line down each kerb segment in `Streets.KerbInlay`, no collision, no shadow).
  - `InlayTeal` (matte Slate, never Neon): carved rune details on meshes and the gazebo rune rings.
  - `Firelight` (Neon, warm): the only look allowed to glow, for lantern cores. Braziers and torches keep their flame. Spirit flora, rift seals, portals and abyss crystals keep their own glow.
- Part-space tiling: every `Pbr_` variant uses `StudsPerTile` with the Organic pattern (Regular for ashlar), so curved kerbs and rings tile in world studs and never stretch along a curve.
- `tools/world/matte_stone.luau` (Edit, through Studio MCP) applies the registry to every Map area whose `Owner` is ours: it makes or retunes the variants in MaterialService and rebuilds `Streets.KerbInlay`. Each changed part keeps attribute `PbrOrig` (`Material|Variant|r,g,b`, its look before the pass) and `PbrLook` (its registry look). A second run retunes from the registry; `MODE = "Revert"` restores `PbrOrig`. Run it again after any MapBuilder or kit rebuild. To give a part a different look, clear its `PbrLook` first: the stored look wins.
- The MapBuilder looks (`aev_materials.luau`: `Paving`, `Cobble`, `Rune`; `Kit.apply` picks a rune part's look by name from `RUNE_PARTS`; `HubGround` lays the kerb inlays; `HubCentre` uses `DarkAshlar` for the deck disc and `Kerb` for spawn pads) read the same registry, so a rebuild in this place comes out matte without the tool. The `Pbr_` MaterialVariants live in this place's MaterialService: in a new place run `matte_stone` once after the build, or the parts fall back to the plain base materials.

## Royal capital pilot (2026-12-25, issue #173)

- Scope: the south gatehouse, the plaza and the west shop street up to the stable. Nothing else in the hub moves; the footprint stays 1,100 x 1,100.
- Layout data: `src/shared/CapitalLayout.luau` (blocks, spans over the street, walking lanes, arrival pads), checked by its `.spec`: no overlaps, lanes at least 12 studs wide, 8-stud doors with a free approach, and broken sightlines (from any lane point at most half of the street and 70% of the plaza is in one 113-degree look, a phone held sideways).
- Builder: `tools/world/MapBuilder/CapitalStreet.luau`, in `HubAll` just before `HillPlants`. `"dry"` only lists what stands in the lots; a plain run moves that to `ServerStorage.MapArchive.CapitalStreet` and builds; `"revert"` puts everything back. Things with a gameplay tag or a prompt are never moved, only listed.
- Arrival: nine `ArrivalPad` SpawnLocations in the gatehouse passage face north, through the arch (20 high, so its lintel frames the first view) to the Book Tower. The six gazebo pads are turned off (`OffForCapital`), not deleted. Server `Arrivals` hands the pads out in turn through `Player.RespawnLocation`, for joins and respawns.
- Signs: a two-armed signpost outside the gatehouse and a board on the 42-high market gate name the Forge and the Market. The west end of the street runs on to the west gate; the only big windmill stands in Millbrook. The bridge house leaves a 19-wide, 22-high way. Townsfolk walk their own nodes around the new buildings (`CivilianConfig.NODES`).
- First goal: while the "Find the Forge" hint shows (local player attribute `ForgeHint`, set by client `Intro`), `StoryQuest` hides its card and its light leads along the walking lanes to the forge (`CapitalLayout.ahead`), so a new player has one goal at a time.
- Enterable in the pilot: the potion shop, the blacksmith and the inn, which stand already. The seven new street houses stay closed.
- Look: every block is a model of the capital kit (`art/capital/*.py`, headless Blender; collision boxes in `CapitalCollision.json`) in the painted `Cap_` materials. In a new place: upload `art/export/capital_{gates,houses,props}.glb`, put them in `ServerStorage.CapitalKitRaw.<gates|houses|props>`, run `CapitalStreet` with `"assemble"` once, then plain. Houses carry a picture sign and a lantern by the door; street lamps, gates and the bridge light the ground at night.
- State: the layout passed its gate on 2026-12-25; the models replace the greybox. Still open: a cut list for the old houses, grove and terraces: the finished hub has to fit 500k triangles on a phone.

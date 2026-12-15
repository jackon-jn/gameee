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
| MountStable, HitchingPost | stable yard strip, rail | none |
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
| Skyline | TowerShaft Model, Persistent | none |
| BigBell | Bell Model, PrimaryPart BellDome | none |
| Bouncy (x6) | stall awnings | Power 90 to 110 |
| Zipline (x2) | start handles | EndAt Vector3 |
| Updraft | non-collidable volume 10x54x10 | Power 60 |
| HiddenRune (x7) | rune stones | Index 1 to 7; GoldenHour true on 7 (cliff ledge) |
| RuneDoor (x2) | gold leaves, overlook east gate | none |
| FogBridge (x9) | invisible, non-collidable planks to the islet | RevealTransparency 0.4 (set on each plank; Model itself untagged) |
| FogShrine | candle on the islet | none |
| PhotoSpot (x2) | plaza dais, pond dock dais | Label |

Notes for C: tags with no reader yet are MapKiosk, BookTowerPortal, BookTowerFloor, Leaderboard, DungeonQueuePad, AlchemyCauldron, HitchingPost, MountStable, HallOfFame, BulletinBoard, CookingHearth, BloodlineShrine, IslandPortal, Merchant, ArcheryTarget, LoadoutStand, WindShrine, SealedDoor. Training dummies need no setup. FogBridge planks are CanCollide false at build; the server turns collision on in Fog.

## Sculpted hero architecture (wave 2)

- Blender generator `tools/blender_build_kit.py` (groups gazebo, tower, kit) exports GLBs; each is uploaded as a group-owned Model and loaded into `ServerStorage.HubHeroRaw`, then assembled by `tools/world/MapBuilder/HubHeroKit.luau` into `ServerStorage.HubHeroKit` (one Model per asset, one MeshPart per material suffix). Builders place assets with `HubHeroKit.place`.
- Uploaded assets: HubHeroGazebo 75767607778148, HubHeroTower2 97252578626688, HubHeroKit 71935917313709.
- Centre gazebo: dais, 8 columns, crown, 2 arches, Narrator's Book and 3 rune rings are meshes. Each ring mesh carries the tag `RuneRing` and attribute `SpinSpeed` (deg/s, signed); the client spins them.
- Book Tower: facade piers, portal arch, open doors, guardians and braziers are meshes; the 32 x 45 portal opening and the stair stay clear of collision. The test room has an open east doorway.
- Buildings (`HubParts.building`): lancet window surrounds, corner buttresses, shingled gable roof mesh over the invisible collision wedges, and a kingdom banner pair at the door. Mount Stable has 4 rune-stag props.
- `HubSafeZone` (server): WalkSpeed 24 inside the hub square (`HubLayout.HALF`), 16 outside.

## Sanctuary Village pass (2026-12-16)

- Ground: the hub sits on a hillside (village ground at world Y 40). Builders work at Y 0 and `VillageLift` raises each rebuilt section by its `SanctuaryLift`; `HubGround`, `HubLamps` and `HubTerraces` follow the built terrain. `src/shared/HubGround.spec.luau` checks every avenue, world road and route for an 18 degree slope limit.
- Book Tower: the cliff face is a band of sculpted crags (asset 139454875160537) around the tower, with braziers on a plinth in the forecourt.
- Bloodline Shrine: the hero altar mesh (scale 0.9) on a dark stone footing, 5 bloodline crystals in tinted Glass on its corner pads (tag `Pulse`), a hovering orb, and the hidden `BloodlineShrine` marker over the rune circle.
- Impossible Ledgers (`HubLayout.HALL_OF_FAME`, z = +-37 at the west avenue mouth): open stone book monuments with rune obelisks either side and a brazier on the plaza side; the hidden `HallOfFame` board (attribute `Slot`) floats over the pages.
- Stable yard: two warhorses (`CreatureHorseA`/`B`) drink at the trough; the four rune-stag statues stay. Every yard piece sits on the ground.
- Dawn Meadow Camp: a field waystone (`DawnCamp`) beside the south road's bend at (-70, 1180) with a campfire and a grazing spirit stag; the golem's southern loop passes within view. Every world waystone now uses the rune obelisk mesh; a hidden part keeps the `Waystone` tag.
- Creature kit (`tools/blender_creature_kit.py`): Sentinel Knight 85055713906628 and Obsidian Drake 83178149316680, assembled into `ServerStorage.HubHeroKit` as `CreatureKnight*` and `CreatureDrake*`. Every mesh is under 10,000 triangles (largest 8,000); the whole knight is 61,788 and the drake 81,210. They have no rig or AI yet.

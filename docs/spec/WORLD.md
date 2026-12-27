# World contract (open world, well, ruins, roaming bosses, waystones)

Builders: `tools/world/MapBuilder/World*.luau` (run with `WorldAll`, `WorldTerrain`, `WorldFoliage`). Data: `src/shared/WorldLayout.luau`, `src/shared/Bosses.luau`.

## Remotes
- `RoamingBoss.Stomp` (server to all clients): `center: Vector3, radius: number`. The client shakes the camera by `Bosses.shakeScale`.
- `Waystones.Travel` (client to server): `targetId: string, fromMap: boolean?`. With `fromMap == true` the player need not stand at a stone (map travel); every other rule stays (known target, combat, cooldown). Plain call still needs a stone within use range.
- `Waystones.Unlocked` (server to client): stone label, sent for a non-Hub stone unlocked by approach or prompt.

## Tags and attributes
- `Waystone` (Obelisk part): `WaystoneId`, `Label`, `Layer`, `Landing` (Vector3).
- `WellElevator` (model): `TopY`, `BottomY`, `Center`; optional `LiftName`, `TopLabel`, `BottomLabel` (prompt text, default the forest well's) and `HomeStation` = `Bottom` (wait at the foot instead of rising to the top on start). `WellElevatorGate` (part): `Station` = `Top` or `Bottom`.
- `TrapChest` (model, PrimaryPart Body) and `PocketExit` (part): `Dest` (Vector3), `Pocket`.
- `MiniBoss` + `Enemy` (model): `BossId`, `Alive`. `FrontierSeal` (part): `Region`, `ShowSign`. `ZoneRegion` (part): `ZoneId`, `Layer`.
- Workspace attributes: `GolemPos` (Vector3, every 0.5 s), `GolemAlive`. Player attribute: `WaystonesUnlocked`.

## Server rules
- WellElevator: while a platform descends, the server moves anyone standing under it onto the bottom call pad (`StationBottom`) (landmark lifts have no bottom gate); one ride at a time; call prompts need `callRange`, boarding needs `boardRange`; platform snaps to the end after `timeoutScale` times the expected time.
  The well builder carves the shaft on the voxel grid out to the walls' outer faces (4-stud walls) and stops the platform on the
  abyss landing slab (`BottomY` = floor + 1.6), so a ride arrives in about 7.5 s instead of waiting for the snap.
- TrapTeleporter: distance `useRange`, cooldown `cooldown` per player, alive check, destination streamed first.
- RoamingBoss / RoamingMiniBoss: all numbers in `Bosses.GOLEM` and `Bosses.MINI`; loot goes to everyone who fought it (`Inventory`; MVP-SPEC "Boss credit"). A roaming warden swipes at a player within `swipeRange` flat and `height` up or down, and walks right up to one on ground too steep for that.
- Waystones auto-unlock within `Waystones.AUTO_RANGE` (40 studs), checked every second on the server.

## Client look
- Lair cue (`Ambience`, client only): on the overworld (camera above `UNDER_Y / 2`, so the Crimson Mire cave under Thornmaw is not tinted), within 400 studs of a `WorldLayout.MINIBOSSES` home the `Lair` mood eases in (full at 150, same 6 s blend as zone moods): ash-red haze, drained colour, heavier cloud by day, dark rust fog at night, so a new player reads danger well before the boss wakes at 60 studs. Not a zone box, so zone systems (MapFog, MemoryBook, WorldMap) do not see it. No waystone stands within 600 studs of a home, every village zone is at least 400 studs and the roam radius + 40 from every home, and each roam stays inside open land (`Frontier.lockedEdge` at least the roam), so no village gets the cue, no boss roams into one and the Frontier pullback never fires mid-fight (`WorldLayout.spec` checks all three). 2026-12-20: Mirefang moved from (900, 1500) to (1000, 1800), past Mirror Tarn, because Riverbend's south edge sat 147 studs from its old home.

## Saved data
- Key `Waystones` (written only by the Waystones system): `{ Unlocked = { [id]: true } }`.

## WorldLayout changes
Added `PADS`, `CHASM`, `LAKES`, `RIVERS`, `ROADS`; Cinderhold waystone moved to `cinderhold + (0, 560)`. West trap ruins lead to Amethyst Hollow, east ruins to Crimson Mire.
2026-12-16 (8,192 stud world): `HALF` 4096, `PLAY_HALF` 3700, `DAWN_MEADOW_R` 1000; landmarks and POIs moved into their kingdoms; added `RAVINES`, `FALLS`, `LAVA_RIVERS` and the four `Realm*` zones (docs/MVP-SPEC.md, Ecosystem and kingdoms).
2026-12-20 (south coast): `MINIBOSSES` Mirefang home (700, 1900), west of Mirror Tarn (it was 147 studs from Riverbend at (900, 1500)), and Ashen Warden (250, -2050) (it was 247 studs from the Solarian seal with a roam of 260); `WAYSTONES` adds `SouthShore` ("Southern Shore") on the beach at (-300, 3832), in the `sea` region, built with `MapBuilder("WorldWaystones", "SouthShore")`.
2026-12-23 (#114, the owner's answer): `WAYSTONES` adds `PilgrimsRamp` ("Pilgrim's Ramp", `NOCTIS` + (366, 154)) south of the Pilgrim Road where it meets the Noctis cathedrals' ramp: past Millbrook the west road had no stone for about 1,200 studs. Built with `MapBuilder("WorldWaystones", "PilgrimsRamp")`.
2026-12-27 (road stops): `ROADS` adds a tenth road, the shepherds' road (width 18): it leaves the Pilgrim Road at the Noctis edge, (-1915, 377), passes the Barrow Camp waystone and ends at the Forest Well. No zone, waystone, landmark or older road moved. A road brings the wild ridges beside it down to walking height within `calm` studs: 320 unless its `ROADS` row says otherwise, 160 for this one, so it stays a pass between the ridges and not a wide valley. Its 32 terrain chunks (30 that it changes, and the two under the south edge of Barrow Camp's levelled arena) are written again, with `WorldReground` around them, then `WorldSites` "BarrowCamp" and `WorldWaystones` "BarrowCamp", and `WorldKitDress` "roads" for its signpost, lanterns and campfire (kept for this road only: the lanterns of the older roads were thinned out later).

## Road stops (2026-12-27)
No road has more than 60 s of sprint (1,392 studs) without something within 160 studs of it. `MapBuilder("RoadStops")` builds ten stops from parts into `Workspace.Map.RoadStops` and prints each one's parts and triangles (at most 60 and 9,000). Run it after the terrain, `WorldReground` and `WorldKitDress` "roads", and before `WorldZones` and `WorldGrass`; it is safe to run again.

| Road | Stops, in the order you meet them |
|---|---|
| Temple Ruins to the World Tree and Mistfall | KneelingGuardian (landmark: a hooded stone knight on one knee), TreeWindow (framed view of the World Tree), PilgrimCamp (camp fire) |
| Hub to the Forest Well | FishCart (fish merchant: Jory the Fish Peddler), HollowOak (landmark) |
| Hub to Pinehollow | PineGate (framed view of the village), FogBell (bell to ring) |
| The shepherds' road | Roundhouse (notice board), StrandedBarge (landmark), Barrow Camp (already there), SplitStone (framed view) |

The stops only place tags that a system already reads: `CookingFire`, `FishMerchant`, `BigBell`, `Readable` (page `Bulletin`), `PhotoSpot`. The server allows one ring every 8 s over all bells, so FogBell and the hub's bell share that wait. The pieces of 10 studs and more sit in a stop's Persistent model `Far`, so its outline shows before the rest streams in.

## Villages (2026-12-26, docs/spec/PHASE1.md)
`src/shared/Villages.luau` is the one table for the four villages, keyed by their `WorldLayout.POI` names: race, accent colour, roof, daily hours and the spots (centre, radius, meeting place, homes, work, stalls, guard posts; world X and Z on walkable ground, read by the village builders and the people in them).

`MapBuilder("Pinehollow")`, `("Millbrook")`, `("Riverbend")` and `("Ashford")` build the grey models of the villages into `Workspace.Map.<Village>.Grey` (parts only, for the review gate; the finished villages replace them). `MapBuilder("VillageGround", "build")` paints each village's square and a lane to every door into the terrain and raises low grass mounds in the ring round the houses. Run it after every village, terrain and `WorldGrass "rows"` step.

Living details, all drawn on the client: the chimneys of Ashford and Millbrook smoke (`Hearth.smoke`: tag `StandingFx`, attribute `Chimney`; a phone's effect budget puts them behind every flame around), a villager or guard who stands about turns up to 60 degrees to the player within 14 studs (`CivilianConfig.glance`, never the server's own facing), and `Pulse` parts hold their brightest for the player who stands beside them.

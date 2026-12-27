# MVP spec: the Spawn Hub

The first thing a player sees: the Spawn Terrace above the town, then a round plaza with the Narrator altar at its centre, the Market and the Training Yard around it, the Forge in its own quarter to the west, and a gate and bridge north to the Wilds. Day/night and weather run the mood; forging during weather or at night can roll a mutation. Prototype scope (2026-12-13): **no saving, no inventory, no gold**. Everything below is session-only.

Owner of every system in this file: **jackon-jn**, except where a line names omivie's Combat.

Phase 1 (2026-12-26) runs as five sessions at once; what they share, who owns which file and the feel targets are in [spec/PHASE1.md](spec/PHASE1.md).

## Tags and attributes the code reads

| Tag | On | Attributes | Read by |
|---|---|---|---|
| `IntroCamera` | invisible anchored Part, its CFrame is a camera pose | `Step` (1, 2, 3) | nothing since the tome menu (2026-12-22); the parts stay in the map |
| `ForgeAnvil` | BasePart, top of the anvil | `Forger` string (server writes) | Forge |
| `ForgeAltar` | BasePart near the anvil | none | Forge |
| `MarketStall` | BasePart at the stall counter | `StallId` string, a key of `Market.STALLS` | Market (client) |
| `TrainingDummy` + `Enemy` | Model with Humanoid and HumanoidRootPart | `Counter` bool (optional); server writes `Dps`, `LastHitAt`, `TelegraphAt`, `TelegraphRadius`; Combat writes `Statuses` | TrainingYard, Combat (omivie) |
| `SparringBot` | the bot the server makes in the training yard (also `Enemy` and `TrainingDummy`) | server writes `SparWeapon` (weapon id or ""), `SparAbility` (ability name or ""), `SparHurts` bool | SparringBot (client panel), CharacterAnims (client poses it like a player) |
| `ElementSource` | BasePart | `Element` ("Pyro", "Hydro", "Electro"), `Radius` number | Combat (omivie, after the port); nothing yet |
| `WeatherCentre` | BasePart or Model (first one found) | none; storm lightning lands within 200 studs of it, else of the world origin | WorldClock |
| `LightningRod` | BasePart, the rod tip (also `ElementSource` Electro) | `ChargedUntil` number (server writes) | WorldClock |
| `StarLanding` | anchored BasePart, a spot a falling star can hit | `Label` string ("the overlook", "the forge quarter"...) | Starfall (server) |
| `RuneRing` | one flat BasePart that collides with nothing, its up axis along Y | `SpinSpeed` (degrees per second), `RingRadius` (studs: the client draws a three-ring light circle on the part), `RingColor` (Color3) | RuneRing (client) |
| `StarShard` | the shard part the server makes where a star lands | none | Starfall (client: glow, prompt hiding) |
| `FinestPlinth` | BasePart, top of a plinth in the plaza | `Place` (1, 2, 3); server writes `ItemName`, `Rarity`, `Mutation`, `Forger` ("" when empty) | Forge (server), Finest (client) |
| `PhotoSpot` | BasePart at a viewpoint | `Label` string (caption) | PhotoSpot (client) |
| `Skyline` | Model, a far landmark (must be ModelStreamingMode Persistent) | `SkylineBrightness` number, optional (default 1): brightness of its flat copy, so a glowing landmark reads through the haze | Ambience (client: a flat copy behind it built from one Frame per part, plus a stepped hill from a landmark above eye level down to sea level, for low graphics quality that stops drawing far parts and far terrain) |
| `NightGlow` | BasePart window or lantern; PointLights/SpotLights under it switch with it | `GlowColor` Color3 (night, Neon); optional `GlowVariant` names a glowing MaterialVariant worn at night instead; its day Material, variant and Color are kept from the build | Ambience (client); Rays (client: a flame in it, on a phone) |
| `WetPaving` | BasePart of open-air paving | none | Ambience (client: reflects while it rains, matte again once dry) |
| `ArrivalPad` | SpawnLocation in the capital gatehouse; joins and respawns use them in turn | none | Arrivals (server) |
| `FarGlow` | BasePart of a far landmark (the World Tree crown), Persistent | `GlowColor` Color3; `FarGlowAt` number, optional (default 1500; the World Tree crowns use 400, since their leaf material reads dark brown from below); Neon in `GlowColor` only while the camera is over `FarGlowAt` studs away, its own Material and Color up close | Ambience (client) |
| `TorchFlicker` | PointLight under a fire part (brazier, hearth) | none; its build Brightness is the base | TorchFlicker (client: flickers within 260 studs of the camera); WorldEvent (server: finds the beacon's flame); Rays (client: a flame in it, on a phone) |
| `FogBridge` | BasePart or Model (every part in it) of the ghost bridge | `RevealTransparency` number (default 0.4) | FogPaths (server: collision; client: fade) |
| `FogShrine` | BasePart, the candle at the hidden shrine | none | FogPaths (server) |
| `GiantHand`, `GiantHead` | BasePart or Model of the sleeping giant, pivot at the joint | none | Giant (client) |
| `GiantEye` | BasePart, an eye (hidden while shut) | none | Giant (client) |
| `BigBell` | BasePart (or Model with PrimaryPart) | none | Playground (server prompt; client swing) |
| `Bouncy` | BasePart, an awning or mushroom | `Power` number (studs/s up, default 90) | Playground (client) |
| `Zipline` | BasePart, the start | `EndAt` Vector3 (world position of the end) | Playground (client) |
| `Updraft` | BasePart volume (not collidable), a wind column | `Power` number (studs/s up, default 60) | Playground (client) |
| `SwingVine` | invisible anchored Part `Anchor` (no collide, query or touch) at the top of a swing vine, inside a Model `Vine_<VineId>` (`ModelStreamingMode = Atomic`) that also holds the visual Model `Rope` (PrimaryPart `RopePivot` at the anchor); the anchor's LookVector is level and is the swing direction | `VineId` string (unique), `Length` number (studs from the anchor to the hands, 8 to 60, default 24); the server writes the character attribute `OnVine` (a `VineId`) | Playground (server, client) |
| `HiddenRune` | BasePart, a rune stone | `Index` 1 to 7; `GoldenHour` bool (readable only from ClockTime 16.2 to 18) | Secrets (server, client) |
| `SeaMonster` | Model, a living sea monster (made by the server) | `StrikeCenter` Vector3, `StrikeAt` server time, `StrikeRadius` studs: the marked bite; `Alive` bool; `BossId` on a boss | SeaMonsters (client: body, mark, death burst) |
| `SeaChest` | Model, a sea chest on a Southern Sea island or its floor, a chest in one of the realms, on the sandstone plateau or at one of the special places, with a ProximityPrompt "Open" | `ChestId` (a `SeaLayout.CHESTS`, `Realms.CHESTS`, `PlateauLayout.CHESTS` or `SiteChests` id) | SeaTreasure (server pays once, client shows it open) |
| `RuneDoor` | BasePart blocking the secret overlook | none | Secrets (client) |
| `Waystone` | BasePart, the stone (its Model is `ModelStreamingMode = Persistent` so the beacon shows from afar) | `WaystoneId` string (unique), `Label` string, `Hub` bool (always unlocked), `Landing` Vector3 (optional; default 8 studs in front of the stone) | Waystones (server, client) |
| `Hover` | BasePart or Model that floats (its Model is Atomic) | `HoverAmp`, `HoverPeriod` (bob, studs and seconds), `Spin` (degrees per second about its own up axis), `HoverRange` (studs from the camera inside which it moves, 220 unless set); also the attribute `Hover = true` for world QA | HubFx (client) |
| `Pulse` | BasePart that breathes | `PulseLow`, `PulseHigh` (transparency range), `PulsePeriod` seconds | HubFx (client) |
| `Readable` | BasePart with a ProximityPrompt made by the server | `Page` string, a key of `Readables.PAGES` | Readables (server prompt, client page) |
| `HuntSign` | BasePart or Model a hunter follows to a beacon site ("The hunt") | `Site` (a beacon site id), `Order` (1 nearest the hub, up to 3), `Look` optional ("Tracks" or "Cart", picks the line the book says) | Journal (server) |
| `FrontierSeal` | BasePart, a lore barrier (collides for regular players only) | `Region` string (a `Frontier.REGIONS` id), `ShowSign` bool (client draws a "Coming Soon" sign) | Frontier (server, client) |
| `AmbientLoop` | BasePart, where a loop sounds (a hidden greybox part is fine) | `Loop` string, a key of `Soundscape.LOOPS`; `Range` number (studs to silence, optional) | Soundscape (client); WorldEvent (server: finds the beacon's bowl by `FireLoop`); Rays (client: a flame in it, on a phone) |
| `SkyGate` | invisible anchored Part in front of the sky archipelago's portal arch, LookVector toward where arrivals land | none | PlayerIsland (server) |
| `EcoCreature` | Model the Ecosystem server makes, with a hidden anchored `Root` | `EcoSpecies`, `EcoState`, `EcoFrom`, `EcoTo`, `EcoT0`, `EcoSpeed`, `EcoYaw` (drakes: `EcoCenter`, `EcoRadius`, `EcoOmega`, `EcoPhase`, `EcoAlt`; skirmish knights: `EcoFaction`), server writes all | Ecosystem (client) |
| `SpitRoast` | BasePart that turns on the tavern spit | none | Ecosystem (client: spin near the camera) |
| `ForgeSparks` | BasePart, a hearth fire or lava pool | none | Ecosystem (client: spark emitter near the camera); Rays (client: every emitter in it, on a phone) |
| `StandingFx` | BasePart whose ParticleEmitters run all the time. The builders set it on every flame (`Hearth.flame`), on sparks (`HubParts.sparks`) and on the towers' `WindLip`; the client sets it on its realm lifts and updraft wisps. A new emitter that always runs gets it too | `Chimney` bool, optional: a chimney's smoke, which a phone counts as three times farther away than it is (`VisualDirection.FIRE.CHIMNEY_BACK`) | Rays (client: every emitter in it, on a phone, beside the fires' in "Weather around the camera") |
| `GodRay` | invisible anchored Part where a light shaft stands | none | Rays (client: a Beam; `Quality` gates it, culled past 350 studs, nearest first while the beam budget lasts) |
| `FarCullPlants`, `FarCull` | Folder or Model holding scenery that may hide far away | none | Quality (client: models with no part larger than `CULL_SIZE` fade out past the tier's `cull` distance; on Low, and on Balanced with touch, trees under `FarCullPlants` also go by 500 studs) |
| `ValleyMist` | invisible anchored Part whose box fills with drifting mist | none | Rays (client: a mist emitter; `Quality` gates it, culled past 350 studs; on a phone only the nearest one runs, thinned) |
| `Lava` | invisible anchored Part over molten lava (no collision, query or touch): a Block is a box, a Cylinder (axis along its X) a disc | none | Lava (server) |
| `Campfire` | Model the Crafting server makes, its pivot on the ground | none | Herbs (client: a light to read herbs by) |
| `OreRock`, `ChopTree`, `HerbPlant` | see "Gathering", Tags and attributes | | Mining, Herbs, Rockfall (server) |
| `Skiff` | Model the OceanSwim server makes, with a `Seat` (VehicleSeat) | none | OceanSwim (client) |
| `Mount` | invisible anchored Part the Mount server makes where a called mount waits, with a `ProximityPrompt` | `Owner` (UserId), `MountId`, `MountSkin`; server writes | Mount (client) |
| `Civilian` | Model the Civilians server makes, with a hidden anchored `Root`, a Humanoid and an invisible ForceField | `Id`, `Role` ("Townsperson", "Guard", "Lost"), `Look` (index), `State`, `From`, `To`, `T0`, `Speed`, `Yaw`, and on lost travellers `Leader` and `Carrier` (UserIds); server writes all | Civilians (client), `Weapons.targetOf` |
| (workspace) | the workspace itself | `EventState` ("Idle", "Gathering", "Active", "Won", "Lost"), `EventSite` (a `WorldLayout.WILD_SITES` id), `EventBoss` (a `Bosses.MINI` id), `EventAt` (server time the boss comes), `EventFire` (where the site's fire is, only while the boss has put it out), `EclipseEndsAt` (server time, only during the server-wide eclipse); Studio only: `EventForce` (a beacon site id, starts one now) | WorldEvent (server writes; client reads) |

The special places (`Workspace.Map.SpecialSites`, built by `tools/world/MapBuilder/SpecialSites`: Hilltop Shrine, Temple Ruins, Catacombs, Crystal Mine Gate, volcano ring, Ember Landing) carry no live tag while they are a blockout: a block to use names it in the attribute `PlannedUse`, which no code reads. In final art (`"art"`) the same builder makes them live with the tags below, and no `PlannedUse` is left: six chests (`SiteChests` ids), thirteen pages (`Readable`, the seal's prompt on an unseen part under it), photo spots, the shrine's star landing, the rune ring, the cooking fire, the torch flicker, the Foreman and the Ferryman (`NPC_Anchor`, `Townsfolk.PASSERSBY`) and an unseen `Lava` zone on each of the 23 lava surfaces. The ore blocks are hidden and the server stands its rocks there (`MiningConfig.SPOTS`); the Catacombs have a herb patch (`HerbData.PATCHES`); the skiff mooring stays a post (skiffs come from `SwimConfig.MOORINGS`).

World objects live in `Workspace.Map.SpawnHub` (attribute `Owner` = `jackon-jn`). `ReplicatedStorage.Assets.ForgeDisplay` is a Model (PrimaryPart set) the Forge client clones to show a result.

## WorldClock (server) and Ambience, Banners (client)

Numbers live in `src/shared/WorldClock.luau`.

- **Day/night:** one cycle is 1200 s: day 780 s (ClockTime 6:00 to 18:30, slowest from 16.2 to 16.8), night 420 s (18:30 to 6:00). `WorldClock.phaseAt(elapsed)` returns `clockTime, isNight` (two values) for `elapsed = now - CycleStart`.
- **Weather:** a fixed timetable of unix time (`WorldClock.slotWeather`, pure, seeded), so every server shows the same sky at the same moment and a new server starts in whatever is running. Each 820 s slot holds one weather, starting 100 to 320 s in: common `Rain`, `Storm`, `Fog`, `Snow` last 300 s each and are dealt in shuffled hands (none twice in a row); the rare `Starfall` lasts 480 s and takes one slot in 12 (one in 6 on a Stars omen day). Weather fills about 38% of the time. `Snow` is rain's look falling as snow everywhere but Draconic.
- Workspace attributes the server writes: `CycleStart` (server time of cycle 0), `Weather`, `WeatherEndsAt` (0 while Clear), `NextWeather`, `NextWeatherAt` (filled while the weather is Clear, up to about 16 min ahead). A forced weather holds for its own duration, then the timetable takes over again.
- `World.Lightning` (server to all): `(position: Vector3)`, every 8 to 16 s during Storm, within 200 studs of the `WeatherCentre` (world origin if none); half the strikes hit a random `LightningRod` tip and set its `ChargedUntil = now + 20`.
- Server API for other systems: `WorldClock.conditions(): { string }`: the active conditions, from `"Night"` and the current non-Clear weather.
- The time of day is the same on every server: `CycleStart` is the last whole cycle of unix time. Only a first-time player is shown golden hour (`FirstArrival`, client only). Only the sky is held: the night banner and night rules keep the real clock during that minute, and the HUD chip hides until it is over, so that it names no other hour than the sky shows.
- Studio-only debug (ignored outside Studio): setting workspace attribute `DebugWeather` (a weather id) on the server starts that weather now; `DebugClock` (a ClockTime 0 to 24) shifts `CycleStart` so the clock reads that time; `DebugEclipse` (bool) turns the eclipse on or off. Clients cannot set server attributes.
- **Force functions** (server, also on a live server; the caller checks who asks): `WorldClock.forceHour(hour)` (0 to 24, anything else is ignored), `WorldClock.forceWeather(id): boolean` (false for an unknown id; `Clear` ends the current weather; `Clear` holds until the running timetable weather would have ended) and `WorldClock.forceEclipse(on)`, which writes the workspace attribute `Eclipse` (0 to 1, missing means 0). On a live server only `WorldEvent/Eclipse` calls that last one, because it knows everything that keeps the sky dark; the admin command goes through it.
- **Looks** (Ambience client, `Palettes.luau` and `LightingPresetConfig.luau`): a clear day, golden hour and a blue night that stays readable; each weather aims the look at its own fixed values, and at night it only darkens and thickens. From dusk to dawn (full from 18.0 to 5.5) an open-air look never falls under a blue floor of (100, 114, 150) and exposure 0.3 (`LightingPresetConfig.NIGHT_FLOOR`, `NIGHT_EXPOSURE`), so the meadow stays readable after the sun sets. Outside the lantern towns the floor is higher at dusk (18.1 to 19.5: (150, 160, 188) and 0.6, `DUSK_FLOOR`, `DUSK_EXPOSURE`) and on a night of rain, storm or fog ((145, 155, 180) and 0.6, `WET_NIGHT_FLOOR`, `WET_NIGHT_EXPOSURE`). In a lantern town these two lifts fade out with the weight of the town's own look (`LightingPresetConfig.nightFloor`), so the lamps stay the brightest thing; fog, and a storm by day, drop that look, and the lift returns. A storm is pale grey by day only: from 16.2 to 17.2 it eases into the rain's look and from 6.2 to 7.2 back (`LightingPresetConfig.stormShare`); its least exposure in the dark is 0.5, not 0.6 (`STORM_NIGHT_EXPOSURE`). For the same hours it keeps the town's look (`townCalm`): the rain's dusk look at dusk, and a step darker at night (`STORM_TOWN_NIGHT`). So a stormy dusk, night or dawn is never lighter than a rainy one (`Ambience/Moods.spec`, every 0.1 h). Fog and snow darken with the night floor (17.2 to 18.0, back from 5.5 to 6.2). A night eclipse has a red floor of (225, 140, 125) and exposure 1 (`ECLIPSE_NIGHT_FLOOR`, `ECLIPSE_NIGHT_EXPOSURE`); caves and water keep their own. The bloom strength follows the look. `Eclipse` above 0 eases to a red sky with a black sun over 4 s. The eclipse also repaints the terrain grass on each client, the arrival view's lime slot (`ARRIVAL_GRASS_SLOT`) and the river banks' (`BANK_GRASS_SLOT`) included (`VisualDirection.ECLIPSE_GRASS`, 20 steps) and takes its haze from `ECLIPSE_HAZE` / `ECLIPSE_DECAY`. Under rain the lamps light up to 0.9 h before dusk, lit windows use the `Cap_LitWindow` or `GlowVariant` material when it exists, and paving turns wet (`WeatherConfig.soak`). While the player attribute `FirstArrival` is true, that client sees golden hour, no weather look and no lightning, then the screen fades to black for a moment and comes back on the world's clock, which ran on: the sun is never seen moving.
- **Night sky and local moods** (Ambience client, `ChainedMoon`, `Aurora`, `Moods`): at night the moon is 14 degrees wide and wrapped in chains, and an aurora stands in the north. Both give way to the Blood Moon. The swamp is green and misty, the golden vale warm and hazy at dusk (not before the arrival clock lets go), Mirror Tarn clear and blue; their places stand in `Shared.LandmarkLayout.AIR`.
- **Weather around the camera** (`Ambience/Weather`, numbers in `src/shared/WeatherConfig.luau`): rain and storm drops, ground splashes and storm mist follow the camera, tilt with the wind and stop under a roof (they move ahead of the camera, so you see rain outside). On high cold ground (from about 290 to 330 studs up, below 1,500, never in Draconic) the same `Rain` and `Storm` show as snow and a blizzard; this is a client look only, so gameplay still sees `Rain` and `Storm`. All weather particles together stay under 400 a second on Ultra and under 100 on Performance and on touch devices (checked by the spec). What else runs round the player on top of them (the surf, a realm's own dust, dust motes, ravine mist, bubbles, light shafts) has its rates in `src/shared/EffectBudget.luau`, whose spec adds it all up for each kind of place: at most 120 particles a second, 12 emitters and 20 beams on a phone, 400, 30 and 48 on a PC (alone at sea a PC draws up to about 610: foam and sun glints). On a phone the world's fires, the forge and the realm lifts fit in what that leaves (`Rays/Fires`, twice a second, found by their tags): 41 a second and 5 emitters in a storm, 58 and 5 in other weather, 32 and 4 on a trotting mount (15 and 4 in a storm), 16 and 1 (the nearest flame) for a surfer, none for one in a storm or for a mount near its gallop, whose dust and wind lines (86 a second) alone take a phone over 120 in rain, a storm, a blizzard or a golden evening, as the shark's do at sea and under water. The nearest to the character stay on, every fire's flame before its core, its smoke and its sparks, all thinned alike until they fit; one that is on counts as a fifth nearer, so none flickers at the edge, and past 350 studs all are off. Only `Rate` changes: lights and `Enabled` (a smothered beacon) stay the server's, and a PC keeps every fire as built. Rain and storms raise this client's `workspace.GlobalWind` in gusts, and `WindSway`, terrain grass and drifting leaves follow it.
- **Sun colour and layered fog** (client, visual only): `LightingPresetConfig.SUN` tints what the sun lights (warm by day, gold at sunset, cold at night and in Noctis) through `Lighting.ColorShift_Top`; Ambience writes it. `Volumetrics` keeps rings of soft beams round the camera (`VolumetricConfig`: count, spread, colour, strength per hour and weather; `TIERS[].fogRings` 3 / 2 / 0; none on touch). `VolumetricConfig.ENABLED` turns it off for all, the LocalPlayer attribute `VolumetricFog = false` for one player.
- **Weather sound** (client): a drizzle in `Rain`, a downpour in `Storm`, a snow wind where rain falls as snow (and in `Snow` weather) and a blizzard in a storm over snow, all muffled under a roof, and a wind bed that swells and rises in pitch with storms and most in a blizzard (`WeatherConfig.bedSounds` / `windSound`, played by `Soundscape` on the Beds bus). In a storm or an eclipse the music other than the boss theme drops to 60 % so the sky is heard. Under water the 3D sounds, the music, the beds and the 2D effects are muffled; interface clicks stay clear. `tools/world/foliage_check.luau` is a read-only report of leaves that collide, missing Box collision, small shadows and Precise meshes.
- Clients: Ambience works out the clock locally every frame from `CycleStart` and blends Lighting, Atmosphere, Clouds and weather effects (rain, storm flashes, fog, falling stars) from its palettes. Over the palette it lays, in this order: weather, snow on high ground, the zone moods, the sea, a boss lair, the royal capital and lantern towns, then the realms. Banners shows a toast when night falls, a weather starts, and when a rare weather is announced, plus a small chip with the time of day, the weather and the countdown to the next one.

## Forge (v2, 2026-12-18): strike or stop

Numbers and the pure strike rule live in `src/shared/Forge.luau` (checked by `Forge.spec.luau`); mutations in `src/shared/Mutations.luau`. Push your luck: every strike raises the blade's value and the chance the next strike shatters it, and the player decides when to stop. There are no timing rings, so nothing the client knows helps a bot (issue #4): a strike every 0.6 s is all a streak needs, which any player can do.

- The server puts a ProximityPrompt ("Forge", distance 10) on each `ForgeAnvil`. One forger per anvil; a player waits 2 s between forges. Trigger: the server rolls a base (Blade, Greatsword, Axe, Spear, Warhammer), sets the anvil's `Forger` (display name) and sends `Forge.Begin` to the player: `(anvil: BasePart, info: { base: string, tempered: boolean, keeps: boolean, resetIn: number })`. `keeps` says whether the blade will be kept (see the hourly cap); `resetIn` is the seconds until the next keep slot frees (0 when `keeps`). The server refuses silently (no `Begin`) while the player's save is not loaded, since a banked blade would be lost.
  - Hourly cap: a player keeps at most `Forge.HOURLY_KEEP` (30) blades per rolling hour. Over the cap the forge still runs and `Forge.Result` still shows, but the blade is not added to the Inventory and not put on the Finest board; the panel tells the player before the first strike. Over the cap nothing is spent or earned: no Tempered forge, no Steady Hand, Long Heat or Ward charge, no Starfall shard or FogPaths blessing, and pity does not change. The count is per server, in memory, by UserId (rejoining the same server keeps it, a server hop resets it) and counts only blades that were really added to the Inventory.
- `Forge.Strike` (client to server): no arguments, 6 per second. The server times it with its own clock and runs `Forge.strike` (spec'd):
  - A strike under 0.2 s after the last accepted one is ignored.
  - Shatter roll: unless the blade is White-hot or Tempered, the chance is `min(0.40, 0.03 + 0.02 x strikes landed)`, x0.7 with Steady Hand. A shatter with a Ward charge uses the charge instead and the strike lands (`warded`).
  - A landed strike adds 6 to 10 value. Heat: +1 when within 0.6 s of the previous strike, else 1. At 6 heat the blade is White-hot for 1.0 s (2.0 s with Long Heat) and heat resets; White-hot strikes cannot shatter and add no heat.
  - `Forge.Hit` to all: `(anvil: BasePart, hit: { value: number, rarity: string, heat: number, hotFor: number, risk: number, riskAfter: number, warded: boolean })`. `hotFor` is the White-hot seconds left, `risk` the next strike's shatter chance (0 while protected), `riskAfter` the chance once White-hot has ended (the client shows it when its countdown reaches 0).
  - A blade that reaches 160 (Legendary) banks itself.
- `Forge.Stop` (client to server): no arguments, 2 per second. Banks the blade.
- Rarity by value: Common 0, Uncommon 20, Rare 50, Epic 90, Legendary 160. Simulated survival when stopping at a rarity, slow strikes / on a heat streak: Rare 54% / 60%, Epic 17% / 31%, Legendary 0.4% / 3.3% (Steady Hand: 9.7%).
- Banking: the mutation is rolled as before (a held `StarShard` makes it Starforged and is spent; else a `ForgeBlessing`; else `Mutations.roll(rng, WorldClock.conditions())`), the blade goes into the Inventory as `Blade<Rarity>` (`BladeCommon` .. `BladeLegendary`, kind `Blade`, the merchant never buys them; players trade them at stalls), and `Forge.Result` goes to all: `(anvil: BasePart, result: { name: string, userId: number, rarity: string, base: string, mutation: string? })`. Every client floats `ForgeDisplay` tinted by rarity for 6 s; the Finest board, Moments and announcements work as before.
- Shatter: the blade is lost. `Forge.Shatter` to all: `(anvil: BasePart, shatter: { name: string, rarity: string, base: string })` (the rarity it had reached). A held `StarShard` or `ForgeBlessing` stays for the next forge.
- Other ends: out of range (more than 14 studs), the character dies or respawns, the anvil is removed, or 20 s without a strike: the blade is banked if it has a landed strike, else `Forge.Cancel` (server to that player): `(anvil: BasePart)`. A player who leaves loses the blade. The server clears `Forger`.
- Pity (Tempered): the server counts a player's shattered blades in a row; any banked blade resets it. At 5, the next forge is Tempered: it cannot shatter below 90 value (Epic). The count resets when that forge begins.
- Altar: the server puts a ProximityPrompt ("Offer blades", distance 10) on each `ForgeAltar` (tag, a BasePart near the anvil). Triggering it opens the altar panel on that client. `Forge.Offer` (client to server): `(boostId: string)`, 2 per second; the check refuses anything but a `Forge.BOOSTS` id. The server checks the character is alive within 14 studs of a `ForgeAltar`, holds the cost and is under the cap, then removes the blades and adds the charges. `Forge.Offered` (server to that player): `(ok: boolean, message: string)`.
- Offerings (charges are per player per server, lost on leave, mirrored to the player attributes `ForgeSteady`, `ForgeLongHeat`, `ForgeWard`):
  - Steady Hand: 3 Common blades, shatter chance x0.7 for the next 3 forges (cap 9).
  - Long Heat: 2 Uncommon blades, White-hot +1.0 s for the next 3 forges (cap 9).
  - Ward: 1 Rare blade, blocks one shatter (cap 3).
  - A forge spends a Steady Hand or Long Heat charge when it ends after at least one landed strike.
- A cheater can only strike, stop and offer: the server keeps the clock, the rolls and the charges. Blades bring no gold from the merchant, and a macro keeps at most `HOURLY_KEEP` blades per hour per server.

## Market (client only)

- The client adds a ProximityPrompt ("Browse", distance 9) to each `MarketStall` and opens that stall's catalogue from `src/shared/Market.luau`: name, line of text, price in gold. Buying shows "Soon" (no gold yet).
- Stalls: `Weaponsmith`, `Alchemist`, `Curio` (lists every mutation with its condition and chance, read from `Mutations`), `Provisioner`.

## TrainingYard (server and client) and the Combat port

- Dummies carry `TrainingDummy` and `Enemy`, so omivie's ported Combat (old repo: targets are Models with a Humanoid, tag `Enemy`; damage lowers `Humanoid.Health`; statuses go in the `Statuses` attribute as a comma list) hits them with no change on either side.
- Server: MaxHealth 5000, the Dead state disabled, health refilled after 4 s without damage or when it drops under 10%. Writes `Dps` (damage in the last 5 s divided by 5) and `LastHitAt`.
- Counter dummy (`Counter = true`): while a player is within 30 studs, every 6 s (start to start) it sets `TelegraphAt = now + 1.2` and `TelegraphRadius = 10`; at that time every character within the radius takes 12 damage through `Harm.deal(dummy, character, 12, "weapon")`; the hit never takes a player below 25% of MaxHealth (damage is cut to fit, skipped if nothing is left). Dummy parts have no network owner. A player inside the circle at the windup and outside at the strike and still alive gets `TrainingYard.Dodged` (server to that player): `(kind: string)`: `"Dodge"`, or `"Parry"` when the blow was parried. A blow that did no damage for another reason (a block that let nothing through, a shield) is also `"Dodge"`.
- Client: a billboard over each dummy (DPS, status chips from `Statuses`), damage numbers from its health drops, the red ground circle that fills until `TelegraphAt`, and a "Dodged!" or "Parried!" popup.
- Element props (`ElementSource`): brazier Pyro, water trough Hydro, lightning rod Electro. Their effect on fighters is Combat's job after the port; until then they are visual, and rods are struck during Storm.
- Gate: until omivie's Combat is ported, players have no attack, so only the counter dummy and the visuals work in normal play.

## Tome menu (2026-12-22)

The owner's brief (2026-12-22, issue #88): the way into the game is a leather-bound tome with the bloodline roll inside
it. It replaces the title screen and the falling-camera cinematic of 2026-12-17. Client `Intro`; plays on every join.
Look (owner, 2026-12-23): layout and motion follow the owner's reference clip, with our own title, emblem and art. The
art is painted by `tools/book/paint_tome.py`; its asset ids, sprite rects and colours are in `TomeArt`.

Flow (character stage and settings tabs: owner's brief of 2026-12-24, issue #156):
- **Closed book** (`TomeSet`): a 3D book in green cloth and gold on a dark plank desk, with dust, in a set built on the
  client, with its own camera. Hover tilts the book and brightens its glow. "Click the book to open it" pulses under the
  book and always stays inside the screen. A click opens the cover (`PageTurn`).
- **Menu spread** (`MenuSpread`, `Plate`): left Continue (only when the player attribute `IntroSeen` is true; the green
  and gold primary button, else New Journey is), New Journey, Settings, Credits / Help; right the Central Meadows plate,
  which draws itself in. A pointed-at entry grows a little and gets a diamond on each side. `TomeArt.PLATE` is the one
  place to swap the art.
- **Character stage** (`HeroStage`, `HeroPanel` and its steps): New Journey rushes the camera through the plate to a
  moonlit ruin over the mist, where the player's R6 character stands on a rune circle. Full screen, no viewport box. A
  parchment panel in a green and gold frame holds the left side; the character is centred in what is left. Dragging the
  scene turns the camera all the way round, the wheel, a pinch or the right stick's up and down zooms. Each step has its
  own framing, and picking anything answers on the stage at once.
  1. **Face & Hair**: skin, eyes, mouth, marks, hair, hair colour. Framing: head and shoulders.
  2. **Attire & Movement**: shirt, trousers and their colours, one accessory, the trim colour; Idle, Walk and Run play
     the R6 clips on the stage and save nothing. Framing: full body.
  3. **Bloodline & Aura**: the roll (below). Framing: full body from a little lower.
  4. **Finalize**: first and last name from lists, with a dice button (a new player starts with
     a random one); bloodline, passive and bonuses; Begin Journey, which ignores presses for 0.7 s after the step opens.
  Back on step 1 returns to the book. Back and Next ignore presses for 0.35 s after a step opens, so a double tap moves
  one step.
- **Way in**: Continue pulls the player into the book: a ring spreads from the button, the left page goes blank, scraps
  stream to the plate and the book rushes up until the plate fills the screen, then a flash and a dark fade. Begin
  Journey does it on the stage: the panel slides away, the aura flares, the camera pushes in, a flash. Then the camera
  and controls return on the spawn pad:
  within 120 studs of the `Hub` Waystone facing the vista, elsewhere the way the character faces. First-timers get the
  hint "Find the Forge" (held back while a new save is still on the arrival hill; refined weapons then point to the
  north-east gate) until the first forge starts, they reach an anvil or
  walk 500 studs.

Rules:
- The open book and the panel are flat ScreenGuis, not SurfaceGuis, so text stays sharp and taps work. Buttons are 44 px
  or taller; a screen under 520 px high uses the compact layout, a taller one scales the full layout.
- While the menu is up the player attribute `InTome` is true (client only), every other ScreenGui is hidden and Ambience
  lights the study; on the stage `InStage` is true as well and Ambience holds a clear moonlit night. Everything the menu
  made is destroyed on the way in, even if the menu errors.
- The menu waits up to 100 s for the save on "Opening your page...", longer than the server's own 90 s limit, which kicks
  with "please rejoin": a returning player never sees the new-player menu because a save is slow. Past 100 s (a server
  that neither loads nor kicks) it goes on without the save, so it never traps a player. A save that lands later
  brings Continue and the saved look back into the open menu; if the player is already in the world, only the parts of
  the look they picked are saved over it, and `Funnel.IntroDone` waits until they have a bloodline.
- `GuiService.ReducedMotionEnabled`: no tilt, page turn, roulette, camera flight or shake; fades and cuts only.
- The right page turns over for the New Journey warning and the credits, and back to the picture when they close.
- New Journey on an existing save warns, then opens the stage. It changes looks, name and bloodline only: gold, items and
  story stay. A full reset is not built.
- Begin Journey needs a bloodline once the save is loaded; without one it leads to the roll.
- R6 only: no rig choice, body scale or gender swap, so animations, hitboxes, auras and limb gear fit every player. No
  path or element choice either: identity is the bloodline.

Appearance (server `Appearance`, saved key `Appearance`, one id per kind): the kinds are `Looks.KINDS` = skin, eyes,
mouth, mark, hair, hairColor, shirt, shirtColor, trousers, trousersColor, accessory, accent, first, last, and the choices
are ids in `src/shared/Looks.luau`. `src/shared/Dress.luau` puts them on the real character and the stage's alike. The
menu sends `Appearance.Set(look)` once, at Begin Journey (2 a second); the server refuses a look with a missing kind or
an id not in `Looks`, and copies only the known kinds. A saved kind that is missing or unknown falls back to its default
alone. Player attributes `Look_<kind>`. Migration 3 to 4 turns the old `face` into eyes, mouth and mark, and the old
`outfit` into shirt, trousers, their colours, the accessory and the trim.
The name is picked from lists, never typed, so there is nothing to filter: with both parts chosen the server sets the
character's `Humanoid.DisplayName`. Old saves have none and keep the account's display name.
Every player is the same character (owner, 2026-12-22): the game's own R6 rig `StarterPlayer.StarterCharacter`, starting
from `Looks.DEFAULT`, on the stage and in the world. A player's Roblox avatar is never shown
(`StarterPlayer.LoadCharacterAppearance` is false). Faces are decals stacked on the head, clothes are see-through detail
templates over the body colours; both are painted by `tools/book/paint_looks.py`.

Bloodline step: name, rarity, passive, bars for health and speed, free rolls left and the price. The real odds of the next
roll are in a tooltip on "Odds" (hover, tap or gamepad focus). A reroll asks
first, and "Yes" ignores taps for 0.7 s because it sits where Roll was. The names spin while the character gathers light,
then the server's result lands with a border in the rarity's colour, a burst, a pose, sound and sparks; a tap skips the
spin. Server rules: `docs/spec/SYSTEMS.md` "Bloodline".

Abuse: the client sends no price, chance or result. A roll names the bloodline the player was looking at, so a repeated or
late request is dropped. The charge, roll and save change happen in one server step with no yield. Looks and names change
nothing in a fight.

## Settings (2026-12-24)

Client `SettingsPanel`, opened with Tab, from the HUD menu and from the tome. Four tabs, one page each: **Audio** (Master,
Effects, Interface, Ambience, 0 to 100), **Graphics** (quality tier, minimap size, frame rate and ping), **Controls** (the
keys of the input in use, under Movement, Combat and skills, Interface) and **Players** (the server's player list; the
Roblox one is off). A row is as tall as its text, so rows never overlap. The wax seal closes the window.

Values are whole numbers in `PlayerSettings.RANGES` (`MinimapSize`, `MasterVolume`, `SfxVolume`, `UiVolume`,
`AmbienceVolume`, `MusicVolume`), saved by server `Settings` under the key `Settings` through `Settings.Set(key, value)` (4 a second, key
and range checked) and mirrored to the player attributes `Setting_<key>`. The client scales `AudioMix.BUSES` with the
volumes: Effects = `Sfx` (spell sounds of `FireballFx/Kit` too), Interface = `Ui`, Ambience = `Ambience` and `Beds`, Music = `Music`. `QualityPc` and `QualityPhone` (0 Auto, 1 High, 2 Balanced, 3 Low) keep the graphics quality button's
choice, one for a touch screen and one for everything else; the button reads e.g. "Auto (Balanced)". On a
gamepad, left and right on the d-pad move the selected slider by 5% of its range, B closes the window, the d-pad's world
keys (splint, beacon, use item) are off while it is open, and closing it gives the focus back to what was selected before.

**Quality tiers.** The button shows Auto, High, Balanced or Low (the attribute `QualityTier` keeps the ids `Ultra`,
`Balanced`, `Performance`). Auto steps by frame time; a tier picked by hand is kept for next time (`QualityPc` / `QualityPhone`, see Settings). Numbers are in
`VisualDirection.TIERS`. Balanced and Low hide small scenery far away (small = no part larger
than `CULL_SIZE`, so trees and landmarks stay; it fades over `CULL_FADE` studs and nothing inside 250 studs changes).
Low also has flat water with less mirror and no painted clouds. Only this client's view changes.
Terrain grass blades: High draws them, Balanced only without touch, Low never. A game script may not write `Terrain.Decoration`, so `Quality` moves every terrain material slot built on `Grass` to `LeafyGrass` in the same colour on that client only (steps, surfing and the breeze treat `LeafyGrass` as grass).

## Shared moments (2026-12-13)

The four "everyone sees it" moments the owner chose for the hub. All session-only.

### Forge stage (Forge, server and client)

- The anvil stands on a two-step stone dais (r 9 and 6) in the forecourt so a crowd can gather round and watch (world build, no code).
- Every client, not only the forger, sees an Epic-or-better result: the light pillar, an ink burst and gold motes at the anvil, and hears a bell toll from the anvil (3D). The camera shakes only within 30 studs of the anvil. The forger still gets the rarity climb first.
- A mutation adds a ring of particles in the mutation's colour around the floating display.
- Sound: an anvil strike on every landed strike, a brighter ring while White-hot, a glass-crack and falling shards on a shatter, a short rising stinger for the forger during the climb.

### Finest this server (Forge server, Finest client)

- The server keeps this server's three best forges: higher rarity rank first; at equal rank one with a mutation first; then the earlier one (the first to forge it keeps the place). `Forge.better(a, b)` in `src/shared/Forge.luau` decides, with a spec.
- After each result it writes `ItemName`, `Rarity`, `Mutation`, `Forger` on the `FinestPlinth` whose `Place` matches (1 to 3). Entries stay when their forger leaves; they reset with the server.
- Client: each plinth shows the item floating (the `ForgeDisplay` tinted by rarity) and a label with the name, rarity, mutation and forger. A new first place (not the state at join) toasts "Finest this server" with the item and forger.

### Starfall (new server system and client system)

- While `Weather` is `Starfall`: the first star falls 20 s after it starts, then every 90 to 150 s. The server picks a random `StarLanding` (not the last one; if none, a point within 40 studs of the `WeatherCentre`) and sends `Starfall.Fall` to all: `(position: Vector3, landsAt: number, label: string)`, `landsAt = now + 4`.
- At `landsAt` the server places a shard (tag `StarShard`, anchored, no collision) with a ProximityPrompt "Take a star shard" (hold 0.5 s, distance 10). It lasts 60 s. Each player takes at most one shard per star and holds at most one at a time: the server checks the character is alive and within 12 studs, and refuses with a reason otherwise. Taking sets the Player attribute `StarShard = true` (server).
- `Starfall.Taken` (server to that player): `(ok: boolean, message: string)`.
- Forge server: when a blade is banked and the forger has `StarShard`, the mutation is `Starforged` and the attribute is cleared. A shattered or cancelled forge keeps the shard. The shard is lost when the player leaves.
- Client: a toast "A star is falling" naming the label; a tall light beam at the landing point during the 4 s warning (visible from the Spawn Terrace); a streak from the sky to the point; a flash, particles and an impact sound on landing; a shake within 60 studs; a glow on every `StarShard`; a small chip "Star shard: your next forge is Starforged" while the player holds one.
- Debug (Studio only): `DebugWeather = "Starfall"` already starts the weather.
- A cheater can only take a shard when near one; a shard only changes the mutation, never the rarity.

### Photo spot (PhotoSpot client) and the dawn and dusk bell (Ambience client)

- Each `PhotoSpot` gets a client ProximityPrompt "Take a photo" (distance 8). Photo mode hides every other ScreenGui of the player and the core UI (restoring exactly what was on before), shows a book-page border and a caption ("Day N · <weather> · <Label>", N counted from `CycleStart`), and plays a shutter sound. It ends when the character moves more than 2 studs, or with the small close button or B on a gamepad. The player keeps control of the camera.
- At dusk (18:30) and dawn (6:00) every client hears three bell tolls (2D, quiet), and the `NightGlow` lights switch on at dusk (off at dawn) in a wave spreading from the `WeatherCentre`, about 40 studs per second.

### Sounds (client)

`src/client/Sounds.luau`: `Sounds.play(name: string, at: (BasePart | Vector3)?, volume: number?)` plays one sound with the Audio API (AudioPlayer to an AudioEmitter in 3D, or to an AudioDeviceOutput in 2D) and cleans up. Names: `Anvil`, `AnvilMiss`, `Reveal`, `Bell`, `StarFall`, `StarImpact`, `ShardTake`, `Shutter`, `Rumble`, `Boing`, `Splash`. A name with no id plays nothing.

`src/client/Systems/Soundscape`: one looping AudioPlayer per loop (`FountainLoop`, `FireLoop`, `CrowdLoop`, `BirdsLoop`, ids in `AudioMix.IDS`, which `Sounds.IDS` aliases) feeds an AudioEmitter on every `AmbientLoop` part, full volume within 30% of the range, then fading to silence at the range. `BirdsLoop` fades out at night (silent from 20:00 to 05:00, by `Lighting.ClockTime`). The hub's dress tool tags the plaza and rill basins, the forge chimney, the campfire and braziers, the Provisioner's counter and every other tree trunk.

### Audio mix

`src/shared/AudioMix.luau` (checked by `AudioMix.spec.luau`) holds the mix as data. `IDS` (every sound name -> asset id, so replacing a sound is one edit), `BUSES` (Master, Sfx, Ui, Ambience, Beds, Music; gains 0..1) and `CUES` (sound name -> bus, base volume, +/- PlaybackSpeed `jitter` up to 0.15). `Sounds.play` volume = (explicit `volume` argument, else cue volume, else 1) x bus x Master; PlaybackSpeed = 1 +/- random jitter. New cues with no asset id yet play nothing: `UiClick` (every `Theme.button` press), `QuestChime` (StoryQuest chapter banner), `Thunder` (storm lightning flash, random 0.4-2.5 s later), `Whoosh` (dash and double jump, 3D at the character), `Hit`.

Ducking: `Sounds.duck(seconds)` dips ambience to `DUCK.level` (0.5, about -6 dB) over `DUCK.attack`, holds, then releases over `DUCK.release`; overlapping calls extend the hold. `Sounds.ambienceGain()` returns Master x the current duck for loops and beds, which also apply their own bus. Fired on the waystone ascent and on the Chronicler's `ChronicleBell`.

Soundscape additions: a `WindLoop` bed outdoors (scaled by `WIND.townScale` in town zones) and a `NightLoop` bed weighted by 1 - daylight, both on the Beds bus and inert while their id is empty. `ONESHOTS`: one task picks a day or night pool sound every `minGap`..`maxGap` seconds and plays it in 3D `minDist`..`maxDist` studs from the camera with a linear rolloff to silence at `range` (the emitter's default inverse-square curve would mute it), never one of the last `noRepeat` picks (`Raven`, `Owl`, `WindGust`, `StoneCreak`, `DistantHowl`); none underground and none above the clouds. `REALM_BEDS`: the sky isles and the underworld each have a bed of their own (`HalcyonLoop`, `EmberLoop`), weighted by `Realms.halcyonShare` / `underworldShare` at the camera and eased over `BED_BLEND`; crickets fade with `CloudAtmosphereConfig.groundShare`, so none are heard up there. Base volumes level each asset by its RMS measured in Studio.

Region beds and one-shots (`AudioMix.REGIONS`): each region has 2D loops of its own, eased in and out over `BED_BLEND` on the Beds bus. The key is `AudioMix.regionKey` of the camera: the sky isle, the zone's own row, its kingdom's, `Sea` past the play square, else `Wilds`; `AudioMix.spec.luau` lists the zones and places that sound like `Wilds` on purpose. `AudioMix.heardAt` finds that zone: a place that has only a card (`WorldLayout.PLACES`) counts too when it has a row of its own and its card is the one shown there (`ShotRules.placeAt`). The four delve halls have a quiet bed and no music, so the meadow above them is not heard underground; the Great Waterfall has one bed and one track for its pool and its bank; the Snowfield Camp and the Snow Heights have the snow wind, no birdsong bed; Harbour Reach has the strands' wind and gulls. Outside every zone `AudioMix.heightShare` fades it: the land's at the clouds (`CloudAtmosphereConfig.groundShare`), `Sea`'s between 200 and 600 studs up, its gulls stopping at 400. While the player has `InTome` (the title book's study) there is no region bed, wind, crickets or one-shot; wind and crickets come and go over `BED_BLEND` there and at a cave's mouth. A bed whose loop fades at its ends (`CoastLoop`) has a second player half a length behind. A region with `shots` plays those (`REGION_SHOTS`: every 8 to 24 s, 30 to 110 studs off) instead of the world's pools: for example `Gulls` on the shores and islands and `FarHammer` in Ashford (the forge minigame keeps `Anvil`). `AudioMix.pick` never repeats one of the last two unless the pool has nothing else.

Music (`Soundscape/Music.luau`, ids, levels and rules in `AudioMix`): at most one track, cross-faded on the Music bus. `AudioMix.musicFor` names the track the place asks for, in this order: none inside a tavern (within 60% of a `TavernLoop`'s range, where its band is the music) or underground; the eclipse (workspace `Eclipse` >= 0.5); the capital's day theme while the player has `FirstArrival`; none in a `silent` region; the region's own `music`; the capital's day or night theme (the `HubLayout` square, held 60 studs past its edge); else the forest theme. On the sandstone plateau at night there is no music, only the wind, unless the eclipse has it. Night is `daylight` under 0.5. A track that ended rests `MUSIC[name]` to twice that many seconds (60 to 120; the eclipse 5 to 10) with the ambience alone; the boss theme loops. A track left for more than `REVISIT` (20) seconds starts from its beginning, else it carries on. A place may share the track of the land around it (the Castle has the capital's day theme).

`AudioMix.direct` says when that track sounds. Entering a region (`REGIONS` key) fades by its `kind` (`CHANGE`): a village 6 s; a `special` place takes the music out in 1 s and leaves its bed alone for 10 s, also when its track is the one already playing, but not when the player comes back within `REVISIT`; anywhere else 4 s. A new track where the player already stands (an eclipse, nightfall) only cross-fades. A living boss (a `BossId` model, not one with `Awake` = false) within `BOSS_RANGE` (150 studs) of the camera goes over all of this: the music goes in 0.5 s and the ambience drops to 35%, then 0.9 s of silence, then the boss theme, which holds until the camera is 270 studs from the boss that brought it (`LEAVE_MARGIN.boss`; any other boss counts only within 150): an entrance starts with the player up to 130 studs off, and a zoomed-out camera then stands up to 128 studs behind them. After the fight: a 1 s fade, 2 s of silence, and the region's track over 6 s.

`BossShot` (boolean attribute on the local player, client only): BossPresentation sets it to true while a boss's entrance shot runs and clears it after. Music only reads it: while it is true the silence before the theme lasts until the shot ends (0.9 s at least, 1.7 s at most). A shot that starts when the silence or the theme is already on begins the silence again; only its start does, so an attribute that is never cleared changes nothing more.

`AmbientLoop` names: `FountainLoop`, `FireLoop`, `CrowdLoop`, `BirdsLoop`, `ForgeLoop`, `WindmillLoop` (silent until a builder tags a part), `TavernLoop`, `StreamLoop`, `CoastLoop` (two players half a length apart, because the recording fades), `WaterfallLoop`, `WaystoneHum`, `NoctisWindLoop`, `MineLoop` and `BellTower`; an unknown name warns once and stays silent. A builder may place any of them: tag a BasePart, set `Loop`, and `Range` if the default (`Soundscape.LOOPS`) does not fit. Four are heard in some places without a part, so place them elsewhere: `CoastLoop` along the outer coast and `WaterfallLoop` at `WorldLayout.FALLS` (one source each follows the camera), `NoctisWindLoop` in Noctis, `MineLoop` in the mines and at the Crystal Mine Gate. `BellTower` (`Soundscape/Bell.luau`, default range 900) strikes `TowerBell` at dawn, noon, dusk and midnight (at dawn and dusk after the small bell's tolls) and, while `Weather` is `Storm`, a slower, lower stroke every 60 to 90 s; the farther the camera, the lower the low-pass. Over the snow ground (high on the north ridge and east edge) `SnowWindLoop` is heard.

Voices, loading and space (client): `Sounds.play` keeps at most `VOICES.max` one-shots (`VOICES.touch` when `UserInputService.PreferredInput` is Touch); when full an Ambience-bus sound is not started and any other stops the oldest Ambience one-shot, else the oldest (`AudioMix.voiceAction`). The list is pruned by `IsDescendantOf(game)`, and Debris destroys a one-shot that never fired `Ended` after `VOICES.fallback` seconds (15, past a 12 s tail). A 3D one-shot with a `range` that starts farther than `range` from the camera is not started. Soundscape plays a loop only while an emitter is within its range + 10 studs of the camera (checked once a second; parts that streamed out leave the list) and its volume is above 0, and a bed only while its volume is above 0. `Sounds.preload()` (`AudioMix.PRELOAD`) creates and keeps an AudioPlayer per first-minute sound, which loads its Asset (AutoLoad). `Soundscape/Space.luau` puts an AudioEqualizer and AudioReverb between the camera's default AudioListener and its AudioDeviceOutput (untouched when either is missing) and blends over `SPACE_BLEND` seconds to `AudioMix.SPACES` (`Open` bypassed, `Plaza` in the Hub zone within 150 studs of the origin, `Cave` when the zone's layer is not Overworld, `Water` when `Underwater.share()` > 0.5; `Hall` waits for interiors).

## Map secrets and play (2026-12-13)

The four map ideas the owner chose. All session-only. A player's blessing for the forge is one Player attribute `ForgeBlessing` (a mutation id) set by the server; `StarShard` stays as it is.

### FogPaths (server and client): the ghost bridge

- Server: every `FogBridge` part has CanCollide true only while `Weather` is `Fog`, false otherwise (set at start and on every change).
- Client: the parts fade in over 3 s to `RevealTransparency` when Fog starts and out when it ends, and flicker during the last 10 s before `WeatherEndsAt`, so nobody is surprised (the chasm below has water and a way back, no death).
- `FogShrine` gets a server ProximityPrompt "Light the veil candle" (hold 1 s, distance 10). The server checks: Weather is Fog, character alive and within 12 studs, no `ForgeBlessing` and no `StarShard` already held. Then `ForgeBlessing = "Veiled"` and `FogPaths.Blessed` (server to that player): `(ok: boolean, message: string)`.
- Forge server: at the result, `StarShard` first (Starforged), else a `ForgeBlessing` string sets that mutation and clears it.

### Giant (server and client): the sleeping giant's omens

- Server: every 180 to 360 s writes workspace attributes `GiantStir` (`"Hand"`, `"Head"` or `"Breath"`) and `GiantStirAt` (server time, now + 2), so every client sees the same stir at the same moment.
- Client: at `GiantStirAt` plays that stir on the tagged parts, locally with TweenService on the pivot: Hand, the fingers curl up to 6 degrees and back over 4 s; Head, a 3 degree turn and back over 6 s; Breath, the head and hands rise 0.5 studs and settle over 5 s. Plus a low rumble (`Sounds` "Rumble") and a tiny camera shake for players within 300 studs.
- The eyes (`GiantEye`) open (fade in, a cold glow with a PointLight) while `Weather` is `Storm` or `Starfall`, and shut when it ends.

### Playground (server and client)

- `BigBell`: server ProximityPrompt "Ring the bell" (distance 10); one ring per 8 s for the whole server; per player at most one per 8 s. `Playground.Bell` (server to all): `(bell: BasePart, by: string)`. Clients swing the bell locally and play `Sounds` "Bell" at it.
- `Bouncy`: when the local character touches one, the client sets its vertical velocity to `Power` (0.4 s cooldown, a small squash of the part locally, `Sounds` "Boing").
- `Zipline`: client ProximityPrompt "Ride" (distance 8); the local character travels from the part to `EndAt` along a slight sag at 60 studs/s and is released at the end with its forward speed; Jump drops off early. The character is client-owned, so no server step.
- `Updraft`: while the local character's root is inside the part's box, the client keeps its vertical speed at least `Power`, so it rides to the top and pops out; wind streaks rise through the box. Used for the gorge (fallers ride back to the rim), the wind column to the watchtower top and the sea-wind columns up the coast cliffs.
- Vines (2026-12-22, #77, the owner's answers from a swinging-vine tutorial reference: both a swing vine and a climb vine, no stamina, in the Sylvana forest, across gorges and rivers and up to cliff secrets, and letting go gives a fresh double jump and glide). Numbers and the pendulum maths live in `src/shared/VineConfig.luau` (pure, checked by `VineConfig.spec`); the sites are built from the terrain by `tools/world/MapBuilder/WorldVines.luau` into `Workspace.Map.OpenWorld.Vines` (run after `WorldTerrain`; not yet in `WorldAll`), and the two secret spots are `WorldLayout.VINE_SPOTS`. Props are Kenney CC0 meshes from `ServerStorage.KenneyKit` (`docs/CREDITS.md`) where uploaded, part-built stand-ins until then.
  - Swing vine, catch (client): no prompt and no key. While the local character is in the air (Freefall or Jumping, so a glide counts) and its root comes within `CATCH_RADIUS` 3.5 studs of the lower `CATCH_SPAN` 60% of a resting vine (down to the root's hanging height), it grabs that vine. Only vines within 60 studs are tested, and only while airborne; the near list is refreshed every 0.25 s. No catch while `PlatformStand` (zipline, surf board), with the Player attribute `Surfing` set, with the character attribute `Ragdolled`, or within `REGRAB_COOLDOWN` 0.6 s of letting go of that vine (0.1 s for any vine, so a release can reach the next vine). The catch keeps momentum: the swing angle and its speed start from the root's offset from the anchor and the part of its velocity along the swing, and the root eases onto the swing over `CATCH_BLEND` 0.15 s. `Sounds` "Whoosh" plays.
  - Swing (client, kinematic like the zipline): `PlatformStand`; the root hangs `Length + HANG` (3) studs from the anchor in the vertical plane of the anchor's LookVector, at angle θ from straight down: θ'' = -(g / L) sin θ - `DAMPING` (0.15) θ' + `PUMP` (2.4) |m| sign θ', where g is `workspace.Gravity`, L = `Length + HANG` and m = `Humanoid.MoveDirection` · LookVector: any input along the swing pumps the way the swing already moves, so a held W (or S, for a player crossing back facing the other way) swings higher on both sides, on keyboard, the stick and the touch thumbstick alike; from rest (|θ'| ≤ 0.05) it pushes the way the input points. A steady push `PUMP` m was tried first: holding W only tilted the swing forward (playtest: 4 to 27 studs past the anchor, never back under it). The pump stops once the swing has the energy to reach `MAX_ANGLE` 75 degrees (θ'²/2 + (g / L)(1 - cos θ) at or above (g / L)(1 - cos 75°)), so a pumped swing slows to a turn at the top; a swing past it (a fast catch) stops at 75 degrees and falls back. Without that cap a held pump met the stop at up to 87 studs/s and turned back in one frame (playtest 2026-12-22; the spec fails on it). The swing places the root itself, so nothing solid would stop it: each step a sphere of `BODY_RADIUS` 2 studs is cast from the last position to the new one against everything collidable but the swinger's character; on a hit the step is undone and the swing turns back at `BOUNCE` 0.3 of its speed, so a swinger pushes off a wall, a trunk or the rim instead of passing through (in the playtest Mistfall1's back swing went through the hub tower). The root faces the way it was moving along the swing when it caught. Integrated each Heartbeat in steps of at most 1/120 s, so the arc is the same at any frame rate. No stamina.
  - Let go: a fresh Jump press (Space, ButtonA, the touch jump; a jump held from before the catch does not count). Velocity = the swing velocity x `RELEASE_MULT` 1.1 plus `RELEASE_UP` 22 studs/s up; `Sounds` "Whoosh". The Humanoid's air control would cut a jumper to walking speed at once (seen in the playtest: 26 to 16 studs/s in 0.1 s), so the flat part of that velocity is held each Heartbeat until the character lands, swims or climbs, presses Jump afresh (Movement's double jump keeps it, a glide takes over), something pushes it faster (a dash), it catches another vine, or `CARRY_TIME` 1.5 s runs out. Movement resets its double jump, air dash and glide whenever the humanoid is not in Freefall or Jumping, so they are fresh after a vine, and the press that lets go is not a double jump (the humanoid is still PlatformStanding when Movement sees it). The swing also ends, keeping the current velocity, on death, respawn, the vine leaving the DataModel (streamed out), the Player attribute `Surfing` being set, or the root moving more than 20 studs from where the swing put it in one step (a waystone trip or a teleport).
  - Look: the `Rope` model turns about its anchor (`RopePivot` = anchor CFrame x `CFrame.Angles(θ, 0, 0)`) to the hands of anyone swinging on it within `DRAW_RANGE` 300 studs; for the local swinger from its own θ, for another player from their root's offset (the character attribute `OnVine`, and only while that root is within `Length + HANG + 6` of the anchor). A resting vine within `SWAY_RANGE` 150 studs of the camera sways `SWAY_ANGLE` 3 degrees at 0.35 Hz, phased by its `VineId`. While anyone swings (R6), their shoulders' `Motor6D.Transform` raise both arms up the rope, set each `PreSimulation` after the Animator.
  - Hint: the first time this session the local character is within 40 studs of a swing vine, a Banners toast: "Jump into a vine to swing / Jump again to let go".
  - `Playground.Vine` (client to server): `(vine: Instance?)`, the `Anchor` just caught, or nil on letting go (Net rate limit 4 per second). The server accepts a vine only when it is a BasePart tagged `SwingVine` with a string `VineId`, the character is alive and its root is within `Length + HANG + 15` of the anchor. It sets or clears the character attribute `OnVine`; a new character starts without it. Cosmetic only: a cheater can only make a vine near them point at themselves on other screens. Movement stays client-side as for the zipline. No saved data.
  - Climb vine: an invisible, collidable `TrussPart` (2 studs wide, 1 stud off a cliff face or trunk) with ivy on the face (no collide, query or touch), in a Model `ClimbVine_<id>`. Characters climb it with Roblox's own Humanoid climbing (keyboard, gamepad and touch alike), and step off at the top onto a ledge. No stamina, no code, no tag.
  - Sites (`WorldVines`): Mistfall Ravine east of the World Tree road viaduct (1650, 1155), three swing vines 34 studs apart on the old rope line between the beams of two ruined bridge towers, which stand on the rims 12 studs to one side of the swing line so no swing or throw toward a rim meets a tower (the far one stood in Mistfall3's arc at 26 degrees when they were on the line), an `Updraft` (Power 60, 24 studs wide) from the lowest floor under it at the foot of the hub-side wall, 16 studs upstream, up to y 80, so a faller rides out onto the hub rim on foot (playtest: on the rim 2 s after leaving the floor; the first 16-stud column 25 studs from the rim needed a glide), and a climb vine from the water up the Sylvana wall to Mistfall Hollow, a ledge with a campfire under a rock overhang 30 studs downstream; the World Tree's west face between two buttress roots, a climb vine from the meadow (y 131) to the Seedkeeper's Ledge, a timber deck on the trunk at y 215, and two swing vines from a bough 45 studs above it that carry a player out over the meadow (no fall damage; glide down); the Mossrun channel near (-3365, -525), where the river runs 20 studs below its banks, two swing vines from a leaning dead tree. Mistfall Hollow and Seedkeeper's Ledge are zones in `WorldLayout.ZONES`, listed before the zones that hold them (the first match wins), so the first visit is a Memory Book entry with its Memory Shards and Chronicler line.
- Splash: when the local character enters water falling faster than 60 studs/s, a splash burst and `Sounds` "Splash" at the point (visible to that player; good for clips).

### Secrets (server and client): the runes and the sundial

- Each `HiddenRune` gets a server ProximityPrompt "Read the rune" (hold 0.5 s, distance 8). The server checks the character is alive and within 10 studs and, for a `GoldenHour` rune, that the clock (WorldClock.phaseAt) is between 16.2 and 18. It records the index per player (session) and sets Player attribute `RunesFound` (count). `Secrets.Rune` (server to that player): `(index: number, found: number, total: number)`; a refused GoldenHour read sends `Secrets.Hint`: `(text: string)` ("The rune is dark. It wakes in the evening light.").
- At 7 of 7: Player attribute `RuneAura = true`.
- Client: toasts ("Rune 3 of 7"), a GoldenHour rune glows only from 16.2 to 18, the `RuneDoor` parts stop colliding and fade for the local player once `RunesFound` reaches 7 (character collision is simulated on its own client), and every character whose player has `RuneAura` shows a faint gold rune particle aura to everyone.
- A cheater who can teleport could read every rune: the reward is cosmetic and a view, so that is accepted.

## Waystones (2026-12-13): GTA-style fast travel

Blockout prototype. Unlocks last for this session only (no saving). Friends are Roblox friends and Party members in this server; there is no in-game party system.

### Shared data (`src/shared/Waystones.luau`, checked by `Waystones.spec.luau`)

- Timings in seconds: `ASCENT` (three stepped rises), `PAN` (the aerial pan with a cloud wipe), `DESCENT` (three stepped drops), `SHIELD` (spawn shield after arrival). The server moves the character at `ASCENT + PAN / 2`, the middle of the cloud wipe.
- Rules: `USE_RANGE` (studs from a stone to open it or travel from it), `COOLDOWN` (seconds between trips), `COMBAT_LOCK` (seconds after taking damage before a trip is allowed).
- `Waystones.refusal(state): string?` is pure. It returns why a trip is refused, or nil. The state holds the target id, the player's unlocked set, the stone they stand at and its distance, now, the last trip, the last damage, alive and travelling.

### Server (`src/server/Systems/Waystones`)

- Each `Waystone` gets a server ProximityPrompt ("Waystone" / its `Label`, hold 0.3 s, distance 10).
- A trigger is accepted at most once per second per player (`OPEN_THROTTLE`); only triggers in range and not mid-trip count toward it.
- Triggering the prompt checks that the player is alive and within `USE_RANGE`, then unlocks the stone for the player. The first time, the server fires `Waystones.Unlocked` to that player: `(label: string)`.
- It then fires `Waystones.Open` to the player: `(fromId: string, stones: { {id, label, unlocked, position} }, events: { string }, friends: { {name, nearId} })`.
- `events` are short lines from world state:
  - the weather (`workspace.Weather` when not Clear)
  - a fallen star (any `StarShard`, named by its nearest stone)
  - the giant stirring (`workspace.GiantStirAt` ahead)
- `friends` are the players in the server who are Roblox friends of the player (`IsFriendsWith`) or share a non-empty `PartyId`. Each comes with the id of the stone nearest their character.
  - The list is built from cached friend checks only (cached per pair). A pair not yet known is checked in the background and shows on the next open. A failed check is not cached. On join the server pre-checks the joiner against up to 10 other players (`PREWARM_LIMIT`).
- `Waystones.Travel` (client to server): `(targetId: string)`. The check accepts only a string of at most 40 characters that names an existing stone.
- The handler then runs `refusal`. A trip is allowed only when:
  - the target is unlocked and is not the stone the player stands at
  - the player stands within `USE_RANGE` of a stone they have unlocked
  - `COOLDOWN` has passed (it starts when a trip starts, so an aborted trip uses it up too, and restarts when a trip arrives)
  - the player has taken no damage in `COMBAT_LOCK` (the server watches Humanoid health drops itself)
  - the player is alive and not already travelling
- A refusal fires `Waystones.Refused` `(reason: string)` to the player.
- When a trip is accepted, the server picks the landing: the stone's `Landing`, moved at random up to `ARRIVAL_SPREAD` (5) studs sideways and up to half that outward from the stone, so a crowd does not stack; it keeps the plain `Landing` when the ground there is more than `ARRIVAL_STEP` (2) studs higher or lower. Then it:
  1. sets Player attribute `Travelling = true`
  2. anchors the HumanoidRootPart on the server, so the player cannot fall, move or be hit while frozen
  3. starts `RequestStreamAroundAsync(landing)`
  4. fires `Waystones.Go` to the player: `(targetId, from: Vector3, to: Vector3, startAt: number)` (server time)
  5. fires `Waystones.Burst` to all: `(position, "Depart")`
- At `startAt + ASCENT + PAN / 2`, the server raycasts down at the landing (only parts that collide, so the floating Book over the hub dais is not ground), pivots the character onto the ground facing away from the stone, and fires `Waystones.Burst` `(position, "Arrive")`.
- At the end of `DESCENT`, the server unanchors the character, gives a ForceField and Player attribute `SpawnShield` (the server time it ends) for `SHIELD` seconds, and clears `Travelling`.
- If the player dies or leaves mid-trip, the server cleans up at once.
- Cheats:
  - The client sends only the target id; everything else is server state.
  - A teleport exploiter can stand next to stones to unlock them. That only saves walking (nothing is rewarded), so it is accepted.
  - The combat lock stops players from using a trip to escape a fight.

### Client (`src/client/Systems/Waystones`)

- `Waystones.Open` shows a Theme panel, built for phone size first, with:
  - the stones: unlocked ones are buttons, locked ones show "Undiscovered"
  - the event lines
  - the friends list: each name and the stone they are near
- Choosing a stone fires `Waystones.Travel`.
- `Waystones.Go` turns controls off and sets the camera to Scriptable, then plays three stages:
  1. Ascent: three quick rises, each with a shake and a whoosh, as the atmosphere thickens, ending in a bird's-eye view. The view widens by 12 degrees in the last 0.35 s, just before the wipe.
  2. Pan: high above, from the start to the target, with a cloud wipe that covers the screen at its middle. The move and the streaming happen behind it.
  3. Descent: the view narrows back in 0.25 s; three drops, the last one behind the shoulder at the landing. Before the last drop, it waits for the character to be near the landing (at most 3 s more).
  - Under reduced motion there is no shake and no change of the view angle.
- After the descent, the camera and controls come back. If the character is removed mid-trip, they come back at once.
- `Waystones.Burst` plays a flat ring of light on the ground and a 3D sound, for clients whose camera is within 300 studs. "Depart": the ring opens (from 4 to 24 studs in diameter, in 0.5 s) and streaks fly up (24, on a phone 10). "Arrive": the ring closes in. Under reduced motion the ring only shows and fades, and no streaks fly. `Waystones.Unlocked` plays the opening ring and the streaks at the stone, with a shaft of light from its crystal. A burst can take a phone up to 3 beams over its 20 for at most 0.5 s, until the world's god rays give way.
- Resonance (`Waystones/Beams.luau`): a soft shaft of light stands over the nearest stones not found yet (6, on a phone 3) in the camera's own layer, and fades out between 400 and 60 studs; nothing shows while the save loads. Within 30 studs of any stone but the hub's, a ring turns round its foot (still under reduced motion), with 4 motes a second (none on a phone). All of it takes only the beams the other effects leave (`EffectBudget.waystones`).

## Frontier (2026-12-14): regions, week locks, dev bypass

The open world is split into regions; regular players can only be in regions open this week. Data is `src/shared/Frontier.luau`, checked by `Frontier.spec.luau`.

- Regions, as (x, z) seeds (moved 2026-12-16 for the 8,192 stud world, north is -Z): `meadows` (0, 0), `solarian` (2700, -2700), `sylvana` (2900, 2600), `draconic` (-2700, -2700), `cyber` (4200, 0), `noctis` (-3700, 300), `astral` (-400, 2900), `harbour` (-2900, 2900), `sea` (0, 4200). `regionAt(x, z)` is the region with the nearest seed (Voronoi), so borders are the bisectors between seeds.
- Week: `CURRENT_WEEK` (1). A region is open when `opensWeek ~= nil and opensWeek <= week`: every mythic region week 1 (astral and sea since 2026-12-20, the south coast; solarian, sylvana, draconic, noctis and harbour since the same day, the open-world brief), and `cyber` (the Sunscar Plateau) since 2026-12-26 (#243). Nothing is sealed in Week 1.
- Admin rule (live servers): only the accounts in `src/server/Admins.luau` bypass (`Admins.has(player)`, a frozen list of UserIds that never reaches a client; `docs/spec/PHASE1.md`, Admin list). The server asks it on every check. The Player attribute `FrontierBypass` (bool, set at join) is only a hint that keeps the client from drawing the haze; no server check reads it.
- Studio rule: in Studio nobody bypasses, so playtests meet the barriers. `workspace` attribute `DebugFrontierOpen = true` opens every region for everyone (read on every check, and only in Studio, so a saved attribute never opens a live server).
- Seals: a `FrontierSeal` part is in collision group `FrontierSeal`; its `CanCollide` is false and its `Transparency` 1 when its `Region` is open (or `DebugFrontierOpen`), else true with the Transparency it was built with, saved once in its `BuiltTransparency` attribute (2026-12-20: an open region's wall is gone, not just passable). Characters of bypassing players are in group `DevCharacter`, which does not collide with `FrontierSeal`. Placement (2026-12-20, `tools/world/MapBuilder/WorldBarriers`): one wall on every Voronoi border between two regions that open in different weeks, along the exact bisector clipped to the world square (+-`HALF`), tiled in segments of at most 2000 studs (12 thick, y -100 to 800), named `Seal_<later>_<earlier>_<i>` and tagged with the later region. With every region opening in Week 1 there are none now. The builder asserts the middle of each border has the two regions on either side. A week flip needs no rebuild: a server that starts with a higher `CURRENT_WEEK` hides the walls of every region open by then; rerun the builder only when a region's seed or `opensWeek` order changes.
- South coast (2026-12-20): with astral and sea open, players walk south past the Forest Well through the Astral forest (no road yet south of the Well) down to the beach (since the coast polish the land slopes to it; before, a cliff of about 300 studs stood above it and players glided down) and Waystone `SouthShore` ("Southern Shore", (-300, 3832)) takes them back. The beach runs into `harbour` (south-west) and `sylvana` (south-east), both open since the Week 1 open-world change (2026-12-20). Invisible `EdgeWall_*` parts (no tag, built by `WorldBarriers` with the seals, y -100 to 1948) stand on the world edge at +-`HALF`, so a swimmer or a glider off the sky islands cannot leave the terrain. Opening astral also opens the Forest Well (zone and Waystone `WellHouse`), the Starlight Abyss lift below it (Waystone `StarlightAbyss`) and the chapter steps that point there, and the map kiosk lists Astral under "Open now" (accepted by the owner, 2026-12-20). The east coast (`cyber`, the Sunscar Plateau) is open too (2026-12-26).
- Sea look (2026-12-21, #45, from the owner's surfing reference; client-only, no remotes or saves): the nearer the camera is to the south or east coast (`max(x, z)`), the more the look moves toward the sea. Ambience mood `Sea` (a clear, bright sky with white cumulus, by day only) fades in from `PLAY_HALF - 300` and is full at `PLAY_HALF + 100`. Seascape blends `Terrain.WaterColor` and `WaterTransparency` from the place's values to `SEA_WATER` as the camera nears any coast (`Islands.shore` from 1,100 studs inland of the waterline to 100, eased over 3 s; since #53 every edge is sea, while the `Sea` mood stays south and east), so inland water (the hub rivers, Noctis away from its shore) keeps its own colour; the ocean tiles beyond `HALF` match it. By day in dry weather sparkles glint on the sea between the camera and the sun, and every surfing character (Player attribute `Surfing` set) within 300 studs of the camera that moves faster than 3 studs/s at a terrain water surface trails white foam and spray; swimmers get no wake (2026-12-21: the round foam read as white circles coming off a swimmer) (rates scale with speed and the quality tier; on a phone a surfer leaves only the two white trails of the board). Nothing here changes what a player can do, so there is nothing for the server to check.
- Southern Sea (2026-12-21, #45, owner's answers from the surfing reference: sea about 2,000 studs past the old edge, V to surf, a page board, islands with zones, a waystone and treasure). `src/shared/SeaLayout.luau` (spec `SeaLayout.spec`) holds the sea's bounds (`SOUTH` = `HALF` + 2048, the whole width), its islands (Gullstone Cay, Driftwood Key, Inkwell Atoll, Farshore), the Quill Stacks and lone stacks, the rock arch, the Sunken Tome on Farshore and the sea chests, plus the pure `groundAt(x, z)` that the Edit-mode builder `WorldSea` writes as terrain: deep floor (about -56) with lighter shoals round islands and a reef along the outer edges, where the client ocean (Seascape) takes over. Each island has a discovery zone in `WorldLayout.ZONES` (and the Quill Stacks one), and Waystone `Farshore` ((0, 5480), by the Tome) brings surfers home. A broken pier east of the Southern Shore waystone runs from the beach out to surfable water. A surfer stopped by an `EdgeWall` at the sea's outer edge gets a toast ("Unwritten waters"). The south `EdgeWall` moves to `SOUTH`, and the east and west ones run to it. Seascape draws no ocean tiles over the playable sea, and no far islands or mountain mass to the south: the sea's horizon stays open sky. The terrain water runs on one chunk past the sea's edges under the ocean tiles, over a reef 24 studs down (shallower, the far terrain drew it as a dark line across the horizon). Client `SeaLife` (local only, no remotes) swims dark-blue fish schools and whale-like giants just under the surface and floats planks and leaves near the camera while it is over the sea, fewer on lower quality tiers.
- Plateau look (#238, client-only): over the sandstone plateau (`PlateauLayout.weight`) the day turns golden and almost cloudless (Ambience mood `Plateau`); it fades out at night and in any weather.
- Edge sea (2026-12-21, #53, the owner's answers): the sea runs round the whole map, so the land leads into it instead of ending in mountain walls and the ocean seems to go on to the horizon. `WorldHeight` drops every side into the sea just past `PLAY_HALF`. Only the Draconic and Solarian shores (the north side, and the west and east sides north of their realm borders, about z -1,900 to -1,300) are sea cliffs with a beach at their foot, the seal mountains behind them. Every other shore is a beach (coast polish, the owner's answer, 2026-12-21: from 400 studs inland the seal mountains hid the sea on 99% of the edge). There the land stays under a slope that rises from the sand, gently at first and steeper inland (`COAST_RAMP` 0.08 plus `COAST_CURVE` 0.00012 per stud squared, up to `COAST_BAND` 1,300 studs in, rolling up to 18 studs up and down so the band keeps a shape), a hill above it pressed to at most 20 studs over it: from the outer slope the shore below is in view (offline, terrain only with no trees counted, at camera height 400 studs in, the sea shows on 84% of the south, 60% of the east, whose rest is its cliff stretch, and 39% of the west, where the Mossrun valley runs along the shore). No marsh pool forms where the slope pressed the ground down (a pool at the low layer's level hung over it). The last 250 studs ease to the sand (100 within 220 studs of a river). A lake that a river ends in takes the river's level (the MossMouth lake stood 11 studs above Mossrun's end, SilverMouth above Silver's). The sand meets the water about 100 studs past `PLAY_HALF`, on a line that wanders up to 70 studs. Play heights change only in that coastal band; `WorldReground` moves the props there onto the new ground. `WorldCoast` puts lighthouses on the cliff tops (on a beach shore at the top of the sand, 86 studs taller, so the lantern shows over the slope) and broken piers on the beaches of every side, solid where a swimmer can stand. Below each cliff lighthouse a sea-wind column (`Updraft`, Power 80) runs from under the water at the cliff foot to above the cliff top, so a swimmer under any cliff can ride back up; a pulsing ring on the water marks its foot and mist rises up it, seen from well out on the water. Coast discovery zones (the owner's answer: zones and a waystone, no gold): Mossmouth Strand (west beach), Lantern Sands (the south beach lighthouse), Sylvan Strand (south-east beach) and Stormwatch Light (the north cliff-top lighthouse, from y 100, reached by its sea wind); Waystone `Mossmouth` ((-3620, 950)) stands on the west beach. Rebuild order for an edge band: `WorldReground mark`, `WorldTerrain`, `WorldSea rows`, `WorldSea apron`; then, in a later call, `WorldSea dress`, `WorldReground apply`, `WorldCoast`. Near `HALF` the floor sinks to a reef 24 studs down, and `WorldSea "apron"` carries the water 2,176 studs on past the north, west and east edges (beside the Southern Sea rows too), as far out as the Southern Sea runs (128 studs under the second tile ring), so the client ocean tiles start only in their second ring on every side; a 128-stud apron left a ruler-straight seam about 420 studs off the shore. Every tile ring has one colour: a paler step per ring drew thin lines across the horizon from the cliff tops. Seascape draws no far land masses, so the horizon is open sea and sky on every side. The whirlpool rift and the sunken ruins stay, and the terrain water near any coast blends to the sea colour. The Sea sky mood stays on the south and east, so the regions' own skies stay elsewhere. Swimmers and surfers can reach the `EdgeWall` on every side. A surfer stopped there, or a swimmer within 60 studs of it (once, until they are 200 studs back), gets a toast ("Unwritten waters"); nothing marks the wall from afar, so the sea still seems to go on (the owner's answer). No `FrontierSeal` wall stands in this sea while every region is open; the walls of a region that opens later would run out to the `EdgeWall`, from y -100 to 800, so no one could swim round them.
- Surfing (client `Surf`, server `Surf`, numbers in `src/shared/SurfConfig.luau` with a spec). V, ButtonX or the touch button "Surf" (shown only while it can start) toggles the page board. Start needs `IntroDone`, a live character whose root is within `START_TOLERANCE` of the ride height over sea-level water (`SEA_Y`), and at least `MIN_DEPTH` of water under it. While surfing the humanoid is PlatformStanding and a LinearVelocity plus an AlignOrientation on the root drive it: the heading turns toward the move direction at up to `TURN_RATE`, speed eases up to `SPEED` while moving and coasts down without input; Jump hops (`HOP_SPEED`) and lands with a splash; no stamina is used and Movement's dash, sprint and glide do nothing meanwhile. It ends on V or the button again, when the water ahead or under is shallower than `MIN_DEPTH` (the player steps off and runs up the beach), on death or respawn, or when the root jumps far in one step (a waystone or teleport). A rock ahead stops the board with a bump and keeps the player on it. The board pushes with at most `FORCE_G` (6) body weights, so a surfer bumps another player instead of flinging them. Notes (Banners toasts): the first time a ride could start this session, "Surf the sea / Press V" (X on a gamepad, "the Surf button" on touch); a refused V press, "Wade out into deeper water to surf"; a ride ended by shallow water, "Too shallow to surf" (at most one note every 3 s).
  - `Surf.Set` (client to server): `(on: boolean, mode: "Page" | "Sword" | nil)`; a missing mode is `"Page"`. The server checks the types (Net rate limit 4 per second), and accepts `true` only while the character is alive and, for `"Page"`, its root is between `SEA_Y - 8` and `SEA_Y + 12`; for `"Sword"`, where `SurfConfig.noSword` allows it (outside the hub square, the HubSafeZone box, and the dark of the caves) and not `Ragdolled`. It sets the Player attribute `Surfing` (`"Page"` or `"Sword"`, or nil when off), and clears it on death, respawn and leave. The attribute is cosmetic: every client draws the page board, round bow spray (scaled by the `QualityTier`, as the swim wake; the wake drops its own spray under a surfer), foam trails that fan out and, above half speed, sparkling droplets bright enough to bloom, under any surfing character within `LOOK_RANGE`. For the rider only, the field of view widens with speed (up to `FOV_ADD` at full speed) and the camera rolls a few degrees into carved turns. A cheater can only show a board on themselves; speed stays client-side as in Movement. No saved data.
  - Local only: field of view widens by `FOV_ADD` above half speed, wind specks stream past, and the ride sound follows speed (`WindLoop` plus the sea `FountainLoop` until a surf loop is chosen); start plays `Whoosh` and `Splash`.
- Sword surfing (2026-12-21, owner's sword-surf reference and answers: one V key, anywhere outside the hub, no stamina, speed only from slopes, a fast crash ragdolls and costs a little health worked out on the server). The same Surf systems; numbers in `SurfConfig.SWORD` with the pure `slopeAccel`, `nextSwordSpeed`, `crashDamage` and `inHub` (spec `SurfConfig.spec`).
  - Start: V, ButtonX or the touch "Surf" button. Where the page board can start (deep sea) it rides the page; otherwise it rides the sword when the character is alive, past the intro, standing on dry ground within `GROUND_REACH` under its feet, not swimming, outside the hub and the caves (`SurfConfig.noSword`), and past the crash cooldown. In the hub the note says "The hub is no place for sword riding". The first time the player stands on a slope of about 12 degrees or more outside the hub, a toast says "Ride your sword: press V on a grassy slope and let it carry you down". The ride starts with the run's own speed, so a sprint carries into it.
  - Ride: PlatformStanding, the same LinearVelocity and AlignOrientation as the page. The board follows the ground (a spring onto it plus its rise along the heading), tilts with the slope and leans into turns, and leaves the ground over a crest and falls under gravity until it lands. Speed comes only from the slope: `slopeAccel` (`PULL` 0.35 of gravity along the slope, about 18 studs/s² on 15 degrees) minus `FRICTION` 6 and `DRAG` speed² x 0.0012, up to `MAX_SPEED` 96; flat ground slows it, uphill stops it. The move keys steer at `TURN_RATE` 1.8 rad/s; without input the heading drifts downhill at `FALL_LINE_TURN` 0.5. Jump hops. It ends on V again, below `STOP_SPEED` 4 for `STOP_SECONDS` 1, on water under the board ("Swords sink: press V out at sea for a page"), on entering the hub or the dark of a cave, on death, respawn or a teleport.
  - Walls: a ray ahead at chest height and just above the board. A steep hit (normal Y under 0.5) at `speed x into` (the head-on part) of `CRASH_SPEED` 40 or more crashes; slower head-on it stops (above 12 studs/s with a light shake and the `Hit` sound); glancing (into under 0.7) it slides along the wall at 70% speed.
  - Crash, client: fires `Surf.Crash(impact)`, ends the ride, puts the humanoid in the Physics state with a bounce off the wall and a tumble, `Feel.hit("large")` (shake, hitstop, `Hit`), `StarImpact`, and a local burst of dust, grass bits and sparks at the hit. After `RAGDOLL_SECONDS` 1.8 it gets up; no ride starts for another `CRASH_COOLDOWN` 1.5 s.
  - `Surf.Crash` (client to server): `(speed: number)`, a finite number 0 to 1000 (Net rate limit 2 per second). Accepted only while `Surfing` is `"Sword"`, the character is alive and the player's last crash was more than `RAGDOLL_SECONDS + CRASH_COOLDOWN` ago. Damage is `crashDamage(speed)`: 0 below `CRASH_SPEED`, else `DAMAGE_MIN` 6 plus 0.4 per stud/s above it, at most `DAMAGE_MAX` 25, with the claimed speed capped at `MAX_SPEED`; `Humanoid:TakeDamage`, so a ForceField protects. The server clears `Surfing` and, if the character lives, ragdolls it (`Surf/Ragdoll.luau`): every limb Motor6D but `RootJoint` is disabled for `RAGDOLL_SECONDS` and replaced by a limited BallSocketConstraint (70 degree cone, 40 degree twist), with a hidden collider (70% of the limb, no collision with the torso) so the limbs land on the ground; the character attribute `Ragdolled` is true meanwhile and blocks a new sword start. Abuse: a cheater can only hurt themselves, at most 25 health every 3.3 s, or skip the crash and its damage, which only their own client could enforce anyway. Movement stays client-side as for the page.
  - Visuals for every client within `LOOK_RANGE`: a broad steel blade (1.2 x 6.8 studs) with a diamond tip, a thin matte gold inlay, a brass guard, a leather grip and a pommel at the tail; thin wind streaks off its edges and, above 10 studs/s, grass bits and dust kicked up behind (other riders kick up half of it between them, and none on a phone). Local only: the field of view widens up to `SWORD.FOV_ADD` 14, the camera banks into turns, wind specks stream past and `WindLoop` follows the speed.
  - The ride pose is Animate's idle. A pose for the sword (crouched, arms out) is open, for omivie's character animation work.
  - Server checks (Phase 1, both boards): every `WATCH_SECONDS` 1 the server compares a surfer's flat travel with the board's top speed (x 1.3, plus `LAG_STUDS` 30 for late packets) and checks that a page is still near sea level and a sword is still where swords may ride. Two misses in a row clear `Surfing` (the client then ends the ride) and refuse `Surf.Set` for `BAN_SECONDS` 5; fall damage and the teleport checks apply again. `Surf.Set` is also refused while the character falls faster than `FALLING` 20 studs/s, and the client does not start a ride then, so surfing cannot cancel a fall.
  - No sword from x `WALL_X` -620 east to the hub for |z| <= 550 (the capital's west wall): a ride from the vista hill ends there.
  - No dash and no zipline while `Surfing`.
- The Inkdeep and sea monsters (2026-12-22, #90, from the owner's brief: a deeper sea to travel, things to find over and under it, monsters by depth). Layout in `src/shared/SeaLayout.luau`, monsters in `src/shared/SeaMonsterData.luau`, each with a spec.
  - The basin: `INKDEEP`, one stepped basin about 1,050 studs across between the atoll and the two eastern corner stacks. Flat shelves at y -112 and -192 and a floor at -282, joined by bare rock slopes, so a dive always has a next stop. The floor stays above y -300, where the underground begins. The rest of the sea keeps its -56 floor. Built by `WorldSea` ("rows" 2 6 25 30, then "dress"); it is a discovery zone in `WorldLayout.ZONES`.
  - Things to find: `POIS`, built by `WorldDeep` into `Workspace.Map.OpenWorld.Deep`. A line of bell buoys leads from the Southern Shore to the Inkdeep and two more mark the western crossing (they bob, and their lanterns light at night); the Inkdeep Light stands on the corner stack with a sea wind up its south face; three paper reefs; the wreck of the Marginalia on the first shelf; the Sunken Cloister on the second; the Drowned Scriptorium on the floor. The wreck and the Scriptorium each have a sea chest (100 and 200 gold, once per player). `Realms.CHESTS` are paid the same way.
  - Monsters (server `SeaMonsters`): one shared body for each `SPAWNS` entry. Reef Snapper at the reefs, Lantern Eel at the wreck, the cloister and the eastern shelf, and the boss The Blotwyrm over the floor. Each wanders round its home, goes after the nearest swimmer inside its leash, marks a sphere where that swimmer is, and bites it `windup` seconds later; `SWIM_SPEED` is slow enough that every mark can be left in time (the spec holds this). A player on a shore, a boat or a page board is never a target and never bitten. With no player within `WAKE` it stands still at full health; `CALM` seconds without a target heal it.
  - Rewards: when one dies, whoever fought it gets their part of `gold` (10, 30, 300) by the ledger of the land bosses ("Boss credit"), and from the Blotwyrm one `WardenSigil`; who only watched gets nothing. A hit counts only from where the monster could bite back (`Data.reaches`: inside its leash, with water it keeps to straight above or below and within `strikeRange`; it hunts by the same rule). Nothing lies in the water for another player to take. It returns after `respawn` (90, 180, 600 s). The Blotwyrm is tagged `MiniBoss`, gives everyone it pays the Memory Book entry `mini:The Blotwyrm`, and its fall goes into the server's book; the ordinary monsters give no entry and write no note.
  - Server checks: movement, targets, bites, health and pay are all the server's, and there is no remote. Abuse considered: hitting from a rock out of reach (it heals once it has no target and has not struck for `CALM` seconds), standing near while others fight (pays nothing), hitting it from the safe water above, from a shelf it cannot enter or from outside its leash (counts for nobody), farming (respawn times keep it below the land mini-bosses).
  - Client `SeaMonsters` (local only): the body follows its head in a chain, the mark fills until the bite, and a burst of ink shows the death.
- Sea chests (server `SeaTreasure`, client `SeaTreasure`). Each `SeaLayout.CHESTS` entry is a chest model tagged `SeaChest` with attribute `ChestId` and a ProximityPrompt "Open" (built by `WorldSea`; an entry without `island` lies on the sea floor). On Triggered the server checks the id is in one of its chest tables (`SeaLayout.CHESTS`, `Realms.CHESTS`, `PlateauLayout.CHESTS`, `SiteChests`), the root is within `CHEST_RANGE` of the chest model (3D) and the player has not opened it, then records it and pays `gold` with `Inventory.addGold` (the amount comes only from that table). The chests of the special places (`SiteChests`) pay 60 to 120 gold. A wild-site chest (Wild sites, Chests) is recorded at once and pays through `Loot.drop` instead: its gold and one `LOOT` roll, kept as an unpaid drop while the wallet or bag is full. Saved key `SeaTreasure` = `{ opened = { [chestId]: true } }`; the Player attribute `SeaChests` lists the opened ids (comma-separated) so the client shows those chests open and toasts "+gold" when one is added. No remote.
- Pullback: every `CHECK_PERIOD` (1 s) the server checks each non-bypassing live character. In an open region it remembers the root CFrame. In a locked one it pivots the character to the last good CFrame (3 studs up) and zeroes the root velocity (with no last spot: the Landing of the `Hub` Waystone, else (0, 40, 178), also 3 studs up), then fires `Frontier.Blocked`. The walls stand on the border itself, so a walker never gets in: a root in an open region within `TOUCH` (10 flat studs) of a locked border also counts as blocked (the toast and the `seal:` entry, no pullback; 2026-12-20), once per walk up to it: again only after the root has been farther than `TOUCH` at a check.
- Falling out of the world (2026-12-28): the engine destroys the body at `workspace.FallenPartsDestroyHeight` (-2000), and a Humanoid with `RequiresNeck` off (`Death`) does not die of that, so a living player used to hang in the sky with no body for good. The same 1 s loop now gives anybody (admins too) whose living character has had no `HumanoidRootPart` for two checks in a row a new character: at the usual spawn, or on the arrival hill while `FirstArrival` is on. A character that had already died is left alone; the engine respawns it after `RespawnTime`. The fall is not a death: `Deaths` does not count it, no shards spill, and the new body starts with full health and mana and no cooldowns. Accepted limit: a cheater who moves his own body below -2000 gets out of a lost fight that way, as he would by leaving the server.
- Sky (2026-12-16): a character whose root is at or above `SKY_Y` (900; the terrain peaks near 764 and the border walls end at 800) is never pulled back, and `Frontier.allows` is true there, because the sky archipelago and the player islands are reached only by portals. Its CFrame becomes the last good spot only while it stands on something (`FloorMaterial` not Air), so a player who falls into a locked region below is pulled back onto the island, not into the air. The client draws no haze up there.
- `Frontier.Blocked` (server to client): `(regionId: string)`, at most once per `BLOCKED_COOLDOWN` (3 s) per player. The client shows the toast "Coming Soon: <region name>" with the region's line.
- Haze (client): every 0.25 s, unless `FrontierBypass`, `lockedEdge(x, z, week)` gives the distance to the nearest border with a locked region. Within `WARN_DISTANCE` (150 studs), the `FrontierTint` ColorCorrectionEffect in Lighting tweens from white toward that region's tint and Saturation toward -0.2 as the distance goes to 0; it is neutral outside. Lighting.Atmosphere is not touched (Ambience owns it). In the same window a local veil part (300 × 400 × 4, its top 80 studs above the higher of the root and the ground at the border, invisible, no collide, query or touch; a SurfaceGui sheet on its player side fades out toward the top) stands 14 studs past the nearest point of that border (beyond the 12-thick wall), faces the player, follows them along it and takes the region's tint; its transparency goes from 1 to 0.45 as the distance goes to 0. So every reachable stretch of a locked border shows a barrier before the pullback, not only the passes with seals.
- Signs (client): each `FrontierSeal` with `ShowSign` true and a locked region gets a BillboardGui (size in studs, MaxDistance 400) reading "COMING SOON" over the region name. Week 1 has no locked region, so it has no signs. For a region that opens later `WorldBarriers` sets `ShowSign` on the segment of each border nearest the hub and gives it a `SignAt` Vector3: the ground 14 studs in front of the wall on the open side, 20 studs up, found by a raycast when the builder runs. The client puts the sign there (`StudsOffsetWorldSpace`); a seal without `SignAt` gets it 6 studs above its top.
- Cheats: there is no client request to abuse. A teleporting exploiter can stand in a locked region for at most `CHECK_PERIOD` before being pulled back.

## Vistas and week areas (2026-12-14)

- `Workspace.Map.Week1_MythWorld`, `Week2_CyberInfiltration`, `Week3_HybridConvergence`, `Week4_UnwrittenRift` are areas with `Owner` = `jackon-jn`. Content for a week goes in its area.
- `<Week>.Vistas` holds the far landmarks, one per kingdom, built once in Edit: SolarianCitadel (north, scaled 1.6), CyberSpire with its skyline cluster (east, Week 2 area; parked in `ServerStorage.ParkedAreas` until Week 2, because the Week 1 hub is pure myth era: move the folder back to `Workspace.Map` when Week 2 opens), NoctisCastle (west), WorldTree (north-west), DraconicVolcano (north-east), AstralRift (south-east), HarbourLighthouse (south-west).
- Each landmark is a Model with `ModelStreamingMode = Persistent`, the `Skyline` tag and attribute `KitAsset` = `Vista_<Name>` (the Blender mesh that replaces the greybox). Parts are anchored, with no collision, queries, touch or shadows.
- Low graphics quality: the engine stops drawing far parts and far terrain, so `Ambience/Skyline.luau` draws each `Skyline` model as flat frames in a BillboardGui. Neon parts keep their own colour and transparent parts stay transparent. A tree (its `Impostor` folder holds `LobeClump` parts: the World Tree) draws trunk and roots as one tapered outline, each limb as a thin bar and each round crown as a true ellipse, all hazed with the sky. A part with attribute `Peak` is drawn as a peak with sloped flanks, 1.4 studs out per stud down, or its own `PeakSpread` (the Astral Rift crystals use 0.15, so they read as thin spikes and not as pyramids). Once a landmark has its kit mesh, its greybox parts move, hidden, into a child Folder `Impostor` (old transparency kept in the attribute `Transparency`), and Skyline draws those instead of the mesh.
- Daytime haze (2026-12-21, Meadow Gold under the "Mix" rule): `Ambience/Palettes.luau` holds one clear warm `DAY` look from 09:30 to 15:30: Atmosphere Density 0.22, Haze 1.3, cream haze (222, 208, 182) fading to a soft blue horizon (168, 186, 206), broken white cumulus (cover 0.5, density 0.55) with blue sky between, warm shade (104, 98, 92). The 07:30 key is a warm sand haze for the sunrise; from 15:30 it grows into the golden afternoon (`GOLDEN`). Lairs, far landmark zones and the night keep their own dark moods. Weather overlays (Rain, Storm, Fog) still thicken it with cloud cover 0.85, 0.95 and 0.9.

## The Unwritten hub (2026-12-15)

Replaces the first hub layout (the old pieces are in `ServerStorage.MapArchive.SpawnHubOld`, tags removed and listed in their `ArchivedTags` attribute). North is -Z: the gate opens onto the bridge over the gorge to the Wilds; south of the Sanctuary Archway a pine hill rises to a small overlook, reached by the SouthHill stair straight up from the archway (`StarLanding` "the overlook" is on it). The old town on the south cliff (Arrival Vista, DescentPath, cliff houses, spire, cascades) is archived in `ServerStorage.MapArchive.SpawnHubSouth`; the Lake playground and stair S14 up from the town stay. The old gorge parapet (PlazaRim) and stair S11 are archived too: the new wall and the Spawn Terrace stand there. Town floor: terrain at y = 2, x -200 to 200, z -78 to 125.

Folders in `Workspace.Map.SpawnHub` (one per district, built once in Edit):

| Folder | Holds | Centre (x, z) |
|---|---|---|
| `CentralAltar` | Archived 2026-12-15 (now `CenterSpawn`, below). Was: 3-tier round dais (r 30, 22, 14), gold channels, a low pedestal (`Readable` NarratorBook, the read prompt) under the floating open Narrator's Book (21 by 15, centre y 24, pages turned toward the Spawn Terrace, in a Persistent model because the intro falls into it), 4 water basins, lamp ring, plaza paving r 50, the hub `Waystone` (id `vista`, label "Narrator's Square") on the west edge at (-45, 0), landing at (-36, 0), `WeatherCentre` | 0, 0 |
| `SpawnTerrace` | Archived 2026-12-15; its spawns and the Forge path inlay retired earlier. Was: round terrace r 28, top y 12, stairs toward the altar and a north stair down to the gold-inlaid Forge path (straight north along x -122 to the forecourt, the anvil in view the whole way), 3 SpawnLocations on gold rune rings facing 22 degrees east of north (the first frame holds the anvil, the Book and the gate), balustrade and side rails on both flights, signpost, waist-high map table (`Readable` TownMap), benches, planters | -135, 80 (old stair S11 archived) |
| `TrainingGround` | fenced yard 70 x 50 (the west gate gap z 55-67 and the east gap z 78-90 line up with the shrine steps) with 3 dummies and the counter dummy, archery targets along the south fence, hay, weapon rack (`Readable` YardRack), Pyro brazier, Hydro trough, Electro lightning rod; Wind Shrine (3 tiers r 20, 14, 8, 4 monoliths 30 tall, floating crystal at y 34, both above the east wall, `Readable` WindShrine) | yard 105, 65; shrine 170, 95 |
| `ForgeAndMarket` | 2-storey forge with chimney, forecourt with the anvil on a two-step dais (`ForgeAnvil`, in a Persistent model so the client always has it for Forge.Result), quench barrel, coal, weapon racks (`Readable` ForgeRack), the three `FinestPlinth`s and the racks either side of the Forge path, clear of the line to the anvil; four stalls on the west road (`MarketStall` + `Bouncy` awnings) | forge -155, -28; forecourt -125, -20 |
| `InnAndCafe` | 2.5-storey inn with patio and sign, cafe pergola, the post and vault station (`Readable` Storage) | inn -60, -60; cafe -24, -62 |
| `GuildHall` | 2-storey guild hall with porch and bell tower (the `BigBell` moves here), Book Club board (`Readable` BookClub), library square with five Ledger statues and the quest board (`Readable` QuestBoard) | hall 140, -20; library 60, -55 |
| `FortifiedGates` | Archived 2026-12-15 (the concept image has no walls). Was: gatehouse with open doors at (0, -80), crenellated walls with catwalks along z -80 and x +-202 (one stair up to the north catwalk east of the gatehouse, x 28-47), round towers at the corners and every 100 studs; five kingdom banners on the gatehouse's town face; two posterns in the north wall (x 60 and 156) over the old stairs down to the riverside dock | |
| `LandscapingAndProps` | roads, the Sanctuary Archway (0, 126) between the two waterfall rills, the event bulletin (`Readable` Bulletin) at (-10, 66) since 2026-12-15, the Memory Book (`Readable` MemoryBook) beside the Forge path at the foot of the north stair, well and garden, trees and lamps. Archived 2026-12-15: the Bloodline ring (five crystals, no roll), the storyteller stage with its banner, the Club Court (183, -24: paving, a stone and four blank banner poles) and the five crystal clusters by the south road | |

Lamps and windows carry `NightGlow`. Floating pieces carry `Hover = true`. The three `IntroCamera` parts are in a Persistent model too.

Later passes, each run once in Edit, in this order (their scripts were deleted on 2026-12-28 and are in git history):
- South cliff: archives the old town on the south cliff into `MapArchive.SpawnHubSouth`.
- South hill, in three steps: turn the cleared terraces into one pine hill with the SouthHill stair and overlook behind the Sanctuary Archway, then lay back the banks either side of the stair.
- Concept sheet (place version 195): matches the owner's concept sheet. Terracotta roofs, per-trade awning colours (Provisioner red/tan, Alchemist blue/white, Curio green/white), the Wind Shrine crystal as a cube on its corner, golden Book pages with ink lines and six floating pages, the two-storey stone and timber forge (`ForgeFrame`; the round ForgePavilion and Hearth kits go to `MapArchive.SpawnHubRefs`), 429 terrain cells of lawn between the streets, the cafe's herbs, potions, brick oven and pot (`InnAndCafe.CafeDress`), a round arch in the gatehouse (`FortifiedGates.GateArch`, opening still 20 wide and clear to y 12), and neon spawn runes. Sets `RefsMatched`.
- Concept sheet, second pass (place version 196): after a reviewer compared captures with the concept images. Grey stone walls (every Cashmere limestone part of `FortifiedGates`); collidable wooden catwalks with a rail on the town side of every wall segment except the one the wall stair climbs (`FortifiedGates.Catwalks`, deck top at the coping, y 16.6), braces and posts as trim, and two arrow slits per wall face (`FortifiedGates.ArrowSlits`). The club banners move 2.5 west to clear the east catwalk. A fountain on the altar's top tier (`CentralAltar.Fountain`: non-colliding water, a collidable rim at radius 11.6, lily pads, a spray from the pedestal). The forge's south wall goes to `MapArchive.SpawnHubRefs2`; three timber posts and a beam hold the open front, the furnace mouth gets a warm light, and the chimney gets smoke. Sets `RefsPass2`.
- Gazebo (2026-12-15, the owner's gazebo concept image): the altar becomes `CenterSpawn`: plaza paving r 52, a four-step marble dais (top y 6.2), six columns under twin crossing gold arches, blue banners, four braziers at 16, -16, 164 and 196 degrees on r 33, the Book raised to centre y about 58 with two spinning rune rings and eight floating pages, and a hovering grimoire on an octagonal pedestal at the centre, which is now the hub `Waystone` (landing (0, 6.3, 9), inside the colonnade). Six rune spawn pads (`SpawnPads`, tag `SpawnPad`, a marker no code reads) on r 42 hold the SpawnLocations, each facing the centre; the Spawn Terrace spawns retire. A gold `ForgeGuideLine` runs from the north-west pad along the West Road (z -21) to the forge forecourt. West (`WestDistrict`): enchanting pedestal and anvil sign at the forge, potion shop, the bulletin board on the front avenue. East (`EastDistrict`): cooking shop, guild crest and lanterns, archery targets in the training yard. `WorldMapKiosk` front-right at (20, 58): its table is a `Readable` with the page `WorldMap`, built from the Frontier regions (open now, opening soon, still sealed). `Landmarks` is renamed `BackgroundVista`. Replaced pieces go to `MapArchive.SpawnHubGazebo`; greybox pieces a kit will replace carry `KitPlanned`. Sets `GazeboRetheme`. After review (Gate 1): the Book's parts are not queryable; a gold `GuideRing` (r 47, 2 wide) touches every pad and meets the 2-wide `ForgeGuideLine`; the old terrace inlay is archived; the anvil, bottle and roast signs hang 3x size flat on the walls facing the plaza; the pedestal and grimoire are 1.5x (grimoire centre y 15.8, gold cover); the bulletin board stands at (-10, 66) beside the front avenue.
- Vistas (2026-12-15): `BackgroundVista` gets a waterfall from the white castle (`CitadelFalls`), smoke and glow on the volcano (`VolcanoFx`), gold leaves on the World Tree and floating rocks round it (`WorldTreeIsles`, static). Sets `VistaUpgrade`.
- Gazebo kit (2026-12-15, Phase 2 after Gate 1): every `KitPlanned` greybox becomes its GazeboKit or DistrictPropsKit mesh. The dais steps and the kiosk base and table stay as invisible colliders (the table keeps `Readable` WorldMap), and those meshes are dressing (no collide, query or touch), so landings and feet meet the same shapes. The grimoire `Cover` stays as the invisible hub `Waystone` with the mesh inside its model, and that model is Persistent like every Waystone model; the rune rings and pads keep their models and `Hover`/`Pulse`; six banners hang outward, one per column; the pads lose the light pillar for rising gold motes and a soft camera-facing gold beam, and their SpawnLocations sit on the pad top (y 3.0). The enchant crystal keeps its hover, sparks and light, the cauldron its steam; the cooking-shop smoke sits on the chimney. 18 `Bush_A` replace the hedges; the guide ring and forge line turn flat bright gold. Replaced parts go to `ServerStorage.GreyboxBackup.GazeboHub`. Sets `KitSwap`. After Gate 2, the castle waterfall was widened to 140 studs (56 read as a thin line from the plaza). The Waystone prompt reach is 12 studs (was 10), since the grimoire hovers about 6.6 studs above a standing player; `USE_RANGE` stays 14.
- Concept image (2026-12-15, the owner's "Aevrathos" concept image: "clean up the old leftover modules and make it like the picture"): archives what the image does not have into `ServerStorage.MapArchive.HubConceptMatch` (each piece keeps `From` and its tags in `ArchivedTags`; nothing is deleted): `FortifiedGates`, `SpawnTerrace`, the beacon towers at the bridge's north end, the old book-stack tower in `BackgroundVista`, the gold dome over the gazebo, and the storyteller stage, Club Court, Bloodline ring and crystal clusters from `LandscapingAndProps`. Builds two crossing stone arches with gold trim over the gazebo (`CenterSpawn.Gazebo.StoneArches`), stone pedestals under the four braziers, and a gothic grey stone Book Tower across the gorge at (-300, -800) (`BackgroundVista.BookTower`, scaled 1.3, about 450 tall, `Skyline`, lit windows with `NightGlow`, a gate with statues and stairs); trees and grass in its footprint are archived too. Restyles the forge (stone ground floor, slate roof), the cooking shop roof (red clay) and the road cobbles (lighter warm stone), and recolours the ridge impostors (near ones green, far ones blue-grey). Sets `ConceptMatch`. The tower stands no nearer because the Wilds wolf den is at its foot.
- Green hills (2026-12-15): the mountains you see from the hub are terrain (the `Ridges` models only hold impostors for low graphics). In the meadows region plus a 300-stud band past each border on the hub side, every Rock, Slate, Snow or Glacier voxel that shows (cliff sides too) becomes Grass where the slope is under 4 (about 76 degrees) and Rock where it is steeper: green hills with grey cliffs, as in the image. Only materials change, not shapes; a second run changes nothing. The terrain before it is in Gameeee place version 206. Far ridges inside other regions keep their snow. In the meadows a slope now stays grass up to `Kit.grassSlope` (about 2.2 rise over run, varied by noise) and is rock above it; `WorldTerrain` and `WorldGrass` both read that rule, and `WorldGrass "hills"` applies it to a map that is already built.
- Runes (2026-12-15): sets every `HiddenRune` that floats more than 2 studs above the ground down onto it (keeps x, z and rotation, sinks 0.5). Runes 2 (-36, 318) and 3 (-80, 105) stood on the archived south overlook and descent path and were out of prompt range from any ground.

### Readables (server and client)

Pages live in `src/shared/Readables.luau` (`Readables.PAGES[page] = { action, title, lines, grant? }`), checked by `Readables.spec.luau`: every page has an action of 1 to 24 characters, a title and 1 to 8 lines; `grant`, when set, is one of `Readables.GRANTS`.
- Server: for every `Readable` part (now and added later) it makes a ProximityPrompt (key T, as on every prompt in the world: E is an ability; `ActionText` = action, `ObjectText` = title, range 10, no line of sight). On `Triggered` it checks the player's character is within 14 studs of the part; a page with `grant` then sets that player attribute to true (session only).
- The page `WorldMap` (the plaza's map kiosk) names a kingdom region only once the player has found a zone in it (`Readables.worldMapLines`, from `ZonesDiscovered`), as the map itself does. Only saved zones count: a place with only a card (Harbour Reach, the Astral & Abyssal Enclave) fills no line. The Sunscar Plateau is named from the start: it has no zone to find.
- Client: when its own player triggers a `Readable` prompt, it shows the page on a sheet of paper (`Theme.paper`) with the wax seal to close it; walking more than 16 studs away closes it.
- `lore = true` (optional, boolean) on a page: reading it also records Memory Book entry `lore:<PageKey>` (chapter "Lore", note = the page title), once per player.
- Wind Shrine hook for omivie: page `WindShrine` grants `ShrineWindSlash`. The ability itself is not built here; omivie's ability code reads that attribute.

## Landmark portals (2026-12-20)

Big landmarks get an entry hook: a door part, an arrival point inside, and one server system `src/server/Systems/LandmarkPortals`. No new remote.

| Tag | On | Attributes | Read by |
|---|---|---|---|
| `LandmarkPortal` | BasePart, the doorway | `LandmarkId` string; `Title` string (the prompt's object text); `EntryMode` "Seamless" or "InstancePlace"; `ReturnSpawnCFrame` CFrame (where leaving puts you); `LockedByFlag` string ("" = open, else the name of a player attribute the server sets that must be `true`) | LandmarkPortals |
| `InteriorAnchor` | BasePart with the same `LandmarkId` | `LandmarkId` | LandmarkPortals (arrival at `anchor.CFrame * CFrame.new(0, 3, 0)`) |
| `AltarAnchor` | BasePart, the altar top in a landmark's pocket hall | `LandmarkId` | nothing yet (a hook for a landmark reward) |
| `ChestAnchor` | invisible BasePart beside the altar | `LandmarkId` | Delves (the hall's one-time chest) |

The map (jackon-jn) places them with `tools/world/MapBuilder/WorldPortals` (five sites: RootHollow, NoctisCrypt, SunVault, DragonForge as Seamless pocket halls at Y -900; AbyssalDeep as a sealed InstancePlace gate); the code never finds them by path. Each door has a `Readable` tablet `Lore<LandmarkId>` and each hall a second one `Lore<LandmarkId>Inner`; both are `lore` pages, so reading them records a Memory Book line.
- Server: every portal gets a ProximityPrompt "Enter" (`ObjectText` = `Title`, hold 0.25 s, range 10, no line of sight); every anchor gets "Leave", which sends the player to the portal's `ReturnSpawnCFrame`. Parts added or removed later are wired or cleaned up.
- On `Triggered` the server checks: the character is alive with a `HumanoidRootPart`; the root is within 16 studs (prompt range + 6) of the prompt's part; the player's 3 s cooldown (cleared on leave). `InstancePlace` is sealed in this version (a `TeleportAsync` is added once that place exists). A non-empty `LockedByFlag` needs `player:GetAttribute(flag) == true`. `Seamless` entry needs `Frontier.allows(player, destination)`. Sealed or locked sends `Secrets.Hint` (the existing toast, `(text: string)`). Then the move copies `TrapTeleporter`: anchor, `RequestStreamAroundAsync` (5 s cap), `PivotTo`, zero velocity, unanchor.
- Cheats: spamming the prompt hits the 3 s cooldown; triggering from far away fails the 16-stud server check (the client cannot choose the destination: it comes from the instances); a player attribute set from the client does not replicate to the server, so the flag cannot be faked; an `InstancePlace` realm has no teleport at all yet, and a `Seamless` one inside a sealed Frontier region is refused by `Frontier.allows`. Leaving is not frontier-checked, so a player is never trapped inside.

## World QA (2026-12-14)

`tools/world/qa_scan.luau` checks the map against the four world rules. Run it in Edit through Studio MCP (`require(game.ServerStorage.WorldTools.qa_scan:Clone())`; the local Rojo project syncs `tools/world` into `ServerStorage.WorldTools`, and it is never shipped). Fixes only move, trim, grow or archive to `ServerStorage.MapArchive.QA` with `QaFrom` (and `QaWhy`), never delete.

- `coplanar` / `fixCoplanar`: flush faces that z-fight. A face pointing down is left only when it rests on something (`resting`: a part right under it, or the face is set into terrain); a hanging one is trimmed or grown like the rest.
- `grounding` / `fixGrounding`: props floating or sunk; grounded by raycast and tilted to the surface normal where the kind leans.
- `clearance` / `relocate`, `roadside`: solid props too close together or inside a road's clear zone. A small hard prop (lamp, brazier, statue) also counts when it splits a paved walk, leaving less than a lane of open ground on both sides.
- `floating(root, maxSize)`: loose parts and models up to `maxSize` studs that touch nothing and hang more than 0.5 studs over the ground. A `Hover = true` attribute (on the item or an ancestor) marks intended floaters.
- `invisible` / `fixInvisible`: collidable parts with Transparency >= 0.9 (not `...Collider` meshes) whose top stands more than 1.5 studs above the visible ground: invisible walls and floors. Art with CanQuery off over its collider counts as ground; leaves and water do not.
- `bindings(tags)`: tag counts and every ProximityPrompt on a BasePart, Attachment or Model with a PrimaryPart. Run it in Play too, for prompts made at runtime.
- `walk(from, guide, rules)`: A* over a 6-stud grid within `corridor` of a guide line, for a body of size `clear` that climbs at most `maxDeg` per step plus a `step` (a kerb or a stair). It stops at water more than 3 deep and returns `reached`, `length`, `closest` and `steepest`/`steepestAt`, the gradient over three steps along the path. Foot: step 2.2, clear 2.5 x 5 x 2.5. Mount: step 0.6, clear 4 x 7 x 4. Corridor 50 in the hub, 14 on a world road so the path stays on it.
- A kit that skins hidden colliders (an ore node over its `IronOre` part, a training dummy over its body parts) is measured on the ground under them. Yard pieces set on paving on purpose carry `OnPaving = true` and count for `roadside` only when they split a walk. Ruin, arena and castle structures (`Arch`, `ArenaWall`, `ArenaPillar`, `CurtainWall`, `Gatehouse`, `Watchtower`) are report-only and left out of `clearance`: the greybox layout sets their spacing. One standing more than 3 studs into a slope reads `noground`, since the ray starts inside terrain.
- Kit kinds with a roof or a wide base (waystones, pylons, tents, stalls, forge, yard props) are measured from just above their base, so a roof, lintel or awning is never read as their ground; nature props are still read from their top. `holds` names a kit that stands under another at its centre (the hearth under the forge pavilion), and the rays pass through it. A tent is read at its two canvas edges and a plinth at its whole rim, with no footing under 0.25 studs.
- State on 2026-12-16 (Sanctuary Village kit and QA): `HubVillage` swapped the five lifted shops (Blacksmith at x0.95, MountStable x0.9, PotionShop, Tavern and GuildHall x1) for the Blender village kit, turned to each lot's door; the old shells, their kingdom banners included, are in `MapArchive.QA`, and their gameplay tags moved to invisible anchors. Kit meshes do not collide; the boxes cut in Blender (`VillageCollision.json`, attribute `Collision = true`) do. `walk` from the spawn reaches a point 12 studs outside every shop door on foot and mounted at 18 degrees or less, and the Blacksmith upper floor walks back down. QA on `Map.SpawnHub`: floating 0 (two lanterns now hang on chains, the photo spots rest on their dais, the loadout shield hangs on the rack, two rune stones were set down; items tagged `Hover` bob by design), coplanar 3 non-resting pairs (sloped road joints) after `fixCoplanar` trimmed 711, invisible 41 mesh colliders: all but five sit within 1.5 studs of their own visible mesh, and those five are a cylinder step read at its corners, two fall guards beside the Book Tower stair and two crag cores whose tops no jump reaches. Assets under `Workspace.Map` and `MaterialService`: all 533 meshes open with `AssetService:CreateEditableMeshAsync` and none is over 10,000 triangles (largest 9,928, the Noctis graves); the 35 images `ContentProvider` did not mark Success (throttled by one mass `PreloadAsync`) all open with `CreateEditableImageAsync`, so none is missing.
- State on 2026-12-16 (Sanctuary Village, graded roads): the world roads (`WorldLayout.ROADS`, now 9) are graded in `WorldHeight`: a height profile every 4 studs along each one, filled (never cut) to at most 0.28 (15.6 degrees), fords 1.5 under a river's surface, shoulders blended back at about 45 degrees. Road 1 runs straight up the castle's axis as a causeway onto its plateau, road 8 leaves the west gate past the western seal circle for the Cinderhold bridge, and road 9 (the Pilgrim Road) runs from Millbrook to the Noctis cathedrals across a Mossrun ford. The 132 terrain chunks along the roads were rewritten, 82 foliage models that stood on a road went to `MapArchive.QA`, and 84 beside raised roads were set back on the ground. `walk` from the spawn, on foot and mounted, reaches all five kingdom entrances. Steepest grades: Castle 16.1, World Tree 17.8, Well 16.5, Noctis 18.3 (the 1.5-stud lip where the hub's west avenue paving ends) and Cinderhold 24.9 (the low end of the old obsidian bridge, which the Ashfall landmark replaces).
- State on 2026-12-15 (place version 165, after the Wilds swap, which put tents, crates and campfires in the seven pass camps, banners, cover and boulders in the arena, an oak, a ruin arch, storm rods and fallen columns in the secrets, elements and RuinSkirmish, `RuneStone_A` menhirs (runes cut dark) round a flat boulder in the P2 standing stones, and gave every footing its pylon's or waystone's stone with terrain banked to under 1 stud of its top; 119 greybox parts in `ServerStorage.GreyboxBackup.WildsRest`): grounding 1211 of 1226 ok (two upright oaks on a slope read steep, as before; 12 arena and Castle Gate walls and an arena pillar read `noground` and stand 0.4 to 46 studs into the slope); roadside 0 at gaps 0, 1 and 2; clearance 1 at gap 1 (the hidden chest, as before); floating 0; coplanar 34 pairs, all resting; invisible 1 (`VaultDoor`, as before); bindings 0 issues over 31 tags, 19 prompts in Play. Fixed on the way: a tree moved off two ore nodes, a fallen column off the RuinSkirmish road, the Vista training dummy 1.5 studs off a planter, the hidden `FlankRock` archived (the boulder mesh over it collides). PC at quality level 10 in Play: all six B2 views hold 60 FPS (16.7 to 16.8 ms a frame, worst 19 to 23 ms) at 0.78M to 1.92M triangles and 663 to 1105 draw calls.
- State on 2026-12-15 (place version 160, after B4 dressing, which painted the cobble road through the Castle Gate and put 139 kit pieces in `DressingB4` folders at the forge apron, the Giant's Rest arena wall, the gate and the seven pass approaches; rocks and grass lean with the ground up to 35 degrees): grounding 1091 of 1093 ok (two upright oaks on a slope read steep); roadside 0 at gaps 0, 1 and 2; clearance 1 at gap 1 (a hidden chest on a pillar top 12.5 studs from an oak below it); floating 0; coplanar 34 pairs, all resting; invisible 1 (the Elements `VaultDoor` collider, covered exactly by its 10 x 12 x 3 kit mesh); bindings 0 issues over 25 tags, 19 prompts in Play. Pathfinding from the spawn reaches all 9 Waystones and the hub side of all 8 seals. Paths also go round 6 of the 7 pass seals over the mountain flanks (and round the Castle Gate's west curtain into the open first stretch of Pass_NE); the server pulls a player standing in a locked region back to their last good spot (checked at the Solarian and Draconic sides). Spawn view: 531k triangles, 645 draw calls; the dressing adds 4k to 15k triangles and 0 to 18 draw calls where it stands.
- State on 2026-12-15 (place version 144, all 946 kit models): grounding 936 of 936 ok; clearance 0 and roadside 0 at gaps 0, 1 and 2; floating 0; coplanar 40 pairs, all resting; invisible 0 (the four stall awning colliders are named `AwningCollider`); bindings 0 issues over the 23 tags the code reads (`StarShard` is 0 in Edit: it spawns at runtime).
- State on 2026-12-15 (place version 130): coplanar 40 pairs, all resting; grounding 889 of 890 ok (one steep reed clump); clearance 0, roadside 0, floating 0, invisible 0, bindings 0 issues; pathfinding from the spawn reaches all 9 Waystones and the hub side of all 8 seals at agent radius 2 and 4. The free wing ends (Pass_NW north, Pass_N west) end in terrain rock above the wall top, so no route goes round them; the only crossings left are where the bank buries the wall top.
- State on 2026-12-14 (place version 113): coplanar 0 (86 downward faces left), grounding 0 float or sunk, clearance 0, roadside 0, invisible 0, bindings 0 issues (server 19 prompts, client 25). Pathfinding from the spawn reaches all 9 Waystones and the hub side of all 8 FrontierSeals (the 2026-12-14 square seals; since 2026-12-20 only the cyber border walls stand); the ridge trail reaches the `RuneDoor`, and the secret overlook only once the door opens.

## RoamingBoss: the Colossal Stone Golem (2026-12-16)

Owner: jackon-jn. Server `src/server/Systems/RoamingBoss` (the state machine and `GolemModel`), client `src/client/Systems/RoamingBoss` (poses, ground ring, camera shake). Every number lives in `Bosses.GOLEM` (`src/shared/Bosses.luau`), checked by `Bosses.spec.luau`; the walk speed and the circuit stay in `WorldLayout.GOLEM`.

States (attribute `GolemState` on the model; the server runs them in one Heartbeat loop, with no random choice):

| State | What the golem does | Leaves to |
|---|---|---|
| `Patrol` | walks the circuit at `WorldLayout.GOLEM.speed`; every `senseInterval` looks for a target: the nearest living player within `aggroRange` (3D), farther than `DAWN_MEADOW_R + meadowMargin - attackRange` from the hub centre (nearer it could never reach them, so a player cannot pin it at the meadow edge), with line of sight from the eye (`eyeShare` of the height) | `Aggro` when a target is found and the `calmTime` after a leash break is over |
| `Aggro` | turns to the target and walks at `chaseSpeed` until the flat distance is `attackRange` | `Telegraph` when in range, `attackCooldown` is over and the target is in sight; `Patrol` (resuming at the nearest circuit leg) when the target dies, leaves, comes that near the hub, goes beyond `giveUpRange`, stays out of sight for `loseSightTime`, or the golem is more than `leash` from the circuit (then `calmTime` of no aggro) |
| `Telegraph` | stands still; the attack is chosen: `Stomp` when the target is within `stompRadius` and the last attack was not a stomp, else `Combo`. Stomp: ring of `stompRadius` at its feet, both arms raised, `stompWindup`. Combo hit: ring of `comboRadius` at the target's spot (at most `comboReach` in front of the golem) on the first collidable surface below the target (a bridge or a roof, else the terrain), hammer arm raised, `comboWindup` for the first hit, `comboNextWindup` for the next | `Strike` at `StrikeAt` |
| `Strike` | at impact the server damages every living player whose root is inside the ring (`Bosses.inRing`, within `stompMaxDy` of its height for a stomp, `comboMaxDy` for a combo hit) and outside the meadow: `stompDamage` or `comboDamage`. Holds the pose `strikeHold` | the next combo hit (`Telegraph`, re-aimed at the target) until `comboHits`; after the last combo hit `Stagger` for `recoverTime`; after a stomp, or when the target is gone mid-combo, `Aggro` or `Patrol` |
| `Stagger` | slumps, does not move or attack, and takes `staggerDamageScale` times the damage. Entered after a combo (`recoverTime`) or when it loses `staggerDamage` health within `staggerWindow` seconds (`staggerTime`, at most once per `staggerCooldown`; this cancels a telegraph) | `Aggro` with the target, else `Patrol` |

Movement: the giant stays on the terrain (raycast every `groundCheck`, eased), turns at `turnRate`, and its speed dips by `stepDip` once per `stepPeriod` (phase from `workspace:GetServerTimeNow()`, so the client legs match). Every `probePeriod` a sphere cast (`probeRadius`, at `probeShare` of the height, `probeDistance` ahead, collidable parts and terrain, players and itself excluded) checks the way; when blocked it tries the `detourAngles` in order (30, 60, 90 degrees, alternating sides) and keeps the first clear one for `detourHold`; when all are blocked it walks straight on. It never comes nearer than `WorldLayout.DAWN_MEADOW_R + meadowMargin` to the hub centre (positions inside are pushed out), and `stompRadius` and `comboReach + comboRadius` fit inside `meadowMargin`, so no ring reaches the meadow.

Rest: on `Patrol`, with no character within `restRange` (700, past `StreamingTargetRadius`) and no hit in the last `staggerWindow`, it takes one step every `restStep` (0.25 s) that covers the time since the last one: the same way at the same speed, in 4 steps a second instead of one each frame. Full rate is back within `senseInterval` + `restStep` of somebody coming near, and within `restStep` of a hit. A sleeping mini-boss (`RoamingMiniBoss`) looks for a player every `Bosses.SLEEP_POLL` (0.5 s) and does nothing in between; night, the eclipse and the admin's `boss` command are seen at that look too.

Model (Model `ColossalStoneGolem`, `ModelStreamingMode = Atomic`, tag `Enemy`, attribute `BossId = "StoneGolem"`, a Humanoid with `health`): nine body groups, `Torso`, `Head`, `UpperArmL`, `UpperArmR`, `LowerArmL`, `LowerArmR`, `LegL`, `LegR`, `Hammer`. Each group's parts are welded to its largest part; one `Motor6D` named after the group joins it to its parent at the kit's pivot (Root to Torso and the legs, Torso to Head and the upper arms, upper to lower arm, right lower arm to Hammer). Built from the model tagged `GolemTemplate` (the Blender kit, children `CreatureGolem<Group>`), else from parts. Root (anchored, invisible) is the only part the server moves.

Replication: the server never animates. It writes model attributes only on a change of state: `GolemState`, `StateAt` (server time), `Attack` (`Stomp` or `Combo`), `ComboHit`, `StrikeAt` (server time of impact), `StrikeCenter` (Vector3 on the ground), `StrikeRadius`. Each client poses the joints (`Motor6D.Transform` in PreSimulation, eased) from those and the root's movement, and draws the ground ring (a faint full disc and a fill that reaches the edge at `StrikeAt`) only within about 900 studs of its camera.

Workspace attributes (the map reads them): `GolemPos` (Vector3, every `posPeriod` = 1 s, the name stays) and `GolemAlive`. Remote `RoamingBoss.Stomp` (server to all clients, `center: Vector3, radius: number`) fires at each impact; the client shakes the camera by `Bosses.shakeScale`, weaker for a combo hit. Clients send nothing to this system.

Death: when Health reaches 0 (checked every frame; the anchored body never enters the Dead state), `GolemAlive` turns false, everyone who earned it gets their part of `gold` and `itemCount` of `item` through `Inventory` ("Boss credit"), the model is removed, and a new golem stands up after `Bosses.away(respawn)` seconds (0.6 to 1.4 times `respawn`, 900 s, drawn each time). It starts at a point of its circuit in open country (`WorldEventConfig.openAt`: no safe zone, no village) that has no player new to the story within `WorldEventConfig.NEW_CLEAR` (200 studs), and waits until there is one. The server's book draws the point by the weights of the event sites (`WorldEventConfig.drawn` over `Chronicle.omens`): the point closest to each place it names is 1 + its omens times as likely, 4 times at most, and every other point stays possible. An admin's `event` command skips the check for new players, never the one for villages.

What the server checks, and how a cheater could abuse it:
- Damage and rings come only from the server's own state; a client cannot start, move, cancel or delay an attack. A hit needs a living character whose root is inside the ring at impact and outside the meadow.
- Targets must be in line of sight; hiding behind collidable cover and leaving the golem's sight is meant to work. Leaves and other non-collidable dressing do not block sight.
- Dodging rides on the client-owned character position, like all movement in the game: a speed or teleport exploit can step out of a ring. Arriving only for the kill pays nothing: the reward follows the damage dealt ("Boss credit").
- Kiting the golem far off its circuit is cut by `leash` and the `calmTime` after it; leading it into the meadow is cut by the meadow push-out and the no-target rule there.
- Staggering it on purpose with a burst of damage is a meant tactic, limited by `staggerCooldown`.
- Every ring can be walked out of: from its centre, at the WalkSpeed outside the hub (16), a player clears `radius` before the windup ends with 0.5 s to spare: about 0.25 s before the server sees the move (measured) and 0.25 s to react (`Bosses.spec`).
- A runtime error in one life does not stop the boss: the server warns, removes the model, sets `GolemAlive` false and respawns it after the same wait.

Gate (2026-12-20): every circuit point lies in `meadows` under the current seeds, and every mythic region is open in Week 1, so a normal player can reach the golem. (The 2026-12-16 gate, meadows out to about r 1350, was from the old seeds.) Player damage to it comes from the Combat port (no own attack), so stagger, death and the payout are reached only once that lands.

- Pathfinding (2026-12-16): when the straight way to the next circuit point or the target is blocked, the server asks `PathfindingService` (agent radius 14, height 64, no jump or climb, waypoints every 40 studs) for a route at most every 2 s, off the main loop, and follows it for up to 12 s (a waypoint counts as reached within 24 flat studs). No route: it waits 6 s before asking again and walks straight meanwhile. The model attribute `PathWaypoints` is the waypoint count of the last route request (0 or 1: no route).

## PlayerData: saves (2026-12-16)

Owner: jackon-jn. Server `src/server/Systems/PlayerData` on ProfileStore (`src/server/Packages`, vendored).
- Store `PlayerData_<PlaceId>`; Studio uses `PlayerData_Studio_<PlaceId>` (Rojo serves into the live place, so a playtest has its PlaceId). A test copy of the place has its own PlaceId, so it never touches live saves.
- One top-level key per system, named after it (`Waystones`, `ZoneDiscovery`, `MemoryBook`, ...), registered with `PlayerData.register(key, default)` at require time and written only by that system. The exception is a migration step (below).
- The key `PlayerData` holds `version`, the schema version (now 7; step 2 to 3 locks an Epic or better bloodline rolled before the lock existed). On load, `Shared.SaveMigrations` brings an older save up to date on a copy before `Reconcile` and before any system sees it; a save it cannot read (newer than the server, or a step that errors) is released unchanged and the player is kicked with a message. The loaded version is shown as the player attribute `SaveVersion`.
- A schema change appends a step to `SaveMigrations` (never edits an old one) with a case in `SaveMigrations.spec.luau`. Step 1 (v1 to v2) renames the id `VolcanicManor` to `Cinderhold` in waystone unlocks, found zones and Memory Book pages, without duplicates. Step 4 (v4 to v5) changes nothing in the save: it only makes a server from before the wood, ore and tool steps refuse a save that has them. Step 6 (v6 to v7) adds the empty key `SkillTree`.
- Release: publish a schema change with "restart servers for updates", so no older server writes an old id back into a new save.

## Lava (2026-12-16)

Owner: jackon-jn. Server `src/server/Systems/Lava`, client `src/client/Systems/Lava`; every number lives in `src/shared/Lava.luau`, checked by `Lava.spec.luau`. The zones come from `tools/world/MapBuilder/WorldLava.luau`: at Cinderhold the moat round the island, the two lava channels on the keep deck and the two gutters beside the viaduct deck. Lava out of reach or for show (the hub forges and braziers, ember trees, slit windows, tower fire basins, the forge cauldron, which does not collide) has no zone.

- Every `TICK` (0.25 s) the server takes each living character's feet (the root's position less `HipHeight` and half the root; 2 for an R6 rig's legs) and tests them against every `Lava` part. Inside one, the humanoid takes `MaxHealth * DAMAGE_SHARE * dt` through `TakeDamage` (20% a second, so 5 s from full health to death; a ForceField blocks it), and at most once per `BOUNCE_GAP` the remote `Lava.Bounce` (server to that client, `speed: number`) tells its client to set the root's upward speed to `BOUNCE_SPEED`, a hop toward the bank.
- A zone stands from 3 studs under the lava's top to 0.9 over it, so feet on a channel kerb, a pier footing, a crust rock or the viaduct deck stay clear.
- Clients send nothing. The hop is the client's only part: a client that ignores `Lava.Bounce` stays in the lava and keeps burning, since the damage is the server's. A fly or noclip exploit can hover over lava, like any movement exploit.
- Gate: Cinderhold (-2200, -2200) lies in `draconic`, open in Week 1 since 2026-12-20, so normal players reach its lava.

## Ecosystem and kingdoms (2026-12-16)

Owner: jackon-jn. The living world of the 8,192 stud overworld (`WorldLayout.HALF` 4096, play square `PLAY_HALF` 3700, Dawn Meadow radius 1000 round the hub). No creature starts a fight. A struck wolf or knight fights back (below).

- Data: `src/shared/Ecosystem.luau` (species, counts, speeds, radii, zones, part-built fallback looks), checked by `Ecosystem.spec.luau`. Species: `Stag` (6 herds of 5, in turn in the Sylvana realm and the Dawn Meadow, so Week 1 players meet them), `Wolf` (3 packs of 3: two in Noctis, one stalking a Sylvana herd within `stalk` studs, so flee and chase happen), each group in its species' `zones` in turn and drifting only inside its zone, `Warhorse` (4 groups of 3 near villages), `Knight` (10 road patrols, one on each of `WorldLayout.ROADS`, plus the skirmish pairs in `Eco.SKIRMISH`), `Drake` (4 circling the Draconic realm).
- Server `src/server/Systems/Ecosystem`: decides every `Eco.TICK` (0.2 s). A creature is a Model tagged `EcoCreature` with a hidden anchored `Root` and the attributes `EcoSpecies`, `EcoState`, `EcoFrom`, `EcoTo`, `EcoT0`, `EcoSpeed`, `EcoYaw` (a drake: `EcoCenter`, `EcoRadius`, `EcoOmega`, `EcoPhase`, `EcoAlt`; skirmish knights: `EcoFaction`). Each leg is at most `Eco.LEG` studs and every waypoint gets a ground raycast (normal Y at least `MAX_SLOPE_Y`). Stags flee a wolf within `fleeRadius` (herd mates within `herdRun` run too); wolves chase a stag within `sight` for at most `chaseMax` s; a caught stag fades (`CAUGHT_FADE`) and reappears at its herd. Knights walk the `WorldLayout.ROADS`. Workspace attributes: `EcoCount`, `EcoTickMs` (smoothed cost of one tick).
- `Enemy`: wolves and knights also carry the `Enemy` tag and a Humanoid, for omivie's Combat later. A dead one stays gone `DEAD_RESPAWN` s.
- Fighting back (`attack` in the species table): a wolf or knight that loses health turns on the nearest player within `LEASH` (70) of where it was struck; wolves of the same pack within `PACK` (60) join in. It charges, stops, leans back for the whole `windup`, then its blow lands on players still in front and in range (`Eco.strikes`), so stepping back avoids it. Wolf bite: 8 hp, a leg; knight's blade: 18 hp, an arm, x0.65 / x0.35 with one / both of its arms broken. Breaking a limb during the windup cancels the blow. The hub is safe. Players held still or travelling by waystone, or inside a spawn shield, are left alone. After `CALM` (6) s with nobody it can reach (hits from out of reach do not extend this), or with nobody in the leash, it heals, its limbs mend, and it walks back to where it was struck.
- Client `src/client/Systems/Ecosystem`: moves and animates a local copy (from the Blender kit `EcoKit`, which the server copies from `ServerStorage` to `ReplicatedStorage` at start and `tools/world/MapBuilder/EcoKit.luau` builds; else from the fallback parts) from the attributes on the server's clock, only within `RENDER_R` (650) of the camera; sends nothing. `Ambient.luau` spins parts tagged `SpitRoast` and puts sparks on parts tagged `ForgeSparks`, near the camera only.
- Kingdoms (`src/shared/Kingdoms.luau`, checked by `Kingdoms.spec.luau`): crest, motto, mood (blend targets for Ambience, never ClockTime) and weather particles of each realm zone. Realm zones in `WorldLayout.ZONES` (all `Overworld`, centre and radius): `RealmSolarian` (2650, -2650) r 1050, `RealmSylvana` (2700, 2400) r 1000, `RealmNoctis` (-3000, 300) r 700, `RealmDraconic` (-2650, -2650) r 1050. Ambience crossfades the mood at a border, ZoneDiscovery shows its name card on entry (no crest or motto on it), Soundscape swaps the realm bed (`AudioMix.REGIONS`), and WorldMap labels the realms over the map image (`MAP_IMAGE`, rendered from `WorldHeight` by `tools/map/render_worldmap.py`).
- Terrain (`WorldHeight`): Dawn Meadow is low rolling hills; past it ridges, crags and terraces shaped per realm, blended over about 150 studs at a border. Roads, the golem's road, pads and rivers keep only the gentle low layer, so every road grades under 18 degrees. New `WorldLayout` tables: `RAVINES` (SunderGorge, Mistfall, Hollowmere), `FALLS`, `LAVA_RIVERS` (Emberflow, Cinderrun).
- Islands: `IslandCatalog.SLOT` moved to x0 -3300, z0 900 (y 4000), so every slot lies inside the play square. Slots are given per server and not saved, so the move changes no player data. Since 2026-12-20 the grid skips every cell within `TOWER_CLEAR` (1150 flat studs) of the Book Tower's centre, because the CloudCrown fills y 4,386 to 5,691 out to about 1,120; The grid has 5 rows (7 x 5 = 35, 31 after the skip; it had 28 before): `C.SLOTS` is what is left (the spec checks it). A server has `MaxPlayers` 60, so past 31 players the rest get no island (a warning, as before past 28).
- The island's body (`src/server/Systems/PlayerIsland/Body.luau`, looks only): the same 70 parts for every slot, the rock under the grass turned by quarters from slot to slot. Under the grass nothing collides, answers a ray or casts a shadow. The kerb is at most 2 studs high, lower at the worn stone on each side, and keeps nobody from jumping off. Nothing outside the kerb is solid, so nothing there may look like a step: seen from above, no face flatter than 45 degrees shows past the grass (rock ends under it, hanging grass and loose stones are steeper). The grass top and the portal's light sheet keep their size and place: the building grid and the prompt count on them.
- Cheats: there is no remote. A client can only change what it draws.
- Density (Edit-mode builders, nothing reads these at run time): `WorldFoliage` places one Atomic Model per 256 stud cell (`Cluster_<col>_<row>`, about 7,300 clusters in all; don't join cells to save draw calls: a far SLIM model keeps about 1,000 triangles whatever it holds, so most of the trees vanish, #148) by Poisson-disk sampling, so trunks never overlap (attribute `TR`, trunk radius, on each tree; `Clusters` on each cell). `WorldPoi` builds about 240 micro-POIs (camps, graveyards, colonnades, ember vents and more; attributes `MicroPoi` = kind and `Kingdom`) and the Week 1 props of each kingdom (`WkProp`). `WorldKitDress "ruins"` adds broken arches around the ruin, seal-circle and old pads; the villages Millbrook, Ashford, Pinehollow and Riverbend each have their own builder (`MapBuilder("<name>")`, into `Workspace.Map.<name>.Grey`). `WorldPoi "sight"` checks that every 150 studs of every road sees at least 3 landmarks, POIs, props or village buildings within 200 studs. `WorldUntangle "trees" a b` (cells a..b, after the foliage and POIs) removes the smaller of two trees whose trunk outlines cut into each other more than 0.5 studs (24-direction outlines at 1 and 2.5 studs up), any tree whose trunk stands inside a built part, and any cluster rock more than 1 stud into a trunk; `"scan" a b` only counts, `"props"` checks roadside props against built parts.

## Islands (2026-12-26)

Owner: jackon-jn. `src/shared/Islands.luau` (spec `Islands.spec`) is the one table of the world's islands, a row each: `id, name, origin, bounds, coast, region, seam, seaY, open`, plus optional `weather, music, sky, ores, fish, people, bosses` for what differs from the rest of the world. Its numbers come from `WorldLayout` and `SeaLayout`.

- Rows: `SkyRealm` (Halcyon Isles, y 5,700 to 6,300), `Underworld` (Embermaw, y -640 to -420), `MythIsland` (origin (0, 0), with the caves below it and the Southern Sea), `ConvergenceZone` (the sea off the east coast, `open = false`: seen, not reached). An island players may not know about yet is never a row here, because clients can read the file.
- `Islands.at(x, z, y?)` gives the id of the island a point belongs to, or nil. `Islands.shore(x, z)` gives the studs to the nearest waterline, positive on land; the Southern Sea's cays count as sea. `Islands.worldBounds()` gives the low and high corner round every open island.
- A new island is one more row: the sea colour (`Seascape`), the sea mood (`Ambience`, since #274) and `Islands.worldBounds()` follow it, and the world map's view grows by `Islands.beyondHome()` (the studs an open island reaches past Aevrathos' rectangle: 0 today, so the view is the painted sheet); the sheet and its marks do not grow. The edge walls (`tools/world/MapBuilder/WorldBarriers`) and everything that reads `WorldLayout.PLAY_HALF` do not. The explored map's grid (`MapFog`) does not grow with it yet.

## Chronicle: chapters, Memory Shards and ink-stains (2026-12-17)

Owner: jackon-jn. The origin tome stays a relic on the Sanctuary gazebo (`Map.SpawnHub.CenterSpawn.Grimoire`); nothing follows the player. Its voice, the Chronicler, speaks in ink prose lines and Fable banners.

- Data (pure, checked by specs): `src/shared/Chronicle.luau` (line id, style `prose` or `fable`, text with one `{arg}`), `src/shared/Chapters.luau` (the six Week 1 chapters, worked out from Memory Book entries, and the prophecy line), `src/shared/Exploration.luau` (shards per entry kind, ink share 25%, ranges, board timing). The golem is renamed in `Bosses.GOLEM.name`: the Shard of Oryndal, "the Dawn Giant".
- Chapters (never saved; counted from the `MemoryBook` entries): 1 The Beginning (`story:` x4, though the story has seven steps), 2 Waking Stones (`way:` x4), 3 Living Meadow (`zone:` x6), 4 Shard of Oryndal (`boss:` x1), 5 Wardens (`mini:` x3, only the three land mini-bosses in `Chapters.WARDENS`: the Blotwyrm has its entry but is no warden), 6 The Unwritten Edge (`seal:cyber` x1, "Find the seal stone by the oasis on the Sunscar Plateau": `Chapters.SEALS`; the spot at `Chapters.EDGE`, the seal stone (2966, -12), gives it; a save that holds the entry keeps it; the Objective arrow points at the same spot). Then the prophecy page.
- Server `MemoryBook`: the single funnel for first-time events. It exposes `MemoryBook.record(player, id, note)` for other server systems. A boss page (`boss:`, `mini:`) comes only from the system that pays for the boss: a paid player gets the page and a bystander doesn't. A page that is already saved stays, however it was earned. On every new entry it (1) calls `Exploration.grant(player, id)`, (2) fires `Chronicle.Line` with the entry's line (`zone`, `way`, `seal`; a boss gives `golemFell`, a mini-boss `wardenFell`), (3) when the entry finishes a chapter, fires `Chronicle.Line("chapter", title)`. New kind `seal:<regionId>`, written by the `Frontier` server when it blocks a player at a locked border (the same moment it fires `Frontier.Blocked`).
- Server `Exploration`: save key `Exploration = { shards = 0, story = 0, ink = nil }` (`ink = { x, y, z, n }`; `story`: "The story ranking" below). `Exploration.grant(player, id)` adds `Exploration.forEntry(id)`. On death it spills `Exploration.spill(shards)` into an ink-stain at the last grounded spot (a server part tagged `InkStain`, attribute `OwnerId`); an older unrecovered stain is lost first (`inkLost`). The owner within `INK_RANGE` (server distance check every `INK_TICK`) takes it back (`inkRecovered`). The stain is saved, so it is still there after a rejoin. Fires `Exploration.Shards(shards, inkPosition?)` to the owner on load and on change. Score: `leaderstats.Shards`, and an OrderedDataStore `MemoryShards_<PlaceId>` (Studio: `MemoryShards_Studio_<PlaceId>`) written at most every `SAVE_SCORE_EVERY` and on leave. Leaderboard tablets (tag `Leaderboard`): `Board = "Shards"` shows the global top 10 (falls back to this server when the store is unavailable), `Board = "ShardsHere"` this server's players. Every `ChronicleRank.BOARD_TURN` seconds both turn to their story list and back.
- Remotes: `Chronicle.Line` (server to client: `lineId: string, arg: string?`), `Exploration.Shards` (server to client: `shards: number, ink: Vector3?`). No new client-to-server remote: chapters, shards and stains are decided by the server; the client only draws. Waystone travel keeps its server checks (range, cooldown, combat lock).
- Client `Chronicler`: shows a prose line as ink bleeding in letter by letter at the lower third (with a mouse or gamepad it ends before the minimap column: `CombatUIConfig.lineWidth`) (on a short phone it sets the local attribute `CardsAside` while the line is up, and `StoryQuest` and `Objective` hide their cards), and a Fable banner as a strip of paper, with pen, page and bell sounds (`Sounds.IDS` `PenScratch`, `PageTurn`, `Bell`). Local triggers: the arrival shot, the place cards and the boss entrances ("Shots, cards and narrator lines"); which line comes next, has to go or comes too late is decided by `ShotRules`. It types 15 letters a second (30 while other lines wait) and waits while the player was hurt in the last 8 seconds; a line that has to wait never holds up another, and what the book tells (`told`) and a place's line go before the rest; a `bossPhase` line is the exception: it goes before every waiting line and shows in the fight (only the latest is kept). The notices nobody earned (`nightFalls`, `dawnBreaks`) are dropped instead of waiting, then and within 200 s of another line. The prose line is written on a paper sheet. A line that somebody earned waits while a dialogue, the Bag, the held map or book, photo mode, settings or powers covers it; opened over a line that has not stood for 2 s yet, they take its paper away, and the line is written again from its first letter afterwards, or dropped if it is too old by then. The strip goes away for them too. One that had stood for 2 s counts as read; an earlier one comes again whole, except "Night falls" and "Dawn breaks", which are dropped. A `bossPhase` line closes the dialogue and cuts the prose line being written.
- Client `MemoryBook`: opens on **J** (gamepad D-pad left); adds the chapter pages with progress, the shard count and the prophecy page.
- Client `Objective`: one line under the minimap with the current chapter and its count; **G** (DPadUp) lays a short golden trail toward the nearest target of the current chapter.
- Client `Minimap`: round, top-right (top-left on a phone), redrawn at 20 Hz, north up; hold **Z** (DPadRight) to grow it 2.5x; clicking or tapping it opens the world map. **N** (DPadDown) drops a local sky-beam beacon at the cursor or ahead of the player, also shown on the minimap and the world map. Waystones not yet attuned are dimmed, mini-boss lairs carry a check once beaten (Memory Book `mini:<id>`), and the stone `WayGuide` suggests is ringed.
- Client `WayGuide`: within `OpenWorld.GUIDE.range` of an attuned stone, a few warm motes run along the ground toward the nearest waystone not yet attuned in an open region. Local only: no remotes, nothing saved. (`Shared.OpenWorld` also holds the tunables of the rest of the open-world pass, whose systems are not in this repo yet.)
- Client `Controls`: a small key-hint line by `UserInputService.PreferredInput` (hidden on touch). The touch buttons live with the action they fire: Dash in `Movement` and Surf in `Surf` (`Theme.touchRowPosition`), each on its own full-screen ScreenGui like `MapButton`.
- Cheats: there is nothing to send. A client can only change what it draws.

### One book per server (2026-12-26)

Every server keeps one book of what happened on it. Server `Chronicle` writes it and is the only thing that decides who reads a line. Rules in `src/shared/Chronicle.luau`, words in `src/shared/ChronicleWords.luau` (both pure, each with its `.spec`).

- `Chronicle.note(kind, data)` is the only way in, for server systems. It never yields and never errors: a note with an unknown kind, a missing key, a wrong type, a place that `WorldLayout` does not have or a number that is not finite is dropped with one warning.
- `who`, `last` and `most` are UserIds, `place` is a zone or waystone id (any case, `villageMillbrook` works too), `boss` is the name players read, `["credit:<UserId>"]` is that player's share of the damage, 0 to 1. Everybody who is paid has one: 0 is a player who only helped (mended a fighter, kept the beacon's fire), and they read that they helped.

| Kind | Data (`?` may be missing) | Who hears it | Sent by |
|---|---|---|---|
| `bossSighted` | boss, place, x, z, who? | the finder at once; others within 1,200 studs, softly | boss systems |
| `rally` | boss, place, x, z, who? (the hunter who called it) | everybody; the caller has lines of their own | boss systems |
| `bossFell` | boss, place, x, z, seconds, last?, most?, forced?, credit | everybody; fighters read their own line | boss systems |
| `rallyFailed` | boss, place, x, z | within 2,500 studs | boss systems |
| `eclipseBegins`, `eclipseEnds` | none | everybody | the server-wide eclipse only |
| `stormBreaks` | none | everybody, softly | this system, from `workspace.Weather` |
| `travellerHome` | who, name, place | the helper at once; within 300 studs, softly | town systems |
| `guardDowned` | who, place | the player at once; within 300 studs, softly | town systems |
| `huntSign` | who, hint, tracks?, cart? | only that player | `Journal`, at each sign of "The hunt" |
| `huntLost`, `huntEarly` | who, place | only that player | `Journal`, at a lair without having found a sign; at a lair where no rally may start yet |
| `debtPaid` / `standing` | who, gold / who, to | only that player | town systems |
| `chapterDone` | who, title | others, softly (the reader gets `chapter` from `MemoryBook`) | `MemoryBook` |
| `rareFish` | who, fish, place? | the angler at once; within 300 studs, softly | `MemoryBook`, first catch of a Legendary or Mythic fish |
| `firstVisit` | who, place | everybody, softly | this system, from the player's `Zone`; once per place and server, not for the hub, the Dawn Meadow and the open Wildlands |
| `quiet` | place? | everybody, softly | this system, after 4 minutes without a page |

- Softly: only a reader who has had no line for 200 s (`SOFT_GAP`). A line that `MemoryBook` sends itself counts too (`Chronicle.heard`).
- The same event is written once: `same` and `again` in `Chronicle.KINDS` say which notes are alike and for how long.
- The line goes out as `Chronicle.Line("told", text)`: a whole sentence of at most 140 characters with its footnote, plain text. Names are the ones Roblox shows; a player who has left is "a traveller". Nothing a player typed gets in.
- Tone by the reader's standing in the towns: Hero reads `order`, Neutral reads `neutral`, Shady and Wanted read `chaos`. A reader gets the line they have waited for longest. Every kind has its own lines in all three tones (218 lines in all, a footnote on about one in five); half an hour of `quiet` lines passes without a repeat. A line says who and where, and names what it cost when there was a cost.
- A note in the open Wildlands with `x` and `z` is told as near the closest landmark. Spots of 100 studs or less are secrets and are never used for that.
- `Chronicle.omens() -> { [place id]: weight }`: where the last 30 pages point (rally failed 3, sighting 2, rally, traveller, fish and first visit 1), half as strong after 10 minutes. Only these notes and a boss's fall take a page, so no number of arrests pushes an omen out. When a boss falls, the earlier pages about it and about that place stop counting.
- A line only one player hears does not end the silence that `quiet` waits for.
- Not saved: the book ends with its server.
- Cheats: no remote leads in. A client cannot write a page, choose a tone or read another player's line.

### The story ranking (2026-12-26)

What the server's book wrote about a player gives them story points. `Chronicle.note` hands every note it accepts to `Exploration.wrote`, after the check for a repeat, so one deed is paid once. Values in `src/shared/ChronicleRank.luau` (pure, with its `.spec`), the lists in server `Exploration/Story`.

| Note | Points |
|---|---|
| `bossFell` | 10 for each player with a share above 0, plus 20 times that share. Nothing with `forced` |
| `chapterDone` | 25 |
| `travellerHome` | 5 |
| `firstVisit` | 3, on this server's list only (a place is new once on every server, so changing servers would farm it) |

- Every other kind gives nothing: crimes, debts, standing, fish, the lines of the hunt. A player who only watched a boss or lit its fire has a share of 0 and gets no points. Nobody on the `Admins` list earns points or gets a row. Of the sea monsters (`SeaMonsters`) only the Blotwyrm is a boss whose fall counts; a Reef Snapper or a Lantern Eel writes no note and gives no points.
- Today's list: this server since 0:00 UTC, in memory. `workspace.StoryToday` is JSON, the best first, at most 10 rows of `{ id, name, points }`; `[]` means nobody yet.
- The list of all servers: the save field `Exploration.story` is the player's total. It goes to the ordered store of the shards (`MemoryShards_<PlaceId>`) under the scope `Story`, key = UserId, with `UpdateAsync`, and the larger value stays. At most one write per player in `WRITE_EVERY` (120 s); a total that is still behind when they leave goes out on their next visit. Every `BOARD_REFRESH` (120 s) the server reads the top 10 into `workspace.StoryAllTime`, in the same form. The attribute is missing until the first read works, and a list then says "not available". A read that fails later keeps the last list.
- Names are display names (`Player.DisplayName`, or `UserService` for a player who is not here), never usernames.
- A player's own points are the player attributes `StoryToday` and `StoryTotal`; an admin has neither.
- Shown on the two tablets in the plaza. The Memory Book draws the same lists from the attributes.
- Cheats: no remote. Points come only from notes, and only server systems write those. A boss that an admin command brought back (`boss` with spawn or reset) or whose rally an admin lit (`event` start, and `EventForce` in Studio) carries `forced = "yes"`: its fall pays gold and loot as always and gets its line, and nobody earns the points of a `bossFell` for it. A chapter that it completes still gives its 25: once per player, and the chapter is really done.

## Visual direction and frame budget (2026-12-17)

Owner: jackon-jn. `src/shared/VisualDirection.luau` holds the numbers (`docs/ROBLOX_VISUAL_AND_FPS_SPEC.md` explains them). Server `LightingSetup` sets EnvironmentDiffuseScale 1 and EnvironmentSpecularScale 1, ShadowSoftness and Bloom from `VisualDirection`; client `Ambience` scales the palette ambient by `AMBIENT_SCALE`. Glow colours live in `src/shared/GlowConfig.luau` (rule: Neon only for light sources). Client `Ambience` grades from saturation -0.12 and contrast +0.05. Client `Quality` picks Ultra, Balanced or Performance from the frame time (attribute `QualityTier` on the LocalPlayer) and gates god-rays, valley mist, depth of field and motes; client `Rays` draws Beams on parts tagged `GodRay` and mist on parts tagged `ValleyMist`, culled past 350 studs. `Lighting.LightingStyle` Realistic with `PrioritizeLightingQuality` on (they replace the deprecated `Technology` Future) and `Terrain.GrassLength` 0.4 are set in the place.

## Vista hook, movement, combat HUD and world era (2026-12-17)

Owner: jackon-jn. The first 30 seconds from a cold join: arrive in the dark passage of the capital's south gatehouse and look north through it over the bright plaza to the Book Tower (`src/shared/CapitalLayout.luau`, greybox since 2026-12-25; it replaces the south-south-east view from the gazebo pads); walk out into the plaza with the shop street on the left; sprint, dash and double jump down the terrace; wake the Meadowgate waystone, which reveals three landmarks. No floating book follows the player: the book stays at the gazebo, and the Narrator speaks only through Chronicler prose, Chronicle banners and the Memory Book.

**First arrival** (server `Arrivals`, 2026-12-26; a first session only, the rest arrive as above). Once the save has loaded and `PlayerData.isFirstSession` is true, the player attribute `FirstArrival` is set and the character is moved to the hill `HubLayout.HILL` west of the capital, facing east at the Book Tower; client `VistaReveal` plays one shot once the title screen is gone: it looks up 26° so the wall, the city roofs and the Book Tower's shaft share the frame (the tower's top is not in it), comes down to 4°, then eases into the play camera. The first input ends it with a 0.4 s ease ("Shots, cards and narrator lines"), and so does a key or thumbstick still held 0.4 s into it, or the end of the arrival (an invited player is moved to their friend); the camera then goes behind the body where it stands at that moment. Controls are never locked by the shot. The body is anchored on the hill until the server's `IntroDone`, so it cannot fall before its client has the ground, but never later than 60 s after the save load (then 1 s for each new body): a player whose menu failed has no bloodline and never gets an `IntroDone`. The attribute is cleared when the character reaches the hub square, 60 s after the server's `IntroDone`, or 600 s after the save load without one. Dying while it is set: back to the hill. Players arriving together stand 3.5 studs apart, each on a line that runs over the lake's bridge (`Arrivals` LANES). Rejoining: not a first session, so the gatehouse pads, even if the first arrival was not finished. A save that fails to load: the player is kicked as always and nothing else happens. The client sends nothing.

### Shots, cards and narrator lines

Client only: nothing here is sent to the server or saved. The pure rules are in `src/shared/ShotRules.luau`, the words in `src/shared/Chronicle.luau`.

- **`Cinematic`** (local player, true or nil) has one owner, `src/client/CameraShot.luau`: `take(name)` and `release(name)` with a name per holder (`Arrival`, `Boss`, `Waystone`). It is cleared when the last holder lets go. `CombatHud` is the only reader that hides the HUD.
- **`CameraShot.play(shot)`** runs one shot: black bars of 9% of the screen at the top and bottom (in 0.4 s, out 0.6 s, over the HUD and out to the glass edge); any key, tap or newly pushed stick after 0.4 s ends it with an ease of 0.4 s to the play camera, or less when the shot has less left: cut short or not, it is never longer than planned. A second holder (a waystone trip) ends it at once and keeps the camera. The field of view goes back to `ViewAngle.base()`, so a sprint's extra degrees never stay. With reduced motion the camera stays the player's and the bars only fade.
- **Arrival** (`VistaReveal`, 7.0 s): the shot of "First arrival" above. The line `firstSteps` starts 2 s in and is written over the bars, also after a skip.
- **Boss entrance** (`BossPresentation/Entrance`, 2.0 s, shorter for a mini-boss that wakes, once a session for each boss; a world-event boss counts apart): the boss is awake, at most 130 studs away, and nothing stands between it and the player's head or the shot's camera. A boss that is farther away or hidden gets its shot later. The camera stands 6 studs over the ground, 45 from the boss (1.2 heights from a taller one), and moves in 4; there is no shot while it would stand nearer to the boss than the boss is tall. The body stands still for these 2 s at most; a held key counts again right after. `BossShot` is true on the local player meanwhile.
  - Not too near: `ShotRules.BOSSES` holds for each boss how far its longest blow lands (`reach`) and that plus 2 s of its chase speed (`near`), from the `Bosses` table: golem 57 and 93 studs, Thornmaw 15 and 59, Ashen Warden 17 and 53, Mirefang 14 and 66. Nearer than `near` the boss counts as met, without a shot or a line. The sea's boss has no row and no entrance.
  - A mini-boss that wakes: while it rises (`emergeTime`: Mirefang 1.4 s, Thornmaw 1.6, Ashen Warden 1.8) the server neither moves it nor lets it strike, so its shot may start nearer than `near`, but not within `reach`. The shot, with its bars and the way back, ends before the rise does: it lasts `emergeTime` less the time since this client last saw the boss asleep and less the ping. No such shot when that time is over 0.3 s, or when the client saw the boss asleep for less than 2 s (a swipe from before it sank could still land); then the rule above holds.
  - At peace: the player has not hit, cast or been hit for 8 s, used no prompt for 15 s and swung no pick for 8 s; is on the ground, not in the water; has no ride, trip, window, card, other shot, cast line (`Bobber`), forge strike or build (`KeysTaken`); and no other awake enemy is within 60 studs (another boss: within its own `near`, if that is more).
  - With another living player within 60 studs, who could strike one that stands still, the entrance is soft: thin bars (4% of the screen, under the HUD, 1.6 s in all), the boss theme and the footnote. The camera, the HUD and the controls stay the player's, and neither `Cinematic` nor `BossShot` is set. It counts as seen. A party is no exception (`ShotRules.staging`). 60 studs covers melee and most casts, not the long shots (90 to 230 studs, such as Ember Bolt, Kiln of the Sky and the ranged weapons); from there a blow ends the film.
  - No footnote when a waystone trip began in the meantime.
  - A hit, the boss's end, a waystone trip, the boss within its `reach`, or another player or awake enemy that comes within the distances above ends it.
  - Its footnote (`Chronicle.SEEN[BossId]`, or `eventSeen`) starts at 0.7 s. It is gone after 8 s, or when the player is hurt.
- **Place cards** (`ZoneDiscovery`, drawn by `Banners.card`, the one card style, also for `Banners.chapter`): name, thin gold rule, small line; no slab; middle at 0.24 of the screen and 0.14 of it tall. The first time at a place: 0.6 s in, 2.5 s held, 0.8 s out, then the place's line. The place stays new until that line was read: one lost to a fight or to the next place comes with this place's next card. Later entries: the name alone, 1.5 s, never twice within 180 s for one place. 10 s between two cards. A talk that opens ends the card at once. The player keeps control.
- **Places without a zone** (`WorldLayout.PLACES`: the delve halls, the Book Tower, ruins, waters, the snow camp, the Ember Landing, the two coast landmarks, the Sky Archipelago) have only a card and a line. The map, moods, saves, tiers and shards do not see them; the sound does where `AudioMix.REGIONS` has a row for one (the delve halls, the waterfall, the snow, Harbour Reach). They are new once a session, because only zones are saved (accepted for now: 23 places). The first box that holds a point names it, so a later place's middle never lies inside an earlier one (`ShotRules.spec.luau`).
- **The swamp trail** (`Shared.LandmarkLayout`) leaves road 4 at (700, 1105), passes Mirror Tarn and the ribcage at (1080, 1772) and meets road 2 at (1530, 1500). The chained crystal turns over (426, 1038). Both are scenery: they have a card, but do not count for discovery.
- **`Chronicle.ARRIVALS[id]`** holds the subtitle and the line (at most 72 characters, no exclamation mark) for each zone and place; the spec fails if one is missing, or if more than 4 lines lean on nobody, no one, someone or anyone. The client says these lines, and `firstSteps`, itself, so it ignores the server's `firstSteps` and `zone`.

### Shared configs (pure, each checked by its `.spec`)

| Module | Holds | Read by |
|---|---|---|
| `ColorPaletteConfig` | The 60-30-10 palette: `PRIMARY` (60: limestone, mossy granite, emerald and olive ground), `SECONDARY` (30: patina teal and copper roofs, walnut timber, gilded trim, marble), `ACCENT` (10: Aether Gold, Arcane Cyan glow). Each entry `{ color: Color3, material: Enum.Material }`; `SHARES` sums to 100. | world build scripts (`tools/world/vista_hook.luau`), CombatHud (accent colours) |
| `LightingPresetConfig` | `HERO_CLOCK` 16.5, `GOLDEN_FROM`/`GOLDEN_TO` 16.2 to 17.2, `GOLDEN` look (Atmosphere density 0.22, colour, decay, glare, haze; grade contrast, saturation, tint; SunRays intensity; sky cover, clouds, motes; Lighting brightness, exposure, ambient, outdoor). `CAPITAL` {day, night, rain}: the royal capital's own looks, blended by `Moods.capital` in the `Hub` zone (day from 07:30, full 09:30 to 15:12, gone by the golden hour). `LANTERN_TOWNS`: the zones, hub and the four villages, whose nights use `CAPITAL.night` instead of the horror night, with `STORM_TOWN_NIGHT` on top in a storm; fog, Starfall and a storm by day look the same everywhere | Ambience palettes (the golden-afternoon keys), `Moods.capital` |
| `WorldEraConfig` | `WEEKS[n] = { name, rate }`: 1 Pure Myth 0.0, 2 Cyber Infiltration 0.10, 3 Convergence 0.25, 4 The Unwritten Era 0.50. `rateFor(week)` clamps to 1..4. `CYBER_TINT` Color3 and `TINT_AT_MAX` (grade tint strength at rate 0.5). `cyberChance(markerStage, worldRate) = min(markerStage, worldRate)`. | Frontier (server), Ambience (tint), the enemy spawner (planned) |
| `MovementConfig` | every movement and stamina number below | Movement (client) |
| `CombatUIConfig` | slot list with its keys, layout sizes, the hotbar (`HOTBAR`) | CombatHud, Hotbar, Intro (client) |

The design doc has five arcs (0, 10, 25, 40, 50 %); the brief has four weeks, so week 3 starts at 0.25 and 0.40 is a later live value of `WEEKS[3].rate`.

### World era (server Frontier, client Ambience)

On start, server `Frontier` sets `workspace` attributes `EraWeek` (= `Frontier.CURRENT_WEEK`) and `CyberisationRate` (= `WorldEraConfig.rateFor(EraWeek)`). Clients read them: Ambience lerps the grade tint toward `CYBER_TINT` by `rate / 0.5 * TINT_AT_MAX`; at 0 nothing changes. Rift silhouettes in the eastern mist are world models (`Skyline`, Persistent) and show in every week as a teaser.

### Long golden afternoon (shared WorldClock)

The cycle stays 1200 s (780 s day, 420 s night, dawn 6, dusk 18.5). The day is piecewise (2026-12-22): clock 6 to 15.2 in the first 180 s, 15.2 to 16.2 over 60 s, 16.2 to 16.8 (golden hour) over 360 s, 16.8 to 18.5 in the last 180 s. `phaseAt` and `elapsedFor` stay exact inverses. The night flag is unchanged.

### Movement (client `Movement`, numbers in `MovementConfig`)

- Shift: a press dashes. Gamepad: ButtonB the same way; touch: one button left of the jump button, a tap dashes. (2026-12-21, omivie's request: Shift is dash only, sprint is automatic, no glide.)
- Sprint: after `SPRINT_AFTER` 1 s of moving the character sprints by itself (WalkSpeed = `BaseSpeed` x `SPRINT_MULT` 1.45); letting go of the move input ends it, and the next move walks for 1 s again. Sprinting on the ground (not swimming, climbing or surfing) drains `SPRINT_DRAIN` 1 stamina/s; at 0 the character is exhausted (attribute `Exhausted`) and cannot sprint until stamina is back at `RECOVERED` 50. Pure helpers `MovementConfig.autoSprint(movingFor, crouching)` and `exhausted(was, stamina)`. Not before `IntroDone`.
- Other players more than 400 studs from the camera (200 on the Low tier) are not posed: the body plays the default clips (held weapons, casts, sounds and effects still run), and posing starts again 20 studs inside the range (`CharacterAnims`).
- Crouch: while the character attribute `Crouching` is true (set by `CharacterAnims`, key C), WalkSpeed = `BaseSpeed` x `CROUCH_MULT` 0.5 and no sprint. Crawl (attribute `Crawling`, key X while crouched): x `CRAWL_MULT` 0.25, no dash. Neither can jump. The character attribute `MoveHold` (an `os.clock()` time, local only) stops the feet until then.
- Dash: `DASH_SPEED` 72 studs/s along the move direction (camera forward when standing) for `DASH_TIME` 0.22 s, then speed blends back. Fires on press. `DASH_COST` 20, `DASH_COOLDOWN` 0.45 s, one air dash per airtime. No dash, and no stamina cost, while the character is in `PlatformStand` (zipline, vine, knocked over) or otherwise bound.
- Jump presses (`UserInputService.JumpRequest`, so Space, ButtonA and the touch jump all work): `JumpRequest` repeats while the key is held, so a request less than `JUMP_DEBOUNCE` 0.15 s after the previous one is the same press and does nothing; in the air one press is a double jump (vertical speed `DOUBLE_JUMP_SPEED` 52, `DOUBLE_JUMP_COST` 15, once per airtime). There is no glide (removed 2026-12-21).
- Stamina: `STAMINA_MAX` 100; regenerates `REGEN` 14/s after `REGEN_DELAY` 1.2 s without spending, on the ground only. Written to LocalPlayer attributes `Stamina` and `StaminaMax` (local only, for the HUD).
- `Windstream` parts: only drawn (wind wisps along the LookVector); with the glide gone they no longer lift or push.
- `GuidancePage` parts: golden pages that hover along roads; passing within 6 studs refills `PAGE_STAMINA` 25 and hides that page for 20 s. Both tags are drawn and checked only within `CULL_DISTANCE` 250 studs.
- Server `HubSafeZone` also writes the Humanoid attribute `BaseSpeed` (24 in the hub square, 16 outside); the client multiplies it. Both also multiply by the Humanoid attribute `SpeedShare` (default 1, 0 to 2.5), which only `Combat.Pace` writes: `Pace.set(model, key, share?)` holds one share per key and multiplies them, for players and monsters. `StarterPlayer.EnableMouseLockOption` is false (Shift lock no longer fights the Shift key).
- Trust: movement is client-simulated as it already is in Roblox; no new remote and no server check. A speed cheat is not made easier by this; Server Authority is the later fix. The Character Controller Library was not used: it needs the Avatar Settings switch and a beta for custom abilities.

### Body feel (falls, death, camera; numbers in `BodyConfig`)

From Arczi's R6 movement pack, rewritten for this repo (`docs/CREDITS.md`).

- Falls (server `FallDamage`): the server measures height lost and landing speed. Past `LARGE_DROP` 15 studs a fall costs `DAMAGE_PER_STUD` 1.5 for each stud past 4. No damage in the hub square, in water, seated, surfing or knocked down. A teleport by the server calls `FallDamage.forget(player)` first, as Blink does. The client only adds the shake and the short stop of the feet. Trust: positions come from the client, as all movement does.
- Death (server and client `Death`): the body goes limp (`Surf.Ragdoll`), player attribute `Deaths` counts this session's deaths, `Players.RespawnTime` is `DEATH_SCREEN` 4.5 s plus `DEATH_FADE` 1.1 s. The client shows the pixel death screen, then fades through white into the respawn.
- Remote `CharacterAnims.Crawl` (toServer, `boolean`): accepted only while `Crouching`; standing up clears it.
- Camera (client `CameraFeel`): bob, sway, mouse tilt, landing dip, +20 degrees of view while sprinting, lower and darker while crouched or crawling. Reduced motion turns the bob, tilt and sprint view off. Left Ctrl is a smooth shift lock (`CameraFeel.ShiftLock`) in place of Roblox's own; the mouse is free while a screen in its `MENUS` list is open (add new menus there), and the body does not turn while climbing, swimming or `Planted` (character attribute, set during the fireball charge). Code that writes `camera.FieldOfView` reads the normal angle from `src/client/ViewAngle.luau`; a longer change, such as surfing, goes through its `setBase`.
- Players do not collide with each other (server `PlayerCollision`, collision group `PlayerBody`).
- `DamageScreen` flashes a red edge on lost health; the vitals are ten-block pixel bars.

### Consumables (server `Consumables`, numbers in `Consumables`)

Potions and food are used from the hotbar (keys 1 to 6).

- Remotes: `Consumables.Use` (toServer, `string` item id) and `Consumables.Used` (toClient, `string` item id, `number` cooldown seconds, fired only on success so the hotbar can start its sweep).
- Server checks: the id is a string and a key of `Consumables.EFFECTS` (`Net.on` check, 4 per second); the character has a Humanoid with Health above 0; the player's cooldown `COOLDOWN` 5 s (shared by every item) has passed; a heal-only item at full health is refused and nothing is spent; then `Inventory.remove(player, itemId, 1)` must succeed. Only then the cooldown starts and the effect applies.
- Effects: instant heal is `min(MaxHealth, Health + heal)`. Heal over time ticks every second for `healOver` seconds with `heal / healOver` each, and stops when the humanoid dies or the character changes; a new heal over time replaces the old one. A speed buff sets the Humanoid attribute `SpeedBuff` (multiplier) and clears it after `seconds`, unless a newer buff replaced it. The client `Movement` multiplies WalkSpeed by `SpeedBuff` when it is a number in (0, 2], else 1 (a separate attribute because `HubSafeZone` rewrites `BaseSpeed` every check).

| Item | Effect |
|---|---|
| `HealingDraught` | heal 40, instant |
| `SwiftTonic` | speed x1.25 for 20 s |
| `EmberElixir` | heal 60 over 15 s |
| `StarlightPhial` | heal 100 instant, speed x1.15 for 30 s |
| `HerbStew`, `RoastMeat`, `GrilledFish`, `HoneyBread` | heal 25 over 10 s |
| `FisherBroth` | heal 40 over 10 s, speed x1.15 for 60 s |
| `AnglerFeast` | heal 60 over 10 s, fishing luck x1.5 for 600 s (not saved: lost on leaving) |

- Abuse: the client only names an item. Ownership, cooldown, full-health refusal and every amount are server-side, so spamming the remote, naming an item it does not own or an id outside the table does nothing (rate limit and check drop it). Speed is client-simulated like all movement (see Movement, Trust), so the buff cap of 2 only bounds honest use.
- Studio only: setting the workspace attribute `DebugConsumables` to true tops every player up to 3 of each consumable (Studio saves use their own `Studio_` scope). Live servers ignore it.
- Sources: `GrilledFish`, `FisherBroth` and `AnglerFeast` are cooked from caught fish (see Fishing). The potions and the other food have no brewing or cooking yet (Items.luau names the Alchemy Cauldron and the tavern hearth) and only move between players through island shops, so outside Studio a player rarely has one of those.

### Mana (server `Mana`, rules in `Shared.Mana` with `Mana.spec`, #157)

The third resource beside health and stamina: 100 at most, 7 back every second from the moment it is spent, full on joining, not saved. Dying does not refill it.

- State: one player attribute, `ManaFullAt`, the server time at which the bar is full again (nil = never spent). Nothing ticks. `Shared.Mana.of(player)` gives the amount right now on the server and on every client.
- **Hook for skills (Combat, omivie):** on the server, after the skill's own checks and before its effect, `if not Mana.trySpend(player, cost) then return end` with `local Mana = require(ServerScriptService.Server.Systems.Mana)` (or `script.Parent.Mana`). It takes the whole cost and returns true, or takes nothing and returns false. On the client, `Shared.Mana.of(LocalPlayer) >= cost` only decides how the button looks.
- Costs belong to the skills' own data. `Abilities` checks and spends it for every cast (`mana` in the ability tables).
- Abuse: there is no remote. An attribute a client changes stays on that client, so a cheat can only repaint its own bar. A negative, NaN or infinite cost is refused, and skills used in the same frame are paid one after another.

### Combat HUD (client `CombatHud`, layout in `CombatUIConfig`)

Display only: `Combat` and `Abilities` bind the keys. (2026-12-23, omivie's request: four abilities on Q E R F, no ultimate.)

- Skills: with a mouse or gamepad, a row of four round glass medallions with a thin quiet rim at the bottom right, level with the hotbar: `Ability1` to `Ability4` on Q E R F, on a gamepad L1 R1 Y L3 (`CombatUIConfig.SLOTS`; the letters follow `PreferredInput`). On a narrow window the row lifts above the hotbar row, and above the vitals when it would reach them. The key stands at the bottom of each circle and the mana cost at the top. A locked slot shows a small padlock, no text; a slot whose cost is more than the player's mana is greyed until the mana is back. Attack (left click), Block (right click), Dash (Shift) and Quick item (Z tap) keep their keys but have no button there. On touch the four ability buttons (46 px, at least 8 px apart) stand on an arc round the jump button (`CombatUIConfig.ARC`), above the touch row; there is no Attack, Dash or Quick circle (a tap on the world attacks; Dash has its own button from `Movement`), and a narrow phone slides the hotbar left of centre to clear the arc. A cooldown reads in whole seconds.
- Hook API for `Combat` and `Abilities`: `CombatHud.setSlot(slotId, { name?, icon?, color?, locked?, cost? })` (`color` tints the icon), `setCooldown(slotId, seconds)`, `setCount(slotId, text?)` (a small text on the rim; `Combat` shows a weapon's hits to its power on Attack), `pressSlot(slotId)`, `poor(slotId)` (not enough mana: red rim and a short shake), `onAbility(callback(index, down))` (a finger on an ability slot), `quickItem` (a signal fired by a Z tap). `setSlot` and `onAbility` also work before `CombatHud.start`; the other calls are dropped until then. A new `setCooldown` (or 0) cancels the running sweep. `CombatHud.reach()` gives how far the cluster reaches in from the right edge, in pixels.
- While a screen uses the ability keys itself (the Forge anvil, island building), the LocalPlayer attribute `KeysTaken` is true.
- While riding (`Riding` on the LocalPlayer) the four ability circles are hidden: abilities are off then. On touch `CombatHud.riderSpot()` gives a free place on the arc, where Mount puts its Rear button.
- Bottom-centre (`CombatHud/Vitals`), on top of the hotbar: three thin lines of `VITALS.width` with a small gold diamond at each end. Health (Humanoid) is crimson: a lost part turns white-gold, holds, then drains; a heal or a change of gear leaves no trail; under 25 % the line pulses. Under it stamina (attributes above) in amber and mana (`Shared.Mana`) in arcane blue. Reader rank (LocalPlayer attribute `ReaderRank`, written by server MemoryBook) and the health number stand above them. The row under the lines says in words what is on you: "Stunned", "Silenced", "Exhausted" (the stamina line turns ember with it), "Poisoned", "Swift" and "Lucky" with their seconds, the layers a skill of each magic type left on you by that type's own word (`Abilities.BY_TYPE[type].status`: "Burn 3", "Chill 1", blood's "Ebb 2", poison's "Dose 2"; character attribute `Layers`), and each hurt limb. On touch the row grows to the left, where the screen is free. Words that do not fit before the thumb stick at rest (or on the screen) are counted in a "+2" chip at the end; the first ones above stay (`CombatUIConfig.chipsThatFit`).
- System menu (`CombatHud/Menu`): six small glass icon buttons (32 px) with their key in the corner, in a row under the minimap's region name: Bag (B; I works too), Character (P, for now the Bag's character view), World Map (M), Memory Book (J), Powers (K), Settings (Tab). On the player's own island B is the build key instead. Touch: Bag and Settings only, in a small row at the top (Map, Book and Powers are in the touch row).
- Top-left, below Roblox's own buttons: the story tracker, a borderless glass strip with a gold bar down its left edge (`Theme.strip`), with the step, the distance to the target in metres (studs x 0.28) and one line of help (a card under 200 px wide, on a small phone, leaves the step out); the Objective strip under it. Banners toasts are glass cards at the top centre, at most 460 px wide and narrower in a small window, so they stay off the quest cards and the map; while the Chronicler's Fable strip shows, they stand under it (`Banners.makeRoom`), and the chapter ribbon and the strip wait for each other. Dawn has only the strip. On a phone both stand under the top buttons and the quest cards step aside (`CardsAside`); the strip is also clear of the minimap.
- Top-right (top-left on a phone, a touch screen whose shorter side is 500 px or less): the round minimap, the time and weather as a small badge over the map's lower rim, then the next weather, the region name (from `Zone`), the system menu and the beacon line. `Minimap.underSpot()` gives the free spot under the region name, where the menu and the beacon line stand. It takes its touch scale in a window under 700 px tall. Hold Z still zooms 2.5 x; zoom starts after 0.15 s so a tap is the quick item. The minimap shows `NPC_Anchor` roles (a picture on a dark disc in the role's colour; a side-request giver keeps "!") and revealed `VistaLandmark`s.
- Bottom-left: the chat window (TextChatService `ChatWindowConfiguration` bottom-left, background 0.6 transparent). There is no key-hint line: the keys are listed in Settings (`Controls.KEYBOARD`, `Controls.GAMEPAD`).
- Test tools (`DevTools`, client and server): a small DEV button on the left edge, closed by default, with the next time of day and, once `Shared.WeaponStyles` is in the game, a recipe-tree weapon to hold. For admins only, in Studio too: every call of `DevTools.Clock`, `DevTools.Weapon` and `DevTools.Run` asks `Admins.has(player)`. A call from anyone else is dropped without an answer, with one line in the server log per player and remote per minute. The Player attribute `Developer`, set at join, only tells the client to draw the button. For a Studio test with a local test account, set the workspace attribute `AdminTestUser` to its (negative) UserId before Play; it does nothing on a live server.
- Admin commands: `DevTools.Run` (command, arguments) runs one command of the table in `docs/spec/PHASE1.md`. `Shared.AdminCommands` holds the exact argument shapes and the places `goto` knows (spec: every command against NaN, infinities, wrong types, extra, cyclic and missing keys, a metatable); server `DevTools/Commands.luau` does the work, only on the caller or the world. Every command that runs prints one line `[Admin] <UserId> <command> <arguments>: <result>`. `AdminFly` and `AdminNoclip` (Player, true or nil) end on the server at death, at a new character and before a `goto`; whoever is off the list also loses `AdminSpeed` and `Developer`. A boss taken away by `boss reset`, or an event ended by `event stop`, pays nobody. `Funnel` does not count an admin, and `Exploration` writes no admin to the shard leaderboard's store (a row from before stays until it is removed by hand).
- Admin panel (client `AdminPanel`): an ADM button under the DEV button (left of it on a phone) opens six tabs of buttons: Move, Teleport, Items, Stats, World, Bosses. It is built when the server has set `Developer`, starts closed, and shows the last `DevTools.Reply` in its top line. `Flight.luau` flies the character while `AdminFly` is true: move keys or stick in the camera's direction, Space or Up, Left Shift or Down, at 60 studs a second times `AdminSpeed`. On touch, Up and Down take the places of the dash and surfboard buttons (`Theme.touchRowPosition`). The open panel lies over the DEV button. Turned off in the air, it sinks to the ground and only then lets go, so the landing does no harm; turned off inside a wall, noclip first moves the character out.

### Tags (2026-12-17)

| Tag | On | Attributes | Read by |
|---|---|---|---|
| `EnemySpawn_Patrol` | invisible anchored marker Part on ground of 18 degrees or less | `FactionId` string, `AggroRadius`, `LeashRadius` (> AggroRadius), `CyberisationStage` 0 to 0.5, `PatrolRadius` | **not built**: no game code reads it (the enemy spawner). `tools/world/vista_hook.luau` writes markers and `qa_scan.luau` checks their attributes |
| `EnemySpawn_Camp` | same | same, plus `CampSize` | same |
| `RoamingBoss_Arena` | invisible anchored Part, centre of a boss's field | same, plus `BossId`, `Radius` | same |
| `NPC_Anchor` | invisible anchored Part where an NPC stands | `Role` ("Blacksmith", "Potions", "Inn", "BloodlineAltar", "Outpost", "Townsfolk"), `Label`, `Giver` (Townsfolk only: a `Shared.Townsfolk` id) | Minimap (client), Townsfolk (server), Limbs (server, `Potions`) |
| `DroppedItem` | a sack the server makes for a dropped item (never placed by hand) | `Owner` (UserId of who dropped it) | Bag (client: hides the prompt from everyone else) |
| `Townsfolk` | an NPC model the server builds (never placed by hand) | `Person` (a `Shared.Townsfolk` id) | Townsfolk (client: the Dialogue anchor) |
| `StoryTriggerZone` | invisible, non-colliding volume Part | `LineId` (a `Chronicle.LINES` key), `Once` bool (default true); or `Entry` (a Memory Book id) with `EntryNote` | StoryTriggers (server): fires `Chronicle.Line` to a player inside it, once per player per session; with `Entry` it writes that Memory Book entry instead, once per save. A part with `Entry` = `seal:cyber` (the oasis) replaces the one the server makes at `Chapters.EDGE` |
| `VistaLandmark` | anchored Part at a landmark | `RevealBy` (a WaystoneId), `Label`, `Hint` | VistaReveal (client): when the server fires `Waystones.Unlocked` for a freshly found stone (never for saved stones loading at join) whose id is `RevealBy`, raises a soft gold light shaft, a ring at its foot and a label over each landmark for 10 s; Minimap keeps a marker |
| `Windstream` | invisible, non-colliding volume Part, LookVector = wind direction | `Strength` number | Movement (client) |
| `GuidancePage` | small anchored Part, no collision | none | Movement (client) |
| `FishMerchant` | anchored Part or Model at a fish stall | none | Fishing (server): adds the "Sell fish" prompt and accepts sales within 16 studs |
| `CookingFire` | anchored Part or Model at a fire or cooking pot | none | Fishing (server): adds the "Cook" prompt and accepts cooking within 16 studs; Rays (client: a flame in it, on a phone) |

`Chronicle.LINES.firstSteps` reads "The page was blank until you looked east, and found a city waiting on it."

### The vista (place, built by `tools/world/vista_hook.luau` in `Workspace.Map.SpawnHub` and `Workspace.Map.OpenWorld`)

North = -Z. As built (sections run in order: Clear, Stone, Gully, Viaduct, Cathedral, Falls, Rifts, Markers, Pads, Leap, Lane; each is skipped once its attribute is set on `Map.OpenWorld.VistaHook`; moved-out models go to `ServerStorage.GreyboxBackup.VistaHook`):

- Spawn: only the three hub pads that face the vista, away from the gazebo dais, stay enabled ((60, 0), (30, 52), (-30, 52)); the rest are off. Intro hands over facing Meadowgate at a 3 degree pitch (12 degrees showed only the floor).
- Meadowgate (`WaystoneId` Meadowgate, `WorldLayout.WAYSTONES`) at (470, 480) on the meadow below the terrace. Measured run from the (30, 52) pad, sprinting along the pages: 21.6 s to the unlock (Studio, 22 FPS; it swims about 2 s across terrace water near (190, 210) and about 3 s across the gully stream near (360, 380); a glide over the page arc skips the stream).
- Route: the 12 `GuidancePage`s follow the pad-to-Meadowgate line, at head height on the terrace, then in an arc over the drop. The terrace parapet has a 24-stud opening where that line crosses it (228, 244), so a sprint runs off the edge into the `Windstream` (265, 48, 280; 70 x 40 x 140 along the route) instead of sliding along the fence. The playground `BounceStall` that stood in the landing moved 7 studs out of the lane. `StoryTriggerZone` MeadowEdge (224.5, 50, 237; 40 x 40 x 213) speaks the meadow-edge line.
- From the stone a viaduct (3 x `Bridge_A` at 1.15, deck 14, bearing 130) crosses the gully to the Cathedral Ruins, nave centre (861, 809), floor 13 (Slate filled to 13 renders at 14, level with the deck). The gully rises from the Crystal Falls plunge pool (395, 640) under the viaduct back to the meadow. Crystal Falls (cliff face x 400, z 690) has the Wind Shrine on a ledge behind the water: the `WindShrine` tag moved there, so StoryQuest step 2 (`STORY[2]` = (400, 662)) and its guide follow; its hint reads "Find the Wind Shrine behind Crystal Falls." The chest there is decoration only (no reward yet).
- `VistaLandmark`s revealed by Meadowgate: Cathedral Ruins (861, 809), Colossal Stone Golem (`RoamingBoss_Arena` GolemArena at (1092, 490), `FactionId` "Wild"), Crystal Falls (400, 662). Measured: the three pillars and labels appear 0.8 s after the unlock and the Chronicler speaks the reveal line.
- Two rift silhouettes in the eastern mist, Persistent and tagged `Skyline`; distant models use SLIM.
- Decoration is CanCollide, CanTouch and CanQuery false; parts under 4 studs cast no shadow; only the World Tree, the Book Tower, the rift silhouettes, the markers folder and existing Persistent models (waystones, intro cameras, forge anvil) stream as Persistent.
- Streaming: `StreamingMinRadius` 256, `StreamingTargetRadius` 600 since 2026-12-24 (#148; the budget table is in `ROBLOX_VISUAL_AND_FPS_SPEC.md`). Before that 1200 (was 2500 from the living-world pass, then 1024; the Aevrathos overhaul asked for 1200-2000 and took the low end: at the spawn pad 15.8k client parts and 28-30 ms against 15.2k and 27 ms at 1024), `StreamOutBehavior` Opportunistic. Measured in Studio Play at graphics level 21, the same two views (spawn pad, Meadowgate toward the cathedral): 40-45 ms a frame with 40-48k client parts at 2500, 23 ms with 13-15k at 1024; Studio with no map at all runs 21.6 ms, so Studio itself is the floor and 60 FPS is checked on a real client only. The whole vista build costs about 2 ms of that. Landmarks, World Tree, mountains and sky islands still show; trees past about 1000 studs fade into the haze.

### The spawn grove (place, built by `tools/world/spawn_grove.luau` in `Workspace.Map.SpawnHub.SpawnGrove`)

Sections Frame, Silhouettes, Ruins, Braziers, Trees, Clutter, Flicker, CrownGlow; each is skipped once its attribute is set on `SpawnGrove`. Built on 2026-12-17: 616 parts, 9 lights, 18 emitters.

- The plaza round the gazebo is a 280-stud limestone disc (`Streets.Plaza`, top at y 40), so grove pieces stand on the grass past its rim (r 140) or, for braziers, on its edge.
- Frame: 5 of 8 trees (dead and amber oaks) on both sides of the vista wedge (20 degrees each side of the pad-to-Meadowgate line); the wedge itself stays empty (0 grove parts in it, checked).
- Silhouettes: 5 large slate ruins (arches, a wall, broken pillars) 300 to 470 studs out, facing the pad, with ivy strips. Ruins: 5 small clusters with fallen columns and rubble.
- Trees: 16 round the plaza rim and 36 in the village, amber, oak and dead; Clutter: grass, ferns, mossy rocks and logs round them and a lawn ring just past the rim.
- Braziers: 9 (5 by the ruins, 4 on the plaza rim), each a PointLight tagged `TorchFlicker`, flame and ember emitters and a `FireLoop` sound. Existing hub fire lights are tagged `TorchFlicker` too.
- Collision: leaves, grass, ferns, rubble and small rocks have CanCollide, CanQuery and CanTouch off; trunks, ruins and large rocks collide; CanTouch is off on every grove part.
- Mood (2026-12-21): shade is warm and readable (golden hour Ambient (122, 106, 112), OutdoorAmbient (176, 152, 146)), Atmosphere Density 0.22 and Haze 1.2 with honey-cream haze (242, 206, 160) near and a pale peach horizon (240, 196, 160), so the low sun lights the grass gold and far landmarks fade warm; the World Tree's crown still shows through the haze (its low-quality copy at `SkylineBrightness` 4).

### The visual pass (place, `tools/world/visual_pass.luau`, 2026-12-17)

Runs over every `Workspace.Map` area whose `Owner` is jackon-jn; safe to run again (it changes only what is still in the old look). Place v401 holds the result (v400 the first pass, before Texture); v397 is the version before it.

- Glow: tagged `NightGlow` windows, lamps and hub orbs that were Neon by day become `GlowConfig.DAY_GLASS` (they glow only at night). Untagged lit windows (house, district and tower `Glow` parts) and lantern and lamp-post glows get `NightGlow` and a `GlowColor`. Flames (`BrazierFlame`, `FlankFlame`, `HearthFire`, brazier and campfire cores) take `FLAME` and `FLAME_CORE`. Golden maples' Neon leaves become leafy grass with the golden-leaf variant. Spirit flora, fairy petals and rift crystals take their dim `GlowConfig` colours; `FarGlow` crown parts take `CROWN_TONES`. The spirit stag and the astrolabe keep their glow.
- Colour: rust canopies become `AMBER_FOLIAGE` (dark leaves darker by `AMBER_SHADE`); plain red clay roofs `ROOF_TERRACOTTA`; plastic roofs slate (`ROOF_SLATE`, `Aev_SlateRoof`); white textured roof variants `ROOF_TILE_TINT`.
- Texture: kit foliage and bark parts named in `VisualDirection.FOLIAGE_TEXTURE` (Leaf, LeafDark, LeafAutumn, Pine, Ivy, Bark) that still have no variant get their photo variant (`Aev_LeafCanopy`, `Aev_GoldenLeaf`, `Aev_OakBark`) and a light tint picked per tree from `tones`, so canopies read as leaves, not brown rock. The leaf variants' metalness maps are cleared (they made pale glossy patches; the old id is kept in `OldMetalnessMap`). 2026-12-17: 21,305 parts and 37 `GameeeKit` parts; 0 plain foliage parts left. `assemble_kit.luau` still builds plain parts, so run this pass again after a kit rebuild.
- Budget: the shadow and query rules in `docs/ROBLOX_VISUAL_AND_FPS_SPEC.md` (Clutter rule). Results: 24,857 parts stopped casting shadows, 17,259 stopped answering raycasts, 43,058 meshes got Box collision; tagged, collidable, prompted and attributed parts were left alone.

### Dark-glass UI theme (client `Theme`, 2026-12-24, issue #157)

Replaces the cream parchment theme (2026-12-21) on every screen: a grimoire's gold and wax over dark translucent glass.

- `Theme.panel` is dark green-charcoal glass (`GLASS`, transparency `GLASS_ALPHA` 0.18) with one quiet edge (`EDGE`). Gold is kept for what is selected or most important: the panel, slot and button edges are not gold, the open tab, the held hotbar slot and the hover glow are (`Theme.brown`, the HUD's small discs, has the quiet edge too). `Theme.ornaments(window)` frames a window: two thin lines of old gold (`LINE`, 2026-12-28, `Theme.goldLines`: only windows have both; the Bag's stats sheet and item card have the outer one) and the four corner gems, and lets the window settle into place in 0.12 s each time it opens (not with Roblox's reduced motion): for windows, not for small cards or for a panel with its own list layout or padding (put those on an inner frame). `Theme.rowInset(list)` leaves room for the borders of the rows in a scrolling list. `Theme.button` is lighter glass (`GLASS_LIFT`) with a quiet edge and cream serif text.
- `Theme.rowList` is a window's scrolling list (4 px gold bar, 8 px between rows) and `Theme.row` a raised row in it (2026-12-28): waystones, altar, fishmonger, cooking fire, island menu and shop. `MenuKeys.stayNear` closes a window that belongs to a place (stone, altar, stall, fire, sign) once the player has walked off, died, or the thing is gone; it looks five times a second and ends with the window. `MenuKeys.refill` draws a window's rows again and gives a gamepad its place back (`Shared.MenuFocus`: the same button in the same place, else the nearest). `Steady.step` runs one step of a loop that lasts the whole session, so an error is told once and never ends the clock, the minimap or the toasts.
- Frame work (2026-12-28): a screen listens to a frame event only while something on it moves, and stops itself: the open map, build mode, the poison edge, the heartbeat, the story light and its card. The minimap (20 times a second, only while the HUD shows) and the day clock (once a second) are timed loops.
- `Theme.sealButton` is the one close button: the World Map's red wax seal with an X, 44 px (48 on the map's marker card on a phone, whose paper shows a little smaller), in the window's top right corner, on every window (the title book keeps its own page buttons).
- `Theme.hover` gives a button a soft gold glow and a quiet paper rustle under a mouse or a gamepad's selection. A press flashes the same glow, on touch too: no button changes size, so nothing beside it moves. A button with nothing to press (an empty Bag cell: `Selectable` off) does none of this.
- Colours: `TEXT`, `PARCHMENT`, `MUTED`, `GOLD`, `GAIN` and `LOSS` all read at 4.5:1 or better on the glass, even with a white sky behind it. A gain or a loss is never told by colour alone. Colours that belong to content (rarity, bloodline, boss) are its own and may read lower over a bright sky.
- Paper is for the held map, the journal, the title book, dialogue, narrator lines and readables (`Theme.paper`): `PAPER`, `WOOD_DARK`, `LEATHER` and the `INK_*` tokens belong to their pages. `Theme.label` on a frame with the attribute `Paper` is inked (`Theme.ink`): the light theme colours become their ink and no shade is drawn.
- Five text sizes: 12, 14, 16, 20, 26 (`TEXT_CAPTION`, `TEXT_SMALL`, `TEXT_BODY`, `TEXT_HEADING`, `TEXT_TITLE`). `Theme.label`, `button` and `tab` round any size up to 30 to one of them, so nothing they draw is under 12 px; a larger size is a display number. Spacing steps are `Theme.SPACE` (4, 8, 12, 16, 24).
- No black text outline: `Theme.label` draws a soft shade behind the letters that fades with them. `tools/ui_audit.luau` counts what still breaks these rules.
- Fonts stay Garamond (titles, buttons) and Merriweather (body).

### Hotbar and Bag (client `Hotbar`, `Bag`; layout in `CombatUIConfig.HOTBAR`)

- Roblox's Backpack bar is off for good (`SetCoreGuiEnabled(Backpack, false)` in `Hotbar.start`; the title screen no longer turns it back on).
- Combat line (client `CombatHud`, bottom centre): with a mouse or gamepad one line of 48 px circles, Q E R F then up to two potions, 16 px above the screen edge, scaled down on a narrow window (`CombatUIConfig.bottomRow`). The potions are what the tool bar's first two item slots hold, and show that slot's number and count; a place with no item is not drawn but keeps its room, so no other key ever moves. On touch the line is Tools and the two potions, 82 px up (above the touch row), and Q E R F stand on the arc round the jump button. A rider keeps the potions; Q E R F belong to the mount. The vitals stand on the line, and their last row names what is on you (above): Poisoned, Swift and Lucky with whole seconds left (from the player attributes `PoisonedUntil`, `SpeedUntil`, `LuckUntil`, server time, display only).
- Tool bar (client `Hotbar`): the six slots below, shown only when wanted. Until the first press of a slot in a visit it stays; then it shows for 6 s whenever something new enters it. With a mouse also for 4 s after a number key and while a tool is held, 40 px slots bottom right (over the vitals where the combat line leaves no room beside it). On a gamepad, which has no number keys, it stays. On touch: the Tools button opens it over the vitals, sliding left of the skill arc, and choosing a tool closes it. Its slots are never under 44 px: where one row of six would need smaller ones (a narrow window, or the bar docked in a narrow Bag), it takes two rows of three (`CombatUIConfig.barFit`). With the Bag open it docks under the panel.
- Slots, always 6: what the player placed there, and in the slots that fill themselves the tools (Backpack and the held one, in the order they arrived), then the potions and food they carry in `Consumables.ORDER`; a slot with nothing left is empty glass. Items show their count. A placed item that is not carried stays, dim, and works again when one arrives. A tool slot shows the tool's `TextureId` or its Bag icon, and a gold 3 px frame while held. Keys 1 to 6 (an `InputContext` "Hotbar"; ignored while typing in a TextBox and before `IntroDone`) or a click or tap: a tool equips (`Humanoid:EquipTool`) or puts away (`UnequipTools`); an item fires `Consumables.Use`. The client checks first what the server checks (alive, has one, cooldown, heal-only at full health) and flashes "Wait" or "Full" on the slot instead of sending. On `Consumables.Used` every item slot sweeps the shared cooldown and `ShardTake` plays.
- Bag (issue #79; numbers and list rules in `Shared.InventoryConfig`): I (bound through ContextActionService above the default camera, whose zoom key I otherwise takes it before any InputContext) or the menu's Bag button (B). Tab opens Settings. One full-screen panel at a time (`Theme.claimPanel`).
  - **Camera** (`InventoryCameraController`): about 0.55 s from the player's view to a level view 9.5 studs in front of the character, slid sideways so they stand in the middle of the space left of the panel; the character turns to face it, the camera does not circle them. The background softens through Quality's `QualityDof` (nothing on tiers without it). A wall behind the camera pulls it in. Seated, in the air or with the camera in other hands, the panel opens without the camera move and without the equipment slots.
  - **Closes** (0.35 s, everything back together) with I, X, B on a gamepad, a click or tap beside the panel, the stats bar and the card, walking off, or losing health (the small bites of a poison do not count, a hit while poisoned does); at once on death or when another panel or system takes over. Opening it ends an open dialogue; it does not open in photo mode. Keys still held from before opening do not close it until they are let go and pressed again.
  - **Panel** (dark glass, slides in from the right): gold, a sort button (Type, Rarity, Quantity, Value; the most first), underlined tabs (`Theme.tab`) All, Equipment (tools and forged blades), Consumables (potions, food), Materials (materials, fish, trophies), and a scrolling grid 6 cells wide with up to 5 rows in view. No capacity limit. A cell has the border of its rarity and, above Common, a glow in that colour and the rarity's first letter (never colour alone). A thing first carried after the game began (`IntroDone`) has a "New" mark until it is pointed at, selected or tapped. Counts come from `Inventory.Sync`, tools from the hotbar's list.
  - **Item card**: name, rarity and kind, description (`Items.rarity`, `Items.desc`), effect, sell price, and for a weapon or a piece of gear what it would change compared with what is worn or in hand (`▲ +5 Attack` green, `▼ -3% Defense` red). It stands left of the panel, never over the grid. Pointing at a cell or selecting it shows the card; a click, tap or A pins it with its buttons: Equip, Put away, Drink or Eat; Quick slot (keeps it in the slot that already shows it, else in the first slot that fills itself) or Unpin (the slot fills itself again, so the item can still show there); Drop. Another click on the cell, or B, lets it go. A double-click or double-tap acts at once. Drink and Eat are the exception, so nothing is used by accident: their button takes a hold of 0.6 s (a gold fill shows it; letting go or closing the card stops it) and a double-click does nothing. On a gamepad one A on that button is enough: the A before it only opened the card.
  - **Quick slots from the Bag**: with an item on the card, 1-6 or a press on a slot keeps it there; or drag it from the grid onto a slot (`InventoryDrag`: a mouse lifts it after 8 px, a finger after 0.3 s, a quicker swipe scrolls).
  - **Drop**: `Inventory.Drop` below. The first press asks "Sure?"; after the second, more pieces of the same thing go without asking until the card changes. Tools and fish cannot be dropped.
  - **Equipment slots**: Head, Chest, Right arm, Right leg on one side of the character; Main hand, Off hand, Left arm, Left leg, Accessory on the other. A slot is a glass diamond with a thin gold edge; the edge of a worn piece takes the colour of its rarity and, above Common, glows. Main hand shows the held tool (a click puts it away). The four limb slots hold limb gear (see Limb gear) with a durability bar, red when worn out: a click shows the piece's card with Take off and Repair, or on an empty slot where such a piece comes from. A bracer or greave goes on with Put on (the less protected side) or by dragging it onto a slot; the slots it fits light up. Head, Chest and Accessory hold body gear (see Body gear) the same way, without a bar or Repair. Off hand shows a lock until shields are agreed after the new combat; a short screen leaves it out, moves Accessory into its place and hides the slot names (the card a tap opens has them).
  - **Stats**: Health, Attack (the Sword's damage range while held, else "-"), Defense (the share of limb damage worn limb gear takes, averaged over the four limbs; it does not lower health damage), Mana, Stamina, Speed: a slim glass bar under the character. While a card shows, what using or equipping that thing would change stands next to the value in green or red (`100 / 100 +40`; a short screen has room only for the new value, after ▲ or ▼) (`InventoryConfig.preview`).
  - A light dim with darker edges (the gui `BagShade`) fades in with the panel. No BlurEffect: it would blur the character too.
  - The hotbar moves under the panel and keeps working; with an item's card open, a slot (its key, or a tap on touch) keeps that item (`Hotbar.pick`), and pressing the slot it is already in lets that slot fill itself again. The other HUD screens (DisplayOrder under 20, and the clock chip), proximity prompts and touch controls are hidden meanwhile. The player attribute `BagOpen` (client only) says when it is open. Reduced motion skips every move.
- Gamepad: no button binds the slots or the Bag yet; the system menu's Bag button opens it, the first cell is selected, selection stays inside the panel, and B closes it.

### Dropping items (server `Inventory.Drops`)

- Locks (`Shared.ItemLock`, saved `Inventory.Locked = { [itemId]: true }`; an old save has none): `Inventory.Lock` (client to server) `(itemId: string, on: boolean)`, 4 a second; locking needs the item owned, an unknown id is refused. `Inventory.Sync` carries the locked ids second. The server refuses `Inventory.Drop` and the island shop's listing of a locked id; eating, crafting and wearing are not blocked. The Bag shows a padlock on the tile, "Lock" / "Unlock" on the card and a greyed "Locked" in place of Drop; the shop window greys it too. The closed Off hand slot shows a bar instead of a padlock.
- `Inventory.Drop` (client to server): `(itemId: string)`, 4 a second. Checked: a known `Items` id, a living player standing over ground, and at least one in the inventory. One piece leaves the inventory first, then lies in a small sack about 3 studs to the player's right, or under them at a wall or a ledge (the Bag turns the character, so a sack in front would end up behind them).
- Only the player who dropped it can pick it up (the server checks; other clients hide the prompt), so dropping is not a way to trade. They use its prompt or walk over it (from 1.5 s after the last piece): on a small phone the hotbar covers the prompt at the player's feet. Pieces of the same item within 8 studs share a sack. A sack lasts 60 s after the last piece, a player has at most 10, and they go when the player leaves: what is in them is then lost. A sack stays when the inventory refuses it (full stack).

### Quick slots (server and client `Hotbar`, rules in `Shared.QuickSlots`)

- Six saved values (save key `Hotbar`, `{ slots }`): `""` (fills itself), `"Lantern"`, a `Consumables` item id, or `"tool:<tool name>"` (1 to 40 bytes, valid UTF-8, no `|` or control characters). A new player gets five `""` and the lantern in slot 6. The server mirrors them, joined with `|`, to the player attribute `HotbarSlots`; the client draws only from that.
- `Hotbar.Set` (client to server): `(slot: number, value: string)`, 5 a second. Checked: a whole slot number from 1 to 6 and one of the values above. The server applies it itself (`QuickSlots.assign`): a value already in another slot changes places. The lantern is always in one slot: a new value put on it moves it to the last slot that fills itself, and is refused when there is none. Placing something the player does not have is allowed and grants nothing: equipping and `Consumables.Use` keep their own checks. A bad saved list is repaired on load (`QuickSlots.clean`).

### Lantern (server and client `Lantern`)

- Everyone has it from the start; it is not an item. `L` or its hotbar slot switches it (after `IntroDone`; not while typing). `F` stays a combat key.
- `Lantern.Set` (client to server): `(on: boolean)`, 4 a second. Checked: a boolean from a living player. The server only sets the player attribute `IsLightOn`, false at each spawn and on death, and never saves it.
- Each client draws the lamp hanging upright from the left hand, or on the back of the belt while that hand is busy: a guard raised, a two-handed or two-fisted weapon (`WeaponAnims` hold), the fishing rod, climbing, a vine, crawling, swimming, sitting, surfing, riding, a traveller carried, or the map or book held up, a caught fish held up (all read from published state). An unlit lantern is not drawn. In an eclipse (workspace `Eclipse`) the light is full whatever the hour and reaches further (beam 60 studs, glow 28), eased over a second. It draws the lamp (11 parts, 132 triangles), a warm `SpotLight` ahead (48 studs) and a small `PointLight` (16 studs) for every player whose attribute is true. Both are full from 19:00 to 05:00 and fall to 30% by day, except where daylight does not reach: `DepthConfig.gloomAt` brings them back to full between 30 and 120 studs down in the sea, and they stay full below y -300 (the underworld). Swell, flicker, sway and the match sound (own lantern only) are client-side; reduced motion turns off flicker and sway. Only the player's own beam casts shadows, and not on the Performance tier.

### Townsfolk and the dialogue box (server `Townsfolk`, client `Townsfolk` and `Dialogue`, data in `Shared.Townsfolk`)

Owner's answer (2026-12-21, stage 3 of the sword-surf reference pass): the givers of the side requests stand in the hub as NPCs, and talking to them takes and hands in their request in a parchment dialogue box. Our own characters and wording.

- People (`Townsfolk.PEOPLE`, checked by `Townsfolk.spec`: one per `Journal.SIDE` request, same id): Brenna the Smith (`smith`), Tobin the Courier (`courier`), Sister Olwen the Pilgrim (`pilgrim`), Marrow the Shepherd (`shepherd`), Captain Ressa of the Watch (`golem`). Each has skin, shirt and trouser colours and four lines: `offer` (said before the request's own text), `waiting` (most with `{n}` of `{goal}`), `ready` and `thanks`. `Townsfolk.FULL` is said when the player already carries `Journal.MAX_ACTIVE_SIDE` requests.
- World: an `NPC_Anchor` part with `Role` "Townsfolk" and the attribute `Giver` (a person id) is where that person stands, facing the anchor's front. The world builder (`tools/world/vista_hook.luau`, Markers) puts the five in an arc on the spawn plaza in front of the spawn (30 studs out, the Watch captain at 44), facing it; the minimap marks them with a gold "!". The server copies `StarterPlayer.StarterCharacter` (scripts and clothing removed, BodyColors from the data, root anchored, every part `CanCollide` and `CanQuery` off so no attack hits them, `DisplayName` "Brenna the Smith", health bar off, no Dead state), stands it with its feet on the anchor's bottom face in `workspace.Townsfolk`, tags it `Townsfolk` with the attribute `Person`, and gives its root a ProximityPrompt "Talk" (no hold, `TALK_RANGE` 12, no line of sight). One NPC per person; a removed anchor removes it.
- `Townsfolk.Talk` (server to that client): `(id: string, step: string, n: number)`. On the prompt, and after a Take or Hand in, the server sends the player's step from their journal: `offer` (not taken), `waiting` (taken, `n` below the goal), `ready` (goal met), `thanks` (claimed), or `full` (a Take refused for `MAX_ACTIVE_SIDE`).
- `Townsfolk.Take` and `Townsfolk.HandIn` (client to server): `(id: string)`, 3 a second. Checked: a known person whose NPC stands within `SERVER_RANGE` 18 studs of the player's root. They run the same `Journal.accept` and `Journal.handIn` as the board (`Journal.Accept` and `Journal.HandIn` still work at a `QuestBoard`), so the reward, the cap and the once-only claim are the journal's.
- Dialogue banner (client `Dialogue`, reusable: `Dialogue.show({ speaker, title?, text, press?, hold?, anchor?, range? })`, `press` and `hold` being `{ label, pick }`; `Dialogue.close()`): a sheet of paper (`Theme.paper`) at the top centre (2026-12-28), 80 px down so that the boss bar stays clear, at most 680 px wide and as tall as its text (DisplayOrder 21). With a mouse or gamepad it stands between the quest cards and the minimap column; where that leaves less than 480 px, and always on touch, the cards step aside (`CardsAside`). On touch it is 360 to 560 px wide, leaving 180 px on each side, and the hotbar, vitals and skill arc hide while it is open. Toasts stand under it (`Banners.makeRoom`), and a chapter card waits until it closes (it also waits while the Bag, the held map or book, or photo mode is up). The speaker's name with the title beside it, the line inked at 70 letters a second, never shrunk, and after it one line that says what a press does. It appears in 0.1 s and leaves in 0.2 s (at once with reduced motion). A new `show` replaces the old one. The Bag, the held map and the Memory Book end the talk when they open.
- No choice buttons. T (gamepad X, or a tap on the banner) is `press`; holding it for 0.5 s is `hold`; with no `press` it closes. A press that starts while the line is being written only finishes it, and so does a mouse click (`Dialogue/Keys`, `Keys.spec` run in Studio). Each line takes one answer. ButtonB, or walking more than `range` from `anchor`, declines. No world prompt shows while the banner is open (`MaxPromptsVisible` 0), so T cannot also use one; a finger that slides more than 12 px is not T. Townsfolk: `offer` takes the request, `ready` hands it in, every other step closes. Guard: pays a fine the player can pay, and the line names the amount. Lost traveller: follow me, hold to carry; one who follows this player: wait here, hold to carry. Everybody else: close.
- Abuse: the client only names a person. Range, the journal state, the cap and the gold are server-side; a Take from afar or for an unknown id is dropped by the check.

### HUD layout rules (as built)

- Windows open one at a time (`Theme.claimPanel`): the Bag, Book, Map, Settings, Waystones, island menu and shop, island build mode, forge altar, fishmonger, cooking fire and readable pages. Opening one closes the other. While one is open, a gamepad's D-pad only moves the selection in it and B closes it (`src/client/MenuKeys.luau`), and in Settings and every window of `MenuKeys.window` (altar, fishmonger, cooking fire, island menu and shop, waystone, page) the selection cannot leave the window. Photo mode takes the same keys. Build mode, the stable and the `SparringBot` panel have no gamepad keys of their own yet. In the world the same keys open the Book, start the guide, zoom the minimap, drop a beacon and dash. None of these opens while a camera shot plays (`Cinematic`), by key, touch button or world prompt: each one looks for itself, since `ProximityPromptService.Enabled` belongs to the Bag, the held paper and photo mode, which save and restore it. Not held back yet: the Ability Map (K and touch "Powers") until draft PR #248 is merged, the stable, the `SparringBot` panel and build mode. The shop writes the server's answer to a listing or a purchase on its own window; every other answer is a toast. Windows sink clicks on their own glass (`Active`); cards, toasts and HUD strips let them through. Settings (Tab) holds the sliders, the graphics tier, the players on this server (Roblox's player list is off, its key was Tab), the key list for the current input device, and FPS and ping. The beacon drop moved from B to N.
- `CombatUIConfig.stackTop(touch)` is where the tool bar opens, above the vitals; `lineTop(touch)` is above that row. The Chronicler's prose line and the Intro forge hint both sit at `lineTop`, so the hint hides while the prose shows. A rider's key bar stands there too: the prose goes above it. The prose stays `CombatHud.reach()` plus 12 px clear of the skills (at most 640 px wide, text 14 to 26 px, on a paper sheet); on touch it is 40% of the screen wide. The hint rises one slot when the skills are lifted on a narrow window.
- Touch: the skill arc stands round the jump button (small screens: jump 70 px at (1, -95, 1, -90); large: 120 px at (1, -170, 1, -210)).
- Short phones: the time badge is one line everywhere, and the next weather under the map is hidden while the map stands at the top left; the Objective chapter line hides under 378 px. MemoryBook toasts go through `Banners.toast`.
- Toasts wait (`ToastRule`) under the title screen, until the save is known, during a camera shot, and on a first arrival until the narrator's first line has gone up and come down or `FirstArrival` ends, whichever is first; then they show in order, one at a time, so a stack of them never covers the character as the player takes over. News of the world is dropped once it has waited 30 s (10 s when it tells a time left, 120 s for the omen); the player's own messages always come. The same words wait once, and the warning that player fights are on waits first. Goods gained (gathered, or from personal loot) carry their Bag picture where there is one, and more of the same goods counts up in the toast that is already up or waiting ("+3 Iron Ore"). On a PC the player's own messages pass the queue once nothing holds it, so an answer to a key press shows at once; news waits until nothing else is up. No more stand at once than fit above the tool bar (`ToastRule.fit`, three at most): under a talk box that can be one, and then they come one at a time like on a phone; when a box or a card pushes a stack down, the oldest that no longer fit leave at once. A toast whose count goes up stays a full time again, or, while others wait, 1.5 s more and never over 9 s.

### Moments and the onboarding funnel (client `Moments`, `MomentsConfig`; server `Funnel`, steps in `FunnelConfig`)

- Moments: after the local player's boss or warden kill (`MemoryBook.Added` with a `boss:` or `mini:` id, so the first kill of each) or their own forge at `Forge.ANNOUNCE_RANK` or better (`Forge.Result` whose `userId` is theirs), a card shows for `DISPLAY_SECONDS` with Share (a screenshot through `CaptureService`, hidden card; gallery save if sharing fails) and Invite friends (`SocialService:PromptGameInvite`, only when `CanSendGameInviteAsync` says yes). One card at a time, `COOLDOWN` seconds apart, at most `MAX_PER_SESSION` a session; it sits bottom centre, `BOTTOM_OFFSET` px above the safe edge, clear of the minimap column, the thumbstick and the touch buttons. No new remotes.
- Funnel (server, `AnalyticsService:LogOnboardingFunnelStepEvent`, once per player per session, pcall'd): 1 Joined (save loaded), 2 BloodlineRolled, 3 IntroFinished (the client fires `Funnel.IntroDone`, no payload, 1 a second; a step logs once, so a lying client gains nothing), 4 WindSlashLearned, 5 DummiesHit, 6 MountClaimed (the chapter 1 reward), 7 TimberGathered, 8 IronOreGathered, 9 IronToolForged. Analytics calls do nothing in Studio.

### Feel (client `Feel`, numbers in `src/shared/FeelConfig.luau`, checked by `FeelConfig.spec`)

- API: `Feel.shake(trauma, at?, range?, cap?)` adds decaying trauma (never above `cap`; `Feel.hit` caps at its tier so a flurry of hits does not stack) (shake = trauma^2 times `SHAKE.maxOffset`, plus roll), faded by distance from the camera when `at` and `range` are given; it binds a render step after the camera scripts only while trauma > 0. `Feel.hitstop(seconds, models)` sets the playing animation tracks of each model to speed 0 and restores them (overlapping calls extend; destroyed models are tolerated); input and physics are untouched. `Feel.hit(tier, at?, models?)` does both for a tier plus `Sounds.play("Hit", at)`.
- Tiers (`TIERS`): small trauma 0.15 and no hit-stop; medium 0.35 and 0.05 s; large 0.8 and 0.07 s. `SCALE` (0..1) multiplies every shake, so a future "reduce shake" setting only sets it.
- Called from: TrainingYard (medium, when a dummy loses health and the local character is within `HIT_RADIUS`), RoamingBoss (golem stomp shake plus `Rumble`; medium on golem or `MiniBoss` health drops near the local player; large at 0 health within `BOSS_DEATH_RADIUS`), Starfall impact and Forge Epic-or-better results (shake only). The Waystones ascent keeps its own cinematic shake. No new remotes: bosses are read from the replicated Humanoid health.

### Picture of a parry and of a last-moment dodge (client `ImpactFrames`, server `JustDodge`, numbers in `src/shared/ImpactConfig.luau`)

- One picture for every weapon, seen on every player: a ring, sparks and, for one's own character, a short contrast flash. The parry is warm with a second, cool ring; the dodge is cooler, smaller and leaves two afterimages. The first 0.05 s of the ring have a thin red and a thin cyan copy beside it. One character shows at most one every 0.4 s. Reduced Motion: sparks only. In first person one's own picture is smaller and in front of the eyes.
- With the picture that character's whole pose stands still while the body moves on: dash, stride, weapon or fist clip, block and the tilt of the parried blow, 0.06 s for a parry and 0.04 s for a dodge. Client `Combat.freeze(char, seconds)` starts it (never longer than 0.07 s) and `CharacterAnims` reads `Combat.frozen(char)`, so it also works for a player who never fought. An ability's own clip and a weapon's cloth, sand and sparks go on. A new blow ends the hold at once. `ImpactFrames` holds one character at most once every 0.4 s.
- After a parry between two players the attacker's pose stands still for 0.06 s too, on every screen but the attacker's own: there the blow already had its hit-stop as it landed. Not for a hit that has no hit-stop (`Combat.stops`): a full blade's stab, the staff's shots, a passive's extra hit, a burst, a full blow that raises a storm, and the storm's own hits.
- The parry is read from the character attribute `Guard` (`parry|seq`, written by `Combat/Harm`).
- The dodge is the character attribute `Dodge` (number, goes up by one): written only on the server, by `JustDodge` and by `SkillTree/Effects` (a blow that a dodge rune softened, see "Skill tree"), read only by `ImpactFrames`. From `JustDodge` it means: in the zone of a blow within the last 0.3 s, out of it as it lands, and in a dash in between (the rule under "Skill tree", **Dodge**; it lives once, in `Shared.JustDodge`, and server `JustDodge` applies it to every player). **It gives nothing** (no reward, resource or change of damage), because a client owns its body's position and speed and can fake them. Judged for the blows of the golem, the roaming mini-bosses and wardens, the world event bosses and the counter dummy.

### Who can hurt whom (server `Combat/Harm`, rules in `src/shared/Pvp.luau`)

- Players can hit each other everywhere (2026-12-23, omivie's request), in the hub too since 2026-12-25, except on the arrival ground and the first-arrival hill. `Pvp.safe(position)` is that ground: `HubLayout.ARRIVAL`, a circle of radius 32 round the arrival pads in the south gatehouse, and `HubLayout.HILL`, a circle of radius 120 round (-985, 0) west of the capital, where a landing takes no fall damage and no creature comes either. `Harm.can(attacker, target)` is false when either player stands in it, for players of one party, and for the dead, a ForceField or oneself. Client `PvpNotice` shows a toast when the local player crosses its edge.
- `Harm.deal(attacker?, target, damage, kind)`, kind `weapon`, `ability` or `tick`: a player takes `Pvp.SHARE` 0.55 of another player's damage, then the filters (`Harm.filter`) change it, then a bare-hand guard takes its part of a `weapon` hit, then `TakeDamage`, then the listeners (`Harm.onDealt`). Falls, lava and surfing crashes do their own damage.

### Abilities (server and client `Abilities`, data in `src/shared/Abilities`, pictures in `src/client/AbilityFx`)

- 21 types of magic with 20 abilities each (2026-12-23, omivie's request). One item will be one ability; how each is earned is written in its data (`earn`) but nothing hands them out yet: **all are unlocked**. No levels.
- A player carries four at a time, of any types, on Q E R F. The Powers map (K, or the menu button) shows every type and ability, filters by playstyle (`STYLES`: damage, tank, trickster, mage, warrior, support) and sets the keys. The four names are saved (`Abilities.loadout`).
- Costs: a cooldown each, and mana (`MANA` 100, `MANA_REGEN` 7 a second, Player attribute `Mana`).
- Data: `Data/<Type>` (texts and numbers, generated from the designs), `Moves/<Type>` (the R6 body move, hand-written). Behaviour: server `Types/<Type>`, one function per ability, written with the `Cast` toolkit. Picture and sound: client `Looks/<Type>`; a look nobody wrote falls back to `Default`. `Abilities.spec` checks that each ability has all parts and that each type holds two or more of every playstyle.
- Trust: the client sends a slot, an action (`down`, `up`, `throw`, `lob`, `away`) and an aim point. The server owns loadout, cooldown, mana, range, timing, targets and damage (through `Harm.deal`).
- Hands-on casting (2026-12-23, omivie's request), three fields of a `Move`:
  - `ready` (seconds): the first press takes the ability out and it stays in hand that long. Left click throws, right click lobs onto the landing circle, the same key puts it away. Mana and cooldown start at the throw; putting it away is free. `charge` is then the time it takes to grow to full.
  - `place` (circle radius) with `channel`: a ground circle follows the aim while the ability is in hand and while it runs; letting go finishes the ability.
  - `ready` with `channel`: the key only takes the ability out or puts it away. It runs while the attack button (left mouse, right trigger; on touch the slot itself) is held, so no finger has to stay on an ability key and the player walks, jumps and dashes freely. The client sends `throw` when the button goes down and `up` when it comes up; any ability key also ends it. The block button does nothing for it. Mana and cooldown start at `throw`.
  - `dive` (studs from the start it may land): `Cast.dive` throws the caster 60 studs up in a third of a second, in first person. The landing circle lies where the caster looks: any ground in view up to `dive` studs away, in front of a wall, under an enemy. Left click (or the same key) sends the place with `Abilities.Cast` `throw`, and the caster falls onto it in a straight line at one speed (260 studs/s, at most 0.9 s). Without a choice it dives by itself after 2 s. Under a roof lower than 20 studs it is a short leap of at most 60 studs, at once. The client moves its own body; the server clamps the place, finds its ground, ends the dive and deals the landing.
  - No ability takes the camera away from the player: a placed ability like Kiln of the Sky is aimed from where the player stands.
- While a ball is in hand the client draws where it goes: the path and end of the throw with the size of its blast, and the path of the lob to its circle. Both turn red and the enemy lights up when they would hit. Preview and shot use the same numbers (`Casting.FLIGHTS`).
- While something is in hand the mouse buttons belong to it (weapon blows and the block wait); moving, jumping and dashing work. A stun, a silence, death, a new loadout, another ability or a change of weapon puts it away.
- Weapons and abilities (`Shared.Abilities.Casting`): the held weapon decides where an ability leaves from, the body moves (`draw`, `throw`, `lob`, `raise`) and small numbers (speed, width, reach, time to take out), each within 15%. Damage is the same with every weapon.
- Flow: a cast can start in the middle of a weapon combo, the combo goes on where it was, and a dash cuts a cast's body move. Keys pressed slightly early are remembered. A cast slows the feet for at most `LOCK` 0.4 s.
- Statuses (`Status`): each hit leaves a layer of its type, up to `LAYERS` 5, for `LAYER_TIME` 6 s; more layers make the type's own effect stronger. The target's attribute `Layers` ("Fire=3,Ice=1") tells every client.
- Control on players is short: a stun or root lasts at most 1.2 s, then 3 s without another; a silence at most 2 s, then 3 s without. The slows of others never take a player under half speed. A cleanse ends layers, poison, silence, stun, root and slows.
- Walls: circles, cones and aimed abilities do not reach a target behind one. Players' walls are not solid in a safe zone. A shot can be reflected three times, then it hits.
- Sides (`Harm.ally`): your summons, your party and the same `Side` attribute are safe from your abilities and your weapon.
- An ability just put on a key waits at least 2 s, so nobody swaps for a fresh one in a fight.
- Reactions (`Reactions`): two different types on one target use both statuses up and do something new. The ten pairs are in `Abilities.REACTIONS`.
- Things on the field (`World`: zones, traps, walls, mirrors, minions) are shared, so one ability can feed, use or break what another left.
- `Abilities.cast(model, name, aim, charge?)` lets monsters and practice rivals use the same abilities.
- Tags: a wall or summon that can be hit has the tag `Summon`.

### Weapon effects (client `WeaponFx`, looks in `src/shared/WeaponStyles.luau`, paths in `src/shared/SlashPath.luau`)

- A weapon with the attribute `Style` (on the Tool, or on the character for bare hands) paints its slashes and hits as light sheets: an `EditableMesh` moved each frame, with drawn colour and glow maps. No look means the plain trails and sparks as before.
- Every slash narrows to a point at its tail. Strength follows the tier: 1-3 clean, 4-6, 7-9, and 10 the most (more strands, wider reach, flash and swirls).
- Memory: only the last few looks stay loaded (`KEPT`). If the client cannot make editable meshes, `WeaponFx.ready` is false and the plain trails show. A published game needs "Allow Mesh / Image APIs" in Experience Settings, Security.
- Two weapons so far: the soul sword ([anims/soulsword.md](anims/soulsword.md)) and the Sun Spear staff ([anims/sunspear.md](anims/sunspear.md)). There are no skill buttons on them; Q E R F are the abilities. The server (`Combat.Powers`) counts the hits that land in the Tool attribute `Charge`, makes the blow after five souls the drain and owns every number in `WeaponPowers`; clients only draw it (`WeaponFx.Souls`).
- Block: hold the right mouse button or L2 ([anims/block.md](anims/block.md)); a block raised just before the blow is a parry. The server decides and tells clients through the character attributes `Blocking` and `Guard`.
- Models: `src/client/WeaponModels/init.luau` lists the uploaded mesh pieces of each weapon, and `<id>.model.json` beside it stores their skins. Source: `art/soulsword/make.sh`, `art/sunspear/build.py`.
- Ranged weapons (`ranged` in `WeaponStyles`): the client sends the direction of its next shot, a unit vector, with `Combat.Aim`; the server flies the shot (`Shared.Shots`), decides what it hits, and tells clients with `Combat.Shot` (thrower, weapon id, step, direction, whether it is the full power) so that they can draw it. The thrower draws its own shot without waiting.
- Sounds (client `Combat/Voice`): the `soul_*` roles in `FireballFx/Kit`.
- Character attributes set by the server: `BackWeapon` (id of the weapon worn on the back while its Tool is in the Backpack, drawn by `Combat/Back`). `Stunned` on an enemy stops it from the stab of the drain until just after the last cut, about 2 s at attack speed 1; `Ecosystem` obeys it. `Thrown` (Vector3, on a creature, only while `Stunned`) is the place on the floor where a storm nails it down; `Ecosystem` moves it there and clears it. Clients show the flight by themselves from the times in `Shared.StormLift` (local attribute `Lifted`, never sent).
- `WeaponLab` (server and client) is a temporary test tool: a "Test weapons" button opens a page of the drawn weapons; a tap on one fires `WeaponLab.Pick` (style id, "" puts it away) and the server hands over the Tool, to admins only (`Admins.has(player)` on every call; everyone still sees the button until the client half goes, but it does nothing for them). Remove both halves and the remote before release.
- `SparringBot` (server and client): one R6 body south of the training dummies. T opens its panel; `SparringBot.Set` (weapon id, ability name, normal damage) makes it fight the player who sent it, "" and "" makes it rest. The server checks that both are known and the player is within `LEASH` of its spot. Normal damage is `Pvp.SHARE`, as from another player; no damage leaves a thousandth, so blows still push and stun. It stops when that player dies or leaves the yard.

## Overall fix (2026-12-17): respawn, omen, invites

### Respawn at the nearest waystone (server `Waystones`)

- On `Humanoid.Died` the server keeps where the character died. The next character, if the unlocked stone nearest that spot (`nearestUnlocked`, the hub stone counts) is not the hub stone, is moved to that stone's landing (the same ground ray and arrival spread as a trip), held anchored until `RequestStreamAroundAsync` returns, and gets `SpawnShield` for `Waystones.SHIELD` seconds and an `Arrive` burst. With no outer stone unlocked the character stays at the normal spawn. The client sends nothing.

### Omen of the day (shared `OmenConfig`, server `Omen`, client `Banners`)

- `OmenConfig.today(os.time())` picks one of `OMENS` per UTC day (the same on every server); the server sets the workspace attribute `Omen` to its id and moves it on at UTC midnight. Featured mini-boss: `RoamingMiniBoss` pays `GOLD_SCALE` x gold and `ITEM_SCALE` x items to everyone it pays (see "Boss credit"). Stars: the weather timetable gives `Starfall` two slots in 12 instead of one. The client shows the omen's toast after the intro and when it changes. Nothing is saved; no remotes.

### Invites (shared `ReferralConfig`, server `Referral`, `PlayerData` messages)

- Save key `Referral = { by, credited }` (owner `Referral`): `by` is the UserId of the friend whose invite brought this player (0: none), `credited` the UserIds (as strings) of the new players this player has been paid for, so a message delivered twice pays once.
- The inviter is Roblox's `Player:GetJoinData().ReferredByPlayerId` only (whole, positive, not the player); `LaunchData` never counts, since anyone can write it into a join link.
- The invited player is paid `ReferralConfig.GOLD` once: only in the save's first session (`PlayerData.isFirstSession`: ProfileStore `SessionLoadCount == 1`) and only while `by == 0`; `by` is written in the same save as the gold.
- The inviter gets the same gold once for each such player, up to `CAP` players: at once when their save is loaded in the same server (and, once the new player's intro is over, they start `NEAR` studs beside the inviter, or on the inviter's own spot when a wall, no solid ground or a sealed region lies there, if the inviter stands on the open map and `Frontier.allows` the spot), otherwise through a ProfileStore message (`PlayerData.message(userId, { kind = "Referral", from })`), applied by the handler registered with `PlayerData.onMessage` when that save is next open; the message is removed in the same save as the gold.
- `Referral.Paid` (to the client: `"Invited"` or `"Inviter"`, gold) shows a toast. The client sends nothing.

## Book Tower rise (2026-12-20)

Built once in Edit by `tools/world/tower_rise.luau` (sections Lift, Rise, Clouds; each sets an attribute on `Workspace.Map.SpawnHub.LandmarkGreybox` and is skipped once set).

- The Sky Lift is gone: `SkyLift` is in `ServerStorage.MapArchive` as `BookTowerSkyLift`, its `WellElevator` tags kept in a `Tags` attribute so the elevator system does not rebuild it. The gallery floor (y about 1,421), its `PhotoSpot` and the wind lip are no longer reachable; nothing points players there.
- The tower is about twice as tall: six copies of the upper shaft on the drum, the crown at y 4,416 to 5,311, the beacon at 5,288 and its gold beam rising out of the cloud top (6,587 to 6,607). Nothing above the drum casts a shadow.
- `CloudCrown`: a Model of 146 opaque Neon billows from y 4,386 (30 under the crown) to 5,691, shaded by hand from `SHADE` (122, 128, 150) underneath to `SUNLIT` (250, 228, 188) on top, CanCollide, CanTouch, CanQuery and CastShadow false. It is tagged `Skyline` with `SkylineFloating = true`, so its far copy (round pieces drawn as ellipses) gets no hill under it. At night the haze turns it into a dark mass like every far model. Since 2026-12-21 it starts just under the crown instead of at the drum top: low down it filled the spawn view as a white blob that did not fit the look; the shaft now rises into the haze and only the crown and spire are hidden.

## Live phases (2026-12-20)

The game ships in weekly chapters. A week flip is a code change plus a server restart (Creator Hub "Restart servers"), never a place rebuild. Research behind this (Roblox docs, read 2026-12-20): `ConfigService` (create.roblox.com/docs/production/configs and /cloud/guides/configs) changes values live without a restart, read on the server with a default when the call fails; update servers through create.roblox.com/docs/projects/update-games; separate realms through `TeleportAsync` with `TeleportOptions.ReservedServerId` (/projects/teleport, /projects/teleport-private-servers). Late joiners read state from replicated attributes and instances, never from a one-off event. ProfileStore `Reconcile` only fills missing keys, so a save change is a numbered step in `SaveMigrations`. MessagingService is best-effort and never carries a week flip.

Where each switch lives:

| Switch | Where | What it does |
|---|---|---|
| The week | `Frontier.CURRENT_WEEK` (`src/shared/Frontier.luau`) | Server and client read it. Sets `workspace` `EraWeek` and `CyberisationRate`. |
| Which regions open | `opensWeek` per region in `Frontier.REGIONS` | Open regions lose their walls, haze, signs and pullback when a server starts with that week. |
| Cyberisation | `WorldEraConfig.WEEKS[n].rate` (0, 0.10, 0.25, 0.50) | The Ambience grade tint; the planned enemy spawner reads `cyberChance`. |
| Border walls | `tools/world/MapBuilder/WorldBarriers` | Rerun only when seeds or the order of `opensWeek` change. |
| Week content | `Workspace.Map.Week<N>_*` areas; `ServerStorage.ParkedAreas` (the `CyberSpire` cluster) | Move the parked folder back into `Workspace.Map` on its week. |
| Realm doors | `LandmarkPortal` `EntryMode`, `LockedByFlag` | `InstancePlace` is sealed at `src/server/Systems/LandmarkPortals/init.luau` (the `shortcut:` line); a realm place adds `TeleportAsync` there. |
| Story | `Chapters.SEALS`, `Chapters.LIST`, the Memory Book prophecy | Week 2 adds the next chapters after the six. Saved entries are never rewritten, but a chapter counts only its `only` list: since 2026-12-20 ch6 counts `seal:cyber` alone, so a player who finished the old ch6 on another seal sees it open again (accepted: Week 1 is new). |
| Studio testing | `workspace` `DebugFrontierOpen` (Studio only) | Opens every region for a playtest. |

Plugging in a later phase:

- Week 2: set `CURRENT_WEEK = 2`. The Sunscar Plateau already opened in Week 1 (2026-12-26). Move `CyberSpire` back from `ParkedAreas`. Add the chapter 7+ entries to `Chapters.LIST` after the current six, so saved Memory Book lines keep their meaning.
- Week 3 (Myth, Infected, Merged; 25 to 40 %): the region state comes from `CyberisationRate` plus a per-region attribute set by the server at start (to be specced with the feature); props swap by tag, never by path. 0.40 is a later live value of `WEEKS[3].rate`, a candidate for `ConfigService`.
- Week 4 (50 %, the finale, then the sandbox): the Unwritten Abyss roguelike and raids are separate places reached through `LandmarkPortal` `InstancePlace` doors and reserved servers; `TeleportData` is visible to the client, so the server of the realm re-checks everything.
- Post-launch (Forgotten Book, Dreaming Book, Infinite Library, First Page, seasonal world-law shifts): new `Frontier.REGIONS` entries with a later `opensWeek` get border walls from the next `WorldBarriers` run; new saved progress gets its own top-level save key and a `SaveMigrations` step.

## Quest journal (2026-12-21)

The Memory Book becomes the player's journal, with bookmark ribbons along its top edge: **Quests**, **Story** (the Chronicle pages as before), **Collections** and **Stats** (later also **Ranks** and **Runes**, see Skill tree). Owner's answers (2026-12-21): build Main + Side + Daily + Weekly quests, Collections and Stats; 3 dailies at 80 gold each, 2 weeklies at 400 gold each, reset at 00:00 UTC (weeklies on Monday 00:00 UTC). Side requests (150 gold, the golem request 300) are this spec's default. Our own wording and look; nothing is copied from the reference videos.

Look (2026-12-25): the filters are plain words with a gold underline, with the open and done counts at their right. Each quest card has a picture of its kind, and the cards share the page's height so that every card at rest is whole. The followed quest glows gold and its button reads Following. The red wax seal closes the book, and the footer is one line that stays clear of the hand's thumb.

### Rules (`src/shared/Journal.luau`, pure, with `Journal.spec`)

- Period keys from server UTC time `t` (`os.time()`): day `math.floor(t / 86400)`, week `math.floor((math.floor(t / 86400) + 3) / 7)` (weeks start Monday 00:00 UTC; 1970-01-01 was a Thursday). `nextDay(t)` and `nextWeek(t)` give the unix time of the next reset, for the timers.
- Counted kinds, all confirmed on the server: `forge` (a blade banked at the Forge), `travel` (a waystone trip that starts, after the stone's own checks), `golem` (credited at the roaming golem's payout), `mend` (another player's limb splinted or bandaged, see Limb injuries), `walk` (metres, `CombatUIConfig.METRES_PER_STUD`), `meet` (a creature species met: a different `EcoSpecies` within 30 studs, each species counted once per period).
- `DAILY` pool (pick `DAILY_COUNT` = 3 distinct, `DAILY_GOLD` = 80 each): strike 2 blades, travel twice by waystone, walk 1,500 m, greet 2 kinds of creatures.
- `WEEKLY` pool (pick `WEEKLY_COUNT` = 2 distinct, `WEEKLY_GOLD` = 400 each): strike 10 blades, travel 8 times by waystone, walk 10,000 m, fell the golem, greet 4 kinds of creatures.
- The pick is seeded by `(userId, period key)`, so it is the same in every server and on rejoin.
- `SIDE` requests (one-time, `MAX_ACTIVE_SIDE` = 3 at once): `id`, `title`, `giver` (the townsperson who also gives it in the hub, see Townsfolk), `text`, `kind`, `goal`, `gold`. Progress counts only after the request is taken. Five to start: the smith (forge 3), the courier (travel 3), the pilgrim (walk 3,000 m), the shepherd (meet 3 species), the golem hunt (golem 1, 300 gold).
- `apply(entry, goal, amount)` caps progress at the goal; `canClaim` needs the goal reached, not yet claimed and a current period key.
- Warden kills, first finds (places, waystones, lore) and Delves are not counted yet; each can become a new kind.

### Server (`src/server/Systems/Journal`)

- Save key `Journal` (owner `Journal`): `{ day = -1, daily = { {id, n, claimed} }, week = -1, weekly = { ... }, side = { [id] = {n, state} }, tracked = "main", met = { day = {}, week = {}, side = {}, ever = {} }, stats = { walked, forged, travels, golems, playtime, questGold, mended }, hunt = {} }`. `state` is `"active"` or `"claimed"`; `hunt` is described in "The hunt".
- On load and whenever a period key differs from the saved one, that period's quests are picked again; unclaimed rewards of the old period are lost.
- `Journal.count(player, kind, amount)` is the one entry point the other systems call: it updates stats and every active quest of that kind, and fires `Journal.Done` once when a goal is reached. It ignores a player whose data is not loaded.
- Hooks: `Forge` `bank()` counts `forge`; `Waystones` `onTravel` counts `travel` once its checks pass and the trip starts; `RoamingBoss` `pay()` counts `golem` for each credited player; `Readables`, when a `QuestBoard` page is read, calls `Journal.openBoard(player)`.
- A 1 s server loop per player: `playtime` +1; `walk` adds the root's flat move since the last sample when it is between 1 and 40 studs (teleports, glides and lifts do not count); every 2 s the nearest `EcoSpecies` model root within 30 studs counts as met.
- Collections are read, never written, from other systems' saves: lore pages (`MemoryBook` entries `lore:`), places (`ZoneDiscovery.found`), waystones (`Waystones.Unlocked`), foes (`MemoryBook` `boss:` and `mini:`), creatures (`Journal.met.ever`, 5 species).
- Tracking: `tracked` is `"main"`, `"daily:<i>"`, `"weekly:<i>"` or `"side:<id>"`. The server publishes the tracked quest as player attributes `TrackedQuest` (title, empty for main) and `TrackedProgress` (`"n/goal"`); the Objective line shows them instead of the chapter when set.

Remotes (all in `CombatAndStoryContract`):

| Remote | Direction | Payload | Server checks |
|---|---|---|---|
| `Journal.Data` | to client | `table` snapshot | sent on load, after a change (at most every 0.5 s; walking alone at most every 5 s) and on `Journal.Open` |
| `Journal.Open` | to server | none | rate limit |
| `Journal.Claim` | to server | `string` kind (`daily` or `weekly`), `number` index | whole index in range, goal reached, not claimed, current period; then `Inventory.addGold` and `claimed` in the same save |
| `Journal.Track` | to server | `string` key | at most 32 characters, names an existing quest |
| `Journal.Accept` | to server | `string` side id | a known id, never taken, under the active cap, the player's root within 24 studs of a `Readable` with `Page = "QuestBoard"`; for `hunt` and `swap` see "The hunt" |
| `Journal.HandIn` | to server | `string` side id | active, goal reached, near the board as above; then gold and `claimed`; for `hunt` see "The hunt" |
| `Journal.Board` | to client | none | opens the journal on the board view |
| `Journal.Done` | to client | `string` title | toast |

Cheats: the client only asks. Every count comes from a server event or the server's own position samples, rewards are paid once per period entry or per request, and the pick cannot be rerolled by rejoining.

### Client (`src/client/Systems/MemoryBook`, `Objective`)

- The book keeps its cover, size and T / Book button; tabs are bookmark ribbons in a row along the top edge, and the red wax seal closes it. On a touch screen whose shorter side is 500 px or less, and on any screen under 560 px tall, the book widens to a 2.4 aspect and the Quests, Collections and Stats lists run to the bottom edge. It opens on the last tab used; the board opens it on Quests with the board view.
- Quests tab: filter chips All, Main, Side, Daily, Weekly, Done; one row per quest with title, giver or kind, a progress bar `n / goal`, the reward, a Follow toggle and, once done, Claim (daily, weekly) or "Hand it in to whoever asked" (side: at the giver on the plaza, or a `QuestBoard`). Main rows come from the story step and the current chapter. The hunt's card shows its words instead of the giver: the notice at first, then what the last sign said. On a page narrower than 800 px it is taller, so three lines fit. Each filter has its own written empty state. "N open · N done" stands at the right of the filters; the footer holds the followed quest's ribbon and the reset timers.
- Board view: the requests not yet taken, with Take, and active ones near the board with Hand in.
- Collections tab: category chips (Lore, Places, Waystones, Foes, Creatures); a grid where found entries show their name and missing ones a faded silhouette with "?"; `have / total` per category.
- Stats tab: time played, distance walked, blades struck, waystone trips, golems felled, friends treated, quest gold earned, plus places, waystones, lore and chapters from the collections. Two columns when the page is at least 520 px wide (one on a narrower page), every other row shaded.
- Opening and closing: the book is held in one hand (see [Held paper](#held-paper-the-map-and-the-book-in-hand-2026-12-22)).

### The hunt (2026-12-26)

A loop of 5 to 10 minutes from the guild's board to a line in the book. Captain Ressa pins up a notice that names a beast and the way it went. The hunter follows three signs, finds the lair, and that sighting calls the rally there. The boss falls, the book writes about it, and the board pays. Numbers, places and texts in `src/shared/ChronicleHunt.luau` (pure, with its `.spec`); server `Journal/Hunt` and `Journal/HuntSigns`; `WorldEvent` runs the fight.

- **The notice.** One for the whole server, so everybody hunts the same beast. The server draws it when somebody opens the board: `WorldEventConfig.picks` with that reader's `ReaderRank` and the book's omens. It hangs for `NOTICE_LIFE` (15 minutes) or until an event starts at its site: the board never names the place of the event that runs now or ran last, and a notice read before that can't be taken any more. It says where to go in words; the notice itself puts nothing on the map. A running hunt marks its place on the map and the minimap until its beast is dead, not where the signs are. The Quests tab of the Memory Book draws it, both on the board and while the hunt runs. `tools/check_contract` fails when the server sends a field of that row that the tab doesn't read; only `site` is for the map.
- **Taking it.** At the board, one at a time. It is the row `hunt` in the journal's side list, and it does not count toward `MAX_ACTIVE_SIDE`.
- **Swapping it.** A hunter who comes back to the board before their rally is lit also sees a second row, `swap` ("Drop your hunt for this one", button "Swap"). It is the server's notice, or one of their own when that names the place they already hunt at. Taking it starts the new hunt at 0 signs; the day's count and the wait for the next rally stay. This is the way out when somebody new idles near the lair and the sighting keeps answering `huntEarly`. A called or finished hunt can't be swapped.
- **The signs.** Three for each beacon site, 45 studs (`SIGN_RANGE`) to notice one. Each tells the hunter the way on from there: the book says it, and the quest's text becomes that hint. Signs may be skipped, but a hunter who calls the rally has to have found at least one. They always stand there. The map can place its own with the tag `HuntSign`; for every `Order` it leaves out, the server puts plain tracks or a broken cart.
- **The sighting.** Within `SIGHT` (130 studs) of the site's centre `WorldEvent` lights the beacon there with the usual 60 s of gathering, and the server's book writes one line for it, the `rally` with the hunter as `who`. It says no while an event runs, in the `REST` (180 s) after one, while a new reader who doesn't hunt there is near the arena, or when this player's hunts called a rally less than `WAIT` (10 minutes) ago. The hunter is told to wait and stays on the hunt. When a rally already burns there, the hunter just joins it, and needs no sign for that.
- **The way is kept free.** For `HOLD` (300 s) after the first hunter took a notice, the world lights no rally of its own. Without this, a rally elsewhere could shut the lair for seven minutes just as the hunter gets there. Only the first taker of each notice starts it.
- **The kill.** `Journal.felled(player, site, part)` comes from the event's own pay-out, so only players with credit finish their hunt ("Boss credit"). It has to be the beast of the notice: another one in the same place leaves the hunt open. An event that an admin started counts too. When the hunter who called the rally gets nothing from it, because the boss won or left or they didn't help, their hunt is over and they go back to the board. Other hunters at that fight keep theirs and can try again, and so does the caller who dropped out and came back: only their wait for the next rally (`WAIT`) goes on.
- **The pay.** At the board: 150 gold (`GOLD`) times the hunter's reward part (0.6 to 1), on top of the event's own chest. At most 6 a day (`CAP`, UTC day). With a full purse the hunt stays finished until there is room. It is board work, so it also takes `WORK_BOARD` off a debt.
- **Save.** `hunt = { site, boss, n, part, called, day, paid, last }` inside the key `Journal`. A save without it gets the empty default, and a broken one loads as no hunt.
- **Cheats.** The hunt has no remote of its own. `Journal.Accept` (ids `hunt` and `swap`) and `Journal.HandIn` (`hunt`) check the distance to the board. The server reads signs and sightings from its own copy of the player's position. A hunt that was handed in is cleared before the reply, so a second call pays nothing. The wait and the daily count are saved, so rejoining does not reset them. Somebody who teleports to the lair can't call the rally without a sign, and still has to win the fight.

## Held paper: the map and the book in hand (2026-12-22)

The owner's held-map reference clip (another creator's game): the same way of holding a sheet, in our own parchment art and wording. Issue #46. Client `src/client/HeldPaper.luau` (used by `MemoryBook` and `WorldMap`) plus a small server and client system `HeldPaper` that lets others see it. Nothing is saved.

Owner's answers (2026-12-22): one hand, as in the clip; the view stays sharp, with the world visible above and beside a large sheet that stays put; dragging the paper moves the map and dragging beside it (or the right mouse button) turns the view; all four animations (paper bend, hand weight, smooth drag, paper sounds) and all four extras (legend and controls printed on the map, quill and ink pins, ink reveal of new land, others see you holding it). From #46: walk at half speed while a sheet is out, no sprint, dash, double jump or glide.

- **Holding.** The camera eases into the head, the character is hidden locally, and one blocky right hand in the character's arm colour lifts the sheet from below by its bottom-right corner. The sheet covers up to 84% of the width and 74% of the height below Roblox's top bar (88% and 82% on a screen under 500 px high). If a wall is closer than the sheet, the whole rig shrinks toward the eye. The drawing on the sheet shows in front of everything in the world (`AlwaysOnTop`), so tall grass never covers it; it also covers the tip of the thumb. No blur. The map leans by at most 5 degrees and the book by 3, and either lies flat while the pointer is on it or a finger last landed on it, so the labels at its edges read straight (2026-12-25, #157).
- **Looking round.** Right mouse button anywhere, left button or a finger beside the sheet, or the right stick turns the view, limited up and down. A press on the open paper never reaches the tool in hand, and one beside it never works the pickaxe, axe or rod (the sword and the spells still answer it). WASD or the thumbstick walks. The sheet and hand trail a turn by up to 3 degrees and spring back, and sway with walking.
- **Unroll (map only).** The paper comes up rolled, flattens, then the ink fades in; closing fades the ink and rolls it up. A SurfaceGui cannot bend, so blank strips stand in for the bent paper.
- **Movement and HUD.** The local player's attribute `Reading` is true while a sheet is out (`Movement` reads it). Our HUD screens below display order 16 (development buttons too) fade out and fade back on close, or return at once on death (`src/client/HudFade.luau`); banners and toasts stay. The thumbstick and jump button stay with the map, which is read while walking, and are hidden while the book is open, because they draw over its bottom corners (#175).
- **Never stuck.** If another system takes the camera or the character is removed, the sheets close at once. Reduced Motion skips the unroll, the trailing and the sway, and keeps the sheet flat.
- **Map: moving it.** A drag slides the paper, it glides on after release and stops softly at the edge (`src/shared/MapPan.luau`, checked by `MapPan.spec`). Wheel, pinch, R1/L1 or `=`/`-` zoom. A gamepad cannot slide the map yet.
- **Map: pins.** A short click or tap on empty paper draws an ink cross there in the current colour; clicking a pin opens its card (colour, icon, note, Track, Remove). The icons are cross, flag, boss, mine and town (`src/shared/MapPinData.luau`). `MapPins.Edit` (`number` x, `number` z, then only what changes: `number?` colour, `number?` icon, `string?` note; 5 per second) and `MapPins.Remove` (`number` x, `number` z) name a pin by its spot, never by its place in the list. The server checks that the pin exists, the ranges and the length, cuts the note to 24 characters and filters it with TextService. If the filter fails, the old note stays; of two quick notes, the last one wins. The card shows what the server saved. Old saved pins read as a cross without a note, so there is no `SaveMigrations` step. The pointer is a quill.
- **Map: tracking.** One spot at a time. It pulses on the map, shows on the minimap, and has a marker in the world with its icon, note and distance in metres along the ground, or an arrow at the screen edge when it is out of view. On touch the arrow stands beside the character, clear of the thumbs, and on a screen under 390 px high the note hides while the marker is off its spot. Client only, not saved.
- **Map: waystone card.** Name, region, distance, the region's motto and share explored, and Fast Travel, which is locked until this player has attuned the stone. The server checks that again (`Waystones.Travel`).
- **Map: colour (2026-12-23, #99).** Found land is painted: green grass with tufts and trees, brown roads, grey rock, blue water with an ink outline (`tools/map/render_worldmap.py`; the frame and icons come from `tools/map/render_map_ui.py`). The sheet opens 4 times closer than the whole world (on a small screen closer still, so that place names, the forge and the merchant show at once), centred on the player, and sits in the middle of the view. Since 2026-12-25 (#157) `MapArt.tiles` ages that paint to olive and sage with a tint and a wash, on the held map and the minimap, so waystones and red boss marks stand out; ink wave marks fill the open sea round the coast.
- **Map: printed on the paper.** Patterned frame with a bead line, folds, compass, scale bar in metres, a row of dark-glass badges with the controls of the input in use, two zoom buttons, and a legend whose rows switch marks on and off (Underground switches the layer) and whose title, marked + or –, folds it; one row turns to the explored list and the art credit (the last, on a phone the first under the title). On a phone it is one narrow column that scrolls, folded again each time the map opens; on a PC it starts open and keeps the player's fold. The marker card stays on the sheet: on a phone its rows scroll between the title and the buttons, which are always in sight. Phones play in landscape (`StarterGui.ScreenOrientation`, `default.project.json`). The wax seal in the corner closes the map.
- **Map: forge and merchant (2026-12-25, #181).** The forge (sword) and the fish merchant (fish) are marked by name from the start, found land or not, so a player with a full bag knows where to go. Their cards offer Track. They switch with the landmarks. The shops' names are never hidden while they are on: on a phone a name with another mark, town name or the player in its way moves to the free side of its mark (`PhoneLayout.placeNames`), and where no side is free it stands where it covers least.
- **Map: new land.** Unexplored land is tan paper with hatching, the painted land faint beneath it, and its water in full colour. A landmark not found yet shows as "?" once the painted land comes within one cell of it (`MapFog.near`, checked by `MapFog.spec`); its card gives no name, only the distance and Track. Land found since the map was last open bleeds in as ink a moment after it opens.
- **Others see it.** The client sends `HeldPaper.Show` with `"WorldMap"`, `"MemoryBook"` or `""`; the server accepts only those three (5 per second) and sets the character attribute `Holding`. Other clients raise that character's right arm and put a parchment sheet with a seal, or the book, in front of it (within 150 studs). It changes no rule of play.
- **Sounds.** `MapOpen`, `MapClose`, `PaperRustle` while dragging, `PenScratch` for a pin.
- **Book.** Held the same way, without the unroll; its tabs, pages and phone layout are as before.

## Golden Vale: the meadow west of the hub (2026-12-22)

The land between the hub and the Noctis pass becomes the golden-hour meadow players run, ride and surf through. All numbers are in `src/shared/GoldenValeConfig.luau`; `GoldenValeConfig.spec` keeps roads, pads and the golem's path flat and every added slope under 25 degrees.

- Terrain: `WorldHeight` adds `GoldenValeConfig.lift` (four hills, 20 to 32 studs) on top of the old ground. `GoldenVale "hills"` writes it, `GoldenVale "flat"` puts the old meadow back and sets `ValeFlat` on `Workspace.Map`, so later terrain builds keep it.
- Builder: `tools/world/MapBuilder/GoldenVale.luau`, one command, rebuilds `Workspace.Map.GoldenVale` (Owner `jackon-jn`) from nothing: two rock pillars and a rock arch over the Pilgrim Road that frame the pass and the low sun, two windmills, a dirt square, dirt roads (cobbles become Ground between x -1792 and -560, z -512 and 1024), and eight tree groves.
- Windmill sails carry `Hover` with `Spin` 20 and `HoverRange` 1400, so `HubFx` turns them for as far as they read. The sails are their own Persistent model: SLIM skips models that move.
- Windows carry `NightGlow`; nothing in the area is Neon. Those models stay out of SLIM.
- The near windmill carries a `VistaLandmark` ("The Old Windmill", revealed by the Meadowgate stone), and each windmill has a `PhotoSpot` before its door.
- `Atmosphere.StartDistance` is `VisualDirection.HAZE_START` (180) in thin haze and shrinks to 0 as Density goes from 0.28 to 0.4, so night, storm and lair fog still starts at the camera.
- `Breeze` (client): leaves round the camera over grass, more of them at speed, none on the Performance tier or underground. `Breeze.burst(position, amount)` is the hook for landing and dash effects; nothing calls it yet.
- No remotes, no saved data, nothing for a client to send.
- How to add or swap models here: `MAP_STYLE_GUIDE.md`.

## Sky by height (#83, 2026-12-22, client only)

One script changes the sky with altitude; there is no remote, save or server half. It only changes what a player sees.

| Height (world Y) | Constant | What the player sees |
|---|---|---|
| below 4,550 | | the ground's own look, plus the painted cumulus sky round the horizon by day, with the engine's own cloud cover thinned to 72% while they show |
| 3,150 to 3,700 | `FLOOR` | a painted cloud floor at y 3,000 fades in below the player: it hides ground that has not streamed in and the sea's edge, and the islands float over it |
| 4,700 | `CLOUD_BASE_Y` | the whiteout begins (soft over `EDGE` 150 either side) |
| 5,100 | middle | full whiteout (two unlit sheets in front of the camera, `Whiteout.luau`; the engine's fog would take the star sky's dark colour); the `Sky` object is swapped here, unseen |
| 5,500 | `CLOUD_TOP_Y` | the cloud sea: sun, deep blue, the globe curving away |
| 7,200 to 9,500 | `SPACE_START_Y`, `SPACE_FULL_Y` | the blue thins out to black sky, stars, sun halo, glowing rim, aurora |

- Numbers and pure rules: `src/shared/CloudAtmosphereConfig.luau`. Its spec fails when the layer would touch the islands (y 4,000), when the heights are out of order or when the blend jumps.
- `Ambience` stays the only writer of Lighting. It hands its finished look to `CloudAtmosphereController.step(look, eye)`, which below the clouds changes only the cloud cover, so the day and night cycle never stops. The controller itself writes only the `Sky` object it swaps in and `SunRaysEffect.Spread`, and puts both back. It also turns the Book Tower's `CloudCrown` from Neon to SmoothPlastic on this client while the eye is above the clouds, because Neon burns out to flat white in the clear air.
- Rain, lightning, motes, realm effects and the Blood Moon fade out with `groundShare(y)` on the way up.
- Breach: crossing `CLOUD_BASE_Y` or `CLOUD_TOP_Y` at 60 studs/s or more, up or down, parts a ring of pooled cumulus with mist, trails, wind, a small shake and up to 11 degrees of extra view. Above 3,000 studs/s counts as a teleport and stays quiet. Reduced Motion turns the shake and the view change off. Other client systems call `CloudAtmosphereController.breach(position, velocity, amount?)`.
- The ground's painted sky is one seamless picture, 0 to about 58 degrees high, on eight upright panels in a ViewportFrame, on a view-filling BillboardGui 5,600 studs from the camera, drifting slowly round (a BillboardGui is the only far picture drawn at every quality level). A low sun turns the clouds cream, and a soft disc of light melts the clouds round the sun. It fades with dusk, storm and Starfall; the zenith stays with the engine's Clouds. `tools/make_sky_dome.py` paints it. Golden hour, night and storm can each have their own painted set (`CloudAtmosphereConfig.TEXTURES.sets`, 8 ids each, empty until uploaded): an empty set keeps the day picture with the hour's tint and the layer stays hidden at night and in a storm; a filled set is shown as painted, the layer fading out before the pictures change. The cloud sea uses meshes from `ReplicatedStorage.SkyKit`, sculpted in Edit by `B("SkyClouds")`; without the kit it has no standing clouds. The other images are drawn by `tools/make_sky_textures.py`.
- From about y 5,600 up (y 6,200 near the Book Tower, higher with the camera zoomed far out), everything in the sky but the globe is a copy at a tenth of the size, a tenth of the distance from the camera, moved with it every frame (`Planet.luau`). It looks the same, and without it graphics levels 14 and below leave the clouds, rim and aurora out because they are thousands of studs away.
- The Performance tier shows half the clouds of the cloud sea and no aurora.
- The normal way through the clouds is the updraft to the sky isles (Realms above and below).

## Realms above and below (#90, 2026-12-23)

Two realms, both in this same place. `src/shared/Realms.luau` holds every position and number (spec beside it); the greybox is built by `tools/world/MapBuilder/WorldRealms` into the areas `HalcyonIsles`, `EmbermawGate` and `Embermaw`. `tools/world/MapBuilder/RealmArt` then gives these, the caves below the island, the delve doors and the Sky Archipelago their painted look; run it again after any of them is rebuilt.

**Same place, not a sub-place.** The climb goes through the real cloud layer, which a teleport screen would cut; saves, parties and the shared clock stay as they are; streaming unloads the isles for everyone below, and the underworld for everyone but players on the ground right above it. The isle and the terrace that players arrive on are `Persistent`, so nobody lands before their ground. If one outgrows its budget, `LandmarkPortals` already has an `InstancePlace` entry mode: that branch is the only code a move to a sub-place changes.

- **The Halcyon Isles** (sky, y 5,900 to 6,040): a column of light at (400, -700), north-east of the hub, lifts any character that walks in, 21 s to the landing isle's open middle, where the climb eases to a hover and the player steers onto the grass. It meets the clouds at 280 studs/s, so the breach effect plays in full. A small feather draft goes on to the Perch; a bridge leads to the Temple of Light.
- **The way down** is a jump off an outer rim (the open middle carries you back up). From the first ride until the next landing on the ground, a fall is held to 300 studs/s and slows to 40 near the ground, or to 60 low down while the ground has not streamed in. The server's half (`src/server/Systems/Realms`) keeps the landing harmless: a character in a lift or over y 5,500 carries an unseen `ForceField` until it has stopped falling for two seconds below y 5,000, or for 40 s at most after it was last up there. The server judges the fall from positions it samples itself, never from the speed the client reports.
- **The Embermaw** (y -620 to -430 under Draconic): its gate is in the hillside at (-2100, -3168), facing south, with a bridge from it over the Cinderrun lava river. It is a `LandmarkPortal` with a matching `InteriorAnchor`, so the server checks and moves; the client only shows a fade. Lava burns through the `Lava` tag, also in the two pools that `RealmArt` puts at the foot of the falls on the back wall. Its wine-red haze is classic fog: while the camera is inside, `Ambience` takes the `Atmosphere` out of `Lighting`, because an `Atmosphere` mixes the open sky's blue into its haze even underground. Five braziers lead there from the Cinderhold waystone, and the quest board in town names both realms.
- **Who decides:** the lift moves the player's own character on that client, as the playground updrafts do. So the only reward up there is one small chest: before anything worth cheating for goes on the isles, the server must check the way the player got there.
- **Chests** (`Realms.CHESTS`): 60 gold on the Perch, 150 at the throne. They are `SeaChest` models, paid once per player by `SeaTreasure` under the same checks and the same saved key as the sea chests.
- **Limits:** the isles stay within 1,500 studs of the map's centre and under y 6,200, where the sky's far scenery does not yet switch to its small copy round the camera. Only the isles' far backdrop rocks (`FarShards`, no collision, out of every player's reach) stand higher, up to y 6,308.
- Background music is one track at a time (see Audio mix, Music); ambience beds and `AmbientLoop` emitters play under it.

## Living world (2026-12-22, #85)

The owner's answers to the "living world" brief. The reference was a co-op action-RPG trailer with dragons over a Gothic city, torch-lit vaults, fossil deserts, lava arenas and glowing drops; it sets the mood only, and every design is ours.
- The kingdoms stay where they are, and the empty ring between the villages and the kingdoms gets destinations.
- There is a world event every 20 minutes, at a different site each time. (Since 2026-12-26 it comes at no fixed minute, about every 20 minutes on average.)
- Rewards are gold and existing items only, so no save key changes.

Measured on Gameeee before the change: almost every destination (waystones, chests, runes, readables, portals) sat inside the central 1,850-stud square, and the ring from r 2,100 to 2,900 was empty.

### Wild sites (data `WorldLayout.WILD_SITES`, built by `tools/world/MapBuilder/WorldSites.luau`)

- Twelve sites, each centred on an open spot in open land, away from roads, rivers, ravines and other zones (measured in Gameeee):
  - the Sunken Nave: a roofless Gothic nave with torches, banners and a sun shaft, lying east-west along the floor of a valley, its belfry beside the door (north)
  - Wyvern Roost: a crag the wyverns circle (north-east)
  - Sunwatch Tower: a ruined watchtower beside the royal causeway, above the Sunder Gorge
  - Frontier Watch: a walled fort 300 studs short of the Cyber region's border, its back and side walls breached, with a 270-stud signal keep hung with crimson pennants that shows over the hills round its basin (from the west its top 50 to 80 studs clear the ridge 600 studs out, small against the east skyline: Phase 2 gives it a day-visible fire and a wider crown)
  - Silverrun Bridge and Mosswater Bridge: stone bridges with a gate arch at each end, over the two rivers
  - Lantern Caps: giant domed mushrooms with golden caps (south, `LanternCapsArt`)
  - Barrow Camp: standing stones round a hunters' fire, and a barrow mound (south-west)
  - Pilgrim's Rest: a shrine 280 studs north of the Pilgrim Road, its 64-stud spire seen from it
  - Ashen Ossuary: a half-buried ribcage beside the Cinderhold road
  - Cinder Scar: a basalt arena cracked by glowing fissures that burn (a `Lava` zone over each), east of Cinderhold
  - the Hollowroot Undercroft: a Gothic doorway set into the slope (south-east)
- Each site is a zone, listed just before the realm zones. It wins over the realms and the Wilds, and the towns, landmarks and coasts keep their own ground. Its first visit is a Memory Book entry through ZoneDiscovery.
- Four are beacon sites (Sunken Nave, Frontier Watch, Barrow Camp, Cinder Scar). Each holds a world-event arena, and a waystone on its entrance side (`across` where set, else toward the hub) inside the zone but outside the arena.
- **Arena ground.** Before building a beacon site, `WorldSites` levels its arena once: the terrain inside `ARENA_RADIUS` is cut and filled to one height (the median ground 60 studs out), then blended back to the old ground over 50 studs, refilling the 20-stud rock shell under any cut and leaving water alone. The height is kept on the `WildSites` folder (attribute `<id>PadY`), so a rebuild never grades twice. Measured after grading: every arena is level within 2.5 studs out to `ARENA_RADIUS`. The Sunken Nave's cut leaves steep valley walls to the north and south and open ends east and west.
- **Chests (owner's answer, 2026-12-23: a one-time chest, gold and existing items only).** Each of the 8 non-beacon sites holds one chest, a `SeaChest` model with `ChestId` = `WorldEventConfig.chestId(site.id)` (`<id>Chest`): on the roost's nest, the watchtower's deck, each bridge's bank, the top of the tallest Lantern Cap, the shrine's plinth, inside the ribcage and at the undercroft's door. The server half is `SeaTreasure` (see Sea chests): once per player, it leaves a personal drop (`Loot.drop`) at the chest of `WorldEventConfig.chestGold(tier)` gold (`CHEST_GOLD` 80 times the tier's `TIER_GOLD`: 80, 100 or 128) and one `LOOT` roll. The spec checks each chest id is unique among all chests and pays 60 to 150 gold. The two set high (the roost's nest at 274, the tallest Lantern Cap at 98) each have an invisible `Updraft` column beside them (the hub Playground's rising air) that lifts a player above the reward to drift onto it.
- **Part budget.** At most 400 parts and 8 light sources (all shadowless, so at most 16 PointLights) per site once dressed. A flame's core light and its `FillLight` count as one source. Measured after dressing (place v727): 49 to 129 parts and 0 to 7 light sources per site, 1,013 parts and 23 sources for all twelve; every site Model is Atomic and SLIM.
- **Dressing (Phase 2).** `WorldSites` dresses each site as it builds it, from a fixed seed, so a rebuild places the same props:
  - Ground: inside the site's footprint, soil tiles are repainted in its kind's material. That is cobblestone at the nave and the shrine, slate at the roost and the gate, moss under the Lantern Caps, basalt at the Cinder Scar and ground elsewhere; a bridge keeps its banks and the ossuary its dark Ashfall ash, so the ivory bones stand out. Only plain ground (grass, ground, mud, sand, rock, slate, sandstone, cobblestone) is repainted; water and every other material stay.
  - Landmark art, builder order: `WorldTreeBloom` after SurfaceArt; `SealCrystal`, `SwampTrail`, `HorizonPillars` after the World* steps and GoldenVale; `Bunting` after CapitalStreet and Millbrook; `LanternCapsArt` after WorldSites; `EnvKit` after an import of `assets/exports/Env_*.fbx`. Each may run twice and has a `"revert"`.
  - Structure: the roost crag is a stepped tower of three turned sandstone tiers per spire, in the hills' own stone (the `Rock` look renders near-black on a face that tall); the barrow's standing stones are weathered grey, with a gap in the ring before the mound's door, and the mound is tinted a light moss green (the place's LeafyGrass override turns the look's own green near-black); the fossil's ribs lean in over its spine. Wall caps, merlons, door frames, round stems, spots on the caps and gills under them whose rims glow dimly at night (`NightGlow` on a ring of 8 thin segments per gill, so no gill reads as a lit slab), ivory bones and spines on the fossil and posts on the bridges. The Frontier keep gets a wider crown with four parapets, four corner turrets and a 16-stud fire, so it reads from the west by day.
  - Fire: every brazier is a cel flame (`Hearth.flame`) with a `GlowConfig.FLAME` core and a two-layer light (`Hearth.fill`). The larger braziers also carry an `AmbientLoop` FireLoop.
  - Air and sound: a `ValleyMist` haze along the nave's wall tops (no mist over a fight floor, where it would hide the swipe rings), `GodRay` shafts at the nave and the Lantern Caps, and `AmbientLoop` anchors for birds, a bridge's river and fire.
  - Updrafts: the foot of each one gets a gold rune circle (`HubQueueCircleGold`) on a low marble dais that stands 1.5 studs over the highest ground under its rim (8 rays) and reaches below the lowest, so a slope never shows a gap. The column is 18 studs wide, 2 past the dais all round, so touching the dais lifts you, and it reaches down to the lowest ground there. Ridden in Play (v727): from the ground beside the roost dais a player rose to 365 and landed on the nest 2.5 studs from the reward; at Lantern Caps, from below the slope and from above it, to 345 and 342, landing on the cap 2 studs from the reward.
  - Scatter: the biome's trees, rocks and ferns go in a ring from about half the site's size to just past its edge. None go inside an arena's reach (`ARENA_RADIUS` + `LEASH`, and 8 studs more), within 30 studs of a waystone, on a road or a pad (`WorldHeight.blocked`), within 22 studs either side of the site's approach axis (so the way in and the view stay open), on water, on ground uneven over 5 studs, or where a site part already stands. Kit rock parts take a light tint (196, 188, 176), so the place's `Rock` texture reads as the terrain's own rock instead of near-black. Kit rocks collide, ferns cast no shadow, and a tree collides only through an invisible trunk.
- `WorldSites` builds one Model per site in `Workspace.Map.OpenWorld.WildSites`:
  - on the measured ground (a beacon site on its levelled arena), facing the hub (a bridge, and the nave, face along `across`)
  - with a silhouette cue tall enough to clear the ground round it: measured in Gameeee, each top is seen from at least four of eight directions 400 to 800 studs out, and eleven sites from five or more (the Sunken Nave's belfry, 220 studs above its valley floor, from four; the Wyvern Roost's 270-stud spire from six)
  - Atomic and SLIM, per MAP_STYLE_GUIDE
  - lights are PointLights tagged `TorchFlicker`; the nave's sun shaft is a `GodRay` anchor
  - foliage and micro props in a footprint move to `ServerStorage.WildSitesCleared` (with `ClearedFrom`), and only from areas whose `Owner` is `jackon-jn`
- Spec (`WorldLayout.spec`) checks every site:
  - in open land, outside the Dawn Meadow, inside the play square
  - apart from every other site
  - reading its own tier
  - every bridge has a span direction
  - every beacon site has its waystone inside the zone (at 0.98 of its half-size, 147 studs out) and more than 5 studs beyond the reach of the site's boss (`ARENA_RADIUS` + `LEASH` + its `swipeRadius`, 136 at most), so an arrival or a respawn there is never chased or hit (its landing is 14 studs further out, away from the arena, and the stone stands on the graded terrain); and its centre more than `ARENA_RADIUS` + 60 from locked land
  - at least three beacons

### Zone tiers (`WorldLayout.TIER_OF`, `WorldLayout.tierAt`)

- 0: the hub and the Dawn Meadow (safe).
- 1: the meadows, villages, the Wilds and anything outside every zone.
- 2: underground and the far wild sites.
- 3: the kingdoms and their landmarks.
- A zone not named takes its layer's default (Overworld 1, Underground 2; a safe zone 0). `tierAt(position)` returns the tier of the first zone holding the position, in the order ZoneDiscovery uses.
- Contract for Combat (owner omivie): Combat may scale enemy health, damage and drops by `tierAt` of the enemy's position. Nothing in this PR changes enemy numbers.

### Sky life (client `Ecosystem/Ambient`, data `Ecosystem.AMBIENT.flyers`)

- Ten circles of flyers over the kingdoms and the wild sites, some by day or by night only: wyverns, eagles and raven flocks, 28 flyers and 112 parts in all. Two wyverns circle the Sunken Nave's belfry; the Noctis night wyvern is a moonlit violet, so it shows against the night sky.
- Built once on the client. Every 0.5 s only the circles within `skyRange` of the camera that match the time of day are drawn, nearest first, at most `skyMax` flyers; only a flyer whose drawn state changes is re-parented. The rest are unparented and cost nothing.
- Nothing is replicated; the server knows nothing of them.

### World event (server `WorldEvent`, `WorldEvent/Boss`, `WorldEvent/Fire` and `WorldEvent/Eclipse`, client `WorldEvent`, numbers in `WorldEventConfig`)

- **When.** At no fixed minute (2026-12-26; before, every 20 minutes at the same moment on every server). A server lights its first beacon `FIRST` (3 to 8 minutes) after it starts, and each next one `GAP` (10 to 20 minutes) after the last event ended, one that an admin started included. One event runs at a time.
  - A hunter who reaches the beast's lair lights the beacon there at once ("The hunt"), but never within `REST` (180 s) of the last event's end. That rally takes the place of the next one: the `GAP` counts again from its end.
  - While a hunter is on the way to the beast of the board's notice, the world lights no beacon of its own, for 300 s at most.
- **Where and which boss.** `WorldEventConfig.BOSSES` lists the bosses each beacon site may call, at least two for each. `picks` weighs every pair of site and boss by the story: how hard a pair is (the site's tier plus the boss's `danger`) against what the players here are ready for, which is the `ReaderRank` in the middle of them. A server of new readers mostly gets the easier pairs, one of old readers the harder ones, and every pair stays possible.
  - What the server's book points at draws it ("One book per server", `Chronicle.omens`): each place there counts for the open site closest to it, and a site is 1 + its omens times as likely, 4 times at most (`OMENS`). A rally that nobody came to, a boss somebody met or a traveller brought home nearby makes the next beacon likelier there.
  - Never the site of the event before.
  - Never a site with a player new to the story (`ReaderRank` 1, no chapter finished) within `NEW_CLEAR` (200 studs) of its arena when the beacon is lit; who walks there during the minute of the rally chose to. When only the site of the event before is left, it may come again; when none is left, the server looks again after `RETRY` seconds. An event that an admin starts skips this check. New readers who hunt that beast don't block its lair; anybody else who is new does.
  - The spec keeps the beacon sites at least `ARENA_RADIUS` + `NEW_CLEAR` from every safe zone and village.
- **What clients see.**
  - A toast with the time until the boss comes.
  - A beacon line under the minimap's menu row (it keeps under it on every device): "Foe in m:ss · <site>" while the beacon burns, then "m:ss left · <site>" while the boss stands, or "m:ss · Relight the <fire>" near a site whose fire is out; the time comes first, so a narrow line cuts the site name, never the countdown. Hidden at other times, and with the HUD while a map or the Bag is open.
  - The site on the minimap, unless the player tracks a spot of their own.
  - A small flag over the site's fire while it is out, seen through walls.
  - A soft flame-toned shaft of light over the site, built on the client so it shows from anywhere, fading out as the camera comes close and widening with distance (`widthPerStud`: 30 studs wide at 1,500). Within 400 studs a thin ring on the ground takes over and shows the edge of the arena (`ARENA_RADIUS`). Both ease in and out over 1.5 s.
- **The boss.** `GATHER` (60) seconds later the mini-boss that was drawn (`EventBoss`) stands up at it, built from RoamingMiniBoss's `BossModel`. The roaming mini-bosses at their homes are not touched.
  - Awake at once, it walks on the terrain and on the site's floors and low steps (up 8.5 studs a stride; anything taller is a wall). It slides along a site wall its body (6 studs wide) would walk into, or turns up to 120 degrees either way to get past pillars and corners, keeping to the side that last worked; it never walks through one or squeezes through a gap narrower than itself.
  - Once felled it stays down, wherever its killer stands (a long-range hit from outside its reach included).
  - Its **reach** is `ARENA_RADIUS` + `LEASH` (120 studs, flat) from the site centre, and no higher above the boss than its swipe reaches (its `height` in `Bosses.MINI`). A player perched higher is out of reach: it does not chase them, their hits earn nothing after 5 seconds, and it heals. A player in reach is swiped once they are within `swipeRange` flat, whatever their height within the swipe. It chases the nearest living player in reach (so stepping just over the edge gives no free hits), and walks back to the centre when nobody is in reach, healing 2% of its health a second while nobody is. At the Cinder Scar it waits on the altar.
  - **Telegraph.** Before each swipe it stops for the whole windup and a red neon disc of the swipe's radius (red, apart from the orange of lava and torches) lies on the ground under it; the hit lands on whoever still stands in the disc when the windup ends. Measured: standing still, a 100 hp player died to four swipes of 28; stepping out of each disc, eight swipes in a row did no damage.
  - It never targets or hits a player who is anchored, `Travelling` or inside a ForceField: a waystone arrival, or a respawn still streaming in.
  - It is tagged `MiniBoss` and `Enemy`, with `BossId` set to its mini-boss id (Combat, the boss bar and the music go by it) and the attribute `WorldEvent` = true.
  - A plate over it shows its health and the time left. It leaves undefeated after `LIMIT` seconds.
- **The fire.** What the site asks for besides fighting: keep its own fire lit.
  - `FIRE.first` (25) seconds after the boss stands up, the beacon bowl the map already has there goes out (its flame, lights and embers), and again `FIRE.again` (45) seconds after each relighting. `FIRES` names it for each site.
  - A player relights it by holding T (or the touch prompt) at the bowl for `FIRE.hold` (2.5) seconds. The boss then staggers as it does when a limb breaks: it bows, stands still for 2.5 seconds and loses the swipe it was winding up. The player has helped ("Boss credit").
  - Nobody has to: a fire that stays out costs nothing, and one player alone can do it.
  - The server finds the bowl by tag among the wild sites' own parts (`AmbientLoop` with `Loop` = "FireLoop", nearest the centre) and its flame by the nearest `TorchFlicker` light. However the fight ends, the fire burns again as before. A site without such a bowl logs one warning and has no fire to relight.
  - The first time in a fight it goes out, players near it get a toast. The crackle of the bowl plays on while it is out (`Soundscape` starts and stops loops only with their tag).
- **Taking part.**
  - Once a second from the beacon on, a living player in open land is **in the arena** when they are in the boss's reach (flat) and within `ARENA_HEIGHT` of the site's ground or of the boss. The waystone is outside it, so waiting at the stone does not count.
  - Being in the arena once finds the site's waystone (`Waystones.unlockId`), from whichever side the player came.
  - Being there earns no reward. Who is paid follows "Boss credit" below; damage counts only from a player who was in the arena in the last 5 seconds.
  - Its health grows with the players who fight it ("Boss credit"); standing in the arena adds none.
- **Reward.**
  - Each player who earned one gets `reward(part, tier)` gold, plus the boss's own item (`Bosses.MINI` item and count) and one roll from `LOOT`, which holds existing items only. All of it comes as one personal drop at the boss's feet. On top, `Limbs.bossFelled(player, "Warden", model)` gives each of them a warden's first aid (`Limbs.DROPS`), Iron gear from the limbs broken on the boss and the comeback card.
  - `part` is their part from "Boss credit"; the site's tier raises the gold.
- **The eclipse** (2026-12-26, `WorldEvent/Eclipse`). The sky goes dark in two cases:
  - Server-wide, 5 minutes (`ECLIPSE.length`), 1 to 2 hours from one start to the next. `WorldEventConfig.eclipse(t)` draws the minutes from the clock, so every server has it at the same moment and a server that starts in the middle of one gets the rest. It takes the place of the next rally. An event that already runs goes on, and then the eclipse replaces none. A server that starts in its last 30 seconds leaves it out.
    - The three lair wardens all walk: whoever fell before it began stands up again at once (one that falls during it waits as usual), and the `nightOnly` one is out by day.
    - A warden that falls during it, an event's boss included, pays `ECLIPSE.gold` (1.5) times its gold.
    - Players get a toast when it begins, and the beacon line counts down ("m:ss · Eclipse: wardens walk") unless an event needs that line. Who joins in the middle sees the line, not the toast.
  - The last phase (below 20% health, `BossPhases`) of the golem or of the event's boss, until the boss falls, leaves or heals, 3 minutes at most (`ECLIPSE.fight`), counted once for each boss from the first time: letting it heal and hurting it again does not start them anew. A lair warden's last phase leaves the sky alone: one of them is being fought most of the time.
  - The admin command `eclipse` only darkens the sky, until it is turned off. Turning it off clears the sky whatever keeps it dark, and ends a server-wide eclipse for that server.
- **Starting by hand.** The admin command `event`, and in Studio the workspace attribute `EventForce`, start an event at the named beacon site with a 5 s gathering and any of its bosses.
- **The server's book.** Every event sends `rally` when its beacon is lit, then `bossFell`, or `rallyFailed` when the boss leaves undefeated. One that an admin stops or that ends on an error sends no second note.
- **Failure.** The boss's body is removed however its fight ends, an error included; an error in the pay-out is logged and the event still ends.
- **Abuse.**
  - Standing in the arena without fighting pays nothing.
  - The hold on the fire is timed by the client, so a cheater can skip it. The server checks what it can see: the fire is out, and the player is alive, in the arena, able to be hit, and within `FIRE.range` + `FIRE.slack` of it. It sets the pace itself, so the boss is never held down (under 10% of the fight, in the spec).
  - Hovering high above the boss does not count (`ARENA_HEIGHT`).
  - Hopping servers can find a beacon sooner, but nobody can know the minute, and only fighting or helping pays.
  - Only players in the server when the boss falls are paid.
  - A group of hunters can call rallies faster than the world does, about one every 7 minutes by taking turns. Each needs the board's notice, a sign and the walk, and no player is paid for more than 6 hunts a day.
  - The minutes of the eclipse can be worked out from the public code. It is announced to everybody anyway, and only fighting pays.

### Boss credit (shared `BossCredit`, server `WorldEvent/Credit`)

Who is paid for the event boss, the three wardens, the golem and the sea monsters, and how much. Until 2026-12-26 it was everyone near the body, so watching paid as much as fighting.

- **Damage.** The server keeps one ledger for each standing boss. Every hit that Combat's `Harm` lands on it adds the health it really took, as a share of the boss's whole health, to the attacker (a summoned creature's hit counts for its master), with the bonus a staggered golem takes. Damage past the health that was left counts for nothing. What the boss heals comes off everyone's part alike, so a boss that healed up again owes nobody, helpers included.
- **Help.** Mending a limb of another player (`Limbs`, which spends the helper's own splint or bandage) within `HELP_RANGE` (150 studs) of the boss counts as help. It must give limb health back (a whole limb takes no bandage), and the player who is mended must already be in the fight and earn a reward by damage.
- **Tending.** Relighting the event site's fire ("World event", The fire) counts as help too, once however often it is done.
- **Parts.** Whoever dealt at least `MIN_SHARE` (2%) of the boss's health is paid: `FLOOR` (60%) of the gold, and the other 40% by their damage against the top fighter's. A helper gets `FLOOR`. Items, first aid and the memory book entry are the same for everyone who is paid. It is no split: nobody gets less because more people fought.
- **Idle players** get nothing, wherever they stand.
- **Health.** A boss has its base health times `BossCredit.scale`: +`SCALE_PER` (70%) for each fighter after the first, up to `SCALE_CAP` (8) fighters. A fighter hurt it in the last `FIGHTING_FOR` (30) seconds and has done at least `MIN_SHARE` of its health, the same line as for being paid, so a tap now and then makes it no tougher for the others. It is set again at each hit and keeps the share of health that is left, so parts do not move and a joiner heals nothing. While Cracked Luck is on the boss (it takes half of what its target heals) the health waits for a later hit. The health per fighter is always less than the base, so a group is quicker than one player.
- **The server's book** (`WorldEvent/Told`). When any of these bosses falls (of the sea monsters only the Blotwyrm), `bossFell` carries the seconds since the first hit on it while it was whole, who struck last, who did the most, and for everyone who is paid their share of the damage players did (0 for a helper who never hurt it). It is written after the rewards, so it can cost nobody theirs. `bossSighted` goes out once in each life of the golem (the first player it sees) and of a warden (the first who wakes it).
- **Leaving.** The ledger is kept by UserId: a player who died, walked off or came back to the same server before the fall is still paid. A player who may not enter the region where the boss fell is not (`Frontier.allows`).
- **Abuse.** Clients send nothing to it. One hit at the end earns nothing below 2%; two players who only mend each other earn nothing; mending many times earns the floor once. Bosses that an admin starts pay in the same way.
- **Not covered.** A boss that healed and then falls to one blow credits that blow a little low and still pays whoever hurt it before, since the ledger learns of the healing from the next hit. Blood's Fair Trade is a swap and no hit: the health it takes (30 at most) counts for whoever hit last. A player whose save is still loading when the boss falls gets nothing.

### Personal loot (server `Loot`, client `Loot`)

- `Loot.drop(player, position, { gold?, items? })` pays the grant at once, so a crash or a leave loses nothing. It then fires `Loot.Show` (id, position, label, rarity) to that player alone. Their client draws a thin pillar and a turning gem (`GlowConfig.LOOT`) that no one else sees.
- Collecting. After `SHOW_BEFORE_TAKE` seconds, once the owner's character is within `TAKE_RANGE`, their client sends `Loot.Take(id)` (6 per second at most). The server checks that the id names a drop of that player, that the character is alive, and that the root is within `TAKE_RANGE` + 4 of the drop. It then fires `Loot.Taken(id, true)`, and the client plays a chime and shows one toast with all the drop held.
- A full wallet or stack. The grant is not paid. Taking it tries again: on success the client gets `Loot.Taken(id, true)`; otherwise it gets `Loot.Taken(id, false)` and says the bag is full, and the drop stays.
- After `TTL` seconds a paid drop closes by itself (the toast still shows), and an unpaid one is tried again and kept.
- Past `MAX_OPEN` shown drops, a paid grant shows no pillar. A player's drops go when they leave: paid ones were already paid, and an unpaid one (a full wallet or stack) is lost.
- Abuse: ids are made by the server, and the check rejects any id that is not the caller's own drop. A client cannot see or take another player's loot. It cannot be paid twice: a grant is paid once, and a drop is closed when taken. Distance is checked against the server's copy of the drop's position.

### Placing and dressing the sites by hand (Studio)

- **Moving a site.** Positions live in data, not in the place.
  1. Change its `at` (and `half`) in `WorldLayout.WILD_SITES`.
  2. Run `lune run test`; it checks open land, spacing, the beacon waystones and the arena edge.
  3. In Edit mode, run `MapBuilder("WorldSites", "<id>")`, and for a beacon site also `MapBuilder("WorldWaystones", "<id>")`. A beacon site that moved needs its arena levelled again: first clear the `<id>PadY` attribute on `WildSites` (the old pad stays in the terrain).

  The event arena, the zone, the tier and the waystone all follow the data.
- **Dressing.**
  - Replace or add parts inside `Workspace.Map.OpenWorld.WildSites.<id>`, in an area with `Owner` = `jackon-jn`.
  - Keep everything anchored, and give no part a script.
  - Torches are PointLights tagged `TorchFlicker`, and light shafts are invisible anchor parts tagged `GodRay`. Molten cracks are Neon parts; a crack that burns gets an invisible, non-colliding, non-query box tagged `Lava` over it (as at the Cinder Scar).
  - Keep each chest where it is, or move its `reward(...)` call in `WorldSites` to where it should stand.
  - Re-running `WorldSites` for a site rebuilds it with its code dressing and throws hand-placed parts away. Put lasting dressing in `WorldSites`.
  - After a rebuild, run `tools/world/visual_pass.luau` so the new kit foliage takes its photo texture (without it, leaves render near-black). The pass covers every area we own and changes only what is still in the old look.
- **Arena space.** The event boss stands on the terrain and on any collidable site part it can step up onto (8.5 studs), and walks round taller ones such as walls. Keep a beacon site's arena (`ARENA_RADIUS`, 110 studs) mostly open, with gaps of at least 12 studs between tall parts and wall stubs of 8 studs or less along the fight lanes, so the boss is never boxed in and the camera has room. A collidable top inside the reach that the boss cannot step onto must either be narrow enough for its swipe to land from the side (half its width plus 4.5 studs, the body's standoff, within `swipeRadius`) or stand higher than the boss's `height` plus a stride (8.5), where a player is out of the fight even when the boss stands on a step (the barrow mound is 30 studs for that). `WorldSites` drops a scattered rock that would break this, and refuses to finish a site with any other such top: it would be a free perch, where the boss neither heals nor lands a hit. Each part is judged alone, so do not join parts into one wide top. A refused site stays in the place to inspect. Damage is credited only to a player seen in the reach in the last 5 seconds: one who never stood in reach earns nothing, and one who steps out keeps earning for at most 5 seconds.
- **Cleared foliage.** Foliage cleared from a footprint waits in `ServerStorage.WildSitesCleared`, where each model's `ClearedFrom` names its old folder. Put a model back by parenting it there again.
- **StreamingEnabled.** The site Models stream whole (Atomic). The event column and the sky flyers are built on each client, so they show from anywhere without streaming.

## Fishing, the fish merchant and cooking (#90, 2026-12-22)

Cast at any water, hook the bite, win a short hold-and-release game, keep the fish, then sell or cook it. Every fish is saved with its own weight. All species and names are our own.

### Numbers and where they live

- `Shared.FishData`: 32 species with rarity (the five Forge rarities plus Mythic), waters, day or night, weather (or the eclipse), weight range in grams and `value` (gold for one of average weight). The price is in line with the weight, at least 1 and at most 750. A rarity is rolled first (600, 250, 100, 40, 9, 1), then a species of that rarity that bites now. While it rains or storms, Rare and better are 10% likelier than usual; in fog or under falling stars, 15% (`WEATHER_BONUS`). Three species bite only in the eclipse (the server-wide one, a golem's or event boss's last phase, or an admin's; "World event"): Black Sun Bream (Rare, fresh water), Umbra Ribbonfish (Epic, sea) and Corona Angler (Legendary, deep). The spec holds fishing between 500 and 1,500 gold an hour in every water and weather, at 286 catches an hour (a careful player without a break): below a mini-boss, since fishing has no world timer.
- `Shared.FishingConfig`: distances, timings, `waterAt(position, depth)` (Pond, River, Lake, Sea, and Deep from 60 studs of water) and `RECIPES`.
- `Shared.FishingSim`: the reel game, 30 ticks a second, whole numbers only. The client plays it and the server replays it from the same seed.

### Remotes

| Remote | Way | Payload | Server checks |
|---|---|---|---|
| `Fishing.Cast` | toServer | Vector3 | finite; alive, rod in hand, data loaded, no line out, 66 studs or less, room for a fish; its own rays find the water and need 1.5 studs of depth: a cast that flies over a pond drops at the first such spot on the way back to the player |
| `Fishing.Shake` | toServer | none | the player's line is floating; at most 3 in one wait, 0.9 s apart; never leaves under 0.8 s to wait. Extra ones are ignored |
| `Fishing.Hook` | toServer | none | the player's line has a bite (1.6 s window + 0.5 s) |
| `Fishing.Done` | toServer | list of ticks at which the reel button changed | rising whole ticks up to 1,200; the replay wins; at least as much real time passed as the replay takes |
| `Fishing.Cancel` | toServer | none | none needed: it only ends the player's own line |
| `Fishing.Sell` | toServer | a fish's `u`, or 0 | whole number; a `FishMerchant` within 16 studs; the player holds the fish. 0 sells everything below Legendary |
| `Fishing.Cook` | toServer | recipe id | known recipe; a `CookingFire` within 16 studs; the creel holds the fish. Uses the cheapest fish that fit, never Legendary or Mythic |
| `Fishing.State` | toClient | phase, detail | `Floating` {water}, `Bite`, `Reel` {rarity, seed}, `Over` {reason: Landed, Escaped, Snapped, Away, Cancelled, Dry, Full} |
| `Fishing.Landed` | toClient | {u, id, g}, new species, new best weight | |
| `Fishing.Creel` | toClient | {fish, best} | the whole creel: on load, after a sale and after cooking. A catch sends only `Landed` |
| `Fishing.Sold`, `Fishing.Cooked` | toClient | count and gold; item id | |

### Rules

- The rod is a normal hotbar tool, given to everyone through StarterPack. Leaving it, dying or walking 85 studs from the bobber ends the line.
- A bite comes after 5.5 to 14 s, times 0.85 for a Perfect cast or 0.92 for a Great one, and each shake takes 0.5 s off (#138). A Great cast with its shakes waits about as long as every cast did before. Until a player has landed their first fish it comes after 2 s and is Common. A missed bite leaves the bobber out for another.
- Save key `Fishing`: `fish` (each `{u, id, g}`), `nextId`, `landed`, `best`. At most 1,000 fish; a full creel refuses the cast and says so.
- A sale pays first (`Inventory.addGold`, which refuses past its cap) and then takes the fish; cooking adds the food first. Neither yields in between, so a fish cannot be spent twice.
- Meals: Grilled Fish (1 fish), Fisher's Broth (2 fish: heal 40, speed x1.15 for 60 s), Angler's Feast (1 Rare or better + 1 fish: heal 60, Rare and better fish x1.5 as likely for 10 minutes; Player attribute `FishingLuck`, set only by the server).
- The server reads the rating from how far the cast goes. The rating and the shakes change only the wait, never the rarity, so a script that always casts at full charge earns what a careful player earns.
- Abuse: the client never names a species, weight or price. A script can play the reel game perfectly, since it knows the seed; it still waits for each bite and plays in real time, so it earns what a careful player earns.

### Place

`Workspace.Map.SpawnHub.FishingCorner` at the foot of the pond dock, about 450 studs from the spawn: a stall where Tobin the Fishmonger stands (the server builds him on the `FishMerchant` post, as it does the townsfolk) and a cooking fire with a pot. Builder: `tools/world/MapBuilder/HubFishing.luau`, run by itself in Edit. A second `FishMerchant`, the broken cart on the Forest Well road at (-651, 932), is kept by Jory the Fish Peddler, who buys on the same terms; a stall takes the keeper whose spot is nearest (`FISHMONGERS` in the Fishing system).

### Screens (client `Fishing`)

All colours from `Theme`; nothing overlaps the hotbar or the touch buttons at phone size.

- Casting: hold (mouse, touch on the world, or gamepad R2 through the Tool's Activated and Deactivated) fills a small meter over `CHARGE_TIME`; held longer, it falls back and rises again. The top of the meter is marked: a release there is Perfect, near it Great, and the word shows by the bobber. Release casts between `MIN_CAST` and `MAX_CAST` studs along the way the camera faces. A press while floating reels in; a press at the bite hooks.
- Shake: while the bobber floats a round glass "SHAKE" button with a gold edge comes up now and then at a changing place clear of the other controls, for 1.3 s. Click or tap it, or press gamepad A.
- Bite: the bobber dips and splashes, a large "!" and a sound. The reel: a vertical track with the player's bar, the fish and a progress strip in the rarity's colour; hold to rise, release to fall.
- Landed card: name, rarity, weight, price, and "New" or "Best".
- Fishmonger: the creel sorted by price, the rarity in words, a Sell button on each row and one "Sell all" that says what it keeps. Cooking fire: each recipe, what it does, which fish it would use, and Cook.
- The Bag lists the creel's count and total worth.
- A landed fish is held up in the left hand for 2 s, seen by everyone: the server sets the character attribute `HeldFish` (species id), and each client draws five small parts in the rarity's colour and raises that arm (`Fishing/Held`).

## Environment by layer, and the sea by depth (#90, 2026-12-22, client only)

`Ambience` is the one writer of `Lighting`, `Atmosphere` and the colour grade. A new layer never writes them itself: it is a function that takes the finished look and returns the changed look, called from the same 10 Hz loop. Later in the list wins:

| Order | Layer | Chosen by | Where |
|---|---|---|---|
| 1 | hour, weather, zone and kingdom moods | server clock and weather, camera position | `Ambience` |
| 2 | sky by height | camera y over 4,550 | `CloudAtmosphereController.step` |
| 3 | the isles' warm light, or the underworld | camera around the isles, or inside the underworld's bounds | `Realms.step` |
| 4 | water | terrain water at the camera | `Underwater.step` |
| 5 | the tome menu's study, and its moonlit stage | `InTome`, `InStage` on the player | `Ambience` |

Layers 2 to 4 cannot overlap in place, so leaving one always shows the layer under it: nothing is saved and put back. The clock never stops. Rain, lightning and falling stars use one share, `openAir`: 0 over the clouds, under water and in the underground layer (y under -300), and falling to 0 on the way into a cave of `CaveLayout`.

- Numbers: `src/shared/DepthConfig.luau`. Depth is studs under the surface that is over the eye, so lakes work and an air pocket under the sea stays dry (`ReadVoxelChannels`, one 4-stud column, 10 times a second).
- Bands: Sunlit Shallows (0), Blue Water (40), The Dim (120), The Abyss (220). Looks blend between rows; the ambient floor and the sky's fill light fade with depth, else the abyss could not go dark. Night dims the shallows only.
- The deepest floor allowed is 280 studs under the surface (world y -288): below y -300 the map, the safe zone and the fog count a player as underground.
- Depth gauge: a glass card at the minimap's foot (left of it, or over it on a phone), shown while the player's root is over 3 studs deep.
- Lantern (#86 builds it): the boolean attribute `IsLightOn` on the **Player**, set only by the server and false again on respawn. When true, `Underwater` thins the fog and lifts the dark from 30 studs down. Without the attribute nothing changes.
- No remotes, no saved data.

## Boss phases (open-world pass, written 2026-12-21, on main 2026-12-23)

- **Data** (`src/shared/BossPhases.luau`, checked by its spec): the health fraction at which each boss enters its next phase, the cue that plays, and the limits of a telegraphed attack. `Bosses` gives each boss `danger` (1 to 3) and an optional `nightOnly`: `RoamingMiniBoss` wakes such a boss only at night, sends it home at dawn, and heals it at once while it lurks or walks home by day; the server-wide eclipse counts as night for it. Every boss has a last phase of its own, below 20% health. A fallen warden returns to its lair after a drawn wait, like the golem (`Bosses.away`). The attribute `Awake` on a mini-boss is false while it lurks, which hides its nameplate.
- **Server `BossPhases`** keeps the attribute `BossPhase` (1 = start) on every `Enemy` model with a `BossId`. Combat uses `BossPhases.onPhase(fn)` and `BossPhases.telegraph(position, radius, delay)`; the telegraph only warns, the caller deals the damage.
- **Client `BossPresentation`** shows a nameplate with danger marks, the boss's entrance the first time ("Shots, cards and narrator lines"), and on a phase change a short camera push, a screen tint, a stinger and a Chronicler line for players within 250 studs. It draws the warning ring for `BossPhases.Telegraph` (server to all: `Vector3` position, `number` radius, `number` delay): a faintly filled ring along the slope of the ground, and a second one that grows to meet it as the blow lands. VFX hook in with `BossPresentation.onPhase(fn)`. While a boss is active, clients within 600 studs draw a slow magic circle in the sky over it (`SkyCircle`: three rings, two on a phone; faint while it lurks, bright once awake). Its name and health stand at the top of the screen from 160 studs, until 200 (`HealthBar`); on a phone the quest cards step aside for it. Both only read what is already replicated.
- **Chronicle lines** of the open-world pass: `nightFalls` and `dawnBreaks` (client `TimeHints`), `trapFell` (`TrapTeleporter`) and `delve` (`MemoryBook`, when `Delves` records a chest).

## Open-world pass: time hints, hall chests, Return (written 2026-12-21, on main 2026-12-23)

Numbers: `src/shared/OpenWorld.luau`. No new remote, tag or saved key.

- **Client `TimeHints`** says one Chronicler line when the clock crosses into night or into day, never on the first read after joining. At nightfall a howl plays within `NOTICES.stirRange` of a night-only boss's lair.
- **Server `Delves`** builds a chest and an "Open" prompt on the `ChestAnchor` of each hall in `OpenWorld.DELVES`. On `Triggered` the server checks: alive, within `DELVE.useRange` of the anchor, the 2 s cooldown, a loaded save, `Frontier.allows`, and no `delve:<LandmarkId>` entry in the player's Memory Book. Then it pays `DELVE.gold` and records that entry, so each hall pays once per player, for good. A repeat sends `Secrets.Hint`. The world map marks a hall as "Cleared" once its entry exists, and never before.
- **`TrapTeleporter`** marks a trap chest with a faint dark-red wisp (the danger cue) and sends `trapFell` with the pocket's name after the fall.
- **Client `WayHome`** shows a Return button (H key; on touch beside the vitals) in caves, halls and trap pits, or far from every attuned stone (`OpenWorld.showReturn`). It sends `Waystones.Travel(nearest attuned surface stone, true)`; the server's own travel rules decide.

## Limb injuries (#101, contract 2026-12-23)

Boss hits can hurt one of the four R6 limbs. The server owns every injury; a client can only ask to use a splint or a bandage. Numbers and pure rules: `src/shared/Limbs.luau`; its spec fails when a boss ring could not be dodged with two broken legs.

### Rules

- Each limb has `HEALTH` 60. Half or less is **Sprained** (seen, no penalty), 0 is **Broken**. There are no dice.
- **One hit on a whole limb never breaks it**, whatever its damage: a limb that becomes Sprained is left with exactly `SPRAIN_HEALTH` 20. Any single full boss blow or hard landing on a bare Sprained limb then breaks it. Weaker hits add up instead: a wolf's bite, a knight's blade, a blow that gear took a share of, or most blows of a boss with a broken arm (`PartBreaks` scales them). A Splinted limb is not whole: a stomp breaks it again.
- A sprain does not heal by itself: a bandage, a teammate, a campfire (see [Crafting and campfire](#crafting-and-campfire-159-contract-2026-12-24)) or the hub heals it. A Normal or Splinted limb that has lost some health (not shown) recovers `RECOVER_RATE` 6/s after `RECOVER_DELAY` 10 s without a limb hit.
- Which limb: the body part if the attack knows it, else the attack's group (`Limbs.SOURCES`) on the side nearer to the blow. A golem stomp does a whole leg's damage; the hammer combo, the mini-boss swipes (the roaming wardens' and the world-event boss's) and a knight's blade deal their HP damage to an arm, a wolf's bite to a leg. A hard landing hurts a leg (below), and so does a rock from the roof of a mine ([Falling rocks](#falling-rocks-159-contract-2026-12-25)). Lava, the surf crash and the Training Yard never injure. A hit that kills injures nothing.

| Broken | Effect until splinted |
|---|---|
| one leg | walk speed x0.7, jump x0.6, no sprint, no double jump |
| both legs | walk speed x0.5, same limits |
| right arm | the held Tool is put away once and can be drawn again after 2 s; weapon, pickaxe and axe damage x0.7 (direct hits; burns and burning ground keep full damage) |
| left arm | potion and food cooldown x2 |

- **The dash is never taken away or slowed**: it is how a hurt player leaves a ring.
- Splint: stand still for `TREAT_TIME` 2 s. Moving more than 2 studs, any lost health or death stops it, and the splint is not used up. The limb is then **Splinted** (a leg walks at x0.9, nothing else is limited) and healed after 60 s, or 20 s by a campfire.
- Bandage: the same 2 s and the same rules on a **Sprained** limb; it is Normal with full health at once.
- Everybody gets `STARTER_SPLINTS` 2 per session, spent before the ones in the bag. Standing in the hub heals every limb in 20 s, and a respawn clears injuries. Injuries and starter splints are never saved.

### First aid

- Items `Splint` and `Bandage` (kind Remedy, saved in the bag like any item, never bought by a merchant). One key uses the right one: the worst broken limb takes a splint; with no splint or no break, the worst sprain takes a bandage (`Limbs.nextTreatment`).
- Sources: every player a boss pays gets `Limbs.DROPS` (golem 2 splints and 1 bandage, each warden and the world-event boss 1 and 1); the apothecary on the `NPC_Anchor` with `Role = "Potions"` sells the kit (1 and 1) for `KIT_PRICE` 60 gold with one held prompt. The server checks range, bag room and gold, in that order, before it takes gold. Both can also be made from gathered herbs and wood (see [Crafting and campfire](#crafting-and-campfire-159-contract-2026-12-24)).

### Helping

- A player with a Broken or Sprained limb carries a server-made ProximityPrompt (hold `TREAT_TIME` 2 s, `HELP_RANGE` 8 studs). Each client words it "Splint" or "Bandage" by what it would do with the first aid it has, and hides it on its own character and while it has nothing that helps.
- It spends the **helper's** splint or bandage on the limb `Limbs.nextTreatment` picks and heals it to Normal at once (a splint you put on yourself takes 60 s more). The helper gets the journal stat `mended` ("Friends treated") and no gold, so it cannot be farmed for anything.
- Comeback: a boss that falls while one of your legs is Broken (not Splinted) shows the share card with the title "Won on one leg", within the card limits every moment shares (`MomentsConfig.COOLDOWN`, `MAX_PER_SESSION`). Cosmetic only, so staying hurt never pays.

### Server `Limbs`

- `hit(player, damage, source, from, part?)`: called by the system that just dealt HP damage. `breakLimb(player, limb, source?)`, `healLimb(player, limb)`. `bossFelled(player, "Golem" | "Warden")`: called by a boss system for each player it pays; gives the drops and the comeback card.
- Character attributes `LimbLeftArm`, `LimbRightArm`, `LimbLeftLeg`, `LimbRightLeg` (a `Limbs.Status`, unset = Normal) tell every client. Player attributes `Splints` (starters plus the bag) and `Bandages` are the numbers left.
- Remotes: `Limbs.Treat` (toServer, `string` limb), checked for a real limb name, 4 per second; the server then checks alive, limb Broken with a splint left or Sprained with a bandage left, not already treating. `Limbs.Sync` (toClient, `string` limb, `string` status, `string` source or "") fires to the owner on each change, so the client can say what hit them.
- `Limbs.Helped` (toClient, `string` limb, `string` other player's display name, `boolean` true for the helper), `Limbs.Shop` (toClient, `string` "bought", "gold" or "full"), `Limbs.Comeback` (toClient, nothing).
- Studio only: setting the workspace attribute `DebugBreakLimb` to a limb name breaks it for every player.

### Client `Limbs`

- Sound, short vignette and small shake on a break; a limp or a hanging arm on every hurt character within 150 studs (`Motor6D.Transform` in PreSimulation, never C0/C1, paused while `Ragdolled`); a four-limb figure beside the HP bar, shown only while hurt, where a tap (or key U) uses first aid on the worst limb. No lasting screen effect. Reduced Motion turns the shake and the vignette off. A sprain is a toast that names the limb and what first aid would do next (a broken limb comes first).
- Dressings, on every character, built by each client from the limb attributes: a Splinted limb wears two slats and two linen ties; a limb that went from Sprained or Broken to Normal wears a linen wrap for `WRAP_TIME` 60 s (only for clients that saw it happen). Massless, untouchable, no shadow.
- Heartbeat (`MiniBossHeartbeat` plays it, so there is never a second one): two or more Broken limbs, or a Broken leg at night (`Limbs.heartbeat`). Sound only; the red screen edges stay the boss warning (with reduced motion they hold a steady red instead of flashing).
- Blood marks: a character with a Broken limb leaves a small flat dark-red disc on the ground every `BLOOD_EVERY` studs it walks, for `BLOOD_TIME` seconds. Each client makes its own from a fixed pool (smaller on the Performance tier), within 100 studs of the camera, never on water, in the air or on anything that moves. Looks only: no enemy reads them. Wider detection waits for Horror Night (x1.25, decided 2026-12-24).
- `Movement` multiplies walk speed and jump, and refuses sprint and double jump, from the attributes.

### Abuse

- No remote reports a hit, a fall or a heal. `Limbs.Treat` names a limb only; spamming it, naming a healthy limb or having no first aid does nothing.
- The server times the hold on the help prompt (`HELP_SLACK` 0.5 s of lag allowed) and refuses a trigger without it, out of range, on yourself, or without the splint or bandage the limb needs.
- Speed and jump are client-simulated like all movement (see Movement, Trust), so a cheater can ignore a limp; the cooldown and the weapon damage are server-side. Leaving and rejoining clears injuries, as dying does.

### Hard landings

- A landing at `HARD_LANDING_SPEED` 100 studs/s or more, after a drop of at least `HARD_LANDING_DROP` 20 studs, deals half a limb's health to one leg and no HP: the first sprains, a second before it is treated breaks the same leg. With one leg broken the other takes the next one. Leg gear softens it. At normal gravity that is a fall of about 25 studs.
- Safe: the hub, water, surfing, riding the stag, seats, being carried or ragdolled, a ForceField, a glide or a second jump that slows the fall before the ground, and every teleport (a step longer than the speed explains ends the fall, and new falls wait 0.5 s).
- Server `Limbs/Falls` watches the replicated position and speed; there is no remote. There is no landing roll in the game yet, so none is exempt.

## Crafting and campfire (#159, contract 2026-12-24)

Turns gathered herbs and wood into first aid and a small fire, anywhere outside the hub. Costs and rules: `src/shared/Crafting.luau`; what a fire does to a limb: `src/shared/Limbs.luau`. There is no crafting screen: each recipe is the first button on the Bag card of the item it starts from; a double-click never crafts. The costs are starting values, to be tuned by playtest.

### Recipes

| Recipe | Cost | Button on the card of |
|---|---|---|
| `Bandage` | 2 Wild Herb | Wild Herb |
| `Splint` | 2 Timber, 1 Bandage | Bandage |
| `Campfire` | 5 Timber | Timber |

- Only the named Wild Herb counts (an unidentified one may be its poison twin), and only plain Timber.
- A card lists every recipe its item is part of, with the cost. A recipe takes everything or nothing.

### Campfire

- Stands about 5 studs in front of whoever builds it, on flat (`normal.Y` 0.8 or more), dry, anchored ground, at most 4 studs below their feet and lower than their chest, with nothing at chest height in between. Not in the hub, which heals already.
- Burns 180 s. One per player: a new one replaces the old one, and it goes when its owner leaves. Everybody can use it.
- Nothing about it collides, touches or answers a raycast, so it can never block a door, a path or a swing. Its one light has no shadow.
- Within `FIRE_RANGE` 12 studs of any campfire a player built (player attribute `ByFire`; the map's own fires are decoration):
  - a **Sprained** limb heals at once, if it was not hit in the last `RECOVER_DELAY` 10 s, so a fire beside a boss does not undo every sprain of the fight;
  - a **Splinted** limb heals in `FIRE_SPLINT_TIME` 20 s instead of 60; time already served counts;
  - a **Broken** limb without a splint does not heal;
  - "Examine" works as with a lit lantern. The clues of a wild herb show within 16 studs of a fire too.

### Broken right arm and tools

A broken right arm takes the same x0.7 off a pickaxe's or an axe's blow (`Limbs.weaponMultiplier`, rounded) as off a weapon's. Swing speed, sweet spots and yield do not change.

### Remotes

| Remote | Direction | Payload | Server checks |
|---|---|---|---|
| `Crafting.Make` | to server | `string` recipe id | a known id, 2 per second; alive, every material in the bag, then room for the item or ground for the fire; then takes and gives without yielding |
| `Crafting.Made` | to client | `string` recipe id, `string` result | "made", "materials", "full" (the stack), "hub" or "ground" |

### Abuse

- The client names a recipe only. Costs, counts, place and time are the server's; a refused recipe takes nothing.
- One fire per player and nothing solid: fires cannot be spammed to block, trap or lag others.
- `ByFire` is written by the server from its own positions; a client that sets it for itself changes nothing on the server.

### Proving checks

1. Each recipe takes exactly its cost and gives one; one material short takes nothing and says what is missing; a full stack takes nothing.
2. Dead, unknown id, wrong type: nothing happens.
3. A fire is refused in the hub, on water, on a slope, over a drop and through a wall, and takes no Timber.
4. One fire per player; gone after 180 s and when the owner leaves.
5. By the fire: a sprain heals only after 10 s without a limb hit; a splint takes about 20 s; an unsplinted break stays; a second player at the same fire heals too.
6. By the fire with the lantern off: Examine works and a wild herb shows its clue.
7. A broken right arm: a tier 1 blow does 14 instead of 20.
8. The Bag card fits and works at phone size.
9. No errors in the server and client consoles.

## Falling rocks (#159, contract 2026-12-25)

Mining the deepest ore shakes the roof. Numbers and rules: `src/shared/Rockfall.luau`; what a rock does to a leg: `Limbs.SOURCES.Rockfall`. There is no luck in it: the same blow always brings the rock, so a miner can learn it.

- The blow that brings a **starglass** vein (`OreRock`, `Kind` "Starglass") down to half its health loosens one rock over the player nearest to the vein, within 24 studs. One rock for each time the vein is mined; a blow too weak to hurt the vein loosens none.
- **Warning, 2 s**: a rumble at the spot, dust from the roof and the golem's orange ring on the ground, full when the rock lands. The last blows on the vein take about as long, so staying to finish it is a gamble. A player with two broken legs can still get out (`Limbs.spec`).
- Whoever is within 5 studs of the spot when it lands hurts the leg that is already worse off, as a hard landing does: the first rock sprains a whole leg, the next breaks that sprained one, gear takes its share. It never takes HP and never breaks a whole leg in one hit.
- No roof within 120 studs overhead, or no ground under the player: no rock. A vein in the open is safe.
- The rock is looks only: it does not collide and is gone on landing. Reduced Motion drops the camera shake.
- Not built: unstable ledges.

| Remote | Direction | Payload | Server checks |
|---|---|---|---|
| `Rockfall.Warn` | to client, players within 150 studs | `Vector3` floor, `number` roof's height over it, `number` server time it lands | none: the client sends nothing |

### Abuse

- No remote asks for a rock or reports a hit. The server reads the vein's health, picks the spot and measures who is under it from its own positions, so ignoring the warning in a modified client changes nothing.
- A miner can bring a rock down on a friend who stands nearer to the vein. It costs a leg at most a sprain, everybody near sees and hears it for 2 s, and a vein gives one rock in 20 minutes.

### Proving checks

1. Under a roof: the blow to half health warns, and standing still sprains one leg with no HP lost; the next rock on that leg breaks it.
2. Stepping out of the ring in time: nothing.
3. No roof: no warning, no injury. Iron and amethyst: none either.
4. A vein mined to the end gives one rock; mined again after it came back, one more.
5. Dead, or 30 studs from the vein: untouched. Two players in the ring both hurt a leg.
6. Ring, dust and rock can be seen on a cave floor, at phone size too; all of it is gone after the landing.
7. No errors in the server and client consoles.

## Part breaks

Players can break the arms and legs of every enemy: the golem, the wardens, world-event bosses, wolves and skirmish knights. Numbers and rules: `src/shared/PartBreaks.luau`; server and client halves: `Systems/PartBreaks`.

- A weapon script calls `PartBreaks.hit(model, parts, amount, from)` right after `TakeDamage`. The blow also wears the nearest unbroken limb it touched; the enemy's health is unchanged by the limb. A limb has a share of max health: golem arm 5%, leg 7%; everything else arm 15%, leg 20%.
- State is on the model only, with no remote and nothing saved: `Part<Limb>` (1 whole, 0 broken, unset = 1) and `PartBrokeAt`. A body part names its limb in the `Limb` attribute. Dying and coming back, or a boss that went home and healed, makes it whole.
- Wolves and knights are one box to a weapon, so the limb comes from where the blow lands. A wolf's front legs count as its arms. A standing knight is hit in the legs unless the blow is high; with a leg down, its arms come first.

| Enemy | Any break | Arm | Leg |
|---|---|---|---|
| Golem | | falls off; weaker and shorter combo (right), longer tired after it (left) | on one knee for 6 s, open to Stagger damage; no stomp; slower; both legs: down for good |
| Warden, event boss | 2.5 s stun, the swipe it was winding up is lost | falls off; swipe x0.65, both x0.35 | leans, speed x0.65, both x0.4 |
| Wolf, knight | 2.5 s stagger, the blow it was winding up is lost | knight: falls off, blade x0.65, both x0.35 | limps, speed x0.65, both x0.4 |

A fallen arm is hidden and nothing hits it. The client shows the falling arm, a dark broken leg, dust, a sound, and a body figure on a boss's nameplate.

Abuse: clients send no part or damage for this; the server's own hit box decides both.

## Limb gear

A bracer for an arm or a greave for a leg takes a share of the damage done to that limb, never of the health damage, until its durability runs out. Numbers and rules: `src/shared/LimbGear.luau`; names: `Items`; server, toast and character look: `Systems/LimbGear`; slots: `Bag/LimbSlots`.

| Class | Takes | Durability | Repair, empty to full | Dropped by |
|---|---|---|---|---|
| Leather | 25% | 60 | 20 gold | wolves, skirmish knights |
| Iron | 40% | 120 | 60 gold | wardens, world-event bosses |
| Stone | 55% | 200 | 120 gold | the golem |

- **Getting it**: an enemy that falls with a broken arm leaves a bracer, with a broken leg a greave: to each player the boss pays, or to everyone alive within 60 studs of a wolf or knight. None while 2 of that piece are in the bag. It is an ordinary inventory item; fitted pieces are not in the inventory.
- **Wear**: durability falls by the damage the piece took. At 0 it protects nothing and shows without its bands, but is never lost. A limb that is already Broken does not wear it. Death keeps it on. Taking a piece off keeps its wear; putting one on picks the best of its kind in the bag.
- **Repair**: only while it is on, only in the hub, for gold in proportion to the wear (rounded up). The card shows the price this player pays (`ReputationConfig.shown`); while they are Wanted it shows none and says "No repairs while you are Wanted".
- **Server**: `absorb(player, limb, amount)` is called by `Limbs.hit`; `loot(player, enemy, class)` and `lootNear(enemy, class)` by the enemy systems when one falls. Save key `LimbGear`: `Worn` (limb to `{ id, left }`), `Used` (item id to the durabilities of pieces in the bag that are not full). Player attributes `Gear<Limb>`, `GearLeft<Limb>` and `GearUsed<id>` tell the client.
- **Remotes**: `LimbGear.Wear` (toServer, limb, item id or "" to take it off; 6 a second) and `LimbGear.Repair` (toServer, limb; 4 a second) are checked for a real limb and a known piece, then the server checks that it fits, is in the bag, the place and the gold. `LimbGear.Result` (toClient: "worn", "off", "repaired", "gold", "hub", "full") and `LimbGear.Found` (toClient, item id).
- **Abuse**: a client never sends a durability, a price or a drop. Known and accepted: dropping a used piece on the ground, looting a new one and then picking the old one up makes the old one count as full, which saves at most one repair.

## Field systems (#138, 2026-12-24)

Six systems for life outside the fight: mining, better casting (in "Fishing" above), a mount, breath and boats at sea, an aimed lantern, and people in town who remember what you do. They share these rules:

- **The server owns every number.** A client says what it wants; the server checks distance, state and rate, and decides damage, drops, oxygen, gold and bounty.
- **Effects are drawn by each client.** Chips, bubbles, streaks, rings and figures are never made on the server and never sent as instances. Effect parts have `CanCollide`, `CanTouch` and `CanQuery` off and come from a pool.
- **Animations are placeholders.** `Shared.AssetIds` holds one empty id for each motion. While an id is empty, the code moves the R6 joints itself (`Motor6D.Transform`, on every client, for every nearby character). Fill an id in and that animation plays instead.
- **Nothing here writes `WalkSpeed`,** which `HubSafeZone` and `Movement` own. The mount, the spin dash and the boat move with a `LinearVelocity` of their own.

## Gathering (#158, 2026-12-24)

Break ore and trees with a tool, pick herbs that may be poison, and forge better tools from what you find. It replaces the first mining contract (#138). Three systems, all jackon-jn's: `Gathering` (tool tiers, what a player has found, the hourly cap), `Mining` (every node broken with a tool: ore rocks and trees) and `Herbs`. Players dig no terrain: nodes stand still, break and come back.

### Numbers and where they live

- `Shared.GatheringConfig`: the tool tiers and the hourly cap.

| Tier | Name | Damage | Cost | Gold | Forge value to reach |
|---|---|---|---|---|---|
| 1 | Worn | 20 | free, everyone starts here | | |
| 2 | Iron | 28 | 12 Iron Ore, 10 Timber | 150 | 20 (Uncommon) |
| 3 | Amethyst | 40 | 8 Amethyst, 12 Heartwood | 600 | 50 (Rare) |

  The pickaxe and the axe are raised one by one. No durability.
- `Shared.MiningConfig`: swing time, ranges, the sweet spot, the six kinds of node, where the ore rocks stand and which tree models are which kind (`TREES`). `tier` is the lowest tool tier that can hurt the node.

| Kind | Tool | Tier | Health | Gives | Back after |
|---|---|---|---|---|---|
| Iron | Pickaxe | 1 | 100 | 1 to 2 Iron Ore | 2 min |
| Amethyst | Pickaxe | 2 | 160 | 1 Amethyst | 3 min |
| Starglass | Pickaxe | 3 | 240 | 1 Starglass | 4 min |
| Greenwood (pines, young oaks, autumn trees) | Axe | 1 | 100 | 2 to 3 Timber | 4 min |
| Elderwood (gnarled oaks, golden maples) | Axe | 2 | 160 | 2 Heartwood | 8 min |
| Blackwood (dead and charred trees) | Axe | 3 | 240 | 1 to 2 Blackwood | 15 min |

- `Shared.HerbData`: eight plants in four look-alike pairs, the patches they grow in, the poison share (35%), the regrow time (4 min) and the Collections tips.

| Herb | Poison twin | Where | How to tell them apart (never colour alone) |
|---|---|---|---|
| Wild Herb | Widowleaf | meadows | smooth paired leaves, plain stem / notched leaves, spotted stem |
| Moonpetal | Palebane | Noctis, night side | five open petals held up / four petals that hang down |
| Emberroot | Cinderthorn | Draconic ash | round bare root / root with thorns |
| Glowcap | Rotcap | caves | domed cap, spores rise / sunken cap, spores fall |

- Poison: about 35% of maximum health over 15 seconds (it takes 50%, and Roblox's own healing gives 15% back) and 20% slower. It stops at 1 health, so it never kills by itself. A Healing Draught ends it. Losing health to it counts as damage for travel, so waystones and Return wait until it is over. The slow and a drink's speed share the attribute `SpeedBuff`, so the later one wins.
- The last blow on an ore rock breaks it into 4 to 6 chunks of its colour that drop, roll and fade within 1.5 s: client only, no collisions, at most 12 alive, none on the Performance quality tier (dust only). Trees are unchanged.
- Hourly cap: gathered goods worth `MAX_GOLD_AN_HOUR` (1,500, the same as fishing) in a rolling hour, per player, for ore, wood and herbs together. Trees are endless, so the supply cannot be the limit. Over the cap a node still breaks but gives nothing, a herb stays standing, and the toast says when there is room again. The last find before the cap may go past it. Kept by UserId in server memory, like the forge's: another server starts at zero.

### Tags and attributes

| Tag | On | Attributes | Read by |
|---|---|---|---|
| `OreRock` | Model the Mining server makes, `PrimaryPart` = the rock | `Kind`, `Health`, `MaxHealth`, `Sweet`, `Mutation`; server writes all | Mining (client) |
| `ChopTree` | a tree Model of the open world, pivot at the foot of the trunk | `Kind`, `Radius` (trunk, studs) from the world builder; `Health` (none = whole, 0 = felled) and `Sweet`, server writes | Mining (both) |
| `HerbPlant` | Model the Herbs server makes | `Species` (a `HerbData.SPECIES` id), `Mutation`; server writes | Herbs (client) |

Player attributes, server writes: `PickaxeTier`, `AxeTier` (1 to 3), `PoisonedUntil` (server time, none when well). Character attribute, server writes: `MineSwingAt` (server time of the last swing; other clients pose the swing from it).

### Remotes

| Remote | Way | Payload | Server checks |
|---|---|---|---|
| `Mining.Swing` | toServer | none | alive, pickaxe or axe in hand, 0.5 s since the last swing. The server picks the node itself when the blow lands (`HIT_AT`, 0.25 s in): the nearest standing one of that tool within 14 studs of its surface. It does not check facing: the client turns the player to the node with the swing, and the server sees that turn 0.24 to 0.4 s later (measured 2026-12-25) |
| `Mining.Struck` | toAll | node, point, result ("hit", "critical" or "hard"), the striker's UserId | |
| `Gathering.Got` | toClient | item id, amount, note ("", "new", "full" or "rest"; with "rest" the amount is the minutes until it gives again) | |
| `Herbs.Examine` | toServer | item id of an unidentified herb | known id, one a second, one in the Bag, lantern lit (`IsLightOn`) or beside a campfire (`ByFire`) |
| `Herbs.Known` | toClient | species id, how ("lantern" or "taste") | |
| `Forge.Tooled` | toAll | anvil, `{ name, userId, tool, tier }` | |

`Forge.Begin` gains `tool: string?` in its info. Herbs are picked with a ProximityPrompt (0.4 s hold), which works with mouse, touch and gamepad; the server checks distance and that the plant still stands.

### Save

| Key | Fields | Owner |
|---|---|---|
| `Gathering` | `Pickaxe`, `Axe` (tier numbers), `Found` (item id to true) | `Gathering` server |
| `Herbs` | `Known` (species id to true) | `Herbs` server |

### Rules: ore and trees

- **Sweet spot.** After the first blow a glowing mark stands on one side of the node (`Sweet`, an angle around it that the server picks). Strike while standing within 29 degrees of it: double damage, `CRITICAL!`, and the mark jumps 50 to 80 degrees to one side. Two critical blows on one node, whoever strikes them, add 1 to the yield of everyone it pays: people working together share the one mark. There is no random critical any more. The server measures the angle from where it sees the character, so there is no aim to fake. A side with a wall in front of it is not picked: the server also tries twice the jump, and with no open side the mark goes to where the striker stands. After three plain blows the mark moves close to whoever is striking.
- **Tier.** A tool below the node's tier does no damage: a dull ring, and the bar names the tool it needs.
- Everyone who dealt at least a tenth of a node's health gets their own roll when it breaks. Damage is forgotten when the player leaves or the node comes back. A broken rock leaves its small lumps, a felled tree its stump. A rock that comes back where somebody stands lifts them onto its top, so nobody can hold a spot empty; a tree waits until they step away.
- **Trees are the ones already on the map.** The server only changes attributes on them. Each client hides a felled tree, turns off its collision, tips a copy over and leaves a stump, so the foliage clusters stay SLIM.
- **Rare variants.** When an ore rock or a herb comes back at night or in rain, storm, fog or starfall, `Mutations.roll` may make it Moonlit, Storm-touched and so on: it glows in that colour and gives three times as much. Horror Night joins later as one more condition of `WorldClock.conditions()` and one row in `Mutations.LIST`.

### Rules: herbs

- A plant is rolled each time it grows, at a new place in its patch, so its spot tells nothing.
- **Reading a plant.** Leaves, petals, root and stem always show. The veins, the spores and a faint sound show within 16 studs of a player with a lit lantern or of a campfire.
- **Unidentified.** Until a player knows the species, it goes into the Bag as "Unidentified Herb" (one item id per species, `Raw<id>`, whose text gives the clue seen on the plant). It sells for 1.
- **Identify** in the Bag: "Examine" with the lantern lit or beside a campfire is safe; "Eat" always works, and heals a little or poisons. Both name the species, turn every one of them in the Bag into the real item and add its tip to Collections. From then on it is picked by name. Named herbs are ingredients and cannot be eaten.
- Unidentified herbs never fill a quick slot by themselves.
- Poison herbs carry `poison = true` in `HerbData` for later weapon coatings.

### Caves

- Two places to mine, three levels each, from the table `Shared.CaveLayout`: **Whisperdeep Cave**, a natural cave whose mouth is in the cliff west of the hub mountain (-292, -790), and the abandoned **Sablevein Mine** in the ridge above Riverbend (128, 1604). `tools/world/MapBuilder/WorldCaves.luau` carves both from that table; running it again gives the same place.
- Deeper is rarer: iron only on level 1, amethyst from level 2 down, starglass only on level 3. In the open land iron stands along the Pilgrim Road and in the hills round the hub, 11 amethyst rocks stand in the far hills and 6 starglass rocks near the land's edge (`MiningConfig.SPOTS`). One iron rock stands outside each mouth. Glowcaps and rotcaps grow on the two lower levels of both, so a poison look-alike is met where the lantern is needed.
- The daylight goes over the first 60 studs from the mouth (`CaveLayout.gloomAt`). Inside it is dim but never black, and a lit lantern shines at full strength there at any hour. No cloud light or god rays reach inside. Each place has its own sound bed (`Soundscape`, `REALM_BEDS`), as loud as the place is dark: a low hollow rumble in the cave, creaking wood in the mine.
- Each level has its own colour of light and one landmark (`CaveLayout` `landmarks`), clear of the ore and the ways in. Whisperdeep: a moss chimney whose moss and faint shaft glow by themselves, the same by day and night (the roof is not open); a giant mushroom; a still pool with violet crystals. Sablevein: an ore cart on the rails under a lamp; a collapsed gallery of broken timbers; cold blue crystals in a natural vault, taller and rougher than the cut rooms above. The cave's wide teal-capped mushrooms are decor, not the harvestable Glowcaps.
- At the foot of every tunnel that climbs away from a room, a warm lamp on a post stands beside the way: warm light down there means the way out. The mine's first tunnel is level and has its lanterns instead. The mine's timber lanterns hang on level 1 only. The cave's mouth is a black arch of rock. At most 8 lights stand in or beside any room, counting the ore's glow and 2 for a player's lantern but not the small glow of a rare variant.
- Both are map zones of the underground layer and landmarks of the overworld map. A landmark is written down when its own zone is found, not the land round it. Inside, the world map opens on the underground layer and no fog is uncovered on the land above. The cave lies inside the Dawn Meadow's safe zone; the mine does not.
- Two tall braziers, a low light that reaches the ground before them, and a sign with the place's name stand at each mouth. A player whose lantern is unlit is told about it in the first dark place of a session, and the Return button shows everywhere inside, from where the daylight of the mouth starts to fade.
- The first time in a session that a rock or tree is too hard, a toast names what the next tool upgrade costs.
- Every way down is a ramp a player can walk back up, and no drop inside is high enough to injure a leg. The rock over a mouth is a cliff like any other.

### Rules: forging a tool

- Hold the pickaxe or the axe and use the anvil: the Forge prompt becomes "Upgrade" with the tier and its cost. The strikes are the forge's own (gain, heat, shatter).
- Materials and gold are checked at the start and taken only at the end, all or nothing, in one step with the new tier. Reaching the tier's forge value finishes it at once. Stopping early costs nothing and changes nothing. A shatter costs a quarter of each material, rounded up, and no gold.
- A tool forge leaves the blade side alone: no blade, hourly keep, pity, altar charge, mutation or Finest entry.

### First errands: wood, ore, a tool (2026-12-25, #181)

Nothing in the hub told a new player that wood and ore can be gathered. The user's answer: quest steps early on, and the forge and the merchant on the map from the start.

- The story quest (`src/shared/StoryQuest.luau`) goes on after the rune stag with three steps, in this order: **Cut your first timber** (75 gold), **Mine iron ore** (75 gold), **Forge an Iron tool** (100 gold). The two gathering goals are read from the first tool upgrade's cost in `GatheringConfig.TIERS`, so finishing them pays for the tool in materials.
- The server decides: a gathering step is done when the player owns that much of the material, wherever it came from, and all three are done at once for a player whose pickaxe or axe is already above Worn. It checks on load and whenever the inventory changes (`Inventory.onChanged`). There is no new remote.
- Saves: the key and its shape stay (`step` is now 1..8). A player who had finished the four old steps gets the new ones at their next join. Step 5 meant "all done" before, so the schema version goes up: an older server would cut a finished 8 back to 5 and the steps would pay again.
- While the new steps are open they lead: the tracker card and the objective key show them in place of the chapter card, also for a player who is already past chapter 1.
- Each finished step is a story entry in the Memory Book, worth 2 Memory Shards like the older ones.
- Abuse: each step pays once per account. Materials handed over by a friend count, which is worth 250 gold at most, once per account.
- Chapter 1 still asks for the first four story entries, so a finished chapter stays finished.
- The light, the tracker and the Memory Book's Quests tab show the steps and the count like the older ones.

### Collections

The Journal gets "Ores and wood" and "Herbs and poisons", read from the two save keys. A found entry shows its name, and pressing it shows its tip. An unfound herb shows "?" and gives nothing away. Unfound ore and wood say "Where to look?", and pressing one shows its tip without its name.

### Screens (clients `Gathering`, `Mining`, `Herbs`)

- Hold to keep swinging (mouse, touch on the world, gamepad R2); the character turns to the node. Within 40 studs the nearest node of the tool in hand (rocks when it is not the axe) shows its name and a thin ember health bar, above the node or, on a phone, in the right end of the top strip (the HUD covers the middle of a phone screen). With another tool or none in hand the bar of a vein says "Equip your Pickaxe"; with the axe that needs the vein in reach and no tree.
- While both tools are still Worn, the first plain blow of a session says what the glowing mark is for.
- A blow flashes the node white (not the one that breaks it) and throws chips and dust; a critical blow flashes warm, throws more, shows a large `CRITICAL!` (on a phone also under the bar in the top strip) and shakes the camera a little. The striker's own swing halts for 0.06 s. Reduced Motion drops the shake and the halt.
- Poison: a dark violet edge that pulses, and the seconds left in the combat HUD's status row.

### Abuse

- No remote names a node, damage, amount, tier or position. A script that swings without pause does so at the speed of a held button, and the hourly cap holds for it too.
- A modified client can read a plant's species. It gains nothing but not being poisoned.
- The server ignores a pick from outside the prompt's distance, a second pick of the same plant, an examine without a lit lantern or a campfire, and a tool forge whose materials are gone at the end.

## Mount (#138, #184, #192, #221)

A mount carries its rider across the world. Each one is a row of data; how it moves is one client file per kind: `Land` and `Water` today, `Air` with its own stage of #184. The rune stag is earned at the stable (Player attribute `MountUnlocked`, step 4 of the story). The horse is bought there for 500 gold and comes with four coats: black, white, brown and zebra. The shark, the first sea mount, comes with the sea chest in the Marginalia (`SeaLayout.SHARK_CHEST`): opening it, now or in an older save, sets Player attribute `SharkUnlocked`.

### Numbers and where they live

`Shared.MountConfig`: `MOUNTS`, one row per mount (kind, what unlocks it, trot, gallop, turning, jump, seat height, sounds, skins), and what every mount shares (the slope it climbs, ranges, the wait). The stag trots at 30 and gallops at 52; the horse trots at 30, gallops at 55 and turns wider at a gallop. `Shared.MountGuard`: how the server judges a ride.

A new mount of a kind that exists is one row in `MOUNTS` and a look for each of its skins: an `Ecosystem.LOOK` recipe, which an EcoKit model of the same name replaces, or a `coat`, a picture on the one skinned horse mesh (`art/mounts/horse.py` makes the mesh, the pictures and `Shared.HorseBones`; `Systems/Mount/Horse` poses its bones on each client). A new coat is one picture and one row. No land mount reaches the surfing sword's 58 (spec); a sea mount may pass it, because it leaves the water only in a leap. The shark swims at 40 and races at 78. `Shared.WaterDepth` says for client and server alike where there is water.

### Remotes

| Remote | Way | Payload | Server checks |
|---|---|---|---|
| `Mount.Call` | toServer | none | owns a mount (the row's unlock attribute, or `Mounts.owned`), alive, not surfing, seated or ragdolled, nor swimming for a land mount, 3 s since the last call, 10 s after a mount was taken away. Calls the selected mount to the player's side, or sends away one that waits within 16 studs. In or on water at least 4 studs deep it calls the sea mount the player owns, and nothing without one |
| `Mount.Ride` | toServer | boolean | true: the player's own mount is called and within 16 studs, and the checks above. false: always |
| `Mount.Rear` | toServer | none | riding a land mount, and 2.5 s since the last rear. Stamps Player attribute `MountRear` with the server time, which the other clients play |
| `Mount.Buy` | toServer | mount id | the mount exists, has a price and is not owned; not riding; within 24 studs of a `MountStable` part; the gold is there. Takes the gold once, then adds the mount, chooses it and saves it |
| `Mount.Choose` | toServer | mount id, skin id | the mount is owned and has that skin; not riding; within 24 studs of a `MountStable` part |
| `Mount.Stable` | toClient | what the player owns, a line to show, whether to open the window | |

### Saved data

`Mounts` = `{ owned: {[id]: true}, selected: id, skins: {[id]: skin} }`, written only by the Mount server. `selected` is a land mount; the sea mount is the one the player owns (a choice between several comes with the second one). An id or skin that no longer exists falls back to an owned mount and to the row's own default skin.

### Rules

- `Y` calls the mount to the player's side; a prompt only its owner sees ("Ride", T) mounts. It waits 60 s, or until its owner is 120 studs away.
- While riding, Player attribute `Riding` is true. `MountId` and `MountSkin` say on what and, on foot, what a call would bring (absent while the player owns no mount). `SeaMount` says what a call at sea would bring. The server writes all three, `Riding` last. Every client draws that mount under the player, hung from the rider's root by a `Motor6D`, and seats the figure. Systems that only care whether someone rides read `Riding` alone.
- While riding: Shift gallops, Space jumps, E rears (land mounts, on the ground, standing still for 1.4 s), holding R looks back, Q or Y gets off. Abilities are off while riding, on the client and the server, so Q, E and R are free then; on foot they are ability keys again.
- The stable has one prompt per player: the story's "Claim rune stag" while step 4 waits for it, else "Mounts", which opens the window.
- Hoofbeats follow the feet and take the floor's own step sounds. A mount more than 150 studs from the camera has no dust, sound or leg movement; past 350 it is not drawn.
- Death, a knockdown, deep water, a teleport or a drawn weapon's blow ends the ride. One ride at a time: nobody gets on while surfing, and starting to surf ends the ride.
- Allowed in the hub: it is no faster than sprinting there feels, and it has no weapon.
- Abuse: position is the client's, so four times a second the server compares it with the mount's own row. Ground covered may not outrun the gallop (15% slack, and up to 2 s of it saved up for a network stall), and a land mount may not be higher above its last footing than its jump, or the crest of the steepest ground it climbs, can throw it; the realms' lifts and the wind columns count as footing. A rider who breaks either is put back where they last were in order, and that is a strike; at the third the mount is taken away for 10 s. 30 s of riding in order clear the strikes; getting off and on does not. A jump too far to be a stall is a teleport and only ends the ride; within 30 s of being put back it costs the 10 s too. Not caught: gliding level through the air, stepping up onto a roof (it is ground), a Blink of up to 60 studs, and anything done on foot. Riding adds no damage, drop or reward.

### Water mounts

- **Surface.** The shark's back stands out of the water and its rider with it. Shift races. Space leaps (about 12 studs high). It bobs a little when it stands still.
- **Dive.** Holding `C` (gamepad X, on touch the "Dive" button) goes down at 34 studs a second, and holding Space goes up. With neither held it keeps its depth. Reaching the surface with Space held is a breach: it leaps as from the surface. It stays 3 studs over the floor, and rock, islands and wrecks stop it.
- **Depth is the diver's risk.** The rider's 60 s of breath count under water as a swimmer's do. On the surface sea monsters leave the rider alone, as they leave a boat; a diver is bitten.
- **Shallows.** Where less than 4 studs of water are ahead or under it, the ride ends and the rider is let off at walking speed ("Too shallow for the shark"). At the world's edge it stops, as the surfing page does.
- **Getting off at sea** leaves the shark waiting beside the rider: on the surface, also from a leap, or at the diver's depth from a dive, where the diver can reach it. Where there is no deep water it does not wait.
- **Abuse.** The server judges the race speed and the leap as for a land mount, with water as the footing. In water there is no height limit but the surface. Out of the water for more than 2 s ends the ride, so a shark cannot be ridden over land or held in the air. Breath and monsters judge the position, not the ride.
- **Look.** Every client draws the shark, its tail beat by its speed, its foam wake at the surface, a splash where it goes in or out, and a trail of bubbles under water. The distances of the land mounts apply: past 150 studs no effects or motion, past 350 not drawn.

### Screens (client `Mount`)

- The stable's window: a row per mount with its coats (owned, the chosen one in gold), its price, or how it is earned, and the player's gold.
- On touch, a button with the mount's name in the touch row calls it and reads "Ride" while it waits; it then gets on.
- A key bar at the bottom centre while riding; on touch, three buttons in the touch row, where Dash, Surf and the mount's button stand on foot: gallop (tap on, tap off), look back (held) and get off, and a fourth on the skill arc, where the hidden ability circles stand on foot: rear. Roblox's jump button jumps. A sea mount has "Dive" (held) where rear stands, its keys read race, leap, dive, look back and get off, and in deep water the call button carries the shark's name. Wind streaks from 85% of full speed, and one shock ring when the mount reaches it; neither with reduced motion. The camera widens a little at a gallop.

## Ocean swim (#138)

Breath, a spin dash, current rings and small boats, in one system. The light of the deep stays in `Underwater`.

### Numbers and where they live

`Shared.SwimConfig`: 60 s of air, back from empty to full in 8 s, 4% of full health a second without air; the dash; the ring runs; the skiffs' speed and moorings; one wave formula.

### Remotes

| Remote | Way | Payload | Server checks |
|---|---|---|---|
| `Swim.Dash` | toServer | none | alive, in water; at most one a second. Only passes the look of it on |
| `Swim.Dashed` | toAll | player | |

### Rules

- The server measures breath twice a second for players in the sea, from the head against the surface at `SeaLayout.SEA_Y`, and writes Player attribute `Oxygen` (seconds; nil when full). At zero it damages the player. The sea here is the south sea and the water past the west coast (x below -`WorldLayout.PLAY_HALF`), the two waters with skiffs; the strips past the north and east coasts have no breath yet. Lakes, rivers and the pond are shallow and have no breath.
- Leaving the water or dying fills the air again.
- Space twice under water: a spin dash along the camera's look, head first, 1.2 s apart. With the head above water the first Space already leaps out, so there is no dash from there. A dash or a ring that ends near the surface pointing up leaps out of the water.
- Rings push only the swimmer who touches one, on their own client.
- Skiffs are server parts, one for each `SwimConfig.MOORINGS` row: three on the south sea and two on the west coast, at the Ember Landing and off the old pier by the Mossmouth. They sail the south sea and, as a water of its own, the lane along the west coast (`SwimConfig.sails`, checked by the server once a second). The driver's client owns the hull and moves it; each empties back to its mooring after 45 s. They never leave the sea; a hull that is lost altogether is replaced after the same time. At the helm the surfboard's and the dash's keys and touch buttons do nothing.
- Abuse: `Oxygen` is written only by the server from its own copy of the player's position. The dash and rings change only movement the client already owns.

### Screens (client `OceanSwim`)

- A thin upright bar beside the figure, from pale blue to amber to ember, only below 59.5 s. Under 15 s the screen's edge darkens to wax red and the heart beats. Trails at hands and feet on a dash, bubbles from the head, a splash on entering and leaping.

## Lantern aim (#138)

The lantern's beam follows the look: along the camera in first person, toward the cursor or the middle of the screen in third, eased and swaying a little (still with reduced motion). Other players' beams point the way they face and go dark past a set distance. The server part, the `L` key and `Lantern.Set` are unchanged.

## Reputation (#138)

- `Shared.ReputationConfig`: a score from -100 to 500 and a bounty of 0 to 500 gold.
- A blow against a townsperson or guard: bounty +25, score -5, counted at most once a second. From 50 gold guards give chase. Below that, three quiet minutes clear it.
- A rescue: score +10 and 40 gold, paid at most once every 3 minutes. From 100 guards salute and people greet a hero.
- **Debt.** A fine that cannot be paid: the Watch takes the gold there is and the rest becomes debt, at most 500. Paid off at a guard (T in the guard's dialogue box), or worked off: -50 for a traveller led home, -25 for a board request handed in. While in debt village people will not talk and guards keep an eye on the player.
- Save key `Reputation`: `score`, `bounty`, `debt` (missing or broken reads as 0, `ReputationConfig.debt`). Both are saved, so leaving the game clears neither.
- Published as Player attributes `Reputation` (score), `Bounty` and `Debt`, written only by the server.
**Prices.** `ReputationConfig.price` is the one rule for a gold price: Hero -10%, Shady +15% (beastfolk sellers +30%, dwarves will not serve), Wanted is turned away except by a healer, debt +25% on top; whole gold, at least 1. It covers the anvil upgrade, limb gear repair, the first-aid kit (healer) and island building pieces. It never covers Robux, bloodline rerolls, the horse, or a sale between two players. Server (`Reputation.price`) and client (`ReputationConfig.shown`) read the same attributes, so the button and the bill are one number.

## Civilians and guards (#138)

### Numbers and where they live

`Shared.CivilianConfig`: ten townspeople, the corners and paths they walk, four guards and their posts, three lost travellers outside the walls, every line they say.

### Remotes

| Remote | Way | Payload | Server checks |
|---|---|---|---|
| `Civilians.Ask` | toServer | id, action | known id; action is `Follow`, `Carry` or `Stay`; a lost traveller within 16 studs who is free or already this player's; one at a time; alive |
| `Civilians.PayFine` | toServer | none | a guard within 16 studs; a bounty and gold for all of it, or else a debt and any gold |
| `Civilians.News` | toClient | kind, amount | `Warned`, `Wanted`, `Arrested`, `Paid`, `Rescued`, `Bought`, `Short`, `Full`, `NoSale` |

### Rules

- **Townspeople** walk from corner to corner and stop to talk. They stay while whoever spoke to them is close, for a minute at most, so the dialogue box does not close in the middle of a line. Struck, they run for eight seconds. They cannot be hurt. They keep a day: at their door from 6, at work or on the streets from 8, round the plaza 11:30 to 13:30, the plaza or a stall from 17, indoors from 22 behind the five house doors on the west street (`CivilianConfig.HOMES`). Rain or snow leaves only those at a stall out; a storm, an eclipse or a boss within 400 studs of the altar sends everyone in.
- **Guards** stand at their posts. They chase only a player with a bounty of 50 or more, in sight within 80 studs and inside the hub, and turn back 130 studs from their post. They never act on what one player does to another.
- **Take-down** at 6 studs, after a shout of "Halt!": the server holds the player on their knees for 2.5 seconds, leads them to the nearest guard post and takes the bounty (what gold is missing becomes debt). No item is taken. Never from the air or water, off a mount faster than 16 studs a second, or within 150 studs of a boss. Dying or leaving while held keeps the bounty. Only the striker is chased. Guards leave alone a player who sits, surfs, travels by waystone, hangs on a vine, is held still, has a spawn shield or is still in the opening scene (a player who has struck someone this session no longer counts as in it: only their own client says the scene is over), and nobody is arrested again for 5 seconds. Someone held by an arrest cannot travel by waystone.
- A guard that gets nowhere for 2 seconds searches a new path; still stuck, it is put back at its post once nobody can see it or the post.
- **Witnesses.** People within 35 studs with a clear line see a blow. After a moment each does one of four things (stand and look, back off, run home, call a guard), by race and person (`Shared.Races`), and for 10 minutes on this server will not talk to that player (model attribute `Wary<userId>`).
- A take-down is drawn on every client from the player attribute `Kneeling`; the server never reads it.
- **Lost travellers** follow the player who asks them, or are carried. Inside the hub they are home: the rescue is paid and another waits there after five minutes. Left behind, they go back after 90 s.
- Movement is the Ecosystem's: the server writes where someone left from, where they go and when; each client draws the R6 figure along that line and only near the camera.
- A `Civilian` model can be struck by every weapon (`Weapons.targetOf`), but an invisible ForceField stops the damage. Ember Bolt flies through anyone with a ForceField, so spells never count as a blow here. `PartBreaks.hit` tells the Civilians server who struck.
- Abuse: the client names only a person and an action. Rescue pay is limited per player and by the travellers' own return. A blow counts only from the server's own hit check.

### Screens (client `Civilians`)

- `Dialogue` for talk, asking and the fine. Speech bubbles near the camera. While someone follows or is carried, a row of its own (`CivilianRow`) says where to bring them. A small wax-red seal with the bounty shows while there is one.

### Village people

Six people in each of the four villages of `Shared.Villages` (server `Civilians/Village`), plus guards at its two
guard spots who behave as the town guards do there. By the village's hours: asleep indoors (not drawn), at the door
until work, work spot, the meeting place 11:30 to 13:30, work, and from 17:00 the meeting place or a stall. In rain only
those at a stall stay out; a storm, an eclipse or a boss within 400 studs of the centre sends everyone home. A village
is simulated only while a player is within 350 studs; else its people are put where the hour says when someone comes.
Walks are straight, with a path search only when the line is blocked (at most one a tick). Their models carry `Race`,
`Village` and `Role = "Villager"`; `State = "Gone"` means indoors.

Spoken to, a villager says a line of their people (`src/shared/VillagerLines.luau`, at least 40 each, 90 characters at most) that fits the hour, the sky, a boss near, company, the player's name in town, being new, and what the player did last this visit (player attributes `Deed` and `DeedName`, written by the server). No line is said to the same player twice within five minutes; when nothing fresh fits they only say "...". A boss comes first, then the deed, then, for a Hero, the welcome lines; a Shady or Wanted name hears only the cold ones.

**Meeting spot.** Each village has one thing at its meeting spot, one of three (`shared/MeetingThings`), another one
each morning. T shows a line about it. No reward, no remote: the server builds it and the client shows the line.

**Village keepers.** One keeper stands at the first stall of each village. A held T buys the apothecary's first-aid kit (a splint and a bandage) at `Reputation.price` for that village's people, so beastfolk charge a shady name more and dwarves refuse it. The prompt shows the price. The server checks that the buyer is alive, near (16 studs), not wanted and has not struck this keeper, half a second between purchases, room in the bag and gold, and answers with `Civilians.News` `Bought`, `Short`, `Full` or `NoSale` and the gold. Keepers keep no hours. Code: `Systems/Civilians/Keepers.luau`.

**Hill road.** Two people in `Townsfolk.PASSERSBY` (a traveller on the road, a stallkeeper in the hub market) only talk: each `T` says their next line through `Townsfolk.Talk(id, "chat", n)`. They stand on `NPC_Anchor` parts with `Giver` `hilltraveller` and `stallkeeper`, and the signpost is a `Readable` part with `Page` `HillSignpost`; the map places all three.

## Body gear

A helm and a chest piece add to max health; a charm gives one small bonus outside combat. Health and not damage reduction: a reduction would touch every enemy attack and overlap the combat system. Numbers and rules: `src/shared/BodyGear.luau`; names: `Items` (kind `Gear`); server and character look: `Systems/BodyGear`; toast: client `Systems/BodyGear`; slots: `Bag/LimbSlots`.

| Class | Head | Chest | Accessory | Chance | Dropped by |
|---|---|---|---|---|---|
| Leather | Leather Cap, +5 max health | Leather Vest, +10 | Angler's Charm, fishing luck x1.1 | 12% | wolves, skirmish knights |
| Iron | Iron Helm, +10 | Iron Cuirass, +20 | Coin Charm, +5% gold from enemies | 35% | wardens, world-event bosses |
| Stone | Stone Helm, +15 | Stone Cuirass, +30 | none | 50% | the golem |

- **Getting it**: the same enemies and the same players as limb gear, but no limb has to be broken. One roll per player and fallen enemy; a hit gives one piece of that class the player neither carries nor wears, none when they have them all.
- **Wear**: it never wears out and is never lost, on death either. A worn piece is not in the inventory; taking it off puts it back. It cannot be sold, to a merchant or on an island counter (`PlayerIsland.ShopList` refuses kind `Gear`). Helm and chest piece show on the character, the charm does not.
- **Health**: `Bloodline` adds the player attribute `BodyGearHealth` to max health. A hurt player keeps the same share of it, so changing pieces never heals, and is not damage either: travel and splints watch the share, not the number.
- **Gold**: the charm's 5% counts for gold from enemies and what they drop, not for chests, sales, quests or refunds. Fractions are carried to the next payment. A full wallet loses only the extra share. A drop's label shows the amount before the charm.
- **Server**: `loot(player, class)` is called by `LimbGear.loot`; `winGold(player, amount)` replaces `Inventory.addGold` where enemies pay; `Fishing` multiplies its luck by `luck(player)`. Save key `BodyGear`: `Worn` (slot to item id). Player attributes `GearHead`, `GearChest`, `GearAccessory` and `BodyGearHealth` tell the client.
- **Remotes**: `BodyGear.Wear` (toServer, slot, item id or "" to take it off; 6 a second) is checked for a real slot and a piece that fits it, then the server takes the piece out of the bag or refuses. `BodyGear.Result` (toClient: "worn", "off", "full") and `BodyGear.Found` (toClient, item id).
- **Abuse**: a client never sends a stat, an amount or a drop. Swapping charms before a payment is allowed: only what is worn at that moment counts. So is drinking a potion with the gear off, which makes a flat heal a larger share (at most 45 max health's worth): both pieces have to come off and go on again for each potion.

## Skill tree (2026-12-27)

Owner: jackon-jn; the lines in combat that read it: omivie. Four branches (parry, dodge, ailment, mana) of six runes, at most 12 taken. A rune changes what an action does; one rune per branch is a plain number, with a low cap. Everything together makes a player at most 3 times as strong. Weapons and the four abilities stay free to change.

- **Data**: `Shared.SkillTree` holds the runes, their numbers (`POWER`, which the texts print), the shape of a branch, the points and every rule the server and the screen share. In a branch the root (1) opens 2 and 3, 2 opens 4, 3 opens 5, and either 4 or 5 opens 6.
- **Points**: the game has no levels. One point for each line of `MILESTONES`: places found (3, 6, 10, 15, 20), the first story chapter, the whole story quest, four realms, and the first fall of five bosses. That is 16 lines for 12 points, so nobody needs all of them. They are counted from the Memory Book entries at each request and never saved: an entry is written once in a player's life, and an old save has its points at once.
- **Save key** `SkillTree`: `taken` (rune ids in the order they were taken) and `freeUsed`. On each load the list is repaired (`SkillTree.clean`): an unknown or repeated id, a rune no line leads to and everything past the twelfth go, nothing else changes, and the point is free again.

### Server

- `Systems/SkillTree`: `SkillTree.has(player, id)` is all that combat needs. Player attributes for the screen: `SkillNodes` (taken ids, comma separated; nil until the save is loaded), `SkillResetFree`, `InFight` (true for 8 s after any blow given or taken).
- A reset gives every point back. The first is free, each one after it costs 100 gold, taken with `Inventory.spendGold` in the same step that empties the tree, with no wait in between.

### Combat

`Systems/SkillTree/Effects` applies every rune on the server with the numbers of `POWER`; the dodge and Spread decisions are pure, in `Shared.SkillEffects`, what a dash is in `Shared.JustDodge`, both with a spec. Combat only offers the places to listen:

- `Harm.onParry(fn)`: after every parry, with the damage it stopped. `Harm.parryWindow(target)`: extra seconds of parry window (Patient Hand). `Status.onReaction(target, by, older)`: after two ailments met.
- **Dodge.** A dash is the client's own move, so the server knows one by its speed along the ground (`MovementConfig.DASH_SEEN`; the fastest boosted sprint stays under it). Riding, surfing, a stun and a push do not count, nor does the speed that is left after them: only a body that was slow again can start a dash. The client moves its own body, so the server sees a push's speed up to 0.4 s (`JustDodge.SEEN_AFTER`, 0.31 to 0.36 s measured in Studio, a live server not yet) plus the ping after the push itself, often when it is already gone: until then speed counts as the push's. A push slower than a dash cannot look like one and changes nothing. A weapon or ability blow up to 0.1 s after the last fast frame (0.25 s with Long Step) is dodged, once in 3 s; the other dodge runes act on such a blow.
- **Late dodge.** The server sees a dash only that much later, so often after the blow. When it sees a dash start at most 0.4 s plus the player's ping (`Player:GetNetworkPing()`, measured by the server, at most 0.2 s of it) after a blow that landed, the 35% come back and the other dodge runes act then. The same 3 s, never over full health, never for the dead.
- Every dodge adds 1 to the character attribute `Dodge`, which only the client's cue reads.
- **Mirror** throws the blow back as a tick, so it cannot be parried back and Slow Poison does not raise it over its cap. Between two players `Pvp.SHARE` counts once, not twice.
- **Stagger** leaves a foe alone for 6 s after it slowed it, whoever parries.
- **Spread** goes to the nearest foe that is no player, unless the felled foe was a player itself.
- Player attribute `StaminaGiven`: a total the server counts up. Stamina lives on the client, so `Movement` adds what is new of it, up to `STAMINA_MAX`.

### Client

- `Systems/SkillTree` draws the **Runes** ribbon of the Memory Book: a night sky with a constellation per branch. A thin outline = cannot be taken (no line leads there yet, or all 12 runes are carried), a dark disc with a light rim = can be reached, a gold star with rays = taken. Every rune has its own picture (`ART`, all from `Icons`); a diamond is the end of a branch and a small plus marks a rune that is only a number. The white ring is on the rune that is read and on the one under the pointer or the gamepad's selection. Pressing a rune shows its text and why it cannot be taken; **Take** shows "Taking..." until `SkillNodes` changes or 2 s pass, and then says that the server did not take it; **Reset** asks "Sure?" and needs a second press within 3 s, which closing the book or another ribbon calls off. A new point shows a toast.
- It opens and closes with the book (J, the seal, Escape, B on a gamepad).

### Remotes

| Remote | Direction | Payload | Server checks |
|---|---|---|---|
| `SkillTree.Take` | to server | rune id | 5 a second; a known id and nothing after it; save loaded; not in a fight; not taken; under 12; a line leads to it; a point is left |
| `SkillTree.Reset` | to server | none | 2 a second; no argument; save loaded; not in a fight; a rune is taken; free reset left or 100 gold |

### Abuse

- No remote takes a player, a price or a number of points. A changed client attribute only changes the cheater's own screen.
- Leaving and joining again ends a fight for the tree; it costs more time than waiting the 8 s.
- A second reset right after the first finds an empty tree and is refused, so it neither uses up the free reset nor costs gold.

### Proving checks

- Specs `SkillTree.spec` (shape, strength, points, refusals, price, repair), `JustDodge.spec` (a dash, a push and the speed that comes after it), `SkillEffects.spec` (dodges at a ping of 0, 80, 150 and 300 ms, the 3 s limit, Spread) and `SaveMigrations.spec` (old, new and broken saves).
- In play: an old save shows its points in the book; take, rejoin, the rune is still there; the second reset takes 100 gold; `InFight` refuses both remotes.

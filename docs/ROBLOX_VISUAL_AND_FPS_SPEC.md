# Visual direction and frame budget

All numbers live in `src/shared/VisualDirection.luau` (checked by its `.spec`). This page says why.

## Targets

- Desktop: 60 FPS at the default view.
- Mid-range phone: 30 FPS or better, never a stutter when turning.
- A new look is not done until it holds these in the playtest, measured as below.

## Lighting and grade

- `EnvironmentDiffuseScale` 1 and `EnvironmentSpecularScale` 1 (server `LightingSetup`), as the MaterialVariant docs advise for PBR: shade takes the sky's colour and wet stone, metal and leaves catch it. The palette `Ambient` and `OutdoorAmbient` are scaled by `AMBIENT_SCALE` in client `Ambience` (1 since 2026-12-17: at 0.7, with grade contrast +0.18 and the old dark ground photo, golden-hour shade on the spawn plaza read near-black).
- `ShadowSoftness` 0.4 (`SHADOW_SOFTNESS`): soft low-sun shadows. Bloom intensity 0.35, size 32, threshold 1.6 (`BLOOM`, 2026-12-25): a soft glow on sun-lit clouds, flames and night windows. `WIND` (9, 0, 5) is `workspace.GlobalWind`: terrain grass and clouds sway with it.
- Colour grade: saturation -0.12 and contrast +0.05, added to every palette and mood by client `Ambience`. Muted colour with soft contrast and readable, cool shade is the golden-hour look; kingdom moods and the Blood Moon still blend on top.
- Ambient floor `AMBIENT_FLOOR` (a cool blue-grey, 58/62/76): `Ambient` and `OutdoorAmbient` never fall below it, so canopy undersides and night shade stay readable, not black.
- `Terrain.GrassLength` 0.4 (a place setting, written by `MapBuilder("TerrainPaletteSetup")`): short, swaying meadow grass.
- Animated grass grows only on the `Grass` terrain material (docs: parts/terrain). The meadows and Sylvana are Grass on their flats and on slopes up to 45 degrees (`WorldTerrain` `GRASS_SLOPE`); Ground stays on dirt patches and steeper banks and LeafyGrass in its noise patches, both only in Sylvana and on forest floors: open meadow is one Grass, with Ground on its steeper banks alone (2026-12-28). `tools/world` pass `WorldGrass` repainted the live terrain to this rule on 2026-12-22 (before it: Sylvana 0% Grass, the meadows 42%). Measured cost (2026-12-22, Studio playtest on a Mac, saved quality 10, Terrain.Decoration on against off): Sylvana wildwood about 1.1 ms GPU and 4.8 ms render CPU (still at the 60 FPS cap), meadows about 0.7 ms GPU and 0.8 ms render CPU. Not yet measured on a phone; if the wildwood drops a phone under 30 FPS, give it back LeafyGrass patches first.

## Future lighting

`Lighting.LightingStyle` must be Realistic with `PrioritizeLightingQuality` on: the pair replaced `Lighting.Technology` (deprecated, no longer in the Properties panel; Future was its top setting). Both are scriptable and saved in the place; check them after every place refresh.

## Streaming

- `Workspace.StreamingEnabled` on, `StreamOutBehavior` Opportunistic: Roblox frees far parts under memory pressure.
- Mega-landmarks (the World Tree, the castle, the hub mountain) are Persistent models so they never pop out of the skyline.
- `StreamingTargetRadius` is 600 (1200 until 2026-12-24). Past it Roblox draws only Persistent models and the baked far copy of SLIM models, so every building 24 studs or taller must be one of the two. SLIM bakes nothing if one descendant is tagged or changed at runtime: `tools/world/slim_buildings.luau` moves the plain pieces of such a building into a child model `Slim` and leaves the rest (night windows, invisible colliders) beside it. Run it after a rebuild. The far copies are baked once the place is saved to Roblox.
- World code must find tagged parts through `CollectionService` signals (`TaggedSet`), never assume a part exists.

## Clutter rule

- Small non-colliding clutter (flowers, pebbles, grass tufts, twigs): `CastShadow` off and `CanQuery` off (and `CanCollide`, `CanTouch` off). They add no shadow cost and no raycast cost.
- Tree canopies keep `CastShadow` on, on purpose: the dappled shade is a main part of the look. This is a deliberate deviation from the brief's "no shadows on foliage".
- Invisible anchors (god-ray and mist parts) are Transparency 1 with all of the above off.
- Shadow budget: any decoration whose largest side is under `SHADOW_MIN_SIZE` (4 studs) casts no shadow, and nothing in `NO_SHADOW_GROUPS` (`FoliageClusters`: ferns, grass, flower patches) does. `MapBuilder/Kit.finish` applies the size rule to new builds; `tools/world/visual_pass.luau` applied both to the place. Shadows are a second draw of every caster, so this is the biggest cheap saving.
- Plain decoration (not collidable, no tags, no prompts, no gameplay attributes, no tagged ancestor) also gets `CanTouch` and `CanQuery` off and, for MeshParts, `CollisionFidelity` Box.
- Solid scenery nothing listens to (no tag, prompt or gameplay attribute) gets `CanTouch` off and keeps `CanQuery` for the camera and rays. Loose plain parts without joints are anchored. Same script.

## Glow rule

Neon is for light sources only. `src/shared/GlowConfig.luau` holds every glow colour. By day, windows, lamps and the hub orbs are dark glass (`DAY_GLASS`); client `Ambience` turns them Neon in their `GlowColor` at dusk (`NightGlow`). Flames keep a small half-transparent Neon core (`FLAME_CORE`) inside the cel flame and embers. Spirit flora, fairy petals and rift crystals use dim, desaturated glow colours, so the World Tree crown (`FarGlow`) and the braziers are the brightest things in view.

## Fire and light rule

- Flames are cel flipbook particles, never the legacy `Fire` instance: `MapBuilder/Hearth.flame` puts three looping layers on an attachment (a bright core, the flame body, soft smoke that takes the scene's light) using the Fireball's own `flame_loop` and `smoke_toon` sheets, so world fire and combat fire share one look. Numbers are `VisualDirection.FIRE`; rates stay far under the docs' 100 particles a second per emitter on mobile.
- Flame, torch, lantern and pocket-hall lights are two-layer: the PointLight is a short, brighter core and a shadowless `FillLight` sibling spills wide and dim (`VisualDirection.FILL_LIGHT`), Ice Guy's falloff trick, since Roblox lights have no falloff curve. TorchFlicker flickers only the core; NightGlow switches both, because the fill sits on the same part.
- Pocket halls have a carved stone screen across the middle (the altar and chest are found by walking round it) with a sconce on its door side (`Hearth.hall`). Gradient floor strips as fake contact shadow were tried and dropped: on a SurfaceGui they read as hard-edged dark boxes.
- `tools/world` pass `WorldHearth` applies all of this to the place and is safe to re-run; run it after any MapBuilder rebuild.
- Measured cost (2026-12-22, Studio playtest on a Mac, saved quality 10, spawn at night, 22 fills lit within 150 studs): the fills add about 1.3 ms GPU and 1 ms render CPU (GPU 17.0 ms with them, 15.7 ms without; 48 against 51 FPS). Not yet measured on a phone.

## Measured budget (2026-12-17, spawn view, golden hour, SceneAnalysisService)

| Graphics level | Before (draw calls / triangles) | After | Shadow pass before / after |
|---|---|---|---|
| 21 (max) | 6,863 / 8.57M | 6,438 / 7.02M | 2,447 / 6.38M -> 2,028 / 4.84M |
| 8 | 1,367 / 2.07M | 1,227 / 1.74M | 289 / 0.61M -> 157 / 0.29M |
| 4 (no shadows) | 988 / 1.41M | 986 / 1.41M | none |

Graphics level 4 is still about 1,000 draw calls and 1.4M triangles, over the phone budget (about 500 and 500k).

**2026-12-24, light village kit (#71, place v751).** Same camera at spawn (60, 48, 0), looking east / west / north / south, triangles without shadows, full kit -> light kit:

| Graphics level | East | West | North | South | Draw calls (light) |
|---|---|---|---|---|---|
| 21 | 4.45M -> 4.15M | 3.85M -> 3.66M | 3.02M -> 2.75M | 4.33M -> 4.21M | 2,560 to 5,433 |
| 8 | 2.50M -> 2.22M | 2.82M -> 2.67M | 2.07M -> 1.81M | 2.62M -> 2.50M | 917 to 1,283 |
| 4 | 2.46M -> 2.18M | 2.78M -> 2.60M | 2.02M -> 1.75M | 2.57M -> 2.46M | 825 to 1,209 |

The kit saves 0.11M to 0.30M triangles a view and no draw calls. The scene has grown since 2026-12-17, so it is further over the phone budget than the table above, and foliage is now the largest triangle cost at level 4. What each folder costs: #148.

**2026-12-24, light meshes, SLIM buildings and streaming target 600 (#148, place v785).** Same camera and method, triangles without shadows. Before is place v769 (light village kit, streaming target 1200):

| Graphics level | East | West | North | South | Draw calls (before -> after) |
|---|---|---|---|---|---|
| 21 | 9.05M -> 6.74M | 7.23M -> 4.75M | 6.74M -> 4.86M | 6.06M -> 4.00M | 4,157 to 7,311 -> 3,587 to 5,849 |
| 8 | 2.38M -> 1.32M | 2.91M -> 1.42M | 2.04M -> 1.21M | 2.69M -> 1.10M | 1,114 to 1,549 -> 1,085 to 1,460 |
| 4 | 2.09M -> 1.02M | 2.52M -> 1.12M | 1.72M -> 0.92M | 2.40M -> 0.85M | 890 to 1,338 -> 840 to 1,222 |

Level 4 fell by 47% to 65% but is still about twice the phone budget (500k triangles, 500 draw calls). Never measured on a real phone.

What the work showed, for the next cut:

- A SLIM model far away becomes one composite of about 800 to 1,100 triangles and one draw call. That pays for a building; for a prop under 24 studs it costs more than the prop. `tools/world/slim_buildings.luau` holds the rule.
- Joining foliage cells into bigger SLIM models was tried and undone: the far trees vanish from the composite.
- Terrain with grass is 181k to 264k triangles and 250 to 370 draw calls of every level 4 view, about half the budget before anything is built on it.
- Things more than 2,000 studs away cost nothing.
- The largest triangle costs left within 620 studs of spawn: `Houses` 292k, `SpawnGrove` 200k, `Terraces` 181k, `LandmarkGreybox` 166k, waystones 157k (always loaded), `WestDistrict` 139k, `CenterSpawn` 98k, `EastDistrict` 80k, `BookTowerEntrance` 71k.
- Radius 600 has a price: lit windows and lamps past about 600 studs are gone, a boss that is not Persistent appears at about 600, and NPC dots further away are missing from the zoomed minimap.

## Culling

God-rays and valley mist are switched on only within 350 studs (`CULL_DISTANCE`) of the camera, checked twice a second by client `Rays`. Beyond that they cost nothing. The nearest god-rays come first while the beam budget lasts (`EffectBudget.godRays`), and a phone runs only the nearest box of mist. Of the fires, sparks, lifts and updrafts it runs only the nearest few emitters (`EffectBudget.fires`), but only of those it finds by a tag: `StandingFx`, which the builders set, or one of the older fire tags. In a place whose fires were built before the builders set it, the untagged ones run in full on a phone until one tagging pass has run there: worst the Embermaw lava field (204 a second in 18 emitters), then the Ashford forge (76 in 7), the arrival gate, each pocket hall and the Cathedral Ruins (68 in 6), and the two roadside campfires, the Sablevein Mine, Mistfall Hollow and the Seedkeeper Ledge (34 in 3 each). Waterfalls, the lighthouses' wind rings and the World Tree's motes carry no such tag and always run in full.

## Quality tiers

Client `Quality` sets the LocalPlayer attribute `QualityTier`.

| Tier | God-rays | Valley mist | Depth of field | Motes |
|---|---|---|---|---|
| Ultra | all | on | on (subtle, far only) | full |
| Balanced | every second one | on | off | half |
| Performance | off | off | off | off |

- Start: Automatic or graphics level 8+ is Ultra, 4-7 Balanced, 1-3 Performance.
- Step down one tier when the mean frame time stays above 1/45 s for 3 s; step up one when it stays below 1/58 s for 15 s. The first 10 s after join are ignored.
- Everything else (terrain, lighting, the grade) is the same on every tier.

## How to measure

1. MicroProfiler (Ctrl+F6 in a playtest, or Studio > View): look for frames over 16.6 ms; the big blocks tell render vs script vs physics.
2. Stats (Shift+F2 in game): frame rate, memory and instance count.
3. Read the tier from the command bar in a playtest client: `return game.Players.LocalPlayer:GetAttribute("QualityTier")`.
4. Test the worst views: the hub from the top terrace, the Dawn Meadow at noon, a forest clearing with god-rays, the World Tree skyline. Repeat on a real phone or the Device Simulator.
5. Force a tier by setting the attribute does not stick (Quality owns it); to compare tiers change the graphics level and rejoin.

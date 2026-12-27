# Golden meadow: look and dressing guide

Owner: jackon-jn. Written 2026-12-21 from the owner's sword-surfing reference clip: a warm, cosy golden-hour meadow
with rolling hills, wind-blown grass, round trees, arch rocks and small far landmarks. Our own art, layout and names
only. It covers the hub and the open Dawn Meadow land; lairs, far landmark zones and the night keep their dark moods
(the "Mix" rule).

## 1. Light (code, where each number lives)

| What | Where | Value |
|---|---|---|
| Golden afternoon (16:48 to 17:30) | `src/shared/LightingPresetConfig.luau` `GOLDEN` (Meadow Gold) | honey-cream haze, peach horizon, violet-blue shade, lit cumulus |
| Clear warm day (09:30 to 15:30) | `src/client/Systems/Ambience/Palettes.luau` `DAY` | cream haze, soft blue horizon, white cumulus |
| Hub and meadow mood | `src/shared/Kingdoms.luau` `DawnMeadow.mood` | warm tint, light haze; no haze colours of its own |
| Bloom, wind | `src/shared/VisualDirection.luau` `BLOOM`, `WIND` | 0.35 / 32 / 1.6; GlobalWind (9, 0, 5) |
| Night, lairs, other realms | `Palettes` `NIGHT`, `Ambience/Moods.luau`, other `Kingdoms` moods | unchanged |

Client `Ambience` writes Lighting every 0.1 s, so a value typed into Lighting in Studio is lost at the next tick:
change the table, never the place.

## 2. Ground: rolling hills

- Meadow ground is terrain `Grass`. Where a view must stay open (the arrival pad and the wedge to the lake,
  `tools/world/MapBuilder/ArrivalTerrain.luau`) it is `LeafyGrass`, which grows no blades. Rock shows only where the slope is steeper than `Kit.grassSlope`
  (`tools/world/MapBuilder/Kit.luau`, about 2.2 rise over run): `WorldTerrain` and `WorldGrass` both use it.
- Hills roll: crest to crest 150 to 400 studs, 15 to 60 studs high, slopes mostly 8 to 25 degrees. These are also the
  sword-surf runs (see section 6).
- Every long slope ends in a flat run-out of 40 studs or more before water, a cliff edge or a building.

## 3. Grass that moves

- Terrain grass: `Terrain.Decoration` on (a place setting: check it in Studio), `GrassLength` 0.4
  (a place setting: at 0.85 the blades stood at the shoulders and hid the arrival view), and it sways with `workspace.GlobalWind` (`VisualDirection.WIND`, set by server
  `LightingSetup`).
- Tufts and flowers: `tools/world/place_groundcover.luau`. Tag tall tufts `WindSway`. The `WindSway` system leans up to
  600 parts per step within 180 studs, so keep its tagged parts to the near ground.
- Ground cover casts no shadows (`VisualDirection.NO_SHADOW_GROUPS`).

## 4. Round trees, arch rocks and cliffs

- Trees come from the kit (`tools/world/swap_nature.luau`): round, chunky canopies with the `VisualDirection.FOLIAGE_TEXTURE`
  tones. Group them in 3 to 7 with open grass between groups: the open grass is where the slopes and sightlines are.
- Arch rocks and cliff stacks are solid (`CanCollide` on). A fast sword rider who hits one crashes (section 6), so
  never put one on a run's fall line within 30 studs below a crest, where the rider cannot see it in time. Put them
  at the sides of runs, or at the bottom as a gate to ride through. An arch opening is 14 studs wide or more.

## 5. Far landmarks: windmill, cottage, cart

Three depth layers, seen from the spawn and from the top of each run:

| Layer | Distance | Pieces | Rules |
|---|---|---|---|
| Near | 40 to 120 studs | cart, fence, hay, sign | normal parts; collide where a player can touch them |
| Middle | 150 to 400 studs | cottages, barn, mill | no shadows on parts under `SHADOW_MIN_SIZE` |
| Far | 600 to 1,500 studs | windmill on a ridge, a lone cottage | Model `ModelStreamingMode` Persistent, tag `Skyline`, no collision, queries, touch or shadows |

- Windmill sails turn with the `Hover` tag (`HoverAmp` 0, `Spin` in degrees per second, about 20): HubFx turns them,
  no new code.
- Windows that light at night take `NightGlow`; glow colours come from `GlowConfig`.
- Each far landmark sits on its own bearing from the spawn, and its top clears the ridge line by 3 degrees or more
  (the `place_vistas.luau` rule), so it reads as a silhouette against the peach horizon.
- Existing pieces to reuse: the riverside farm (farmhouses, barn, mill wheel and a windmill greybox) in
  `tools/world/aev_greybox.luau` (code only: no windmill stands in Gameeee as of place v575), the `Cart_A` kit (in the
  place as the `brokenCart_*` micro-POIs in `Map.OpenWorld.MicroPois`) and the grounding `place()` helper in
  `tools/world/dress_b4.luau`.

## 6. Sword-surf runs (stage 2)

A good run is 150 studs or more of 8 to 25 degree grass, with a clear view of at least 60 studs downhill and a flat
run-out. Speed only comes from the slope: the rider slows on the flat and stops going uphill. Rocks at the sides
give near misses; an arch at the bottom gives a ride-through moment. The surf system finds slopes from the terrain
itself, so a run needs no tag.

## 7. How to build it

- New map work goes greybox first, then the three audits and the gates (owner's map process), one zone at a time.
- Build only in a `Workspace.Map.<Area>` folder whose `Owner` is your user. Terrain and Lighting are shared.
- Measure every dressing pass with SceneAnalysisService at graphics levels 21, 8 and 4, before and after.

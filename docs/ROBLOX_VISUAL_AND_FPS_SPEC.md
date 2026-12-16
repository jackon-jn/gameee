# Visual direction and frame budget

All numbers live in `src/shared/VisualDirection.luau` (checked by its `.spec`). This page says why.

## Targets

- Desktop: 60 FPS at the default view.
- Mid-range phone: 30 FPS or better, never a stutter when turning.
- A new look is not done until it holds these in the playtest, measured as below.

## Lighting and grade

- `EnvironmentDiffuseScale` 0.35 and `EnvironmentSpecularScale` 0.65 (server `LightingSetup`). Less flat sky fill means shade reads as shade and the sun carries the picture.
- Colour grade: saturation -0.12 and contrast +0.18, added to every palette and mood by client `Ambience`. Muted colour with firm contrast is the golden-hour look; kingdom moods and the Blood Moon still blend on top.
- Ambient floor `AMBIENT_FLOOR` (a dark blue-grey): `Ambient` and `OutdoorAmbient` never fall below it, so canopy undersides and night shade stay readable, not black.
- `Terrain.GrassLength` 0.65: shorter grass is cheaper to draw and less noisy.

## Future lighting

`Lighting.LightingStyle` must be Realistic with `PrioritizeLightingQuality` on: the pair replaced `Lighting.Technology` (deprecated, no longer in the Properties panel; Future was its top setting). Both are scriptable and saved in the place; check them after every place refresh.

## Streaming

- `Workspace.StreamingEnabled` on, `StreamOutBehavior` Opportunistic: Roblox frees far parts under memory pressure.
- Mega-landmarks (the World Tree, the castle, the hub mountain) are Persistent models so they never pop out of the skyline.
- World code must find tagged parts through `CollectionService` signals (`TaggedSet`), never assume a part exists.

## Clutter rule

- Small non-colliding clutter (flowers, pebbles, grass tufts, twigs): `CastShadow` off and `CanQuery` off (and `CanCollide`, `CanTouch` off). They add no shadow cost and no raycast cost.
- Tree canopies keep `CastShadow` on, on purpose: the dappled shade is a main part of the look. This is a deliberate deviation from the brief's "no shadows on foliage".
- Invisible anchors (god-ray and mist parts) are Transparency 1 with all of the above off.

## Culling

God-rays and valley mist are switched on only within 350 studs (`CULL_DISTANCE`) of the camera, checked twice a second by client `Rays`. Beyond that they cost nothing.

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

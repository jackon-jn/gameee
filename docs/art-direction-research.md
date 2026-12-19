# Art direction research: Roblox lighting, VFX, perf, Blender kits (2026-12-18)

Method: create.roblox.com doc pages (fetched this session), Roblox Studio MCP best-practices (updated 2026-12-15), DevForum threads. The reference pages for Atmosphere/Clouds/Sky list only property names; ranges and numbers below come from guide pages. Anything not found in a source is marked **unverified**. Sources are listed at the end ([S#]).

## Top 10 findings

1. `Lighting.Technology` is marked Deprecated in the API reference [S2]; the replacements are `LightingStyle` (Realistic or Soft) plus `PrioritizeLightingQuality` (bool) [S3].
2. `PrioritizeLightingQuality = true` keeps advanced shadows and shaders at close range as quality drops, instead of keeping view distance [S3]. Set it for a lighting-centred game.
3. Atmosphere is NOT height-based; no staff-offered height fog exists, and a Dec 2025 DevForum request for fog height/type/cloud height has no staff reply [S6]. Valley fog must be faked (particles, camera-attached emitters, fog cards; technique unverified in the sources).
4. Atmosphere: Color tints near fog (strongest when Haze is high); Decay shifts the hue far from the sun and needs Glare>0 and Haze>0; Glare only shows when Haze>0; StartDistance keeps the foreground clear [S4].
5. Shadows are disabled below quality level 4 and the engine lowers shadow quality as levels drop [S7]. Budget: draw calls <1,000, triangles <1M for the baseline device [S8]. Check with Shift+F2.
6. A particle emitter makes up to 400 particles/s (100/s on mobile); lifetime caps at 20 s; keep Rate low; overdraw and size cost fill rate; flipbooks may be dropped on low-memory phones [S9].
7. SLIM: needs StreamingEnabled, a published place with Team Create, static models without Humanoid; ParticleEmitters inside do not render when the model is streamed out; ~170k vs ~2.6M tris for a far view [S10]. It replaces `StreamingMesh`.
8. Mesh limit 20,000 triangles per mesh [S11]. Texture memory scales with pixel dimensions: 1024 is 4x of 512; keep most images at 512 or smaller; use trim sheets and `SurfaceAppearance.Color` tints [S7].
9. `Sky.SkyboxOrientation` (degrees, Y then X then Z) can be set from a script; celestial bodies, dynamic Clouds and indoor reflections do not rotate with it [S12].
10. Partial transparency overdraw is costly: Roblox recommends 0 or 1 only; for cutouts use SurfaceAppearance `AlphaMode = Transparency` with MeshPart.Transparency 0 [S7][S8][S13].

## 1. Lighting

- `Lighting.Technology`: reference page shows "Deprecated" [S2]. The guide page documents only `LightingStyle` and `PrioritizeLightingQuality` [S3]. Which Technology value maps to which style is **unverified**.
- `LightingStyle`: `Realistic` = most advanced lighting and shadows; `Soft` = flat retro look with softer lights/shadows [S3].
- `ShadowSoftness`: 0 (hard) to 1 (soft), only applies with Realistic [S3].
- `PrioritizeLightingQuality`: true keeps advanced shadows/shaders closer in as quality drops; false keeps view distance [S3].
- `EnvironmentDiffuseScale`: how much ambient light comes from the environment; `EnvironmentSpecularScale`: specular from the environment (near 1 lets smooth and metal surfaces reflect it) [S3]. Full range **unverified**; docs show 0 and 1 only. Dark-fantasy idea (unverified as a recommendation): keep specular near 1 so dark water and basalt reflect the sky and lamps.
- Atmosphere properties [S4]:
  - Density: air particles; higher obscures objects/terrain more (skybox seen through them also changes). Range **unverified** (UI is 0 to 1).
  - Offset: how light passes camera to sky; high = horizon silhouettes, low = distant terrain blends into the sky (open-world look). Low Offset can let the skybox show through terrain; high adds too much distant detail.
  - Color: tint of the atmosphere (near/mid fog), strongest with high Haze.
  - Decay: hue far from the sun, shifts from Color toward Decay; needs Glare>0 and Haze>0.
  - Glare: glow around the sun; only shows if Haze>0.
  - Haze: haziness near the horizon and far away.
  - StartDistance (studs, default 0): where fog begins; low hundreds keep the foreground clear.
  - Practical mapping: Color = near/mid fog tint; Decay = horizon/sky-side tint away from the sun. Per-zone: lerp these two Color3s.
- Legacy `Lighting.FogColor/FogStart/FogEnd` are hidden/ignored when an Atmosphere exists [S5, via search summary].
- Low-lying fog: Atmosphere has no height input; requests for height fog are open with no staff answer [S5][S6]. Options (workarounds, effect unverified in a source): (a) high Density + StartDistance for valleys, lerped by player altitude in the client zone blend; (b) low horizontal camera-following particle layers (large soft textures, low Rate, long lifetime, low LightEmission); (c) semi-transparent fog cards (overdraw risk, see section 4); (d) Beam/Part fog fingers near water. Terrain clouds are not height-fog; their height is not adjustable [S6].
- Post effects [S14]: ColorCorrection (Brightness, Contrast, Saturation, TintColor), Bloom, DepthOfField, SunRays. The doc gives no ranges or costs.
  - Suggested dark-fantasy grade (my starting values, **unverified as official**): Saturation -0.2 to -0.4, Contrast 0.1 to 0.2, Brightness -0.02 to 0, TintColor per realm (olive-gold, indigo, crimson, orange); Bloom Intensity ~0.3 to 0.6, Threshold ~0.9 to 1.5 so only lamps/motes bloom; SunRays Intensity ~0.05 to 0.15; DoF only at FarIntensity <=0.2 on high tier.
  - Quality gating: docs only say "on low levels some post effects may be completely disabled... cannot be relied upon" [S15]. An old DevForum announcement says ColorCorrection is always on, Bloom/Blur from level 6, SunRays from level 8 and not on mobile [S16, via search snippet; may be outdated]. DepthOfField and Atmosphere thresholds: **unverified**.
  - Costs: per-effect GPU costs are **unverified**; DoF and SunRays are the usual first to cut (your adaptive tiers already do this).
- Best-practice note: "Dark areas around lit spaces make lighting look better"; matte (high roughness) materials and `ColorShift_Top` matter for outdoor looks [S17].

## 2. Sky and clouds

- Sky [S12][S18]: six faces SkyboxBk/Dn/Ft/Lf/Rt/Up (images must tile seamlessly when folded to a cube); `StarCount`; `CelestialBodiesShown` (hides sun, moon, stars); `SunAngularSize`/`MoonAngularSize` in degrees (0 hides only that body, stars stay); `SunTextureId`, `MoonTextureId`; `SkyboxOrientation` Vector3 degrees (Y, X, Z order). Ranges of StarCount/AngularSize **unverified**.
- Runtime: SkyboxOrientation can animate on Heartbeat (wrap Y % 360). Limits: indoor reflections, celestial bodies and Terrain dynamic clouds do not rotate [S12].
- Per-zone swap/tint: properties are plain and script-writable; a swap is a texture change on the face props, or swap which `Sky` is parented to Lighting (cross-fade is not built in; **unverified**). Whether Atmosphere tints a Skybox: Atmosphere Density/Haze/Color change what is seen through the sky on objects and terrain, and "skybox visibility changes too" [S4]; an exact skybox tint rule is **unverified**. A DevForum thread "Fog with custom skyboxes" exists [S19] but was not read.
- Clouds (`Terrain.Clouds`): Cover 0 to 1 (examples 0.65, 0.8), Density (examples 0.1 light to 0.3 stormy), Color Color3; Lighting/Atmosphere also affect their colour [S20]. Cost and per-quality behaviour: **unverified** (docs silent). Clouds are a fixed-height layer; no height/type control [S6].
- Cheap starry night / red sky (practical, unverified in sources): one 6-face skybox per realm (e.g. 512 px per face, same texture memory rule as section 4), `StarCount` for the default night, tint via ColorCorrection TintColor + Atmosphere Color/Decay; set `CelestialBodiesShown=false` for the crimson realm and hide the sun by `SunAngularSize=0`. A dev reply suggests a custom skybox with clouds painted in when built-in clouds look muddy [S6].

## 3. VFX budget

- ParticleEmitter [S9][S21]:
  - Particle count = Rate x Lifetime. Up to 400 particles/s per emitter on desktop, 100/s on mobile. Lifetime above 20 s is capped to 20. Lifetime 0 emits nothing.
  - LightEmission 0 = normal blend, 1 = additive; it does not light surroundings (add a PointLight for that). Additive glow motes are cheap and fit gold motes/embers.
  - Squash: curve-controlled non-uniform scale (stretches particles vertically for embers/ash streaks).
  - FlipbookLayout: None, 2x2 (4), 4x4 (16), 8x8 (64), Custom; max 30 fps. Flipbooks use more memory and may be turned off on low-memory phones; reuse textures (reuse is cheaper than unique ones).
  - Cost drivers: size (fill rate), overlapping transparent layers (overdraw), property changes at runtime ("can have a large impact") [S7][S9].
  - Recommended on-screen counts: no number published. Practical cap (unverified): a few hundred particles total on PC, ~1/4 on phones; follow the 100/s mobile cap.
  - Mobile: much lower particle limits; shorter lifetime, lower rate, fewer emitters; place emitters low to avoid flicker [S9].
  - Test at lowest and highest Editor Quality Level [S9].
- Beam god rays [S22]: Segments default 10 (Color/Transparency NumberSequence need at least n-1 segments for n keypoints); `FaceCamera=true` keeps the ribbon visible from any angle (needed for shafts); `LightEmission` 0..1 (1 additive, no real light); `Transparency` NumberSequence along the length (fade ends to 1, centre ~0.85 to 0.95 for subtle shafts); `ZOffset` in studs avoids z-fighting between stacked beams; `TextureMode` Wrap/Static/Stretch with `TextureLength`. Recommended counts and Segments value for cheap shafts: **unverified**; start with Segments 1 to 2 for straight shafts, 2 to 4 beams per shaft.
- Lights [S7][S23]: `Light.Shadows` enables shadow casting (default off per doc phrasing; value **unverified**). Roblox advice: turn off Light.Shadows when not needed, limit range and angle, use fewer lights, and disable lights outside a room or distance [S7]. No published cap of lights in view: **unverified**. Practical (unverified): shadows false on all lamps/braziers; keep Range ~12 to 24; cull by distance (your tagged braziers) and prefer a fake glow (additive Neon part or Billboard, particle) for far lamps.
- Fire/Smoke legacy vs ParticleEmitter: no doc source found; legacy `Fire`/`Smoke` are not used in current docs, ParticleEmitter is the maintained path. **unverified** as a statement about deprecation.
- Shadows disabled below quality level 4; engine lowers quality as it drops [S7].

## 4. Performance

- StreamingEnabled [S24]: best practice = `ModelStreamingBehavior=Improved`, `StreamOutBehavior=Opportunistic`, `StreamingIntegrityMode=PauseOutsideLoadedArea`; defaults `StreamingMinRadius=64`, `StreamingTargetRadius=1024`; the gap is a buffer vs network pauses; keep defaults unless needed.
- `ModelStreamingMode`: Nonatomic (default; streams in when any BasePart eligible), Atomic (all-or-none, WaitForChild the model), Persistent (sent at join, never streamed out; rare use, can hurt perf), PersistentPerPlayer [S24]. Use Atomic for modular buildings that must not show half-loaded; use Persistent only for the giant glowing tree if it must always exist (a far-glow cheap proxy is better).
- SLIM [S10][MCP]: successor to `ModelLevelOfDetail.StreamingMesh`. Set `Model.LevelOfDetail = SLIM` on static Models (not Folders); excluded: Humanoid, animated, runtime-changed, physics-driven, scale 0; only the root model's LOD is used; 4 rendering zones (first two keep full instances); built in the cloud (1 to 2 min), needs a published place with Team Create; ParticleEmitters do not render when streamed out, so keep emitters in separate Models/instances (tagged glows must be re-created on stream-in). Beta: may not be enabled in a place. Numbers: far audience ~170k vs ~2.6M tris and ~4k vs ~60k instances; near ~100k vs ~670k tris.
- MeshPart `RenderFidelity` Automatic: <250 studs Highest, 250 to 500 Medium, >=500 Lowest [S25]. Roblox advises Automatic or Performance; many Precise meshes raise render time [S7]. Triangles per fidelity: **unverified**.
- `CastShadow=false` on small/distant parts [S7]. Moving objects: turn shadows off where possible.
- Budgets published [S8]: <1,000 draw calls and <1M triangles for a baseline device (example numbers); frame budget 16.67 ms at 60 FPS; lowest quality still draws at least 500 studs. Separate PC vs phone numbers: **unverified** (no per-platform table found).
- Draw calls [S7]: identical meshes with identical textures instance into one call; upload each mesh once and duplicate; decals, textures and particles batch poorly; check via Render Stats > Timing or Shift+F2.
- Textures [S7]: memory = pixel dimensions (1024 = 4x 512); compression/alpha stripping does not reduce memory; keep most at <=512, minor <256; trim sheets; one texture + SurfaceAppearance.Color tint.
- MaterialVariant vs SurfaceAppearance cost: no doc comparison found, **unverified**. Both use the same PBR maps; reuse = less memory.
- Transparency [S7][S8]: overlapping partial transparency forces redraw; prefer 0 or 1. Soft semi-transparent objects: MeshPart.Transparency >= 0.02 for SurfaceAppearance [S13]. Applies to fog cards: keep few and non-overlapping.

## 5. Blender to Roblox: modular gothic kits

- Triangle limit: individual meshes cannot exceed 20,000 triangles [S11]. Per-piece budgets are not published for environment kits: **unverified**. Practical (unverified): walls/floors 300 to 1,500, arches/buttresses 1,500 to 4,000, hero pieces up to ~8k, and fewer pieces beats fewer triangles.
- SurfaceAppearance [S13][S26]: ColorMap, NormalMap (OpenGL tangent-space only), RoughnessMap, MetalnessMap, EmissiveMaskContent; AlphaMode Overlay/Transparency/TintMask/Opaque(beta). Formats png/jpg/tga/bmp. Normal 24-bit; roughness/metalness/emissive 8-bit grayscale.
- Texture sizes [S26]: page states two limits that it does not reconcile: up to 4096 px in the general texture section, and "up to 1024x1024 pixel spaces for texture maps" in the UV section. Size guides there: 1x1x1 units 64 to 128; 2x2x2: 256; 4x4x4: 512; 8x8x8: 1024 max (these guides are written for avatar items; applying them to environment is an assumption). Basic textures: 256 for 5x5 studs, 512 for 10x10, 1024 for 20x20 [S26].
- Trim sheets and tiling [S7]: Roblox recommends trim sheets and one texture + Color tints; no dedicated guide. Plan: one 1024 or 2048 (**2048 acceptance unverified**) trim sheet for stone/iron/wood per realm, shared by all kit pieces so they instance; per-realm mood via `SurfaceAppearance.Color`/MeshPart Color tint (tint does not cost performance [S13]).
- Pivot/origin and grid: MeshPart import uses the mesh's origin as pivot; the guide says a mesh imported alone takes its location in Studio as 0,0,0 [S27]; fix scale/rotation (apply transforms) before export, unapplied scale/rotation changes imported size/orientation [S27]. Grid convention (unverified, project choice): 1 Blender m = 1 stud (the add-on's default export scale 0.01 per [S27]), bottom-centre or corner pivot at multiples of 4 studs; kit modules 8/16/32 studs wide.
- Collision [S28]: Box (cheapest) < Hull < Default < PreciseConvexDecomposition (most costly, slowest to compute). Use Box/Hull for props, Default for walls with openings, avoid Precise on large kits.
- LOD: MeshPart RenderFidelity Automatic gives 3 distance levels [S25]; for far scenery use Model SLIM [S10]. Upload each mesh once; instancing needs identical mesh+texture [S7].
- Official Roblox Blender add-on: existence confirmed by the project's CLAUDE.md; its validation checks, pivot and studs conventions were **unverified** online (docs fetch for it returned 404; third-party validators StudReady and Roblox Ready exist [S27]).

## 6. Case studies (thin; most do not publish settings)

- Beyond the Dark (Roblox Vistech showcase) [S29]: Future lighting used; community found lag mostly from Future rendering; suggests RenderFidelity Performance, anchoring, Voxel for testing. Technique write-up is a separate resource page (not read). Settings: **unverified**.
- Souls-like RPG devlog #3 (DevForum) [S30]: author darkened the atmosphere after iterating because the world felt too bright; no numbers published.
- "Help, how do these people get such good lighting" [S17]: ColorCorrection, DoF tuning, matte materials with normal maps, dark surroundings, tune every Lighting property incl. ColorShift_Top, Elttob Relight tool. No numbers.
- Older DevForum advice for gothic/dark scenes [search summary]: set Ambient/OutdoorAmbient RGB under ~40 for dark, add blue/purple tint, vary ClockTime and GeographicLatitude; Atmosphere Glare/Haze controls the look; no URL read, **unverified**.
- No well-documented Roblox dark-fantasy open-world lighting write-up with settings was found; Eclipsed [Demo] (souls-like) exists on DevForum but its overview does not describe lighting [S31].

## 7. Reference look: analysis and applied presets (2026-12-18)

The owner's reference set (9 screenshots of a dark-fantasy open world, kept outside the repo) is the target. Each reading below maps to a region and to the data that now carries it. The presets have original names; nothing in the game uses the reference game's names, places or characters.

| Region (code id) | Reference reading | Preset | Where it lives |
|---|---|---|---|
| Central meadows and spawn hub (`DawnMeadow`, day cycle) | Olive-gold overcast, warm light, teal-slate shade and teal far fog; golden tree on the skyline with rays and gold motes; Gothic ruins, braziers, autumn foliage | Meadow Overcast (golden hour) and Teal Dawn (realm mood) | `LightingPresetConfig.GOLDEN`, `Kingdoms` DawnMeadow mood, `VisualDirection.AMBIENT_FLOOR`, Rays `ValleyMist` colour |
| Noctis (`RealmNoctis`) | Night: indigo-violet starry sky, thin clouds, blue-grey cliffs, amber lamps on dark water, blue-violet mist. Day: the same place under a violet tint | Noctis Starlight | `Kingdoms` RealmNoctis `mood` (day) and `mood.night` (blended by the clock) |
| Crimson Mire (`CrimsonMire`, underground) | Crimson sky over teal ground fog, dead trees | Crimson Mire | `Moods.BY_ZONE.CrimsonMire`: teal near fog (`atmoColor`), crimson far hue (`decay`) |
| Volcanic (`Cinderhold`, `RealmDraconic`) | Lava rivers through black basalt, orange-red scattering, fortress walls | Ashfall Caldera | `Moods.BY_ZONE.Cinderhold`, `Kingdoms` RealmDraconic mood |
| Catacombs (`Catacombs`) | Cold blue-violet mist at the entrance (surface pad in the Wilds) | (cold variant) | `Moods.BY_ZONE.Catacombs` |

Contrast and light: one warm key (sun or lava) against cool shade; shade stays readable (never pure black on the play space); fog does the depth layering, with Color (near) and Decay (far) carrying two hues per region. The skyline holds one bright focal point per region (golden tree, cathedral against the stars, volcano glow).

### Applied values (read back in a Studio playtest, 2026-12-18)

- Meadow Overcast (`GOLDEN`, clock 16.8): Atmosphere density 0.28, Color `#8A9288`, Decay `#3A5C66`, Glare 0.5, Haze 2.25, Offset 0.3 (2026-12-20 teal-grey mist; it was density 0.2, haze 1.2, Color `#B0A474` from 2026-12-19, thinned from 0.33 / 2 when the far landmarks were lost; with thin-spike rifts and the tree copy at `SkylineBrightness` 4 they now read as silhouettes); Brightness 2.6, Exposure +0.05; Ambient `#364044`, OutdoorAmbient `#586468`; grade contrast 0.16, tint `#FAE6BA`; SunRays 0.28; Clouds cover 0.62, density 0.68, colour `#D6C48C`. Read in play: Ambient `#364044`, Atmosphere `#ABA171` / `#4B6A6C`, clouds `#D6C48C`.
- Teal Dawn (`Kingdoms` DawnMeadow mood, weight 0.6, all day): tint `#FAEABC`, Color `#8A9288`, Decay `#3A5C66`, saturation -0.02, haze 2.25, density 0.28 (2026-12-20; haze 1.2, density 0.2 from 2026-12-19; haze 2, density 0.34 before). Before 15:30 the teal-grey meadow look comes from this mood and the 09:30 and 15:30 palette keys (retuned to the same mist on 2026-12-20).
- Ambient floor (`VisualDirection.AMBIENT_FLOOR`): `#343C42` teal-slate, so shade never drops below a readable level.
- Valley mist emitters: colour `#9CB6B2` (teal).
- Noctis Starlight: day tint `#ECD6F6`, Color `#806CA0`, Decay `#4C4774`, moon x2.2. Night (weight 0.9, full from 19:30 to 04:30, eased over 18:30-19:30 and 04:30-06:00): tint `#C4CCFF`, Color `#312F51`, Decay `#4C4774`, Ambient `#4A4E84`, OutdoorAmbient `#545892`, haze 1.4, density 0.3, brightness x1.3, clouds cover 0.2 / density 0.35 / `#34325A`. Read in play at 22:30: Ambient `#4B5082`, Atmosphere density 0.34, haze 2.11, clouds cover 0.26, moon 19.8 deg.
- Night fog floor: the world night keeps its thick horror fog (density about 0.68, haze about 6.25); only a realm with its own night look (Noctis) clears it, in proportion to its mood weight (client `Ambience`). Rain, storm and fog weather keep their fog and cloud cover in every realm, Noctis included. The Noctis night Decay has no visible effect, since night Glare is 0; its indigo distance comes from Color.
- Crimson Mire: Color `#3A5050`, Decay `#98302D`, Glare 0.5, haze 2.6, density 0.4, weight 0.7.
- Ashfall Caldera (Cinderhold): Color `#AD5A30`, Decay `#5B2617`, Glare 0.4, haze 2.6, density 0.46, clouds `#6E3420`; RealmDraconic: Color `#83381F`, Decay `#421C12`, density 0.46.

Blending: the client `Ambience` system already blends at 10 Hz (day-cycle palettes, then weather, then zone moods crossfaded by weight), so no Tween layer was added.

## Gaps to resolve in Studio (cheap A/B tests)

- Atmosphere Density/Offset/Decay mapping in each realm, `LightingStyle` choice, and cost of ColorCorrection/Bloom/DoF/SunRays per quality level (use Micro-profiler).
- Mesh/Trim sheet size actually accepted for environment SurfaceAppearance (2048?).
- Whether Sky swap per zone cross-fades acceptably (two Sky objects, ColorCorrection mask) vs one skybox + tint.
- Light counts at 60 FPS on target mid PC; particle totals on screen.

## Sources

- [S1] Studio MCP get_best_practices (2026-12-15): SLIM, Presence, etc.
- [S2] https://create.roblox.com/docs/reference/engine/classes/Lighting (Technology Deprecated)
- [S3] https://create.roblox.com/docs/environment/lighting.md
- [S4] https://create.roblox.com/docs/environment/atmosphere.md
- [S5] https://devforum.roblox.com/t/atmospheric-fog-should-take-height-into-account/1667515 (and /height-based-atmosphere/1978937; search summary only)
- [S6] https://devforum.roblox.com/t/expanding-cloud-atmosphere-controls-cloud-height-types-volumetric-fog/4196248 (Dec 29 2025; no staff reply)
- [S7] https://create.roblox.com/docs/performance-optimization/improve.md
- [S8] https://create.roblox.com/docs/performance-optimization/design.md
- [S9] https://create.roblox.com/docs/effects/particle-emitters.md
- [S10] https://create.roblox.com/docs/workspace/streaming/slim.md
- [S11] https://create.roblox.com/docs/art/modeling/specifications.md
- [S12] https://create.roblox.com/docs/environment/skybox.md
- [S13] https://create.roblox.com/docs/art/modeling/surface-appearance.md
- [S14] https://create.roblox.com/docs/environment/post-processing-effects.md
- [S15] https://create.roblox.com/docs/reference/engine/enums/QualityLevel.md
- [S16] https://devforum.roblox.com/t/post-processing-effects/25023 (old; search summary only)
- [S17] https://devforum.roblox.com/t/help-how-do-these-people-get-such-good-lighting/4309608
- [S18] https://create.roblox.com/docs/reference/engine/classes/Sky
- [S19] https://devforum.roblox.com/t/fog-with-custom-skyboxes/3280518 (listed, not read)
- [S20] https://create.roblox.com/docs/environment/clouds.md
- [S21] https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter.md
- [S22] https://create.roblox.com/docs/reference/engine/classes/Beam.md
- [S23] https://create.roblox.com/docs/reference/engine/classes/Light.md and /PointLight.md
- [S24] https://create.roblox.com/docs/workspace/streaming.md
- [S25] https://create.roblox.com/docs/reference/engine/classes/MeshPart.md
- [S26] https://create.roblox.com/docs/art/modeling/texture-specifications.md
- [S27] https://devforum.roblox.com/t/blender-basics-and-export-guide/254394 ; https://superhivemarket.com/products/studready-tools/docs (third party; search summary)
- [S28] https://create.roblox.com/docs/workspace/collisions.md
- [S29] https://devforum.roblox.com/t/beyond-the-dark-a-vistech-showcase/1517795
- [S30] https://devforum.roblox.com/t/souls-like-rpg-game-devlog-3-armor-visuals-update/1493207
- [S31] https://devforum.roblox.com/t/eclipsed-demo-overview/3314505

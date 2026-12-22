# Stylized golden-hour open world research

Date: 2026-12-22. Pages were read through a summarising fetch tool, so recheck exact figures before they decide something. Nothing was tested in Studio.

Labels: [official] Roblox docs; [press] Japanese press report of a Nintendo CEDEC 2017 talk; [secondhand] write-up of a talk; [community] forum or video advice, untested; [snippet] seen only as a search result. Estimates, conflicts and unverified points are in section 6.

## 1. Lighting, atmosphere, sky

### Lighting

- No published numeric recipe for a Ghibli or Zelda look was found (see the sources below and section 6).
- [official] Outdoor tutorial values: ClockTime 17; Ambient and OutdoorAmbient (156,136,176); EnvironmentDiffuseScale 1; EnvironmentSpecularScale 1; Atmosphere Density 0.272, Haze 1, Color (85,78,54); campfire PointLight Range 48, Brightness 2, Color (255,179,73); LightingStyle Realistic. https://create.roblox.com/docs/tutorials/use-case-tutorials/lighting/enhance-outdoor-environments.md
- [official] Lighting.Technology is deprecated. LightingStyle Soft is the stylized look, Realistic the naturalistic one. PrioritizeLightingQuality true keeps shadows as quality drops; false keeps view distance. https://create.roblox.com/docs/reference/engine/classes/Lighting.md
- [official] ShadowSoftness (0 hard, 1 soft) works only with Realistic. ExposureCompensation changes exposure. https://create.roblox.com/docs/environment/lighting
- [community, 2023] "Cartoony" values: Brightness 2.5, ExposureCompensation 0.1, ShadowSoftness 0.05. https://devforum.roblox.com/t/lighting-settings-for-cartoony-style/2167959
- [community, 2023] For golden hour, tune ColorShift_Top, OutdoorAmbient, Ambient, ExposureCompensation; sun colour about 3000K. https://devforum.roblox.com/t/how-do-i-get-a-golden-hour-effect-with-lighting/2569475
- [community, 2026 video] Realistic; slightly more Brightness; tinted ambients; Density 0.3-0.4, Offset 0; a little Glare and darker Haze; more Bloom; some SunRays; ColorCorrection matters most (soft tint, more saturation and contrast). https://www.youtube.com/watch?v=vkEXLmRAQgs
- [community, 2026 video] HDRI sky first, then lower Density, blue-tinted ambients, warm ColorShift_Top, low EnvironmentDiffuseScale, Realistic, slight ColorCorrection, low-threshold small Bloom, far-only DepthOfField. https://www.youtube.com/watch?v=adgCWET34rU

### Atmosphere

- [official] Density hides distant objects and changes how the skybox reads. StartDistance (default 0) in the low hundreds keeps the foreground clear (sample: 250). High Offset keeps a horizon silhouette; low Offset blends distance into the sky but the skybox can show through. https://create.roblox.com/docs/environment/atmosphere
- [official] Glare needs Haze above 0. Decay (hue away from the sun) needs Haze and Glare above 0. Color is stronger at high Haze. https://create.roblox.com/docs/environment/atmosphere

### Sky and clouds

- [official] Clouds works only under Terrain. Controls are Cover, Density, Color and Enabled; drift follows GlobalWind. https://create.roblox.com/docs/environment/clouds.md and https://create.roblox.com/docs/reference/engine/classes/Clouds
- [community] Clouds has no height, shape or layer control, can look like muddy noise and disappears at distance or low rendering; some use skyboxes instead. https://devforum.roblox.com/t/expanding-cloud-atmosphere-controls-cloud-height-types-volumetric-fog/4196248
- [snippet] Other cloud options: mesh bases with static particles (https://devforum.roblox.com/t/creating-clouds/396117, https://devforum.roblox.com/t/how-to-make-stylized-foggy-clouds/2766781). Many BillboardGuis are heavy on mid-tier devices (https://devforum.roblox.com/t/custom-sunrays-being-unoptimisedalternatives/4523973).
- Suggested hybrid (judgement): paint anime cumulus into the skybox, add a light Clouds layer for motion, use a few mesh clouds only where players can reach them.

## 2. Open map layout

- [press] Triangle-shaped hills give a choice to go over or around, reveal distant targets slowly, and draw the eye to the apex, a good place for a reward. https://www.famitsu.com/news/201708/31140870.html
- [press] Three sizes: large for landmarks and guide lines, medium to block views and shape routes, small to prompt actions. Rectangles hide fully (surprises); trapezoids block and guide the eye. https://www.famitsu.com/news/201708/31140870.html and [secondhand] https://gist.github.com/idbrii/e39fe96279aa1670319bfa521d907399
- [press] Give each landmark a clear use and make it visible from towers, so reaching one reveals the next. Pull changes with size, player goal and time of day. https://www.famitsu.com/news/201708/31140870.html
- [secondhand] Keep the three scales distinct and mixed; curve paths; reveal landmarks in parts; use bowl terrain so players orbit them. https://www.blog.radiator.debacle.us/2017/10/open-world-level-design-spatial.html
- [secondhand, Ghost of Tsushima GDC talk] Something visible should draw the player every 30 seconds or less. Use tall skyline markers (smoke, a red tree, birds), shorter near markers and ground breadcrumbs; particles and sound help them read from far. https://gamedeveloper.com/design/a-taxonomy-of-weenies-the-landmarks-that-define-i-ghost-of-tsushima-i-
- Judgement: check every landmark silhouette from the main viewpoints at the chosen haze. When gliding or surfing, rely on large landmarks and ground lines (rivers, roads, glows).

## 3. Reusable modules and plugins

None installed; importing needs the owner's OK. Licence "none seen" means do not assume reuse rights. Store dates and prices came from https://apis.roblox.com/toolbox-service/v1/items/details

| Name | Use | Licence | State | Source |
|---|---|---|---|---|
| WindShake | Sways tagged parts | MIT | Pushed 2026-07 | https://github.com/boatbomber/WindShake |
| WindLines | Gust trails | None stated | Unknown | https://devforum.roblox.com/t/wind-shake-high-performance-wind-effect-for-leaves-and-foliage/1039806 |
| GlobalWind, Clouds | Built-in wind and clouds | Built in | Official | https://create.roblox.com/docs/environment/global-wind.md |
| Dynamic-Weather-Package | Weather | None (all rights reserved) | 2021, abandoned | https://github.com/DomTheMomRBLX/Dynamic-Weather-Package |
| Roblox-Weather-RealTime | Real-world weather | Unconfirmed (see 6) | 2022, stale | https://github.com/Noah-Haf/Roblox-Weather-RealTime |
| SimpleWeather | Weather | Free; licence unconfirmed | Unknown | https://devforum.roblox.com/t/simpleweather-v20-a-easy-to-use-weather-module/3626171 |
| Cull | Distance culler | Not checked | Unknown | https://devforum.roblox.com/t/cull-fully-typed-blazing-fast-distance-culler/3153221 |
| Nevermore | Module monorepo | MIT | Active, heavy dependency | https://github.com/Quenty/NevermoreEngine |
| Brushtool 2.1 | Paint and scatter | Free; none seen | Maintained | https://create.roblox.com/store/asset/2268520847 |
| AcesBrush | Weighted brush, paths | Paid, USD 5.99 | New | https://devforum.roblox.com/t/acesbrush-paint-foliage-rocks-and-props-onto-anything-plugin/4970170 |
| Foliage FX | Foliage painting | Paid USD 4.99; limited free Lite | 2025 | https://create.roblox.com/store/asset/74589035784227 |
| TerrainSuite | Biome terrain | Free; none seen | Low adoption; overwrites terrain | https://create.roblox.com/store/asset/117295054452350 |
| Surface Studio | Terrain with props | Not stated | Unknown | https://devforum.roblox.com/t/surface-studio-a-terrain-generator-plugin/4627097 |
| Archimedes 3.1.9 | Arcs, curved roads | Free; none seen | Stable, 2024 | https://create.roblox.com/store/asset/144938633 |
| ResizeAlign | Align faces | Free; MIT source | Maintained | https://github.com/stravant/roblox-resizealign |
| GapFill and Extrude | Fill gaps | Free; MIT source | Maintained | https://github.com/stravant/roblox-gapfill |
| QuickRoad | Road tool | Free; MIT per post | Deprecated, do not adopt | https://devforum.roblox.com/t/new-geomtools-plugin-quickroad-is-finally-here/2024127 |
| roblox-path-forge | Spline roads | MIT | New, unproven | https://github.com/AlexeyPentegov/roblox-path-forge |
| EasyTerrainGenerator | Terrain | MIT | Unproven | https://github.com/denimmm/EasyTerrainGenerator |

- Install by asset id: look-alike plugins from other publishers exist (https://create.roblox.com/store/asset/73984010354678, https://create.roblox.com/store/asset/107169739006571).
- Judgement: for a repeatable agent-driven build, a seeded Luau scatter and road script beats plugins. A short distance-checked BulkMoveTo loop is enough for tens of swaying trees.

## 4. Assets and Blender import

| Pack | Licence | Contents | Source |
|---|---|---|---|
| Quaternius Stylized Nature MegaKit | CC0 | 116 nature models; best fit for trees and rocks | https://quaternius.com/packs/stylizednaturemegakit.html |
| Quaternius Medieval Village MegaKit | CC0 | 304 modular building parts | https://quaternius.com/packs/medievalvillagemegakit.html |
| KayKit Medieval Hexagon | CC0 1.0 (asks not to resell unmodified) | 200+ low poly, windmill, watermill; toy-like | https://kaylousberg.itch.io/kaykit-medieval-hexagon |
| Kenney Nature Kit | CC0 [snippet] | 330 low-poly nature assets | https://kenney.nl/assets/nature-kit |
| Kenney Fantasy Town Kit | CC0 [snippet] | 160 town assets | https://kenney.nl/assets/fantasy-town-kit |

- Check the licence per Quaternius pack: some use a licence that forbids redistributing raw assets. https://quaternius.com/license.html
- [official] Roblox requires rights to what you upload. https://create.roblox.com/docs/ip-licensing/faq
- [official] Max 20,000 triangles per mesh. https://create.roblox.com/docs/art/modeling/specifications
- [official] Textures PNG, JPG, TGA, BMP; normal maps OpenGL tangent space; UVs within 0:1; about 51 px per stud. https://create.roblox.com/docs/art/modeling/texture-specifications
- [official] FBX export: Path Mode Copy with Embed Textures, Apply Scalings "FBX Unit Scale", leaf bones off, no animation for static. https://create.roblox.com/docs/art/modeling/export-requirements
- [official] Importer: Double Sided off by default and costs performance; Scale Unit defaults to Studs, so check one asset against a character. https://create.roblox.com/docs/studio/importer
- [official] Foliage cutouts: AlphaMode Transparency; MeshPart.Transparency 0 for hard edges, at least 0.02 for semi-transparent. https://create.roblox.com/docs/art/modeling/surface-appearance
- [community] For fluffy trees, transfer normals from a sphere and duplicate flipped faces instead of DoubleSided. https://devforum.roblox.com/t/trying-to-make-stylized-trees-correctly/1359589
- [snippet] Vertex colours do not render under SurfaceAppearance, so bake gradients into the ColorMap. https://devforum.roblox.com/t/vertex-coloring-support-for-surfaceappearance/3981469
- SurfaceAppearance.Color tints one texture into several variants. https://devforum.roblox.com/t/full-release-surfaceappearance-tinting/3129960

## 5. Performance and streaming

- [official] Keep StreamingMinRadius 64 and TargetRadius 1024; use Opportunistic stream-out, PauseOutsideLoadedArea and Improved model streaming. https://create.roblox.com/docs/workspace/streaming
- [official] Use Persistent rarely (never streams out); Atomic for models scripts use as a unit; keep model extents under about 64 studs for LOD. https://create.roblox.com/docs/workspace/streaming/techniques
- [official] SLIM (Model.LevelOfDetail) for static far models: needs streaming, a saved place and Team Create; excludes animated, physics, Humanoid, runtime-made or runtime-changed models. Build scenery at edit time; split a windmill into a static body and separate sails. https://create.roblox.com/docs/workspace/streaming/slim.md
- [official] Example ceiling, not a hard limit: under about 1,000 draw calls and 1,000,000 triangles on a physical baseline device. https://create.roblox.com/docs/performance-optimization/design
- [official] Reuse identical mesh and texture to batch; most textures need 512 or less (1024 costs 4x); CastShadow off on small or far parts; decor CanCollide, CanTouch, CanQuery off; limit overlapping transparency. https://create.roblox.com/docs/performance-optimization/improve
- [official] RenderFidelity Automatic: highest under 250 studs, medium to 500, lowest beyond. https://create.roblox.com/docs/parts/meshes
- [official] Measure with MicroProfiler, Developer Console and Performance Stats. https://create.roblox.com/docs/performance-optimization/identify
- [official] ParticleEmitter caps at 400 particles/s, 100 on mobile; large overlapping particles cost fill rate. https://create.roblox.com/docs/effects/particle-emitters
- [official] GlobalWind moves terrain grass and clouds; particles need WindAffectsDrag and Drag above 0. https://create.roblox.com/docs/environment/global-wind.md
- Grass thins at low quality and turns off under tight memory, so the look must work without it. https://devforum.roblox.com/t/full-release-enabling-grasslength/3064300
- [community] One phone target: about 500 draws, 500k triangles, under 1.3 GB client memory. https://devforum.roblox.com/t/real-world-building-and-scripting-optimization-for-roblox/3127146
- [community test] 2,000 skinned bones cost 0.987 ms against 3.426 ms for BulkMoveTo on 2,000 parts. https://devforum.roblox.com/t/skinnedgrass-performant-interactive-foliage/3364812
- Judgement: Terrain for walkable hills, reused MeshParts for cliffs and arches, invisible box parts so arch openings stay open. Occlusion culling is automatic. https://devforum.roblox.com/t/occlusion-culling-now-live-in-roblox-client/3300953

## 6. Not confirmed

- Estimated starting preset (not a published recipe): ClockTime 17-17.5, Realistic, Brightness 2.5-3, Exposure 0.1, ShadowSoftness 0.05-0.2, lilac-blue OutdoorAmbient, warm ColorShift_Top, Density 0.27-0.35, Offset 0-0.25, Haze 1-2. No sourced Bloom, SunRays or ColorCorrection numbers.
- Conflicts: low EnvironmentDiffuseScale (https://www.youtube.com/watch?v=adgCWET34rU) against 1 in the official tutorial; Realistic against Soft as the stylized choice. Compare both.
- Estimated landmark spacing (30 s times assumed speed): walk 16 studs/s about 480 studs, sprint 28 about 840, glide 50-60 about 1,500-1,800. No sourced landmark heights, slopes or arch-framing rules.
- Estimated triangle budgets: grass 6-30; bush and small rock 100-500; large rock and common tree 800-3,000; hero tree up to 15,000; building module 200-1,500; house or windmill 3,000-8,000. No pack page states triangle counts.
- Cloud loss at low quality is [snippet] only, with no official quality level (https://devforum.roblox.com/t/dynamic-skies-are-getting-cloudy/869476).
- SLIM release status: the forum still says client beta (https://devforum.roblox.com/t/client-beta-introducing-scalable-lightweight-interactive-models-slim/4034709).
- WindShake speed is the author's own claim and the figures differ (400+ FPS in the README, about 220+ on the forum). No phone measurements.
- Roblox-Weather-RealTime licence: API says NOASSERTION; a search summary said CC0.
- Texture maximum: the official page says both 4096 and 1024 (https://create.roblox.com/docs/art/modeling/texture-specifications).
- Custom split normals on import: no official statement; test one tree.
- No cart model was confirmed in any pack. Kenney pages were not opened.
- Terrain against mesh performance has no current benchmark. Custom terrain material performance gains were rolled back on 2026-12-15, re-rollout aimed at early January (https://devforum.roblox.com/t/full-launch-publish-games-with-custom-terrain-materials-and-performance-improvements/4950620).
- A sensible limit of a few hundred moving parts on phones is an extrapolation, not measured.

# Map style guide

How to add or replace trees, rocks and buildings in the open world so they match the golden-hour meadow (the Golden Vale, west of the hub) and still run on phones. Full modelling rules: `docs/modeling-asset-spec.md`. Frame budgets: `docs/ROBLOX_VISUAL_AND_FPS_SPEC.md`. Sources: `docs/research/10_STYLIZED_OPEN_WORLD_RESEARCH.md`.

## The look in one paragraph

Big simple shapes, few small details. Yellow-green light on top, olive green in the shade, warm brown dirt, mauve-grey rock, cream plaster with dark timber. Large landmarks stand against a pale peach horizon, and the player can always see one. Stone and wood are matte; only flames and lit windows glow.

| Surface | Colour (RGB) | Material |
|---|---|---|
| Sunlit grass | 156, 178, 70 | Terrain `Grass`, blades on |
| Shaded grass, dense groves | 84, 110, 52 | Terrain `LeafyGrass` |
| Dirt path and square | 142, 104, 70 | Terrain `Ground` |
| Pillars, arch, cliffs | 132, 150, 205 (reads as mauve-grey) | `Sandstone`, no variant |
| Plaster | 240, 226, 196 | `Plaster`, no variant (the photo one reads dirty brown) |
| Timber | 170, 140, 115 | `WoodPlanks` with `Aev_AgedTimber` |
| Window at night | `GlowConfig.NIGHT_WINDOW` | tag `NightGlow`, never Neon |

## Placing things

- Hills: 150 to 400 studs apart, 15 to 60 high, slopes under 25 degrees, at least 40 studs of flat ground at the foot, so a run or a glide never stops dead.
- Trees: groups of 3 to 7, about 20 studs apart, off the crest and off the road. A lone tree is a signpost: use one on purpose.
- Landmarks: one large silhouette visible every 30 seconds of travel. Keep an arch at least 40 studs clear inside, with something worth reaching behind it.
- A hill, a wall or a grove should hide part of what comes next. Do not show everything from one spot.

## Polygon targets

Triangles for one model. Roblox refuses a mesh over 20,000.

| Model | Target | Upper limit | Notes |
|---|---|---|---|
| Grass clump, flower | 20 to 60 | 120 | prefer terrain grass; meshes only for accents |
| Bush, small rock | 150 to 400 | 800 | |
| Tree | 800 to 2,000 | 3,500 | trunk plus 4 to 8 round leaf clumps, not single leaves |
| Boulder | 300 to 900 | 1,500 | |
| Rock pillar, cliff, arch | 2,000 to 6,000 | 10,000 | split anything over 300 studs so it can stream |
| Cart, stall, well | 500 to 1,500 | 3,000 | |
| House | 2,000 to 5,000 | 8,000 | closed inside unless players enter |
| Windmill body | 3,000 to 6,000 | 9,000 | sails are a separate model |

The targets are this project's working estimates, not Roblox limits. Whole view on a phone: about 500,000 triangles and 500 draw calls, measured, not guessed.

## Textures

- Colour, Normal, Roughness and Metalness maps, PNG. 512 x 512 for most models, 1,024 only for a landmark or a sheet shared by a whole kit, 256 for small props.
- One shared texture sheet per kit. Every extra texture set is an extra draw call.
- Normal maps in OpenGL format (green points up). With DirectX maps, light looks as if it comes from below.
- Leaves: cards or clumps with a transparent ColorMap, `AlphaMode` Transparency. Keep leaf cards large and few: overlapping transparency is what slows phones.
- Paint the soft top-to-bottom light gradient into the ColorMap. That gives the painted look with no extra cost.

## Blender export

1. Real size in studs (one Blender unit is one stud). A player is about 5 studs tall, a door 7 to 8.
2. Apply rotation and scale (Ctrl+A). Origin at the bottom centre; for sails and wheels, at the axle.
3. Recalculate normals outside, remove doubles, no loose vertices, no overlapping faces.
4. One UV map, no unwanted overlaps, even texel density.
5. Names in the form `Tree_Oak_A`, `Rock_Pillar_B`. Leaves in a mesh whose name contains `Leaves`, so the builder can recolour them.
6. Export `.fbx` or `.gltf`, then run `art/pipeline/asset_check.py` from the shared tooling repo.

## Import checklist (Studio, 3D Importer)

- [ ] File scale unit: Studs. Compare the size with a player before going on.
- [ ] Import as one Model, `Anchored` on, `Double Sided` off (leaves may need it).
- [ ] Triangle count under the table's limit, no import warning left.
- [ ] `CollisionFidelity` Box or Hull; for a tree, only the trunk collides. Arches need PreciseConvexDecomposition or separate invisible boxes.
- [ ] `RenderFidelity` Automatic. Precise only for something a player stands next to all the time.
- [ ] `CastShadow` off for grass, flowers, small props and anything under 4 studs.
- [ ] A model that never moves: `LevelOfDetail` SLIM. One that moves (sails) stays out of SLIM. One that holds a `NightGlow` window: run `tools/world/slim_buildings.luau`, which puts its plain pieces in a SLIM child model `Slim`.
- [ ] `ModelStreamingMode` Atomic. Persistent only for skyline landmarks.
- [ ] No scripts inside the model. Behaviour comes from a tag (`docs/MVP-SPEC.md` lists them).
- [ ] Outside models: licence and source written in `docs/CREDITS.md` before the pull request.
- [ ] Put the model in the right ServerStorage kit, then place it from the area's builder in `tools/world/MapBuilder`.

## Swapping a model without breaking the map

The builder clones kit models by name, so a replacement with the same name and size is picked up on the next build. Hand edits inside `Workspace.Map.GoldenVale` are lost on a rebuild: change the config or the kit instead.

Command bar, Edit mode:

```lua
local B = require(game.ServerStorage.WorldTools.MapBuilder:Clone())
B("GoldenVale")           -- rebuild every prop from nothing (this is also the reset)
B("GoldenVale", "clear")  -- remove every model (dirt roads and the square stay until "hills" or "flat" rewrites the terrain)
B("GoldenVale", "hills")  -- write the hills into the terrain, then run B("GoldenVale") as a second command
B("GoldenVale", "flat")   -- back to the flat meadow, then run B("GoldenVale") as a second command
```

## Turning a windmill or any other model

Tag the moving model `Hover` and give it attributes. `HubFx` does the rest on each player's device.

| Attribute | Meaning | Windmill |
|---|---|---|
| `Hover` | must be true | true |
| `Spin` | degrees per second about the pivot's up axis | 20 |
| `HoverRange` | studs from the camera inside which it moves | 1400 |

Point the pivot's up axis along the axle.

## Streaming settings

These are the live settings; keep them unless a measurement says otherwise.

```lua
workspace.StreamingEnabled = true
workspace.StreamingMinRadius = 256    -- always loaded round the player: enough for combat and the next turn
workspace.StreamingTargetRadius = 600 -- loaded when the device can; past it only Persistent models and SLIM far copies are drawn
-- StreamOutBehavior Opportunistic: far areas are dropped as soon as they are out of range, which saves phone memory
-- Terrain.Decoration = true: short blades of real grass. The blade length is Terrain.GrassLength (0.1 to 1, ours 0.85)
```

If a phone runs out of memory, lower the target radius to 400 first, then thin the groves (`GROVES[n].n`). Do not lower the minimum radius: players would fall through ground that has not loaded.

## Grass: engine grass or meshes

Engine terrain grass is the default: it waves with the wind, needs no parts, and the engine thins it out with distance. Use mesh grass only for accents beside a path or a house, at most 40 clumps in one 100-stud square, no shadows, inside a model with SLIM. It does not move with `GlobalWind`.

## Before calling it done

1. Screenshots from the same fixed cameras before and after, at clock 16.5, noon and midnight.
2. Draw calls, triangles and frame time at graphics levels 21, 8 and 4, before and after.
3. Walk, ride and surf the road once: no blocked path, no floating or buried prop.

## Sky by height

Clouds are painted, not realistic volume: white tops, periwinkle (176, 188, 232) undersides, a flat base. From the ground they are flat images (`tools/make_sky_textures.py`, 1024x512, transparent); from above they are untextured meshes (`B("SkyClouds")` builds the four shapes). Heights, counts and sizes are in `CloudAtmosphereConfig`; the looks above the clouds are in `CloudAtmosphereController/Looks.luau`. See "Sky by height" in `docs/MVP-SPEC.md`.

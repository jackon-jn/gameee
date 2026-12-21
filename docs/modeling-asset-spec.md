# Modeling asset spec: reference-look kit (2026-12-18)

What to model next so the map matches the reference look (docs/art-direction-research.md section 7). This file adds only the asset list and the per-asset numbers; the general rules stay where they are:

- docs/design/PROPOSED_MODELING_STANDARD.md: silhouette first, geometry vs texture, bevels, triangle classes, pivots, UVs, defect checks.
- docs/design/PROPOSED_MATERIAL_AND_TEXTURE_STRATEGY.md: MaterialVariant tiling, trim sheets.
- docs/ROBLOX_VISUAL_AND_FPS_SPEC.md: frame budget, shadow budget, glow rule, quality tiers.

Status: spec only. No mesh in this list is built or uploaded yet (owner's choice, 2026-12-18: spec plus lighting, fog, VFX, material and placement work on the existing map).

## Hard limits (Roblox)

- 20,000 triangles per mesh.
- Texture memory grows with pixel area: 1024 costs 4x 512. Default 512; 1024 only for hero pieces seen up close; 256 for small props.
- Partial transparency only where needed (leaves, chains): SurfaceAppearance `AlphaMode = Transparency` with `MeshPart.Transparency = 0`.

## Asset list

| Asset | Region | Triangles per mesh | Texture | Collision | Notes |
|---|---|---|---|---|---|
| Gothic wall module (straight, 16 studs) | Hub, Noctis | 400-1,200 | shared stone trim sheet 1024 | Box | Reused everywhere; one upload, many copies |
| Gothic arch / doorway | Hub, Noctis | 1,500-4,000 | trim sheet | Default | Pointed arch silhouette reads from 30 studs |
| Buttress | Noctis | 800-2,000 | trim sheet | Hull | |
| Ruined wall end (broken top) | Meadows | 800-2,500 | trim sheet + moss tint via `SurfaceAppearance.Color` | Hull | Three variants by rotation, not by new meshes |
| Brazier (bowl + stand) | All | 600-1,500 | 512 iron | Box | Fire is the cel flame (`MapBuilder/Hearth.flame`) + a two-layer light: a PointLight core tagged `TorchFlicker` and a wide dim `FillLight` (both Shadows off; ranges from `VisualDirection.FILL_LIGHT`) |
| Lamp post | Noctis | 300-800 | 256 iron | Box | Glass is a separate small part with the `NightGlow` tag |
| Dead tree (3 variants) | Crimson Mire, Noctis | 1,500-4,000 | 512 bark | Hull (trunk only) | Bare branches are geometry; no leaf cards |
| Gargoyle | Volcanic, Noctis | 3,000-8,000 | 1024 hero | Box | Pivot at the base; sits on wall caps |
| Hanging chain run (8 studs) | Volcanic | 200-600 | 256 iron, alpha off | none | `CanCollide`, `CanQuery`, `CastShadow` off |
| Basalt column cluster | Volcanic | 1,000-3,000 | 512 basalt, dark, high roughness | Hull | Glow only from lava, never from the rock |
| Golden tree crown | World tree | up to 15,000 (split into 2-3 meshes) | 1024 hero | none on the crown | Far view uses the `FarGlow` proxy; the crown keeps the `FarGlow` tag |

## Rules for this kit

- Pivot at the base centre, footprint on the 2-stud grid, walls in 4-stud multiples (PROPOSED_MODELING_STANDARD section 6). Apply scale and rotation in Blender before export.
- One stone trim sheet per region, tinted per region through `SurfaceAppearance.Color` (Noctis blue-grey, meadow warm grey, volcanic near-black) so pieces instance and texture memory stays flat.
- Matte stone: high roughness, no Neon on stone. Glow only from flames, lamps, lava and thin inlays (glow rule in ROBLOX_VISUAL_AND_FPS_SPEC.md).
- `CastShadow` off on every piece under 4 studs on its longest side; `RenderFidelity` Automatic.
- Static groups that sit far from paths go in a Model with `LevelOfDetail = SLIM`; emitters and lights stay outside those Models.
- Every built object lives in `Workspace.Map.<Area>` with `Owner` set; code finds it by tag, never by path.

## Checks before an upload

1. The defect checks in PROPOSED_MODELING_STANDARD section 8 on the export: triangle count against the class above, pivot at base, applied transforms.
2. A close-up render, looked at before upload.
3. In Studio: the piece at 30 studs and at 250 studs in the region's preset; Shift+F2 draw calls before and after placing the copies.

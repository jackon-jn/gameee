# Proposed modeling standard

Status: proposal, 2026-12-15. Binding numbers for every factory asset. Source of rules: docs/design/REBUILD_PLAN.md §5, art/README.md, docs/research/06. Numbers marked **(estimate)** are starting values to tune on the first test assets; all others come from those documents. Why the old map failed: boxes with one bevel, no ornament, light grey walls (REBUILD_PLAN §1).

## 1. Silhouette first

1. Before any detail, build a blockout from the spec and render it from the 4 side angles and the top. Judge it in flat grey at 30 studs distance (the common close view of a plaza building) and at 120 studs.
2. Every module has **base, body, cap** (plinth, wall, cornice; base, shaft, capital; eave, roof, ridge). A module with only a body fails review.
3. The outline must change at least twice along its height or length (step, projection, taper). A plain box silhouette is allowed only for plaster infill.

## 2. Structural geometry versus texture

| Feature | Geometry or texture | Rule |
|---|---|---|
| Thickness of walls, frames, rails | Geometry | Never zero; stone 2 studs, timber 0.6-1.2 studs |
| Overhangs (cornice, eave, sill) | Geometry | Depth at least 0.4 studs (reads at 30 studs, estimate) |
| Recesses (windows, doors, panels) | Geometry | Depth at least 0.4 studs |
| Mouldings, columns, balusters, arches, roof courses | Geometry (profile sweeps, lathe) | Bevelled; segment counts below |
| Stone block joints, brick lines, wood grain, scratches, stains | Texture (normal + colour) | Under 0.4 studs: texture only |
| Fine carving on hero assets | Geometry for the 0.4+ relief, baked normal for the rest (route J) | One baked set per hero |
| Gold trim | Geometry for the strip, M_AntiqueGold for colour | No painted-on gold for any strip wider than 0.3 studs |
| Windows glass, lantern glow | Separate mesh in its own slot | Needed for `NightGlow`; one material per mesh |

Rule of thumb: if removing it would change the silhouette from 30 studs, it is geometry; otherwise texture. Ornament is geometry only where it changes the silhouette (REBUILD_PLAN §5).

## 3. Bevels, smoothing, normals

| Item | Value |
|---|---|
| Bevel, structural stone (walls, columns, plinth) | 0.25-0.4 studs, 1-2 segments |
| Bevel, trim and timber | 0.15-0.25 studs, 1 segment |
| Bevel, props under 3 studs | 0.15 studs |
| Every visible edge | bevelled (REBUILD_PLAN §5: 0.15-0.4) |
| Hidden or ground-contact faces | no bevel, no geometry (delete faces below the base plane) |
| Smoothing | smooth shading + **Weighted Normal** modifier applied; edges above **35 degrees** marked sharp (30-40 range; 35 is an estimate) |
| Round parts (columns, balusters) | lathe with 12 segments near, 8 at 30+ studs; 16 for hero columns |
| Normal export | glTF export keeps custom normals only if applied; whether Studio import keeps them is open (06 Q4); fallback is flat shading with bevels, which already reads well because of the 0.15-0.4 bevels |

The current `Asset.finish(shade_flat=True)` default stays valid for blockouts; production modules set `shade_flat=False` after the normal test passes.

## 4. Triangle budgets per class (soft limit; hard limit 20,000 per mesh, 06)

| Class | Budget per mesh (estimate) | Notes |
|---|---|---|
| Small trim, beam, post, brace, fascia | 250-600 | Straight runs are 1 module repeated |
| Wall, frame, panel, stairs, door/window frame | 600-1,500 | Window wall is the upper end |
| Column, arch, roof run, balcony, cornice set | 1,500-2,500 | Arch up to 2,500 |
| Large kit piece (gazebo base, bridge, arena wall) | 3,000-6,000 | One mesh per slot |
| Hero (book, anvil, kiosk, waystone) | 2,500-4,000, up to 8,000 | Above 8,000 needs a written reason |
| Filler props (barrel, crate, lantern, rock) | 200-800 | |
| Trees, canopy cards | 2,000-3,500 | Cards under 600 per cluster |
| Far landmark part | up to 15,000 | Split before 20,000 |
| Zone scene (hub) | under 1,000,000 triangles total, under 1,000 draw calls | Baseline from the Roblox performance article (06); mobile limits are not given |

Reuse beats variety: identical modules share one uploaded mesh (06: reuse meshes and textures; severe mobile memory limits).

## 5. LOD, RenderFidelity, collision

| Class | RenderFidelity | CollisionFidelity | Reason |
|---|---|---|---|
| Walls, pillars, plinths, stairs, balustrades | Automatic | Box or Hull | Convex enough; cheap |
| Columns, banners, lanterns | Automatic | Hull (banners: none, `CanCollide` false) | |
| Arches, door frames, bridge, gazebo base, gate | Automatic | Default or PreciseConvexDecomposition | Players pass through the opening; must stay concave |
| Roofs | Automatic | Box, or none if unreachable | |
| Trees | Automatic | Box on the trunk only; canopy no collision | |
| Rocks, cliffs | Automatic | Hull or Default | |
| Foliage cards, grass, flowers | Performance | none | |
| Hero props within 250 studs | Precise | Hull | Avoid Automatic dropping detail close up |
| Far landmarks | Automatic | none | Seen beyond 500 studs; `Skyline` |
| Static town blocks | Automatic + `Model.LevelOfDetail = SLIM` | per part | Only with StreamingEnabled and a saved Team Create place (06); whether this place meets that is not verified |

RenderFidelity Automatic switches at 250 and 500 studs (06). SLIM known issue: coplanar faces z-fight, keep 0.01 studs apart.

## 6. Pivots, naming, units

- 1 unit = 1 stud; Z up in Blender; pivot at the base centre; footprint snaps to the 2-stud grid; walls in 4-stud multiples (art/README.md, REBUILD_PLAN §5).
- Front faces Blender +Y, which is Roblox -Z.
- Meshes `<Asset>_<Slot>`; snap points `Snap_<Name>`; tag markers `Tag_<TagName>` in the manifest; module ids `family.name@version`. PascalCase for assets, no spaces.
- Apply scale and rotation before export; no negative scale.

## 7. UVs

| Class | UV rule |
|---|---|
| Tiling kit pieces, props on shared materials | Box-projected world scale, **1 UV = 8 studs**, as `uv_box` already does; UVs run outside 0-1 and tile |
| Hero assets with baked maps | One unique 0-1 layout, islands padded for mips (06 step 6), `uv_metrics`-style stretch check |
| Foliage cards | 0-1 atlas for the card sheet |
| Texel density (estimate) | about 50 px/stud for near, 25 for mid, 12 for far; derived from the Roblox size guidance 256 px / 5 studs (06) |

Whether UVs outside 0-1 tile under SurfaceAppearance is **not verified**; 06 states "everything in 0:1" for textures. MaterialVariant tiling is the path, and spike S1 proved it on box-projected MeshParts (2026-12-15). See PROPOSED_MATERIAL_AND_TEXTURE_STRATEGY.md.

## 8. Common defects and the check that catches them

| Defect | Check (lib/kit.py) |
|---|---|
| Over 20k or over budget triangles | tri count per mesh against class budget |
| Non-manifold edges, holes, zero thickness | non-manifold count, thickness probe (minimum wall 0.4) |
| Flipped normals, inverted faces | normals-outward test by ray from the bounds centre |
| Coplanar overlapping faces (z-fight) | overlap test of coplanar faces between meshes |
| Gaps between neighbouring modules | snap-pair distance at most 0.01 studs |
| Off-grid footprint, wrong pivot | bounds-on-grid and pivot-at-base tests |
| Wrong facing | orientation test (+Y front) |
| Missing UVs, stretched UVs | UV layer present, stretch ratio under 1.5 (estimate) |
| Duplicate or wrong names | naming regex, uniqueness |
| Ground-level hidden faces wasting tris | faces below Z = 0 deleted; counted |
| Detail too small to read | feature size test: smallest recess or overhang at least 0.4 or flagged texture-only |
| Material slot count over 1 per mesh | one-material-per-mesh test |

A check that was not run counts as failed (project rule). Checks are specified in PROPOSED_PARAMETRIC_MODULE_SYSTEM.md section 6.

## 9. Not verified

- The 0.4-stud readability threshold and the 35 degree sharp angle are estimates until three test assets are viewed in Studio at 30 studs.
- That Studio keeps weighted normals from glTF (06 Q4).
- That the 20,000 limit also binds in-experience MeshParts (06 Q5).
- Per-device texture and mesh memory on mobile.

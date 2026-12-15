# 06 Mesh, UV and material pipeline

Scope: how to turn source meshes (our own, or normalized free assets, see file 05) into Roblox MeshPart + SurfaceAppearance assets with the smallest toolset. Windows PC with Blender 5.3.1, Python 3.13, uv, Node 26.

Date seen for every source: 2026-12-15 unless stated. Labels: **Verified** = read from an official doc, license, or measured on this PC; **Community** = forum or third-party; **Estimate** = my inference, not measured. Where a doc page was blocked (Blender manual returned 403 to my fetcher), I introspected the installed Blender 5.3.1 through `bpy` instead and say so.

Project context already in the repo (Verified, read this session): `.claude/skills/roblox-blender-modelling/SKILL.md` requires one visible mesh per rigid motion group, one UV set inside 0:1, texel density in pixels per metre with a stretch check, deliberate UV stacking, padding for mip filtering, and a budget written before export. `art/pipeline/asset_check.py` checks triangles per mesh and total, non-manifold edges, loose verts, unapplied scale or rotation, and texture size against a `budgets` table. `scripts/uv_metrics.py` reports texel density and directional stretch. Nothing below replaces those checks.

## 1. What Roblox supports now

| Topic | Fact | Label and source |
|---|---|---|
| Triangles per mesh | "Individual meshes can not exceed 20,000 triangles." The page is the avatar/UGC mesh specification and gives no separate world-mesh limit, no vertex limit, no size limit | Verified, https://create.roblox.com/docs/art/modeling/specifications. Whether the 20,000 figure binds in-experience MeshParts is **not stated**; treat as the safe ceiling |
| Mesh import formats | .fbx, .obj, .gltf (and .glb in the glTF hierarchy table) | Verified, https://create.roblox.com/docs/art/modeling/studio-modeling (page title is "3D importer" content) |
| Importer settings | Scale Unit (default Studs), Merge Meshes, Invert Negative Faces, Make Double Sided, Ignore Vertex Colors, Use Imported Pivot, World Forward / World Up, Set Pivot to Scene Origin | Verified, same page |
| Textures with models | FBX and glTF carry basic and PBR textures and vertex colors | Verified, same page |
| Separate texture files | .png, .jpg, .tga, .bmp | Verified, https://create.roblox.com/docs/art/modeling/texture-specifications |
| Max texture size | The page says both "Roblox supports up to 4096x4096 pixel texture resolutions (4K)" and "up to 1024x1024 pixel spaces for texture maps" | Verified quotes, contradictory. Treat 1024 as the safe working size, 2048/4096 as unproven. A DevForum summary read the same conflict |
| PBR maps | Five: color (RGB), normal (RGB, OpenGL tangent space only), roughness (1-channel 8-bit), metalness (1-channel 8-bit), emissive mask (1-channel 8-bit) | Verified, https://create.roblox.com/docs/art/modeling/surface-appearance and texture-specifications |
| Emissive | Yes. `EmissiveMaskContent`, `EmissiveTint`, `EmissiveStrength` exist on SurfaceAppearance. Marketplace items must keep EmissiveStrength 0 to 40; in-experience creation support "planned" | Verified, https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance and surface-appearance page |
| AlphaMode | Enum values Overlay (0, default), Transparency (1), TintMask (2), Opaque (3). Opaque ignores color alpha and is in beta ("MaterialVariant Alpha Mode" beta feature). Transparency cuts out geometry (set MeshPart.Transparency 0 for hard cutouts like foliage). TintMask uses `SurfaceAppearance.Color` where alpha is visible | Verified, https://create.roblox.com/docs/art/modeling/surface-appearance; enum values https://create.roblox.com/docs/reference/engine/enums/AlphaMode |
| Pixel budget guidance | One 256x256 map per 2x2x2 unit of asset space, up to 1024x1024 for 8x8x8; rigid accessory non-albedo maps max 256x256 | Verified, texture-specifications. Written for avatar assets; use as a density hint, not a world rule |
| Suggested sizes in studs | 256 for 5x5 studs, 512 for 10x10, 1024 for 20x20 | Verified, texture-specifications |
| UV rules | One UV set, everything in 0:1, overlapping UVs allowed, one material per mesh | Verified, texture-specifications |
| Texture memory | "manually sizing textures before you upload them can improve memory usage in some situations"; "Built-in materials use far less memory than custom textures"; "Lower-end devices, particularly mobile devices, have severe memory limitations" and can crash out of memory; reuse meshes and textures instead of importing duplicates; the article's example baseline is under 1,000 draw calls and 1,000,000 triangles | Verified, https://create.roblox.com/docs/performance-optimization/design (md variant fetched). No per-device texture numbers are given |
| MaterialVariant | Instances in MaterialService; properties ColorMap, NormalMap, RoughnessMap, MetalnessMap, EmissiveMaskContent, EmissiveStrength, EmissiveTint, StudsPerTile, BaseMaterial, MaterialPattern, AlphaMode (marked Pending, not browsable). "Square textures work best." No texture-size, tile-count or variant-count limit is documented | Verified, https://create.roblox.com/docs/reference/engine/classes/MaterialVariant and https://create.roblox.com/docs/parts/materials |
| RenderFidelity | Automatic (default), Precise, Performance. Automatic switches by camera distance: under 250 studs Highest, 250 to 500 Medium, 500 or more Lowest. Precise ignores distance. Performance "may affect mesh visuals negatively" | Verified, https://create.roblox.com/docs/reference/engine/enums/RenderFidelity |
| LOD generation detail | Community says Automatic builds two lower levels at roughly half the triangles each and works best on untextured meshes; very simple meshes may refuse Automatic. Not in official text | Community, https://devforum.roblox.com/t/levels-of-detail-for-mesh-parts/280769 |
| CollisionFidelity | Default (approximate, supports concavity), Hull (convex hull), Box (bounding box), PreciseConvexDecomposition (most precise, not 1:1), Tunable (slider) | Verified, https://create.roblox.com/docs/parts/meshes |
| SLIM | Cloud-transcoded combined, multi-level models. Requires StreamingEnabled, a place saved to Roblox, and Team Create; set Model.LevelOfDetail = SLIM. Works best on static buildings, props and vehicles; runtime-changed or animated models and models with a Humanoid are excluded; known issues include z-fighting on coplanar faces (separate by 0.01 studs) and UV/texture shifts | Verified, https://create.roblox.com/docs/workspace/streaming/slim. The page states no cost |
| Blender add-on | Open source (MIT, last push 2026-04-20), links a Roblox account and sends objects to Studio via Open Cloud | Verified, https://create.roblox.com/docs/art/modeling/roblox-blender-plugin and https://github.com/Roblox/roblox-blender-plugin |

Implications: build to 1024 maps, one material per mesh, one UV set; use SurfaceAppearance for unique props and MaterialVariant for tiling ground and wall materials; use RenderFidelity Automatic by default and SLIM only for static town blocks once streaming is on.

## 2. Tool evaluation

Maintenance dates come from `gh api` and PyPI queries made on 2026-12-15 (Verified).

| Tool | License | Maintenance | Windows | Headless / scripting | What it adds over Blender alone |
|---|---|---|---|---|---|
| Blender 5.3.1 native | GPL (the tool); our exported data is ours | Active | Installed | `blender -b --python`; every operator below confirmed present via `bpy` | Baseline |
| Material Maker | MIT | v1.8 released 2026-10-25 | Yes (Godot app) | Has a CLI export; I did not verify its flags (Estimate) | Procedural node-based PBR texture authoring with live preview. Blender shader nodes + bake can do the same; skip unless we want tileable stone/wood generators |
| MeshLab | GPL-3.0 | Release 2025.07 (2025-07-22), repo pushed 2026-11-02 | Yes | GUI, plus PyMeshLab | Quadric edge-collapse with texture/boundary preservation, mesh repair filters. Mostly duplicates Blender Decimate |
| PyMeshLab | GPL-3.0 (PyPI classifier GPL3; repo license GPL-3.0) | 2025.7.post1 released 2026-01-30 | Wheels for cp310 to cp314 incl. 3.13 (Verified, PyPI) | Pure Python, headless | Same filters scripted outside Blender. GPL matters only if we distribute the tool, which we do not |
| Instant Meshes | BSD 3-clause plus an enhancements paragraph (GitHub reports "NOASSERTION"; I read the license text) | Last push 2022-01-03; no recent release | Binaries from the project page (not verified) | GUI app; command-line batch exists (Estimate) | Field-aligned quad remesh with strong edge control. Blender's built-in QuadriFlow covers the common case |
| xatlas | MIT | Last push 2024-06-16; Python wrapper 0.0.11 | Wheels incl. cp312, cp313 not listed in the PyPI check (Estimate for 3.13) | Library, Python wrapper | Better automatic atlas charts and packing than a naive unwrap. Blender 5.3 has its own packer and Smart UV, so only worth it for bulk unattended unwrap of dense scanned meshes |
| Open3D | MIT (PyPI) | 0.20.0; repo pushed 2026-12-13 | cp313 wheels listed on PyPI | Python | Point-cloud and surface reconstruction, mesh simplification. Not needed for authored game meshes |
| trimesh | MIT | 5.2.5; repo pushed 2026-12-15 | Pure Python | Python | Loading, validating, hashing and measuring meshes in CI without Blender: watertightness, bounding box, tri count. Cheap to add for repo checks |
| glTF Transform | MIT | Pushed 2026-12-10 | Node (we have Node 26) | CLI and API | Texture resize, dedupe, prune, quantize on .glb files. Roblox does its own import; value is only as a validator or batch resizer |
| Quad Remesher | Paid commercial plugin | n/a | n/a | n/a | **EXCLUDED** (cost) |
| QuadriFlow (in Blender) | Upstream repo has no declared license (NOASSERTION), last push 2019; the Blender integration is part of Blender | Maintained as part of Blender | Yes | `bpy.ops.object.quadriflow_remesh` | The no-cost replacement for Quad Remesher, with limits (below) |

Alternatives to Quad Remesher that are free: Blender QuadriFlow (built in), Instant Meshes (BSD), and the Voxel remesh modifier for sculpt cleanup. I did not research other tools (for example QuadWild) and do not recommend them without a test.

### Blender features confirmed on this PC (Verified by running `bpy` introspection on 5.3.1)
- **Decimate modifier**: types COLLAPSE, UNSUBDIV, DISSOLVE (Planar). Properties include ratio, use_symmetry, vertex_group, use_collapse_triangulate, angle_limit, delimit, use_dissolve_boundaries, face_count.
- **Remesh modifier**: BLOCKS, SMOOTH, SHARP, VOXEL.
- **QuadriFlow operator**: `use_mesh_symmetry`, `use_preserve_sharp`, `use_preserve_boundary`, `preserve_attributes`, `smooth_normals`, `mode` and `target_faces`/`target_ratio`/`target_edge_length`, `seed`.
- **Smart UV Project**: `angle_limit`, `margin_method`, `rotate_method`, `island_margin`, `area_weight`, `correct_aspect`, `scale_to_bounds`.
- **UV pack_islands**: `shape_method` CONCAVE, CONVEX, AABB; `rotate_method` ANY, CARDINAL, AXIS_ALIGNED(+X/Y); `margin_method` SCALED, ADD, FRACTION; `merge_overlap`, `pin`, `scale`, `udim_source`. The packer is built in.
- **Bake operator**: `type`, `use_selected_to_active`, `max_ray_distance`, `cage_extrusion`, `use_cage`, `normal_space`, `margin`, `margin_type`, `uv_layer`, `save_mode`. Cycles required for normal, AO and diffuse bake (Estimate from standard Blender behavior; the `type` enum values were not enumerated in the check).
- **Export**: glTF (`export_scene.gltf`) and FBX (`export_scene.fbx`) operators exist; the glTF exporter is Khronos glTF-Blender-IO, Apache-2.0, pushed 2026-12-13 (Verified, gh).
- Bevel, Weld (Merge by Distance and the Weld modifier), Weighted Normal and Geometry Nodes exist in Blender; I did not enumerate them this session (Estimate, standard features).
- Not verified: how each remesh or decimate preserves multiple UV maps and material boundaries in 5.3.1. Test on a sample (section 4).

Conclusion: Blender alone covers every step. The only add-on that earns its place is **trimesh** (headless checks outside Blender) and, optionally, **glTF Transform** (batch checks). PyMeshLab, Instant Meshes, xatlas, Open3D and Material Maker are optional experiments, not requirements.

## 3. Retopology vs decimation vs procedural rebuild

| Criterion | Automated retopology (QuadriFlow, Instant Meshes) | Controlled decimation (Decimate collapse / planar) | Procedural rebuild (modeling the low-poly shape on purpose, Geometry Nodes, modifiers) |
|---|---|---|---|
| Silhouette | Can drift or round off sharp corners; thin parts (railings, banners) may be lost | Preserves the original outline best at moderate ratios; collapses small features first | Exact: you author it |
| UV integrity | New topology means UVs and attributes must be re-created or baked; QuadriFlow has `preserve_attributes`, but I did not verify UV carry-over | Collapse tries to keep UV seams only with options; boundaries can still shift; check with uv_metrics | Clean: UVs are made for the final mesh |
| Normals / hard edges | Produces smooth quad flow; hard edges need `use_preserve_sharp` and often a bake to restore | Triangles with inconsistent normals; needs re-set of sharp edges and weighted normals | Controlled by design |
| Material boundaries | Not preserved by default (Estimate) | Weakly preserved; vertex group helps | Controlled |
| Best input | Organic sculpts and scans | Dense scans or sculpt-baked props where silhouette matters | Architecture, trim, props with straight edges (our whole style) |
| Cost per asset | Low if it works, high when it needs cleanup | Low | Highest first time, lowest when parametric |

Estimate: for chunky stylized architecture, procedural rebuild plus a Bevel + Weighted Normal pass beats decimation and retopology, because the hard-surface, trim-sheet look depends on exact planar faces and consistent edge widths that automated tools smooth away. Decimation is the right tool for free scanned rocks and organic shapes. Retopology is only worth it for organic hero sculpts we author ourselves.

## 4. Recommended minimal toolset

Required: Blender 5.3.1 (Python), `asset_check.py`, `uv_metrics.py`, the official Roblox Blender add-on for upload.
Add: `trimesh` for headless CI checks (install later, with approval; I installed nothing).
Optional trials, only if a test asset shows Blender alone fails: PyMeshLab (collapse with texture preservation), Instant Meshes (organic retopo), Material Maker (procedural stone).
Skip: Open3D (no need for scans or point clouds), xatlas (Blender packer is enough), Quad Remesher (paid).

### Per-asset processing order (Estimate, built on the repo skill)
1. Intake: record source, license, real dimensions, pivot, target view distance and texel density (px/m) before touching the mesh.
2. Clean: delete original materials, apply scale/rotation, merge by distance, remove loose geometry and internal faces, fix flipped normals.
3. Shape: scale to the studs convention; procedural rebuild or controlled decimation to the triangle budget (stay far below 20,000; chunky style needs hundreds to a few thousand per prop, Estimate).
4. Edges: bevel by edge role, set sharp edges, add Weighted Normal; check hard edges survived triangulation.
5. Consolidate: join pieces that share one rigid motion group; one material slot.
6. UV: single UV set; Smart UV Project or manual seams, then pack with the built-in packer (CONCAVE shape, margin set from texture size); trim-sheet assets are placed on shared islands instead. Run `uv_metrics.py`.
7. Texture: bake or assign from trim sheets: color, normal (OpenGL tangent), roughness, metalness, emissive mask when needed; 1024 or smaller, dilated margin for mips; convert to the formats Roblox accepts.
8. Collision and LOD choice: pick CollisionFidelity (Hull or Box for most props; Default or PreciseConvexDecomposition only where players pass through an opening) and RenderFidelity (Automatic default).
9. Export: glTF or FBX with one object per motion group; re-open in a fresh Blender process and compare dimensions, UVs and material count.
10. Validate: `asset_check.py`, then add-on upload, then check the real MeshPart in Studio (scale, SurfaceAppearance, collision, console clean). A file round trip does not prove Studio rendering.

## 5. Open questions to test with one sample asset
1. Does Roblox downscale textures larger than 1024 on import, and what do 2048 and 4096 cost on a phone? The docs conflict and give no mobile numbers. Measure in Studio on a test place.
2. Does QuadriFlow `preserve_attributes` carry UVs and material indices?
3. Does Decimate collapse keep UV seams within our density tolerance at ratio 0.5?
4. Does glTF export keep Blender's Weighted Normal result and the sharp edges in the Studio import?
5. Is the 20,000 triangle limit enforced for in-experience MeshParts, or only avatar items?
6. Are there MaterialVariant per-place memory limits not shown in the docs?

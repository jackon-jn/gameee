# Proposed asset router

Status: proposal, 2026-12-15. Consistent with docs/design/REBUILD_PLAN.md §5 (procedural first, no generative AI in the core path). Evidence: docs/research/01, 03-06; inventory: docs/research/08. A route is chosen per asset class once, written in the asset spec, and changed only through the fallback rule below.

## 1. The ten routes

| Route | Name | What it is | Hardware on this PC (4 GB VRAM, 16 GB RAM) | Status |
|---|---|---|---|---|
| A | Procedural (Blender Python) | One script builds one asset with `lib/geo.py` and `lib/kit.py` (bmesh, lathe, sweep, noise). | CPU; Blender 5.3.1 headless, already used | **Core** |
| B | Parametric module | A function of named parameters that yields a whole family (wall, arch, roof run). Output is an `id@version` with snap points. | CPU | **Core** |
| C | Geometry Nodes | Node-tree generators driven by bpy (scatter, arrays, curves). | CPU; Blender only | Optional; nothing depends on it |
| D | Image-to-3D | Local or hosted model turns one image into a mesh. | Published minimums 5-6 GB or more (04); none verified at 4 GB | Experimental only |
| E | Text-to-3D | Roblox Studio `generate_mesh`, hosted. | None local; free, beta, output terms not stated (04) | Silhouette probe only |
| F | Multiview reconstruction | Several generated views fused into a mesh. | Over 4 GB or non-commercial/AGPL (04 §3.2) | **Not used** |
| G | Free CC0 asset adaptation | A CC0 mesh from KayKit, Quaternius, Kenney, Poly Haven, normalised to our materials and scale (05 §4). | CPU | Core for cheap props only |
| H | Kitbash from our own modules | Assembly of B outputs and A parts into a bigger object (building, gate, tower). | CPU | **Core** |
| I | Hybrid | Procedural base plus detail from route J or a CC0 ornament; generated detail only after the benchmark. | CPU; Cycles bake needs the GPU | Core without generated detail |
| J | High-to-low bake | Dense procedural sculpt baked to normal/AO on a clean low mesh (Cycles). | One GPU job at a time; 1024 maps fit 4 GB (01 estimate) | Core, hero assets only |

Core path = A, B, H, I (without generated detail), J, G. It needs no generative AI, no network and no GPU beyond a Blender bake.

## 2. Choosing a route

1. Is it a family with many sizes that must tile on a 2-stud grid (walls, roofs, timber)? **B**.
2. Is it a one-off silhouette that code can describe (banner, lantern, tent, tree)? **A**.
3. Is it a larger object made of existing modules (house, gate, tower, castle)? **H**.
4. Does it need carved or sculpted detail that geometry cannot afford (book cover, anvil face, crest)? **I** with **J**.
5. Is it a plain generic prop (barrel, crate) and a CC0 pack already has it? **G**, only if normalising costs less than building (05: pull a pack only for 20+ pieces; otherwise build).
6. Never reach for D, E, F to meet a deadline. They enter only through a benchmark (PROPOSED_ASSET_FACTORY_ARCHITECTURE.md, section 7).

## 3. Per asset class

| Class (inventory rows) | Best route | Why | Alternatives | Hardware | Risks | Fallback |
|---|---|---|---|---|---|---|
| Stone modules: wall, corner, pillar, column, arch, window/door frame, cornice, plinth, balustrade, stairs | B | Exact grid, thickness, shared texel density, tiling; the old map failed on boxy kits (REBUILD_PLAN §1) | A for one-offs; G as shape reference only (05) | CPU | Looks generic if mouldings are weak; seams between modules | A with fewer mouldings; hand-tune one hero module |
| Gazebo base, bridge | B + H | Round dais and span are parameter sweeps of module parts | A | CPU | Round shapes break the 2-stud grid; snap points off | Build as A, accept off-grid and record it |
| Carved trim (frieze, rune band, moulding) | B + J | Geometry carries the 0.4-stud relief, a baked normal carries the fine carving | Texture only on a trim sheet | Bake: GPU, one job | Normal map shading differs in Studio (06 open Q4) | Geometry-only relief at 0.2-0.4 studs |
| Timber modules: beam, post, brace, frame, panel, balcony, railing, sign frame | B | Boxes with bevels and joinery; fastest to build parametric (05 §3) | G (KayKit timber) as reference | CPU | Wood grain depends on the material, not the mesh | A with no joinery detail |
| Roof modules: tile runs, ridge, corner, dormer, chimney, fascia | B | Real tile courses and overhangs make the silhouette; courses come from parameters | A | CPU | High tri count from courses; hip/valley joins leave gaps | Courses as one stepped slab plus a texture |
| Royal and magic ornaments: banners, emblems, rune frames, gold ornaments, pedestals, spawn pad | A (frames B) | Small one-offs; shape from lathe, sweep, extrude | I+J for crests; G (ornament CC0) as source | CPU; bake for crests | Overly busy ornament that vanishes at 30 studs | Flat plaque with a baked normal |
| Hero: NarratorBook, WaystoneBook, Anvil | I + J | Few pieces seen up close; baked detail is worth it | A only (lower fidelity); D as bake source after benchmark | CPU + one bake | Bake bleeding at UV edges; weighted normals lost on export | A with extra bevel geometry, no bake |
| Hero: TrainingDummy, ArcheryTarget, map kiosk, quest board | A or H | Simple timber forms; kiosk and board are kitbashes of timber modules | G (CC0 targets) | CPU | Rig and Humanoid are added at assembly, not in the mesh | Parts built in Luau from the module sizes |
| Trees (oak, pine, golden World-Tree) | A | Trunk by sweep, canopy as noise-jittered blobs and leaf cards (the existing `ico` helper); seeds give variants | C for branch generation; G (Quaternius nature, CC0 kits only) | CPU | Canopy reads blobby; leaf-card overdraw | Smaller canopy of 3 blobs, no cards |
| Bushes, hedges, grass, flowers | A (hedge B) | Cards and clumps are trivial in code | C scatter | CPU | Overdraw on mobile (not measured) | Fewer cards, Neon-free flat clumps |
| Rocks and cliffs | A | Noise-displaced icosphere and slab; sharp planes for cliffs | D as bake source (benchmark); G (Poly Haven models are too dense, 05) | CPU | Rocks look repeated | More seeds, scale and rotation in placement |
| Small props: barrel, crate, lantern, fence, tent, campfire, stall, signpost | A (fence B, stall H) | Cheap; each under 1,000 tris | G when a CC0 pack matches the scale and style | CPU | Style mismatch of G packs (05 §4) | A |
| Arena ruins | B + H | Broken variants of the wall, arch and column modules | A | CPU | Breaks must stay manifold and thick | Intact modules with a cut-plane boolean |
| Far landmarks: volcano, castle, book tower, world tree, floating ruins | H (volcano, tree A) | Seen from 500+ studs; silhouette and colour matter, detail does not | A; E as a silhouette probe | CPU | Each part under 20k tris; `Skyline` parts must stay Persistent | Fewer parts, flatter shapes |
| Textures (not geometry) | see PROPOSED_MATERIAL_AND_TEXTURE_STRATEGY.md | CC0 maps and Roblox's own generator | Blender bake of our own | CPU or one bake | Licence and size limits | Roblox built-in Materials with Color only |

## 4. Fallback rule

- A check that fails after three fix passes (factory architecture, step 10) moves the asset one row down its Fallback column, not to another route.
- An asset whose route needs a missing capability (a spike answer, a bake that fails) is built by its fallback and marked in the manifest with `"route_note"`.
- D and E outputs are never shipped directly. Shipping requires the asset to pass the same checks as route A, a recorded licence, and an owner decision (PROPOSED_ASSET_FACTORY_ARCHITECTURE.md, section 7).

## 5. Why not the generative routes (evidence)

| Fact | Source |
|---|---|
| TripoSR needs about 6 GB; Stable Fast 3D about 6 GB; Hunyuan3D shape 6-10 GB; TRELLIS.2 24 GB; no source shows a 4 GB run | 04 §2.1, §6 |
| Hunyuan family excludes EU, UK (and South Korea for 2.1); Cube open weights are research-only; Zero123++ weights non-commercial; Era3D AGPL | 04 §2.1, §3.2 |
| Image-to-3D output is a source, never a deliverable: 100k+ triangles must be rebuilt under 20k with one UV set | 04 §1 |
| Studio `generate_mesh` output ownership and licence are not stated on the pages read | 04 §2.2 |
| Independently generated multi-view images do not describe one geometry | 04 §3.3 (estimate) |

## 6. Not verified

- Whether any local D route runs at all on this GPU with CPU offload (benchmark pending, owner allowed).
- Roblox Studio `generate_mesh` terms of use and triangle defaults.
- Geometry Nodes driven headless by bpy for the listed assets: not tested; route C is therefore optional.
- That G packs (KayKit, Quaternius, Kenney) still list the pieces named in 05 §3 (several pack contents are from memory).

## 7. Route use in the inventory (docs/research/08, estimate)

| Route in 08 | Distinct meshes | Share |
|---|---|---|
| B parametric | 90 | 43% |
| A procedural | 75 | 36% |
| H kitbash | 23 | 11% |
| B+J, A+J, I+J, B+H (combined) | 16 | 8% |
| A or G (barrel, crate) | 5 | 2% |
| Total | 209 | |

Route C, D, E, F have no primary asset. G is a choice only for the 5 barrel and crate meshes, and only if a CC0 pack matches without a normalisation pass longer than building them.

## 8. What every asset spec states before the build

1. Route letter and the fallback it drops to.
2. Size in studs on the 2-stud grid, pivot, snap points, tri budget, class (hero, kit, filler).
3. Material slots from the master list; mechanism per slot (MaterialVariant, SurfaceAppearance, plain).
4. Collision and RenderFidelity from the standard.
5. Tags the assemble step applies (docs/MVP-SPEC.md) and the zone it is placed in.
6. Reference image and the 30-stud silhouette check it must pass.
7. Source block: `own`, or CC0 with url and licence file.

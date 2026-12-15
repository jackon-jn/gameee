# Proposed asset factory architecture

Status: proposal, 2026-12-15. Implements docs/design/REBUILD_PLAN.md §5 exactly; nothing is added to its layout. Grows from `art/lib/common.py` (Asset builder, `uv_box`, `check`, `export_glb`, `render`). Routes: PROPOSED_ASSET_ROUTER.md. Module rules: PROPOSED_PARAMETRIC_MODULE_SYSTEM.md. Quality rules: PROPOSED_MODELING_STANDARD.md.

## 1. Layout (from the plan, no extra folders)

```
art/factory/
  lib/geo.py        profiles, sweeps (mouldings), lathe (columns, balusters), arches, roofs, timber, stone courses, ornament
  lib/mat.py        master material slots -> preview colour + Roblox Material + MaterialVariant name
  lib/kit.py        Asset builder, checks, GLB export, renders, manifest
  modules/*.py      one file per module family; each module is a function of named parameters
  build.py          blender -b --python art/factory/build.py -- <set>  ->  art/export/<set>.glb + renders + manifest
  manifest/<set>.json   committed
```

| File | Takes from common.py | Adds |
|---|---|---|
| `lib/kit.py` | `Asset`, `uv_box` (1 UV = 8 studs), `check`, `export_glb`, `render` | module-level checks (grid, snap, gap, orientation, tri budget per class), 5-view renders, hashing, manifest read/write |
| `lib/mat.py` | `PALETTE`, `material()` | the 11+ master slots with Roblox Material and MaterialVariant names; suffix table in art/README.md becomes the alias list |
| `lib/geo.py` | the idea behind `box`, `cyl`, `ico` | bevelled profiles, lathe, sweep, arch, roof course, timber joint, stone course, noise displacement |

`art/lib/common.py` stays untouched until no kit under `art/` imports it. `art/export/` and `art/renders/` stay gitignored (art/README.md). `art/pipeline/asset_check.py` named in 06 is **not in this repo** (checked: `art/` has no `pipeline` folder); `lib/kit.py` supplies the same checks and is the single check implementation.

## 2. Manifest (committed, one per set)

Per module/asset entry, all machine-written by `build.py`:

| Field | Content |
|---|---|
| `id` | `family.name@version`, for example `wall.window@1` |
| `params` | the full resolved parameter dict, canonical JSON |
| `seed` | integer; the only source of randomness |
| `hash` | first 12 hex of sha256 over canonical params + module source + `lib/*.py` source |
| `route` | A-J from the router; `route_note` if a fallback was used |
| `meshes` | per mesh: name, triangles, vertices, bounds (studs), material slot, UV range |
| `snaps` | named snap points (`Snap_*`) with local coordinates; the assemble step turns them into Attachments |
| `tags` | tags and attributes the assemble step applies (from docs/MVP-SPEC.md) |
| `collision`, `render_fidelity` | per class, from the standard |
| `source` | `{kind: own}` for everything we make; for anything else: url, author, licence name, licence URL, date downloaded, source file sha256, modifications |
| `upload` | `{assetId, uploaded_at, moderation_state, file_sha256}` or null |
| `checks` | last result per check, with the tool version |

`build.py` skips the upload when `file_sha256` is unchanged (03 §7, step 6). It refuses to write an entry whose `source.kind` is not `own` and whose licence is not CC0 (05: avoid CC-BY, CC-BY-SA, GPL, NC, ND). Raw non-CC0 originals never enter the repo (05 §1.4).

## 3. Reproducibility

- All randomness comes from `seed`; `build.py` calls `bpy.ops.wm.read_factory_settings(use_empty=True)` first (as `common.reset()` does).
- Same params + same source hash must give the same GLB triangle counts and bounds; step 7 builds twice and compares them. Byte-identical GLBs are not promised (not verified for the glTF exporter).
- The Blender version (5.3.1) and `lune`/`rojo` versions are recorded in each manifest entry.

## 4. Hardware rules (01)

- One GPU job at a time: Cycles bakes (route J) take a lock file `art/export/.gpu.lock` (gitignored) and release it on exit; `build.py` refuses a bake while it exists. Workbench renders and geometry builds use no GPU lock.
- At most two headless Blender processes while Studio is open (CPU 6 cores, RAM 15.8 GB).
- No bake or AI job during a measured Studio playtest (step 20).
- Bake maps at 1024 or lower (06: 1024 is the safe size; larger is unproven).
- Long bakes in batches with breaks (laptop GPU idles at 64 degrees C; throttling expected).

## 5. The 22 steps, request to placed in Roblox

| # | Step | Who / tool | Output and gate |
|---|---|---|---|
| 1 | Request | owner or Claude | Row in docs/research/08 (asset, zone, priority) |
| 2 | Reference | concept image (outside the repo), PROPOSED_ART_BIBLE.md, Blender blockout render | One reference per asset; silhouette sketch of base, body, cap |
| 3 | Route | router table | Route letter written in the spec |
| 4 | Spec with dimensions | Claude writes it | Width, depth, height in studs on the 2-stud grid, tri budget, slots, tags, pivot, snap points, collision. Gate: every number present |
| 5 | Module params | `modules/<family>.py` | Param set with defaults and ranges; new module only if no existing one covers it |
| 6 | Build | `build.py -- <set>` | In-memory meshes, one per slot, named `<Asset>_<Slot>` |
| 7 | Automated checks | `lib/kit.py` | Tris, non-manifold, UVs, naming, pivot, bounds-on-grid, snap, orientation, gap/overlap, rebuild-twice equality. Gate: zero FAIL |
| 8 | Renders | `kit.render` | Front, back, left, right at 25 degrees elevation plus top, in `art/renders/` |
| 9 | Review | Claude looks at the renders (never trust "done"); owner for P0/P1 heroes | Notes against the spec; silhouette readable at 30 studs |
| 10 | Fix loop | edit params or module, rerun 6-9 | At most 3 passes, then the fallback column of the router; Opus-level escalation if a Sonnet worker failed once (project rule) |
| 11 | Export GLB | `kit.export_glb` | `art/export/<set>.glb`; Blender +Y to Roblox -Z (art/README.md) |
| 12 | Asset check | `kit.check` on the re-imported GLB in a fresh Blender process | Dimensions, UVs and material count match the manifest (06 step 9) |
| 13 | Upload | Studio MCP `open_cloud_invoke` (Assets API: Model for GLB, Image for textures) | Operation polled until done; moderation state `Approved` required (delay not documented: not verified) |
| 14 | Record asset id | `build.py` writes `upload` into the manifest | assetId, state, file hash |
| 15 | Insert | `execute_luau` or `insert_asset` in the dev place | Model under `ServerStorage` (kit folder); read back, console clean |
| 16 | Assemble | `tools/world/assemble_kit.luau` pattern | Pivot, `Material` + `MaterialVariant` name, collision fidelity, Attachments from `snaps`, tags from `tags`. MeshParts keep one material each |
| 17 | Place | `tools/world/*.luau` | Placed by script from the layout (REBUILD_PLAN §3), never by hand in Studio |
| 18 | QA scan | `tools/world/qa_scan.luau` | Tags present, no floating or overlapping parts, no stray Anchored=false |
| 19 | In-game screenshot comparison | `screen_capture` from fixed cameras vs the references | Side-by-side with step 2 reference; differences listed, not "looks good" |
| 20 | Performance check | Studio MCP reads: part count, triangle estimate, memory read from Studio; Device Simulator at phone size | Within the zone budget; mobile texture memory is **not verified** (06) |
| 21 | Commit manifest | git, branch `jackon-jn/<topic>`, PR | Manifest, modules, tools/world changes; no GLB, no renders, no secrets |
| 22 | Done | report to the owner | What was verified with evidence; what was not; works-in-harness apart from reachable-in-play |

## 6. Licence rules

- `own` assets carry no licence. Anything else enters only as CC0 (Poly Haven, ambientCG, Kenney, KayKit CC0 packs, Quaternius CC0 kits; read the licence file inside each download).
- The licence record is the manifest `source` block. There is no separate provenance file.
- No CC-BY, CC-BY-SA, GPL, NC, ND content; no scraping of sites that forbid it (Poly Haven ToS, 05).

## 7. Generative AI intake (experimental only)

There is no adapter module, folder or placeholder. An experimental mesh from the benchmark (docs/research/09 §5) lives outside the repo. If it is kept, a normal module or an `A` script imports it as a bake or ornament source, `build.py` records its `source` block, and the output passes steps 7-12 like any other asset. A generative route becomes core only after the owner reads the benchmark.

## 8. Failure handling

| Failure | Response |
|---|---|
| Check FAIL after 3 passes | Router fallback; write the cause in LEARNINGS of the art skill that should have known it |
| Upload moderated or rejected | Record the state, do not place the id, rebuild a simpler mesh |
| `open_cloud_invoke` unavailable (no Studio open) | Queue the GLB; upload at the next Studio session. Unattended upload needs an API key kept in the environment, never in the repo (03) |
| SurfaceAppearance cannot be set by `execute_luau` (Plugin Security) | Rely on texture embedding in the GLB import, or a small Studio plugin (03 risk 2); spike S1 (passed 2026-12-15) showed MaterialVariants need neither: `generate_material` makes them in place |

## 9. Not verified

- Byte-for-byte GLB reproducibility.
- That `execute_luau` can create Attachments and MaterialVariants (reads and part edits are proven by earlier sessions; these two writes are not).
- Open Cloud rate limits and moderation delay.
- How empty nodes or named children in a GLB appear after Roblox import (hence snaps live in the manifest, not in the mesh file).
- The art bible (docs/design/PROPOSED_ART_BIBLE.md) is a proposal written in parallel; its colours and references were not read for this file.

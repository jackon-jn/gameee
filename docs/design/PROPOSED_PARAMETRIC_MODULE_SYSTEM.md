# Proposed parametric module system

Status: proposal, 2026-12-15. Lives in `art/factory/modules/*.py` and `lib/kit.py` (REBUILD_PLAN §5). Rules from art/README.md and the plan: 1 unit = 1 stud, pivot at base centre, 2-stud grid, walls in 4-stud multiples, one mesh per material slot, +Y in Blender is -Z in Roblox. Numeric limits marked **(estimate)** are starting values.

## 1. Module definition format

One Python file per family in `modules/` (`walls.py`, `columns.py`, `roofs.py`, `timber.py`...). Each module is one function plus one schema:

```
SCHEMA  = { "<param>": { type, default, min, max, step, unit, doc }, ... }
SNAPS   = [ "Snap_Left", "Snap_Right", ... ]          # names this module always emits
SLOTS   = [ "M_IvoryStone", "M_CarvedStone", ... ]    # material slots it may use
CLASS   = "kit" | "hero" | "filler"                   # selects the tri budget and UV rule
def build(asset, p, rng): ...                         # p = validated params; rng = seeded random
```

- `build.py` validates every param against `SCHEMA` before calling `build`; an out-of-range or unknown parameter stops the build with the parameter name. Defaults fill what a manifest omits.
- A module never reads global state, never writes files, and uses only `rng` for randomness (`rng = random.Random(seed)`).
- Module-to-module calls are allowed (a door wall calls the door-frame module) and are recorded as dependencies in the manifest for hashing.
- Dimensions are in studs and must satisfy the grid rules below by construction; `step` encodes them.

## 2. Parameter schema rules

| Field | Rule |
|---|---|
| `type` | `float`, `int`, `bool`, `enum` (list of names) |
| `step` | width, depth, height of footprints: 2 (walls: 4); thickness: 2 for stone, 0.2 for timber; detail sizes: 0.1 |
| `min/max` | chosen so the module stays under its tri budget and above the 0.4-stud feature rule (modeling standard §2) |
| Derived values | computed in `build`, never exposed as params (course count = height / course height, rounded) |
| Common params on every module | `seed` (int, default 1), `bevel` (default by class, standard §3), `lod` (`near` / `far`, changes segment counts only) |

## 3. Pivots, snap points, grid

- **Pivot**: origin at the centre of the base (x, y = footprint centre, z = 0). Floor-standing modules sit on z = 0; hanging modules (banner, sign) put the pivot at the mount point and say so in `doc`.
- **Footprint** snaps to the 2-stud grid: bounds min and max in x and y are multiples of 2 from the pivot (a 6-wide door frame is on-grid; a gazebo r 13 is the one named exception, recorded as `grid_exception` in its manifest entry).
- **Snap points**: empties named `Snap_<Name>` in Blender (for example `Snap_Left`, `Snap_Right`, `Snap_Top`, `Snap_RoofBase`) with position and outward direction. They are written to the manifest `snaps` list in local studs; the assemble step creates Roblox Attachments of the same names (how empties import is not verified, so the manifest is the source of truth).
- Snaps come in **pairs by name convention**: `Snap_Right` of one module meets `Snap_Left` of the next; `Snap_Top` meets `Snap_Base` (wall to roof, column to capital). A family declares which pairs it accepts.
- Orientation: the front of a module faces Blender +Y (Roblox -Z). Left and right are as seen facing the front.

## 4. Tolerances

| Rule | Limit |
|---|---|
| Gap between snapped neighbours | at most 0.01 studs (same figure as the SLIM coplanar separation) |
| Overlap between neighbours' solid volumes | none beyond the snap plane |
| Coplanar overlapping faces between two meshes | none (z-fighting); if unavoidable, separate by 0.01 studs |
| Minimum thickness anywhere | 0.4 studs (estimate) |
| Bounds vs grid | on grid, tolerance 0.001 |
| Floating point | bounds compared after rounding to 3 decimals |

## 5. Material slots, collision, ids, versions

- **Slots**: each module lists the master slots it may use (material strategy). One mesh per slot, named `<Asset>_<Slot>`. A module that needs glass or glow gets its own slot mesh so `NightGlow` can find it.
- **Collision**: the module declares a `collision` class (box, hull, default, precise, none) that the manifest carries to the assemble step (standard §5).
- **ID**: `family.name@version`, for example `wall.window@1`. The version is an integer in the module file and is bumped by hand whenever the output meaningfully changes.
- **Content hash**: first 12 hex of sha256 over canonical params JSON + module source + `lib/*.py` source + dependency module sources. Same id, same params, different hash means the code changed without a version bump: `build.py` prints a warning and records both.
- A placed asset is identified by `id@version` plus hash; replacing a module version leaves old manifests valid because the old entries keep their own hash and assetId.

## 6. Automated tests (run by `lib/kit.py`, step 7 of the workflow)

| Test | Passes when |
|---|---|
| Schema | every param present, typed and in range |
| Gap / overlap | for each declared snap pair, build both modules at their snap and check distance at most 0.01 and no volume overlap (voxel test at 0.1 studs, estimate) |
| Orientation | the front-most face centroid lies at +Y; after an in-memory glTF Y-up transform it lies at -Z |
| Bounds on grid | footprint on the 2-stud grid, pivot at the base centre |
| Tri budget | triangles per mesh under the class budget; hard fail above 20,000 |
| UVs | every mesh has one UV layer; tiling meshes have world-scale UVs (box projection), heroes 0-1 only |
| Non-manifold | zero non-manifold edges, zero loose vertices |
| Coplanar faces | none between meshes of the same asset |
| Thickness | minimum local thickness at least 0.4 |
| Naming | every mesh matches `<Asset>_<Slot>`, unique; every snap matches `Snap_<Name>` |
| Slots | at most one material per mesh; slot in the module's `SLOTS` |
| Determinism | two builds with the same params give equal triangle counts and bounds |

## 7. Worked example: wall segment with window (`wall.window@1`)

Class kit, route B, slots M_IvoryStone (body) and M_CarvedStone (frame, sill, plinth, cornice).

| Param | Default | Range / step | Meaning |
|---|---|---|---|
| `width` | 8 | 4-16, step 4 | Wall length along X |
| `height` | 12 | 8-20, step 2 | Wall height to top of cornice |
| `thickness` | 2 | 2-4, step 2 | Wall depth (Y) |
| `plinth_h` | 2 | 0-4, step 0.5 | Base course height; 0 removes it |
| `cornice_h` | 1.5 | 0-2, step 0.5 | Cap height; its projection is 0.6 |
| `course_h` | 2 | 1-3, step 0.5 | Stone course height used for block lines (geometry grooves 0.2 deep) |
| `window_w` | 3 | 2-6, step 1 | Opening width, centred, must leave 1 stud each side |
| `window_h` | 5 | 3-9, step 1 | Opening height |
| `sill_z` | 4 | 2-8, step 0.5 | Height of the sill above the pivot |
| `arch_top` | false | bool | Round-arched opening instead of square |
| `frame_w` | 0.8 | 0.4-1.2, step 0.1 | Frame face width |
| `frame_d` | 0.6 | 0.4-1.0, step 0.1 | Frame projection from the wall face |
| `reveal_d` | 0.8 | 0.4-1.2, step 0.1 | Depth of the recess behind the frame |
| `glass` | false | bool | Adds a separate window-pane mesh in the plain Glow slot for `NightGlow` |
| `bevel` | 0.25 | 0.15-0.4 | Bevel on structural edges |
| `seed` | 1 | int | Chips on block corners |

Outputs:

| Item | Value |
|---|---|
| Snaps | `Snap_Left` (x = -width/2), `Snap_Right` (x = +width/2), `Snap_Top` (z = height), `Snap_Base` (z = 0) |
| Footprint | width x thickness, on the 2-stud grid (width multiple of 4) |
| Meshes | `WallWindow_M_IvoryStone`, `WallWindow_M_CarvedStone` |
| Triangles (estimate) | about 1,400 total at defaults, budget 1,500 |
| Collision | Box (convex enough); the opening is not walkable, so no concave fidelity needed |
| Tags | none (a window glass mesh `WallWindow_Glow` is added when `glass = true`, for `NightGlow`) |
| Neighbour test | `wall.window@1` right snap meets `wall.plain@1` left snap at gap 0 within 0.01 |

## 8. Not verified

- Voxel overlap test cost and accuracy at 0.1 studs; thickness probe method (ray vs distance transform).
- That snap names survive GLB import (hence the manifest copy).
- The 0.4-stud thickness and 0.2-stud groove depth are estimates.
- Whether Blender empties exported to glTF could be used directly as Attachments.

# Proposed material and texture strategy

Status: proposal, 2026-12-15. Follows docs/design/REBUILD_PLAN.md §6 (master materials become MaterialVariants; Studio spike S1 decides; SurfaceAppearance is the fallback). Facts come from docs/research/05 and 06; where they leave a question open it is listed in section 7 as open. Colours and palette belong to the art bible (docs/design/PROPOSED_ART_BIBLE.md, a parallel proposal not read for this file), not to this file.

## 1. What Roblox supports (06, verified 2026-12-15)

| Mechanism | Where | Maps | Tiling | Fits |
|---|---|---|---|---|
| **MaterialVariant** | MaterialService, referenced by name from parts, MeshParts and terrain | ColorMap, NormalMap, RoughnessMap, MetalnessMap, EmissiveMask, `StudsPerTile`, `BaseMaterial`, `MaterialPattern`, `AlphaMode` (pending) | By `StudsPerTile` ("square textures work best") | Shared tiling surfaces: stone, timber, plaster, roofs, ground |
| **SurfaceAppearance** | child of one MeshPart | ColorMap, NormalMap, RoughnessMap, MetalnessMap, emissive mask (+ `EmissiveTint`, `EmissiveStrength`), `AlphaMode` Overlay/Transparency/TintMask/Opaque | One 0-1 UV set, overlaps allowed | Hero assets with baked maps, foliage cards, small-prop atlases |
| **Plain Material + Color** | any part | none (built-in) | built in | Far landmarks, Neon glow, fills. "Built-in materials use far less memory than custom textures" |

Limits to design for: one material per mesh; normal maps OpenGL tangent space only; roughness and metalness are 1-channel 8-bit; PNG/JPG/TGA/BMP files; image uploads under 8000 px per side through Open Cloud (03); 1024 is the safe working size.

## 2. Master material list

BaseMaterial is the Roblox built-in the variant replaces (and what shows if the variant fails). Existing suffixes from art/README.md are kept as aliases so old kits and `tools/world` keep working until replaced.

| Slot | Role | Alias (README suffix) | BaseMaterial | Mechanism | StudsPerTile | Maps |
|---|---|---|---|---|---|---|
| M_CarvedStone | trim, frames, mouldings, ornament carrier | Stone | Limestone | MaterialVariant; carved strips use SurfaceAppearance trim sheet | 8 | C N R |
| M_IvoryStone | wall bodies, columns, arches | WhiteStone | Limestone | MaterialVariant | 8 | C N R |
| M_WeatheredStone | plinths, ruins, rocks, cliffs, chimneys | DarkStone, Rock | Rock or Slate | MaterialVariant | 8 | C N R |
| M_DarkTimber | beams, posts, frames, fences | Timber | WoodPlanks | MaterialVariant | 4 | C N R |
| M_PlasterWall | infill panels, house walls | Plaster | Plaster | MaterialVariant | 8 | C N R |
| M_BlueRoofTiles | hub blue tile roofs | Roof | ClayRoofTiles | MaterialVariant | 4 | C N R |
| M_TerracottaRoof | tavern, farm roofs | RoofRed | ClayRoofTiles | MaterialVariant | 4 | C N R |
| M_SlateRoof | slate roofs, forge | DarkStone | Slate | MaterialVariant | 4 | C N R |
| M_Cobble | plaza, avenues | Cobble | Cobblestone | MaterialVariant on kerb and path meshes; terrain material for the plaza itself | 6 | C N R |
| M_Dirt | camp, yard, road | (terrain) | Ground | terrain material or MaterialVariant | 8 | C N R |
| M_Iron | hinges, straps, anvil, braziers | Iron, DarkMetal | Metal | MaterialVariant; anvil via SurfaceAppearance | 4 | C N R M |
| M_AntiqueGold | trim strips, ornaments, book edges | Gold | Metal | MaterialVariant for strips; SurfaceAppearance on heroes | 4 | C N R M |
| M_RoyalBlueFabric | banners, awnings, book cover | ClothBlue | Fabric | SurfaceAppearance (banner pattern); plain Material + Color on large awnings | n/a | C N R |
| M_AncientPaper | book pages, notices | Paper | SmoothPlastic | SurfaceAppearance (hero, baked) | n/a | C N R |
| M_MagicalCrystal | crystals, enchanting flame holder | Crystal | Ice | plain Material + Color, SurfaceAppearance on heroes | n/a | C R |
| M_RuneEmissive | rune pads, rune frames, waystone face | Rune | Neon | **plain Neon mesh** until emissive maps are proven in experiences | n/a | none |

Maps: C colour, N normal, R roughness, M metalness. Window panes and lantern glow use the plain `Glow` slot (Neon at night, switched by Ambience through `NightGlow`).

## 3. Which mechanism, by rule

1. Tiles across many meshes or sizes, no unique detail: **MaterialVariant**, referenced by the slot name, so a change updates every mesh.
2. Unique detail baked per asset (hero, crest, book, banner): **SurfaceAppearance**, 0-1 unique UVs, up to 1024.
3. Silhouette is all that matters (distance beyond 500 studs, flat colour, glow): **plain Material + Color**; no upload.
4. Foliage cards: SurfaceAppearance with `AlphaMode = Transparency` (06) and `MeshPart.Transparency = 0` for hard cutouts.
5. Open question S1 (below) decides rule 1. If it fails, rule 1 becomes SurfaceAppearance on the same UVs, which then must be fixed to 0-1 per-asset layouts, and kit UV scale changes (standard §7).

## 4. Trim sheets

When they help: a family repeats the same carved profile across many meshes (cornice, frieze, rune band, plinth, timber straps). One shared sheet means one upload and one draw-call material for all of them. They do not help for flat tiling bodies (use rule 1) or heroes (unique bake).

Rule: trim meshes are the only kit pieces with unique 0-1 UVs on a shared sheet, so they are separate meshes in the carved slot, built with route B+J (geometry relief at 0.4+ studs, baked normal for the rest).

| Band (stone sheet, 1024 x 1024, 8 bands of 128 px) | Content |
|---|---|
| 1 | ashlar blocks, plain |
| 2 | smooth dressed stone |
| 3 | cornice, dentil row |
| 4 | egg-and-dart moulding |
| 5 | rune band (inset, glow-free) |
| 6 | column fluting |
| 7 | rough plinth |
| 8 | gold inlay strip (metalness map) |

| Band (timber sheet, 1024 x 1024, 8 bands of 128 px) | Content |
|---|---|
| 1 | vertical planks |
| 2 | horizontal planks |
| 3 | beam end grain and side grain |
| 4 | carved bracket scroll |
| 5 | iron strap and rivets |
| 6 | rope wrap |
| 7 | pegged joint |
| 8 | dark rail with bevel highlight |

Band height of 128 px at about 50 px per stud is about 2.5 studs of surface (estimate; density from Roblox's 256 px per 5 studs guidance, 06). Bands sit with 8 px padding for mip bleed; a trim run uses one band at one U length.

## 5. Texel density, atlases, emissive

| Item | Target |
|---|---|
| Near (hero, modules seen under 30 studs) | about 50 px/stud (estimate; 06 gives 256 px / 5 studs for avatar items) |
| Mid (30-120 studs) | about 25 px/stud |
| Far landmarks | about 12 px/stud or plain Material |
| Tiling variant | 512 px per 8-stud tile (64 px/stud), 1024 only for M_CarvedStone and M_IvoryStone if S1 shows it pays |
| Small-prop atlas | one 1024 atlas per theme (camp props, market props, foliage cards); props use 0-1 UVs inside their cell; one SurfaceAppearance, so one material |
| Emissive | Neon plain parts for `NightGlow` (windows, lanterns) and rune pads; emissive masks only after Studio proves them in experiences (06: in-experience support "planned") |

## 6. Texture sources and licences

| Source | Use | Licence (05) | Rules |
|---|---|---|---|
| ambientCG | stone, plaster, wood, metal, fabric, ground colour/normal/roughness | CC0 1.0, raw files may be in a project | Use OpenGL normals; note the pack id in the manifest `source` |
| Poly Haven | same, plus HDRIs for Blender preview only (never uploaded) | CC0 | No scraping (ToS); manual download or documented API |
| Roblox Studio material generator (`generate_material`, `generate_texture`) | quick variants, first S1 test | output terms not stated on the pages read (04); not verified | Record `source: roblox-generated`; owner reads Roblox terms before shipping |
| Our own Blender bake (route J) and shader-node procedural maps | trim sheets, hero maps, banners, rune patterns | own | Draw gold and rune patterns ourselves so no third-party design is baked in (05) |
| Material Maker | optional procedural stone and wood | MIT tool, our output | Only if it beats picking from ambientCG (09) |
| SD 1.5 / FLUX images | concept only, not shipped textures | weight licences not read | Never uploaded without owner approval |

Never: CC-BY, CC-BY-SA, GPL, NC or ND textures (05 section 5). Raw non-CC0 sources stay out of the repo.

Pipeline for a tiling material: pick CC0 set, crop and make seamless (Blender or any script), adjust to the art-bible colour in the colour map only, set roughness range, check at 512, upload as Image, create the MaterialVariant by script, record ids in `manifest/materials.json`.

## 7. Open questions

| # | Question | How it gets answered |
|---|---|---|
| S1a | Does a MaterialVariant on a MeshPart with box-projected UVs (1 UV = 8 studs) tile at `StudsPerTile`? | Studio spike S1, one MeshPart |
| S1b | Does `Part.Color` tint the variant's ColorMap? | S1 |
| Q2 | Max texture size: the Roblox pages say both 4096 and 1024 (06) | Test import of 2048 and 4096 maps, compare memory in Studio |
| Q3 | Mobile texture memory per device | Device Simulator and a phone playtest; the docs give no numbers |
| Q4 | Can `execute_luau` create MaterialVariants and set SurfaceAppearance maps (Plugin Security)? | One scripted test; fallback: GLB texture embedding or a small plugin (03) |
| Q5 | Do UVs outside 0-1 tile under SurfaceAppearance? 06 says everything in 0:1 | S1 variant test on a SurfaceAppearance mesh |
| Q6 | Emissive masks inside experiences | one MeshPart test |
| Q7 | MaterialVariant count or memory limits per place (06 Q6) | not documented; watch memory while adding |
| Q8 | Does `AlphaMode` on MaterialVariant work (listed pending)? | skip; use SurfaceAppearance for foliage |

**Spike S1 passed (2026-12-15, Studio Play screenshots):** MaterialVariants made with Studio's `generate_material` (Aev_IvoryStone, 4 variants in `MaterialService.AssistantMaterials`, StudsPerTile 10) tile on Parts and on box-projected-UV MeshParts, and `Part.Color` tints them. No SurfaceAppearance fallback is needed for tiling materials. S1a and S1b are answered yes; Q4 is answered yes for MaterialVariants (`generate_material` creates them in place).

## 8. Upload count (estimate)

| Group | Images | Notes |
|---|---|---|
| 16 master materials, 3 maps each, plus metalness for gold and iron | about 50 | fewer if the Studio generator builds variants in place |
| 2 trim sheets (colour, normal, roughness; stone also metalness) | 7 | |
| Hero baked sets, at most 20, 3 maps each | up to 60 | metal heroes add a metalness map |
| Foliage and prop atlases | about 10 | |
| **Total** | **about 125-140 images, plus 15-25 model uploads** | Rate limits and moderation delay not verified (03) |

## 9. Not verified

- Everything in section 7.
- That `generate_material` creates a MaterialVariant in place (the plan says so; 03 lists the tool but 03-06 do not show its output).
- Texel-density numbers and band heights (estimates).
- Whether Roblox keeps 1024 maps or downsizes them on mobile.

# Proposed material guide

Status: PROPOSED, 2026-12-15. REBUILD_PLAN §6 says: master materials become MaterialVariants in MaterialService (tileable PBR maps), SurfaceAppearance on the same UVs is the fallback if Spike S1 fails. **Spike S1 passed (2026-12-15, Studio Play screenshots):** MaterialVariants made with Studio's `generate_material` (Aev_IvoryStone, 4 variants in `MaterialService.AssistantMaterials`, StudsPerTile 10) tile on Parts and on box-projected-UV MeshParts, and `Part.Color` tints them. No SurfaceAppearance fallback is needed for tiling materials. Memory cost per variant is still a target, not a fact.

Facts used from docs/research/06 (verified there from Roblox docs): MaterialVariant has ColorMap, NormalMap, RoughnessMap, MetalnessMap, EmissiveMaskContent, StudsPerTile, BaseMaterial; square textures work best; one material per mesh; texture size docs conflict (1024 is the safe working size, 2048/4096 unproven); built-in materials use far less memory than custom textures.

All hex colours, roughness and metalness values are estimates for the target look, to be tuned in Studio.

## 1. How to read the table

- **Base material**: the Roblox Material the MaterialVariant overrides (a variant is looked up by BaseMaterial plus name, then assigned by `MaterialVariant` string on a part).
- **Pattern scale**: studs per tile, matching StudsPerTile. Meshes use UV 1 unit = 8 studs; a tile that is smaller than 8 studs repeats inside that unit only if the map itself is designed for it. Decision for S1: set StudsPerTile = 8 for most and make the texture contain the right number of stones/boards.
- **CC0 source type**: category names only from ambientCG and Poly Haven, to be searched by hand; no asset IDs are named here. Check the licence of each download before use.
- **Roughness** in the 0-1 range, **metalness** 0 or 1 in practice.

## 2. The 11 master materials

| Material | Look (colour est.) | Rough | Metal | Studs/tile (est.) | Overrides base | CC0 source type | Use | Don't use |
|---|---|---|---|---|---|---|---|---|
| M_CarvedStone | Ivory #D9CFB8, fine pits, carved block joints about 2 x 1 studs | 0.7-0.85 | 0 | 8 (4 x 4 blocks of 2 studs) | Limestone | ambientCG "Bricks"/"PavingStones" blocks, Poly Haven "stone wall" | Gazebo, walls, columns, plinth faces, arches, steps | Ground paving, roofs, small props (too large a pattern) |
| M_IvoryStone | Cleaner lighter #E3DAC4, almost smooth, very fine grain; marble feel | 0.45-0.6 | 0 | 6 | Marble | ambientCG "Marble" | Hero pieces: gazebo columns, pedestal, book lectern, statues | Whole buildings (too bright, loses depth) |
| M_WeatheredStone | Grey-warm #9A917E with dark stains, moss spots | 0.85-0.95 | 0 | 8 | Slate or Cobblestone | ambientCG "Rock", "Bricks" (old) | Footings, ruins, standing stones, cliff bases, tower base | Clean civic pieces |
| M_DarkTimber | Deep brown #4A2F1E, vertical grain, matte | 0.7-0.85 | 0 | 4 (board about 1 stud wide) | WoodPlanks | ambientCG "Wood", "WoodSiding"; Poly Haven "wood planks" | Frames, posts, beams, doors, signs, fences, porch roofs | Floors outdoors (use Wood), roofs |
| M_PlasterWall | Warm cream #E4D8BC, soft pits and trowel noise | 0.9 | 0 | 8 | Plaster | ambientCG "Plaster", "Concrete" | Infill panels between timber | Ground floors (use stone), civic columns |
| M_BlueRoofTiles | Blue-grey slate #6F86A8 for far spires and optional civic accents | 0.55-0.7 | 0 | 6 | ClayRoofTiles | ambientCG "RoofingTiles" | Far castle spires, banner-blue roofs at civic hero pieces | Houses (houses use slate grey or terracotta below) |
| M_AntiqueGold | #D8A94A, soft shine, small wear | 0.3-0.45 | 1 | 4 (tiny decorative scale) | Metal | ambientCG "Metal" gold or bronze, scratched | Trim bands, finials, book corners, rune ring base | More than ~10% of a piece, whole buildings, fences |
| M_RoyalBlueFabric | #1F3E7A, woven weave, matte | 0.9 | 0 | 2 | Fabric | ambientCG "Fabric" | Banners, awnings, crest panels | Walls, large areas |
| M_AncientPaper | Cream #F1E3BD with ink-brown edge stains | 0.9 | 0 | 2 (page-sized) | SmoothPlastic | ambientCG "Paper" | Book pages, notices, map base | Walls, large surfaces |
| M_MagicalCrystal | Pale violet-cyan #B9A8FF, translucent look via Color alpha or Glass base | 0.1-0.3 | 0 | 4 | Glass or Ice | ambientCG "Glass" tinted, Poly Haven "ice/crystal" | Crystal grove, enchanting pedestal, ornament gems | Walls, roofs, big flat areas (cost of transparency) |
| M_RuneEmissive | Cyan-gold glyphs on dark stone, emissive mask only on glyphs | 0.7 | 0 | 4 | Slate or custom | Self-made glyph mask on a stone map | Pads, grimoire, rune door, standing stones, lintel bands | Everywhere (it is rare light): at most 2% of the frame |

## 3. Materials the plan also needs

| Material | Look (colour est.) | Rough | Metal | Studs/tile (est.) | Overrides base | CC0 source type | Use | Don't use |
|---|---|---|---|---|---|---|---|---|
| M_TerracottaRoof | #B5503A, curved barrel tiles, variation 10% | 0.6-0.75 | 0 | 6 | ClayRoofTiles | ambientCG "RoofingTiles" | East quarter, farm houses, guild hall | West quarter |
| M_SlateRoof | #656C76, flat shingles, staggered | 0.55-0.7 | 0 | 6 | Slate | ambientCG "RoofingTiles" (slate), "Slate" | West quarter roofs, tower caps | East quarter |
| M_CobblePaving | Grey #9B9486, stones 2 x 1.5, dark joints #6E685C | 0.85-0.95 | 0 | 8 | Cobblestone | ambientCG "PavingStones", "Cobblestone" | Plaza, avenues, bridge deck | Walls, steps (use M_CarvedStone) |
| M_DirtPath | Warm brown #8B6B45, small stones, no ruts | 0.95 | 0 | 8 | Ground or Mud | ambientCG "Ground", "Gravel" | Meadow road, training yard | Plaza |
| M_Iron | Dark #34343A, slightly rough; rust at edges optional | 0.45-0.65 | 1 | 4 | Metal | ambientCG "Metal" (dark, rough) | Door straps, hinges, anvil, chains, lantern frames, fence caps | Large areas (it is trim) |

Terrain (grass, rock) uses Roblox terrain materials or terrain material slots; they are not part of this mesh-material list. Terrain colours come from the art bible (lawn #6FA23F).

## 4. Mapping to the current suffix table (art/README.md)

| New material | Old suffix |
|---|---|
| M_CarvedStone / M_IvoryStone | Stone / WhiteStone / Marble |
| M_WeatheredStone | DarkStone / Rock |
| M_DarkTimber | Timber |
| M_PlasterWall | Plaster |
| M_BlueRoofTiles | Roof (old blue) |
| M_TerracottaRoof | RoofRed |
| M_AntiqueGold | Gold |
| M_RoyalBlueFabric | ClothBlue |
| M_AncientPaper | Paper |
| M_MagicalCrystal | Crystal / CrystalGlow |
| M_RuneEmissive | Rune (needs a mask map, not only Neon) |
| M_CobblePaving | Cobble |
| M_Iron | Iron |

The Studio placement script today sets Material and Color from the suffix; it needs to set the MaterialVariant name instead (code change not done in this proposal).

## 5. Technical decisions

- **Texture size**: 512 for all master maps first; raise to 1024 only for hero stone and timber after a mobile memory test. Docs conflict above 1024, so no 2048 until measured.
- **Maps per material**: Color, Normal, Roughness (all) plus Metalness for gold and iron; Emissive mask only for M_RuneEmissive and M_MagicalCrystal. Normal maps are OpenGL tangent space.
- **Tinting**: the plan expects the variant to take the part's Color (Spike S1). If it does, keep the maps neutral (light, low saturation) so one variant serves several colours. If it does not, bake colour into the maps and name variants per colour.
- **Variation**: break repetition by tile of at least 6-8 studs, vertex colour or part Color jitter of about 5% in value, not extra textures.
- **Mobile**: variants count against memory; keep the set to the 16 materials above and reuse. Do not add per-building textures.
- **Do not use**: Neon on large areas; Glass on walls; SmoothPlastic as final stone.

## 6. Spike S1 (done: passed, see the status line at the top)

1. Build a 40 x 10 x 2 box-projected MeshPart (from the factory) and assign M_CarvedStone as a MaterialVariant.
2. Check: does one tile equal StudsPerTile on all three axes? Does the variant take the part's Color? Do normals show under the sun at 20 degrees?
3. Same mesh with SurfaceAppearance for comparison.
4. Pass condition: tile scale correct within 10%, Color tint works, no visible seams at box-projection edges, console clean.
5. Record the result in docs/research/ and change this guide from "proposed" to "proven" or "fallback".

## 7. Open points for the owner

1. Approve gold use at under 10% of a piece (art bible) with M_AntiqueGold limited to trim.
2. Allow ambientCG / Poly Haven CC0 downloads (licence check per file) as the starting maps.
3. Confirm 512 as the first texture size.

## 8. Where each material goes in the hub (quick lookup)

| Area | Materials |
|---|---|
| Gazebo | M_IvoryStone (columns, pedestal), M_CarvedStone (dais, plinths), M_AntiqueGold (entablature, arches), M_RoyalBlueFabric (banners), M_AncientPaper (book), M_RuneEmissive (grimoire, pads) |
| Plaza and paths | M_CobblePaving, M_CarvedStone kerbs, M_WeatheredStone edge stones |
| West quarter | M_CarvedStone ground floors, M_DarkTimber, M_PlasterWall, M_SlateRoof, M_Iron (anvil, straps), M_MagicalCrystal (enchanting pedestal) |
| East quarter | M_CarvedStone, M_DarkTimber, M_PlasterWall, M_TerracottaRoof, M_RoyalBlueFabric (crest, awning), M_DirtPath (yard) |
| Far landmarks | M_WeatheredStone, M_BlueRoofTiles (castle spires); volcano and tree are terrain or special meshes |

## 9. Checks before a material is accepted (to run in Studio, none run yet)

1. Looks right on a flat wall, a column and a roof at 10, 40 and 120 studs.
2. No visible tiling pattern at 40 studs; no shimmer at 120 studs.
3. Colour is within the art bible palette after lighting, judged in the golden-hour setup.
4. Memory and frame time on a phone-size test do not regress against the plain Roblox material.

## 10. Built library (2026-12-15, in the Gameeee place, saved as version 226)

All 15 were made with Studio's `generate_material` (prompts asked for "plain, no pattern" stylized PBR). Each sits in `MaterialService.AssistantMaterials["Material: <name>"]` with three alternates `<name>1..3`. The suffix mapping lives in `tools/world/aev_materials.luau`; a Studio read confirmed every variant it names exists with the expected BaseMaterial (29 looks, 0 problems).

| Variant | BaseMaterial | Use | Verdict on the sample board |
|---|---|---|---|
| Aev_CarvedStone | Limestone | walls, steps (plaza flagstones moved to Pbr_Flagstone, see §11) | good |
| Aev_IvoryStone | Limestone | gazebo, book tower (suffix WhiteStone) | acceptable: reads as grey brick |
| Aev_WeatheredStone | Slate | foundations, ruins (DarkStone) | good, mossy |
| Aev_CobblePaving | Cobblestone | roads (Cobble), StudsPerTile 18 on all four variants | good after SPT 18 (at 10 it read as small tiles); cold, tint 225,210,190 |
| Aev_PathEarth | Ground | dirt yards and trails (Path) | acceptable: grey gravel, needs brown tint |
| Aev_PlasterWall | Plaster | upper floors | acceptable: slightly yellow |
| Aev_DarkTimber | WoodPlanks | timber frames, doors | good |
| Aev_SlateRoof | RoofShingles | blue-grey roofs (Roof) | acceptable: light, tinted darker |
| Aev_BlueRoofTiles | ClayRoofTiles | castle spires, accents | good |
| Aev_TerracottaRoof | ClayRoofTiles | east quarter roofs (RoofRed) | good |
| Aev_GoldTrim | Metal | trim under 10% of a piece | good |
| Aev_IronPlain | Metal | anvil, straps, hinges | good |
| Aev_BlueCloth | Fabric | banners, awnings (ClothBlue) | acceptable: bright, tinted darker |
| Aev_RuneStone | Slate | retired from the map 2026-12-17 (see §11) | very saturated cyan: read as loud neon bands |
| Aev_MagicalCrystal | Glacier | crystal grove only | busy cyan facets |

Rejected and regenerated as plain versions: Aev_RoyalBlueFabric (yellow lattice) -> Aev_BlueCloth, Aev_Iron (decorative swirls) -> Aev_IronPlain, Aev_AntiqueGold (floral relief) -> Aev_GoldTrim, Aev_DirtPath (too orange) -> Aev_PathEarth. The rejected folders were deleted. No ancient-paper variant was made: the book uses SmoothPlastic (suffix Paper).

Not verified yet: the §9 checks at 10/40/120 studs under golden-hour lighting, the texture size `generate_material` produces, and mobile memory. The tints in `aev_materials.luau` are first guesses to be judged on the real kit meshes.

## 11. Matte stone pass (2026-12-17)

The cyan rune-texture bands, pads and trims (Aev_RuneStone, Aev_CelestialRunestone and cyan Neon runes) read as cheap, noisy neon strips. They are gone from every Map area we own. Floors, kerbs, pads and trims now take matte looks from `src/shared/PBRMaterialRegistry.luau`, applied by `tools/world/matte_stone.luau` (details in `docs/spec/HUB.md`).

| Variant | BaseMaterial | Maps (CC0) | Studs per tile | Use |
|---|---|---|---|---|
| Pbr_Flagstone | Slate | old_stone_wall | 32 | plaza, yards, wall walks, decks |
| Pbr_MossCobble | Cobblestone | mossy_cobblestone | 12 | avenues, ramps, roads |
| Pbr_KerbSetts | Cobblestone | mossy_cobblestone | 6 | curved kerb bands, spawn pads |
| Pbr_DarkAshlar | Granite | volcanic_rock_tiles | 8 | pad rings, obelisks, pedestals |
| Pbr_InlayGold | Metal | Metal008 | 4 | thin carved inlay lines only |

Rules: stone looks stay desaturated (the spec checks saturation under 0.4); only `Firelight` may be Neon, for flame sources; rune detail is matte `InlayTeal`, never lit. Tried and rejected: slate_floor (navy and glossy on the plaza), slate_floor_03 (reddish brown), a normal map without a colour map (flat white plaster), a 36-stud gold disc in the gazebo (read as a glowing pool).

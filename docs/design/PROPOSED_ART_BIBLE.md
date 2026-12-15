# Proposed art bible: Aevrathos

Status: PROPOSED, 2026-12-15. Needs the owner's approval before it replaces any existing art rule. Derived from the concept image (docs/research/07_REFERENCE_ANALYSIS.md) and REBUILD_PLAN.md. All hex values and angles are starting estimates: lock them after the first lit hub test in Studio. Nothing here is proven in Studio yet.

## 1. Pillars

1. **Warm stone, dark wood, blue cloth, gold accent.** Four colour jobs, never more than that on one building.
2. **Silhouette first.** Every building reads as base, body, cap from 80 studs away and on a phone. Detail is secondary.
3. **Real geometry for anything that changes the outline.** Texture does the rest.
4. **Golden hour is the one lighting mood.** Warm key, cool shade, hazy blue distance.
5. **Ornament is earned.** Gold and runes mark civic and magic things only.
6. **Cheap to draw.** Few, reused, tiling-material meshes beat many unique detailed ones.

## 2. Palette

Percentages are of a typical hub screenshot (estimate). Hex values are estimates from the concept; Roblox lighting will shift them, so judge in Studio.

| Role | Name | Hex (est.) | Share | Used on |
|---|---|---|---|---|
| Base | Ivory stone | #D9CFB8 | 18% | Gazebo, plinths, tower, castle walls, ground floors |
| Base | Grey cobble | #9B9486 | 10% | Plaza, paths |
| Base | Lawn green | #6FA23F | 22% | Terrain grass, hedges |
| Base | Dark timber | #4A2F1E | 8% | Frames, posts, doors, signs |
| Secondary | Plaster cream | #E4D8BC | 6% | Wall infill |
| Secondary | Slate grey | #656C76 | 5% | West roofs |
| Secondary | Terracotta | #B5503A | 5% | East roofs |
| Secondary | Foliage dark | #3F6E2E | 8% | Trees, shaded grass |
| Accent | Royal blue | #1F3E7A | 2% | Banners, crests, signs |
| Accent | Antique gold | #D8A94A | 2% | Gazebo trim, book, finials, rune rings |
| Accent | Warm window | #FFC46B | 1% | Lit windows, lanterns, furnace |
| Accent | Magic violet | #B04CFF | under 0.5% | Enchanting flame only |
| Sky/far | Haze blue | #A9B7C9 to #C7D2E0 | 13% | Distant mountains, fog |

Rule: the three accents together stay under 6% of the screen. If a frame looks busy, remove gold first.

Colour mapping to the current suffix table in art/README.md (to be updated by the owner, not changed here): Stone becomes #D9CFB8 (today 196,178,148 is darker and yellower); Roof (blue slate) becomes slate grey; RoofRed stays the terracotta; Cloth red is only for tavern and camp cloth; ClothBlue is the royal blue.

## 3. Value structure

- Squint test: three bands. Sky and far hills light; mid town mid-light; foreground timber, doors and shadow sides dark.
- Dark timber is the darkest common value (luminance about 12-15%); ivory stone about 75-80% in light, 50% in shade; roofs sit between (35-45%).
- Every ivory wall is framed or bordered by timber, a dark plinth or a roof overhang shadow. A pure ivory building with no dark frame is a bug.
- Windows and door interiors are the darkest or the warmest spots; they give the eye its stops.
- Distance: each layer lighter, bluer and lower contrast than the one in front (Atmosphere haze does this, not hand-painted colours).

## 4. Shape language

| Rule | Detail |
|---|---|
| Chunky | Walls 2-4 studs thick in appearance; no paper-thin planes; trims 0.5-1 stud deep |
| Tiered | Plinth, body, cornice/eave, roof: three or more steps at every building |
| Vertical rhythm | Columns, pilasters, posts at regular 8-12 stud spacing |
| Curves reserved | Round forms (arches, columns, dais, tower) for civic and magic; houses are rectilinear with steep roofs |
| Asymmetry | Houses are symmetric by module but vary: offset chimney, one dormer, a lean-to. Civic pieces stay symmetric |
| Bevels | Every visible edge 0.15-0.4 stud; see PROPOSED_MODULE_DESIGN_GUIDE.md |
| Scale | Door 4 x 8 studs minimum (character is 5 tall); only guild hall and tower doors are larger |

## 5. Roof rules

| Item | Rule |
|---|---|
| West quarter | Slate grey, courses visible, pitch 50-55 degrees |
| East quarter | Terracotta clay tiles, pitch 50-55 degrees |
| Civic (guild hall, gazebo trim) | Terracotta for the guild hall; gazebo is open, gold trim only |
| Far castle | Blue-grey spires (#6F86A8); the blue roof of the old kit is retired for houses |
| Overhang | Eaves overhang 2-3 studs; gable verges 1.5-2 studs; exposed rafter ends or brackets on the eave line |
| Ridge | Ridge cap is its own mesh, 0.8 stud thicker than the roof; ends with a small finial on civic roofs only |
| Courses | Tile courses 1 stud (slate) and 1.25 studs (terracotta) visible as relief rows on the near face; far faces may be texture only |
| Extras | Dormers on 2-storey houses, chimneys on at least 70% of houses; never a flat roof on a house |

## 6. Ornament rules

- Gold appears on civic and magic pieces only: gazebo entablature, arch edges, banner finials, book, rune rings, guild crest border, statue plinth bands, bell. Not on houses, fences, tents, farm buildings.
- Gold covers at most one edge band per piece; never gold on every edge. Max about 10% of a gold-bearing piece's surface.
- Rune engravings: only on the gazebo, pads, standing stones, door lintels of magic buildings, and the tower base. Carved as shallow geometry (0.2 stud) or a normal-map band, not emissive, except the pads and the grimoire.
- Emissive rune light is reserved for magic events (pads, grimoire, rune door, enchanting flame).
- Blue banners: 4 on the gazebo, 1-2 on each civic building, none on houses. World Tree emblem in gold on blue.
- Signs: one per shop, hung from a timber bracket, one readable symbol (anvil, bottle, roast, book).

## 7. Wear and age

| Surface | Rule |
|---|---|
| Stone | Warm, clean, slightly weathered at the base: darker footing band 2-3 studs high, a few chipped corners on steps; no heavy moss in the hub (moss only on ruins and meadows) |
| Timber | Dark, matte, visible grain; slight lighter edge wear; no peeling |
| Roofs | Tile colour variation within 10% value; a few missing or lighter tiles on ruins only |
| Ruins (watchtower, colosseum, floating ruins) | Broken tops, fallen blocks at the base, moss and vines up to 40% |
| Metal | Gold is polished; iron is dark with a rough edge |
| Cleanliness | The hub is cared for; wear increases with distance from the plaza |

## 8. Foliage style

Stylized and rounded, not realistic: tree canopies are 3-5 overlapping soft lobes with one value step each, trunks chunky and slightly tapered. Grass is terrain material plus sparse low-poly tufts; flowers are small coloured dots (white, yellow, pink, blue) in clusters of 5-12. Hedges are trimmed, rounded blocks. Pines are stacked cones for the volcano and west forest; the World Tree canopy is gold and shared nowhere else. Leaf meshes use alpha-cut cards sparingly (overdraw on mobile).

## 9. Lighting and time of day

All values are starting estimates for the hub at fixed golden hour; test in Studio, then record the final numbers in the lighting script.

| Setting | Target |
|---|---|
| Key light (Sun) | ClockTime about 17.3, sun angle about 20-25 degrees above horizon, coming from the east-north-east so it rakes the gazebo from the right (matches concept); colour about #FFD9A0; Brightness about 2.5 |
| Shadows | Soft; ShadowSoftness about 0.3-0.4 |
| Ambient | #7A86A8 (cool blue) at moderate level; OutdoorAmbient #8D93A8; shade sides read blue-grey, not black |
| Atmosphere | Haze about 1.2-1.8, density about 0.3, colour #C9B79A near sun side blending to #A9B7C9; decay colour warm #E8B070 |
| Fog | Rely on Atmosphere; none heavy within 300 studs; far mountains hazy blue |
| Bloom | Intensity at most 0.3, threshold high (about 1.8-2.0), size small; must not blur ivory carving or gold edges |
| SunRays | Intensity at most 0.1; do not wash the plaza |
| ColorCorrection | Slight warm tint, saturation +0.05 to +0.1, contrast +0.05 |
| Skybox | Soft cloud-lit sky, warm horizon, pale blue top |
| Night variants | Later; NightGlow windows and lamps only; not part of the golden-hour pass |

## 10. Do and don't

| Do | Don't |
|---|---|
| Model tiers, mouldings, overhangs that cast shadow | Flat walls with a texture pretending to be carving |
| Reuse a small kit across buildings | Random props scattered "for life" |
| Place props where a person would use them (bench by door, barrel by tavern) | Clutter on the walking path or at spawn |
| Keep ornament on civic and magic pieces | Gold or runes on every edge |
| Check each asset from 4 angles and at 80 studs | One-angle assets, hidden backs, unlit interiors |
| Hit the triangle budget with bevels where seen | Overly dense meshes (tris spent on invisible detail) |
| Judge the asset in Studio lighting and on a phone-size view | Blender-good-but-Roblox-bad: great in a render, wrong scale, too many parts, tiling or edge glitches in the engine |
| Use real geometry for the roof, columns, arches, beams | Primitive-only builds (boxes, cylinders, wedges) as final art |

### Unacceptable outputs (from the project directive)

Primitive-only buildings; flat walls faking geometry; random decoration; overly dense meshes; one-angle assets; Blender-good-but-Roblox-bad assets. Any of these fails review.

## 11. Open points for the owner

1. Approve the palette and the golden-hour numbers above, or adjust.
2. Retire the old blue roof for houses (only far castle spires stay blue)?
3. Decide whether a night variant is in scope for the first release.

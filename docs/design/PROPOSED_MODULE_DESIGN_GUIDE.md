# Proposed module design guide

Status: PROPOSED, 2026-12-15, for the Asset Factory (REBUILD_PLAN.md §5). Everything here follows the plan's rules: 1 unit = 1 stud, pivot at the base centre, 2-stud footprint grid, walls in 4-stud multiples, every visible edge bevelled 0.15-0.4, at most 8k triangles per mesh (20k hard), one mesh per material slot, box-projected world-scale UVs (1 UV = 8 studs). Triangle budgets and sizes below are design estimates: none has been built or measured yet.

## 1. Global rules

| Rule | Value |
|---|---|
| Grid | 2 studs for footprints and heights; walls 4, 8, 12, 16 studs wide; sub-grid only for ornament |
| Storey height | Ground floor 12 studs (plinth 2 + wall 10); upper floor 10 studs |
| Wall thickness (visual) | Stone 2 studs; timber-plaster panel 1 stud set inside the frame |
| Door | 4 wide x 8 tall clear opening (civic 6 x 10); frame 0.75 deep |
| Windows | Small 2 x 3, standard 3 x 4, tall 3 x 6; sill 3 studs above floor |
| Character check | 5 studs tall, walks through 4 x 8 with room; windows start above head height from outside |
| Bevels | Large pieces (walls, plinths) 0.4; mid (beams, cornice) 0.25; small (balusters, finials) 0.15 |
| Pivot and snap | Base centre, Y up in Roblox; modules snap at multiples of 2 studs and at 90 degrees |
| Names | `<Family>_<Variant>_<Material>`, e.g. `Wall_Stone4_IvoryStone` (material suffix follows PROPOSED_MATERIAL_GUIDE.md) |
| Modular joints | Edge profiles end flat at the grid line so neighbours weld visually; trims overlap 0.1 studs to hide gaps |
| Detail tiers | T1 geometry: anything that changes the silhouette or casts a visible shadow at 40 studs. T2 normal/texture: mortar joints, grain, tile gaps beyond 40 studs, fine carving. T3 emissive/decal: runes, signs, window light |
| Backs and tops | Never leave open or missing; a piece is checked from 4 sides and from above |
| Collision | Box or Hull for pieces; precise only for stair steps and arches players pass through |

## 2. Carved stone family

| Module | Silhouette goal | Dimensions (studs) | T1 geometry | T2/T3 | Bevel | Tris (est.) |
|---|---|---|---|---|---|---|
| Plinth | Dark wider footing under walls | 4, 8, 12 long x 2 high x 2.5 deep (0.5 wider than wall) | Chamfered top step, 0.5 offset | Weathered stone texture | 0.4 | 40-120 |
| Wall block | Plain wall segment | 4, 8, 12 long x 10 high x 2 deep | Corner quoins (alternate 1.5 x 1 blocks) every 2 studs on edges, optional string course 0.5 | Mortar lines, chips | 0.3 | 200-500 |
| Column | Tapered shaft, base, capital | Height 14 (gazebo), 10 (hall), 8 (porch); base radius 1.2, shaft 0.9 tapering to 0.8 | Lathe: plinth, torus base, shaft with 8-12 flutes (as shallow cuts) or plain, capital with abacus | Fluting lines for far use | 0.15 | 400-900 |
| Arch | Round or pointed opening | Spans 4, 8, 12; thickness 2; rise = half span | Voussoir wedges as 7-11 stones, keystone, impost blocks | Mortar | 0.25 | 300-700 |
| Cornice | Heavy eave line | Lengths 4/8/12; 1.5 tall x 1.5 projection | 3-step profile (cyma, fascia, drip) swept along length | None | 0.25 | 60-150 |
| Balustrade | Rail of balusters, caps | Length 8; 3.5 tall; baluster 0.6 wide | Lathe balusters at 1.5 spacing, top rail, end posts | None | 0.15 | 300-600 |
| Steps | Wide stair | Width 8/12/16; rise 1; run 2; run counts 3-8 | One stepped mesh, nosing bevel, side cheek walls | Tread wear | 0.25 | 60-200 |
| Round dais | 3-ring circular steps | r 13 / 11 / 9; 1 high each | 32-segment rings with gold inset line | Cobble wear | 0.3 | 300-500 |
| Stair (flight) | Straight, landing, turn | Width 8, rise 1, run 2 | Steps plus stringer and rail | - | 0.25 | 150-400 |
| Pedestal / lectern | Waist stone | 4 x 4 x 3 to 6 x 4 x 4 | Chamfered body, sloped top | Runes | 0.3 | 80-200 |

## 3. Timber family

| Module | Silhouette goal | Dimensions (studs) | T1 | T2 | Tris (est.) |
|---|---|---|---|---|---|
| Post | Square dark upright | 1 x 1 x 10 (storey); 1.2 x 1.2 for porch | Chamfered corners, small base foot, optional bracket head | Grain | 40-100 |
| Beam | Horizontal tie | 0.8 x 1 x 4/8/12 | End chamfer, rounded over | Grain | 30-60 |
| Brace | 45-degree diagonal | 0.6 x 0.8 x 5.7 (4 x 4 diagonal) | Angled cuts at both ends | Grain | 30-60 |
| Jetty | Upper floor overhanging 1.5-2 studs on joist ends | Per 8 studs: bressummer 1 x 1.5, 4 joist ends 0.5 x 0.8 projecting | Visible joist ends, corner post bracket | Grain | 150-300 |
| Frame panel | Timber frame with plaster infill | 4 or 8 long x 10 high; members 0.8 wide, 0.8 proud | Posts, rail, mid-rail, 1-2 braces (variants: X, K, plain) | Plaster pits | 200-450 |
| Eave bracket | Curved or stepped corbel | 1 x 1.5 x 2 | 2-step profile | - | 30-60 |
| Porch/lean-to | Open front awning on posts | 12 x 6 deep; 2 posts; slope roof | Posts, beam, 3 rafters, plank roof | - | 300-600 |

## 4. Roof family

Pitch 50-55 degrees. Overhang 2-3 studs at eaves, 1.5-2 at gables. Each roof is two meshes: tile surface and structure (barge boards, fascia). Roof planes are made from visible tile courses (rows), not a flat panel.

| Module | Silhouette goal | Dimensions (studs) | T1 | Tris (est.) |
|---|---|---|---|---|
| Slate course roof (west) | Rows of flat slabs, slight stagger | Gable run 8/12/16/20 wide x up to 14 slope long; course 1 high, slab 2 wide | Row steps 0.2 proud with 0.15 gap; 10-14 rows | 400-1400 |
| Terracotta roof (east) | Curved clay tile rows (barrel profile) | Same spans; course 1.25 high, tile 1.5 wide | Half-round ribs every 1.5 studs, 0.3 relief | 600-1800 |
| Ridge cap | Cap along ridge | Lengths 4/8/12; 1.2 wide x 0.8 thick | Rounded or stepped cap, end caps | 30-100 |
| Hip end | Hipped corner | Matches the gable span | Hip rafter cap, mitred courses | 400-900 |
| Dormer | Small gabled window projecting from roof | 4 wide x 5 tall; own mini roof | Cheeks, window opening, tiny ridge | 300-500 |
| Chimney | Stone stack through ridge | 4 x 4 x 8 above roof, cap 5 x 5 | Stepped cap, corbel rings, flue hole | 150-300 |
| Eave bracket row | Series under eave | Per 4 studs one bracket | See timber | 30-60 each |
| Tower cap | Conical or pyramidal | For gate tower, watch ruin; r 6-10 | 8-12 sided, courses, finial | 300-800 |

## 5. Openings family

| Module | Dimensions (studs) | T1 | T2/T3 | Tris (est.) |
|---|---|---|---|---|
| Door, plank | 4 x 8 (civic 6 x 10) in a frame | Planks 0.5 proud, iron strap hinges, arched lintel (stone) or flat (timber), handle | Wood grain | 200-500 |
| Door, hero (guild hall, tower) | 6 x 10 to 14 x 24 | Pointed arch surround, step, flanking pilasters, hanging lanterns | Warm glow T3 | 800-2000 |
| Window | 3 x 4 standard | Recessed 0.5, stone or timber surround, sill 0.5 proud, mullion cross 0.15 wide | Glass emissive pane | 100-250 |
| Shutters | Pair, each 1.5 x 4 | Panels with a Z brace | Wood grain | 60-120 |
| Sign | Board 4 x 3 hung from 4-stud bracket | Bracket scroll, chain links, board 0.4 thick | Icon on board (T3) | 100-200 |
| Lantern | 1 x 1 x 2 on bracket | Frame, roof, glass | Emissive T3 | 80-150 |

## 6. Royal and magic family

| Module | Dimensions (studs) | T1 | T2/T3 | Tris (est.) |
|---|---|---|---|---|
| Banner | 3 x 8 on a pole with cross-bar | Cloth with slight S curve, swallow-tail, gold tassels | World Tree emblem texture | 80-200 |
| Book emblem (hero) | 12 wide open, 8 tall | Two cover boards, page block, spine, gold corners | Page text texture | 400-900 |
| Rune band | 1 or 2 tall, any length | Shallow groove cut (0.2) as T1 only on hero pieces | Rune texture or emissive for pads | 50-200 |
| Gold finial | 2 tall, spire on arch top | Lathe, ball, spike | - | 60-150 |
| Gold arch bar | Ring segment r 13, 1 wide | Swept profile with edge groove | - | 200-400 |
| Crystal cluster | 3-8 tall, 3-7 prisms | Hex prisms, tilted randomly, with small base rock | Glow T3 | 80-250 |
| Rune pad | r 4 disc | Ring mesh with inner glyph slot | Emissive T3 | 100-250 |
| Brazier | 2 x 2 x 4 stone bowl | Lathe, gold rim | Fire particles | 150-300 |

## 7. How modules form the REBUILD_PLAN §3 buildings

| Building | Assembly | Modules (est. counts) |
|---|---|---|
| Gazebo | Dais x3 rings, 8 columns on plinth caps, cornice ring, 2 crossed gold arch bars, finial, 4 banners, brazier x4, pedestal | about 25 pieces, 8-10k tris total |
| Forge | 20 x 16 footprint: plinth, stone ground wall (3 sides), open bay with 2 posts + jetty beam, timber frame upper floor, slate roof 20 x 12, ridge, chimney, sign, anvil prop | about 40 pieces |
| Potion shop | 16 x 12: stone base, frame panels, shingle (slate) roof, lean-to, sign (bottle) | about 25 |
| Tavern | 24 x 16, two storeys, jetty, terracotta roof, dormer x2, chimney, awning, sign (roast) | about 45 |
| Guild hall | 36 x 20, stone ground floor, frame upper floor, hero door with steps, terracotta roof with 2 dormers and cross gable, bell, crest sign, banners | about 70 |
| Quest board | 2 posts, board, small roof, notices | 4 pieces |
| Map kiosk | Pedestal, sloped top, map plane | 3 pieces |
| Training yard | Fence posts + rails (module 8 long), targets, dummies | 20+ repeated |
| Gate and bridge | Arches x2, towers with cone caps, steps, balustrades, bridge deck | about 35 |
| Book tower (far) | Plinth ring, 3-4 tier walls with window bands, buttresses, hero door, statues, cap | far set, own meshes, 15k tris total over several meshes (not one) |

## 8. Production notes

- Build the parametric function first, test on a single instance, check from 4 sides, then place.
- Variants come from parameters (length, storey count, roof span), not from duplicate hand-made meshes.
- Reuse: one mesh uploaded once and placed many times (instances do not multiply memory).
- Per mesh check: tris, UVs inside range, non-manifold edges, pivot, bounds on grid, no inverted normals.
- Roblox check (not done yet): import one wall, one column and one roof into Studio, confirm the scale (1 stud), pivot, tiling and edge shading before the whole library is built. Tiling is proven by spike S1 (REBUILD_PLAN §6).

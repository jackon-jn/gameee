# Mesh placeholders

Places in the world that wait for a modelled mesh (W5 in docs/spec/PHASE1.md). A builder under `tools/world` makes
each as a Model of plain parts carrying the string attribute `MeshSlot = <name>`, and names that Model `<name>Slot`.
Swapping in a mesh needs no code: replace the Model's parts with the mesh and keep the attribute and the pivot.

Rules for every mesh: the pivot is the middle of the footprint at ground level, front toward the Model's look vector;
the materials are the hand-painted set (`PBRMaterialRegistry`); collision is by the placeholder's own simple boxes,
kept invisible, so the mesh itself has `CanCollide` off. Sizes are studs, width x height x depth. None of these models
exists yet, and nothing has been uploaded. Positions in the capital are hub coordinates (`HubLayout`), elsewhere world
(X, Z); a builder may move one a few studs to fit the ground.

| Name | Size | Triangles (max) | Materials | Collision | Tag | Where it stands |
|---|---|---|---|---|---|---|
| `ClockTower` | 39 x 168 x 39 | 8,000 | stone, slate, timber; lit clock face | box per storey | `AmbientLoop` (`Loop` = `BellTower`) on the belfry | capital, (-470, 74): behind the west wall, beside the Book Tower in the view from the hill |
| `PotteryShop` | 28 x 28 x 34 | 6,000 | plaster, timber, roof tile | walls and door opening | none | capital, west shop street south side, (-238, 47), door north |
| `WallSection` | 8 x 70 x 40 | 600 | wall stone | one box | none | capital west wall, x = -552 (some runs stepped 6 to 7 studs), one per 40 studs, 13 each side of the gate |
| `WestGate` | 16 x 124 x 52 | 8,000 | wall stone, timber, iron | two towers and lintel, 24-stud opening | none | capital, (-552, 0) |
| `IvyArch` | 22 x 20 x 5 | 2,500 | stone, ivy leaves | two posts | none | meadow path, (-815, 0) |
| `StoneArchBridge` | 25 x 20 x 128 | 3,000 | cobble, wall stone | arched deck, ramps and parapets | none | meadow path over the water, (-676, 6); pivot at water level, facing +X |
| `MeadowTreeRound` | 20 x 24 x 20 | 900 | bark, leaves | trunk only | none | meadow, in groups of three to five |
| `MeadowTreeTall` | 14 x 34 x 14 | 900 | bark, leaves | trunk only | none | meadow, in groups of three to five |
| `MeadowTreeSpread` | 30 x 20 x 30 | 1,200 | bark, leaves | trunk only | none | meadow, lone or in pairs |
| `Waterwheel` | 29 x 30 x 11 | 3,000 | timber, iron | none | none | Riverbend, standing in the village pond |
| `Sailboat` | 10 x 22 x 28 | 3,500 | timber, cloth | hull box | none | the lake below the hill, and moored at Riverbend |
| `PinehollowTreeHouse` | 51-71 x 101-131 x 42-52 | 8,000 | bark, moss, woven wood, amber glass | trunk, deck and the unseen `RailGuard` boards; keep those, a mesh rail stays without collision | `FarCull` on roots, rails and lanterns | Pinehollow, five round the waystone |
| `PinehollowMotherTree` | 155 x 232 x 119 | 20,000 | bark, moss, woven wood | trunk, gallery, stair and the unseen `RailGuard` boards | `FarCull` on rails | Pinehollow, north of the waystone's square |
| `PinehollowRopeBridge` | 11-12 x 10-16 x 16-81, lanterns and sag counted | 1,000 | plank, rope | deck and the unseen `RailGuard` boards; no rope, or players climb it | `FarCull` on rails | Pinehollow, between the decks |
| `RiverbendHouseLong` | 37-40 x 29 x 35 with roof and ramp | 4,000 (roof 1,500 of it) | driftwood, tarred plank, rope | floor, walls, stilts, boardwalk | none | Riverbend, two: long and low, with a side roof; the three kinds keep different outlines, so never one mesh for all |
| `RiverbendHouseTall` | 19-20 x 44-45 x 43 with roof and ramp | 4,000 (roof 1,500 of it) | driftwood, tarred plank, rope | floor, walls, stilts, boardwalk | none | Riverbend, two: two floors under a steep roof; the three kinds keep different outlines, so never one mesh for all |
| `RiverbendHouseBoat` | 17-19 x 21-22 x 35-36 with roof and ramp | 4,000 (roof 1,500 of it) | driftwood, tarred plank, rope | floor, walls, stilts, boardwalk | none | Riverbend, two: a hut with an open porch under an upturned boat; the three kinds keep different outlines, so never one mesh for all |
| `RiverbendRoofLong` | 21-22 x 14 x 37-40 | 1,500 (counted inside the house's 4,000) | thatch on one, hide on the other | none, the house carries it | none | Riverbend, inside each `RiverbendHouseLong` slot |
| `RiverbendRoofTall` | 19-20 x 18 x 27-29 | 1,500 (counted inside the house's 4,000) | thatch on one, hide on the other | none, the house carries it | none | Riverbend, inside each `RiverbendHouseTall` slot |
| `RiverbendRoofBoat` | 14-15 x 6 x 25-27 | 1,500 (counted inside the house's 4,000) | painted plank, one blue, one red | none, the house carries it | none | Riverbend, inside each `RiverbendHouseBoat` slot |
| `RiverbendMast` | 52 x 101 x 19 | 3,000 | driftwood, rope | the mast | `FarCull` on stays | Riverbend landmark |
| `MillbrookCottage` | 20-28 x 20-27 x 17-22 | 4,000 | thatch, timber, plaster | walls | none | Millbrook, six |
| `MillbrookBakery` | 30 x 26 x 20 | 4,000 | thatch, timber, plaster, fieldstone | walls and oven | none | Millbrook, south of the road |
| `MillbrookInn` | 28 x 34 x 24 | 4,000 | thatch, timber, plaster | walls | none | Millbrook, door on the road |
| `MillbrookWindmill` | 71 x 103 x 38 with the sails | 8,000 | plaster, timber, canvas | tower | `Hover` on the `Sails` model inside (one turn in 11.5 s) | Millbrook landmark; the sails stay a model of their own |
| `AshfordHouse` | 23-32 x 28-33 x 24-30 with chimney and footing | 4,000 | cut stone, slate, black oak | walls and banks | `FarCull` on small fittings | Ashford, six |
| `AshfordForge` | 41 x 111 x 31 | 8,000 | cut stone, iron, slate | walls and chimney | `FarCull` on anvil and block | Ashford landmark |
| `WallSkyline` | 8 x 108 x 1,100 | 500 | wall stone | none | none | inside the west wall: what a far player sees when the sections are not sent |
| `SandstoneNeedle` | 30 x 126 x 28 | 3,000 | layered sandstone | one box per third | never `FarCull`, `Persistent` | plateau, (2720, -320), on its rock; seen from Ashford |
| `SandstoneArch` | 84 x 58 x 20 | 3,000 | layered sandstone | two legs and the span | none | plateau, (2420, 280), over the dry river bed |
| `SandstoneFin` | 40 x 52-84 x 46 | 3,000 | layered sandstone | two leaning slabs | none | plateau, beside the way in: (2256, 214), (2783, 343), (2668, 280), (2748, 466) |
| `SandstoneFallenArch` | 60 x 48 x 40 | 3,000 | layered sandstone | one leg and the fallen span | none | plateau, (2338, 300), at the mouth |
| `DatePalm` | 15 x 18 to 34 x 15 | 350 | palm bark, fronds | trunk only | `FarCullPlants` | oasis, six of unlike heights |
| `ClothShade` | 18 x 12 x 13 | 50 | pale cloth, timber | two posts | `FarCull` | oasis, three |
| `DeadTree` | 12 x 34 x 12 | 600 | bleached wood | the trunk | never `FarCull` | plateau, (2680, 160), beside the river bed between the arch and the oasis |

A mesh of the clock tower, the wall section or the gate also needs a lower detail copy for the view from the hill.

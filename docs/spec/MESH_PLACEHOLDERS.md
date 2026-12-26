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
| `ClockTower` | 34 x 140 x 34 | 8,000 | stone, slate, timber; lit clock face | box per storey | `AmbientLoop` (`Loop` = `BellTower`) on the belfry | capital, (-470, -92): behind the west wall, beside the Book Tower in the view from the hill |
| `PotteryShop` | 28 x 28 x 34 | 6,000 | plaster, timber, roof tile | walls and door opening | none | capital, west shop street south side, (-238, 47), door north |
| `WallSection` | 40 x 36 x 10 | 1,500 | wall stone | one box | none | capital west wall, x = -552, one per 40 studs |
| `WestGate` | 64 x 56 x 18 | 6,000 | wall stone, timber, iron | two towers and lintel, 24-stud opening | none | capital, (-552, 0) |
| `IvyArch` | 22 x 20 x 5 | 2,500 | stone, ivy leaves | two posts | none | meadow path, (-815, 0) |
| `StoneArchBridge` | 18 x 10 x 48 | 3,000 | cobble, wall stone | deck wedges and parapets | none | meadow path over the water, x near -690 |
| `MeadowTreeRound` | 20 x 24 x 20 | 900 | bark, leaves | trunk only | none | meadow, in groups of three to five |
| `MeadowTreeTall` | 14 x 34 x 14 | 900 | bark, leaves | trunk only | none | meadow, in groups of three to five |
| `MeadowTreeSpread` | 30 x 20 x 30 | 1,200 | bark, leaves | trunk only | none | meadow, lone or in pairs |
| `Waterwheel` | 8 x 26 x 26 | 3,000 | timber, iron | none | `AmbientLoop` (`Loop` = `StreamLoop`) on the hub | Riverbend (867, 1133), on the water side |
| `Sailboat` | 10 x 22 x 28 | 3,500 | timber, cloth | hull box | none | the lake below the hill, and moored at Riverbend |
| `SandstoneNeedle` | 30 x 126 x 28 | 3,000 | layered sandstone | one box per third | never `FarCull`, `Persistent` | plateau, (2720, -320), on its rock; seen from Ashford |
| `SandstoneArch` | 84 x 58 x 20 | 3,000 | layered sandstone | two legs and the span | none | plateau, (2420, 280), over the dry river bed |
| `SandstoneFin` | 40 x 52-84 x 46 | 3,000 | layered sandstone | two leaning slabs | none | plateau, beside the way in: (2256, 214), (2783, 343), (2668, 280), (2748, 466) |
| `SandstoneFallenArch` | 60 x 48 x 40 | 3,000 | layered sandstone | one leg and the fallen span | none | plateau, (2338, 300), at the mouth |
| `DatePalm` | 15 x 18 to 34 x 15 | 350 | palm bark, fronds | trunk only | `FarCullPlants` | oasis, six of unlike heights |
| `ClothShade` | 18 x 12 x 13 | 50 | pale cloth, timber | two posts | `FarCull` | oasis, three |
| `DeadTree` | 12 x 34 x 12 | 600 | bleached wood | the trunk | never `FarCull` | plateau, (2680, 160), beside the river bed between the arch and the oasis |

A mesh of the clock tower, the wall section or the gate also needs a lower detail copy for the view from the hill.

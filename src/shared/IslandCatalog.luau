--!strict
-- Player sky islands: slots, build limits, the placeable pieces with their gold costs and part lists, and the pure
-- grid maths the server validates with and the client ghost previews with (docs/spec/SYSTEMS.md "PlayerIsland").
-- Coordinates: a piece sits on grid cell (x, z) (its lowest-x, lowest-z cell), cells are CELL studs wide, island
-- origin = the centre of the island's top surface. `rot` is 0-3 quarter turns; `level` stacks LEVEL_H studs apart.

local HubLayout = require(script.Parent.HubLayout)

export type Part = {
	shape: string, -- "Block" | "Wedge" | "Ball"
	size: { number },
	at: { number }, -- centre, relative to the piece's footprint centre at its base
	color: { number },
	material: string, -- an Enum.Material name
	light: boolean?,
}
export type Piece = {
	name: string,
	cost: number,
	w: number, -- footprint in cells at rot 0
	d: number,
	slot: string, -- "floor" or "stand": one floor and one standing piece may share a cell
	parts: { Part },
}

local C = {}
-- MaterialService variants (same base material) that give island pieces the hand-worn look; part colours still tint them.
local VARIANTS: { [string]: string } =
	{ WoodPlanks = "Aev_AgedTimber", Wood = "Aev_GnarledBark", Metal = "Aev_TarnishedGold" }

C.CELL = 4
C.GRID_HALF = 12 -- cells run -12..11 on both axes: a 96 x 96 stud building area
C.LEVEL_H = 8
C.MAX_LEVEL = 3
C.MAX_PIECES = 300
C.REFUND = 0.5 -- share of the cost returned when a piece is removed
C.FLOOR_THICK = 1

C.SLOT = { x0 = -3300, z0 = 900, y = 4000, spacing = 1000, cols = 7, rows = 5 } -- 5 rows: 31 slots after the tower skip
C.PLATFORM = 104 -- stud width of the island body (the grid plus a 4 stud rim)
C.LANDING = { 0, 3, -36 } -- where arrivals stand, relative to the origin
C.PORTAL = { 0, 0, -50 } -- the return portal, relative to the origin
C.NEAR_ISLAND = 90 -- flat studs from the origin within which a player counts as on that island
C.NEAR_PORTAL = 60 -- studs from the hub IslandPortal within which the menu actions work
C.NEAR_COUNTER = 24 -- studs from a shop counter within which buying and listing work

C.SHOP = { id = "ShopCounter", maxListings = 6, maxPrice = 100000, maxAmount = 999 }
C.NPC = { period = 240, markup = 1.5, maxPerHour = 12, kinds = { Food = true, Potion = true } :: { [string]: boolean } }

local function p(
	shape: string,
	size: { number },
	at: { number },
	color: { number },
	material: string,
	light: boolean?
): Part
	return { shape = shape, size = size, at = at, color = color, material = material, light = light }
end

local WOOD = { 150, 112, 70 }
local STONE = { 138, 138, 146 }

C.PIECES = {
	Floor = {
		name = "Wood floor",
		cost = 5,
		w = 1,
		d = 1,
		slot = "floor",
		parts = { p("Block", { 4, 1, 4 }, { 0, 0.5, 0 }, WOOD, "WoodPlanks") },
	},
	StoneFloor = {
		name = "Stone floor",
		cost = 8,
		w = 1,
		d = 1,
		slot = "floor",
		parts = { p("Block", { 4, 1, 4 }, { 0, 0.5, 0 }, STONE, "Cobblestone") },
	},
	Wall = {
		name = "Wall",
		cost = 8,
		w = 1,
		d = 1,
		slot = "stand",
		parts = { p("Block", { 4, 7, 1 }, { 0, 3.5, 0 }, { 200, 186, 160 }, "Brick") },
	},
	Fence = {
		name = "Fence",
		cost = 4,
		w = 1,
		d = 1,
		slot = "stand",
		parts = {
			p("Block", { 4, 0.6, 0.4 }, { 0, 2, 0 }, WOOD, "Wood"),
			p("Block", { 0.5, 2.6, 0.5 }, { -1.75, 1.3, 0 }, WOOD, "Wood"),
			p("Block", { 0.5, 2.6, 0.5 }, { 1.75, 1.3, 0 }, WOOD, "Wood"),
		},
	},
	Stairs = {
		name = "Stairs",
		cost = 12,
		w = 1,
		d = 2,
		slot = "stand",
		parts = { p("Wedge", { 4, 8, 8 }, { 0, 4, 0 }, STONE, "Cobblestone") },
	},
	Lamp = {
		name = "Lamp post",
		cost = 15,
		w = 1,
		d = 1,
		slot = "stand",
		parts = {
			p("Block", { 0.6, 7, 0.6 }, { 0, 3.5, 0 }, { 60, 60, 66 }, "Metal"),
			p("Ball", { 1.8, 1.8, 1.8 }, { 0, 7.4, 0 }, { 255, 214, 130 }, "Neon", true),
		},
	},
	Tree = {
		name = "Tree",
		cost = 20,
		w = 1,
		d = 1,
		slot = "stand",
		parts = {
			p("Block", { 1, 5, 1 }, { 0, 2.5, 0 }, { 110, 78, 50 }, "Wood"),
			p("Ball", { 6, 6, 6 }, { 0, 7.5, 0 }, { 84, 150, 78 }, "Grass"),
		},
	},
	Bench = {
		name = "Bench",
		cost = 10,
		w = 1,
		d = 1,
		slot = "stand",
		parts = {
			p("Block", { 3.5, 0.5, 1.4 }, { 0, 1.5, 0 }, WOOD, "Wood"),
			p("Block", { 3.5, 1.5, 0.3 }, { 0, 2.5, -0.55 }, WOOD, "Wood"),
			p("Block", { 0.4, 1.3, 1.2 }, { -1.4, 0.65, 0 }, { 90, 90, 96 }, "Metal"),
			p("Block", { 0.4, 1.3, 1.2 }, { 1.4, 0.65, 0 }, { 90, 90, 96 }, "Metal"),
		},
	},
	Crate = {
		name = "Crate",
		cost = 6,
		w = 1,
		d = 1,
		slot = "stand",
		parts = { p("Block", { 3, 3, 3 }, { 0, 1.5, 0 }, { 168, 130, 84 }, "WoodPlanks") },
	},
	ShopCounter = {
		name = "Shop counter",
		cost = 120,
		w = 2,
		d = 1,
		slot = "stand",
		parts = {
			p("Block", { 8, 3.2, 2.4 }, { 0, 1.6, 0 }, WOOD, "WoodPlanks"),
			p("Block", { 8.4, 0.4, 2.8 }, { 0, 3.4, 0 }, { 214, 200, 170 }, "Marble"),
			p("Block", { 0.5, 7, 0.5 }, { -3.8, 3.5, -1.2 }, WOOD, "Wood"),
			p("Block", { 0.5, 7, 0.5 }, { 3.8, 3.5, -1.2 }, WOOD, "Wood"),
			p("Block", { 8.6, 0.4, 3.8 }, { 0, 7.2, -0.7 }, { 196, 74, 64 }, "Fabric"),
		},
	},
} :: { [string]: Piece }

C.ORDER = { "Floor", "StoneFloor", "Wall", "Fence", "Stairs", "Lamp", "Tree", "Bench", "Crate", "ShopCounter" }

-- The slot grid minus its cells near the Book Tower, whose cloud fills y 1,716 to 5,691 out to about 1,120 studs from
-- the tower's centre line (tools/world/tower_rise.luau): no island sits inside or just under it.
C.TOWER_CLEAR = 1150
local origins: { { number } } = {}
for i = 0, C.SLOT.cols * C.SLOT.rows - 1 do
	local x = C.SLOT.x0 + (i % C.SLOT.cols) * C.SLOT.spacing
	local z = C.SLOT.z0 - math.floor(i / C.SLOT.cols) * C.SLOT.spacing
	local dx, dz = x - HubLayout.BOOK_TOWER.c.X, z - HubLayout.BOOK_TOWER.c.Y
	if dx * dx + dz * dz > C.TOWER_CLEAR * C.TOWER_CLEAR then
		table.insert(origins, { x, C.SLOT.y, z })
	end
end

-- Origin of island slot `index` (1-based): flat position and Y.
function C.slotOrigin(index: number): (number, number, number)
	local o = origins[index]
	return o[1], o[2], o[3]
end

C.SLOTS = #origins

local function whole(n: any): boolean
	return type(n) == "number" and n == n and n % 1 == 0
end

-- Footprint in cells after `rot` quarter turns.
function C.footprint(piece: Piece, rot: number): (number, number)
	if rot % 2 == 1 then
		return piece.d, piece.w
	end
	return piece.w, piece.d
end

-- Every cell a piece covers, as { { cx, cz }, ... }.
function C.cells(piece: Piece, x: number, z: number, rot: number): { { number } }
	local fw, fd = C.footprint(piece, rot)
	local out = {}
	for dx = 0, fw - 1 do
		for dz = 0, fd - 1 do
			table.insert(out, { x + dx, z + dz })
		end
	end
	return out
end

-- True when id, cell, level and rotation are whole numbers in range and every covered cell lies on the grid.
function C.valid(id: any, x: any, z: any, level: any, rot: any): boolean
	local piece = if type(id) == "string" then C.PIECES[id] else nil
	if not piece or not whole(x) or not whole(z) or not whole(level) or not whole(rot) then
		return false
	end
	if level < 0 or level > C.MAX_LEVEL or rot < 0 or rot > 3 then
		return false
	end
	local fw, fd = C.footprint(piece, rot)
	local lo, hi = -C.GRID_HALF, C.GRID_HALF - 1
	return x >= lo and z >= lo and x + fw - 1 <= hi and z + fd - 1 <= hi
end

-- Occupancy key of one cell in one slot at one level.
function C.key(level: number, cx: number, cz: number, slot: string): string
	-- %d prints -0 as 0, so a level of -0 cannot dodge the occupancy check.
	return string.format("%d:%d:%d:%s", level, cx, cz, slot)
end

-- Where the piece's footprint centre sits (relative to the island origin) and its base Y, plus the Y turn in radians.
function C.placement(piece: Piece, x: number, z: number, level: number, rot: number): (number, number, number, number)
	local fw, fd = C.footprint(piece, rot)
	local base = level * C.LEVEL_H + (if piece.slot == "floor" then 0 else C.FLOOR_THICK)
	return (x + fw / 2) * C.CELL, base, (z + fd / 2) * C.CELL, -math.rad(90 * rot)
end

function C.refund(piece: Piece): number
	return math.floor(piece.cost * C.REFUND)
end

-- Builds the parts of a piece into a Model positioned at `origin` plus the placement. Runtime only (needs Instance).
function C.build(id: string, x: number, z: number, level: number, rot: number, origin: Vector3, ghost: boolean?): Model
	local piece = C.PIECES[id]
	local px, py, pz, angle = C.placement(piece, x, z, level, rot)
	local centre = CFrame.new(origin + Vector3.new(px, py, pz)) * CFrame.Angles(0, angle, 0)
	local model = Instance.new("Model")
	model.Name = id
	for _, part in piece.parts do
		local node: BasePart
		if part.shape == "Wedge" then
			node = Instance.new("WedgePart")
		else
			local block = Instance.new("Part")
			block.Shape = if part.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
			node = block
		end
		node.Size = Vector3.new(part.size[1], part.size[2], part.size[3])
		node.CFrame = centre * CFrame.new(part.at[1], part.at[2], part.at[3])
		node.Color = Color3.fromRGB(part.color[1], part.color[2], part.color[3])
		node.Material = (Enum.Material :: any)[part.material]
		node.MaterialVariant = VARIANTS[part.material] or ""
		node.Anchored = true
		node.TopSurface = Enum.SurfaceType.Smooth
		node.BottomSurface = Enum.SurfaceType.Smooth
		if ghost then
			node.CanCollide = false
			node.CanQuery = false
			node.CanTouch = false
			node.CastShadow = false
			node.Transparency = 0.5
		elseif part.light then
			local light = Instance.new("PointLight")
			light.Color = node.Color
			light.Range = 28
			light.Brightness = 2
			light.Parent = node
		end
		node.Parent = model
		if model.PrimaryPart == nil then
			model.PrimaryPart = node
		end
	end
	return model
end

return C

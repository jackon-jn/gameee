--!strict
-- Royal capital, pilot district: the spawn gatehouse, the plaza and the west shop street, as data in hub coordinates
-- (HubLayout: x east, z south, studs). Blocks stand on the ground and stop walkers and sight; spans hang overhead.
-- tools/world/MapBuilder/CapitalStreet builds it, CapitalLayout.spec checks lanes, doors, overlaps and sightlines.
local V2 = Vector2.new

local C = {}

export type Block = {
	id: string,
	kind: "House" | "Pier" | "Stall" | "Cart" | "Well" | "Statue" | "Planter" | "Mill" | "Signpost" | "Lamp" | "Stock",
	c: Vector2, -- centre
	size: Vector2, -- footprint (x, z)
	height: number, -- to the eaves of a House, to the top of anything else
	door: ("N" | "S")?, -- House: the side its door faces ("S" = +Z, as in HubLayout.BUILDINGS)
	flip: boolean?, -- House: door and shop window change places
	sign: string?, -- the picture on its hanging sign
	roof: ("Slate" | "Terracotta")?,
	asset: string?, -- Stock: the model it is, crates or barrels
}
-- Something to walk under: a gate arch or a house over the street, from `bottom` to `top` above the ground.
export type Span = { id: string, c: Vector2, size: Vector2, bottom: number, top: number, roof: boolean, sign: string? }

C.LANE_CLEAR = 12 -- free width along every lane: two players and a merchant cart pass
C.DOOR_WIDTH = 8 -- townsfolk walk through without turning
C.EYE_BLOCK = 11 -- a block this tall hides what stands behind it from the follow camera

-- The first frame of the game: players arrive inside the south gatehouse and look north, out of the dark passage,
-- over the bright plaza to the Book Tower.
C.SPAWN = {
	pads = {
		V2(-9, 148),
		V2(0, 148),
		V2(9, 148),
		V2(-9, 157),
		V2(0, 157),
		V2(9, 157),
		V2(-9, 166),
		V2(0, 166),
		V2(9, 166),
	},
	padSize = 8,
	passage = { x0 = -17, z0 = 134, x1 = 17, z1 = 178 }, -- the camera stands behind the player, still under the roof
	rampEnd = 200, -- the floor stays level with the plaza; from z1 a ramp takes it down to the falling south avenue
	ceiling = 29,
}

C.BLOCKS = {
	-- south gatehouse: two towers with the passage between them
	{ id = "GateTowerW", kind = "Pier", c = V2(-27, 156), size = V2(20, 44), height = 46 },
	{ id = "GateTowerE", kind = "Pier", c = V2(27, 156), size = V2(20, 44), height = 46 },
	-- which way to what, straight ahead of the first step
	{ id = "Signpost", kind = "Signpost", c = V2(-11.5, 98), size = V2(3, 3), height = 10.9 },

	-- plaza: the way to the tower (x 0) and both avenues stay open, everything else is broken up
	{ id = "Founder", kind = "Statue", c = V2(-104, 0), size = V2(18, 18), height = 38 },
	{ id = "FruitStall", kind = "Stall", c = V2(-62, 84), size = V2(18, 10), height = 13 },
	{ id = "ClothStall", kind = "Stall", c = V2(-88, 64), size = V2(12, 16), height = 15 },
	{ id = "BreadStall", kind = "Stall", c = V2(-106, 84), size = V2(16, 10), height = 12 },
	{ id = "HayCart", kind = "Cart", c = V2(-42, 112), size = V2(16, 8), height = 12 },
	{ id = "FlowerStall", kind = "Stall", c = V2(74, 74), size = V2(14, 14), height = 14 },
	{ id = "SpiceStall", kind = "Stall", c = V2(98, 50), size = V2(10, 18), height = 13 },
	{ id = "WineCart", kind = "Cart", c = V2(50, 106), size = V2(8, 16), height = 12 },
	{ id = "MusicStage", kind = "Stall", c = V2(102, 2), size = V2(16, 18), height = 16 },
	{ id = "PlanterNW", kind = "Planter", c = V2(-84, -74), size = V2(18, 18), height = 26 },
	{ id = "PlanterNE", kind = "Planter", c = V2(84, -74), size = V2(18, 18), height = 26 },
	{ id = "BookStall", kind = "Stall", c = V2(-108, -42), size = V2(12, 16), height = 13 },

	-- west shop street, north side from the plaza outwards
	{ id = "MarketGateN", kind = "Pier", c = V2(-147, -29), size = V2(14, 22), height = 42 },
	{
		id = "Bookbinder",
		kind = "House",
		c = V2(-198, -47),
		size = V2(24, 34),
		height = 30,
		door = "S",
		sign = "Book",
		roof = "Slate",
	},
	{
		id = "Tailor",
		kind = "House",
		c = V2(-314, -46),
		size = V2(24, 36),
		height = 26,
		door = "S",
		flip = true,
		sign = "Scissors",
		roof = "Terracotta",
	},
	{
		id = "Bakery",
		kind = "House",
		c = V2(-358, -45),
		size = V2(28, 34),
		height = 22,
		door = "S",
		sign = "Bread",
		roof = "Terracotta",
	},
	{
		id = "Mapmaker",
		kind = "House",
		c = V2(-395, -48),
		size = V2(30, 40),
		height = 32,
		door = "S",
		flip = true,
		sign = "Compass",
		roof = "Slate",
	},

	-- south side
	{ id = "MarketGateS", kind = "Pier", c = V2(-147, 21), size = V2(14, 22), height = 42 },
	{
		id = "Candlemaker",
		kind = "House",
		c = V2(-198, 46),
		size = V2(24, 32),
		height = 26,
		door = "N",
		sign = "Candle",
		roof = "Terracotta",
	},
	{
		id = "Fishmonger",
		kind = "House",
		c = V2(-283, 47),
		size = V2(26, 34),
		height = 24,
		door = "N",
		flip = true,
		sign = "Anchor",
		roof = "Terracotta",
	},
	{
		id = "Cobbler",
		kind = "House",
		c = V2(-315, 47),
		size = V2(22, 34),
		height = 34,
		door = "N",
		sign = "Boot",
		roof = "Slate",
	},

	-- in the street itself: the lane bends around these, so the far end only opens up step by step
	{ id = "OldWell", kind = "Well", c = V2(-196, 8), size = V2(14, 14), height = 15 },
	{ id = "PotionCart", kind = "Cart", c = V2(-232, -15), size = V2(16, 9), height = 12 },
	{ id = "LanternOak", kind = "Planter", c = V2(-262, 12), size = V2(18, 18), height = 30 },
	{ id = "BridgePierN", kind = "Pier", c = V2(-297, -24.5), size = V2(14, 7), height = 22 },
	{ id = "BridgePierS", kind = "Pier", c = V2(-297, 14), size = V2(14, 32), height = 22 },
	{ id = "FishStall", kind = "Stall", c = V2(-346, 7), size = V2(18, 10), height = 13 },
	{ id = "MerchantCart", kind = "Cart", c = V2(-384, -14.5), size = V2(20, 12), height = 13 },
	{ id = "WestOak", kind = "Planter", c = V2(-396, 15), size = V2(16, 16), height = 26 },
	-- the landmark that pulls walkers on to the far end
	{ id = "Windmill", kind = "Mill", c = V2(-420, 42), size = V2(20, 20), height = 52 },

	-- street lamps, on the kerb and clear of the doors; the arm reaches over the road
	{ id = "LampGateN", kind = "Lamp", c = V2(-170, -22.5), size = V2(3, 3), height = 10.9 },
	{ id = "LampGateS", kind = "Lamp", c = V2(-170, 22.5), size = V2(3, 3), height = 10.9 },
	{ id = "LampPotion", kind = "Lamp", c = V2(-226, 22.5), size = V2(3, 3), height = 10.9 },
	{ id = "LampBridge", kind = "Lamp", c = V2(-282.5, 22.5), size = V2(3, 3), height = 10.9 },
	{ id = "LampBakery", kind = "Lamp", c = V2(-335, -22.5), size = V2(3, 3), height = 10.9 },
	{ id = "LampCobbler", kind = "Lamp", c = V2(-327, 22.5), size = V2(3, 3), height = 10.9 },
	{ id = "LampStable", kind = "Lamp", c = V2(-376, 22.5), size = V2(3, 3), height = 10.9 },
	{ id = "LampMap", kind = "Lamp", c = V2(-414, -20), size = V2(3, 3), height = 10.9 },

	-- goods: against a wall or a cart, or closing an alley too narrow to walk
	{ id = "StockGate", kind = "Stock", asset = "BarrelSet", c = V2(-182, 35), size = V2(8, 10), height = 5 },
	{ id = "StockCobbler", kind = "Stock", asset = "BarrelSet", c = V2(-300, 35), size = V2(8, 10), height = 5 },
	{ id = "StockBakery", kind = "Stock", asset = "CrateSet", c = V2(-376, -34), size = V2(8, 10), height = 5 },
	{ id = "StockFish", kind = "Stock", asset = "CrateSet", c = V2(-346, 15), size = V2(9, 6), height = 5 },
	{ id = "StockMarket", kind = "Stock", asset = "CrateSet", c = V2(-84, 84), size = V2(9, 6), height = 5 },
	{ id = "StockWine", kind = "Stock", asset = "BarrelSet", c = V2(59, 106), size = V2(10, 7), height = 5 },
} :: { Block }

-- Strings of pennants from wall to wall: both ends, y above the ground.
C.BUNTING = {
	{ Vector3.new(-154, 20, -29), Vector3.new(-186, 20, -30) },
	{ Vector3.new(-154, 20, 24), Vector3.new(-186, 20, 30) },
	{ Vector3.new(-290, 20, 14), Vector3.new(-262, 20, 12) },
}

C.SPANS = {
	{ id = "GatehouseHall", c = V2(0, 156), size = V2(34, 44), bottom = 29, top = 46, roof = true },
	-- the lintel of the first frame: low enough to be in view from every pad; the tower rises as you step out
	{ id = "GatehouseArch", c = V2(0, 136), size = V2(34, 4), bottom = 20, top = 29, roof = false },
	{
		id = "MarketArch",
		c = V2(-147, -4),
		size = V2(14, 28),
		bottom = 22,
		top = 42,
		roof = true,
		sign = "Forge & Market",
	},
	{ id = "BridgeHouse", c = V2(-297, 1), size = V2(14, 58), bottom = 22, top = 40, roof = true },
} :: { Span }

-- Walking lanes, centre lines. Townsfolk, guards and caravans follow the same lines.
C.LANES = {
	arrival = { V2(0, 200), V2(0, 56) },
	toStreet = {
		V2(0, 140),
		V2(-30, 90),
		V2(-60, 52),
		V2(-80, 20),
		V2(-82, -14),
		V2(-100, -22),
		V2(-128, -14),
		V2(-147, -4),
	},
	street = {
		V2(-147, -4),
		V2(-176, -9),
		V2(-209, -6),
		V2(-219, -3),
		V2(-244, -3),
		V2(-262, -12),
		V2(-297, -11),
		V2(-318, -11),
		V2(-334, -7),
		V2(-358, -7),
		V2(-374, 1),
		V2(-400, 0),
		V2(-440, 0),
	},
	tower = {
		V2(0, 140),
		V2(30, 90),
		V2(60, 55),
		V2(78, 38),
		V2(76, 0),
		V2(40, -90),
		V2(0, -138),
	},
} :: { [string]: { Vector2 } }

-- The stretch of the west avenue that must never be seen whole.
C.STREET = { x0 = -430, z0 = -22, x1 = -154, z1 = 22 }

-- Where along x the middle of a House's door is.
function C.doorX(b: Block): number
	local side = (if b.door == "S" then 1 else -1) * (if b.flip then -1 else 1)
	return b.c.X + side * b.size.X / 4
end

-- Does the straight line a -> b cross the block's footprint, grown by `grow` studs?
function C.crosses(a: Vector2, b: Vector2, block: Block, grow: number?): boolean
	local g = grow or 0
	local t0, t1 = 0, 1
	local d = b - a
	for _, axis in { "X", "Y" } do
		local from, step = (a :: any)[axis], (d :: any)[axis]
		local half = (block.size :: any)[axis] / 2 + g
		local lo, hi = (block.c :: any)[axis] - half, (block.c :: any)[axis] + half
		if math.abs(step) < 1e-9 then
			if from <= lo or from >= hi then
				return false
			end
		else
			local u, v = (lo - from) / step, (hi - from) / step
			t0, t1 = math.max(t0, math.min(u, v)), math.min(t1, math.max(u, v))
		end
	end
	return t0 < t1
end

-- The square inside the gazebo's top step (HubLayout.GAZEBO, 12 high): it hides the far side of the plaza.
local DAIS: Block = { id = "Gazebo", kind = "Pier", c = V2(0, 0), size = V2(46, 46), height = 12 }

-- Can the follow camera at `a`, standing on the ground, see the ground at `b`?
function C.sees(a: Vector2, b: Vector2): boolean
	if C.crosses(a, b, DAIS) then
		return false
	end
	for _, block in C.BLOCKS do
		if block.height >= C.EYE_BLOCK and C.crosses(a, b, block) then
			return false
		end
	end
	return true
end

-- The point `by` studs further along `lane` than the spot of the lane nearest to `from`: what a guide points at.
function C.ahead(lane: { Vector2 }, from: Vector2, by: number): Vector2
	local best, at, nextIndex = math.huge, lane[1], 2
	for i = 2, #lane do
		local a, leg = lane[i - 1], lane[i] - lane[i - 1]
		local p = a + leg * math.clamp((from - a):Dot(leg) / leg:Dot(leg), 0, 1)
		local d = (from - p).Magnitude
		if d < best then
			best, at, nextIndex = d, p, i
		end
	end
	for i = nextIndex, #lane do
		local leg = lane[i] - at
		if leg.Magnitude >= by then
			return at + leg.Unit * by
		end
		by -= leg.Magnitude
		at = lane[i]
	end
	return at
end

return table.freeze(C)

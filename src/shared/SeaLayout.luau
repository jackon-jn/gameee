--!strict
-- The Southern Sea past the old world edge (+HALF on Z): its bounds, islands, sea stacks and the rock arch, plus the
-- pure ground height the Edit-mode builder (tools/world/MapBuilder/WorldSea) writes as terrain. North = -Z, so the
-- sea runs from the south beach (about z 3,900) out to SOUTH. Docs: docs/MVP-SPEC.md "Southern Sea".
-- No requires, so the Edit tools can require a parentless clone of it (as PBRMaterialRegistry): the two WorldLayout
-- numbers it needs are copied here, and SeaLayout.spec checks they still match.
local HALF = 4096 -- WorldLayout.HALF
local SEA_Y = -8 -- WorldLayout.SEA_Y

local V2 = Vector2.new

export type Island = {
	id: string,
	name: string,
	kind: "isle" | "atoll",
	c: Vector2,
	r: number, -- land radius at the waterline
	top: number, -- highest ground above the sea
	shoal: number, -- radius of the shallow sand round it (bright water)
	gap: number?, -- atoll only: the angle (radians, 0 = +X, pi/2 = +Z) of the opening into its lagoon
}
export type Stack = { c: Vector2, r: number, h: number, on: string? } -- h: height above the sea; on: the island it rises from

local S = {}

S.HALF, S.SEA_Y = HALF, SEA_Y

S.SOUTH = HALF + 2048 -- the sea's far edge (the south EdgeWall stands here)
S.WEST, S.EAST = -HALF, HALF
S.REBUILD_FROM = HALF - 220 -- the builder deepens the old reef band from here south, never raising land
S.FLOOR = -56 -- the open sea floor (deep, so the water reads as its own colour)
S.SHOAL_Y = SEA_Y - 5 -- shallow sand round islands: the floor shows through as lighter water
S.REEF_WIDTH = 200 -- the floor rises to a reef along the outer edges, so the client ocean takes over with no side wall
S.REEF_Y = SEA_Y - 24 -- shallower, the far terrain drew the reef as a dark line across the horizon (seen in Studio)

S.ISLANDS = {
	-- the first stop: its zone ~8 s of surfing from the Southern Shore waystone, the cay itself ~12 s
	{ id = "Gullstone", name = "Gullstone Cay", kind = "isle", c = V2(-750, 4340), r = 80, top = 9, shoal = 190 },
	{ id = "Driftwood", name = "Driftwood Key", kind = "isle", c = V2(-2400, 5050), r = 190, top = 100, shoal = 330 }, -- tall: seen from the beach, a glide launch
	{
		id = "Inkwell",
		name = "Inkwell Atoll",
		kind = "atoll",
		c = V2(1900, 5150),
		r = 260,
		top = 5,
		shoal = 390,
		gap = math.atan2(-1130, -2200), -- opens north-west, straight toward the Southern Shore beach
	},
	-- the far island: the Sunken Tome stands on it and its waystone brings surfers back
	{ id = "Farshore", name = "Farshore", kind = "isle", c = V2(-150, 5600), r = 280, top = 38, shoal = 420 },
} :: { Island }

-- The Quill Stacks (a field to weave through on the way to the atoll) and lone stacks that mark the sea's corners.
S.STACKS = {
	{ c = V2(380, 4620), r = 26, h = 120 },
	{ c = V2(520, 4700), r = 20, h = 85 },
	{ c = V2(450, 4800), r = 32, h = 150 },
	{ c = V2(640, 4760), r = 18, h = 70 },
	{ c = V2(600, 4880), r = 24, h = 110 },
	{ c = V2(760, 4860), r = 16, h = 60 },
	{ c = V2(700, 4980), r = 28, h = 135 },
	{ c = V2(-3000, 4450), r = 30, h = 140 },
	{ c = V2(3000, 4500), r = 34, h = 160 },
	{ c = V2(3200, 5650), r = 28, h = 120 },
	{ c = V2(-3300, 5750), r = 26, h = 110 },
	{ c = V2(1050, 5750), r = 22, h = 95 },
	{ c = V2(2105, 5255), r = 26, h = 150, on = "Inkwell" }, -- the atoll's spire, on the ring across from the mouth
} :: { Stack }

-- A rock arch to surf through: two legs and a lintel between their tops (the builder fills the lintel as a block).
S.ARCH = {
	legs = { { c = V2(-1300, 5320), r = 24, h = 92 }, { c = V2(-1190, 5390), r = 24, h = 86 } } :: { Stack },
	lintelBottom = 58, -- above the sea: the clear height under it
	lintelTop = 80,
	lintelWidth = 40,
}

-- The Sunken Tome: a giant stone book half sunk on Farshore's north shore, pages open toward the mainland.
S.TOME = { c = V2(-150, 5360), facing = V2(0, -1) }
S.WAYSTONE = { id = "Farshore", at = V2(0, 5480) } -- also in WorldLayout.WAYSTONES (the spec checks they match)

-- Sea chests (server SeaTreasure): one-time gold for each player, opened with a prompt. The server reads gold here.
export type Chest = { id: string, island: string, at: Vector2, gold: number }
S.CHESTS = {
	{ id = "GullstoneChest", island = "Gullstone", at = V2(-735, 4360), gold = 60 },
	{ id = "DriftwoodChest", island = "Driftwood", at = V2(-2460, 5090), gold = 80 },
	{ id = "InkwellChest", island = "Inkwell", at = V2(1900, 5380), gold = 80 },
	{ id = "FarshoreChest", island = "Farshore", at = V2(-150, 5620), gold = 150 }, -- the hilltop behind the Tome
} :: { Chest }
S.CHEST_RANGE = 12 -- studs from the chest model the server accepts an open (the prompt reaches 8)

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Ground of one island at distance d from its centre and angle a (nil outside its land radius).
local function islandGround(island: Island, d: number, a: number): number?
	if d > island.r then
		return nil
	end
	local sea = SEA_Y
	if island.kind == "atoll" then
		local ring = 1 - smooth(0, 40, math.abs(d - (island.r - 30)))
		local gap = island.gap or 0
		local off = math.abs(((a - gap + math.pi) % (2 * math.pi)) - math.pi)
		ring *= smooth(0.18, 0.3, off) -- the opening
		return lerp(sea - 10, sea + island.top, ring)
	end
	local beach = smooth(island.r, island.r * 0.75, d) -- 0 at the waterline, 1 inland
	local hill = smooth(island.r * 0.75, island.r * 0.25, d)
	return lerp(sea - 1.5, sea + 2.5, beach) + (island.top - 2.5) * hill
end

-- Height of the sea floor or island ground at (x, z), and what it is made of ("sand", "grass" or "rock"). Pure: the
-- builder and the spec both read it.
function S.groundAt(x: number, z: number): (number, string)
	local sea = SEA_Y
	local floor = S.FLOOR + 6 * math.noise(x / 420, z / 420, 3.7)
	-- the shelf below the old south beach slopes down into the open sea
	floor = math.max(floor, lerp(sea - 6, S.FLOOR, smooth(S.REBUILD_FROM, HALF + 150, z)))
	local land, kind = -math.huge, "sand"
	for _, island in S.ISLANDS do
		local dx, dz = x - island.c.X, z - island.c.Y
		local d = math.sqrt(dx * dx + dz * dz)
		if d < island.shoal then
			floor = math.max(floor, lerp(floor, S.SHOAL_Y, smooth(island.shoal, island.r, d)))
			local g = islandGround(island, d, math.atan2(dz, dx))
			if g and g > land then
				land = g
				kind = if island.kind ~= "isle"
						or island.top < 15
						or g <= sea + 4
					then "sand"
					elseif g > sea + 45 then "rock" -- a tall island's crown is bare rock
					else "grass"
			end
		end
	end
	local stacks = table.clone(S.STACKS)
	for _, leg in S.ARCH.legs do
		table.insert(stacks, leg)
	end
	for _, stack in stacks do
		local d = (V2(x, z) - stack.c).Magnitude
		if d < stack.r + 14 then
			local skirt = lerp(sea - 3, floor, smooth(stack.r, stack.r + 14, d))
			local g = if d <= stack.r then sea + stack.h * (1 - 0.15 * (d / stack.r) ^ 2) else skirt
			if g > land then
				land = g
				kind = if d <= stack.r then "rock" else "sand"
			end
		end
	end
	local edge = math.min(x - S.WEST, S.EAST - x, S.SOUTH - z)
	floor = lerp(floor, S.REEF_Y, smooth(S.REEF_WIDTH, 40, edge))
	if land > floor then
		return land, kind
	end
	return floor, "sand"
end

-- True when (x, z) lies inside the playable sea rectangle south of the old world edge.
function S.inSea(x: number, z: number): boolean
	return z > HALF and z <= S.SOUTH and x >= S.WEST and x <= S.EAST
end

return S

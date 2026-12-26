--!strict
-- Headless spec for Islands (`lune run test`): the rows agree with the modules their numbers come from, shore is a true
-- distance on every side, and a new island really is one more row.
local Islands = require(script.Parent.Islands)
local SeaLayout = require(script.Parent.SeaLayout)
local WorldLayout = require(script.Parent.WorldLayout)

local V2, V3 = Vector2.new, Vector3.new

local function near(a: number, b: number, what: string)
	assert(math.abs(a - b) < 0.01, `{what}: {a}, wanted {b}`)
end

return function()
	local ids: { [string]: boolean } = {}
	for _, island in Islands.LIST do
		assert(not ids[island.id], `{island.id} is listed once`)
		ids[island.id] = true
	end
	for _, island in Islands.LIST do
		assert(not island.seam or ids[island.seam], `{island.id}'s seam is a row`)
	end

	-- which island
	assert(Islands.at(0, 0) == "MythIsland" and Islands.at(0, 5600) == "MythIsland", "the land and its Southern Sea")
	assert(Islands.at(400, -700, 5900) == "SkyRealm" and Islands.at(400, -700) == "MythIsland", "the isles stand above")
	assert(Islands.at(-2100, -2600, -525) == "Underworld", "the Embermaw lies below")
	assert(Islands.at(-450, 1900, -600) == "MythIsland", "the other caves belong to the island over them")
	assert(Islands.at(5100, 1200) == "ConvergenceZone", "the rift stands in the sea off the east coast")
	assert(Islands.at(-9000, 0) == nil, "nothing out there")

	-- the coast: land positive, sea negative, true distances
	near(Islands.shore(0, 0), 3800, "the middle")
	near(Islands.shore(3500, 0), 300, "the east land")
	near(Islands.shore(0, 3800), 0, "the south waterline")
	near(Islands.shore(-3000, -3700), 100, "the north shore")
	near(Islands.shore(0, 4340), -540, "the Southern Sea")
	near(Islands.shore(3800 + 300, 3800 + 400), -500, "past a corner")
	for _, point in WorldLayout.POI :: { [string]: Vector2 } do
		assert(Islands.shore(point.X, point.Y) > 0, "every landmark stands on land")
	end
	for _, cay in SeaLayout.ISLANDS do
		assert(Islands.shore(cay.c.X, cay.c.Y) < 0, `{cay.id} counts as sea`)
	end

	-- the bounds, against the Southern Sea's own
	local low, high = Islands.worldBounds()
	assert(low == V2(SeaLayout.WEST, -WorldLayout.HALF), "the low corner")
	assert(high == V2(SeaLayout.EAST, SeaLayout.SOUTH), "the high corner")
	assert(Islands.beyondHome() == 0, "no island reaches past Aevrathos: the world map looks as before")

	-- a new island is one more row: a round one far to the east
	table.insert(Islands.LIST, {
		id = "Test",
		name = "Test",
		origin = V2(9000, 0),
		bounds = { min = V3(7000, -1000, -2000), max = V3(11000, 5000, 2000) },
		coast = { half = V2(1500, 1500), corner = 1500 },
		region = "Overworld",
		open = true,
	})
	local ok, err = pcall(function()
		assert(Islands.at(9000, 0) == "Test", "it is found")
		near(Islands.shore(9000, 0), 1500, "its middle is land")
		near(Islands.shore(9000 + 1500, 0), 0, "its waterline")
		near(Islands.shore(9000 + 1200, 1600), -500, "its coast is round")
		near(Islands.shore(3500, 0), 300, "the first island keeps its coast")
		local _, far = Islands.worldBounds()
		assert(far.X == 11000, "the world reaches round it")
		near(Islands.beyondHome(), 11000 - SeaLayout.EAST, "the world map reaches it")
	end)
	table.remove(Islands.LIST)
	assert(ok, err)
end

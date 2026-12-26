--!strict
-- Headless spec for CloudAtmosphereConfig (`lune run test`).
local Config = require(script.Parent.CloudAtmosphereConfig)
local IslandCatalog = require(script.Parent.IslandCatalog)

return function()
	local C = Config
	assert(C.CLOUD_BASE_Y - C.EDGE > IslandCatalog.SLOT.y + 300, "the clouds sit on the islands")
	assert(C.CLOUD_TOP_Y - C.CLOUD_BASE_Y >= 4 * C.EDGE, "the cloud layer is too thin to hide the change of sky")
	assert(C.CLOUD_TOP_Y + C.EDGE < C.SPACE_START_Y and C.SPACE_START_Y < C.SPACE_FULL_Y, "heights out of order")

	-- the ground and the islands keep their own look untouched
	for _, y in { -600, 0, 1500, IslandCatalog.SLOT.y + 300 } do
		local mist, above, space = C.weights(y)
		assert(mist == 0 and above == 0 and space == 0 and C.groundShare(y) == 1, `the sky changes at y {y}`)
	end
	local mist, above = C.weights(C.middle())
	assert(mist == 1 and above == 0 and C.groundShare(C.middle()) == 0, "the middle of the clouds is not a whiteout")
	local m2, a2, s2 = C.weights(C.SPACE_FULL_Y)
	assert(m2 == 0 and a2 == 1 and s2 == 1, "space is not reached")

	-- the cloud floor lies over every peak and under the islands, and shows only from above
	local floor = C.FLOOR
	assert(floor.y > 2400 and floor.y < IslandCatalog.SLOT.y - 500, "the cloud floor touches land")
	assert(floor.from > floor.y + 100, "the cloud floor shows from inside it")
	assert(C.floorShare(2500) == 0 and C.floorShare(IslandCatalog.SLOT.y) == 1, "cloud floor heights")

	-- no jumps on the way up
	local lm, la, ls = 0, 0, 0
	for y = 4000, 10000, 10 do
		local m, a, s = C.weights(y)
		assert(math.max(math.abs(m - lm), math.abs(a - la), math.abs(s - ls)) < 0.06, `a jump at y {y}`)
		lm, la, ls = m, a, s
	end

	local base, top = C.CLOUD_BASE_Y, C.CLOUD_TOP_Y
	assert(C.crossing(base - 30, 200, 0.1) == base, "a fast climb breaches the base")
	assert(C.crossing(top + 30, -200, 0.1) == top, "a fast fall breaches the top")
	assert(C.crossing(base + 15, 200, 0.1) == base, "a crossing between two updates counts")
	assert(C.crossing(base - 30, 20, 0.1) == nil, "a slow climb is quiet")
	assert(C.crossing(base - 30, 0, 0.1) == nil, "standing still is quiet")
	assert(C.crossing(base - 30, 40000, 0.1) == nil, "a teleport is quiet")
	assert(C.crossing(100, 200, 0.1) == nil, "a jump on the ground is quiet")
	assert(C.strength(0) == 0.35 and C.strength(9999) == 1, "strength range")

	assert(C.heroShare(12, 0.58) == 1 and C.heroShare(16.5, 0.6) == 1, "no painted clouds by day")
	assert(C.heroShare(0, 0.5) == 0 and C.heroShare(22, 0.5) == 0, "painted clouds at night")
	assert(C.heroShare(12, 0.95) == 0, "painted clouds in a storm")
	assert(C.lowSun(12) == 0 and C.lowSun(17) == 1, "the low sun's colours and veil")
	assert(#C.TEXTURES.dome == 8, "the picture is cut into 8 panels (tools/make_sky_dome.py)")

	local sets: { [string]: { string } } = C.TEXTURES.sets
	for name, ids in sets do
		assert(#ids == 0 or #ids == 8, `the {name} set needs 8 ids or none`)
	end
	local real = table.clone(sets)
	local function clear()
		sets.golden, sets.night, sets.storm = {}, {}, {}
	end
	clear()
	assert(C.cloudSet(17, 0.5) == "day" and C.cloudSet(0, 0.5) == "day", "an empty set falls back")
	assert(C.heroShare(0, 0.5) == 0 and C.heroShare(12, 0.95) == 0, "an empty set shows night or storm clouds")
	local filled = table.create(8, "rbxassetid://1")
	sets.golden, sets.night, sets.storm = filled, filled, filled
	assert(C.cloudSet(12, 0.5) == "day" and C.cloudSet(17, 0.5) == "golden", "the golden set is not used")
	assert(C.cloudSet(0, 0.5) == "night" and C.heroShare(0, 0.5) == 1, "the night set is not used")
	assert(C.cloudSet(12, 0.95) == "storm" and C.heroShare(12, 0.95) == 1, "the storm set is not used")
	sets.golden, sets.night, sets.storm = real.golden, real.night, real.storm
end

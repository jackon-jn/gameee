--!strict
-- Headless spec for the Frontier regions and lockedEdge (`lune run test`).
local Frontier = require(script.Parent.Frontier)

local function idAt(x: number, z: number): string
	return Frontier.regionAt(x, z).id
end

local function region(id: string): Frontier.Region
	for _, candidate in Frontier.REGIONS do
		if candidate.id == id then
			return candidate
		end
	end
	error(`no region {id}`)
end

return function()
	assert(idAt(0, 178) == "meadows", "spawn is in the meadows")
	assert(idAt(2150, -2150) == "solarian", "the castle is in Solarian")
	assert(idAt(-2200, -2200) == "draconic", "Cinderhold is in the Draconic lands")
	assert(idAt(-2900, 300) == "noctis", "the cathedrals are in Noctis")
	assert(idAt(2300, 2000) == "sylvana", "the World Tree is in Sylvana")
	assert(idAt(3900, 0) == "cyber", "far east")
	assert(idAt(0, 3900) == "sea", "far south")
	assert(idAt(760, -760) == "meadows", "Hilltop Shrine waystone")
	assert(idAt(-70, 790) == "meadows", "Dawn Meadow camp waystone")

	assert(Frontier.isOpen(region("meadows"), 1), "meadows open in week 1")
	assert(not Frontier.isOpen(region("cyber"), 1), "cyber locked in week 1")
	assert(Frontier.isOpen(region("cyber"), 2), "cyber open in week 2")
	assert(not Frontier.isOpen(region("noctis"), 99), "noctis never opens")
	assert(
		Frontier.isOpen(region("astral"), 1) and Frontier.isOpen(region("sea"), 1),
		"the south coast opens in week 1"
	)
	assert(not Frontier.isOpen(region("harbour"), 1), "the harbour beside it stays sealed")

	-- with the south open, the nearest sealed border from the spawn is the noctis one, west: |s| / 2 from the origin
	local distance, locked = Frontier.lockedEdge(0, 0, 1)
	assert(math.abs(distance - math.sqrt(3700 ^ 2 + 300 ^ 2) / 2) < 1, "edge from the spawn")
	assert(locked ~= nil and locked.id == "noctis", "edge names the noctis region")
	local beach = Frontier.lockedEdge(-300, 3832, 1)
	assert(beach > Frontier.WARN_DISTANCE, "the beach waystone stands clear of the sealed haze")
	local inside, insideRegion = Frontier.lockedEdge(2150, -2150, 1)
	assert(inside == 0 and insideRegion ~= nil and insideRegion.id == "solarian", "inside solarian is 0")

	local seen: { [string]: boolean } = {}
	for _, candidate in Frontier.REGIONS do
		assert(not seen[candidate.id], `duplicate id {candidate.id}`)
		seen[candidate.id] = true
		-- cyber and the sea sit just past the 4,096 edge, so their cells start inside the map
		assert(math.abs(candidate.seed.x) <= 4400 and math.abs(candidate.seed.z) <= 4400, "seed near the map")
	end
end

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
	for _, candidate in Frontier.REGIONS do
		assert(Frontier.isOpen(candidate, 1), `{candidate.id} open in week 1`)
	end

	assert(Frontier.lockedEdge(0, 0, 1) == math.huge, "nothing is sealed in week 1")

	-- a region sealed again: its edge from the spawn is halfway to its seed at x 4,200
	local cyber = region("cyber")
	local opensWeek = cyber.opensWeek
	cyber.opensWeek = nil
	local distance, sealed = Frontier.lockedEdge(0, 0, 1)
	cyber.opensWeek = opensWeek
	assert(distance == 2100, `the sealed east begins 2,100 studs out, not {distance}`)
	assert(sealed == cyber, "the sealed region is the cyber one")

	local seen: { [string]: boolean } = {}
	for _, candidate in Frontier.REGIONS do
		assert(not seen[candidate.id], `duplicate id {candidate.id}`)
		seen[candidate.id] = true
		-- cyber and the sea sit just past the 4,096 edge, so their cells start inside the map
		assert(math.abs(candidate.seed.x) <= 4400 and math.abs(candidate.seed.z) <= 4400, "seed near the map")
	end
end

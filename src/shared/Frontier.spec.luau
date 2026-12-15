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
	assert(idAt(72, -2264) == "solarian", "solarian seed")
	assert(idAt(3000, 0) == "cyber", "far east")
	assert(idAt(-3000, 0) == "noctis", "far west")
	assert(idAt(0, 3500) == "sea", "far south")
	assert(idAt(382, -806) == "meadows", "Castle Road waystone")
	assert(idAt(-230, -470) == "meadows", "second waystone")

	assert(Frontier.isOpen(region("meadows"), 1), "meadows open in week 1")
	assert(not Frontier.isOpen(region("cyber"), 1), "cyber locked in week 1")
	assert(Frontier.isOpen(region("cyber"), 2), "cyber open in week 2")
	assert(not Frontier.isOpen(region("noctis"), 99), "noctis never opens")

	local distance, locked = Frontier.lockedEdge(72, -264, 1)
	assert(math.abs(distance - 1000) < 1, "edge from the meadows seed is about 1000")
	assert(locked ~= nil and not Frontier.isOpen(locked, 1), "edge names a locked region")
	local inside, insideRegion = Frontier.lockedEdge(72, -1300, 1)
	assert(inside == 0 and insideRegion ~= nil and insideRegion.id == "solarian", "inside solarian is 0")

	local seen: { [string]: boolean } = {}
	for _, candidate in Frontier.REGIONS do
		assert(not seen[candidate.id], `duplicate id {candidate.id}`)
		seen[candidate.id] = true
		assert(math.abs(candidate.seed.x) <= 4096 and math.abs(candidate.seed.z) <= 4096, "seed inside the map")
	end
end

--!strict
-- Frontier regions: Voronoi cells around seed points, which week each opens, and the distance to a locked border (docs/MVP-SPEC.md, Frontier).
-- Week 1 (2026-12-20): every mythic region is open; only the cyber east stays sealed until Week 2.
local Frontier = {}

Frontier.CURRENT_WEEK = 1
Frontier.DEV_USER_IDS = { 373612493 }
Frontier.DEV_GROUP_ID = 1084631941
Frontier.DEV_MIN_RANK = 254
Frontier.CHECK_PERIOD = 1 -- seconds between server position checks
Frontier.WARN_DISTANCE = 150 -- studs from a locked border where the haze starts
Frontier.BLOCKED_COOLDOWN = 3 -- seconds between Blocked messages to one player
Frontier.SKY_Y = 900 -- at or above this nothing is sealed: sky places reached only by portals (terrain peaks stay under 800)

export type Region = {
	id: string,
	name: string,
	seed: { x: number, z: number },
	opensWeek: number?, -- nil = never opens yet
	tint: Color3,
	line: string,
}

Frontier.REGIONS = {
	{
		id = "meadows",
		name = "Central Meadows",
		seed = { x = 0, z = 0 },
		opensWeek = 1,
		tint = Color3.fromRGB(255, 236, 190),
		line = "",
	},
	{
		id = "solarian",
		name = "Solarian Sanctum",
		seed = { x = 2700, z = -2700 },
		opensWeek = 1,
		tint = Color3.fromRGB(255, 226, 150),
		line = "The sun-sealed pass is still unwritten.",
	},
	{
		id = "sylvana",
		name = "Sylvana Concordat",
		seed = { x = 2900, z = 2600 },
		opensWeek = 1,
		tint = Color3.fromRGB(150, 230, 160),
		line = "The World Tree's roots hold the way shut.",
	},
	{
		id = "draconic",
		name = "Draconic Hegemony",
		seed = { x = -2700, z = -2700 },
		opensWeek = 1,
		tint = Color3.fromRGB(255, 140, 90),
		line = "The bridge over the fire has fallen.",
	},
	{
		id = "cyber",
		name = "The Glitch Frontier",
		seed = { x = 4200, z = 0 },
		opensWeek = 2,
		tint = Color3.fromRGB(90, 230, 255),
		line = "Something is rewriting the east.",
	},
	{
		id = "noctis",
		name = "Noctis Dominion",
		seed = { x = -3700, z = 300 },
		opensWeek = 1,
		tint = Color3.fromRGB(170, 120, 230),
		line = "Twilight will not let you pass. Not yet.",
	},
	{
		id = "astral",
		name = "Astral & Abyssal Enclave",
		seed = { x = -400, z = 2900 },
		opensWeek = 1, -- the south coast: walk the Astral land to the cliff, glide to the beach
		tint = Color3.fromRGB(190, 140, 255),
		line = "The rift has not opened.",
	},
	{
		id = "harbour",
		name = "Harbour Reach",
		seed = { x = -2900, z = 2900 },
		opensWeek = 1,
		tint = Color3.fromRGB(150, 200, 230),
		line = "The harbour road waits for its chapter.",
	},
	{
		id = "sea",
		name = "The Southern Sea",
		seed = { x = 0, z = 4200 },
		opensWeek = 1,
		tint = Color3.fromRGB(120, 170, 210),
		line = "The sea is not yet written.",
	},
} :: { Region }

local function distanceSquared(ax: number, az: number, bx: number, bz: number): number
	return (ax - bx) ^ 2 + (az - bz) ^ 2
end

-- The region whose seed is nearest to the point.
function Frontier.regionAt(x: number, z: number): Region
	local best = Frontier.REGIONS[1]
	local bestDistance = math.huge
	for _, region in Frontier.REGIONS do
		local distance = distanceSquared(x, z, region.seed.x, region.seed.z)
		if distance < bestDistance then
			best, bestDistance = region, distance
		end
	end
	return best
end

function Frontier.isOpen(region: Region, week: number): boolean
	return region.opensWeek ~= nil and region.opensWeek <= week
end

-- Distance to the nearest border with a locked region, and that region. 0 inside a locked region.
function Frontier.lockedEdge(x: number, z: number, week: number): (number, Region?)
	local own = Frontier.regionAt(x, z)
	if not Frontier.isOpen(own, week) then
		return 0, own
	end
	local bestDistance = math.huge
	local bestRegion: Region? = nil
	for _, other in Frontier.REGIONS do
		if not Frontier.isOpen(other, week) then
			local a, b = own.seed, other.seed
			-- distance from the point to the bisector between the two seeds
			local distance = (distanceSquared(x, z, b.x, b.z) - distanceSquared(x, z, a.x, a.z))
				/ (2 * math.sqrt(distanceSquared(a.x, a.z, b.x, b.z)))
			if distance < bestDistance then
				bestDistance, bestRegion = distance, other
			end
		end
	end
	return bestDistance, bestRegion
end

return Frontier

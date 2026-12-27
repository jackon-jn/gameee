--!strict
-- Everything broken with a tool: the numbers of a swing, the sweet spot, the kinds of ore rock and tree, where each rock
-- stands and which tree models are which kind (docs/MVP-SPEC.md "Gathering"). Pure: the server decides with it and the
-- client draws with it.
local Frontier = require(script.Parent.Frontier)
local PlateauLayout = require(script.Parent.PlateauLayout)

local MiningConfig = {}

local V2 = Vector2.new

MiningConfig.TAG = "OreRock" -- the Model the server makes for each spot
MiningConfig.TREE_TAG = "ChopTree" -- a tree of the open world, tagged by the world builder
MiningConfig.SWING_TIME = 0.6 -- seconds between swings
MiningConfig.SWING_SLACK = 0.1 -- what the server forgives in that gap (ping jitter)
MiningConfig.HIT_AT = 0.25 -- seconds into a swing when the tool lands (client pose and chips)
MiningConfig.SERVER_RANGE = 14 -- studs from the node's surface a swing reaches; only the server decides
MiningConfig.MIN_SHARE = 0.1 -- of a node's health a player must have dealt to be paid
MiningConfig.SHRINK_TO = 0.55 -- a nearly broken rock's size, as a share of a whole one (client only)
MiningConfig.BAR_RANGE = 40 -- studs: name and health bar show (client only)
-- The sweet spot is a direction around the node, in degrees (`around`).
MiningConfig.SWEET = {
	width = 29, -- to either side of it still counts
	multiplier = 2,
	jumpMin = 50, -- how far it moves after a critical blow
	jumpMax = 80,
	bonusAt = 2, -- critical blows on one node, whoever strikes them, that add `bonus` to the yield of everyone paid
	bonus = 1,
	patience = 3, -- plain blows in a row before it comes to whoever is striking
}

export type Kind = {
	id: string,
	name: string,
	tool: string, -- a GatheringConfig.TOOLS name
	tier: number, -- lowest tool tier that can hurt it
	item: string, -- an Items id
	hp: number,
	min: number, -- goods for each player who is paid
	max: number,
	respawn: number, -- seconds after it breaks
	color: Color3, -- the chips; on a rock also the ore showing in the stone
	size: number?, -- studs across, rocks only
	glow: number?, -- brightness of the ore's own faint light, for rocks in the dark
}
MiningConfig.KINDS = {
	Iron = {
		id = "Iron",
		name = "Iron Vein",
		tool = "Pickaxe",
		tier = 1,
		item = "IronOre",
		hp = 100,
		min = 1,
		max = 2,
		respawn = 120,
		size = 6,
		color = Color3.fromRGB(122, 78, 56),
	},
	Amethyst = {
		id = "Amethyst",
		name = "Amethyst Cluster",
		tool = "Pickaxe",
		tier = 2,
		item = "Amethyst",
		hp = 160,
		min = 1,
		max = 1,
		respawn = 180,
		size = 7,
		color = Color3.fromRGB(104, 74, 138),
		glow = 1.6,
	},
	Starglass = {
		id = "Starglass",
		name = "Starglass Seam",
		tool = "Pickaxe",
		tier = 3,
		item = "Starglass",
		hp = 240,
		min = 1,
		max = 1,
		respawn = 240,
		size = 8,
		color = Color3.fromRGB(96, 118, 148),
		glow = 1.6,
	},
	Greenwood = {
		id = "Greenwood",
		name = "Greenwood",
		tool = "Axe",
		tier = 1,
		item = "Timber",
		hp = 100,
		min = 2,
		max = 3,
		respawn = 240,
		color = Color3.fromRGB(134, 96, 62),
	},
	Elderwood = {
		id = "Elderwood",
		name = "Elderwood",
		tool = "Axe",
		tier = 2,
		item = "Heartwood",
		hp = 160,
		min = 2,
		max = 2,
		respawn = 480,
		color = Color3.fromRGB(150, 84, 44),
	},
	Blackwood = {
		id = "Blackwood",
		name = "Blackwood",
		tool = "Axe",
		tier = 3,
		item = "Blackwood",
		hp = 240,
		min = 1,
		max = 2,
		respawn = 900,
		color = Color3.fromRGB(58, 50, 48),
	},
} :: { [string]: Kind }

-- Tree model (tools/world/MapBuilder/WorldFoliage.luau) to kind; the world builder tags by it.
MiningConfig.TREES = {
	Pine_A = "Greenwood",
	Pine_B = "Greenwood",
	WindsweptPine = "Greenwood",
	Oak_B = "Greenwood",
	Oak_C = "Greenwood",
	Autumn_A = "Greenwood",
	GnarledOak_A = "Elderwood",
	GnarledOak_B = "Elderwood",
	GoldenMaple_L = "Elderwood",
	GoldenMaple_M = "Elderwood",
	Deadwood = "Blackwood",
	DeadTree_A = "Blackwood",
	CharredTrunk = "Blackwood",
} :: { [string]: string }

-- `at` is (x, z); the server finds the ground below `from`. On the surface iron stands near the hub and the Pilgrim
-- Road, amethyst farther out and starglass by the far kingdoms (all checked bare and gentle in Gameeee on 2026-12-25);
-- the rest is on the floor of Amethyst Hollow and down the levels of the two caves of CaveLayout.
-- `site` names the WorldLayout pad of a special place the rock stands in.
export type Spot = { kind: string, at: Vector2, from: number, site: string? }
local LAND, CAVE = 400, -520
MiningConfig.SPOTS = {
	-- one outside each cave mouth, by daylight
	{ kind = "Iron", at = V2(-319, -762), from = LAND },
	{ kind = "Iron", at = V2(120, 1566), from = LAND },
	{ kind = "Iron", at = V2(-1524, 385), from = LAND },
	{ kind = "Iron", at = V2(-1599, 322), from = LAND },
	{ kind = "Iron", at = V2(-1808, 337), from = LAND },
	{ kind = "Iron", at = V2(-1873, 409), from = LAND },
	{ kind = "Iron", at = V2(-1948, 346), from = LAND },
	{ kind = "Iron", at = V2(-2083, 424), from = LAND },
	{ kind = "Iron", at = V2(-2157, 361), from = LAND },
	{ kind = "Iron", at = V2(-2292, 438), from = LAND },
	{ kind = "Iron", at = V2(-2367, 375), from = LAND },
	{ kind = "Iron", at = V2(252, -588), from = LAND },
	{ kind = "Iron", at = V2(-276, -588), from = LAND },
	{ kind = "Iron", at = V2(-348, -972), from = LAND },
	{ kind = "Iron", at = V2(-756, -828), from = LAND },
	{ kind = "Iron", at = V2(-864, 420), from = LAND },
	{ kind = "Iron", at = V2(516, -1020), from = LAND },
	{ kind = "Iron", at = V2(1068, -324), from = LAND },
	{ kind = "Iron", at = V2(-852, 1068), from = LAND },
	{ kind = "Iron", at = V2(1164, 1020), from = LAND },
	{ kind = "Iron", at = V2(1229, 413), from = LAND },
	{ kind = "Iron", at = V2(684, 1380), from = LAND },
	{ kind = "Iron", at = V2(-204, 1356), from = LAND },
	{ kind = "Iron", at = V2(60, -1380), from = LAND },
	{ kind = "Iron", at = V2(-1044, -1020), from = LAND },
	{ kind = "Iron", at = V2(-468, -1332), from = LAND },
	{ kind = "Iron", at = V2(420, -1500), from = LAND },
	{ kind = "Amethyst", at = V2(948, 1812), from = LAND },
	{ kind = "Amethyst", at = V2(-660, 1980), from = LAND },
	{ kind = "Amethyst", at = V2(2004, 372), from = LAND },
	{ kind = "Amethyst", at = V2(1416, -1572), from = LAND },
	{ kind = "Amethyst", at = V2(1764, -1140), from = LAND },
	{ kind = "Amethyst", at = V2(1224, 1428), from = LAND },
	{ kind = "Amethyst", at = V2(-780, -2244), from = LAND },
	{ kind = "Amethyst", at = V2(-348, -2172), from = LAND },
	{ kind = "Amethyst", at = V2(1164, 2076), from = LAND },
	{ kind = "Amethyst", at = V2(2328, -1212), from = LAND },
	{ kind = "Amethyst", at = V2(-1416, -1692), from = LAND },
	{ kind = "Starglass", at = V2(-2716, 884), from = LAND },
	{ kind = "Starglass", at = V2(-3060, 876), from = LAND },
	{ kind = "Starglass", at = V2(2544, 1428), from = LAND },
	{ kind = "Starglass", at = V2(2892, 1812), from = LAND },
	{ kind = "Starglass", at = V2(-2556, -2868), from = LAND },
	{ kind = "Starglass", at = V2(-2988, -1716), from = LAND },
	-- the Crystal Mine Gate (tools/world/MapBuilder/SpecialSitesRuins.luau): three iron in the yard and one on the way
	-- there, amethyst in the old adit (looked for under its roof) and starglass at the chained door
	{ kind = "Iron", at = V2(1258, -628), from = LAND, site = "CrystalMineGate" },
	{ kind = "Iron", at = V2(1249, -613), from = LAND, site = "CrystalMineGate" },
	{ kind = "Iron", at = V2(1294, -595), from = LAND, site = "CrystalMineGate" },
	{ kind = "Iron", at = V2(1095, -306), from = LAND },
	{ kind = "Amethyst", at = V2(1243, -669), from = 90, site = "CrystalMineGate" },
	{ kind = "Starglass", at = V2(1310, -604), from = LAND, site = "CrystalMineGate" },
	{ kind = "Amethyst", at = V2(1596, 1275), from = CAVE },
	{ kind = "Amethyst", at = V2(1505, 1344), from = CAVE },
	{ kind = "Amethyst", at = V2(1392, 1329), from = CAVE },
	{ kind = "Amethyst", at = V2(1322, 1238), from = CAVE },
	{ kind = "Amethyst", at = V2(1337, 1125), from = CAVE },
	{ kind = "Starglass", at = V2(1542, 1070), from = CAVE },
	{ kind = "Starglass", at = V2(1640, 1100), from = CAVE },
	-- Whisperdeep Cave, level by level
	{ kind = "Iron", at = V2(-176, -783), from = 18 },
	{ kind = "Iron", at = V2(-170, -817), from = 18 },
	{ kind = "Amethyst", at = V2(-100, -900), from = -32 },
	{ kind = "Amethyst", at = V2(-130, -912), from = -32 },
	{ kind = "Amethyst", at = V2(-132, -880), from = -32 },
	{ kind = "Amethyst", at = V2(-141, -784), from = -86 },
	{ kind = "Starglass", at = V2(-172, -767), from = -86 },
	{ kind = "Starglass", at = V2(-160, -814), from = -86 },
	-- Sablevein Mine
	{ kind = "Iron", at = V2(223, 1702), from = 116 },
	{ kind = "Iron", at = V2(235, 1673), from = 116 },
	{ kind = "Iron", at = V2(309, 1644), from = 116 },
	{ kind = "Amethyst", at = V2(357, 1823), from = 60 },
	{ kind = "Amethyst", at = V2(333, 1848), from = 60 },
	{ kind = "Amethyst", at = V2(260, 1864), from = 60 },
	{ kind = "Amethyst", at = V2(208, 1835), from = 8 },
	{ kind = "Starglass", at = V2(172, 1864), from = 8 },
	{ kind = "Starglass", at = V2(178, 1829), from = 8 },
} :: { Spot }
for _, at in PlateauLayout.ORE do
	if Frontier.isOpen(Frontier.regionAt(at.X, at.Y), Frontier.CURRENT_WEEK) then
		table.insert(MiningConfig.SPOTS, { kind = "Iron", at = at, from = LAND })
	end
end

-- Whether a rock stands, or will stand again, where something else is about to grow.
function MiningConfig.onSpot(at: Vector3): boolean
	for _, spot in MiningConfig.SPOTS do
		local size = MiningConfig.KINDS[spot.kind].size or 0
		local sameFloor = spot.from == LAND or math.abs(spot.from - at.Y) < 100
		if sameFloor and (spot.at - Vector2.new(at.X, at.Z)).Magnitude < size then
			return true
		end
	end
	return false
end

-- A rock's size as a share of a whole one: it shrinks as it is mined.
function MiningConfig.scale(health: number, max: number): number
	return MiningConfig.SHRINK_TO + (1 - MiningConfig.SHRINK_TO) * math.clamp(health / max, 0, 1)
end

-- True when the player dealt enough of a broken node to be paid.
function MiningConfig.paid(dealt: number, max: number): boolean
	return dealt >= max * MiningConfig.MIN_SHARE
end

-- The direction from a node to a point, in degrees around the vertical: 0 is +X and 90 is +Z.
function MiningConfig.around(node: Vector3, point: Vector3): number
	return math.deg(math.atan2(point.Z - node.Z, point.X - node.X))
end

-- True when someone standing at `angle` around a node stands in front of its sweet spot.
function MiningConfig.isSweet(sweet: number, angle: number): boolean
	return math.abs((sweet - angle + 180) % 360 - 180) <= MiningConfig.SWEET.width
end

return MiningConfig

--!strict
-- Mining numbers, the three kinds of ore rock and where each one stands (docs/MVP-SPEC.md "Mining"). Pure: the server
-- decides with it and the client draws with it.
local MiningConfig = {}

local V2 = Vector2.new

MiningConfig.TOOL_NAME = "Pickaxe"
MiningConfig.TAG = "OreRock" -- the Model the server makes for each spot
MiningConfig.SWING_TIME = 0.6 -- seconds between swings
MiningConfig.SWING_SLACK = 0.1 -- what the server forgives in that gap (ping jitter)
MiningConfig.HIT_AT = 0.25 -- seconds into a swing when the pick lands (client pose and chips)
MiningConfig.DAMAGE = 20
MiningConfig.CRIT_CHANCE = 0.15 -- the server rolls it
MiningConfig.CRIT_MULTIPLIER = 2
MiningConfig.SERVER_RANGE = 14 -- studs from the rock's surface a swing reaches; only the server decides
MiningConfig.FACING = 0.2 -- the rock must lie this far in front of the player (dot product)
MiningConfig.MIN_SHARE = 0.1 -- of a rock's health a player must have dealt to be paid
MiningConfig.SHRINK_TO = 0.55 -- a nearly broken rock's size, as a share of a whole one (client only)
MiningConfig.BAR_RANGE = 40 -- studs: name and health bar show (client only)

export type Kind = {
	id: string,
	name: string,
	item: string, -- an Items id
	hp: number,
	min: number, -- ore for each player who is paid
	max: number,
	respawn: number, -- seconds after it breaks
	size: number, -- studs across
	color: Color3, -- the ore showing in the stone
	glow: number?, -- brightness of the ore's own faint light, for rocks in the dark
}
MiningConfig.KINDS = {
	Iron = {
		id = "Iron",
		name = "Iron Vein",
		item = "IronOre",
		hp = 100,
		min = 1,
		max = 2,
		respawn = 300,
		size = 6,
		color = Color3.fromRGB(122, 78, 56),
	},
	Amethyst = {
		id = "Amethyst",
		name = "Amethyst Cluster",
		item = "Amethyst",
		hp = 160,
		min = 1,
		max = 1,
		respawn = 600,
		size = 7,
		color = Color3.fromRGB(104, 74, 138),
		glow = 1.6,
	},
	Starglass = {
		id = "Starglass",
		name = "Starglass Seam",
		item = "Starglass",
		hp = 240,
		min = 1,
		max = 1,
		respawn = 1200,
		size = 8,
		color = Color3.fromRGB(96, 118, 148),
		glow = 1.6,
	},
} :: { [string]: Kind }

-- `at` is (x, z); the server finds the ground below `from`. Iron stands beside the Pilgrim Road, the rest on the floor
-- of Amethyst Hollow. Checked empty in Gameeee on 2026-12-24.
export type Spot = { kind: string, at: Vector2, from: number }
local ROAD, CAVE = 400, -520
MiningConfig.SPOTS = {
	{ kind = "Iron", at = V2(-1524, 385), from = ROAD },
	{ kind = "Iron", at = V2(-1599, 322), from = ROAD },
	{ kind = "Iron", at = V2(-1808, 337), from = ROAD },
	{ kind = "Iron", at = V2(-1873, 409), from = ROAD },
	{ kind = "Iron", at = V2(-1948, 346), from = ROAD },
	{ kind = "Iron", at = V2(-2083, 424), from = ROAD },
	{ kind = "Iron", at = V2(-2157, 361), from = ROAD },
	{ kind = "Iron", at = V2(-2292, 438), from = ROAD },
	{ kind = "Iron", at = V2(-2367, 375), from = ROAD },
	{ kind = "Amethyst", at = V2(1596, 1275), from = CAVE },
	{ kind = "Amethyst", at = V2(1505, 1344), from = CAVE },
	{ kind = "Amethyst", at = V2(1392, 1329), from = CAVE },
	{ kind = "Amethyst", at = V2(1322, 1238), from = CAVE },
	{ kind = "Amethyst", at = V2(1337, 1125), from = CAVE },
	{ kind = "Starglass", at = V2(1542, 1070), from = CAVE },
	{ kind = "Starglass", at = V2(1640, 1100), from = CAVE },
} :: { Spot }

-- A rock's size as a share of a whole one: it shrinks as it is mined.
function MiningConfig.scale(health: number, max: number): number
	return MiningConfig.SHRINK_TO + (1 - MiningConfig.SHRINK_TO) * math.clamp(health / max, 0, 1)
end

-- True when the player dealt enough of a broken rock to be paid.
function MiningConfig.paid(dealt: number, max: number): boolean
	return dealt >= max * MiningConfig.MIN_SHARE
end

return MiningConfig

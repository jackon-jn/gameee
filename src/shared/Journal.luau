--!strict
-- Quest journal rules (docs/MVP-SPEC.md "Quest journal"): period keys and reset times, the daily, weekly and side
-- quest lists, the seeded pick, progress capping and the claim rule. Pure data and functions, no services.
local Journal = {}

Journal.DAILY_COUNT = 3
Journal.DAILY_GOLD = 80
Journal.WEEKLY_COUNT = 2
Journal.WEEKLY_GOLD = 400
Journal.MAX_ACTIVE_SIDE = 3
Journal.BOARD_RANGE = 24 -- studs from a QuestBoard to take or hand in a side request
Journal.MEET_RANGE = 30 -- studs from a creature that counts as meeting its species

-- Kinds the server counts. walk is in metres; meet counts different species; mend is another player's limb splinted.
Journal.KINDS =
	{ forge = true, travel = true, golem = true, walk = true, meet = true, mend = true } :: { [string]: boolean }

export type Quest = { id: string, title: string, kind: string, goal: number }
export type Side = {
	id: string,
	title: string,
	giver: string,
	text: string,
	kind: string,
	goal: number,
	gold: number,
}

-- Period keys from unix time `t` (UTC). Weeks start on Monday 00:00 UTC (1970-01-01 was a Thursday).
function Journal.dayKey(t: number): number
	return math.floor(t / 86400)
end

function Journal.weekKey(t: number): number
	return math.floor((Journal.dayKey(t) + 3) / 7)
end

-- Unix time of the next reset.
function Journal.nextDay(t: number): number
	return (Journal.dayKey(t) + 1) * 86400
end

function Journal.nextWeek(t: number): number
	return (Journal.weekKey(t) * 7 + 4) * 86400
end

Journal.DAILY = {
	{ id = "strike2", title = "Warm the Anvil", kind = "forge", goal = 2 },
	{ id = "travel2", title = "Stone to Stone", kind = "travel", goal = 2 },
	{ id = "walk1500", title = "A Long Stroll", kind = "walk", goal = 1500 },
	{ id = "greet2", title = "Friendly Faces", kind = "meet", goal = 2 },
} :: { Quest }

Journal.WEEKLY = {
	{ id = "strike10", title = "A Smith's Week", kind = "forge", goal = 10 },
	{ id = "travel8", title = "Road of Waystones", kind = "travel", goal = 8 },
	{ id = "walk10000", title = "Far Horizons", kind = "walk", goal = 10000 },
	{ id = "golem1", title = "The Dawn Giant", kind = "golem", goal = 1 },
	{ id = "greet4", title = "Neighbours of the Wild", kind = "meet", goal = 4 },
} :: { Quest }

Journal.SIDE = {
	{
		id = "smith",
		title = "Sparks for Brenna",
		giver = "Brenna the Smith",
		text = "My anvil has gone cold. Strike three blades there and I will pay you for the noise.",
		kind = "forge",
		goal = 3,
		gold = 150,
	},
	{
		id = "courier",
		title = "Mind the Parcels",
		giver = "Tobin the Courier",
		text = "My boots are worn through. Ride the waystones three times and tell me which ones are kindest.",
		kind = "travel",
		goal = 3,
		gold = 150,
	},
	{
		id = "pilgrim",
		title = "The Long Way Round",
		giver = "Sister Olwen",
		text = "A pilgrim learns by walking. Cover three thousand metres on foot and bring me the dust.",
		kind = "walk",
		goal = 3000,
		gold = 150,
	},
	{
		id = "shepherd",
		title = "Count the Flock",
		giver = "Marrow the Shepherd",
		text = "Some of my friends have no wool at all. Meet three kinds of creatures and say hello for me.",
		kind = "meet",
		goal = 3,
		gold = 150,
	},
	{
		id = "golem",
		title = "A Giant Problem",
		giver = "Captain Ressa",
		text = "The Dawn Giant keeps trampling the road. Help bring it down, and the town will remember.",
		kind = "golem",
		goal = 1,
		gold = 300,
	},
} :: { Side }

-- Park-Miller step: small enough that every product stays exact in a double.
local function nextSeed(x: number): number
	return (x * 16807) % 2147483647
end

-- `count` distinct entries of `pool`, the same for the same (userId, periodKey).
function Journal.pick<T>(pool: { T }, count: number, userId: number, periodKey: number): { T }
	local x = (math.abs(userId) * 31 + math.abs(periodKey) * 17 + 12345) % 2147483647
	if x == 0 then
		x = 1
	end
	local rest = table.clone(pool)
	local picked: { T } = {}
	for _ = 1, math.min(count, #rest) do
		x = nextSeed(x)
		table.insert(picked, table.remove(rest, x % #rest + 1) :: T)
	end
	return picked
end

-- Progress after `amount` more, never above the goal.
function Journal.apply(n: number, goal: number, amount: number): number
	return math.min(goal, n + amount)
end

-- entry = { n, claimed }: the goal is reached, not yet claimed, and the saved period is the current one.
function Journal.canClaim(
	entry: { n: number, claimed: boolean? },
	goal: number,
	savedKey: number,
	currentKey: number
): boolean
	return entry.n >= goal and entry.claimed ~= true and savedKey == currentKey
end

return Journal

--!strict
-- What every kind of gathering shares: the tool tiers the anvil forges, the hourly cap and the Collections tips
-- (docs/MVP-SPEC.md "Gathering"). Pure: the server decides with it and the client draws with it.
local GatheringConfig = {}

GatheringConfig.TOOLS = { "Pickaxe", "Axe" } -- Tool names; the save fields and the `<Tool>Tier` attributes use them too
-- what the Bag says under each tool
GatheringConfig.USE = {
	Pickaxe = "Breaks ore veins. Hold it at an anvil to improve it.",
	Axe = "Fells trees. Hold it at an anvil to improve it.",
} :: { [string]: string }
GatheringConfig.MAX_GOLD_AN_HOUR = 1500 -- worth of goods in a rolling hour, the same as fishing; trees never run out
GatheringConfig.MUTATION_YIELD = 3 -- a rare variant gives this many times as much
GatheringConfig.SHATTER_LOSS = 0.25 -- of each material when a tool shatters on the anvil

local HOUR = 3600
local BUCKET = 60 -- seconds of pay kept as one entry, so an hour is never more than about sixty

export type Tier = {
	name: string,
	damage: number,
	gold: number,
	cost: { [string]: number }, -- Items id to amount
	value: number, -- the forge value that finishes it (Shared.Forge)
}
GatheringConfig.TIERS = {
	{ name = "Worn", damage = 20, gold = 0, cost = {}, value = 0 },
	{ name = "Iron", damage = 28, gold = 150, cost = { IronOre = 12, Timber = 10 }, value = 20 },
	{ name = "Amethyst", damage = 40, gold = 600, cost = { Amethyst = 8, Heartwood = 12 }, value = 50 },
} :: { Tier }

-- Collections, "Ores and wood": where to find each, shown before it is found too.
GatheringConfig.FINDS = {
	{ item = "IronOre", tip = "Red veins by the roads and near the mouth of a cave. Any pickaxe will do." },
	{
		item = "Amethyst",
		tip = "Violet, down in caves, mines and the Hollow; rare in the far hills. Needs an Iron Pickaxe.",
	},
	{
		item = "Starglass",
		tip = "Pale blue, on a cave's lowest floor; rare at the land's edge. Needs an Amethyst Pickaxe.",
	},
	{ item = "Timber", tip = "Pines, young oaks and autumn trees. Any axe will do." },
	{ item = "Heartwood", tip = "Inside gnarled oaks and golden maples. Needs an Iron Axe." },
	{ item = "Blackwood", tip = "Dead and charred trees still stand hard. Needs an Amethyst Axe." },
} :: { { item: string, tip: string } }

-- A tier number that is safe to index TIERS with, whatever a save or an attribute holds.
function GatheringConfig.tierOf(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 1
	end
	return math.clamp(math.floor(value), 1, #GatheringConfig.TIERS)
end

-- What a shattered tool takes from the materials of `cost`.
function GatheringConfig.lost(cost: { [string]: number }): { [string]: number }
	local gone = {}
	for item, n in cost do
		gone[item] = math.ceil(n * GatheringConfig.SHATTER_LOSS)
	end
	return gone
end

export type Paid = { at: number, gold: number }

-- Gold worth a player may still gather, and the seconds until enough old pay has left the hour to gather again (under
-- the cap: until the oldest leaves).
-- Drops entries that are more than an hour old from `log`.
function GatheringConfig.left(log: { Paid }, now: number): (number, number)
	while log[1] and now - log[1].at >= HOUR do
		table.remove(log, 1)
	end
	local left = GatheringConfig.MAX_GOLD_AN_HOUR
	for _, paid in log do
		left -= paid.gold
	end
	local back, wait = left, 0
	for _, paid in log do
		back += paid.gold
		wait = HOUR - (now - paid.at)
		if back > 0 then
			break
		end
	end
	return left, wait
end

function GatheringConfig.pay(log: { Paid }, now: number, gold: number)
	local last = log[#log]
	if last and now - last.at < BUCKET then
		last.gold += gold
	else
		table.insert(log, { at = now, gold = gold })
	end
end

return GatheringConfig

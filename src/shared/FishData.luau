--!strict
-- Every fish: rarity, where, when and in what weather it bites, its weight and what the merchant pays. Pure data plus
-- the rules that pick and price a catch (docs/MVP-SPEC.md "Fishing"). The server rolls; the client only shows.
local Forge = require(script.Parent.Forge)

export type Water = "Pond" | "River" | "Lake" | "Sea" | "Deep"
export type Fish = {
	id: string,
	name: string,
	rarity: string,
	waters: { Water },
	time: string?, -- "Day" or "Night"; nil bites at any hour
	weather: { string }?, -- WorldClock weather ids; nil bites in any weather
	minG: number, -- lightest and heaviest catch, whole grams
	maxG: number,
	value: number, -- gold for one of average weight; the price grows with weight
}
export type Rarity = { id: string, rank: number, weight: number, color: Color3 }

local FishData = {}

FishData.WATER_NAMES =
	{ Pond = "Still water", River = "River", Lake = "Lake", Sea = "Shallow sea", Deep = "Deep sea" } :: { [string]: string }

-- weight = share of bites. A rarity with nothing biting right now drops out and the others share its part.
local WEIGHTS = { Common = 600, Uncommon = 250, Rare = 100, Epic = 40, Legendary = 9, Mythic = 1 }
FishData.RARITIES = {} :: { Rarity }
for _, r in Forge.RARITIES do
	table.insert(FishData.RARITIES, { id = r.id, rank = r.rank, weight = WEIGHTS[r.id], color = r.color })
end
table.insert(
	FishData.RARITIES,
	{ id = "Mythic", rank = 6, weight = WEIGHTS.Mythic, color = Color3.fromRGB(255, 96, 88) }
)
FishData.RARITY = {} :: { [string]: Rarity }
for _, r in FishData.RARITIES do
	FishData.RARITY[r.id] = r
end
FishData.LUCKY_RANK = 3 -- a luck meal multiplies the weight of Rare and better

local RAIN = { "Rain", "Storm" }

FishData.LIST = {
	-- still water, rivers and lakes
	{
		id = "InkMinnow",
		name = "Ink Minnow",
		rarity = "Common",
		waters = { "Pond", "River", "Lake" },
		minG = 50,
		maxG = 300,
		value = 3,
	},
	{
		id = "ReedPerch",
		name = "Reed Perch",
		rarity = "Common",
		waters = { "Pond", "River", "Lake" },
		minG = 300,
		maxG = 1600,
		value = 3,
	},
	{
		id = "SilverDarter",
		name = "Silver Darter",
		rarity = "Common",
		waters = { "River" },
		minG = 200,
		maxG = 1000,
		value = 3,
	},
	{
		id = "PaperCarp",
		name = "Paper Carp",
		rarity = "Uncommon",
		waters = { "Pond", "Lake" },
		minG = 1000,
		maxG = 7000,
		value = 6,
	},
	{
		id = "LanternLoach",
		name = "Lantern Loach",
		rarity = "Uncommon",
		waters = { "Pond", "River" },
		time = "Night",
		minG = 200,
		maxG = 1200,
		value = 7,
	},
	{
		id = "MossTrout",
		name = "Moss Trout",
		rarity = "Uncommon",
		waters = { "River" },
		minG = 500,
		maxG = 4000,
		value = 6,
	},
	{
		id = "GildedKoi",
		name = "Gilded Koi",
		rarity = "Rare",
		waters = { "Pond" },
		minG = 2000,
		maxG = 9000,
		value = 16,
	},
	{
		id = "MirrorPike",
		name = "Mirror Pike",
		rarity = "Rare",
		waters = { "Lake", "River" },
		minG = 2000,
		maxG = 14000,
		value = 16,
	},
	{
		id = "ThunderEel",
		name = "Thunder Eel",
		rarity = "Rare",
		waters = { "Lake", "River", "Pond" },
		weather = RAIN,
		minG = 2000,
		maxG = 12000,
		value = 20,
	},
	{
		id = "CrownSturgeon",
		name = "Crown Sturgeon",
		rarity = "Epic",
		waters = { "Lake", "River" },
		minG = 20000,
		maxG = 120000,
		value = 40,
	},
	{
		id = "Fogwhisker",
		name = "Fogwhisker",
		rarity = "Epic",
		waters = { "Pond", "Lake", "River" },
		weather = { "Fog" },
		minG = 4000,
		maxG = 25000,
		value = 45,
	},
	{
		id = "MoonCarp",
		name = "Moon Carp",
		rarity = "Legendary",
		waters = { "Pond", "Lake" },
		time = "Night",
		minG = 6000,
		maxG = 30000,
		value = 130,
	},
	{
		id = "SunkenScribe",
		name = "Sunken Scribe",
		rarity = "Legendary",
		waters = { "River", "Lake" },
		time = "Day",
		minG = 9000,
		maxG = 45000,
		value = 130,
	},
	{
		id = "FallenStarKoi",
		name = "Fallen Star Koi",
		rarity = "Mythic",
		waters = { "Pond", "River", "Lake" },
		weather = { "Starfall" },
		minG = 5000,
		maxG = 40000,
		value = 400,
	},
	-- the sea, down to FishingConfig.DEEP_AT
	{ id = "TideSprat", name = "Tide Sprat", rarity = "Common", waters = { "Sea" }, minG = 50, maxG = 200, value = 3 },
	{ id = "SandSole", name = "Sand Sole", rarity = "Common", waters = { "Sea" }, minG = 300, maxG = 2000, value = 3 },
	{
		id = "CoralWrasse",
		name = "Coral Wrasse",
		rarity = "Uncommon",
		waters = { "Sea" },
		minG = 500,
		maxG = 5000,
		value = 6,
	},
	{
		id = "SailMackerel",
		name = "Sail Mackerel",
		rarity = "Uncommon",
		waters = { "Sea" },
		time = "Day",
		minG = 1000,
		maxG = 6000,
		value = 6,
	},
	{ id = "Glassfin", name = "Glassfin", rarity = "Rare", waters = { "Sea" }, minG = 1000, maxG = 8000, value = 17 },
	{
		id = "HarbourGrouper",
		name = "Harbour Grouper",
		rarity = "Epic",
		waters = { "Sea" },
		minG = 15000,
		maxG = 90000,
		value = 40,
	},
	{
		id = "StormMarlin",
		name = "Storm Marlin",
		rarity = "Epic",
		waters = { "Sea" },
		weather = RAIN,
		minG = 60000,
		maxG = 300000,
		value = 48,
	},
	{
		id = "DawnwingRay",
		name = "Dawnwing Ray",
		rarity = "Legendary",
		waters = { "Sea" },
		time = "Day",
		minG = 40000,
		maxG = 180000,
		value = 130,
	},
	{
		id = "CometTuna",
		name = "Comet Tuna",
		rarity = "Mythic",
		waters = { "Sea" },
		weather = { "Starfall" },
		minG = 80000,
		maxG = 400000,
		value = 400,
	},
	-- the deep sea
	{
		id = "HollowCod",
		name = "Hollow Cod",
		rarity = "Common",
		waters = { "Deep" },
		minG = 1000,
		maxG = 9000,
		value = 4,
	},
	{
		id = "InkveilSquid",
		name = "Inkveil Squid",
		rarity = "Uncommon",
		waters = { "Deep" },
		minG = 2000,
		maxG = 14000,
		value = 8,
	},
	{ id = "RiftEel", name = "Rift Eel", rarity = "Rare", waters = { "Deep" }, minG = 8000, maxG = 40000, value = 20 },
	{
		id = "Bellwhale",
		name = "Bellwhale Calf",
		rarity = "Epic",
		waters = { "Deep" },
		minG = 80000,
		maxG = 400000,
		value = 50,
	},
	{
		id = "DrownedKing",
		name = "Drowned King",
		rarity = "Legendary",
		waters = { "Deep" },
		minG = 150000,
		maxG = 600000,
		value = 160,
	},
	{
		id = "Unwritten",
		name = "The Unwritten",
		rarity = "Mythic",
		waters = { "Deep" },
		time = "Night",
		minG = 300000,
		maxG = 900000,
		value = 450,
	},
} :: { Fish }

FishData.BY_ID = {} :: { [string]: Fish }
for _, fish in FishData.LIST do
	FishData.BY_ID[fish.id] = fish
end

-- `conditions` is the server's WorldClock.conditions(): "Night" when it is night, and the weather when not Clear.
function FishData.bites(fish: Fish, water: string, conditions: { string }): boolean
	if not table.find(fish.waters :: { any }, water) then
		return false
	end
	local night = table.find(conditions, "Night") ~= nil
	if fish.time ~= nil and (fish.time == "Night") ~= night then
		return false
	end
	if fish.weather == nil then
		return true
	end
	for _, weather in fish.weather do
		if table.find(conditions, weather) then
			return true
		end
	end
	return false
end

-- What can bite now, with each species' chance (they add up to 1). `luck` >= 1 favours Rare and better.
function FishData.odds(water: string, conditions: { string }, luck: number): { { fish: Fish, chance: number } }
	local byRarity: { [string]: { Fish } } = {}
	for _, fish in FishData.LIST do
		if FishData.bites(fish, water, conditions) then
			local group = byRarity[fish.rarity] or {}
			table.insert(group, fish)
			byRarity[fish.rarity] = group
		end
	end
	local result, total = {}, 0
	for _, rarity in FishData.RARITIES do
		local group = byRarity[rarity.id]
		if group then
			local weight = rarity.weight * (if rarity.rank >= FishData.LUCKY_RANK then luck else 1)
			total += weight
			for _, fish in group do
				table.insert(result, { fish = fish, chance = weight / #group })
			end
		end
	end
	for _, entry in result do
		entry.chance /= total
	end
	return result
end

-- roll in [0, 1). nil only when the water holds no fish at all.
function FishData.pick(water: string, conditions: { string }, luck: number, roll: number): Fish?
	local odds = FishData.odds(water, conditions, luck)
	local left = roll
	for _, entry in odds do
		left -= entry.chance
		if left < 0 then
			return entry.fish
		end
	end
	local last = odds[#odds]
	return if last then last.fish else nil
end

-- Most catches are light: the roll is squared, so the average sits a third of the way up.
function FishData.weigh(fish: Fish, roll: number): number
	return math.floor(fish.minG + (fish.maxG - fish.minG) * roll * roll + 0.5)
end

-- Whole gold, in line with the weight; never under 1.
function FishData.price(fish: Fish, grams: number): number
	local average = fish.minG + (fish.maxG - fish.minG) / 3
	return math.max(1, math.floor(fish.value * grams / average + 0.5))
end

function FishData.weightText(grams: number): string
	return if grams < 1000 then `{grams} g` else string.format("%.1f kg", grams / 1000)
end

return FishData

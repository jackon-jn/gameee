--!strict
-- Fishing distances and timings, the waters by place, the merchant's reach and the recipes made from fish
-- (docs/MVP-SPEC.md "Fishing"). Pure: the server decides with it and the client draws with it.
local FishData = require(script.Parent.FishData)
local SeaLayout = require(script.Parent.SeaLayout)
local WorldLayout = require(script.Parent.WorldLayout)

local FishingConfig = {}

FishingConfig.TOOL_NAME = "Fishing Rod"
FishingConfig.MIN_CAST = 12 -- studs ahead of the player: a tap
FishingConfig.MAX_CAST = 60 -- a full charge
FishingConfig.CHARGE_TIME = 1.1 -- seconds of holding to a full charge
FishingConfig.CAST_SLACK = 6 -- studs the server forgives for a moving player
FishingConfig.LEAVE_RANGE = 85 -- studs from the bobber at which the line breaks
FishingConfig.MIN_DEPTH = 1.5 -- studs of water a bobber needs
FishingConfig.DEEP_AT = 60 -- sea this deep under the bobber is the deep sea
FishingConfig.BITE_WAIT = { min = 4, max = 11 }
FishingConfig.FIRST_BITE_WAIT = 2 -- until a player has landed their first fish: quick, and always Common
FishingConfig.BITE_WINDOW = 1.6 -- seconds to hook
FishingConfig.PING_GRACE = 0.5
FishingConfig.REEL_GRACE = 12 -- seconds past the longest game before the server gives up on a reply
FishingConfig.MAX_FISH = 1000 -- fish one save holds
FishingConfig.MERCHANT_TAG = "FishMerchant"
FishingConfig.COOK_TAG = "CookingFire"
FishingConfig.USE_RANGE = 10 -- studs: the prompts' reach
FishingConfig.SERVER_RANGE = 16 -- what the server accepts (prompt reach + slack)

-- needs: one entry per fish; each takes any fish of at least that rarity. `item` is a Consumables food.
export type Recipe = { id: string, item: string, needs: { string }, note: string }
FishingConfig.RECIPES = {
	{ id = "GrilledFish", item = "GrilledFish", needs = { "Common" }, note = "Restores health" },
	{ id = "FisherBroth", item = "FisherBroth", needs = { "Common", "Common" }, note = "Health and a quicker step" },
	{ id = "AnglerFeast", item = "AnglerFeast", needs = { "Rare", "Common" }, note = "Health, and rarer fish bite" },
} :: { Recipe }
FishingConfig.COOK_MAX_RANK = 4 -- the pot never takes a Legendary or Mythic fish

FishingConfig.RECIPE = {} :: { [string]: Recipe }
for _, recipe in FishingConfig.RECIPES do
	FishingConfig.RECIPE[recipe.id] = recipe
end

-- One caught fish as saved: a number of its own, species id and weight in grams.
export type Caught = { u: number, id: string, g: number }

-- The fish a recipe would use, cheapest first, or nil when the creel cannot make it. Hardest needs choose first.
function FishingConfig.ingredients(recipe: Recipe, creel: { Caught }): { Caught }?
	local sorted = {}
	for _, caught in creel do
		local fish = FishData.BY_ID[caught.id]
		if fish and FishData.RARITY[fish.rarity].rank <= FishingConfig.COOK_MAX_RANK then
			table.insert(sorted, {
				caught = caught,
				rank = FishData.RARITY[fish.rarity].rank,
				price = FishData.price(fish, caught.g),
			})
		end
	end
	table.sort(sorted, function(a, b)
		return if a.price ~= b.price then a.price < b.price else a.caught.u < b.caught.u
	end)
	local needs = table.clone(recipe.needs)
	table.sort(needs, function(a, b)
		return FishData.RARITY[a].rank > FishData.RARITY[b].rank
	end)
	local used: { Caught } = {}
	for _, need in needs do
		local found = false
		for i, entry in sorted do
			if entry.rank >= FishData.RARITY[need].rank then
				table.insert(used, entry.caught)
				table.remove(sorted, i)
				found = true
				break
			end
		end
		if not found then
			return nil
		end
	end
	return used
end

local HUB_POND = { c = Vector2.new(330, 385), r = 100 } -- the hub's dock

local function nearRiver(at: Vector2): boolean
	for _, river in WorldLayout.RIVERS do
		for i = 1, #river.points - 1 do
			local a, b = river.points[i], river.points[i + 1]
			local along = b - a
			local t = math.clamp((at - a):Dot(along) / along:Dot(along), 0, 1)
			if (a + along * t - at).Magnitude <= river.width then
				return true
			end
		end
	end
	return false
end

-- What kind of water a bobber at `at` floats on, `depth` studs above the bed. Any water the map does not name is Pond.
function FishingConfig.waterAt(at: Vector3, depth: number): string
	local flat = Vector2.new(at.X, at.Z)
	if (flat - HUB_POND.c).Magnitude <= HUB_POND.r then
		return "Pond"
	end
	for _, lake in WorldLayout.LAKES do
		if (flat - lake.c).Magnitude <= lake.r * 1.15 then
			return "Lake"
		end
	end
	if nearRiver(flat) then
		return "River"
	end
	if
		math.abs(at.Y - SeaLayout.SEA_Y) <= 4
		and math.max(math.abs(at.X), math.abs(at.Z)) > WorldLayout.PLAY_HALF * 0.9
	then
		return if depth >= FishingConfig.DEEP_AT then "Deep" else "Sea"
	end
	return "Pond"
end

return FishingConfig

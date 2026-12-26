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
FishingConfig.CHARGE_TIME = 1.1 -- seconds of holding to a full charge; held longer, the meter falls back and rises again
FishingConfig.CAST_SLACK = 6 -- studs the server forgives for a moving player
FishingConfig.LEAVE_RANGE = 85 -- studs from the bobber at which the line breaks
FishingConfig.MIN_DEPTH = 1.5 -- studs of water a bobber needs
FishingConfig.DEEP_AT = 60 -- sea this deep under the bobber is the deep sea
FishingConfig.BITE_WAIT = { min = 5.5, max = 14 } -- before the cast's rating and the shakes shorten it
FishingConfig.FIRST_BITE_WAIT = 2 -- until a player has landed their first fish: quick, and always Common
FishingConfig.BITE_WINDOW = 1.6 -- seconds to hook
FishingConfig.PING_GRACE = 0.5
FishingConfig.REEL_GRACE = 12 -- seconds past the longest game before the server gives up on a reply
FishingConfig.MAX_FISH = 1000 -- fish one save holds
FishingConfig.MERCHANT_TAG = "FishMerchant"
FishingConfig.COOK_TAG = "CookingFire"
FishingConfig.USE_RANGE = 10 -- studs: the prompts' reach
FishingConfig.SERVER_RANGE = 16 -- what the server accepts (prompt reach + slack)

-- How well the meter was timed. Best first; `from` is the lowest charge that earns it and `wait` multiplies the wait.
-- The server reads it from how far the cast goes: a cheater only waits as long as someone who times every cast well.
export type Cast = { id: string, from: number, wait: number }
FishingConfig.CASTS = {
	{ id = "Perfect", from = 0.92, wait = 0.85 },
	{ id = "Great", from = 0.7, wait = 0.92 },
	{ id = "Bad", from = 0, wait = 1 },
} :: { Cast }

-- Shake: a button that comes up while the bobber floats; pressing it brings the bite sooner.
FishingConfig.SHAKE_CUT = 0.5 -- seconds off the wait
FishingConfig.SHAKE_MAX = 3 -- in one wait
FishingConfig.SHAKE_EVERY = 0.9 -- the least time between two of them
FishingConfig.SHAKE_SHOWN = 1.3 -- seconds a button stays up
FishingConfig.SHAKE_FLOOR = 0.8 -- a shake never leaves less than this to wait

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

-- The meter's charge, 0 to 1, after `held` seconds: up to full in CHARGE_TIME, back down in the next, and so on.
function FishingConfig.charge(held: number): number
	local phase = (held / FishingConfig.CHARGE_TIME) % 2
	return if phase <= 1 then phase else 2 - phase
end

-- Studs ahead of the player a charge throws the bobber, and the charge behind such a throw.
function FishingConfig.reach(charge: number): number
	return FishingConfig.MIN_CAST + (FishingConfig.MAX_CAST - FishingConfig.MIN_CAST) * charge
end

function FishingConfig.chargeOf(reach: number): number
	return (reach - FishingConfig.MIN_CAST) / (FishingConfig.MAX_CAST - FishingConfig.MIN_CAST)
end

-- The rating a charge earns.
function FishingConfig.rate(charge: number): Cast
	for _, cast in FishingConfig.CASTS do
		if charge >= cast.from then
			return cast
		end
	end
	return FishingConfig.CASTS[#FishingConfig.CASTS]
end

-- Seconds to the bite for a roll of 0 to 1. A rating that is not known counts as the worst.
function FishingConfig.biteWait(roll: number, rating: string?): number
	local wait = FishingConfig.BITE_WAIT
	local share = FishingConfig.CASTS[#FishingConfig.CASTS].wait
	for _, cast in FishingConfig.CASTS do
		if cast.id == rating then
			share = cast.wait
		end
	end
	return (wait.min + (wait.max - wait.min) * roll) * share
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

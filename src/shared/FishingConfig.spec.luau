--!strict
-- Headless spec for the waters and recipes (`lune run test`).
local Consumables = require(script.Parent.Consumables)
local FishData = require(script.Parent.FishData)
local FishingConfig = require(script.Parent.FishingConfig)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	assert(FishingConfig.waterAt(Vector3.new(330, 9, 385), 5) == "Pond", "the hub's dock")
	for _, lake in WorldLayout.LAKES do
		assert(FishingConfig.waterAt(Vector3.new(lake.c.X, 40, lake.c.Y), 10) == "Lake", lake.id)
	end
	local river = WorldLayout.RIVERS[1].points
	local mid = (river[1] + river[2]) / 2
	local found = FishingConfig.waterAt(Vector3.new(mid.X, 30, mid.Y), 5)
	assert(found == "River" or found == "Lake", `a river is a river, not {found}`)
	assert(FishingConfig.waterAt(Vector3.new(0, -8, 5000), 30) == "Sea", "the south sea")
	assert(FishingConfig.waterAt(Vector3.new(0, -8, 5000), FishingConfig.DEEP_AT) == "Deep", "and its deeps")

	-- the cast meter, its ratings and the shakes
	local full = FishingConfig.CHARGE_TIME
	assert(FishingConfig.charge(0) == 0 and math.abs(FishingConfig.charge(full) - 1) < 1e-6, "charge")
	assert(math.abs(FishingConfig.charge(full * 1.5) - 0.5) < 1e-6, "held too long, the meter falls back")
	assert(FishingConfig.rate(1).id == "Perfect" and FishingConfig.rate(0.8).id == "Great", "ratings")
	assert(FishingConfig.rate(0).id == "Bad" and FishingConfig.rate(-1).id == "Bad", "worst rating")
	for _, charge in { 0, 0.5, 0.75, 0.95, 1 } do
		local back = FishingConfig.chargeOf(FishingConfig.reach(charge))
		assert(math.abs(back - charge) < 1e-6, `the server reads charge {charge} back from the throw`)
	end
	local function thrown(studs: number): string
		return FishingConfig.rate(FishingConfig.chargeOf(studs)).id
	end
	local near, far = FishingConfig.MIN_CAST, FishingConfig.MAX_CAST
	assert(thrown(near) == "Bad" and thrown(near - 1) == "Bad" and thrown(0) == "Bad", "a tap, and anything shorter")
	assert(
		thrown(far) == "Perfect" and thrown(far + FishingConfig.CAST_SLACK) == "Perfect",
		"a full charge, and the slack"
	)
	assert(FishingConfig.biteWait(0, "Perfect") < FishingConfig.biteWait(0, "Great"), "a better cast bites sooner")
	assert(FishingConfig.biteWait(0.5, "nonsense") == FishingConfig.biteWait(0.5, nil), "unknown rating")
	local cut = FishingConfig.SHAKE_CUT * FishingConfig.SHAKE_MAX
	assert(FishingConfig.biteWait(0, "Perfect") - cut > FishingConfig.SHAKE_FLOOR, "shakes never skip the wait")

	for _, recipe in FishingConfig.RECIPES do
		assert(Consumables.EFFECTS[recipe.item], `{recipe.id} makes something to eat`)
		assert(#recipe.needs > 0, `{recipe.id} needs fish`)
		for _, need in recipe.needs do
			assert(FishData.RARITY[need].rank <= FishingConfig.COOK_MAX_RANK, `{recipe.id} can be cooked`)
		end
	end

	local creel = {
		{ u = 1, id = "GildedKoi", g = 4000 },
		{ u = 2, id = "ReedPerch", g = 1600 },
		{ u = 3, id = "ReedPerch", g = 300 },
		{ u = 4, id = "MoonCarp", g = 6000 },
	}
	local function uids(id: string, list: { FishingConfig.Caught }): string
		local used = FishingConfig.ingredients(FishingConfig.RECIPE[id], list)
		if used == nil then
			return "none"
		end
		local names = {}
		for _, caught in used do
			table.insert(names, tostring(caught.u))
		end
		return table.concat(names, ",")
	end
	assert(uids("GrilledFish", creel) == "3", "the cheapest fish goes in")
	assert(uids("FisherBroth", creel) == "3,2", "two different fish")
	assert(uids("AnglerFeast", creel) == "1,3", "the rare need is met first")
	assert(uids("GrilledFish", { creel[4] }) == "none", "a Legendary is never cooked")
	assert(uids("FisherBroth", { creel[1] }) == "none", "one fish is not two")
end

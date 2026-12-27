--!strict
-- Headless spec for the fish table (`lune run test`).
local FishData = require(script.Parent.FishData)

local CATCHES_AN_HOUR = 286 -- every cast Perfect, every shake pressed, no break (docs/MVP-SPEC.md "Fishing")

local function meanPrice(fish: FishData.Fish): number
	local sum = 0
	for i = 0, 99 do
		sum += FishData.price(fish, FishData.weigh(fish, i / 99))
	end
	return sum / 100
end

return function()
	local ids: { [string]: boolean } = {}
	for _, fish in FishData.LIST do
		assert(not ids[fish.id], `{fish.id} is listed twice`)
		ids[fish.id] = true
		assert(FishData.RARITY[fish.rarity], `{fish.id}: unknown rarity`)
		assert(#fish.waters > 0, `{fish.id}: no water`)
		for _, water in fish.waters do
			assert(FishData.WATER_NAMES[water], `{fish.id}: unknown water {water}`)
		end
		assert(fish.time == nil or fish.time == "Day" or fish.time == "Night", `{fish.id}: bad time`)
		assert(
			fish.minG % 1 == 0 and fish.maxG % 1 == 0 and fish.minG > 0 and fish.maxG > fish.minG,
			`{fish.id}: weights`
		)
		assert(FishData.price(fish, fish.minG) >= 1, `{fish.id}: sells for at least 1`)
		assert(FishData.price(fish, fish.maxG) <= 750, `{fish.id}: no single fish pays more than 750`)
		assert(FishData.price(fish, fish.maxG) > FishData.price(fish, fish.minG), `{fish.id}: heavier pays more`)
		assert(FishData.weigh(fish, 0) == fish.minG and FishData.weigh(fish, 1) == fish.maxG, `{fish.id}: weigh`)
	end

	-- everything WorldClock.conditions() can return: night or day, one weather or clear, the eclipse or not
	local skies: { { string } } = {}
	for _, weather in { "Clear", "Rain", "Storm", "Fog", "Snow", "Starfall" } do
		for _, night in { false, true } do
			for _, eclipse in { false, true } do
				local sky = {}
				if night then
					table.insert(sky, "Night")
				end
				if weather ~= "Clear" then
					table.insert(sky, weather)
				end
				if eclipse then
					table.insert(sky, "Eclipse")
				end
				table.insert(skies, sky)
			end
		end
	end

	for water in FishData.WATER_NAMES do
		for _, conditions in skies do
			local odds = FishData.odds(water, conditions, 1)
			local total, common, gold = 0, false, 0
			for _, entry in odds do
				total += entry.chance
				common = common or entry.fish.rarity == "Common"
				gold += entry.chance * meanPrice(entry.fish) * CATCHES_AN_HOUR
			end
			assert(math.abs(total - 1) < 1e-9, `{water}: chances add up`)
			assert(common, `{water}: a Common always bites`)
			-- endless and solo, so it pays below a mini-boss (about 1,900 to 2,250 an hour)
			assert(
				gold >= 500 and gold <= 1500,
				`{water}: fishing pays {gold} gold an hour ({table.concat(conditions, "+")})`
			)
			assert(
				FishData.pick(water, conditions, 1, 0) and FishData.pick(water, conditions, 1, 0.999999),
				"always a fish"
			)
		end
	end
	assert(FishData.pick("Lava", {}, 1, 0.5) == nil, "no water, no fish")

	local function rareShare(luck: number): number
		local share = 0
		for _, entry in FishData.odds("Pond", {}, luck) do
			if FishData.RARITY[entry.fish.rarity].rank >= FishData.LUCKY_RANK then
				share += entry.chance
			end
		end
		return share
	end
	assert(rareShare(1.5) > rareShare(1), "luck helps")
	assert(not FishData.bites(FishData.BY_ID.MoonCarp, "Pond", {}), "a night fish sleeps by day")
	assert(FishData.bites(FishData.BY_ID.MoonCarp, "Pond", { "Night" }), "and bites at night")
	assert(not FishData.bites(FishData.BY_ID.CometTuna, "Sea", { "Night" }), "a starfall fish waits for starfall")
	for _, id in { "BlackSunBream", "UmbraRibbon", "CoronaAngler" } do
		local fish = FishData.BY_ID[id]
		assert(not FishData.bites(fish, fish.waters[1], { "Night", "Storm" }), `{id} waits for the eclipse`)
		assert(FishData.bites(fish, fish.waters[1], { "Eclipse" }), `{id} bites in the eclipse`)
	end
	-- the weather multiplies the odds of rare over common by its share, no more
	local function rareToCommon(conditions: { string }): number
		local totals: { [string]: number } = {}
		for _, entry in FishData.odds("Sea", conditions, 1) do
			totals[entry.fish.rarity] = (totals[entry.fish.rarity] or 0) + entry.chance
		end
		return totals.Rare / totals.Common
	end
	for weather, bonus in { Rain = 1.1, Storm = 1.1, Fog = 1.15, Starfall = 1.15 } :: { [string]: number } do
		local gain = rareToCommon({ weather }) / rareToCommon({})
		assert(math.abs(gain - bonus) < 1e-9, `{weather} favours rare fish by its bonus`)
	end
	assert(FishData.weightText(300) == "300 g" and FishData.weightText(2340) == "2.3 kg", "weights read well")
end

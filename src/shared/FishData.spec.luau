--!strict
-- Headless spec for the fish table (`lune run test`).
local FishData = require(script.Parent.FishData)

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
		assert(FishData.price(fish, fish.maxG) <= 1500, `{fish.id}: no single fish pays more than 1,500`)
		assert(FishData.price(fish, fish.maxG) > FishData.price(fish, fish.minG), `{fish.id}: heavier pays more`)
		assert(FishData.weigh(fish, 0) == fish.minG and FishData.weigh(fish, 1) == fish.maxG, `{fish.id}: weigh`)
	end

	for water in FishData.WATER_NAMES do
		for _, conditions in { {}, { "Night" }, { "Rain" }, { "Night", "Storm" }, { "Fog" }, { "Night", "Starfall" } } do
			local odds = FishData.odds(water, conditions, 1)
			local total, common, gold = 0, false, 0
			for _, entry in odds do
				total += entry.chance
				common = common or entry.fish.rarity == "Common"
				gold += entry.chance * entry.fish.value
			end
			assert(math.abs(total - 1) < 1e-9, `{water}: chances add up`)
			assert(common, `{water}: a Common always bites`)
			-- about 150 catches an hour at a steady pace: fishing pays like the other pastimes, not above them
			assert(gold >= 4 and gold <= 13, `{water}: a catch is worth {gold} on average`)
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
	assert(FishData.weightText(300) == "300 g" and FishData.weightText(2340) == "2.3 kg", "weights read well")
end

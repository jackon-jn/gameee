--!strict
-- Headless spec for Forge (`lune run test`): rarity by value, the shatter risk, heat and White-hot, wards, boosts.
local Forge = require(script.Parent.Forge)
local Items = require(script.Parent.Items)

local function fixed(value: number): () -> number
	return function()
		return value
	end
end

return function()
	assert(Forge.rarityFor(0).id == "Common" and Forge.rarityFor(19).id == "Common", "below 20 is Common")
	assert(Forge.rarityFor(20).id == "Uncommon" and Forge.rarityFor(90).id == "Epic", "thresholds are inclusive")
	assert(Forge.rarityFor(Forge.MAX_VALUE).id == "Legendary", "the cap is Legendary")
	for i, rarity in Forge.RARITIES do
		assert(rarity.rank == i, `{rarity.id} is rank {i}`)
		assert(i == 1 or rarity.value > Forge.RARITIES[i - 1].value, `{rarity.id} needs more value than the one below`)
		local item = Items[Forge.itemId(rarity.id)]
		assert(item ~= nil and item.kind == "Blade", `{rarity.id} blades are a Blade item`)
		assert(item.sell == 0, `the merchant never buys a {rarity.id} blade`)
	end

	-- Risk grows per landed strike up to the cap; Steady Hand lowers it; White-hot and Tempered remove it.
	local blade = Forge.newBlade(false, false, false)
	assert(Forge.risk(blade, 0) == Forge.SHATTER_BASE, "the first strike has the base risk")
	blade.landed = 100
	assert(Forge.risk(blade, 0) == Forge.SHATTER_MAX, "risk is capped")
	blade.steady = true
	assert(math.abs(Forge.risk(blade, 0) - Forge.SHATTER_MAX * Forge.STEADY_FACTOR) < 1e-9, "Steady Hand scales risk")
	blade.hotUntil = 5
	assert(Forge.risk(blade, 4.9) == 0 and Forge.risk(blade, 5) > 0, "White-hot removes risk until it ends")
	local tempered = Forge.newBlade(true, false, false)
	tempered.landed = 10
	tempered.value = Forge.TEMPER_VALUE - 1
	assert(Forge.risk(tempered, 0) == 0, "a Tempered blade cannot shatter below Epic")
	tempered.value = Forge.TEMPER_VALUE
	assert(Forge.risk(tempered, 0) > 0, "a Tempered blade at Epic can shatter")

	-- A safe roll lands: value grows by GAIN_MIN..GAIN_MAX.
	local low = Forge.newBlade(false, false, false)
	assert(Forge.strike(low, 0, fixed(0.99), false) == "Landed", "a high roll lands")
	assert(low.value == Forge.GAIN_MAX and low.landed == 1, "a top gain roll adds GAIN_MAX")
	assert(Forge.strike(low, 0.1, fixed(0.99), false) == "Ignored", "a strike within MIN_GAP is ignored")
	assert(low.landed == 1, "an ignored strike changes nothing")

	-- A zero roll shatters, unless a ward is held.
	local doomed = Forge.newBlade(false, false, false)
	assert(Forge.strike(doomed, 0, fixed(0), false) == "Shattered", "a roll under the risk shatters")
	local warded = Forge.newBlade(false, false, false)
	assert(Forge.strike(warded, 0, fixed(0), true) == "Warded", "a ward blocks the shatter")
	assert(warded.value == Forge.GAIN_MIN and warded.landed == 1, "a warded strike still lands")

	-- Quick strikes build heat; HEAT_MAX of them make the blade White-hot. Slow strikes keep heat at 1.
	local streak = Forge.newBlade(false, false, false)
	for i = 1, Forge.HEAT_MAX do
		assert(Forge.strike(streak, i * 0.3, fixed(0.99), false) == "Landed", `quick strike {i} lands`)
	end
	local at = Forge.HEAT_MAX * 0.3
	assert(streak.heat == 0 and streak.hotUntil == at + Forge.WHITE_HOT, "a full streak makes the blade White-hot")
	assert(Forge.risk(streak, at + 0.3) == 0, "White-hot strikes are safe")
	assert(Forge.strike(streak, at + 0.3, fixed(0), false) == "Landed", "a White-hot strike cannot shatter")
	assert(streak.heat == 0, "White-hot strikes add no heat")
	local long = Forge.newBlade(false, false, true)
	for i = 1, Forge.HEAT_MAX do
		Forge.strike(long, i * 0.3, fixed(0.99), false)
	end
	assert(long.hotUntil == at + Forge.WHITE_HOT + Forge.LONG_HEAT_BONUS, "Long Heat lengthens White-hot")
	local slow = Forge.newBlade(false, false, false)
	for i = 1, 4 do
		Forge.strike(slow, i * (Forge.STREAK_GAP + 0.1), fixed(0.99), false)
	end
	assert(slow.heat == 1, "slow strikes never build heat")

	-- The value stops at the cap and a capped blade takes no more strikes.
	local full = Forge.newBlade(false, false, false)
	for i = 1, 40 do
		Forge.strike(full, i, fixed(0.99), false)
	end
	assert(full.value == Forge.MAX_VALUE, "value is capped at MAX_VALUE")
	assert(Forge.strike(full, 100, fixed(0.99), false) == "Ignored", "a capped blade ignores strikes")

	-- Boosts cost real blades and have room for at least one offering.
	for _, boost in Forge.BOOSTS do
		assert(Forge.boost(boost.id) == boost, `{boost.id} is found by id`)
		local cost = Items[boost.cost]
		assert(cost ~= nil and cost.kind == "Blade", `{boost.id} costs blades`)
		assert(boost.count >= 1 and boost.charges >= 1 and boost.cap >= boost.charges, `{boost.id} numbers`)
	end
	assert(Forge.boost("Nope") == nil, "an unknown boost is nil")

	-- Hourly keep cap: under the cap, at the cap, and an old entry expiring.
	local kept: { number } = {}
	for i = 1, Forge.HOURLY_KEEP - 1 do
		table.insert(kept, 100 + i)
	end
	local may, wait = Forge.canKeep(kept, 200)
	assert(may and wait == 0, "under the cap a blade is kept")
	table.insert(kept, 130)
	may, wait = Forge.canKeep(kept, 200)
	assert(not may and wait == 101 + 3600 - 200, "at the cap the next slot frees when the oldest is an hour old")
	may, wait = Forge.canKeep(kept, 101 + 3600)
	assert(may and wait == 0 and #kept == Forge.HOURLY_KEEP - 1, "an entry an hour old expires")

	-- Finest ranking: rank, then a mutation, then earlier.
	local early = { rarity = "Epic", mutation = nil, at = 1 }
	local late = { rarity = "Epic", mutation = nil, at = 2 }
	local mutated = { rarity = "Epic", mutation = "Moonlit", at = 3 }
	local legend = { rarity = "Legendary", mutation = nil, at = 4 }
	assert(Forge.better(legend, mutated), "higher rarity first")
	assert(Forge.better(mutated, early), "a mutation beats none at equal rank")
	assert(Forge.better(early, late) and not Forge.better(late, early), "earlier first at equal rank")
end

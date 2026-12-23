--!strict
-- Headless spec for Bloodlines (`lune run test`).
local Bloodlines = require(script.Parent.Bloodlines)

return function()
	assert(#Bloodlines.LIST == 6, "six bloodlines")
	local seen: { [string]: boolean } = {}
	for _, entry in Bloodlines.LIST do
		assert(not seen[entry.id] and entry.name ~= "" and entry.lore ~= "", "unique, named, with lore")
		seen[entry.id] = true
		assert(Bloodlines.get(entry.id) == entry, "get finds by id")
	end
	assert(Bloodlines.get("Nope") == nil, "unknown id")
	for _, roll in { 0, 0.5, 0.9999 } do
		for _, entry in Bloodlines.LIST do
			assert(Bloodlines.pick(roll, entry.id) ~= entry.id, "a reroll never repeats")
		end
		assert(Bloodlines.get(Bloodlines.pick(roll, nil)) ~= nil, "pick returns a real id")
	end
	assert(
		Bloodlines.pick(0, nil) == "Emberblood" and Bloodlines.pick(0.9999, nil) == "Sunforged",
		"roll maps to the list"
	)
	-- Weights: every rarity is reachable, they add up to 100, and the shown odds match what `pick` really does.
	local sum, steps = 0, 20000
	for _, entry in Bloodlines.LIST do
		assert(Bloodlines.RARITIES[entry.rarity] and entry.weight > 0, "known rarity, can be rolled")
		assert(Bloodlines.effect(entry) ~= "", "every bloodline gives something")
		assert(entry.health <= 15 and entry.speed <= 0.06, "passives stay small")
		sum += entry.weight
	end
	assert(sum == 100, "weights are percent")
	for _, avoid in { false, "Emberblood", "Sunforged" } :: { any } do
		local current = avoid or nil
		local counts: { [string]: number } = {}
		for i = 0, steps - 1 do
			local entry = assert(Bloodlines.get(Bloodlines.pick(i / steps, current)))
			counts[entry.rarity] = (counts[entry.rarity] or 0) + 1
		end
		for rarity in Bloodlines.RARITIES do
			local real = (counts[rarity] or 0) / steps
			assert(
				math.abs(real - Bloodlines.odds(rarity, current)) < 0.001,
				`odds shown for {rarity} are the real ones`
			)
		end
	end
	local cost = Bloodlines.REROLL_COST
	assert(cost > 0 and cost % 1 == 0, "a reroll costs a whole number of gold (Inventory.spendGold refuses others)")
end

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
	local cost = Bloodlines.REROLL_COST
	assert(cost > 0 and cost % 1 == 0, "a reroll costs a whole number of gold (Inventory.spendGold refuses others)")
end

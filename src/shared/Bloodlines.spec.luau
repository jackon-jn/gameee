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
	assert(Bloodlines.cooldownLeft(0, 1000) == 0, "first roll is free")
	assert(Bloodlines.cooldownLeft(1000, 1000 + Bloodlines.REROLL_COOLDOWN) == 0, "free after the cooldown")
	assert(Bloodlines.cooldownLeft(1000, 1100) == Bloodlines.REROLL_COOLDOWN - 100, "time left")
end

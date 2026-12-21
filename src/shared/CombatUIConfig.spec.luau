--!strict
-- Headless spec for CombatUIConfig (`lune run test`).
local CombatUIConfig = require(script.Parent.CombatUIConfig)

return function()
	local seen: { [string]: boolean } = {}
	local abilities, ultimates = 0, 0
	for _, slot in CombatUIConfig.SLOTS do
		assert(not seen[slot.id], `duplicate slot id {slot.id}`)
		seen[slot.id] = true
		assert(slot.key ~= "", `{slot.id} has a key label`)
		assert(CombatUIConfig.OFFSETS[slot.id] ~= nil, `{slot.id} has an offset`)
		if slot.kind == "ability" then
			abilities += 1
		elseif slot.kind == "ultimate" then
			ultimates += 1
		end
	end
	assert(abilities == 4, "exactly 4 ability slots")
	assert(ultimates == 1, "exactly 1 ultimate")
	assert(CombatUIConfig.HOTBAR.slots == 9, "9 hotbar slots, keys 1 to 9")
	assert(CombatUIConfig.HOTBAR.touchSlot < CombatUIConfig.HOTBAR.slot, "touch slots are smaller")
	assert(CombatUIConfig.METRES_PER_STUD == 0.28, "metres per stud")
	assert(CombatUIConfig.SCALE.touch < CombatUIConfig.SCALE.desktop, "touch is smaller")
end

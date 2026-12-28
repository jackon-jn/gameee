--!strict
-- Headless spec for CombatUIConfig (`lune run test`).
local CombatUIConfig = require(script.Parent.CombatUIConfig)

return function()
	local seen: { [string]: boolean } = {}
	local keys = ""
	for _, slot in CombatUIConfig.SLOTS do
		assert(not seen[slot.id], `duplicate slot id {slot.id}`)
		seen[slot.id] = true
		assert(slot.key ~= "", `{slot.id} has a key label`)
		assert(CombatUIConfig.OFFSETS[slot.id] ~= nil, `{slot.id} has an offset`)
		if slot.kind == "ability" then
			keys ..= slot.key
		end
	end
	assert(keys == "QERQER", "two sets of three abilities on Q E R")
	-- no two slots touch, but the two sets take turns on the same places
	local sizes = CombatUIConfig.SIZES
	local sizeOf =
		{ attack = sizes.attack, ability = sizes.ability, move = sizes.small, item = sizes.small, swap = sizes.small }
	for i, a in CombatUIConfig.SLOTS do
		for j = i + 1, #CombatUIConfig.SLOTS do
			local b = CombatUIConfig.SLOTS[j]
			local from, to = CombatUIConfig.OFFSETS[a.id], CombatUIConfig.OFFSETS[b.id]
			local apart = math.sqrt((from.x - to.x) ^ 2 + (from.y - to.y) ^ 2)
			if a.kind == "ability" and b.kind == "ability" and a.key == b.key then
				assert(apart == 0, `{b.id} is not on {a.id}`)
				continue
			end
			assert(apart >= (sizeOf[a.kind] + sizeOf[b.kind]) / 2 + 3, `{a.id} touches {b.id}`)
		end
	end
	assert(CombatUIConfig.HOTBAR.slots == 6, "6 hotbar slots, keys 1 to 6")
	assert(CombatUIConfig.HOTBAR.touchSlot < CombatUIConfig.HOTBAR.slot, "touch slots are smaller")
	assert(CombatUIConfig.METRES_PER_STUD == 0.28, "metres per stud")
	assert(CombatUIConfig.SCALE.touch < CombatUIConfig.SCALE.desktop, "touch is smaller")
	local bar = CombatUIConfig.HOTBAR
	assert(CombatUIConfig.touchSlot(874) == bar.touchSlot, "a modern phone keeps full-size touch slots")
	assert(CombatUIConfig.touchSlot(812) == bar.touchSlot, "an 812 px phone keeps full-size touch slots")
	assert(CombatUIConfig.touchSlot(300) == 28, "touch slots never shrink under 28 px")
	-- the bar's right end clears the leftmost ability slot (724: an 812 px phone less its notch insets)
	local reach = 8
		+ (sizes.attack / 2 - CombatUIConfig.OFFSETS.Ability1.x + sizes.ability / 2) * CombatUIConfig.SCALE.touch
	for _, width in { 667, 724, 812 } do
		local size = CombatUIConfig.touchSlot(width)
		local right = width / 2 + (bar.slots * size + (bar.slots - 1) * bar.gap) / 2
		assert(right <= width - reach - bar.gap, `{width} px phone: the bar ends at {right}, under the abilities`)
	end
	local full = CombatUIConfig.bottomRow(1280)
	assert(full.scale == 1, "the hotbar is full size at 1280 px")
	assert(full.half * 2 == bar.slots * (bar.slot + bar.gap) - bar.gap, "half the hotbar's width")
	assert(CombatUIConfig.bottomRow(300).half * 2 <= 300, "a narrow window fits the whole hotbar")
	local vitals = CombatUIConfig.VITALS
	assert(
		vitals.tall == vitals.text + vitals.health + 2 * vitals.line + 3 * vitals.gap,
		"the vitals are as tall as their rows and gaps"
	)
	assert(CombatUIConfig.MENU.touchSize >= 44, "a menu button is a full touch target")
end

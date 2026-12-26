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
		if slot.kind == "ability" then
			keys ..= slot.key
		end
	end
	assert(keys == "QERF", "four abilities on Q E R F")
	-- the thumb's four buttons: big enough, 8 px apart and 8 px off the jump button and the touch row
	local size = CombatUIConfig.SIZES.touch
	assert(size >= 44, "a skill button is a full touch target")
	for _, big in { false, true } do
		local jump = CombatUIConfig.jump(big)
		for i = 1, 4 do
			local at = CombatUIConfig.arc(i, big)
			local fromJump = math.sqrt((at.right - jump.right) ^ 2 + (at.bottom - jump.bottom) ^ 2)
			assert(fromJump - size / 2 - jump.size / 2 >= 8, `skill {i} crowds the jump button`)
			assert(at.right - size / 2 >= 8, `skill {i} is off the right edge`)
			assert(at.bottom - size / 2 >= 20 + 56 + 8, `skill {i} is on the touch row`)
			if i > 1 then
				local last = CombatUIConfig.arc(i - 1, big)
				local apart = math.sqrt((at.right - last.right) ^ 2 + (at.bottom - last.bottom) ^ 2)
				assert(apart - size >= 8, `skills {i - 1} and {i} are under 8 px apart`)
				assert(
					math.abs(at.right - last.right) >= size or math.abs(at.bottom - last.bottom) >= size,
					`the boxes of skills {i - 1} and {i} overlap`
				)
			end
		end
	end
	assert(CombatUIConfig.HOTBAR.slots == 6, "6 hotbar slots, keys 1 to 6")
	assert(CombatUIConfig.HOTBAR.touchSlot < CombatUIConfig.HOTBAR.slot, "touch slots are smaller")
	assert(CombatUIConfig.HOTBAR.tool < CombatUIConfig.HOTBAR.slot, "the tool bar is the smaller one on a PC")
	assert(CombatUIConfig.METRES_PER_STUD == 0.28, "metres per stud")
	local bar = CombatUIConfig.HOTBAR
	assert(bar.touchSlot >= 44, "a hotbar slot is a full touch target")
	for _, width in { 667, 749, 844, 872, 932, 1280 } do
		local slot, across = CombatUIConfig.touchSlot(width)
		assert(slot == bar.touchSlot and across == bar.slots, `a {width} px phone keeps one row of full-size slots`)
		-- slid left of the arc, the row is still on the screen
		local wide = across * slot + (across - 1) * bar.gap
		assert(wide <= width - CombatUIConfig.touchReach(false) - bar.gap, `the tool bar reaches the arc at {width}`)
	end
	local slot, across = CombatUIConfig.touchSlot(480)
	assert(slot >= 44 and across == 3, "a narrow window takes a second row, not smaller slots")
	local docked, columns = CombatUIConfig.barFit(300, bar.slot)
	assert(columns == 3, "a bar docked in 300 px takes a second row, not slots too small to touch")
	assert(columns * docked + (columns - 1) * bar.gap <= 300, "the docked bar runs out of its room")
	-- the beacon's words, at the limit of where its marker may stand, touch no skill, potion or Tools button
	for _, view in { Vector2.new(667, 375), Vector2.new(749, 388), Vector2.new(844, 390), Vector2.new(932, 430) } do
		for _, words in { Vector2.new(27, 40), Vector2.new(60, 57) } do -- "1234 m", and a pin's note under it
			local ends = view / 2 + CombatUIConfig.beaconLimit(view, words.X, words.Y) + words
			for i = 1, 4 do
				local left = view.X - CombatUIConfig.arc(i, false).right - size / 2
				assert(ends.X <= left, `the beacon's words run into skill {i} at {view}`)
			end
			assert(ends.Y <= view.Y - bar.touchBottom - size, `the beacon's words run into the potions at {view}`)
		end
	end
	-- the arc's top stays under the 58 px top bar on the lowest phone
	assert(CombatUIConfig.arc(4, false).bottom + size / 2 <= 375 - 58, "the arc runs into the top bar")
	local full = CombatUIConfig.bottomRow(1280)
	assert(full.scale == 1, "the hotbar is full size at 1280 px")
	assert(full.half * 2 == bar.slots * (bar.slot + bar.gap) - bar.gap, "half the hotbar's width")
	assert(CombatUIConfig.bottomRow(300).half * 2 <= 300, "a narrow window fits the whole hotbar")
	local vitals = CombatUIConfig.VITALS
	assert(
		vitals.tall == vitals.text + vitals.health + 2 * vitals.line + vitals.chips + 4 * vitals.gap,
		"the vitals are as tall as their rows and gaps"
	)
	assert(CombatUIConfig.MENU.touchSize >= 44, "a menu button is a full touch target")
	for _, width in { 667, 844, 932 } do
		local left = CombatUIConfig.vitalsCentre(width, false) - vitals.touchWidth / 2
		assert(left >= 100, `the vitals run into the thumbstick at {width} px`)
	end
	-- a parchment line never reaches the minimap column: margin 12, the map (175 under 700 px tall, else 250), gap 8
	for _, screen in { { 667, 375 }, { 749, 388 }, { 844, 390 }, { 872, 547 }, { 932, 430 }, { 1280, 720 } } do
		local column = 12 + (if screen[2] < 700 then 175 else 250) + 8
		local width = CombatUIConfig.lineWidth(screen[1], 28, column, 716)
		assert((screen[1] + width) / 2 <= screen[1] - column, `a line covers the minimap at {screen[1]}`)
		assert(width >= 260, `no room for a line at {screen[1]}`)
	end
	assert(CombatUIConfig.lineWidth(1920, 28, 270, 640) == 640, "a wide screen keeps the full line")
	assert(CombatUIConfig.lineWidth(400, 28, 195, 640) == 260, "a narrow window keeps a readable line")
	for _, screen in { Vector2.new(667, 375), Vector2.new(844, 390) } do
		local barTop = CombatUIConfig.stackTop(true) + CombatUIConfig.touchSlot(screen.X)
		assert(CombatUIConfig.lineTop(true) >= barTop + bar.gap, "a hint stands clear of the open tool bar")
		-- the forge hint's slim line (20 px) still fits under the 58 px top bar
		assert(CombatUIConfig.lineTop(true) + 20 <= screen.Y - 58, `no room for a hint at {screen.X}x{screen.Y}`)
	end
end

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
	-- The beacon's ring, arrow and words, whichever way its spot is, touch no skill, potion or Tools button, nor the box
	-- round the character, nor the quest card's strip.
	local beacon = CombatUIConfig.BEACON
	for _, view in { Vector2.new(667, 375), Vector2.new(749, 388), Vector2.new(844, 390), Vector2.new(932, 430) } do
		local middle = view / 2
		local taken: { [string]: { Vector2 } } = { -- the low and the high corner of each
			["the character"] = { middle - beacon.clear, middle + beacon.clear },
			["the quest card"] = { Vector2.zero, Vector2.new(view.X, beacon.card) },
			["Tools and the potions"] = {
				Vector2.new(middle.X - 1.5 * size - bar.gap, view.Y - bar.touchBottom - size),
				Vector2.new(middle.X + 1.5 * size + bar.gap, view.Y - bar.touchBottom),
			},
		}
		for i = 1, 4 do
			local at = CombatUIConfig.arc(i, false)
			local centre = Vector2.new(view.X - at.right, view.Y - at.bottom)
			taken[`skill {i}`] = { centre - Vector2.one * size / 2, centre + Vector2.one * size / 2 }
		end
		-- "1234 m" is 27 px to each side: alone, then with a short and with the longest note under it
		for _, note in { 0, 60, 90 } do
			local noteHalf = if note > 0 then note else nil
			local function clear(from: Vector2, off: boolean, right: boolean, what: string)
				local spot, noted = CombatUIConfig.beaconSpot(view, from, off, 27, noteHalf, right)
				assert(noted == (noteHalf ~= nil and view.Y >= 390), `the note, {what}, at {view}`) -- under 390 it has no room
				local at = middle + spot
				local words = if noted then Vector2.new(note, beacon.note) else Vector2.new(27, beacon.foot)
				local arrow = at + from.Unit * 30 -- as BeaconMark draws it, 18 px
				local pieces = {
					{ at - Vector2.one * beacon.ring, at + Vector2.one * beacon.ring },
					{ arrow - Vector2.one * 9, arrow + Vector2.one * 9 },
					{ at + Vector2.new(-words.X, beacon.ring), at + words },
				}
				for name, box in taken do
					for i, piece in pieces do
						local over = piece[1]:Max(box[1])
						local to = piece[2]:Min(box[2])
						assert(over.X >= to.X or over.Y >= to.Y, `beacon piece {i} is on {name}, {what}, at {view}`)
					end
				end
				assert(at.X - words.X >= 0, `the beacon's words leave the screen, {what}, at {view}`)
			end
			for degrees = 0, 355, 5 do
				local way = Vector2.new(math.cos(math.rad(degrees)), math.sin(math.rad(degrees)))
				for _, right in { false, true } do
					clear(view * beacon.oval * way, true, right, `spot out of sight, {degrees} degrees, right {right}`)
				end
			end
			clear(Vector2.new(0, 60), false, false, "spot low in sight, behind the potions")
		end
		local function side(x: number, right: boolean): boolean
			return (CombatUIConfig.beaconSpot(view, Vector2.new(x, -60), true, 27, nil, right)).X > 0
		end
		assert(not side(-3, false) and not side(3, false), "it jumps sides on a straight run")
		assert(side(61, false) and not side(59, false), "it goes right for a spot well to the right")
		for x = 31, 60 do
			assert(side(x, true) and not side(x, false), `it does not keep its side at {x} px`)
		end
		assert(not side(29, true), "it stays right for a spot straight ahead")
		local inSight = Vector2.new(10, -40)
		local spot, noted = CombatUIConfig.beaconSpot(view, inSight, false, 27, 90, false)
		assert(spot == inSight and noted, "a spot in sight has its marker and its note on it")
	end
	local tablet = Vector2.new(1024, 768)
	local low = tablet * beacon.oval * Vector2.yAxis
	local under, noteUnder = CombatUIConfig.beaconSpot(tablet, low, true, 27, 90, false)
	assert(under == low and noteUnder, "a tablet has room under the character, for the note too")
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
	local words = { "Stunned", "Silenced", "Exhausted", "Poisoned 12 s", "Burn 3", "Swift 59 s", "Broken arm" }
	assert(CombatUIConfig.chipsThatFit(words, 1280) == #words, "with a mouse every status word shows")
	assert(
		CombatUIConfig.chipsThatFit(words, CombatUIConfig.chipRoom(749, false)) == 4,
		"four long words fit at 749 px"
	)
	assert(CombatUIConfig.chipsThatFit(words, CombatUIConfig.chipRoom(667, false)) == 3, "three on the smallest phone")
	assert(CombatUIConfig.chipsThatFit(words, 0) == 0, "no room: only the count shows")
	assert(CombatUIConfig.chipsThatFit({}, 300) == 0, "nothing on you, nothing to show")
	-- "Stunned" is 59 px and "+1" 24, with 4 between: the last word needs no room for a count
	assert(CombatUIConfig.chipsThatFit({ "Stunned" }, 59) == 1, "one word needs only its own room")
	assert(CombatUIConfig.chipsThatFit({ "Stunned", "Stunned" }, 122) == 2, "two words that just fit need no count")
	assert(CombatUIConfig.chipsThatFit({ "Stunned", "Stunned" }, 121) == 1, "one px less: one word and the count")
	assert(CombatUIConfig.chipsThatFit({ "Stunned", "Stunned" }, 86) == 0, "a word never takes the count's room")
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

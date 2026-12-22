--!strict
-- Headless spec for QuickSlots (`lune run test`): what a client may send, bad saves, swaps and the self-filling slots.
local QuickSlots = require(script.Parent.QuickSlots)

local function same(got: { string }, want: string)
	local text = table.concat(got, ",")
	assert(text == want, `{text} should be {want}`)
end

return function()
	for i, good in { "Lantern", "HoneyBread", "tool:Sword", "" } do
		assert(QuickSlots.valid(i, good), `value {good} allowed`)
	end
	for _, bad in { 0, 7, 1.5, 0 / 0, math.huge, "1", false } :: { any } do
		assert(not QuickSlots.valid(bad, "Lantern"), `slot {bad} refused`)
	end
	for _, bad in
		{ "Moonpetal", "tool:", "tool:a|b", "tool:a\nb", "tool:\255", "tool:" .. string.rep("a", 41), 5, false } :: { any }
	do
		assert(not QuickSlots.valid(1, bad), `value {bad} refused`)
	end

	same(QuickSlots.clean(nil), ",,,,,Lantern")
	same(QuickSlots.clean({ "Lantern", "nope", 3, "Lantern" } :: { any }), "Lantern,,,,,")
	same(QuickSlots.clean({ "", "", "", "", "", "HoneyBread" }), ",,,,,Lantern") -- never without the lantern

	local slots = QuickSlots.DEFAULT
	same(QuickSlots.assign(slots, 2, "HoneyBread"), ",HoneyBread,,,,Lantern")
	same(QuickSlots.assign(slots, 1, "Lantern"), "Lantern,,,,,")
	same(QuickSlots.assign({ "HoneyBread", "", "", "", "", "Lantern" }, 6, "HoneyBread"), "Lantern,,,,,HoneyBread")
	same(QuickSlots.assign(slots, 6, "Lantern"), ",,,,,Lantern")
	same(QuickSlots.assign(slots, 6, "HoneyBread"), ",,,,Lantern,HoneyBread") -- the lantern makes room
	local full = { "tool:a", "tool:b", "tool:c", "tool:d", "tool:e", "Lantern" }
	same(QuickSlots.assign(full, 6, "HoneyBread"), table.concat(full, ",")) -- no room
	same(QuickSlots.assign(full, 6, ""), table.concat(full, ","))
	same(QuickSlots.assign(full, 1, ""), ",tool:b,tool:c,tool:d,tool:e,Lantern")
	same(slots, ",,,,,Lantern") -- the input is left alone

	same(QuickSlots.resolve(slots, {}, {}), ",,,,,Lantern")
	same(
		QuickSlots.resolve(slots, { "Sword", "Rod", "Sword" }, { HoneyBread = 2, HealingDraught = 1, SwiftTonic = 0 }),
		"tool:Sword,tool:Rod,tool:Sword,HealingDraught,HoneyBread,Lantern"
	)
	same( -- a placed item stays, even when none is left, and is not shown twice
		QuickSlots.resolve({ "HoneyBread", "", "tool:Sword", "", "", "" }, { "Sword", "Rod" }, {}),
		"HoneyBread,tool:Rod,tool:Sword,,,"
	)
end

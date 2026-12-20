--!strict
-- Headless spec for IslandCatalog (`lune run test`).
local C = require(script.Parent.IslandCatalog)
local W = require(script.Parent.WorldLayout)
local H = require(script.Parent.HubLayout)

return function()
	assert(#C.ORDER == 10, "ten pieces")
	local seen: { [string]: boolean } = {}
	for _, id in C.ORDER do
		local piece = C.PIECES[id]
		assert(piece and not seen[id], "ordered ids exist once")
		seen[id] = true
		assert(piece.cost > 0 and piece.cost % 1 == 0, "whole gold cost")
		assert(piece.slot == "floor" or piece.slot == "stand", "slot")
		assert(#piece.parts > 0 and C.refund(piece) < piece.cost, "has parts and the refund is less than the cost")
	end
	assert(C.PIECES[C.SHOP.id] ~= nil, "shop counter exists")

	-- slots stay inside the play square, away from the World Tree, and never repeat
	local used: { [string]: boolean } = {}
	for i = 1, C.SLOTS do
		local x, y, z = C.slotOrigin(i)
		assert(math.abs(x) <= W.PLAY_HALF and math.abs(z) <= W.PLAY_HALF and y == C.SLOT.y, "slot in the play square")
		assert((Vector2.new(x, z) - W.POI.worldTree).Magnitude > 1000, "clear of the World Tree")
		assert((Vector2.new(x, z) - H.BOOK_TOWER.c).Magnitude > C.TOWER_CLEAR, "clear of the Book Tower's cloud")
		assert(not used[`{x},{z}`], "slots are unique")
		used[`{x},{z}`] = true
	end

	assert(C.valid("Floor", 0, 0, 0, 0), "a floor in the middle")
	assert(C.valid("Floor", -12, -12, 0, 0) and C.valid("Floor", 11, 11, 3, 3), "grid corners")
	assert(not C.valid("Floor", 12, 0, 0, 0) and not C.valid("Floor", -13, 0, 0, 0), "off the grid")
	assert(not C.valid("Floor", 0, 0, 4, 0) and not C.valid("Floor", 0, 0, -1, 0), "level range")
	assert(not C.valid("Floor", 0, 0, 0, 4) and not C.valid("Floor", 0.5, 0, 0, 0), "rot and fractions")
	assert(not C.valid("Floor", 0 / 0, 0, 0, 0) and not C.valid("Nope", 0, 0, 0, 0), "NaN and unknown id")
	assert(not C.valid(5, 0, 0, 0, 0) and not C.valid("Floor", "1", 0, 0, 0), "wrong types")
	assert(C.valid("ShopCounter", 10, 0, 0, 0) and not C.valid("ShopCounter", 11, 0, 0, 0), "a 2-wide piece needs room")
	assert(
		not C.valid("ShopCounter", 0, 11, 0, 1) and C.valid("ShopCounter", 0, 10, 0, 1),
		"rotation swaps the footprint"
	)

	local cells = C.cells(C.PIECES.Stairs, 2, 3, 1)
	assert(#cells == 2 and cells[1][1] == 2 and cells[2][1] == 3 and cells[1][2] == 3, "rotated stairs cover x and x+1")
	local cx, base, cz = C.placement(C.PIECES.Floor, 0, 0, 1, 0)
	assert(cx == 2 and cz == 2 and base == C.LEVEL_H, "floor centre and base")
	local _, standBase = C.placement(C.PIECES.Wall, 0, 0, 0, 0)
	assert(standBase == C.FLOOR_THICK, "standing pieces rest on the floor")
	assert(C.key(1, 2, 3, "floor") == "1:2:3:floor", "key format")
end

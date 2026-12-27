--!strict
-- Contract: return a function that errors on failure.
local MenuFocus = require(script.Parent.MenuFocus)

return function()
	local fish = { "Close", "Sell", "Sell", "Sell", "Sell all" }
	assert(MenuFocus.again(fish, 3, { "Close", "Sell", "Sell", "Sell all" }) == 3, "the row that moved up is next")
	assert(
		MenuFocus.again(fish, 4, { "Close", "Sell", "Sell", "Sell all" }) == 3,
		"the last row went: the one above it"
	)
	assert(MenuFocus.again(fish, 2, { "Close", "Sell all" }) == 2, "no row left: the nearest button")
	assert(MenuFocus.again(fish, 5, { "Close" }) == 1, "never past the end")
	assert(MenuFocus.again(fish, 2, {}) == nil, "nothing to press")
	-- the island shop: listing something adds a row above the button that was pressed
	assert(MenuFocus.again({ "Take back", "List" }, 2, { "Take back", "Take back", "List" }) == 3, "the same button")
end

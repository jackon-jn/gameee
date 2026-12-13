--!strict
-- Headless spec for Market (`lune run test`).
local Market = require(script.Parent.Market)

return function()
	for id, stall in Market.STALLS do
		assert(#stall.title > 0 and #stall.keeper > 0 and #stall.line > 0, `{id} has a title, keeper and line`)
		local names: { [string]: boolean } = {}
		for _, item in stall.items do
			assert(not names[item.name], `{id}: {item.name} is listed once`)
			names[item.name] = true
			assert(item.price > 0 and item.price == math.floor(item.price), `{id}: {item.name} has a whole price`)
		end
	end
	assert(Market.STALLS.Curio and #Market.STALLS.Curio.items == 0, "Curio lists mutations, not items")
end

--!strict
-- Headless spec for Items (`lune run test`): every entry has a name, a known kind and a whole sell price.
local Items = require(script.Parent.Items)

local KINDS = { Material = true, Potion = true, Food = true, Trophy = true, Blade = true, Remedy = true }

return function()
	for id, item in Items do
		assert(type(item.name) == "string" and #item.name > 0, `{id} has a name`)
		assert(KINDS[item.kind] == true, `{id} has a known kind`)
		assert(item.sell >= 0 and item.sell % 1 == 0, `{id} sells for whole gold`)
	end
end

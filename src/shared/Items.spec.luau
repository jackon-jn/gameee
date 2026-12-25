--!strict
-- Headless spec for Items (`lune run test`): every entry has a name, a known kind, a whole sell price, a known
-- rarity and a short description.
local Forge = require(script.Parent.Forge)
local Items = require(script.Parent.Items)

local KINDS = {
	Material = true,
	Potion = true,
	Food = true,
	Trophy = true,
	Blade = true,
	Remedy = true,
	Armour = true,
	Gear = true,
}

return function()
	local rarities: { [string]: boolean } = {}
	for _, rarity in Forge.RARITIES do
		rarities[rarity.id] = true
	end
	for id, item in Items do
		assert(type(item.name) == "string" and #item.name > 0, `{id} has a name`)
		assert(KINDS[item.kind] == true, `{id} has a known kind`)
		assert(item.sell >= 0 and item.sell % 1 == 0, `{id} sells for whole gold`)
		assert(rarities[item.rarity] == true, `{id} has a known rarity`)
		assert(#item.desc > 0 and #item.desc <= 60, `{id} has a description that fits the card`)
	end
end

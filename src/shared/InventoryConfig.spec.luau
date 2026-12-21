--!strict
-- Headless spec for InventoryConfig (`lune run test`): every item kind has a tab, sorting and pages hold, and the
-- camera shift puts the character where asked.
local InventoryConfig = require(script.Parent.InventoryConfig)
local Items = require(script.Parent.Items)

local RANK = { Common = 1, Rare = 3 }

local function entry(id: string, kind: string, rarity: string): InventoryConfig.Entry
	return { id = id, name = id, kind = kind, rarity = rarity, count = 1 }
end

local function ids(list: { InventoryConfig.Entry }): string
	local out = {}
	for _, e in list do
		table.insert(out, e.id)
	end
	return table.concat(out, " ")
end

return function()
	local weight = 0
	for _, tab in InventoryConfig.TABS do
		weight += tab.weight
	end
	assert(math.abs(weight - 1) < 1e-6, "tab weights fill the row")
	for id, item in Items do
		local tabs = 0
		for _, tab in InventoryConfig.TABS do
			if tab.kinds and tab.kinds[item.kind] then
				tabs += 1
			end
		end
		assert(tabs == 1, `{id} is on exactly one tab besides All`)
		assert(InventoryConfig.KIND_NAME[item.kind] and InventoryConfig.KIND_ORDER[item.kind], `{id}'s kind is named`)
	end

	local bag = { entry("b", "Material", "Rare"), entry("c", "Potion", "Common"), entry("a", "Material", "Common") }
	local all, consumables = InventoryConfig.TABS[1], InventoryConfig.TABS[3]
	assert(ids(InventoryConfig.list(bag, all, "Type", RANK)) == "c a b", "by type, then name")
	assert(ids(InventoryConfig.list(bag, all, "Name", RANK)) == "a b c", "by name")
	assert(ids(InventoryConfig.list(bag, all, "Rarity", RANK)) == "b c a", "best rarity first")
	assert(ids(InventoryConfig.list(bag, consumables, "Type", RANK)) == "c", "a tab filters")

	assert(InventoryConfig.pages(0, 24) == 1, "an empty bag has one page")
	assert(InventoryConfig.pages(24, 24) == 1 and InventoryConfig.pages(25, 24) == 2, "pages fill first")

	assert(InventoryConfig.sideShift(0.5, 10, 50, 2) == 0, "centred needs no shift")
	-- At fov 90 the half height at distance 10 is 10, so the left edge at aspect 2 is 20 studs away.
	assert(math.abs(InventoryConfig.sideShift(0, 10, 90, 2) - 20) < 1e-6, "left edge")

	local open = 0
	for _, slot in InventoryConfig.SLOTS do
		open += if slot.open then 1 else 0
	end
	assert(#InventoryConfig.SLOTS == 6 and open == 1, "six slots, only the main hand works")
end

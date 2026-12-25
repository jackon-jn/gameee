--!strict
-- Headless spec for InventoryConfig (`lune run test`): every item kind has a tab, sorting and stat previews hold, and
-- the camera shift puts the character where asked.
local BodyGear = require(script.Parent.BodyGear)
local InventoryConfig = require(script.Parent.InventoryConfig)
local Items = require(script.Parent.Items)
local Limbs = require(script.Parent.Limbs)

local RANK = { Common = 1, Rare = 3 }

local function entry(id: string, kind: string, rarity: string, count: number, value: number): InventoryConfig.Entry
	return { id = id, name = id, kind = kind, rarity = rarity, count = count, value = value }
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

	local bag = {
		entry("b", "Material", "Rare", 2, 40),
		entry("c", "Potion", "Common", 1, 60),
		entry("a", "Material", "Common", 9, 40),
	}
	local all, consumables = InventoryConfig.TABS[1], InventoryConfig.TABS[3]
	assert(ids(InventoryConfig.list(bag, all, "Type", RANK)) == "c a b", "by type, then name")
	assert(ids(InventoryConfig.list(bag, all, "Rarity", RANK)) == "b c a", "best rarity first")
	assert(ids(InventoryConfig.list(bag, all, "Quantity", RANK)) == "a b c", "biggest stack first")
	assert(ids(InventoryConfig.list(bag, all, "Value", RANK)) == "c a b", "worth most first, ties by name")
	assert(ids(InventoryConfig.list(bag, consumables, "Type", RANK)) == "c", "a tab filters")

	local now = { health = 60, maxHealth = 100, speed = 24, buff = 1 }
	local both = InventoryConfig.preview({ heal = 50, speed = 1.25 }, now)
	assert(
		both.Health.delta == "+40" and both.Health.after == "100" and both.Health.gain,
		"healing stops at full health"
	)
	assert(both.Speed.delta == "+25%" and both.Speed.after == "30", "speed in percent")
	now = { health = 100, maxHealth = 100, speed = 30, buff = 1.25 }
	local weaker = InventoryConfig.preview({ heal = 50, speed = 1.15 }, now)
	assert(weaker.Health == nil, "nothing to heal")
	assert(weaker.Speed.delta == "-7%" and not weaker.Speed.gain, "a weaker buff replaces the running one")

	assert(InventoryConfig.sideShift(0.5, 10, 50, 2) == 0, "centred needs no shift")
	-- At fov 90 the half height at distance 10 is 10, so the left edge at aspect 2 is 20 studs away.
	assert(math.abs(InventoryConfig.sideShift(0, 10, 90, 2) - 20) < 1e-6, "left edge")

	local open: { [string]: boolean } = {}
	for _, slot in InventoryConfig.SLOTS do
		open[slot.id] = slot.open or nil :: any
	end
	assert(open.MainHand and not open.OffHand, "the main hand works, the off hand waits for shields")
	for _, slot in BodyGear.SLOTS do
		assert(open[slot], `{slot} works`)
	end
	for _, limb in Limbs.ORDER do
		assert(open[limb], `{limb} has a slot`)
	end
end

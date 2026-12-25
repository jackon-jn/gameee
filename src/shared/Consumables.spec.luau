--!strict
-- Headless spec for the potion and food numbers (`lune run test`).
local Consumables = require(script.Parent.Consumables)
local Items = require(script.Parent.Items)

local function positive(v: number?): boolean
	return v ~= nil and v > 0 and v < math.huge and v == v
end

return function()
	assert(positive(Consumables.COOLDOWN), "cooldown positive")
	for id, e in Consumables.EFFECTS do
		local item = (Items :: any)[id]
		assert(item ~= nil and (item.kind == "Potion" or item.kind == "Food"), `{id} is a Potion or Food item`)
		assert(e.heal or e.speed or e.luck or e.taste, `{id} does something`)
		assert(not e.taste or not (e.heal or e.speed or e.luck or e.cure), `{id} keeps its secret`)
		if e.heal ~= nil then
			assert(positive(e.heal), `{id} heal positive`)
		end
		if e.healOver ~= nil then
			assert(e.heal ~= nil and positive(e.healOver), `{id} healOver positive and needs heal`)
		end
		if e.speed ~= nil then
			assert(positive(e.speed) and e.speed > 1 and e.speed <= 2, `{id} speed in (1, 2]`)
		end
		if e.luck ~= nil then
			assert(positive(e.luck) and e.luck > 1 and e.luck <= 2, `{id} luck in (1, 2]`)
		end
		assert((e.speed ~= nil or e.luck ~= nil) == (e.seconds ~= nil), `{id} seconds set exactly when a buff is`)
		if e.seconds ~= nil then
			assert(positive(e.seconds), `{id} seconds positive`)
		end
	end
	local listed: { [string]: boolean } = {}
	for _, id in Consumables.ORDER do
		assert(Consumables.EFFECTS[id] ~= nil and not listed[id], `{id} in ORDER once and has an effect`)
		listed[id] = true
	end
	for id, e in Consumables.EFFECTS do
		assert((listed[id] == true) == not e.taste, `{id} is in ORDER unless nobody knows what it does`)
	end
end

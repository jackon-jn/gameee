--!strict
-- Headless spec for the recipes (`lune run test`).
local Crafting = require(script.Parent.Crafting)
local Items = require(script.Parent.Items)
local Limbs = require(script.Parent.Limbs)

return function()
	local starts = {}
	local n = 0
	for id, recipe in Crafting.RECIPES do
		n += 1
		assert(table.find(Crafting.ORDER, id), `{id}: in ORDER`)
		assert(Items[id] ~= nil or id == "Campfire", `{id}: gives an item or is the fire`)
		assert(Crafting.startingFrom(recipe.from) == id and not starts[recipe.from], `{id}: one recipe per card`)
		starts[recipe.from] = true
		local own = false
		for _, part in recipe.cost do
			assert(Items[part.item], `{id}: {part.item} exists`)
			assert(part.count >= 1 and part.count % 1 == 0, `{id}: whole counts`)
			assert(part.item ~= id, `{id}: does not eat itself`)
			own = own or part.item == recipe.from
		end
		assert(own, `{id}: its button is on the card of something it takes`)
	end
	assert(n == #Crafting.ORDER, "ORDER has every recipe once")
	assert(Crafting.startingFrom("IronOre") == nil, "nothing starts from ore")

	local bag: { [string]: number } = { Timber = 2 }
	local function count(item: string): number
		return bag[item] or 0
	end
	local short = Crafting.missing("Splint", count)
	assert(#short == 1 and short[1].item == "Bandage" and short[1].count == 1, "one bandage short")
	assert(Crafting.costText(Crafting.missing("Campfire", count)) == "3 Timber", "three logs short")
	bag.Bandage = 1
	assert(#Crafting.missing("Splint", count) == 0, "exactly enough is enough")
	assert(
		#Crafting.lines("Timber") == 2 and Crafting.lines("Bandage")[1] == "Splint: 2 Timber, 1 Bandage",
		"card lines"
	)

	-- a fire must be worth its wood: faster than waiting, slower than a friend
	assert(
		Limbs.FIRE_SPLINT_TIME < Limbs.SPLINT_TIME and Limbs.FIRE_SPLINT_TIME > Limbs.TREAT_TIME,
		"fire heals faster"
	)
	assert(Crafting.FIRE_TIME > Limbs.FIRE_SPLINT_TIME + Limbs.RECOVER_DELAY, "one fire outlasts one splint")
	assert(Crafting.FIRE_AHEAD < Crafting.FIRE_RANGE, "its builder stands beside it")
end

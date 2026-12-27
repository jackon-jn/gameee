--!strict
-- Headless spec for the herbs, their poison twins and the patches (`lune run test`).
local CaveLayout = require(script.Parent.CaveLayout)
local Consumables = require(script.Parent.Consumables)
local Frontier = require(script.Parent.Frontier)
local HerbData = require(script.Parent.HerbData)
local Items = require(script.Parent.Items)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local count = 0
	for id, species in HerbData.SPECIES do
		count += 1
		local twin = HerbData.SPECIES[species.twin]
		assert(species.id == id and twin and twin.twin == id, `{id}: twins name each other`)
		assert(species.poison ~= twin.poison, `{id}: one of a pair is poison`)
		assert(#species.tip > 0, `{id}: has a tip`)
		assert(Items[id] and Items[id].kind == "Material", `{id}: a named herb is an ingredient`)
		-- every unidentified herb looks alike in the Bag but for its clue
		local raw = HerbData.raw(id)
		local item, first = Items[raw], Items.RawWildHerb
		assert(HerbData.speciesOf(raw) == id and HerbData.speciesOf(id) == nil, `{raw} leads back to {id}`)
		assert(
			item.name == first.name and item.sell == first.sell and item.rarity == first.rarity,
			`{raw} gives itself away`
		)
		assert(item.kind == "Food" and Consumables.EFFECTS[raw].taste, `{raw} can be tasted`)
	end
	assert(count == #HerbData.ORDER, "ORDER holds every species")
	for i, id in HerbData.ORDER do
		assert(HerbData.SPECIES[id] and table.find(HerbData.ORDER, id) == i, `ORDER: {id}`)
	end

	local grown: { [string]: boolean } = {}
	for i, patch in HerbData.PATCHES do
		local species = HerbData.SPECIES[patch.herb]
		assert(species and not species.poison, `patch {i}: names the harmless one`)
		grown[patch.herb] = true
		local from = Vector3.new(patch.at.X, patch.from, patch.at.Y)
		local room = CaveLayout.roomAt(from)
		if room or patch.from > 0 then
			local region = Frontier.regionAt(patch.at.X, patch.at.Y)
			assert(Frontier.isOpen(region, Frontier.CURRENT_WEEK), `patch {i} is in a locked region`)
		end
		if room then
			assert((from - room.at).Magnitude < 20, `patch {i} is off the middle of its room`)
			assert(patch.radius < room.radius, `patch {i} reaches into the rock`)
		elseif patch.from < 0 then
			local inside = false
			local pockets: { [string]: { c: Vector2, size: Vector2, floorY: number, ceilY: number } } =
				WorldLayout.UNDER :: any
			for _, pocket in pockets do
				local away = patch.at - pocket.c
				inside = inside
					or math.abs(away.X) + patch.radius < pocket.size.X / 2
						and math.abs(away.Y) + patch.radius < pocket.size.Y / 2
						and patch.from > pocket.floorY
						and patch.from < pocket.ceilY
			end
			assert(inside, `patch {i} is not inside a cave`)
		end
		if patch.site then
			local pad
			for _, p in WorldLayout.PADS do
				pad = if p.id == patch.site then p else pad
			end
			assert(pad and (patch.at - pad.c).Magnitude + patch.radius <= pad.r, `patch {i} lies outside {patch.site}`)
		end
		for j = 1, i - 1 do
			local other = HerbData.PATCHES[j]
			assert((other.at - patch.at).Magnitude > other.radius + patch.radius, `patches {i} and {j} overlap`)
		end
	end
	for id, species in HerbData.SPECIES do
		assert(species.poison or grown[id], `{id} grows nowhere`)
	end

	assert(HerbData.grow("Moonpetal", 0) == "Palebane" and HerbData.grow("Moonpetal", 0.99) == "Moonpetal", "grow")
	local poison = HerbData.POISON
	assert(
		poison.share > 0 and poison.share < 1 and poison.seconds > 0 and poison.slow > 0 and poison.slow < 1,
		"poison"
	)
end

--!strict
-- What gathered herbs and wood turn into, and the numbers of the campfire (docs/MVP-SPEC.md "Crafting and campfire").
-- Pure: the server `Crafting` system takes and gives, the Bag draws a recipe on the card of the item it starts from.
local Items = require(script.Parent.Items)

export type Cost = { item: string, count: number }
export type Recipe = {
	from: string, -- the item whose Bag card has the button
	verb: string, -- the button's text
	cost: { Cost },
}

local Crafting = {}

-- Recipe id -> recipe. An id is the item it gives, except Campfire, which is built on the ground.
Crafting.RECIPES = {
	Bandage = { from = "WildHerb", verb = "Make bandage", cost = { { item = "WildHerb", count = 2 } } },
	Splint = {
		from = "Bandage",
		verb = "Make splint",
		cost = { { item = "Timber", count = 2 }, { item = "Bandage", count = 1 } },
	},
	Campfire = { from = "Timber", verb = "Build campfire", cost = { { item = "Timber", count = 5 } } },
} :: { [string]: Recipe }
Crafting.ORDER = { "Bandage", "Splint", "Campfire" }

Crafting.FIRE_TAG = "Campfire"
Crafting.FIRE_TIME = 180 -- seconds a campfire burns
Crafting.FIRE_RANGE = 12 -- studs from a campfire that count as beside it
Crafting.FIRE_AHEAD = 5 -- studs in front of the builder
Crafting.FIRE_DROP = 4 -- studs its ground may lie below the builder's feet
Crafting.FIRE_FLAT = 0.8 -- least normal.Y of that ground

-- The recipe on an item's Bag card.
function Crafting.startingFrom(item: string): string?
	for _, id in Crafting.ORDER do
		if Crafting.RECIPES[id].from == item then
			return id
		end
	end
	return nil
end

-- "2 Timber, 1 Bandage"
function Crafting.costText(cost: { Cost }): string
	local parts = {}
	for _, part in cost do
		table.insert(parts, `{part.count} {Items[part.item].name}`)
	end
	return table.concat(parts, ", ")
end

-- One line per recipe that takes this item.
function Crafting.lines(item: string): { string }
	local lines = {}
	for _, id in Crafting.ORDER do
		local cost = Crafting.RECIPES[id].cost
		for _, part in cost do
			if part.item == item then
				table.insert(lines, `{if Items[id] then Items[id].name else id}: {Crafting.costText(cost)}`)
			end
		end
	end
	return lines
end

-- What is still short for a recipe; empty when it can be made.
function Crafting.missing(id: string, count: (item: string) -> number): { Cost }
	local short = {}
	for _, part in Crafting.RECIPES[id].cost do
		local have = count(part.item)
		if have < part.count then
			table.insert(short, { item = part.item, count = part.count - have })
		end
	end
	return short
end

return Crafting

--!strict
-- The ability map's picking rules (pure): put an ability on a key, and make a ready set of one style.
local MapLayout = {}

-- `name` onto `slot`; if it already sits on another key, the two swap.
function MapLayout.assign(loadout: { string }, slot: number, name: string): { string }
	local list = table.clone(loadout)
	local from = table.find(list, name)
	if from then
		list[from] = list[slot]
	end
	list[slot] = name
	return list
end

-- `count` names of one type: those of `style` first, then others of the type to fill up.
function MapLayout.styleSet(abilities: { { name: string, style: string } }, style: string, count: number): { string }
	local list: { string } = {}
	for _, wanted in { true, false } do
		for _, ability in abilities do
			if #list < count and (ability.style == style) == wanted then
				table.insert(list, ability.name)
			end
		end
	end
	return list
end

return MapLayout

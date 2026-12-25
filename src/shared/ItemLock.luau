--!strict
-- A player's own lock on an item, so a wrong tap cannot lose it: a locked id is refused by Inventory.Drop and by the
-- island shop's listing. Eating, crafting and wearing are the player's clear choice and are not blocked.
local Items = require(script.Parent.Items)

local ItemLock = {}

-- Locks or unlocks `id` in `locked`; false when nothing changes: an unknown id, or locking what the player lacks.
function ItemLock.set(locked: { [string]: boolean }, owned: { [string]: number }, id: string, on: boolean): boolean
	if Items[id] == nil or (on and (owned[id] or 0) <= 0) or (locked[id] == true) == on then
		return false
	end
	if on then
		locked[id] = true
	else
		locked[id] = nil
	end
	return true
end

function ItemLock.is(locked: { [string]: boolean }?, id: string): boolean
	return locked ~= nil and locked[id] == true
end

return ItemLock

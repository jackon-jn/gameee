--!strict
-- Headless spec for ItemLock (`lune run test`).
local ItemLock = require(script.Parent.ItemLock)
local Items = require(script.Parent.Items)

return function()
	local id = next(Items) :: string
	local locked: { [string]: boolean } = {}
	assert(not ItemLock.is(nil, id), "an old save has nothing locked")
	assert(not ItemLock.set(locked, {}, id, true), "what the player lacks is not locked")
	assert(not ItemLock.set(locked, { NoSuchItem = 1 }, "NoSuchItem", true), "an unknown id is refused")
	assert(ItemLock.set(locked, { [id] = 1 }, id, true) and ItemLock.is(locked, id), "lock")
	assert(ItemLock.set(locked, {}, id, false) and not ItemLock.is(locked, id), "unlock works after it is used up")
	assert(next(locked) == nil, "unlocking leaves no entry")
end

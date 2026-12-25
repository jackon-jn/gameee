--!strict
-- Headless spec for Villages (`lune run test`).
local Villages = require(script.Parent.Villages)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local races: { [string]: boolean }, roofs: { [string]: boolean } = {}, {}
	local count = 0
	for id, village in Villages do
		count += 1
		assert((WorldLayout.POI :: any)[id], `{id} is a place in WorldLayout`)
		assert(not races[village.race], "no two villages share a race")
		assert(not roofs[village.roof], "no two villages share a roof")
		races[village.race], roofs[village.roof] = true, true
		local hours = village.hours
		for _, hour in { hours.wake, hours.work, hours.sleep } do
			assert(hour >= 0 and hour < 24, `{id} hours are clock hours`)
		end
		assert(hours.wake <= hours.work, `{id} works after waking`)
	end
	assert(count == 4, "four villages")
end

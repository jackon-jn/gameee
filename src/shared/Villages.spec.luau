--!strict
-- Headless spec for Villages (`lune run test`).
local Villages = require(script.Parent.Villages)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local races: { [string]: boolean }, roofs: { [string]: boolean } = {}, {}
	local count = 0
	for id, village in Villages do
		count += 1
		assert((WorldLayout.POI :: any)[id] == village.centre, `{id} stands where WorldLayout has it`)
		assert(not races[village.race], "no two villages share a race")
		assert(not roofs[village.roof], "no two villages share a roof")
		races[village.race], roofs[village.roof] = true, true
		local hours = village.hours
		for _, hour in { hours.wake, hours.work, hours.sleep } do
			assert(hour >= 0 and hour < 24, `{id} hours are clock hours`)
		end
		assert(hours.wake <= hours.work, `{id} works after waking`)

		assert(#village.homes >= 5 and #village.work >= 4, `{id} has homes and work`)
		assert(#village.stalls >= 2 and #village.guards >= 2, `{id} has stalls and guards`)
		local spots = { village.meeting }
		for _, list in { village.homes, village.work, village.stalls, village.guards } do
			table.move(list, 1, #list, #spots + 1, spots)
		end
		for i, spot in spots do
			assert((spot - village.centre).Magnitude <= village.radius, `{id} spot {i} is inside the village`)
			for j = i + 1, #spots do
				assert((spot - spots[j]).Magnitude >= 10, `{id} spots {i} and {j} do not crowd each other`)
			end
		end
	end
	assert(count == 4, "four villages")
end

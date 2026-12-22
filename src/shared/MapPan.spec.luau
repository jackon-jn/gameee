--!strict
-- Headless spec for MapPan (`lune run test`).
local MapPan = require(script.Parent.MapPan)

local DT = 1 / 60

return function()
	assert(MapPan.drag(0, 50, 100, 40) == 50, "inside the edge the map follows the finger exactly")
	assert(MapPan.drag(120, 20, 100, 40) == 130, "halfway into the slack it follows at half speed")
	assert(MapPan.drag(120, -20, 100, 40) == 100, "coming back in it follows fully")
	assert(MapPan.drag(0, 9999, 100, 40) == 140, "one huge drag still stops at the end of the slack")

	-- A fling inside the map slows to a stop, further on than where it was let go.
	local at, speed = 0, 600
	for _ = 1, 180 do
		at, speed = MapPan.glide(at, speed, 4000, DT)
	end
	assert(speed == 0, "a glide ends")
	assert(at > 80 and at < 200, `a glide of 600 studs/s should carry about 130 studs, not {at}`)

	-- A fling over the edge comes back to rest exactly on it.
	at, speed = 95, 900
	for _ = 1, 180 do
		at, speed = MapPan.glide(at, speed, 100, DT)
	end
	assert(at == 100 and speed == 0, `it should rest on the edge, not at {at}`)
end

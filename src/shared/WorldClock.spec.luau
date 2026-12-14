--!strict
-- Headless spec for WorldClock (`lune run test`).
local WorldClock = require(script.Parent.WorldClock)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return function()
	local c, night = WorldClock.phaseAt(0)
	assert(near(c, 6) and not night, "cycle starts at dawn, 6:00, day")
	c, night = WorldClock.phaseAt(780)
	assert(near(c, 18.5) and night, "night starts at 780 s, 18:30")
	c, night = WorldClock.phaseAt(990)
	assert(near(c, 0.25) and night, "middle of the night wraps past midnight to 0:15")
	c = WorldClock.phaseAt(1200 + 390)
	assert(near(c, 12.25), "the cycle repeats every 1200 s")

	for _, clock in { 6, 9.5, 18.4, 18.5, 23, 0, 3, 5.99 } do
		local back = WorldClock.phaseAt(WorldClock.elapsedFor(clock))
		assert(near(back, clock % 24), `elapsedFor({clock}) round-trips, got {back}`)
	end

	c, night = WorldClock.phaseAt(WorldClock.elapsedFor(WorldClock.START_CLOCK))
	assert(near(c, 7.5) and not night, "a new server starts at 7:30, day")

	local zero = function()
		return 0
	end
	local high = function()
		return 0.99
	end
	assert(WorldClock.pickNext(zero, 0) == "Rain", "below the rare gap a low roll picks the first common")
	assert(WorldClock.pickNext(high, 0) == "Fog", "a high roll picks the last common")
	assert(WorldClock.pickNext(zero, 7199) == "Rain", "no rare before 2 h")
	assert(WorldClock.pickNext(zero, 7200) == "Starfall", "rare can roll from 2 h")
	assert(WorldClock.pickNext(high, 7200) ~= "Starfall", "a failed rare roll falls back to a common")
	assert(WorldClock.pickNext(high, 14400) == "Starfall", "rare is certain from 4 h")

	for id, weather in WorldClock.WEATHER do
		assert(weather.id == id, `weather {id} has a matching id`)
	end
end

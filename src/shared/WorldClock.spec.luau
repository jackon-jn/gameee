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
	assert(near(c, 16.2 + 0.6 * 150 / 360), "the cycle repeats every 1200 s")

	for _, clock in { 6, 9.5, 18.4, 18.5, 23, 0, 3, 5.99 } do
		local back = WorldClock.phaseAt(WorldClock.elapsedFor(clock))
		assert(near(back, clock % 24), `elapsedFor({clock}) round-trips, got {back}`)
	end

	c, night = WorldClock.phaseAt(WorldClock.elapsedFor(WorldClock.START_CLOCK))
	assert(near(c, 16.2) and not night, "a new server starts in the golden hour, day")

	assert(near(WorldClock.phaseAt(240), 16.2), "the golden hour starts at 240 s")
	assert(near(WorldClock.phaseAt(600), 16.8), "and ends at 600 s")
	c, night = WorldClock.phaseAt(779)
	assert(not night, "779 s is still day")
	c, night = WorldClock.phaseAt(781)
	assert(night, "781 s is night")
	for t = 0, 1199, 7 do
		local back = WorldClock.elapsedFor((WorldClock.phaseAt(t)))
		assert(near(back, t), `elapsedFor(phaseAt({t})) round-trips, got {back}`)
	end

	for _, hour in { 0, 12.5, 24 } do
		local start = WorldClock.cycleStartFor(5000, hour) :: number
		local off = (WorldClock.phaseAt(5000 - start) - hour + 12) % 24 - 12 -- 23.999 and 0 are neighbours
		assert(near(off, 0), `a forced hour {hour} reads back`)
	end
	for _, bad in { -0.1, 24.1, 0 / 0, math.huge, -math.huge, "12", {}, true } :: { unknown } do
		assert(WorldClock.cycleStartFor(5000, bad) == nil, `{tostring(bad)} is not an hour`)
	end

	-- a week from a fixed moment: the share, no weather twice in a row, the same answer for the same time
	local from, week = 1_798_000_000 // WorldClock.SLOT, 7 * 86400 // WorldClock.SLOT
	local filled, seen, last = 0, {} :: { [string]: number }, ""
	for slot = from, from + week do
		local id, startsAt, endsAt = WorldClock.slotWeather(slot)
		local again, sameStart = WorldClock.slotWeather(slot)
		assert(again == id and sameStart == startsAt, "a slot always reads the same")
		assert(
			startsAt > slot * WorldClock.SLOT and endsAt < (slot + 1) * WorldClock.SLOT,
			"a weather stays in its slot"
		)
		assert(id ~= last, `{id} never comes twice in a row`)
		last = id
		filled += endsAt - startsAt
		seen[id] = (seen[id] or 0) + 1

		local now, ends = WorldClock.weatherAt(startsAt)
		assert(now == id and ends == endsAt, "it is on from its start")
		assert(
			WorldClock.weatherAt(endsAt) == "Clear" and WorldClock.weatherAt(startsAt - 1) == "Clear",
			"and only then"
		)
		local upcoming, at = WorldClock.nextWeather(startsAt - 1)
		assert(upcoming == id and at == startsAt, "it is announced before it starts")
		upcoming, at = WorldClock.nextWeather(startsAt)
		assert(at > endsAt, "after the start the one after is announced")
	end
	local share = filled / ((week + 1) * WorldClock.SLOT)
	assert(share >= 0.35 and share <= 0.4, `weather fills {share} of a week`)
	for _, id in WorldClock.COMMON do
		assert((seen[id] or 0) > week / 8, `{id} comes often enough`)
	end
	assert((seen[WorldClock.RARE] or 0) >= week // WorldClock.RARE_EVERY, "the rare weather comes")

	for id, weather in WorldClock.WEATHER do
		assert(weather.id == id, `weather {id} has a matching id`)
	end
end

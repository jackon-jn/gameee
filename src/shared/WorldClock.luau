--!strict
-- Day/night and weather numbers, and the pure clock math both sides use (docs/MVP-SPEC.md, WorldClock).
local WorldClock = {}

WorldClock.CYCLE = 1200 -- seconds in one day/night cycle
WorldClock.DAY = 780 -- the first 780 s of a cycle are day
WorldClock.DAWN_CLOCK = 6 -- Lighting.ClockTime when the day starts
WorldClock.DUSK_CLOCK = 18.5 -- Lighting.ClockTime when the night starts
WorldClock.START_CLOCK = 16.2 -- ClockTime a new server starts at (the golden hour, LightingPresetConfig)

export type WeatherId = string -- a key of WorldClock.WEATHER
export type Weather = { id: WeatherId, name: string, duration: number, rare: boolean }

WorldClock.WEATHER = {
	Clear = { id = "Clear", name = "Clear skies", duration = 0, rare = false },
	Rain = { id = "Rain", name = "Rain", duration = 300, rare = false },
	Storm = { id = "Storm", name = "Thunderstorm", duration = 300, rare = false },
	Fog = { id = "Fog", name = "Fog", duration = 300, rare = false },
	Starfall = { id = "Starfall", name = "Starfall", duration = 480, rare = true },
} :: { [string]: Weather }

WorldClock.COMMON = { "Rain", "Storm", "Fog" } :: { WeatherId }
WorldClock.RARE = "Starfall" :: WeatherId
WorldClock.GAP_MIN = 450 -- seconds of Clear between two weathers: weather fills about 37% of the time
WorldClock.GAP_MAX = 550
WorldClock.RARE_MIN_GAP = 7200 -- a rare weather can roll once this long has passed since the last one
WorldClock.RARE_MAX_GAP = 14400 -- and always rolls once this long has passed
WorldClock.RARE_CHANCE = 0.11 -- per slot; slots are about 800 s
WorldClock.LIGHTNING_MIN = 8 -- seconds between lightning strikes during a Storm
WorldClock.LIGHTNING_MAX = 16
WorldClock.ROD_CHARGE = 20 -- seconds a struck rod stays charged

-- The day is piecewise: the golden hour (16.2 to 16.8) alone takes 360 of the 780 day seconds.
-- Segments are consecutive: `secs` seconds of day move the clock from `from` to `to`.
WorldClock.DAY_SEGMENTS = {
	{ secs = 180, from = 6, to = 15.2 },
	{ secs = 60, from = 15.2, to = 16.2 },
	{ secs = 360, from = 16.2, to = 16.8 },
	{ secs = 180, from = 16.8, to = 18.5 },
} :: { { secs: number, from: number, to: number } }

-- ClockTime and night flag for `elapsed` seconds since CycleStart.
function WorldClock.phaseAt(elapsed: number): (number, boolean)
	local t = elapsed % WorldClock.CYCLE
	local dawn, dusk = WorldClock.DAWN_CLOCK, WorldClock.DUSK_CLOCK
	if t < WorldClock.DAY then
		local start = 0
		for _, seg in WorldClock.DAY_SEGMENTS do
			if t < start + seg.secs then
				return seg.from + (seg.to - seg.from) * (t - start) / seg.secs, false
			end
			start += seg.secs
		end
	end
	local night = (t - WorldClock.DAY) / (WorldClock.CYCLE - WorldClock.DAY)
	return (dusk + (24 - dusk + dawn) * night) % 24, true
end

-- The elapsed time (0 to CYCLE) at which phaseAt reads `clockTime`. Used by the Studio debug clock.
function WorldClock.elapsedFor(clockTime: number): number
	local dawn, dusk = WorldClock.DAWN_CLOCK, WorldClock.DUSK_CLOCK
	local c = clockTime % 24
	if c >= dawn and c < dusk then
		local start = 0
		for _, seg in WorldClock.DAY_SEGMENTS do
			if c < seg.to then
				return start + (c - seg.from) / (seg.to - seg.from) * seg.secs
			end
			start += seg.secs
		end
	end
	local intoNight = (c - dusk) % 24
	return WorldClock.DAY + intoNight / (24 - dusk + dawn) * (WorldClock.CYCLE - WorldClock.DAY)
end

-- The CycleStart that makes the clock read `hour` at server time `now`; nil unless `hour` is a number from 0 to 24.
function WorldClock.cycleStartFor(now: number, hour: unknown): number?
	if type(hour) ~= "number" or not (hour >= 0 and hour <= 24) then -- also refuses NaN
		return nil
	end
	return now - WorldClock.elapsedFor(hour)
end

-- The next non-Clear weather. `roll` returns a uniform number in [0, 1); `sinceRare` is the seconds
-- since the last rare weather (or server start) at the time the new weather would begin. `gapScale` (default 1)
-- shortens both rare gaps, as the Stars omen does. `last` is the weather that just ended: it never comes twice in a row.
function WorldClock.pickNext(roll: () -> number, sinceRare: number, gapScale: number?, last: string?): WeatherId
	local scale = gapScale or 1
	if
		sinceRare >= WorldClock.RARE_MAX_GAP * scale
		or (sinceRare >= WorldClock.RARE_MIN_GAP * scale and roll() < WorldClock.RARE_CHANCE)
	then
		return WorldClock.RARE
	end
	local options = {}
	for _, id in WorldClock.COMMON do
		if id ~= last then
			table.insert(options, id)
		end
	end
	return options[math.clamp(math.floor(roll() * #options) + 1, 1, #options)]
end

return WorldClock

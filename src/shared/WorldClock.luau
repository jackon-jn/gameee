--!strict
-- Day/night and weather numbers, and the pure clock math both sides use (docs/MVP-SPEC.md, WorldClock).
local WorldClock = {}

WorldClock.CYCLE = 1200 -- seconds in one day/night cycle
WorldClock.DAY = 780 -- the first 780 s of a cycle are day
WorldClock.DAWN_CLOCK = 6 -- Lighting.ClockTime when the day starts
WorldClock.DUSK_CLOCK = 18.5 -- Lighting.ClockTime when the night starts
WorldClock.START_CLOCK = 7.5 -- ClockTime a new server starts at (morning)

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
WorldClock.GAP_MIN = 1200 -- seconds of Clear between two weathers
WorldClock.GAP_MAX = 1800
WorldClock.RARE_MIN_GAP = 7200 -- a rare weather can roll once this long has passed since the last one
WorldClock.RARE_MAX_GAP = 14400 -- and always rolls once this long has passed
WorldClock.RARE_CHANCE = 0.25
WorldClock.LIGHTNING_MIN = 8 -- seconds between lightning strikes during a Storm
WorldClock.LIGHTNING_MAX = 16
WorldClock.ROD_CHARGE = 20 -- seconds a struck rod stays charged

-- ClockTime and night flag for `elapsed` seconds since CycleStart.
function WorldClock.phaseAt(elapsed: number): (number, boolean)
	local t = elapsed % WorldClock.CYCLE
	local dawn, dusk = WorldClock.DAWN_CLOCK, WorldClock.DUSK_CLOCK
	if t < WorldClock.DAY then
		return dawn + (dusk - dawn) * t / WorldClock.DAY, false
	end
	local night = (t - WorldClock.DAY) / (WorldClock.CYCLE - WorldClock.DAY)
	return (dusk + (24 - dusk + dawn) * night) % 24, true
end

-- The elapsed time (0 to CYCLE) at which phaseAt reads `clockTime`. Used by the Studio debug clock.
function WorldClock.elapsedFor(clockTime: number): number
	local dawn, dusk = WorldClock.DAWN_CLOCK, WorldClock.DUSK_CLOCK
	local c = clockTime % 24
	if c >= dawn and c < dusk then
		return (c - dawn) / (dusk - dawn) * WorldClock.DAY
	end
	local intoNight = (c - dusk) % 24
	return WorldClock.DAY + intoNight / (24 - dusk + dawn) * (WorldClock.CYCLE - WorldClock.DAY)
end

-- The next non-Clear weather. `roll` returns a uniform number in [0, 1); `sinceRare` is the seconds
-- since the last rare weather (or server start) at the time the new weather would begin.
function WorldClock.pickNext(roll: () -> number, sinceRare: number): WeatherId
	if
		sinceRare >= WorldClock.RARE_MAX_GAP
		or (sinceRare >= WorldClock.RARE_MIN_GAP and roll() < WorldClock.RARE_CHANCE)
	then
		return WorldClock.RARE
	end
	local common = WorldClock.COMMON
	return common[math.clamp(math.floor(roll() * #common) + 1, 1, #common)]
end

return WorldClock

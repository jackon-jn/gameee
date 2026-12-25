--!strict
-- Day/night and weather numbers, and the pure clock and weather math (docs/MVP-SPEC.md, WorldClock).
local OmenConfig = require(script.Parent.OmenConfig)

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
	Snow = { id = "Snow", name = "Snow", duration = 300, rare = false },
	Starfall = { id = "Starfall", name = "Starfall", duration = 480, rare = true },
} :: { [string]: Weather }

WorldClock.COMMON = { "Rain", "Storm", "Fog", "Snow" } :: { WeatherId }
WorldClock.RARE = "Starfall" :: WeatherId
-- The weather is a fixed timetable of unix time, so every server shows the same sky at the same moment. Each slot holds
-- one weather that starts START_MIN to START_MAX seconds in: weather fills about 38% of the time.
WorldClock.SEED = 7919
WorldClock.SLOT = 820
WorldClock.START_MIN = 100
WorldClock.START_MAX = 320 -- START_MAX + the longest weather stays inside the slot
WorldClock.RARE_EVERY = 12 -- one slot in this many is the rare weather (about 2 h 45 min); half that on a Stars omen day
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

-- A uniform number in [0, 1) that depends only on `n` and `salt` (every product stays exact in a double).
local function rand(n: number, salt: number): number
	local x = bit32.bxor((n * 40503 + salt * 2654435761 + WorldClock.SEED) % 4294967296, 0x5bd1e995)
	for _ = 1, 3 do
		x = bit32.bxor(x, bit32.rshift(x, 15))
		x = (x * 48271 + 12345) % 4294967296
		x = bit32.bxor(x, bit32.rshift(x, 13))
	end
	return x / 4294967296
end

local function shuffled(block: number): { WeatherId }
	local order = table.clone(WorldClock.COMMON)
	for i = #order, 2, -1 do
		local j = math.floor(rand(block, i) * i) + 1
		order[i], order[j] = order[j], order[i]
	end
	return order
end

-- The weather of slot `slot` (whole slots since 1970): its id, and the unix times it starts and ends. The commons are
-- dealt in shuffled hands, and a hand never opens with the card that closed the one before: none comes twice in a row.
function WorldClock.slotWeather(slot: number): (WeatherId, number, number)
	local n = #WorldClock.COMMON
	local block, index = slot // n, slot % n + 1
	local order = shuffled(block)
	if order[1] == shuffled(block - 1)[n] then
		order[1], order[2] = order[2], order[1]
	end
	local id = order[index]

	-- one short of half, so two rare slots never touch across a block
	local every = WorldClock.RARE_EVERY
	local rareAt = math.floor(rand(slot // every, 101) * (every // 2 - 1))
	local stars = OmenConfig.today(slot * WorldClock.SLOT).id == "Stars"
	local place = slot % every
	if place == rareAt or (stars and place == rareAt + every // 2) then
		id = WorldClock.RARE
	end

	local offset = WorldClock.START_MIN + rand(slot, 7) * (WorldClock.START_MAX - WorldClock.START_MIN)
	local startsAt = slot * WorldClock.SLOT + math.floor(offset)
	return id, startsAt, startsAt + WorldClock.WEATHER[id].duration
end

-- The weather at unix time `t`, and when it ends; "Clear" and 0 between two.
function WorldClock.weatherAt(t: number): (WeatherId, number)
	local id, startsAt, endsAt = WorldClock.slotWeather(t // WorldClock.SLOT)
	if t >= startsAt and t < endsAt then
		return id, endsAt
	end
	return "Clear", 0
end

-- The first weather that starts after unix time `t`: its id and start.
function WorldClock.nextWeather(t: number): (WeatherId, number)
	local slot = t // WorldClock.SLOT
	local id, startsAt = WorldClock.slotWeather(slot)
	if startsAt <= t then
		id, startsAt = WorldClock.slotWeather(slot + 1)
	end
	return id, startsAt
end

return WorldClock

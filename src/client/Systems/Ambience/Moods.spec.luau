--!strict
-- Headless spec for the weather looks round the whole clock (`lune run test`). A storm is a pale grey weather by day only:
-- from dusk to dawn no value the eye sees is lighter than the rain's, in the open, in a town, or as a blizzard beside snow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LightingPresetConfig = require(ReplicatedStorage.Shared.LightingPresetConfig)
local Moods = require(script.Parent.Moods)
local Palettes = require(script.Parent.Palettes)

local DAY_FROM, DAY_TO = 6.2, 17.2 -- between these the storm's pale grey shows, or eases in and out
local STEP = 0.1

local function luma(colour: Color3): number
	return 0.2126 * colour.R + 0.7152 * colour.G + 0.0722 * colour.B
end

-- How light the air and sky come out on the screen: the exposure doubles the light with every step of 1
local function light(look: { [string]: number }): number
	return look.atmoColor ^ 2.2 * 2 ^ look.exposure
end

-- Every number of the look under the full weather `id`, as Ambience stacks it: weather, `snow` (0..1) on high ground,
-- town (0 or 1), night floor. A bigger number is a lighter picture, so what darkens it (cloud, thick air) is negative.
local function seen(id: string, clock: number, snow: number, town: number): { [string]: number }
	local storm = if id == "Storm" then 1 else 0
	local look = Moods.weather(Palettes.at(clock), id, clock)
	look = Palettes.lerp(look, Moods.weather(look, "Snow", clock), snow)
	local own = town * LightingPresetConfig.townCalm(clock, storm, 0)
	look = Moods.capital(look, clock, own, own, (1 - storm) * (1 - snow), storm)
	local floor, exposure = LightingPresetConfig.nightFloor(clock, 1, own, storm)
	local fill = LightingPresetConfig.nightFloorShare(clock)
	return {
		exposure = look.exposure + math.max(0, exposure - look.exposure) * fill,
		ambient = math.max(luma(look.ambient), luma(floor) * fill),
		outdoor = math.max(luma(look.outdoor), luma(floor) * fill),
		brightness = look.brightness,
		atmoColor = luma(look.atmoColor),
		decay = luma(look.decay),
		cloudColor = luma(look.cloudColor),
		tint = luma(look.tint),
		density = -look.density,
		haze = -look.haze,
		cover = -look.cover,
		cloudDensity = -look.cloudDensity,
		saturation = look.saturation,
		contrast = look.contrast,
		glare = look.glare,
		rays = look.rays,
		bloom = look.bloom,
	}
end

return function()
	local places = {
		{ name = "in the open", snow = 0, town = 0 },
		{ name = "in a town", snow = 0, town = 1 },
		{ name = "in half a snowfall", snow = 0.5, town = 0 },
		{ name = "as a blizzard", snow = 1, town = 0 },
	}
	for _, place in places do
		local name, snow, town = place.name, place.snow, place.town
		local before = seen("Storm", 24 - STEP, snow, town)
		for tenth = 0, 239 do
			local clock = tenth * STEP
			local storm, rain = seen("Storm", clock, snow, town), seen("Rain", clock, snow, town)
			for key, value in storm do
				local at = string.format("a storm %s at %.1f h: %s %.3f", name, clock, key, value)
				assert(
					value <= rain[key] + 1e-6 or (clock > DAY_FROM and clock < DAY_TO),
					string.format("%s is lighter than the rain's %.3f", at, rain[key])
				)
				-- by day the storm is paler on purpose, but only so much (haze runs 0..10, colours 0..1)
				assert(
					value <= rain[key] + (if key == "haze" then 0.7 else 0.16),
					string.format("%s is far lighter than the rain's %.3f", at, rain[key])
				)
				-- the day's grey eases in and out: as a step the haze jumps 0.6 and the sky 0.13
				assert(
					snow > 0 or math.abs(value - before[key]) < 0.1,
					string.format("%s jumps from %.3f", at, before[key])
				)
			end
			before = storm
		end
	end
	assert(
		seen("Storm", 12, 0, 0).atmoColor > seen("Rain", 12, 0, 0).atmoColor + 0.1,
		"a day storm is the pale grey one"
	)

	-- Fog and snow are lighter than rain at every hour. Their sky is never lighter in the dark than at noon: the night
	-- floor's exposure on top of the full day colours made it half as light again.
	for _, id in { "Fog", "Snow" } do
		local noon = light(seen(id, 12, 0, 0))
		for tenth = 0, 239 do
			local now = light(seen(id, tenth * STEP, 0, 0))
			assert(now < 1.1 * noon, string.format("%s at %.1f h: sky %.2f, noon %.2f", id, tenth * STEP, now, noon))
		end
	end
end

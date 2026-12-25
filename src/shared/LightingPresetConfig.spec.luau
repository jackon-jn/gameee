--!strict
-- Headless spec for LightingPresetConfig (`lune run test`).
local LightingPresetConfig = require(script.Parent.LightingPresetConfig)

return function()
	local g = LightingPresetConfig.GOLDEN
	assert(LightingPresetConfig.HERO_CLOCK == 16.5, "hero clock")
	local from, to = LightingPresetConfig.GOLDEN_FROM, LightingPresetConfig.GOLDEN_TO
	assert(from <= 16.2 and to >= 16.8 and to < 18.5, "the golden look covers 16.2 to 16.8")
	assert(g.atmosphere.density >= 0.18 and g.atmosphere.density <= 0.36, "atmosphere density 0.18-0.36")
	local a, o = g.lighting.ambient, g.lighting.outdoor
	-- Meadow Gold (2026-12-21): warm, readable shade, never black and never washed out
	assert(a.R >= a.B and o.R >= o.B and a.R > 0.3 and a.R < 0.6 and o.R < 0.8, "shade is warm and readable")
	assert(g.atmosphere.glare >= 0 and g.atmosphere.glare <= 1, "glare in range")
	assert(g.atmosphere.haze >= 0 and g.atmosphere.haze <= 10, "haze in range")
	assert(g.lighting.brightness > 0 and g.lighting.brightness <= 6, "brightness in range")
	assert(math.abs(g.lighting.exposure) <= 1, "exposure in range")
	assert(math.abs(g.grade.contrast) <= 1 and math.abs(g.grade.saturation) <= 1, "grade in range")
	assert(g.sunRays.intensity >= 0 and g.sunRays.intensity <= 1, "rays intensity in range")
	assert(
		g.sky.cover >= 0 and g.sky.cover <= 1 and g.sky.cloudDensity >= 0 and g.sky.cloudDensity <= 1,
		"sky in range"
	)
	local shift = LightingPresetConfig.sunShift
	assert(shift(16.5).R > shift(16.5).B and shift(12).R > shift(12).B, "the sun is warm")
	assert(shift(0).B > shift(0).R and shift(24) == shift(0), "the moon is cold, with no jump at midnight")
	for hour = 0, 24, 0.5 do
		assert(math.max(shift(hour).R, shift(hour).G, shift(hour).B) < 0.25, "a tint, never a colour cast")
	end
end

--!strict
-- Headless spec for LightingPresetConfig (`lune run test`).
local LightingPresetConfig = require(script.Parent.LightingPresetConfig)

return function()
	local g = LightingPresetConfig.GOLDEN
	assert(LightingPresetConfig.HERO_CLOCK == 16.8, "hero clock")
	assert(g.atmosphere.density >= 0.18 and g.atmosphere.density <= 0.36, "atmosphere density 0.18-0.36")
	local a, o = g.lighting.ambient, g.lighting.outdoor
	assert(a.R < 0.35 and o.R < 0.45 and a.B > a.R and o.B > o.R, "shade is dark and cool")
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
end

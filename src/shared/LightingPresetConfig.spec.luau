--!strict
-- Headless spec for LightingPresetConfig (`lune run test`).
local LightingPresetConfig = require(script.Parent.LightingPresetConfig)

return function()
	local g = LightingPresetConfig.GOLDEN
	assert(LightingPresetConfig.HERO_CLOCK == 16.8, "hero clock")
	assert(g.atmosphere.density == 0.24, "atmosphere density is 0.24")
	assert(g.atmosphere.offset >= 0 and g.atmosphere.offset <= 1, "offset in range")
	assert(g.atmosphere.glare >= 0 and g.atmosphere.glare <= 1, "glare in range")
	assert(g.atmosphere.haze >= 0 and g.atmosphere.haze <= 10, "haze in range")
	assert(g.lighting.brightness > 0 and g.lighting.brightness <= 6, "brightness in range")
	assert(math.abs(g.lighting.exposure) <= 1, "exposure in range")
	assert(math.abs(g.grade.contrast) <= 1 and math.abs(g.grade.saturation) <= 1, "grade in range")
	assert(g.bloom.intensity >= 0 and g.bloom.intensity <= 1, "bloom intensity in range")
	assert(g.bloom.size > 0 and g.bloom.threshold > 0, "bloom size and threshold positive")
	assert(g.sunRays.intensity >= 0 and g.sunRays.intensity <= 1, "rays intensity in range")
	assert(g.sunRays.spread >= 0 and g.sunRays.spread <= 1, "rays spread in range")
	assert(
		g.sky.cover >= 0 and g.sky.cover <= 1 and g.sky.cloudDensity >= 0 and g.sky.cloudDensity <= 1,
		"sky in range"
	)
end

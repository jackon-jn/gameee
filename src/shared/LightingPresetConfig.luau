--!strict
-- The golden-afternoon lighting look (pure data) that Ambience blends in between 15.5 and 17.5.
local LightingPresetConfig = {}

LightingPresetConfig.HERO_CLOCK = 16.8 -- ClockTime of the full golden look (the spawn vista)

-- Dark-fantasy golden hour: a warm low sun rim-lights everything against cool slate shade, a tarnished-gold
-- mist near the ground fades to ash-blue at the horizon so distant ruins sink into it.
LightingPresetConfig.GOLDEN = {
	atmosphere = {
		density = 0.32,
		color = Color3.fromRGB(200, 176, 134), -- tarnished gold
		decay = Color3.fromRGB(112, 122, 142), -- ash-blue horizon
		glare = 0.6,
		haze = 1.8,
	},
	lighting = {
		brightness = 2.6,
		exposure = 0.05,
		ambient = Color3.fromRGB(58, 62, 76), -- dark cool slate shade
		outdoor = Color3.fromRGB(98, 100, 114), -- charcoal-blue sky fill, so the sun alone carries the warmth
	},
	grade = {
		contrast = 0.14,
		saturation = 0.04,
		tint = Color3.fromRGB(255, 226, 184),
	},
	sunRays = { intensity = 0.28 },
	sky = { cover = 0.55, cloudDensity = 0.65, cloudColor = Color3.fromRGB(236, 196, 150), motes = 22 },
}

return LightingPresetConfig

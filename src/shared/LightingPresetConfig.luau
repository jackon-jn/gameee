--!strict
-- The golden-afternoon lighting look (pure data) that Ambience blends in between 15.5 and 17.5.
local LightingPresetConfig = {}

LightingPresetConfig.HERO_CLOCK = 16.8 -- ClockTime of the full golden look (the spawn vista)

-- Warm amber sun, thin gold haze, soft blue-grey shade (Elden-style); the grade stays warm, never cold.
LightingPresetConfig.GOLDEN = {
	atmosphere = {
		density = 0.24,
		offset = 0.1,
		color = Color3.fromRGB(255, 214, 160),
		decay = Color3.fromRGB(255, 168, 96),
		glare = 0.55,
		haze = 1.1,
	},
	lighting = {
		brightness = 2.5,
		exposure = 0.05,
		ambient = Color3.fromRGB(122, 124, 140), -- soft blue-grey shadow fill
		outdoor = Color3.fromRGB(196, 160, 118),
	},
	grade = {
		brightness = 0,
		contrast = 0.1,
		saturation = 0.14,
		tint = Color3.fromRGB(255, 232, 196),
	},
	bloom = { intensity = 0.45, size = 28, threshold = 1.8 },
	sunRays = { intensity = 0.2, spread = 0.8 },
	sky = { cover = 0.55, cloudDensity = 0.65, cloudColor = Color3.fromRGB(255, 218, 172), motes = 28 },
}

return LightingPresetConfig

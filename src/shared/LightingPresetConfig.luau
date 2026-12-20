--!strict
-- The golden-afternoon lighting look (pure data) that Ambience blends in between 15.5 and 17.5.
local LightingPresetConfig = {}

LightingPresetConfig.HERO_CLOCK = 16.8 -- ClockTime of the full golden look (the spawn vista)

-- Meadow Overcast (docs/art-direction-research.md, reference look): a warm low sun rim-lights everything against
-- teal-slate shade under a warm overcast; teal-grey mist near the ground fades to a deep teal horizon, so distant
-- ruins sink into it, while the 1,000-stud landmarks still read from spawn as dark silhouettes.
LightingPresetConfig.GOLDEN = {
	atmosphere = {
		-- teal-grey aerial mist (2026-12-20): far ridges fade in layers and the landmarks stand as dark silhouettes
		density = 0.28,
		color = Color3.fromRGB(138, 146, 136),
		decay = Color3.fromRGB(58, 92, 102), -- teal valley horizon
		glare = 0.5,
		haze = 2.25,
	},
	lighting = {
		brightness = 2.6,
		exposure = 0.05,
		ambient = Color3.fromRGB(54, 64, 68), -- dark teal-slate shade
		outdoor = Color3.fromRGB(88, 100, 104), -- teal-grey sky fill, so the sun alone carries the warmth
	},
	grade = {
		contrast = 0.16,
		saturation = 0,
		tint = Color3.fromRGB(250, 230, 186),
	},
	sunRays = { intensity = 0.28 },
	-- heavy warm-grey overcast, near-closed so the blue skybox stays hidden
	sky = { cover = 0.85, cloudDensity = 0.75, cloudColor = Color3.fromRGB(200, 186, 150), motes = 22 },
}

return LightingPresetConfig

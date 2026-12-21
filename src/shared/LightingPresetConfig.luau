--!strict
-- The golden-afternoon lighting look (pure data) that Ambience blends in between 15.5 and 17.5.
local LightingPresetConfig = {}

LightingPresetConfig.HERO_CLOCK = 16.8 -- ClockTime of the full golden look (the spawn vista)

-- Meadow Gold (owner's sword-surf reference, 2026-12-21, "Mix" rule): a warm low sun over honey-cream haze that
-- fades to a pale peach horizon, warm shade instead of teal slate, and lit white cumulus over a blue sky. The hub and the
-- open land use it; lairs, far landmarks and the night keep their own dark moods (Ambience/Moods, Kingdoms).
LightingPresetConfig.GOLDEN = {
	atmosphere = {
		density = 0.22,
		color = Color3.fromRGB(242, 206, 160), -- honey-cream haze near the ground
		decay = Color3.fromRGB(240, 196, 160), -- pale peach horizon: far hills fade to cream, not terracotta
		glare = 0.9,
		haze = 1.2,
	},
	lighting = {
		brightness = 2.8,
		exposure = 0.1,
		ambient = Color3.fromRGB(110, 92, 80), -- warm shade: grass under trees stays green-gold, never black
		outdoor = Color3.fromRGB(170, 140, 112),
	},
	grade = {
		contrast = 0.1,
		saturation = 0.24, -- on top of VisualDirection.GRADE_SATURATION (-0.12): lush, not neon
		tint = Color3.fromRGB(255, 232, 196),
	},
	sunRays = { intensity = 0.3 },
	-- broken, sun-lit cumulus: the blue sky shows between them
	sky = { cover = 0.5, cloudDensity = 0.55, cloudColor = Color3.fromRGB(255, 222, 186), motes = 26 },
}
return LightingPresetConfig

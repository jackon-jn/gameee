--!strict
-- The golden-afternoon lighting look (pure data) that Ambience blends in for the golden afternoon.
local LightingPresetConfig = {}

LightingPresetConfig.HERO_CLOCK = 16.5 -- the middle of the golden hour: the sun stands about 22 degrees over the west road
LightingPresetConfig.GOLDEN_FROM = 16.2 -- the full golden look holds between these two ClockTimes
LightingPresetConfig.GOLDEN_TO = 17.2

-- Meadow Gold (owner's sword-surf reference, 2026-12-21, "Mix" rule): a warm low sun over honey-cream haze that
-- fades to a peach horizon, beige shade with a breath of lilac, and big lit cream cumulus over a blue sky. The hub and the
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
		ambient = Color3.fromRGB(122, 106, 112), -- beige to lilac shade: soft and open, never black or muddy
		outdoor = Color3.fromRGB(176, 152, 146),
	},
	grade = {
		contrast = 0.1,
		saturation = 0.28, -- on top of VisualDirection.GRADE_SATURATION (-0.12): 0.16 on screen, lush, not neon
		tint = Color3.fromRGB(255, 240, 216),
	},
	sunRays = { intensity = 0.3 },
	-- thick, puffy, sun-lit cumulus in ivory; the blue sky still shows between them
	sky = { cover = 0.6, cloudDensity = 0.72, cloudColor = Color3.fromRGB(255, 236, 218), motes = 26 },
}
return LightingPresetConfig

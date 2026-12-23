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
		ambient = Color3.fromRGB(116, 105, 114), -- beige-lilac shade, a step cooler than the sun: soft, never black or muddy
		outdoor = Color3.fromRGB(166, 151, 160),
	},
	grade = {
		contrast = 0.1,
		saturation = 0.28, -- on top of VisualDirection.GRADE_SATURATION (-0.12): 0.16 on screen, lush, not neon
		tint = Color3.fromRGB(255, 240, 216),
	},
	sunRays = { intensity = 0.2 },
	-- thick, puffy, sun-lit cumulus in ivory; the blue sky still shows between them
	sky = { cover = 0.6, cloudDensity = 0.72, cloudColor = Color3.fromRGB(255, 236, 218), motes = 26 },
}

-- Lighting.ColorShift_Top by ClockTime: colour added to what the sun or moon lights, so the key light is warm while the
-- shade keeps the sky's cool fill. Ambience fades it out in rain, indoors and under ground.
LightingPresetConfig.SUN = {
	{ t = 0, shift = Color3.fromRGB(0, 5, 16) }, -- cold moonlight
	{ t = 5.2, shift = Color3.fromRGB(0, 5, 16) },
	{ t = 6.6, shift = Color3.fromRGB(40, 20, 8) }, -- sunrise
	{ t = 9, shift = Color3.fromRGB(20, 13, 3) },
	{ t = 15, shift = Color3.fromRGB(20, 13, 3) },
	{ t = 16.5, shift = Color3.fromRGB(42, 23, 5) }, -- golden hour
	{ t = 18, shift = Color3.fromRGB(46, 18, 8) },
	{ t = 19.2, shift = Color3.fromRGB(0, 5, 16) },
	{ t = 24, shift = Color3.fromRGB(0, 5, 16) },
}

function LightingPresetConfig.sunShift(clock: number): Color3
	local keys = LightingPresetConfig.SUN
	for i = 2, #keys do
		if clock <= keys[i].t then
			local a, b = keys[i - 1], keys[i]
			return a.shift:Lerp(b.shift, math.clamp((clock - a.t) / (b.t - a.t), 0, 1))
		end
	end
	return keys[#keys].shift
end

return LightingPresetConfig

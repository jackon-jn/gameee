--!strict
-- Lighting looks as pure data: the golden afternoon, and the royal capital's noon, night and rain. Ambience blends them in.
local VisualDirection = require(script.Parent.VisualDirection)

local LightingPresetConfig = {}

LightingPresetConfig.HERO_CLOCK = 16.5 -- the middle of the golden hour: the sun stands about 22 degrees over the west road
LightingPresetConfig.GOLDEN_FROM = 16.2 -- the full golden look holds between these two ClockTimes
LightingPresetConfig.GOLDEN_TO = 17.2

-- Meadow Gold (owner's sword-surf reference, 2026-12-21, "Mix" rule): a warm low sun over honey-cream haze that
-- fades to a peach horizon, cool violet-blue shade against it, and big lit cream cumulus over a blue sky. The hub and the
-- open land use it; lairs, far landmarks and the night keep their own dark moods (Ambience/Moods, Kingdoms).
LightingPresetConfig.GOLDEN = {
	atmosphere = {
		density = 0.28,
		color = Color3.fromRGB(228, 188, 160), -- pale peach: on screen it lands a step redder
		decay = Color3.fromRGB(230, 192, 160), -- peach horizon, soft on the sea's edge
		glare = 0.3,
		haze = 2,
	},
	lighting = {
		brightness = 2.8,
		exposure = 0.1,
		-- violet-blue shade, as light as the beige it replaced (2026-12-27); the warm tint below takes part of the blue back
		ambient = Color3.fromRGB(100, 104, 134),
		outdoor = Color3.fromRGB(146, 150, 188),
	},
	grade = {
		contrast = 0.1,
		saturation = 0.28, -- on top of VisualDirection.GRADE_SATURATION (-0.12): 0.16 on screen, lush, not neon
		tint = Color3.fromRGB(255, 240, 216),
	},
	sunRays = { intensity = 0.2 },
	-- warm cloud over two thirds of the sky; the blue between is what the warm light plays against
	sky = { cover = 0.65, cloudDensity = 0.55, cloudColor = Color3.fromRGB(235, 238, 235), motes = 26 },
}

-- The royal capital's own looks (keys of Ambience/Palettes.Look), blended over the world's by Moods.capital. Dawn, the
-- golden hour and dusk stay the world's. Noon: blue sky, round white clouds, far towers fading to pale violet. Night: blue
-- shade the orange lanterns stand out against, clear enough to see the next street. Rain: soft grey-blue, still readable.
LightingPresetConfig.CAPITAL = {
	day = {
		brightness = 2.8,
		exposure = 0.05,
		density = 0.2,
		haze = 1,
		saturation = 0.24,
		cover = 0.5,
		cloudDensity = 0.8,
		cloudColor = Color3.fromRGB(255, 255, 255),
		atmoColor = Color3.fromRGB(214, 212, 232),
		decay = Color3.fromRGB(178, 182, 222),
		tint = Color3.fromRGB(255, 250, 240),
	},
	night = {
		brightness = 0.9,
		exposure = 0.3,
		density = 0.34,
		haze = 2,
		saturation = -0.05,
		cover = 0.6,
		cloudColor = Color3.fromRGB(58, 68, 98),
		atmoColor = Color3.fromRGB(58, 70, 104),
		decay = Color3.fromRGB(42, 52, 84),
		tint = Color3.fromRGB(216, 224, 246),
		ambient = Color3.fromRGB(112, 122, 158), -- a step under the open land's night, so the lanterns stand out
		outdoor = Color3.fromRGB(100, 114, 156),
	},
	rain = { -- noon only, on top of Palettes.OVERLAYS.Rain (the rain everywhere else and at every other hour)
		brightness = 1.2,
		exposure = 0.15,
		density = 0.38,
		haze = 2.4,
		saturation = -0.05,
		cover = 0.9,
		cloudColor = Color3.fromRGB(140, 148, 166),
		atmoColor = Color3.fromRGB(150, 162, 186),
		decay = Color3.fromRGB(120, 132, 160),
		tint = Color3.fromRGB(228, 235, 248),
		ambient = Color3.fromRGB(104, 114, 134),
		outdoor = Color3.fromRGB(124, 136, 158),
	},
	-- Wet dusk (lantern towns, about 17.8 to 19): colder and bluer than the day's rain, so the warm amber lamps
	-- are the brightest thing on the street. The lamps themselves are not touched.
	dusk = {
		brightness = 0.9,
		exposure = 0.35,
		density = 0.39, -- the spec's limit is 0.4: the next street stays readable
		haze = 2.6,
		saturation = -0.08,
		contrast = 0.1,
		cover = 0.95,
		cloudColor = Color3.fromRGB(96, 106, 128),
		atmoColor = Color3.fromRGB(112, 126, 154),
		decay = Color3.fromRGB(78, 90, 116),
		tint = Color3.fromRGB(216, 226, 248),
		ambient = Color3.fromRGB(96, 108, 134),
		outdoor = Color3.fromRGB(128, 142, 172),
	},
}

-- A thunderstorm over a lantern town at night, on top of CAPITAL.night: a step darker sky, haze and light. The lamps, the
-- ambient floor and the exposure stay the rainy night's, so the street stays readable between the bolts.
LightingPresetConfig.STORM_TOWN_NIGHT = {
	brightness = 0.75,
	cloudColor = Color3.fromRGB(48, 57, 82),
	atmoColor = Color3.fromRGB(49, 59, 88),
	decay = Color3.fromRGB(35, 44, 71),
	tint = Color3.fromRGB(205, 213, 234),
}

-- 0 in the bright day (7.2 to 16.2), 1 from the end of the golden hour through the night to 6.2: how far a storm has given
-- up its pale day grey for the rain's look. It is full before the night floor lifts anything and until that lift is gone:
-- the lift on top of the pale grey made a storm at dusk lighter than the rain. The ramps take 7 real minutes in the evening
-- and 20 seconds in the morning.
function LightingPresetConfig.stormShare(clock: number): number
	return math.clamp(math.max(clock - LightingPresetConfig.GOLDEN_FROM, 7.2 - clock), 0, 1)
end

-- How much of a town's own look the weather leaves. Fog, snow and starfall (`other`) and a storm by day look the same in
-- town as outside. Outside the bright day a storm keeps the town's look: the open land's lifted wet night is lighter than
-- the lantern night, so a storm that dropped the town's look came out lighter than its rain.
function LightingPresetConfig.townCalm(clock: number, storm: number, other: number): number
	return math.max(0, 1 - storm * (1 - LightingPresetConfig.stormShare(clock)) - other)
end

-- Eclipse (client look only; Ambience eases to it while workspace attribute `Eclipse` is up): a deep red sky, a black sun
-- ringed in thin red, orange-red light on the ground. Measured from the reference clip: sky about (82, 0, 3), grass in the
-- light about (120, 44, 9). Values are final (the base grade is not added on top), and weather cannot grey it out.
LightingPresetConfig.ECLIPSE = {
	ambient = Color3.fromRGB(105, 42, 30),
	outdoor = Color3.fromRGB(150, 62, 40),
	brightness = 1.1,
	exposure = 0,
	density = 0.36,
	haze = 2.2,
	atmoColor = VisualDirection.ECLIPSE_HAZE,
	decay = VisualDirection.ECLIPSE_DECAY,
	glare = 0,
	tint = Color3.fromRGB(255, 130, 115),
	saturation = 0.12,
	contrast = 0.12,
	cover = 1, -- the whole sky red: the default skybox is blue
	cloudDensity = 0.75,
	cloudColor = Color3.fromRGB(60, 2, 4),
	rays = 0,
	motes = 0,
	bloom = 0.4,
}
LightingPresetConfig.ECLIPSE_SUN_SHIFT = Color3.fromRGB(48, 14, 4) -- Lighting.ColorShift_Top: a small warm red
LightingPresetConfig.ECLIPSE_SECONDS = 4 -- the ease in and out

-- With the sun down the eclipse's own numbers go black-red, and wardens are fought in it: a red floor of its own,
-- only while nightFloorShare holds, so a daytime eclipse keeps the measured look.
LightingPresetConfig.ECLIPSE_NIGHT_FLOOR = Color3.fromRGB(225, 140, 125)
LightingPresetConfig.ECLIPSE_NIGHT_EXPOSURE = 1

-- 0 before 17.0, 1 from 17.8 to 19.0, 0 again by 20.0 (smooth): how much of the rainy dusk look shows. No dawn twin.
function LightingPresetConfig.duskShare(clock: number): number
	local s = math.clamp(math.min((clock - 17) / 0.8, 20 - clock), 0, 1)
	return s * s * (3 - 2 * s)
end

-- A clear dusk and night never fall under this blue: the sun is down by 18:00 while the night look only arrives at 19.5,
-- so the hours between had the least light of the day and the ground went black under a bright sky.
LightingPresetConfig.NIGHT_FLOOR = Color3.fromRGB(100, 114, 150) -- Ambient / OutdoorAmbient; the lantern towns' own night
LightingPresetConfig.NIGHT_EXPOSURE = 0.3 -- Lighting.ExposureCompensation is never under this

-- 0 by day, 1 from 18.0 to 5.5: how much of the night floor holds.
function LightingPresetConfig.nightFloorShare(clock: number): number
	if clock >= 12 then
		return math.clamp((clock - 17.2) / 0.8, 0, 1)
	end
	return math.clamp((6.2 - clock) / 0.7, 0, 1)
end

-- Dusk needs more than night: the low sun leaves slopes in shadow while the night sky is not up yet.
LightingPresetConfig.DUSK_FLOOR = Color3.fromRGB(150, 160, 188)
LightingPresetConfig.DUSK_EXPOSURE = 0.6

-- Rain, storm and fog darken the look itself, so their night needs a higher, greyer floor than a clear one, from
-- 18.0 through the night (90,100,118 with no exposure left the hill nearly black).
LightingPresetConfig.WET_NIGHT_FLOOR = Color3.fromRGB(145, 155, 180)
LightingPresetConfig.WET_NIGHT_EXPOSURE = 0.6
LightingPresetConfig.STORM_NIGHT_EXPOSURE = 0.5 -- from dusk to dawn a thunderstorm is the darkest weather

-- 0 by day, 1 from 18.1 to 19.5, 0 again from 20.0: how much the night floor is raised to the dusk one.
function LightingPresetConfig.duskFloorShare(clock: number): number
	return math.clamp(math.min((clock - 17.6) / 0.5, (20 - clock) / 0.5), 0, 1)
end

-- The floor under Ambient / OutdoorAmbient and the least exposure for a night or dusk in the open. `wet` is how much
-- rain, storm or fog shows, `town` how much of the lantern town's own look is mixed in: its night, rain and dusk looks
-- are tuned on their own, so the dusk and wet lifts fade out there and only the plain night floor stays under them.
-- `storm` is how much of `wet` is a storm.
function LightingPresetConfig.nightFloor(clock: number, wet: number, town: number, storm: number): (Color3, number)
	local dusk = LightingPresetConfig.duskFloorShare(clock) * (1 - town)
	local rain = wet * (1 - town)
	local colour = LightingPresetConfig.NIGHT_FLOOR
		:Lerp(LightingPresetConfig.DUSK_FLOOR, dusk)
		:Lerp(LightingPresetConfig.WET_NIGHT_FLOOR, rain)
	local exposure = LightingPresetConfig.NIGHT_EXPOSURE
		+ (LightingPresetConfig.DUSK_EXPOSURE - LightingPresetConfig.NIGHT_EXPOSURE) * dusk
	local wetExposure = LightingPresetConfig.WET_NIGHT_EXPOSURE
		+ (LightingPresetConfig.STORM_NIGHT_EXPOSURE - LightingPresetConfig.WET_NIGHT_EXPOSURE) * storm
	return colour, exposure + (wetExposure - exposure) * rain
end

-- Zones (WorldLayout.ZONES ids) that get the capital's lantern-lit night instead of the horror night outside.
LightingPresetConfig.LANTERN_TOWNS =
	{ Hub = true, Millbrook = true, Riverbend = true, Pinehollow = true, Ashford = true }

-- 1 at noon (9.5 to 15.2), 0 from the golden hour through the night to sunrise: how much of a noon-only look shows.
function LightingPresetConfig.noonShare(clock: number): number
	return math.clamp(math.min((clock - 7.5) / 2, LightingPresetConfig.GOLDEN_FROM - clock), 0, 1)
end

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

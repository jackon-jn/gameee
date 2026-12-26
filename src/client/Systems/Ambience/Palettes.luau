--!strict
-- Lighting looks by ClockTime and weather overlays (visual-only numbers) for the Ambience system.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LightingPresetConfig = require(ReplicatedStorage.Shared.LightingPresetConfig)

local Palettes = {}

export type Look = {
	ambient: Color3,
	outdoor: Color3,
	brightness: number,
	exposure: number,
	density: number,
	haze: number,
	atmoColor: Color3,
	decay: Color3,
	glare: number,
	tint: Color3,
	saturation: number,
	contrast: number,
	cover: number,
	cloudDensity: number,
	cloudColor: Color3,
	rays: number, -- SunRays intensity: strong only at golden hour
	motes: number, -- dust motes per second around the camera
	bloom: number, -- BloomEffect intensity
}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local G = LightingPresetConfig.GOLDEN
local GOLDEN: Look = {
	ambient = G.lighting.ambient,
	outdoor = G.lighting.outdoor,
	brightness = G.lighting.brightness,
	exposure = G.lighting.exposure,
	density = G.atmosphere.density,
	haze = G.atmosphere.haze,
	atmoColor = G.atmosphere.color,
	decay = G.atmosphere.decay,
	glare = G.atmosphere.glare,
	tint = G.grade.tint,
	saturation = G.grade.saturation,
	contrast = G.grade.contrast,
	cover = G.sky.cover,
	cloudDensity = G.sky.cloudDensity,
	cloudColor = G.sky.cloudColor,
	rays = G.sunRays.intensity,
	motes = G.sky.motes,
	bloom = 0.35,
}

-- A clear warm day (2026-12-21): cream haze near, a soft blue horizon, white cumulus with blue sky between, cool
-- shade under a warm sun (LightingPresetConfig.SUN). The golden afternoon above grows out of it.
local DAY: Look = {
	ambient = c(98, 99, 104),
	outdoor = c(140, 142, 146),
	brightness = 2.6,
	exposure = 0.05,
	density = 0.22,
	haze = 1.3,
	atmoColor = c(163, 188, 193), -- the horizon; the sky above reads a deeper blue
	decay = c(60, 150, 190),
	glare = 0.3,
	tint = c(255, 246, 228),
	saturation = 0.18,
	contrast = 0.1,
	cover = 0.58,
	cloudDensity = 0.7,
	cloudColor = c(255, 252, 244),
	rays = 0.12,
	motes = 10,
	bloom = 0.35,
}

-- A blue night you can still read: grey-blue haze thickens the distance, while a raised neutral
-- ambient keeps the player's own character readable up close.
local NIGHT: Look = {
	ambient = c(128, 140, 178),
	outdoor = c(112, 128, 172),
	brightness = 0.9,
	exposure = 0.45,
	density = 0.24, -- thin, so far towers stay dark shapes in front of the sky
	haze = 1.6,
	atmoColor = c(125, 150, 205),
	decay = c(95, 115, 175),
	glare = 0,
	tint = c(205, 214, 235),
	saturation = -0.08,
	contrast = 0.05,
	cover = 0.7,
	cloudDensity = 0.7,
	cloudColor = c(110, 126, 170),
	rays = 0,
	motes = 0,
	bloom = 0.45,
}

local KEYS: { { t: number, look: Look } } = {
	{ t = 4.5, look = NIGHT },
	{
		t = 5,
		look = {
			ambient = c(80, 85, 122),
			outdoor = c(95, 100, 142),
			brightness = 1,
			exposure = 0.2,
			density = 0.2,
			haze = 1.2,
			atmoColor = c(130, 120, 152),
			decay = c(90, 70, 100),
			glare = 0,
			tint = c(225, 215, 255),
			saturation = 0,
			contrast = 0.05,
			cover = 0.5,
			cloudDensity = 0.55,
			cloudColor = c(150, 130, 162),
			rays = 0.04,
			motes = 0,
			bloom = 0.35,
		},
	},
	{
		t = 6,
		look = {
			ambient = c(100, 88, 98),
			outdoor = c(150, 116, 112),
			brightness = 2,
			exposure = 0,
			density = 0.2,
			haze = 1.2,
			atmoColor = c(255, 190, 150),
			decay = c(255, 140, 100),
			glare = 0.4,
			tint = c(255, 230, 210),
			saturation = 0.1,
			contrast = 0.08,
			cover = 0.55,
			cloudDensity = 0.6,
			cloudColor = c(255, 190, 160),
			rays = 0.2,
			motes = 24,
			bloom = 0.35,
		},
	},
	{
		-- golden morning: warm haze, sun shafts and floating motes
		t = 7.5,
		look = {
			ambient = c(92, 88, 92),
			outdoor = c(150, 132, 114),
			brightness = 2.3,
			exposure = 0,
			density = 0.26,
			haze = 2,
			atmoColor = c(232, 206, 168),
			decay = c(200, 172, 150),
			glare = 0.35,
			tint = c(255, 238, 214),
			saturation = 0.14,
			contrast = 0.1,
			cover = 0.55,
			cloudDensity = 0.65,
			cloudColor = c(255, 228, 198),
			rays = 0.15,
			motes = 20,
			bloom = 0.35,
		},
	},
	{ t = 9.5, look = DAY },
	{ t = 15.2, look = DAY },
	-- the long golden afternoon
	{ t = LightingPresetConfig.GOLDEN_FROM, look = GOLDEN },
	{ t = LightingPresetConfig.GOLDEN_TO, look = GOLDEN },
	{
		t = 18.5,
		look = {
			ambient = c(80, 68, 94),
			outdoor = c(128, 92, 102),
			brightness = 1.4,
			exposure = 0.1,
			density = 0.2,
			haze = 1.2,
			atmoColor = c(220, 140, 140),
			decay = c(150, 80, 110),
			glare = 0.3,
			tint = c(245, 215, 225),
			saturation = 0.1,
			contrast = 0.08,
			cover = 0.55,
			cloudDensity = 0.6,
			cloudColor = c(220, 150, 150),
			rays = 0.1,
			motes = 10,
			bloom = 0.35,
		},
	},
	{ t = 19.5, look = NIGHT },
}

-- Weather overlays: the values a weather is aimed at by day; unset fields keep the time of day's. At night the weather
-- only darkens and thickens what the night already has. `Rain` here is the rain everywhere; in the royal capital at noon
-- LightingPresetConfig.CAPITAL.rain is blended on top (Moods.capital), so there its lighter grey wins.
export type Overlay = { [string]: any } -- keys are fields of Look (checked below)

Palettes.OVERLAYS = {
	Rain = { -- the rainy dusk
		ambient = c(78, 88, 112),
		outdoor = c(92, 104, 134),
		brightness = 0.9,
		exposure = 0.1,
		density = 0.39,
		haze = 2.6,
		atmoColor = c(112, 126, 154),
		decay = c(78, 90, 116),
		glare = 0,
		tint = c(216, 226, 248),
		saturation = -0.08,
		cover = 0.95,
		cloudDensity = 0.8,
		cloudColor = c(96, 106, 128),
		bloom = 0.45,
		rays = 0,
		motes = 0,
	},
	Storm = {
		ambient = c(100, 108, 126),
		outdoor = c(118, 126, 146),
		brightness = 0.9,
		exposure = 0.1,
		density = 0.3,
		haze = 2,
		atmoColor = c(150, 158, 170),
		decay = c(120, 128, 142),
		glare = 0,
		tint = c(214, 222, 238),
		saturation = -0.15,
		cover = 1,
		cloudDensity = 0.9,
		cloudColor = c(122, 128, 140),
		bloom = 0.35,
		rays = 0,
		motes = 0,
	},
	Snow = { -- on top of Rain or Storm where they fall as snow (WeatherConfig.snowShare)
		ambient = c(128, 136, 150),
		outdoor = c(150, 160, 176),
		brightness = 2,
		exposure = 0,
		density = 0.34,
		haze = 2,
		atmoColor = c(206, 216, 228),
		decay = c(176, 188, 206),
		glare = 0,
		tint = c(244, 248, 255),
		saturation = -0.05,
		cover = 0.88,
		cloudDensity = 0.8,
		cloudColor = c(226, 232, 242),
		bloom = 0.25,
		rays = 0,
		motes = 0,
	},
	Fog = { -- thin cloud, so the sky takes the haze's colour and far landmarks melt into it
		ambient = c(112, 116, 120),
		outdoor = c(142, 146, 150),
		brightness = 1.8,
		exposure = 0.05,
		density = 0.5,
		haze = 6,
		atmoColor = c(196, 202, 206),
		decay = c(170, 176, 182),
		glare = 0,
		tint = c(246, 248, 250),
		saturation = -0.1,
		cover = 0.5,
		cloudDensity = 0.3,
		cloudColor = c(200, 204, 208),
		bloom = 0.3,
		rays = 0,
		motes = 0,
	},
	Starfall = {
		cover = 0.15,
		cloudDensity = 0.3,
		saturation = 0.1,
		tint = c(232, 220, 255), -- the violet is in the light and the air; a strong tint filters the whole screen
		ambient = c(140, 128, 190),
		outdoor = c(138, 124, 190),
		atmoColor = c(160, 140, 215),
		decay = c(125, 105, 185),
		cloudColor = c(160, 140, 210),
	},
} :: { [string]: Overlay }

for id, overlay in Palettes.OVERLAYS do
	for key in overlay do
		assert((DAY :: any)[key] ~= nil, `Palettes.OVERLAYS.{id}.{key} is not a field of Look`)
	end
end

local function lerpValue(a: any, b: any, alpha: number): any
	if type(a) == "number" then
		return a + (b - a) * alpha
	end
	return (a :: Color3):Lerp(b, alpha)
end

function Palettes.lerp(a: Look, b: Look, alpha: number): Look
	local out: { [string]: any } = {}
	local from: { [string]: any } = a :: any
	local to: { [string]: any } = b :: any
	for key, value in from do
		out[key] = lerpValue(value, to[key], alpha)
	end
	return out :: any
end

-- The look at a ClockTime (0 to 24). Outside the first and last key it is the night look. Always a new table:
-- the caller adds to it in place.
function Palettes.at(clockTime: number): Look
	local first, last = KEYS[1], KEYS[#KEYS]
	if clockTime <= first.t or clockTime >= last.t then
		return table.clone(NIGHT)
	end
	for i = 2, #KEYS do
		local upper = KEYS[i]
		if clockTime <= upper.t then
			local lower = KEYS[i - 1]
			return Palettes.lerp(lower.look, upper.look, (clockTime - lower.t) / (upper.t - lower.t))
		end
	end
	return table.clone(NIGHT)
end

-- The look `look` becomes under full `overlay`; `night` is Moods.nightAt. `atNight` stands in for `overlay` in the dark.
function Palettes.overlayTarget(look: Look, overlay: Overlay, night: number, atNight: Overlay?): Look
	local out: any = table.clone(look)
	for key, value in overlay do
		local now = out[key]
		local dark = (atNight or overlay)[key]
		if key == "brightness" then
			dark = math.min(dark, now)
		elseif key == "density" or key == "haze" then
			dark = math.max(dark, now)
		elseif typeof(value) == "Color3" then
			dark = Color3.new(math.min(dark.R, now.R), math.min(dark.G, now.G), math.min(dark.B, now.B))
		end
		out[key] = lerpValue(value, dark, night)
	end
	return out :: Look
end

return Palettes

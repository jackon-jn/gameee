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
}

-- Horror night: dense grey-blue fog closes the view to a short distance, while a raised neutral
-- ambient keeps the player's own character readable up close.
local NIGHT: Look = {
	ambient = c(92, 98, 112),
	outdoor = c(84, 92, 108),
	brightness = 0.6,
	exposure = 0.35,
	density = 0.68, -- 0.85 / 1.25: about 1.25x the original view distance
	haze = 6,
	atmoColor = c(48, 53, 62),
	decay = c(40, 44, 54),
	glare = 0,
	tint = c(200, 210, 228),
	saturation = -0.4,
	contrast = 0.1,
	cover = 0.85,
	cloudDensity = 0.7,
	cloudColor = c(40, 44, 52),
	rays = 0,
	motes = 0,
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
		},
	},
	{
		-- golden morning over cool shade: warm haze, sun shafts and floating motes
		t = 7.5,
		look = {
			ambient = c(92, 88, 92),
			outdoor = c(150, 132, 114),
			brightness = 2.3,
			exposure = 0,
			density = 0.26,
			haze = 2,
			atmoColor = c(210, 192, 160),
			decay = c(150, 140, 130),
			glare = 0.35,
			tint = c(255, 238, 214),
			saturation = 0.06,
			contrast = 0.1,
			cover = 0.55,
			cloudDensity = 0.65,
			cloudColor = c(255, 228, 198),
			rays = 0.15,
			motes = 20,
		},
	},
	{
		t = 9.5,
		look = {
			-- a grey-gold day under pale mist: shade stays cool slate, the sun stays warm; teal-grey aerial mist all
			-- day (2026-12-20), so ridges fade in layers; near-closed cover keeps the blue skybox hidden
			ambient = c(84, 86, 98),
			outdoor = c(126, 124, 130),
			brightness = 2.4,
			exposure = 0,
			density = 0.26,
			haze = 2,
			atmoColor = c(160, 164, 152),
			decay = c(96, 112, 120),
			glare = 0.25,
			tint = c(252, 244, 230),
			saturation = 0,
			contrast = 0.12,
			cover = 0.84,
			cloudDensity = 0.75,
			cloudColor = c(236, 232, 222),
			rays = 0.1,
			motes = 6,
		},
	},
	{
		t = 15.5,
		look = {
			-- a grey-gold day under pale mist: shade stays cool slate, the sun stays warm; teal-grey aerial mist all
			-- day (2026-12-20), so ridges fade in layers; near-closed cover keeps the blue skybox hidden
			ambient = c(84, 86, 98),
			outdoor = c(126, 124, 130),
			brightness = 2.4,
			exposure = 0,
			density = 0.26,
			haze = 2,
			atmoColor = c(160, 164, 152),
			decay = c(96, 112, 120),
			glare = 0.25,
			tint = c(252, 244, 230),
			saturation = 0,
			contrast = 0.12,
			cover = 0.84,
			cloudDensity = 0.75,
			cloudColor = c(236, 232, 222),
			rays = 0.1,
			motes = 6,
		},
	},
	-- the long golden afternoon: full from the hero clock, held to 17.5
	{ t = LightingPresetConfig.HERO_CLOCK, look = GOLDEN },
	{ t = 17.5, look = GOLDEN },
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
		},
	},
	{ t = 19.5, look = NIGHT },
}

-- Weather overlays: absolute targets for some fields, multipliers or additions for others, and a
-- tint mixed into every colour. Unset fields keep the time-of-day value.
export type Overlay = {
	cover: number?,
	cloudDensity: number?,
	density: number?,
	haze: number?,
	brightness: number, -- multiplier
	exposure: number, -- added
	saturation: number, -- added
	tint: Color3,
	tintAmount: number,
	cloudDark: number, -- multiplier on cloud colour
}

Palettes.OVERLAYS = {
	Rain = {
		cover = 0.85,
		cloudDensity = 0.8,
		density = 0.42,
		haze = 3,
		brightness = 0.6,
		exposure = -0.1,
		saturation = -0.25,
		tint = c(150, 165, 185),
		tintAmount = 0.35,
		cloudDark = 0.55,
	},
	Storm = {
		cover = 0.95,
		cloudDensity = 0.9,
		density = 0.45,
		haze = 4,
		brightness = 0.3,
		exposure = -0.3,
		saturation = -0.35,
		tint = c(110, 120, 145),
		tintAmount = 0.45,
		cloudDark = 0.35,
	},
	Fog = {
		cover = 0.9, -- above the clear-day 0.84, so fog never thins the sky
		cloudDensity = 0.8,
		density = 0.6,
		haze = 3,
		brightness = 0.7,
		exposure = 0,
		saturation = -0.2,
		tint = c(200, 205, 210),
		tintAmount = 0.4,
		cloudDark = 0.8,
	},
	Starfall = {
		cover = 0.15,
		cloudDensity = 0.3,
		brightness = 0.9,
		exposure = 0.1,
		saturation = 0.1,
		tint = c(190, 150, 255),
		tintAmount = 0.35,
		cloudDark = 1,
	},
} :: { [string]: Overlay }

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

-- The look `look` becomes under full `overlay`.
function Palettes.overlayTarget(look: Look, overlay: Overlay): Look
	local mix = overlay.tintAmount
	local tint = overlay.tint
	return {
		ambient = look.ambient:Lerp(tint, mix),
		outdoor = look.outdoor:Lerp(tint, mix),
		brightness = look.brightness * overlay.brightness,
		exposure = look.exposure + overlay.exposure,
		density = overlay.density or look.density,
		haze = overlay.haze or look.haze,
		atmoColor = look.atmoColor:Lerp(tint, mix),
		decay = look.decay:Lerp(tint, mix * 0.5),
		glare = look.glare * (1 - mix),
		tint = look.tint:Lerp(tint, mix * 0.5),
		saturation = look.saturation + overlay.saturation,
		contrast = look.contrast,
		cover = overlay.cover or look.cover,
		cloudDensity = overlay.cloudDensity or look.cloudDensity,
		cloudColor = look.cloudColor:Lerp(tint, mix):Lerp(Color3.new(0, 0, 0), 1 - overlay.cloudDark),
		rays = look.rays * overlay.brightness * (1 - mix),
		motes = look.motes * math.max(0, 1 - mix * 2),
	}
end

return Palettes

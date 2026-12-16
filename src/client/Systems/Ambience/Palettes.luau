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

local NIGHT: Look = {
	ambient = c(52, 68, 118),
	outdoor = c(62, 84, 140),
	brightness = 0.8,
	exposure = 0.4,
	density = 0.26,
	haze = 1.2,
	atmoColor = c(60, 78, 125),
	decay = c(25, 35, 70),
	glare = 0,
	tint = c(190, 205, 255),
	saturation = -0.15,
	contrast = 0.05,
	cover = 0.45,
	cloudDensity = 0.5,
	cloudColor = c(70, 82, 115),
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
			density = 0.3,
			haze = 1.5,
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
			ambient = c(120, 105, 112),
			outdoor = c(170, 130, 122),
			brightness = 2,
			exposure = 0,
			density = 0.3,
			haze = 1.5,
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
		-- the join look (WorldClock starts at 7.5): golden 1800s morning, warm haze, sun shafts and floating motes
		t = 7.5,
		look = {
			ambient = c(135, 122, 112),
			outdoor = c(185, 162, 138),
			brightness = 2.2,
			exposure = 0,
			density = 0.28,
			haze = 1.6,
			atmoColor = c(220, 210, 190),
			decay = c(205, 165, 115),
			glare = 0.35,
			tint = c(255, 241, 222),
			saturation = 0.08,
			contrast = 0.07,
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
			-- a warm 1800s day, not a cool modern one: the golden join look softens but never turns blue
			ambient = c(132, 126, 124),
			outdoor = c(172, 164, 156),
			brightness = 2.3,
			exposure = 0,
			density = 0.24, -- thin enough that the Citadel reads clearly from the spawn
			haze = 1,
			atmoColor = c(215, 208, 192),
			decay = c(175, 150, 120),
			glare = 0.2,
			tint = c(255, 248, 236),
			saturation = 0.04,
			contrast = 0.05,
			cover = 0.6,
			cloudDensity = 0.7,
			cloudColor = c(255, 246, 232),
			rays = 0.05,
			motes = 6,
		},
	},
	{
		t = 15.5,
		look = {
			-- a warm 1800s day, not a cool modern one: the golden join look softens but never turns blue
			ambient = c(132, 126, 124),
			outdoor = c(172, 164, 156),
			brightness = 2.3,
			exposure = 0,
			density = 0.24, -- thin enough that the Citadel reads clearly from the spawn
			haze = 1,
			atmoColor = c(215, 208, 192),
			decay = c(175, 150, 120),
			glare = 0.2,
			tint = c(255, 248, 236),
			saturation = 0.04,
			contrast = 0.05,
			cover = 0.6,
			cloudDensity = 0.7,
			cloudColor = c(255, 246, 232),
			rays = 0.05,
			motes = 6,
		},
	},
	-- the long golden afternoon: full from the hero clock, held to 17.5
	{ t = LightingPresetConfig.HERO_CLOCK, look = GOLDEN },
	{ t = 17.5, look = GOLDEN },
	{
		t = 18.5,
		look = {
			ambient = c(95, 80, 110),
			outdoor = c(150, 100, 110),
			brightness = 1.4,
			exposure = 0.1,
			density = 0.3,
			haze = 1.5,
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
		cover = 0.7,
		cloudDensity = 0.6,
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

-- The look at a ClockTime (0 to 24). Outside the first and last key it is the night look.
function Palettes.at(clockTime: number): Look
	local first, last = KEYS[1], KEYS[#KEYS]
	if clockTime <= first.t or clockTime >= last.t then
		return NIGHT
	end
	for i = 2, #KEYS do
		local upper = KEYS[i]
		if clockTime <= upper.t then
			local lower = KEYS[i - 1]
			return Palettes.lerp(lower.look, upper.look, (clockTime - lower.t) / (upper.t - lower.t))
		end
	end
	return NIGHT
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

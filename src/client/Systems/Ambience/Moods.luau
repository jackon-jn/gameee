--!strict
-- Region moods for Ambience: each zone id tints the current look (colour, haze, saturation) toward a regional mood.
-- Zone ids come from WorldLayout.ZONES; the mood is a blend target, so the day cycle still shows through.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local Palettes = require(script.Parent.Palettes)

export type Mood = { weight: number, look: { [string]: any } }

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local Moods = {}

Moods.BASE_SATURATION = VisualDirection.GRADE_SATURATION -- muted golden hour (numbers in VisualDirection)
Moods.BASE_HAZE = 0.25 -- extra haze everywhere for depth

Moods.BY_ZONE = {
	-- Noctis: twilight crimson
	CrimsonMire = {
		weight = 0.6,
		look = {
			tint = c(255, 190, 200),
			atmoColor = c(150, 70, 90),
			decay = c(110, 30, 50),
			saturation = -0.05,
			haze = 2.2,
			density = 0.4,
		},
	},
	Catacombs = {
		weight = 0.5,
		look = {
			tint = c(230, 190, 210),
			atmoColor = c(120, 70, 100),
			decay = c(90, 35, 60),
			saturation = -0.12,
			haze = 2,
			density = 0.38,
		},
	},
	-- Ashfall: ash-orange haze
	Cinderhold = {
		weight = 0.6,
		look = {
			tint = c(255, 205, 170),
			atmoColor = c(190, 120, 80),
			decay = c(170, 80, 40),
			saturation = -0.1,
			haze = 2.4,
			density = 0.42,
		},
	},
	-- Sylvana: golden
	WorldTree = {
		weight = 0.55,
		look = {
			tint = c(255, 232, 170),
			atmoColor = c(240, 210, 130),
			decay = c(240, 170, 70),
			saturation = 0.05,
			haze = 1.8,
			density = 0.34,
		},
	},
	TempleRuins = {
		weight = 0.35,
		look = {
			tint = c(250, 235, 185),
			atmoColor = c(225, 205, 150),
			decay = c(200, 160, 90),
			saturation = 0,
			haze = 1.8,
			density = 0.32,
		},
	},
	-- Starlight Abyss: deep starlit blue
	StarlightAbyss = {
		weight = 0.8,
		look = {
			tint = c(160, 185, 255),
			atmoColor = c(30, 50, 110),
			decay = c(20, 30, 80),
			saturation = -0.1,
			haze = 2.4,
			density = 0.5,
			brightness = 0.7,
		},
	},
	AmethystMine = {
		weight = 0.6,
		look = {
			tint = c(210, 180, 255),
			atmoColor = c(70, 50, 120),
			decay = c(50, 30, 90),
			saturation = -0.05,
			haze = 2,
			density = 0.45,
		},
	},
} :: { [string]: Mood }

-- Each kingdom's mood (shared/Kingdoms.luau). The multiplier and exposure offset ride on the day cycle's own brightness
-- (ClockTime stays WorldClock's), so a realm is a tint on the current hour, never a fixed hour.
for id, kingdom in Kingdoms.BY_ID do
	local m = kingdom.mood
	Moods.BY_ZONE[id] = {
		weight = m.weight,
		look = {
			tint = m.tint,
			atmoColor = m.atmoColor,
			decay = m.decay,
			saturation = m.saturation,
			haze = m.haze,
			density = m.density,
			brightnessMul = m.brightnessMul,
			exposureAdd = m.exposureAdd,
		},
	}
end

-- The look blended toward the mood of `zoneId` by `amount` (0..1) of the mood's weight; unknown zones leave it as is.
function Moods.apply(look: Palettes.Look, zoneId: string?, amount: number): Palettes.Look
	local mood = if zoneId then Moods.BY_ZONE[zoneId] else nil
	if not mood or amount <= 0 then
		return look
	end
	local target: any = table.clone(look)
	for key, value in mood.look do
		if key == "brightnessMul" then
			target.brightness = look.brightness * value
		elseif key == "exposureAdd" then
			target.exposure = look.exposure + value
		else
			target[key] = value
		end
	end
	return Palettes.lerp(look, target :: Palettes.Look, mood.weight * amount)
end

return Moods

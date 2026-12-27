--!strict
-- The looks above the ground (visual-only numbers): inside the clouds, over them and in space. The first two are
-- the hour's own look with some fields replaced, so noon, gold and night stay different; space is the same at any hour.
local Palettes = require(script.Parent.Parent.Ambience.Palettes)

type Look = Palettes.Look

local Looks = {}

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- 1 by day, 0 by night, sloped over the hours round sunrise and sunset.
function Looks.daylight(clock: number): number
	return math.clamp((clock - 5.2) / 1.2, 0, 1) * math.clamp((19.2 - clock) / 1.2, 0, 1)
end

local SPACE: Look = {
	ambient = c(80, 84, 130),
	outdoor = c(80, 88, 140),
	brightness = 2.6,
	exposure = 0,
	density = 0,
	haze = 0,
	atmoColor = c(40, 80, 190),
	decay = c(20, 30, 80),
	glare = 0,
	tint = c(255, 255, 255),
	saturation = 0.12,
	contrast = 0.16, -- pulls the star sky's deep blue down to near-black
	cover = 0,
	cloudDensity = 0,
	cloudColor = c(255, 255, 255),
	rays = 0.08,
	motes = 0,
	bloom = 0.35,
}

function Looks.at(look: Look, clock: number, mist: number, above: number, space: number): Look
	local day = Looks.daylight(clock)
	if above > 0 then
		local over = table.clone(look)
		over.ambient = c(46, 52, 84):Lerp(c(122, 122, 150), day)
		over.outdoor = c(54, 62, 104):Lerp(c(150, 150, 184), day)
		over.exposure = 0
		over.brightness = 0.8 + 1.8 * day -- a storm stays under the clouds
		over.contrast = 0.08
		over.glare = 0.2 * day
		over.atmoColor = c(30, 44, 96):Lerp(c(108, 156, 232), day)
		over.decay = c(18, 26, 66):Lerp(c(66, 104, 200), day)
		over.saturation = 0.14
		over.cover = 0
		over.rays = 0.1
		over.motes = 0
		look = Palettes.lerp(look, over, above)
	end
	if space > 0 then
		look = Palettes.lerp(look, SPACE, space)
	end
	if mist > 0 then
		-- the white itself is Whiteout's: the engine's haze takes its colour from the Sky, so it would turn black there
		local fog = table.clone(look)
		fog.density = 0
		fog.haze = 0
		fog.glare = 0
		fog.rays = 0
		fog.cover = 0
		fog.motes = 0
		look = Palettes.lerp(look, fog, mist)
	end
	if above > 0 then
		-- exactly none, not nearly: a ten-thousandth still draws a hard blue band under the horizon. The whiteout is solid
		-- where this starts, so the step is never seen
		look.density = 0
		look.haze = 0
	end
	return look
end

return Looks

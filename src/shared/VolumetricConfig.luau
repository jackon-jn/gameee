--!strict
-- Layered fog drawn with beams around the camera (client Systems/Volumetrics): the look table and how thick it is by
-- hour and weather. Pure. Change count, spread, colour or strength here; VisualDirection.TIERS[].fogRings picks how
-- many rings a quality tier draws.
local VolumetricConfig = {}

VolumetricConfig.ENABLED = true -- false: no player gets it. One player: LocalPlayer attribute VolumetricFog = false
VolumetricConfig.TEXTURE = "rbxassetid://88336059587473" -- art/weather/make_sprites.py, fogbank
VolumetricConfig.SIDES = 6 -- beams per ring; about a third of them are in view
VolumetricConfig.TINT = Color3.fromRGB(255, 255, 255) -- multiplies the Atmosphere colour the fog takes
VolumetricConfig.LIGHT_INFLUENCE = 1 -- lamps and the sun light the fog; 0 would glow at night
VolumetricConfig.TOUCH_RINGS = 0 -- full-screen transparent layers cost a phone the most

-- Nearest first. height: studs tall; drift: texture lengths per second, opposite signs so layers slide past each other.
VolumetricConfig.RINGS = {
	{ radius = 60, height = 34, drift = 0.02, repeats = 1 },
	{ radius = 130, height = 60, drift = -0.014, repeats = 1 },
	{ radius = 240, height = 105, drift = 0.009, repeats = 1 },
}

-- Share of the view behind every ring that the fog hides, 0..1. None in rain or storm: there the beams read as bright
-- slanted streaks, and the Atmosphere thickens the air already.
VolumetricConfig.THICKNESS = { Clear = 0, Rain = 0, Storm = 0, Fog = 0.55, Starfall = 0, Night = 0.16, Dawn = 0.34 }
VolumetricConfig.LEAST = 0.03 -- thinner than this is not drawn at all

local function ramp(a: number, b: number, v: number): number
	return math.clamp((v - a) / (b - a), 0, 1)
end

-- Thickness of the hour alone: a dawn mist that burns off by nine, a thin veil at night, clear by day.
function VolumetricConfig.hourly(clock: number): number
	local T = VolumetricConfig.THICKNESS
	local night = math.max(ramp(18.5, 20, clock), 1 - ramp(4.5, 5.5, clock))
	local dawn = math.min(ramp(4.5, 6, clock), 1 - ramp(7, 9, clock))
	return math.max(T.Night * night, T.Dawn * dawn)
end

-- Opacity of one ring so that `rings` of them stacked hide `thickness`.
function VolumetricConfig.layer(thickness: number, rings: number): number
	if rings < 1 then
		return 0
	end
	return 1 - (1 - math.clamp(thickness, 0, 0.95)) ^ (1 / rings)
end

return VolumetricConfig

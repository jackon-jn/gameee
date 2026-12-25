--!strict
-- Numbers and pure rules of the sea by depth: the look at each depth, the named bands of the depth gauge and the
-- lantern's help. Depth is in studs under the water's surface. Client looks only; nothing here decides gameplay.
local CaveLayout = require(script.Parent.CaveLayout)
local SeaLayout = require(script.Parent.SeaLayout)

local Config = {}

export type Look = {
	ambient: Color3,
	outdoor: Color3,
	brightness: number,
	exposure: number,
	density: number,
	haze: number,
	color: Color3, -- Atmosphere.Color: the water you look through
	decay: Color3,
	tint: Color3,
	saturation: number,
	contrast: number,
	rays: number,
	water: Color3, -- share of the terrain water's own colour left, per channel: that water glows whatever the lighting is
	sky: number, -- share of the sky's fill light (EnvironmentDiffuseScale, the ambient floor) that gets down here
}

local rgb = Color3.fromRGB

-- The deepest floor a builder may dig: below world Y -300 the rest of the game counts a player as underground.
Config.MAX_DEPTH = 280
Config.UNDERGROUND_Y = -300
Config.READ_UP = 304 -- studs of water column read over the eye; a multiple of 4, over MAX_DEPTH
Config.ENTER = 4 -- studs under the surface until the water's look is full
Config.EASE = 0.35 -- seconds the look takes to come and go
Config.GAUGE_FROM = 3 -- studs: the gauge shows while the player's root is deeper than this
Config.NIGHT_DIM = 0.6 -- how much darker the lit water is at midnight

-- The lantern (issue #86) sets this boolean attribute on the Player; true thins the dark water in front of the eye.
Config.LANTERN_ATTRIBUTE = "IsLightOn"
Config.LANTERN = { from = 30, full = 120, density = 0.7, lift = rgb(34, 32, 26) }

-- Teal shallows, then navy, then almost no light. Looks between two rows are blended.
Config.KEYS = {
	{
		depth = 0,
		look = {
			ambient = rgb(70, 120, 124),
			outdoor = rgb(96, 158, 160),
			brightness = 2,
			exposure = 0,
			density = 0.42,
			haze = 1.6,
			color = rgb(70, 196, 200),
			decay = rgb(24, 128, 150),
			tint = rgb(214, 250, 248),
			saturation = 0.06,
			contrast = 0.04,
			rays = 0.12,
			water = Color3.new(1, 1, 1),
			sky = 1,
		},
	},
	{
		depth = 40,
		look = {
			ambient = rgb(62, 108, 126),
			outdoor = rgb(76, 128, 146),
			brightness = 1.5,
			exposure = -0.05,
			density = 0.5,
			haze = 2,
			color = rgb(36, 136, 170),
			decay = rgb(14, 84, 122),
			tint = rgb(196, 234, 246),
			saturation = 0,
			contrast = 0.06,
			rays = 0.06,
			water = Color3.new(0.9, 0.86, 0.94),
			sky = 0.7,
		},
	},
	{
		depth = 120,
		look = {
			ambient = rgb(58, 86, 120),
			outdoor = rgb(62, 92, 126),
			brightness = 0.8,
			exposure = -0.15,
			density = 0.6,
			haze = 2.4,
			color = rgb(14, 50, 96),
			decay = rgb(6, 26, 62),
			tint = rgb(176, 206, 242),
			saturation = -0.06,
			contrast = 0.08,
			rays = 0,
			water = Color3.new(0.6, 0.62, 0.8),
			sky = 0.25,
		},
	},
	{
		depth = 220,
		look = {
			ambient = rgb(50, 70, 104),
			outdoor = rgb(50, 70, 104),
			brightness = 0.3,
			exposure = -0.2,
			density = 0.68,
			haze = 2.6,
			color = rgb(4, 12, 28),
			decay = rgb(2, 5, 14),
			tint = rgb(170, 190, 230),
			saturation = -0.12,
			contrast = 0.08,
			rays = 0,
			water = Color3.new(0.3, 0.33, 0.5),
			sky = 0.05,
		},
	},
} :: { { depth: number, look: Look } }

-- The gauge's names, from the surface down.
Config.BANDS = {
	{ from = 0, name = "Sunlit Shallows" },
	{ from = 40, name = "Blue Water" },
	{ from = 120, name = "The Dim" },
	{ from = 220, name = "The Abyss" },
}

local function mix(a: any, b: any, t: number): any
	return if typeof(a) == "number" then a + (b - a) * t else (a :: Color3):Lerp(b, t)
end

local function blend(a: Look, b: Look, t: number): Look
	local out = {}
	for key, value in a :: any do
		out[key] = mix(value, (b :: any)[key], t)
	end
	return out :: any
end

-- The look at `depth` studs. `night` is 0 by day to 1 at midnight; it only matters where daylight still reaches.
function Config.at(depth: number, night: number, lantern: boolean?): Look
	local keys = Config.KEYS
	local look = blend(keys[#keys].look, keys[#keys].look, 0)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if depth < b.depth then
			look = blend(a.look, b.look, math.max(0, depth - a.depth) / (b.depth - a.depth))
			break
		end
	end
	-- night dims the water down to the abyss's own light and no further, so going deeper never gets lighter
	local dim = 1 - math.clamp(night, 0, 1) * Config.NIGHT_DIM
	local least = keys[#keys].look :: any
	for _, key in { "ambient", "outdoor", "color", "decay" } do
		local now: Color3, low: Color3 = (look :: any)[key], least[key];
		(look :: any)[key] =
			Color3.new(math.max(now.R * dim, low.R), math.max(now.G * dim, low.G), math.max(now.B * dim, low.B))
	end
	look.brightness = math.max(look.brightness * dim, least.brightness)
	look.rays *= dim
	if lantern then
		local L = Config.LANTERN
		local need = math.clamp((depth - L.from) / (L.full - L.from), 0, 1)
		look.density *= 1 - (1 - L.density) * need
		look.ambient = Color3.new(
			look.ambient.R + L.lift.R * need,
			look.ambient.G + L.lift.G * need,
			look.ambient.B + L.lift.B * need
		)
	end
	return look
end

-- How little of the day reaches a point, 0 to 1: it grows with the sea's depth and on the way into a cave, and is
-- whole underground.
function Config.gloomAt(at: Vector3): number
	if at.Y < Config.UNDERGROUND_Y then
		return 1
	elseif not SeaLayout.inSea(at.X, at.Z) then
		return CaveLayout.gloomAt(at)
	end
	local L = Config.LANTERN
	return math.clamp((SeaLayout.SEA_Y - at.Y - L.from) / (L.full - L.from), 0, 1)
end

function Config.bandAt(depth: number): string
	local name = Config.BANDS[1].name
	for _, band in Config.BANDS do
		if depth >= band.from then
			name = band.name
		end
	end
	return name
end

-- Surface height over a column of 4-stud cells, bottom first (`liquid[i]` is 0 to 1), or nil when the first cell, the
-- one the eye is in, is not water: an air pocket under the sea stays dry. Rock hanging in the water is looked through.
function Config.surfaceOf(liquid: { number }, bottom: number): number?
	if (liquid[1] or 0) <= 0 then
		return nil
	end
	for i = #liquid, 1, -1 do
		if liquid[i] > 0 then
			return bottom + (i - 1 + liquid[i]) * 4
		end
	end
	return nil
end

return Config

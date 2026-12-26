--!strict
-- Every number of the weather you see around the camera (client Systems/Ambience/Weather): how many particles each kind
-- of weather emits, where rain turns to snow, and how hard the wind blows. Pure. The server's weather ids (Rain, Storm)
-- do not change: snow and blizzard are how those two look on high cold ground.
local WeatherConfig = {}

-- Our own sprites, drawn by art/weather/make_sprites.py. To restyle one: edit the script, upload the new image to the
-- game's owner and put its id here.
WeatherConfig.TEXTURES = {
	RAIN = "rbxassetid://122430032060109", -- 11 streaks in one sprite, so few particles fill the air
	SNOW = "rbxassetid://90220137939124", -- 16 flakes in one sprite
	SPLASH = "rbxassetid://90084545056082", -- a ripple ring, laid flat on the ground
	MIST = "rbxassetid://72900204048753", -- a soft puff
}

export type Rates = { drops: number, flakes: number, splashes: number, mist: number }

-- Particles per second at full weather on the Ultra tier; VisualDirection.TIERS[].weather scales them.
WeatherConfig.RATES = {
	Rain = { drops = 90, flakes = 0, splashes = 40, mist = 0 },
	Storm = { drops = 170, flakes = 0, splashes = 70, mist = 5 },
	Snow = { drops = 0, flakes = 60, splashes = 0, mist = 2 }, -- Rain on cold ground
	Blizzard = { drops = 0, flakes = 110, splashes = 0, mist = 6 }, -- Storm on cold ground
} :: { [string]: Rates }

WeatherConfig.BLEND_SECONDS = 6 -- one weather fades into the next
WeatherConfig.TOUCH_SCALE = 0.28 -- a phone never emits more than this share, whatever its tier
WeatherConfig.MAX_PC, WeatherConfig.MAX_PHONE = 400, 100 -- the brief's caps, checked by the spec

-- Snow lies on the north ridge and the east edge from about 330 studs up; the sky isles (over SNOW_CEILING) keep rain.
WeatherConfig.SNOW_FROM, WeatherConfig.SNOW_FULL, WeatherConfig.SNOW_CEILING = 290, 330, 1500

-- Lean from straight down, radians, at full weather.
WeatherConfig.LEAN = { Rain = math.rad(3), Storm = math.rad(6), Snow = math.rad(15), Blizzard = math.rad(62) }

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 rain .. 1 snow for a camera at this height. `heat` is the weight of a realm too hot for snow (Draconic).
function WeatherConfig.snowShare(y: number, heat: number): number
	if y > WeatherConfig.SNOW_CEILING then
		return 0
	end
	return smooth(WeatherConfig.SNOW_FROM, WeatherConfig.SNOW_FULL, y) * (1 - math.clamp(heat, 0, 1))
end

-- Blends one number per weather look by the eased weather weights and the snow share.
local function blend(rain: number, storm: number, snow: number, pick: (string) -> number): number
	return (pick("Rain") * rain + pick("Storm") * storm) * (1 - snow)
		+ (pick("Snow") * rain + pick("Blizzard") * storm) * snow
end

-- Particles per second for the eased weather weights (0..1), the snow share and the quality scale.
function WeatherConfig.rates(rain: number, storm: number, snow: number, scale: number): Rates
	local function rate(layer: string): number
		return scale
			* blend(rain, storm, snow, function(look)
				return (WeatherConfig.RATES[look] :: any)[layer]
			end)
	end
	return { drops = rate("drops"), flakes = rate("flakes"), splashes = rate("splashes"), mist = rate("mist") }
end

function WeatherConfig.lean(rain: number, storm: number, snow: number): number
	return blend(rain, storm, snow, function(look)
		return (WeatherConfig.LEAN :: any)[look]
	end)
end

-- Wind strength as a multiple of VisualDirection.WIND: a breeze in clear air, gusts in a storm. `t` is seconds.
function WeatherConfig.gust(rain: number, storm: number, t: number): number
	local swell = 0.6 * math.sin(t * 0.7) + 0.4 * math.sin(t * 1.9 + 1.3)
	return 1 + 0.4 * rain + 1.4 * storm + swell * (0.1 + 0.15 * rain + 0.6 * storm)
end

-- How WindSway answers that strength: { lean multiplier, speed multiplier }, both capped so nothing tears loose.
function WeatherConfig.sway(strength: number): (number, number)
	local extra = math.max(0, strength - 1)
	return math.min(2.2, 1 + extra * 0.6), math.min(1.8, 1 + extra * 0.3)
end

-- Loudness 0..1 of the four weather beds: drizzle (Rain), downpour (Storm), snow wind (Rain falling as snow) and
-- blizzard (Storm on snow). A roof muffles them all; it comes back quickly to a player who steps out.
function WeatherConfig.bedSounds(
	rain: number,
	storm: number,
	snow: number,
	shelter: number
): (number, number, number, number)
	local open = 1 - 0.6 * shelter
	local wet = math.clamp(rain, 0, 1) * (1 - math.clamp(storm, 0, 1)) -- a storm takes over from the drizzle
	local downpour = math.clamp(storm, 0, 1)
	return 0.45 * wet * (1 - snow) * open,
		downpour * (1 - snow) * open,
		math.clamp(rain, 0, 1) * (1 - math.clamp(storm, 0, 1)) * snow * open,
		downpour * snow * open
end

-- How much louder and higher the wind bed plays: volume multiplier, PlaybackSpeed. A blizzard howls most.
function WeatherConfig.windSound(rain: number, storm: number, snow: number, shelter: number): (number, number)
	local force = math.clamp(0.25 * rain + 0.8 * storm + 0.2 * storm * snow, 0, 1)
	return (1 + 1.5 * force) * (1 - 0.5 * shelter * force), 1 + 0.18 * force
end

-- How wet the ground is, 0..1, `dt` seconds later: rain soaks it in seconds, and it dries slowly once the rain stops.
WeatherConfig.SOAK_SECONDS = 8
WeatherConfig.DRY_SECONDS = 45
function WeatherConfig.soak(now: number, rain: number, storm: number, snow: number, dt: number): number
	local goal = math.clamp(1.2 * rain + storm, 0, 1) * (1 - snow)
	return now + math.clamp(goal - now, -dt / WeatherConfig.DRY_SECONDS, dt / WeatherConfig.SOAK_SECONDS)
end

-- The share of full particle rates this device runs, for the weather and the realms' own particles alike.
function WeatherConfig.particleScale(tierScale: number, touch: boolean): number
	return if touch then math.min(tierScale, WeatherConfig.TOUCH_SCALE) else tierScale
end

return WeatherConfig

--!strict
-- Numbers and pure rules of the sky by height: which tier an altitude is in, when a climb breaches the cloud layer,
-- and how many clouds, puffs and curtains each effect uses. Tune the three heights here; everything else follows them.
local Config = {}

-- Heights in studs (world Y). Keep BASE above the highest place players stand (islands: 4,000) and in this order.
Config.CLOUD_BASE_Y = 4700 -- the clouds' underside: the whiteout starts here
Config.CLOUD_TOP_Y = 5500 -- the cloud sea: sun, blue and the first stars above it
Config.SPACE_START_Y = 7200 -- the blue starts to thin out
Config.SPACE_FULL_Y = 9500 -- black sky, aurora, glowing rim
Config.EDGE = 150 -- soft half-width of the cloud layer's two edges (needs TOP - BASE of at least 4 of these)

-- Own images, drawn by tools/make_sky_textures.py, the dome and the veil by tools/make_sky_dome.py.
Config.TEXTURES = {
	stars = "rbxassetid://98802922017157", -- the same image on all six Sky faces
	planetClouds = "rbxassetid://116624366766179",
	horizonRing = "rbxassetid://122858438222989",
	aurora = "rbxassetid://107611067584255",
	dome = {
		"rbxassetid://81005493512657",
		"rbxassetid://80737131360023",
		"rbxassetid://103995764403450",
		"rbxassetid://87024793121305",
		"rbxassetid://104558705806418",
		"rbxassetid://94139828972563",
		"rbxassetid://122238595334372",
		"rbxassetid://126997677750452",
	}, -- in order round the horizon: neighbours join up
	sunVeil = "rbxassetid://136496979142438",
	-- Painted skies of their own: 8 ids in dome order, from uploads/clouds/<name>/dome_1..8.png once uploaded. Left
	-- empty, `dome` stands in by day and the night and storm skies keep their clouds away.
	sets = {
		golden = {} :: { string },
		night = {} :: { string },
		storm = {} :: { string },
	},
}

-- The painted clouds round the horizon at ground level (the painterly default sky): one picture on upright panels.
Config.HERO_CLOUDS = {
	enabled = true, -- off: only the engine's Clouds layer
	reach = 5600, -- studs from the camera: behind the mountains and landmarks
	rise = 2, -- a panel's height as a share of `reach`; the picture is cut for it (RISE in make_sky_dome.py)
	drift = 0.05, -- degrees per second round the horizon
	dayFrom = 5.8, -- ClockTimes between which they show: the night sky belongs to the stars
	dayTo = 19,
	dusk = 0.6, -- hours they take to fade in and out
	hideCover = 0.8, -- storm and night skies (Clouds.Cover at or above this) take them away
	thin = 0.72, -- the engine's own Clouds.Cover times this while they show, so the painted ones lead
	-- colour of the picture with the sun high, and with it low
	noon = Color3.fromRGB(255, 255, 255),
	low = Color3.fromRGB(255, 222, 198),
	brightNoon = 4.5, -- the picture's light; far haze dims it, so more than 1
	brightLow = 2.8,
	-- the night and storm sets' light (untuned until their pictures are uploaded)
	brightNight = 1,
	brightStorm = 1.5,
	veilColor = Color3.fromRGB(255, 226, 170),
	veil = 0.75, -- how far the low sun melts the clouds round it into its own light
	veilWidth = 1.5, -- the veil's width as a share of `reach`
}

-- What lies under the player above the clouds.
-- The cloud floor a climber sees below them: it hides ground that has not streamed in and the sea's far edge.
Config.FLOOR = {
	y = 3000,
	from = 3150, -- the eye's height where it starts to show
	full = 3700,
	base = 60000, -- width of the plain layer under the painted sheets
	sheet = 10000, -- width of one painted sheet, 3 x 3 of them
	step = 8000, -- between sheet centres
}

Config.PLANET = {
	radius = 30000, -- smaller curves more
	clouds = 60, -- cumulus standing on the cloud sea
	cloudReach = 8000, -- studs from the map's centre they spread over
	cloudSize = Vector2.new(500, 1500),
}
Config.AURORA = { curtains = 16, distance = 7000 }

Config.BREACH = {
	minSpeed = 60, -- studs per second up or down; slower climbs pass through quietly
	fullSpeed = 260, -- the full effect
	lead = 0.35, -- seconds before the edge at which the clouds start to part
	cooldown = 1, -- seconds before the same edge can be breached again
	puffs = 14, -- pooled, so also the most on screen
	seconds = 1.7,
	ring = Vector2.new(26, 190), -- the ring's radius at the start and at the end
	puffSize = Vector2.new(46, 130),
	burst = 26, -- particles
	fov = 11, -- degrees added at full strength
	shake = 0.4,
	teleport = 3000, -- studs per second: faster is a teleport, not a flight
}

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Which painted sky belongs to this hour and cover: "golden", "night" or "storm" when that set has its ids, else "day".
function Config.cloudSet(clock: number, cover: number): string
	local H, sets = Config.HERO_CLOUDS, Config.TEXTURES.sets
	if #sets.storm > 0 and cover >= H.hideCover - 0.05 then
		return "storm"
	end
	if #sets.night > 0 and (clock < H.dayFrom + H.dusk / 2 or clock > H.dayTo - H.dusk / 2) then
		return "night"
	end
	return if #sets.golden > 0 and Config.lowSun(clock) >= 0.5 then "golden" else "day"
end

-- How much of the painted clouds shows at this hour under this much engine cloud, 0 to 1.
function Config.heroShare(clock: number, cover: number): number
	local H = Config.HERO_CLOUDS
	local set = Config.cloudSet(clock, cover)
	local hours = if set == "night"
		then 1
		else smooth(H.dayFrom, H.dayFrom + H.dusk, clock) * (1 - smooth(H.dayTo - H.dusk, H.dayTo, clock))
	local calm = if set == "storm" then 1 else 1 - smooth(H.hideCover - 0.1, H.hideCover, cover)
	return hours * calm
end

-- 0 with the sun high, 1 with it low (and at night).
function Config.lowSun(clock: number): number
	return 1 - smooth(7, 9.5, clock) * (1 - smooth(14, 16.2, clock))
end

function Config.middle(): number
	return (Config.CLOUD_BASE_Y + Config.CLOUD_TOP_Y) / 2
end

-- How deep in the clouds, how far above them and how far into space the height `y` is, each 0 to 1. All 0 on the
-- ground. At the layer's middle the whiteout is complete, which hides the change of sky there.
function Config.weights(y: number): (number, number, number)
	local base, top, edge = Config.CLOUD_BASE_Y, Config.CLOUD_TOP_Y, Config.EDGE
	return smooth(base - edge, base + edge, y) * (1 - smooth(top - edge, top + edge, y)),
		smooth(Config.middle(), top + edge, y),
		smooth(Config.SPACE_START_Y, Config.SPACE_FULL_Y, y)
end

-- 0 to 1: how much of the cloud floor shows from height `y`.
function Config.floorShare(y: number): number
	return smooth(Config.FLOOR.from, Config.FLOOR.full, y)
end

-- How much of the ground's own weather (rain, motes, realm effects) is left at `y`: 1 on the ground, 0 mid-cloud.
function Config.groundShare(y: number): number
	return 1 - smooth(Config.CLOUD_BASE_Y - Config.EDGE, Config.middle(), y)
end

-- The edge of the layer that something at `y`, moving at `vy`, crosses within `lead` seconds, or nil. A crossing that
-- happened up to one update (`past` seconds) ago still counts, so a very fast climb is not missed.
function Config.crossing(y: number, vy: number, past: number): number?
	local speed = math.abs(vy)
	if speed < Config.BREACH.minSpeed or speed > Config.BREACH.teleport then
		return nil
	end
	for _, edge in { Config.CLOUD_BASE_Y, Config.CLOUD_TOP_Y } do
		local t = (edge - y) / vy
		if t >= -past and t <= Config.BREACH.lead then
			return edge
		end
	end
	return nil
end

-- 0.35 to 1: how strong a breach at `speed` is.
function Config.strength(speed: number): number
	local b = Config.BREACH
	return 0.35 + 0.65 * math.clamp((speed - b.minSpeed) / (b.fullSpeed - b.minSpeed), 0, 1)
end

return Config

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

-- Own images, drawn by tools/make_sky_textures.py.
Config.TEXTURES = {
	stars = "rbxassetid://102584319985308", -- the same image on all six Sky faces
	planetClouds = "rbxassetid://116624366766179",
	horizonRing = "rbxassetid://122858438222989",
}

-- The ring of cumulus round the horizon at ground level (the painterly default clouds).
Config.HERO_CLOUDS = {
	enabled = true, -- off: only the engine's Clouds layer
	count = 14,
	near = 1700, -- studs from the camera
	far = 3000,
	low = 420, -- height of the bases over the camera
	high = 900,
	size = Vector2.new(520, 1050), -- width, smallest and largest
	drift = 0.12, -- degrees per second round the horizon
	dayFrom = 6, -- ClockTimes between which they show: the night sky belongs to the stars
	dayTo = 18.8,
	hideCover = 0.8, -- storm and night skies (Clouds.Cover at or above this) take them away
}

-- What lies under the player above the clouds.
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

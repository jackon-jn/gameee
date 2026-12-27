--!strict
-- Breath, the spin dash, the vortex rings and the sailing skiff (docs/MVP-SPEC.md "Ocean swim"). Pure: the server
-- keeps the breath and the boats with it; the client moves the swimmer and draws with it. Light by depth is DepthConfig.
local SeaLayout = require(script.Parent.SeaLayout)

local SwimConfig = {}

local V2, V3 = Vector2.new, Vector3.new

-- Breath. The server checks each player this often; the head must be under water for it to fall.
SwimConfig.TICK = 0.5
SwimConfig.OXYGEN = 60 -- seconds of breath
SwimConfig.REFILL = 8 -- seconds from empty to full in the air
SwimConfig.LOW = 15 -- seconds left at which the bar turns and the red edge starts to show
SwimConfig.DROWN_SHARE = 0.04 -- of full health lost a second with no breath
SwimConfig.SHOW_BELOW = 59.5 -- the bar hides while the breath is this full

-- Swimming and the spin dash (the client moves its own character).
SwimConfig.DOUBLE_TAP = 0.3 -- seconds between the two presses of Space
SwimConfig.SPIN_SPEED = 60 -- studs a second
SwimConfig.SPIN_TIME = 0.45
SwimConfig.SPIN_COOLDOWN = 1.2
SwimConfig.LEAP_SPEED = 52 -- upward studs a second out of the water
SwimConfig.LEAP_DEPTH = 6 -- studs below the surface within which a dash or a ring's push can leap
SwimConfig.LEAP_AIM = 0.3 -- how far up the push must point (its Y)

-- Vortex rings: swim through one and it throws you on along its line. Same for everyone, nothing is saved.
SwimConfig.RING_RADIUS = 9
SwimConfig.RING_SPEED = 95 -- studs a second at the start of the push
SwimConfig.RING_TIME = 1.8 -- fades evenly to swimming speed: long enough to reach the next ring
SwimConfig.RING_COOLDOWN = 1.5 -- before the same ring pushes again
SwimConfig.RING_DRAW = 320 -- studs from the camera
export type Ring = { at: Vector3, dir: Vector3 }
-- Two runs of waypoints; each ring points at the next one and the last keeps its own line.
local RUNS = {
	-- from the Southern Shore out toward Gullstone Cay
	{
		V3(-330, -21, 4120),
		V3(-360, -28, 4190),
		V3(-410, -32, 4265),
		V3(-480, -28, 4320),
		V3(-560, -20, 4345),
		V3(-610, -14, 4350),
	},
	-- down into the Inkdeep and up again on its far side
	{
		V3(2660, -50, 4800),
		V3(2730, -85, 4850),
		V3(2790, -125, 4895),
		V3(2850, -165, 4945),
		V3(2920, -205, 4990),
		V3(2990, -235, 5045),
	},
	{
		V3(3110, -230, 5200),
		V3(3150, -185, 5255),
		V3(3185, -140, 5305),
		V3(3215, -95, 5350),
		V3(3240, -50, 5385),
		V3(3255, -18, 5405),
	},
}
SwimConfig.RINGS = {} :: { Ring }
for _, run in RUNS do
	for i, at in run do
		local from, to = run[math.min(i, #run - 1)], run[math.min(i, #run - 1) + 1]
		table.insert(SwimConfig.RINGS, { at = at, dir = (to - from).Unit })
	end
end

-- The skiff: a small sailing boat with one seat, for whoever steers; others stand on the deck.
SwimConfig.BOAT_TAG = "Skiff"
SwimConfig.BOAT_SPEED = 46
SwimConfig.BOAT_REVERSE = 14
SwimConfig.BOAT_ACCEL = 14 -- studs a second, each second
SwimConfig.BOAT_TURN = 0.9 -- radians a second at full speed
SwimConfig.BOAT_DRAFT = 3 -- studs of water its hull needs
SwimConfig.BOAT_RETURN = 45 -- seconds an empty skiff waits before it goes back to its mooring
SwimConfig.BOAT_EDGE = 90 -- studs from the sea's edge at which it turns no further out
-- The west coast's own sailing water, between the Ember Landing and the Mossmouth. It ends before the sandbar at
-- z 3,870, which leaves 2 studs of water, so it does not join the Southern Sea.
SwimConfig.WEST_LANE = { north = -1600, south = 3850, east = SeaLayout.WEST + 240 }
export type Mooring = { at: Vector2, yaw: number }
SwimConfig.MOORINGS = {
	{ at = V2(-380, 3930), yaw = math.pi }, -- Southern Shore; yaw pi = the bow points south, out to sea
	{ at = V2(-209, 3906), yaw = math.pi }, -- beside the old pier: its fallen deck lies in the water off the end
	{ at = V2(60, 5345), yaw = 0 }, -- Farshore's north shore, bow toward the mainland
	{ at = V2(-3906, -1463), yaw = math.pi / 2 }, -- beside the Ember Landing's jetty (SpecialSites), bow west
	{ at = V2(-3908, 400), yaw = math.pi / 2 }, -- the other end: where the water deepens off the old pier by the Mossmouth
} :: { Mooring }

-- One shared swell, so every client sees the same bob: height above the sea and the tilt (pitch, roll) at a place.
SwimConfig.WAVE_HEIGHT = 0.7
SwimConfig.WAVE_PERIOD = 5.5 -- seconds
SwimConfig.WAVE_LENGTH = 90 -- studs
function SwimConfig.wave(t: number, x: number, z: number): (number, number, number)
	local phase = t * 2 * math.pi / SwimConfig.WAVE_PERIOD
	local a = phase + z * 2 * math.pi / SwimConfig.WAVE_LENGTH
	local b = phase * 0.73 + x * 2 * math.pi / SwimConfig.WAVE_LENGTH
	local rise = SwimConfig.WAVE_HEIGHT * (0.65 * math.sin(a) + 0.35 * math.sin(b))
	return rise, 0.05 * math.cos(a), 0.04 * math.cos(b)
end

-- Breath after `dt` seconds with the head under water or not.
function SwimConfig.breathe(oxygen: number, under: boolean, dt: number): number
	local change = if under then -dt else dt * SwimConfig.OXYGEN / SwimConfig.REFILL
	return math.clamp(oxygen + change, 0, SwimConfig.OXYGEN)
end

-- How strong the red edge is, 0 to 1.
function SwimConfig.danger(oxygen: number): number
	return math.clamp(1 - oxygen / SwimConfig.LOW, 0, 1)
end

-- True when a push along `dir` this far below the surface throws the swimmer out of the water.
function SwimConfig.leaps(depth: number, dir: Vector3): boolean
	return depth <= SwimConfig.LEAP_DEPTH and dir.Y >= SwimConfig.LEAP_AIM
end

-- True where a skiff may sail: inside the edges of the Southern Sea, or in the west coast's lane.
function SwimConfig.sails(x: number, z: number): boolean
	local edge = SwimConfig.BOAT_EDGE
	local lane = SwimConfig.WEST_LANE
	return (z > SeaLayout.HALF - 200 or (z > lane.north and z < lane.south and x < lane.east))
		and z < SeaLayout.SOUTH - edge
		and x > SeaLayout.WEST + edge
		and x < SeaLayout.EAST - edge
end

return SwimConfig

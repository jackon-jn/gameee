--!strict
-- Spawn hub anchors (docs/design/GRAND_HUB_PLAN.md, SANCTUARY_VILLAGE_PLAN.md). North = world -Z, east = +X.
-- Builders (tools/world/MapBuilder) and systems read every hub position from here, never from a part's path.
-- Heights of buildings and props below are measured from their own ground (they were built on flat Y 0);
-- H.groundY(x, z) is that ground: the hillside the village stands on (VillageLift moves each piece up by it).
-- Angles are degrees clockwise from north: H.polar(r, deg) = Vector2(r sin, -r cos) in (x, z).
local V2 = Vector2.new

local H = {}

function H.polar(r: number, deg: number): Vector2
	local a = math.rad(deg)
	return V2(r * math.sin(a), -r * math.cos(a))
end

H.HALF = 550 -- the hub is the 1,100 x 1,100 square centred on the origin
H.GROUND_Y = 0 -- builders' local ground; the real ground is H.groundY
H.PAVE_Y = 0.5 -- top of plaza and avenue paving, above its ground
H.PLAZA_R = 140

-- Terrace heights of the hillside (world Y). H.groundY is built from these.
local L = {
	common = 40, -- Village Common, north forecourt, west quarter, inn
	lobby = 56, -- Book Tower terrace (its lobby floor)
	upper1 = 48, -- first north-west and north-east terrace
	upper2 = 64, -- second one, under the cliff
	eastMid = 34, -- island portal and training yard
	eastLow = 28, -- guild hall
	overlook = 31, -- the Overlook and its path, on the west slope
	playground = 12, -- bell tower, ziplines, dive cliff and the pond's rim
	cliffTop = 240, -- top of the cliff at the hub's north edge
	summit = 400, -- the mountain north of the hub
}
H.LEVELS = L

-- Paved avenues: centreline from -> to, full width.
H.AVENUES = {
	north = { from = V2(0, -120), to = V2(0, -140), width = 48 }, -- plaza to the Book Tower stairs (stairs run -138 to -172)
	west = { from = V2(-130, 0), to = V2(-550, 0), width = 44 },
	east = { from = V2(130, 0), to = V2(550, 0), width = 44 },
	south = { from = V2(0, 130), to = V2(0, 550), width = 44 },
	northEast = { from = V2(96, -96), to = V2(389, -389), width = 24 }, -- road on to the hilltop shrine
}
-- Paved forecourt in front of the Book Tower (x0, z0, x1, z1).
H.FORECOURT = { x0 = -120, z0 = -176, x1 = 120, z1 = -118 }

H.GAZEBO = {
	stepRadii = { 48, 44, 40, 36, 32 }, -- outer radius of each of the 5 steps; the top platform is r = 32
	stepRise = 2.4, -- 5 x 2.4 = 12
	columnRadius = 28,
	columnAngles = { 22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5 }, -- none on the north-south line, so the tower shows through
	columnHeight = 54, -- standing on the top step: Y 12 to 66
	archPeakY = 78, -- twin crossing gold arches, 22.5-202.5 and 157.5-337.5, spring from the capitals at Y 66
	pedestalWidth = 20, -- octagonal Waystone pedestal at the centre, top at Y 18
	pedestalTopY = 18,
	grimoireY = 24, -- the hovering 10-stud grimoire (sun and compass emblem); it is the hub Waystone
	grimoireSize = 10,
	bookY = 105, -- the Narrator's Book, open, 42 wide, rune rings and drifting pages around it
	bookWidth = 42,
	brazierAngles = { 45, 135, 225, 315 },
	brazierRadius = 52, -- on the plaza just outside the dais (r 48.4)
}

-- Safe ground round the arrival pads in the south gatehouse, where players appear: nobody hurts a player here (Shared.Pvp).
H.ARRIVAL = { at = V2(0, 157), radius = 32 }
-- The hill west of the capital where a first session starts: safe from players, creatures and falls.
H.HILL = { at = V2(-985, 0), radius = 120 }
-- The surf run's line down the hill into the path: nothing is built within 13 studs of it (ViewClear moves what stands there).
H.SURF = {
	Vector2.new(-985, -20),
	Vector2.new(-860, -72),
	Vector2.new(-700, -56),
	Vector2.new(-600, -20),
	Vector2.new(-574, 0),
}

-- The first-arrival camera (client VistaReveal), one spot in two beats: studs above the ground and behind the
-- character, then degrees tilted up. Beat 1 looks up far enough for the built tower's top to sit `air` of the frame
-- below its edge (`tilt` only if the tower is not there), beat 2 comes down to `low`, then the play camera. Seconds.
-- ArrivalTerrain cuts the brow to `up` and `back`, so change those together; the angles are free.
H.REVEAL =
	{ up = 34, back = 40, tilt = 18, low = 4, fov = 80, air = 0.05, hold = 1.2, drop = 2.4, rest = 0.8, ease = 2.6 }

-- Degrees to tilt up so a point `forward` studs ahead and `rise` above the camera shows `air` of the frame's height
-- below the top edge. `fov` is vertical.
function H.revealTilt(forward: number, rise: number, fov: number, air: number): number
	return math.deg(math.atan2(rise, forward) - math.atan((1 - 2 * air) * math.tan(math.rad(fov / 2))))
end
-- The lake seen from that hill: round pools of real water, their surface at y (tools/world/MapBuilder/ArrivalTerrain).
H.LAKE = {
	y = 8,
	pools = { { at = V2(-694, -36), r = 48 }, { at = V2(-676, 14), r = 46 }, { at = V2(-690, 64), r = 42 } },
}

-- Flush gold rune spawn pads around the foot of the steps; each faces away from the gazebo.
H.SPAWN_PADS = { radius = 60, angles = { 30, 90, 150, 210, 270, 330 }, size = 16 }
-- Tilted world-map kiosk outside the front-right (south-east) edge of the steps; front faces `facing`.
H.KIOSK = { at = V2(54, 31), facing = 120 }

H.BOOK_TOWER = {
	c = V2(0, -260),
	baseR = 90,
	topY = 1240,
	cloudY = { 420, 560 }, -- CloudBank layers hide everything above 420
	cloudR = { 140, 320 },
	stairs = { x0 = -24, x1 = 24, z0 = -138, z1 = -172, topY = 16 }, -- 48 wide, Y 0 at z0 up to 16 at z1
	portal = { at = V2(0, -173), w = 32, h = 45, sillY = 16 }, -- gold arch portal into the lobby
	lobby = { floorY = 16, r = 78, height = 60 },
	guardians = { V2(-40, -146), V2(40, -146) }, -- 37-stud knight statues on their own plinths, clear of the gate crags
	queueCircles = { V2(-70, -136), V2(70, -136) }, -- 1 to 4 players, r = 10, clear of the gate crags
	queueR = 10,
	leaderboards = { V2(-104, -148), V2(104, -148) }, -- face south
}

-- Enterable buildings: centre, footprint (x, z), height, door side ("S" = faces +Z, "N" = faces -Z), door size.
H.BUILDINGS = {
	Blacksmith = { c = V2(-250, -92), size = V2(80, 65), height = 46, door = "S", doorSize = V2(22, 24) },
	PotionShop = { c = V2(-240, 82), size = V2(60, 52), height = 38, door = "N", doorSize = V2(20, 22) },
	MountStable = { c = V2(-372, 80), size = V2(56, 40), height = 30, door = "N", doorSize = V2(24, 22) },
	Tavern = { c = V2(242, -80), size = V2(64, 56), height = 40, door = "S", doorSize = V2(20, 22) },
	GuildHall = { c = V2(390, -92), size = V2(92, 72), height = 56, door = "S", doorSize = V2(22, 26) },
}

-- West wing.
H.FORGE_YARD = { x0 = -290, z0 = -58, x1 = -210, z1 = -23.2 } -- forge stage, enchanting pedestal, Finest plinths; z0 meets the Blacksmith foundation, z1 the west avenue kerb
H.FORGE = V2((H.FORGE_YARD.x0 + H.FORGE_YARD.x1) / 2, (H.FORGE_YARD.z0 + H.FORGE_YARD.z1) / 2)
H.HALL_OF_FAME = { V2(-166, -37), V2(-166, 37) } -- the two "Impossible Ledger" monuments at the west avenue mouth, clear of the lamps
H.BULLETIN = { at = V2(-332, -34), facing = 180 }
H.HITCHING_POST = V2(-340, 32)
H.LAWN = { x0 = -450, z0 = 130, x1 = -150, z1 = 340 } -- kept completely clear: no props, trees or stalls

-- East wing.
H.BLOODLINE_SHRINE = { c = V2(170, -54), r = 14 } -- 5 elemental crystal pillars, 22 tall
H.ISLAND_PORTAL = { c = V2(307.5, -38), w = 24, h = 32, facing = 180 } -- its plinth clears the x 283 terrace wall
H.TRAINING_YARD = {
	c = V2(256, 96),
	size = V2(105, 85),
	opening = { x = 256, width = 24 }, -- in the north fence, facing the avenue
	dummies = { V2(236, 92), V2(256, 92), V2(276, 92) },
	archery = { V2(222, 126), V2(242, 126) },
	loadoutStand = V2(220, 66),
	windShrine = V2(290, 120),
}

-- South: playground, pond and the secrets.
H.PLAYGROUND = { x0 = 100, z0 = 200, x1 = 500, z1 = 530 }
H.BELL_TOWER = V2(150, 300)
-- Terrain carves the pond; the ghost bridge crosses to the islet. Like every height here, these are measured from
-- the pond's own ground (H.groundY at c: the playground terrace, low in the south-east).
H.POND = { c = V2(330, 400), r = 56, waterY = -3, bedY = -12 }
H.POND_ISLET = { c = V2(352, 420), r = 9, topY = 2 }
H.SOUTH_GATE = V2(0, 520)
H.FISH_STALL = V2(246, 417) -- Tobin the Fishmonger by the pond (tools/world/MapBuilder/HubFishing.luau)

-- Story path (StoryQuest, GuidingLight), one point per step: bloodline shrine -> wind shrine -> dummies -> west mount
-- stable -> trees -> iron vein -> forge.
H.STORY = {
	H.BLOODLINE_SHRINE.c,
	V2(400, 662), -- the Wind Slash shrine on the ledge behind Crystal Falls, past Meadowgate (tools/world/vista_hook.luau)
	H.TRAINING_YARD.dummies[2],
	V2(-372, 54), -- in front of the stable door
	V2(-451, -643), -- between the four Greenwood trees nearest Whisperdeep Cave (ChopTree, read in Gameeee)
	V2(-319, -762), -- the iron vein by the mouth of that cave (MiningConfig.SPOTS); two more stand inside
	H.FORGE,
}

-- ---------------------------------------------------------------------------------------------------------------
-- Sanctuary Village ground (docs/design/SANCTUARY_VILLAGE_PLAN.md section 2). H.groundY(x, z) is the height the
-- hillside adds to the old flat world at any point of the map: flat terraces inside the hub, slopes down to 0 at its
-- west, east and south edges, the cliff behind the Book Tower and the mountain north of it. It is 0 everywhere
-- else, so the overworld (pads, lakes, rivers) keeps its old heights. Pure: WorldHeight adds it to its own profile,
-- VillageLift moves the built hub by it, HubGround.spec checks it.
local SQRT2 = math.sqrt(2)

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Terrace level at a point, before the outer slopes cut it. Every step between two levels is a retaining wall
-- (H.TERRACE_EDGES).
local function terrace(x: number, z: number): number
	if z < -176 then
		if math.abs(x) <= 124 then
			return L.lobby
		end
		-- studs north-west of the north-east avenue's centreline; the avenue and all east of it stay at the Common's level
		local d = if x < 0 then math.huge else (-z - x) / SQRT2
		if d <= 30 then
			return L.common
		end
		return if z < -260 and d > 90 then L.upper2 else L.upper1
	end
	if z > -150 then
		if x > 331 then
			return L.eastLow
		end
		if x > 283 or (x > 196 and z > 22 and z < 210) then
			return L.eastMid
		end
	end
	return L.common
end

-- The east avenue ramps through the two east terrace lines: 40 -> 34 over x 215..271, 34 -> 28 over x 331..387.
local function eastAvenue(x: number): number
	return L.common - 6 * math.clamp((x - 215) / 56, 0, 1) - 6 * math.clamp((x - 331) / 56, 0, 1)
end

-- A level rectangle (x0, z0, x1, z1) at height y, blended into the ground `g` over `blend` studs around it.
local function flat(
	g: number,
	x: number,
	z: number,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y: number,
	blend: number
): number
	local dx = math.max(x0 - x, 0, x - x1)
	local dz = math.max(z0 - z, 0, z - z1)
	local d = math.sqrt(dx * dx + dz * dz)
	return if d >= blend then g else lerp(y, g, smooth(0, blend, d))
end

-- Height of a ridge whose crest runs from a (height ay) to b (height by): flat for `half` studs each side, then
-- falling at slope k. Negative far away.
local function ridge(
	x: number,
	z: number,
	a: Vector2,
	ay: number,
	b: Vector2,
	by: number,
	half: number,
	k: number
): number
	local dx, dz = b.X - a.X, b.Y - a.Y
	local u = math.clamp(((x - a.X) * dx + (z - a.Y) * dz) / (dx * dx + dz * dz), 0, 1)
	local ex, ez = x - (a.X + dx * u), z - (a.Y + dz * u)
	return ay + (by - ay) * u - k * math.max(math.sqrt(ex * ex + ez * ez) - half, 0)
end

-- The mountain. Its head is a mesa above the cliff: `CLIFF` is the top of the cliff at the hub's north edge. The
-- north road of WorldLayout.ROADS starts there and runs down the north-west ridge at TRAIL_SLOPE (14 degrees); the
-- summit ridge climbs north-east from a saddle on the mesa's rim (clear of the road) to `SUMMIT`.
local CLIFF = V2(0, -560)
local SUMMIT = V2(160, -1000)
local SADDLE = CLIFF + (SUMMIT - CLIFF).Unit * 150
local TRAIL = { CLIFF, V2(-300, -1200), V2(-600, -2000) } -- the first points of that road
local TRAIL_SLOPE = 0.25
local FOOT = 40 -- the last FOOT studs of height ease out, so the mountain meets the meadow without a crease
local trailMidY = L.cliffTop - TRAIL_SLOPE * (TRAIL[2] - TRAIL[1]).Magnitude
local trailEnd = TRAIL[2] + (TRAIL[3] - TRAIL[2]).Unit * ((trailMidY + FOOT) / TRAIL_SLOPE)
-- where the first leg would reach the meadow if it ran straight on: each leg's ridge keeps falling past the bend
local trailRun = TRAIL[1] + (TRAIL[2] - TRAIL[1]).Unit * ((L.cliffTop + FOOT) / TRAIL_SLOPE)
H.TRAIL = { TRAIL[1], TRAIL[2], trailEnd } -- the ridge that carries the road down to the meadow

local function mountain(x: number, z: number): number
	local dx, dz = x - CLIFF.X, z - CLIFF.Y
	local d = math.sqrt(dx * dx + dz * dz)
	-- mesa: a gentle top 150 studs around, then the rock face (63 degrees)
	local raw = if d <= 150 then L.cliffTop - 0.26 * d else L.cliffTop - 39 - 2 * (d - 150)
	raw = math.max(
		raw,
		ridge(x, z, TRAIL[1], L.cliffTop, trailRun, -FOOT, 14, 1.2),
		ridge(x, z, TRAIL[2], trailMidY, trailEnd, -FOOT, 14, 1.2),
		ridge(x, z, SADDLE, L.cliffTop - 39, SUMMIT, L.summit, 20, 1.2)
	)
	if raw >= FOOT then
		return raw
	elseif raw > -FOOT then
		return (raw + FOOT) ^ 2 / (4 * FOOT)
	end
	return 0
end

function H.groundY(x: number, z: number): number
	if x <= -640 or x >= 640 or z >= 560 or z <= -1700 then
		return 0 -- nothing of the hillside or the mountain reaches this far (the spec checks the border)
	end
	local t = terrace(x, z)
	local az = math.abs(z)
	if x > 130 and az < 32 then
		t = lerp(eastAvenue(x), t, smooth(22, 32, az))
	end
	-- outer slopes: west 15.7 degrees, east 14.9, south 5.7, north 16.7; each reaches 0 at or just outside the hub edge
	local g = math.max(math.min(t, (x + 550) * 40 / 142, (550 - x) * 28 / 105, (550 - z) * 0.1, (z + 640) * 0.3), 0)
	if z >= 240 then
		-- the playground terrace: cut into the hill behind a wall on its north side, banked out on the other three
		g = flat(g, x, z, 118, 240, 456, 492, L.playground, 56)
	end
	g = flat(g, x, z, -494, -224, -436, -34, L.overlook, 12)
	g = flat(g, x, z, -42, 416, -34, 424, 13, 10) -- rune stone 4, beside the south avenue
	local tower = H.BOOK_TOWER
	local towerD2 = x * x + (z - tower.c.Y) ^ 2
	if towerD2 <= tower.baseR ^ 2 then
		-- the tower's foundation drum fills this disc from the forecourt's level up to the lobby floor: the cliff
		-- behind is cut away, and under the lobby floor the ground stays 4 lower so it never shows through
		if towerD2 <= (tower.lobby.r + 4) ^ 2 then
			g = L.lobby - 4
		end
	elseif z < -280 then
		g = math.max(g, mountain(x, z))
	end
	return g
end

-- Retaining walls: the ground is topY on one side of the line and bottomY on the other. Where an outer slope cuts a
-- terrace the wall tapers out and is not listed (nor the tapering ends of the playground's wall); nor are the banks
-- beside the east avenue's two ramps and around the Overlook and the playground's west, south and east sides. Those
-- banks are steeper than a path may be: no route runs over them. WorldTerrain samples the ground every 8 studs, so
-- in the terrain each wall is a ramp up to 8 studs wide across its line: wall pieces have to cover that. `back`
-- caps how far a wall reaches into its upper terrace where something is built there (HubTerraces).
local D30, D90 = 30 * SQRT2, 90 * SQRT2 -- the two north-east walls run parallel to the avenue: x = -z - D
H.TERRACE_EDGES = {
	-- the lobby's front wall, either side of the tower's facade plinths (they hold the terrace for |x| <= 70)
	{ points = { V2(-124, -176), V2(-70, -176) }, topY = L.lobby, bottomY = L.common },
	{ points = { V2(70, -176), V2(124, -176) }, topY = L.lobby, bottomY = L.common },
	{ points = { V2(-124, -176), V2(-124, -260) }, topY = L.lobby, bottomY = L.upper1 },
	{ points = { V2(124, -176), V2(124, -260) }, topY = L.lobby, bottomY = L.upper1 },
	{ points = { V2(-124, -260), V2(-124, -366) }, topY = L.upper2, bottomY = L.lobby },
	{ points = { V2(124, -260), V2(124, -366) }, topY = L.upper2, bottomY = L.lobby },
	{ points = { V2(-124, -176), V2(-378, -176) }, topY = L.upper1, bottomY = L.common },
	{ points = { V2(-124, -260), V2(-320, -260) }, topY = L.upper2, bottomY = L.upper1 },
	{
		points = { V2(124, -176), V2(176 - D30, -176), V2(366, -366 - D30) },
		topY = L.upper1,
		bottomY = L.common,
	},
	{
		points = { V2(124, -260), V2(260 - D90, -260), V2(296, -296 - D90) },
		topY = L.upper2,
		bottomY = L.upper1,
	},
	{ points = { V2(283, -150), V2(331, -150) }, topY = L.common, bottomY = L.eastMid },
	{ points = { V2(331, -150), V2(398, -150) }, topY = L.common, bottomY = L.eastLow },
	{ points = { V2(283, -150), V2(283, -34) }, topY = L.common, bottomY = L.eastMid },
	{ points = { V2(331, -150), V2(331, -34) }, topY = L.eastMid, bottomY = L.eastLow },
	{ points = { V2(331, 34), V2(331, 196) }, topY = L.eastMid, bottomY = L.eastLow },
	{ points = { V2(196, 34), V2(196, 150) }, topY = L.common, bottomY = L.eastMid }, -- training yard, west side
	{ points = { V2(196, 27), V2(215, 27) }, topY = L.common, bottomY = L.eastMid, back = 3.5 }, -- and along the avenue, whose kerb is 3.8 behind it
	{ points = { V2(118, 240), V2(331, 240) }, topY = 31, bottomY = L.playground },
	{ points = { V2(331, 240), V2(445, 240) }, topY = L.eastLow, bottomY = L.playground },
} :: { { points: { Vector2 }, topY: number, bottomY: number, back: number? } }

-- Stairs through those walls. `at` is the top of the flight, on the wall; `yaw` is the way up (degrees clockwise
-- from north); the flight runs 2 studs per stud of rise back from `at`, onto the lower terrace.
H.STAIRS = {
	{ at = V2(0, -172), yaw = 0, fromY = L.common, toY = L.lobby, width = 48 }, -- BOOK_TOWER.stairs, already built: its top is on the tower's foundation, 4 short of the wall
	{ at = V2(-250, -176), yaw = 0, fromY = L.common, toY = L.upper1, width = 16 },
	{ at = V2(-250, -260), yaw = 0, fromY = L.upper1, toY = L.upper2, width = 16 },
	{ at = V2(-124, -218), yaw = 90, fromY = L.upper1, toY = L.lobby, width = 12 },
	{ at = V2(-124, -300), yaw = 270, fromY = L.lobby, toY = L.upper2, width = 12 },
	{ at = V2(124, -218), yaw = 270, fromY = L.upper1, toY = L.lobby, width = 12 },
	{ at = V2(124, -300), yaw = 90, fromY = L.lobby, toY = L.upper2, width = 12 },
	{ at = V2(230 - D30, -230), yaw = 315, fromY = L.common, toY = L.upper1, width = 16 }, -- off the north-east avenue
	{ at = V2(340 - D90, -340), yaw = 315, fromY = L.upper1, toY = L.upper2, width = 12 },
	{ at = V2(283, -125), yaw = 270, fromY = L.eastMid, toY = L.common, width = 12 },
	{ at = V2(331, -141), yaw = 270, fromY = L.eastLow, toY = L.eastMid, width = 12 },
	{ at = V2(331, 110), yaw = 270, fromY = L.eastLow, toY = L.eastMid, width = 12 },
	{ at = V2(307, -150), yaw = 0, fromY = L.eastMid, toY = L.common, width = 12 },
	{ at = V2(300, 240), yaw = 0, fromY = L.playground, toY = 31, width = 12 },
} :: { { at: Vector2, yaw: number, fromY: number, toY: number, width: number } }

-- The stream: from a spring at the cliff foot, over the north-east terraces, between the shrine and the inn, along
-- the training yard and down into the pond. WorldHeight carves it with its river profile: the water lies 2 under
-- the bank and is `depth` deep. Two points 4 studs apart mark a fall over a wall. `levels` is the water level at
-- each point. The straight reaches lie on WorldTerrain's 8-stud sample lines, so the bed is cut to its full depth.
H.STREAM = {
	width = 10,
	depth = 3,
	points = {
		V2(168, -402),
		V2(168, -297.3),
		V2(168, -293.3),
		V2(168, -212.5),
		V2(168, -208.4),
		V2(158, -178),
		V2(178, -158),
		V2(192, -136),
		V2(192, 24),
		V2(184, 33),
		V2(184, 150),
		V2(184, 214),
		V2(240, 222),
		V2(240, 239),
		V2(240, 241),
		V2(240, 262),
		V2(244, 300),
		V2(258, 345),
		V2(286, 370),
	},
	levels = {} :: { number },
}
for i, p in H.STREAM.points do
	local level = H.groundY(p.X, p.Y) - 2
	H.STREAM.levels[i] = if i == 1 then level else math.min(level, H.STREAM.levels[i - 1])
end
H.STREAM.levels[#H.STREAM.points] = H.groundY(H.POND.c.X, H.POND.c.Y) + H.POND.waterY -- it ends in the pond

-- Wooden footbridges where the stream crosses a path: centre, the way the deck runs (yaw), length of the deck.
H.FOOTBRIDGES = {
	{ at = V2(168, -168), yaw = 45, span = 14 }, -- north-east avenue
	{ at = V2(192, 0), yaw = 90, span = 14 }, -- east avenue
	{ at = V2(250, 320), yaw = 90, span = 14 }, -- playground, bell tower to the pond
}

return H

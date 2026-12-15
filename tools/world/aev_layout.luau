--!strict
-- Aevrathos Week-1 layout: every point of interest, the river and road lines, and the ground height h(x, z) that
-- aev_terrain writes and aev_greybox stands buildings on (docs/design/REBUILD_PLAN.md §3). North is world -Z.
local L = {}

L.HUB_Y = 20 -- hub plateau
L.WATER_Y = 4 -- river and lake surface
L.BED_Y = -2
L.HUB_FLAT = 96 -- studs from the origin the plateau stays flat (v2: was 118, the hub read small on an empty plateau)

-- Terrain box written voxel by voxel; everything outside is coarse fill (aev_terrain).
L.BOX_MIN = Vector2.new(-480, -1320)
L.BOX_MAX = Vector2.new(560, 340)
L.Y_MIN = -16
L.Y_MAX = 140

local V = Vector2.new

-- Lake under the castle waterfall, then the river south and west past the hub into the western fog.
L.LAKE = { c = V(420, -1185), r = 80 }
L.RIVER = {
	V(420, -1185),
	V(380, -1110),
	V(300, -990),
	V(330, -860),
	V(400, -700),
	V(410, -500),
	V(380, -330),
	V(320, -200),
	V(200, -160),
	V(60, -152),
	V(-40, -150),
	V(-180, -162),
	V(-330, -110),
	V(-420, 0),
	V(-520, 60),
}

-- Dirt roads (stone kerbs later). The main road runs gate → bridge → camp → arena → broken bridge.
L.ROADS = {
	{ V(80, -196), V(110, -250), V(150, -330), V(155, -400), V(120, -500), V(80, -600), V(62, -650) },
	{ V(62, -650), V(150, -700), V(200, -800), V(245, -900) }, -- around the arena's east side to the broken bridge
	{ V(110, -250), V(170, -235), V(225, -240) }, -- farm
	{ V(150, -330), V(20, -380), V(-110, -410), V(-140, -420) }, -- standing stones
	{ V(-160, -440), V(-210, -540), V(-245, -590) }, -- watchtower
	{ V(140, -450), V(230, -520), V(285, -555) }, -- crystal grove
}
-- Hub avenues (cobble), drawn from the plaza edge.
L.AVENUES = {
	{ V(0, 40), V(0, 90) }, -- south to the kiosk and the overlook
	{ V(21, -37), V(37, -84) }, -- north-east to the gate, on the bearing gate -> castle so the castle shows through it
	{ V(-6, -40), V(-11, -56) }, -- north to the book tower stairs
	{ V(-40, 0), V(-46, 3) }, -- west to the forge
	{ V(40, 0), V(48, 4) }, -- east to the guild hall
}

-- Points of interest (x, z). y comes from L.height unless the builder lifts it.
L.POI = {
	gazebo = V(0, 0),
	kiosk = V(0, 52),
	overlook = V(0, 88),
	forge = V(-60, 4),
	potion = V(-48, -42),
	questBoard = V(-36, 48),
	tavern = V(58, -36),
	guild = V(70, 12),
	yard = V(42, 58),
	bookTower = V(-14, -86), -- right behind the gazebo on a raised terrace, as in the concept
	gate = V(40, -94),
	bridgeA = V(46, -108),
	bridgeB = V(80, -196),
	farm = V(230, -240),
	camp = V(170, -380),
	stones = V(-160, -420),
	watchtower = V(-250, -610),
	grove = V(300, -560),
	arena = V(60, -760),
	arenaGate = V(60, -640),
	brokenBridge = V(260, -920),
	waterfall = V(420, -1250),
	castle = V(450, -1350),
	volcano = V(-1500, -1500),
	worldTree = V(1400, -1300),
}

-- Walk limits (Gate 1, 2026-12-15: the old 900 x 1320 box left half the land empty). Each line is the centre of a
-- 12-thick invisible FrontierSeal wall. The east line runs in the river, 30 east of its centreline, so nothing past
-- the broken-bridge seal is walkable; the hub island closes at x = +-215 and crosses the river so no one swims round.
L.WALLS = {
	{ region = "noctis", line = { V(-310, -810), V(-310, -200), V(-215, -200), V(-215, 222) } },
	{ region = "sea", line = { V(-215, 222), V(215, 222) } },
	{
		region = "cyber",
		line = {
			V(215, 222),
			V(215, -190),
			V(350, -200),
			V(410, -330),
			V(440, -500),
			V(430, -700),
			V(360, -860),
			V(337, -960),
		},
	},
	{ region = "solarian", line = { V(337, -960), V(-60, -960), V(-60, -810), V(-310, -810) } },
}
-- Frontier sign seals, just inside the walls; wide = the sign faces north-south (40 along x).
L.SIGNS = {
	{ region = "noctis", at = V(-208, 20), wide = false },
	{ region = "noctis", at = V(-303, -420), wide = false },
	{ region = "cyber", at = V(208, 20), wide = false },
	{ region = "cyber", at = V(431, -560), wide = false },
	{ region = "sea", at = V(0, 215), wide = true },
	{ region = "solarian", at = V(150, -953), wide = true },
}
-- No trees on the sight line from the gate over the bridge (the waymark and the castle stay in view).
L.GATE_SIGHT = { V(38, -84), V(80, -196) }
-- Flat clearings kept free for encounters later (no trees).
L.CLEARINGS = { V(60, -300), V(230, -440), V(-40, -520), V(160, -620) }
L.CLEARING_R = 24

-- Flat pads: { centre, radius of the flat top, y, radius where it is back to the land around }.
L.PADS = {
	{ c = L.POI.bridgeB, r = 14, y = 16, out = 40 },
	{ c = L.POI.farm, r = 52, y = 18, out = 90 },
	{ c = L.POI.camp, r = 36, y = 18, out = 80 },
	{ c = L.POI.stones, r = 30, y = 30, out = 70 },
	{ c = L.POI.watchtower, r = 22, y = 40, out = 75 },
	{ c = L.POI.grove, r = 32, y = 22, out = 70 },
	{ c = L.POI.arenaGate, r = 16, y = 22, out = 40 },
	{ c = L.POI.brokenBridge, r = 20, y = 14, out = 50 },
}

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end
L.smooth = smooth

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Distance from p to a polyline.
function L.lineDistance(p: Vector2, line: { Vector2 }): number
	local best = math.huge
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local ab = b - a
		local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		best = math.min(best, (p - (a + ab * t)).Magnitude)
	end
	return best
end

function L.riverDistance(p: Vector2): number
	return math.min(L.lineDistance(p, L.RIVER), math.max((p - L.LAKE.c).Magnitude - L.LAKE.r, 0))
end

function L.roadDistance(p: Vector2): number
	local best = math.huge
	for _, road in L.ROADS do
		best = math.min(best, L.lineDistance(p, road))
	end
	return best
end

function L.avenueDistance(p: Vector2): number
	local best = math.huge
	for _, avenue in L.AVENUES do
		best = math.min(best, L.lineDistance(p, avenue))
	end
	return best
end

-- Rolling meadows, 14-36.
local function land(x: number, z: number): number
	return 24 + 16 * math.noise(x / 260, z / 260, 0.37) + 6 * math.noise(x / 70, z / 70, 4.1)
end

-- Water fills the river corridor and the south valley under the overlook up to WATER_Y.
function L.isWater(x: number, z: number): boolean
	return L.riverDistance(V(x, z)) < 34 or (z > L.HUB_FLAT + 8 and z < 300)
end

-- Ground height at (x, z) before rounding to voxels.
function L.height(x: number, z: number): number
	local p = V(x, z)
	local h = land(x, z)

	-- Edges: western forest hills, eastern cliffs, northern climb to the castle shelf, southern hills.
	local west = 52 + 18 * math.noise(x / 90, z / 90, 7.7)
	h = lerp(h, west, smooth(-290, -370, x))
	h = lerp(h, west, smooth(-810, -880, z) * smooth(-50, -120, x)) -- north-west corner behind the z -810 wall
	h = lerp(h, 105 + 12 * math.noise(x / 80, z / 80, 2.2), smooth(470, 520, x))
	h = lerp(h, 70 + 20 * math.noise(x / 120, z / 120, 9.1), smooth(-960, -1070, z))
	h = lerp(h, 50 + 10 * math.noise(x / 100, z / 100, 5.3), smooth(200, 260, z))

	-- Hub island bluffs past x = +-215, south of the river.
	h = lerp(h, 46 + 8 * math.noise(x / 60, z / 60, 3.3), smooth(200, 250, math.abs(x)) * smooth(-150, -110, z))

	-- Hub plateau, and the south cliff under the overlook down to a valley.
	local r = p.Magnitude
	h = lerp(h, L.HUB_Y, 1 - smooth(L.HUB_FLAT, L.HUB_FLAT + 50, r))
	local valley = lerp(-6, 50, smooth(170, 250, z)) -- the far shore rises steep to the south wall
	local cliffEnd = L.HUB_FLAT + 6 + math.max(0, math.abs(x) - 60) * 0.8
	h = lerp(h, valley, smooth(L.HUB_FLAT - 2, cliffEnd, z) * (1 - smooth(150, 220, math.abs(x))))

	-- Flat pads for the points of interest.
	for _, pad in L.PADS do
		local d = (p - pad.c).Magnitude
		if d < pad.out then
			h = lerp(pad.y, h, smooth(pad.r, pad.out, d))
		end
	end

	-- Boss arena: a bowl with a ramp in from the south.
	local a = p - L.POI.arena
	local ra = a.Magnitude
	if ra < 140 then
		local bowl = if ra < 60
			then 8
			elseif ra < 90 then lerp(8, 26, smooth(60, 90, ra))
			else lerp(26, h, smooth(90, 140, ra))
		if a.Y > 0 and math.abs(a.X) < 12 and ra < 120 then
			bowl = math.min(bowl, 8 + math.max(0, ra - 60) * 0.24)
		end
		h = bowl
	end

	-- River bed and banks carve last.
	local d = L.riverDistance(p)
	if d < 32 then
		h = lerp(L.BED_Y, h, smooth(10, 32, d))
	end
	-- The castle shelf comes after the carve, so the lake stops at the cliff foot under the waterfall.
	return lerp(h, 132, smooth(-1238, -1252, z) * smooth(180, 230, x) * smooth(720, 660, x))
end

return L

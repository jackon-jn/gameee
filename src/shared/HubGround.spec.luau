--!strict
-- Headless spec for the Sanctuary Village ground (`lune run test`): HubLayout.groundY with its terraces, walls,
-- stairs, stream and mountain, and that all of it leaves the WorldLayout sites on their old ground.
local HubLayout = require(script.Parent.HubLayout)
local WorldLayout = require(script.Parent.WorldLayout)

local V2 = Vector2.new
local groundY = HubLayout.groundY
local L = HubLayout.LEVELS
local MAX_SLOPE = math.tan(math.rad(18)) + 1e-6
local STEP = 2
local EPS = 1e-6

local function at(p: Vector2): number
	return groundY(p.X, p.Y)
end

-- On the flight of a listed stair (one step of margin each end): the only place a path may cross a wall.
local function onStair(p: Vector2): boolean
	for _, s in HubLayout.STAIRS do
		local up = HubLayout.polar(1, s.yaw)
		local rel = s.at - p
		local back = rel.X * up.X + rel.Y * up.Y -- studs down the flight from its top
		local across = math.abs(rel.X * up.Y - rel.Y * up.X)
		if back >= -STEP and back <= 2 * (s.toY - s.fromY) + STEP and across <= s.width / 2 then
			return true
		end
	end
	return false
end

-- The steepest 2-stud step along a polyline, steps on a stair left out, and where it is.
local function steepest(points: { Vector2 }): (number, Vector2)
	local worst, where = 0, points[1]
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local len = (b - a).Magnitude
		local n = math.ceil(len / STEP)
		local prev = a
		for k = 1, n do
			local p = a + (b - a) * (k / n)
			local slope = math.abs(at(p) - at(prev)) / (len / n)
			if slope > worst and not (onStair(p) or onStair(prev)) then
				worst, where = slope, p
			end
			prev = p
		end
	end
	return worst, where
end

local function walkable(name: string, points: { Vector2 })
	local worst, where = steepest(points)
	assert(worst <= MAX_SLOPE, `{name}: slope {worst} at ({where.X}, {where.Y}) is over 18 degrees`)
end

-- One flat height under a whole rectangle, sampled every stud (edges included); returns it.
local function flatRect(name: string, x0: number, z0: number, x1: number, z1: number, y: number?): number
	local lo, hi = math.huge, -math.huge
	local nx, nz = math.ceil(x1 - x0), math.ceil(z1 - z0)
	for i = 0, nx do
		for j = 0, nz do
			local h = groundY(x0 + (x1 - x0) * i / nx, z0 + (z1 - z0) * j / nz)
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
	end
	assert(hi - lo < EPS, `{name}: the ground runs from {lo} to {hi} under it`)
	assert(y == nil or math.abs(lo - y) < EPS, `{name}: stands at {lo}, not {y}`)
	return lo
end

-- Calls fn for every whole-stud point of a disc.
local function eachInDisc(c: Vector2, r: number, step: number, fn: (number, number) -> ())
	for x = c.X - r, c.X + r, step do
		for z = c.Y - r, c.Y + r, step do
			if (x - c.X) ^ 2 + (z - c.Y) ^ 2 <= r * r then
				fn(x, z)
			end
		end
	end
end

local function flatDisc(name: string, c: Vector2, r: number, y: number)
	eachInDisc(c, r, 1, function(x, z)
		assert(math.abs(groundY(x, z) - y) < EPS, `{name}: ground {groundY(x, z)} at ({x}, {z}), not {y}`)
	end)
end

-- The hillside adds nothing here, so WorldHeight (old profile + groundY) keeps the old ground.
local function untouched(name: string, c: Vector2, r: number)
	eachInDisc(c, r, 8, function(x, z)
		assert(groundY(x, z) == 0, `{name}: the village ground reaches ({x}, {z})`)
	end)
end

local function untouchedAlong(name: string, points: { Vector2 }, closed: boolean, half: number)
	for i = 1, if closed then #points else #points - 1 do
		local a, b = points[i], points[i % #points + 1]
		local len = (b - a).Magnitude
		local dir = (b - a) / len
		local side = V2(-dir.Y, dir.X)
		for s = 0, len, 8 do
			for _, o in { -half, 0, half } do
				local p = a + dir * s + side * o
				assert(at(p) == 0, `{name}: the village ground reaches ({p.X}, {p.Y})`)
			end
		end
	end
end

-- Distance from p to a polyline.
local function distanceTo(points: { Vector2 }, p: Vector2): number
	local best = math.huge
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local d = b - a
		local u = math.clamp(((p.X - a.X) * d.X + (p.Y - a.Y) * d.Y) / (d.X * d.X + d.Y * d.Y), 0, 1)
		best = math.min(best, (p - (a + d * u)).Magnitude)
	end
	return best
end

-- Buildings and yards as built (centre x, z, size x, z) and the terrace each stands on.
local FOOTPRINTS: { { any } } = {
	{ "Blacksmith", -250, -91, 91, 75, L.common },
	{ "ForgeYard", -250, -41, 87, 36, L.common },
	{ "PotionShop", -240, 81, 71, 62, L.common },
	{ "MountStable", -372, 78, 67, 49, L.common },
	{ "StableYard", -367, 44, 69, 27, L.common },
	{ "Civic", -251, 0, 181, 78, L.common },
	{ "Tavern", 242, -79, 75, 66, L.common },
	{ "GuildHall", 390, -91, 103, 82, L.eastLow },
	{ "BloodlineShrine", 170, -54, 24, 34, L.common },
	{ "IslandPortal", 306, -36, 38, 14, L.eastMid },
	{ "TrainingYard", 254, 112, 109, 157, L.eastMid },
}

-- What HubPlayground and HubSecrets build (x0, z0, x1, z1, read from those builders): VillageLift moves each as one
-- piece, so each needs one height under it.
local FEATURES: { { any } } = {
	{ "BellTower", 126, 276, 174, 324, L.playground },
	{ "BellTowerStair", 173, 313, 234, 327, L.playground },
	{ "Lookout", 430, 252, 450, 310, L.playground },
	{ "DiveCliff", 312, 266, 348, 345, L.playground },
	{ "ZipLanding", 293, 345, 307, 359, L.playground },
	{ "ZipHay", 368, 368, 376, 376, L.playground },
	{ "Dock", 260, 396, 308, 404, L.playground },
	{ "Updraft", 143, 260, 157, 274, L.playground },
	{ "GhostPier", 371, 437, 381, 446, L.playground },
	{ "Awning1", 202, 244, 218, 256, L.playground },
	{ "Awning2", 254, 256, 270, 268, L.playground },
	{ "Awning3", 412, 294, 428, 306, L.playground },
	{ "Awning4", 192, 424, 208, 436, L.playground },
	{ "Awning5", 262, 474, 278, 486, L.playground },
	{ "Awning6", 402, 444, 418, 456, L.playground },
	{ "PhotoSpot2", 269, 393, 283, 407, L.playground },
	{ "RuneStone5", 122, 288, 130, 296, L.playground },
	{ "RuneStone4", -42, 416, -34, 424, 13 },
	{ "RuneStone1", -120, -174, -112, -166, L.common },
	{ "RuneStone2", -254, -138, -246, -130, L.common },
	{ "RuneStone3", -304, 46, -296, 54, L.common },
	{ "PhotoSpot1", -107, 93, -93, 107, L.common },
	{ "Overlook", -494, -224, -436, -34, L.overlook },
}

-- Ways to every door and into every quarter that have no stairs on them.
local ROUTES: { [string]: { Vector2 } } = {
	tavern = { V2(228, 0), V2(228, -39), V2(242, -46) },
	trainingYard = { V2(256, 0), V2(256, 40) },
	guildHall = { V2(390, 0), V2(390, -50) },
	islandPortal = { V2(306, 0), V2(306, -29) },
	blacksmith = { V2(-250, 0), V2(-250, -53) },
	potionShop = { V2(-240, 0), V2(-240, 50) },
	mountStable = { V2(-372, 0), V2(-372, 54) },
	overlook = { V2(-440, 0), V2(-440, -200), V2(-470, -200) },
	lawn = { V2(-300, 0), V2(-300, 340) },
	playgroundFromSouthAvenue = { V2(0, 390), V2(150, 390), V2(150, 330) },
	bellTowerFromSouthAvenue = { V2(0, 330), V2(150, 330) },
	pondFromSouthAvenue = { V2(0, 450), V2(200, 450) },
	playgroundFromSouth = { V2(300, 540), V2(300, 470) },
	playgroundFromEast = { V2(520, 400), V2(430, 400) },
	northWestTerraceToMeadow = { V2(-300, -300), V2(-300, -700) },
}

return function()
	local tower = HubLayout.BOOK_TOWER
	local function inTower(p: Vector2): boolean
		return (p - tower.c).Magnitude <= tower.baseR
	end

	-- gazebo: 8 columns, none on the north-south line
	local angles = HubLayout.GAZEBO.columnAngles
	assert(#angles == 8, "the gazebo has 8 columns")
	for k, a in angles do
		assert(a == 22.5 + 45 * (k - 1), `gazebo column {k} stands at {a} degrees`)
	end

	-- the Village Common, the gazebo on it, the forecourt and VillageLift's anchor for the Book Tower
	flatDisc("Common", Vector2.zero, 150, L.common)
	assert(HubLayout.GAZEBO.stepRadii[1] <= 150 and HubLayout.PLAZA_R <= 150, "gazebo and plaza lie on the Common")
	local court = HubLayout.FORECOURT
	flatRect("Forecourt", court.x0, court.z0, court.x1, court.z1, L.common)
	assert(groundY(0, -147) == L.common, "the Book Tower's anchor is on the forecourt")

	for _, f in FOOTPRINTS do
		flatRect(f[1], f[2] - f[4] / 2, f[3] - f[5] / 2, f[2] + f[4] / 2, f[3] + f[5] / 2, f[6])
	end
	for _, f in FEATURES do
		flatRect(f[1], f[2], f[3], f[4], f[5], f[6])
	end
	local pond = HubLayout.POND
	flatDisc("Pond and its rim", pond.c, pond.r + 14, L.playground)
	assert(L.playground + pond.waterY < L.eastLow, "the pond lies below every terrace")

	-- Book Tower: its foundation stands on the forecourt at the front; behind that line the ground is the lobby
	-- terrace, sunk 4 under the lobby floor; no wall and no cliff inside the disc
	assert(L.lobby == L.common + tower.lobby.floorY, "the lobby terrace is the lobby floor")
	eachInDisc(tower.c, tower.baseR, 1, function(x, z)
		local h = groundY(x, z)
		local r = math.sqrt(x * x + (z - tower.c.Y) ^ 2)
		local want = if z >= -176 then L.common elseif r <= tower.lobby.r + 4 then L.lobby - 4 else L.lobby
		assert(h == want, `Book Tower: ground {h} at ({x}, {z}), not {want}`)
	end)

	-- avenues (centreline and both kerbs), world roads, the mountain road's ridge and the stair-free routes
	for name, avenue in HubLayout.AVENUES :: { [string]: { from: Vector2, to: Vector2, width: number } } do
		local dir = (avenue.to - avenue.from).Unit
		local side = V2(-dir.Y, dir.X) * (avenue.width / 2)
		walkable(`{name} avenue`, { avenue.from, avenue.to })
		walkable(`{name} avenue kerb`, { avenue.from + side, avenue.to + side })
		walkable(`{name} avenue kerb`, { avenue.from - side, avenue.to - side })
	end
	for i, road in WorldLayout.ROADS do
		walkable(`world road {i}`, road.points)
	end
	walkable("mountain road", HubLayout.TRAIL)
	for name, points in ROUTES do
		walkable(name, points)
	end
	-- the checker does see a wall: the same line as stairs 2 and 3, 40 studs to their west
	walkable("north-west stairs", { V2(-250, -120), V2(-250, -300) })
	assert(steepest({ V2(-290, -120), V2(-290, -300) }) > 1, "a wall away from the stairs must fail the slope check")

	-- the three roads leave the hub at ground 0, and the north-east one at the Common's level
	for o = -22, 22, 2 do
		for _, p in { V2(o, HubLayout.HALF), V2(HubLayout.HALF, o), V2(-HubLayout.HALF, o) } do
			assert(at(p) >= 0 and at(p) <= 1, `hub edge: ground {at(p)} at ({p.X}, {p.Y})`)
		end
	end
	assert(at(HubLayout.AVENUES.northEast.to) == L.common, "the north-east avenue stays on the Common's level")
	assert(at(HubLayout.AVENUES.northEast.to) == at(WorldLayout.ROADS[1].points[1]), "and meets its world road")

	-- retaining walls: topY on one side, bottomY on the other, all along
	for i, edge in HubLayout.TERRACE_EDGES do
		assert(edge.topY > edge.bottomY, `edge {i}: top above bottom`)
		for s = 1, #edge.points - 1 do
			local a, b = edge.points[s], edge.points[s + 1]
			local len = (b - a).Magnitude
			local dir = (b - a) / len
			local side = V2(-dir.Y, dir.X) * 3
			for t = 3, len - 3, 2 do
				local p = a + dir * t
				local y1, y2 = at(p + side), at(p - side)
				assert(
					math.abs(math.max(y1, y2) - edge.topY) <= 1 and math.abs(math.min(y1, y2) - edge.bottomY) <= 1,
					`edge {i}: ground {y1} and {y2} beside ({p.X}, {p.Y}), not {edge.topY} and {edge.bottomY}`
				)
			end
		end
	end

	-- stairs: the foot on fromY, the ground past the top on toY, and nothing too steep on the way but the flight.
	-- The Book Tower's own stairs end on its foundation drum, which carries the lobby floor (checked above).
	for i, s in HubLayout.STAIRS do
		local up = HubLayout.polar(1, s.yaw)
		local run = 2 * (s.toY - s.fromY)
		local side = V2(-up.Y, up.X)
		assert(s.toY > s.fromY and s.width >= 12, `stair {i}: rises and is wide enough`)
		for _, o in { -s.width / 2, 0, s.width / 2 } do
			local foot = s.at - up * (run + 1) + side * o
			assert(math.abs(at(foot) - s.fromY) <= 1, `stair {i}: foot on {at(foot)}, not {s.fromY}`)
			local top = s.at + up * 5 + side * o
			if not inTower(top) then
				assert(math.abs(at(top) - s.toY) <= 1, `stair {i}: top on {at(top)}, not {s.toY}`)
			end
		end
		if inTower(s.at + up * 5) then
			assert(s.toY == L.lobby and s.toY == L.common + tower.stairs.topY, `stair {i}: ends on the lobby floor`)
		else
			walkable(`stair {i}`, { s.at + up * 10, s.at - up * (run + 10) })
		end
	end

	-- stream: one level per point, falling, 2 under its bank, into the pond; clear of every building and yard
	local stream = HubLayout.STREAM
	assert(#stream.levels == #stream.points, "stream: a level per point")
	for i, p in stream.points do
		assert(stream.levels[i] <= at(p) - 2 + EPS, `stream point {i}: water {stream.levels[i]} on ground {at(p)}`)
		assert(i == 1 or stream.levels[i] <= stream.levels[i - 1], `stream point {i}: water runs uphill`)
	end
	assert((stream.points[#stream.points] - pond.c).Magnitude < pond.r, "stream: ends in the pond")
	assert(stream.levels[#stream.levels] == L.playground + pond.waterY, "stream: ends at the pond's water level")
	assert(stream.width >= 8 and stream.width <= 12 and stream.depth >= 3 and stream.depth <= 4, "stream: size")
	local bank = stream.width / 2 + 2
	for _, f in FOOTPRINTS do
		for x = f[2] - f[4] / 2, f[2] + f[4] / 2, 2 do
			for z = f[3] - f[5] / 2, f[3] + f[5] / 2, 2 do
				assert(distanceTo(stream.points, V2(x, z)) > bank, `stream: runs through {f[1]}`)
			end
		end
	end
	assert(distanceTo(stream.points, Vector2.zero) > 150 + bank, "stream: stays off the Common")
	for i, bridge in HubLayout.FOOTBRIDGES do
		assert(distanceTo(stream.points, bridge.at) <= 1, `footbridge {i}: not over the stream`)
		assert(bridge.span > stream.width, `footbridge {i}: spans the stream`)
	end

	-- the cliff behind the Book Tower and the mountain it belongs to
	assert(math.abs(groundY(0, -HubLayout.HALF) - L.cliffTop) <= 5, "the cliff reaches Y 240 at the north edge")
	assert(groundY(0, -330) < L.lobby + 1 and groundY(140, -320) <= L.upper2, "the cliff starts behind z -330")
	local top = 0
	for x = -640, 640, 8 do
		for z = -1700, 560, 8 do
			local h = groundY(x, z)
			assert(h >= 0, `ground below 0 at ({x}, {z})`)
			top = math.max(top, h)
		end
	end
	assert(math.abs(top - L.summit) <= 1, `the summit stands at {top}, not {L.summit}`)
	-- nothing is cut off where groundY stops looking
	for t = -1800, 700, 2 do
		assert(
			groundY(-639.9, t) == 0 and groundY(639.9, t) == 0 and groundY(t, 559.9) == 0 and groundY(t, -1699.9) == 0,
			`the ground has not reached 0 at the border, at {t}`
		)
	end

	-- WorldHeight adds groundY to the old world profile, so 0 means the old ground: every pad keeps its height (to
	-- the end of its blend and 50 beyond), and the mountain stays 200 clear of every site
	for _, pad in WorldLayout.PADS do
		untouched(`pad {pad.id}`, pad.c, pad.r + pad.blend + 50)
	end
	for id, p in WorldLayout.POI :: { [string]: Vector2 } do
		if id ~= "whisperdeepCave" then -- its mouth was laid out in the mountain's own skirt, on today's ground
			untouched(id, p, 200)
		end
	end
	for _, lake in WorldLayout.LAKES do
		untouched(lake.id, lake.c, lake.r * 1.6)
	end
	for _, river in WorldLayout.RIVERS do
		untouchedAlong(river.id, river.points, false, river.width * 1.2)
	end
	untouchedAlong("Golem circuit", WorldLayout.GOLEM.circuit, true, 40)
end

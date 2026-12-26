--!strict
-- Layout of the volcano (SpecialSites builds it): basalt columns and ash slopes in the open ring round Cinderhold, a
-- lava channel with a bridge, a marked walk through the ring, a broken crown on the keep, and the landing on the west
-- coast with its marked way to the keep. The keep itself stays as WorldLandmarks builds it, and nothing digs into the
-- ground: the channel lies on it between kerbs.
-- Bearings are world angles from the middle of the keep: 0 is east (+X), 90 is south (+Z).
local Sheet = require(script.Parent.SpecialSitesSheet)

local rgb, V3, V2 = Color3.fromRGB, Vector3.new, Vector2.new

local BASALT = {
	base = rgb(46, 43, 44),
	body = rgb(74, 48, 42),
	cap = rgb(120, 110, 108),
	accent = rgb(255, 140, 70),
	path = rgb(150, 138, 132),
	lava = rgb(150, 66, 14),
	lamp = rgb(255, 140, 70),
}

local WALK_R = 268 -- the walk runs between the obelisks (r 233) and the columns (r 318 and more)
local CHANNEL = 200 -- bearing of the lava channel
local BRIDGE = 7 -- height of the bridge deck

-- Bearing, distance, number of columns and height of the tallest. The gaps are for the ramp (45), the lava channel
-- (200) and the dragon skeleton with the brazier line (300 to 370).
local CLUSTERS = {
	{ 30, 408, 6, 62 },
	{ 61, 392, 7, 84 },
	{ 88, 350, 5, 38 },
	{ 112, 338, 7, 71 },
	{ 137, 362, 6, 52 },
	{ 161, 328, 8, 88 },
	{ 183, 366, 5, 44 },
	{ 219, 336, 7, 76 },
	{ 239, 360, 5, 34 },
	{ 258, 330, 7, 64 },
	{ 279, 368, 6, 82 },
}

local function polar(bearing: number, distance: number): Vector2
	return V2(math.cos(math.rad(bearing)), math.sin(math.rad(bearing))) * distance
end

local function volcano(ground: Sheet.Ground, centre: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local S = Sheet.new(CFrame.new(centre.X, 0, centre.Y), rows)
	local function floor(at: Vector2): number
		return ground(centre.X + at.X, centre.Y + at.Y)
	end

	for i, c in CLUSTERS do
		local bearing, tallest = c[1], c[4]
		local middle = polar(bearing, c[2])
		local out = 90 - bearing -- the turn that points +Z away from the keep
		-- One in the middle, the others packed round it 7.5 apart: they touch, so nobody gets stuck between two.
		local ring = 3.75 / math.sin(math.pi / (c[3] - 1))
		for k = 0, c[3] - 1 do
			local n = i * 10 + k
			local at = if k == 0 then middle else middle + polar(k * 360 / (c[3] - 1) + i * 23, ring)
			local tall = if k == 0 then tallest else tallest * Sheet.pick(n, 1, 0.28, 0.86)
			local wide = Sheet.pick(n, 2, 7.5, 10.5)
			local tone = if k % 3 == 1 then "body" else "base"
			S.box("BasaltColumn", "Mass", tone, at.X, floor(at) - 4, at.Y, wide, tall + 4, wide, {
				turn = out + Sheet.pick(n, 3, -28, 28),
				tilt = 3 + Sheet.pick(i, 4, 0, 6) + Sheet.pick(n, 5, -1.5, 1.5),
			})
		end
		-- Ash blown against the foot, out of the middle of the cluster: a slope to walk up, toward the keep or along the ring.
		local high = Sheet.pick(i, 6, 11, 17)
		local long = high * 2.4
		local toKeep = i % 3 ~= 0
		local step = if toKeep then -polar(bearing, 1) else polar(bearing + 90, 1)
		local at = middle + step * long / 2
		S.wedge("AshSlope", "Walk", "cap", at.X, floor(at) - 1, at.Y, Sheet.pick(i, 7, 24, 34), high + 1, long, {
			turn = if toKeep then out else out - 90 + 180,
		})
	end

	-- The lava channel from a pool at the foot of the rim to the moat, between kerbs 4 high.
	local out = 90 - CHANNEL
	local source, mouth = polar(CHANNEL, 384), polar(CHANNEL, 222)
	local y = floor(source)
	local mid = (source + mouth) / 2
	S.drum("LavaPool", "Danger", "lava", source.X, y - 1, source.Y, 3.4, 40, { loose = true, use = "Lava" })
	S.box("LavaChannel", "Danger", "lava", mid.X, y - 1, mid.Y, 14, 3, 162, { turn = out, loose = true, use = "Lava" })
	for side = -1, 1, 2 do
		for k = 0, 5 do
			local at = polar(CHANNEL, 235 + k * 25.5) + polar(CHANNEL + 90, 9 * side)
			S.box("ChannelKerb", "Wall", if k % 2 == 0 then "base" else "body", at.X, y - 2, at.Y, 4.5, 6, 27, {
				turn = out + Sheet.pick(k * 2 + side, 8, -1.5, 1.5),
			})
		end
	end
	for k = 0, 8 do
		local at = source + polar(CHANNEL - 128 + k * 32, 21)
		S.box("PoolKerb", "Wall", "base", at.X, y - 2, at.Y, 13, Sheet.pick(k, 9, 6, 11), 6, {
			turn = 90 - (CHANNEL - 128 + k * 32),
		})
	end
	-- The bridge carries the walk over it: deck 16 wide, a ramp at each end.
	local cross = polar(CHANNEL, WALK_R)
	S.box("BasaltBridge", "Route", "path", cross.X, y + BRIDGE - 2, cross.Y, 16, 2, 28, { turn = out + 90 })
	for side = -1, 1, 2 do
		local at = cross + polar(CHANNEL + 90, side * 23)
		S.wedge("BridgeRamp", "Route", "path", at.X, y, at.Y, 16, BRIDGE, 18, {
			turn = if side == 1 then out + 90 else out - 90,
		})
		for edge = -1, 1, 2 do
			local post = cross + polar(CHANNEL, edge * 9) + polar(CHANNEL + 90, side * 12)
			S.box("BridgePost", "Wall", "base", post.X, y, post.Y, 3, if side == edge then 15 else 12, 3, {
				turn = out + side * 5,
			})
		end
	end

	-- The walk: from the foot of the ramp round the ring to the dragon skeleton.
	local walk = { centre + polar(52, 372), centre + polar(66, 312) }
	for bearing = 78, 288, 6 do
		table.insert(walk, centre + polar(bearing, WALK_R))
	end
	Sheet.trail(rows, ground, walk, { { at = centre + cross, r = 40 } })
	local tablet, chest, view = polar(100, 286), polar(173, 300), polar(288, 288)
	S.spot("CalderaTablet", "Readable", tablet.X, floor(tablet), tablet.Y, 5, 7, 3)
	S.spot("AshChest", "SeaChest", chest.X, floor(chest), chest.Y, 4, 3, 3)
	S.spot("SkeletonView", "PhotoSpot", view.X, floor(view), view.Y, 6, 1.6, 6)

	-- The broken crown: seven spikes on the keep's second ledge, one of them a stump.
	local ledge = floor(V2(0, 0)) + 79
	local crown = CFrame.new(centre.X, ledge, centre.Y) * CFrame.Angles(0, math.rad(-135), 0) * CFrame.new(0, 0, 25)
	local K = Sheet.new(crown, rows)
	for i, p in
		{
			{ -30, -8, 52, -9, -7 },
			{ -30, 7, 31, 6, -11 },
			{ 30, -9, 9, 0, 3 },
			{ 30, 6, 64, 5, 8 },
			{ 3, -21.5, 40, -10, 2 },
			{ 11, 21.5, 24, 12, 4 },
			{ -14, 21.5, 46, 9, -3 },
		}
	do
		local wide = Sheet.pick(i, 10, 6, 9)
		K.box("CrownFoot", "Mass", "body", p[1], -1, p[2], wide + 2, 6, wide + 1)
		K.box("CrownSpike", "Mass", "base", p[1], 0, p[2], wide, p[3], wide - 2, { tilt = p[4], lean = -p[5] })
	end
	return { name = "Cinderhold", centre = centre, radius = 510, tones = BASALT, rows = rows }
end

-- Measured on the terrain: every leg stays under 25 degrees, 140 studs or more from the middle of the Cinder Scar (its
-- fight reaches 110) and clear of the lava river's spring, of the rocks and burnt trees, and of the basalt columns.
local WAY = {
	V2(-3796, -1450),
	V2(-3500, -1262),
	V2(-3344, -1207),
	V2(-3170, -1330),
	V2(-3110, -1470),
	V2(-3100, -1390),
	V2(-3050, -1330),
	V2(-2976, -1368),
	V2(-2864, -1440),
	V2(-2608, -1864),
	V2(-2592, -1872),
	V2(-2104, -1864),
	V2(-1994, -1828),
	V2(-1936, -1903),
}

-- A stone quay with a jetty, two fire towers and an arch where the marked way to the keep begins. Two slopes go down to
-- y -10, under the water (-8): whoever falls in or swims here walks out again.
local function landing(ground: Sheet.Ground, centre: Vector2, stones: { any }): Sheet.Site
	local rows: { Sheet.Row } = {}
	-- +Z goes inland (east), -Z out to sea; heights are world heights.
	local at = V3(centre.X, 0, centre.Y)
	local S = Sheet.new(CFrame.lookAt(at, at - V3(1, 0, 0)), rows)
	local top = -2

	S.box("Quay", "Walk", "body", 0, -15, 0, 44, top + 15, 48)
	S.wedge("SwimRamp", "Walk", "cap", -13.5, -10, -34, 15, 10 + top, 20)
	S.box("QuayEdge", "Wall", "base", 15, top, -22, 16, 1.6, 4)
	S.box("QuayWay", "Route", "path", 0, top - 0.4, 3, 12, 0.8, 42)
	S.box("Jetty", "Walk", "cap", 0, top - 2.7, -53, 12, 1.2, 58)
	S.wedge("JettySlip", "Walk", "body", -13, -10, -54.5, 12.4, 8.5 + top, 14, { turn = 90 })
	for k = 0, 3 do
		for side = -1, 1, 2 do
			local tall = Sheet.pick(k * 2 + side, 11, 2, 5)
			S.box("JettyPost", "Wall", "base", side * 6.4, -30, -30 - k * 14, 2.6, 30 + top + tall, 2.6, {
				lean = Sheet.pick(k * 2 + side, 12, -1, 1),
			})
		end
	end
	S.spot("Mooring", "Skiff mooring", 5, top - 1.5, -66, 2, 3, 2)
	S.spot("LandingChest", "SeaChest", 3, top - 1.5, -78, 4, 3, 3)
	S.spot("HarbourLog", "Readable", -9, top, 1, 4, 5, 1.6)
	S.spot("LandingSign", "Signpost", 10, top, 20, 5, 7, 1.6)
	S.spot("Ferryman", "NPC_Anchor", -9, top, -8, 3, 6, 3)

	for i, p in { { -16, 14, 30 }, { 17, 6, 17 } } do
		S.box("TowerFoot", "Mass", "base", p[1], top - 6, p[2], 11, 11, 11, { turn = i * 14 })
		S.box("FireTower", "Mass", "body", p[1], top + 4, p[2], 8, p[3] - 4, 8, { turn = i * 14, lean = 4 - i * 2.6 })
		S.box("FireBowl", "Wall", "base", p[1] - 2 + i, top + p[3], p[2], 10, 2.5, 10, { turn = i * 14 + 20 })
		S.box("Flame", "Danger", "accent", p[1] - 2 + i, top + p[3] + 2, p[2], 5, 5, 5, {
			turn = i * 31,
			loose = true,
			lamp = if i == 1 then 40 else nil,
			flame = 6,
		})
	end
	S.box("CargoStack", "Wall", "cap", 17, top, -10, 7, 5, 6, { turn = 11 })
	S.box("CargoStack", "Wall", "body", 16, top + 5, -11, 5, 4, 5, { turn = -16 })
	S.box("SlagCart", "Wall", "base", -18, top, -2, 6, 5, 9, { turn = 10 })

	-- The arch: columns of the same rock as the keep's, so the way is promised at the water.
	for i, p in { { -12, 34, 27, -4 }, { -17, 37, 15, -7 }, { 12, 33, 21, 3 }, { 18, 35, 33, 6 }, { 21, 41, 12, 9 } } do
		local x, z = centre.X + p[2], centre.Y - p[1]
		S.box(
			"ArchColumn",
			"Mass",
			if i % 2 == 0 then "body" else "base",
			p[1],
			ground(x, z) - 4,
			p[2],
			8,
			p[3] + 4,
			8,
			{
				turn = i * 21,
				lean = -p[4],
			}
		)
	end
	S.box("ArchLintel", "Mass", "cap", 0, top + 19, 34, 32, 6, 7, { lean = 3 })

	-- Two stops on the way up: what is left of a slag cart, and the ridge where the keep comes into sight.
	local W = Sheet.new(CFrame.identity, rows)
	W.box("WreckedCart", "Wall", "base", -3350, ground(-3350, -1222) - 0.5, -1222, 6, 5, 9, { turn = 63, lean = 74 })
	W.spot("CartNote", "Readable", -3338, ground(-3338, -1219) - 1, -1219, 3, 5, 1.6)
	W.spot("RidgeView", "PhotoSpot", -3158, ground(-3158, -1322) - 0.6, -1322, 6, 1.6, 6)

	local keep = { { at = V2(-2971, -1349), r = 14 } } -- a burnt tree at a turn of the way
	for _, stone in stones do
		table.insert(keep, { at = stone.at, r = 20 })
	end
	Sheet.trail(rows, ground, WAY, keep)
	return { name = "EmberLanding", centre = centre, radius = 90, tones = BASALT, rows = rows }
end

return function(ground: Sheet.Ground, L: any): { Sheet.Site }
	return { volcano(ground, L.POI.cinderhold), landing(ground, V2(-3830, -1450), L.WAYSTONES) }
end

--!strict
-- Layout of the volcano (SpecialSites builds it): basalt columns and ash slopes in the open ring round Cinderhold, a
-- lava fall and channel with a bridge, a marked walk round the ring, an outpost, a broken crown on the keep, and the
-- landing on the west coast with its marked way to the keep. The keep itself stays as WorldLandmarks builds it, and
-- nothing digs into the ground: the channel lies on it between kerbs.
-- Bearings are world angles from the middle of the keep: 0 is east (+X), 90 is south (+Z).
local Sheet = require(script.Parent.SpecialSitesSheet)

local rgb, V3, V2 = Color3.fromRGB, Vector3.new, Vector2.new

local BASALT: { [string]: Color3 } = {
	base = rgb(46, 43, 44),
	body = rgb(74, 48, 42),
	cap = rgb(120, 110, 108),
	accent = rgb(255, 140, 70),
	path = rgb(150, 138, 132),
	lava = rgb(92, 38, 26),
	lamp = rgb(255, 140, 70),
}
-- The volcano's own tones: rock in three values, pale ash, and a pale stone for the outpost so it stands off the rock
-- behind it by day and by night. The crown on the keep keeps the tones it had.
local CALDERA: { [string]: Color3 } = table.clone(BASALT)
CALDERA.spike, CALDERA.spikeFoot = BASALT.base, BASALT.body
CALDERA.base = rgb(118, 104, 98) -- the posts of the walk
CALDERA.rock = rgb(62, 56, 60)
CALDERA.rockWarm = rgb(116, 86, 74)
CALDERA.rockTop = rgb(164, 150, 138)
CALDERA.ash = rgb(168, 156, 147)
CALDERA.ashSide = rgb(148, 135, 128)
CALDERA.hot = rgb(170, 24, 26) -- the cracks in the crust: the one thing here that glows by itself
CALDERA.wall = rgb(202, 181, 156)
CALDERA.wallShade = rgb(194, 171, 148)
CALDERA.wallCap = rgb(228, 210, 184)
CALDERA.timber = rgb(92, 66, 52)
CALDERA.iron = rgb(52, 50, 56)
CALDERA.page = rgb(226, 212, 184)
CALDERA.cloth = rgb(146, 44, 40)
CALDERA.grass = rgb(150, 92, 56)

-- The landing is the same rock, worn by the sea, with weathered timber. Ember is for its two fires alone.
local LANDING: { [string]: Color3 } = table.clone(CALDERA)
LANDING.wet = rgb(36, 33, 38)
LANDING.deck = rgb(134, 106, 86)
LANDING.deckLight = rgb(164, 136, 110)

-- The keep's own pieces the walk goes round (measured on its kit): the moat's kerb ends at r 221, six obelisks stand at
-- r 254 to 270 on bearings 0, 90, 135, 180, 225 and 270, and the rim closes the ring but for the ramp's side.
local WALK_R = 238
local CHANNEL = 100 -- bearing of the lava channel
local BRIDGE = 7 -- height of the bridge deck

-- Bearing, distance, number of columns and height of the tallest. The gaps are for the ramp (45), the lava channel
-- (100) and the dragon skeleton (300 to 370). The first stands inside the line of braziers from the waystone to the
-- Embermaw gate (WorldRealms), the outpost outside it: 8 studs clear on both sides of that line.
local CLUSTERS = {
	{ 30, 396, 6, 62 },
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
local NO_SLOPE = 3 -- the lowest cluster beside the channel stays bare

-- The second half of the walk, from the keep's middle: past the last obelisk, between the wing and the ribs of the
-- skeleton, by the outpost and back to the foot of the ramp. 16 studs or more from every bone.
local BACK = { V2(64, -244), V2(148, -249), V2(192, -232), V2(231, -176), V2(234, -88), V2(291, -16), V2(292, 200) }

local function polar(bearing: number, distance: number): Vector2
	return V2(math.cos(math.rad(bearing)), math.sin(math.rad(bearing))) * distance
end

-- The broken end of a basalt column, `tall` up its own sheet: a slanting face, lighter than the shaft.
local function brokenEnd(
	C: typeof(Sheet.new(CFrame.identity, {})),
	role: Sheet.Role,
	n: number,
	tall: number,
	wide: number
)
	C.wedge("ColumnTop", role, "rockTop", 0, tall, 0, wide, Sheet.pick(n, 13, 4.2, 7.5), wide, {
		turn = 90 * math.floor(Sheet.pick(n, 14, 0, 4)),
	})
end

local function volcano(ground: Sheet.Ground, centre: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local S = Sheet.new(CFrame.new(centre.X, 0, centre.Y), rows)
	local function floor(at: Vector2): number
		return ground(centre.X + at.X, centre.Y + at.Y)
	end

	-- A sheet of its own at a spot of the ring, for pieces that turn or lean together.
	local function at3(at: Vector2, y: number, e: Sheet.Extra)
		local frame = CFrame.new(centre.X + at.X, y, centre.Y + at.Y)
			* CFrame.Angles(0, math.rad(e.turn or 0), 0)
			* CFrame.Angles(math.rad(e.tilt or 0), 0, math.rad(e.lean or 0))
		return Sheet.new(frame, rows)
	end
	-- A stone foot with a bowl of fire on it, `tall` over the ground.
	local function brazier(x: number, y: number, z: number, tall: number, flame: number, lamp: number)
		local foot, bowl = flame * 0.4 + 1.4, flame + 0.8
		S.box("BowlFoot", "Wall", "rock", x, y - 2, z, foot, tall + 2, foot, { turn = 12 })
		S.box("FireBowl", "Wall", "iron", x, y + tall, z, bowl, 1.4, bowl, { turn = 12, flame = flame, lamp = lamp })
	end
	local function brokenTop(
		role: Sheet.Role,
		n: number,
		at: Vector2,
		y: number,
		tall: number,
		wide: number,
		e: Sheet.Extra
	)
		brokenEnd(at3(at, y, e), role, n, tall, wide)
	end

	-- The place `along` studs down the ash slope of cluster i: its middle, its way down, its foot, height and length.
	local slopes: { [number]: { middle: Vector2, down: Vector2, foot: number, high: number, long: number } } = {}
	local function onSlope(i: number, along: number): (number, number, number)
		local s = slopes[i]
		local at = s.middle + s.down * along
		return at.X, s.foot + s.high * (1 - along / s.long), at.Y
	end
	for i, c in CLUSTERS do
		local bearing, tallest = c[1], c[4]
		local middle = polar(bearing, c[2])
		local out = 90 - bearing -- the turn that points +Z away from the keep
		-- One in the middle, the others packed round it 7.5 apart: they touch, so nobody gets stuck between two.
		local ring = 3.75 / math.sin(math.pi / (c[3] - 1))
		-- The ash slopes out of the middle of the cluster, toward the keep or along the ring.
		local toKeep = i % 3 ~= 0
		local step = if toKeep then -polar(bearing, 1) else polar(bearing + 90, 1)
		local reach = 0 -- of the columns to the sides of that slope
		for k = 0, c[3] - 1 do
			local n = i * 10 + k
			local at = if k == 0 then middle else middle + polar(k * 360 / (c[3] - 1) + i * 23, ring)
			local tall = if k == 0 then tallest else tallest * Sheet.pick(n, 1, 0.28, 0.86)
			local wide = Sheet.pick(n, 2, 7.5, 10.5)
			reach = math.max(reach, math.abs((at - middle):Cross(step)) + wide * 0.7)
			local tone = if k % 3 == 1 then "rockWarm" else "rock"
			local lie: Sheet.Extra = {
				turn = out + Sheet.pick(n, 3, -28, 28),
				tilt = 3 + Sheet.pick(i, 4, 0, 6) + Sheet.pick(n, 5, -1.5, 1.5),
			}
			S.box("BasaltColumn", "Mass", tone, at.X, floor(at) - 4, at.Y, wide, tall + 4, wide, lie)
			brokenTop("Mass", n, at, floor(at) - 4, tall + 4, wide, lie)
		end
		if i == NO_SLOPE then
			continue
		end
		-- Ash blown against the foot: a slope to walk up. It is wider than the columns, with room to walk past them.
		local high = Sheet.pick(i, 6, 11, 17)
		local long = high * 2.4
		local at = middle + step * long / 2
		local wide = (reach + if toKeep then 3 else 6) * 2
		-- Its thin end goes into the ground: ash has no edge.
		local foot = Sheet.lie(ground, centre + at, step, wide, long).lowest - 0.3
		slopes[i] = { middle = middle, down = step, foot = foot, high = high + 1, long = long }
		local turn = if toKeep then out else out - 90 + 180
		S.wedge("AshSlope", "Walk", "ash", at.X, foot, at.Y, wide, high + 1, long, { turn = turn })
		-- Both sides and the back run out into the ground too: a heap, with the columns standing in its ridge.
		local A = at3(at, foot, { turn = turn })
		A.wedge("AshBack", "Walk", "ashSide", 0, 0, long / 2 + 6.5, wide, high + 1, 13, { turn = 180 })
		local right, left = Sheet.pick(i, 15, 14, 19), Sheet.pick(i, 16, 14, 19)
		local x = (wide + right) / 2
		A.tip("AshSide", "Walk", "ashSide", x, 0, 0, right, high + 1, long, { turn = 180 })
		A.tip("AshSide", "Walk", "ashSide", x, 0, long / 2 + 6.5, 13, high + 1, right, { turn = 90 })
		x = -(wide + left) / 2
		A.tip("AshSide", "Walk", "ashSide", x, 0, 0, long, high + 1, left, { turn = -90 })
		A.tip("AshSide", "Walk", "ashSide", x, 0, long / 2 + 6.5, left, high + 1, 13)
	end

	-- One matte fall of lava between two broken columns, a pool under it and the channel to the moat, between kerbs 4
	-- high.
	local out = 90 - CHANNEL
	local source = polar(CHANNEL, 364)
	local y = floor(source)
	local mid = polar(CHANNEL, 284)
	local rock, fall, lip = polar(CHANNEL, 393), polar(CHANNEL, 385.5), polar(CHANNEL, 390)
	S.box("FallRock", "Wall", "rock", rock.X, y - 2, rock.Y, 26, 46, 12, { turn = out })
	S.box("FallLip", "Wall", "rockTop", lip.X, y + 43, lip.Y, 18, 5, 14, { turn = out, tilt = -4 })
	S.box("LavaFall", "Danger", "lava", fall.X, y - 1, fall.Y, 14, 46, 3, { turn = out, loose = true, use = "Lava" })
	-- The crust is dark and split: thin cracks that glow, unequal, down the fall, over the pool and along the channel. The
	-- light of the pool sits in one of its cracks and shines up the fall. The wall of columns beside and behind the fall is higher than the lip.
	local F = at3(fall, y, { turn = out })
	for _, p in
		{ { -4.8, 0, 27, 1.2, 3 }, { -5.8, 26, 19, 0.9, -4 }, { 0.8, 14, 31, 0.8, 1.5 }, { 4.4, 0, 33, 1.4, -2.5 } }
	do
		F.box("LavaStream", "Danger", "hot", p[1], p[2], -1.4, p[4], p[3], 1, {
			lean = p[5],
			loose = true,
			use = "Lava",
			glow = true,
		})
	end
	for i, p in
		{
			{ -13.5, 388, 55, 13 },
			{ 13.5, 388, 40, 13 },
			{ -21.4, 391, 31, 11 },
			{ 22.6, 393, 24, 11 },
			{ -7, 398, 66, 13 },
			{ 6.2, 399.6, 57, 13 },
		}
	do
		local at = polar(CHANNEL, p[2]) + polar(CHANNEL + 90, p[1])
		local lie: Sheet.Extra = { turn = out + i * 16, tilt = 1 + i % 3 }
		S.box(
			"FallColumn",
			"Wall",
			if i % 2 == 0 then "rockWarm" else "rock",
			at.X,
			y - 3,
			at.Y,
			p[4],
			p[3] + 3,
			p[4],
			lie
		)
		brokenTop("Wall", 200 + i, at, y - 3, p[3] + 3, p[4], lie)
		if p[3] < 40 then -- the two outer ones stand free: a ledge breaks the shaft
			local ledge = at3(at, y - 3, lie)
			ledge.box("FallLedge", "Wall", "rockTop", 0, p[3] * 0.5, 0, p[4] + 1.4, 2 + i % 2, p[4] + 1.4, { turn = 5 })
		end
	end
	S.drum("LavaPool", "Danger", "lava", source.X, y - 1, source.Y, 3.4, 40, { loose = true, use = "Lava" })
	S.box("LavaChannel", "Danger", "lava", mid.X, y - 1, mid.Y, 14, 3, 124, { turn = out, loose = true, use = "Lava" })
	-- A crack from (x, z) to (x, z), `wide` across, its face 0.3 over the crust.
	local function crack(sheet: any, high: number, a: { number }, b: { number }, wide: number, lamp: number?)
		local mark: Sheet.Extra = { loose = true, use = "Lava", glow = true, lamp = lamp }
		sheet.beam(
			"LavaCore",
			"Danger",
			"hot",
			V3(a[1], high - 0.35, a[2]),
			V3(b[1], high - 0.35, b[2]),
			wide,
			1.3,
			mark
		)
	end
	local C, P = at3(mid, y, { turn = out }), at3(source, y, { turn = out })
	local bed =
		{ { -2, -61 }, { 2.6, -45 }, { -1.4, -27 }, { 3.2, -5 }, { -2.4, 10 }, { 1.4, 32 }, { -3, 47 }, { 0.5, 59.6 } }
	for i = 2, #bed do
		crack(C, 2, bed[i - 1], bed[i], Sheet.pick(i, 19, 0.8, 1.5))
	end
	for i, p in { { bed[3], { -5.6, -19 } }, { bed[4], { 6, 8 } }, { bed[6], { 5.4, 40 } } } do
		crack(C, 2, p[1], p[2], 0.6 + i * 0.1)
	end
	for i, p in
		{
			{ { 4, 20 }, { 1, 8 } },
			{ { 1, 8 }, { -5, -3 } },
			{ { -5, -3 }, { 0.5, -20.4 } },
			{ { 1, 8 }, { 12, -6 } },
			{ { -5, -3 }, { -15, 3 } },
			{ { -4.5, 20 }, { -9, 9 } },
		}
	do
		crack(P, 2.4, p[1], p[2], 1.5 - i * 0.12, if i == 2 then 60 else nil)
	end
	for side = -1, 1, 2 do
		for k = 0, 4 do
			local at = polar(CHANNEL, 235 + k * 25.5) + polar(CHANNEL + 90, 9 * side)
			S.box(
				"ChannelKerb",
				"Wall",
				if k % 2 == 0 then "rock" else "rockWarm",
				at.X,
				y - 2,
				at.Y,
				4.5,
				6 + k % 2 * 0.25,
				27,
				{
					turn = out + Sheet.pick(k * 2 + side, 8, -1.5, 1.5),
				}
			)
		end
	end
	for k = 0, 8 do
		if k ~= 4 then -- there the lava comes down
			local at = source + polar(CHANNEL - 128 + k * 32, 21)
			S.box(
				"PoolKerb",
				"Wall",
				if k % 3 == 1 then "rockWarm" else "rock",
				at.X,
				y - 2,
				at.Y,
				13,
				Sheet.pick(k, 9, 6, 11),
				6,
				{
					turn = 90 - (CHANNEL - 128 + k * 32),
				}
			)
		end
	end
	-- The bridge carries the walk over it: 16 clear between the kerbs, a ramp at each end.
	local cross = polar(CHANNEL, WALK_R)
	S.box("BasaltBridge", "Route", "path", cross.X, y + BRIDGE - 2, cross.Y, 19, 2, 28, { turn = out + 90 })
	for side = -1, 1, 2 do
		local at = cross + polar(CHANNEL + 90, side * 23)
		local foot = Sheet.lie(ground, centre + at, polar(CHANNEL + 90, 1), 19, 18).lowest - 0.3
		S.wedge("BridgeRamp", "Route", "path", at.X, foot, at.Y, 19, y + BRIDGE - foot, 18, {
			turn = if side == 1 then out + 90 else out - 90,
		})
		local kerb = cross + polar(CHANNEL, side * 8.75)
		S.box("BridgeKerb", "Wall", "rockTop", kerb.X, y + BRIDGE, kerb.Y, 1.5, 1.5, 28, { turn = out + 90 })
		for edge = -1, 1, 2 do
			local post = cross + polar(CHANNEL, edge * 10.5) + polar(CHANNEL + 90, side * 12.5)
			local tall = if side == edge then 17 else 14
			S.box("BridgePost", "Wall", "rock", post.X, y - 2, post.Y, 3, tall, 3, { turn = out + side * 5 })
			local T = at3(post, y - 2, { turn = out + side * 5 })
			if side == -1 and edge == 1 then -- the one that carries the fire: seen from both ends of the bridge
				T.box("FireBowl", "Wall", "iron", 0, tall, 0, 4, 1.4, 4, { flame = 3, lamp = 44 })
			else
				T.wedge("PostTop", "Wall", "rockTop", 0, tall, 0, 3, 2.4, 3, { turn = 90 * edge })
			end
		end
		-- What carries the deck: a block on each kerb of the channel.
		local pier = cross + polar(CHANNEL + 90, side * 9)
		S.box("BridgePier", "Wall", "rock", pier.X, y + 3.6, pier.Y, 17, BRIDGE - 5.5, 5, { turn = out + 90 })
	end

	-- The walk: a loop from the foot of the ramp round the ring, through the dragon skeleton and back.
	local walk = { centre + polar(52, 372), centre + polar(66, 312) }
	for bearing = 78, 270, 6 do
		table.insert(walk, centre + polar(bearing, WALK_R))
	end
	for _, at in BACK do
		table.insert(walk, centre + at)
	end
	table.insert(walk, centre + polar(38, 372))
	table.insert(walk, walk[1])
	Sheet.trail(rows, ground, walk, { { at = centre + cross, r = 40 } })
	local tablet = polar(200, 254)
	S.spot("CalderaTablet", "Readable", tablet.X, floor(tablet) - 1, tablet.Y, 5, 8, 3, "wallShade")
	S.box("TabletFoot", "Wall", "rock", tablet.X, floor(tablet) - 1, tablet.Y, 7.4, 2, 5)
	S.box("TabletCap", "Wall", "wallCap", tablet.X, floor(tablet) + 7, tablet.Y, 6, 1.2, 4)
	-- Its words are cut into both sides, thin and matte.
	for i, wide in { 3.4, 2.6, 3.8 } do
		S.box(
			"TabletLine",
			"Wall",
			"cloth",
			tablet.X,
			floor(tablet) + 6.4 - i * 1.4,
			tablet.Y,
			wide,
			0.4,
			3.2,
			{ loose = true }
		)
	end
	-- The chest and the seat stand level, each on a stone let into the ash.
	local chestX, chestY, chestZ = onSlope(6, 22)
	S.box("AshLedge", "Walk", "rockTop", chestX, chestY - 3, chestZ, 6, 3.2, 6)
	S.chest("AshChest", chestX, chestY + 0.2, chestZ, "timber", "iron")
	brazier(chestX + 4.2, chestY, chestZ + 0.8, 3, 3, 30)
	local viewX, viewY, viewZ = onSlope(11, 20)
	S.spot("SkeletonView", "PhotoSpot", viewX, viewY - 1.4, viewZ, 6, 3, 6, "rockTop")

	-- A gate of columns where the walk begins, and two columns that fell into the ring.
	for i, p in { { 172, 277, 26 }, { 181, 274, 17 }, { 175, 302, 23 }, { 184, 304, 14 } } do
		local at = V2(p[1], p[2])
		local lie: Sheet.Extra = { turn = i * 21, lean = (i - 2.5) * 1.5 }
		S.box(
			"GateColumn",
			"Wall",
			if i % 2 == 0 then "rockWarm" else "rock",
			at.X,
			floor(at) - 3,
			at.Y,
			8,
			p[3] + 3,
			8,
			lie
		)
		if i % 2 == 0 then
			brokenTop("Wall", 220 + i, at, floor(at) - 3, p[3] + 3, 8, lie)
		end
	end
	local gate = floor(V2(174, 289)) + 21
	S.box("GateLintel", "Wall", "rockTop", 174, gate, 289.5, 7, 6, 33, { tilt = 3 })
	brazier(192, floor(V2(192, 277)), 277, 6, 5.4, 60)
	-- Three spikes cut into its outer side: the sign of the keep, the middle one the tallest.
	local G = at3(V2(174, 289.5), gate, { tilt = 3 })
	for i, tall in { 2.6, 4.2, 2 } do
		G.box("GateSign", "Wall", "cloth", 3.5, 0.9, i * 3 - 6, 0.5, tall, 1.3, { loose = true })
	end
	for i, p in { { polar(228, 318), polar(236, 288) }, { polar(126, 322), polar(119, 294) } } do
		local from, to = p[1], p[2]
		S.beam(
			"FallenColumn",
			"Wall",
			"rockWarm",
			V3(from.X, floor(from) + 3.4, from.Y),
			V3(to.X, floor(to) + 2.6, to.Y),
			8.5,
			8
		)
		-- The stump it broke off.
		local stump = from + (from - to).Unit * 3
		local lie: Sheet.Extra = { turn = 20 - i * 47, lean = 4 }
		S.box("ColumnStump", "Wall", "rock", stump.X, floor(stump) - 3, stump.Y, 11, 11, 11, lie)
		brokenTop("Wall", 230 + i, stump, floor(stump) - 3, 11, 11, lie)
	end

	-- What grew here once: burnt trunks, and dry grass at the foot of the ash.
	for i, p in { { 74, 356 }, { 125, 336 }, { 201, 338 }, { 268, 344 } } do
		local at = polar(p[1], p[2])
		local T = at3(at, floor(at), { turn = i * 77 })
		local tall = Sheet.pick(i, 16, 15, 22)
		T.beam("BurntTree", "Wall", "iron", V3(0, -1.5, 0), V3(1.6, tall * 0.6, 0.8), 3.2, 3.2)
		T.beam("BurntTree", "Wall", "iron", V3(1.5, tall * 0.55, 0.7), V3(-0.8, tall, 2.4), 2, 2, { loose = true })
		T.beam(
			"BurntTree",
			"Wall",
			"iron",
			V3(1.2, tall * 0.5, 0.6),
			V3(6.4, tall * 0.82, -2),
			1.4,
			1.4,
			{ loose = true }
		)
	end
	for i, k in { 1, 5, 8, 11 } do
		local s = slopes[k]
		local at = s.middle + s.down * (s.long + 3) + V2(-s.down.Y, s.down.X) * Sheet.pick(i, 17, -9, 9)
		S.tuft("DryGrass", "grass", at.X, floor(at) - 0.4, at.Y, Sheet.pick(i, 18, 3.4, 5), i * 50)
	end

	-- The outpost inside the rim, on the way back: a watchtower split open. One corner still stands to its full height
	-- with a piece of the parapet on it, the walls step down from there to both sides, and the rest of the parapet lies
	-- in front. The open side faces the walk, the last page of the log is on the floor inside.
	local post = V2(350, 34)
	local postAt = V3(centre.X + post.X, floor(post), centre.Y + post.Y)
	local O = Sheet.new(CFrame.lookAt(postAt, postAt - V3(1, 0, 0)), rows)
	O.box("OutpostTower", "Wall", "wall", -10, -3, 18, 9, 45, 9)
	O.box("OutpostTower", "Wall", "wallCap", -9.5, 42, 17.5, 13, 5, 13)
	O.box("OutpostTower", "Wall", "wallCap", -13.5, 47, 17.5, 5, 6, 13)
	O.box("OutpostWall", "Wall", "wallShade", -1, -3, 19.5, 10, 34, 5)
	O.box("OutpostWall", "Wall", "wallShade", 8.6, -3, 19.5, 9.6, 22, 5)
	O.box("OutpostWall", "Wall", "wall", -11.5, -3, 9, 5, 28, 10)
	O.box("OutpostWall", "Wall", "wall", -11.5, -3, 0, 5, 15, 8.4)
	O.box("OutpostWall", "Wall", "wall", 10.5, -3, 12, 5, 13, 11)
	O.box("OutpostTower", "Wall", "wallCap", 16, -1.5, -6, 12, 7, 8, { turn = 24, lean = 17 })
	-- The walls broke off in slants, not in steps: x, y, z, width, height, length, turn.
	for _, p in
		{
			{ -3.7, 31, 19.5, 4.6, 6, 4, -90 },
			{ 6.6, 19, 19.5, 4.6, 7, 5.2, -90 },
			{ -11.5, 25, 11, 4.6, 5.5, 5, 0 },
			{ -11.5, 12, 1.6, 4.6, 7, 5, 0 },
			{ 10.5, 10, 14.6, 4.6, 5, 5, 0 },
		}
	do
		O.wedge("OutpostBreak", "Wall", "wallCap", p[1], p[2], p[3], p[4], p[5], p[6], { turn = p[7] })
	end
	-- Dark footing, light corner stones, an arrow slit to each side, and what is left of the keep's banner.
	O.box("OutpostFoot", "Wall", "rock", -10.4, -3, 18, 10.6, 6, 10.6)
	O.box("OutpostFoot", "Wall", "rock", -11.5, -3, 4.8, 6.2, 5, 19.2)
	O.box("OutpostFoot", "Wall", "rock", 10.5, -3, 11.6, 6.2, 4.6, 11.4)
	for k = 0, 2 do
		O.box("OutpostQuoin", "Wall", "wallCap", -6.4, 26.5 + k * 5.4, 14.4, 2.6, 2.4, 2.6, { loose = true })
		O.box("OutpostQuoin", "Wall", "wallCap", -13.6, 24 + k * 5.4, 14.4, 2.6, 2.4, 2.6, { loose = true })
	end
	O.box("OutpostSlit", "Wall", "iron", -10, 32, 18.6, 9.6, 5.6, 1.2, { loose = true })
	O.box("OutpostBanner", "Wall", "cloth", -11.3, 27.5, 13.2, 2.2, 13, 0.5, { loose = true })
	O.box("OutpostBanner", "Wall", "cloth", -9.1, 31.5, 13.2, 2.2, 9, 0.5, { loose = true })
	-- Burnt timber of the floors with a lantern still burning under it, a crate, and the last page of the log on its board.
	O.beam("OutpostBeam", "Wall", "timber", V3(-9, 20, 12), V3(11, 10.6, 11), 1.8, 1.8)
	O.box(
		"OutpostLamp",
		"Wall",
		"iron",
		0,
		13,
		11.55,
		1.6,
		2.2,
		1.6,
		{ turn = 20, loose = true, flame = 1.6, lamp = 44 }
	)
	for i, p in { { -4.6, 9 }, { -2.2, 6 }, { 0.2, 7.6 } } do
		O.box("OutpostFloor", "Wall", "timber", p[1], 17, 17.4 - p[2] / 2, 2.2, 0.8, p[2], { tilt = i - 3 })
	end
	O.box("OutpostCrate", "Wall", "timber", 5.6, -0.5, 14.6, 4, 4, 4, { turn = 8 })
	O.box("CrateBand", "Wall", "iron", 5.6, 2.2, 14.6, 4.2, 0.6, 4.2, { turn = 8, loose = true })
	O.spot("OutpostLog", "Readable", -3, 0, 16.2, 5, 5, 1.6, "timber")
	O.box("LogPage", "Wall", "page", -4, 1.8, 15.3, 1.7, 2.3, 0.4, { loose = true })
	O.box("LogPage", "Wall", "page", -1.7, 2.3, 15.3, 1.5, 1.9, 0.4, { lean = 9, loose = true })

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
		K.box("CrownFoot", "Mass", "spikeFoot", p[1], -1, p[2], wide + 2, 6, wide + 1)
		K.box("CrownSpike", "Mass", "spike", p[1], 0, p[2], wide, p[3], wide - 2, { tilt = p[4], lean = -p[5] })
		if p[3] > 20 then
			K.box("CrownBand", "Mass", "spikeFoot", p[1], 0, p[2], wide + 1.4, 4, wide - 0.6, {
				tilt = p[4],
				lean = -p[5],
				up = p[3] * Sheet.pick(i, 11, 0.36, 0.62),
			})
		end
	end
	return { name = "Cinderhold", centre = centre, radius = 510, tones = CALDERA, rows = rows }
end

-- Measured on the terrain: every leg stays under 25 degrees, 140 studs or more from the middle of the Cinder Scar (its
-- fight reaches 110), outside the caldera's rim until the gate, and clear of the lava river's spring, of the rocks and
-- burnt trees, and of the basalt columns.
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
	V2(-2818, -1498),
	V2(-2808, -1546),
	V2(-2768, -1580),
	V2(-2640, -1578),
	V2(-2604, -1550),
	V2(-2520, -1520),
	V2(-2472, -1520),
	V2(-2352, -1604),
	V2(-2322, -1627),
	V2(-2292, -1613),
	V2(-2268, -1614),
	V2(-2172, -1664),
	V2(-2004, -1640),
	V2(-1978, -1668),
	V2(-1932, -1808),
	V2(-1936, -1903),
}

-- A stone quay with a jetty, two fire towers and an arch where the marked way to the keep begins. Two slopes go down to
-- y -10, under the water (-8): whoever falls in or swims here walks out again.
local function landing(ground: Sheet.Ground, centre: Vector2, stones: { any }): Sheet.Site
	local rows: { Sheet.Row } = {}
	-- +Z goes inland (east), -Z out to sea; heights are world heights.
	local at = V3(centre.X, 0, centre.Y)
	local frame = CFrame.lookAt(at, at - V3(1, 0, 0))
	local S = Sheet.new(frame, rows)
	local top = -2
	-- A sheet of its own on the quay's plan, for pieces that turn and lean together.
	local function on(x: number, y: number, z: number, turn: number, lean: number)
		return Sheet.new(
			frame * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn), 0) * CFrame.Angles(0, 0, math.rad(lean)),
			rows
		)
	end

	-- The quay: warm rock, black where the sea keeps it wet, a pale kerb with pieces missing.
	S.box("Quay", "Walk", "rockWarm", 0, -15, 0, 48, top + 15, 48)
	S.box("WetBand", "Wall", "wet", 0, -11, 0, 49.2, 4.6, 49.2)
	S.box("QuayEdge", "Wall", "rockTop", 15, top, -22, 16, 1.6, 4)
	for i, p in
		{
			{ -22.5, -15.6, 2.4, 11.6, 1.2 },
			{ -22.6, 8.6, 2.2, 17, 1.6 },
			{ -14.6, 22.5, 13, 2.3, 1.1 },
			{ 20, 22.4, 7.2, 2.5, 1.7 },
			{ 22.5, -7.6, 2.3, 14.4, 1.4 },
			{ 22.4, 16, 2.5, 11, 1.1 },
		}
	do
		S.box("QuayKerb", "Wall", "rockTop", p[1], top - 0.4, p[2], p[3], p[5] + 0.4, p[4], {
			turn = Sheet.pick(i, 7, -1.5, 1.5),
		})
	end
	for i, p in { { -14, -13, 9, 6 }, { 11, -14, 6, 7 }, { -13, 13.6, 8, 10 }, { 12, 15.4, 8, 5 } } do
		S.box("QuayStone", "Walk", if i % 2 == 0 then "rock" else "ashSide", p[1], top - 0.4, p[2], p[3], 0.68, p[4], {
			turn = i * 9 - 20,
			loose = true,
		})
	end
	S.box("QuayWay", "Route", "path", 0, top - 0.4, 3, 12, 0.8, 41.8)
	S.wedge("SwimRamp", "Walk", "ashSide", -16, -10, -34, 16, 10 + top, 20)

	-- The jetty: a deck with new and old planks between two edge beams.
	S.box("Jetty", "Walk", "deck", 0, top - 2.7, -53, 16, 1.2, 58)
	for i, z in { -27.4, -35.2, -40.6, -51.8, -60.2, -74.6 } do
		S.box(
			"DeckPlank",
			"Walk",
			"deckLight",
			0,
			top - 1.9,
			z,
			15.4,
			0.7,
			Sheet.pick(i, 8, 1.8, 3.6),
			{ loose = true }
		)
	end
	for _, side in { -1, 1 } do
		S.box("DeckEdge", "Wall", "timber", 8 * side, top - 3.2, -53, 1.2, 2.1, 58.6, { loose = true })
	end
	S.wedge("JettySlip", "Walk", "ashSide", -15, -10, -55.4, 16, 8.5 + top, 14, { turn = 90 })
	-- No post in the way up from the water (16 clear on both slopes) or at the skiff's berth. Black up to the wet line.
	for i, p in { { -8.4, -64.8 }, { -8.4, -79 }, { 8.4, -30 }, { 8.4, -44 }, { 8.4, -58 } } do
		local tall = Sheet.pick(i, 11, 2, 5)
		S.box("JettyPost", "Wall", "wet", p[1], -30, p[2], 2.8, 23.6, 2.8)
		S.box("JettyPost", "Wall", "timber", p[1], -7, p[2], 2.2, 7 + top + tall, 2.2, { turn = i * 7 })
	end
	S.spot("Mooring", "Skiff mooring", 4.5, top - 1.5, -71, 2, 3, 2, "iron") -- the skiff itself: SwimConfig.MOORINGS
	S.box("MooringRope", "Wall", "deckLight", 4.5, top - 0.4, -71, 2.6, 0.7, 2.6, { turn = 20, loose = true })
	S.chest("LandingChest", 3, top - 1.5, -78, "timber", "iron")

	S.spot("HarbourLog", "Readable", -9, top, 1, 4, 5, 1.6, "timber")
	S.box("LogPage", "Wall", "page", -9, top + 1.4, 1, 3, 3, 2.1, { loose = true })
	S.spot("LandingSign", "Signpost", 10, top, 20, 5, 7, 1.6, "timber")
	S.box("SignBoard", "Wall", "deckLight", 10, top + 3.2, 20, 5.8, 3, 2.1, { loose = true })
	S.spot("Ferryman", "NPC_Anchor", -9, top, -8, 3, 2, 3, "timber") -- the box the ferryman will stand at

	-- The beacon stands in the water against the jetty's north side, so it has the sky behind it from the sea; its foot
	-- comes up beside the deck. The low fire is on the quay. Both go up in three steps, each narrower, with a ledge on
	-- every step and a pale band under the bowl: by day the shaft is dark against the sky, by night the band takes the light.
	for i, p in { { 15, -44, 80, 12, 16, -30, top - 0.7 }, { 17, 6, 34, 8, 11, top - 6, top + 5 } } do
		local x, z, tall, wide, foot, low, high = p[1], p[2], p[3], p[4], p[5], p[6], p[7]
		local turn, up = i * 14 - 14, top + tall - high + 1
		S.box("TowerFoot", "Mass", "rock", x, low, z, foot, high - low, foot, { turn = turn })
		if i == 1 then
			S.box("WetBand", "Wall", "wet", x, -11, z, foot + 1, 4.6, foot + 1, { turn = turn })
		end
		local T = on(x, high - 1, z, turn, 4 - i * 2.6)
		local y = 0
		for k, share in { 0.44, 0.31, 0.25 } do
			local w = wide * (1.2 - k * 0.18)
			T.box(
				"FireTower",
				"Mass",
				if k == 2 then "rockWarm" else "rock",
				0,
				y,
				0,
				w,
				up * share,
				w,
				{ turn = k * 4 - 8 }
			)
			y += up * share
			if k < 3 then
				local ledge = if i == 1 then 4 else 2.2
				T.box(
					"TowerLedge",
					if i == 1 then "Mass" else "Wall",
					"rockTop",
					0,
					y - ledge * 0.7,
					0,
					w + 1.8,
					ledge,
					w + 1.8,
					{
						turn = k * 6 - 8,
					}
				)
			end
		end
		T.box(
			"TowerHoop",
			"Wall",
			"iron",
			0,
			up * (0.5 + i * 0.07),
			0,
			wide * 0.9,
			1.4,
			wide * 0.9,
			{ turn = i * 5 - 4 }
		)
		local band = math.max(4, up * 0.12)
		T.box("BowlBand", "Mass", "wallCap", 0, up - band, 0, wide * 0.8, band, wide * 0.8, { turn = 4 })
		T.box("FireBowl", "Mass", "iron", 0, up - 0.4, 0, wide + 2.6, 4, wide + 2.6, { turn = 4 })
		T.box("Flame", "Danger", "lamp", 0, up + 3, 0, wide * 0.55, wide * 0.5, wide * 0.55, {
			turn = 31,
			loose = true,
			glow = true,
			lamp = 60,
			flame = 6,
		})
		T.tip("Flame", "Danger", "lamp", 0, up + 3 + wide * 0.5, 0, wide * 0.5, wide * 0.6, wide * 0.5, {
			turn = 58,
			loose = true,
			glow = true,
		})
	end

	-- Cargo in three sizes, and a slag cart that waits for the next boat.
	for i, p in { { 18.8, 0, -9.6, 7, 5, 6, 11 }, { 17.6, 5, -10.4, 5, 4, 4.6, -16 }, { 13.8, 0, -7, 3.2, 3, 3.2, 38 } } do
		local tone = if i == 2 then "deckLight" else "deck"
		S.box("CargoStack", "Wall", tone, p[1], top + p[2], p[3], p[4], p[5], p[6], { turn = p[7] })
		S.box("CargoBand", "Wall", "timber", p[1], top + p[2] + p[5] * 0.4, p[3], p[4] + 0.6, 0.8, p[6] + 0.6, {
			turn = p[7],
			loose = true,
		})
	end
	local C = on(-19.4, top, -2, 10, 0)
	C.box("SlagCart", "Wall", "timber", 0, 0.9, 0, 6, 4, 9)
	C.box("CartRim", "Wall", "iron", 0, 4.5, 0, 6.7, 0.8, 9.7, { loose = true })
	for _, z in { -2.8, 2.6 } do
		for _, tilt in { 0, 45 } do
			C.box("CartWheel", "Wall", "iron", 0, 1.3, z, 7.4, 2.4, 2.4, { tilt = tilt, up = -1.2, loose = true })
		end
	end
	for i, p in { { -1, -2.4, 3.2 }, { 1.2, 0.8, 2.6 }, { -0.6, 3, 2.4 } } do
		local tone = if i == 2 then "rockTop" else "rock"
		C.tip("CartLoad", "Wall", tone, p[1], 5, p[2], p[3], p[3] * 0.8, p[3], { turn = i * 70, loose = true })
	end

	-- The arch: broken columns of the same rock as the keep's, so the way is promised at the water.
	for i, p in { { -12, 34, 27, -4 }, { -17, 37, 15, -7 }, { 12, 33, 21, 3 }, { 18, 35, 33, 6 }, { 20, 39.6, 12, 7 } } do
		local low = ground(centre.X + p[2], centre.Y - p[1]) - 4
		local A = on(p[1], low, p[2], i * 21, -p[4])
		A.box("ArchColumn", "Mass", if i % 2 == 0 then "rockWarm" else "rock", 0, 0, 0, 8, p[3] + 4, 8)
		brokenEnd(A, "Mass", 50 + i, p[3] + 4, 8)
		if p[3] > 20 then -- its foot grows outward, never into the way
			S.box(
				"ArchFoot",
				"Wall",
				"rockTop",
				p[1] + 1.4 * math.sign(p[1]),
				low,
				p[2],
				9.4,
				6.4 + i % 2,
				9.4,
				{ turn = i * 21 + 8 }
			)
		end
	end
	local L = on(0, top + 19, 34, 0, 3)
	L.box("ArchLintel", "Mass", "rockWarm", 0, 0, 0, 32, 6, 7)
	L.box("LintelCap", "Wall", "rockTop", -5.4, 5.6, 0, 18.6, 2, 8)
	L.box("LintelCap", "Wall", "rockTop", 9.6, 5.6, 0.3, 8.4, 1.4, 7.6, { turn = 3 })

	-- Two stops on the way up: what is left of a slag cart, and the ridge where the keep comes into sight.
	local W = Sheet.new(CFrame.identity, rows)
	local wreck = V3(-3350, ground(-3350, -1222) - 0.5, -1222)
	local K = Sheet.new(CFrame.new(wreck) * CFrame.Angles(0, math.rad(63), 0) * CFrame.Angles(0, 0, math.rad(74)), rows)
	K.box("WreckedCart", "Wall", "timber", 0, 0, 0, 6, 5, 9)
	K.box("CartRim", "Wall", "iron", 0, 4.5, 0, 6.6, 0.8, 9.6, { loose = true })
	for _, tilt in { 0, 45 } do
		K.box("CartWheel", "Wall", "iron", 3.6, 0.6, 2.4, 0.9, 3.4, 3.4, { tilt = tilt, up = -1.7, loose = true })
	end
	for i, p in { { -3356, -1226, 4 }, { -3358.6, -1222.4, 2.6 }, { -3354.6, -1229.4, 2.2 } } do
		W.tip(
			"SlagLump",
			"Wall",
			if i == 2 then "rockTop" else "rock",
			p[1],
			ground(p[1], p[2]) - 0.6,
			p[2],
			p[3],
			p[3],
			p[3],
			{
				turn = i * 80,
				loose = true,
			}
		)
	end
	W.spot("CartNote", "Readable", -3338, ground(-3338, -1219) - 1, -1219, 3, 5, 1.6, "timber")
	W.box("LogPage", "Wall", "page", -3338, ground(-3338, -1219) + 1.2, -1219, 2.3, 2.3, 2.1, { loose = true })
	W.spot("RidgeView", "PhotoSpot", -3158, ground(-3158, -1322) - 2.4, -1322, 6, 3.4, 6, "rockTop")

	local keep = { { at = V2(-2971, -1349), r = 14 } } -- a burnt tree at a turn of the way
	for _, stone in stones do
		table.insert(keep, { at = stone.at, r = 20 })
	end
	Sheet.trail(rows, ground, WAY, keep)
	return { name = "EmberLanding", centre = centre, radius = 90, tones = LANDING, rows = rows }
end

return function(ground: Sheet.Ground, L: any): { Sheet.Site }
	return { volcano(ground, L.POI.cinderhold), landing(ground, V2(-3830, -1450), L.WAYSTONES) }
end

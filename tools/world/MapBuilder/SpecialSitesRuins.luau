--!strict
-- Layout of the four places that were only a sign and a Waystone: Hilltop Shrine, Temple Ruins, the Sealed Catacombs
-- and the Crystal Mine Gate (SpecialSites builds them). The pads are flat already, so no terrain changes here. The
-- shrine and the temple have their road through the middle: they stand beside it, and the road stays clear.
local Sheet = require(script.Parent.SpecialSitesSheet)

local rgb, V3, V2 = Color3.fromRGB, Vector3.new, Vector2.new

-- The local frame of a place on its pad, its front towards `out`.
local function frameAt(ground: Sheet.Ground, centre: Vector2, out: Vector2): CFrame
	local at = V3(centre.X, ground(centre.X, centre.Y), centre.Y)
	return CFrame.lookAt(at, at + V3(out.X, 0, out.Y))
end

local OLD_STONE = {
	base = rgb(92, 90, 88),
	body = rgb(168, 158, 138),
	cap = rgb(206, 196, 172),
	accent = rgb(142, 62, 58),
	path = rgb(148, 138, 118),
	moss = rgb(118, 124, 102),
	leaf = rgb(98, 130, 62),
	bark = rgb(112, 92, 72),
	lamp = rgb(255, 190, 110),
}

-- A broken sun ring over an altar terrace on one side of the road, a lookout on the other.
local function shrine(ground: Sheet.Ground, centre: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local S = Sheet.new(frameAt(ground, centre, V2(1, 1)), rows)

	S.box("ShrineWay", "Route", "path", 0, -0.4, 18, 10, 0.8, 7)
	S.wedge("AltarRamp", "Walk", "cap", 0, 0, 25, 22, 4, 8)
	S.box("AltarTerrace", "Walk", "body", 0, -1, 52.5, 48, 5, 47)
	S.wedge("UpperRamp", "Walk", "cap", -3, 4, 44, 11, 3, 6)
	S.box("UpperTerrace", "Walk", "cap", 0, 4, 56, 30, 3, 18)
	S.spot("RuneTable", "Readable", -4, 7, 51, 8, 4, 4)
	S.spot("ShrineChest", "SeaChest", 10, 4, 70, 4, 3, 3)
	S.box("StarAltar", "Use", "accent", 10, 7, 60, 8, 1.2, 8, { use = "StarLanding" })

	-- The ring: 14 pieces with the upper right gone, so the outline is a broken sun and not a hoop. It turns its face to
	-- the road from the town, where most people first see it, and still shows more than half of it from the other end
	-- and from the lookout: square to the terrace, everybody who comes along the road would see it edge-on.
	local hub, radius, ringTurn = V3(-12, 55, 56), 28, 120
	local across = V3(math.cos(math.rad(ringTurn)), 0, -math.sin(math.rad(ringTurn)))
	for i = 0, 13 do
		if i ~= 2 and i ~= 3 then
			local a = math.rad(i * 360 / 14 + 6)
			local at = hub + across * (math.sin(a) * radius) + V3(0, math.cos(a) * radius, 0)
			local along = (across * math.cos(a) - V3(0, math.sin(a), 0)) * 6.9
			local thick = if i % 3 == 0 then 10 else 9
			local tone = if i % 4 == 1 then "accent" elseif i % 2 == 0 then "body" else "cap"
			S.beam("SunRing", "Mass", tone, at - along, at + along, 9, thick)
		end
	end
	for _, f in { { -12, 16, 30, 12 }, { 14, 12, 28, 10 } } do -- from the ground: they stand over the terrace's edge
		local at = hub + across * f[1]
		S.box("RingFoot", "Wall", "base", at.X, -1, at.Z, f[2], f[3] + 5, f[4], { turn = ringTurn })
	end
	S.box("RingPiece", "Wall", "cap", -17, 4, 33, 5, 4, 13, { turn = 80, lean = 8 })

	-- Standing stones on both sides of the road, no two alike and no pair in mirror.
	for i, p in
		{
			{ -40, 24, 22, 0 },
			{ 47, 31, 14, 1 },
			{ -60, 22, 31, 0 },
			{ 43, 53, 8, 1 },
			{ -31, -24, 17, 0 },
			{ 38, -32, 27, 0 },
			{ 60, -23, 11, 1 },
			{ -53, -31, 25, 0 },
		}
	do
		local x, z, tall, broken = p[1], p[2], p[3], p[4] == 1
		S.box("StoneFoot", "Wall", "base", x, -1, z, 8, 3.5, 8, { turn = i * 17 })
		S.drum("StandingStone", "Wall", "body", x, 2, z, tall, 5, { lean = Sheet.pick(i, 4, -5, 5) })
		if not broken then
			S.box("StoneCap", "Wall", "cap", x, tall + 1.6, z, 7, 2, 7, { turn = i * 17 })
		end
	end
	S.drum("FallenDrum", "Wall", "cap", -33, 2, 44, 9, 5, { turn = 28, lean = 90 })
	S.drum("FallenDrum", "Wall", "body", 52, 2, -40, 7, 5, { turn = 71, lean = 90 })

	-- The lookout, 8 above the road and clear of the Waystone on it: the way to the hub on one hand, the castle on the
	-- other.
	S.wedge("LookoutRamp", "Walk", "cap", 0, 0, -22.2, 14, 8, 16, { turn = 180 })
	S.box("Lookout", "Walk", "body", 0, -1, -40.7, 30, 9, 21)
	S.box("LookoutKerb", "Wall", "cap", -9.5, 8, -49.7, 11, 3, 2.5, { turn = 4 })
	S.box("LookoutKerb", "Wall", "body", 7.5, 8, -49.7, 14, 2.2, 2.5, { turn = -3 })
	S.spot("LookoutBench", "PhotoSpot", 0, 8, -47.2, 7, 1.6, 2.4)
	S.box("LampPost", "Wall", "base", 13, 8, -34.7, 1.6, 9, 1.6)
	S.box("Lamp", "Wall", "lamp", 13, 17, -34.7, 2.2, 2.6, 2.2, { loose = true, lamp = 26 })
	S.box("LampPost", "Wall", "base", 21, 4, 33, 1.6, 9, 1.6)
	S.box("Lamp", "Wall", "lamp", 21, 13, 33, 2.2, 2.6, 2.2, { loose = true, lamp = 26 })
	return { name = "HilltopShrine", centre = centre, radius = 90, tones = OLD_STONE, rows = rows }
end

-- A stepped temple north of the road's bend with a great tree through its back; a fallen root is the way out.
local function temple(ground: Sheet.Ground, centre: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local frame = frameAt(ground, centre, V2(0, 1))
	local S = Sheet.new(frame, rows)

	S.box("TempleWay", "Route", "path", 0, -0.4, 27, 14, 0.8, 24)
	S.wedge("GrandStair", "Walk", "cap", 0, 0, 61, 22, 30, 44)
	S.box("LowerTier", "Walk", "body", 0, -1, 103, 110, 11, 80)
	S.box("MiddleTier", "Walk", "body", 0, 10, 103, 86, 10, 60)
	S.box("UpperTier", "Walk", "cap", 0, 20, 103, 58, 10, 40)
	S.box("StairCheek", "Wall", "base", -13.5, 0, 57, 5, 14, 12)
	S.box("StairCheek", "Wall", "base", 13.5, 0, 57, 5, 9, 12)
	S.wedge("BrokenCorner", "Walk", "moss", 50, 0, 57, 22, 10, 13, { turn = -8 })
	S.wedge("BrokenCorner", "Walk", "moss", 36, 10, 68, 15, 10, 13, { turn = 6 })

	-- The sanctuary: in at the front, out through the east side to the root.
	local floor = 30
	local a, b = V3(-17, floor, 95), V3(17, floor, 95)
	local c, d = V3(17, floor, 119), V3(-17, floor, 119)
	S.wall("SanctuaryWall", "body", a, b, 18, 3, { at = 17, w = 10, h = 13 })
	S.wall("SanctuaryWall", "body", b, c, 18, 3)
	S.wall("SanctuaryWall", "base", c, d, 15, 3)
	S.wall("SanctuaryWall", "body", d, a, 16, 3, { at = 11, w = 9, h = 12 })
	S.box("Lintel", "Wall", "cap", 1, 48, 95, 39, 4, 6, { lean = 1.5 })
	S.box("RoofSlab", "Mass", "base", 8, 48, 108, 22, 3, 28, { tilt = -3 })
	for i, p in { { 16, 15 }, { 9, 9 }, { 3, 4 } } do
		S.box("RoofComb", "Mass", "body", p[1], 51, 101 + i, 6, p[2], 4, { lean = (i - 2) * 3 })
	end
	S.spot("TempleTablet", "Readable", 13, floor, 101, 5, 5, 2)
	S.spot("TempleChest", "SeaChest", 9, floor, 113, 4, 3, 3)
	-- The hill rises where the root ends: its top comes out on the highest ground across that end, so nobody walks into
	-- earth. 2.3 is half its thickness on this slope.
	local hill = -math.huge
	for z = 109, 119 do
		local p = frame * V3(-95, 0, z)
		hill = math.max(hill, ground(p.X, p.Z) - frame.Y)
	end
	S.beam("RootBridge", "Route", "bark", V3(-27, 28, 108), V3(-94, hill + 0.2 - 2.3, 114), 8, 5)

	-- The tree: a leaning trunk out of the back of the temple and a crown in four flat masses.
	S.drum("TreeTrunk", "Mass", "bark", 34, 8, 122, 66, 11, { lean = 6, tilt = -3 })
	S.beam("TreeRoot", "Mass", "bark", V3(35, 26, 119), V3(52, 8, 88), 6, 5)
	S.beam("TreeRoot", "Mass", "bark", V3(38, 24, 124), V3(68, -2, 134), 7, 6)
	S.beam("TreeRoot", "Mass", "bark", V3(31, 34, 118), V3(20, 19, 82), 5, 4)
	S.drum("TreeCrown", "Mass", "leaf", 22, 64, 122, 12, 46, { lean = 5, loose = true })
	S.drum("TreeCrown", "Mass", "moss", 44, 73, 130, 11, 38, { lean = -6, loose = true })
	S.drum("TreeCrown", "Mass", "leaf", 10, 75, 110, 9, 30, { lean = 8, loose = true })
	S.drum("TreeCrown", "Mass", "moss", 33, 83, 116, 10, 27, { tilt = 6, loose = true })

	-- The forecourt: a row of columns with a different break in each.
	for i, p in
		{ { -24, 40, 21 }, { 31, 45, 8 }, { -41, 49, 14 }, { 47.5, 39.3, 23 }, { -60, 52, 5 }, { 70.5, 46.5, 17 } }
	do
		S.box("ColumnFoot", "Wall", "base", p[1], -1, p[2], 9, 3.5, 9, { turn = i * 9 })
		S.drum("ForecourtColumn", "Wall", "body", p[1], 2, p[2], p[3], 6, { lean = Sheet.pick(i, 5, -3, 3) })
	end
	S.drum("FallenDrum", "Wall", "cap", 38, 2.5, 30, 10, 6, { turn = 52, lean = 90 })
	S.drum("FallenDrum", "Wall", "body", -50, 2.5, 36, 8, 6, { turn = 15, lean = 90 })
	S.box("StatueFoot", "Wall", "base", -78, -1, 58, 14, 6, 14, { turn = 12 })
	S.box("BrokenStatue", "Mass", "body", -78, 5, 58, 8, 13, 7, { turn = 12, lean = -4 })
	S.box("StatueHead", "Mass", "cap", -69, -1, 37, 8, 8, 8, { turn = 40, lean = 24 })
	S.box("LampPost", "Wall", "base", 14, 0, 35, 1.6, 9, 1.6)
	S.box("Lamp", "Wall", "lamp", 14, 9, 35, 2.2, 2.6, 2.2, { loose = true, lamp = 28 })
	S.box("Lamp", "Wall", "lamp", 0, 42, 116, 2.2, 2.6, 2.2, { loose = true, lamp = 26 })
	return { name = "TempleRuins", centre = centre, radius = 170, tones = OLD_STONE, rows = rows }
end

local CRYPT = {
	base = rgb(58, 56, 66),
	body = rgb(104, 100, 112),
	cap = rgb(150, 146, 156),
	accent = rgb(200, 60, 80),
	path = rgb(128, 122, 124),
	earth = rgb(96, 98, 84),
	lamp = rgb(255, 186, 104),
}

-- A burial hill with one door as high as a house. The door stays shut; the court before it does not. The golem walks
-- past to the west and sees 150 studs far: the walls on that side stand between it and everything one stops to use.
local function catacombs(ground: Sheet.Ground, centre: Vector2, road: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local S = Sheet.new(frameAt(ground, centre, V2(0, -1)), rows)

	S.box("GraveWay", "Route", "path", 18, -0.4, -56, 52, 0.8, 12)
	S.wedge("CourtRamp", "Walk", "cap", 0, 0, -48, 22, 2, 4)
	S.box("Court", "Walk", "body", 0, -1, -9, 54, 3, 74)
	S.box("CourtWay", "Route", "path", 0, 1.7, -14, 12, 0.6, 60)
	for i, p in { { 15, 20, 14 }, { -5, 20, 10 }, { -24.5, 19, 6 } } do
		S.box("CourtWall", "Wall", if i == 2 then "body" else "base", -28.5, -1, p[1], 3, p[3] + 1, p[2])
	end

	-- The hill: three tiers off each other's middle, with slopes where the outline would step.
	S.box("BurialHill", "Mass", "earth", -6, -2, 56, 84, 38, 40, { turn = 3 })
	S.box("BurialHill", "Mass", "earth", 5, 35, 58, 62, 20, 32, { turn = -6 })
	S.box("BurialHill", "Mass", "body", -7, 54, 54, 36, 13, 22, { turn = 9 })
	S.wedge("HillShoulder", "Mass", "earth", 49, -2, 56, 40, 30, 26, { turn = -90 })
	S.wedge("HillShoulder", "Mass", "earth", -60, -2, 55, 36, 22, 28, { turn = 90 })
	S.wedge("HillShoulder", "Mass", "earth", -37, 35, 58, 28, 17, 24, { turn = 90 })
	S.wedge("HillShoulder", "Mass", "body", 21, 54, 55, 22, 10, 20, { turn = -90 })

	-- The front: a door 24 wide and 30 high. The seal hangs low enough to read.
	S.wall("CryptFront", "body", V3(-38, 0, 33), V3(38, 0, 33), 40, 8, { at = 38, w = 24, h = 30 })
	S.box("SealedDoor", "Wall", "base", 0, 0, 34, 24, 30, 4)
	S.box("DoorSeam", "Wall", "cap", 0, 2, 31.6, 1.4, 28, 1, { loose = true })
	S.drum("DoorSeal", "Use", "accent", 0, 10.5, 32.4, 2, 15, { tilt = -90, use = "Readable" })
	S.box("Lintel", "Wall", "cap", 0, 30, 28, 40, 6, 6, { lean = -1 })
	S.wedge("BrokenPediment", "Mass", "body", -14, 40, 33, 8, 14, 30, { turn = 90 })
	S.wedge("BrokenPediment", "Mass", "body", 20, 40, 33, 8, 7, 18, { turn = -90 })
	for i, p in { { -29, 34 }, { -18, 38 }, { 18, 27 }, { 29, 36 } } do
		S.box("Buttress", "Wall", "base", p[1], 0, 27.5, 5, p[2], 5, { tilt = i % 2 })
	end
	-- Two towers clear of the hill on both sides, so the road sees three shapes with sky between them: a tall one with a
	-- split top behind the hill's east end, a broken one that leans out over the court's west side.
	S.box("TallTower", "Mass", "base", 81, -1, 66, 15, 50, 15)
	S.box("TallTower", "Mass", "body", 81, 49, 66, 12, 16, 12, { lean = -2 })
	S.wedge("TowerSpire", "Mass", "base", 81, 64, 69, 10, 22, 6)
	S.wedge("TowerSpire", "Mass", "base", 81, 64, 63, 10, 22, 6, { turn = 180 })
	S.box("BrokenTower", "Mass", "base", -50, -1, 0, 16, 47, 16, { turn = 25, lean = 6 })
	S.wedge("BrokenTower", "Mass", "body", -50, -1, 0, 16, 15, 16, { turn = 25, lean = 6, up = 47 })

	-- The lock: two burning stones and a written one round a ring. The written one names the tomb.
	S.drum("LockRing", "Walk", "cap", 0, 2, 9, 0.5, 18)
	S.box("LockRune", "Use", "accent", 0, 2.5, 9, 12, 0.2, 12, { loose = true, use = "RuneRing" })
	S.box("LockLamp", "Wall", "cap", -15, 2, 12, 4, 7, 4, { flame = 4 })
	S.box("LockLamp", "Wall", "cap", 15, 2, 14, 4, 5, 4, { flame = 4 })
	S.spot("LockStone", "Readable", 0, 2, 21, 4, 4, 4)

	-- Two unequal stones where the way comes in, then the graves: no two stand the same way.
	S.box("GateStone", "Wall", "base", 33, -1, -64, 6, 17, 4, { turn = -8, tilt = 3 })
	S.box("GateStone", "Wall", "cap", 34, -1, -46.5, 5, 11, 4, { turn = 13, tilt = -8 })
	S.box("Lamp", "Wall", "lamp", 33, 6, -61, 2, 2.4, 2, { loose = true, lamp = 28 })
	for i, p in
		{
			{ -4, -69, 4.5, 12, 14 },
			{ 9, -67, 3.8, 7, -19 },
			{ 21, -71, 5, 9.5, 9 },
			{ -16, -60, 4.2, 10, 22 },
			{ -19, -51, 5.2, 6.5, 2 },
			{ -34, -43, 4, 13, -12 },
			{ 35, -35, 4.8, 8, 26 },
			{ 43, -42, 3.6, 11, -10 },
			{ 46, -31, 5, 6, 3 },
			{ 19, -36, 4.6, 9, 17 },
			{ -20, -28, 3.8, 12, -4 },
			{ 20, -21, 5, 7, -23 },
		}
	do
		local inside = math.abs(p[1]) < 27 and p[2] > -46
		S.box(
			"GraveMarker",
			"Wall",
			if i % 3 == 0 then "cap" else "body",
			p[1],
			if inside then 1 else -1,
			p[2],
			p[3],
			p[4],
			2,
			{ turn = Sheet.pick(i, 10, -20, 20), tilt = p[5], lean = Sheet.pick(i, 11, -6, 6) }
		)
	end

	-- The side tomb, on the side away from the golem. The chest stands in its middle, 13 from every outer face:
	-- nobody opens it through a wall.
	local x0, x1, z0, z1 = 39, 63, -20, 4
	S.box("TombFloor", "Walk", "cap", 51, -1, -8, 24, 3, 24)
	S.box("TombStep", "Walk", "cap", 33, -1, -8, 13, 3, 12)
	S.wall("TombWall", "body", V3(x0, 2, z0), V3(x0, 2, z1), 13, 2, { at = 12, w = 7, h = 9 })
	S.wall("TombWall", "body", V3(x1, 2, z0), V3(x1, 2, z1), 13, 2)
	S.wall("TombWall", "base", V3(x0, 2, z0), V3(x1, 2, z0), 13, 2)
	S.wall("TombWall", "base", V3(x0, 2, z1), V3(x1, 2, z1), 13, 2)
	S.box("TombRoof", "Wall", "cap", 51, 15, -8, 26, 2.5, 26)
	S.box("TombRoof", "Wall", "body", 52, 17.5, -8, 17, 3, 17, { turn = -5 })
	S.spot("TombChest", "SeaChest", 51, 2, -8, 4, 3, 3)
	S.spot("MissingName", "Readable", 61.3, 4, -8, 1.4, 6, 7)
	S.box("Lamp", "Wall", "lamp", 51, 12, 2, 2, 2.4, 2, { loose = true, lamp = 24 })

	Sheet.trail(rows, ground, { road, V2(-1006, -293), centre + V2(44, -56) }, {})
	return { name = "Catacombs", centre = centre, radius = 120, tones = CRYPT, rows = rows }
end

local MINE = {
	base = rgb(84, 74, 70),
	body = rgb(132, 118, 108),
	cap = rgb(176, 160, 142),
	accent = rgb(142, 128, 186),
	path = rgb(140, 124, 106),
	timber = rgb(122, 92, 64),
	iron = rgb(62, 62, 70),
	lamp = rgb(255, 190, 110),
}

-- A mine head on the high shelf: a chained portal in the rock, a winding tower beside it and crystals through the top.
-- The golem's walk passes in front, 177 studs off the middle: the chest and the easy ore stand in the yard behind the
-- 150 it sees, only the spoil heap and the gate of the marked way lie inside.
local function mine(ground: Sheet.Ground, centre: Vector2, road: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local out = V2(-0.65, 0.76).Unit
	local S = Sheet.new(frameAt(ground, centre, out), rows)

	S.box("CartWay", "Route", "path", 0, -0.4, -36, 10, 0.8, 126)
	S.box("MineYard", "Walk", "body", 0, -0.6, 8, 64, 0.8, 36)

	S.box("Bluff", "Mass", "body", -2, -2, 61, 88, 46, 52, { turn = 3 })
	S.box("Bluff", "Mass", "cap", -8, 43, 64, 62, 18, 38, { turn = -7 })
	S.box("BluffShoulder", "Mass", "base", -38, -2, 56, 22, 30, 36, { turn = 12 })
	for i, p in
		{
			{ 14, 40, 52, 11, 48, -16, -8 },
			{ 28, 34, 56, 9, 40, -31, 4 },
			{ 2, 46, 60, 13, 57, -4, -5 },
			{ -14, 52, 54, 8, 34, 18, -10 },
			{ 20, 40, 68, 7, 30, -24, 14 },
			{ -26, 54, 64, 7, 22, 30, 6 },
		}
	do
		local wide, tall = p[4], p[5] - p[4]
		S.box("Crystal", "Mass", "accent", p[1], p[2], p[3], wide, tall, wide, {
			turn = i * -26,
			lean = p[6],
			tilt = p[7],
		})
		S.tip("CrystalTip", "Mass", "accent", p[1], p[2], p[3], wide, wide * 1.7, wide, {
			turn = i * -26,
			lean = p[6],
			tilt = p[7],
			up = tall,
		})
	end

	-- The portal: 28 wide, 32 high, barred and chained. What the lock says is the only thing to use here today.
	S.box("PortalPost", "Wall", "timber", -18, -1, 31, 8, 39, 10)
	S.box("PortalPost", "Wall", "timber", 18, -1, 31, 8, 37, 10, { lean = 1.5 })
	S.box("PortalLintel", "Wall", "timber", 0, 33, 30, 52, 8, 11, { lean = 2 })
	S.box("PortalLintel", "Wall", "iron", 2, 41, 31, 36, 4, 9, { lean = -1 })
	S.box("SealedDoor", "Wall", "iron", 0, 0, 34, 28, 33, 4)
	S.beam("DoorBar", "Wall", "timber", V3(-14, 5, 30.5), V3(14, 27, 30.5), 2, 4)
	S.beam("DoorBar", "Wall", "timber", V3(14, 6, 30), V3(-14, 25, 30), 3, 3.4)
	S.beam("DoorChain", "Wall", "iron", V3(-14, 12, 29), V3(14, 9, 29), 1.4, 1.4, { loose = true })
	S.spot("LockPlate", "Readable", 0, 5, 27.8, 7, 7, 1.4)

	-- The winding tower: four legs that lean together, a wheel on top and the cable into the hill.
	local foot = V3(-68, 0, 4)
	for i, p in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local from = foot + V3(p[1] * 13, -2, p[2] * 13)
		S.beam("TowerLeg", "Frame", "timber", from, foot + V3(p[1] * 4.5, 60, p[2] * 4.5), 3.4, 3.4)
		local q = ({ { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } })[i]
		local low, high = foot + V3(p[1] * 10.6, 14, p[2] * 10.6), foot + V3(q[1] * 7.6, 36, q[2] * 7.6)
		S.beam("TowerBrace", "Frame", "timber", low, high, 1.8, 1.8, { loose = true })
	end
	S.box("TowerDeck", "Frame", "iron", -68, 59, 4, 14, 2.5, 14, { turn = -3 })
	S.drum("TowerWheel", "Frame", "iron", -69.5, 70, 4, 3, 20, { lean = 90 })
	S.beam("TowerCable", "Frame", "iron", V3(-66, 78, 8), V3(-40, 44, 46), 1, 1, { loose = true })

	-- The old adit: the one part of the mine still open. In at the front, past the ore, out at the back.
	local x0, x1, z0, z1 = 48, 68, 14, 42
	S.box("AditFloor", "Walk", "path", 58, -0.5, 28, 20, 0.8, 28)
	S.wall("AditFront", "timber", V3(x0 - 5, 0, z0), V3(x1 + 5, 0, z0), 17, 3, { at = 15, w = 10, h = 11 })
	S.wall("AditWall", "body", V3(x0, 0, z0), V3(x0, 0, z1), 15, 5)
	S.wall("AditWall", "body", V3(x1, 0, z0), V3(x1, 0, z1), 15, 5)
	S.wall("AditWall", "body", V3(x0, 0, z1), V3(x1, 0, z1), 15, 5, { at = 10, w = 7, h = 9 })
	S.box("AditRoof", "Mass", "body", 58, 14, 30, 32, 9, 32, { turn = -4 })
	S.box("AditRoof", "Mass", "cap", 61, 22, 32, 20, 7, 21, { turn = 9 })
	S.spot("AditOre", "Amethyst ore", 63, 0, 30, 7, 5, 7)
	S.spot("AditTablet", "Readable", 43, 0, 6, 3, 5, 2)

	-- The yard: iron to take today, the chest, and one starglass at the chained door for later.
	for i, p in { { 25, 16 }, { 26, -4 }, { -24, 14 } } do
		S.spot("YardOre", "Iron ore", p[1], -0.5, p[2], 6, 4 + i % 2, 6)
	end
	S.spot("DoorOre", "Starglass ore", -30, -0.5, 31.5, 8, 7, 8)
	S.spot("CartChest", "SeaChest", -19, 0, 6, 4, 3, 3)
	S.box("OreCart", "Wall", "iron", -11, 1.4, -8, 6, 5, 9, { turn = -6 })

	-- The spoil heap to look out from, and the foreman's hut.
	S.wedge("SpoilHeap", "Walk", "cap", 48, -1, -56, 34, 13, 30)
	S.box("SpoilTop", "Walk", "cap", 48, -1, -32, 34, 13, 18)
	S.wedge("SpoilBack", "Walk", "body", 48, -1, -13, 30, 13, 20, { turn = 180 })
	local h0, h1, k0, k1 = -58, -38, -52, -36
	S.wall("HutWall", "timber", V3(h1, 0, k0), V3(h1, 0, k1), 10, 1.6, { at = 8, w = 7, h = 9 })
	S.wall("HutWall", "timber", V3(h0, 0, k0), V3(h0, 0, k1), 10, 1.6)
	S.wall("HutWall", "timber", V3(h0, 0, k0), V3(h1, 0, k0), 10, 1.6)
	S.wall("HutWall", "timber", V3(h0, 0, k1), V3(h1, 0, k1), 10, 1.6)
	S.wedge("HutRoof", "Wall", "base", -48, 10, -49.5, 25, 9, 11)
	S.wedge("HutRoof", "Wall", "base", -48, 10, -38.5, 25, 9, 11, { turn = 180 })
	S.spot("Foreman", "NPC_Anchor", -28, 0, -46, 3, 6, 3)
	S.spot("HutFire", "CookingFire", -24, 0, -36, 4, 2, 4)
	S.box("LampPost", "Wall", "timber", 10, 0, -84, 1.6, 10, 1.6)
	S.box("Lamp", "Wall", "lamp", 10, 10, -84, 2.2, 2.6, 2.2, { loose = true, lamp = 28 })
	S.box("Lamp", "Wall", "lamp", -24, 28, 24, 2.4, 3, 2.4, { loose = true, lamp = 30 })
	S.box("Lamp", "Wall", "lamp", 58, 11.5, 24, 2, 2.4, 2, { loose = true, lamp = 22 })

	-- The way from the road: past a tipped cart and the first iron, across the golem's walk (only flat flags lie on it)
	-- and to a last bend on the brow of the hill, where the whole portal and all crystals come into the open.
	local W = Sheet.new(CFrame.identity, rows)
	W.box("OreCart", "Wall", "iron", 1106, ground(1106, -322) - 0.5, -322, 6, 5, 9, { turn = 63, lean = 74 })
	W.spot("WayOre", "Iron ore", 1095, ground(1095, -306) - 1.2, -306, 6, 5.7, 6)
	Sheet.trail(rows, ground, { road, V2(1127, -338), V2(1160, -440), centre + out * 104 }, {
		{ at = V2(1145, -395), r = 60, flat = true },
	})
	return { name = "CrystalMineGate", centre = centre, radius = 120, tones = MINE, rows = rows }
end

return function(ground: Sheet.Ground, L: any): { Sheet.Site }
	local poi = L.POI
	return {
		shrine(ground, poi.hilltopShrine),
		temple(ground, poi.templeRuins),
		-- 74 studs off the sign: the pad's middle lies 120 from the golem's walk, this keeps every wall 48 or more away.
		catacombs(ground, V2(-1073, -240), V2(-793, -395)),
		mine(ground, poi.crystalMineGate, V2(1039, -204)),
	}
end

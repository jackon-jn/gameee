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

local BLEACHED = {
	base = rgb(104, 108, 118),
	body = rgb(182, 187, 192),
	cap = rgb(222, 227, 231),
	path = rgb(164, 166, 164),
	moss = rgb(104, 128, 84), -- the only colour up here
	wood = rgb(122, 114, 106),
	iron = rgb(66, 68, 76),
	lamp = rgb(255, 190, 110),
}

-- A broken sun ring over an altar terrace on one side of the road, a lookout on the other.
local function shrine(ground: Sheet.Ground, centre: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local frame = frameAt(ground, centre, V2(1, 1))
	local S = Sheet.new(frame, rows)

	-- The terrace: a dark course at its foot, a kerb with pieces missing, and the far right corner fallen away.
	S.box("ShrineWay", "Route", "path", 0, -0.4, 18, 10, 0.8, 7)
	S.wedge("AltarRamp", "Walk", "path", 0, 0, 25, 22, 4, 8)
	S.box("AltarTerrace", "Walk", "body", 0, -1, 47.5, 48, 5, 37)
	S.box("AltarTerrace", "Walk", "body", -4.5, -1, 71, 39, 5, 10)
	S.box("TerraceFoot", "Wall", "base", 0, -1, 47.5, 49.2, 2.2, 38.2)
	S.box("TerraceFoot", "Wall", "base", -4.5, -1, 71.3, 40.2, 2.2, 10.6)
	for i, p in
		{
			{ -16.2, 29.7, 11, 2.2, 1.4 },
			{ 14.4, 29.8, 7.4, 2.4, 1.1 },
			{ -23.3, 39, 2.4, 8, 1.2 },
			{ -23.4, 61.6, 2.2, 12, 1.6 },
			{ 23.4, 37.6, 2.2, 8, 1.5 },
			{ 23.3, 55, 2.4, 15.6, 1.1 },
			{ -14, 75.4, 12.4, 2.2, 1.2 },
		}
	do
		S.box("TerraceKerb", "Wall", "cap", p[1], 3.6, p[2], p[3], p[5] + 0.4, p[4], { turn = Sheet.pick(i, 3, -2, 2) })
	end
	for i, p in { { 17.6, 68.6, 5.4, 3.4, 5 }, { 19.2, 72.8, 4, 2.4, 3.2 }, { 16, 73.4, 3.4, 1.8, 4.2 } } do
		S.box("TerraceRubble", "Wall", if i == 2 then "cap" else "body", p[1], -0.8, p[2], p[3], p[4], p[5], {
			turn = i * 31,
			lean = Sheet.pick(i, 5, -9, 9),
		})
	end
	S.wedge("UpperRamp", "Walk", "path", -3, 4, 44, 16, 3, 6)
	S.box("UpperTerrace", "Walk", "base", 0, 4, 56, 30, 2.4, 18)
	S.box("UpperFloor", "Walk", "body", 0, 6.2, 56, 30.8, 0.8, 18.8)

	-- What people come for. The altar carries an eight-pointed star, cut dark into the pale stone.
	S.spot("RuneTable", "Readable", -4, 7, 51, 8, 4, 4, "body")
	S.box("RuneTop", "Wall", "cap", -4, 10.4, 51, 8.8, 0.9, 4.8, { loose = true })
	for i, long in { 6, 4.4, 5.2 } do
		S.box("RuneLine", "Wall", "base", -4.4 + i % 2 * 0.8, 10.2 - i * 0.85, 49, long, 0.4, 0.6, { loose = true })
	end
	S.chest("ShrineChest", 10, 4, 70, "wood", "iron")
	S.box("StarAltar", "Use", "body", 10, 7, 60, 8, 1.2, 8, { use = "StarLanding" })
	for i = 0, 3 do
		S.box("StarLine", "Wall", "base", 10, 8, 60, if i % 2 == 0 then 7 else 4.6, 0.5, 0.8, {
			turn = i * 45,
			loose = true,
		})
	end

	-- The ring: 14 pieces with the upper right gone, so the outline is a broken sun and not a hoop. It turns its face to
	-- the road from the town, where most people first see it, and still shows more than half of it from the other end
	-- and from the lookout: square to the terrace, everybody who comes along the road would see it edge-on. It is the
	-- palest thing on the hill; what is left of its rays is broken off at three lengths.
	local hub, radius, ringTurn = V3(-12, 55, 56), 28, 120
	local across = V3(math.cos(math.rad(ringTurn)), 0, -math.sin(math.rad(ringTurn)))
	local rays = { [0] = 10, [4] = 4, [5] = 7, [8] = 4, [10] = 10, [11] = 7, [12] = 4 }
	for i = 0, 13 do
		if i ~= 2 and i ~= 3 then
			local a = math.rad(i * 360 / 14 + 6)
			local away = across * math.sin(a) + V3(0, math.cos(a), 0)
			local along = across * math.cos(a) - V3(0, math.sin(a), 0)
			local at = hub + away * radius
			local thick = if i % 3 == 0 then 10 else 9
			local tone = if i % 3 == 1 then "body" else "cap"
			S.beam("SunRing", "Mass", tone, at - along * 6.9, at + along * 6.9, 9 + i % 2 * 0.6, thick) -- no two flush
			local lip = hub + away * 22.6
			S.beam("RingLip", "Mass", "body", lip - along * 5.3, lip + along * 5.3, 5.4 + i % 2 * 0.6, 4)
			local ray = rays[i]
			if ray then
				local from = hub + away * (radius + 4) + along * Sheet.pick(i, 2, -2, 2)
				local R = Sheet.new(frame * CFrame.fromMatrix(from, along, away), rows)
				R.box("SunRay", "Mass", "cap", 0, 0, 0, 5, ray, 5)
				R.wedge("SunRay", "Mass", "body", 0, ray, 0, 5, 4, 5, { turn = if i % 2 == 0 then 90 else -90 })
			end
		end
	end
	for _, f in { { -12, 16, 30, 12 }, { 14, 12, 28, 10 } } do -- from the ground: they stand over the terrace's edge
		local at = hub + across * f[1]
		local low = math.floor((f[3] + 5) * 0.55)
		S.box("RingFoot", "Mass", "base", at.X, -1, at.Z, f[2], low, f[4], { turn = ringTurn })
		S.box("RingFoot", "Mass", "body", at.X, low - 1.6, at.Z, f[2] - 3, f[3] + 5.6 - low, f[4] - 1.6, {
			turn = ringTurn,
		})
		S.box("FootBand", "Wall", "cap", at.X, low - 1.4, at.Z, f[2] + 1, 1.8, f[4] + 1, { turn = ringTurn })
	end
	S.box("RingPiece", "Wall", "cap", -17.2, 2.6, 33, 7, 6.4, 11.6, { turn = 80, lean = 8 })
	S.box("RingRubble", "Wall", "body", -12.6, 3.6, 45.4, 3.8, 2.8, 5.6, { turn = -12 })

	-- Standing stones on both sides of the road, no two alike and no pair in mirror: rough blades that get narrower
	-- upward, with a slanted top. The tallest two still have a companion that broke off low.
	local function monolith(i: number, x: number, z: number, tall: number, broken: boolean)
		local w, d = Sheet.pick(i, 1, 4.2, 5.4), Sheet.pick(i, 2, 3.2, 4.2)
		S.box("StoneFoot", "Wall", "base", x, -1, z, w + 5, 2.4, d + 3, { turn = i * 47 })
		local M = Sheet.new(
			frame
				* CFrame.new(x, -1, z)
				* CFrame.Angles(0, math.rad(i * 47 + 14), 0)
				* CFrame.Angles(0, 0, math.rad(Sheet.pick(i, 4, -5, 5))),
			rows
		)
		M.box("StandingStone", "Wall", "body", 0, 0, 0, w, tall, d)
		M.wedge("StoneSide", "Wall", "body", -w / 2 - 0.9, 0, 0, d - 0.6, tall * 0.8, 1.8, { turn = 90 })
		M.wedge("StoneSide", "Wall", "base", w / 2 + 0.7, 0, 0, d - 0.7, tall * 0.46, 1.4, { turn = -90 })
		M.wedge("StoneTop", "Wall", if broken then "body" else "cap", 0, tall, 0, d, w * 0.6, w, {
			turn = if i % 2 == 0 then 90 else -90,
		})
		local side = if i % 2 == 0 then 1 else -1
		M.wedge("StoneMoss", "Wall", "moss", 0, 0.8, side * (d / 2 + 0.5), w + 1, Sheet.pick(i, 6, 2.4, 5), 1.4, {
			turn = if side > 0 then 180 else 0,
			loose = true,
		})
	end
	for i, p in
		{
			{ -40, 24, 24, 0 },
			{ 47, 31, 15, 1 },
			{ -60, 22, 33, 0 },
			{ 43, 53, 8, 1 },
			{ -31, -24, 18, 0 },
			{ 38, -32, 29, 0 },
			{ 60, -23, 11, 1 },
			{ -53, -31, 26, 0 },
		}
	do
		monolith(i, p[1], p[2], p[3], p[4] == 1)
	end
	for i, p in { { -33, 44, 9, 28 }, { 52, -40, 7, 71 } } do
		local L = Sheet.new(
			frame
				* CFrame.new(p[1], 1.2, p[2])
				* CFrame.Angles(0, math.rad(p[4]), 0)
				* CFrame.Angles(0, 0, math.rad(86)),
			rows
		)
		L.box("FallenStone", "Wall", "body", 0, 0, 0, 4.4, p[3], 5)
		L.wedge("StoneTop", "Wall", "cap", 0, p[3], 0, 5, 3, 4.4, { turn = 90 })
		S.box("StoneMoss", "Wall", "moss", p[1] - 2, -0.5, p[2] + i, 7, 0.8, 8, { turn = i * 40, loose = true })
	end
	for i, p in { { -20, 4, 56.6, 6, 7 }, { 19.4, 4, 46, 7, 5 }, { -9.6, 8, -36, 6, 5 }, { 3, 4, 71.6, 8, 4 } } do
		S.box("MossPlate", "Walk", "moss", p[1], p[2] - 0.4, p[3], p[4], 0.7, p[5], { turn = i * 33, loose = true })
	end

	-- The lookout, 8 above the road and clear of the Waystone on it: the way to the hub on one hand, the castle on the
	-- other.
	S.wedge("LookoutRamp", "Walk", "path", 0, 0, -22.2, 16, 8, 16, { turn = 180 })
	S.box("Lookout", "Walk", "body", 0, -1, -40.7, 30, 9, 21)
	S.box("LookoutFoot", "Wall", "base", 0, -1, -40.7, 31.4, 3, 22.2)
	S.box("LookoutLip", "Wall", "cap", -15, 6.8, -43.6, 1.4, 1.5, 15.8)
	S.box("LookoutLip", "Wall", "cap", 15, 6.8, -38.2, 1.4, 1.6, 12.4)
	S.box("LookoutKerb", "Wall", "cap", -8.8, 7.6, -49.4, 12.4, 3.4, 3, { turn = 4 })
	S.box("LookoutKerb", "Wall", "body", 7.5, 7.6, -49.4, 14, 2.6, 3, { turn = -3 })
	S.spot("LookoutBench", "PhotoSpot", 0, 8, -47.2, 7, 1.6, 2.4, "cap")
	S.box("LampPost", "Wall", "base", 13, 8, -34.7, 1.6, 9, 1.6)
	S.box("Lamp", "Wall", "lamp", 13, 17, -34.7, 2.2, 2.6, 2.2, { loose = true, lamp = 26 })
	S.box("LampPost", "Wall", "base", 14.7, 7, 63.9, 1.6, 7, 1.6)
	S.box("Lamp", "Wall", "lamp", 14.7, 14, 63.9, 2.2, 2.6, 2.2, { loose = true, lamp = 44 })
	return { name = "HilltopShrine", centre = centre, radius = 90, tones = BLEACHED, rows = rows }
end

local TEMPLE = {
	base = rgb(98, 92, 86),
	body = rgb(166, 152, 126),
	cap = rgb(206, 194, 164),
	accent = rgb(150, 66, 52),
	inlay = rgb(66, 60, 60),
	path = rgb(146, 134, 112),
	turf = rgb(98, 120, 56),
	moss = rgb(116, 128, 82),
	leaf = rgb(92, 134, 54),
	leafDark = rgb(62, 96, 48),
	leafLight = rgb(132, 164, 72),
	bark = rgb(92, 72, 58),
	barkLight = rgb(126, 102, 78),
	lamp = rgb(255, 190, 110),
}

-- A stepped temple north of the road's bend with a great tree through its back; a fallen root is the way out.
local function temple(ground: Sheet.Ground, centre: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local frame = frameAt(ground, centre, V2(0, 1))
	local S = Sheet.new(frame, rows)

	-- Ground and tiers. Every tier has a pale lip, so its edge shows against the wall under it.
	S.box("TempleWay", "Route", "path", 0, -0.4, 27, 18, 0.8, 24)
	for i, p in { { -15, 25, 9, 8 }, { 16.5, 21, 10, 7 }, { -20, 34, 8, 9 }, { 24, 29, 8, 8 } } do
		S.box("ForecourtSlab", "Walk", if i % 2 == 0 then "path" else "body", p[1], -0.8, p[2], p[3], 1.1, p[4], {
			turn = i * 13 - 30,
		})
	end
	S.wedge("GrandStair", "Walk", "cap", 0, 0, 61, 22, 30, 44)
	for i = 0, 13 do -- the steps are only drawn: 0.4 proud of the slope people walk on
		S.box("StairLine", "Wall", "body", 0, 0.2 + i * 2.1, 40.2 + i * 3.08, 21.8, 0.8, 1, { loose = true })
	end
	S.box("LowerTier", "Walk", "body", 0, -1, 103, 110, 9.8, 80)
	S.box("TierLip", "Walk", "cap", 0, 8.8, 103, 112, 1.2, 82)
	S.box("MiddleTier", "Walk", "body", 0, 10, 103, 86, 8.8, 60)
	S.box("TierLip", "Walk", "cap", 0, 18.8, 103, 88, 1.2, 62)
	S.box("UpperTier", "Walk", "body", 0, 20, 103, 58, 9.4, 40)
	S.box("UpperFloor", "Walk", "base", 0, 29.2, 103, 58.6, 0.8, 40.6)
	for i, p in
		{
			{ -45, 1.5, 63, 13, 5.5 },
			{ -26, 1.5, 63, 13, 5.5 },
			{ 25, 1.5, 63, 13, 5.5 },
			{ -34, 12, 73, 11, 5 },
			{ -20, 12, 73, 11, 5 },
			{ 21, 12, 73, 10, 5 },
			{ -21, 22, 83, 11, 5.5 },
			{ 21, 22, 83, 11, 5.5 },
		}
	do
		S.box("TierPanel", "Wall", "base", p[1], p[2], p[3], p[4], p[5], 0.8, { loose = true })
		if i % 3 ~= 2 then
			S.box("PanelInlay", "Wall", "inlay", p[1], p[2] + 1.2, p[3], p[4] - 4, p[5] - 2.4, 1.4, { loose = true })
		end
	end
	for _, side in { -1, 1 } do
		S.box("StairCheek", "Wall", "base", 13.8 * side, -1, 46, 5.6, 8, 8)
		S.box("StairCheek", "Wall", "base", 13.8 * side, -1, 57, 5.6, if side < 0 then 15 else 10.8, 14)
		S.box("CheekCap", "Wall", "cap", 14.1 * side, 7, 45.8, 6.4, 1.4, 9)
	end
	S.box("CheekCap", "Wall", "cap", -14.1, 14, 57, 6.4, 1.4, 14.6)
	S.drum("FireBowl", "Wall", "inlay", 14.3, 8.4, 44.4, 1.6, 4.6, { loose = true, flame = 4, lamp = 28 })
	S.wedge("BrokenCorner", "Walk", "turf", 50, 0, 56, 22, 10, 13, { turn = -8 })
	S.wedge("BrokenCorner", "Walk", "turf", 36, 10, 66.6, 17, 10, 12, { turn = 6 })
	S.wedge("TurfBank", "Walk", "turf", -60, -1, 95, 40, 8, 12, { turn = 90 })
	S.wedge("TurfBank", "Walk", "turf", 60.5, -1, 93, 28, 6, 13, { turn = -90 })
	S.wedge("TurfBank", "Walk", "turf", 60, -1, 122, 30, 6.6, 12, { turn = -90 })
	for i, p in
		{
			{ -46, 10, 84, 13, 9 },
			{ 49, 10, 80, 10, 14 },
			{ -36, 20, 112, 9, 14 },
			{ 37, 20, 90, 10, 12 },
			{ 24, 30, 117, 9, 10 },
			{ -24, 30, 90, 8, 9 },
		}
	do
		S.box("MossPlate", "Walk", if i % 2 == 0 then "turf" else "moss", p[1], p[2] - 0.5, p[3], p[4], 0.8, p[5], {
			turn = i * 25,
		})
	end
	-- Blocks that came off the edges, each against the wall it fell from.
	for i, p in
		{
			{ -49, -1, 60, 8, 5, 6 },
			{ -43, -1, 60.5, 6, 4, 5 },
			{ -48.5, 4, 60.5, 5, 5.2, 4.6 },
			{ 30, -1, 60.5, 7, 4.5, 5 },
			{ -38, 10, 70.5, 6, 4, 5 },
			{ 53, 10, 69, 5, 4, 7 },
			{ 25, 20, 81, 7, 4, 4 },
		}
	do
		S.box("FallenBlock", "Wall", if i % 2 == 0 then "body" else "cap", p[1], p[2], p[3], p[4], p[5], p[6], {
			turn = Sheet.pick(i, 6, -14, 14),
			lean = Sheet.pick(i, 7, -5, 5),
		})
	end

	-- The sanctuary: in at the front, out through the east side to the root. The roof lies only on the tree's side; the
	-- other half came down, so light and camera get in.
	local floor = 30
	S.wall("SanctuaryWall", "body", V3(-8, floor, 95), V3(18.5, floor, 95), 18, 3, { at = 8, w = 10, h = 13 })
	S.wall("SanctuaryWall", "body", V3(-18.5, floor, 95), V3(-8, floor, 95), 12, 3)
	S.wall("SanctuaryWall", "body", V3(17, floor, 96.5), V3(17, floor, 117.5), 18, 3)
	S.wall("SanctuaryWall", "body", V3(3, floor, 119), V3(18.5, floor, 119), 18, 3)
	S.wall("SanctuaryWall", "body", V3(-6, floor, 119), V3(3, floor, 119), 13, 3)
	S.wall("SanctuaryWall", "body", V3(-18.5, floor, 119), V3(-6, floor, 119), 6, 3)
	S.wall("SanctuaryWall", "body", V3(-17, floor, 117.5), V3(-17, floor, 101), 15, 3, { at = 9.5, w = 9, h = 12 })
	S.wall("SanctuaryWall", "body", V3(-17, floor, 101), V3(-17, floor, 96.5), 8, 3)
	-- Inside, a dark course runs along the foot of the walls and two pilasters stand on it behind the altar: one still
	-- reaches the roof, the other broke off with the wall.
	S.box("SanctuaryBase", "Wall", "base", 0, floor, 118, 33, 2.6, 2.2, { loose = true })
	S.box("SanctuaryBase", "Wall", "base", 16, floor, 107, 2.2, 2.6, 24, { loose = true })
	S.box("SanctuaryBase", "Wall", "base", -16, floor, 115.2, 2.2, 2.6, 4.4, { loose = true })
	S.box("SanctuaryBase", "Wall", "base", -16, floor, 100.1, 2.2, 2.6, 7.8, { loose = true })
	S.box("Pilaster", "Wall", "cap", 5.6, floor + 2.2, 117.5, 3, 14.4, 2, { loose = true })
	S.box("PilasterHead", "Wall", "base", 5.6, floor + 15.4, 117.4, 4.4, 2.2, 2.6, { loose = true })
	S.box("Pilaster", "Wall", "cap", -8.2, floor + 2.2, 117.5, 3, 6.6, 2, { loose = true, lean = 2 })
	S.box("Lintel", "Wall", "cap", 5.5, 48, 95, 29, 4, 6, { lean = 1.5 })
	S.box("Lintel", "Wall", "cap", -17, 45, 108.5, 5, 2, 17)
	for _, side in { -1, 1 } do
		S.box("DoorFrame", "Wall", "base", 5.9 * side, floor, 93.3, 2, 13, 0.8, { loose = true })
		-- One pale stone in each jamb, at two heights: stepping in, the near walls are not one shade.
		S.box("DoorStone", "Wall", "cap", 5.75 * side, floor + 6 + side, 95, 2, 4.4, 2.6, { loose = true })
		S.box("PorticoFoot", "Wall", "base", 11 * side, floor, 90.8, 6, 1.6, 6.4)
		S.box("PorticoPier", "Wall", "body", 11 * side, floor, 92.2, 5.2, if side > 0 then 18 else 10, 3)
	end
	S.box("DoorFrame", "Wall", "base", 0, 42.9, 93.3, 14, 2, 0.8, { loose = true })
	S.flute("PorticoColumn", "Wall", "cap", V3(11, 31.6, 90), V3(11, 40, 90), 4.4)
	S.flute("PorticoColumn", "Wall", "cap", V3(11, 40, 90), V3(11, 48.4, 90), 4)
	S.flute("PorticoColumn", "Wall", "cap", V3(-11, 31.6, 90), V3(-11, 38, 90), 4.4)
	S.box("RoofSlab", "Mass", "base", 11, 48.4, 108, 17, 4, 27, { tilt = -2 })
	S.box("RoofEdge", "Wall", "base", -0.5, 48.4, 100, 8, 3, 10, { lean = 3, tilt = -2 })
	S.box("RoofEdge", "Wall", "base", 1, 48.8, 116, 5, 3, 9, { lean = 5, turn = 8 })
	S.box("RoofFallen", "Wall", "base", -36.5, 19.6, 88, 15, 3, 11, { turn = 24, lean = -11 })
	for i, p in { { 15.5, 16, 7 }, { 9.5, 10, 6 }, { 4.5, 5, 4 } } do
		S.box("RoofComb", "Mass", "body", p[1], 51.8, 101 + i, p[3], p[2], 5, { lean = (i - 2) * 3 })
		S.box("CombCap", "Wall", "cap", p[1], 51.8, 101 + i, p[3] + 1.4, 1.6, 6.4, { lean = (i - 2) * 3, up = p[2] })
	end
	for i, p in { { -12.6, 114.5, 5.5, 4, 6 }, { -14.2, 98.2, 4.6, 3, 4 }, { -7, 115.6, 4, 2.4, 3.4 } } do
		S.box("Rubble", "Wall", if i == 2 then "cap" else "body", p[1], floor, p[2], p[3], p[4], p[5], { turn = i * 9 })
	end
	for i, p in { { 0.6, 99.4, 8.6, 5 }, { -0.8, 105, 7.6, 4.6 }, { -0.6, 109.8, 9, 3.6 } } do
		S.box("AisleFlag", "Walk", "cap", p[1], floor - 0.3, p[2], p[3], 0.6, p[4], { turn = i * 5 - 11 })
	end
	S.box("Altar", "Wall", "cap", -1, floor, 115, 8, 3.2, 5)
	S.box("AltarInlay", "Wall", "accent", -1, floor + 0.8, 112.4, 5, 1.2, 0.4, { loose = true })
	S.drum("FireBowl", "Wall", "inlay", -1, floor + 3.2, 115, 1.4, 3.4, { loose = true, flame = 3, lamp = 26 })
	S.spot("TempleTablet", "Readable", 14.4, floor, 103, 2, 5.5, 5, "cap")
	for i = 0, 2 do
		S.box("TabletLine", "Wall", "accent", 13.3, floor + 1.4 + i * 1.2, 103, 0.4, 0.5, 3.6 - i % 2, { loose = true })
	end
	S.chest("TempleChest", 9, floor, 113, "accent", "inlay") -- 3 off the back wall: the lid opens towards it

	-- The way out: a root 12 wide with one bend, level with the floor where it starts. It falls evenly to the highest
	-- ground across its end and runs on under the turf there: no step, and nobody walks into earth.
	local hill = -math.huge
	for x = -98, -93 do
		for z = 94, 108 do
			local p = frame * V3(x, 0, z)
			hill = math.max(hill, ground(p.X, p.Z) - frame.Y)
		end
	end
	local bends = { V2(-28.9, 111), V2(-54, 111), V2(-66, 109.2), V2(-95, 101) }
	local long = { 0, 0, 0, 0 }
	for i = 2, 4 do
		long[i] = long[i - 1] + (bends[i] - bends[i - 1]).Magnitude
	end
	local function spine(i: number): Vector3
		return V3(bends[i].X, floor + (hill - floor) * long[i] / long[4], bends[i].Y)
	end
	for i = 1, 3 do
		local way = (spine(i + 1) - spine(i)).Unit
		local right = way:Cross(Vector3.yAxis).Unit
		local over = right:Cross(way)
		local from = spine(i) - way * (if i == 1 then 0 else 1.6)
		local to = spine(i + 1) + way * (if i == 3 then 7 else 1.6)
		S.beam("RootBridge", "Route", "bark", from - over * 2.5, to - over * 2.5, 12, 5)
		for _, side in { -1, 1 } do
			local off = right * (side * 7.6) - over * (0.9 + i * 0.1)
			S.beam("RootRail", "Wall", "barkLight", from + off, to + off, 3.4, 4.6)
		end
	end

	-- The tree stays the tallest thing here: a leaning trunk out of the back of the temple and a crown in four masses,
	-- dark below and light on top.
	S.drum("TreeTrunk", "Mass", "bark", 34, 8, 122, 34, 13, { lean = 6, tilt = -3 })
	S.drum("TreeTrunk", "Mass", "bark", 34, 8, 122, 34, 9, { lean = 6, tilt = -3, up = 32 })
	local function limb(name: string, from: Vector3, to: Vector3, wide: number, thick: number)
		S.beam(name, "Mass", "barkLight", from, to, wide, thick)
	end
	limb("TreeRoot", V3(35, 26, 119), V3(52, 8, 88), 6, 5)
	limb("TreeRoot", V3(36, 25.4, 122), V3(68, -2, 134), 7, 6)
	limb("TreeRoot", V3(31, 34, 118), V3(20, 19, 82), 5, 4.4)
	limb("TreeRoot", V3(33, 22, 126), V3(18, 6, 145), 7, 6)
	limb("TreeBranch", V3(29, 56, 121), V3(14, 74, 114), 4.6, 4.6)
	limb("TreeBranch", V3(28, 58, 121), V3(43, 77, 128), 4.6, 4.6)
	for _, c in
		{
			{ 22, 64, 122, 12, 40, 1.5 },
			{ 44, 73, 130, 11, 33, -1.5 },
			{ 10, 75, 110, 9, 27, 1.5 },
			{ 33, 83, 116, 10, 25, 1 },
		}
	do
		local at, tall, wide, slant = V3(c[1], c[2], c[3]), c[4], c[5], c[6]
		local soft = { loose = true }
		S.flute("TreeCrown", "Mass", "leaf", at, at + V3(-slant, tall, slant), wide, soft)
		S.flute("CrownUnder", "Mass", "leafDark", at - V3(-slant, 4, 1), at + V3(0, 3, 0), wide * 0.72, soft)
		S.flute(
			"CrownTop",
			"Mass",
			"leafLight",
			at + V3(slant, tall - 2, 0),
			at + V3(0, tall + 4, 1),
			wide * 0.66,
			soft
		)
	end
	for _, v in { { 30, 60, 104, 17 }, { 14, 64, 104, 11 }, { 40, 67, 118, 20 }, { 5, 72, 104, 14 } } do
		S.box("Vine", "Wall", "leafDark", v[1], v[2] - v[4], v[3], 0.8, v[4], 0.8, { loose = true })
	end
	for _, v in { { -27, 83.4, 7 }, { -24.5, 83.4, 5 }, { 15, 83.4, 6 }, { 27.6, 83.4, 8 } } do -- over the upper edge
		S.box("Creeper", "Wall", "leaf", v[1], 30.2 - v[3], v[2] - 0.9, 2, v[3], 1, { loose = true })
	end

	-- The forecourt: a row of fluted columns with a different break in each, one of them in pieces where it fell.
	for i, p in
		{ { -26, 38, 21 }, { 30.5, 46.5, 8 }, { -41, 47, 14 }, { 47.5, 39.3, 23 }, { -60, 52, 5 }, { 70.5, 46.5, 17 } }
	do
		S.box("ColumnFoot", "Wall", "base", p[1], -1, p[2], 9, 3.5, 9, { turn = i * 9 })
		local at = V3(p[1], 2, p[2])
		local way = V3(Sheet.pick(i, 5, -0.05, 0.05), 1, Sheet.pick(i, 8, -0.04, 0.04))
		local drums = math.max(1, math.round(p[3] / 7))
		for k = 1, drums do
			local tall = p[3] / drums
			local tone = if (i + k) % 3 == 0 then "cap" else "body"
			S.flute("ForecourtColumn", "Wall", tone, at + way * (tall * (k - 1)), at + way * (tall * k), 6 - k * 0.3)
		end
		local top = at + way * p[3]
		if p[3] > 20 then
			S.box("ColumnCap", "Wall", "cap", top.X, top.Y - 0.2, top.Z, 7.6, 2, 7.6, { turn = i * 9 })
		else
			S.wedge("ColumnBreak", "Wall", "body", top.X, top.Y - 0.2, top.Z, 3.8, 2.2, 4, { turn = i * 70 })
		end
	end
	for i, q in { { -58.3, 49.2, -54.8, 43.7 }, { -55, 44.4, -51.6, 38.4 }, { -47, 31.9, -41.2, 29.3 } } do
		S.flute(
			"FallenDrum",
			"Wall",
			if i == 2 then "cap" else "body",
			V3(q[1], 1.6 + i % 2 * 0.3, q[2]),
			V3(q[3], 1.6 + i % 2 * 0.3, q[4]),
			5.4
		)
	end
	S.flute("FallenDrum", "Wall", "cap", V3(34, 2, 32), V3(41, 2, 27.5), 5.8)

	-- The guardian by the way: its head came down long ago.
	S.box("StatueFoot", "Wall", "base", -78, -1, 58, 14, 6, 14, { turn = 12 })
	S.box("StatueStep", "Wall", "cap", -78, 5, 58, 12, 1.4, 12, { turn = 12 })
	local G = Sheet.new(frame * CFrame.new(-78, 6.4, 58) * CFrame.Angles(0, math.rad(12), 0), rows)
	G.box("BrokenStatue", "Mass", "body", 0, 0, 1, 9, 5, 8)
	G.box("BrokenStatue", "Mass", "body", 0, 4.6, 2, 6.4, 8, 5, { lean = -4 })
	G.box("StatueKnee", "Wall", "cap", -2.6, 0, -3.4, 3.4, 5.6, 3)
	G.box("StatueKnee", "Wall", "cap", 2.6, 0, -3.4, 3.4, 5.4, 3)
	G.box("StatueArm", "Wall", "cap", 4.6, 4.8, 1.4, 2.4, 6.4, 3.4, { lean = -6 })
	G.wedge("StatueNeck", "Wall", "cap", 0.6, 12.4, 2, 4, 1.8, 3.6)
	local H = Sheet.new(
		frame * CFrame.new(-69, -1.4, 37) * CFrame.Angles(0, math.rad(28), 0) * CFrame.Angles(0, 0, math.rad(24)),
		rows
	)
	H.box("StatueHead", "Mass", "cap", 0, 0, 0, 7, 8, 7)
	H.box("StatueHair", "Wall", "body", 0, 6.4, 0.5, 8, 2.4, 8.6)
	H.box("StatueBrow", "Wall", "body", 0, 5.2, -3.6, 6, 1, 1, { loose = true })
	H.box("StatueNose", "Wall", "body", 0, 2.8, -3.8, 1.4, 2.8, 1, { loose = true })
	for _, side in { -1.8, 1.8 } do
		H.box("StatueEye", "Wall", "inlay", side, 4, -3.5, 1.5, 0.9, 0.4, { loose = true })
	end

	-- Plants.
	for i, p in
		{
			{ -36, 0, 60, 5 },
			{ 38, 0, 58, 4 },
			{ -57, 0, 74, 5 },
			{ -72, 0, 50, 4 },
			{ 57, 10, 96, 5 },
			{ 30, 20, 78, 4 },
			{ -44, 10, 77, 5 },
			{ 23, 30, 110, 4 },
			{ 42, 10, 142, 5 },
			{ -31, 20, 98, 3.5 },
		}
	do
		S.tuft("Fern", if i % 3 == 0 then "leafDark" else "leaf", p[1], p[2] - 0.3, p[3], p[4], i * 37)
	end
	return { name = "TempleRuins", centre = centre, radius = 170, tones = TEMPLE, rows = rows }
end

local CRYPT = {
	base = rgb(72, 68, 84),
	body = rgb(118, 111, 128),
	cap = rgb(172, 165, 174),
	accent = rgb(214, 36, 50), -- the seal of the door and nothing else in this place
	floor = rgb(140, 131, 130),
	path = rgb(160, 149, 140),
	earth = rgb(98, 112, 66),
	earthDark = rgb(72, 86, 52),
	iron = rgb(46, 44, 54),
	wood = rgb(98, 78, 66),
	door = rgb(58, 46, 44),
	bone = rgb(208, 198, 176),
	lamp = rgb(255, 186, 104),
}

-- A burial hill with one door as high as a house. The door stays shut; the court before it does not. The golem walks
-- past to the west and sees 150 studs far: the walls on that side stand between it and everything one stops to use.
local function catacombs(ground: Sheet.Ground, centre: Vector2, road: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local frame = frameAt(ground, centre, V2(0, -1))
	local S = Sheet.new(frame, rows)
	local function floorAt(x: number, z: number): number
		return ground(centre.X + x, centre.Y + z) - ground(centre.X, centre.Y)
	end
	-- A pointed arch in the top of an opening `wide` across, its peak at (x, y, z). `turn` 0 looks along Z, 90 along X.
	local function arch(
		name: string,
		tone: string,
		at: Vector3,
		wide: number,
		high: number,
		thick: number,
		turn: number
	)
		local across = CFrame.Angles(0, math.rad(turn), 0) * V3(wide / 4, 0, 0)
		for _, side in { -1, 1 } do
			local p = at + across * side
			S.wedge(name, "Wall", tone, p.X, p.Y, p.Z, thick, high, wide / 2, { turn = turn + 90 * side, lean = 180 })
		end
	end
	-- A dead tree: a bent trunk and three bare limbs.
	local function deadTree(x: number, y: number, z: number, turn: number, tall: number)
		local T = Sheet.new(frame * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn), 0), rows)
		local knee, top = V3(1.6, tall * 0.45, 0), V3(-0.6, tall * 0.8, 0.8)
		T.beam("DeadTree", "Wall", "wood", V3(0, -2, 0), knee, 3.2, 3.2)
		T.beam("DeadTree", "Wall", "wood", knee - V3(0.2, 0.8, 0), top, 2.4, 2.4)
		T.beam("DeadLimb", "Wall", "wood", knee, V3(8, tall * 0.85, -1), 1.6, 1.6, { loose = true })
		T.beam("DeadLimb", "Wall", "wood", top, V3(-6.4, tall * 1.05, 2), 1.6, 1.6, { loose = true })
		T.beam("DeadLimb", "Wall", "wood", top, V3(1.8, tall * 1.2, -1.6), 1.6, 1.6, { loose = true })
	end

	S.box("GraveWay", "Route", "path", 18, -0.4, -56, 52, 0.8, 12)
	S.wedge("CourtRamp", "Walk", "cap", 0, 0, -48, 22, 2, 4)
	S.box("Court", "Walk", "floor", 0, -1, -6.75, 54, 3, 78.5)
	S.box("CourtWay", "Route", "path", 0, 1.7, -14, 12, 0.6, 60)
	for i, p in { { -12, -39 }, { 13, -29 }, { -17, -18 }, { 13, -2 }, { -14, -5 }, { -9, 21.5 } } do
		S.box(
			"CourtSlab",
			"Walk",
			if i % 2 == 0 then "cap" else "body",
			p[1],
			1.4,
			p[2],
			8,
			0.9,
			6,
			{ turn = i * 7 - 30 }
		)
	end
	for i, p in { { 15, 20, 14 }, { -5, 20, 10 }, { -24.5, 19, 6 } } do
		S.box("CourtWall", "Wall", if i == 2 then "body" else "base", -28.5, -1, p[1], 3, p[3] + 1, p[2])
		S.box("WallCap", "Wall", "cap", -28.5, p[3], p[1] + 1.5, 4.4, 1.6, p[2] - 3, { tilt = i - 2 })
	end

	-- The hill: three tiers off each other's middle, with slopes where the outline would step, and grey ribs of rock.
	S.box("BurialHill", "Mass", "earth", -6, -2, 50, 84, 38, 28, { turn = 3 })
	S.box("BurialHill", "Mass", "earth", 5, 35, 53, 62, 20, 23, { turn = -4 })
	S.box("BurialHill", "Mass", "body", -7, 54, 51, 36, 13, 18, { turn = 9 })
	S.wedge("HillShoulder", "Mass", "earthDark", -6, -2, 70, 78, 33, 16, { turn = 183 })
	S.wedge("HillShoulder", "Mass", "earthDark", 49, -2, 51, 30, 30, 26, { turn = -90 })
	S.wedge("HillShoulder", "Mass", "earthDark", -58.5, -2, 51, 30, 22, 28, { turn = 90 })
	S.wedge("HillShoulder", "Mass", "earthDark", -37, 35, 53, 22, 17, 24, { turn = 90 })
	S.wedge("HillShoulder", "Mass", "body", 21, 54, 51, 17, 10, 20, { turn = -90 })
	for i, p in { { -27, 35, 40, 17, 10 }, { 31, 35, 40, 20, 9 }, { -44, -1, 36, 25, 9 }, { 44, -1, 36, 19, 9 } } do
		S.box("HillRib", "Wall", if i % 2 == 0 then "body" else "base", p[1], p[2], p[3], p[5], p[4], 7, {
			turn = i * 23,
			tilt = 7,
			lean = i * 3 - 8,
		})
	end
	deadTree(-27, 51, 55, 160, 17)

	-- The front: a door 24 wide and 30 high under a pointed arch. The seal hangs low enough to read. Darkest leaves,
	-- palest frame and the only crimson meet here, under the one lamp of the front: the eye goes to the seal.
	S.wall("CryptFront", "body", V3(-38, 0, 33), V3(38, 0, 33), 40, 8, { at = 38, w = 24, h = 30 })
	for _, side in { -1, 1 } do
		S.box("CryptPlinth", "Wall", "base", 25.2 * side, 0, 29, 25.6, 5, 2)
		S.box("CryptCorner", "Wall", "body", 38 * side, -1, 32, 6, if side > 0 then 38 else 45, 11)
		S.box("CornerFoot", "Wall", "base", 38.7 * side, -1, 32, 6.8, if side > 0 then 9 else 11, 12.4)
		S.box("CornerBand", "Wall", "cap", 38 * side, if side > 0 then 22 else 25, 32, 7, 2, 12)
		S.box(
			"CornerTop",
			"Wall",
			"cap",
			38 * side,
			if side > 0 then 36.6 else 43.6,
			32,
			7,
			1.8,
			12,
			{ lean = 3 * side }
		)
		S.box("DoorJamb", "Wall", "bone", 13 * side, 2, 29.6, 3, 27.4, 4.8)
		S.box("JambFoot", "Wall", "base", 13.1 * side, 2, 29.4, 3.8, 3.4, 5.4)
		S.box("JambHead", "Wall", "cap", 13.1 * side, 16.6, 29.4, 3.8, 1.8, 5.6)
		S.beam(
			"ArchEdge",
			"Wall",
			"bone",
			V3(12.4 * side, 17.4, 28),
			V3(-0.4 * side, 30.4, 28),
			1.2,
			1.6,
			{ loose = true }
		)
		S.box("DoorLeaf", "Wall", "door", 6 * side, 2, 31.9, 10.6, 27, 0.8, { loose = true })
		for _, y in { 5, 13, 21 } do
			S.box("DoorBand", "Wall", "iron", 6 * side, y, 31.5, 11, 1.8, 1, { loose = true })
		end
	end
	S.box("SealedDoor", "Wall", "iron", 0, 0, 34, 24, 30, 4)
	arch("DoorArch", "body", V3(0, 30, 30.4), 24, 13, 4, 0)
	S.beam("DoorChain", "Wall", "iron", V3(-12, 21, 30.4), V3(12, 4, 30.4), 1.2, 1.2, { loose = true })
	S.beam("DoorChain", "Wall", "iron", V3(12, 21, 30.4), V3(-12, 4, 30.4), 1.2, 1.2, { loose = true })
	S.drum("SealRim", "Wall", "bone", 0, 12, 31.8, 1.7, 14.8, { tilt = -90 })
	S.drum("DoorSeal", "Use", "accent", 0, 12, 31.4, 2, 12, { tilt = -90, use = "Readable", reach = 9 })
	for i = 0, 2 do -- the mark of the seal: three thin cuts through one middle
		S.box("SealCut", "Wall", "bone", 0, 12, 29.3, 9.4, 0.7, 0.4, { lean = i * 60 + 30, up = -0.35, loose = true })
	end
	S.box("Lintel", "Wall", "cap", 0, 29.5, 28, 40.6, 6.5, 7, { lean = -1 })
	S.box("LampChain", "Wall", "iron", 0, 27, 25.6, 0.5, 3, 0.5, { loose = true })
	S.box("LampHood", "Wall", "iron", 0, 26.4, 25.6, 3, 0.8, 3, { loose = true })
	S.box("Lamp", "Wall", "lamp", 0, 23.8, 25.6, 2, 2.6, 2, { loose = true, lamp = 40 })
	S.box("Skull", "Wall", "bone", 0, 30.6, 24.1, 5.6, 4.6, 1.6, { loose = true })
	S.box("Skull", "Wall", "bone", 0, 29.2, 24.3, 3.6, 1.8, 1.4, { loose = true })
	for _, side in { -1.3, 1.3 } do
		S.box("SkullEye", "Wall", "iron", side, 32, 23.3, 1.4, 1.5, 0.4, { loose = true })
	end
	S.wedge("BrokenPediment", "Mass", "body", -14, 40, 33, 8, 14, 30, { turn = 90 })
	S.wedge("BrokenPediment", "Mass", "body", 20, 40, 33, 8, 7, 18, { turn = -90 })
	for i, p in { { -29, 34, 5.4 }, { -17.7, 38, 6.4 }, { 17.7, 27, 6.4 }, { 29, 36, 5.4 } } do
		local step = p[2] * Sheet.pick(i, 12, 0.42, 0.62) -- a broad foot, then a slope back to a narrower shaft
		S.box("Buttress", "Wall", "base", p[1], 0, 27.5, p[3], step, 5)
		S.wedge("ButtressStep", "Wall", "cap", p[1], step, 26.8, p[3] + 0.6, 2.4, 3.6)
		S.box("Buttress", "Wall", "body", p[1], step - 0.5, 28.4, 3.8, p[2] - step + 0.5, 4, { tilt = i % 2 })
		S.wedge("ButtressCap", "Wall", "cap", p[1], p[2] - 0.2, 28.2, 4.8, 2.6, 5)
	end

	-- Two hooded watchers by the door: one still stands, the other lost its upper half.
	for _, side in { -1, 1 } do
		S.box("WatcherFoot", "Wall", "base", 23.5 * side, 2, 24.8, 7.4, 3, 6.4)
		S.box("Watcher", "Wall", "cap", 23.5 * side, 5, 26, 5.4, if side < 0 then 13 else 7, 6, { lean = 1 - side })
		S.wedge("WatcherRobe", "Wall", "body", 23.5 * side, 5, 22.4, 5, if side < 0 then 8 else 5, 2.4, {
			loose = true, -- solid, it would leave a slot of 1.4 at the buttress
		})
	end
	S.box("WatcherHood", "Wall", "cap", -23.5, 17.6, 25.7, 4.6, 4.8, 6.8)
	S.wedge("WatcherHood", "Wall", "body", -23.5, 22.4, 25.7, 4.6, 2.6, 6.8)
	S.box("WatcherFace", "Wall", "iron", -23.5, 18, 22.2, 2.8, 3.4, 0.4, { loose = true })
	S.box("WatcherBlade", "Wall", "iron", -23.5, 6, 21, 1.4, 10, 0.8, { loose = true })
	S.box("WatcherHand", "Wall", "bone", -23.5, 14.6, 21.4, 3.6, 1.8, 1.8, { loose = true })
	S.box("FallenHood", "Wall", "cap", 24.3, 2, 19.2, 4.8, 4.4, 4.6, { turn = 34, lean = 22 })

	-- Two towers clear of the hill on both sides, so the road sees three shapes with sky between them: a tall one with a
	-- split top behind the hill's east end, a broken one that leans out over the court's west side.
	S.box("TallTower", "Mass", "body", 81, -2, 66, 15, 51, 15)
	S.box("TallTower", "Mass", "base", 81, -2, 66, 18, 8, 18)
	S.box("TallTower", "Mass", "cap", 81, 25, 66, 16.4, 4, 16.4)
	S.box("TallTower", "Mass", "cap", 81, 46, 66, 16.4, 4, 16.4)
	S.box("TallTower", "Mass", "body", 81, 49, 66, 12, 16, 12, { lean = -2 })
	S.wedge("TowerSpire", "Mass", "base", 81, 64, 68.7, 10, 22, 5.4)
	S.wedge("TowerSpire", "Mass", "base", 81, 64, 63.3, 10, 22, 5.4, { turn = 180 })
	S.box("TowerSpire", "Wall", "cap", 81, 71, 70.2, 10.8, 1.8, 3.2)
	S.box("TowerSpire", "Wall", "cap", 81, 74.4, 61.6, 10.8, 1.8, 2.8)
	for _, y in { 11, 32 } do
		S.box("TallTower", "Wall", "iron", 81, y, 66, 3.4, 10, 15.7, { loose = true })
		S.box("TallTower", "Wall", "iron", 81, y, 66, 15.7, 10, 3.4, { loose = true })
	end
	S.box("BrokenTower", "Mass", "body", -50, -1, 0, 16, 47, 16, { turn = 25, lean = 6 })
	S.wedge("BrokenTower", "Mass", "base", -50, -1, 0, 16, 15, 16, { turn = 25, lean = 6, up = 47 })
	S.box("BrokenTower", "Mass", "cap", -50, -1, 0, 17.2, 4, 17.2, { turn = 25, lean = 6, up = 22 })
	S.box("BrokenTower", "Mass", "cap", -50, -1, 0, 17.2, 4, 17.2, { turn = 25, lean = 6, up = 43.4 })
	for _, y in { 9, 29 } do
		S.box("BrokenTower", "Wall", "iron", -50, -1, 0, 3.4, 10, 16.8, { turn = 25, lean = 6, up = y, loose = true })
		S.box("BrokenTower", "Wall", "iron", -50, -1, 0, 16.8, 10, 3.4, { turn = 25, lean = 6, up = y, loose = true })
	end
	for i, p in { { -42, -9, 6, 5 }, { -46, -11.5, 5, 3 }, { -58, 10, 6, 4 } } do
		S.box(
			"TowerRubble",
			"Wall",
			if i == 2 then "cap" else "body",
			p[1],
			-1.5,
			p[2],
			p[3],
			p[4],
			p[3],
			{ turn = i * 31 }
		)
	end

	-- The lock: two burning stones and a written one round a ring. The written one names the tomb.
	S.drum("LockRing", "Walk", "cap", 0, 2, 9, 0.6, 18)
	S.box("LockRune", "Use", "bone", 0, 2.45, 9, 8, 0.7, 8, { turn = 45, loose = true, use = "RuneRing" })
	for i = 0, 2 do
		S.box("RingCut", "Wall", "base", 0, 2.4, 9, 16, 0.45, 0.8, { turn = i * 60 + 30, loose = true })
	end
	for _, p in { { -15, 12, 6 }, { 15, 14, 4 } } do
		S.box("LockLamp", "Wall", "cap", p[1], 2, p[2], 4, p[3], 4)
		S.box("LockBowl", "Wall", "iron", p[1], p[3] + 2, p[2], 4.8, 1.4, 4.8, {
			flame = 3,
			lamp = 20,
		})
	end
	S.box("LockFoot", "Wall", "base", 0, 2, 21.4, 6, 1.2, 4.6)
	S.spot("LockStone", "Readable", 0, 3, 21, 4.4, 4.4, 2, "cap")
	S.box("LockText", "Wall", "base", 0, 4.4, 19.9, 3, 1.8, 0.4, { loose = true })

	-- Two unequal stones where the way comes in, then the graves: no two stand the same way, and 16 clear between any
	-- two of them.
	S.box("GateStone", "Wall", "body", 33, -1, -67.5, 6, 13.6, 4, { turn = -8, tilt = 3 })
	S.wedge("GateStoneTop", "Wall", "body", 33, -1, -67.5, 6, 3.8, 4, { turn = -8, tilt = 3, up = 13.6 })
	S.box("GateStone", "Wall", "cap", 36, -1, -44.5, 5, 7.8, 4, { turn = 13, tilt = -8 })
	S.wedge("GateStoneTop", "Wall", "cap", 36, -1, -44.5, 5, 3.4, 4, { turn = 193, tilt = 8, up = 7.8 })
	S.box("GateFoot", "Wall", "base", 33, -1.4, -67.5, 9, 3, 7, { turn = -8 })
	S.box("GateFoot", "Wall", "base", 36, -1.4, -44.5, 8, 2.6, 7, { turn = 13 })
	S.box("GateMark", "Wall", "bone", 33, 9, -64.9, 2.4, 2.4, 0.5, { turn = -8, lean = 45, loose = true })
	S.box("LampArm", "Wall", "iron", 33, 14, -62.6, 1, 1, 6.4, { loose = true })
	S.box("LampHood", "Wall", "iron", 33, 12.8, -60.4, 3, 0.8, 3, { loose = true })
	S.box("Lamp", "Wall", "lamp", 33, 10.2, -60.4, 2, 2.6, 2, { loose = true, lamp = 28 })
	for i, p in
		{
			{ 88, -46, 4.5, 12, 14 },
			{ -28, -79, 3.8, 7, -19 },
			{ -36, -58, 5, 9.5, 9 },
			{ 16, -68, 4.2, 6, 22 },
			{ -12, -64, 5.2, 8, 2 },
			{ 64, -72, 4, 13, -12 },
			{ 46, -86, 4.8, 6, 26 },
			{ 42, -33, 3.6, 11, -10 },
			{ -42, -35.5, 5, 6, 3 },
			{ 19, -37, 4.6, 9, 17 },
			{ -20, -30, 3.8, 12, -4 },
			{ 20, -13, 5, 7, -23 },
		}
	do
		local x, z, wide, tall = p[1], p[2], p[3], p[4]
		local inside = math.abs(x) < 27 and z > -46
		local y = if inside then 2 else floorAt(x, z)
		local turn = Sheet.pick(i, 10, -20, 20)
		local pose: Sheet.Extra = { turn = turn, tilt = p[5], lean = Sheet.pick(i, 11, -6, 6) }
		S.box("GraveMarker", "Wall", if i % 3 == 0 then "cap" else "body", x, y - 1, z, wide, tall, 2, pose)
		if tall > 8 then -- a pointed head on the tall ones, with a small mark in it
			S.wedge("GraveHead", "Wall", "base", x, y - 1, z, 2.4, 2, wide + 0.6, {
				turn = turn + 90,
				tilt = -(pose.lean :: number),
				lean = p[5],
				up = tall - 0.3,
			})
		end
		S.box("GraveFoot", "Wall", "base", x, y - 1, z, wide + 2, 1.9, 4.4, { turn = turn })
		if not inside then
			S.box("GraveMound", "Walk", "earthDark", x, y - 1, z - 5.4, wide + 1, 1.7, 7, { turn = turn })
		end
	end
	deadTree(-26, 0, -51, 30, 15)

	-- The side tomb, on the side away from the golem, its sunny half without a roof. The chest stands in its middle, 13
	-- from every outer face: nobody opens it through a wall. Every wall has a dark foot and a pale course under the
	-- roof, both half a stud proud, and two pilasters that are never the same distance apart.
	local x0, x1, z0, z1 = 39, 63, -20, 4
	S.box("TombFloor", "Walk", "floor", 51.5, -1, -8, 25, 3, 24)
	for _, p in
		{
			{ x0, -17.75, 3, 7.4 },
			{ x0, 1.75, 3, 7.4 },
			{ x1, -13.9, 3, 15.3 },
			{ x1, 3.9, 3, 3.3 },
			{ 51, z0, 22, 3 },
			{ 51, z1, 22, 3 },
		}
	do
		S.box("TombFoot", "Wall", "base", p[1], -1, p[2], p[3], 5.4, p[4])
	end
	for _, p in
		{
			{ x0, 16.7, -8, 3.6, 1.6, 26.6 },
			{ x1, 13, -14.6, 3, 1.8, 12.6 },
			{ 51, 13, z0, 26.6, 1.8, 3 },
			{ 45.2, 13.4, z1, 14, 1.8, 3 },
			{ 59.4, 9.2, z1, 8.4, 1.4, 3 },
		}
	do
		S.box("TombCourse", "Wall", "cap", p[1], p[2], p[3], p[4], p[5], p[6])
	end
	for i, p in
		{
			{ x1, -17.6, 3, 10.4 },
			{ x1, -7.6, 2.2, 9.6 },
			{ 41.7, z0, 3.8, 10.4 },
			{ 55.9, z0, 2.2, 10.4 },
			{ 41.4, z1, 3, 10.4 },
			{ 50.4, z1, 2.2, 11.4 },
		}
	do
		local along = p[1] == x0 or p[1] == x1
		S.box(
			"TombPilaster",
			"Wall",
			if i == 3 then "base" else "cap", -- the dark one stands behind the pale stone without a name
			p[1],
			3,
			p[2],
			if along then 3.6 else p[3],
			p[4],
			if along then p[3] else 3.6
		)
	end
	S.box("TombStep", "Walk", "cap", 33, -1, -8, 13, 3.3, 12)
	S.wall("TombWall", "body", V3(x0, 2, z0), V3(x0, 2, z1), 16, 2, { at = 12, w = 11, h = 13 })
	arch("TombArch", "body", V3(x0, 15, -8), 11, 5, 2, 90)
	for _, side in { -1, 1 } do
		S.box("TombJamb", "Wall", "cap", 37.6, 2, -8 + 6.95 * side, 1.4, if side < 0 then 18 else 15, 2.4)
	end
	S.wedge("TombGable", "Wall", "base", x0, 18, -13.6, 3, 9, 11.4)
	S.wedge("TombGable", "Wall", "base", x0, 18, -4.6, 3, 4, 6, { turn = 180 })
	S.wall("TombWall", "body", V3(x1, 2, z0), V3(x1, 2, -8.5), 13, 2)
	S.wall("TombWall", "body", V3(x1, 2, -8.5), V3(x1, 2, z1), 12, 2, { at = 6.5, w = 8, h = 10 })
	S.wall("TombWall", "body", V3(x0, 2, z0), V3(x1, 2, z0), 13, 2)
	S.wall("TombWall", "body", V3(x0, 2, z1), V3(52, 2, z1), 13, 2)
	S.wall("TombWall", "body", V3(52, 2, z1), V3(x1, 2, z1), 8, 2)
	-- What is left of the roof: three slabs that broke at three lengths, the stumps of its beams, a dark ridge.
	for i, p in { { 42.6, 10.2, -6.6, 2.5 }, { 51.6, 7.8, -10.2, 2 }, { 60.3, 9.6, -8, 2.8 } } do
		local long = p[3] + 21.4
		S.box("TombRoof", "Wall", if i == 2 then "body" else "cap", p[1], 14.9, p[3] - long / 2, p[2], p[4], long)
		S.wedge(
			"RoofBreak",
			"Wall",
			"base",
			p[1] + 1.5 - i * 0.5,
			14.9,
			p[3] + 1,
			p[2] - 2.6 - i * 0.7,
			1.6,
			2,
			{ turn = 180 }
		)
	end
	for i, p in { { 44.6, -3.4 }, { 57.8, -5.6 } } do
		S.box(
			"RoofBeam",
			"Wall",
			"wood",
			p[1],
			13.6,
			(p[2] - 19) / 2,
			1.6,
			1.4,
			p[2] + 19,
			{ tilt = i - 1.5, loose = true }
		)
	end
	S.wedge("TombRoof", "Wall", "base", 50.6, 16.7, -15.6, 21, 4.4, 9)
	S.box("RoofFallen", "Wall", "cap", 57, -0.4, 7.4, 15.2, 3, 8.4, { lean = 3 })
	S.box("Coffin", "Wall", "body", 59.4, 2, -14, 5, 2.6, 10)
	S.box("CoffinLid", "Wall", "base", 59.2, 4.4, -13.6, 5.6, 1, 10.4, { turn = 4 })
	S.chest("TombChest", 51, 2, -8, "wood", "iron")
	S.spot("MissingName", "Readable", 47, 4, -18.4, 7, 6, 1.4, "cap")
	for i, p in
		{
			{ 57.6, 8.4, z0, 3.8 },
			{ 60, 10.4, z0, 3 },
			{ 56, 5.4, z0, 2.6 },
			{ x1, 9.4, -13.2, 3.4 },
			{ x1, 5.2, -10, 2.6 },
		}
	do
		local along = p[1] == x1 -- single stones that stand proud of a bare stretch of wall, inside and outside
		S.box(
			"TombStone",
			"Wall",
			if i % 2 == 0 then "floor" else "base",
			p[1],
			p[2],
			p[3],
			if along then 2.6 else p[4],
			1.6,
			if along then p[4] else 2.6
		)
	end
	S.box("NameCut", "Wall", "base", 47, 5.4, -17.6, 5, 0.8, 0.4, { loose = true })
	S.box("NameCut", "Wall", "base", 47, 7.2, -17.6, 5, 0.8, 0.4, { loose = true })
	S.box("LampHood", "Wall", "iron", 45.5, 12, 1.8, 3, 0.8, 3, { loose = true })
	S.box("Lamp", "Wall", "lamp", 45.5, 9.4, 1.8, 2, 2.6, 2, { loose = true, lamp = 24 })

	-- The tomb's back door and the way round the split tower, to the smallest grave of all and back to the gate stones.
	S.wedge("TombRamp", "Walk", "cap", 66.5, -0.2, -2, 16, 2.2, 5, { turn = -90 })
	local small = V3(81, floorAt(81, 77), 77)
	S.box("SmallFoot", "Wall", "base", small.X, small.Y - 1, small.Z, 5, 1.8, 4)
	S.spot("SmallGrave", "Readable", small.X, small.Y + 0.6, small.Z - 1.2, 3, 2.3, 1.6, "cap")
	S.wedge("SmallGraveHead", "Wall", "cap", small.X - 0.5, small.Y + 2.9, small.Z - 1.2, 1.6, 1.7, 2, { turn = 90 })
	S.wedge("SmallGraveHead", "Wall", "cap", small.X + 1, small.Y + 2.9, small.Z - 1.2, 1.6, 1.7, 1, { turn = -90 })
	S.box("NameCut", "Wall", "base", small.X, small.Y + 2, small.Z - 0.4, 1.9, 0.6, 0.4, { loose = true })
	for i, x in { 76.8, 85.4 } do
		S.tuft("GraveFlower", "bone", x, floorAt(x, 78.5) - 0.2, 78.5, 1.1 + i * 0.2, i * 50)
	end
	for i, p in { { -40, -72 }, { 5, -65 }, { 47, -40 }, { 66, -18 }, { 69, 78 }, { 92, 77 }, { -36, -12 } } do
		S.tuft("GraveGrass", "earthDark", p[1], floorAt(p[1], p[2]) - 0.3, p[2], Sheet.pick(i, 4, 3, 5), i * 40)
	end

	Sheet.trail(rows, ground, { road, V2(-1006, -293), centre + V2(44, -56) }, {})
	local round = {}
	for _, p in { { 77, -4 }, { 68, 24 }, { 67, 54 }, { 76, 90 }, { 99, 78 }, { 101, 44 }, { 92, 10 }, { 74, -26 } } do
		table.insert(round, centre + V2(p[1], p[2]))
	end
	Sheet.trail(rows, ground, round, {})
	return { name = "Catacombs", centre = centre, radius = 120, tones = CRYPT, rows = rows }
end

local MINE = {
	base = rgb(84, 74, 70),
	body = rgb(132, 118, 108),
	cap = rgb(176, 160, 142),
	accent = rgb(142, 128, 186),
	glint = rgb(186, 172, 220),
	path = rgb(140, 124, 106),
	turf = rgb(104, 124, 62),
	timber = rgb(130, 98, 68),
	timberDark = rgb(66, 50, 42),
	iron = rgb(56, 56, 64),
	steel = rgb(134, 132, 138),
	rust = rgb(150, 92, 68),
	star = rgb(164, 196, 214),
	lamp = rgb(255, 190, 110),
}

-- A mine head on the high shelf: a chained portal in the rock, a winding tower beside it and crystals through the top.
-- The golem's walk passes in front, 177 studs off the middle: the chest and the easy ore stand in the yard behind the
-- 150 it sees, only the spoil heap and the gate of the marked way lie inside.
local function mine(ground: Sheet.Ground, centre: Vector2, road: Vector2): Sheet.Site
	local rows: { Sheet.Row } = {}
	local out = V2(-0.65, 0.76).Unit
	local front = frameAt(ground, centre, out)
	local S = Sheet.new(front, rows)

	S.box("CartWay", "Route", "path", 0, -0.4, -36, 10, 1.14, 126)
	S.box("MineYard", "Walk", "body", 0, -0.6, 8, 64, 0.8, 36)
	for i, p in { { -24, -13, 18, 11 }, { 23, -12, 16, 12 }, { -37, 6, 14, 20 }, { 38, -6, 14, 12 }, { -8, 18, 12, 9 } } do
		S.box("YardDirt", "Walk", if i % 2 == 0 then "path" else "body", p[1], -0.6, p[2], p[3], 1.07, p[4], {
			turn = i * 34,
			loose = true,
		})
	end

	-- The rock lies in four beds, every one turned a little against the one below: ledges, not one box.
	S.box("Bluff", "Mass", "base", -2, -2, 61, 88, 16, 50, { turn = 3 })
	S.box("Bluff", "Mass", "body", -2, 14, 62, 86, 18, 51, { turn = 1 })
	S.box("Bluff", "Mass", "base", -4, 32, 63, 80, 12, 48, { turn = 4 })
	S.box("Bluff", "Mass", "cap", -8, 44, 64, 62, 10, 38, { turn = -7 })
	S.box("Bluff", "Mass", "body", -12, 54, 66, 40, 7, 28, { turn = 6 })
	S.box("BluffShoulder", "Mass", "body", -38, -2, 56, 22, 30, 36, { turn = 12 })
	S.wedge("BluffFace", "Wall", "body", 34, -1, 32, 23, 30, 10, { turn = -4 })
	S.wedge("BluffFace", "Wall", "cap", 29, -1, 31.6, 12, 15, 9, { turn = 5 })
	S.wedge("BluffFace", "Wall", "base", -39.4, -1, 34, 15, 25, 11, { turn = 10 })
	for i, p in
		{ { 26, 43.6, 43, 17, 9 }, { -36, 43.6, 44, 13, 8 }, { -44, 27.6, 45, 14, 13 }, { -24, 60.6, 58, 14, 10 } }
	do
		S.box("Turf", "Wall", "turf", p[1], p[2], p[3], p[4], 1.8, p[5], { turn = i * 21 - 40 })
	end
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
		S.tip("CrystalTip", "Mass", "glint", p[1], p[2], p[3], wide, wide * 1.7, wide, {
			turn = i * -26,
			lean = p[6],
			tilt = p[7],
			up = tall,
		})
		-- The long ones carry a younger one on their side, a quarter turned: no bare shaft over 20.
		if tall > 20 then
			local X = Sheet.new(
				front
					* CFrame.new(p[1], p[2], p[3])
					* CFrame.Angles(0, math.rad(i * -26), 0)
					* CFrame.Angles(math.rad(p[7]), 0, math.rad(p[6])),
				rows
			)
			local side = if i % 2 == 0 then 1 else -1
			local slim, high = wide * 0.62, tall * Sheet.pick(i, 9, 0.42, 0.66)
			X.box("CrystalSpur", "Mass", "accent", side * wide * 0.5, 0, -wide * 0.3, slim, high, slim, { turn = 45 })
			X.tip("CrystalSpur", "Mass", "glint", side * wide * 0.5, high, -wide * 0.3, slim, slim * 1.5, slim, {
				turn = 45,
			})
		end
	end
	-- Small ones break out of the rock lower down.
	for i, p in { { 39, 14, 34, 7, -34 }, { 35, 18, 35, 5, -12 }, { -42, 12, 34, 6, 32 }, { -46, 9, 33, 4.5, 50 } } do
		S.box("Shard", "Wall", "accent", p[1], p[2], p[3], p[4] * 0.4, p[4], p[4] * 0.4, {
			turn = i * 31,
			lean = p[5],
			tilt = -24,
			loose = true,
		})
		S.tip("Shard", "Wall", "glint", p[1], p[2], p[3], p[4] * 0.4, p[4] * 0.6, p[4] * 0.4, {
			turn = i * 31,
			lean = p[5],
			tilt = -24,
			up = p[4],
			loose = true,
		})
	end

	-- The portal: 28 wide, 32 high, barred and chained. What the lock says is the only thing to use here today.
	S.box("PortalPost", "Wall", "timber", -18, -1, 31, 8, 39, 10)
	S.box("PortalPost", "Wall", "timber", 18, -1, 31, 8, 37, 10, { lean = 1.5 })
	S.box("PortalLintel", "Wall", "timber", 0, 33, 30, 52, 8, 11, { lean = 2 })
	S.box("PortalLintel", "Wall", "timberDark", 2, 41, 30.8, 36, 4, 9, { lean = -1 })
	for _, side in { -1, 1 } do
		S.box("PortalFoot", "Wall", "cap", 18.6 * side, -1, 30.4, 10.4, 6, 12.4)
		for _, y in { 13, 24 } do
			S.box(
				"PortalBand",
				"Wall",
				"iron",
				18 * side - y * 0.012 * (side + 1),
				y,
				31,
				8.8,
				2,
				10.8,
				{ loose = true }
			)
		end
		S.beam("PortalKnee", "Wall", "timberDark", V3(15 * side, 23, 28.6), V3(5 * side, 34, 28.6), 4, 4)
	end
	for i, x in { -15.6, 0.8, 13 } do
		S.box("LintelInlay", "Wall", if i == 2 then "glint" else "accent", x, 34.6 + x * 0.035, 24.4, 3.4, 3.4, 0.8, {
			lean = 45,
			loose = true,
		})
	end
	S.box("SealedDoor", "Wall", "timberDark", 0, 0, 33.75, 28, 33, 3.7)
	for i, p in { { -11.4, 31 }, { -5.6, 33 }, { 0.2, 30 }, { 6, 32 }, { 11.6, 29 } } do
		S.box(
			"DoorPlank",
			"Wall",
			if i % 2 == 0 then "timber" else "base",
			p[1],
			0,
			31.7,
			4.6,
			p[2],
			1,
			{ loose = true }
		)
	end
	for _, y in { 4, 25 } do
		S.box("DoorIron", "Wall", "iron", 0, y, 31.2, 28, 2.4, 1, { loose = true })
	end
	S.beam("DoorBar", "Wall", "timber", V3(-14, 5, 30.3), V3(14, 27, 30.3), 3.4, 4)
	S.beam("DoorBar", "Wall", "timber", V3(14, 6, 30.1), V3(-14, 25, 30.1), 3.8, 3.4)
	-- The chain hangs through: links by turns flat and on edge.
	for i = -4, 4 do
		local flat = i % 2 == 0
		local sag = 9.4 + i * i * 0.36
		S.box("DoorChain", "Wall", "steel", i * 3.3, sag, 28.3, 4.4, if flat then 2.8 else 1, if flat then 1 else 2.8, {
			lean = i * 10,
			loose = true,
		})
	end
	S.spot("LockPlate", "Readable", 0, 4.2, 27.4, 6.4, 6.4, 1.6, "iron")
	S.box("LockFace", "Wall", "glint", 0, 5.4, 26.5, 2.8, 2.8, 0.6, { lean = 45, loose = true })

	-- The winding tower: a trussed pylon of four legs, tied at two heights, with a spoked wheel on top. Dark timber:
	-- behind it stands light rock. Two raking stays go from the axle into the hill.
	local foot = V3(-68, 0, 4)
	local TIES = { 2, 20, 40 }
	local function corner(k: number, y: number): Vector3
		local p = ({ V2(-1, -1), V2(1, -1), V2(1, 1), V2(-1, 1) })[(k - 1) % 4 + 1]
		local wide = 13 - (y + 2) / 62 * 8.5
		return foot + V3(p.X * wide, y, p.Y * wide)
	end
	for k = 1, 4 do
		S.beam("TowerLeg", "Frame", "timberDark", corner(k, -2), corner(k, 60), 5, 5)
		S.box("LegFoot", "Wall", "cap", corner(k, 0).X, -1, corner(k, 0).Z, 8, 4, 8)
		for j = 2, 3 do
			local low = if (j + k) % 2 == 0 then k else k + 1
			S.beam("TowerBrace", "Frame", "timberDark", corner(k, TIES[j]), corner(k + 1, TIES[j]), 4, 4)
			S.beam(
				"TowerBrace",
				"Frame",
				"timberDark",
				corner(low, TIES[j - 1]),
				corner(2 * k + 1 - low, TIES[j]),
				4,
				4
			)
		end
	end
	S.box("TowerDeck", "Frame", "timberDark", foot.X, 58, foot.Z, 16, 4, 16, { turn = -3 })
	local H = Sheet.new(front * CFrame.new(foot + V3(0, 62, 0)) * CFrame.Angles(0, math.rad(41), 0), rows)
	H.drum("TowerWheel", "Frame", "iron", 2, 9, 0, 4, 20, { lean = 90 })
	for k = 0, 2 do
		H.box("TowerWheel", "Frame", "steel", 0, 9, 0, 5, 16, 4, { tilt = k * 60 + 15, up = -8 })
	end
	for _, side in { -4.8, 4.8 } do
		H.beam("TowerCheek", "Frame", "timberDark", V3(side, -1, -6.5), V3(side, 11, 0), 4, 4)
		H.beam("TowerStay", "Frame", "timberDark", V3(side, 11, -1), V3(side, -21, 47), 4, 4)
		H.beam("Cable", "Wall", "iron", V3(0, 8, side * 1.9), V3(0, -53, side * 0.6), 0.8, 0.8, { loose = true })
	end
	for _, t in { 0.33, 0.62 } do
		local at = V3(0, 11, -1):Lerp(V3(0, -21, 47), t)
		H.box("TowerStay", "Frame", "timberDark", 0, at.Y - 2, at.Z, 10, 4, 4)
	end
	S.box("ShaftCollar", "Wall", "timber", foot.X, -0.6, foot.Z, 12, 2.6, 12)
	S.box("ShaftMouth", "Wall", "iron", foot.X, 1, foot.Z, 9, 1.3, 9, { loose = true })
	S.box("ShaftCage", "Wall", "rust", foot.X, 2, foot.Z, 6, 7, 6, { turn = 8 })
	S.box("ShaftCage", "Wall", "iron", foot.X, 9, foot.Z, 7, 1.6, 7, { turn = 8 })

	-- The old adit: the one part of the mine still open. The front half has lost its roof, so the light falls in; the
	-- timber sets still stand. In under the crooked beam, past the ore, out at the back.
	local x0, x1, z0, z1 = 48, 68, 14, 42
	S.box("AditFloor", "Walk", "path", 58, -0.5, 27.7, 20, 0.8, 28.6)
	S.wall("AditWall", "body", V3(x0, -1, z0), V3(x0, -1, z1), 12, 5)
	S.wall("AditWall", "body", V3(x1, -1, z0), V3(x1, -1, z1), 14, 5)
	S.wall("AditWall", "base", V3(x0, 0, z1), V3(x1, 0, z1), 15, 5, { at = 8.5, w = 8, h = 10 })
	for i, p in
		{
			{ 44, 11.7, 9, 10.6, 5.8, 8, 4 },
			{ 71.6, 14, 10, 11.6, 6.6, 11, -5 },
			{ 73, 25, 9, 11, 5.4, 13, -7 },
			{ 72, 37, 9, 12.4, 4.6, 14, 4 },
		}
	do -- a dark foot, and a broken top that falls away from the way in
		local tone, turn = if i % 2 == 0 then "cap" else "body", i * 37
		local side = if p[1] < x0 then 1 else -1
		S.box("AditRock", "Wall", tone, p[1], -1.5, p[2], p[3], p[4], p[6], { turn = turn, lean = p[7] })
		S.wedge("AditRock", "Wall", tone, p[1], -1.5, p[2], p[3], p[5], p[6], {
			turn = turn + 90 - 90 * side,
			lean = p[7] * side,
			up = p[4],
		})
		S.box("AditRockFoot", "Wall", "base", p[1], -1.5, p[2], p[3] + 1.2, 3.4, p[6] + 1.2, {
			turn = turn,
			lean = p[7],
			loose = true,
		})
	end
	for i, z in { 13, 27.6 } do
		S.beam("AditPost", "Wall", "timber", V3(51.4, -1, z), V3(53.2, 14, z), 3, 3)
		S.beam("AditPost", "Wall", "timber", V3(64.8, -1, z), V3(63.4, 13.4, z), 3, 3)
		S.box(
			"AditBeam",
			"Wall",
			if i == 1 then "timberDark" else "timber",
			58,
			12.6,
			z,
			24,
			3.4,
			4,
			{ lean = i * 9 - 13 }
		)
	end
	S.box("AditRoof", "Mass", "body", 54, 13.6, 35.5, 24, 7, 17, { turn = -4 })
	S.wedge("AditRoof", "Mass", "body", 70, 13.6, 36.6, 17, 7, 8, { turn = -94 })
	S.wedge("AditRoof", "Mass", "cap", 54, 20, 35.5, 16.2, 7, 25, { turn = -94 })
	S.box("Turf", "Wall", "turf", 50, 23.3, 35, 11, 1.7, 13, { turn = -4, lean = -15.6 })
	S.wedge("RoofFallen", "Wall", "body", 51.4, -0.6, 22.8, 7, 4.8, 5.4, { turn = -76 }) -- against its wall: over 7 clear to the posts
	S.spot("AditOre", "Amethyst ore", 63.2, 0, 37, 5, 6, 5)
	S.box("AditOreRock", "Wall", "base", 63.4, -0.4, 35.2, 5, 3, 5, { turn = 12 })
	S.spot("AditTablet", "Readable", 43, 2.4, 6, 4.4, 3.6, 1, "cap")
	S.box("TabletPost", "Wall", "timber", 43, -1, 7, 1.6, 8, 1.6)
	S.wedge("TabletHood", "Wall", "timberDark", 43, 6.4, 6, 6.4, 1.6, 4, { loose = true })

	-- The yard: iron to take today, the chest, and one starglass at the chained door for later.
	for i, p in { { 25, 16 }, { 22, -2 }, { -24, 14 } } do
		S.wedge("YardOre", "Use", "rust", p[1], -0.5, p[2], 5, 4.9 + i % 2, 5, { turn = i * 100, use = "Iron ore" })
		S.box("OreRock", "Wall", "base", p[1] + 1.4, -0.8, p[2] + 1.6, 6.4, 3, 5.4, { turn = i * 33 })
	end
	S.spot("DoorOre", "Starglass ore", -30, -0.5, 31.5, 5, 8, 5, "star")
	S.box("OreRock", "Wall", "base", -29.2, -0.8, 32.8, 9.6, 3.6, 6.6, { turn = 8 })
	S.chest("CartChest", -19, 0, 6, "accent", "iron")

	-- The cart that never went in again, off its rails with the last load.
	for i = 0, 7 do
		S.box(
			"Sleeper",
			"Wall",
			"timberDark",
			0,
			0.44,
			20 - i * 9 + Sheet.pick(i, 8, -1.4, 1.4),
			9,
			0.6,
			1.8,
			{ turn = Sheet.pick(i, 5, -5, 5), loose = true }
		)
	end
	for _, side in { -2.6, 2.6 } do
		S.box("Rail", "Wall", "steel", side, 0.7, -11, 0.7, 0.7, 72, { loose = true })
	end
	local C = Sheet.new(front * CFrame.new(-12, 0.2, -10) * CFrame.Angles(0, math.rad(-24), 0), rows)
	C.box("OreCart", "Wall", "rust", 0, 1.6, 0, 6, 4.4, 9)
	C.box("CartRim", "Wall", "iron", 0, 5.4, 0, 6.8, 0.9, 9.8, { loose = true })
	C.box("CartFrame", "Wall", "iron", 0, 1, 0, 4, 1, 10, { loose = true })
	for k = 0, 3 do
		for _, t in { 0, 45 } do
			C.box(
				"CartWheel",
				"Wall",
				"iron",
				if k % 2 == 0 then -3.2 else 3.2,
				1.4,
				if k < 2 then -2.8 else 2.8,
				0.8,
				2.6,
				2.6,
				{
					tilt = t,
					up = -1.3,
					loose = true,
				}
			)
		end
	end
	for i, p in { { -1.2, -2.4, 3 }, { 1.2, 0.4, 2.4 }, { -0.8, 2.8, 2.8 } } do
		C.tip("CartLoad", "Wall", if i == 2 then "accent" else "base", p[1], 6, p[2], p[3], p[3] * 0.8, p[3], {
			turn = i * 70,
			loose = true,
		})
	end

	-- The spoil heap to look out from: a long tip with loose sides.
	S.wedge("SpoilHeap", "Walk", "cap", 48, -1, -56, 34, 13, 30)
	S.box("SpoilTop", "Walk", "cap", 48, -1, -32, 34, 13, 18)
	S.wedge("SpoilBack", "Walk", "body", 48, -1, -13, 34, 13, 20, { turn = 180 })
	for i, p in
		{
			{ 24.6, -33, 26, 11, 13, 90 },
			{ 71.4, -36, 30, 11.6, 13, -90 },
			{ 27.6, -49, 14, 6, 9, 76 },
			{ 69, -20, 16, 7, 11, -108 },
		}
	do
		S.wedge(
			"SpoilSide",
			"Walk",
			if i > 2 then "path" else "body",
			p[1],
			-1,
			p[2],
			p[3],
			p[4],
			p[5],
			{ turn = p[6] }
		)
	end
	S.box("SpoilRock", "Wall", "base", 60, 11, -28, 6, 5, 5, { turn = 28, lean = 8 })
	S.box("SpoilRock", "Wall", "body", 57, 11, -25.6, 4, 3.4, 4, { turn = 61 })

	-- The foreman's hut: a plank shed, its whole front open under a roof that runs out over two posts.
	local h0, h1, k0, k1 = -58, -38, -52, -36
	S.wall("HutWall", "timber", V3(h1, 0, k0), V3(h1, 0, k1), 12, 1.6, { at = 8, w = 11, h = 10 })
	S.wall("HutWall", "timberDark", V3(h0, 0, k0), V3(h0, 0, k1), 9.6, 1.6)
	for i, z in { k0, k1 } do
		S.wall("HutWall", if i == 1 then "timber" else "timberDark", V3(h0, 0, z), V3(h1, 0, z), 9.6, 1.6)
		S.wedge("HutGable", "Wall", "timber", -48, 9.6, z, 1.6, 2.8, 20, { turn = 90 })
		S.box("HutPost", "Wall", "timberDark", -31.6, -1, z, 1.8, 14, 1.8)
	end
	S.box("HutRoof", "Wall", "base", -45.4, 11.1, -44, 32, 1.6, 21, { lean = 8 })
	for i, z in { -52.6, -45.4, -35.4 } do
		S.box("RoofBatten", "Wall", if i == 2 then "timberDark" else "timber", -45.4, 11.1, z, 32.4, 0.8, 1.6, {
			lean = 8,
			up = 1.6,
			loose = true,
		})
	end
	S.box("StovePipe", "Wall", "iron", -53, 9, -40, 2, 9, 2, { turn = 45 })
	S.box("StovePipe", "Wall", "iron", -53, 18, -40, 3, 1, 3, { turn = 45, loose = true })
	S.box("Stove", "Wall", "iron", -54.8, 0, -40, 4.8, 4.4, 6.4)
	S.box("HutTable", "Wall", "timber", -53, 0, -49, 8.4, 3.2, 4.4)
	S.box("HutMap", "Wall", "cap", -53, 3.1, -49, 4.4, 0.4, 2.8, { turn = 12, loose = true })
	S.spot("Foreman", "NPC_Anchor", -26, 0, -46, 3, 2, 3, "timber") -- the box the foreman will stand at
	S.box("HutFire", "Use", "base", -22, -0.2, -34, 4.4, 1.6, 4.4, { use = "CookingFire", flame = 3 })
	-- Pit props, cut and never used.
	for i, p in { { -1.9, -0.4, 16 }, { 1.9, -0.4, 15.4 }, { 0, 3, 14 } } do
		S.box("PitProp", "Wall", if i == 2 then "timberDark" else "timber", -48, p[2], -26.6 + p[1], p[3], 3.8, 3.8)
	end

	-- Light: storm lanterns under a timber hood.
	local function lantern(x: number, y: number, z: number, reach: number)
		S.box("Lamp", "Wall", "lamp", x, y, z, 2.2, 2.8, 2.2, { loose = true, lamp = reach })
		S.wedge("LampHood", "Wall", "timberDark", x, y + 2.8, z - 1, 4, 1.4, 2, { loose = true })
		S.wedge("LampHood", "Wall", "timberDark", x, y + 2.8, z + 1, 4, 1.4, 2, { loose = true, turn = 180 })
	end
	S.box("LampPost", "Wall", "timber", 12.4, -1, -84, 2.2, 16, 2.2, { lean = -3 })
	S.beam("LampArm", "Wall", "timberDark", V3(13.4, 13.2, -84), V3(6, 13.8, -84), 1.6, 1.6, { loose = true })
	S.beam("LampArm", "Wall", "timberDark", V3(12.6, 9, -84), V3(8.6, 13.4, -84), 1.2, 1.2, { loose = true })
	lantern(7.4, 8.8, -84, 28)
	S.box("LampArm", "Wall", "iron", -24, 30.4, 24.6, 1, 3.6, 1, { loose = true })
	lantern(-24, 26.4, 24.6, 30)
	lantern(58, 8.6, 27.6, 22)

	for i, p in
		{ { -52, 24 }, { -86, -14 }, { 36, 22 }, { 78, 12 }, { 20, -74 }, { -14, -66 }, { -62, -26 }, { 80, -48 } }
	do
		S.tuft("DryGrass", "turf", p[1], -0.4, p[2], 3 + i % 3, i * 41)
	end

	-- The way from the road: past a broken handcart and the first iron, across the golem's walk (only flat flags lie on
	-- it) and to a last bend on the brow of the hill, where the whole portal and all crystals come into the open.
	local W = Sheet.new(CFrame.identity, rows)
	local at = V3(1106, ground(1106, -322), -322)
	local B = Sheet.new(CFrame.new(at) * CFrame.Angles(0, math.rad(63), 0) * CFrame.Angles(0, 0, math.rad(17)), rows)
	B.box("HandCart", "Wall", "timber", 0, 1.2, 0, 7, 1.6, 11)
	for _, side in { -1, 1 } do
		B.box("CartSide", "Wall", "timberDark", 3.1 * side, 2.8, 0.6, 0.8, 2.4, 9.6, { loose = true })
		B.box("CartShaft", "Wall", "timberDark", 2.4 * side, 1.4, -9, 0.9, 0.9, 9, { loose = true })
	end
	for k = 0, 2 do
		B.box("CartWheel", "Wall", "iron", 4.4, 2.2, 1.4, 1, 5, 5, { tilt = k * 30, up = -2.5, loose = true })
	end
	W.spot("WayOre", "Iron ore", 1095, ground(1095, -306) - 1.2, -306, 5, 5.7, 5, "rust")
	W.box("OreRock", "Wall", "base", 1096.4, ground(1096.4, -307) - 1.6, -307.4, 6.6, 4.4, 5.6, { turn = 27 })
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
		-- the pad's middle lies 120 studs from the golem's walk, which keeps every wall 48 or more away
		catacombs(ground, poi.catacombs, V2(-793, -395)),
		mine(ground, poi.crystalMineGate, V2(1039, -204)),
	}
end

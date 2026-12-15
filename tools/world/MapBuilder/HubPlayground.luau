--!strict
-- The playground south of the plaza: bell tower with an outside stair, belfry bell, two ziplines, six bouncy market
-- awnings, the cliff-dive platform over the pond, the wind column and the pond dock. Builds Workspace.Map.SpawnHub.Playground.
local P = require(script.Parent.HubParts)
local V3 = Vector3.new
local V2 = Vector2.new
local rad = math.rad

local function at(x: number, y: number, z: number, bearing: number?): CFrame
	return P.cf(x, y, z, bearing)
end

local function bellTower(Kit: any, HL: any, f: Instance)
	local c = HL.BELL_TOWER
	local x0, z0, x1, z1 = c.X - 14, c.Y - 14, c.X + 14, c.Y + 14
	local deckY = 40.5
	local tower = Kit.model(f, "BellTower")
	Kit.box(tower, "Foundation", V3(x0 - 2, -1.5, z0 - 2), V3(x1 + 2, 0.5, z1 + 2), "DarkStone")
	Kit.room(
		tower,
		"Walls",
		x0,
		z0,
		x1,
		z1,
		0.5,
		38,
		2,
		"Stone",
		{ N = {}, S = { { at = 14, w = 14, h = 16 } }, W = {}, E = {} }
	)
	Kit.box(tower, "InnerFloor", V3(x0 + 2, 0.5, z0 + 2), V3(x1 - 2, 0.7, z1 - 2), "Wood")
	Kit.column(tower, "BellRope", V3(c.X, 2, c.Y), 34, 0.8, "Canvas", false)
	P.lantern(Kit, tower, V3(c.X, 16, c.Y + 6), 40)
	for k = 0, 3 do
		Kit.box(
			tower,
			"WallBand",
			V3(x0 - 0.6, 12 * k + 6, z0 - 0.6),
			V3(x1 + 0.6, 12 * k + 8, z1 + 0.6),
			"Timber",
			false
		)
	end
	-- belfry deck over the tower and the top of the stair
	Kit.box(tower, "Deck", V3(c.X - 23, deckY - 2, c.Y - 23), V3(c.X + 23, deckY, c.Y + 23), "Wood")
	Kit.box(tower, "DeckTrim", V3(c.X - 24, deckY - 3, c.Y - 24), V3(c.X + 24, deckY - 2, c.Y + 24), "Timber")
	-- outside stair along the south face, climbing west to the deck
	local run = 1.5
	local steps = math.round(deckY - 0.5)
	Kit.stairs(tower, "Stair", V3(c.X + 23 + steps * run, 0.5, c.Y + 20), V3(-1, 0, 0), deckY - 0.5, 12, "Wood", run)
	local len = steps * run
	for _, dz in { -6.3, 6.3 } do
		P.beam(
			Kit,
			tower,
			"StairRail",
			V3(c.X + 23 + len, 4.5, c.Y + 20 + dz),
			V3(c.X + 23, deckY + 4, c.Y + 20 + dz),
			0.5,
			0.5,
			"Timber",
			false
		)
	end
	for i = 1, 4 do
		local sx = c.X + 23 + len * i / 4
		for _, dz in { -6.3, 6.3 } do
			Kit.box(
				tower,
				"StairPost",
				V3(sx - 0.3, 0.5, c.Y + 20 + dz - 0.3),
				V3(sx + 0.3, 0.5 + (deckY - 0.5) * (1 - i / 4) + 4.5, c.Y + 20 + dz + 0.3),
				"Timber",
				false
			)
		end
	end
	P.lantern(Kit, tower, V3(c.X + 23 + len, 7, c.Y + 14), 34)
	-- deck rail, belfry pillars and roof
	for _, s in { -1, 1 } do
		Kit.box(
			tower,
			"DeckRail",
			V3(c.X - 23, deckY, c.Y + s * 23 - 0.3),
			V3(c.X + 23, deckY + 3.4, c.Y + s * 23 + 0.3),
			"Timber",
			false
		)
		Kit.box(
			tower,
			"DeckRail",
			V3(c.X + s * 23 - 0.3, deckY, c.Y - 23),
			V3(c.X + s * 23 + 0.3, deckY + 3.4, c.Y + 23),
			"Timber",
			false
		)
	end
	for _, dx in { -16, 16 } do
		for _, dz in { -16, 16 } do
			Kit.column(tower, "BelfryPillar", V3(c.X + dx, deckY, c.Y + dz), 17, 3, "Marble")
		end
	end
	Kit.gable(
		tower,
		"BelfryRoof",
		{ x0 = c.X - 20, z0 = c.Y - 20, x1 = c.X + 20, z1 = c.Y + 20 },
		deckY + 17.5,
		11,
		2,
		"RoofBlue"
	)
	-- the bell
	local bell = Kit.model(f, "Bell")
	Kit.box(bell, "BellBeam", V3(c.X - 16, deckY + 14.4, c.Y - 0.8), V3(c.X + 16, deckY + 16, c.Y + 0.8), "Timber")
	local dome = Kit.ball(bell, "BellDome", V3(c.X, deckY + 9, c.Y), 9, "Gold")
	Kit.column(bell, "BellSkirt", V3(c.X, deckY + 3, c.Y), 5, 10, "Gold")
	Kit.column(bell, "BellLip", V3(c.X, deckY + 2.6, c.Y), 0.8, 11, "Iron", false)
	Kit.column(bell, "BellCrown", V3(c.X, deckY + 12, c.Y), 2.6, 1.6, "Iron", false)
	Kit.ball(bell, "BellClapper", V3(c.X, deckY + 2, c.Y), 2, "Iron", false)
	bell.PrimaryPart = dome
	Kit.tag(bell, "BigBell")
	-- zipline from the east edge of the deck to the pond bank
	local startPos = V3(c.X + 23, deckY + 4.2, c.Y - 6)
	Kit.column(tower, "ZipPost", V3(c.X + 22, deckY, c.Y - 6), 5.4, 1.2, "Iron")
	local handle = Kit.part(tower, "ZipHandle", V3(3, 0.8, 0.8), CFrame.new(startPos), "Gold", false)
	Kit.tag(handle, "Zipline", { EndAt = V3(300, 6.5, 352) })
end

local function cable(Kit: any, f: Instance, a: Vector3, b: Vector3)
	local n = 12
	local prev = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - V3(0, 3 * 4 * t * (1 - t), 0)
		P.beam(Kit, f, "ZipCable", prev, p, 0.3, 0.3, "Iron", false)
		prev = p
	end
end

local function ziplines(Kit: any, HL: any, f: Instance)
	local c = HL.BELL_TOWER
	-- 1: belfry to the pond bank (its start lives on the belfry deck)
	local a1 = V3(c.X + 23, 44.7, c.Y - 6)
	local e1 = V3(300, 6.5, 352)
	cable(Kit, f, a1, e1)
	Kit.box(f, "ZipLanding", V3(293, 4, 345), V3(307, 5, 359), "Wood")
	for _, p in { V2(294, 346), V2(306, 346), V2(294, 358), V2(306, 358) } do
		Kit.box(f, "ZipLandingLeg", V3(p.X - 0.5, 0.5, p.Y - 0.5), V3(p.X + 0.5, 4, p.Y + 0.5), "Timber")
	end
	Kit.column(f, "ZipEndPost", V3(300, 5, 352), 4, 1, "Iron", false)
	P.lantern(Kit, f, V3(300, 10, 352), 30)
	-- 2: east lookout to the pond's east bank
	local L = V3(440, 24.5, 262)
	Kit.box(f, "LookoutDeck", V3(L.X - 8, 22.5, L.Z - 8), V3(L.X + 8, 24.5, L.Z + 8), "Wood")
	for _, d in { V2(-7, -7), V2(7, -7), V2(-7, 7), V2(7, 7) } do
		Kit.box(
			f,
			"LookoutLeg",
			V3(L.X + d.X - 0.8, 0.5, L.Z + d.Y - 0.8),
			V3(L.X + d.X + 0.8, 22.5, L.Z + d.Y + 0.8),
			"Timber"
		)
	end
	Kit.stairs(f, "LookoutStair", V3(L.X, 0.5, L.Z + 8 + 24 * 1.6), V3(0, 0, -1), 24, 12, "Wood", 1.6)
	for _, s in { -1, 1 } do
		Kit.box(
			f,
			"LookoutRail",
			V3(L.X + s * 8 - 0.3, 24.5, L.Z - 8),
			V3(L.X + s * 8 + 0.3, 28, L.Z + 8),
			"Timber",
			false
		)
	end
	Kit.box(f, "LookoutRail", V3(L.X - 8, 24.5, L.Z - 8.3), V3(L.X + 8, 28, L.Z - 7.7), "Timber", false)
	Kit.gable(f, "LookoutRoof", { x0 = L.X - 9, z0 = L.Z - 9, x1 = L.X + 9, z1 = L.Z + 9 }, 40, 6, 1, "Roof")
	for _, d in { V2(-7, -7), V2(7, -7), V2(-7, 7), V2(7, 7) } do
		Kit.box(
			f,
			"LookoutPillar",
			V3(L.X + d.X - 0.5, 24.5, L.Z + d.Y - 0.5),
			V3(L.X + d.X + 0.5, 40, L.Z + d.Y + 0.5),
			"Timber",
			false
		)
	end
	P.lantern(Kit, f, V3(L.X, 36, L.Z), 40, nil, 40) -- hung from the flat underside of the lookout roof
	local s2 = V3(L.X - 7, 28.4, L.Z + 6)
	Kit.column(f, "ZipPost", V3(s2.X, 24.5, s2.Z), 4.4, 1.2, "Iron")
	local h2 = Kit.part(f, "ZipHandle", V3(3, 0.8, 0.8), CFrame.new(s2), "Gold", false)
	local e2 = V3(372, 3.5, 372)
	Kit.tag(h2, "Zipline", { EndAt = e2 })
	cable(Kit, f, s2, e2)
	Kit.column(f, "ZipEndPost", V3(372, 0.5, 372), 6, 1, "Iron")
	Kit.box(f, "ZipHay", V3(368, 0.5, 368), V3(376, 2.2, 376), "Canvas", false)
end

local function awning(Kit: any, f: Instance, x: number, z: number, power: number, bearing: number, tint: string)
	local m = Kit.model(f, "BounceStall")
	local b = at(x, 0.5, z, bearing)
	for _, dx in { -6, 6 } do
		P.rel(Kit, m, "StallPostFront", b, V3(dx, 3.5, -4), V3(0.9, 7, 0.9), "Timber")
		P.rel(Kit, m, "StallPostBack", b, V3(dx, 4.7, 4), V3(0.9, 9.4, 0.9), "Timber")
	end
	local tilt = b * CFrame.new(0, 9.3, 0) * CFrame.Angles(rad(-9), 0, 0)
	local top = Kit.part(m, "Awning", V3(15, 0.8, 10.6), tilt, tint)
	for i = 0, 4 do
		Kit.part(
			m,
			"AwningStripe",
			V3(2.4, 0.2, 10.7),
			tilt * CFrame.new(-6 + i * 3, 0.45, 0),
			if i % 2 == 0 then "Paper" else tint,
			false
		)
	end
	Kit.part(m, "AwningFringe", V3(15, 1.2, 0.2), tilt * CFrame.new(0, -0.9, -5.3), "Cloth", false)
	P.counter(Kit, m, b * CFrame.new(0, 0, 1.5), 10, 3, 3.6, "Wood")
	P.crate(Kit, m, b * CFrame.new(-3.4, 0, 1.5) * CFrame.new(0, 3.6, 0), 1.8)
	P.crate(Kit, m, b * CFrame.new(5, 0, -1), 3)
	P.lantern(Kit, m, (b * CFrame.new(0, 7.4, -4.2)).Position, 26)
	Kit.tag(top, "Bouncy", { Power = power })
	Kit.tag(top, "AmbientLoop", { Loop = "CrowdLoop", Range = 40 })
end

local function awnings(Kit: any, f: Instance)
	local spots: { { x: number, z: number, power: number, bearing: number, tint: string } } = {
		{ x = 210, z = 250, power = 90, bearing = 0, tint = "ClothBlue" },
		{ x = 262, z = 262, power = 100, bearing = 20, tint = "Cloth" },
		{ x = 420, z = 300, power = 110, bearing = 330, tint = "ClothBlue" },
		{ x = 200, z = 430, power = 95, bearing = 90, tint = "Cloth" },
		{ x = 270, z = 480, power = 105, bearing = 180, tint = "ClothBlue" },
		{ x = 410, z = 450, power = 100, bearing = 250, tint = "Cloth" },
	}
	for _, s in spots do
		awning(Kit, f, s.x, s.z, s.power, s.bearing, s.tint)
	end
end

local function cliff(Kit: any, f: Instance)
	local cx, cz = 330, 334
	local m = Kit.model(f, "DiveCliff")
	Kit.box(m, "CliffBase", V3(cx - 14, 0.4, 327), V3(cx + 14, 14, cz + 7), "Rock")
	Kit.box(m, "CliffMid", V3(cx - 11, 14, 327), V3(cx + 11, 26, cz + 7), "Rock")
	Kit.box(m, "CliffTop", V3(cx - 9, 26, 327), V3(cx + 9, 35.6, cz + 7), "Rock")
	Kit.box(m, "CliffCap", V3(cx - 9.6, 35.6, 326.6), V3(cx + 9.6, 36, cz + 7.4), "Grass")
	Kit.stairs(m, "CliffStair", V3(cx, 0.5, 270), V3(0, 0, 1), 35.5, 12, "Wood", 1.6)
	for _, s in { -1, 1 } do
		Kit.box(m, "CliffRail", V3(cx + s * 6.6 - 0.3, 36, 326), V3(cx + s * 6.6 + 0.3, 39.4, 327.5), "Timber", false)
		P.beam(Kit, m, "StairRail", V3(cx + s * 6.6, 4.5, 270), V3(cx + s * 6.6, 40, 327.6), 0.5, 0.5, "Timber", false)
	end
	for _, dx in { -8, 8 } do
		Kit.box(m, "EdgeRail", V3(cx + dx - 0.3, 36, 328), V3(cx + dx + 0.3, 39.4, cz + 6), "Timber", false)
	end
	Kit.box(m, "JumpMark", V3(cx - 5, 36, cz + 4.4), V3(cx + 5, 36.1, cz + 5.4), "Gold", false)
	P.lantern(Kit, m, V3(cx - 8, 41, 328), 34)
	P.lantern(Kit, m, V3(cx + 8, 41, 328), 34)
	P.signText(Kit.part(m, "DiveSign", V3(8, 3, 0.4), CFrame.new(cx, 39.5, 326.6), "Wood", false), "DIVE", nil)
end

local function updraft(Kit: any, HL: any, f: Instance)
	local c = HL.BELL_TOWER
	local x, z = c.X, c.Y - 33
	P.octagon(Kit, f, "WindBase", V2(x, z), 0.4, 2, 14, "Stone")
	local ring = Kit.column(f, "WindRing", V3(x, 2, z), 0.4, 11, "Glass", false)
	ring.Color = Color3.fromRGB(180, 240, 255)
	Kit.tag(ring, "Pulse", { PulseLow = 0.3, PulseHigh = 0.8, PulsePeriod = 2 })
	local vol = Kit.part(f, "UpdraftVolume", V3(10, 54, 10), CFrame.new(x, 27.5, z), "Glass", false)
	vol.Transparency = 1
	Kit.tag(vol, "Updraft", { Power = 60 })
	for _, s in { 1, -1 } do
		Kit.column(f, "WindPost", V3(x + s * 6, 2, z), 7, 0.8, "Iron")
		P.lantern(Kit, f, V3(x + s * 6, 9.6, z), 28, Color3.fromRGB(180, 240, 255))
	end
end

local function dock(Kit: any, HL: any, f: Instance)
	local p = HL.POND
	local y = 1.2
	Kit.box(f, "DockDeck", V3(p.c.X - p.r - 14, y - 0.6, p.c.Y - 4), V3(p.c.X - p.r + 34, y, p.c.Y + 4), "Wood")
	for i = 0, 9 do
		local x = p.c.X - p.r - 12 + i * 5
		for _, s in { -1, 1 } do
			Kit.box(
				f,
				"DockPile",
				V3(x - 0.5, p.bedY, p.c.Y + s * 3.6 - 0.5),
				V3(x + 0.5, y + 3.4, p.c.Y + s * 3.6 + 0.5),
				"Timber"
			)
		end
		if i % 2 == 0 then
			Kit.box(
				f,
				"DockRail",
				V3(x - 2.5, y + 2.6, p.c.Y - 4.2),
				V3(x + 2.5, y + 3.2, p.c.Y - 3.8),
				"Timber",
				false
			)
			Kit.box(
				f,
				"DockRail",
				V3(x - 2.5, y + 2.6, p.c.Y + 3.8),
				V3(x + 2.5, y + 3.2, p.c.Y + 4.2),
				"Timber",
				false
			)
		end
	end
	P.lantern(Kit, f, V3(p.c.X - p.r + 33, y + 7, p.c.Y), 36)
	Kit.box(f, "DockLamp", V3(p.c.X - p.r + 32.6, y, p.c.Y - 0.4), V3(p.c.X - p.r + 33.4, y + 6, p.c.Y + 0.4), "Iron")
	Kit.box(
		f,
		"DockBench",
		V3(p.c.X - p.r - 6, y, p.c.Y - 3.6),
		V3(p.c.X - p.r - 1, y + 1.6, p.c.Y - 2.4),
		"Wood",
		false
	)
end

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local f = P.section(Kit, "Playground")
	bellTower(Kit, HL, f)
	ziplines(Kit, HL, f)
	awnings(Kit, f)
	cliff(Kit, f)
	updraft(Kit, HL, f)
	dock(Kit, HL, f)
	return `Playground {P.countParts(f)} parts`
end

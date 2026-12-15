--!strict
-- The Book Tower: stair and gold portal, the enterable lobby (balcony, stair, pillars, chandeliers, sealed test-floor
-- room), the 1240-tall tapering shaft (Skyline), a cloud bank, guardian statues, leaderboards and queue circles.
-- Builds Workspace.Map.SpawnHub.BookTowerEntrance.
local P = require(script.Parent.HubParts)
local HK = require(script.Parent.HubHeroKit)
local V3 = Vector3.new
local V2 = Vector2.new
local rad = math.rad

local function at(x: number, y: number, z: number, bearing: number?): CFrame
	return P.cf(x, y, z, bearing)
end

local function lobby(Kit: any, BT: any, f: Instance)
	local c = BT.c
	local L = BT.lobby
	local fy = L.floorY
	Kit.column(f, "Foundation", V3(c.X, -2, c.Y), fy + 2, BT.baseR * 2, "DarkStone")
	Kit.disc(f, "LobbyFloor", c, fy + 0.15, L.r * 2, 0.3, "Marble")
	Kit.disc(f, "LobbyRune", c, fy + 0.22, 110, 0.1, "Rune", false)
	Kit.disc(f, "LobbyGold", c, fy + 0.26, 56, 0.1, "Gold", false)
	Kit.disc(f, "LobbyCore", c, fy + 0.3, 30, 0.1, "Rune", false)
	-- round wall with a gap for the portal (bearing 180 = south), and a lintel ring above it
	local function inGap(a: number): boolean
		return math.abs(a - 180) <= 7.5
	end
	P.ring(Kit, f, "LobbyWall", c, 84, fy, L.height, 12, 48, "Stone", true, inGap)
	P.ring(Kit, f, "LobbyLintel", c, 84, fy + 48, L.height - 48, 12, 48, "Stone", true, function(a)
		return not inGap(a)
	end)
	P.ring(Kit, f, "WallBandLow", c, 90.2, fy, 3, 0.6, 96, "Gold", false)
	P.ring(Kit, f, "WallBandHigh", c, 90.2, fy + L.height - 3, 3, 0.6, 96, "Gold", false)
	Kit.disc(f, "Ceiling", c, fy + L.height + 4, BT.baseR * 2, 4, "DarkStone")
	Kit.disc(f, "CeilingGold", c, fy + L.height + 4.1, BT.baseR * 2 + 4, 0.8, "Gold", false)
	-- inner glow windows high in the wall
	for i = 0, 11 do
		local a = 30 * i + 15
		if math.abs(a - 180) > 20 then
			local p = P.polar(77.8, a)
			local w = Kit.part(
				f,
				"LobbyWindow",
				V3(0.6, 14, 6),
				CFrame.new(c.X + p.X, fy + 42, c.Y + p.Y) * CFrame.Angles(0, rad(90 - a), 0),
				"Glow",
				false
			)
			P.night(w, Color3.fromRGB(255, 230, 170))
		end
	end
	-- balcony ring at Y46 with a gold rail; the stair lands on it from the west
	P.ring(Kit, f, "Balcony", c, 71, 45, 1, 14, 36, "Wood")
	P.ring(Kit, f, "BalconyTrim", c, 63.8, 44, 2, 0.8, 72, "Gold", false)
	P.ring(Kit, f, "BalconyRail", c, 64.4, 46, 3.4, 0.7, 72, "Gold")
	-- stair (14 wide, 30 rise) climbing north at x -46 to a landing joining the balcony
	local sx = c.X - 46
	Kit.stairs(f, "LobbyStair", V3(sx, fy, c.Y + 30), V3(0, 0, -1), 30, 14, "Marble", 1.6)
	Kit.box(f, "StairLanding", V3(sx - 7, 44, c.Y - 62), V3(sx + 7, 46, c.Y - 18), "Marble")
	for _, s in { -1, 1 } do
		P.beam(Kit, f, "StairRail", V3(sx + s * 7, fy + 4, c.Y + 30), V3(sx + s * 7, 50, c.Y - 18), 0.7, 0.7, "Gold")
		Kit.box(f, "LandingRail", V3(sx + s * 7 - 0.35, 46, c.Y - 62), V3(sx + s * 7 + 0.35, 49.4, c.Y - 18), "Gold")
	end
	-- marble pillars
	for _, a in { 45, 90, 135, 225, 270 } do
		local p = P.polar(71, a)
		Kit.column(f, "Pillar", V3(c.X + p.X, fy, c.Y + p.Y), L.height, 7, "Marble")
		Kit.column(f, "PillarBase", V3(c.X + p.X, fy, c.Y + p.Y), 3, 9, "Gold")
		Kit.column(f, "PillarCap", V3(c.X + p.X, fy + L.height - 3, c.Y + p.Y), 3, 9, "Gold")
	end
	-- chandeliers
	for _, o in { V2(-28, 14), V2(28, 14), V2(0, -20) } do
		local x, z = c.X + o.X, c.Y + o.Y
		Kit.column(f, "ChandelierChain", V3(x, fy + 52, z), 8.6, 0.5, "Iron", false)
		Kit.column(f, "ChandelierRing", V3(x, fy + 50.8, z), 1.2, 14, "Gold", false)
		for k = 0, 7 do
			local p = P.polar(6.6, 45 * k)
			local b = P.lantern(Kit, f, V3(x + p.X, fy + 52.4, z + p.Y), 44)
			b.Size = V3(1.6, 1.6, 1.6)
		end
	end
	-- the sealed test-floor room in the north half
	local rx0, rx1, rz0, rz1 = c.X - 28, c.X + 28, c.Y - 70, c.Y - 32
	Kit.room(
		f,
		"TestRoom",
		rx0,
		rz0,
		rx1,
		rz1,
		fy,
		24,
		2,
		"Stone",
		{ N = {}, S = { { at = 28, w = 14, h = 18 } }, W = {}, E = { { at = 17, w = 10, h = 18 } } }
	)
	Kit.box(f, "TestRoomRoof", V3(rx0, fy + 24, rz0), V3(rx1, fy + 26, rz1), "DarkStone")
	local door = Kit.box(f, "SealedDoor", V3(c.X - 7, fy, rz1 - 1.6), V3(c.X + 7, fy + 18, rz1 + 0.2), "Gold")
	door:SetAttribute("Sealed", true)
	Kit.tag(door, "SealedDoor", { Sealed = true })
	local rune = Kit.part(f, "DoorSigil", V3(8, 8, 0.2), CFrame.new(c.X, fy + 9, rz1 + 0.3), "Rune", false)
	P.night(rune, Color3.fromRGB(255, 220, 130))
	local floor = Kit.box(f, "TestFloor", V3(rx0 + 2, fy - 0.1, rz0 + 2), V3(rx1 - 2, fy + 0.45, rz1 - 2), "Rune")
	Kit.tag(floor, "BookTowerFloor", { Floor = 1 })
	P.lantern(Kit, f, V3(c.X, fy + 20, (rz0 + rz1) / 2), 40, Color3.fromRGB(190, 160, 255))
end

local function approach(Kit: any, BT: any, f: Instance)
	local s = BT.stairs
	local width = s.x1 - s.x0
	local run = (s.z0 - s.z1) / 16
	Kit.stairs(f, "TowerStair", V3((s.x0 + s.x1) / 2, 0.5, s.z0), V3(0, 0, -1), s.topY - 0.5, width, "Marble", run)
	Kit.box(f, "StairApron", V3(s.x0 - 8, 0.5, s.z0), V3(s.x1 + 8, 0.7, s.z0 + 6), "Marble")
	local p = BT.portal
	-- sculpted gate facade: two tapering piers, the pointed portal arch and open carved doors, on a stone plinth
	local fb = at(p.at.X, s.topY, p.at.Y + 2, 180)
	Kit.box(f, "FacadePlinth", V3(p.at.X - 70, -2, p.at.Y - 11), V3(p.at.X - 16, s.topY, p.at.Y + 1), "HStone")
	Kit.box(f, "FacadePlinth", V3(p.at.X + 16, -2, p.at.Y - 11), V3(p.at.X + 70, s.topY, p.at.Y + 1), "HStone")
	HK.place("HubFacadeL", f, fb, nil, "FacadeL")
	HK.place("HubFacadeR", f, fb, nil, "FacadeR")
	HK.place("HubFacadeArch", f, fb, nil, "FacadeArch")
	HK.place("HubFacadeDoors", f, fb, nil, "FacadeDoors")
	for _, sg in { -1, 1 } do
		local bx, bz = p.at.X + sg * 29, p.at.Y + 14
		local br = HK.place("HubBrazier", f, CFrame.new(bx, 0.5, bz), nil, "Brazier")
		Kit.tag(br:FindFirstChild("HGold") :: BasePart, "AmbientLoop", { Loop = "FireLoop", Range = 60 })
		local fl = Kit.ball(f, "FlankFlame", V3(bx, 0.5 + 19.4, bz), 4, "Glow", false)
		P.night(fl, Color3.fromRGB(255, 160, 70))
		P.fire(fl, 9)
		Kit.light(fl, Color3.fromRGB(255, 160, 70), 50, 1.5)
	end
	local plane =
		Kit.part(f, "PortalPlane", V3(p.w, p.h, 0.6), CFrame.new(p.at.X, s.topY + p.h / 2, p.at.Y - 4), "Glow", false)
	plane.Color = Color3.fromRGB(255, 225, 150)
	plane.Transparency = 0.55
	Kit.tag(plane, "BookTowerPortal")
	Kit.tag(plane, "Pulse", { PulseLow = 0.4, PulseHigh = 0.75, PulsePeriod = 4 })
	P.night(plane, Color3.fromRGB(255, 225, 150))
end

local function shaft(Kit: any, BT: any, f: Instance)
	local c = BT.c
	local sky = Kit.model(f, "TowerShaft")
	local count = 12
	local y = BT.lobby.floorY + BT.lobby.height + 8.2 -- 84.2
	local each = (BT.topY - y) / count
	local function radius(i: number): number
		return 88 - 30 * i / count
	end
	for i = 0, count - 1 do
		local r = radius(i + 0.5)
		Kit.column(sky, "Drum", V3(c.X, y + i * each, c.Y), each, r * 2, "WhiteStone", false)
		Kit.column(sky, "DrumBand", V3(c.X, y + i * each, c.Y), 3, r * 2 + 3, "Gold", false)
		for k = 0, 7 do
			local a = 45 * k + (i % 2) * 22.5
			local p = P.polar(r + 0.4, a)
			local w = Kit.part(
				sky,
				"ShaftWindow",
				V3(1, 14, 5),
				CFrame.new(c.X + p.X, y + i * each + each * 0.5, c.Y + p.Y) * CFrame.Angles(0, rad(90 - a), 0),
				"Glow",
				false
			)
			P.night(w, Color3.fromRGB(255, 220, 150))
		end
		for k = 0, 3 do
			local p = P.polar(r + 0.6, 90 * k + 45)
			Kit.part(
				sky,
				"ShaftSpine",
				V3(1.6, each - 4, 3),
				CFrame.new(c.X + p.X, y + i * each + each / 2, c.Y + p.Y) * CFrame.Angles(0, rad(90 - (90 * k + 45)), 0),
				"Gold",
				false
			)
		end
	end
	-- crown: stacked drums and a gold orb
	local base = BT.topY
	for i, d in { 46, 36, 26, 18, 10 } do
		Kit.column(
			sky,
			"SpireTier",
			V3(c.X, base + (i - 1) * 24, c.Y),
			24,
			d,
			if i % 2 == 0 then "Gold" else "WhiteStone",
			false
		)
	end
	local orb = Kit.ball(sky, "CrownOrb", V3(c.X, base + 5 * 24 + 7, c.Y), 16, "Glow", false)
	P.night(orb, Color3.fromRGB(255, 215, 120))
	Kit.light(orb, Color3.fromRGB(255, 215, 120), 60, 2)
	sky.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	Kit.tag(sky, "Skyline")
end

local function clouds(Kit: any, BT: any, f: Instance)
	local m = Kit.model(f, "CloudBank")
	local rng = Random.new(3)
	for _ = 1, 70 do
		local a = rng:NextNumber(0, 360)
		local r = rng:NextNumber(BT.cloudR[1], BT.cloudR[2])
		local p = P.polar(r, a)
		local d = rng:NextNumber(60, 140)
		local ball = Kit.ball(
			m,
			"Cloud",
			V3(BT.c.X + p.X, rng:NextNumber(BT.cloudY[1], BT.cloudY[2]), BT.c.Y + p.Y),
			d,
			"Paper",
			false
		)
		ball.Size = V3(d, d * rng:NextNumber(0.35, 0.55), d * rng:NextNumber(0.8, 1.1))
		ball.Color = Color3.fromRGB(246, 248, 255)
		ball.Material = Enum.Material.SmoothPlastic
		ball.Transparency = rng:NextNumber(0.3, 0.5)
		ball.CastShadow = false
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
end

local function guardians(Kit: any, BT: any, f: Instance)
	for _, g in BT.guardians do
		local b = at(g.X, 0.5, g.Y, 180)
		local m = HK.place("HubGuardian", f, b, nil, "Guardian")
		P.night(
			P.rel(Kit, m, "EyeGlow", b, V3(0, 38.8, -3.1), V3(4.4, 0.6, 0.3), "Glow", false),
			Color3.fromRGB(255, 220, 130)
		)
	end
end

local function boards(Kit: any, BT: any, f: Instance)
	local kinds = { "Depth", "Gold" }
	for i, p in BT.leaderboards do
		local m = Kit.model(f, "Leaderboard")
		local b = at(p.X, 0.5, p.Y, 180)
		P.rel(Kit, m, "BoardBase", b, V3(0, 1, 0), V3(40, 2, 8), "Stone")
		for _, s in { -1, 1 } do
			P.rel(Kit, m, "BoardPost", b, V3(s * 17, 15, 0), V3(2.4, 26, 3), "Marble")
		end
		P.rel(Kit, m, "BoardFrame", b, V3(0, 15, 0.9), V3(38, 26, 1.6), "Gold")
		local face = P.rel(Kit, m, "Face", b, V3(0, 15, -0.2), V3(34, 22, 0.5), "DarkStone")
		P.rel(Kit, m, "BoardHeader", b, V3(0, 29.6, 0), V3(30, 4, 2.4), "Gold")
		local lamp = P.lantern(Kit, m, (b * CFrame.new(0, 31.8, -2.2)).Position, 26)
		lamp.Size = V3(2.2, 2.2, 2.2)
		m.PrimaryPart = face
		m:SetAttribute("Board", kinds[i])
		Kit.tag(m, "Leaderboard", { Board = kinds[i] })
	end
end

local function queues(Kit: any, BT: any, f: Instance)
	for i, p in BT.queueCircles do
		Kit.disc(f, "QueueRing", p, 0.62, BT.queueR * 2 + 2, 0.12, "Gold", false)
		local pad = Kit.disc(f, "QueuePad", p, 0.7, BT.queueR * 2, 0.2, "Stone")
		Kit.tag(pad, "DungeonQueuePad", { Slot = i, MaxPlayers = 4 })
		Kit.disc(f, "QueueRune", p, 0.76, BT.queueR * 1.3, 0.08, "Rune", false)
		for k = 0, 3 do
			local q = p + P.polar(BT.queueR + 2.4, 90 * k + 45)
			Kit.column(f, "QueuePost", V3(q.X, 0.5, q.Y), 7, 1, "Iron")
			P.lantern(Kit, f, V3(q.X, 7.8, q.Y), 24)
		end
	end
end

return function(Kit: any): string
	local BT = Kit.shared("HubLayout").BOOK_TOWER
	local f = P.section(Kit, "BookTowerEntrance")
	lobby(Kit, BT, f)
	approach(Kit, BT, f)
	shaft(Kit, BT, f)
	clouds(Kit, BT, f)
	guardians(Kit, BT, f)
	boards(Kit, BT, f)
	queues(Kit, BT, f)
	return `BookTowerEntrance {P.countParts(f)} parts`
end

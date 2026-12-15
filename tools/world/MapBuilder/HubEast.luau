--!strict
-- East district: Tavern, Guild Hall, Bloodline Shrine, island portal arch and the fenced Training Yard with dummies,
-- archery targets, loadout stand and the wind shrine. Builds Workspace.Map.SpawnHub.EastDistrict (interiors included).
local P = require(script.Parent.HubParts)
local HK = require(script.Parent.HubHeroKit)
local V3 = Vector3.new
local rad = math.rad

local function spec(HL: any, name: string, extra: any): any
	local b = HL.BUILDINGS[name]
	local s = {
		name = name,
		c = b.c,
		size = b.size,
		height = b.height,
		door = b.door,
		doorSize = b.doorSize,
		wall = "Plaster",
		roof = "Roof",
	}
	for k, v in extra do
		s[k] = v
	end
	return s
end

local function at(x: number, y: number, z: number, bearing: number?): CFrame
	return P.cf(x, y, z, bearing)
end

-- A flat disc standing upright: face towards local -Z of `cf`.
local function plate(
	Kit: any,
	parent: Instance,
	name: string,
	cf: CFrame,
	diameter: number,
	thick: number,
	look: string
)
	local p = Kit.part(parent, name, V3(thick, diameter, diameter), cf * CFrame.Angles(0, rad(90), 0), look, false)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function tavern(Kit: any, HL: any, parent: Instance)
	local ctx = P.building(Kit, parent, spec(HL, "Tavern", { sign = "TAVERN", wall = "Plaster", roof = "RoofRed" }))
	local m = ctx.model
	-- big hearth on the north wall, the cooking hearth
	local glow = P.hearth(Kit, m, at(228, 0.6, -105, 180), 16, 13)
	Kit.tag(glow, "CookingHearth")
	Kit.tag(glow, "ElementSource", { Element = "Pyro", Radius = 20 })
	P.night(glow, Color3.fromRGB(255, 130, 50))
	P.chimney(Kit, m, ctx, 228, -106, 3)
	-- bar along the west wall
	P.counter(Kit, m, at(214.5, 0.6, -80, 90), 30, 4, 4.8, "Wood")
	P.shelf(Kit, m, at(211.2, 0.6, -80, 90), 26, 10, 3, 31)
	for i = 0, 3 do
		Kit.column(m, "Stool", V3(220, 0.6, -90 + i * 6.5), 2.6, 2.2, "Wood", false)
	end
	-- dining tables with chairs, clear of the door lane (x 232..252) and the stair strip
	for _, p in { V3(224, 0, -62), V3(246, 0, -98), V3(240, 0, -76) } do
		P.table(Kit, m, at(p.X, 0.6, p.Z), 9, 5, 3.4)
		for _, d in { -1, 1 } do
			P.chair(Kit, m, at(p.X - 2.5, 0.6, p.Z + d * 4, if d < 0 then 180 else 0))
			P.chair(Kit, m, at(p.X + 2.5, 0.6, p.Z + d * 4, if d < 0 then 180 else 0))
		end
	end
	for _, p in { V3(236, 0, -104), V3(240, 0, -104), V3(212.5, 0, -100) } do
		P.barrel(Kit, m, at(p.X, 0.6, p.Z), 5, 3.6)
	end
	P.rug(Kit, m, at(242, 0.6, -80, 0), 14, 10, "ClothBlue")
	-- upstairs: four beds in a row and a lounge
	for i = 0, 2 do
		P.bed(Kit, m, at(216 + i * 8, ctx.f2, -102, 0))
	end
	P.table(Kit, m, at(232, ctx.f2, -66, 0), 10, 5, 3.4)
	P.rug(Kit, m, at(232, ctx.f2, -80, 0), 18, 12, "Cloth")
end

local function guild(Kit: any, HL: any, parent: Instance)
	local ctx = P.building(
		Kit,
		parent,
		spec(HL, "GuildHall", { sign = "ADVENTURERS GUILD", wall = "Stone", roof = "RoofBlue", ridge = 22 })
	)
	local m = ctx.model
	-- reception counter with the merchant behind it
	local top = P.counter(Kit, m, at(372, 0.6, -112, 180), 26, 5, 4.6, "Marble")
	Kit.tag(top, "Merchant", { MerchantId = "Guild" })
	Kit.box(m, "CounterBanner", V3(371, 8, -123), V3(373, 20, -122.4), "ClothBlue", false)
	-- quest board on the north wall
	local base = at(396, 0.6, -125.2, 180)
	P.rel(Kit, m, "BoardPost", base, V3(-9, 6, 0), V3(1.2, 12, 1), "Timber")
	P.rel(Kit, m, "BoardPost", base, V3(9, 6, 0), V3(1.2, 12, 1), "Timber")
	local board = P.rel(Kit, m, "QuestBoard", base, V3(0, 8, 0), V3(22, 10, 0.8), "Wood")
	for i = 1, 8 do
		P.rel(
			Kit,
			m,
			"Quest",
			base,
			V3(-9 + (i - 1) * 2.6, 8 + (i % 3 - 1) * 1.8, -0.5),
			V3(2, 2.6, 0.1),
			"Paper",
			false
		)
	end
	Kit.tag(board, "Readable", { Page = "QuestBoard" })
	-- long tables, hearth and banners
	for _, z in { -86, -72 } do
		P.table(Kit, m, at(364, 0.6, z), 20, 5, 3.4)
	end
	P.rug(Kit, m, at(364, 0.6, -79, 0), 26, 22, "ClothBlue")
	local glow = P.hearth(Kit, m, at(352, 0.6, -105, 180), 14, 12)
	P.night(glow, Color3.fromRGB(255, 130, 50))
	for _, x in { 352, 410 } do
		Kit.box(m, "Banner", V3(x - 3, 10, -126), V3(x + 3, 28, -125.6), "ClothBlue", false)
	end
	for _, p in { V3(350, 0, -64), V3(414, 0, -64) } do
		Kit.column(m, "Pillar", V3(p.X, 0.6, p.Z), ctx.G - 0.6, 3.2, "Marble")
	end
	-- upstairs: council table and map wall
	P.table(Kit, m, at(380, ctx.f2, -92, 0), 24, 8, 3.6)
	for i = 0, 5 do
		P.chair(Kit, m, at(371 + i * 4.4, ctx.f2, -86, 0))
		P.chair(Kit, m, at(371 + i * 4.4, ctx.f2, -98, 180))
	end
	Kit.box(m, "WallMap", V3(372, ctx.f2 + 6, -125.6), V3(396, ctx.f2 + 18, -125), "Paper", false)
	P.rug(Kit, m, at(380, ctx.f2, -92, 0), 32, 18, "Cloth")
end

local function bloodline(Kit: any, HL: any, parent: Instance)
	local s = HL.BLOODLINE_SHRINE
	local f = Kit.folder(parent, "BloodlineShrine")
	-- hero altar scaled to the shrine's flat pad, a face (not a corner) turned east where the ground falls away, its
	-- bottom tier sunk 0.4 to sit flush
	local scale = 0.9
	local base = at(s.c.X, -0.4, s.c.Y, 90)
	HK.place("HubShrineAltar", f, base, Vector3.one * scale, "Altar")
	-- stone footing under the altar: buried on the flat sides, a dark plinth edge where the east ground drops 2
	Kit.disc(f, "AltarFooting", s.c, -0.35, 35, 3, "DarkStone")
	local crystals = {
		{ name = "Crimson", color = Color3.fromRGB(170, 25, 45) },
		{ name = "Cyan", color = Color3.fromRGB(60, 200, 230) },
		{ name = "Emerald", color = Color3.fromRGB(40, 170, 90) },
		{ name = "Violet", color = Color3.fromRGB(140, 70, 200) },
		{ name = "Gold", color = Color3.fromRGB(230, 180, 60) },
	}
	for i, c in crystals do
		-- the altar's corner pads: radius 16.2 at Blender angles 54 + 72k (Blender y is local -z), pad top 1.6
		local a = rad(54 + 72 * (i - 1))
		local pad = CFrame.new(16.2 * scale * math.cos(a), 1.6 * scale, -16.2 * scale * math.sin(a))
			* CFrame.Angles(0, a, 0)
		local m = HK.place(`HubShrineCrystal{c.name}`, f, base * pad, Vector3.one * scale, `Crystal{c.name}`)
		local crystal = m:FindFirstChild("Crystal") :: BasePart
		-- tinted glass reads as a gem; the crystal-grove texture is too busy on these facets
		crystal.Material = Enum.Material.Glass
		crystal.MaterialVariant = ""
		crystal.Color = c.color
		crystal.Reflectance = 0.1
		P.night(crystal, c.color)
		Kit.tag(crystal, "Pulse", { PulseLow = 0.1, PulseHigh = 0.35, PulsePeriod = 3 + i * 0.5 })
		Kit.light(crystal, c.color, 26, 0.9)
	end
	-- the Bloodline system puts its prompt on this hidden marker over the altar's rune circle
	local altar = Kit.part(f, "AltarTop", V3(4, 1, 4), CFrame.new(s.c.X, 4.4, s.c.Y), "Marble", false)
	altar.Transparency = 1
	Kit.tag(altar, "BloodlineShrine")
	local orb = Kit.ball(f, "AltarOrb", V3(s.c.X, 9.5, s.c.Y), 3.2, "Glow", false)
	Kit.tag(orb, "Hover", { HoverAmp = 0.8, HoverPeriod = 4, Spin = 30 })
	P.night(orb, Color3.fromRGB(255, 180, 160))
	Kit.light(orb, Color3.fromRGB(255, 180, 160), 30, 1.2)
end

local function portal(Kit: any, HL: any, parent: Instance)
	local ip = HL.ISLAND_PORTAL
	local f = Kit.folder(parent, "IslandPortal")
	local base = at(ip.c.X, 0.5, ip.c.Y, ip.facing)
	P.rel(Kit, f, "PortalPlinth", base, V3(0, 0.6, 0), V3(ip.w + 14, 1.2, 12), "Marble")
	P.rel(Kit, f, "PortalStep", base, V3(0, 0.3, -7), V3(ip.w + 6, 0.6, 3), "WhiteStone")
	for _, s in { -1, 1 } do
		P.rel(Kit, f, "PortalPost", base, V3(s * (ip.w / 2 + 2), ip.h / 2 + 1.2, 0), V3(4, ip.h, 4.4), "Marble")
		P.rel(Kit, f, "PortalGoldBand", base, V3(s * (ip.w / 2 + 2), 6, 0), V3(4.6, 1.2, 5), "Gold", false)
		P.rel(Kit, f, "PortalGoldBand", base, V3(s * (ip.w / 2 + 2), ip.h - 4, 0), V3(4.6, 1.2, 5), "Gold", false)
		local gem = Kit.ball(
			f,
			"PortalGem",
			(base * CFrame.new(s * (ip.w / 2 + 2), ip.h + 3.4, -2.4)).Position,
			2.4,
			"Crystal",
			false
		)
		P.night(gem, Color3.fromRGB(150, 220, 255))
	end
	P.rel(Kit, f, "PortalLintel", base, V3(0, ip.h + 2.2, 0), V3(ip.w + 12, 4, 5), "Marble")
	P.rel(Kit, f, "PortalCrown", base, V3(0, ip.h + 5.2, 0), V3(ip.w + 6, 2.4, 4), "Gold", false)
	local plane =
		P.rel(Kit, f, "PortalPlane", base, V3(0, 1.2 + (ip.h - 0.2) / 2, 0), V3(ip.w, ip.h - 0.2, 0.6), "Glow", false)
	plane.Color = Color3.fromRGB(120, 190, 255)
	plane.Transparency = 0.35
	Kit.tag(plane, "IslandPortal")
	Kit.tag(plane, "Pulse", { PulseLow = 0.25, PulseHigh = 0.6, PulsePeriod = 3 })
	P.night(plane, Color3.fromRGB(120, 190, 255))
	Kit.light(plane, Color3.fromRGB(120, 190, 255), 36, 1.2)
end

local function dummy(Kit: any, parent: Instance, x: number, z: number, counter: boolean)
	local m = Kit.model(parent, "Dummy")
	local b = CFrame.new(x, 0.5, z)
	Kit.column(m, "DummyBase", V3(x, 0.5, z), 1, 6.4, "Stone")
	Kit.part(m, "DummyPost", V3(1.2, 8, 1.2), b * CFrame.new(0, 5, 0), "Wood")
	local root = Kit.part(m, "HumanoidRootPart", V3(3.6, 5.6, 2.4), b * CFrame.new(0, 6.8, 0), "Canvas")
	Kit.part(m, "Arms", V3(8, 1.2, 1.2), b * CFrame.new(0, 8.4, 0), "Wood")
	local head = Kit.ball(m, "Head", V3(x, 11.4, z), 3, "Canvas")
	head.Name = "Head"
	Kit.part(m, "Target", V3(2.4, 2.4, 0.3), b * CFrame.new(0, 7, -1.3), "ClothBlue", false)
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = 5000
	hum.Health = 5000
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = m
	m.PrimaryPart = root
	Kit.tag(m, "TrainingDummy")
	Kit.tag(m, "Enemy")
	if counter then
		m:SetAttribute("Counter", true)
	end
end

local function archery(Kit: any, parent: Instance, p: Vector2)
	local m = Kit.model(parent, "ArcheryTarget")
	local b = CFrame.new(p.X, 0.5, p.Y)
	Kit.part(
		m,
		"TargetLegA",
		V3(0.8, 11, 0.8),
		b * CFrame.new(-4, 5.5, 2) * CFrame.Angles(rad(8), 0, rad(-10)),
		"Timber"
	)
	Kit.part(m, "TargetLegB", V3(0.8, 11, 0.8), b * CFrame.new(4, 5.5, 2) * CFrame.Angles(rad(8), 0, rad(10)), "Timber")
	local face = b * CFrame.new(0, 9, -0.6)
	local outer = plate(Kit, m, "TargetOuter", face, 10, 0.8, "Canvas")
	plate(Kit, m, "TargetRed", face * CFrame.new(0, 0, -0.1), 7.4, 0.8, "ClothBlue").Color = Color3.fromRGB(200, 50, 50)
	plate(Kit, m, "TargetWhite", face * CFrame.new(0, 0, -0.2), 5, 0.8, "Paper")
	plate(Kit, m, "TargetBull", face * CFrame.new(0, 0, -0.3), 2.4, 0.8, "Gold")
	outer.CanCollide = true
	outer.CanQuery = true
	outer.CanTouch = true
	Kit.tag(outer, "ArcheryTarget")
end

local function trainingYard(Kit: any, HL: any, parent: Instance)
	local t = HL.TRAINING_YARD
	local f = Kit.folder(parent, "TrainingYard")
	local x0, x1 = t.c.X - t.size.X / 2, t.c.X + t.size.X / 2
	local z0, z1 = t.c.Y - t.size.Y / 2, t.c.Y + t.size.Y / 2
	Kit.box(f, "YardFloor", V3(x0, -0.1, z0), V3(x1, 0.5, z1), "Path")
	-- palisade: north wall has the 24-wide opening
	local fence = Kit.folder(f, "Fence")
	Kit.wall(
		fence,
		"North",
		V3(x0, 0.5, z0),
		V3(x1, 0.5, z0),
		8,
		1.6,
		"Timber",
		{ { at = t.opening.x - x0, w = t.opening.width, h = 8 } }
	)
	Kit.wall(fence, "South", V3(x0, 0.5, z1), V3(x1, 0.5, z1), 8, 1.6, "Timber", nil)
	Kit.wall(fence, "West", V3(x0, 0.5, z0), V3(x0, 0.5, z1), 8, 1.6, "Timber", nil)
	Kit.wall(fence, "East", V3(x1, 0.5, z0), V3(x1, 0.5, z1), 8, 1.6, "Timber", nil)
	for _, x in { t.opening.x - 14, t.opening.x + 14 } do
		Kit.box(fence, "GatePost", V3(x - 1.2, 0.5, z0 - 1.2), V3(x + 1.2, 12, z0 + 1.2), "Timber")
		P.lantern(Kit, fence, V3(x, 13, z0), 34)
	end
	for i, d in t.dummies do
		dummy(Kit, f, d.X, d.Y, i == 2)
	end
	for _, a in t.archery do
		archery(Kit, f, a)
	end
	-- loadout stand: a rack of weapons and a shield, tagged for the loadout system
	local ls = t.loadoutStand
	local lb = at(ls.X, 0.5, ls.Y, 180)
	local stand = P.rel(Kit, f, "LoadoutBase", lb, V3(0, 1, 0), V3(12, 2, 5), "Stone")
	P.rack(Kit, f, lb * CFrame.new(0, 2, 0), 10)
	local sh = P.rel(Kit, f, "LoadoutShield", lb, V3(0, 6, 0.65), V3(4, 4.6, 0.6), "Gold", false) -- hung on the back of the rack's rails
	sh.Color = Color3.fromRGB(70, 120, 200)
	Kit.tag(stand, "LoadoutStand")
	-- a readable rack by the west fence
	local rr = P.rack(Kit, f, at(x0 + 2, 0.5, t.c.Y + 12, 90), 12)
	Kit.tag(rr, "Readable", { Page = "YardRack" })
	-- wind shrine
	local w = t.windShrine
	P.octagon(Kit, f, "WindBase", w, 0.4, 2.2, 14, "Stone")
	P.octagon(Kit, f, "WindStep", w, 2.1, 3.4, 9, "WhiteStone")
	local cry = Kit.part(
		f,
		"WindCrystal",
		V3(3, 12, 3),
		CFrame.new(w.X, 9.4, w.Y) * CFrame.Angles(0, rad(30), 0),
		"Crystal",
		false
	)
	cry.Color = Color3.fromRGB(120, 235, 255)
	P.night(cry, Color3.fromRGB(120, 235, 255))
	Kit.tag(cry, "Pulse", { PulseLow = 0.1, PulseHigh = 0.5, PulsePeriod = 3 })
	Kit.tag(cry, "Hover", { HoverAmp = 0.5, HoverPeriod = 5, Spin = 25 })
	Kit.light(cry, Color3.fromRGB(120, 235, 255), 30, 1)
	local trig = Kit.column(f, "WindShrine", V3(w.X, 3.4, w.Y), 2, 12, "Rune", false)
	Kit.tag(trig, "WindShrine")
	Kit.tag(trig, "Readable", { Page = "WindShrine" })
	local land = Kit.part(f, "StarLandingYard", V3(4, 0.2, 4), CFrame.new(t.c.X, 0.6, z0 + 14), "Stone", false)
	land.Transparency = 1
	Kit.tag(land, "StarLanding", { Label = "the training grounds" })
end

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local east = P.section(Kit, "EastDistrict")
	tavern(Kit, HL, east)
	guild(Kit, HL, east)
	bloodline(Kit, HL, east)
	portal(Kit, HL, east)
	trainingYard(Kit, HL, east)
	return `EastDistrict {P.countParts(east)} parts`
end

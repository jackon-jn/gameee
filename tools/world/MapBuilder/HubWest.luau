--!strict
-- West district: Blacksmith with its forge yard, Potion Shop, Mount Stable, hitching post, Impossible Ledger pedestals
-- and the bulletin board. Builds Workspace.Map.SpawnHub.WestDistrict (interiors included).
local P = require(script.Parent.HubParts)
local HK = require(script.Parent.HubHeroKit)
local V3 = Vector3.new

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

local function upstairs(Kit: any, ctx: any, x: number, z: number, bearing: number)
	local m = ctx.model
	P.bed(Kit, m, at(x, ctx.f2, z, bearing))
	P.bed(Kit, m, at(x + 8, ctx.f2, z, bearing))
	P.rug(Kit, m, at(x + 4, ctx.f2, z + 14, 0), 16, 10, "ClothBlue")
	P.table(Kit, m, at(x + 4, ctx.f2, z + 14, 0), 8, 4, 3.4)
end

local function blacksmith(Kit: any, HL: any, parent: Instance)
	local ctx =
		P.building(Kit, parent, spec(HL, "Blacksmith", { sign = "BLACKSMITH", wall = "Stone", roof = "RoofBlue" }))
	local m = ctx.model
	-- forge hearth against the north wall: Pyro source
	local fire = P.hearth(Kit, m, at(-262, 0.6, -120, 180), 14, 12)
	Kit.tag(fire, "ElementSource", { Element = "Pyro", Radius = 26 })
	P.night(fire, Color3.fromRGB(255, 130, 50))
	P.chimney(Kit, m, ctx, -262, -121, 3)
	-- quench trough: Hydro source
	Kit.box(m, "Trough", V3(-250, 0.6, -121), V3(-238, 3, -117), "Wood")
	local water = Kit.box(m, "TroughWater", V3(-249.4, 2.2, -120.4), V3(-238.6, 2.6, -117.6), "Water", false)
	Kit.tag(water, "ElementSource", { Element = "Hydro", Radius = 16 })
	-- weapon racks on the west wall
	local rail = P.rack(Kit, m, at(-286.5, 0.6, -104, 90), 14)
	Kit.tag(rail, "Readable", { Page = "ForgeRack" })
	P.rack(Kit, m, at(-286.5, 0.6, -84, 90), 12)
	-- shop counter west of the door lane
	P.counter(Kit, m, at(-272, 0.6, -72, 180), 16, 4, 4.6, "Marble")
	for i, p in { V3(-282, 0, -118), V3(-280, 0, -114), V3(-232, 0, -118) } do
		P.barrel(Kit, m, at(p.X, 0.6, p.Z), 5, 3.4 + i % 2 * 0.4)
	end
	P.crate(Kit, m, at(-285, 0.6, -122 + 8, 20), 4)
	P.crate(Kit, m, at(-281, 0.6, -90, 10), 3.4)
	P.rug(Kit, m, at(-250, 0.6, -90, 0), 20, 14, "Cloth")
	-- working anvil and bench inside
	Kit.box(m, "Bench", V3(-244, 0.6, -104), V3(-232, 3.4, -99), "Wood")
	Kit.box(m, "BenchAnvil", V3(-241, 3.4, -103), V3(-235, 5, -100), "Iron")
	-- upstairs: bunks and a map table
	upstairs(Kit, ctx, -278, -114, 90)
	-- lightning rod on the roof ridge: Electro source
	Kit.column(m, "RodPole", V3(ctx.cx + 22, ctx.top, ctx.cz), ctx.ridge + 12, 1, "Iron")
	local tip = Kit.ball(m, "RodTip", V3(ctx.cx + 22, ctx.top + ctx.ridge + 13, ctx.cz), 2.4, "Glow", false)
	Kit.tag(tip, "LightningRod")
	Kit.tag(tip, "ElementSource", { Element = "Electro", Radius = 30 })
	P.night(tip, Color3.fromRGB(150, 210, 255))
	return ctx
end

local function forgeYard(Kit: any, HL: any, parent: Instance)
	local y = HL.FORGE_YARD
	local f = Kit.folder(parent, "ForgeYard")
	-- paving from the Blacksmith's foundation edge (z0) to the avenue kerb (z1), cut around its door apron (same top)
	local apron = (parent :: any).Blacksmith.Apron :: BasePart
	local ax0, ax1 = apron.Position.X - apron.Size.X / 2, apron.Position.X + apron.Size.X / 2
	local az1 = apron.Position.Z + apron.Size.Z / 2
	Kit.box(f, "YardPaving", V3(y.x0, -0.1, az1), V3(y.x1, 0.5, y.z1), "Paving")
	Kit.box(f, "YardPavingWest", V3(y.x0, -0.1, y.z0), V3(ax0, 0.5, az1), "Paving")
	Kit.box(f, "YardPavingEast", V3(ax1, -0.1, y.z0), V3(y.x1, 0.5, az1), "Paving")
	local cx = (y.x0 + y.x1) / 2
	-- forge stage: two-step dais with the anvil
	Kit.disc(f, "StageLow", Vector2.new(cx, -44), 1.4, 22, 1.5, "Stone")
	Kit.disc(f, "StageHigh", Vector2.new(cx, -44), 2.6, 15, 1.3, "WhiteStone")
	Kit.disc(f, "StageRune", Vector2.new(cx, -44), 2.66, 11, 0.1, "Rune", false)
	local ay = 2.6
	Kit.box(f, "AnvilFoot", V3(cx - 2.2, ay, -45.6), V3(cx + 2.2, ay + 1.6, -42.4), "Iron")
	Kit.box(f, "AnvilWaist", V3(cx - 1.4, ay + 1.6, -45), V3(cx + 1.4, ay + 3, -43), "Iron")
	local top = Kit.box(f, "AnvilTop", V3(cx - 4.2, ay + 3, -45.8), V3(cx + 4.2, ay + 4.6, -42.2), "Iron")
	Kit.box(f, "AnvilHorn", V3(cx + 4.2, ay + 3.4, -44.8), V3(cx + 6.4, ay + 4.6, -43.2), "Iron")
	Kit.tag(top, "ForgeAnvil")
	local ember = Kit.box(f, "AnvilGlow", V3(cx - 2, ay + 4.6, -45), V3(cx + 2, ay + 4.8, -43), "Lava", false)
	P.sparks(ember)
	-- three Finest plinths
	for i, p in { Vector2.new(cx, -28), Vector2.new(cx - 26, -34), Vector2.new(cx + 26, -34) } do
		Kit.column(f, "PlinthBase", V3(p.X, 0.5, p.Y), 3.4, 7, "Marble")
		local cap = Kit.column(f, "Plinth", V3(p.X, 3.9, p.Y), 0.8, 6, "Gold")
		Kit.tag(cap, "FinestPlinth", { Place = i })
		local gem = Kit.ball(f, "PlinthGem", V3(p.X, 6, p.Y), 2.2, "Crystal", false)
		Kit.tag(gem, "Hover", { HoverAmp = 0.6, HoverPeriod = 4, Spin = 40 })
		P.night(gem, Color3.fromRGB(190, 160, 255))
	end
	-- enchanting pedestal
	P.octagon(Kit, f, "EnchantBase", Vector2.new(-282, -48), 0.4, 2.5, 10, "DarkStone")
	P.octagon(Kit, f, "EnchantTop", Vector2.new(-282, -48), 2.4, 4.5, 6.4, "Marble")
	local orb = Kit.ball(f, "EnchantOrb", V3(-282, 8, -48), 3, "Glow", false)
	Kit.tag(orb, "Hover", { HoverAmp = 1, HoverPeriod = 4, Spin = 30 })
	P.night(orb, Color3.fromRGB(190, 120, 255))
	Kit.light(orb, Color3.fromRGB(190, 120, 255), 24, 1.2)
	-- yard dressing and the forge-quarter star landing
	for _, p in { Vector2.new(-212, -26), Vector2.new(-288, -26), Vector2.new(-212, -57), Vector2.new(-288, -57) } do
		Kit.column(f, "LampPost", V3(p.X, 0.5, p.Y), 11, 0.9, "Iron")
		P.lantern(Kit, f, V3(p.X, 12, p.Y), 34)
	end
	P.barrel(Kit, f, at(-214, 0.5, -48), 5, 3.6)
	P.barrel(Kit, f, at(-214, 0.5, -42), 5, 3.6)
	P.crate(Kit, f, at(-286, 0.5, -34, 15), 4)
	local land = Kit.part(f, "StarLandingForge", V3(4, 0.2, 4), CFrame.new(cx + 26, 0.6, -50), "Stone", false)
	land.Transparency = 1
	Kit.tag(land, "StarLanding", { Label = "the forge quarter" })
end

local function potionShop(Kit: any, HL: any, parent: Instance)
	local ctx =
		P.building(Kit, parent, spec(HL, "PotionShop", { sign = "POTIONS", wall = "Plaster", roof = "RoofRed" }))
	local m = ctx.model
	-- cauldron on a fire ring, west of the lane
	local cx, cz = -262, 80
	Kit.column(m, "CauldronBase", V3(cx, 0.6, cz), 1.2, 9, "DarkStone")
	local pot = Kit.column(m, "Cauldron", V3(cx, 1.8, cz), 5, 7.4, "Iron")
	Kit.tag(pot, "AlchemyCauldron")
	local brew = Kit.column(m, "CauldronBrew", V3(cx, 6.6, cz), 0.3, 6.4, "Glow", false)
	brew.Color = Color3.fromRGB(120, 255, 150)
	P.night(brew, Color3.fromRGB(120, 255, 150))
	Kit.light(brew, Color3.fromRGB(120, 255, 150), 24, 1)
	local flame = Kit.ball(m, "CauldronFlame", V3(cx, 1.4, cz + 4.6), 2.4, "Glow", false)
	P.fire(flame, 4)
	-- shelves of jars on the south and west walls
	P.shelf(Kit, m, at(-250, 0.6, 104.4, 0), 24, 14, 4, 11)
	P.shelf(Kit, m, at(-267.4, 0.6, 92, 90), 20, 14, 4, 12)
	P.counter(Kit, m, at(-262, 0.6, 68, 0), 14, 4, 4.4, "Marble")
	Kit.box(m, "ScalePan", V3(-266, 5, 67), V3(-263, 5.4, 70), "Gold", false)
	for i, p in { V3(-236, 0, 102), V3(-240, 0, 103) } do
		P.barrel(Kit, m, at(p.X, 0.6, p.Z), 4.6, 3 + i * 0.3)
	end
	P.rug(Kit, m, at(-240, 0.6, 84, 0), 14, 10, "ClothBlue")
	-- upstairs: herb drying and a study desk
	P.table(Kit, m, at(-250, ctx.f2, 90, 0), 12, 5, 3.4)
	P.shelf(Kit, m, at(-250, ctx.f2, 104.4, 0), 22, 11, 3, 13)
	P.bed(Kit, m, at(-262, ctx.f2, 80, 90))
	P.rug(Kit, m, at(-250, ctx.f2, 76, 0), 14, 10, "Cloth")
end

local function pen(Kit: any, m: Instance, x0: number, z0: number, x1: number, z1: number, gate: string)
	local function fence(ax: number, az: number, bx: number, bz: number)
		P.beam(Kit, m, "PenRail", V3(ax, 2.2, az), V3(bx, 2.2, bz), 0.5, 0.5, "Timber")
		P.beam(Kit, m, "PenRail", V3(ax, 4, az), V3(bx, 4, bz), 0.5, 0.5, "Timber")
	end
	for _, c in { V3(x0, 0, z0), V3(x1, 0, z0), V3(x0, 0, z1), V3(x1, 0, z1) } do
		Kit.box(m, "PenPost", V3(c.X - 0.4, 0.6, c.Z - 0.4), V3(c.X + 0.4, 5, c.Z + 0.4), "Timber")
	end
	if gate ~= "N" then
		fence(x0, z0, x1, z0)
	end
	fence(x0, z1, x1, z1)
	fence(x0, z0, x0, z1)
	fence(x1, z0, x1, z1)
	Kit.box(m, "Hay", V3(x0 + 2, 0.6, z1 - 5), V3(x1 - 2, 2.6, z1 - 2), "Canvas", false)
	Kit.box(m, "Trough", V3(x0 + 2, 0.6, z0 + 2), V3(x0 + 7, 2, z0 + 3.6), "Wood")
end

local function stable(Kit: any, HL: any, parent: Instance)
	local ctx = P.building(
		Kit,
		parent,
		spec(HL, "MountStable", { sign = "STABLE", ground = 24, ridge = 12, wall = "Timber", roof = "Roof" })
	)
	local m = ctx.model
	-- two pens either side of the door lane
	pen(Kit, m, -398, 64, -386, 82, "S")
	pen(Kit, m, -358, 64, -346, 82, "S")
	-- saddle rack and feed barrels against the back wall
	P.rack(Kit, m, at(-372, 0.6, 79, 180), 12)
	P.barrel(Kit, m, at(-396, 0.6, 97), 4.6, 3.4)
	P.barrel(Kit, m, at(-393, 0.6, 97), 4.6, 3.4)
	P.crate(Kit, m, at(-348, 0.6, 96, 8), 4)
	-- loft: hay bales, a lantern post and a cot
	for i = 0, 5 do
		Kit.box(
			m,
			"HayBale",
			V3(-398 + i * 4.4, ctx.f2, 62),
			V3(-394.4 + i * 4.4, ctx.f2 + 3, 66),
			"Canvas",
			i % 2 == 0
		)
	end
	P.bed(Kit, m, at(-350, ctx.f2, 70, 90))
	-- hitching post and the rune strip that marks the stable door
	local pos = HL.HITCHING_POST
	local f = Kit.folder(parent, "StableYard")
	for _, dx in { -7, 7 } do
		Kit.box(f, "HitchPost", V3(pos.X + dx - 0.7, -0.3, pos.Y - 0.7), V3(pos.X + dx + 0.7, 7, pos.Y + 0.7), "Timber")
	end
	local rail = Kit.box(f, "HitchRail", V3(pos.X - 7.4, 5, pos.Y - 0.4), V3(pos.X + 7.4, 5.8, pos.Y + 0.4), "Timber")
	Kit.tag(rail, "HitchingPost")
	Kit.box(f, "HitchTrough", V3(pos.X - 5, -0.2, pos.Y + 3), V3(pos.X + 5, 2, pos.Y + 5), "Wood")
	Kit.box(f, "HitchWater", V3(pos.X - 4.6, 1.6, pos.Y + 3.4), V3(pos.X + 4.6, 1.9, pos.Y + 4.6), "Water", false)
	-- two warhorses drinking at the trough from the yard side (the street runs north of the rail), clear of the statues
	HK.place("CreatureHorseA", f, at(pos.X + 1.5, -0.1, pos.Y + 12.8), nil, "WarhorseA")
	HK.place("CreatureHorseB", f, at(pos.X + 7, -0.1, pos.Y + 12.8), nil, "WarhorseB")
	-- on the stable door apron (top +0.5)
	local strip = Kit.box(f, "StableRunes", V3(-382, 0.5, 54.5), V3(-362, 0.7, 58.5), "Rune", false)
	Kit.tag(strip, "MountStable")
	-- rune-stag statues: two flank the door, two stand in the yard (props, scaled to read as mounts)
	for i, sp in { { -398, 54 }, { -346, 54 }, { -398, 42 }, { -356, 44 } } do
		HK.place("HubRuneStag", f, CFrame.new(sp[1], -0.1, sp[2]), Vector3.one * 0.7, `RuneStag{i}`)
	end
end

local function civic(Kit: any, HL: any, parent: Instance)
	local f = Kit.folder(parent, "Civic")
	-- the Impossible Ledgers: open stone books facing the avenue, flanked by rune obelisks, a fire bowl on the plaza side
	for i, p in HL.HALL_OF_FAME do
		local bearing = p.Y < 0 and 180 or 0
		HK.place("HubImpossibleLedger", f, at(p.X, 0, p.Y, bearing), nil, "ImpossibleLedger")
		-- hidden board over the open pages for the hall-of-fame names
		local top = Kit.part(f, "LedgerTop", V3(20, 1, 10), at(p.X, 13, p.Y, bearing), "Gold", false)
		top.Transparency = 1
		Kit.tag(top, "HallOfFame", { Slot = i })
		for _, dx in { -18, 18 } do
			HK.place("HubRuneObelisk", f, at(p.X + dx, 0, p.Y, bearing), nil, "RuneObelisk")
		end
		local bx = p.X + 27
		local br = HK.place("HubBrazier", f, CFrame.new(bx, 0, p.Y), nil, "Brazier")
		Kit.tag(br:FindFirstChild("HGold") :: BasePart, "AmbientLoop", { Loop = "FireLoop", Range = 60 })
		local fl = Kit.ball(f, "BrazierFlame", V3(bx, 10.8, p.Y), 2.4, "Glow", false) -- on the brazier's coals
		P.night(fl, Color3.fromRGB(255, 160, 70))
		P.fire(fl, 9)
		Kit.light(fl, Color3.fromRGB(255, 160, 70), 50, 1.5)
		local crown = Kit.ball(f, "LedgerStar", V3(p.X, 18, p.Y), 3, "Glow", false)
		Kit.tag(crown, "Hover", { HoverAmp = 0.8, HoverPeriod = 4, Spin = 30 })
		P.night(crown)
	end
	-- bulletin board facing the avenue
	local b = HL.BULLETIN
	local base = at(b.at.X, 0.5, b.at.Y, b.facing)
	P.rel(Kit, f, "BulletinPost", base, V3(-8, 6, 0), V3(1.2, 12, 1.2), "Timber")
	P.rel(Kit, f, "BulletinPost", base, V3(8, 6, 0), V3(1.2, 12, 1.2), "Timber")
	local board = P.rel(Kit, f, "BulletinBoard", base, V3(0, 8, 0), V3(18, 9, 0.8), "Wood")
	P.rel(Kit, f, "BulletinRoof", base, V3(0, 13.2, 0), V3(21, 0.8, 4), "Roof")
	for i = 1, 6 do
		local note = P.rel(
			Kit,
			f,
			"Note",
			base,
			V3(-7 + (i - 1) * 2.8, 8 + (i % 3 - 1) * 1.6, -0.5),
			V3(2.2, 2.8, 0.1),
			"Paper",
			false
		)
		note.Orientation += V3(0, 0, (i * 7) % 11 - 5)
	end
	P.lantern(Kit, f, (base * CFrame.new(0, 12, -2.4)).Position, 30)
	Kit.tag(board, "BulletinBoard")
	Kit.tag(board, "Readable", { Page = "Bulletin" })
end

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local west = P.section(Kit, "WestDistrict")
	blacksmith(Kit, HL, west)
	forgeYard(Kit, HL, west)
	potionShop(Kit, HL, west)
	stable(Kit, HL, west)
	civic(Kit, HL, west)
	return `WestDistrict {P.countParts(west)} parts`
end

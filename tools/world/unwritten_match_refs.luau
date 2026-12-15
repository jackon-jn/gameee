--!strict
-- Matches the Unwritten hub to the owner's five reference images (user, 2026-12-15, "check every part against the
-- images"). Fixes what the side-by-side showed: blue-grey roofs (the references are all terracotta), one colour on
-- every stall awning (red/tan, blue/white, green/white wanted), a flat crystal on the Wind Shrine, a book that read as a
-- white slab, the round forge gazebo (the references show a two-storey stone and timber forge), grey cobble everywhere
-- (the references have lawns between paved streets), a bare cafe, a square gate opening (round arch wanted) and dim
-- spawn runes. Run once through Studio MCP execute_luau in Edit, after unwritten_dress.luau. Replaced kit pieces move
-- to ServerStorage.MapArchive.SpawnHubRefs; never deletes.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local hub = (workspace :: any).Map.SpawnHub
assert(not hub:GetAttribute("RefsMatched"), "already done")
local archiveRoot = SS:FindFirstChild("MapArchive") :: Folder
assert(archiveRoot, "MapArchive missing: run unwritten_archive.luau first")
local rng = Random.new(1215)
local counts: { [string]: number } = {}
local function bump(key: string, n: number?)
	counts[key] = (counts[key] or 0) + (n or 1)
end

local function newPart(props: { [string]: any }, parent: Instance, class: string?): BasePart
	local p = Instance.new((class or "Part") :: any) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end
-- Dressing: never in the way, never hit by a ray or touched.
local function trim(props: { [string]: any }, parent: Instance, class: string?): BasePart
	props.CanCollide, props.CanQuery, props.CanTouch = false, false, false
	return newPart(props, parent, class)
end
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local function jitter(c: Color3, n: number): Color3
	return rgb(
		math.clamp(c.R * 255 + rng:NextInteger(-n, n), 0, 255),
		math.clamp(c.G * 255 + rng:NextInteger(-n, n), 0, 255),
		math.clamp(c.B * 255 + rng:NextInteger(-n, n), 0, 255)
	)
end
-- World-space bounds of a part, rotation included.
local function bounds(p: BasePart): (Vector3, Vector3)
	local cf, s = p.CFrame, p.Size
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	local ex = Vector3.new(
		math.abs(x.X) * s.X + math.abs(y.X) * s.Y + math.abs(z.X) * s.Z,
		math.abs(x.Y) * s.X + math.abs(y.Y) * s.Y + math.abs(z.Y) * s.Z,
		math.abs(x.Z) * s.X + math.abs(y.Z) * s.Y + math.abs(z.Z) * s.Z
	) / 2
	return cf.Position - ex, cf.Position + ex
end

local TERRACOTTA = rgb(166, 82, 58)
local TIMBER = rgb(92, 62, 40)

-- 1. Roofs: every visible blue-grey roof becomes terracotta tile, each building a little different.
for _, d in hub:GetDescendants() do
	if d:IsA("BasePart") and d.Name:find("Roof") and d.Transparency < 1 and d.Color.B > d.Color.R + 0.08 then
		d.Material = Enum.Material.ClayRoofTiles
		d.Color = jitter(TERRACOTTA, 8)
		bump("roofs")
	end
end

-- 2. Stall awnings: one colour pair per trade (odd stripes, even stripes).
local AWNINGS: { [string]: { Color3 } } = {
	Stall_Provisioner = { rgb(186, 70, 52), rgb(212, 180, 132) },
	Stall_Alchemist = { rgb(58, 98, 160), rgb(235, 228, 212) },
	Stall_Curio = { rgb(70, 120, 72), rgb(235, 225, 200) },
}
for stallName, pair in AWNINGS do
	local stall = hub.ForgeAndMarket:FindFirstChild(stallName, true)
	assert(stall, stallName .. " missing")
	for _, d in stall:GetDescendants() do
		local n = d:IsA("BasePart") and tonumber(d.Name:match("^Awning(%d+)$"))
		if n then
			(d :: BasePart).Color = pair[if n % 2 == 1 then 1 else 2]
			bump("awnings")
		end
	end
end

-- 3. Wind Shrine crystal: a cube stood on one corner reads as a gem from every side (it was a flat card).
do
	local core = hub.TrainingGround:FindFirstChild("CrystalCore", true) :: BasePart
	assert(core, "CrystalCore missing")
	local s3, s2, s6 = math.sqrt(3), math.sqrt(2), math.sqrt(6)
	local onCorner = CFrame.fromMatrix(
		Vector3.zero,
		Vector3.new(1 / s2, 1 / s3, -1 / s6),
		Vector3.new(-1 / s2, 1 / s3, -1 / s6),
		Vector3.new(0, 1 / s3, 2 / s6)
	)
	core.Size = Vector3.new(6, 6, 6)
	core.CFrame = CFrame.new(core.Position) * CFrame.Angles(0, math.rad(20), 0) * onCorner
	bump("crystal")
end

-- 4. The Unwritten book: golden glowing pages with ink lines (not a white slab), loose pages floating round it, and
-- gold bands on the pedestal.
do
	local altar = hub.CentralAltar
	local book = altar.OpenBook
	local spine = book.BookSpine :: BasePart
	for _, page in book:GetChildren() do
		if page:IsA("BasePart") and page.Name == "BookPage" then
			page.Color = rgb(255, 196, 110)
			local up = if page.CFrame.UpVector.Y >= 0 then 1 else -1
			local towardSpine = if page.CFrame:PointToObjectSpace(spine.Position).X > 0 then 1 else -1
			for i = 0, 11 do
				local width = if i % 4 == 3 then 4.2 else 6.6 -- every fourth line ends short, like a paragraph
				trim({
					Name = "InkLine",
					Size = Vector3.new(width, 0.08, 0.3),
					CFrame = page.CFrame
						* CFrame.new(-towardSpine * (0.5 + (6.6 - width) / 2), up * 0.62, -5.5 + i * 1.0),
					Material = Enum.Material.SmoothPlastic,
					Color = rgb(140, 84, 36),
				}, book)
				bump("inkLines")
			end
		end
	end
	local light = book:FindFirstChild("PointLight", true) :: PointLight
	if light then
		light.Color, light.Brightness, light.Range = rgb(255, 190, 90), 3, 36
	end
	local centre = (book.BookSpine :: BasePart).Position
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(8, 11)
		trim({
			Name = "FloatingPage",
			Size = Vector3.new(2.4, 0.08, 3.2),
			CFrame = CFrame.new(centre + Vector3.new(math.cos(a) * r, rng:NextNumber(-3, 6), math.sin(a) * r))
				* CFrame.Angles(rng:NextNumber(-0.7, 0.7), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.7, 0.7)),
			Material = Enum.Material.Neon,
			Color = rgb(255, 224, 160),
		}, book)
		bump("floatingPages")
	end
	local pedestal = altar.Pedestal :: BasePart
	for _, dy in { -1.2, 1.2 } do
		trim({
			Name = "PedestalBand",
			Size = Vector3.new(5.3, 0.35, 5.3),
			CFrame = pedestal.CFrame * CFrame.new(0, dy, 0),
			Material = Enum.Material.Metal,
			Color = rgb(214, 170, 70),
		}, altar)
		bump("pedestalBands")
	end
end

-- 5. Forge: the references show a two-storey stone and timber workshop, open to the forecourt, with a tile roof and a
-- brick chimney. The greybox walls already have that shape (hidden under the round ForgePavilion kit and the Hearth
-- column): show them, widen the front, frame the upper storey, and archive the two kits.
do
	local fm = hub.ForgeAndMarket
	local archive = Instance.new("Folder")
	archive.Name = "SpawnHubRefs"
	archive.Parent = archiveRoot
	for _, name in { "ForgePavilion", "Hearth" } do
		local kit = fm.Dress:FindFirstChild(name)
		assert(kit, name .. " missing")
		kit:SetAttribute("ArchivedFrom", kit:GetFullName())
		for _, d in { kit, table.unpack(kit:GetDescendants()) } do
			local tags = CS:GetTags(d)
			if #tags > 0 then
				d:SetAttribute("ArchivedTags", table.concat(tags, ","))
				for _, t in tags do
					CS:RemoveTag(d, t)
				end
			end
		end
		kit.Parent = archive
		bump("archived")
	end

	local stone = rgb(168, 152, 132)
	local function show(p: BasePart, material: Enum.Material, color: Color3)
		p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = 0, true, true, true
		p.Material, p.Color = material, color
	end
	for _, name in { "ForgeWallW", "ForgeWallN", "ForgeWallS", "ForgeWallEN", "ForgeWallES", "ForgeLintel" } do
		show(fm[name], Enum.Material.Cobblestone, jitter(stone, 6))
	end
	-- front opening from 14 to 22 studs wide (z -39..-17), 12 high, under a timber beam
	local en, es, lintel = fm.ForgeWallEN :: BasePart, fm.ForgeWallES :: BasePart, fm.ForgeLintel :: BasePart
	en.Size, en.Position = Vector3.new(2, 18, 5), Vector3.new(-141, 11, -41.5)
	es.Size, es.Position = Vector3.new(2, 18, 5), Vector3.new(-141, 11, -14.5)
	lintel.Size, lintel.Position = Vector3.new(2, 4, 22), Vector3.new(-141, 18, -28)
	local frame = Instance.new("Folder")
	frame.Name = "ForgeFrame"
	frame.Parent = fm
	local function beam(size: Vector3, cf: CFrame)
		trim({ Name = "Timber", Size = size, CFrame = cf, Material = Enum.Material.WoodPlanks, Color = TIMBER }, frame)
		bump("timbers")
	end
	beam(Vector3.new(2.6, 2, 24), CFrame.new(-141, 15, -28))
	for _, z in { -38.6, -17.4 } do
		beam(Vector3.new(2.6, 12, 1.2), CFrame.new(-141, 8, z))
	end
	for _, c in { { -170, -45 }, { -140, -45 }, { -170, -11 }, { -140, -11 } } do
		beam(Vector3.new(2.6, 18, 2.6), CFrame.new(c[1], 11, c[2]))
	end

	-- upper storey: plaster between timbers, sill and top plate all round, posts every 6 studs, a brace in two bays
	local upper = fm.ForgeUpper :: BasePart
	show(upper, Enum.Material.Plaster, rgb(232, 218, 190))
	local ux0, ux1, uz0, uz1 = -170, -140, -46, -10
	for _, y in { 20.6, 29.4 } do
		beam(Vector3.new(30.8, 1.2, 0.6), CFrame.new(-155, y, uz0 - 0.3))
		beam(Vector3.new(30.8, 1.2, 0.6), CFrame.new(-155, y, uz1 + 0.3))
		beam(Vector3.new(0.6, 1.2, 36.8), CFrame.new(ux0 - 0.3, y, -28))
		beam(Vector3.new(0.6, 1.2, 36.8), CFrame.new(ux1 + 0.3, y, -28))
	end
	for z = uz0, uz1, 6 do
		beam(Vector3.new(0.6, 8, 1), CFrame.new(ux0 - 0.3, 25, z))
		beam(Vector3.new(0.6, 8, 1), CFrame.new(ux1 + 0.3, 25, z))
	end
	for x = ux0, ux1, 6 do
		beam(Vector3.new(1, 8, 0.6), CFrame.new(x, 25, uz0 - 0.3))
		beam(Vector3.new(1, 8, 0.6), CFrame.new(x, 25, uz1 + 0.3))
	end
	local brace = math.sqrt(6 * 6 + 8 * 8)
	for _, z in { -37, -19 } do
		beam(Vector3.new(0.6, brace, 0.8), CFrame.new(ux1 + 0.3, 25, z) * CFrame.Angles(math.atan2(6, 8), 0, 0))
	end
	for _, z in { -31, -25 } do -- two windows on the front, between posts
		trim({
			Name = "Window",
			Size = Vector3.new(0.4, 3.4, 3),
			CFrame = CFrame.new(ux1 + 0.2, 25.5, z),
			Material = Enum.Material.Glass,
			Color = rgb(45, 55, 65),
			Transparency = 0.2,
		}, frame)
		bump("windows")
	end

	for _, roof in fm:GetChildren() do
		if roof:IsA("WedgePart") and roof.Name == "ForgeRoof" then
			show(roof, Enum.Material.ClayRoofTiles, jitter(TERRACOTTA, 6))
			roof.Size = Vector3.new(38, roof.Size.Y, roof.Size.Z)
			bump("forgeRoof")
		end
	end
	assert(counts.forgeRoof == 2, "expected two ForgeRoof wedges")
	trim({
		Name = "RidgeCap",
		Size = Vector3.new(1.4, 0.8, 38.4),
		CFrame = CFrame.new(-155, 42.2, -28),
		Material = Enum.Material.ClayRoofTiles,
		Color = rgb(130, 62, 44),
	}, frame)

	local chimney = fm.Chimney :: BasePart
	show(chimney, Enum.Material.Brick, rgb(150, 82, 62))
	chimney.Size, chimney.Position = Vector3.new(6, 46, 6), Vector3.new(-165, 25, -40)
	trim({
		Name = "ChimneyCap",
		Size = Vector3.new(7.4, 1, 7.4),
		CFrame = CFrame.new(-165, 48.5, -40),
		Material = Enum.Material.Slate,
		Color = rgb(90, 84, 80),
	}, frame)
	local smoke = fm:FindFirstChild("SmokeEmitter", true) :: BasePart
	smoke.Position = Vector3.new(-165, 49.5, -40)
end

-- 6. Lawns: grass on every stretch of town-floor cobble that no building, road or prop stands on (2 studs clear), so
-- the streets read as streets. Only the floor cells (y -4..0, open above) change, and only Cobblestone ones.
do
	local terrain = workspace.Terrain
	local X0, Z0, NX, NZ = -200, -80, 100, 51
	local blocked: { [number]: boolean } = {}
	for _, d in (workspace :: any).Map:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local lo, hi = bounds(d)
			if hi.Y > 0.5 and lo.Y < 10 and math.max(hi.X - lo.X, hi.Z - lo.Z) >= 3 then
				for i = math.max(0, math.floor((lo.X - 2 - X0) / 4)), math.min(NX - 1, math.floor((hi.X + 2 - X0) / 4)) do
					for k = math.max(0, math.floor((lo.Z - 2 - Z0) / 4)), math.min(NZ - 1, math.floor((hi.Z + 2 - Z0) / 4)) do
						blocked[i * NZ + k] = true
					end
				end
			end
		end
	end
	local region = Region3.new(Vector3.new(X0, -4, Z0), Vector3.new(X0 + NX * 4, 4, Z0 + NZ * 4))
	local mats, occs = terrain:ReadVoxels(region, 4)
	local open: { [number]: boolean } = {}
	for i = 0, NX - 1 do
		for k = 0, NZ - 1 do
			if
				not blocked[i * NZ + k]
				and mats[i + 1][1][k + 1] == Enum.Material.Cobblestone
				and mats[i + 1][2][k + 1] == Enum.Material.Air
			then
				open[i * NZ + k] = true
			end
		end
	end
	-- no lone specks: a cell turns only when two of its four neighbours could turn too
	for i = 0, NX - 1 do
		for k = 0, NZ - 1 do
			if open[i * NZ + k] then
				local n = 0
				for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local ni, nk = i + o[1], k + o[2]
					if ni >= 0 and ni < NX and nk >= 0 and nk < NZ and open[ni * NZ + nk] then
						n += 1
					end
				end
				if n >= 2 then
					mats[i + 1][1][k + 1] = Enum.Material.Grass
					bump("lawnCells")
				end
			end
		end
	end
	terrain:WriteVoxels(region, 4, mats, occs)
end

-- 7. Cafe: herbs hanging from the pergola, potions on the counter, a brick oven with a pot behind it.
do
	local cafe = Instance.new("Folder")
	cafe.Name = "CafeDress"
	cafe.Parent = hub.InnAndCafe
	local herbs = { rgb(88, 128, 58), rgb(110, 140, 70), rgb(140, 120, 170), rgb(170, 150, 80) }
	for _, z in { -67, -64.5 } do
		for _, x in { -24, -21, -18, -15 } do
			local hx = x + rng:NextNumber(-0.6, 0.6)
			trim({
				Name = "HerbString",
				Size = Vector3.new(0.08, 0.7, 0.08),
				CFrame = CFrame.new(hx, 10.65, z),
				Material = Enum.Material.Fabric,
				Color = rgb(200, 180, 140),
			}, cafe)
			trim({
				Name = "HerbBundle",
				Size = Vector3.new(0.7, 1.3, 0.7),
				CFrame = CFrame.new(hx, 9.7, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
				Material = Enum.Material.LeafyGrass,
				Color = herbs[rng:NextInteger(1, #herbs)],
			}, cafe)
			bump("herbs")
		end
	end
	local potions = { rgb(200, 60, 60), rgb(70, 110, 220), rgb(80, 190, 110), rgb(150, 80, 200), rgb(230, 170, 60) }
	for i, c in potions do
		local p = trim({
			Name = "Potion",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.1, 0.6, 0.6),
			CFrame = CFrame.new(-23.6 + (i - 1) * 0.75, 6.1, -65 + rng:NextNumber(-0.4, 0.4))
				* CFrame.Angles(0, 0, math.pi / 2),
			Material = Enum.Material.Glass,
			Color = c,
			Transparency = 0.25,
		}, cafe)
		trim({
			Name = "Cork",
			Size = Vector3.new(0.3, 0.3, 0.3),
			CFrame = p.CFrame * CFrame.new(0.65, 0, 0),
			Material = Enum.Material.Wood,
			Color = rgb(150, 110, 70),
		}, cafe)
		bump("potions")
	end
	local oven = Instance.new("Model")
	oven.Name = "BrickOven"
	oven.Parent = cafe
	newPart({
		Name = "OvenBase",
		Size = Vector3.new(5, 3, 4),
		CFrame = CFrame.new(-20, 3.3, -71.5),
		Material = Enum.Material.Brick,
		Color = rgb(160, 88, 64),
	}, oven)
	newPart({
		Name = "OvenDome",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(4.4, 4.4, 4.4),
		CFrame = CFrame.new(-20, 4.8, -71.5),
		Material = Enum.Material.Brick,
		Color = rgb(150, 82, 60),
	}, oven)
	trim({
		Name = "OvenMouth",
		Size = Vector3.new(2, 1.4, 0.2),
		CFrame = CFrame.new(-20, 4, -69.45),
		Material = Enum.Material.Neon,
		Color = rgb(255, 130, 50),
	}, oven)
	newPart({
		Name = "OvenFlue",
		Size = Vector3.new(1, 2.5, 1),
		CFrame = CFrame.new(-21, 7.6, -72.2),
		Material = Enum.Material.Brick,
		Color = rgb(140, 76, 58),
	}, oven)
	local pot = trim({
		Name = "Pot",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 1.6, 1.6),
		CFrame = CFrame.new(-17, 6.15, -65) * CFrame.Angles(0, 0, math.pi / 2),
		Material = Enum.Material.Metal,
		Color = rgb(60, 56, 54),
	}, cafe)
	local steam = Instance.new("Smoke")
	steam.Color, steam.Opacity, steam.Size, steam.RiseVelocity = rgb(240, 235, 225), 0.08, 0.6, 1.5
	steam.Parent = pot
	bump("oven")
end

-- 8. Gate: a round arch inside the square opening (radius 10 from y 12, so the crown meets the lintel at y 22), with a
-- ring of darker voussoirs on both faces.
do
	local gates = hub.FortifiedGates
	local arch = Instance.new("Folder")
	arch.Name = "GateArch"
	arch.Parent = gates
	local R, Y0, ZC = 10, 12, -80
	local limestone = rgb(196, 178, 148)
	for y = Y0 + 0.25, Y0 + R - 0.25, 0.5 do
		local w = math.sqrt(R * R - (y - Y0) ^ 2)
		if R - w > 0.05 then
			for _, side in { -1, 1 } do
				newPart({
					Name = "ArchFill",
					Size = Vector3.new(R - w, 0.5, 12),
					CFrame = CFrame.new(side * (w + (R - w) / 2), y, ZC),
					Material = Enum.Material.Limestone,
					Color = limestone,
				}, arch)
				bump("archFill")
			end
		end
	end
	local SEGMENTS = 9
	for _, zFace in { ZC - 6.3, ZC + 6.3 } do
		for s = 0, SEGMENTS - 1 do
			local a = (s + 0.5) / SEGMENTS * math.pi
			local key = s == (SEGMENTS - 1) / 2
			trim({
				Name = if key then "Keystone" else "Voussoir",
				Size = Vector3.new(math.pi * (R + 0.6) / SEGMENTS * 0.96, if key then 1.8 else 1.2, 0.6),
				CFrame = CFrame.new(math.cos(a) * (R + 0.6), Y0 + math.sin(a) * (R + 0.6), zFace)
					* CFrame.Angles(0, 0, a + math.pi / 2),
				Material = Enum.Material.Slate,
				Color = rgb(112, 104, 96),
			}, arch)
			bump("voussoirs")
		end
	end
end

-- 9. Spawn runes glow, so the three landing circles read in daylight.
for _, d in hub.SpawnTerrace:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "SpawnRune" then
		d.Material, d.Color = Enum.Material.Neon, rgb(255, 210, 120)
		bump("runes")
	end
end

hub:SetAttribute("RefsMatched", true)
local keys = {}
for k, v in counts do
	table.insert(keys, k .. "=" .. v)
end
table.sort(keys)
return table.concat(keys, " ")

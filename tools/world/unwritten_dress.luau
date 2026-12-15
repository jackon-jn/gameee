--!strict
-- Dresses the Unwritten hub greybox (unwritten_greybox.luau) with GameeeKit meshes, pass 1: street props. Lamp posts,
-- trees, benches, the forge props (anvil, quench barrel, racks, Finest plinths), the training yard props (hay, trough,
-- brazier, lightning rod, rack), the well and the Ledger statues become kit models; the Book's covers get a gold
-- emblem. Kit meshes never collide or take queries. A greybox part that carries a tag (ForgeAnvil, FinestPlinth,
-- Readable, LightningRod, ElementSource) or blocks walking stays as an invisible anchor, so every system keeps the
-- part it reads; other replaced parts are destroyed. Run once after the greybox, through Studio MCP execute_luau in
-- Edit: require(game.ServerStorage.WorldTools.unwritten_dress:Clone()). To dress again, re-run the greybox first.
-- Returns a summary string.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local hub = (workspace :: any).Map.SpawnHub :: Folder
local LAMP_DAY = Color3.fromRGB(235, 200, 140)
local GOLD = Color3.fromRGB(214, 170, 70)
local BRASS = Color3.fromRGB(170, 132, 72) -- the brief's brass lamps; the kit's iron reads near-black
local rng = Random.new(1815)
local counts: { [string]: number } = {}

local function count(key: string)
	counts[key] = (counts[key] or 0) + 1
end

local function district(name: string): Folder
	local f = hub:FindFirstChild(name)
	assert(f, "no district " .. name .. ": run unwritten_greybox first")
	return f :: Folder
end

for _, name in
	{
		"SpawnTerrace",
		"CentralAltar",
		"ForgeAndMarket",
		"TrainingGround",
		"GuildHall",
		"InnAndCafe",
		"LandscapingAndProps",
	}
do
	assert(not district(name):FindFirstChild("Dress"), "already dressed: re-run unwritten_greybox first")
end

local function dressFolder(name: string): Folder
	local parent = district(name)
	local f = parent:FindFirstChild("Dress") :: Folder?
	if f then
		return f
	end
	local new = Instance.new("Folder")
	new.Name = "Dress"
	new.Parent = parent
	return new
end

local function find(parent: Instance, name: string): BasePart
	local p = parent:FindFirstChild(name, true)
	assert(p and p:IsA("BasePart"), "no greybox part " .. name)
	return p
end

-- invisible anchor: keeps tags, prompts and collision, shows nothing
local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
	for _, d in p:GetChildren() do
		if d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceGui") then
			d:Destroy()
		end
	end
end

-- clone a kit piece at a uniform scale; every part decorative
local function kit(name: string, scale: number): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m:SetAttribute("KitAsset", name)
	if math.abs(scale - 1) > 0.001 then
		m:ScaleTo(scale)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return m
end

-- scale that makes the kit piece h studs tall
local function fitHeight(name: string, h: number): number
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	return h / source:GetExtentsSize().Y
end

-- stand m with its bounding-box bottom on base, turned yaw radians about Y
-- (centred: the bounding box's middle, not the pivot, goes over base in X and Z)
local function put(m: Model, parent: Instance, label: string, base: Vector3, yaw: number, centred: boolean?): Model
	m:PivotTo(CFrame.new(base) * CFrame.Angles(0, yaw, 0))
	local cf, size = m:GetBoundingBox()
	local dx = if centred then base.X - cf.Position.X else 0
	local dz = if centred then base.Z - cf.Position.Z else 0
	m:PivotTo(m:GetPivot() + Vector3.new(dx, base.Y - (cf.Position.Y - size.Y / 2), dz))
	m.Name = label
	m.Parent = parent
	count(label)
	return m
end

local function bottom(p: BasePart): Vector3
	return p.Position - Vector3.new(0, p.Size.Y / 2, 0)
end

local function yawOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function glowPart(m: Model): BasePart?
	return m:FindFirstChild("Glow", true) :: BasePart?
end

-- Lamps: greybox <name>Post + <name>Head -> LampPost_A whose arm points at target; the head's lights and NightGlow move
-- to the kit lantern, an invisible pole keeps the collision.
local function lamps(districtName: string, prefix: string, aim: (Vector3) -> Vector3)
	local D = district(districtName)
	local out = dressFolder(districtName)
	for _, post in D:GetChildren() do
		local id = post.Name:match("^(" .. prefix .. "%d+)Post$")
		if not (id and post:IsA("BasePart")) then
			continue
		end
		local head = D:FindFirstChild(id .. "Head") :: BasePart?
		local base = bottom(post)
		local h = post.Size.Y + 1.6
		local scale = math.max(h / 12, 0.8)
		local dir = aim(base) - base
		dir = Vector3.new(dir.X, 0, dir.Z)
		local yaw = if dir.Magnitude > 0.01 then math.atan2(-dir.Z, dir.X) else 0
		local m = kit("LampPost_A", scale)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Iron" then
				d.Color = BRASS
			end
		end
		local glow = glowPart(m)
		if glow and head then
			glow.Material = Enum.Material.Glass
			glow.Color = LAMP_DAY
			glow:SetAttribute("GlowColor", head:GetAttribute("GlowColor"))
			CS:AddTag(glow, "NightGlow")
			for _, l in head:GetChildren() do
				if l:IsA("Light") then
					l.Parent = glow
				end
			end
		end
		put(m, out, id, base, yaw)
		-- after put(): a pole parented first would move with the model and land at twice its offset
		local pole = Instance.new("Part")
		pole.Name = "PoleCollider"
		pole.Anchored = true
		pole.Transparency = 1
		pole.CastShadow = false
		pole.CanTouch = false
		pole.Size = Vector3.new(0.9, 12 * scale, 0.9)
		pole.CFrame = CFrame.new(base + Vector3.new(0, 6 * scale, 0))
		pole.Parent = m
		post:Destroy()
		if head then
			head:Destroy()
		end
	end
end

local function towards(point: Vector3): (Vector3) -> Vector3
	return function(_: Vector3): Vector3
		return point
	end
end

-- the nearest point on the centre line of the closest road part
local roads: { BasePart } = {}
for _, name in { "SpawnRoad", "EastRoad", "WestRoad", "GateRoad", "YardRoad", "ArchwayRoad", "LibrarySpur" } do
	local r = district("LandscapingAndProps"):FindFirstChild(name)
	if r and r:IsA("BasePart") then
		table.insert(roads, r)
	end
end
local function roadCentre(base: Vector3): Vector3
	local best, bestD = base, math.huge
	for _, r in roads do
		local p = r.CFrame:PointToObjectSpace(base)
		local alongX = r.Size.X >= r.Size.Z
		local half = if alongX then r.Size.X / 2 else r.Size.Z / 2
		local along = if alongX then p.X else p.Z
		local lateral = math.abs(if alongX then p.Z else p.X)
		if math.abs(along) <= half + 4 and lateral < bestD then
			bestD = lateral
			local c = math.clamp(along, -half, half)
			best = r.CFrame:PointToWorldSpace(if alongX then Vector3.new(c, 0, 0) else Vector3.new(0, 0, c))
		end
	end
	return best
end

-- 1. Lamps -------------------------------------------------------------------------------------------------------------

local spawnCentre = Vector3.zero
local spawns = 0
for _, s in district("SpawnTerrace"):GetChildren() do
	if s:IsA("SpawnLocation") then
		spawnCentre += s.Position
		spawns += 1
	end
end
spawnCentre /= math.max(spawns, 1)

lamps("CentralAltar", "PlazaLamp", towards(Vector3.zero))
lamps("SpawnTerrace", "TerraceLamp", towards(spawnCentre))
lamps("LandscapingAndProps", "RoadLamp", roadCentre)
task.wait()

-- 2. Trees: trunk + ball canopy -> oak or pine about 20-26 studs tall; the trunk stays as the invisible collider ------

do
	local L = district("LandscapingAndProps")
	local out = dressFolder("LandscapingAndProps")
	local kinds = { "Oak_A", "Oak_B", "Oak_C", "Oak_A", "Oak_B", "Pine_A" }
	for i = 1, 40 do
		local trunk = L:FindFirstChild("TreeTrunk" .. i) :: BasePart?
		if not trunk then
			continue
		end
		local canopy = L:FindFirstChild("TreeCanopy" .. i)
		local name = kinds[(i - 1) % #kinds + 1]
		local m = kit(name, fitHeight(name, rng:NextNumber(20, 26)))
		put(m, out, "Tree" .. i, bottom(trunk), rng:NextNumber(0, 2 * math.pi))
		hide(trunk)
		if canopy then
			canopy:Destroy()
		end
	end
end

-- 3. Terrace benches: slab -> Bench_A on the same spot and heading; the slab stays as the seat collider -------------------

do
	local T = district("SpawnTerrace")
	local out = dressFolder("SpawnTerrace")
	for i = 1, 8 do
		local seat = T:FindFirstChild("Bench" .. i) :: BasePart?
		if seat then
			put(kit("Bench_A", 0.9), out, "Bench" .. i, bottom(seat), yawOf(seat.CFrame))
			hide(seat)
		end
	end
end
task.wait()

-- 4. Forge: anvil on its dais, quench barrel, weapon racks, Finest plinths --------------------------------------------

do
	local F = district("ForgeAndMarket")
	local out = dressFolder("ForgeAndMarket")
	local top = find(F, "AnvilTop")
	local base = find(F, "AnvilBase")
	put(
		kit("Anvil_A", fitHeight("Anvil_A", top.Position.Y + top.Size.Y / 2 - bottom(base).Y)),
		out,
		"Anvil",
		bottom(base),
		yawOf(top.CFrame)
	)
	hide(top)
	hide(base)

	local barrel = find(F, "QuenchBarrel")
	put(kit("QuenchBarrel_A", fitHeight("QuenchBarrel_A", barrel.Size.Y)), out, "QuenchBarrel", bottom(barrel), 0)
	hide(barrel)
	hide(find(F, "QuenchWater"))

	for i = 1, 3 do
		local plinth = F:FindFirstChild("Plinth" .. i) :: BasePart?
		local pb = F:FindFirstChild("PlinthBase" .. i) :: BasePart?
		if plinth and pb then
			local h = plinth.Position.Y + plinth.Size.Y / 2 - bottom(pb).Y
			put(kit("Plinth_A", fitHeight("Plinth_A", h)), out, "Plinth" .. i, bottom(pb), yawOf(plinth.CFrame))
			hide(plinth)
			hide(pb)
		end
	end

	for _, rack in F:GetDescendants() do
		if rack:IsA("BasePart") and rack.Name == "WeaponRack" then
			put(kit("WeaponRack_A", rack.Size.X / 6.4), out, "WeaponRack", bottom(rack), yawOf(rack.CFrame))
			hide(rack)
		end
	end
end
task.wait()

-- 5. Training yard: hay bales, trough, brazier, lightning rod, weapon rack -------------------------------------------

do
	local Y = district("TrainingGround")
	local out = dressFolder("TrainingGround")
	for i = 1, 8 do
		local bale = Y:FindFirstChild("HayBale" .. i) :: BasePart?
		if bale then
			put(kit("HayBale_A", 1), out, "HayBale" .. i, bottom(bale), yawOf(bale.CFrame) + rng:NextNumber(-0.3, 0.3))
			bale:Destroy()
		end
	end

	local trough = find(Y, "Trough")
	local long = trough.Size.X > trough.Size.Z
	put(
		kit("Trough_A", trough.Size.Y / 2),
		out,
		"Trough",
		bottom(trough),
		yawOf(trough.CFrame) + (if long then math.pi / 2 else 0)
	)
	hide(trough)
	hide(find(Y, "TroughWater"))

	local stand = find(Y, "BrazierStand")
	local bowl = find(Y, "BrazierBowl")
	local brazier = put(kit("Brazier_A", 0.8), out, "Brazier", bottom(stand), 0)
	local glow = glowPart(brazier)
	if glow then
		bowl.CFrame = glow.CFrame -- its Fire and light now burn in the kit bowl
	end
	hide(stand)
	hide(bowl)

	local mast = find(Y, "RodMast")
	local tip = find(Y, "Tip")
	put(
		kit("LightningRod_A", fitHeight("LightningRod_A", tip.Position.Y + tip.Size.Y / 2 - bottom(mast).Y)),
		out,
		"LightningRod",
		bottom(mast),
		0
	)
	hide(mast)
	hide(tip)

	for _, rack in Y:GetDescendants() do
		if rack:IsA("BasePart") and rack.Name == "WeaponRack" then
			put(kit("WeaponRack_A", rack.Size.X / 6.4), out, "WeaponRack", bottom(rack), yawOf(rack.CFrame))
			hide(rack)
		end
	end
end
task.wait()

-- 6. Well and Ledger statues --------------------------------------------------------------------------------------------

do
	local L = district("LandscapingAndProps")
	local well = find(L, "Well")
	put(kit("Well_A", 0.7), dressFolder("LandscapingAndProps"), "Well", bottom(well), yawOf(well.CFrame))
	hide(well)
	for _, d in L:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "WellPost" or d.Name == "WellRoof" or d.Name == "WellWater") then
			d:Destroy()
		end
	end

	local G = district("GuildHall")
	local out = dressFolder("GuildHall")
	for i = 1, 8 do
		local fig = G:FindFirstChild("LedgerFigure" .. i) :: BasePart?
		local pl = G:FindFirstChild("LedgerPlinth" .. i) :: BasePart?
		if fig and pl then
			local h = fig.Position.Y + fig.Size.Y / 2 - bottom(pl).Y
			put(kit("Statue_A", fitHeight("Statue_A", h)), out, "LedgerStatue" .. i, bottom(pl), yawOf(fig.CFrame))
			hide(fig)
			hide(pl)
		end
	end
end

-- 7. Buildings: kit shells over the greybox blocks. Inn and hall blocks stay as invisible colliders inside the kit
-- house; the forge opens into a pavilion round its furnace, so its walls stop colliding. Kit windows (Glow) are glass
-- by day and lit at night like the lamps.

local WINDOW_NIGHT = Color3.fromRGB(255, 190, 110)

local function windows(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Glow" then
			d.Material = Enum.Material.Glass
			d.Color = LAMP_DAY
			d:SetAttribute("GlowColor", WINDOW_NIGHT)
			CS:AddTag(d, "NightGlow")
		end
	end
end

-- hide every part in folder whose name matches one of the patterns (solid: it keeps its collision); returns their box
local function shell(folder: Instance, patterns: { string }, solid: boolean): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in folder:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		for _, pat in patterns do
			if d.Name:match(pat) then
				local half = d.CFrame:VectorToWorldSpace(d.Size / 2)
				local ext = Vector3.new(math.abs(half.X), math.abs(half.Y), math.abs(half.Z))
				lo = lo:Min(d.Position - ext)
				hi = hi:Max(d.Position + ext)
				hide(d)
				CS:RemoveTag(d, "NightGlow") -- the kit's own windows glow instead
				if not solid then
					d.CanCollide = false
					d.CanQuery = false
				end
				break
			end
		end
	end
	assert(lo.X < hi.X, "no shell parts for " .. table.concat(patterns, ","))
	return lo, hi
end

-- a kit piece that covers the footprint lo..hi in X and Z, standing on y = lo.Y
local function coverShell(name: string, lo: Vector3, hi: Vector3, parent: Instance, label: string): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local s = source:GetExtentsSize()
	local m = kit(name, math.max((hi.X - lo.X) / s.X, (hi.Z - lo.Z) / s.Z))
	windows(m)
	return put(m, parent, label, Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2), 0, true)
end

do
	local I = district("InnAndCafe")
	local lo, hi = shell(I, { "^InnGround$", "^InnUpper$", "^InnRoof$", "^Window[ES]$" }, true)
	coverShell("House_D", lo, hi, dressFolder("InnAndCafe"), "Inn")

	local G = district("GuildHall")
	local out = dressFolder("GuildHall")
	lo, hi = shell(G, { "^HallGround$", "^HallUpper$", "^HallRoof$" }, true)
	local hall = coverShell("House_C", lo, hi, out, "Hall")
	-- the greybox porch stays (it is the hall's door from the plaza); dress it in the hall's own roof and stone
	local roof, stone = hall:FindFirstChild("Roof", true), hall:FindFirstChild("Stone", true)
	for _, d in G:GetChildren() do
		local match = if d.Name == "PorchRoof" then roof elseif d.Name:match("^PorchColumn%d$") then stone else nil
		if d:IsA("BasePart") and match and match:IsA("BasePart") then
			d.Material = match.Material
			d.Color = match.Color
		end
	end
	local shaft = find(G, "TowerShaft")
	lo, hi = shell(G, { "^TowerShaft$", "^BelfryPost$", "^BelfryRoof$", "^TowerBell$", "^ClockFace$" }, true)
	local bell = kit("Tower_A", fitHeight("Tower_A", hi.Y - lo.Y))
	windows(bell)
	put(bell, out, "BellTower", Vector3.new(shaft.Position.X, lo.Y, shaft.Position.Z), 0, true)
	local libTower = find(G, "LibraryTower")
	lo, hi = shell(G, { "^LibraryTower$", "^LibraryWindow$" }, true)
	local lib = kit("Tower_A", fitHeight("Tower_A", hi.Y - lo.Y))
	windows(lib)
	put(lib, out, "LibraryTower", bottom(libTower), 0, true)

	local F = district("ForgeAndMarket")
	local fo = dressFolder("ForgeAndMarket")
	lo, hi = shell(F, { "^ForgeWall", "^ForgeUpper$", "^ForgeRoof$", "^ForgeLintel$" }, false)
	coverShell("ForgePavilion_A", lo, hi, fo, "ForgePavilion")
	local chimney = find(F, "Chimney")
	hide(chimney)
	put(kit("Hearth_A", fitHeight("Hearth_A", chimney.Size.Y)), fo, "Hearth", bottom(chimney), 0, true)
end
task.wait()
-- 8. Archway relief, arch braziers, flowers, market clutter, vault shelf -------------------------------------------

local function slab(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	material: Enum.Material,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Material = material
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	count(name)
	return p
end

-- the terrain height under pos (the hub floor is terrain)
local function ground(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
	assert(hit, "no terrain under " .. tostring(pos))
	return hit.Position
end

-- clutter a player can bump into (kit() makes everything walk-through)
local function solid(m: Model): Model
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = true
			d.CanQuery = true
		end
	end
	return m
end

do
	local L = district("LandscapingAndProps")
	local out = dressFolder("LandscapingAndProps")
	local top = find(L, "ArchTop")
	local stone = top.Color
	local z = top.Position.Z
	local depth = top.Size.Z
	for _, pier in L:GetChildren() do
		if not (pier:IsA("BasePart") and pier.Name == "ArchPier") then
			continue
		end
		local x, base, h = pier.Position.X, bottom(pier).Y, pier.Size.Y
		local inner = -math.sign(x) -- toward the opening
		slab(
			out,
			"ArchPlinth",
			Vector3.new(pier.Size.X + 2, 3, depth + 2),
			CFrame.new(x, base + 1.5, z),
			Enum.Material.Limestone,
			stone
		)
		slab(
			out,
			"ArchCapital",
			Vector3.new(pier.Size.X + 2, 1.5, depth + 2),
			CFrame.new(x, base + h - 2.75, z),
			Enum.Material.Limestone,
			stone
		)
		for _, side in { -1, 1 } do
			local rune = slab(
				out,
				"ArchRune",
				Vector3.new(0.6, h - 10, 0.3),
				CFrame.new(x, base + h / 2, z + side * (depth / 2 + 0.15)),
				Enum.Material.Metal,
				GOLD
			)
			rune:SetAttribute("GlowColor", Color3.fromRGB(255, 205, 120))
			CS:AddTag(rune, "NightGlow")
		end
		-- a wedge in the opening's top corner: the right angle sits against the pier and the lintel
		local w = Instance.new("WedgePart")
		w.Name = "ArchChamfer"
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.Material = Enum.Material.Limestone
		w.Color = stone
		w.Size = Vector3.new(depth, 4, 4)
		local edgeX = x + inner * pier.Size.X / 2
		w.CFrame = CFrame.fromMatrix(
			Vector3.new(edgeX + inner * 2, bottom(top).Y - 2, z),
			Vector3.new(0, 0, -inner),
			Vector3.new(0, -1, 0)
		)
		w.Parent = out
		count("ArchChamfer")
	end
	local topY = top.Position.Y + top.Size.Y / 2
	slab(
		out,
		"ArchCornice",
		Vector3.new(top.Size.X + 4, 1.5, depth + 2),
		CFrame.new(top.Position.X, topY + 0.75, z),
		Enum.Material.Limestone,
		stone
	)
	local key = slab(
		out,
		"ArchKeystone",
		Vector3.new(4, 5, depth + 1),
		CFrame.new(top.Position.X, bottom(top).Y + 0.5, z),
		Enum.Material.Limestone,
		stone
	)
	for _, side in { -1, 1 } do
		local r = slab(
			out,
			"ArchKeyRune",
			Vector3.new(1.8, 1.8, 0.2),
			key.CFrame * CFrame.new(0, 0, side * (key.Size.Z / 2 + 0.1)) * CFrame.Angles(0, 0, math.pi / 4),
			Enum.Material.Neon,
			Color3.fromRGB(255, 225, 150)
		)
		r.CastShadow = false
	end

	-- the two arch braziers: same swap as the yard's, each bowl goes to the kit bowl of its own stand
	local bowls = {}
	for _, d in L:GetChildren() do
		if d:IsA("BasePart") and d.Name == "ArchBrazierBowl" then
			table.insert(bowls, d)
		end
	end
	for _, stand in L:GetChildren() do
		if not (stand:IsA("BasePart") and stand.Name == "ArchBrazierStand") then
			continue
		end
		local bowl: BasePart? = nil
		for _, b in bowls do
			if not bowl or (b.Position - stand.Position).Magnitude < (bowl.Position - stand.Position).Magnitude then
				bowl = b
			end
		end
		assert(bowl, "no ArchBrazierBowl")
		local brazier = put(kit("Brazier_A", 0.8), out, "ArchBrazier", bottom(stand), 0)
		local glow = glowPart(brazier)
		if glow then
			bowl.CFrame = glow.CFrame
		end
		hide(stand)
		hide(bowl)
	end

	-- flowers in the terrace planters and the yard's beds
	local T = district("SpawnTerrace")
	local tOut = dressFolder("SpawnTerrace")
	for i = 1, 3 do
		local soil = find(T, "PlanterTop" .. i)
		local at = soil.Position + Vector3.new(0, soil.Size.Y / 2, 0)
		put(kit("Flowers_A", 0.8), tOut, "PlanterFlowers", at, rng:NextNumber(0, 2 * math.pi), true)
	end
	for i = 1, 4 do
		local bed = find(L, "FlowerBed" .. i)
		local long = if bed.Size.X > bed.Size.Z then Vector3.xAxis else Vector3.zAxis
		for j, side in { -1, 1 } do
			local at = bed.Position + Vector3.new(0, bed.Size.Y / 2, 0) + long * side * 1.5
			local name = if (i + j) % 3 == 0 then "Flowers_Glow" else "Flowers_A"
			put(kit(name, 0.7), out, "BedFlowers", at, rng:NextNumber(0, 2 * math.pi), true)
		end
	end
end
task.wait()

do
	-- market clutter on each row's outer end, behind the counter line so the road stays clear
	local F = district("ForgeAndMarket")
	local out = dressFolder("ForgeAndMarket")
	local xs = {}
	for _, c in F:GetDescendants() do
		if c:IsA("BasePart") and CS:HasTag(c, "MarketStall") then
			table.insert(xs, c.Position.X)
		end
	end
	local mid = 0
	for _, x in xs do
		mid += x / #xs
	end
	for _, c in F:GetDescendants() do
		if not (c:IsA("BasePart") and CS:HasTag(c, "MarketStall")) then
			continue
		end
		local west = c.Position.X < mid
		local piece = if west then "Crates_A" else "Barrels_A"
		local at = ground(c.Position - c.CFrame.LookVector * 1 + Vector3.xAxis * (if west then -10.5 else 10.5))
		put(solid(kit(piece, 0.6)), out, "StallClutter", at, yawOf(c.CFrame) + rng:NextNumber(-0.2, 0.2), true)
	end

	-- the vault shelf by the cafe: dark wood with gold-capped boxes instead of black metal
	local I = district("InnAndCafe")
	local shelf = find(I, "VaultShelves")
	shelf.Material = Enum.Material.WoodPlanks
	shelf.Color = Color3.fromRGB(105, 70, 45)
	for i = 0, 5 do
		local box = I:FindFirstChild("VaultBox" .. i)
		if box and box:IsA("BasePart") then
			box.Material = Enum.Material.Metal
			box.Color = if i % 2 == 0 then GOLD else Color3.fromRGB(150, 110, 70)
		end
	end
end
task.wait()

-- 8b. Event Bulletin gables and notices, mailbox, Bloodline crystals, bushes along the inner wall foot ---------------

do
	local L = district("LandscapingAndProps")
	local out = dressFolder("LandscapingAndProps")
	local hallRoof = district("GuildHall"):FindFirstChild("Roof", true) :: BasePart?
	assert(hallRoof, "no dressed hall roof")
	local PAPER = Color3.fromRGB(236, 224, 196)

	-- the flat roof slabs become a tiled gable; each panel gets paper notices on both faces
	for _, p in L:GetChildren() do
		if p:IsA("BasePart") and p.Name == "BulletinRoof" then
			p:Destroy()
		end
	end
	for _, panel in L:GetChildren() do
		if not (panel:IsA("BasePart") and panel.Name:match("^BulletinPanel%d$")) then
			continue
		end
		local ridge = CFrame.new(panel.Position.X, panel.Position.Y + panel.Size.Y / 2 + 2.6, panel.Position.Z)
			* panel.CFrame.Rotation
		local tilt, w = math.rad(35), 2.2
		for _, side in { 1, -1 } do
			local cf = ridge
				* CFrame.new(0, -math.sin(tilt) * w / 2, side * math.cos(tilt) * w / 2)
				* CFrame.Angles(side * tilt, 0, 0)
			local s = slab(
				out,
				"BulletinGable",
				Vector3.new(panel.Size.X + 1.4, 0.35, w),
				cf,
				hallRoof.Material,
				hallRoof.Color
			)
			s.MaterialVariant = hallRoof.MaterialVariant
		end
		for _, face in { 1, -1 } do
			for i, spec in
				{ { -1.6, 1.3, 1.6, 2.0 }, { 0.6, 1.7, 1.4, 1.4 }, { 1.7, -0.6, 1.8, 1.3 }, { -0.7, -1.5, 1.5, 1.6 } }
			do
				local cf = panel.CFrame
					* CFrame.new(spec[1], spec[2], face * (panel.Size.Z / 2 + 0.03))
					* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-7, 7)))
				slab(out, "Notice", Vector3.new(spec[3], spec[4], 0.05), cf, Enum.Material.SmoothPlastic, PAPER)
				if i == 2 then
					slab(
						out,
						"NoticeSeal",
						Vector3.new(0.4, 0.4, 0.08),
						cf * CFrame.new(0, -spec[4] / 2 + 0.35, face * 0.04),
						Enum.Material.SmoothPlastic,
						Color3.fromRGB(150, 40, 35)
					)
				end
			end
		end
	end

	-- the mailbox: a painted wooden post box with a tiled cap and a brass slot on the street side
	local I = district("InnAndCafe")
	local box = I:FindFirstChild("Mailbox") :: BasePart?
	if box then
		box.Material = Enum.Material.Wood
		box.Color = Color3.fromRGB(120, 42, 36)
		local top = box.CFrame * CFrame.new(0, box.Size.Y / 2 + 0.25, 0)
		local cap = slab(
			dressFolder("InnAndCafe"),
			"MailboxCap",
			Vector3.new(box.Size.X + 0.6, 0.5, box.Size.Z + 0.6),
			top,
			hallRoof.Material,
			hallRoof.Color
		)
		cap.MaterialVariant = hallRoof.MaterialVariant
		slab(
			dressFolder("InnAndCafe"),
			"MailboxSlot",
			Vector3.new(1.2, 0.2, 0.06),
			box.CFrame * CFrame.new(0, box.Size.Y / 2 - 0.9, box.Size.Z / 2 + 0.03),
			Enum.Material.Metal,
			GOLD
		)
	end

	-- Bloodline crystals: the neon box stays as an invisible collider; in its place stands a cluster in the
	-- bloodline's colour: a tall glass shard with a lit core and two short shards beside it, each with a pointed tip
	local function shard(cf: CFrame, width: number, height: number, color: Color3, label: string)
		local s = slab(out, label, Vector3.new(width, height, width), cf, Enum.Material.Glass, color)
		s.Transparency = 0.35
		for _, side in { 1, -1 } do
			-- a WedgePart is full height at its +Z face: turn each half so that face meets the other at the ridge
			local wedge = Instance.new("WedgePart")
			wedge.Name = "CrystalTip"
			wedge.Anchored = true
			wedge.CanCollide = false
			wedge.CanQuery = false
			wedge.CanTouch = false
			wedge.Material = Enum.Material.Glass
			wedge.Color = color
			wedge.Transparency = 0.35
			wedge.Size = Vector3.new(width, width * 0.8, width / 2)
			wedge.CFrame = cf
				* CFrame.new(0, height / 2 + width * 0.4, side * width / 4)
				* CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
			wedge.Parent = out
			count("CrystalTip")
		end
	end
	for _, c in L:GetChildren() do
		if not (c:IsA("BasePart") and c.Name:match("^BloodlineCrystal%d$")) then
			continue
		end
		local color = c.Color
		hide(c)
		local base = CFrame.new(bottom(c)) * CFrame.Angles(0, math.rad(45) + rng:NextNumber(-0.3, 0.3), 0)
		local h = c.Size.Y - 1.6
		shard(base * CFrame.new(0, h / 2, 0), 1.5, h, color, "CrystalShard")
		local inner = slab(
			out,
			"CrystalCore",
			Vector3.new(0.55, h - 0.6, 0.55),
			base * CFrame.new(0, h / 2, 0),
			Enum.Material.Neon,
			color
		)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 9
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = inner
		for i, side in { 1, -1 } do
			local sh = h * (if i == 1 then 0.5 else 0.35)
			shard(
				base * CFrame.new(side * 1.05, sh / 2 - 0.2, side * 0.5) * CFrame.Angles(0, 0, math.rad(-12 * side)),
				0.85,
				sh,
				color,
				"CrystalSatellite"
			)
		end
	end

	-- Bushes along the inner foot of the walls: every ~12 studs on grass, never on a road, a building, a stair or a
	-- dressed piece
	local G = district("FortifiedGates")
	local taken: { { lo: Vector3, hi: Vector3 } } = {}
	for _, d in hub:GetDescendants() do
		local asset = d:IsA("Model") and d:GetAttribute("KitAsset")
		if typeof(asset) == "string" and d:IsA("Model") then
			local cf, size = d:GetBoundingBox()
			if asset:match("^Oak") or asset:match("^Pine") then
				-- a bush may grow under the canopy, not on the trunk
				local trunk = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
				table.insert(taken, { lo = trunk - Vector3.new(2, 0, 2), hi = trunk + Vector3.new(2, size.Y, 2) })
			else
				table.insert(taken, { lo = cf.Position - size / 2, hi = cf.Position + size / 2 })
			end
		end
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { workspace.Terrain }
	local GRASS = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local bushes = { "Bush_A", "Bush_B", "Bush_C" }
	local centre = Vector3.new(0, 0, 20)
	for _, w in G:GetChildren() do
		if not (w:IsA("BasePart") and w.Name == "Wall") then
			continue
		end
		local along = if w.Size.X > w.Size.Z then Vector3.xAxis else Vector3.zAxis
		local across = if along == Vector3.xAxis then Vector3.zAxis else Vector3.xAxis
		local inward = if (centre - w.Position):Dot(across) > 0 then across else -across
		local length = math.max(w.Size.X, w.Size.Z)
		local thick = math.min(w.Size.X, w.Size.Z)
		for t = -length / 2 + 6, length / 2 - 6, 12 do
			local p = w.Position + along * (t + rng:NextNumber(-2, 2)) + inward * (thick / 2 + 3.5)
			local hit = workspace:Raycast(Vector3.new(p.X, 80, p.Z), Vector3.new(0, -120, 0), params)
			if not (hit and GRASS[hit.Material]) then
				continue
			end
			local at = hit.Position
			local probe = CFrame.new(at + Vector3.new(0, 3.5, 0))
			if #workspace:GetPartBoundsInBox(probe, Vector3.new(6.5, 5, 6.5), overlap) > 0 then
				continue
			end
			local clear = true
			for _, b in taken do
				if
					at.X + 4 > b.lo.X
					and at.X - 4 < b.hi.X
					and at.Z + 4 > b.lo.Z
					and at.Z - 4 < b.hi.Z
					and at.Y + 5 > b.lo.Y
				then
					clear = false
					break
				end
			end
			if clear then
				local m = kit(bushes[rng:NextInteger(1, 3)], rng:NextNumber(0.85, 1.15))
				put(m, out, "WallBush", at, rng:NextNumber(0, 2 * math.pi), true)
			end
		end
	end
end
task.wait()

-- 8c. Ambient loops (Soundscape): water at the basins and cascades, fire at the hearth and braziers, the market
-- murmur, birds in every other tree. Tags go on parts that stay (hidden greybox parts are fine).

do
	local function ambient(p: BasePart, loop: string, range: number?)
		CS:AddTag(p, "AmbientLoop")
		p:SetAttribute("Loop", loop)
		p:SetAttribute("Range", range)
		count("Ambient" .. loop)
	end
	for _, d in hub:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local parent = d.Parent and d.Parent.Name
		if d.Name == "Water" and parent == "Basin" then
			ambient(d, "FountainLoop")
			if d.Parent and d.Parent.Parent and d.Parent.Parent.Name == "CentralAltar" then
				-- a low bubbling jet, so the plaza pools sound like the fountains they now look like
				local at = Instance.new("Attachment")
				at.Name = "Jet"
				at.Position = Vector3.new(0, d.Size.Y / 2, 0)
				at.Parent = d
				local jet = Instance.new("ParticleEmitter")
				jet.Name = "Jet"
				jet.Texture = "rbxasset://textures/particles/smoke_main.dds"
				jet.Color = ColorSequence.new(Color3.fromRGB(225, 245, 255), Color3.fromRGB(170, 215, 240))
				jet.LightEmission = 0.25
				jet.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.15),
					NumberSequenceKeypoint.new(0.7, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				})
				jet.Size = NumberSequence.new(0.5, 0.9)
				jet.Lifetime = NumberRange.new(0.7, 0.9)
				jet.Rate = 80
				jet.Speed = NumberRange.new(15, 17)
				jet.SpreadAngle = Vector2.new(6, 6)
				jet.Acceleration = Vector3.new(0, -40, 0)
				jet.EmissionDirection = Enum.NormalId.Top
				jet.Parent = at
				count("PoolJet")
			end
		elseif d.Name == "LowerWater" then
			ambient(d, "FountainLoop", 60)
		elseif d.Name == "Fire" and parent == "CampfireRing" then
			ambient(d, "FireLoop", 25)
		elseif d.Name == "BrazierBowl" or d.Name == "ArchBrazierBowl" then
			ambient(d, "FireLoop", 18)
		elseif d.Name == "Counter" and parent == "Stall_Provisioner" then
			ambient(d, "CrowdLoop")
		end
	end
	ambient(find(district("ForgeAndMarket"), "Chimney"), "FireLoop")
	local L = district("LandscapingAndProps")
	for i = 1, 40, 2 do
		local trunk = L:FindFirstChild("TreeTrunk" .. i)
		if trunk and trunk:IsA("BasePart") then
			ambient(trunk, "BirdsLoop")
		end
	end
end

-- 9. Wall towers: each greybox RoundTower -> Tower_A as wide as it, sunk 4 studs so the outer face meets the lower
-- ground outside the wall; the cylinder stays as the invisible collider, its merlons go inside the kit roof ------------

do
	local W = district("FortifiedGates")
	local out = dressFolder("FortifiedGates")
	local towerWidth = (KIT:FindFirstChild("Tower_A") :: Model):GetExtentsSize().X
	local n = 0
	for _, t in W:GetChildren() do
		if t:IsA("BasePart") and t.Name == "RoundTower" then
			n += 1
			local m = kit("Tower_A", t.Size.Y / towerWidth)
			windows(m)
			put(m, out, "WallTower" .. n, Vector3.new(t.Position.X, -2, t.Position.Z), 0, true)
			hide(t)
		elseif t:IsA("BasePart") and t.Name == "TowerMerlon" then
			hide(t)
		end
	end
	assert(n == 8, "want 8 RoundTowers, found " .. n)
end
task.wait()

-- 10. The Book's covers: a gold plate and rune on the outside face, so it reads as a book from the north and east -------

do
	local A = district("CentralAltar")
	local book = A:FindFirstChild("OpenBook", true)
	assert(book, "no OpenBook")
	local page = book:FindFirstChild("BookPage", true) :: BasePart?
	for _, cover in book:GetChildren() do
		if not (cover:IsA("BasePart") and cover.Name == "BookCover") then
			continue
		end
		local up = cover.CFrame.UpVector
		local away = if page and (page.Position - cover.Position):Dot(up) > 0 then -1 else 1
		local function plate(
			name: string,
			size: Vector3,
			material: Enum.Material,
			color: Color3,
			lift: number,
			turn: number
		)
			local p = Instance.new("Part")
			p.Name = name
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = material
			p.Color = color
			p.Size = size
			p.CFrame = cover.CFrame * CFrame.new(0, away * (cover.Size.Y / 2 + lift), 0) * CFrame.Angles(0, turn, 0)
			p.Parent = book
			count(name)
		end
		plate(
			"CoverPlate",
			Vector3.new(cover.Size.X * 0.7, 0.12, cover.Size.Z * 0.7),
			Enum.Material.Metal,
			GOLD,
			0.06,
			0
		)
		local r = math.min(cover.Size.X, cover.Size.Z) * 0.28
		plate(
			"CoverRune",
			Vector3.new(r, 0.12, r),
			Enum.Material.Neon,
			Color3.fromRGB(255, 225, 150),
			0.12,
			math.pi / 4
		)
	end
end

-- collapse numbered labels into one count each
local merged: { [string]: number } = {}
for k, v in counts do
	local base = k:gsub("%d+$", "")
	merged[base] = (merged[base] or 0) + v
end
local summary = {}
for k, v in merged do
	table.insert(summary, k .. "=" .. v)
end
table.sort(summary)
return "dressed: " .. table.concat(summary, " ")

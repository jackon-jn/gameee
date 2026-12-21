--!strict
-- Vista hook (2026-12-17, docs/MVP-SPEC.md "Vista hook, movement, combat HUD and world era"): the first waystone
-- Meadowgate on the meadow below the spawn terrace, a gully under a stone viaduct that leads to the Cathedral Ruins,
-- Crystal Falls at the gully's head with the Wind Slash shrine on a ledge behind the water, two rift silhouettes in
-- the eastern mist, and the tagged markers (guidance pages, windstream, story zone, landmarks, anchors, spawns).
-- Run through Studio MCP execute_luau in Edit. Each section sets its name as an attribute on Map.OpenWorld.VistaHook
-- and is skipped once set. Foliage moved out of the way goes to ServerStorage.GreyboxBackup.VistaHook.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local RUN = { "Clear", "Stone", "Gully", "Viaduct", "Cathedral", "Falls", "Rifts", "Markers", "Pads", "Leap", "Lane" }

local map: any = (workspace :: any).Map
local ow: any = map.OpenWorld
assert(ow:GetAttribute("Owner") == "jackon-jn", "OpenWorld is not ours to change")
assert(map.SpawnHub:GetAttribute("Owner") == "jackon-jn", "SpawnHub is not ours to change")
local KIT = SS:WaitForChild("GameeeKit")
local terrain = workspace.Terrain

local function folder(name: string, parent: Instance): Instance
	local f = parent:FindFirstChild(name)
	if f then
		return f
	end
	local new = Instance.new("Folder")
	new.Name = name
	new.Parent = parent
	return new
end
local root = folder("VistaHook", ow)
local backup = folder("VistaHook", folder("GreyboxBackup", SS))

-- Geometry. Bearing b points along (sin b, 0, -cos b); north is -Z.
local PAD = Vector3.new(30, 0, 51) -- the south-south-east spawn pad
local W = Vector3.new(470, 0, 480) -- Meadowgate; WorldLayout.WAYSTONES has the same (x, z)
local ROUTE = Vector3.new(W.X - PAD.X, 0, W.Z - PAD.Z).Unit
local ROUTE_LEN = (Vector3.new(W.X, 0, W.Z) - PAD).Magnitude
local EDGE_T = 258 -- studs along the route where the terrace ends (its retaining wall runs north-south at x 224.5)
local STREAM_LEN = 140
local D = Vector3.new(math.sin(math.rad(130)), 0, -math.cos(math.rad(130))) -- viaduct and nave axis
local A = W + D * 27 -- viaduct start: its ramp ends clear of the stone's rune circle (radius 6)
local SCALE = 1.15
local SPAN = 120.9 * SCALE -- one Bridge_A
local DECK = 14
local K = Vector3.new(861, 0, 809) -- nave centre
local FLOOR = 13 -- Slate filled to 13 under Air from 13 renders at 14.0, level with the viaduct deck
local NAVE = CFrame.lookAt(Vector3.new(K.X, FLOOR, K.Z), Vector3.new(K.X, FLOOR, K.Z) + D) -- -Z runs to the apse
local GULLY = {
	Vector2.new(395, 640), -- plunge pool under the falls
	Vector2.new(470, 625),
	Vector2.new(540, 600),
	Vector2.new(590, 568), -- under the viaduct
	Vector2.new(604, 505),
	Vector2.new(596, 430), -- rises back to the meadow
}
local GULLY_R, POOL_R, CARVE_Y = 24, 32, 6 -- ball radius and centre height: floor at CARVE_Y - radius
local WATER_TOP = -12
local FALLS_X, CLIFF_Z = 400, 690
local GOLD = Color3.fromRGB(255, 205, 90)
local CRYSTAL: Color3 = (require :: any)((game:GetService("ReplicatedStorage") :: any).Shared.GlowConfig:Clone()).RIFT_CRYSTAL
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { terrain }
local function ground(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 1200, z), Vector3.new(0, -1600, 0), terrainOnly)
	return if hit then hit.Position.Y else 0
end
-- terrain or a visible solid part, whichever is higher below fromY (under roofs and awnings for NPC spots)
local function top(x: number, z: number, fromY: number?): number
	local params = RaycastParams.new()
	local skip: { Instance } = { root }
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(Vector3.new(x, fromY or 1200, z), Vector3.new(0, -1600, 0), params)
		if not hit then
			return 0
		end
		local p = hit.Instance :: BasePart
		if p:IsA("Terrain") or (p.CanCollide and p.Transparency < 1) then
			return hit.Position.Y
		end
		table.insert(skip, p) -- zones, foliage, glass: not something to stand on
	end
	return ground(x, z)
end

local function part(props: { [string]: any }, parent: Instance, class: string?): BasePart
	local p = Instance.new((class or "Part") :: any) :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function emitter(props: { [string]: any }, parent: Instance)
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
end

local function model(name: string, parent: Instance, slim: boolean): Model
	local m = Instance.new("Model")
	m.Name = name
	if slim then
		m.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM -- static scenery: a cheap stand-in once streamed out
	end
	m.Parent = parent
	return m
end

local function kit(name: string, scale: number, cf: CFrame, parent: Instance): Model
	local m = (KIT:WaitForChild(name) :: Model):Clone()
	m:SetAttribute("KitAsset", name)
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanTouch = false
			if math.max(p.Size.X, p.Size.Y, p.Size.Z) < 4 then
				p.CastShadow = false
			end
		end
	end
	m.Parent = parent
	return m
end

local function marker(tag: string, name: string, cf: CFrame, size: Vector3, attrs: { [string]: any }, parent: Instance)
	local p = part({ Name = name, Size = size, CFrame = cf, Transparency = 1 }, parent)
	for k, v in attrs do
		p:SetAttribute(k, v)
	end
	CS:AddTag(p, tag)
	return p
end

local function segDist(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude
end

-- Where something is built or carved: foliage standing there moves to the backup.
-- pad is half the item's footprint, so a wide canopy over the gully or the deck counts too.
local function inBuild(pos: Vector3, pad: number): boolean
	local p = Vector2.new(pos.X, pos.Z)
	for i = 1, #GULLY - 1 do
		if segDist(p, GULLY[i], GULLY[i + 1]) < GULLY_R + 10 + pad then
			return true
		end
	end
	if (p - GULLY[1]).Magnitude < POOL_R + 10 + pad then
		return true
	end
	local flat = Vector3.new(pos.X - A.X, 0, pos.Z - A.Z)
	local along = flat:Dot(D)
	if along > -30 and along < 3 * SPAN + 5 and (flat - D * along).Magnitude < 18 + pad then
		return true
	end
	local l = NAVE:PointToObjectSpace(Vector3.new(pos.X, FLOOR, pos.Z))
	if math.abs(l.X) < 58 and l.Z > -90 and l.Z < 80 then
		return true
	end
	if pos.X > 280 and pos.X < 520 and pos.Z > 640 and pos.Z < 750 then -- the falls and its flanking cliffs
		return true
	end
	return (p - Vector2.new(W.X, W.Z)).Magnitude < 26
end

local sections: { [string]: () -> string } = {}

function sections.Clear(): string
	local out = folder("Foliage", backup)
	local moved: { string } = {}
	local function check(item: Instance, from: Instance)
		local pos, size
		if item:IsA("Model") then
			pos, size = item:GetPivot().Position, item:GetExtentsSize()
		elseif item:IsA("BasePart") then
			pos, size = item.Position, item.Size
		end
		if pos and inBuild(pos, math.max(size.X, size.Z) / 2) then
			item:SetAttribute("From", from:GetFullName())
			item.Parent = out
			table.insert(moved, item.Name)
		end
	end
	for _, cluster in ow.FoliageClusters:GetChildren() do
		for _, child in cluster:GetChildren() do
			check(child, cluster)
		end
	end
	for _, poi in ow.MicroPois:GetChildren() do
		check(poi, ow.MicroPois)
	end
	return `{#moved} foliage/POI models moved to backup`
end

function sections.Stone(): string
	local src = ow.Waystones.DawnCamp :: Model
	local srcPivot = src:GetPivot()
	local srcLanding = (src:FindFirstChild("Obelisk") :: BasePart):GetAttribute("Landing") :: Vector3
	local rise = srcPivot.Y - ground(srcPivot.X, srcPivot.Z)
	local gy = ground(W.X, W.Z)
	terrain:FillCylinder(CFrame.new(W.X, gy - 6, W.Z), 12, 22, Enum.Material.Grass) -- level pad: solid below
	terrain:FillCylinder(CFrame.new(W.X, gy + 20, W.Z), 40, 22, Enum.Material.Air) -- and open air above
	local stone = src:Clone()
	stone.Name = "Meadowgate"
	for _, n in { "Campfire", "SpiritStag" } do
		local c = stone:FindFirstChild(n)
		if c then
			c:Destroy()
		end
	end
	local pivot = CFrame.new(W.X, gy + rise, W.Z) * CFrame.Angles(0, math.rad(-135), 0) -- landing on the north-west side
	stone:PivotTo(pivot)
	local obelisk = stone:FindFirstChild("Obelisk") :: BasePart
	obelisk:SetAttribute("WaystoneId", "Meadowgate")
	obelisk:SetAttribute("Label", "Meadowgate")
	obelisk:SetAttribute("Layer", "Overworld")
	obelisk:SetAttribute("Landing", pivot:PointToWorldSpace(srcPivot:PointToObjectSpace(srcLanding)))
	stone.Parent = ow.Waystones
	return `Meadowgate at ground {math.floor(gy)}, landing {obelisk:GetAttribute("Landing")}`
end

function sections.Gully(): string
	type Sample = { p: Vector2, r: number, cy: number }
	local samples: { Sample } =
		{ { p = GULLY[1], r = POOL_R, cy = CARVE_Y }, { p = Vector2.new(402, 652), r = 30, cy = CARVE_Y } }
	for i = 1, #GULLY - 1 do
		local a, b = GULLY[i], GULLY[i + 1]
		local n = math.ceil((b - a).Magnitude / 6)
		for k = 0, n - 1 do
			local f = k / n
			-- the last stretch rises until its floor meets the meadow, so the gully can be walked out of
			local cy = if i == #GULLY - 1 then CARVE_Y + (GULLY_R - CARVE_Y) * f else CARVE_Y
			table.insert(samples, { p = a:Lerp(b, f), r = GULLY_R, cy = cy })
		end
	end
	table.insert(samples, { p = GULLY[#GULLY], r = GULLY_R, cy = GULLY_R })
	-- The ground here is a shell about 24 thick over open air: fill rock under the cut first, so it has a floor.
	for _, s in samples do
		local w = s.r * 2 + 16
		terrain:FillBlock(CFrame.new(s.p.X, -30, s.p.Y), Vector3.new(w, 32, w), Enum.Material.Rock)
	end
	task.wait()
	for _, s in samples do
		terrain:FillBall(Vector3.new(s.p.X, s.cy, s.p.Y), s.r, Enum.Material.Air)
	end
	task.wait()
	for i, s in samples do
		local lo = Vector3.new(s.p.X - s.r - 4, -44, s.p.Y - s.r - 4)
		local hi = Vector3.new(s.p.X + s.r + 4, -6, s.p.Y + s.r + 4)
		local walls = Region3.new(lo, hi):ExpandToGrid(4)
		for _, m in { Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground, Enum.Material.Mud } do
			terrain:ReplaceMaterial(walls, 4, m, Enum.Material.Slate)
		end
		local water = Region3.new(lo, Vector3.new(hi.X, WATER_TOP, hi.Z)):ExpandToGrid(4)
		terrain:ReplaceMaterial(water, 4, Enum.Material.Air, Enum.Material.Water)
		if i % 10 == 0 then
			task.wait()
		end
	end
	return `gully carved: {#samples} samples, floor {CARVE_Y - GULLY_R}, pool floor {CARVE_Y - POOL_R}`
end

function sections.Viaduct(): string
	local via = model("Viaduct", root, true)
	local base = DECK - 24 * SCALE -- the kit deck sits 24 above its base
	local function collider(name: string, size: Vector3, cf: CFrame)
		local p =
			part({ Name = name, Size = size, CFrame = cf, Transparency = 1, Material = Enum.Material.Cobblestone }, via)
		p.CanCollide = true
		p.CanQuery = true -- the ground for raycasts (camera, landing, footsteps)
	end
	for i = 0, 2 do
		local c = A + D * (SPAN * (i + 0.5))
		local frame = CFrame.lookAt(Vector3.new(c.X, 0, c.Z), Vector3.new(c.X, 0, c.Z) + D)
		terrain:FillBlock(frame + Vector3.new(0, DECK + 15, 0), Vector3.new(26, 30, SPAN), Enum.Material.Air)
		local k = kit("Bridge_A", SCALE, frame + Vector3.new(0, base, 0), via)
		for _, p in k:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = false -- its convex pieces slope from deck to parapet; the boxes below collide
			end
		end
		collider("DeckCollider", Vector3.new(19 * SCALE, 2, SPAN), frame * CFrame.new(0, DECK - 1, 0))
		for _, side in { -1, 1 } do
			local parapet = Vector3.new(2.2 * SCALE, 3.5 * SCALE, SPAN)
			collider("ParapetCollider", parapet, frame * CFrame.new(side * 8.4 * SCALE, DECK + 1.75 * SCALE, 0))
			-- the base sits below the meadow here, so the pier box runs from the base up to the arch spring
			local pier = Vector3.new(26 * SCALE, 22 * SCALE, 8 * SCALE)
			collider("PierCollider", pier, frame * CFrame.new(0, base + 11 * SCALE, side * 19 * SCALE))
		end
	end
	-- a ramp from the stone's meadow up onto the deck
	local len = 16
	local mid = A - D * (len / 2)
	local low = ground(mid.X - D.X * len / 2, mid.Z - D.Z * len / 2)
	local h = DECK - low + 1
	local ramp = part({
		Name = "Ramp",
		Size = Vector3.new(19 * SCALE, h, len),
		CFrame = CFrame.lookAt(
			Vector3.new(mid.X, low - 1 + h / 2, mid.Z),
			Vector3.new(mid.X, low - 1 + h / 2, mid.Z) - D
		),
		Material = Enum.Material.Cobblestone,
		Color = Color3.fromRGB(122, 117, 108),
	}, via, "WedgePart")
	ramp.CanCollide = true
	ramp.CanQuery = true
	return `viaduct: 3 x Bridge_A at x{SCALE}, deck {DECK}, ends {A} -> {A + D * 3 * SPAN}`
end

function sections.Cathedral(): string
	local cat = model("CathedralRuins", root, true)
	terrain:FillBlock(NAVE * CFrame.new(0, -5, -6), Vector3.new(104, 10, 160), Enum.Material.Slate)
	terrain:FillBlock(NAVE * CFrame.new(0, 60, -6), Vector3.new(108, 120, 164), Enum.Material.Air)
	local function at(x: number, z: number, yaw: number?): CFrame
		return NAVE * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	end
	kit("Gatehouse_A", 1.6, at(0, 50), cat) -- the west front, facing the viaduct
	for _, side in { -1, 1 } do
		kit("Tower_A", 1.5, at(side * 40, 50), cat)
		kit("CurtainWall_B", 1.2, at(side * 38, 30), cat)
		kit("Wall_Ruin_A", 2.2, at(side * 38, -6, 90), cat)
		kit("CurtainWall_B", 1.2, at(side * 38, -44), cat)
		kit("Pillar_Broken_A", 2, at(side * 20, 28), cat)
		kit("Pillar_Broken_A", 2, at(side * 20, -24), cat)
		kit("Wall_Ruin_A", 2, at(side * 20, -76), cat) -- the broken apse wall
		local brazier = at(side * 16, -46)
		kit("Brazier_A", 2, brazier, cat)
		local flame = part(
			{ Name = "Flame", Size = Vector3.new(4, 2, 4), CFrame = brazier + Vector3.new(0, 12, 0), Transparency = 1 },
			cat
		)
		local fire = Instance.new("Fire")
		fire.Size, fire.Heat, fire.Color = 6, 9, Color3.fromRGB(255, 150, 60)
		fire.Parent = flame
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color, light.Shadows = 26, 1.6, Color3.fromRGB(255, 170, 90), false
		light.Parent = flame
	end
	kit("Arch_Ruin_A", 2.5, at(0, 8), cat)
	kit("Arch_Ruin_A", 2.5, at(0, -40), cat)
	kit("Column_Fallen_A", 2.5, at(8, -12, 25), cat)
	kit("Column_Fallen_A", 2, at(-24, 2, 80), cat)
	kit("Statue_A", 3, at(0, -62, 180), cat)
	return `cathedral: {#cat:GetChildren()} pieces, floor {FLOOR}`
end

function sections.Falls(): string
	local falls = model("CrystalFalls", root, true)
	local cliff = kit("Cliff_B", 1, CFrame.new(FALLS_X, -20, CLIFF_Z), falls)
	kit("Cliff_B", 0.7, CFrame.new(FALLS_X - 70, -16, CLIFF_Z + 10) * CFrame.Angles(0, math.rad(35), 0), falls)
	kit("Cliff_B", 0.7, CFrame.new(FALLS_X + 70, -16, CLIFF_Z + 15) * CFrame.Angles(0, math.rad(-35), 0), falls)
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = { cliff }
	local function faceZ(y: number): number -- the cliff's north face at this height
		local hit = workspace:Raycast(Vector3.new(FALLS_X, y, CLIFF_Z - 120), Vector3.new(0, 0, 240), only)
		return if hit then hit.Position.Z else CLIFF_Z - 20
	end
	local zTop, zLow = faceZ(54), faceZ(-6)
	local WIDTH = 26
	local head = Vector3.new(FALLS_X, 56, zTop - 3)
	local foot = Vector3.new(FALLS_X, WATER_TOP, math.min(zTop, zLow) - 12)
	local along = CFrame.lookAt((head + foot) / 2, foot)
	local len = (foot - head).Magnitude
	local WATER, FOAM = Color3.fromRGB(120, 205, 235), Color3.fromRGB(225, 245, 255)
	local sheet = part({
		Name = "Sheet",
		Size = Vector3.new(WIDTH, 1, len),
		CFrame = along,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.15,
		Color = WATER,
		Transparency = 0.3, -- the shrine shows through the water
	}, falls)
	part({
		Name = "Flow",
		Size = Vector3.new(WIDTH * 0.45, 0.4, len),
		CFrame = along + along.UpVector * -0.8,
		Material = Enum.Material.Neon,
		Color = FOAM,
		Transparency = 0.35,
	}, falls)
	emitter({
		Name = "Glints",
		Rate = math.floor(len / 3),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(2, 6),
		Acceleration = Vector3.new(0, -30, 0),
		Size = NumberSequence.new(2, 4),
		Transparency = NumberSequence.new(0.3, 1),
		Color = ColorSequence.new(FOAM),
		LightEmission = 0.5,
	}, sheet)
	local foam = part({
		Name = "Foam",
		Size = Vector3.new(WIDTH + 6, 1.5, 8),
		CFrame = CFrame.new(foot + Vector3.new(0, 0.5, 0)),
		Material = Enum.Material.Neon,
		Color = FOAM,
		Transparency = 0.3,
	}, falls)
	emitter({
		Name = "Mist",
		Texture = SMOKE,
		Rate = 5,
		Lifetime = NumberRange.new(3, 5),
		Speed = NumberRange.new(4, 9),
		SpreadAngle = Vector2.new(50, 50),
		Size = NumberSequence.new(14, 34),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Color = ColorSequence.new(FOAM),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-10, 10),
	}, foam)

	-- the ledge behind the water: open air over it, the Wind Slash shrine on it
	local back = zLow + 1
	local depth = back - (foot.Z + 2)
	local ledgeTop = WATER_TOP + 2
	local midZ = foot.Z + 2 + depth / 2
	terrain:FillBlock(CFrame.new(FALLS_X, ledgeTop + 8, midZ), Vector3.new(WIDTH + 4, 16, depth), Enum.Material.Air)
	local ledge = part({
		Name = "Ledge",
		Size = Vector3.new(WIDTH + 6, 3, depth),
		CFrame = CFrame.new(FALLS_X, ledgeTop - 1.5, midZ),
		Material = Enum.Material.Slate,
		Color = Color3.fromRGB(92, 98, 104),
	}, falls)
	ledge.CanCollide = true
	ledge.CanQuery = true
	ledge.CastShadow = true
	local shrineSpot = folder("WindShrine", root) -- not in the SLIM model: the shrine gets its prompt at run time
	local shrine = map.SpawnHub.EastDistrict.TrainingYard:FindFirstChild("WindShrine") :: BasePart
	assert(shrine and CS:HasTag(shrine, "WindShrine"), "WindShrine part not found in the training yard")
	shrine:SetAttribute("From", shrine:GetFullName())
	shrine.CFrame = CFrame.new(FALLS_X, ledgeTop + shrine.Size.Y / 2, back - 4)
	shrine.Parent = shrineSpot
	kit("RuneStone_A", 1, CFrame.new(FALLS_X - 8, ledgeTop, back - 4) * CFrame.Angles(0, math.rad(180), 0), shrineSpot)
	kit("Chest_A", 1.5, CFrame.new(FALLS_X + 8, ledgeTop, back - 5) * CFrame.Angles(0, math.rad(180), 0), shrineSpot)
	local glow = part({
		Name = "ShrineGlow",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(FALLS_X, ledgeTop + 6, back - 6),
		Transparency = 1,
	}, falls)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Shadows = 22, 1.4, CRYSTAL, false
	light.Parent = glow

	-- crystals around the pool rim, in clusters of two or three
	local rng = Random.new(1717)
	local count = 0
	for c = 1, 6 do
		local a = math.rad(-170 + c * 48 + rng:NextNumber(-10, 10)) -- six clusters spread around the rim
		local centre = Vector2.new(GULLY[1].X + math.cos(a) * (POOL_R + 4), GULLY[1].Y + math.sin(a) * (POOL_R + 4))
		for _ = 1, if c % 2 == 0 then 3 else 2 do
			local x, z = centre.X + rng:NextNumber(-5, 5), centre.Y + rng:NextNumber(-5, 5)
			local h = rng:NextNumber(6, 16)
			local y = ground(x, z) - 2
			part({
				Name = "Crystal",
				Size = Vector3.new(rng:NextNumber(2, 4), h, rng:NextNumber(2, 4)),
				CFrame = CFrame.new(x, y + h / 2, z) * CFrame.Angles(
					math.rad(rng:NextNumber(-20, 20)),
					rng:NextNumber(0, math.pi),
					math.rad(rng:NextNumber(-20, 20))
				),
				Material = Enum.Material.Glass,
				Color = CRYSTAL,
				Transparency = 0.15,
			}, falls)
			count += 1
		end
	end
	local rim = part({
		Name = "CrystalGlow",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(GULLY[1].X - 30, 4, GULLY[1].Y + 10),
		Transparency = 1,
	}, falls)
	local rimLight = Instance.new("PointLight")
	rimLight.Range, rimLight.Brightness, rimLight.Color, rimLight.Shadows = 30, 1.2, CRYSTAL, false
	rimLight.Parent = rim
	return `falls: face z {math.floor(zTop)}/{math.floor(zLow)}, sheet {math.floor(len)} long, ledge {math.floor(depth)} deep, {count} crystals`
end

function sections.Rifts(): string
	local placed = {}
	for i, at in { Vector2.new(2900, 400), Vector2.new(3100, 900) } do
		local r = kit(
			"Vista_AstralRift",
			1,
			CFrame.new(at.X, ground(at.X, at.Y) - 30, at.Y) * CFrame.Angles(0, math.rad(20 + i * 40), 0),
			root
		)
		r.Name = "RiftSilhouette" .. i
		r.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- seen from the spawn terrace across the map
		CS:AddTag(r, "Skyline")
		for _, p in r:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
			end
		end
		table.insert(placed, tostring(r:GetPivot().Position))
	end
	return "rifts at " .. table.concat(placed, " ")
end

function sections.Markers(): string
	local m = folder("Markers", root)
	-- guidance pages along the route: on the terrace at head height, then along the glide off its edge
	local pages = 0
	for t = 45, ROUTE_LEN - 30, 45 do
		local p = PAD + ROUTE * t
		local floorY = top(p.X, p.Z) + 4
		local y = floorY
		if t > EDGE_T then
			-- the windstream lifts about 18 per 70 studs (MovementConfig), then a glide drops 9 per 30
			local rise = 36 + math.min(t - EDGE_T, STREAM_LEN) * 0.25
			y = math.max(floorY, rise - math.max(t - EDGE_T - STREAM_LEN, 0) * 0.3)
		end
		local page =
			marker("GuidancePage", "GuidancePage" .. t, CFrame.new(p.X, y, p.Z), Vector3.new(1.5, 2, 0.2), {}, m)
		page.Transparency = 0
		page.Material = Enum.Material.Neon
		page.Color = GOLD
		pages += 1
	end
	local edge = PAD + ROUTE * (EDGE_T + STREAM_LEN / 2)
	marker(
		"Windstream",
		"MeadowWind",
		CFrame.lookAt(Vector3.new(edge.X, 48, edge.Z), Vector3.new(edge.X, 48, edge.Z) + ROUTE),
		Vector3.new(70, 40, STREAM_LEN),
		{ Strength = 40 },
		m
	)
	marker(
		"StoryTriggerZone",
		"MeadowEdge",
		CFrame.new(224.5, 50, 237), -- 40 wide, so a sprint or a windstream crossing spans a 0.5 s poll
		Vector3.new(40, 40, 213),
		{ LineId = "meadowEdge", Once = true },
		m
	)

	local marks = model("Landmarks", root, false)
	marks.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- the minimap and the reveal pillars need them from afar
	local function landmark(name: string, x: number, y: number, z: number, label: string, hint: string)
		marker(
			"VistaLandmark",
			name,
			CFrame.new(x, y, z),
			Vector3.new(4, 4, 4),
			{ RevealBy = "Meadowgate", Label = label, Hint = hint },
			marks
		)
	end
	landmark("CathedralRuins", K.X, FLOOR + 40, K.Z, "Cathedral Ruins", "Cross the viaduct")
	landmark(
		"GolemField",
		1092,
		ground(1092, 490) + 20,
		490,
		"Colossal Stone Golem",
		"It walks the old road. Keep your distance"
	)
	landmark("CrystalFalls", FALLS_X, 30, 662, "Crystal Falls", "Something waits behind the water")
	marker("RoamingBoss_Arena", "GolemArena", CFrame.new(1092, ground(1092, 490) + 2, 490), Vector3.new(4, 4, 4), {
		BossId = "StoneGolem",
		Radius = 220,
		FactionId = "Wild",
		AggroRadius = 150,
		LeashRadius = 500,
		CyberisationStage = 0,
	}, m)
	local function anchor(role: string, label: string, x: number, z: number)
		marker(
			"NPC_Anchor",
			role,
			CFrame.new(x, top(x, z, 70) + 3, z),
			Vector3.new(2, 6, 2),
			{ Role = role, Label = label },
			m
		)
	end
	anchor("BloodlineAltar", "Bloodline Altar", 170, -54)
	anchor("Blacksmith", "Blacksmith", -250, -40)
	anchor("Potions", "Potions", -240, 82)
	anchor("Inn", "Inn", 242, -80)
	local outpost = NAVE * CFrame.new(22, 0, 66)
	anchor("Outpost", "Cathedral Outpost", outpost.X, outpost.Z)
	-- The side-request givers (Townsfolk, docs/MVP-SPEC.md): an arc on the spawn plaza in front of the spawn, facing it.
	local spawnAt = Vector3.new(60, 0, 0)
	for _, g in
		{
			{ id = "smith", label = "Brenna the Smith", deg = -56, r = 30 },
			{ id = "courier", label = "Tobin the Courier", deg = -28, r = 30 },
			{ id = "golem", label = "Captain Ressa of the Watch", deg = 0, r = 44 },
			{ id = "pilgrim", label = "Sister Olwen the Pilgrim", deg = 28, r = 30 },
			{ id = "shepherd", label = "Marrow the Shepherd", deg = 56, r = 30 },
		}
	do
		local a = math.rad(g.deg)
		local x, z = spawnAt.X + g.r * math.cos(a), spawnAt.Z + g.r * math.sin(a)
		local at = Vector3.new(x, top(x, z, 70) + 3, z)
		local cf = CFrame.lookAt(at, Vector3.new(spawnAt.X, at.Y, spawnAt.Z))
		marker(
			"NPC_Anchor",
			"Giver_" .. g.id,
			cf,
			Vector3.new(2, 6, 2),
			{ Role = "Townsfolk", Label = g.label, Giver = g.id },
			m
		)
	end
	local camp = NAVE * CFrame.new(0, 2, -16)
	marker("EnemySpawn_Camp", "CathedralCamp", CFrame.new(camp.Position), Vector3.new(4, 4, 4), {
		FactionId = "Noctis",
		AggroRadius = 40,
		LeashRadius = 90,
		CyberisationStage = 0,
		PatrolRadius = 20,
		CampSize = 3,
	}, m)
	marker("EnemySpawn_Patrol", "MeadowPatrol", CFrame.new(660, ground(660, 720) + 2, 720), Vector3.new(4, 4, 4), {
		FactionId = "Noctis",
		AggroRadius = 35,
		LeashRadius = 80,
		CyberisationStage = 0,
		PatrolRadius = 60,
	}, m)
	return `markers: {pages} pages, windstream, story zone, 3 landmarks, arena, 5 anchors, 2 spawns`
end

-- Spawn only on the pads whose first view (Intro faces Meadowgate) is not across the gazebo dais: a pad keeps
-- spawning when the vista lies ahead of it, away from the hub centre (cos of the angle > 0.1).
function sections.Pads(): string
	local kept, off = 0, 0
	for _, pad in map.SpawnHub:GetDescendants() do
		if pad:IsA("SpawnLocation") then
			local out = Vector3.new(pad.Position.X, 0, pad.Position.Z).Unit
			local ahead = Vector3.new(W.X - pad.Position.X, 0, W.Z - pad.Position.Z).Unit
			pad.Enabled = out:Dot(ahead) > 0.1
			kept += if pad.Enabled then 1 else 0
			off += if pad.Enabled then 0 else 1
		end
	end
	assert(kept >= 2, "fewer than two spawn pads face the vista")
	return `pads: {kept} spawn, {off} off`
end

-- An opening in the terrace parapet where the guidance pages cross it: a sprint along the pages runs off the edge
-- into the windstream instead of sliding along the fence (a jump still clears the rest of it).
function sections.Leap(): string
	local GAP = 12 -- half the opening, in studs along the parapet
	local cut = 0
	for _, p in map.SpawnHub:GetDescendants() do
		if not (p:IsA("BasePart") and p.Name == "Parapet" and p.Size.Z > p.Size.X) then
			continue -- HubTerraces builds each parapet run as a slab whose long axis is its look vector
		end
		local long = Vector3.new(p.CFrame.LookVector.X, 0, p.CFrame.LookVector.Z).Unit
		local centre = Vector3.new(p.Position.X, 0, p.Position.Z)
		local normal = Vector3.new(-long.Z, 0, long.X)
		local facing = ROUTE:Dot(normal)
		if math.abs(facing) < 0.1 then
			continue
		end
		local s = (centre - PAD):Dot(normal) / facing -- studs along the route to the parapet's line
		local at = (PAD + ROUTE * s - centre):Dot(long) -- and along the parapet from its centre
		local half = p.Size.Z / 2
		if s < 0 or s > ROUTE_LEN or math.abs(at) > half then
			continue
		end
		for _, range in { { -half, at - GAP }, { at + GAP, half } } do
			if range[2] - range[1] > 1 then
				local piece = p:Clone()
				piece.Size = Vector3.new(p.Size.X, p.Size.Y, range[2] - range[1])
				piece.CFrame = p.CFrame + long * ((range[1] + range[2]) / 2)
				piece.Parent = p.Parent
			end
		end
		local gapAt = centre + long * at
		for _, d in (p.Parent :: Instance):GetChildren() do
			if d:IsA("Model") and d.Name:match("^Fence") then
				local f = d:GetPivot().Position
				local flat = Vector3.new(f.X, 0, f.Z) - gapAt
				if math.abs(flat:Dot(normal)) < 4 and math.abs(flat:Dot(long)) < GAP + 2 then
					d.Parent = backup
				end
			end
		end
		p.Parent = backup
		cut += 1
	end
	assert(cut == 1, `expected the route to cross one parapet run, crossed {cut}`)
	return "leap: parapet opened where the pages cross it"
end

-- The landing below the leap: a playground stall standing in the page lane moves sideways until it is clear of it.
function sections.Lane(): string
	local CLEAR = 18 -- studs from the route line to a stall's centre (a stall is 15 wide)
	local moved = 0
	for _, stall in map.SpawnHub.Playground:GetChildren() do
		if stall:IsA("Model") and stall.Name == "BounceStall" then
			local at = stall:GetPivot().Position
			local rel = Vector3.new(at.X - PAD.X, 0, at.Z - PAD.Z)
			local along = rel:Dot(ROUTE)
			local side = rel - ROUTE * along
			if along > 0 and along < ROUTE_LEN and side.Magnitude < CLEAR then
				local away = if side.Magnitude > 0.5 then side.Unit else Vector3.new(ROUTE.Z, 0, -ROUTE.X)
				stall:PivotTo(stall:GetPivot() + away * (CLEAR - side.Magnitude))
				moved += 1
			end
		end
	end
	return `lane: {moved} stall(s) moved out of the page lane`
end

local report = {}
for _, name in RUN do
	if root:GetAttribute(name) then
		table.insert(report, name .. ": already done")
		continue
	end
	local ok, result = pcall(sections[name])
	if not ok then
		table.insert(report, name .. " FAILED: " .. tostring(result))
		break
	end
	root:SetAttribute(name, true)
	table.insert(report, name .. ": " .. result)
	task.wait()
end
game:GetService("ChangeHistoryService"):SetWaypoint("Vista hook build")
return table.concat(report, "\n")

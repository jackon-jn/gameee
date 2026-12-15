--!strict
-- Concept match pass (owner's "Aevrathos" image, 2026-12-15: "clean up the old leftover modules and make it like the
-- picture"). Archives what the picture does not have into ServerStorage.MapArchive.HubConceptMatch (tags stripped and
-- listed in ArchivedTags; nothing is deleted): the fortified walls and towers, the old spawn terrace, the beacon towers
-- at the bridge's north end, the storyteller stage, the Club Court, the Bloodline ring, the far book-stack tower and the
-- gold dome over the gazebo, the five crystal clusters by the south road. Builds two crossing stone arches with gold
-- trim over the gazebo, stone pedestals under its braziers, and a gothic stone Book Tower north-west across the gorge (a
-- Skyline landmark). Restyles the forge (stone ground floor, slate roof), the cooking shop roof (red) and the roads
-- (lighter cobbles), and turns the near greybox ridges green (far ones blue-grey). Run once in Edit after
-- swap_gazebo.luau and vista_upgrade.luau; hub_green_hills.luau then greens the terrain mountains around the hub.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local map = (workspace :: any).Map
local hub = map.SpawnHub
local myth = map.Week1_MythWorld
assert(hub:GetAttribute("KitSwap"), "run swap_gazebo.luau first")
assert(myth.Vistas:GetAttribute("VistaUpgrade"), "run vista_upgrade.luau first")
assert(not hub:GetAttribute("ConceptMatch"), "already done")
for _, area in { hub, map.Wilds, myth } do
	assert(area:GetAttribute("Owner") == "jackon-jn", area.Name .. " is not jackon-jn's to change")
end
local KIT = SS:FindFirstChild("GameeeKit") :: Folder
assert(KIT, "GameeeKit missing")
local archiveRoot = SS:FindFirstChild("MapArchive") :: Folder
assert(archiveRoot, "MapArchive missing")

local counts: { [string]: number } = {}
local notes: { string } = {}
local function bump(key: string, n: number?)
	counts[key] = (counts[key] or 0) + (n or 1)
end
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local M = Enum.Material
local MARBLE, GOLD = rgb(238, 233, 222), rgb(226, 178, 74)
local STONE, STONE_DARK, WINDOW = rgb(128, 124, 120), rgb(88, 84, 82), rgb(38, 36, 42)
local SLATE_ROOF, WARM = rgb(68, 74, 88), rgb(255, 196, 120)

local function newPart(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	bump("parts")
	return p
end
-- Dressing: never in the way, never hit by a ray or touched.
local function trim(props: { [string]: any }, parent: Instance): BasePart
	props.CanCollide, props.CanQuery, props.CanTouch = false, false, false
	return newPart(props, parent)
end
local function model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
-- An upright cylinder (Roblox cylinders run along local X).
local function cyl(props: { [string]: any }, height: number, diameter: number, at: Vector3, parent: Instance): BasePart
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(height, diameter, diameter)
	props.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
	return newPart(props, parent)
end
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }
local function ground(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -3200, 0), rayParams)
	return hit and hit.Position.Y or 0
end
-- A kit piece with its base centre at `at`, turned `yaw` radians, scaled.
local function kit(name: string, at: Vector3, yaw: number, scale: number, parent: Instance): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m:SetAttribute("KitAsset", name)
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	local cf, size = m:GetBoundingBox()
	local pivot = m:GetPivot().Position
	local off = cf.Position - pivot
	local base = cf.Y - size.Y / 2 - pivot.Y
	m:PivotTo(CFrame.new(at.X, at.Y - base, at.Z) * CFrame.Angles(0, yaw, 0) * CFrame.new(-off.X, 0, -off.Z))
	m.Parent = parent
	bump("kitPlaced")
	return m
end

-- 1. What the picture does not have. Only dressing goes: a piece carrying a tag a system reads stops the run.
local leftovers: { Instance } = {
	hub.FortifiedGates,
	hub.SpawnTerrace,
	hub.Greybox_Expansion.BridgeNorthGate,
	hub.BackgroundVista.BookTower,
	hub.CenterSpawn.Gazebo.Arches,
}
for _, c in hub.LandscapingAndProps:GetChildren() do
	if c.Name:match("^Stage") or c.Name:match("^Club") or c.Name:match("^Bloodline") then
		table.insert(leftovers, c)
	end
end
for _, c in hub.LandscapingAndProps.Dress:GetChildren() do
	if c.Name:match("^Crystal") then
		table.insert(leftovers, c)
	end
end
-- Wilds trees, bushes, stumps and rocks standing where the Book Tower goes.
local TOWER_AT = Vector2.new(-300, -800)
local TOWER_R = 56
local TOWER_SCALE = 1.3 -- built at 1, then scaled about its base: as big as the WolfDen next door allows
local DECOR = {
	Tree = true,
	Bush = true,
	Stump_A = true,
	RockGroup = true,
	Rock = true,
	Boulder = true,
	GrassTuft_A = true,
	GrassTuft_B = true,
}
local inFootprint: { [Instance]: boolean } = {}
local function clear(c: Vector2, r: number)
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(c.X, 200, c.Y), Vector3.new(r * 2, 600, r * 2)) do
		local flat = Vector2.new(p.Position.X, p.Position.Z)
		if (flat - c).Magnitude < r and p:IsDescendantOf(map) then
			local top: Instance = p
			while top.Parent and top.Parent:IsA("Model") and top.Parent ~= workspace do
				top = top.Parent
			end
			assert(
				top:IsDescendantOf(map.Wilds) or top:IsDescendantOf(hub.Wilds),
				top:GetFullName() .. " is in the way"
			)
			assert(DECOR[top.Name], top:GetFullName() .. " stands where the tower goes and is not plain decor")
			inFootprint[top] = true
		end
	end
end
clear(TOWER_AT, TOWER_R * TOWER_SCALE + 5)
clear(TOWER_AT + (-TOWER_AT).Unit * 95, 22) -- the stair, toward the plaza
for inst in inFootprint do
	table.insert(leftovers, inst)
end

local ALLOWED = { NightGlow = true, Readable = true, Skyline = true, AmbientLoop = true }
local function checkTags(inst: Instance)
	for _, tag in CS:GetTags(inst) do
		assert(ALLOWED[tag], `{inst:GetFullName()} carries {tag}: a system reads it, so it stays`)
	end
end
for _, root in leftovers do
	checkTags(root)
	for _, d in root:GetDescendants() do
		checkTags(d)
	end
end

local archive = Instance.new("Folder")
archive.Name = "HubConceptMatch"
archive.Parent = archiveRoot
local function strip(inst: Instance)
	local tags = CS:GetTags(inst)
	if #tags > 0 then
		inst:SetAttribute("ArchivedTags", table.concat(tags, ","))
		for _, tag in tags do
			CS:RemoveTag(inst, tag)
		end
		bump("untagged")
	end
end
for _, root in leftovers do
	root:SetAttribute("From", root:GetFullName())
	strip(root)
	for _, d in root:GetDescendants() do
		strip(d)
	end
	root.Parent = archive
	bump("archived")
end
task.wait()

-- 2. Twin crossing arches over the gazebo, each from a front column to the opposite back column.
local gazebo = hub.CenterSpawn.Gazebo
local springY = 0
for _, p in gazebo:GetChildren() do
	if p:IsA("BasePart") and (p.Name == "Beam" or p.Name == "BeamBand") then
		springY = math.max(springY, p.Position.Y + p.Size.Y / 2)
	end
end
assert(springY > 20, "gazebo entablature not found")
local columns: { Vector3 } = {}
for _, c in gazebo.Columns:GetChildren() do
	local at = (c :: any):GetPivot().Position
	table.insert(columns, Vector3.new(at.X, springY, at.Z))
end
assert(#columns == 6, "expected 6 gazebo columns")
local arches = model("StoneArches", gazebo)
local function arch(a: Vector3, b: Vector3): number
	local centre = (a + b) / 2
	local u = (a - b).Unit
	local r = (a - b).Magnitude / 2
	local n = 14
	local chord = 2 * r * math.sin(math.pi / (2 * n)) * 1.12
	for k = 0, n - 1 do
		local t = (k + 0.5) / n * math.pi
		local radial = u * math.cos(t) + Vector3.yAxis * math.sin(t)
		local tangent = -u * math.sin(t) + Vector3.yAxis * math.cos(t)
		local cf = CFrame.fromMatrix(centre + radial * r, tangent, radial)
		local props = { Name = "ArchStone", Size = Vector3.new(chord, 2.4, 2.2), CFrame = cf, Material = M.Marble }
		props.Color = MARBLE
		trim(props, arches)
		local band = Vector3.new(chord, 0.35, 2.5)
		trim(
			{ Name = "ArchGold", Size = band, CFrame = cf * CFrame.new(0, 1.3, 0), Material = M.Metal, Color = GOLD },
			arches
		)
		trim(
			{ Name = "ArchGold", Size = band, CFrame = cf * CFrame.new(0, -1.3, 0), Material = M.Metal, Color = GOLD },
			arches
		)
	end
	return centre.Y + r
end
-- Pair each column with the one most nearly opposite it; take the two pairs whose ends are the front columns (+Z).
table.sort(columns, function(p, q)
	return p.Z > q.Z
end)
local apex = 0
for i = 1, 2 do
	local a = columns[i]
	local far, best = a, -1
	for _, c in columns do
		local d = (c - a).Magnitude
		if d > best then
			far, best = c, d
		end
	end
	apex = arch(a, far)
end
local key = Vector3.new(0, apex, 0)
trim(
	{ Name = "Keystone", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(key), Material = M.Metal, Color = GOLD },
	arches
)

-- 3. Braziers raised on marble pedestals with gold caps, flames half again as big.
local function scaled(s: NumberSequence, k: number): NumberSequence
	local keys = {}
	for _, kp in s.Keypoints do
		table.insert(keys, NumberSequenceKeypoint.new(kp.Time, kp.Value * k, kp.Envelope * k))
	end
	return NumberSequence.new(keys)
end
for _, b in gazebo:GetChildren() do
	if b:IsA("Model") and b.Name == "Brazier_A" then
		local cf, size = b:GetBoundingBox()
		local foot = cf.Y - size.Y / 2
		local props = { Name = "BrazierPedestal", Size = Vector3.new(5, 7, 5), Material = M.Marble, Color = MARBLE }
		props.CFrame = CFrame.new(cf.X, foot + 3.5, cf.Z)
		newPart(props, gazebo)
		local cap = Vector3.new(5.8, 0.6, 5.8)
		trim({
			Name = "PedestalCap",
			Size = cap,
			CFrame = CFrame.new(cf.X, foot + 7.3, cf.Z),
			Material = M.Metal,
			Color = GOLD,
		}, gazebo)
		b:PivotTo(b:GetPivot() + Vector3.new(0, 7.6, 0))
		for _, e in b:GetDescendants() do
			if e:IsA("ParticleEmitter") then
				e.Size = scaled(e.Size, 1.5)
			end
		end
		bump("braziers")
	end
end
task.wait()

-- 4. The Book Tower: a tapering gothic stone tower on a plinth, gate and stair facing the plaza.
local tower = model("BookTower", hub.BackgroundVista)
tower.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
local tx, tz = TOWER_AT.X, TOWER_AT.Y
local lo, hi = math.huge, -math.huge
for d = 0, TOWER_R, TOWER_R / 3 do
	for a = 0, 330, 30 do
		local y = ground(tx + math.cos(math.rad(a)) * d, tz + math.sin(math.rad(a)) * d)
		lo, hi = math.min(lo, y), math.max(hi, y)
	end
end
local top = hi + 4
local face = Vector3.new(-tx, 0, -tz).Unit
local yaw = math.atan2(face.X, face.Z)
local side = Vector3.new(0, 1, 0):Cross(face)
local centre = Vector3.new(tx, 0, tz)
cyl(
	{ Name = "Plinth", Material = M.Cobblestone, Color = rgb(128, 122, 112) },
	top - lo + 8,
	TOWER_R * 2,
	Vector3.new(tx, (lo - 8 + top) / 2, tz),
	tower
)
-- Stair from the plinth down to the ground in front, rise at most 4 studs a step.
local front = centre + face * (TOWER_R + 2)
local g = ground(front.X, front.Z)
local steps = math.max(2, math.ceil((top - g) / 4))
local rise, run = (top - g) / steps, 6
for i = 1, steps - 1 do
	local stepTop = top - i * rise
	local at = centre + face * (TOWER_R - 2 + (i - 0.5) * run)
	local h = stepTop - (g - 6)
	local props =
		{ Name = "Step", Size = Vector3.new(28, h, run + 0.1), Material = M.Cobblestone, Color = rgb(128, 122, 112) }
	props.CFrame = CFrame.lookAt(Vector3.new(at.X, g - 6 + h / 2, at.Z), Vector3.new(at.X, g - 6 + h / 2, at.Z) + face)
	newPart(props, tower)
end
local stairBox = CFrame.new(centre + face * (TOWER_R + steps * run / 2) + Vector3.new(0, top, 0))
local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { tower, workspace.Terrain }
local inStairs: { [string]: boolean } = {}
for _, p in workspace:GetPartBoundsInBox(stairBox, Vector3.new(40, 80, steps * run + 10)) do
	inStairs[p.Name] = true
end
for name in inStairs do
	table.insert(notes, "near the tower stair: " .. name)
end
local TIERS = { { h = 60, d = 88 }, { h = 56, d = 82 }, { h = 52, d = 76 }, { h = 48, d = 70 }, { h = 44, d = 64 } }
local y = top
for i, tier in TIERS do
	local mid = Vector3.new(tx, y + tier.h / 2, tz)
	cyl({ Name = "Tier" .. i, Material = M.Slate, Color = STONE }, tier.h, tier.d, mid, tower)
	cyl(
		{ Name = "Cornice", Material = M.Slate, Color = STONE_DARK },
		3,
		tier.d + 6,
		Vector3.new(tx, y + tier.h, tz),
		tower
	)
	for k = 0, 7 do
		local a = yaw + math.rad(k * 45 + 22.5)
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		local at = mid + dir * (tier.d / 2)
		newPart({
			Name = "Buttress",
			Size = Vector3.new(4, tier.h, 4),
			CFrame = CFrame.lookAt(at, at + dir),
			Material = M.Slate,
			Color = STONE_DARK,
		}, tower)
	end
	-- Six lancet windows a tier, none straight ahead (the gate is there on the first); every other one lit at night.
	for k = 0, 5 do
		local a = yaw + math.rad(k * 60 + 30)
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		local at = Vector3.new(tx, y + tier.h * 0.5, tz) + dir * (tier.d / 2 + 0.2)
		local pane = newPart({
			Name = "Window",
			Size = Vector3.new(6, 16, 1),
			CFrame = CFrame.lookAt(at, at + dir),
			Material = M.Slate,
			Color = WINDOW,
		}, tower)
		pane.CanCollide, pane.CanQuery, pane.CanTouch = false, false, false
		local tip = at + Vector3.yAxis * 8
		trim({
			Name = "WindowArch",
			Size = Vector3.new(4.2, 4.2, 1),
			CFrame = CFrame.lookAt(tip, tip + dir) * CFrame.Angles(0, 0, math.rad(45)),
			Material = M.Slate,
			Color = WINDOW,
		}, tower)
		if (k + i) % 2 == 0 then
			CS:AddTag(pane, "NightGlow")
			pane:SetAttribute("GlowColor", rgb(255, 190, 110))
		end
	end
	y += tier.h
end
-- Gate: dark pointed frame, warm light inside, a statue either side.
local gateAt = centre + face * (TIERS[1].d / 2 + 0.6)
local function gatePart(
	name: string,
	size: Vector3,
	height: number,
	out: number,
	tilt: boolean,
	material: Enum.Material,
	color: Color3
)
	local at = Vector3.new(gateAt.X, top + height, gateAt.Z) + face * out
	local cf = CFrame.lookAt(at, at + face)
	if tilt then
		cf *= CFrame.Angles(0, 0, math.rad(45))
	end
	local p = trim({ Name = name, Size = size, CFrame = cf, Material = material, Color = color }, tower)
	if material == M.Neon then
		p.CastShadow = false
	end
	return p
end
gatePart("GateFrame", Vector3.new(22, 32, 2), 16, 0, false, M.Slate, STONE_DARK)
gatePart("GateFrameTop", Vector3.new(15.6, 15.6, 2), 32, 0, true, M.Slate, STONE_DARK)
local glow = gatePart("GateGlow", Vector3.new(16, 26, 1), 13, 0.8, false, M.Neon, WARM)
gatePart("GateGlowTop", Vector3.new(11.3, 11.3, 1), 26, 0.8, true, M.Neon, WARM)
local light = Instance.new("PointLight")
light.Color, light.Range, light.Brightness, light.Shadows = WARM, 40, 2, false
light.Parent = glow
local _, statueSize = (KIT:FindFirstChild("Statue_A") :: Model):GetBoundingBox()
for _, s in { -1, 1 } do
	local at = gateAt + face * 6 + side * (s * 17)
	kit("Statue_A", Vector3.new(at.X, top, at.Z), yaw, 18 / statueSize.Y, tower)
end
-- Crown: parapet with merlons, then a slate-roofed turret.
local last = TIERS[#TIERS]
cyl({ Name = "Parapet", Material = M.Slate, Color = STONE }, 4, last.d + 4, Vector3.new(tx, y + 2, tz), tower)
for k = 0, 15 do
	local a = math.rad(k * 22.5)
	local dir = Vector3.new(math.sin(a), 0, math.cos(a))
	local at = Vector3.new(tx, y + 6, tz) + dir * (last.d / 2 + 1)
	newPart({
		Name = "Merlon",
		Size = Vector3.new(5, 5, 3),
		CFrame = CFrame.lookAt(at, at + dir),
		Material = M.Slate,
		Color = STONE,
	}, tower)
end
local turret = kit("Tower_A", Vector3.new(tx, y + 4, tz), yaw, 1, tower)
for _, d in turret:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "Roof" then
		d.Material, d.Color = M.Slate, SLATE_ROOF
	end
end
CS:AddTag(tower, "Skyline")
tower.WorldPivot = CFrame.new(tx, lo, tz) -- upright, so the Skyline impostor's GetBoundingBox is not tipped with the plinth
tower:ScaleTo(TOWER_SCALE)
local towerCf, towerSize = tower:GetBoundingBox()
table.insert(
	notes,
	string.format(
		"tower ground %.0f..%.0f, top y %.0f, centre (%.0f, %.0f)",
		lo,
		hi,
		towerCf.Y + towerSize.Y / 2,
		tx,
		tz
	)
)
task.wait()

-- 5. Forge: stone ground floor and chimney, slate roof. Cooking shop: red roof.
local forge = hub.WestDistrict.Blacksmith
for _, name in { "ForgeWallN", "ForgeWallW", "ForgeWallEN", "ForgeWallES", "Chimney" } do
	local p = forge:FindFirstChild(name) :: BasePart
	assert(p, "forge part " .. name .. " missing")
	p.Material, p.Color = M.Cobblestone, rgb(134, 128, 120)
	bump("restyled")
end
for _, p in forge:GetChildren() do
	if p:IsA("BasePart") and p.Name == "ForgeRoof" then
		p.Material, p.Color = M.Slate, SLATE_ROOF
		bump("restyled")
	end
end
for _, d in hub.EastDistrict.CookingShop.CookingShop:GetDescendants() do
	if d:IsA("BasePart") and d.Name == "Roof" then
		d.Material, d.Color = M.ClayRoofTiles, rgb(168, 74, 52)
		bump("restyled")
	end
end

for _, p in hub.LandscapingAndProps.Roads:GetChildren() do
	if p:IsA("BasePart") then
		p.Color = rgb(192, 180, 160) -- warm light cobbles, as in the picture
		bump("restyled")
	end
end

-- 6. Greybox ridges: near ones green (rock slopes, lighter crowns), far ones blue-grey under the haze.
for _, ridge in myth.Ridges:GetChildren() do
	local cf = (ridge :: Model):GetBoundingBox()
	local near = Vector2.new(cf.X, cf.Z).Magnitude < 1400
	for _, p in ridge:GetDescendants() do
		if p:IsA("BasePart") then
			local snowy = p.Color.R > 0.8
			if near then
				p.Color = if snowy then rgb(132, 166, 92) else rgb(84, 118, 66)
			elseif not snowy then
				p.Color = rgb(98, 110, 130)
			end
			bump("ridgeParts")
		end
	end
end

hub:SetAttribute("ConceptMatch", true)
local out: { string } = {}
for k, v in counts do
	table.insert(out, k .. "=" .. v)
end
table.sort(out)
local footprint: { string } = {}
for inst in inFootprint do
	table.insert(footprint, inst.Name)
end
return table.concat(out, " ") .. "\nfootprint: " .. table.concat(footprint, ",") .. "\n" .. table.concat(notes, "\n")

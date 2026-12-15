--!strict
-- Gazebo re-theme of the Unwritten hub (owner's "Aevrathos" concept image, 2026-12-15), greybox pass. The central
-- altar becomes CenterSpawn: a bigger plaza (paving r 52), a four-step marble dais, six columns under twin crossing
-- arches, the Book raised above them, a hovering grimoire on an octagonal pedestal that is now the hub Waystone, and
-- six rune spawn pads around the dais (the terrace spawns retire). West: enchanting pedestal and anvil sign at the
-- forge, a potion shop, the bulletin board moved to the front avenue's west edge. East: cooking shop, guild crest and
-- lanterns, archery targets in the training yard. A world map kiosk front-right of the plaza. Folders regroup into
-- CenterSpawn, WestDistrict, EastDistrict and WorldMapKiosk. Run once in Edit after unwritten_refs_pass2.luau.
-- Replaced pieces move to ServerStorage.MapArchive.SpawnHubGazebo with their tags stripped (listed in ArchivedTags);
-- nothing is deleted. Greybox elements a later kit swap replaces carry the attribute KitPlanned.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local hub = (workspace :: any).Map.SpawnHub
assert(hub:GetAttribute("RefsPass2"), "run unwritten_refs_pass2.luau first")
assert(not hub:GetAttribute("GazeboRetheme"), "already done")
local KIT = SS:FindFirstChild("GameeeKit") :: Folder
assert(KIT, "GameeeKit missing")
local archiveRoot = SS:FindFirstChild("MapArchive") :: Folder
assert(archiveRoot, "MapArchive missing")
local archive = Instance.new("Folder")
archive.Name = "SpawnHubGazebo"
archive.Parent = archiveRoot

local rng = Random.new(1215)
local counts: { [string]: number } = {}
local notes: { string } = {}
local function bump(key: string, n: number?)
	counts[key] = (counts[key] or 0) + (n or 1)
end
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local M = Enum.Material
local MARBLE, GOLD, BLUE = rgb(238, 233, 222), rgb(226, 178, 74), rgb(36, 62, 150)
local WOOD, IRON, PAPER = rgb(112, 78, 50), rgb(58, 56, 60), rgb(240, 232, 210)
local GLOW_GOLD, PURPLE, HEDGE = rgb(255, 214, 120), rgb(170, 90, 255), rgb(62, 110, 58)

local function newPart(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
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
local function trim(props: { [string]: any }, parent: Instance): BasePart
	props.CanCollide, props.CanQuery, props.CanTouch = false, false, false
	return newPart(props, parent)
end
local function glow(props: { [string]: any }, parent: Instance): BasePart
	props.Material = M.Neon
	props.CastShadow = false
	return trim(props, parent)
end
local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
-- An upright cylinder's CFrame (Roblox cylinders run along local X).
local function vcf(at: Vector3): CFrame
	return CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
end
local function cyl(props: { [string]: any }, height: number, diameter: number, at: Vector3, parent: Instance): BasePart
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(height, diameter, diameter)
	props.CFrame = vcf(at)
	return newPart(props, parent)
end
-- Unit vector on the ground plane at `deg` degrees from south (+Z) toward east (+X).
local function dir(deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.sin(a), 0, math.cos(a))
end
local function groundY(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0))
	return hit and hit.Position.Y or 2
end
local function stripTags(root: Instance)
	for _, inst in { root, unpack(root:GetDescendants()) } do
		local tags = CS:GetTags(inst)
		if #tags > 0 then
			inst:SetAttribute("ArchivedTags", table.concat(tags, ","))
			for _, tag in tags do
				CS:RemoveTag(inst, tag)
			end
			bump("untagged")
		end
	end
end
local function toArchive(inst: Instance)
	inst:SetAttribute("From", inst:GetFullName())
	stripTags(inst)
	inst.Parent = archive
	bump("archived")
end
-- Names of collidable, visible parts (not terrain, not under `skip`) inside a box, for the report.
local function blockers(cf: CFrame, size: Vector3, skip: { Instance }): { string }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	local found: { string } = {}
	for _, p in workspace:GetPartBoundsInBox(cf, size, params) do
		if p.CanCollide and p.Transparency < 1 and not p:IsA("Terrain") then
			table.insert(found, p.Name)
		end
	end
	return found
end
local function noteBlocked(what: string, cf: CFrame, size: Vector3, skip: { Instance })
	local over = blockers(cf, size, skip)
	if #over > 0 then
		table.insert(notes, what .. " overlaps " .. table.concat(over, ",", 1, math.min(#over, 6)))
	end
end
-- A kit piece with its base centre at `at`, turned `yaw` degrees, scaled; also returns its unrotated size.
local function kit(name: string, at: Vector3, yaw: number, scale: number, parent: Instance): (Model, Vector3)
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
	m:PivotTo(CFrame.new(at.X, at.Y - base, at.Z) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(-off.X, 0, -off.Z))
	m.Parent = parent
	bump("kitPlaced")
	return m, size
end
local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end
local function emitter(parent: Instance, texture: string, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/" .. texture
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
end
local function fire(parent: Instance)
	emitter(parent, "fire_main.dds", {
		Color = ColorSequence.new(rgb(255, 214, 120), rgb(255, 110, 40)),
		LightEmission = 1,
		Size = seq(1.6, 0.3),
		Transparency = seq(0.2, 1),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(2.5, 4.5),
		SpreadAngle = Vector2.new(12, 12),
		Rate = 12,
	})
end
local function smoke(parent: Instance, rate: number, tint: Color3)
	emitter(parent, "smoke_main.dds", {
		Color = ColorSequence.new(tint),
		Size = seq(1.5, 6),
		Transparency = seq(0.55, 1),
		Lifetime = NumberRange.new(2.5, 4),
		Speed = NumberRange.new(2, 3.5),
		Acceleration = Vector3.new(1.2, 0.4, 0),
		SpreadAngle = Vector2.new(10, 10),
		Rate = rate,
	})
end
local function sparks(parent: Instance, color: Color3, rate: number)
	emitter(parent, "sparkles_main.dds", {
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = seq(0.35, 0),
		Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.new(180, 180),
		Rate = rate,
	})
end
local function light(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
end
-- Client-side bob (studs, seconds) and spin (deg/s), read by the HubFx client system.
local function hover(inst: Instance, amp: number, period: number, spin: number)
	inst:SetAttribute("HoverAmp", amp)
	inst:SetAttribute("HoverPeriod", period)
	inst:SetAttribute("Spin", spin)
	inst:SetAttribute("Hover", true) -- intended floater, for world QA
	CS:AddTag(inst, "Hover")
	if inst:IsA("Model") then
		inst.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end
end
local function pulse(p: BasePart, period: number)
	CS:AddTag(p, "Pulse")
	p:SetAttribute("PulseLow", p.Transparency)
	p:SetAttribute("PulseHigh", math.min(p.Transparency + 0.1, 0.97))
	p:SetAttribute("PulsePeriod", period)
end
-- A hanging sign: post, arm along local +X, board whose front (local +Z) faces `face` degrees; `emblem` adds the
-- picture in front of the board.
local function hangingSign(
	name: string,
	at: Vector3,
	face: number,
	parent: Instance,
	emblem: (CFrame, Model) -> ()
): Model
	local m = model(name, parent)
	m:SetAttribute("KitPlanned", "HangingSign_A")
	local f = CFrame.new(at) * CFrame.Angles(0, math.rad(face), 0)
	newPart({
		Name = "Post",
		Size = Vector3.new(0.7, 9, 0.7),
		CFrame = f * CFrame.new(0, 4.5, 0),
		Material = M.Wood,
		Color = WOOD,
	}, m)
	trim({
		Name = "Arm",
		Size = Vector3.new(4, 0.5, 0.5),
		CFrame = f * CFrame.new(2, 8.4, 0),
		Material = M.Metal,
		Color = IRON,
	}, m)
	local board = f * CFrame.new(2.4, 6.4, 0)
	trim({
		Name = "Board",
		Size = Vector3.new(3.6, 2.8, 0.3),
		CFrame = board,
		Material = M.WoodPlanks,
		Color = rgb(150, 108, 66),
	}, m)
	trim({
		Name = "Rim",
		Size = Vector3.new(3.9, 3.1, 0.2),
		CFrame = board * CFrame.new(0, 0, -0.06),
		Material = M.Metal,
		Color = GOLD,
	}, m)
	emblem(board * CFrame.new(0, 0, 0.2), m)
	noteBlocked(name, f * CFrame.new(0, 4.5, 0), Vector3.new(0.7, 8, 0.7), { m })
	return m
end
-- Gate 1: a hanging sign remounted 3x, flat on a plaza-facing wall at `wall` (outward normal `n`); post and arm go.
local function wallSign(m: Model, wall: Vector3, n: Vector3)
	(m:FindFirstChild("Post") :: Instance):Destroy();
	(m:FindFirstChild("Arm") :: Instance):Destroy()
	m:SetAttribute("KitPlanned", nil)
	m.WorldPivot = (m:FindFirstChild("Board") :: BasePart).CFrame
	m:ScaleTo(3)
	local at = wall + n * 0.55
	m:PivotTo(CFrame.lookAt(at, at - n))
end

-- 0. Folders: CenterSpawn (was CentralAltar), WestDistrict, EastDistrict, WorldMapKiosk, BackgroundVista (was Landmarks).
local centre = hub.CentralAltar
local blacksmith, inn, guild, yard = hub.ForgeAndMarket, hub.InnAndCafe, hub.GuildHall, hub.TrainingGround
centre.Name = "CenterSpawn"
local west = folder("WestDistrict", hub)
local east = folder("EastDistrict", hub)
local kioskFolder = folder("WorldMapKiosk", hub)
for _, f in { west, east, kioskFolder } do
	f:SetAttribute("Owner", "jackon-jn")
end
blacksmith.Name = "Blacksmith"
blacksmith.Parent = west
inn.Parent = west
local potionFolder = folder("PotionShop", west)
local bulletinFolder = folder("BulletinBoard", west)
guild.Parent = east
yard.Name = "TrainingYard"
yard.Parent = east
local cookingFolder = folder("CookingShop", east)
hub.Landmarks.Name = "BackgroundVista"

-- 1. Archive the altar (tiers, fountain, basins, channels, joints, pedestal, dressing, old Waystone) and the terrace
-- spawns. Kept: the paving (resized), WeatherCentre, the intro cameras and the Book. The Waystone's attributes and
-- the pedestal's Readable page carry over to the new pieces.
local KEEP = { Paving = true, PavingKerb = true, WeatherCentre = true, IntroCameras = true, OpenBook = true }
local stoneAttrs: { [string]: any }? = nil
local readAttrs: { [string]: any }? = nil
for _, d in centre:GetDescendants() do
	if CS:HasTag(d, "Waystone") then
		stoneAttrs = d:GetAttributes()
	elseif CS:HasTag(d, "Readable") and d.Name == "Pedestal" then
		readAttrs = d:GetAttributes()
	end
end
assert(stoneAttrs and stoneAttrs.WaystoneId == "vista", "hub waystone not found")
for _, c in centre:GetChildren() do
	if not KEEP[c.Name] then
		toArchive(c)
	end
end
for _, sp in hub.SpawnTerrace:GetDescendants() do
	if sp:IsA("SpawnLocation") then
		toArchive(sp)
		bump("terraceSpawnsRetired")
	end
end
task.wait()

-- 2. Plaza: paving r 52 (was 48), kerb r 54. The lamp and the vault shelf that now stand on it move out radially.
local paving = centre.Paving :: BasePart
local G = paving.Position.Y + paving.Size.X / 2
paving.Size = Vector3.new(paving.Size.X, 104, 104)
centre.PavingKerb.Size = Vector3.new(centre.PavingKerb.Size.X, 108, 108)
local lamp8 = hub.LandscapingAndProps.Dress:FindFirstChild("RoadLamp8") :: Model?
if lamp8 then
	local p = lamp8:GetPivot().Position
	lamp8:PivotTo(lamp8:GetPivot() + Vector3.new(p.X, 0, p.Z).Unit * 4.5)
	bump("pushedOut")
end
local vault: { BasePart } = {}
local vsum = Vector3.zero
for _, p in inn:GetChildren() do
	if p:IsA("BasePart") and (p.Name == "VaultShelves" or p.Name:match("^VaultBox%d")) then
		table.insert(vault, p)
		vsum += p.Position
	end
end
if #vault > 0 then
	local out = Vector3.new(vsum.X, 0, vsum.Z).Unit * 4.5
	for _, p in vault do
		p.Position += out
	end
	bump("pushedOut", #vault)
end
local joints = folder("PavingJoints", centre)
for k = 0, 11 do
	local d = dir(k * 30 + 30)
	local mid = Vector3.new(0, G + 0.02, 0) + d * 43
	trim({
		Name = "PavingJoint",
		Size = Vector3.new(0.35, 0.06, 18),
		CFrame = CFrame.lookAt(mid, mid + d),
		Material = M.Slate,
		Color = rgb(120, 112, 100),
	}, joints)
end

-- 3. Dais: four marble steps, r 32 / 28 / 24 / 20, 1 stud each, gold lip on the top step; a hedge ring at its foot
-- open toward each spawn pad (every 60 deg from south); the Narrator's page on a plaque on the front riser.
local gazebo = folder("Gazebo", centre)
gazebo:SetAttribute("KitPlanned", "GazeboDais_A")
local STEP_R = { 32, 28, 24, 20 }
for k, r in STEP_R do
	cyl({ Name = "Step" .. k, Material = M.Marble, Color = MARBLE }, k, r * 2, Vector3.new(0, G + k / 2, 0), gazebo)
end
local TOP = G + #STEP_R
cyl(
	{ Name = "TopLip", Material = M.Metal, Color = GOLD, CanCollide = false },
	0.25,
	40.3,
	Vector3.new(0, TOP - 0.1, 0),
	gazebo
)
local plaque = trim({
	Name = "NarratorPlaque",
	Size = Vector3.new(4, 0.7, 0.12),
	CFrame = CFrame.new(0, G + 0.5, 32.08),
	Material = M.Metal,
	Color = GOLD,
}, gazebo)
if readAttrs then
	for k, v in readAttrs do
		plaque:SetAttribute(k, v)
	end
	CS:AddTag(plaque, "Readable")
end
local hedges = folder("Hedges", centre)
hedges:SetAttribute("KitPlanned", "Bush_A")
for k = 0, 5 do
	for s = 0, 5 do
		local d = dir(k * 60 + 20 + s * 4)
		local at = d * 33.2 + Vector3.new(0, G + 1.3, 0)
		newPart({
			Name = "Hedge",
			Size = Vector3.new(3.6, 2.6, 1.6),
			CFrame = CFrame.lookAt(at, at + d),
			Material = M.LeafyGrass,
			Color = HEDGE,
		}, hedges)
	end
end
task.wait()

-- 4. Six columns on r 15 at 30 deg + every 60 (a gap faces each pad), an entablature, twin crossing arches.
local COL_R, COL_H = 15, 20
local columns = folder("Columns", gazebo)
for k = 0, 5 do
	local at = dir(30 + k * 60) * COL_R
	local m = model("Column", columns)
	m:SetAttribute("KitPlanned", "GazeboColumn_A")
	cyl({ Name = "Base", Material = M.Metal, Color = GOLD }, 1, 3.8, Vector3.new(at.X, TOP + 0.5, at.Z), m)
	cyl({ Name = "Shaft", Material = M.Marble, Color = MARBLE }, 17.5, 2.8, Vector3.new(at.X, TOP + 9.75, at.Z), m)
	cyl({ Name = "Capital", Material = M.Metal, Color = GOLD }, 1.5, 4, Vector3.new(at.X, TOP + 19.25, at.Z), m)
end
for k = 0, 5 do
	local mid = dir(k * 60) * (COL_R * math.cos(math.rad(30)))
	local cf = CFrame.new(mid.X, TOP + COL_H + 0.9, mid.Z) * CFrame.Angles(0, math.rad(k * 60), 0)
	trim({ Name = "Beam", Size = Vector3.new(17, 1.8, 2.6), CFrame = cf, Material = M.Marble, Color = MARBLE }, gazebo)
	trim({
		Name = "BeamBand",
		Size = Vector3.new(17.2, 0.4, 2.8),
		CFrame = cf * CFrame.new(0, 1.1, 0),
		Material = M.Metal,
		Color = GOLD,
	}, gazebo)
end
local ARCH_C = Vector3.new(0, TOP + COL_H + 1.8, 0)
local arches = folder("Arches", gazebo)
arches:SetAttribute("KitPlanned", "GazeboArch_A")
local ARCH_N = 18
local ARCH_BANDS = {
	{ r = COL_R, w = 2, d = 1.6, mat = M.Marble, col = MARBLE },
	{ r = COL_R - 1.1, w = 0.3, d = 1.75, mat = M.Metal, col = GOLD },
}
for _, a in { 30, -30 } do
	local u = dir(a)
	for _, band in ARCH_BANDS do
		local len = 2 * band.r * math.sin(math.pi / (2 * ARCH_N)) + 0.3
		for i = 0, ARCH_N - 1 do
			local t = math.pi * (i + 0.5) / ARCH_N
			local radial = u * math.cos(t) + Vector3.yAxis * math.sin(t)
			local tangent = -u * math.sin(t) + Vector3.yAxis * math.cos(t)
			trim({
				Name = "ArchSegment",
				Size = Vector3.new(len, band.w, band.d),
				CFrame = CFrame.fromMatrix(ARCH_C + radial * band.r, tangent, radial),
				Material = band.mat,
				Color = band.col,
			}, arches)
		end
	end
end
trim({
	Name = "Keystone",
	Size = Vector3.new(2.4, 2.4, 2.4),
	CFrame = CFrame.new(ARCH_C + Vector3.new(0, COL_R + 1.2, 0)) * CFrame.Angles(0, math.rad(45), 0),
	Material = M.Metal,
	Color = GOLD,
}, arches)
-- Royal blue banners with a gold emblem on the two front columns, facing out.
for _, a in { 30, -30 } do
	local u = dir(a)
	local at = Vector3.new(0, TOP + 11, 0) + u * (COL_R + 1.55)
	local f = CFrame.lookAt(at, at - u)
	local m = model("Banner", gazebo)
	m:SetAttribute("KitPlanned", "BannerRoyal_A")
	trim({ Name = "Cloth", Size = Vector3.new(3.4, 9, 0.15), CFrame = f, Material = M.Fabric, Color = BLUE }, m)
	trim({
		Name = "Rod",
		Size = Vector3.new(4, 0.3, 0.3),
		CFrame = f * CFrame.new(0, 4.6, 0),
		Material = M.Metal,
		Color = GOLD,
	}, m)
	trim({
		Name = "Fringe",
		Size = Vector3.new(3.4, 0.4, 0.18),
		CFrame = f * CFrame.new(0, -4.6, 0),
		Material = M.Metal,
		Color = GOLD,
	}, m)
	trim({
		Name = "Emblem",
		Size = Vector3.new(1.6, 1.6, 0.1),
		CFrame = f * CFrame.new(0, 1, 0.12) * CFrame.Angles(0, 0, math.rad(45)),
		Material = M.Metal,
		Color = GOLD,
	}, m)
end
-- Four braziers flanking the front and back openings.
for _, a in { 16, -16, 164, 196 } do
	local at = dir(a) * 33.2
	local b = kit("Brazier_A", Vector3.new(at.X, G, at.Z), a + 180, 1, gazebo)
	local bcf, bsize = b:GetBoundingBox()
	local flame = trim({
		Name = "Flame",
		Size = Vector3.one,
		CFrame = CFrame.new(bcf.X, bcf.Y + bsize.Y / 2 - 0.6, bcf.Z),
		Transparency = 1,
	}, b)
	fire(flame)
	light(flame, rgb(255, 170, 90), 16, 1.4)
end
task.wait()

-- 5. Octagonal pedestal and the hovering grimoire: the hub Waystone (tag and attributes from the old stone).
local pedestal = model("GrimoirePedestal", gazebo)
pedestal:SetAttribute("KitPlanned", "OctPedestal_A")
for k = 0, 3 do
	newPart({
		Name = "Octagon",
		Size = Vector3.new(5.6, 3.2, 5.6 * math.tan(math.rad(22.5))),
		CFrame = CFrame.new(0, TOP + 1.6, 0) * CFrame.Angles(0, math.rad(k * 45), 0),
		Material = M.Marble,
		Color = MARBLE,
	}, pedestal)
end
cyl(
	{ Name = "Band", Material = M.Metal, Color = GOLD, CanCollide = false },
	0.4,
	6,
	Vector3.new(0, TOP + 2.9, 0),
	pedestal
)
local GRIM_Y = TOP + 3.2 + 3.2
local grimoire = model("Grimoire", gazebo)
grimoire:SetAttribute("KitPlanned", "Grimoire_A")
local cover = newPart({
	Name = "Cover",
	Size = Vector3.new(3.6, 4.6, 1.3),
	CFrame = CFrame.new(0, GRIM_Y, 0),
	Material = M.Metal,
	Color = GOLD,
	CanCollide = false,
}, grimoire)
trim({
	Name = "Pages",
	Size = Vector3.new(3.3, 4.3, 1.1), -- inside the cover, so the front shows gold
	CFrame = cover.CFrame * CFrame.new(0.15, 0, 0),
	Material = M.SmoothPlastic,
	Color = PAPER,
}, grimoire)
glow({
	Name = "Emblem",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(0.12, 2, 2),
	CFrame = cover.CFrame * CFrame.new(0, 0.2, 0.7) * CFrame.Angles(0, math.rad(90), 0),
	Color = GLOW_GOLD,
}, grimoire)
grimoire.PrimaryPart = cover
-- Gate 1: pedestal and grimoire 1.5x about the dais top centre, so the Waystone reads from the pads.
for _, m in { pedestal, grimoire } do
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Size *= 1.5
			p.CFrame = p.CFrame.Rotation + Vector3.new(0, TOP, 0) + (p.Position - Vector3.new(0, TOP, 0)) * 1.5
		end
	end
end
GRIM_Y = cover.Position.Y
for name, value in stoneAttrs do
	cover:SetAttribute(name, value)
end
cover:SetAttribute("Landing", Vector3.new(0, TOP + 0.1, 9)) -- inside the colonnade, clear of the south opening
CS:AddTag(cover, "Waystone")
light(cover, GLOW_GOLD, 14, 1.6)
hover(grimoire, 0.5, 3.2, 24)
local beamTop = TOP + 43
glow({
	Name = "LightBeam",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(beamTop - GRIM_Y, 0.7, 0.7),
	CFrame = vcf(Vector3.new(0, (beamTop + GRIM_Y) / 2, 0)),
	Color = GLOW_GOLD,
	Transparency = 0.45,
}, gazebo)

-- 6. The Book: 1.4x, raised clear of the arches; the intro's first two shots move with it.
local book = centre.OpenBook :: Model
local bookOld = (book:GetBoundingBox()).Position
book:ScaleTo(1.4)
local BOOK_C = Vector3.new(0, TOP + 52, 0)
book:PivotTo(book:GetPivot() + (BOOK_C - (book:GetBoundingBox()).Position))
hover(book, 1.4, 7, 0)
for _, p in book:GetDescendants() do
	if p:IsA("BasePart") then
		p.CanQuery = false -- Gate 1: Waystone ground rays went through to the Book (y 53) at the hub landing
	end
end
for _, cam in centre.IntroCameras:GetChildren() do
	local step = cam:GetAttribute("Step")
	if cam:IsA("BasePart") and step == 1 then
		cam.CFrame += Vector3.new(0, BOOK_C.Y - bookOld.Y, 0)
		bump("introCamsMoved")
	elseif cam:IsA("BasePart") and step == 2 then
		cam.CFrame = cam.CFrame.Rotation + BOOK_C + (cam.Position - bookOld) * 1.4
		bump("introCamsMoved")
	end
end
-- Two rune rings and floating pages around the Book, gold dust over the dais.
local RINGS = {
	{ r = 19, tilt = CFrame.Angles(math.rad(14), 0, 0), spin = 10 },
	{ r = 23, tilt = CFrame.Angles(math.rad(-10), 0, math.rad(18)), spin = -7 },
}
for i, spec in RINGS do
	local ring = model("RuneRing" .. i, centre)
	ring:SetAttribute("KitPlanned", "RuneRing_A")
	local frame = CFrame.new(BOOK_C - Vector3.new(0, 2, 0)) * spec.tilt
	ring.PrimaryPart = trim({ Name = "Hub", Size = Vector3.one, CFrame = frame, Transparency = 1 }, ring)
	local n = 32
	local len = 2 * spec.r * math.sin(math.pi / n) + 0.1
	for k = 0, n - 1 do
		local t = 2 * math.pi * (k + 0.5) / n
		glow({
			Name = "Rune",
			Size = Vector3.new(len, k % 4 == 0 and 0.9 or 0.3, 0.45),
			CFrame = frame * CFrame.Angles(0, -t, 0) * CFrame.new(0, 0, -spec.r),
			Color = GLOW_GOLD,
			Transparency = 0.15,
		}, ring)
	end
	hover(ring, 0, 1, spec.spin)
end
for _ = 1, 8 do
	local a = rng:NextNumber(0, 360)
	local at = BOOK_C + dir(a) * rng:NextNumber(13, 22) + Vector3.new(0, rng:NextNumber(-6, 8), 0)
	local page = trim({
		Name = "FloatingPage",
		Size = Vector3.new(1.8, 0.06, 2.4),
		CFrame = CFrame.new(at)
			* CFrame.Angles(math.rad(rng:NextNumber(-40, 40)), math.rad(a), math.rad(rng:NextNumber(-30, 30))),
		Material = M.SmoothPlastic,
		Color = PAPER,
	}, centre)
	hover(page, 0.8, rng:NextNumber(3, 5), rng:NextNumber(12, 30))
end
local dust = trim(
	{ Name = "GoldDust", Size = Vector3.new(40, 1, 40), CFrame = CFrame.new(0, TOP + 1, 0), Transparency = 1 },
	centre
)
emitter(dust, "sparkles_main.dds", {
	Color = ColorSequence.new(GLOW_GOLD),
	LightEmission = 1,
	Size = NumberSequence.new(0.18),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Lifetime = NumberRange.new(8, 12),
	Speed = NumberRange.new(0.6, 1.2),
	EmissionDirection = Enum.NormalId.Top,
	SpreadAngle = Vector2.new(25, 25),
	Rate = 18,
})
task.wait()

-- 7. Six rune spawn pads on r 42, facing the centre: Intro hands the camera over along the spawn facing, so the
-- first view is the gazebo and the book.
local pads = folder("SpawnPads", centre)
for k = 0, 5 do
	local d = dir(k * 60)
	local at = Vector3.new(0, G, 0) + d * 42
	local m = model("SpawnPad", pads)
	m:SetAttribute("KitPlanned", "SpawnPad_A")
	CS:AddTag(m, "SpawnPad")
	local ring = glow({
		Name = "Ring",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.14, 8.6, 8.6),
		CFrame = vcf(at + Vector3.new(0, 0.07, 0)),
		Color = GLOW_GOLD,
		Transparency = 0.3,
	}, m)
	newPart({
		Name = "Disc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.18, 7.6, 7.6),
		CFrame = vcf(at + Vector3.new(0, 0.09, 0)),
		Material = M.Marble,
		Color = rgb(245, 238, 222),
	}, m)
	for g = 0, 5 do
		local gd = dir(g * 60 + 30) * 2.8
		local gp = at + gd + Vector3.new(0, 0.2, 0)
		glow({
			Name = "Glyph",
			Size = Vector3.new(0.5, 0.06, 1.2),
			CFrame = CFrame.lookAt(gp, gp + gd),
			Color = GLOW_GOLD,
		}, m)
	end
	local pillar = glow({
		Name = "Pillar",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6, 6.4, 6.4),
		CFrame = vcf(at + Vector3.new(0, 3.1, 0)),
		Color = GLOW_GOLD,
		Transparency = 0.92,
	}, m)
	pulse(ring, 2.4)
	pulse(pillar, 2.4)
	local sp = Instance.new("SpawnLocation")
	sp.Anchored = true
	sp.Size = Vector3.new(6, 0.2, 6)
	sp.CFrame = CFrame.lookAt(at + Vector3.new(0, 0.1, 0), at + Vector3.new(0, 0.1, 0) - d)
	sp.Transparency = 1
	sp.Neutral = true
	sp.Duration = 0
	sp.AllowTeamChangeOnTouch = false
	sp.CanQuery = false
	sp.Parent = m
	bump("spawns")
	noteBlocked("pad " .. k, CFrame.new(at + Vector3.new(0, 5, 0)), Vector3.new(6, 9, 6), { m })
end
task.wait()

-- 8. West: gold guide line, enchanting pedestal (forge forecourt, north-east corner), anvil sign, potion shop,
-- bulletin board.
-- The intro hint says "follow the gold line to the Forge": a gold inlay along the West Road (z = pad z) from the
-- north-west pad to the forge forecourt.
local padNW = dir(240) * 42
local lineStart, lineEnd = padNW.X - 4.4, -112
trim({
	Name = "ForgeGuideLine",
	Size = Vector3.new(lineStart - lineEnd, 0.12, 2),
	CFrame = CFrame.new((lineStart + lineEnd) / 2, G + 0.11, padNW.Z),
	Material = M.Metal,
	Color = GOLD,
	CastShadow = false,
}, blacksmith)
-- Gate 1: a gold ring at r47 touches every pad and crosses the line, so the line is found from any pad.
local guideRing = folder("GuideRing", centre)
for k = 0, 47 do
	local a = math.rad((k + 0.5) * 7.5)
	local at = Vector3.new(math.sin(a) * 47, G + 0.06, math.cos(a) * 47)
	trim({
		Name = "RingSegment",
		Size = Vector3.new(2 * math.pi * 47 / 48 + 0.3, 0.12, 2),
		CFrame = CFrame.lookAt(at, at + Vector3.new(math.sin(a), 0, math.cos(a))), -- length along the tangent
		Material = M.Metal,
		Color = GOLD,
		CastShadow = false,
	}, guideRing)
end
-- A second gold line, to the retired terrace.
toArchive(hub.SpawnTerrace.ForgePathInlay)
local enchantAt: Vector3? = nil
for _, c in { Vector2.new(-115, -31.5), Vector2.new(-118, -32) } do
	local y = groundY(c.X, c.Y)
	if #blockers(CFrame.new(c.X, y + 4, c.Y), Vector3.new(3.4, 7, 3.4), {}) == 0 then
		enchantAt = Vector3.new(c.X, y, c.Y)
		break
	end
end
if enchantAt then
	local m = model("EnchantPedestal", blacksmith)
	m:SetAttribute("KitPlanned", "EnchantPedestal_A")
	newPart({
		Name = "Base",
		Size = Vector3.new(2.6, 3.2, 2.6),
		CFrame = CFrame.new(enchantAt + Vector3.new(0, 1.6, 0)),
		Material = M.Slate,
		Color = rgb(70, 66, 80),
	}, m)
	trim({
		Name = "Plate",
		Size = Vector3.new(3, 0.3, 3),
		CFrame = CFrame.new(enchantAt + Vector3.new(0, 3.3, 0)),
		Material = M.Metal,
		Color = GOLD,
	}, m)
	local crystalModel = model("Crystal", m)
	local crystal = glow({
		Name = "Crystal",
		Size = Vector3.new(1.1, 2.4, 1.1),
		CFrame = CFrame.new(enchantAt + Vector3.new(0, 5.2, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		Color = PURPLE,
	}, crystalModel)
	crystalModel.PrimaryPart = crystal
	hover(crystalModel, 0.35, 2.2, 45)
	sparks(crystal, PURPLE, 14)
	light(crystal, PURPLE, 11, 1.8)
else
	table.insert(notes, "enchanting pedestal: no free spot")
end
hangingSign("AnvilSign", Vector3.new(-108, groundY(-108, -10), -10), 90, blacksmith, function(board, m)
	trim({
		Name = "AnvilTop",
		Size = Vector3.new(2, 0.5, 0.1),
		CFrame = board * CFrame.new(0, 0.35, 0),
		Material = M.Metal,
		Color = IRON,
	}, m)
	trim({
		Name = "AnvilFoot",
		Size = Vector3.new(0.9, 0.9, 0.1),
		CFrame = board * CFrame.new(0, -0.35, 0),
		Material = M.Metal,
		Color = IRON,
	}, m)
end)

-- A kit house centred at (x, z), its front (local +Z) turned to the plaza centre; windows glow at night.
local function placeHouse(kitName: string, x: number, z: number, parent: Instance): (Model, CFrame, Vector3, number)
	local y = groundY(x, z)
	local yaw = math.deg(math.atan2(-x, -z))
	local house, size = kit(kitName, Vector3.new(x, y - 0.4, z), yaw, 0.85, parent)
	for _, p in house:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Glow" then
			p.Material = M.Glass
			p.Color = rgb(70, 78, 88)
			p:SetAttribute("GlowColor", rgb(255, 196, 110))
			CS:AddTag(p, "NightGlow")
		end
	end
	local bcf, bsize = house:GetBoundingBox()
	noteBlocked(kitName, bcf, bsize - Vector3.new(1, 1, 1), { house })
	return house, CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0), size, yaw
end
local potionHouse, pf, psize, pyaw = placeHouse("House_E", -100, -52, potionFolder)
potionHouse.Name = "PotionShop"
local pfront = pf * CFrame.new(0, 0, psize.Z / 2 + 2) -- door at local x 0 stays clear
hangingSign("BottleSign", (pfront * CFrame.new(8.5, 0, 0)).Position, pyaw, potionFolder, function(board, m)
	glow({
		Name = "Bottle",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.5, 1.5, 1.5),
		CFrame = board * CFrame.new(0, -0.2, 0),
		Color = rgb(90, 220, 110),
	}, m)
	trim({
		Name = "Neck",
		Size = Vector3.new(0.4, 0.7, 0.2),
		CFrame = board * CFrame.new(0, 0.75, 0),
		Material = M.Glass,
		Color = rgb(90, 220, 110),
	}, m)
end)
kit("Crates_A", (pfront * CFrame.new(-11, 0, 1)).Position, pyaw + 15, 0.7, potionFolder)
local shelf = model("PotionShelf", potionFolder)
shelf:SetAttribute("KitPlanned", "PotionShelf_A")
local sf = pfront * CFrame.new(-5, 0, -0.8)
newPart({
	Name = "Shelf",
	Size = Vector3.new(5, 4.5, 1.2),
	CFrame = sf * CFrame.new(0, 2.25, 0),
	Material = M.WoodPlanks,
	Color = WOOD,
}, shelf)
local POTIONS = { rgb(90, 220, 110), rgb(170, 90, 255), rgb(80, 160, 255), rgb(255, 90, 110) }
for row = 0, 1 do
	for i = 0, 3 do
		glow({
			Name = "Potion",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.9, 0.6, 0.6),
			CFrame = sf * CFrame.new(-1.8 + i * 1.2, 2.2 + row * 1.6, 0.7) * CFrame.Angles(0, 0, math.rad(90)),
			Color = POTIONS[(i + row) % 4 + 1],
		}, shelf)
	end
end
local crystals = model("PurpleCrystals", potionFolder)
local cc = pfront * CFrame.new(5, 0, 0.5)
for i, s in { Vector3.new(1.2, 3.2, 1.2), Vector3.new(0.9, 2.2, 0.9), Vector3.new(0.8, 1.6, 0.8) } do
	local c = glow({
		Name = "Crystal",
		Size = s,
		CFrame = cc
			* CFrame.new((i - 2) * 0.9, s.Y / 2 - 0.2, (i % 2) * 0.6)
			* CFrame.Angles(math.rad(i * 9 - 12), 0, math.rad(14 - i * 10)),
		Color = PURPLE,
		Transparency = 0.1,
	}, crystals)
	if i == 1 then
		light(c, PURPLE, 9, 1.2)
	end
end

-- Bulletin board: the event bulletin (posts and panels, tags kept) moves from the avenue's east edge to its west edge
-- near the south pad (Gate 1: on the road, not 18 studs off it), turned to face the road, lamp post at its south end.
local board: { Instance } = {}
local bsum = Vector3.zero
for _, c in hub.LandscapingAndProps:GetChildren() do
	if c:IsA("BasePart") and (c.Name == "BulletinPost" or c.Name:match("^BulletinPanel%d")) then
		table.insert(board, c)
		bsum += c.Position
	end
end
assert(#board >= 6, "bulletin parts missing")
local bOld = Vector3.new(bsum.X / #board, 0, bsum.Z / #board)
local bNew = Vector3.new(-10, -0.3, 66)
noteBlocked("bulletin", CFrame.new(bNew.X, 7, bNew.Z), Vector3.new(3, 8, 22), board)
local move = CFrame.new(bNew) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-bOld)
for _, p in board do
	local part = p :: BasePart
	part.CFrame = move * part.CFrame
	part.Parent = bulletinFolder
end
kit("LampPost_A", Vector3.new(bNew.X + 1.5, groundY(bNew.X + 1.5, bNew.Z + 13), bNew.Z + 13), 90, 1, bulletinFolder)
task.wait()

-- 9. East: the cooking shop, the guild crest and door lanterns, archery targets and barrels in the yard.
local cookHouse, cf2, csize, cyaw = placeHouse("House_A", 78, 14, cookingFolder)
cookHouse.Name = "CookingShop"
local cfront = cf2 * CFrame.new(0, 0, csize.Z / 2 + 2) -- door at local x 0 stays clear
kit("Awning_A", (cfront * CFrame.new(-7, 0, 1)).Position, cyaw, 1, cookingFolder)
newPart({
	Name = "Counter",
	Size = Vector3.new(8, 3, 2),
	CFrame = cfront * CFrame.new(-7, 1.5, 3.5),
	Material = M.WoodPlanks,
	Color = WOOD,
}, cookingFolder)
local cauldron = model("Cauldron", cookingFolder)
cauldron:SetAttribute("KitPlanned", "Cauldron_A")
local cpot = cfront * CFrame.new(5, 0, 3)
newPart({
	Name = "Pot",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(2.6, 3.4, 3.4),
	CFrame = cpot * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Material = M.Metal,
	Color = IRON,
}, cauldron)
local stew = glow({
	Name = "Stew",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(0.1, 3, 3),
	CFrame = cpot * CFrame.new(0, 2.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Color = rgb(230, 150, 60),
}, cauldron)
smoke(stew, 4, rgb(235, 235, 235))
kit("Barrels_A", (cfront * CFrame.new(10, 0, 4)).Position, cyaw + 20, 0.8, cookingFolder)
hangingSign("RoastSign", (cfront * CFrame.new(-13, 0, 0)).Position, cyaw, cookingFolder, function(b, m)
	trim({
		Name = "Roast",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.8, 1.4, 1.4),
		CFrame = b * CFrame.new(0.1, -0.1, 0),
		Material = M.SmoothPlastic,
		Color = rgb(170, 96, 44),
	}, m)
	trim({
		Name = "Bone",
		Size = Vector3.new(0.9, 0.25, 0.25),
		CFrame = b * CFrame.new(-1, 0.3, 0) * CFrame.Angles(0, 0, math.rad(30)),
		Material = M.SmoothPlastic,
		Color = PAPER,
	}, m)
end)
-- Gate 1: the three shop signs, 3x on the plaza-facing walls (forge east face; house upper storeys, from wall rays).
wallSign(blacksmith:FindFirstChild("AnvilSign") :: Model, Vector3.new(-140, 25, -28), Vector3.new(1, 0, 0))
wallSign(
	potionFolder:FindFirstChild("BottleSign") :: Model,
	(pf * CFrame.new(-2, 17.5, 3.3)).Position,
	pf.LookVector * -1
)
wallSign(
	cookingFolder:FindFirstChild("RoastSign") :: Model,
	(cf2 * CFrame.new(3, 12.8, 11)).Position,
	cf2.LookVector * -1
)
local ccf, cbox = cookHouse:GetBoundingBox()
-- shortcut: smoke rises from the roof centre, not the chimney (merged into the kit mesh); fix in the kit swap.
smoke(
	trim(
		{ Name = "ChimneySmoke", Size = Vector3.one, CFrame = ccf * CFrame.new(0, cbox.Y / 2 - 1, 0), Transparency = 1 },
		cookingFolder
	),
	3,
	rgb(200, 200, 205)
)

local hall = guild:FindFirstChild("HallUpper") :: BasePart
local gableX = hall.Position.X - hall.Size.X / 2 - 0.25
local crestAt = Vector3.new(gableX, hall.Position.Y + hall.Size.Y / 2 + 4.5, hall.Position.Z)
local cfc = CFrame.lookAt(crestAt, crestAt - Vector3.xAxis)
local crest = model("GuildCrest", guild)
crest:SetAttribute("KitPlanned", "GuildCrest_A")
trim({ Name = "Rim", Size = Vector3.new(5.4, 6.4, 0.3), CFrame = cfc, Material = M.Metal, Color = GOLD }, crest)
trim({
	Name = "Field",
	Size = Vector3.new(4.8, 5.8, 0.35),
	CFrame = cfc * CFrame.new(0, 0, -0.05),
	Material = M.Fabric,
	Color = BLUE,
}, crest)
trim({
	Name = "BookLeft",
	Size = Vector3.new(1.6, 1.4, 0.4),
	CFrame = cfc * CFrame.new(-0.85, 0.2, -0.1) * CFrame.Angles(0, 0, math.rad(-8)),
	Material = M.SmoothPlastic,
	Color = PAPER,
}, crest)
trim({
	Name = "BookRight",
	Size = Vector3.new(1.6, 1.4, 0.4),
	CFrame = cfc * CFrame.new(0.85, 0.2, -0.1) * CFrame.Angles(0, 0, math.rad(8)),
	Material = M.SmoothPlastic,
	Color = PAPER,
}, crest)
for _, dz in { -7, 7 } do
	kit(
		"Lantern_Hang_A",
		Vector3.new(gableX - 1.5, hall.Position.Y - hall.Size.Y / 2 - 6, hall.Position.Z + dz),
		-90,
		1,
		guild
	)
end

local TARGET_RINGS = {
	{ d = 5, c = rgb(200, 40, 40) },
	{ d = 3.7, c = rgb(240, 236, 228) },
	{ d = 2.4, c = rgb(200, 40, 40) },
	{ d = 1, c = GOLD },
}
for _, x in { 116, 128 } do
	local t = model("ArcheryTarget", yard)
	t:SetAttribute("KitPlanned", "ArcheryTarget_A")
	local base = CFrame.new(x, groundY(x, 45), 45)
	for _, lx in { -1.4, 1.4 } do
		newPart({
			Name = "Leg",
			Size = Vector3.new(0.5, 6, 0.5),
			CFrame = base * CFrame.new(lx, 3, -0.6) * CFrame.Angles(math.rad(-10), 0, 0),
			Material = M.Wood,
			Color = WOOD,
		}, t)
	end
	local face = base * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, math.rad(90), 0)
	for i, ring in TARGET_RINGS do
		trim({
			Name = "Ring",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3 + i * 0.04, ring.d, ring.d),
			CFrame = face,
			Material = M.Fabric,
			Color = ring.c,
		}, t)
	end
	noteBlocked("target " .. x, base * CFrame.new(0, 3.5, 0), Vector3.new(4, 6, 2), { t })
end
kit("Barrels_A", Vector3.new(74, groundY(74, 50), 50), 30, 0.8, yard)
task.wait()

-- 10. World map kiosk, front-right of the plaza, its tilted table turned to the plaza.
local kx, kz = 20, 58
local kf = CFrame.new(kx, groundY(kx, kz), kz) * CFrame.Angles(0, math.atan2(-kx, -kz), 0)
local kiosk = model("Kiosk", kioskFolder)
kiosk:SetAttribute("KitPlanned", "MapKiosk_A")
kiosk.PrimaryPart = newPart({
	Name = "Base",
	Size = Vector3.new(3.4, 3.2, 2.4),
	CFrame = kf * CFrame.new(0, 1.6, 0),
	Material = M.Cobblestone,
	Color = rgb(150, 144, 134),
}, kiosk)
local top = kf * CFrame.new(0, 3.8, 0.3) * CFrame.Angles(math.rad(28), 0, 0)
local mapTable = newPart(
	{ Name = "Table", Size = Vector3.new(6, 0.5, 4.2), CFrame = top, Material = M.WoodPlanks, Color = WOOD },
	kiosk
)
-- The Readables system adds the prompt and shows the page; the WorldMap page is built from the Frontier regions.
CS:AddTag(mapTable, "Readable")
mapTable:SetAttribute("Page", "WorldMap")
trim({
	Name = "Map",
	Size = Vector3.new(5.2, 0.1, 3.4),
	CFrame = top * CFrame.new(0, 0.3, 0),
	Material = M.SmoothPlastic,
	Color = rgb(120, 170, 140),
}, kiosk)
local holo = glow({
	Name = "Holo",
	Size = Vector3.new(5, 2.2, 3.2),
	CFrame = top * CFrame.new(0, 1.5, 0),
	Color = rgb(120, 210, 255),
	Transparency = 0.85,
}, kiosk)
pulse(holo, 3)
light(holo, rgb(120, 210, 255), 9, 1)
noteBlocked("kiosk", kf * CFrame.new(0, 3, 0), Vector3.new(6, 5, 5), { kiosk })

hub:SetAttribute("GazeboRetheme", true)
local c = {}
for k, v in counts do
	table.insert(c, k .. "=" .. v)
end
table.sort(c)
local parts = 0
for _, d in hub:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
return string.format(
	"%s | G=%.2f TOP=%.2f book=%s enchant=%s bulletin=%s | hub parts %d | notes: %s",
	table.concat(c, " "),
	G,
	TOP,
	tostring(BOOK_C),
	tostring(enchantAt),
	tostring(bNew),
	parts,
	#notes > 0 and table.concat(notes, " ; ") or "none"
)

--!strict
-- Replaces the part-built Forge, Market stalls, Training Yard props, waystones, Frontier pylons and Hunters' Camp
-- tents with hub_kit / field_kit meshes from ServerStorage.GameeeKit.
-- Bindings stay: a tagged part (ForgeAnvil, MarketStall, Waystone, Bouncy awning) and a part holding a light or
-- emitter stays where it is, invisible, so every prompt, light and effect keeps working. Fences, dummies, goods,
-- crates, lanterns, steps and the forge platform are left as they are. Greybox goes to
-- ServerStorage.GreyboxBackup.Hub. Run once through Studio MCP execute_luau in Edit.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local FIRE = Color3.fromRGB(255, 140, 50)

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("Hub") or Instance.new("Folder")
old.Name = "Hub"
old.Parent = backup

local map = (workspace :: any).Map
local counts: { [string]: number } = {}
local hidden = 0

local function keeps(part: BasePart): boolean
	if #CS:GetTags(part) > 0 then
		return true
	end
	for _, c in part:GetChildren() do
		if c:IsA("Light") or c:IsA("ParticleEmitter") or c:IsA("Fire") or c:IsA("Smoke") or c:IsA("Attachment") then
			return true
		end
	end
	return false
end

-- Retire a greybox part, or hide it if something reads it. A hidden Bouncy part keeps colliding (players land on it).
local function retire(part: BasePart)
	if keeps(part) then
		part.Transparency = 1
		part.CastShadow = false
		if not CS:HasTag(part, "Bouncy") then
			part.CanCollide = false
		end
		hidden += 1
		return
	end
	part:SetAttribute("From", part:GetFullName())
	part.Parent = old
end

local function place(name: string, cf: CFrame, parent: Instance, scale: number?): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m:SetAttribute("KitAsset", name)
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	m.Parent = parent
	counts[name] = (counts[name] or 0) + 1
	return m
end

local function yawOf(cf: CFrame): CFrame
	local _, y = cf:ToOrientation()
	return CFrame.Angles(0, y, 0)
end

local function bottom(part: BasePart): CFrame
	return CFrame.new(part.Position - Vector3.new(0, part.Size.Y / 2, 0)) * yawOf(part.CFrame)
end

local function partsNamed(root: Instance, pattern: string): { BasePart }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and string.match(d.Name, pattern) then
			table.insert(list, d)
		end
	end
	return list
end

-- XZ centre and lowest point of a set of parts
local function footprint(parts: { BasePart }): Vector3
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts do
		lo = lo:Min(p.Position - p.Size / 2)
		hi = hi:Max(p.Position + p.Size / 2)
	end
	return Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
end

-- Forge ------------------------------------------------------------------------------------------------------------

local forge = map.SpawnHub.Forge
local platform = forge.Platform :: BasePart
-- the platform is a cylinder on its side (Size.X is its height), and the hub's cobble terrain was later raised over
-- it: the floor is whichever surface is on top at its centre
local platformTop = platform.Position.Y + platform.Size.X / 2
local function firstHit(origin: Vector3, only: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = only
	local hit = workspace:Raycast(origin, Vector3.new(0, -100, 0), params)
	return hit and hit.Position
end
local floor = firstHit(platform.Position + Vector3.new(0, 50, 0), { workspace.Terrain, platform })
	or Vector3.new(platform.Position.X, platformTop, platform.Position.Z)
local function at(dx: number, dz: number): CFrame
	return CFrame.new(floor + Vector3.new(dx, 0, dz))
end

-- Pavilion turned 30 deg from the greybox hexagon: an open edge, not a post, faces the south steps, and the north
-- edge leaves a gap the full-size anvil fits in. Offsets come from the kit bounding boxes (clear of post footings,
-- the hearth and each other); the hearth firebox faces north, to the anvil.
place("ForgePavilion_A", at(0, 0) * CFrame.Angles(0, math.pi / 6, 0), forge)
local hearth = place("Hearth_A", at(0, 0) * CFrame.Angles(0, math.pi, 0), forge)
local anvil = place("Anvil_A", at(0, -8.3), forge)
place("QuenchBarrel_A", at(6.8, -4.5), forge)
place("ToolRack_A", at(-7.4, -3) * CFrame.Angles(0, math.pi / 2, 0), forge) -- open side east, to the hearth

for _, pattern in
	{
		"^Pillar",
		"^Roof",
		"^TieBeam",
		"^Chimney",
		"^Hearth",
		"^Anvil",
		"^Stump",
		"^Quench",
		"^BarrelHoop",
		"^Rack",
		"^Tool",
	}
do
	for _, p in partsNamed(forge, pattern) do
		retire(p)
	end
end
-- the tagged anvil top (hidden) follows the mesh anvil: the Forge prompt lives in it
local anvilTop = forge.AnvilTop :: BasePart
local face = firstHit(floor + Vector3.new(0, 20, -8.3), { anvil }) or floor + Vector3.new(0, 4, -8.3)
anvilTop.Position = face + Vector3.new(0, anvilTop.Size.Y / 2, 0) -- MVP-SPEC: the tag sits on top of the anvil
-- the fire bed moves from the greybox hearth centre into the firebox (5 deep, opens north), its lowest part sunk 0.05
-- into the firebox floor so no faces are coplanar; the coal pile beside it rises from the platform to the floor
local coals = forge.Coals :: BasePart
local fireFloor = firstHit(floor + Vector3.new(0, 2.5, -1.8), { hearth }) or floor + Vector3.new(0, 1, -1.8)
local FIRE_MOVE = Vector3.new(0, fireFloor.Y - 0.05 - (coals.Position.Y - coals.Size.Y / 2), -1.8)
for _, p in forge:GetChildren() do
	if
		p:IsA("BasePart") and (p.Name == "Coals" or p.Name == "CoalBit" or p.Name == "Ember" or p.Name == "FireEmitter")
	then
		p.Position += FIRE_MOVE
	elseif p:IsA("BasePart") and p.Name == "CoalRock" then
		p.Position += Vector3.new(-0.8, floor.Y - platformTop, 0) -- the pile clears the east post footing
	end
end

-- Market ----------------------------------------------------------------------------------------------------------

local STALL_PARTS = {
	Floor = true,
	BackWall = true,
	SideWall = true,
	PostFront = true,
	PostBack = true,
	Awning = true,
	AwningStripe = true,
	AwningFrill = true,
	CounterTop = true,
	SignArm = true,
	SignBoard = true,
	Counter = true,
}
for _, counter in CS:GetTagged("MarketStall") do
	if not counter:IsA("BasePart") then
		continue
	end
	local stall = counter.Parent :: Instance
	local awning = stall:FindFirstChild("Awning") :: BasePart?
	local accent = awning and awning.Color -- each stall's colour; its stripes are all wheat, like the kit Paper
	-- kit origin = floor underside, 1.9 below and 2.2 behind the counter centre (counter local -Z is the back wall)
	local m = place("MarketStall_A", counter.CFrame * CFrame.new(0, -1.9, -2.2), stall)
	local cloth = m:FindFirstChild("Cloth") :: BasePart?
	if cloth and accent then
		cloth.Color = accent
	end
	local paper = m:FindFirstChild("Paper") :: BasePart?
	if paper then
		paper.Material = Enum.Material.Fabric
	end
	for _, p in stall:GetChildren() do
		if p:IsA("BasePart") and STALL_PARTS[p.Name] then
			retire(p)
		end
	end
	if awning then
		-- the hidden Bouncy awning is what players land on (kit cloth does not collide): lay its top 0.1 under the kit
		-- cloth, a flat plane y = 7.505 - 0.173 z in kit space, falling to the front like the cloth
		local pitch = math.atan(0.1729)
		awning.CFrame = m:GetPivot()
			* CFrame.new(0, 7.405, 0)
			* CFrame.Angles(pitch, 0, 0)
			* CFrame.new(0, -awning.Size.Y / 2, 0)
	end
end

-- Training Yard ---------------------------------------------------------------------------------------------------

local yard = map.SpawnHub.TrainingYard
for _, bale in partsNamed(yard, "^HayBale") do
	place("HayBale_A", bottom(bale), bale.Parent :: Instance)
	retire(bale)
end
local rackParts = partsNamed(yard, "^Rack")
if #rackParts > 0 then
	local bar = partsNamed(yard, "^RackBar")[1] or rackParts[1]
	place("WeaponRack_A", CFrame.new(footprint(rackParts)) * yawOf(bar.CFrame), yard) -- open side faces the yard
	for _, p in rackParts do
		retire(p)
	end
end
local trough = yard:FindFirstChild("Trough")
if trough then
	local parts = partsNamed(trough, ".")
	local body = trough:FindFirstChild("TroughBody") :: BasePart
	-- kit trough runs along local Z: turn it when the greybox body runs along X
	local turn = if body.Size.X > body.Size.Z then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	place("Trough_A", CFrame.new(footprint(parts)) * yawOf(body.CFrame) * turn, trough)
	for _, p in parts do
		retire(p)
	end
end
local rod = yard:FindFirstChild("LightningRod")
if rod then
	local parts = partsNamed(rod, ".")
	place("LightningRod_A", CFrame.new(footprint(parts)), rod)
	for _, p in parts do
		retire(p)
	end
end
local brazier = yard:FindFirstChild("Brazier")
if brazier then
	local parts = partsNamed(brazier, ".")
	local base = footprint(parts)
	local m = place("Brazier_A", CFrame.new(base), brazier, 0.6)
	local glow = m:FindFirstChild("Glow") :: BasePart?
	if glow then
		glow.Material = Enum.Material.Neon
		glow.Color = FIRE
	end
	for _, p in parts do
		retire(p)
	end
end
local sign = partsNamed(yard, "^Sign")
if #sign > 0 then
	place("NoticeBoard_A", CFrame.new(footprint(sign)) * CFrame.Angles(0, math.pi / 2, 0), yard, 0.5) -- faces east, to the plaza
	for _, p in sign do
		retire(p)
	end
end

-- Waystones -------------------------------------------------------------------------------------------------------

local WAYSTONE_PARTS = {
	Base = true,
	Step = true,
	Rune = true,
	RuneDot = true,
	Cap = true,
	Tip = true,
	LecternPost = true,
	LecternBoard = true,
	Page = true,
	PageRune = true,
	Stone = true,
}
for _, stone in CS:GetTagged("Waystone") do
	local folder = stone.Parent
	if not (stone:IsA("BasePart") and folder and string.match(folder.Name, "^Waystone_")) then
		continue
	end
	local base = folder:FindFirstChild("Base", true) :: BasePart?
	local lectern = folder:FindFirstChild("LecternPost", true) :: BasePart?
	if not base then
		continue
	end
	local yaw = 0
	if lectern then
		local d = lectern.Position - stone.Position
		yaw = math.atan2(d.X, d.Z) -- kit lectern is on local +Z
	end
	local greybox = {}
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") and WAYSTONE_PARTS[p.Name] then
			table.insert(greybox, p)
		end
	end
	place(
		"Waystone_A",
		CFrame.new(base.Position - Vector3.new(0, base.Size.Y / 2, 0)) * CFrame.Angles(0, yaw, 0),
		folder
	)
	for _, p in greybox do
		retire(p)
	end
end

-- Frontier pylons -------------------------------------------------------------------------------------------------

for _, pylon in partsNamed(map.Wilds.Frontier, "^Pylon$") do
	local m = place("FrontierPylon_A", bottom(pylon), pylon.Parent :: Instance)
	for _, p in (pylon.Parent :: Instance):GetChildren() do
		if p:IsA("BasePart") and (p.Name == "PylonBand" or p.Name == "PylonCap") then
			local d = p.Position - pylon.Position
			if Vector2.new(d.X, d.Z).Magnitude < 1 then
				local rune = m:FindFirstChild("Rune") :: BasePart?
				if rune and p.Name == "PylonBand" then
					rune.Color = p.Color
				end
				retire(p)
			end
		end
	end
	retire(pylon)
end

-- Hunters' Camp tents ---------------------------------------------------------------------------------------------

local camp = map.Wilds.Blockout.Zones.HuntersCamp
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
local function groundAt(p: Vector3): number
	local hit = workspace:Raycast(p + Vector3.new(0, 40, 0), Vector3.new(0, -100, 0), terrainOnly)
	return if hit then hit.Position.Y else p.Y
end
-- TentN is the zone's invisible footprint box (kept); Art.TentN holds the greybox tent, which the kit replaces.
-- The kit tent sits on the plane through its four corner hits, tilted to that slope, 0.25 sunk.
for i = 1, 4 do
	local box = camp:FindFirstChild("Tent" .. i) :: BasePart?
	local art = camp.Art:FindFirstChild("Tent" .. i)
	if not (box and art) then
		continue
	end
	local flat = CFrame.new(box.Position) * yawOf(box.CFrame)
	local function h(x: number, z: number): number
		return groundAt(flat:PointToWorldSpace(Vector3.new(x, 0, z)))
	end
	local xp, xm, zp, zm = h(6, 5) + h(6, -5), h(-6, 5) + h(-6, -5), h(6, 5) + h(-6, 5), h(6, -5) + h(-6, -5)
	local slopeX, slopeZ = (xp - xm) / 24, (zp - zm) / 20
	local y = (xp + xm) / 4 - 0.25
	local tilt = CFrame.Angles(-math.atan(slopeZ), 0, 0) * CFrame.Angles(0, 0, math.atan(slopeX))
	local greybox = partsNamed(art, ".")
	place("Tent_A", CFrame.new(box.Position.X, y, box.Position.Z) * yawOf(box.CFrame) * tilt, art)
	for _, p in greybox do
		retire(p)
	end
end

local lines = {}
for k, v in counts do
	table.insert(lines, k .. "=" .. v)
end
table.sort(lines)
return table.concat(lines, " ") .. " hidden=" .. hidden .. " retired=" .. #old:GetChildren()

--!strict
-- Dresses the Wilds feature greybox (event beacon, ember vents, ore nodes, glyph stone, tree shrine, rock spire,
-- vault and door, bramble wall) with WildsFeaturesKit meshes from ServerStorage.GameeeKit. The meshes were built to
-- enclose the greybox colliders (art/wilds_features/build.py COLLIDERS), so each collider stays where it is,
-- invisible, and the mesh is visual only. Art parts the mesh replaces go to ServerStorage.GreyboxBackup.Wilds;
-- a part with a tag, light, emitter or fire stays, invisible. No code reads these parts (grep of src and
-- MVP-SPEC, 2026-12-15). Run once through Studio MCP execute_luau in Edit; a feature that already has a mesh is skipped.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local blockout = (workspace :: any).Map.Wilds.Blockout
local ember = blockout.Zones.EmberField
local pillars = blockout.Pillars

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("Wilds") or Instance.new("Folder")
old.Name = "Wilds"
old.Parent = backup

local counts: { [string]: number } = {}
local hidden, retired = 0, 0
local report: { string } = {}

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

local function retire(part: BasePart)
	if keeps(part) then
		part.Transparency = 1
		part.CastShadow = false
		part.CanCollide = false
		hidden += 1
		return
	end
	part:SetAttribute("From", part:GetFullName())
	part.Parent = old
	retired += 1
end

-- greybox parts within `radius` studs (flat) of `at`, directly inside `folder`
local function near(folder: Instance, at: Vector3, radius: number): { BasePart }
	local found = {}
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") and Vector2.new(c.Position.X - at.X, c.Position.Z - at.Z).Magnitude <= radius then
			table.insert(found, c)
		end
	end
	return found
end

-- the collider stays solid and in place; only its look goes
local function collider(part: BasePart)
	part.Transparency = 1
	part.CastShadow = false
end

local function base(part: BasePart): Vector3
	return part.Position - Vector3.new(0, part.Size.Y / 2, 0)
end

local function kit(name: string, cf: CFrame, parent: Instance, visualOnly: boolean): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m:SetAttribute("KitAsset", name)
	m:PivotTo(cf)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			if visualOnly then
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
			end
		end
	end
	m.Parent = parent
	counts[name] = (counts[name] or 0) + 1
	return m
end

-- lowest colliding ground under five points of a footprint, ignoring `exclude`
local function groundUnder(at: Vector3, radius: number, exclude: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	local low: number? = nil
	for _, d in { Vector3.zero, Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local hit = workspace:Raycast(at + d * radius + Vector3.yAxis * 6, Vector3.yAxis * -40, params)
		if hit and (low == nil or hit.Position.Y < low) then
			low = hit.Position.Y
		end
	end
	return low
end

-- kit bottom minus ground: above 0 means some edge of the mesh floats
local function gap(m: Model, exclude: { Instance })
	local cf, size = m:GetBoundingBox()
	local bottom = cf.Position.Y - size.Y / 2
	local ground = groundUnder(Vector3.new(cf.X, bottom, cf.Z), 0.35 * math.min(size.X, size.Z), exclude)
	table.insert(
		report,
		string.format(
			"%s at (%.0f,%.0f): gap %s",
			m.Name,
			cf.X,
			cf.Z,
			if ground then string.format("%.2f", bottom - ground) else "no ground"
		)
	)
end

-- one collider, one visual mesh at the collider's base
local function dress(part: BasePart, name: string)
	if (part.Parent :: Instance):FindFirstChild(name .. "_" .. part.Name) then
		return
	end
	local m = kit(name, CFrame.new(base(part)), part.Parent :: Instance, true)
	m.Name = name .. "_" .. part.Name
	collider(part)
	gap(m, { m, part })
end

-- Event beacon: the pillar is the collider; its stacked art parts go
local beacon = ember.EventBeacon :: BasePart
if not ember:FindFirstChild("EventBeacon_A_EventBeacon") then
	for _, p in near(ember.Art, beacon.Position, 7) do
		if not string.match(p.Name, "^Vent") then
			retire(p)
		end
	end
	dress(beacon, "EventBeacon_A")
end

-- Ember vents: walkable mounds (kit collision), the vent part keeps its emitters and light
for _, vent in ember.Art:GetChildren() do
	if vent:IsA("BasePart") and string.match(vent.Name, "^Vent%d") and not vent:FindFirstChild("Kit") then
		local m = kit(
			"EmberVent_A",
			CFrame.new(base(vent)) * CFrame.Angles(0, select(2, vent.CFrame:ToOrientation()), 0),
			vent,
			false
		)
		m.Name = "Kit"
		for _, p in vent:GetChildren() do
			if p:IsA("BasePart") then
				retire(p)
			end
		end
		gap(m, { m, vent })
	end
end

-- Ore nodes: Resources colliders stay, the Ores art goes
local ores = pillars.Resources
for _, c in ores:GetChildren() do
	if c:IsA("BasePart") then
		local name = if string.match(c.Name, "^IronOre")
			then "OreNode_A"
			elseif string.match(c.Name, "^RichOre") then "OreNode_B"
			else nil
		if name and not ores:FindFirstChild(name .. "_" .. c.Name) then
			for _, folder in blockout:GetDescendants() do
				if folder.Name == "Ores" then
					for _, p in near(folder, c.Position, 5) do
						retire(p)
					end
				end
			end
			dress(c, name)
		end
	end
end

local secrets = pillars.Secrets
if not secrets:FindFirstChild("GlyphStone_A_GlyphStone") then
	dress(secrets.GlyphStone, "GlyphStone_A")
end
if not secrets:FindFirstChild("TreeShrine_A_TreeShrine") then
	dress(secrets.TreeShrine, "TreeShrine_A")
end

-- Rock spire: the collider stays, the strata go; the chest on top stays where it is
local spire = secrets.RockSpire :: BasePart
if not secrets:FindFirstChild("RockSpire_A_RockSpire") then
	for _, folder in blockout:GetDescendants() do
		if folder.Name == "Spire" then
			for _, p in near(folder, spire.Position, 9) do
				retire(p)
			end
		end
	end
	dress(spire, "RockSpire_A")
end

-- Vault: four colliders (back, two sides, lid) and the door
local back = secrets.VaultBack :: BasePart
if not secrets:FindFirstChild("Vault_A") then
	local lid = secrets.VaultLid :: BasePart
	local m = kit("Vault_A", CFrame.new(lid.Position.X, base(back).Y, lid.Position.Z), secrets, true)
	m.Name = "Vault_A"
	for _, p in { back, secrets.VaultSideW, secrets.VaultSideE, lid } do
		collider(p :: BasePart)
	end
	gap(m, { m, back, secrets.VaultSideW, secrets.VaultSideE, lid })
end
local door = pillars.Elements.VaultDoor :: BasePart
if not door:FindFirstChild("Kit") then
	local m = kit("VaultDoor_A", door.CFrame, door, true) -- pivot is the door's box centre
	m.Name = "Kit"
	collider(door)
end

local bramble = pillars.Elements.BrambleWall :: BasePart
if not pillars.Elements:FindFirstChild("BrambleWall_A_BrambleWall") then
	dress(bramble, "BrambleWall_A")
end

local list = {}
for name, n in counts do
	table.insert(list, name .. " " .. n)
end
table.sort(list)
return string.format(
	"placed %s; retired %d, hidden %d\n%s",
	table.concat(list, ", "),
	retired,
	hidden,
	table.concat(report, "\n")
)

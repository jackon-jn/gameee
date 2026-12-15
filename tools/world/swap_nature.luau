--!strict
-- Replaces the greybox trees, bushes and rocks in Map.Wilds.Foliage and Map.SpawnHub.Wilds with kit meshes
-- from ServerStorage.GameeeKit (built by assemble_kit.luau). Each greybox keeps its spot, height and footprint;
-- the kit model is grounded on the terrain and the greybox moves to ServerStorage.GreyboxBackup.
-- Run through Studio MCP execute_luau in Edit. Safe to run again: it only touches what is still greybox.

local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")

local KIT = SS:WaitForChild("GameeeKit")
local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS

local TREES = { "Oak_A", "Oak_B", "Oak_C", "Oak_A", "Pine_A", "Pine_B", "Oak_C", "Autumn_A" }
local BUSHES = { "Bush_A", "Bush_B", "Bush_C" }
local SMALL_ROCKS = { "RockCluster_A", "RockCluster_B" }
local BIG_ROCKS = { "Boulder_B", "Boulder_C", "Boulder_D" }
local LEAF = { Leaf = true, LeafDark = true, LeafAutumn = true, Pine = true }

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }

-- stable 0..1 number from a position, so a re-run picks the same variant
local function hash(p: Vector3, salt: number): number
	local n = math.sin(p.X * 12.9898 + p.Z * 78.233 + salt * 37.719) * 43758.5453
	return n - math.floor(n)
end

local function pick(list: { string }, p: Vector3, salt: number): string
	return list[math.floor(hash(p, salt) * #list) + 1]
end

-- lowest terrain point under a footprint, or nil when there is no terrain below
local function groundUnder(centre: Vector3, radius: number, top: number): number?
	local lowest: number? = nil
	for _, d in { Vector3.zero, Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local from = Vector3.new(centre.X, top, centre.Z) + d * radius
		local hit = workspace:Raycast(from, Vector3.new(0, -(top - centre.Y) - 60, 0), params)
		if hit then
			lowest = if lowest then math.min(lowest, hit.Position.Y) else hit.Position.Y
		end
	end
	return lowest
end

local function boundsOf(parts: { BasePart }): (Vector3, Vector3)
	local lo, hi = Vector3.one * 1e9, -Vector3.one * 1e9
	for _, p in parts do
		local cf, h = p.CFrame, p.Size / 2
		for _, s in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, 1) } do
			local a = cf * (h * s)
			local b = cf * (-h * s)
			lo = lo:Min(a):Min(b)
			hi = hi:Max(a):Max(b)
		end
	end
	return lo, hi
end

local function kitSize(name: string): Vector3
	local _, size = (KIT:FindFirstChild(name) :: Model):GetBoundingBox()
	return size
end

local function place(kitName: string, at: Vector3, yaw: number, scale: number, parent: Instance, oldName: string): Model
	local m = (KIT:FindFirstChild(kitName) :: Model):Clone()
	m.Name = oldName
	m:SetAttribute("KitAsset", kitName)
	m:ScaleTo(scale)
	m:PivotTo(CFrame.new(at) * CFrame.Angles(0, yaw, 0))
	local tint = 0.86 + hash(at, 9) * 0.24
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and LEAF[p.Name] then
			p.Color =
				Color3.new(math.min(p.Color.R * tint, 1), math.min(p.Color.G * tint, 1), math.min(p.Color.B * tint, 1))
		end
	end
	m.Parent = parent
	return m
end

local function retire(old: Instance)
	old:SetAttribute("From", old:GetFullName())
	old.Parent = backup
end

local function hasTags(inst: Instance): boolean
	if #CS:GetTags(inst) > 0 then
		return true
	end
	for _, d in inst:GetDescendants() do
		if #CS:GetTags(d) > 0 then
			return true
		end
	end
	return false
end

local counts = { trees = 0, bushes = 0, rocks = 0, skipped = 0, noGround = 0 }
local done = 0

local function swap(old: Instance)
	if old:GetAttribute("KitAsset") or hasTags(old) then
		counts.skipped += 1
		return
	end
	local parts: { BasePart } = {}
	if old:IsA("BasePart") then
		table.insert(parts, old)
	end
	for _, d in old:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		counts.skipped += 1
		return
	end
	local lo, hi = boundsOf(parts)
	local centre = (lo + hi) / 2
	local foot = math.max(hi.X - lo.X, hi.Z - lo.Z)
	local height = hi.Y - lo.Y
	local name = old.Name
	local parent = old.Parent :: Instance
	local kitName, scale, sink, radius
	if name == "Tree" then
		local trunk = old:FindFirstChild("Trunk") :: BasePart?
		local base = if trunk
			then trunk.Position - Vector3.new(0, trunk.Size.Y / 2, 0)
			else Vector3.new(centre.X, lo.Y, centre.Z)
		centre = Vector3.new(base.X, base.Y + 0.5, base.Z)
		kitName = pick(TREES, centre, 1)
		scale = math.clamp(height / kitSize(kitName).Y, 0.55, 1.5)
		sink, radius = 0, 1.2 * scale
		counts.trees += 1
	elseif name == "Bush" then
		kitName = pick(BUSHES, centre, 2)
		local k = kitSize(kitName)
		scale = math.clamp(foot / math.max(k.X, k.Z), 0.45, 2)
		centre = Vector3.new(centre.X, lo.Y, centre.Z)
		sink, radius = 0.3 * scale, foot * 0.3
		counts.bushes += 1
	else -- Boulder, RockGroup, Rock
		local small = foot < 8 and height < 5
		kitName = pick(if small then SMALL_ROCKS else BIG_ROCKS, centre, 3)
		local k = kitSize(kitName)
		scale = math.clamp(foot / math.max(k.X, k.Z), 0.3, 3)
		centre = Vector3.new(centre.X, lo.Y, centre.Z)
		sink, radius = 0.25 * scale, foot * 0.3
		counts.rocks += 1
	end
	local ground = groundUnder(centre, radius, hi.Y + 5)
	if not ground then
		counts.noGround += 1
	end
	-- terrain far below the greybox means it stands on a part (a ledge, paving): keep its own height
	local y = if ground and ground > centre.Y - 3 then math.min(ground, centre.Y + 1) else centre.Y
	y -= sink
	place(kitName, Vector3.new(centre.X, y, centre.Z), hash(centre, 4) * math.pi * 2, scale, parent, name)
	retire(old)
	done += 1
	if done % 40 == 0 then
		task.wait()
	end
end

local targets: { Instance } = {}
local NATURE = { Tree = true, Bush = true, Boulder = true, RockGroup = true, Rock = true }
local function walk(node: Instance)
	for _, d in node:GetChildren() do
		if hasTags(d) then
			continue -- gameplay pieces (the Sleeping Giant) stay as built
		elseif NATURE[d.Name] and (d:IsA("Model") or d:IsA("Folder") or d:IsA("BasePart")) then
			table.insert(targets, d)
		elseif d:IsA("Folder") then
			walk(d)
		end
	end
end
walk((workspace :: any).Map.Wilds.Foliage)
walk((workspace :: any).Map.SpawnHub.Wilds)
for _, t in targets do
	swap(t)
end

game:GetService("ChangeHistoryService"):SetWaypoint("Swap nature to kit meshes")
return string.format(
	"targets %d: trees %d, bushes %d, rocks %d, skipped %d, no terrain under %d",
	#targets,
	counts.trees,
	counts.bushes,
	counts.rocks,
	counts.skipped,
	counts.noGround
)

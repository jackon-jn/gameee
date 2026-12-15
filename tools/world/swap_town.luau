--!strict
-- Replaces the greybox houses in Map.SpawnHub.Greybox_Expansion.Buildings (KitPiece attribute) and the seven plaza
-- buildings with kit house meshes from ServerStorage.GameeeKit. Each keeps its spot and the side its door faced, and
-- all share one scale so doors match. Kit windows (Glow) get the NightGlow tag: glass by day, lit at night.
-- Greybox goes to ServerStorage.GreyboxBackup.Town. Run once through Studio MCP execute_luau in Edit.

local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")

local KIT = SS:WaitForChild("GameeeKit")
local SCALE = 0.85 -- the street plan was laid out for houses a little smaller than the kit's
local SINK = 0.4
local PLAZA: { [string]: string } = {
	Building1 = "House_A",
	Building2 = "House_E",
	Building3 = "House_C",
	Building4 = "House_E",
	Building5 = "House_B",
	Building6 = "House_E",
	Building7 = "House_A",
}
local WINDOW_DAY = Color3.fromRGB(70, 78, 88)
local WINDOW_NIGHT = Color3.fromRGB(255, 196, 110)

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("Town") or Instance.new("Folder")
old.Name = "Town"
old.Parent = backup

-- the greybox door is a 5x8x1 part; plaza buildings name theirs Door or DoorLantern
local function doorOf(m: Model): BasePart?
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local dims = { d.Size.X, d.Size.Y, d.Size.Z }
			table.sort(dims)
			local doorSized = math.abs(dims[1] - 1) < 0.2
				and math.abs(dims[2] - 5) < 0.2
				and math.abs(dims[3] - 8) < 0.2
			if doorSized or string.find(d.Name, "Door") then
				return d
			end
		end
	end
	return nil
end

-- kit fronts face local +Z; turn that toward the door, snapped to the greybox's own axes
local function facing(m: Model, centre: Vector3): number
	local z = m.WorldPivot.ZVector
	local pivotYaw = math.atan2(z.X, z.Z)
	local door = doorOf(m)
	if not door then
		return pivotYaw
	end
	local d = door.Position - centre
	local k = math.round((math.atan2(d.X, d.Z) - pivotYaw) / (math.pi / 2))
	return pivotYaw + k * math.pi / 2
end

local placed: { Model } = {}

local function swap(m: Model, kitName: string)
	local source = KIT:FindFirstChild(kitName) :: Model?
	assert(source, "no kit piece " .. kitName)
	local cf, size = m:GetBoundingBox()
	local centre = Vector3.new(cf.X, cf.Y - size.Y / 2, cf.Z)
	local yaw = facing(m, cf.Position)
	local house = source:Clone()
	house.Name = m.Name
	house:SetAttribute("KitAsset", kitName)
	house:ScaleTo(SCALE)
	local kcf = house:GetBoundingBox()
	local off = kcf.Position - house:GetPivot().Position
	house:PivotTo(
		CFrame.new(centre.X, centre.Y - SINK, centre.Z) * CFrame.Angles(0, yaw, 0) * CFrame.new(-off.X, 0, -off.Z)
	)
	for _, p in house:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Glow" then
			p.Material = Enum.Material.Glass
			p.Color = WINDOW_DAY
			p:SetAttribute("GlowColor", WINDOW_NIGHT)
			CS:AddTag(p, "NightGlow")
		end
	end
	house.Parent = m.Parent
	m:SetAttribute("From", m:GetFullName())
	m.Parent = old
	table.insert(placed, house)
end

for _, m in (workspace :: any).Map.SpawnHub.Greybox_Expansion.Buildings:GetChildren() do
	local piece = m:GetAttribute("KitPiece")
	if m:IsA("Model") and typeof(piece) == "string" and KIT:FindFirstChild(piece) then
		swap(m, piece)
	end
end
for name, piece in PLAZA do
	local m = (workspace :: any).Map.SpawnHub.Plaza:FindFirstChild(name)
	if m and m:IsA("Model") then
		swap(m, piece)
	end
end

-- report what needs a hand fix: a footprint corner over a drop, or two houses inside each other
local problems: { string } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local boxes: { { lo: Vector3, hi: Vector3, name: string } } = {}
for _, h in placed do
	local cf, size = h:GetBoundingBox()
	local bottom = cf.Y - size.Y / 2
	params.FilterDescendantsInstances = { h }
	local worst = 0
	for _, s in { Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) } do
		local corner = cf * Vector3.new(s.X * size.X * 0.4, 0, s.Y * size.Z * 0.4)
		local hit = workspace:Raycast(Vector3.new(corner.X, bottom + 6, corner.Z), Vector3.new(0, -60, 0), params)
		worst = math.max(worst, if hit then bottom - hit.Position.Y else 60)
	end
	if worst > 2 then
		table.insert(problems, string.format("%s floats %.1f at (%.0f, %.0f)", h.Name, worst, cf.X, cf.Z))
	end
	local half = (cf.RightVector * size.X / 2):Abs() + (cf.LookVector * size.Z / 2):Abs()
	table.insert(boxes, { lo = cf.Position - half, hi = cf.Position + half, name = h.Name })
end
for i = 1, #boxes do
	for j = i + 1, #boxes do
		local a, b = boxes[i], boxes[j]
		local ox = math.min(a.hi.X, b.hi.X) - math.max(a.lo.X, b.lo.X)
		local oz = math.min(a.hi.Z, b.hi.Z) - math.max(a.lo.Z, b.lo.Z)
		if ox > 2 and oz > 2 then
			table.insert(problems, string.format("%s overlaps %s by %.1f x %.1f", a.name, b.name, ox, oz))
		end
	end
end

game:GetService("ChangeHistoryService"):SetWaypoint("Swap town to kit houses")
return string.format("%d houses placed\n%s", #placed, table.concat(problems, "\n"))

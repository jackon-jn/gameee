--!strict
-- Dresses the ground from ServerStorage.GameeeKit into Map.Wilds.GroundCover: grass tufts, flowers, mushrooms and
-- stumps around every kit tree, reeds on low river and lake banks, lily pads on the lake. Each piece sits on bare
-- terrain (never on paths, buildings or water) and does not collide. Glow flowers get NightGlow.
-- Run once through Studio MCP execute_luau in Edit.

local CS = game:GetService("CollectionService")
local KIT = game:GetService("ServerStorage"):WaitForChild("GameeeKit")
local map = (workspace :: any).Map
assert(not map.Wilds:FindFirstChild("GroundCover"), "ground cover already placed")

local rng = Random.new(2026)
local folder = Instance.new("Folder")
folder.Name = "GroundCover"
folder.Parent = map.Wilds

local counts: { [string]: number } = {}
local GLOW = Color3.fromRGB(120, 220, 255)

local function bare(x: number, z: number, fromY: number, ignore: { Instance }): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -60, 0), params)
	if hit and hit.Instance == workspace.Terrain and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.8 then
		return hit
	end
	return nil
end

local function place(name: string, at: Vector3, scale: number)
	local m = (KIT:FindFirstChild(name) :: Model):Clone()
	m:SetAttribute("KitAsset", name)
	if math.abs(scale - 1) > 0.01 then
		m:ScaleTo(scale)
	end
	m:PivotTo(CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0))
	local solid = name == "Stump_A"
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = solid
			p.CanQuery = solid
			p.CanTouch = false
			p.CastShadow = solid
			if p.Name == "PetalGlow" then
				p:SetAttribute("GlowColor", GLOW)
				CS:AddTag(p, "NightGlow")
			end
		end
	end
	m.Parent = folder
	counts[name] = (counts[name] or 0) + 1
end

-- 1. Around trees: two to three pieces each, mostly grass and flowers.
local function pick(isOak: boolean): string
	local r = rng:NextNumber()
	if r < 0.35 then
		return "GrassTuft_A"
	elseif r < 0.6 then
		return "GrassTuft_B"
	elseif r < 0.8 then
		return "Flowers_A"
	elseif r < 0.88 then
		return "Flowers_Glow"
	elseif r < 0.96 and isOak then
		return "Mushrooms_A"
	end
	return "Stump_A"
end

local trees: { Model } = {}
for _, m in map:GetDescendants() do
	local k = m:GetAttribute("KitAsset")
	if m:IsA("Model") and typeof(k) == "string" and (k:match("^Oak") or k:match("^Pine") or k:match("^Autumn")) then
		table.insert(trees, m)
	end
end
for _, tree in trees do
	local base = tree:GetPivot().Position
	local isOak = (tree:GetAttribute("KitAsset") :: string):match("^Oak") ~= nil
	for _ = 1, rng:NextInteger(2, 3) do
		local a, r = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(5, 13)
		local x, z = base.X + math.cos(a) * r, base.Z + math.sin(a) * r
		local hit = bare(x, z, base.Y + 8, { tree, folder })
		if hit then
			local name = pick(isOak)
			place(
				name,
				hit.Position - Vector3.new(0, 0.3, 0),
				if name == "Stump_A" then 0.6 else rng:NextNumber(0.9, 1.4)
			)
		end
	end
end

-- 2. Banks: sample the water band on an 8-stud grid; low ground beside water gets reeds, lake water lily pads.
local lakeLo, lakeHi = Vector3.one * math.huge, -Vector3.one * math.huge
for _, p in map.SpawnHub.Lake:GetDescendants() do
	if p:IsA("BasePart") then
		lakeLo, lakeHi = lakeLo:Min(p.Position), lakeHi:Max(p.Position)
	end
end
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
local STEP = 8
local grid: { [number]: { [number]: RaycastResult } } = {}
for x = -500, 650, STEP do
	grid[x] = {}
	for z = -390, 230, STEP do
		local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -600, 0), terrainOnly)
		if hit then
			grid[x][z] = hit
		end
	end
end
local function waterNear(x: number, z: number): RaycastResult?
	for _, d in { { STEP, 0 }, { -STEP, 0 }, { 0, STEP }, { 0, -STEP } } do
		local row = grid[x + d[1]]
		local n = row and row[z + d[2]]
		if n and n.Material == Enum.Material.Water then
			return n
		end
	end
	return nil
end
local function groundNear(x: number, z: number): boolean
	for _, d in { { STEP, 0 }, { -STEP, 0 }, { 0, STEP }, { 0, -STEP } } do
		local row = grid[x + d[1]]
		local n = row and row[z + d[2]]
		if n and n.Material ~= Enum.Material.Water then
			return true
		end
	end
	return false
end
for x, row in grid do
	for z, hit in row do
		local jx, jz = x + rng:NextNumber(-3, 3), z + rng:NextNumber(-3, 3)
		if hit.Material ~= Enum.Material.Water then
			local w = waterNear(x, z)
			if w and hit.Position.Y - w.Position.Y < 3 and rng:NextNumber() < 0.3 then
				local spot = bare(jx, jz, hit.Position.Y + 20, { folder })
				if spot then
					place("Reeds_A", spot.Position - Vector3.new(0, 0.5, 0), rng:NextNumber(0.8, 1.3))
				end
			end
		elseif
			x >= lakeLo.X - 20
			and x <= lakeHi.X + 20
			and z >= lakeLo.Z - 20
			and z <= lakeHi.Z + 20
			and groundNear(x, z)
			and rng:NextNumber() < 0.35
		then
			place("LilyPads_A", Vector3.new(jx, hit.Position.Y + 0.05, jz), rng:NextNumber(0.8, 1.2))
		end
	end
end

game:GetService("ChangeHistoryService"):SetWaypoint("Place ground cover")
local parts = 0
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
local list = {}
for k, v in counts do
	table.insert(list, k .. " " .. v)
end
table.sort(list)
return string.format(
	"trees %d, pieces %d, parts %d: %s",
	#trees,
	#folder:GetChildren(),
	parts,
	table.concat(list, ", ")
)

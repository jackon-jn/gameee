--!strict
-- Puts the HubLandmarksKit meshes (art/hub_landmarks) into the hub's greybox landmarks:
-- BookTower and Crest_LibrarySpire (tag Skyline): the mesh goes in as child Model "Kit"; the greybox stays, hidden,
--   in a child Folder "Impostor" that Ambience/Skyline.luau draws at low graphics quality (as swap_landmarks does).
-- GiantBook: the greybox goes to ServerStorage.GreyboxBackup.HubLandmarks.
-- FinestPlinth parts (Forge and Finest read their tag, Place attribute and Position): stay, invisible and
--   non-colliding, with a Plinth_A beside each, stretched in Y to the part's height plus the mesh's 0.2 cap.
-- TrainingDummy models (TrainingYard reads Humanoid, HumanoidRootPart and Head): every part stays, invisible, and
--   keeps its collision; the mesh goes in as child Model "Kit", visual only, its target facing where players stand.
-- Run once through Studio MCP execute_luau in Edit; anything already swapped is skipped.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local hub = (workspace :: any).Map.SpawnHub
local CAP = 0.2 -- the plinth mesh's gold cap stands this far above the old part's top
local EMBED = 0.1 -- how far a grounded mesh sinks into what it stands on

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("HubLandmarks") or Instance.new("Folder")
old.Name = "HubLandmarks"
old.Parent = backup

local counts: { [string]: number } = {}

local function partsOf(root: Instance): { BasePart }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function kit(name: string, cf: CFrame, parent: Instance, newName: string?): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m.Name = newName or name
	m:SetAttribute("KitAsset", name)
	m:PivotTo(cf)
	m.Parent = parent
	counts[name] = (counts[name] or 0) + 1
	return m
end

-- Lowest colliding ground under a footprint (centre and four points at radius), or nil.
local function groundUnder(at: Vector3, radius: number, exclude: { Instance }): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	local low: number? = nil
	for _, o in { Vector3.zero, Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local hit = workspace:Raycast(at + o * radius + Vector3.yAxis * 6, Vector3.new(0, -40, 0), params)
		if hit then
			low = math.min(low or math.huge, hit.Position.Y)
		end
	end
	return low
end

local function quiet(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

-- Folders and Models the greybox left empty.
local function sweep(root: Instance)
	for _, c in root:GetChildren() do
		if (c:IsA("Folder") or c:IsA("Model")) and c.Name ~= "Kit" and c.Name ~= "Impostor" then
			sweep(c)
			if #c:GetChildren() == 0 then
				c:Destroy()
			end
		end
	end
end

for _, l in
	{
		{ model = hub.BackgroundVista.BookTower, asset = "BookTower_A", at = Vector3.new(-680.77, 0, -1503.12) },
		{
			model = hub.Greybox_Expansion.Buildings.Crest_LibrarySpire,
			asset = "LibrarySpire_A",
			at = Vector3.new(0, 82, 366),
		},
	}
do
	local model: Model = l.model
	if model:FindFirstChild("Kit") then
		continue
	end
	local folder = Instance.new("Folder")
	folder.Name = "Impostor"
	for _, p in partsOf(model) do
		p:SetAttribute("Transparency", p.Transparency)
		quiet(p)
		p.Parent = folder
	end
	folder.Parent = model
	sweep(model)
	local m = kit(l.asset, CFrame.new(l.at), model, "Kit")
	for _, p in partsOf(m) do
		p.Anchored = true
		if p:IsA("MeshPart") then
			p.RenderFidelity = Enum.RenderFidelity.Precise -- Automatic shows the coarsest LOD past 500 studs
		end
	end
end

local book: Model = hub.Vista.GiantBook
if not book:FindFirstChild("Kit") then
	for _, p in partsOf(book) do
		assert(#CS:GetTags(p) == 0, p:GetFullName() .. " has a tag")
		p:SetAttribute("From", p:GetFullName())
		p.Parent = old
	end
	sweep(book)
	kit("GiantBook_A", CFrame.new(0, 46.6, 225), book, "Kit")
end

local plinthKit = KIT:FindFirstChild("Plinth_A") :: Model
local _, plinthSize = plinthKit:GetBoundingBox()
for _, plinth in CS:GetTagged("FinestPlinth") do
	if not (plinth:IsA("BasePart") and plinth:IsDescendantOf(workspace)) or plinth.Transparency >= 1 then
		continue
	end
	-- The greybox part sinks 1 stud into the terrain; the mesh stands on it, so its moulded foot shows.
	local foot = plinth.Position - Vector3.new(0, plinth.Size.Y / 2, 0)
	local base = (groundUnder(foot, 0.35 * plinthSize.X, { plinth }) or foot.Y) - EMBED
	local k = (foot.Y + plinth.Size.Y + CAP - base) / plinthSize.Y
	local m = kit("Plinth_A", CFrame.new(foot.X, base, foot.Z), plinth.Parent :: Instance)
	m.Name = "Plinth_A_" .. plinth.Name
	for _, p in partsOf(m) do
		local pos = p.Position
		p.Size = Vector3.new(p.Size.X, p.Size.Y * k, p.Size.Z)
		p.CFrame = p.CFrame.Rotation + Vector3.new(pos.X, base + (pos.Y - base) * k, pos.Z)
	end
	quiet(plinth)
end

for _, dummy in CS:GetTagged("TrainingDummy") do
	if not (dummy:IsA("Model") and dummy:IsDescendantOf(workspace)) or dummy:FindFirstChild("Kit") then
		continue
	end
	local base = dummy:FindFirstChild("Base")
	assert(base and base:IsA("BasePart"), dummy:GetFullName() .. " has no Base")
	-- The mesh's target faces its local +X. Each greybox faced its LookVector (the vista dummies aim at the spawn),
	-- except the yard's, which faced west, away from the yard's open east side.
	local front = if dummy.Parent and dummy.Parent.Name == "TrainingYard"
		then -base.CFrame.LookVector
		else base.CFrame.LookVector
	local at = base.Position - Vector3.new(0, base.Size.Y / 2, 0)
	local m = kit("TrainingDummy_A", CFrame.fromMatrix(at, front, Vector3.yAxis), dummy, "Kit")
	for _, p in partsOf(m) do
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	local ground = groundUnder(at, 1, { dummy })
	if ground then
		local cf, size = m:GetBoundingBox()
		dummy:PivotTo(dummy:GetPivot() + Vector3.yAxis * (ground - EMBED - (cf.Position.Y - size.Y / 2)))
	end
	for _, p in dummy:GetChildren() do
		if p:IsA("BasePart") then
			p.Transparency = 1
			p.CastShadow = false
			if p.Name == "Arms" or p.Name == "Plate" then
				p.CanCollide = false -- the greybox arms and plate ran along X, out past the mesh's 3-stud depth
			end
		end
	end
end

local out = {}
for name, n in counts do
	table.insert(out, name .. " " .. n)
end
table.sort(out)
return "placed " .. table.concat(out, ", ")

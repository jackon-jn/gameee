--!strict
-- Clears the first hub layout for the Unwritten hub (docs/MVP-SPEC.md, "The Unwritten hub"). Run once through Studio
-- MCP execute_luau in Edit, before unwritten_greybox.luau. Old districts, and every top-level piece of Blockout and
-- Greybox_Expansion whose centre stands on the town floor, move to ServerStorage.MapArchive.SpawnHubOld with their
-- tags removed (listed in the attribute ArchivedTags, so no system finds them there). Pieces the new layout keeps
-- (dummies, the bell, the hub waystone, intro cameras, the forge star landing, rune 3) move to SpawnHub._Carry with
-- Carried = true; unwritten_greybox.luau places them. Never deletes.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local hub = (workspace :: any).Map.SpawnHub :: Folder
local archiveRoot: Instance = SS:FindFirstChild("MapArchive") or Instance.new("Folder")
archiveRoot.Name = "MapArchive"
archiveRoot.Parent = SS
assert(archiveRoot:FindFirstChild("SpawnHubOld") == nil, "already archived: SpawnHubOld exists")
local archive = Instance.new("Folder")
archive.Name = "SpawnHubOld"
archive.Parent = archiveRoot

local carry = Instance.new("Folder")
carry.Name = "_Carry"
carry.Parent = hub

-- The town floor (docs: x -200 to 200, z -78 to 125); pieces south of z 120 belong to the cliff and the vista path.
local function onTownFloor(inst: Instance): boolean
	local pos: Vector3
	if inst:IsA("BasePart") then
		pos = inst.Position
	elseif inst:IsA("Model") then
		pos = inst:GetBoundingBox().Position
	else
		local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, d in inst:GetDescendants() do
			if d:IsA("BasePart") then
				mn, mx = mn:Min(d.Position), mx:Max(d.Position)
			end
		end
		if mn.X > mx.X then
			return false
		end
		pos = (mn + mx) / 2
	end
	return math.abs(pos.X) <= 210 and pos.Z > -79 and pos.Z < 120 and pos.Y < 45
end

local counts = { archived = 0, untagged = 0, carried = 0 }

local function stripTags(root: Instance)
	for _, inst in { root, unpack(root:GetDescendants()) } do
		local tags = CS:GetTags(inst)
		if #tags > 0 then
			inst:SetAttribute("ArchivedTags", table.concat(tags, ","))
			for _, tag in tags do
				CS:RemoveTag(inst, tag)
			end
			counts.untagged += 1
		end
	end
end

local function archiveOne(inst: Instance, group: string)
	local folder: Instance = archive:FindFirstChild(group) or Instance.new("Folder")
	folder.Name = group
	folder.Parent = archive
	inst:SetAttribute("ArchivedFrom", inst:GetFullName())
	stripTags(inst)
	inst.Parent = folder
	counts.archived += 1
end

local function carryOne(inst: Instance?)
	if inst then
		inst:SetAttribute("Carried", true)
		inst:SetAttribute("CarriedFrom", inst:GetFullName())
		inst.Parent = carry
		counts.carried += 1
	end
end

-- 1. Pieces the new layout keeps.
local yard = hub:FindFirstChild("TrainingYard")
if yard then
	for _, name in { "Dummy1", "Dummy2", "Dummy3", "DummyCounter" } do
		carryOne(yard:FindFirstChild(name))
	end
end
local vista = hub:FindFirstChild("Vista")
carryOne(vista and vista:FindFirstChild("BellFrame"))
for _, name in { "IntroCamera1", "IntroCamera2", "IntroCamera3" } do
	carryOne(vista and vista:FindFirstChild(name))
end
local blockout = hub:FindFirstChild("Blockout")
carryOne(blockout and blockout:FindFirstChild("Waystone_Vista"))
local landings = hub:FindFirstChild("StarLandings")
carryOne(landings and landings:FindFirstChild("StarLanding2"))
local wilds = hub:FindFirstChild("Wilds")
carryOne(wilds and wilds:FindFirstChild("HiddenRune3"))

-- 2. Whole old districts.
for _, name in { "Plaza", "Forge", "Market", "TrainingYard", "ForgeQuarter" } do
	local f = hub:FindFirstChild(name)
	if f then
		archiveOne(f, name)
	end
end
-- The old spawn on the vista (the new one is the Spawn Terrace) and the old gate arch at the bridge head.
local oldSpawn = vista and vista:FindFirstChild("SpawnLocation")
if oldSpawn then
	archiveOne(oldSpawn, "Vista")
end
local bridge = hub:FindFirstChild("Bridge")
if bridge then
	for _, c in bridge:GetChildren() do
		if c.Name:sub(1, 4) == "Gate" then
			archiveOne(c, "BridgeGate")
		end
	end
end

-- 3. Town-floor pieces of the mixed folders.
for _, name in { "Blockout", "Greybox_Expansion" } do
	local f = hub:FindFirstChild(name)
	if f then
		for _, c in f:GetChildren() do
			if c:IsA("Folder") then
				for _, cc in c:GetChildren() do
					if onTownFloor(cc) then
						archiveOne(cc, name .. "." .. c.Name)
					end
				end
			elseif onTownFloor(c) then
				archiveOne(c, name)
			end
		end
	end
end

return string.format(
	"archived %d pieces (%d tagged instances untagged), carried %d",
	counts.archived,
	counts.untagged,
	counts.carried
)

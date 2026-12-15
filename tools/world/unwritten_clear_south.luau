--!strict
-- Clears the old town off the cliff south of the Unwritten hub (user, 2026-12-15): the old Arrival Vista and its
-- DescentPath, the cliff houses, spire, stairs and retaining walls, and the cliff Blockout. Run once through Studio MCP
-- execute_luau in Edit, after unwritten_greybox.luau and unwritten_dress.luau. Everything moves to
-- ServerStorage.MapArchive.SpawnHubSouth with its tags removed (listed in the attribute ArchivedTags, so no system finds
-- it there). Kept: the Lake playground (fog bridge, zipline, leap spot) with stair S14 up from the town, and the bridge
-- gate and riverside dock north of the town. Never deletes.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local hub = (workspace :: any).Map.SpawnHub
local expansion = hub.Greybox_Expansion
local archiveRoot = SS:FindFirstChild("MapArchive") :: Folder
assert(archiveRoot, "MapArchive missing: run unwritten_archive.luau first")
assert(archiveRoot:FindFirstChild("SpawnHubSouth") == nil, "already archived: SpawnHubSouth exists")
local archive = Instance.new("Folder")
archive.Name = "SpawnHubSouth"
archive.Parent = archiveRoot

local counts = { archived = 0, untagged = 0 }

local function stripTags(inst: Instance)
	local tags = CS:GetTags(inst)
	if #tags > 0 then
		inst:SetAttribute("ArchivedTags", table.concat(tags, ","))
		for _, tag in tags do
			CS:RemoveTag(inst, tag)
		end
		counts.untagged += 1
	end
end

local function archiveOne(inst: Instance, into: Instance)
	inst:SetAttribute("ArchivedFrom", inst:GetFullName())
	stripTags(inst)
	for _, d in inst:GetDescendants() do
		stripTags(d)
	end
	inst.Parent = into
	counts.archived += 1
end

archiveOne(hub.Vista, archive)
archiveOne(hub.Blockout, archive)
for _, name in { "Arrival", "Buildings", "Walls", "CrestOverlooks", "ProcessionalRunner" } do
	archiveOne(expansion[name], archive)
end
local stairs = Instance.new("Folder")
stairs.Name = "Stairs"
stairs.Parent = archive
for _, flight in expansion.Stairs:GetChildren() do
	if flight.Name ~= "S14_PlazaToEastShelf" then
		archiveOne(flight, stairs)
	end
end

-- The star landing that was on the vista now names the shelf it stands on.
for _, spot in CS:GetTagged("StarLanding") do
	if spot:GetAttribute("Label") == "the vista" then
		spot:SetAttribute("Label", "the lake shelf")
	end
end

return string.format("archived %d groups, untagged %d instances", counts.archived, counts.untagged)

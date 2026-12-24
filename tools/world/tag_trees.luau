--!strict
-- Marks the open world's grown trees as choppable (docs/MVP-SPEC.md, "Gathering"): the `ChopTree` tag plus `Kind` and
-- `Radius` attributes, by the kit model's name in MiningConfig.TREES. `Radius` is measured at chest height, because the
-- kit's own `TR` includes the roots. Saplings (scale under GROWN) and trees with no trunk at that height are left out,
-- and lose the mark if they had it. A tree whose parts were set down on reshaped ground while its pivot stayed at the
-- old height gets its pivot back at the ground: the Mining systems take the pivot for the foot of the tree.
-- Nothing moves and no part changes; a second run gives the same result.
-- Run in Edit through Studio MCP execute_luau, holding the place's Studio lock, after MiningConfig is synced:
-- require(ServerStorage.WorldTools.tag_trees:Clone()) returns the report. Read it, then save the place.

local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")

local MiningConfig = require(RS:WaitForChild("Shared"):WaitForChild("MiningConfig")) :: any

local GROWN = 0.6 -- WorldFoliage grows trees at 0.9 to 1.35 and saplings at 0.3 to 0.45
local CHEST = 3 -- as in the Mining systems: where the axe and the sweet spot meet the trunk
local SIDES = 8
local FAR = 40 -- wider than any trunk
local OFF = 1 -- a pivot further than this from the ground is an old one

local clusters = (workspace :: any).Map.OpenWorld.FoliageClusters
local tagged: { [string]: number } = {}
local saplings, noRadius, seated = 0, 0, 0

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { workspace.Terrain }

-- Puts the pivot at the ground under the tree's own trunk; true when it was off.
local function seat(tree: Model): boolean
	local bark = (tree:FindFirstChild("Bark") or tree:FindFirstChild("Charred")) :: BasePart?
	if not bark then
		return false
	end
	local pivot = tree:GetPivot()
	local from = Vector3.new(pivot.X, bark.Position.Y, pivot.Z)
	local hit = workspace:Raycast(from, Vector3.new(0, -bark.Size.Y, 0), ground)
	if not hit or math.abs(hit.Position.Y - pivot.Y) <= OFF then
		return false
	end
	tree.WorldPivot = pivot + Vector3.new(0, hit.Position.Y - pivot.Y, 0)
	return true
end

-- The middle one of the trunk's radii seen from SIDES sides; nil when fewer than half of the rays meet it.
local function trunk(tree: Model): number?
	params.FilterDescendantsInstances = { tree }
	local middle = tree:GetPivot().Position + Vector3.new(0, CHEST, 0)
	local radii: { number } = {}
	for side = 1, SIDES do
		local angle = side * 2 * math.pi / SIDES
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * FAR
		local hit = workspace:Raycast(middle + out, -out, params)
		if hit then
			table.insert(radii, FAR - hit.Distance)
		end
	end
	table.sort(radii)
	return if #radii * 2 >= SIDES then radii[math.ceil(#radii / 2)] else nil
end

for index, tree in clusters:GetDescendants() do
	if index % 5000 == 0 then
		task.wait()
	end
	local kind = tree:IsA("Model") and MiningConfig.TREES[tree.Name]
	if not kind then
		continue
	end
	local grown = tree:GetScale() >= GROWN
	if grown and seat(tree) then
		seated += 1
	end
	local radius = if grown then trunk(tree) else nil
	if radius then
		tree:SetAttribute("Kind", kind)
		tree:SetAttribute("Radius", radius)
		CS:AddTag(tree, MiningConfig.TREE_TAG)
		tagged[kind] = (tagged[kind] or 0) + 1
	else
		CS:RemoveTag(tree, MiningConfig.TREE_TAG)
		if grown then
			noRadius += 1
		else
			saplings += 1
		end
	end
end

return { tagged = tagged, saplings = saplings, noRadius = noRadius, seated = seated }

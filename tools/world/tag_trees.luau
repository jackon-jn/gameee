--!strict
-- Marks the open world's grown trees as choppable (docs/MVP-SPEC.md, "Gathering"): the `ChopTree` tag plus `Kind` and
-- `Radius` attributes, by the kit model's name in MiningConfig.TREES. `Radius` is measured at chest height, because the
-- kit's own `TR` includes the roots. Saplings (scale under GROWN) and trees with no trunk at that height are left out,
-- and lose the mark if they had it. Nothing moves and no part changes; a second run gives the same result.
-- Run in Edit through Studio MCP execute_luau, holding the place's Studio lock, after MiningConfig is synced:
-- require(ServerStorage.WorldTools.tag_trees:Clone()) returns the report. Read it, then save the place.

local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")

local MiningConfig = require(RS:WaitForChild("Shared"):WaitForChild("MiningConfig")) :: any

local GROWN = 0.6 -- WorldFoliage grows trees at 0.9 to 1.35 and saplings at 0.3 to 0.45
local CHEST = 3 -- as in the Mining systems: where the axe and the sweet spot meet the trunk
local SIDES = 8
local FAR = 40 -- wider than any trunk

local clusters = (workspace :: any).Map.OpenWorld.FoliageClusters
local tagged: { [string]: number } = {}
local saplings, noRadius = 0, 0

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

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

return { tagged = tagged, saplings = saplings, noRadius = noRadius }

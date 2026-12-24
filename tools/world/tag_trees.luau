--!strict
-- Marks the open world's grown trees as choppable (docs/MVP-SPEC.md, "Gathering"): the `ChopTree` tag plus `Kind` and
-- `Radius` attributes, by the kit model's name in MiningConfig.TREES. Saplings (scale under GROWN) and trees with no
-- trunk radius are left out, and lose the mark if they had it. Nothing moves and no part changes; a second run gives
-- the same result.
-- Run in Edit through Studio MCP execute_luau, holding the place's Studio lock, after MiningConfig is synced:
-- require(ServerStorage.WorldTools.tag_trees:Clone()) returns the report. Read it, then save the place.

local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")

local MiningConfig = require(RS:WaitForChild("Shared"):WaitForChild("MiningConfig")) :: any

local GROWN = 0.6 -- WorldFoliage grows trees at 0.9 to 1.35 and saplings at 0.3 to 0.45

local clusters = (workspace :: any).Map.OpenWorld.FoliageClusters
local tagged: { [string]: number } = {}
local saplings, noRadius = 0, 0

for _, tree in clusters:GetDescendants() do
	local kind = tree:IsA("Model") and MiningConfig.TREES[tree.Name]
	if not kind then
		continue
	end
	local radius = tree:GetAttribute("TR")
	local grown = tree:GetScale() >= GROWN
	if grown and type(radius) == "number" then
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

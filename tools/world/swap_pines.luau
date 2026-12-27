--!strict
-- Swaps every planted WindsweptPine in the built open world for the kit's Oak_B, in place, so the arrival view shows one
-- tree family without replanting (a WorldFoliage rerun would undo what later passes moved). The oak takes the pine's
-- pivot, scale, colours, materials, flags, tags and attributes; a choppable one gets `Radius` measured on its own trunk,
-- as tag_trees does. Pines are kept in ServerStorage.MapArchive.SwapPines; MODE = "Revert" puts them back.
-- Run in Edit through Studio MCP execute_luau, holding the place's Studio lock, then save the place.

local MODE = "Apply" -- "Apply" or "Revert"

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local clusters = (workspace :: any).Map.OpenWorld.FoliageClusters
local mapArchive = SS:FindFirstChild("MapArchive") or Instance.new("Folder")
mapArchive.Name, mapArchive.Parent = "MapArchive", SS
local archive = mapArchive:FindFirstChild("SwapPines") or Instance.new("Folder")
archive.Name, archive.Parent = "SwapPines", mapArchive

if MODE == "Revert" then
	local back = 0
	local oaks: { [number]: Instance } = {}
	for _, d in clusters:GetDescendants() do
		local id = d:GetAttribute("PineSwap")
		if id and d.Name == "Oak_B" then
			oaks[id] = d
		end
	end
	for _, pine in archive:GetChildren() do
		local id = pine:GetAttribute("PineSwap") :: number
		local oak = oaks[id]
		if oak then
			pine.Parent = oak.Parent
			pine:SetAttribute("PineSwap", nil)
			oak:Destroy()
			back += 1
		end
	end
	return `swap_pines reverted {back}, {#archive:GetChildren()} left in the archive`
end

local kit: Model? = nil
for _, name in { "FoliageKit", "GameeeKit" } do
	kit = kit or (SS:WaitForChild(name):FindFirstChild("Oak_B") :: Model?)
end
local oakKit = assert(kit, "swap_pines: no kit model Oak_B")

local CHEST, SIDES, FAR = 3, 8, 40 -- as in tag_trees
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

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

local function carry(from: Instance, to: Instance)
	for name, value in from:GetAttributes() do
		to:SetAttribute(name, value)
	end
	for _, tag in CS:GetTags(from) do
		CS:AddTag(to, tag)
	end
end

local pines: { Model } = {}
for _, d in clusters:GetDescendants() do
	if d:IsA("Model") and d.Name == "WindsweptPine" then
		table.insert(pines, d)
	end
end

local swapped, choppable, noRadius = 0, 0, 0
for i, pine in pines do
	local oak = oakKit:Clone()
	oak:ScaleTo(pine:GetScale())
	oak:PivotTo(pine:GetPivot())
	carry(pine, oak)
	for _, part in oak:GetChildren() do
		if part:IsA("BasePart") then
			-- the pine has no LeafDark: the oak's inner clumps keep the kit's darker colour
			local old = pine:FindFirstChild(if part.Name == "LeafDark" then "Leaf" else part.Name) :: BasePart?
			if old then
				if part.Name ~= "LeafDark" then
					part.Color = old.Color
					carry(old, part)
				end
				part.Material, part.MaterialVariant = old.Material, old.MaterialVariant
				part.CastShadow, part.CanCollide = old.CastShadow, old.CanCollide
				part.CanQuery, part.CanTouch = old.CanQuery, old.CanTouch
				part.CollisionGroup, part.Anchored = old.CollisionGroup, old.Anchored
			end
		end
	end
	oak:SetAttribute("PineSwap", i)
	oak.Parent = pine.Parent
	if CS:HasTag(oak, "ChopTree") then
		choppable += 1
		local radius = trunk(oak)
		if radius then
			oak:SetAttribute("Radius", radius)
		else
			noRadius += 1 -- keeps the pine's radius; tag_trees would unmark it
		end
	end
	pine:SetAttribute("PineSwap", i)
	pine.Parent = archive
	swapped += 1
	if i % 50 == 0 then
		task.wait()
	end
end

return `swap_pines {swapped} of {#pines} swapped, {choppable} choppable, {noRadius} without a measured radius`

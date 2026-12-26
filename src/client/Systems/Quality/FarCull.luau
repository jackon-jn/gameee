--!strict
-- Far culling for this client only: a small model under a CULL_TAGS folder fades out past the tier's cull distance, by
-- LocalTransparencyModifier, so nothing moves or is destroyed. A model with a part over CULL_SIZE (a tree) stays, except
-- under a FarCullPlants root, where the tier may hide it much farther out.
-- shortcut: lights and particles of a hidden model keep showing (FarCullPlants holds only Models and MeshParts); turn
-- them off with it before tagging anything that has some.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local STEP = 0.25
local SIZE, FADE = VisualDirection.CULL_SIZE, VisualDirection.CULL_FADE

type Unit = { parts: { [BasePart]: number }, big: number, at: Vector3, hidden: number, plant: boolean }

local units: { [Instance]: Unit } = {}
local home: { [BasePart]: Instance } = {} -- part -> the model it was filed under
local roots: { [Instance]: { RBXScriptConnection } } = {}
local from: number? = nil
local trees: number? = nil

local function large(part: BasePart): number
	return if math.max(part.Size.X, part.Size.Y, part.Size.Z) > SIZE then 1 else 0
end

local function add(root: Instance, instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	-- the model inside the tagged root; a part loose in the root stands alone, so a wide root never hides as one
	local model: Instance = instance:FindFirstAncestorWhichIsA("Model") or instance
	if not model:IsDescendantOf(root) then
		model = instance
	end
	local unit = units[model]
	if not unit then
		local plant = CollectionService:HasTag(root, "FarCullPlants")
		unit = { parts = {}, big = 0, at = instance.Position, hidden = 0, plant = plant }
		units[model] = unit
	end
	local made = unit :: Unit
	-- a tree folder may sit inside a FarCull folder: whichever root files the part first, it is a tree
	made.plant = made.plant or CollectionService:HasTag(root, "FarCullPlants")
	if not home[instance] then
		home[instance] = model
		made.parts[instance] = large(instance)
		made.big += made.parts[instance]
		instance.LocalTransparencyModifier = if made.big > 0 and not made.plant then 0 else made.hidden
	end
end

local function remove(instance: Instance)
	if not instance:IsA("BasePart") or not home[instance] then
		return
	end
	local model = home[instance]
	local unit = units[model]
	home[instance] = nil
	unit.big -= unit.parts[instance]
	unit.parts[instance] = nil
	instance.LocalTransparencyModifier = 0
	if not next(unit.parts) then
		units[model] = nil
	end
end

local function watch(root: Instance)
	if roots[root] then
		return
	end
	roots[root] = {
		root.DescendantAdded:Connect(function(descendant)
			add(root, descendant)
		end),
		root.DescendantRemoving:Connect(remove),
	}
	for _, descendant in root:GetDescendants() do
		add(root, descendant)
	end
end

-- A tagged root that streams out or loses its tag: its own DescendantRemoving never fires.
local function unwatch(root: Instance)
	local connections = roots[root]
	if not connections then
		return
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	roots[root] = nil
	for _, descendant in root:GetDescendants() do
		remove(descendant)
	end
end

local dirty = false -- `set` was called since the last pass: something may still be faded out

local function update()
	local camera = workspace.CurrentCamera
	if not camera or not (from or trees or dirty) then
		return
	end
	dirty = false
	local eye = camera.CFrame.Position
	for _, unit in units do
		local hidden = 0
		local start = if unit.big == 0 then from elseif unit.plant then trees else nil
		if start then
			-- tenths, so a standing camera writes nothing
			hidden = math.floor(math.clamp(((unit.at - eye).Magnitude - start) / FADE, 0, 1) * 10) / 10
		end
		if hidden ~= unit.hidden then
			unit.hidden = hidden
			for part in unit.parts do
				part.LocalTransparencyModifier = hidden
			end
		end
	end
end

local FarCull = {}

-- The distances past which small scenery and plant-folder trees fade out; nil shows them again.
function FarCull.set(distance: number?, treeDistance: number?)
	from, trees, dirty = distance, treeDistance, true
end

function FarCull.start()
	for _, tag in VisualDirection.CULL_TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(unwatch)
		for _, root in CollectionService:GetTagged(tag) do
			watch(root)
		end
	end
	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= STEP then
			waited = 0
			update()
		end
	end)
end

return FarCull

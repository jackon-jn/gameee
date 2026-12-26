--!strict
-- Far culling for this client only: a small model under a CULL_TAGS folder fades out past the tier's cull distance, by
-- LocalTransparencyModifier, so nothing moves or is destroyed. A model with a part over CULL_SIZE (a tree) stays, except
-- under a FarCullPlants root, where the tier may hide it much farther out.
-- shortcut: lights and particles of a hidden model keep showing (FarCullPlants holds only Models and MeshParts); turn
-- them off with it before tagging anything that has some.
-- Under a TRIM_TAG root a single small part may fade too (VisualDirection.isTrim), kept in cells so that the pass tests
-- cells, not parts. Anything anchored to nothing, tagged (interaction objects, the two rules above), part of a character,
-- or holding a light, particles or a prompt is left alone.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local STEP = 0.25
local SIZE = VisualDirection.CULL_SIZE
local CELL = VisualDirection.TRIM_CELL
local REACH = CELL * math.sqrt(3) / 2 -- a cell's centre to its corner
local KEEP = { "Light", "ParticleEmitter", "ProximityPrompt", "ClickDetector" }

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

-- `state` is the fade every part of the cell has, nil when they differ
type Cell = { parts: { [BasePart]: boolean }, at: Vector3, state: number? }

local cells: { [Vector3]: Cell } = {}
local filed: { [BasePart]: Vector3 } = {} -- part -> its cell
local trimCount = 0

local function keeps(instance: Instance): boolean
	for _, class in KEEP do
		if instance:IsA(class) then
			return true
		end
	end
	return false
end

local function unfile(instance: Instance)
	local part = instance :: BasePart
	local key = filed[part]
	if not key then
		return
	end
	filed[part] = nil
	trimCount -= 1
	part.LocalTransparencyModifier = 0
	local cell = cells[key]
	cell.parts[part] = nil
	if not next(cell.parts) then
		cells[key] = nil
	end
end

local function file(root: Instance, instance: Instance)
	if keeps(instance) then -- a prompt or a light added after its part was filed
		local part = instance:FindFirstAncestorWhichIsA("BasePart")
		if part then
			unfile(part)
		end
		return
	end
	if not instance:IsA("BasePart") or filed[instance] or not instance.Anchored then
		return
	end
	local size = instance.Size
	local glow = instance.Material == Enum.Material.Neon or instance.Material == Enum.Material.Glass
	if not VisualDirection.isTrim(math.max(size.X, size.Y, size.Z), instance.Transparency, glow) then
		return
	end
	local node: Instance? = instance
	while node and node ~= root do
		if #CollectionService:GetTags(node) > 0 or node:FindFirstChildOfClass("Humanoid") then
			return
		end
		node = node.Parent
	end
	for _, descendant in instance:GetDescendants() do
		if keeps(descendant) then
			return
		end
	end
	local at = instance.Position
	local key = Vector3.new(at.X // CELL, at.Y // CELL, at.Z // CELL)
	local cell = cells[key]
	if not cell then
		cell = { parts = {}, at = (key + Vector3.one / 2) * CELL, state = nil }
		cells[key] = cell
	end
	local made = cell :: Cell
	made.parts[instance] = true
	made.state = nil
	filed[instance] = key
	trimCount += 1
end

local function updateTrim(eye: Vector3)
	for _, cell in cells do
		local distance = (cell.at - eye).Magnitude
		local low = VisualDirection.fade(distance - REACH, from)
		if low == VisualDirection.fade(distance + REACH, from) then -- the whole cell reads the same
			if cell.state ~= low then
				cell.state = low
				for part in cell.parts do
					part.LocalTransparencyModifier = low
				end
			end
		else
			cell.state = nil
			for part in cell.parts do
				local hidden = VisualDirection.fade((part.Position - eye).Magnitude, from)
				if part.LocalTransparencyModifier ~= hidden then
					part.LocalTransparencyModifier = hidden
				end
			end
		end
	end
end

local function watchTrim(root: Instance)
	if roots[root] then
		return
	end
	roots[root] = {
		root.DescendantAdded:Connect(function(descendant)
			file(root, descendant)
		end),
		root.DescendantRemoving:Connect(unfile),
	}
	task.spawn(function()
		for i, descendant in root:GetDescendants() do
			if i % 3000 == 0 then
				task.wait() -- the map has over 100,000 instances: filed across frames, no hitch
			end
			if not roots[root] then
				return
			end
			if descendant:IsDescendantOf(root) then
				file(root, descendant)
			end
		end
		local started = os.clock()
		local camera = workspace.CurrentCamera
		if camera then
			updateTrim(camera.CFrame.Position)
		end
		local ms = (os.clock() - started) * 1000
		print(`FarCull: {trimCount} small map parts, one pass {string.format("%.1f", ms)} ms`)
	end)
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
		unfile(descendant)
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
			hidden = VisualDirection.fade((unit.at - eye).Magnitude, start)
		end
		if hidden ~= unit.hidden then
			unit.hidden = hidden
			for part in unit.parts do
				part.LocalTransparencyModifier = hidden
			end
		end
	end
	updateTrim(eye)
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
	local trim = VisualDirection.TRIM_TAG
	CollectionService:GetInstanceAddedSignal(trim):Connect(watchTrim)
	CollectionService:GetInstanceRemovedSignal(trim):Connect(unwatch)
	for _, root in CollectionService:GetTagged(trim) do
		watchTrim(root)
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

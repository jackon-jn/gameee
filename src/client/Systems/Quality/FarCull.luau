--!strict
-- Far culling for this client only: a small model under a CULL_TAGS folder fades out past the tier's cull distance, by
-- LocalTransparencyModifier, so nothing moves or is destroyed. A model with a part over CULL_SIZE (a tree) always stays.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local STEP = 0.25
local SIZE, FADE = VisualDirection.CULL_SIZE, VisualDirection.CULL_FADE

type Unit = { parts: { [BasePart]: boolean }, big: number, at: Vector3, hidden: number }

local units: { [Instance]: Unit } = {}
local home: { [BasePart]: Instance } = {} -- part -> the model it was filed under
local from: number? = nil

local function large(part: BasePart): number
	return if math.max(part.Size.X, part.Size.Y, part.Size.Z) > SIZE then 1 else 0
end

local function add(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local model = instance:FindFirstAncestorWhichIsA("Model") or instance
	local unit = units[model]
	if not unit then
		unit = { parts = {}, big = 0, at = instance.Position, hidden = 0 }
		units[model] = unit
	end
	local made = unit :: Unit
	if not home[instance] then
		home[instance] = model
		made.parts[instance] = true
		made.big += large(instance)
		instance.LocalTransparencyModifier = if made.big > 0 then 0 else made.hidden
	end
end

local function remove(instance: Instance)
	if not instance:IsA("BasePart") or not home[instance] then
		return
	end
	local model = home[instance]
	local unit = units[model]
	home[instance] = nil
	unit.parts[instance] = nil
	unit.big -= large(instance)
	instance.LocalTransparencyModifier = 0
	if not next(unit.parts) then
		units[model] = nil
	end
end

local function watch(root: Instance)
	root.DescendantAdded:Connect(add)
	root.DescendantRemoving:Connect(remove)
	for _, descendant in root:GetDescendants() do
		add(descendant)
	end
end

local function update()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for _, unit in units do
		local hidden = 0
		if from and unit.big == 0 then
			-- tenths, so a standing camera writes nothing
			hidden = math.floor(math.clamp(((unit.at - eye).Magnitude - from) / FADE, 0, 1) * 10) / 10
		end
		if hidden ~= unit.hidden then
			unit.hidden = hidden
			for part in unit.parts do
				part.LocalTransparencyModifier = if unit.big > 0 then 0 else hidden
			end
		end
	end
end

local FarCull = {}

-- The distance past which small scenery fades out; nil shows it all again.
function FarCull.set(distance: number?)
	from = distance
end

function FarCull.start()
	for _, tag in VisualDirection.CULL_TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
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

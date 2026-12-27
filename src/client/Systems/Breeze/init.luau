--!strict
-- The moving air of the open land, client only: leaves and grass blades that drift past the camera over grass, more of
-- them at a run or a glide. Numbers live in GoldenValeConfig (LEAVES); the QualityTier attribute scales them down to
-- none. Hook for landing and dash effects: `Breeze.burst(position, amount)` throws up leaves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GoldenVale = require(ReplicatedStorage.Shared.GoldenValeConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local STEP = 0.1 -- seconds between updates (10 Hz)
local GROUND_EVERY = 5 -- updates between looks at the ground under the camera
local BOX = Vector3.new(90, 26, 90) -- the leaves' spawn volume round the camera
local WET = { Rain = true, Storm = true, Snow = true } -- wet leaves do not fly, and in rain they read as specks
local GRASS = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true }

local LEAVES = GoldenVale.LEAVES

local Breeze = {}

local burstPart: Part? = nil
local burstEmitter: ParticleEmitter? = nil

local function tier(): VisualDirection.Tier
	return VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
		or VisualDirection.TIERS.Ultra
end

local function holder(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

-- A round dot squashed to a sliver and tumbling reads as a leaf, with no uploaded texture to load.
local function leafEmitter(parent: BasePart): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Leaves"
	e.Texture = "rbxasset://textures/whiteCircle.png"
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(176, 190, 78)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(226, 184, 92)),
	})
	e.Size = NumberSequence.new(0.24, 0.18)
	e.Squash = NumberSequence.new(-1.1)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.05),
		NumberSequenceKeypoint.new(0.8, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-160, 160)
	e.LightInfluence = 1
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = parent
	return e
end

-- Throws `amount` (0 to 1) of a full puff of leaves up from `position`; for landings, dashes and board turns.
function Breeze.burst(position: Vector3, amount: number)
	local part, emitter = burstPart, burstEmitter
	if not part or not emitter then
		return
	end
	local n = math.round(LEAVES.burst * math.clamp(amount, 0, 1) * tier().motes)
	if n > 0 then
		part.Position = position
		emitter:Emit(n)
	end
end

function Breeze.start()
	local folder = Instance.new("Folder")
	folder.Name = "Breeze"
	folder.Parent = Workspace

	local air = holder("Air", BOX)
	air.Parent = folder
	local leaves = leafEmitter(air)
	leaves.Lifetime = NumberRange.new(3.5, 6)
	leaves.Speed = NumberRange.new(0.5, 2)
	leaves.SpreadAngle = Vector2.new(180, 180)
	leaves.Rate = 0

	local burstHolder = holder("Burst", Vector3.new(4, 0.5, 4))
	burstHolder.Parent = folder
	local burst = leafEmitter(burstHolder)
	burst.Enabled = false
	burst.Lifetime = NumberRange.new(0.7, 1.4)
	burst.Speed = NumberRange.new(9, 18)
	burst.SpreadAngle = Vector2.new(55, 55)
	burst.EmissionDirection = Enum.NormalId.Top
	burst.Acceleration = Vector3.new(0, -16, 0)
	burst.Drag = 2
	burstPart, burstEmitter = burstHolder, burst

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local overGrass, tick, elapsed = false, 0, 0

	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < STEP then
			return
		end
		elapsed = 0
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local quality = tier()

		tick += 1
		if tick % GROUND_EVERY == 1 then
			local down = Workspace:Raycast(eye, Vector3.new(0, -160, 0), params)
			local roof = Workspace:Raycast(eye, Vector3.new(0, 200, 0), params) -- a cave under grass has terrain above
			overGrass = down ~= nil and GRASS[down.Material] == true and roof == nil
		end
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
		local pace = math.clamp(velocity.Magnitude / LEAVES.runSpeed, 0, 1)
		local wet = WET[Workspace:GetAttribute("Weather") :: string] == true
			and Players.LocalPlayer:GetAttribute("FirstArrival") ~= true -- Ambience shows a clear sky then
		leaves.Rate = if overGrass and not wet
			then (LEAVES.rate + (LEAVES.runRate - LEAVES.rate) * pace) * quality.motes
			else 0
		local wind = Workspace.GlobalWind
		leaves.Acceleration = Vector3.new(wind.X, -1.2, wind.Z) * 0.4 + Vector3.new(0.8, 0, 0.4)
		-- spawn ahead of a moving player, or every leaf would already be behind the camera
		air.CFrame = CFrame.new(eye + velocity * 0.8)
	end)
end

return Breeze

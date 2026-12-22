--!strict
-- The moving air of the open land, client only: leaves and grass blades that drift past the camera over grass (more of
-- them at a run or a glide), and a ring of big, soft hero clouds that slides slowly round the horizon behind the engine's
-- Clouds layer. Numbers live in GoldenValeConfig (LEAVES, HERO_CLOUDS); the QualityTier attribute scales the leaves down
-- to none and thins the clouds. Hook for landing and dash effects:
-- `Breeze.burst(position, amount)` throws up leaves.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GoldenVale = require(ReplicatedStorage.Shared.GoldenValeConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local STEP = 0.1 -- seconds between updates (10 Hz)
local GROUND_EVERY = 5 -- updates between looks at the ground under the camera
local BOX = Vector3.new(90, 26, 90) -- the leaves' spawn volume round the camera
local GRASS = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true }
local FAR_CUT = 0.6 -- share of the hero clouds the lowest tier keeps
local CLOUD_LOW, CLOUD_HIGH = 420, 820 -- world height of the cloud bases
local SEED = 41

local LEAVES = GoldenVale.LEAVES
local HERO = GoldenVale.HERO_CLOUDS

type Cloud = { puffs: { BasePart }, offsets: { CFrame }, angle: number, height: number, reach: number }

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

-- One cumulus: a flat-bottomed heap of soft ellipsoids, widest in the middle. A band is the same heap, stretched thin.
local function buildCloud(parent: Instance, rng: Random, band: boolean): ({ BasePart }, { CFrame })
	local puffs: { BasePart } = {}
	local offsets: { CFrame } = {}
	local width = if band then rng:NextNumber(900, 1300) else rng:NextNumber(420, 700)
	local n = if band then 4 else 9
	for i = 1, n do
		local t = (i - 0.5) / n * 2 - 1 -- across the cloud, -1 to 1
		local swell = 1 - t * t * 0.75
		local w = width / n * rng:NextNumber(2.1, 2.7)
		local h = if band then rng:NextNumber(14, 24) else w * swell * rng:NextNumber(0.75, 1.05)
		local puff = holder("Puff", Vector3.new(w, h, w * 0.7))
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = if band then 0.55 else 0
		local mesh = Instance.new("SpecialMesh") -- a Ball part cannot be stretched into an ellipsoid
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = puff
		puff.Parent = parent
		table.insert(puffs, puff)
		table.insert(offsets, CFrame.new(t * width / 2, h * 0.32, rng:NextNumber(-40, 40)))
	end
	return puffs, offsets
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

	local clouds: { Cloud } = {}
	local sky = Instance.new("Folder")
	sky.Name = "HeroClouds"
	if HERO.enabled then
		local rng = Random.new(SEED)
		local total = HERO.count + HERO.bands
		for i = 1, total do
			local band = i > HERO.count
			local puffs, offsets = buildCloud(sky, rng, band)
			local slot = if band then (i - HERO.count) / HERO.bands else i / HERO.count
			table.insert(clouds, {
				puffs = puffs,
				offsets = offsets,
				angle = slot * 2 * math.pi + rng:NextNumber(-0.25, 0.25),
				height = if band then CLOUD_LOW * 0.6 else rng:NextNumber(CLOUD_LOW, CLOUD_HIGH),
				reach = HERO.distance * (if band then 1.15 else rng:NextNumber(0.9, 1.1)),
			})
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local overGrass, tick, elapsed = false, 0, 0
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}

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
		leaves.Rate = if overGrass then (LEAVES.rate + (LEAVES.runRate - LEAVES.rate) * pace) * quality.motes else 0
		local wind = Workspace.GlobalWind
		leaves.Acceleration = Vector3.new(wind.X, -1.2, wind.Z) * 0.4 + Vector3.new(0.8, 0, 0.4)
		-- spawn ahead of a moving player, or every leaf would already be behind the camera
		air.CFrame = CFrame.new(eye + velocity * 0.8)

		if #clouds == 0 then
			return
		end
		local layer = Workspace.Terrain:FindFirstChildOfClass("Clouds")
		local clock = Lighting.ClockTime
		local show = layer ~= nil
			and layer.Cover < HERO.hideCover
			and clock > HERO.dayFrom
			and clock < HERO.dayTo
			and Workspace:GetAttribute("Weather") ~= "Starfall"
		if show ~= (sky.Parent ~= nil) then
			sky.Parent = if show then folder else nil
		end
		if not show or not layer then
			return
		end
		local kept = math.ceil(#clouds * (if quality.motes == 0 then FAR_CUT else 1))
		local turn = math.rad(HERO.drift) * Workspace:GetServerTimeNow() % (2 * math.pi)
		table.clear(parts)
		table.clear(frames)
		for i, cloud in clouds do
			local a = cloud.angle + turn
			local at = eye * Vector3.new(1, 0, 1)
				+ Vector3.new(math.cos(a) * cloud.reach, cloud.height, math.sin(a) * cloud.reach)
			local frame = CFrame.lookAt(at, Vector3.new(eye.X, at.Y, eye.Z))
			for k, puff in cloud.puffs do
				if puff.Color ~= layer.Color then
					puff.Color = layer.Color
				end
				puff.LocalTransparencyModifier = if i <= kept then 0 else 1
				if i <= kept then
					table.insert(parts, puff)
					table.insert(frames, frame * cloud.offsets[k])
				end
			end
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return Breeze

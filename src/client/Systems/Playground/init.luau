--!strict
-- Playground toys: the swinging bell, bouncy awnings, the zipline, updrafts and the big-fall splash (docs/MVP-SPEC.md, Playground).
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local Vine = require(script.Vine)

local SWING_SECONDS = 2
local SWING_ANGLE = math.rad(14)
local SWING_FREQUENCY = 2 * math.pi * 1.5 -- radians per second
local SWING_DAMPING = 2.2
local BOUNCE_DEFAULT = 90
local BOUNCE_COOLDOWN = 0.4
local SQUASH = Vector3.new(1.15, 0.6, 1.15)
local ZIP_SPEED = 60 -- studs per second
local ZIP_SAG = 0.04 -- of the length
local ZIP_HANG = 3 -- studs below the start part
local ZIP_DISTANCE = 8
local SPLASH_SPEED = 60
local SPLASH_PARTICLES = 40
local UPDRAFT_DEFAULT = 60 -- studs per second up

local player = Players.LocalPlayer

local function localCharacterPart(hit: BasePart): boolean
	local character = player.Character
	return character ~= nil and hit:IsDescendantOf(character)
end

local function localRoot(): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

-- Bell ---------------------------------------------------------------------------------------
local swinging: { [Instance]: { connection: RBXScriptConnection, original: CFrame } } = {}

local function boundingBox(instance: Instance): (CFrame, Vector3)
	if instance:IsA("Model") then
		return instance:GetBoundingBox()
	elseif instance:IsA("BasePart") then
		return instance.CFrame, instance.Size
	end
	return CFrame.identity, Vector3.zero
end

local function swing(bell: Instance)
	if not bell:IsA("PVInstance") then
		return
	end
	local box, size = boundingBox(bell)
	local running = swinging[bell]
	if running then
		running.connection:Disconnect()
		bell:PivotTo(running.original)
	end
	local original = bell:GetPivot()
	local top = box * CFrame.new(0, size.Y / 2, 0)
	local pivot = top:Inverse() -- the rotation is about the bell's top
	local started = os.clock()
	local connection: RBXScriptConnection
	local function finish()
		connection:Disconnect()
		swinging[bell] = nil
		if bell.Parent then
			bell:PivotTo(original)
		end
	end
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - started
		if t >= SWING_SECONDS or not bell.Parent then
			finish()
			return
		end
		local angle = SWING_ANGLE * math.exp(-SWING_DAMPING * t) * math.sin(SWING_FREQUENCY * t)
		bell:PivotTo(top * CFrame.Angles(0, 0, angle) * pivot * original)
	end)
	swinging[bell] = { connection = connection, original = original }
end

local function onBell(bell: Instance, by: string)
	if typeof(bell) ~= "Instance" or type(by) ~= "string" then
		return
	end
	swing(bell)
	local at = if bell:IsA("BasePart") then bell else bell:IsA("Model") and bell.PrimaryPart or nil
	Sounds.play("Bell", at)
end

-- Bouncy -------------------------------------------------------------------------------------

local lastBounce = -math.huge
local squashed: { [BasePart]: Vector3 } = {}

local function squash(part: BasePart)
	if squashed[part] then
		return
	end
	local original = part.Size
	squashed[part] = original
	local down = TweenService:Create(part, TweenInfo.new(0.08), { Size = original * SQUASH })
	local up = TweenService:Create(part, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Size = original })
	down.Completed:Once(function()
		up:Play()
	end)
	up.Completed:Once(function()
		part.Size = original
		squashed[part] = nil
	end)
	down:Play()
end

local function watchBouncy(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	part.Touched:Connect(function(hit)
		local root, humanoid = localRoot()
		if not root or not humanoid or not localCharacterPart(hit) then
			return
		end
		local now = os.clock()
		if now - lastBounce < BOUNCE_COOLDOWN then
			return
		end
		lastBounce = now
		local power = part:GetAttribute("Power")
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity =
			Vector3.new(velocity.X, if type(power) == "number" then power else BOUNCE_DEFAULT, velocity.Z)
		squash(part)
		Sounds.play("Boing", part)
	end)
end

-- Zipline ------------------------------------------------------------------------------------

local riding = false

local function ride(start: BasePart, finish: Vector3)
	local root, humanoid = localRoot()
	if riding or not root or not humanoid then
		return
	end
	if player:GetAttribute("Surfing") ~= nil then
		Banners.toast("Step off your board first", nil, Theme.MUTED)
		return
	end
	if player:GetAttribute("Riding") == true then -- the mount moves the same root
		Banners.toast("Get off your mount first", nil, Theme.MUTED)
		return
	end
	riding = true
	local from = start.Position - Vector3.new(0, ZIP_HANG, 0)
	local length = (finish - from).Magnitude
	if length < 1 then
		riding = false
		return
	end
	-- A quadratic bezier dips by half of its control point's drop, so drop the control by twice the sag.
	local control = (from + finish) / 2 - Vector3.new(0, 2 * ZIP_SAG * length, 0)
	local t = 0
	local connections: { RBXScriptConnection } = {}
	local ended = false

	local function stop(velocity: Vector3)
		if ended then
			return
		end
		ended = true
		riding = false
		for _, connection in connections do
			connection:Disconnect()
		end
		if root.Parent and humanoid.Parent then
			humanoid.PlatformStand = false
			root.AssemblyLinearVelocity = velocity
		end
	end

	humanoid.PlatformStand = true
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt)
			if not root.Parent or humanoid.Health <= 0 then
				stop(Vector3.zero)
				return
			end
			local tangent = 2 * (1 - t) * (control - from) + 2 * t * (finish - control)
			t = math.min(1, t + ZIP_SPEED * dt / math.max(tangent.Magnitude, 1))
			local position = (1 - t) ^ 2 * from + 2 * (1 - t) * t * control + t ^ 2 * finish
			local forward = 2 * (1 - t) * (control - from) + 2 * t * (finish - control)
			local flat = Vector3.new(forward.X, 0, forward.Z)
			local look = if flat.Magnitude > 0.01 then flat.Unit else root.CFrame.LookVector
			root.CFrame = CFrame.lookAt(position, position + look)
			root.AssemblyLinearVelocity = forward.Unit * ZIP_SPEED
			if t >= 1 then
				stop(forward.Unit * ZIP_SPEED)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.JumpRequest:Connect(function()
			stop(root.AssemblyLinearVelocity)
		end)
	)
	table.insert(
		connections,
		humanoid.Died:Connect(function()
			stop(Vector3.zero)
		end)
	)
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function()
			stop(Vector3.zero)
		end)
	)
end

local function decorateZipline(part: Instance)
	if not part:IsA("BasePart") or part:FindFirstChild("RidePrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "RidePrompt"
	prompt.ActionText = "Ride"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = ZIP_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function()
		local endAt = part:GetAttribute("EndAt")
		if typeof(endAt) == "Vector3" then
			ride(part, endAt)
		end
	end)
end

-- Updraft ------------------------------------------------------------------------------------

local function inside(part: BasePart, position: Vector3): boolean
	local offset = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

local function decorateUpdraft(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	part:AddTag("StandingFx") -- Rays thins it out on a phone; set again on a part that streams back in
	if part:FindFirstChild("UpdraftWisps") then
		return
	end
	local power = part:GetAttribute("Power")
	local speed = if type(power) == "number" then power else UPDRAFT_DEFAULT
	local wisps = Instance.new("ParticleEmitter")
	wisps.Name = "UpdraftWisps"
	wisps.Shape = Enum.ParticleEmitterShape.Box
	wisps.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	wisps.EmissionDirection = Enum.NormalId.Top
	wisps.Speed = NumberRange.new(speed * 0.5, speed * 0.8)
	wisps.Lifetime = NumberRange.new(0.8, 1.4)
	wisps.Rate = math.clamp(part.Size.Y / 2.5, 8, 70)
	wisps.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.2) })
	wisps.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	wisps.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	wisps.LightEmission = 0.6
	wisps.Squash = NumberSequence.new(2) -- stretched along the motion, so they read as streaks
	wisps.Parent = part
end

local updrafts: { [Instance]: true } = {} -- kept from the tag signals, so no GetTagged call per frame

local function stepUpdrafts()
	local root = localRoot()
	if not root then
		return
	end
	for part in updrafts do
		if part:IsA("BasePart") and inside(part, root.Position) then
			local power = part:GetAttribute("Power")
			local lift = if type(power) == "number" then power else UPDRAFT_DEFAULT
			local velocity = root.AssemblyLinearVelocity
			if velocity.Y < lift then
				root.AssemblyLinearVelocity = Vector3.new(velocity.X, lift, velocity.Z)
			end
			return
		end
	end
end

-- Splash -------------------------------------------------------------------------------------

local function splash(position: Vector3)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain
	local burst = Instance.new("ParticleEmitter")
	burst.Color = ColorSequence.new(Color3.fromRGB(220, 240, 255))
	burst.Size = NumberSequence.new(1.2, 0)
	burst.Transparency = NumberSequence.new(0.2, 1)
	burst.Lifetime = NumberRange.new(0.5, 1)
	burst.Speed = NumberRange.new(12, 25)
	burst.SpreadAngle = Vector2.new(35, 35)
	burst.Acceleration = Vector3.new(0, -40, 0)
	burst.Rate = 0
	burst.Parent = anchor
	burst:Emit(SPLASH_PARTICLES)
	Debris:AddItem(anchor, 2)
	Sounds.play("Splash", position)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	local fall = 0 -- the last vertical speed seen before the water, since entering it slows the root
	local beat = RunService.Heartbeat:Connect(function()
		if humanoid:GetState() ~= Enum.HumanoidStateType.Swimming then
			fall = root.AssemblyLinearVelocity.Y
		end
	end)
	humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Swimming and math.min(fall, root.AssemblyLinearVelocity.Y) < -SPLASH_SPEED then
			splash(root.Position)
		end
	end)
	player.CharacterRemoving:Once(function()
		beat:Disconnect()
	end)
end

local function watchTag(tag: string, handler: (Instance) -> ())
	for _, instance in CollectionService:GetTagged(tag) do
		handler(instance)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(handler)
end

local Playground = {}

function Playground.start()
	Vine.start()
	Net.onClient("Playground.Bell", onBell)
	watchTag("Bouncy", watchBouncy)
	watchTag("Zipline", decorateZipline)
	watchTag("Updraft", decorateUpdraft)
	watchTag("Updraft", function(part: Instance)
		updrafts[part] = true
	end)
	CollectionService:GetInstanceRemovedSignal("Updraft"):Connect(function(part: Instance)
		updrafts[part] = nil
	end)
	RunService.Heartbeat:Connect(stepUpdrafts)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return Playground

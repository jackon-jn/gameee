--!strict
-- Surfing, client half: V / ButtonX / the touch button toggles a page board on the sea. While riding the humanoid is
-- PlatformStanding and a LinearVelocity plus an AlignOrientation on the root steer it (speed and turning from
-- Shared.SurfConfig); shallow water ahead ends the ride, a rock stops it. Contract: docs/MVP-SPEC.md "Surfing".
-- Board.luau draws the boards of every surfer, Fx.luau the local field of view, wind specks and loops.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local Sounds = require(script.Parent.Parent.Sounds)
local Banners = require(script.Parent.Banners)
local Theme = require(script.Parent.Parent.Theme)
local Board = require(script.Board)
local Fx = require(script.Fx)

local TOUCH_SLOT = 5
local DEEP = 300 -- a floor probe that finds nothing within this many studs means deep water
local WATER_SLACK = 3 -- the sea surface must be this close to SEA_Y
local SPRING = 12 -- per second, pulls the root toward the ride height
local MAX_VERTICAL = 30
local BOB = 0.12
local LEAN = 0.15 -- radians of roll per radian per second of turning
local MAX_LEAN = 0.4
local STEEP = 0.5 -- a hit whose normal is flatter than this (Y) is a wall
local EXIT_SPEED = 20 -- forward speed kept when the ride ends
local BUTTON_TICK = 0.2
local NOTE_COOLDOWN = 3 -- seconds between "too shallow" / "can't surf here" notes
local EDGE_NEAR = 60 -- a wall this close to the sea's outer edge is the world's edge
local FORCE_G = 6 -- the board's push, in body weights: enough to ride and hop, too little to fling another player

local player = Players.LocalPlayer
local Surf = {}

type Ride = {
	hum: Humanoid,
	root: BasePart,
	attach: Attachment,
	lv: LinearVelocity,
	ao: AlignOrientation,
	track: AnimationTrack?,
	offset: number,
	heading: Vector3,
	speed: number,
	vy: number,
	hopping: boolean,
	lastPos: Vector3,
	conns: { RBXScriptConnection },
}

local ride: Ride? = nil
local button: TextButton? = nil
local hinted = false -- the "press V" toast has shown this session
local lastNote = -math.huge

local function keyName(): string
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return "the Surf button"
	elseif input == Enum.PreferredInput.Gamepad then
		return "X"
	end
	return "V"
end

local function note(text: string)
	if os.clock() - lastNote >= NOTE_COOLDOWN then
		lastNote = os.clock()
		Banners.toast(text, nil, Theme.MUTED)
	end
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zero
end

local function liveCharacter(): (Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return hum, root
	end
	return nil, nil
end

local solidParams = RaycastParams.new() -- misses water and every character (refreshed by the button tick)
solidParams.FilterType = Enum.RaycastFilterType.Exclude
solidParams.IgnoreWater = true
local waterParams = RaycastParams.new() -- the same, but hits water
waterParams.FilterType = Enum.RaycastFilterType.Exclude
waterParams.IgnoreWater = false

local function refreshParams()
	local chars: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(chars, p.Character)
		end
	end
	solidParams.FilterDescendantsInstances = chars
	waterParams.FilterDescendantsInstances = chars
end

local function rayParams(ignoreWater: boolean): RaycastParams
	return if ignoreWater then solidParams else waterParams
end

-- Studs of water above the floor at (x, z); DEEP when the probe finds nothing.
local function depthAt(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, WorldLayout.SEA_Y + 5, z), Vector3.new(0, -DEEP, 0), rayParams(true))
	return if hit then WorldLayout.SEA_Y - hit.Position.Y else DEEP
end

-- True when the surface under `pos` is terrain water at sea level.
local function overWater(pos: Vector3): boolean
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), rayParams(false))
	return hit ~= nil
		and hit.Material == Enum.Material.Water
		and math.abs(hit.Position.Y - WorldLayout.SEA_Y) <= WATER_SLACK
end

-- The wished direction, flat and world-space; zero without input. Humanoid.MoveDirection keeps following the move keys
-- while PlatformStanding (seen in Studio, 2026-12-21; this game has no PlayerModule to ask instead).
local function wishDirection(hum: Humanoid): Vector3
	local move = hum.MoveDirection
	return if move.Magnitude < 0.1 then Vector3.zero else flat(move)
end

local function canStartNow(): boolean
	if player:GetAttribute("IntroDone") ~= true then
		return false
	end
	local hum, root = liveCharacter()
	if not hum or not root then
		return false
	end
	local char = player.Character :: Model
	local gap = root.Position.Y - (WorldLayout.SEA_Y + Board.rideOffset(char))
	if math.abs(gap) > SurfConfig.START_TOLERANCE or not overWater(root.Position) then
		return false
	end
	return SurfConfig.canStart(depthAt(root.Position.X, root.Position.Z), gap)
end

local function endRide(keepSpeed: boolean)
	local r = ride
	if not r then
		return
	end
	ride = nil
	for _, c in r.conns do
		c:Disconnect()
	end
	if r.track then
		r.track:Stop(0.2)
		r.track:Destroy()
	end
	r.lv:Destroy()
	r.ao:Destroy()
	r.attach:Destroy()
	if r.hum.Parent then
		r.hum.PlatformStand = false
	end
	if keepSpeed and r.root.Parent then
		r.root.AssemblyLinearVelocity = r.heading * math.min(r.speed, EXIT_SPEED) + Vector3.new(0, r.vy, 0)
	end
	Net.fireServer("Surf.Set", false)
	Fx.finish()
end

local function idleTrack(hum: Humanoid, char: Model): AnimationTrack?
	local animate = char:FindFirstChild("Animate")
	local idle = animate and animate:FindFirstChild("idle")
	local source = idle and idle:FindFirstChild("Animation1")
	local animator = hum:FindFirstChildOfClass("Animator")
	if not (source and source:IsA("Animation") and animator) then
		return nil
	end
	local track = animator:LoadAnimation(source)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	track:Play()
	return track
end

-- Wall ahead: stop and bump. Shallow ahead or under: end the ride (the player steps off).
local function onHeartbeat(dt: number)
	local r = ride
	if not r then
		return
	end
	local hum, root = r.hum, r.root
	local pos = root.Position
	if hum.Health <= 0 or not root:IsDescendantOf(workspace) or player:GetAttribute("IntroDone") ~= true then
		return endRide(false)
	end
	if (pos - r.lastPos).Magnitude > SurfConfig.TELEPORT_JUMP then
		return endRide(false)
	end
	r.lastPos = pos

	local now = os.clock()
	local wish = wishDirection(hum)
	local oldHeading = r.heading
	r.heading = SurfConfig.steer(r.heading, wish, SurfConfig.TURN_RATE * dt)
	r.speed = SurfConfig.nextSpeed(r.speed, wish.Magnitude > 0, dt)

	-- look ahead
	local length = r.speed * 0.25 + SurfConfig.PROBE_AHEAD
	local params = rayParams(true)
	local wall = workspace:Raycast(pos, r.heading * length, params)
	if wall and wall.Normal.Y < STEEP then
		if r.speed > 8 then
			Sounds.play("Splash", root, 0.5)
		end
		local far = pos.Z > SeaLayout.SOUTH - EDGE_NEAR or pos.Z < EDGE_NEAR - WorldLayout.HALF
		if far or math.abs(pos.X) > WorldLayout.HALF - EDGE_NEAR then
			note("Unwritten waters: the page goes no further")
		end
		r.speed = 0
	else
		local ahead = pos + r.heading * length
		if depthAt(ahead.X, ahead.Z) < SurfConfig.MIN_DEPTH then
			note("Too shallow to surf")
			return endRide(true)
		end
	end
	if depthAt(pos.X, pos.Z) < SurfConfig.MIN_DEPTH then
		note("Too shallow to surf")
		return endRide(true)
	end

	-- vertical: spring to the ride height, or a hop under gravity
	local target = WorldLayout.SEA_Y + r.offset + math.sin(now * 3) * BOB
	if r.hopping then
		r.vy -= workspace.Gravity * dt
		if r.vy < 0 and pos.Y <= target then
			r.hopping = false
			r.vy = 0
			Sounds.play("Splash", root)
		end
	end
	if not r.hopping then
		r.vy = math.clamp((target - pos.Y) * SPRING, -MAX_VERTICAL, MAX_VERTICAL)
	end

	local turn = math.atan2(oldHeading.X * r.heading.Z - oldHeading.Z * r.heading.X, oldHeading:Dot(r.heading)) / dt
	local roll = math.clamp(turn * LEAN, -MAX_LEAN, MAX_LEAN)
	r.ao.CFrame = CFrame.lookAt(Vector3.zero, r.heading) * CFrame.Angles(math.sin(now * 3) * 0.03, 0, roll)
	r.lv.VectorVelocity = r.heading * r.speed + Vector3.new(0, r.vy, 0)
	Fx.setMotion(r.speed, turn)
end

local function startRide()
	if ride or not canStartNow() then
		return
	end
	local hum, root = liveCharacter()
	if not hum or not root then
		return
	end
	local char = player.Character :: Model
	hum.PlatformStand = true

	local attach = Instance.new("Attachment")
	attach.Name = "SurfAttachment"
	attach.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = attach
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.MaxForce = root.AssemblyMass * workspace.Gravity * FORCE_G
	lv.VectorVelocity = Vector3.zero
	lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = attach
	ao.RigidityEnabled = false
	ao.MaxTorque = 1e8
	ao.Responsiveness = 40
	local start = flat(root.CFrame.LookVector)
	ao.CFrame = CFrame.lookAt(Vector3.zero, if start.Magnitude > 0 then start else Vector3.zAxis)
	ao.Parent = root

	local r: Ride = {
		hum = hum,
		root = root,
		attach = attach,
		lv = lv,
		ao = ao,
		track = idleTrack(hum, char),
		offset = Board.rideOffset(char),
		heading = if start.Magnitude > 0 then start else Vector3.zAxis,
		speed = 0,
		vy = 0,
		hopping = false,
		lastPos = root.Position,
		conns = {},
	}
	ride = r
	table.insert(
		r.conns,
		UserInputService.JumpRequest:Connect(function()
			if ride == r and not r.hopping and root.Position.Y <= WorldLayout.SEA_Y + r.offset + 1.5 then
				r.hopping = true
				r.vy = SurfConfig.HOP_SPEED
			end
		end)
	)
	table.insert(r.conns, RunService.Heartbeat:Connect(onHeartbeat))
	table.insert(
		r.conns,
		hum.Died:Connect(function()
			if ride == r then
				endRide(false)
			end
		end)
	)
	table.insert(
		r.conns,
		char.AncestryChanged:Connect(function(_, parent)
			if not parent and ride == r then
				endRide(false)
			end
		end)
	)
	Net.fireServer("Surf.Set", true)
	Fx.begin()
	Sounds.play("Whoosh", root)
	Sounds.play("Splash", root)
end

local function toggle()
	if ride then
		endRide(true)
	elseif canStartNow() then
		startRide()
	elseif player:GetAttribute("IntroDone") == true and liveCharacter() then
		note("Wade out into deeper water to surf")
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Surf"
	local act = Instance.new("InputAction")
	act.Name = "SurfToggle"
	act.Type = Enum.InputActionType.Bool
	act.Parent = context
	for _, code in { Enum.KeyCode.V, Enum.KeyCode.ButtonX } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = act
	end
	act.Pressed:Connect(toggle)
	context.Parent = ReplicatedStorage
end

local function makeButton()
	local screen = Theme.screen("SurfButton", 4)
	local b = Theme.button(screen, "Surf", 14)
	b.AnchorPoint = Vector2.new(1, 1)
	b.Size = UDim2.fromOffset(56, 56)
	b.Visible = false
	b.Position = Theme.touchRowPosition(TOUCH_SLOT)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		b.Position = Theme.touchRowPosition(TOUCH_SLOT)
	end)
	b.Activated:Connect(toggle)
	button = b
end

function Surf.start()
	makeInput()
	makeButton()
	Board.start()
	task.spawn(function()
		while true do
			refreshParams()
			local can = ride == nil and canStartNow()
			if can and not hinted then
				hinted = true
				Banners.toast("Surf the sea", `Press {keyName()} to ride a page across the water`, Theme.GOLD)
			end
			local b = button
			if b then
				b.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch and (ride ~= nil or can)
			end
			task.wait(BUTTON_TICK)
		end
	end)
	-- a new character: a ride on the old one is gone with it (the AncestryChanged path normally got there first)
	player.CharacterAdded:Connect(function()
		endRide(false)
	end)
end

return Surf

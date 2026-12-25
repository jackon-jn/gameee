--!strict
-- The ocean swim on this client (docs/MVP-SPEC.md "Ocean swim"): the local swimmer's spin dash, leap and ring pushes,
-- the motions and effects of every swimmer and steersman nearby, and the breath the server reports.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local SwimConfig = require(ReplicatedStorage.Shared.SwimConfig)
local Boat = require(script.Boat)
local Feel = require(script.Parent.Parent.Feel)
local Fx = require(script.Fx)
local R6Pose = require(script.Parent.Parent.R6Pose)
local Sounds = require(script.Parent.Parent.Sounds)
local Vortex = require(script.Vortex)
local depthAt = require(script.Parent.Parent.WaterDepth)

local TICK = 0.2
local RANGE = 150 -- studs from the camera within which swimmers are posed
local SWIM_DEPTH = 0.5 -- studs of water over another player's root that count as swimming
local MOVING = 3 -- studs a second
local SPLASH_FROM = 25 -- studs a second into or out of the water
local HARD_FALL = 60 -- from here Playground makes the local player's splash
local FORCE_G = 20 -- the strongest push, in multiples of the swimmer's weight: the swimming humanoid pulls against it
local LEAP_SECONDS = 0.3 -- the longest a leap is carried up through the last of the water
local BELOW = 512 -- studs looked down for the water or ground under a faller
-- CharacterAnims, where the place has it, already moves every swimmer; the two would fight over the same joints.
local HAS_SWIM_POSE = script.Parent:FindFirstChild("CharacterAnims") ~= nil

local player = Players.LocalPlayer
local downward = RaycastParams.new() -- water counts as a hit
downward.FilterType = Enum.RaycastFilterType.Include
downward.FilterDescendantsInstances = { workspace.Terrain }

local OceanSwim = {}

type Seen = { model: Model, pose: string?, swims: boolean, fall: number, surface: number, spinUntil: number }
local seen: { [Player]: Seen } = {} -- players near the camera
local nextDash = 0
local stopPush: (() -> ())? = nil

local function partsOf(character: Model?): (Humanoid?, BasePart?, BasePart?)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local head = character and character:FindFirstChild("Head")
	if humanoid and root and root:IsA("BasePart") and head and head:IsA("BasePart") then
		return humanoid, root, head
	end
	return nil, nil, nil
end

-- Pushes --------------------------------------------------------------------------------------

-- Drives the local swimmer along `dir`, from `speed` to `last` over `seconds`, and out of the water when
-- SwimConfig.leaps says so. The dash and the rings share it; a new push replaces the one before. Returns the attachment
-- it pushes at, which goes when the push ends.
local function push(
	humanoid: Humanoid,
	root: BasePart,
	dir: Vector3,
	speed: number,
	last: number,
	seconds: number
): Attachment
	if stopPush then
		stopPush()
	end
	local handle = Instance.new("Attachment")
	handle.Name = "SwimPush"
	handle.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = handle
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	mover.MaxForce = root.AssemblyMass * workspace.Gravity * FORCE_G
	mover.VectorVelocity = dir * speed
	mover.Parent = root

	local t, at = 0, root.Position
	local leap = Vector3.zero -- the velocity out of the water, once it is leaping
	local stepping: RBXScriptConnection
	local function stop()
		stopPush = nil
		stepping:Disconnect()
		mover:Destroy()
		handle:Destroy()
	end
	stepping = RunService.Heartbeat:Connect(function(dt)
		local here = root.Position
		if
			humanoid.Health <= 0
			or humanoid.SeatPart
			or not root:IsDescendantOf(workspace)
			or player:GetAttribute("Surfing") ~= nil
			or (here - at).Magnitude > SurfConfig.TELEPORT_JUMP
		then
			return stop()
		end
		at = here
		t += dt
		local depth = depthAt(here)
		local surfaced = depth == nil and dir.Y >= SwimConfig.LEAP_AIM
		if leap == Vector3.zero then
			if t < seconds and not surfaced then
				mover.VectorVelocity = dir * math.lerp(speed, last, t / seconds)
				return
			elseif not SwimConfig.leaps(depth or 0, dir) then
				return stop()
			end
			local v = root.AssemblyLinearVelocity
			leap = Vector3.new(v.X, SwimConfig.LEAP_SPEED, v.Z)
			mover.VectorVelocity = leap
			t, seconds = 0, LEAP_SECONDS
		end
		if depth == nil or t >= seconds then
			stop()
			root.AssemblyLinearVelocity = leap
		end
	end)
	stopPush = stop
	return handle
end

-- The spin on one figure, seen from here.
local function spin(who: Player)
	local character = who.Character
	local _, root = partsOf(character)
	if not character or not root or (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > RANGE then
		return
	end
	local entry = seen[who]
	if entry then
		entry.spinUntil = os.clock() + SwimConfig.SPIN_TIME
	end
	R6Pose.play(character, "SpinDash")
	Fx.trails(character)
	Sounds.play("Whoosh", root)
end

local function dash()
	local humanoid, root = partsOf(player.Character)
	local camera = workspace.CurrentCamera
	if
		not humanoid
		or not root
		or os.clock() < nextDash
		or humanoid:GetState() ~= Enum.HumanoidStateType.Swimming
		or humanoid.SeatPart
		or player:GetAttribute("IntroDone") ~= true
		or player:GetAttribute("BagOpen") == true
		or player:GetAttribute("Surfing") ~= nil
		or camera.CameraType == Enum.CameraType.Scriptable
		or UserInputService:GetFocusedTextBox()
	then
		return
	end
	nextDash = os.clock() + SwimConfig.SPIN_COOLDOWN
	local look = camera.CFrame.LookVector
	root.CFrame = CFrame.fromMatrix(root.Position, camera.CFrame.RightVector, look) -- lying, head first
	local handle = push(humanoid, root, look, SwimConfig.SPIN_SPEED, SwimConfig.SPIN_SPEED, SwimConfig.SPIN_TIME)
	-- the engine stands a swimmer who is not steering upright, dash or no dash
	local hold = Instance.new("AlignOrientation")
	hold.Mode = Enum.OrientationAlignmentMode.OneAttachment
	hold.Attachment0 = handle
	hold.RigidityEnabled = true
	hold.CFrame = root.CFrame.Rotation
	hold.Parent = handle
	spin(player)
	Net.fireServer("Swim.Dash")
end

local function onRing(ring: SwimConfig.Ring)
	local humanoid, root = partsOf(player.Character)
	if not humanoid or not root then
		return
	end
	push(humanoid, root, ring.dir, SwimConfig.RING_SPEED, humanoid.WalkSpeed, SwimConfig.RING_TIME)
	Sounds.play("Whoosh", root)
	if not GuiService.ReducedMotionEnabled then
		Feel.shake(0.3, nil, nil, 0.35)
	end
end

-- The jump action of the engine's own controls: one Pressed per press of Space, the gamepad's A or the touch jump
-- button. JumpRequest repeats while held, so a quick double tap could not be told from one press.
local function watchJump()
	local at: Instance? = StarterPlayer
	for _, name in { "PlayerModule", "InputContexts", "CharacterContext", "JumpAction" } do
		at = at and at:WaitForChild(name, 10)
	end
	if not at or not at:IsA("InputAction") then
		warn("OceanSwim: JumpAction not found, no spin dash")
		return
	end
	local lastPress = 0
	at.Pressed:Connect(function()
		local now = os.clock()
		if now - lastPress <= SwimConfig.DOUBLE_TAP then
			lastPress = 0
			dash()
		else
			lastPress = now
		end
	end)
end

-- Everyone nearby ----------------------------------------------------------------------------

local function setPose(entry: Seen, pose: string?)
	if entry.pose == pose then
		return
	end
	if entry.pose then
		R6Pose.stop(entry.model, entry.pose)
	end
	if pose then
		R6Pose.play(entry.model, pose)
	end
	entry.pose = pose
end

local function forget(who: Player)
	local entry = seen[who]
	if not entry then
		return
	end
	seen[who] = nil
	setPose(entry, nil)
	local _, _, head = partsOf(entry.model)
	if head then
		Fx.bubbles(head, nil)
	end
	if who == player then
		Vortex.watch(nil, onRing)
	end
end

-- The seat as a skiff's helm, or nil.
local function helmOf(seat: Instance?): VehicleSeat?
	if seat and seat:IsA("VehicleSeat") and seat.Parent and seat.Parent:HasTag(SwimConfig.BOAT_TAG) then
		return seat
	end
	return nil
end

-- Poses one player, splashes them in and out and gives them bubbles; for the local player, also minds the rings.
local function refresh(who: Player)
	local character = who.Character
	local entry = seen[who]
	if entry and entry.model ~= character then
		forget(who)
		entry = nil :: any
	end
	local humanoid, root, head = partsOf(character)
	if
		not character
		or not humanoid
		or not root
		or not head
		or (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > RANGE
	then
		return forget(who)
	end
	local here: Seen = entry
		or { model = character, pose = nil, swims = false, fall = 0, surface = SeaLayout.SEA_Y, spinUntil = 0 }
	seen[who] = here

	local at, velocity = root.Position, root.AssemblyLinearVelocity
	local free = humanoid.Health > 0
		and humanoid.SeatPart == nil
		and who:GetAttribute("Surfing") == nil
		and who:GetAttribute("Riding") ~= true
		and character:GetAttribute("Ragdolled") == nil
	local depth = if free then depthAt(at) else nil
	-- another client's humanoid state is not to be relied on; the water around them is
	local swims = if who == player
		then free and humanoid:GetState() == Enum.HumanoidStateType.Swimming
		else depth ~= nil and depth > SWIM_DEPTH
	if swims ~= here.swims then
		here.swims = swims
		local speed = if swims then here.fall else velocity.Y
		if free and speed >= SPLASH_FROM and not (swims and who == player and speed >= HARD_FALL) then
			-- the water they are in, else the one they fell to or just left
			Fx.splash(Vector3.new(at.X, if depth then at.Y + depth else here.surface, at.Z))
		end
		if who == player then
			Vortex.watch(if swims then root else nil, onRing)
		end
	end
	-- the surface they are in, else what is under them; the sea's level where there is neither
	if depth then
		here.surface = at.Y + depth
	elseif not swims then
		local hit = workspace:Raycast(at, Vector3.new(0, -BELOW, 0), downward)
		here.surface = if hit then hit.Position.Y else SeaLayout.SEA_Y
	end
	-- the speed they will meet the water at, from how fast and how high they are now
	here.fall = if swims
		then 0
		else math.sqrt(velocity.Y ^ 2 + 2 * workspace.Gravity * math.max(0, at.Y - here.surface))

	local under = if swims and depth then depth - (head.Position.Y - at.Y) else 0
	Fx.bubbles(head, if under > 0 then under else nil)
	if os.clock() >= here.spinUntil then -- a pose begun now would cover the spin
		setPose(
			here,
			if helmOf(humanoid.SeatPart)
				then "BoatSit"
				elseif not swims or HAS_SWIM_POSE then nil
				elseif velocity.Magnitude > MOVING then "SwimStroke"
				else "SwimIdle"
		)
	end
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.StateChanged:Connect(function()
		refresh(player)
	end)
	humanoid.Seated:Connect(function(_, seat)
		local helm = helmOf(seat)
		if helm then
			Boat.take(humanoid, helm)
		end
	end)
end

function OceanSwim.start()
	task.spawn(watchJump)
	Net.onClient("Swim.Dashed", function(who: any)
		if who and who ~= player then
			spin(who)
		end
	end)
	local function onBreath()
		Fx.breath(player:GetAttribute("Oxygen") :: number?)
	end
	player:GetAttributeChangedSignal("Oxygen"):Connect(onBreath)
	onBreath()
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	Players.PlayerRemoving:Connect(forget)
	while true do
		task.wait(TICK)
		Vortex.draw(workspace.CurrentCamera.CFrame.Position)
		for _, who in Players:GetPlayers() do
			refresh(who)
		end
	end
end

return OceanSwim

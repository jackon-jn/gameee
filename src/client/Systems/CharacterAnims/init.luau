--!strict
-- Poses every R6 player character on this client from Shared.AnimSets (spec: docs/anims/walk-sprint.md): a breathing
-- idle, walk and sprint strides driven by distance, lean and roll into turns and strafes, legs following the move
-- direction, and the head following the camera. Works from each character's replicated velocity, so other players
-- look the same; only the look direction is sent (CharacterAnims.Look, about 5 per second). On the ground
-- only: in the air, swimming, climbing, seated or dead the default Animate script shows.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)
local Net = require(ReplicatedStorage.Shared.Net)

local FORWARD = Vector3.new(0, 0, -1)
local GROUND_RAY = 4 -- studs below the root; an R6 root stands 3 studs above the floor
local MAX_GROUND_VY = 6 -- faster vertical speed counts as air
local BLEND_IN, BLEND_OUT = 0.15, 0.25 -- seconds for the ground pose to fade in and out
local MOVE_FULL = 3 -- studs/s at which the stride pose is fully in
local OMEGA = { move = 10, sprint = 8, vel = 10, tilt = 9, head = 10 }
local SEND_EVERY, SEND_MIN_CHANGE = 0.2, 2 -- seconds, degrees

local player = Players.LocalPlayer
local CharacterAnims = {}

type Rig = {
	humanoid: Humanoid,
	root: BasePart,
	root6: Motor6D,
	neck: Motor6D,
	LeftHip: Motor6D,
	RightHip: Motor6D,
	LeftShoulder: Motor6D,
	RightShoulder: Motor6D,
	params: RaycastParams,
}

type State = {
	phase: number,
	idleTime: number,
	ground: number,
	move: number,
	moveV: number,
	sprint: number,
	sprintV: number,
	vx: number,
	vxV: number,
	vz: number,
	vzV: number,
	lean: number,
	leanV: number,
	roll: number,
	rollV: number,
	yaw: number,
	yawV: number,
	pitch: number,
	pitchV: number,
}

local rigs: { [Model]: Rig | false } = setmetatable({}, { __mode = "k" }) :: any
local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

-- The R6 joints of a character, found once; false when it is not an R6 rig.
local function rigOf(char: Model): Rig?
	local cached = rigs[char]
	if cached then
		return cached :: Rig
	elseif cached == false then
		return nil
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	local torso = char:FindFirstChild("Torso")
	if not (humanoid and root and torso and root:IsA("BasePart")) then
		return nil -- still loading: try again next frame
	end
	local function motor(parent: Instance, name: string): Motor6D?
		local m = parent:FindFirstChild(name)
		return if m and m:IsA("Motor6D") then m else nil
	end
	local root6, neck = motor(root, "RootJoint"), motor(torso, "Neck")
	local lh, rh = motor(torso, "Left Hip"), motor(torso, "Right Hip")
	local ls, rs = motor(torso, "Left Shoulder"), motor(torso, "Right Shoulder")
	if humanoid.RigType ~= Enum.HumanoidRigType.R6 or not (root6 and neck and lh and rh and ls and rs) then
		rigs[char] = false
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	params.IgnoreWater = false
	local rig: Rig = {
		humanoid = humanoid,
		root = root,
		root6 = root6,
		neck = neck,
		LeftHip = lh,
		RightHip = rh,
		LeftShoulder = ls,
		RightShoulder = rs,
		params = params,
	}
	rigs[char] = rig
	return rig
end

local function stateOf(char: Model): State
	local s = states[char]
	if not s then
		s = {
			phase = 0,
			idleTime = math.random() * AnimSets.IDLE.period * 2, -- players breathe out of step
			ground = 0,
			move = 0,
			moveV = 0,
			sprint = 0,
			sprintV = 0,
			vx = 0,
			vxV = 0,
			vz = 0,
			vzV = 0,
			lean = 0,
			leanV = 0,
			roll = 0,
			rollV = 0,
			yaw = 0,
			yawV = 0,
			pitch = 0,
			pitchV = 0,
		}
		states[char] = s
	end
	return s
end

local function grounded(rig: Rig, velocity: Vector3): boolean
	local h = rig.humanoid
	if h.Health <= 0 or h.Sit or math.abs(velocity.Y) > MAX_GROUND_VY then
		return false
	end
	local state = h:GetState()
	if state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Climbing then
		return false
	end
	local hit = workspace:Raycast(rig.root.Position, Vector3.new(0, -GROUND_RAY, 0), rig.params)
	return hit ~= nil and hit.Material ~= Enum.Material.Water
end

local function blend(joint: Motor6D, pose: CFrame, weight: number)
	joint.Transform = joint.Transform:Lerp(AnimSets.toTransform(joint.C0, pose), weight)
end

-- Look target (degrees) for a character: the camera for the local player, the replicated attributes for others.
local function lookTarget(char: Model, root: BasePart): (number, number)
	if char == player.Character then
		local camera = workspace.CurrentCamera
		if camera then
			return AnimSets.look(root.CFrame:VectorToObjectSpace(camera.CFrame.LookVector))
		end
		return 0, 0
	end
	local yaw, pitch = char:GetAttribute("LookYaw"), char:GetAttribute("LookPitch")
	return if type(yaw) == "number" then yaw else 0, if type(pitch) == "number" then pitch else 0
end

local function step(char: Model, dt: number)
	local rig = rigOf(char)
	if not rig then
		return
	end
	local s = stateOf(char)
	local root = rig.root
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local base = rig.humanoid:GetAttribute("BaseSpeed")
	local baseSpeed = if type(base) == "number" and base > 0 then base else 16

	local onGround = grounded(rig, velocity)
	s.ground = math.clamp(s.ground + (if onGround then dt / BLEND_IN else -dt / BLEND_OUT), 0, 1)
	local g = s.ground * s.ground * (3 - 2 * s.ground)

	-- Smoothed speeds; the velocity spring's rate is the acceleration the tilt reacts to.
	s.move, s.moveV = AnimSets.spring(s.move, s.moveV, math.clamp(speed / MOVE_FULL, 0, 1), OMEGA.move, dt)
	local sprintTarget = AnimSets.sprintWeight(speed, baseSpeed)
	s.sprint, s.sprintV = AnimSets.spring(s.sprint, s.sprintV, sprintTarget, OMEGA.sprint, dt)
	s.vx, s.vxV = AnimSets.spring(s.vx, s.vxV, flat.X, OMEGA.vel, dt)
	s.vz, s.vzV = AnimSets.spring(s.vz, s.vzV, flat.Z, OMEGA.vel, dt)
	local move = math.clamp(s.move, 0, 1)
	local sprint = math.clamp(s.sprint, 0, 1)

	local cf = root.CFrame
	local accel = Vector3.new(s.vxV, 0, s.vzV)
	local smoothVel = Vector3.new(s.vx, 0, s.vz)
	local extraLean, rollTarget =
		AnimSets.tilt(accel:Dot(cf.LookVector), accel:Dot(cf.RightVector), smoothVel:Dot(cf.RightVector), baseSpeed)
	local leanTarget = AnimSets.baseLean(move, sprint) + extraLean * move
	s.lean, s.leanV = AnimSets.spring(s.lean, s.leanV, leanTarget * s.ground, OMEGA.tilt, dt)
	s.roll, s.rollV = AnimSets.spring(s.roll, s.rollV, rollTarget * move * s.ground, OMEGA.tilt, dt)

	local yawTarget, pitchTarget = lookTarget(char, root)
	s.yaw, s.yawV = AnimSets.spring(s.yaw, s.yawV, yawTarget, OMEGA.head, dt)
	s.pitch, s.pitchV = AnimSets.spring(s.pitch, s.pitchV, pitchTarget, OMEGA.head, dt)

	if g <= 0 then
		return
	end
	if onGround then
		s.phase = (s.phase + speed * dt / AnimSets.cycleLength(sprint, baseSpeed)) % 1
	end
	local localVel = cf:VectorToObjectSpace(smoothVel)
	local dir = if localVel.Magnitude > 0.5 then localVel.Unit else FORWARD
	local limbs = AnimSets.limbs(s.phase, sprint, dir)
	local limbWeight = g * move
	-- Idle first, then the stride on top of it, so the idle fades out as the body starts moving.
	s.idleTime += dt
	local idle, rise, rock = AnimSets.idle(s.idleTime)
	local hasTool = char:FindFirstChildOfClass("Tool") ~= nil
	blend(rig.LeftHip, idle.LeftHip, g)
	blend(rig.RightHip, idle.RightHip, g)
	blend(rig.LeftShoulder, idle.LeftShoulder, g)
	if not hasTool then
		blend(rig.RightShoulder, idle.RightShoulder, g)
	end
	if limbWeight > 0 then
		blend(rig.LeftHip, limbs.LeftHip, limbWeight)
		blend(rig.RightHip, limbs.RightHip, limbWeight)
		blend(rig.LeftShoulder, limbs.LeftShoulder, limbWeight)
		-- A held tool keeps the Animate script's arm-out hold.
		if not hasTool then
			blend(rig.RightShoulder, limbs.RightShoulder, limbWeight)
		end
	end
	local gait = move * s.ground
	local still = 1 - move
	local rootPose = AnimSets.root(
		s.lean,
		s.roll + AnimSets.sway(s.phase, sprint) * gait + rock * still,
		AnimSets.bob(s.phase, sprint) * move + rise * still,
		AnimSets.twist(s.phase, sprint) * gait
	)
	blend(rig.root6, rootPose, g)
	blend(rig.neck, AnimSets.neck(rootPose, s.yaw, s.pitch), g)
end

-- Sends the local player's look direction when it changes, so other clients can turn this head.
local sentYaw, sentPitch, sinceSend = 0, 0, 0
local remoteReady = false -- Net.fireServer waits for the remote; never let that wait start each frame
local function sendLook(dt: number)
	sinceSend += dt
	if not remoteReady then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if sinceSend < SEND_EVERY or not (root and root:IsA("BasePart") and camera) then
		return
	end
	local yaw, pitch = AnimSets.look(root.CFrame:VectorToObjectSpace(camera.CFrame.LookVector))
	if math.abs(yaw - sentYaw) >= SEND_MIN_CHANGE or math.abs(pitch - sentPitch) >= SEND_MIN_CHANGE then
		sentYaw, sentPitch, sinceSend = yaw, pitch, 0
		Net.fireServer("CharacterAnims.Look", yaw, pitch)
	end
end

function CharacterAnims.start()
	task.spawn(function()
		Net.fireServer("CharacterAnims.Look", 0, 0)
		remoteReady = true
	end)
	-- After the Animator has written this frame's joint transforms (Roblox: set Transform in PreSimulation).
	RunService.PreSimulation:Connect(function(dt: number)
		for _, other in Players:GetPlayers() do
			local char = other.Character
			if char then
				step(char, dt)
			end
		end
		sendLook(dt)
	end)
end

return CharacterAnims

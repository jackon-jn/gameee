--!strict
-- Poses every R6 player character on this client from Shared.AnimSets (spec: docs/anims/walk-sprint.md): a breathing
-- idle, walk and sprint strides driven by distance, lean and roll into turns and strafes, legs following the move
-- direction, and the head following the camera. Works from each character's replicated velocity, so other players
-- look the same; only the look direction (CharacterAnims.Look, about 5 per second) and crouch (C,
-- CharacterAnims.Crouch) are sent. In the air a frozen stride with arms out, then a landing dip on touchdown. Climbing
-- and swimming have their own poses (climb-swim.md). Dash, double-jump flip and glide are read from the velocity
-- Movement sets; standing feet reach the ground under them on steps (moves.md). Seated or dead: the default Animate.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local ParkourRules = require(ReplicatedStorage.Shared.Parkour)

local MoveFx = require(script.MoveFx)
local Parkour = require(script.Parent.Parkour)

local FORWARD = Vector3.new(0, 0, -1)
local GROUND_RAY = 4 -- studs below the root; an R6 root stands 3 studs above the floor
local MAX_GROUND_VY = 6 -- faster vertical speed counts as air
local BLEND_IN, BLEND_OUT = 0.15, 0.25 -- seconds for the ground pose to fade in and out
local SPECIAL_IN, SPECIAL_OUT = 0.15, 0.2 -- seconds for the climb or swim pose to fade in and out
local MOVE_FULL = 3 -- studs/s at which the stride pose is fully in
local OMEGA = { move = 10, sprint = 8, vel = 10, tilt = 9, head = 10, swim = 5 }
local SEND_EVERY, SEND_MIN_CHANGE = 0.2, 2 -- seconds, degrees
-- ponytail: dash, double jump and glide are guessed from the velocity because Movement keeps them in locals; a
-- character attribute set by Movement would be exact.
local GLIDE_STEADY = 30 -- studs/s^2: an airborne vertical speed changing slower than this is held by Movement (glide)
local FEET_RAY = 6 -- studs below the root for the feet-on-steps rays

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
	land: number,
	landV: number,
	lead: number,
	fallSpeed: number,
	special: number, -- climb or swim pose weight
	kind: string, -- "climb" or "swim": which pose special shows
	climbPhase: number,
	swimPhase: number,
	swimK: number,
	swimKV: number,
	lastVy: number,
	airTime: number,
	steadyTime: number, -- seconds airborne with a held vertical speed
	glide: number,
	glideTime: number,
	dash: number,
	flip: number, -- flip progress 0..1, or -1 when not flipping
	landRoll: number, -- hard-landing roll progress 0..1, or -1 when not rolling
	wasGround: boolean, -- on the ground last frame (jump takeoff)
	fxWind: boolean, -- wind lines on (dash or glide)
	fxSwim: boolean, -- in the water last frame (splash on entry)
	pk: number, -- parkour pose weight 0..1
	pkKind: string?, -- the parkour move shown (kept while it fades out)
	pkTime: number, -- seconds since that move started
	crouch: number,
	crouchPhase: number,
	feetL: number,
	feetR: number,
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
			land = 0,
			landV = 0,
			lead = 1,
			fallSpeed = 0,
			special = 0,
			kind = "climb",
			climbPhase = 0,
			swimPhase = 0,
			swimK = 0,
			swimKV = 0,
			lastVy = 0,
			airTime = 0,
			steadyTime = 0,
			glide = 0,
			glideTime = 0,
			dash = 0,
			flip = -1,
			landRoll = -1,
			wasGround = true,
			fxWind = false,
			fxSwim = false,
			pk = 0,
			pkKind = nil,
			pkTime = 0,
			crouch = 0,
			crouchPhase = 0,
			feetL = 0,
			feetR = 0,
		}
		states[char] = s
	end
	return s
end

-- False while dead, seated, swimming or climbing: the stride and air poses are off (climb and swim have their own).
local function posable(h: Humanoid): boolean
	if h.Health <= 0 or h.Sit then
		return false
	end
	local state = h:GetState()
	return state ~= Enum.HumanoidStateType.Swimming and state ~= Enum.HumanoidStateType.Climbing
end

local function grounded(rig: Rig, velocity: Vector3): boolean
	-- Walking up or down a slope moves fast vertically, but the humanoid still stands on its floor.
	local h = rig.humanoid
	local state = h:GetState()
	if
		h.FloorMaterial ~= Enum.Material.Air
		and h.FloorMaterial ~= Enum.Material.Water
		and state == Enum.HumanoidStateType.Running
	then
		return true
	end
	if math.abs(velocity.Y) > MAX_GROUND_VY then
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

-- Climb or swim pose over everything else, at the special weight (eased).
local function blendSpecial(char: Model, rig: Rig, s: State)
	if s.special <= 0 then
		return
	end
	local w = s.special * s.special * (3 - 2 * s.special)
	local limbs, rootPose, neckPose
	if s.kind == "climb" then
		limbs, rootPose, neckPose = AnimSets.climb(s.climbPhase)
	else
		limbs, rootPose, neckPose = AnimSets.swim(s.swimPhase, math.clamp(s.swimK, 0, 1))
	end
	blend(rig.LeftHip, limbs.LeftHip, w)
	blend(rig.RightHip, limbs.RightHip, w)
	blend(rig.LeftShoulder, limbs.LeftShoulder, w)
	if not char:FindFirstChildOfClass("Tool") then
		blend(rig.RightShoulder, limbs.RightShoulder, w)
	end
	blend(rig.root6, rootPose, w)
	blend(rig.neck, neckPose, w)
end

-- Climb and swim state: which pose, its weight, and its phases.
local function stepSpecial(rig: Rig, s: State, velocity: Vector3, dt: number)
	local h = rig.humanoid
	local state = h:GetState()
	local alive = h.Health > 0
	local climbing = alive and state == Enum.HumanoidStateType.Climbing
	local swimming = alive and state == Enum.HumanoidStateType.Swimming
	s.special = math.clamp(s.special + (if climbing or swimming then dt / SPECIAL_IN else -dt / SPECIAL_OUT), 0, 1)
	if climbing then
		s.kind = "climb"
		s.climbPhase = (s.climbPhase + math.abs(velocity.Y) * dt / AnimSets.CLIMB.cycle) % 1
	elseif swimming then
		local c = AnimSets.SWIM
		if s.kind ~= "swim" then
			s.kind = "swim"
			s.swimK, s.swimKV = 0, 0
		end
		local k = math.clamp(velocity.Magnitude / c.speedFull, 0, 1)
		s.swimK, s.swimKV = AnimSets.spring(s.swimK, s.swimKV, k, OMEGA.swim, dt)
		local period = c.treadPeriod + (c.strokePeriod - c.treadPeriod) * math.clamp(s.swimK, 0, 1)
		s.swimPhase = (s.swimPhase + dt / period) % 1
	end
	if climbing or swimming then
		s.fallSpeed = 0 -- no landing dip for climbing off or leaving the water
	end
end

local function fade(w: number, on: boolean, inTime: number, outTime: number, dt: number): number
	return math.clamp(w + (if on then dt / inTime else -dt / outTime), 0, 1)
end

-- Dash, flip, glide and crouch state from the velocity Movement sets and the Crouching attribute.
local function stepMoves(
	char: Model,
	root: BasePart,
	s: State,
	velocity: Vector3,
	speed: number,
	base: number,
	onGround: boolean,
	dt: number
)
	local vy = velocity.Y
	local kick = vy - s.lastVy
	s.lastVy = vy
	s.airTime = if onGround then 0 else s.airTime + dt
	local steady = not onGround and dt > 0 and math.abs(kick) / dt < GLIDE_STEADY
	s.steadyTime = if steady then s.steadyTime + dt else 0
	local gliding = s.steadyTime >= AnimSets.GLIDE.sustain and s.pk <= 0
	s.glide = fade(s.glide, gliding, AnimSets.GLIDE.blendIn, AnimSets.GLIDE.blendOut, dt)
	s.glideTime += dt
	local f = AnimSets.FLIP
	if onGround then
		s.flip = -1
	elseif s.flip >= 0 then
		s.flip += dt / f.duration
		if s.flip >= 1 then
			s.flip = -1
		end
	elseif kick > f.minKick and vy > f.minKick and s.airTime > f.minAir and s.glide <= 0 then
		s.flip = 0
		MoveFx.event(char, root, "flip")
	end
	if s.landRoll >= 0 then
		s.landRoll += dt / AnimSets.ROLL.duration
		if s.landRoll >= 1 then
			s.landRoll = -1
		end
	end
	local d = AnimSets.DASH
	local dashing = speed > base * MovementConfig.SPRINT_MULT + d.minOver and s.glide <= 0
	if dashing and s.dash <= 0 then
		MoveFx.event(char, root, "dash")
	end
	s.dash = fade(s.dash, dashing, d.blendIn, d.blendOut, dt)
	local c = AnimSets.CROUCH
	s.crouch = fade(s.crouch, onGround and char:GetAttribute("Crouching") == true, c.blendIn, c.blendOut, dt)
	s.crouchPhase = (s.crouchPhase + speed * dt / c.cycleLength) % 1
end

-- Height (studs) of the ground under a point beside the root, relative to where an R6 foot stands; 0 when none.
local function groundRise(rig: Rig, side: number): number
	local cf = rig.root.CFrame
	local hit =
		workspace:Raycast((cf * CFrame.new(0.5 * side, 0, 0)).Position, Vector3.new(0, -FEET_RAY, 0), rig.params)
	return if hit then AnimSets.feetLift(hit.Position.Y - (cf.Position.Y - 3)) else 0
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

	local active = posable(rig.humanoid)
	local onGround = active and grounded(rig, velocity)
	-- Landing: on touchdown the spring gets a kick sized by the fastest fall since leaving the ground.
	if onGround then
		if s.ground < 1 and s.fallSpeed > 0 then
			-- A hard fall while moving turns into a roll instead of the landing dip.
			local r = AnimSets.ROLL
			if s.fallSpeed >= r.minFall and speed >= r.minSpeed and s.landRoll < 0 then
				s.landRoll = 0
				MoveFx.event(char, root, "roll")
			else
				s.landV += AnimSets.landStrength(s.fallSpeed) * AnimSets.LAND.omega * math.exp(1)
				if not s.wasGround and s.fallSpeed > 15 then
					MoveFx.event(char, root, "land", s.fallSpeed)
				end
			end
		end
		s.fallSpeed = 0
	else
		s.fallSpeed = math.max(s.fallSpeed, -velocity.Y)
	end
	s.land, s.landV = AnimSets.spring(s.land, s.landV, 0, AnimSets.LAND.omega, dt)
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

	if s.wasGround and not onGround and velocity.Y > 10 and active then
		MoveFx.event(char, root, "jump")
	end
	s.wasGround = onGround
	local climbWas = s.climbPhase
	stepSpecial(rig, s, velocity, dt)
	local swimming = s.special > 0 and s.kind == "swim"
	if swimming and not s.fxSwim then
		MoveFx.event(char, root, "swim")
	end
	s.fxSwim = swimming
	if s.special > 0.5 and s.kind == "climb" and math.floor(climbWas * 2) ~= math.floor(s.climbPhase * 2) then
		MoveFx.event(char, root, "climb")
	end
	-- Parkour: the local move straight from Client.Systems.Parkour, other players' from the attribute the server sets.
	local pkNow: string? = if char == player.Character then Parkour.state() else nil
	if char ~= player.Character then
		local a = char:GetAttribute("Parkour")
		pkNow = if ParkourRules.isKind(a) then a :: string else nil
	end
	if pkNow and (pkNow ~= s.pkKind or s.pk <= 0) then
		s.pkKind, s.pkTime = pkNow, 0
		MoveFx.event(char, root, if pkNow == "vault" or pkNow == "ledge" then pkNow else "wall")
	end
	s.pkTime += dt
	s.pk = fade(s.pk, pkNow ~= nil, 0.08, 0.15, dt)
	if s.pk > 0 then
		s.fallSpeed = 0 -- landing from a vault or a ledge is no hard fall
		if pkNow == "wallL" or pkNow == "wallR" then
			local was = s.phase
			s.phase = (s.phase + speed * dt / AnimSets.cycleLength(1, baseSpeed)) % 1
			if math.floor(was * 2 + 0.5) % 2 ~= math.floor(s.phase * 2 + 0.5) % 2 then
				MoveFx.event(char, root, "wallstep")
			end
		end
	end
	stepMoves(char, root, s, velocity, speed, baseSpeed, onGround, dt)
	local wind = s.dash > 0.5 or s.glide > 0.5
	if wind ~= s.fxWind then
		s.fxWind = wind
		MoveFx.wind(char, wind)
	end
	local weight = if active then 1 else g -- how much of the pose below replaces the Animate script's
	if weight <= 0 then
		blendSpecial(char, rig, s)
		return
	end
	if onGround then
		local was = s.phase
		s.phase = (s.phase + speed * dt / AnimSets.cycleLength(sprint, baseSpeed)) % 1
		-- A foot strikes as each leg reaches its front (a quarter and three quarters of the stride).
		if
			speed > MOVE_FULL
			and s.ground > 0.5
			and math.floor(was * 2 + 0.5) % 2 ~= math.floor(s.phase * 2 + 0.5) % 2
		then
			MoveFx.step(char, root, sprint)
		end
		s.lead = if math.sin(2 * math.pi * s.phase) >= 0 then 1 else -1 -- the leg in front leads a jump
	end
	local run = math.clamp(speed / baseSpeed, 0, 1)
	local air, airLean = AnimSets.air(velocity.Y, run, s.lead)
	local landK = math.max(s.land, 0)
	local landLimbs, landLean = AnimSets.land(landK, run, s.lead)
	local localVel = cf:VectorToObjectSpace(smoothVel)
	local dir = if localVel.Magnitude > 0.5 then localVel.Unit else FORWARD
	local limbs = AnimSets.limbs(s.phase, sprint, dir)
	local limbWeight = g * move
	local still = 1 - move
	-- Idle first, then the stride on top of it, so the idle fades out as the body starts moving.
	s.idleTime += dt
	local idle, rise, rock = AnimSets.idle(s.idleTime)
	local hasTool = char:FindFirstChildOfClass("Tool") ~= nil
	local airWeight = if active then 1 else 0
	blend(rig.LeftHip, air.LeftHip, airWeight)
	blend(rig.RightHip, air.RightHip, airWeight)
	blend(rig.LeftShoulder, air.LeftShoulder, airWeight)
	if not hasTool then
		blend(rig.RightShoulder, air.RightShoulder, airWeight)
	end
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
	-- Moves on top of the ground and air poses: crouch, glide, dash, then the flip's tuck over everything.
	local function over(pose: AnimSets.Limbs, w: number)
		if w <= 0 then
			return
		end
		w = w * w * (3 - 2 * w)
		blend(rig.LeftHip, pose.LeftHip, w)
		blend(rig.RightHip, pose.RightHip, w)
		blend(rig.LeftShoulder, pose.LeftShoulder, w)
		if not hasTool then
			blend(rig.RightShoulder, pose.RightShoulder, w)
		end
	end
	local crouchW = s.crouch * g
	local crouchLimbs, crouchLean, crouchDrop = AnimSets.crouch(s.crouchPhase, move)
	over(crouchLimbs, crouchW)
	local glideW = s.glide * (1 - g)
	local glideLimbs, glideLean, glideRoll = AnimSets.glide(s.glideTime)
	over(glideLimbs, glideW)
	local dashLimbs, dashLean = AnimSets.dash(s.lead)
	over(dashLimbs, s.dash)
	local pkLean, pkRoll, pkW = 0, 0, 0
	if s.pk > 0 and s.pkKind then
		local pose, w
		if s.pkKind == "vault" then
			pose, w, pkLean, pkRoll = AnimSets.vault(s.pkTime / ParkourRules.VAULT.duration)
		elseif s.pkKind == "ledge" then
			local up, inward = ParkourRules.ledgePath(s.pkTime)
			pose, w, pkLean = AnimSets.ledge(up, inward)
		else
			pose, pkLean, pkRoll = AnimSets.wallRun(s.phase, if s.pkKind == "wallR" then 1 else -1)
			w = 1
		end
		pkW = s.pk * w
		over(pose, pkW)
	end
	local flipW, spin = 0, CFrame.identity
	if s.flip >= 0 then
		local tuck
		tuck, flipW, spin = AnimSets.flip(s.flip)
		over(tuck, flipW)
	end
	if s.landRoll >= 0 then
		local tuck, rollW, rollSpin = AnimSets.roll(s.landRoll)
		over(tuck, rollW)
		spin = rollSpin * spin
		flipW = math.max(flipW, rollW)
	end
	-- Standing still: each leg slides to meet the ground under its foot (steps, slopes).
	local feetW = g * still * (1 - s.crouch) * (1 - s.dash)
	local k = 1 - math.exp(-AnimSets.FEET.omega * dt)
	s.feetL += ((if feetW > 0 then groundRise(rig, -1) * feetW else 0) - s.feetL) * k
	s.feetR += ((if feetW > 0 then groundRise(rig, 1) * feetW else 0) - s.feetR) * k
	if landK > 0.001 then
		local function offset(joint: Motor6D, pose: CFrame)
			joint.Transform = AnimSets.toTransform(joint.C0, pose) * joint.Transform
		end
		offset(rig.LeftHip, landLimbs.LeftHip)
		offset(rig.RightHip, landLimbs.RightHip)
		offset(rig.LeftShoulder, landLimbs.LeftShoulder)
		if not hasTool then
			offset(rig.RightShoulder, landLimbs.RightShoulder)
		end
	end
	local function reach(joint: Motor6D, lift: number)
		if math.abs(lift) > 0.01 then
			joint.Transform = AnimSets.toTransform(joint.C0, CFrame.new(0, lift, 0)) * joint.Transform
		end
	end
	reach(rig.LeftHip, s.feetL)
	reach(rig.RightHip, s.feetR)
	local gait = move * s.ground
	local lean = s.lean * g + AnimSets.leanRock(s.phase, sprint) * gait + airLean * (1 - g) * airWeight + landLean
	lean += (crouchLean - lean) * crouchW
	lean += (glideLean - lean) * glideW
	lean += (dashLean - lean) * s.dash
	lean += (pkLean - lean) * pkW
	local roll = s.roll + AnimSets.sway(s.phase, sprint) * gait * (1 - s.dash) + rock * still * g + glideRoll * glideW
	roll += (pkRoll - roll) * pkW
	local rootPose = AnimSets.root(
		lean,
		roll,
		(AnimSets.bob(s.phase, sprint) * move + rise * still) * g + crouchDrop * crouchW,
		AnimSets.twist(s.phase, sprint) * gait * (1 - s.dash)
	)
	-- The flip spins the whole body about its middle; the head turns with it.
	blend(rig.root6, spin * rootPose, weight)
	blend(rig.neck, AnimSets.neck(rootPose, s.yaw * (1 - flipW), s.pitch * (1 - flipW)), weight)
	blendSpecial(char, rig, s)
end

-- Sends the local player's look direction when it changes, so other clients can turn this head.
local sentYaw, sentPitch, sinceSend = 0, 0, 0
local sentParkour: string? = nil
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

-- C (or the right stick press) toggles crouch: set on this client at once, and sent so others see it too.
-- ponytail: no touch button yet; add one to the touch row when phones need crouch.
local function makeCrouchInput()
	local context = Instance.new("InputContext")
	context.Name = "CharacterAnims"
	local act = Instance.new("InputAction")
	act.Name = "Crouch"
	act.Type = Enum.InputActionType.Bool
	act.Parent = context
	for _, code in { Enum.KeyCode.C, Enum.KeyCode.ButtonR3 } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = act
	end
	act.Pressed:Connect(function()
		local char = player.Character
		if not (char and remoteReady) then
			return
		end
		local on = char:GetAttribute("Crouching") ~= true
		char:SetAttribute("Crouching", on)
		Net.fireServer("CharacterAnims.Crouch", on)
	end)
	context.Parent = ReplicatedStorage -- same home as Movement's context
end

function CharacterAnims.start()
	task.spawn(function()
		Net.fireServer("CharacterAnims.Look", 0, 0)
		remoteReady = true
	end)
	makeCrouchInput()
	-- After the Animator has written this frame's joint transforms (Roblox: set Transform in PreSimulation).
	RunService.PreSimulation:Connect(function(dt: number)
		for _, other in Players:GetPlayers() do
			local char = other.Character
			if char then
				step(char, dt)
			end
		end
		sendLook(dt)
		local kind = Parkour.state()
		if remoteReady and kind ~= sentParkour then
			sentParkour = kind
			Net.fireServer("CharacterAnims.Parkour", kind or "")
		end
	end)
end

return CharacterAnims

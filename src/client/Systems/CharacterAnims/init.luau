--!strict
-- Poses every R6 player character on this client (specs: docs/anims/walk-sprint.md, jump-land.md, climb-swim.md,
-- moves.md). Idle, walk, run, crouch, jump, fall, landing and climb play the keyframed clips in Shared.MoveAnims; the
-- strides are driven by distance and turn and lean toward the move direction. Swim, dash, flip and parkour are code
-- poses from Shared.AnimSets. The head follows the camera. Works from each character's replicated velocity, so other
-- players look the same; only the look direction (CharacterAnims.Look, about 5 per second) and crouch (C,
-- CharacterAnims.Crouch) are sent. Standing feet reach the ground under them on steps. Seated or dead: the default
-- Animate.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)
local BodyConfig = require(ReplicatedStorage.Shared.BodyConfig)
local MoveAnims = require(ReplicatedStorage.Shared.MoveAnims)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local ParkourRules = require(ReplicatedStorage.Shared.Parkour)
local SparringBot = require(ReplicatedStorage.Shared.SparringBot)

local Combat = require(script.Parent.Combat)
local FistStyle = require(script.Parent.Combat.FistStyle)
local Body = require(script.Parent.Parent.AbilityFx.Body)
local Feel = require(script.Parent.Parent.Feel)
local MoveFx = require(script.MoveFx)
local SandFloat = require(script.Parent.Parent.WeaponFx.SandFloat)
local ViewAngle = require(script.Parent.Parent.ViewAngle)
local Stance = require(script.Stance)
local Parkour = require(script.Parent.Parkour)

local GROUND_RAY = 4 -- studs below the root; an R6 root stands 3 studs above the floor
local MAX_GROUND_VY = 6 -- faster vertical speed counts as air
local GROUND_IN = 0.1 -- seconds for the ground pose to replace the air pose on touchdown
local JUMP_IN, FALL_IN = 0.1, 0.3 -- seconds for the jump or fall clip to replace what came before it
local JUMP_VY = 10 -- studs/s up when leaving the ground that counts as a jump, not a step off an edge
local LAND_IN, LAND_OUT = 0.06, 0.25 -- seconds the landing clip fades in and out
local LAND_MOVING = 0.15 -- seconds before the landing starts to fade when the body keeps moving (still: the whole clip)
local MIN_LAND_FALL = 12 -- studs/s falling below which a touchdown plays no landing
local CLIMB_SPEED = 12 -- studs/s up at which the climb clip plays at its own speed
local CROUCH_FADE = 0.2 -- seconds
local CRAWL_IN, CRAWL_OUT = 0.15, 0.2 -- seconds for the crawl clips to replace the crouch and back
local CRAWL_STRIDE = 4.75 -- studs per crawl cycle (the clip's length at the pack's 3 studs/s)
local BACKWARD = 0.2 -- share of the speed going back past which the stride plays backwards
local SPRINT_ON, SPRINT_OFF = 0.15, 0.05 -- sprint share at which a sprint counts as started and as over
local SLIDE_DUST = 0.06 -- seconds between puffs under a slide
local SLIDE_UP = 0.15 -- seconds for the way up from a slide to fade into the stride
local SLOPE_RATE = 14 -- how fast a sliding body lies down along a slope
local PUNCH = { angle = 0.6, omega = 6 } -- the body throws itself forward as a sprint starts (radians, spring rate)
local SPECIAL_IN, SPECIAL_OUT = 0.15, 0.2 -- seconds for the climb or swim pose to fade in and out
local POSE_RANGE = 400 -- studs from the camera past which other players are not posed
local POSE_RANGE_LOW = 200 -- the same on the Low tier
local POSE_GAP = 20 -- studs back inside the range before posing starts again, so the edge does not flicker
local MOVE_FULL = 3 -- studs/s at which the stride pose is fully in
local OMEGA = { move = 10, sprint = 8, vel = 10, head = 10, swim = 5 }
local SEND_EVERY, SEND_MIN_CHANGE = 0.2, 2 -- seconds, degrees
-- ponytail: dash and double jump are guessed from the velocity because Movement keeps them in locals; a character
-- attribute set by Movement would be exact.
local HOVER_IN, HOVER_OUT = 0.6, 0.25 -- seconds for the sand to lift the body and let it down
local HOVER_AFTER = 0.2 -- seconds on the ground before it lifts again
local HEAD_ROOM = 2.2 -- studs from the root to the top of the head, and a little air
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
	vx: number, -- smoothed velocity in the character's space
	vxV: number,
	vz: number,
	vzV: number,
	punch: number, -- sprint start: extra lean forward (radians)
	punchV: number,
	sprinting: boolean,
	launch: number, -- strides into the sprint start clip; below 0 it waits for its foot, huge when it is over
	launchFlip: boolean, -- mirrored: it starts on the other foot
	exit: number, -- seconds since a slide ended on the ground
	slope: number, -- how steep the way of a slide is, radians, uphill positive
	dust: number, -- seconds since the slide's last dust
	yaw: number,
	yawV: number,
	pitch: number,
	pitchV: number,
	landKind: string, -- landing clip
	landTime: number, -- seconds since touchdown
	leaveY: number, -- height where the feet left the ground
	peakY: number, -- highest point since leaving the ground
	offTime: number, -- seconds since leaving the ground (kept through the landing fade)
	jumpTime: number, -- seconds into the jump clip; past its end the fall clip shows
	jumped: boolean,
	fallSpeed: number,
	special: number, -- climb or swim pose weight
	kind: string, -- "climb" or "swim": which pose special shows
	climbPhase: number,
	swimPhase: number,
	swimK: number,
	swimKV: number,
	lastVy: number,
	airTime: number,
	dash: number, -- dash kick weight 0..1
	dashing: boolean,
	dashTime: number, -- seconds since the dash started
	dashYaw: number, -- which way it goes in the body's own space, radians, left positive
	flip: number, -- flip progress 0..1, or -1 when not flipping
	wasGround: boolean, -- on the ground last frame (jump takeoff)
	fxSwim: boolean, -- in the water last frame (splash on entry)
	pk: number, -- parkour pose weight 0..1
	pkKind: string?, -- the parkour move shown (kept while it fades out)
	pkTime: number, -- seconds since that move started
	crouch: number,
	crawl: number,
	crawling: boolean,
	crawlTime: number, -- seconds since crawling started or ended
	feetL: number,
	feetR: number,
	hover: number, -- 0..1, carried by the sand of a Sun Spear
	charge: number, -- 0..1, that Sun Spear is full
	room: number, -- studs the sand may lift it under this roof
}

local rigs: { [Model]: Rig | false } = setmetatable({}, { __mode = "k" }) :: any
local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any
local far: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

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
			idleTime = math.random() * MoveAnims.length("idle"), -- players breathe out of step
			ground = 0,
			move = 0,
			moveV = 0,
			sprint = 0,
			sprintV = 0,
			vx = 0,
			vxV = 0,
			vz = 0,
			vzV = 0,
			punch = 0,
			punchV = 0,
			sprinting = false,
			launch = math.huge,
			launchFlip = false,
			exit = math.huge,
			slope = 0,
			dust = 0,
			yaw = 0,
			yawV = 0,
			pitch = 0,
			pitchV = 0,
			landKind = "landNormal",
			landTime = math.huge,
			leaveY = 0,
			peakY = -math.huge,
			offTime = 0,
			jumpTime = math.huge,
			jumped = false,
			fallSpeed = 0,
			special = 0,
			kind = "climb",
			climbPhase = 0,
			swimPhase = 0,
			swimK = 0,
			swimKV = 0,
			lastVy = 0,
			airTime = 0,
			dash = 0,
			dashing = false,
			dashTime = 0,
			dashYaw = 0,
			flip = -1,
			wasGround = true,
			fxSwim = false,
			pk = 0,
			pkKind = nil,
			pkTime = 0,
			crouch = 0,
			crawl = 0,
			crawling = false,
			crawlTime = math.huge,
			feetL = 0,
			feetR = 0,
			hover = 0,
			charge = 0,
			room = 0,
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

local function fade(w: number, on: boolean, inTime: number, outTime: number, dt: number): number
	return math.clamp(w + (if on then dt / inTime else -dt / outTime), 0, 1)
end

-- -1 while the body moves backwards (the stride plays backwards), else 1.
local function strideWay(back: number): number
	return if back > BACKWARD then -1 else 1
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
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

-- Neck pose: the clip's own head move on top of the look, whatever way the body leans.
local function headPose(root: CFrame, head: CFrame?, yaw: number, pitch: number): CFrame
	local neck = AnimSets.neck(root, yaw, pitch)
	return if head then CFrame.new(head.Position) * neck * head.Rotation else neck
end

-- Climb or swim pose over everything else, at the special weight (eased).
local function blendSpecial(char: Model, rig: Rig, s: State)
	if s.special <= 0 then
		return
	end
	local w = s.special * s.special * (3 - 2 * s.special)
	local limbs: any, rootPose, neckPose
	if s.kind == "climb" then
		limbs = MoveAnims.sample("climb", s.climbPhase * MoveAnims.length("climb"))
		rootPose = limbs.Root
		neckPose = headPose(rootPose, limbs.Head, 0, 0)
	else
		limbs, rootPose, neckPose = AnimSets.swim(s.swimPhase, math.clamp(s.swimK, 0, 1))
	end
	blend(rig.LeftHip, limbs.LeftHip, w)
	blend(rig.RightHip, limbs.RightHip, w)
	blend(rig.LeftShoulder, limbs.LeftShoulder, w)
	if FistStyle.on(char) then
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
		s.climbPhase = (s.climbPhase + velocity.Y / CLIMB_SPEED * dt / MoveAnims.length("climb")) % 1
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
		s.fallSpeed = 0 -- no landing for climbing off or leaving the water
		s.peakY = rig.root.Position.Y
	end
end

-- Dash, flip and crouch state from the velocity Movement sets and the Crouching attribute.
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
	local f = AnimSets.FLIP
	if onGround then
		s.flip = -1
	elseif s.flip >= 0 then
		s.flip += dt / f.duration
		if s.flip >= 1 then
			s.flip = -1
		end
	elseif kick > f.minKick and vy > f.minKick and s.airTime > f.minAir then
		s.flip = 0
		MoveFx.event(char, root, "flip")
	end
	local d = AnimSets.DASH
	local dashing = speed > base * MovementConfig.SPRINT_MULT + d.minOver and not (s.pk > 0 and s.pkKind == "slide")
	s.dashTime += dt
	if dashing then
		if not s.dashing then
			s.dashTime = 0
			MoveFx.event(char, root, "dash")
		end
		-- With the camera locked the body does not turn, so the kick turns instead.
		local way = root.CFrame:VectorToObjectSpace(velocity)
		s.dashYaw = math.atan2(-way.X, -way.Z)
	end
	s.dashing = dashing
	s.dash = fade(s.dash, dashing, d.blendIn, d.blendOut, dt)
	s.crouch = fade(s.crouch, onGround and char:GetAttribute("Crouching") == true, CROUCH_FADE, CROUCH_FADE, dt)
	local crawling = char:GetAttribute("Crawling") == true
	if crawling ~= s.crawling then
		s.crawling, s.crawlTime = crawling, 0
	end
	s.crawlTime += dt
	local show = onGround and (crawling or s.crawlTime < MoveAnims.length("crawlUp"))
	s.crawl = fade(s.crawl, show, CRAWL_IN, CRAWL_OUT, dt)
end

-- The crawl: the way down from a crouch, the loop, then the way back up.
local function crawlPose(s: State, move: number): MoveAnims.Pose
	if not s.crawling then
		return MoveAnims.sample("crawlUp", s.crawlTime)
	end
	local pose = MoveAnims.mix(MoveAnims.sample("crawlIdle", s.idleTime), MoveAnims.stride("crawl", s.phase), move)
	local down = MoveAnims.length("crawlDown")
	return MoveAnims.mix(
		MoveAnims.sample("crawlDown", math.min(s.crawlTime, down)),
		pose,
		smooth((s.crawlTime - down) / CRAWL_OUT)
	)
end

-- A hard landing of your own character shakes the camera and stops the feet for a moment. A jump that lands where it
-- started is no fall; past the height that hurts, the whole way down counts.
local function landHard(char: Model, s: State, y: number)
	local drop = s.peakY - y
	if drop <= BodyConfig.LARGE_DROP then
		drop = s.leaveY - y
	end
	local tier = BodyConfig.fallTier(drop)
	if tier == "none" then
		return
	end
	Feel.shake(BodyConfig.fallShake(drop))
	local hold = if tier == "large" then BodyConfig.LARGE_HOLD else BodyConfig.SMALL_HOLD
	char:SetAttribute("MoveHold", os.clock() + hold)
end

-- Looks only: the body rises over its root, which stays where it is. Returns how far it is lifted (0..1) and the studs.
local function stepHover(char: Model, rig: Rig, s: State, onGround: boolean, move: number, dt: number): (number, number)
	local sand = Combat.sand(char)
	local mine = char == player.Character and ViewAngle.first() -- the eye stays down, so the arms must too
	local busy = s.crouch > 0 or s.crawl > 0 or s.pk > 0 or s.dash > 0 or s.flip >= 0 or s.special > 0
	local on = sand ~= nil and onGround and not busy and not mine and s.landTime > HOVER_AFTER
	s.hover = fade(s.hover, on, HOVER_IN, HOVER_OUT, dt)
	s.charge = fade(s.charge, sand == "full", HOVER_IN, HOVER_IN, dt)
	local w, full = smooth(s.hover), smooth(s.charge)
	if w > 0 then
		local high = AnimSets.HOVER.low + (AnimSets.HOVER.lift - AnimSets.HOVER.low) * full
		local up = Vector3.new(0, HEAD_ROOM + high, 0)
		local roof = workspace:Raycast(rig.root.Position, up, rig.params)
		local room = if roof then math.clamp(roof.Distance - HEAD_ROOM, 0, high) else high
		s.room += (room - s.room) * (1 - math.exp(-14 * dt))
	end
	local lift = w * s.room
	local calm = if sand and onGround then (1 - w) * (1 - 0.75 * move) else 0
	SandFloat.step(char, rig.root, calm, w, full, lift, move, dt, Combat.quality())
	return w, lift
end

-- Height (studs) of the ground under a point beside the root, relative to where an R6 foot stands; 0 when none.
local function groundRise(rig: Rig, side: number): number
	local cf = rig.root.CFrame
	local hit =
		workspace:Raycast((cf * CFrame.new(0.5 * side, 0, 0)).Position, Vector3.new(0, -FEET_RAY, 0), rig.params)
	return if hit then AnimSets.feetLift(hit.Position.Y - (cf.Position.Y - 3)) else 0
end

-- `near` false: every state, effect and weapon step still runs, only this file's own joint math is skipped.
local function step(char: Model, dt: number, near: boolean)
	local rig = rigOf(char)
	if not rig then
		return
	end
	local s = stateOf(char)
	-- The picture of a parry or a dodge stops the pose, not the body: no clock below moves on. What runs by the real time
	-- gets `passed`: the wait for a double jump, an ability's clip (its effects do not wait), a weapon's cloth and sand.
	local passed = dt
	if Combat.frozen(char) then
		dt = 0
		s.airTime += passed
	end
	local root = rig.root
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local base = rig.humanoid:GetAttribute("BaseSpeed")
	local baseSpeed = if type(base) == "number" and base > 0 then base else 16

	local active = posable(rig.humanoid)
	local onGround = active and grounded(rig, velocity)
	-- Landing: on touchdown the clip for the height fallen starts.
	if onGround then
		if not s.wasGround and s.fallSpeed > MIN_LAND_FALL then
			s.landKind, s.landTime = MoveAnims.landing(s.peakY - root.Position.Y), 0
			if s.fallSpeed > 15 then
				MoveFx.event(char, root, "land", s.fallSpeed)
			end
			if char == player.Character then
				landHard(char, s, root.Position.Y)
			end
		end
		s.fallSpeed = 0
		s.peakY = root.Position.Y
	else
		s.fallSpeed = math.max(s.fallSpeed, -velocity.Y)
		s.peakY = math.max(s.peakY, root.Position.Y)
		if s.wasGround then
			s.offTime = 0
			s.leaveY = root.Position.Y
			s.jumped = active and velocity.Y > JUMP_VY
			s.jumpTime = if s.jumped then 0 else math.huge
			if s.jumped then
				MoveFx.event(char, root, "jump")
			end
		end
	end
	s.wasGround = onGround
	s.landTime += dt
	s.jumpTime += dt
	s.offTime += dt
	s.ground = fade(s.ground, onGround, GROUND_IN, if s.jumped then JUMP_IN else FALL_IN, dt)
	local g = smooth(s.ground)

	-- Smoothed speeds, in the character's own space.
	local cf = root.CFrame
	local localVel = cf:VectorToObjectSpace(flat)
	s.move, s.moveV = AnimSets.spring(s.move, s.moveV, math.clamp(speed / MOVE_FULL, 0, 1), OMEGA.move, dt)
	local sprintTarget = AnimSets.sprintWeight(speed, baseSpeed)
	s.sprint, s.sprintV = AnimSets.spring(s.sprint, s.sprintV, sprintTarget, OMEGA.sprint, dt)
	s.vx, s.vxV = AnimSets.spring(s.vx, s.vxV, localVel.X, OMEGA.vel, dt)
	s.vz, s.vzV = AnimSets.spring(s.vz, s.vzV, localVel.Z, OMEGA.vel, dt)
	local move = math.clamp(s.move, 0, 1)
	local sprint = math.clamp(s.sprint, 0, 1)
	if sprintTarget > SPRINT_ON and onGround and not s.sprinting and s.pk <= 0 then
		s.sprinting = true
		local wait = (MoveAnims.LAUNCH.from - s.phase) % 1
		s.launchFlip = wait > 0.5
		s.launch = -(wait % 0.5)
		MoveFx.event(char, root, "sprint")
		s.punchV += PUNCH.angle * PUNCH.omega * math.exp(1)
	elseif sprintTarget < SPRINT_OFF then
		s.sprinting = false
	end
	s.punch, s.punchV = AnimSets.spring(s.punch, s.punchV, 0, PUNCH.omega, dt)

	local yawTarget, pitchTarget = lookTarget(char, root)
	s.yaw, s.yawV = AnimSets.spring(s.yaw, s.yawV, yawTarget, OMEGA.head, dt)
	s.pitch, s.pitchV = AnimSets.spring(s.pitch, s.pitchV, pitchTarget, OMEGA.head, dt)

	local climbWas = s.climbPhase
	stepSpecial(rig, s, velocity, dt)
	local swimming = s.special > 0 and s.kind == "swim"
	if swimming and not s.fxSwim then
		MoveFx.event(char, root, "swim")
	end
	s.fxSwim = swimming
	if s.special > 0.5 and s.kind == "climb" and math.floor(climbWas * 4) ~= math.floor(s.climbPhase * 4) then
		MoveFx.event(char, root, "climb")
	end
	-- Parkour: the local move straight from Client.Systems.Parkour, other players' from the attribute the server sets.
	local pkNow: string? = if char == player.Character then Parkour.state() else nil
	if char ~= player.Character then
		local a = char:GetAttribute("Parkour")
		pkNow = if ParkourRules.isKind(a) then a :: string else nil
	end
	if pkNow and dt > 0 and (pkNow ~= s.pkKind or s.pk <= 0) then -- in a hold s.pk stays 0: it would start every frame
		s.pkKind, s.pkTime = pkNow, 0
		MoveFx.event(char, root, if pkNow == "ledge" or pkNow == "slide" then pkNow else "wall")
	end
	local slope = if onGround and speed > MOVE_FULL then math.clamp(math.atan2(velocity.Y, speed), -0.7, 0.7) else 0
	s.slope += (slope - s.slope) * (1 - math.exp(-SLOPE_RATE * dt))
	if pkNow == "slide" then
		s.exit = if s.pk >= 1 then 0 else math.huge -- only a slide that was seen in full has a way up
		s.dust += dt
		if s.dust > SLIDE_DUST then
			s.dust = 0
			MoveFx.event(char, root, "slidedust")
		end
	else
		s.exit = if onGround then s.exit + dt else math.huge
	end
	s.pkTime += dt
	s.pk = fade(s.pk, pkNow ~= nil, 0.08, 0.15, dt)
	if s.pk > 0 then
		s.fallSpeed = 0 -- landing from a ledge is no hard fall
		s.peakY = root.Position.Y
		if pkNow then -- not while it fades out: a slide jump is already rising then, and its landing is no fall
			s.leaveY = root.Position.Y
		end
		if pkNow == "wallL" or pkNow == "wallR" then
			local was = s.phase
			s.phase = (s.phase + speed * dt / AnimSets.cycleLength(1, baseSpeed)) % 1
			if math.floor(was * 2 + 0.5) % 2 ~= math.floor(s.phase * 2 + 0.5) % 2 then
				MoveFx.event(char, root, "wallstep")
			end
		end
	end
	stepMoves(char, root, s, velocity, speed, baseSpeed, onGround, dt)
	local hoverW, lift = stepHover(char, rig, s, onGround, move, dt)
	local weight = if active then 1 else g -- how much of the pose below replaces the Animate script's
	if weight <= 0 then
		if near then
			blendSpecial(char, rig, s)
		end
		return
	end
	local gait = Vector3.new(s.vx, 0, s.vz)
	local share = gait / math.max(gait.Magnitude, MOVE_FULL) -- which way the body moves in its own space, 0..1
	if onGround then
		local was = s.phase
		local cycle = AnimSets.cycleLength(sprint, baseSpeed)
		cycle += (AnimSets.STRIDE.crouch * baseSpeed / 16 - cycle) * s.crouch
		cycle += (CRAWL_STRIDE - cycle) * s.crawl
		local way = strideWay(share.Z)
		s.phase = (s.phase + way * speed * dt / cycle) % 1
		s.launch += speed * dt / cycle
		-- A foot strikes as each leg reaches its front (a quarter and three quarters of the stride).
		if
			speed > MOVE_FULL
			and s.ground > 0.5
			and hoverW < 0.5
			and pkNow ~= "slide"
			and math.floor(was * 2 + 0.5) % 2 ~= math.floor(s.phase * 2 + 0.5) % 2
		then
			MoveFx.step(char, root, sprint)
		end
	end

	-- Ground: idle, the stride over it as the body starts moving, crouch, then the landing.
	local lean = MoveAnims.LEAN
	local full = math.min(speed / baseSpeed, 1)
	s.idleTime += dt
	local pose = MoveAnims.sample("idle", s.idleTime)
	local landHold = MoveAnims.length(s.landKind)
	landHold += (LAND_MOVING - landHold) * move * full
	local landW = math.min(s.landTime / LAND_IN, 1) * smooth(1 - (s.landTime - landHold) / LAND_OUT)
	local tuck: any, flipW, spin = nil, 0, CFrame.identity
	if s.flip >= 0 then
		tuck, flipW, spin = AnimSets.flip(s.flip)
	end
	if near then
		if move > 0 and s.ground > 0 then
			local stride = MoveAnims.mix(MoveAnims.stride("walk", s.phase), MoveAnims.stride("run", s.phase), sprint)
			stride = MoveAnims.steer(stride, share.X, share.Z, (lean.walk + (lean.run - lean.walk) * sprint) * full)
			stride.Root = CFrame.Angles(-s.punch, 0, 0) * (stride.Root :: CFrame)
			if s.launch > 0 and s.launch < math.huge and strideWay(share.Z) > 0 then
				local start, w = MoveAnims.launch(s.launch, s.launchFlip)
				stride = MoveAnims.mix(stride, start, w)
			end
			pose = MoveAnims.mix(pose, stride, move)
		end
		if s.crouch > 0 then
			local low = MoveAnims.mix(MoveAnims.sample("crouch", 0), MoveAnims.stride("crouchWalk", s.phase), move)
			pose =
				MoveAnims.mix(pose, MoveAnims.steer(low, share.X * move, share.Z * move, lean.crouch), smooth(s.crouch))
		end
		if s.crawl > 0 then
			pose = MoveAnims.mix(pose, crawlPose(s, move), smooth(s.crawl))
		end
		if landW > 0 then
			pose = MoveAnims.mix(pose, MoveAnims.sample(s.landKind, s.landTime), landW)
		end
		-- Air: the jump clip, then the fall loop.
		if g < 1 and active then
			local jumpLength = MoveAnims.length("jump")
			local air = MoveAnims.sample("fall", s.offTime)
			local jumpW = 1 - smooth((s.jumpTime - jumpLength) / FALL_IN)
			if jumpW > 0 then
				air = MoveAnims.mix(air, MoveAnims.sample("jump", s.jumpTime), jumpW)
			end
			pose = MoveAnims.mix(air, pose, g)
		end
		-- Moves on top: the dash kick, parkour, then the flip's tuck over everything.
		local function over(limbs: AnimSets.Limbs, body: CFrame?, w: number)
			pose = MoveAnims.mix(pose, {
				Root = body,
				Head = if body then CFrame.new() else nil,
				LeftHip = limbs.LeftHip,
				RightHip = limbs.RightHip,
				LeftShoulder = limbs.LeftShoulder,
				RightShoulder = limbs.RightShoulder,
			}, w)
		end
		if hoverW > 0 then
			local limbs, body = AnimSets.hover(s.idleTime, share.X * full, -share.Z * full, sprint)
			over(limbs, body, hoverW)
		end
		if s.dash > 0 then
			pose = MoveAnims.mix(pose, MoveAnims.kick(s.dashTime, s.dashYaw), smooth(s.dash))
		end
		local exitW = smooth((MoveAnims.length("slideExit") - s.exit) / SLIDE_UP) * g
		if exitW > 0 then
			pose = MoveAnims.mix(pose, MoveAnims.sample("slideExit", s.exit), exitW)
		end
		if s.pk > 0 and s.pkKind then
			if s.pkKind == "ledge" then
				local up, inward = ParkourRules.ledgePath(s.pkTime)
				local limbs, w, pkLean = AnimSets.ledge(up, inward)
				over(limbs, AnimSets.root(pkLean, 0, 0), smooth(s.pk * w))
			elseif s.pkKind == "slide" then
				pose = MoveAnims.mix(pose, MoveAnims.slide(s.pkTime, s.slope), smooth(s.pk))
			else
				local limbs, pkLean, pkRoll = AnimSets.wallRun(s.phase, if s.pkKind == "wallR" then 1 else -1)
				over(limbs, AnimSets.root(pkLean, pkRoll, 0), smooth(s.pk))
			end
		end
		if tuck then
			over(tuck, nil, flipW)
		end
	end

	-- Bare hands: punches, block and hurt clips over the whole body.
	pose = Combat.fistPose(char, pose, (1 - s.special) * (1 - flipW) * (1 - s.crawl), dt)

	local feetW = g * (1 - s.crouch) * (1 - s.dash) * (1 - math.max(landW, 0)) * (1 - hoverW)
	pose = Combat.bodyPose(char, pose, feetW, move, (1 - s.special) * (1 - flipW) * (1 - s.crawl), dt)
	feetW *= 1 - move

	if near then
		-- Standing still: each leg slides to meet the ground under its foot (steps, slopes).
		local k = 1 - math.exp(-AnimSets.FEET.omega * dt)
		s.feetL += ((if feetW > 0 then groundRise(rig, -1) * feetW else 0) - s.feetL) * k
		s.feetR += ((if feetW > 0 then groundRise(rig, 1) * feetW else 0) - s.feetR) * k

		local rootPose = CFrame.new(0, lift, 0) * (pose.Root :: CFrame)
		blend(rig.LeftHip, CFrame.new(0, s.feetL, 0) * (pose.LeftHip :: CFrame), weight)
		blend(rig.RightHip, CFrame.new(0, s.feetR, 0) * (pose.RightHip :: CFrame), weight)
		blend(rig.LeftShoulder, pose.LeftShoulder :: CFrame, weight)
		-- A held tool keeps the Animate script's arm-out hold; bare hands have nothing to hold.
		local free = if FistStyle.on(char) then 1 else Combat.free(char) -- or a weapon put away
		if free > 0 then
			blend(rig.RightShoulder, pose.RightShoulder :: CFrame, weight * free)
		end
		-- The flip spins the whole body about its middle; the head turns with it.
		local upright = (1 - flipW) * (1 - s.crawl)
		blend(rig.root6, spin * rootPose, weight)
		blend(rig.neck, headPose(rootPose, pose.Head, s.yaw * upright, s.pitch * upright), weight)
	end
	-- A held weapon (Systems/Combat) poses the arms and turns the body on top of the stride.
	-- Over the sand it does not walk: the arms hold still.
	local walk = move * (1 - hoverW)
	local info = { move = walk, phase = s.phase, special = math.max(s.special, s.crawl), flip = flipW, dt = dt }
	Combat.pose(char, rig, info)
	if near then
		blendSpecial(char, rig, s)
	end
	Body.pose(char, rig :: any, 1 - info.special, move, passed)
	info.dt = passed
	Combat.place(char, rig, info) -- last: the weapon follows the arms as they are now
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

-- True while another player's body is too far from the camera to be worth posing; default clips and held weapon only.
local function tooFar(char: Model): boolean
	local root = char:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if not (camera and root and root:IsA("BasePart")) then
		return false
	end
	local range = if player:GetAttribute("QualityTier") == "Performance" then POSE_RANGE_LOW else POSE_RANGE
	if far[char] then
		range -= POSE_GAP
	end
	local away = (root.Position - camera.CFrame.Position).Magnitude > range
	far[char] = away
	return away
end

function CharacterAnims.start()
	task.spawn(function()
		Net.fireServer("CharacterAnims.Look", 0, 0)
		remoteReady = true
		Stance.ready()
	end)
	Stance.start()
	-- After the Animator has written this frame's joint transforms (Roblox: set Transform in PreSimulation).
	RunService.PreSimulation:Connect(function(dt: number)
		for _, other in Players:GetPlayers() do
			local char = other.Character
			if char then
				step(char, dt, other == player or not tooFar(char))
			end
		end
		for _, bot in CollectionService:GetTagged(SparringBot.TAG) do -- moves like a player
			if bot:IsA("Model") and bot:IsDescendantOf(workspace) then
				step(bot, dt, true)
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

--!strict
-- Puts the player's animation set (Shared.AnimSets) into the default Animate script of each new character, so the
-- built-in walk/run/jump logic plays our clips. The set name comes from the player attribute AnimSet (none = Default).
-- Each frame it also matches the run clip's cadence to the real ground speed, poses every joint from the smooth run
-- cycle (Shared.AnimSets.runPose) while running and from the jump curves (airPose, landPose) in the air and on landing,
-- and keeps the head level, facing ahead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)

-- Share of the head's tilt and turn the neck takes back out while running (1 = head fully level, facing ahead).
local HEAD_STEADY = 1

local JOINTS = {
	"Root",
	"Waist",
	"Neck",
	"LeftShoulder",
	"RightShoulder",
	"LeftElbow",
	"RightElbow",
	"LeftWrist",
	"RightWrist",
	"LeftHip",
	"RightHip",
	"LeftKnee",
	"RightKnee",
	"LeftAnkle",
	"RightAnkle",
}

local player = Players.LocalPlayer
local CharacterAnims = {}

type Joints = { [string]: AnimationConstraint }
local jointCache: { [Model]: Joints } = setmetatable({}, { __mode = "k" }) :: any

-- The R15 joints step() drives, found once per character; nil when one is missing.
local function joints(char: Model): Joints?
	local cached = jointCache[char]
	if cached then
		return cached
	end
	local found: Joints = {}
	for _, name in JOINTS do
		local joint = char:FindFirstChild(name, true)
		if not (joint and joint:IsA("AnimationConstraint")) then
			return nil
		end
		found[name] = joint
	end
	jointCache[char] = found
	return found
end

local function idOf(track: AnimationTrack): number?
	return tonumber(string.match(track.Animation and track.Animation.AnimationId or "", "%d+$"))
end

local function apply(char: Model)
	local animate = char:WaitForChild("Animate", 10)
	if not animate then
		return
	end
	local setName = player:GetAttribute("AnimSet")
	for _, slot in animate:GetChildren() do
		local id = slot:IsA("StringValue")
			and AnimSets.idFor(if type(setName) == "string" then setName else nil, slot.Name)
		if id then
			for _, anim in slot:GetChildren() do
				-- Animate listens to each Animation's Changed signal and reloads the slot.
				if anim:IsA("Animation") then
					anim.AnimationId = `rbxassetid://{id}`
				end
			end
		end
	end
end

-- Stride phase of the run cycle (0..1); it advances with distance run, so the cadence follows the ground speed.
local runPhase = 0
-- Jump state: air blend (0..1 before easing), seconds in the air this time, the last air vertical speed, and the
-- landing bend spring (value, speed, push, rate).
local airT, airTime, airVy = 0, 0, 0
-- Run weight at the last ground frame; held in the air so the run pose does not fade (with the run clip) faster than
-- the air pose blends in.
local groundRun = 0
local bend, bendSpeed, bendPush, bendOmega = 0, 0, 0, AnimSets.JUMP.land.lightOmega

-- Blends a pose into the joints by weight. The Root keeps rootPos as its offset; other joints keep their own.
local function setPose(j: Joints, pose: { [string]: AnimSets.Angles }, weight: number, rootPos: Vector3)
	for name, a in pose do
		local joint = j[name]
		local target = CFrame.Angles(math.rad(a.x), math.rad(a.y), math.rad(a.z))
			+ (if name == "Root" then rootPos else joint.Transform.Position)
		joint.Transform = joint.Transform:Lerp(target, weight)
	end
end

local function isAir(state: Enum.HumanoidStateType): boolean
	return state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
end

-- Runs each frame for the local character: speed-matched playback, then the run, jump and landing poses and the
-- steady head.
local function step(dt: number)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and humanoid and animator and root) then
		return
	end
	local j = joints(char)
	if not j then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local flat = velocity * Vector3.new(1, 0, 1)
	local runWeight = 0
	for _, track in animator:GetPlayingAnimationTracks() do
		local id = idOf(track)
		local rate = id and AnimSets.playRate(id, flat.Magnitude)
		if rate then
			if math.abs(track.Speed - rate) > 0.01 then
				track:AdjustSpeed(rate)
			end
			runWeight = math.max(runWeight, track.WeightCurrent)
		end
	end
	-- Air: blend in over JUMP.blend seconds and out over JUMP.blendOut, so the legs move into and out of the jump
	-- instead of snapping.
	local inAir = isAir(humanoid:GetState())
	airT = math.clamp(airT + (if inAir then dt / AnimSets.JUMP.blend else -dt / AnimSets.JUMP.blendOut), 0, 1)
	local airWeight = AnimSets.ease(airT)
	if inAir then
		runWeight = groundRun
	else
		groundRun = runWeight
	end
	if inAir then
		airTime += dt
		airVy = velocity.Y
	elseif airTime > 0 then
		-- Touch-down: a normal jump gives a small bend, a long fall a deep, slower one, a tiny bounce almost none.
		local depth, omega = AnimSets.landing(-airVy)
		bendOmega = omega
		bendPush += AnimSets.landKick(depth) * AnimSets.ease(airTime / AnimSets.JUMP.land.settle)
		airTime = 0
	end
	bend, bendSpeed, bendPush = AnimSets.landStep(bend, bendSpeed, bendPush, bendOmega, dt)

	if runWeight > 0 then
		runPhase = (runPhase + dt * flat.Magnitude / AnimSets.RUN.cycleLength) % 1
		local pose, bob = AnimSets.runPose(runPhase)
		setPose(j, pose, runWeight, Vector3.new(0, bob, 0))
	end
	if airWeight > 0 then
		-- After touch-down the fading pose keeps the last air speed (the ground speed, 0, is the tucked top pose).
		setPose(j, AnimSets.airPose(if inAir then velocity.Y else airVy), airWeight, Vector3.zero)
	end
	if bend > 0.001 then
		local add, drop = AnimSets.landPose(bend)
		for name, a in add do
			j[name].Transform = CFrame.Angles(math.rad(a.x), 0, 0) * j[name].Transform
		end
		j.Root.Transform = CFrame.new(0, -drop, 0) * j.Root.Transform
	end
	-- Head: faces straight ahead, chin up, whatever the hips and chest do.
	local steadyWeight = HEAD_STEADY * math.max(runWeight, airWeight)
	if steadyWeight > 0 then
		local body = (j.Root.Transform * j.Waist.Transform).Rotation
		local head = body * j.Neck.Transform.Rotation
		j.Neck.Transform = body:Inverse() * head:Lerp(CFrame.identity, steadyWeight) + j.Neck.Transform.Position
	end
end

function CharacterAnims.start()
	player.CharacterAdded:Connect(apply)
	player:GetAttributeChangedSignal("AnimSet"):Connect(function()
		if player.Character then
			apply(player.Character)
		end
	end)
	if player.Character then
		apply(player.Character)
	end
	-- After the Animator has written this frame's joint transforms (Roblox: set Transform in PreSimulation).
	RunService.PreSimulation:Connect(step)
end

return CharacterAnims

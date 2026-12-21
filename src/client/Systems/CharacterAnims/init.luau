--!strict
-- Puts the player's animation set (Shared.AnimSets) into the default Animate script of each new character, so the
-- built-in walk/run/jump logic plays our clips. The set name comes from the player attribute AnimSet (none = Default).
-- Each frame it also matches the run clip's cadence to the real ground speed, and while running poses every joint from
-- the smooth run cycle (Shared.AnimSets.runPose) and keeps the head level, facing ahead.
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

-- Runs each frame for the local character: speed-matched playback, then the run pose and the steady head.
local function step(dt: number)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and animator and root) then
		return
	end
	local flat = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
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
	if runWeight <= 0 then
		return
	end
	local j = joints(char)
	if not j then
		return
	end
	runPhase = (runPhase + dt * flat.Magnitude / AnimSets.RUN.cycleLength) % 1
	local pose, bob = AnimSets.runPose(runPhase)
	for name, a in pose do
		local joint = j[name]
		local target = CFrame.Angles(math.rad(a.x), math.rad(a.y), math.rad(a.z))
		if name == "Root" then
			target += Vector3.new(0, bob, 0)
		else
			target += joint.Transform.Position
		end
		joint.Transform = joint.Transform:Lerp(target, runWeight)
	end
	-- Head: faces straight ahead, chin up, whatever the hips and chest do.
	local body = (j.Root.Transform * j.Waist.Transform).Rotation
	local head = body * j.Neck.Transform.Rotation
	local steady = body:Inverse() * head:Lerp(CFrame.identity, HEAD_STEADY * runWeight)
	j.Neck.Transform = steady + j.Neck.Transform.Position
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

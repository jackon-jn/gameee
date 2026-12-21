--!strict
-- Puts the player's animation set (Shared.AnimSets) into the default Animate script of each new character, so the
-- built-in walk/run/jump logic plays our clips. The set name comes from the player attribute AnimSet (none = Default).
-- Each frame it also matches the run clip's cadence to the real ground speed, and while running drives the arms from
-- the opposite hip (Shared.AnimSets.runArm), lengthens the stride (runLeg) and keeps the head level, facing ahead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)

-- Share of the head's tilt and turn the neck takes back out while running (1 = head fully level, facing ahead).
local HEAD_STEADY = 0.9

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

-- Adds delta degrees of pitch to a joint, keeping its other rotation (CFrame.Angles applies X first).
local function addPitch(joint: AnimationConstraint, delta: number)
	joint.Transform = CFrame.Angles(math.rad(delta), 0, 0) * joint.Transform
end

local function pitchOf(joint: AnimationConstraint): number
	return math.deg((joint.Transform:ToEulerAnglesXYZ()))
end

-- Widens one leg's stride (Shared.AnimSets.runLeg), blended by weight.
local function strideLeg(hip: AnimationConstraint, knee: AnimationConstraint, weight: number)
	local hipPitch, kneePitch = pitchOf(hip), pitchOf(knee)
	local newHip, newKnee = AnimSets.runLeg(hipPitch, kneePitch)
	addPitch(hip, (newHip - hipPitch) * weight)
	addPitch(knee, (newKnee - kneePitch) * weight)
end

-- Overwrites one arm's shoulder and elbow from the opposite hip, and holds the wrist straight (the clip lets the hand
-- flop); out is +1 for the right arm, -1 for the left.
local function swingArm(
	shoulder: AnimationConstraint,
	elbow: AnimationConstraint,
	wrist: AnimationConstraint,
	hip: AnimationConstraint,
	out: number,
	weight: number
)
	local pitch, bend = AnimSets.runArm(pitchOf(hip))
	local arm = CFrame.Angles(math.rad(pitch), 0, math.rad(AnimSets.RUN_ARMS.outward * out))
	shoulder.Transform = shoulder.Transform:Lerp(arm + shoulder.Transform.Position, weight)
	elbow.Transform = elbow.Transform:Lerp(CFrame.Angles(math.rad(bend), 0, 0) + elbow.Transform.Position, weight)
	wrist.Transform = wrist.Transform:Lerp(CFrame.new(wrist.Transform.Position), weight)
end

-- Runs each frame for the local character: speed-matched playback, then run arms, a longer stride and the steady head.
local function step()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and animator and root) then
		return
	end
	local flat = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local runWeight, runId = 0, nil
	for _, track in animator:GetPlayingAnimationTracks() do
		local id = idOf(track)
		local rate = id and AnimSets.playRate(id, flat.Magnitude)
		if rate then
			if math.abs(track.Speed - rate) > 0.01 then
				track:AdjustSpeed(rate)
			end
			if track.WeightCurrent > runWeight then
				runWeight, runId = track.WeightCurrent, id
			end
		end
	end
	if runWeight <= 0 then
		return
	end
	local j = joints(char)
	if not j then
		return
	end
	-- Body: take out the clip's constant turn so both sides look the same.
	local yaw = runId and AnimSets.ROOT_YAW[runId]
	if yaw then
		j.Root.Transform = CFrame.Angles(0, math.rad(-yaw * runWeight), 0) * j.Root.Transform
	end
	-- Arms: each shoulder swings with the opposite hip, in line with the shoulder; elbow stays bent.
	swingArm(j.LeftShoulder, j.LeftElbow, j.LeftWrist, j.RightHip, -1, runWeight)
	swingArm(j.RightShoulder, j.RightElbow, j.RightWrist, j.LeftHip, 1, runWeight)
	-- Legs after the arms: the arms read the clip's own hip pitch.
	strideLeg(j.LeftHip, j.LeftKnee, runWeight)
	strideLeg(j.RightHip, j.RightKnee, runWeight)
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

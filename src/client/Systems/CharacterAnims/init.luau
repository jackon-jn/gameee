--!strict
-- Puts the player's animation set (Shared.AnimSets) into the default Animate script of each new character, so the
-- built-in walk/run/jump logic plays our clips. The set name comes from the player attribute AnimSet (none = Default).
-- Each frame it also matches the run clip's cadence to the real ground speed and keeps the head level while running.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)

-- Share of the hip and chest roll/yaw the neck takes back out while running (1 = head fully level).
local HEAD_STEADY = 0.85

local player = Players.LocalPlayer
local CharacterAnims = {}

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

-- Runs each frame for the local character: speed-matched playback, then the steady head.
local function step()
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
	local rootJoint = char:FindFirstChild("Root", true) :: AnimationConstraint?
	local waist = char:FindFirstChild("Waist", true) :: AnimationConstraint?
	local neck = char:FindFirstChild("Neck", true) :: AnimationConstraint?
	if not (rootJoint and waist and neck) then
		return
	end
	-- Head rotation relative to the root as the clip left it, then the same with its roll and yaw removed.
	local body = (rootJoint.Transform * waist.Transform).Rotation
	local head = body * neck.Transform.Rotation
	local pitch = head:ToEulerAnglesYXZ()
	local level = CFrame.Angles(pitch, 0, 0)
	local steady = body:Inverse() * head:Lerp(level, HEAD_STEADY * runWeight)
	neck.Transform = steady + neck.Transform.Position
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

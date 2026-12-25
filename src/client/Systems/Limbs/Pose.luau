--!strict
-- Shows injuries on every nearby R6 body: a broken arm hangs, a broken leg drags and the body dips over it. Writes
-- Motor6D.Transform after the Animator each frame, never C0 or C1.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Limbs = require(ReplicatedStorage.Shared.Limbs)

local RANGE = 150 -- studs from the camera; past this nobody can tell
local HANG = 0.9 -- how far a broken arm drops out of the animation
local HANG_ARMED = 0.4 -- the same with a Tool in that hand, so its swings stay readable
local DRAG = 0.65 -- how much of the stride a broken leg loses
local LEAN = math.rad(7)
local STRIDE = 7 -- limp cycles: radians per second at full walk

local JOINTS = {
	LeftArm = "Left Shoulder",
	RightArm = "Right Shoulder",
	LeftLeg = "Left Hip",
	RightLeg = "Right Hip",
} :: { [Limbs.Limb]: string }

-- The lean multiplies onto the animation, so a frame the Animator skips (throttled, no track) must start from the
-- value before the last lean, or the body tips further every frame.
local leaned: { [Motor6D]: { base: CFrame, written: CFrame } } = setmetatable({}, { __mode = "k" }) :: any

local Pose = {}

local function motor(parent: Instance?, name: string): Motor6D?
	local joint = if parent then parent:FindFirstChild(name) else nil
	return if joint and joint:IsA("Motor6D") then joint else nil
end

local function pose(character: Model, eye: Vector3)
	local torso = character:FindFirstChild("Torso")
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		not torso
		or not root
		or not root:IsA("BasePart")
		or (root.Position - eye).Magnitude > RANGE
		or character:GetAttribute("Ragdolled")
	then
		return
	end
	local lean = 0
	for _, limb: Limbs.Limb in Limbs.ORDER do
		if Limbs.read(character, limb) ~= "Broken" then
			continue
		end
		local joint = motor(torso, JOINTS[limb])
		local amount = DRAG
		if limb == "RightArm" and character:GetAttribute("Holding") then
			continue -- HeldPaper raises this arm to hold the map or book
		elseif limb == "LeftArm" or (limb == "RightArm" and not character:FindFirstChildOfClass("Tool")) then
			amount = HANG
		elseif limb == "RightArm" then
			amount = HANG_ARMED
		else
			lean += if limb == "LeftLeg" then 1 else -1 -- the RootJoint's Y axis points out of the back
		end
		if joint then
			joint.Transform = joint.Transform:Lerp(CFrame.identity, amount)
		end
	end
	local waist = motor(root, "RootJoint")
	if not waist then
		return
	end
	local last = leaned[waist]
	local base = if last and waist.Transform:FuzzyEq(last.written, 1e-4) then last.base else waist.Transform
	if lean ~= 0 then
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		local dip = math.clamp(speed / 10, 0, 1) * (0.5 + 0.5 * math.sin(os.clock() * STRIDE))
		local written = base * CFrame.Angles(0, lean * LEAN * (0.4 + dip), 0)
		waist.Transform = written
		leaned[waist] = { base = base, written = written }
	elseif last then
		waist.Transform = base
		leaned[waist] = nil
	end
end

local function poseAll()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			pose(player.Character, camera.CFrame.Position)
		end
	end
end

function Pose.start()
	-- PreSimulation runs after the Animator has written the joints for this frame. Other systems (CharacterAnims,
	-- HeldPaper) write the same joints in it and connections have no set order, so the injury waits for them all.
	RunService.PreSimulation:Connect(function()
		task.defer(poseAll)
	end)
end

return Pose

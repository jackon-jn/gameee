--!strict
-- Sword animations: while the Sword is equipped, a sword stance and a sword run replace the default stand and walk
-- (the default jump and fall still play in the air), and each click plays the next M1 combo swing with its slash
-- crescent. Poses are code (MovePoses, played by BodyPose), not uploaded animations.
-- Damage is server-only (src/server/Sword.server.luau);
-- both sides use the same combo rule, so the swing shown matches the hit dealt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SwordCombo = require(ReplicatedStorage.Shared.SwordCombo)
local MoveFx = require(script.Parent.MoveFx)
local MovePoses = require(script.Parent.MovePoses)
local BodyPose = require(script.Parent.BodyPose)
local Sounds = require(script.Parent.Sounds)

local TOOL_NAME = "Sword"
local RUN_SPEED = 2 -- studs/s of ground speed that switches idle to run
-- Seconds from swing start to the hit frame of each combo hit (MovePoses Swing1-5): the tip flash shows there.
local HIT_AT = { 0.1, 0.17, 0.08, 0.14, 0.2 }
local ARC_AFTER_HIT = 0.1 -- the crescent keeps sweeping this long past the hit frame

local player = Players.LocalPlayer
local hooked: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function hook(tool: Tool)
	local state = SwordCombo.newState()
	local currentPose: BodyPose.Clip?
	local stepConn: RBXScriptConnection?
	local handle = tool:FindFirstChild("Handle")
	local blade = if handle and handle:IsA("BasePart") then MoveFx.bladeTrail(handle) else nil

	local function stopAll()
		if stepConn then
			stepConn:Disconnect()
			stepConn = nil
		end
		if currentPose and player.Character then
			BodyPose.stop(player.Character, "base")
		end
		currentPose = nil
	end

	local function onEquipped()
		local character = player.Character
		if stepConn then
			return -- already running (Equipped and ChildAdded can both report one equip)
		end
		local found = character and character:FindFirstChildOfClass("Humanoid")
		if found == nil then
			return
		end
		local humanoid: Humanoid = found
		local body = character :: Model
		stepConn = RunService.Heartbeat:Connect(function()
			-- stand or run on the ground; in the air, leave the default jump/fall
			local want: BodyPose.Clip? = nil
			local root = humanoid.RootPart
			if root and humanoid.FloorMaterial ~= Enum.Material.Air then
				local v = root.AssemblyLinearVelocity
				want = if Vector2.new(v.X, v.Z).Magnitude > RUN_SPEED then MovePoses.SwordRun else MovePoses.SwordStance
			end
			if want ~= currentPose then
				if want then
					BodyPose.play(body, want, "base")
				else
					BodyPose.stop(body, "base")
				end
				currentPose = want
			end
		end)
	end

	tool.Equipped:Connect(onEquipped)
	if tool.Parent == player.Character then
		onEquipped()
	end

	tool.Activated:Connect(function()
		local step = SwordCombo.next(state, os.clock(), 0)
		if step == nil then
			return
		end
		local finisher = step == SwordCombo.HITS
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		local pose = MovePoses["Swing" .. step]
		if character and root and pose and BodyPose.play(character, pose) then
			-- swing where the camera looks: the server's hit box is in front of the root part
			local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude > 0.1 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + look)
			end
			if blade then
				local hitAt = HIT_AT[step] or 0.1
				MoveFx.slash(blade, root, hitAt + ARC_AFTER_HIT, hitAt, finisher)
			end
			Sounds.play("Whoosh", handle and handle:IsA("BasePart") and handle or nil)
		end
	end)

	tool.Unequipped:Connect(stopAll)
end

local function watch(container: Instance)
	local function onChild(child: Instance)
		if child:IsA("Tool") and child.Name == TOOL_NAME and not hooked[child] then
			hooked[child] = true
			hook(child)
		end
	end
	container.ChildAdded:Connect(onChild)
	for _, child in container:GetChildren() do
		onChild(child)
	end
end

-- the Sword is hooked the first time it is equipped (it enters the character); each respawn gives a new Tool
player.CharacterAdded:Connect(watch)
if player.Character then
	watch(player.Character)
end

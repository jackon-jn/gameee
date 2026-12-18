--!strict
-- Sword animations: while the Sword is equipped, a sword idle and a sword run replace the default stand and walk
-- (the default jump and fall still play in the air), and each click plays the next M1 combo swing. The Animation
-- objects live inside the Tool (Idle, Run, Swing1..Swing4). Damage is server-only (src/server/Sword.server.luau);
-- both sides use the same combo rule, so the swing shown matches the hit dealt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SwordCombo = require(ReplicatedStorage.Shared.SwordCombo)
local MoveFx = require(script.Parent.MoveFx)
local Sounds = require(script.Parent.Sounds)

local TOOL_NAME = "Sword"
local FADE = 0.15
local RUN_SPEED = 2 -- studs/s of ground speed that switches idle to run

local player = Players.LocalPlayer
local hooked: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function load(
	animator: Animator,
	tool: Tool,
	name: string,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	local anim = tool:FindFirstChild(name)
	if anim == nil or not anim:IsA("Animation") then
		return nil
	end
	local track = animator:LoadAnimation(anim)
	track.Priority = priority
	track.Looped = looped -- the generated clips are all saved as looping
	return track
end

local function hook(tool: Tool)
	local state = SwordCombo.newState()
	local tracks: { AnimationTrack } = {}
	local idle: AnimationTrack?, run: AnimationTrack?
	local swings: { AnimationTrack? } = {}
	local current: AnimationTrack?
	local stepConn: RBXScriptConnection?
	local handle = tool:FindFirstChild("Handle")
	local blade = if handle and handle:IsA("BasePart") then MoveFx.bladeTrail(handle) else nil

	local function stopAll()
		if stepConn then
			stepConn:Disconnect()
			stepConn = nil
		end
		for _, track in tracks do
			track:Stop(FADE)
		end
		current = nil
	end

	local function onEquipped()
		local character = player.Character
		if stepConn then
			return -- already running (Equipped and ChildAdded can both report one equip)
		end
		local found = character and character:FindFirstChildOfClass("Humanoid")
		local animator = found and found:FindFirstChildOfClass("Animator")
		if found == nil or animator == nil then
			return
		end
		local humanoid: Humanoid = found
		-- a respawn gives a new Tool, so one load per Tool is enough
		if #tracks == 0 then
			idle = load(animator, tool, "Idle", Enum.AnimationPriority.Movement, true)
			run = load(animator, tool, "Run", Enum.AnimationPriority.Movement, true)
			for i = 1, SwordCombo.HITS do
				swings[i] = load(animator, tool, "Swing" .. i, Enum.AnimationPriority.Action, false)
			end
			for _, track in { idle, run, swings[1], swings[2], swings[3], swings[4] } do
				if track then
					table.insert(tracks, track)
				end
			end
		end
		stepConn = RunService.Heartbeat:Connect(function()
			-- stand or run on the ground; in the air, leave the default jump/fall
			local want: AnimationTrack? = nil
			local root = humanoid.RootPart
			if root and humanoid.FloorMaterial ~= Enum.Material.Air then
				local v = root.AssemblyLinearVelocity
				want = if Vector2.new(v.X, v.Z).Magnitude > RUN_SPEED then run else idle
			end
			if want ~= current then
				if current then
					current:Stop(FADE)
				end
				if want then
					want:Play(FADE)
				end
				current = want
			end
		end)
	end

	tool.Equipped:Connect(onEquipped)
	if tool.Parent == player.Character then
		onEquipped()
	end

	tool.Activated:Connect(function()
		local step = SwordCombo.next(state, os.clock(), 0)
		local track = step and swings[step]
		if track then
			for _, other in swings do
				if other and other ~= track then
					other:Stop(0.05)
				end
			end
			track:Play(0.05)
			if blade then
				MoveFx.slash(blade, 0.3)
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

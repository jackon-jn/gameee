--!strict
-- Sword (StarterPack "Sword", hotbar slot 2): a 4-hit M1 combo. Each click is checked against the shared combo
-- rule (ReplicatedStorage.Shared.SwordCombo); when the blade lands, every NPC Humanoid in a box in front of the
-- swinger takes damage, and the last hit throws them back. No swing animation yet (character animations are being redone).
-- No RemoteEvent: Tool.Activated already reaches the server, and the server picks the targets itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Limbs = require(ReplicatedStorage.Shared.Limbs)
local SwordCombo = require(ReplicatedStorage.Shared.SwordCombo)
local PartBreaks = require(script.Parent.Systems.PartBreaks)

local TOOL_NAME = "Sword"
local HIT_PLAYERS = false -- PvP off, same as Ember Bolt
local SLACK = 0.1 -- seconds of network jitter forgiven between clicks

local hooked: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function land(tool: Tool, character: Model, root: BasePart, step: number)
	if tool.Parent ~= character then
		return -- unequipped mid-swing
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit: { [Model]: { BasePart } } = {}
	for _, part in workspace:GetPartBoundsInBox(root.CFrame * SwordCombo.REACH_OFFSET, SwordCombo.REACH, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local victim = if model then model:FindFirstChildOfClass("Humanoid") else nil
		if model and hit[model] then
			table.insert(hit[model], part)
		elseif model and victim and victim.Health > 0 then
			if HIT_PLAYERS or Players:GetPlayerFromCharacter(model) == nil then
				hit[model] = { part }
				victim:TakeDamage(SwordCombo.DAMAGE[step] * Limbs.weaponMultiplier(character))
				local victimRoot = model:FindFirstChild("HumanoidRootPart")
				if step == SwordCombo.HITS and victimRoot and victimRoot:IsA("BasePart") then
					victimRoot.AssemblyLinearVelocity = root.CFrame.LookVector * SwordCombo.FINISHER_PUSH
						+ Vector3.new(0, 20, 0)
				end
			end
		end
	end
	for model, parts in hit do
		PartBreaks.hit(model, parts, SwordCombo.DAMAGE[step] * Limbs.weaponMultiplier(character), root.Position)
	end
end

local function swing(tool: Tool, state: SwordCombo.State)
	local character = tool.Parent
	if character == nil or not character:IsA("Model") then
		return
	end
	local player = Players:GetPlayerFromCharacter(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if player == nil or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return
	end
	local step = SwordCombo.next(state, os.clock(), SLACK)
	if step then
		task.delay(SwordCombo.HIT_AT[step], land, tool, character, root, step)
	end
end

-- Hook each Sword once (the Tool moves between Backpack and character; each respawn gives a new one).
local function hook(child: Instance)
	if not child:IsA("Tool") or child.Name ~= TOOL_NAME or hooked[child] then
		return
	end
	hooked[child] = true
	local state = SwordCombo.newState()
	child.Activated:Connect(function()
		swing(child, state)
	end)
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character)
		character.ChildAdded:Connect(hook)
	end)
	if player.Character then
		player.Character.ChildAdded:Connect(hook)
	end
end

Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end

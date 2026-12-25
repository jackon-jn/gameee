--!strict
-- The intro story, owned by the server (saved key "StoryQuest" {step, unlocks}; docs/spec/SYSTEMS.md).
-- Steps: 1 get a bloodline, 2 learn Wind Slash at the Wind Shrine, 3 hit the training dummies, 4 claim the rune
-- stag at the West Mount Stable, 5 own timber, 6 own iron ore, 7 forge an Iron tool. Gold rewards come from the
-- shared data and go through Inventory.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.StoryQuest)
local Bloodline = require(script.Parent.Bloodline)
local Gathering = require(script.Parent.Gathering)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)
local Funnel = require(script.Parent.Funnel)

local StoryQuest = {}

PlayerData.register("StoryQuest", { step = 1, unlocks = {} })
Net.declare("StoryQuest.Done")

local hits: { [Player]: number } = {} -- dummy hits this session, for step 3
local lastHit: { [Player]: number } = {}

local function state(player: Player): any
	local data = PlayerData.get(player)
	return if data then data.StoryQuest else nil
end

local function publish(player: Player)
	local story = state(player)
	if not story then
		return
	end
	player:SetAttribute("StoryStep", Rules.clamp(story.step))
	player:SetAttribute("StoryHits", hits[player] or 0)
	player:SetAttribute(Rules.FLAG_WIND, story.unlocks[Rules.FLAG_WIND] == true)
	player:SetAttribute("MountUnlocked", story.unlocks[Rules.FLAG_MOUNT] == true)
end

-- Finishes step `n` if it is the current one: moves on first, then pays, so a repeat cannot pay twice.
local function complete(player: Player, n: number): boolean
	local story = state(player)
	if not story or Rules.clamp(story.step) ~= n then
		return false
	end
	story.step = n + 1
	hits[player] = 0
	local gold = Rules.STEPS[n].gold
	Inventory.addGold(player, gold)
	publish(player)
	Net.fire("StoryQuest.Done", player, n, gold)
	if n >= 2 then -- step 1 is the bloodline roll, logged by Bloodline
		Funnel.log(player, Rules.STEPS[n].id)
	end
	return true
end

-- The gathering steps ask for what the player owns, wherever it came from. An Iron tool stands for all of them: its
-- owner has gathered already. Runs after every inventory change; a tool is paid for through the inventory too.
local function checkGathering(player: Player)
	local story = state(player)
	local n = if story then Rules.clamp(story.step) else Rules.DONE
	local step = Rules.STEPS[n]
	if not step or not (step.item or step.id == "Tool") then
		return
	end
	local done = Gathering.tier(player, "Pickaxe") > 1 or Gathering.tier(player, "Axe") > 1
	if step.item and step.goal and not done then
		local have = Inventory.count(player, step.item)
		player:SetAttribute("StoryHits", math.min(have, step.goal))
		done = have >= step.goal
	end
	if done and complete(player, n) then
		task.defer(checkGathering, player) -- the next one may be done as well
	end
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function partOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	return if inst:IsA("Model") then inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true) else nil
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function addPrompt(inst: Instance, name: string, action: string, object: string, onUse: (Player, BasePart) -> ())
	local part = partOf(inst)
	if not part or part:FindFirstChild(name) then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if root and (root.Position - part.Position).Magnitude <= Rules.PROMPT_RANGE then
			onUse(player, part)
		end
	end)
end

local function setupWindShrine(inst: Instance)
	addPrompt(inst, "WindSlashPrompt", "Learn Wind Slash", "Wind Shrine", function(player)
		local story = state(player)
		if not story or Rules.clamp(story.step) ~= 2 then
			return
		end
		story.unlocks[Rules.FLAG_WIND] = true -- a flag only: the skill itself is built elsewhere
		complete(player, 2)
	end)
end

local function setupStable(inst: Instance)
	addPrompt(inst, "MountPrompt", "Claim rune stag", "Mount Stable", function(player)
		local story = state(player)
		local root = rootOf(player)
		local stable = HubLayout.STORY[4]
		if not story or Rules.clamp(story.step) ~= 4 or not root then
			return
		end
		if flat(root.Position, Vector3.new(stable.X, 0, stable.Y)) > Rules.STABLE_RANGE then
			return
		end
		story.unlocks[Rules.FLAG_MOUNT] = true -- published as MountUnlocked, which Mount reads
		complete(player, 4)
	end)
end

-- TrainingYard sets the attribute LastHitAt on a dummy each time its health drops and exposes no hook or player, so
-- the hit counts for the nearest living player within HIT_RANGE of the dummy.
local function watchDummy(inst: Instance)
	local part = partOf(inst)
	if not part then
		return
	end
	inst:GetAttributeChangedSignal("LastHitAt"):Connect(function()
		local best: Player? = nil
		local bestDistance = Rules.HIT_RANGE
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root then
				local distance = (root.Position - part.Position).Magnitude
				if distance <= bestDistance then
					best, bestDistance = player, distance
				end
			end
		end
		local story = if best then state(best) else nil
		if not best or not story or Rules.clamp(story.step) ~= 3 then
			return
		end
		local now = os.clock()
		if now - (lastHit[best] or -math.huge) < Rules.HIT_GAP then
			return
		end
		lastHit[best] = now
		hits[best] = (hits[best] or 0) + 1
		if hits[best] >= Rules.DUMMY_HITS then
			complete(best, 3)
		else
			best:SetAttribute("StoryHits", hits[best])
		end
	end)
end

local function watchTag(tag: string, fn: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(fn)
	for _, inst in CollectionService:GetTagged(tag) do
		fn(inst)
	end
end

function StoryQuest.start()
	PlayerData.onLoaded(function(player, data)
		local story = data.StoryQuest
		Funnel.log(player, "Joined")
		story.step = Rules.clamp(story.step)
		if type(story.unlocks) ~= "table" then
			story.unlocks = {}
		end
		publish(player)
		if story.step == 1 and Bloodline.get(player) then
			complete(player, 1)
		end
		checkGathering(player)
	end)
	Inventory.onChanged(checkGathering)
	Bloodline.onRolled(function(player)
		complete(player, 1)
	end)
	Players.PlayerRemoving:Connect(function(player)
		hits[player] = nil
		lastHit[player] = nil
	end)
	watchTag("WindShrine", setupWindShrine)
	watchTag("MountStable", setupStable)
	watchTag("TrainingDummy", watchDummy)
end

return StoryQuest

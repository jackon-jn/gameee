--!strict
-- Mining, the client half (docs/MVP-SPEC.md "Mining"): holding the pickaxe keeps swinging, everyone's swings are posed,
-- blows throw chips and ring, damaged rocks shrink here only, and the nearest rock shows its health.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Feel = require(script.Parent.Parent.Feel)
local R6Pose = require(script.Parent.Parent.R6Pose)
local Sounds = require(script.Parent.Parent.Sounds)
local ToolPress = require(script.Parent.Parent.ToolPress)
local Banners = require(script.Parent.Banners)
local Bar = require(script.Bar)
local Chips = require(script.Chips)

local BAR_STEP = 0.2
local KEEP_HIT = 2 -- seconds the bar stays on the rock last hit
local SOUND_RANGE = 80

local player = Players.LocalPlayer

local rocks: { [Model]: RBXScriptConnection } = {}
local holding = false
local looping = false
local nextAt = 0
local hitRock: Model? = nil
local hitAt = 0

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function standing(rock: Model): boolean
	local health = rock:GetAttribute("Health")
	return type(health) == "number" and health > 0
end

local function near(rock: Model, from: Vector3): number
	return (rock:GetPivot().Position - from).Magnitude
end

local function refreshBar()
	local from = rootPosition()
	local best: Model? = nil
	if from then
		local recent = hitRock
		if recent and rocks[recent] and os.clock() - hitAt < KEEP_HIT and standing(recent) then
			best = recent
		else
			local distance = MiningConfig.BAR_RANGE
			for rock in rocks do
				local d = near(rock, from)
				if d <= distance and standing(rock) then
					best, distance = rock, d
				end
			end
		end
	end
	Bar.show(best)
end

-- This client's copy only: the server never resizes a rock. The pivot is on the ground, so the base stays put.
local function shrink(rock: Model)
	local health, max = rock:GetAttribute("Health"), rock:GetAttribute("MaxHealth")
	if type(health) == "number" and type(max) == "number" and health > 0 and rock.PrimaryPart then
		rock:ScaleTo(MiningConfig.scale(health, max))
	end
end

local function addRock(rock: Instance)
	if rock:IsA("Model") and not rocks[rock] then
		rocks[rock] = rock:GetAttributeChangedSignal("Health"):Connect(function()
			shrink(rock)
		end)
		shrink(rock)
	end
end

local function removeRock(rock: Instance)
	if rock:IsA("Model") and rocks[rock] then
		rocks[rock]:Disconnect()
		rocks[rock] = nil
	end
end

local function struck(rock: unknown, point: Vector3, critical: boolean)
	local from = rootPosition()
	if typeof(rock) ~= "Instance" or not rock:IsA("Model") or not from then
		return -- not streamed in here
	end
	local kind = MiningConfig.KINDS[rock:GetAttribute("Kind") :: string]
	if not kind or (point - from).Magnitude > SOUND_RANGE then
		return
	end
	Chips.burst(point, kind.color, if critical then 12 else 6)
	Sounds.play(if critical then "Anvil" else "AnvilMiss", point, nil, SOUND_RANGE)
	-- Struck does not name the miner: a blow within reach counts as ours for the bar and the shake
	if (point - from).Magnitude <= MiningConfig.SERVER_RANGE then
		hitRock, hitAt = rock, os.clock()
		if critical then
			Bar.critical()
			if not GuiService.ReducedMotionEnabled then
				Feel.shake(0.3, nil, nil, 0.3)
			end
		end
		refreshBar()
	end
end

local function swing(tool: Tool)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or tool.Parent ~= character or not humanoid or humanoid.Health <= 0 then
		holding = false
		return
	end
	nextAt = os.clock() + MiningConfig.SWING_TIME
	R6Pose.play(character, "MineSwing")
	Net.fireServer("Mining.Swing")
end

local function press(tool: Tool)
	holding = true
	if looping then
		return
	end
	looping = true
	while holding do
		local rest = nextAt - os.clock()
		if rest > 0 then
			task.wait(rest)
		else
			swing(tool)
		end
	end
	looping = false
end

local function release()
	holding = false
end

local bound: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function bind(child: Instance)
	if child:IsA("Tool") and child.Name == MiningConfig.TOOL_NAME and not bound[child] then
		bound[child] = true
		ToolPress.bind(child, press, release)
		child.Unequipped:Connect(release)
	end
end

local function watch(holder: Instance)
	holder.ChildAdded:Connect(bind)
	for _, child in holder:GetChildren() do
		bind(child)
	end
end

local function onCharacter(character: Model)
	release()
	watch(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(release)
	end
end

-- Other players' swings, from the attribute the server stamps on their character.
local function onOther(other: Player)
	if other == player then
		return
	end
	local function posed(character: Model)
		character:GetAttributeChangedSignal("MineSwingAt"):Connect(function()
			R6Pose.play(character, "MineSwing")
		end)
	end
	other.CharacterAdded:Connect(posed)
	if other.Character then
		posed(other.Character)
	end
end

local Mining = {}

function Mining.start()
	CollectionService:GetInstanceAddedSignal(MiningConfig.TAG):Connect(addRock)
	CollectionService:GetInstanceRemovedSignal(MiningConfig.TAG):Connect(removeRock)
	for _, rock in CollectionService:GetTagged(MiningConfig.TAG) do
		addRock(rock)
	end

	Players.PlayerAdded:Connect(onOther)
	for _, other in Players:GetPlayers() do
		onOther(other)
	end

	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			watch(child)
		end
	end)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		watch(backpack)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end

	Net.onClient("Mining.Struck", struck)
	Net.onClient("Mining.Got", function(itemId: string, n: number)
		local item = Items[itemId]
		if not item then
			return
		end
		if n > 0 then
			Banners.toast(`+{n} {item.name}`)
		else
			Banners.toast("Your bag is full", `No room for {item.name}`)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(BAR_STEP)
			refreshBar()
		end
	end)
end

return Mining

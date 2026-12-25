--!strict
-- Breaking nodes with a tool, the client half (docs/MVP-SPEC.md "Gathering"): holding the pickaxe or the axe keeps
-- swinging at the node the character turns to, everyone's swings are posed, blows show and ring, damaged rocks shrink
-- here only, and the nearest node shows its health.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Feel = require(script.Parent.Parent.Feel)
local R6Pose = require(script.Parent.Parent.R6Pose)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local ToolPress = require(script.Parent.Parent.ToolPress)
local Banners = require(script.Parent.Banners)
local Forge = require(script.Parent.Forge)
local Bar = require(script.Bar)
local Chips = require(script.Chips)
local Fx = require(script.Fx)
local Mark = require(script.Mark)
local Trees = require(script.Trees)

local BAR_STEP = 0.2
local KEEP_HIT = 2 -- seconds the bar stays on the node last hit
local BLOW_RANGE = 80
local FACING = 0.9 -- already turned enough
local HALT = 0.06

local player = Players.LocalPlayer

local rocks: { [Model]: RBXScriptConnection } = {}
local holding = false
local looping = false
local nextAt = 0
local hitNode: Model? = nil
local hitAt = 0
local toldUpgrade = false
local toldSweet = false

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function toolName(): string?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return if tool and table.find(GatheringConfig.TOOLS, tool.Name) then tool.Name else nil
end

local function standing(node: Model): boolean
	if Trees.all[node] then
		return Trees.standing(node)
	end
	if not rocks[node] then
		return false
	end
	local health = node:GetAttribute("Health")
	return type(health) == "number" and health > 0
end

-- The nearest standing node of `tool` within `range`, measured to its surface when `surface` is set.
local function nearest(tool: string, from: Vector3, range: number, surface: boolean): Model?
	local best: Model?, distance = nil, range
	if tool == "Axe" then
		for tree, foot in Trees.all do
			local offset = foot - from
			-- cheap way past the thousands that are far off
			if math.abs(offset.X) > range + 10 or math.abs(offset.Z) > range + 10 or math.abs(offset.Y) > range then
				continue
			end
			local d = if surface
				then (offset * Vector3.new(1, 0, 1)).Magnitude - Trees.radius(tree)
				else offset.Magnitude
			if d <= distance and Trees.standing(tree) then
				best, distance = tree, d
			end
		end
	else
		for rock in rocks do
			local body = rock.PrimaryPart
			local d = (rock:GetPivot().Position - from).Magnitude
			if surface and body then
				local half = body.Size / 2
				local point = body.CFrame:PointToObjectSpace(from):Max(-half):Min(half)
				d = (body.CFrame:PointToWorldSpace(point) - from).Magnitude
			end
			if d <= distance and standing(rock) then
				best, distance = rock, d
			end
		end
	end
	return best
end

local function refreshBar()
	local root = rootPart()
	if not root then
		Bar.show(nil)
		return
	end
	local from = root.Position
	local recent = hitNode
	if recent and os.clock() - hitAt < KEEP_HIT and standing(recent) then
		Bar.show(recent, from)
	else
		local tool = toolName() or "Pickaxe"
		local node = nearest(tool, from, MiningConfig.BAR_RANGE, false)
		if tool == "Axe" and not nearest(tool, from, MiningConfig.SERVER_RANGE, true) then
			-- the wrong tool at a vein: its bar names the right one
			node = nearest("Pickaxe", from, MiningConfig.SERVER_RANGE, true) or node
		end
		Bar.show(node, from)
	end
end

-- Turns our own character to the node about to be struck, by yaw only.
local function face(tool: string, humanoid: Humanoid)
	local root = rootPart()
	local character = humanoid.Parent
	if
		not root
		or not character
		or humanoid.SeatPart
		or humanoid:GetState() == Enum.HumanoidStateType.Swimming
		or character:GetAttribute("Ragdolled") ~= nil
		or player:GetAttribute("Riding") == true
		or player:GetAttribute("Surfing") ~= nil
	then
		return
	end
	local node = nearest(tool, root.Position, MiningConfig.SERVER_RANGE, true)
	if not node then
		return
	end
	local toward = (node:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
	if toward.Magnitude > 0.1 and root.CFrame.LookVector:Dot(toward.Unit) < FACING then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + toward)
	end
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

local function struck(node: unknown, point: unknown, result: unknown, striker: unknown)
	if typeof(node) ~= "Instance" or not node:IsA("Model") or typeof(point) ~= "Vector3" then
		return -- not streamed in here
	end
	local kind = MiningConfig.KINDS[node:GetAttribute("Kind") :: string]
	if not kind then
		return
	end
	local wooden = kind.tool == "Axe"
	if wooden then
		Trees.struck(node, point)
	end
	local root = rootPart()
	if not root or (point - root.Position).Magnitude > BLOW_RANGE then
		return
	end
	local hard, critical = result == "hard", result == "critical"
	local material = if wooden then Enum.Material.Wood else Enum.Material.Slate
	Chips.burst(point, kind.color, material, if hard then 2 elseif critical then 12 else 6)
	if hard then
		Sounds.play("AnvilMiss", point, if wooden then 0.4 else nil, BLOW_RANGE)
	else
		if wooden then
			Sounds.play("BoneBreak", point, if critical then 1 else 0.6, BLOW_RANGE)
		else
			Sounds.play(if critical then "Anvil" else "AnvilMiss", point, nil, BLOW_RANGE)
		end
		Fx.dust(point, kind.color, if critical then 12 else 6)
		if standing(node) then
			Fx.flash(node, if critical then Theme.EMBER else Color3.new(1, 1, 1))
		elseif not wooden then
			local ore = node:FindFirstChild("Ore") -- a rare variant wears its own colour
			local color = if ore and ore:IsA("BasePart") then ore.Color else kind.color
			Chips.shatter(point, node:GetPivot().Position.Y, color, material)
		end
		if critical then
			Fx.critical(point)
		end
	end
	if striker ~= player.UserId then
		return
	end
	hitNode, hitAt = node, os.clock()
	if not hard then
		Mark.watch(node)
		if not toldSweet and not critical and standing(node) then
			toldSweet = true
			if player:GetAttribute("PickaxeTier") == 1 and player:GetAttribute("AxeTier") == 1 then
				Banners.toast("Stand by the glowing mark", "Blows from that side hit twice as hard")
			end
		end
	elseif not toldUpgrade then
		local cost = Forge.upgrade() -- nil once the tool is put away
		if cost then
			toldUpgrade = true
			Banners.toast(`Forge a better {string.lower(kind.tool)} at an anvil`, cost)
		end
	end
	if critical then
		Bar.critical()
	end
	Bar.show(node, root.Position)
	if critical and not GuiService.ReducedMotionEnabled then
		Feel.shake(0.3, nil, nil, 0.3)
		R6Pose.halt(player.Character :: Model, "MineSwing", HALT)
	end
end

local function swing(tool: Tool)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or tool.Parent ~= character or not humanoid or humanoid.Health <= 0 then
		holding = false
		return
	end
	if player:GetAttribute("Reading") then -- the map or the book came out under a held button
		holding = false
		return
	end
	nextAt = os.clock() + MiningConfig.SWING_TIME
	face(tool.Name, humanoid)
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
			-- the tool may have changed under a held button
			local held = player.Character and player.Character:FindFirstChildOfClass("Tool")
			swing(held or tool)
		end
	end
	looping = false
end

local function release()
	holding = false
end

local bound: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function bind(child: Instance)
	if child:IsA("Tool") and table.find(GatheringConfig.TOOLS, child.Name) and not bound[child] then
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
	Trees.start()
	Mark.start()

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

	task.spawn(function()
		while true do
			task.wait(BAR_STEP)
			refreshBar()
		end
	end)
end

return Mining

--!strict
-- The sparring bot of the training yard: a body like a player's that uses the weapon and the ability a player puts on it
-- against that player, with normal damage or none. One bot for everyone; a running fight
-- belongs to the player who started it. Rules: Shared.SparringBot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local List = require(ReplicatedStorage.Shared.Abilities)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.SparringBot)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Abilities = require(script.Parent.Abilities)
local World = require(script.Parent.Abilities.World)
local Combat = require(script.Parent.Combat)
local Harm = require(script.Parent.Combat.Harm)
local WeaponLab = require(script.Parent.WeaponLab)

local SparringBot = {}

local SPOT = HubLayout.TRAINING_YARD.c + Vector2.new(6, 20) -- open floor south of the dummies
local TICK = 0.1
local CAST_EVERY = 3 -- seconds from one cast to the next, on top of its charge and channel time
local HEAD_START = 1.5 -- seconds before the first blow after "Fight"
local IDLE = 60 -- seconds its opponent may neither strike it nor guard before the bot is free for the next player

local bot: Model? = nil
local home = CFrame.identity
local foe: Player? = nil -- who it fights; nil: it rests at its spot
local weapon, ability, hurts = "", "", true
local startAt, castAt = 0, 0
local activeAt = 0 -- when its opponent last struck it or held a guard

local function rootOf(model: Model?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function humanoidOf(model: Model): Humanoid
	return model:FindFirstChildOfClass("Humanoid") :: Humanoid
end

local function findHome(): CFrame
	local lift = HubLayout.groundY(SPOT.X, SPOT.Y)
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = workspace:Raycast(Vector3.new(SPOT.X, lift + 12, SPOT.Y), Vector3.new(0, -40, 0), params)
	local y = if hit then hit.Position.Y else lift + 0.5
	return CFrame.new(SPOT.X, y + 3, SPOT.Y) -- faces north, towards the gate
end

local function show(model: Model)
	model:SetAttribute("SparWeapon", weapon)
	model:SetAttribute("SparAbility", ability)
	model:SetAttribute("SparHurts", hurts)
end

local function spawnBot(): Model
	local skin, cloth, legs = Color3.fromRGB(224, 190, 160), Color3.fromRGB(150, 45, 45), Color3.fromRGB(45, 40, 50)
	local look = Instance.new("HumanoidDescription")
	look.HeadColor, look.LeftArmColor, look.RightArmColor = skin, skin, skin
	look.TorsoColor, look.LeftLegColor, look.RightLegColor = cloth, legs, legs
	local model = Players:CreateHumanoidModelFromDescription(look, Enum.HumanoidRigType.R6)
	model.Name = "Sparring Bot"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- clients pose it only when it is whole
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy() -- client CharacterAnims poses it like a player
	end
	humanoidOf(model).RequiresNeck = false
	show(model)
	model:PivotTo(home)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = Rules.PROMPT
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Set up"
	prompt.ObjectText = if foe then `Sparring Bot, busy with {foe.DisplayName}` else "Sparring Bot"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = rootOf(model)
	model.Parent = workspace
	model:AddTag("Enemy") -- weapons and abilities find it
	model:AddTag(Rules.TAG)
	model:AddTag("TrainingDummy") -- TrainingYard refills its health and shows the damage it takes
	return model
end

-- Puts the chosen weapon in its hand. Bare hands need no Tool.
local function arm(model: Model)
	for _, child in model:GetChildren() do
		if child:IsA("Tool") then
			child:Destroy()
		end
	end
	if WeaponStyles.DATA[weapon] then
		humanoidOf(model):EquipTool(WeaponLab.build(weapon))
	end
end

-- Ends the fight. The loop makes a new body: guards, buffs, traps and half-done casts go with the old one.
local function rest()
	foe = nil
	if bot then
		World.clear(bot)
		bot:Destroy()
	end
end

-- Where the opponent stands, while it is alive and near the yard.
local function target(): Vector3?
	local character = if foe then foe.Character else nil
	local root = rootOf(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and (root.Position - home.Position).Magnitude <= Rules.LEASH then
		return root.Position
	end
	return nil
end

local function set(player: Player, newWeapon: string, newAbility: string, newHurts: boolean)
	local root = rootOf(player.Character)
	if not root or (root.Position - home.Position).Magnitude > Rules.LEASH then
		return
	end
	if foe and foe ~= player and target() then
		return -- somebody else's fight
	end
	rest()
	weapon, ability, hurts = newWeapon, newAbility, newHurts
	if weapon ~= "" or ability ~= "" then
		foe = player
		startAt = os.clock() + HEAD_START
		castAt = startAt
		activeAt = os.clock()
	end
end

local function step(model: Model)
	local root, humanoid = rootOf(model), humanoidOf(model)
	if not root or model:GetAttribute("Stunned") then
		return
	end
	humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed
		* MovementConfig.speedShare(humanoid:GetAttribute("SpeedShare"))
	local at = target()
	if foe and foe.Character and foe.Character:GetAttribute("Blocking") then
		activeAt = os.clock()
	end
	if foe and (not at or os.clock() - activeAt > IDLE) then
		rest()
		return
	end
	local goal = at or home.Position
	local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
	if (root.Position - home.Position).Magnitude > Rules.LEASH * 1.5 then
		model:PivotTo(home) -- thrown out of the yard
		return
	end
	local gap = if at then Rules.gap(weapon, ability) else 2
	if flat.Magnitude > gap then
		humanoid:MoveTo(goal)
	else
		humanoid:MoveTo(root.Position)
		local ahead = if at then flat else home.LookVector
		if ahead.Magnitude > 0.1 and humanoid.WalkSpeed > 0 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + ahead)
		end
	end
	if not at or os.clock() < startAt then
		return
	end
	if ability ~= "" and os.clock() >= castAt and flat.Magnitude <= gap + 8 then
		local move = List.BY_NAME[ability].move
		castAt = os.clock() + CAST_EVERY + (move.charge or 0) + (move.channel or 0)
		Abilities.cast(model, ability, at)
	end
	if weapon ~= "" and flat.Magnitude <= gap + 2 then
		Combat.swing(model) -- it keeps its own pace: a click too early does nothing
	end
end

function SparringBot.start()
	Harm.filter(function(attacker, victim, damage, _kind)
		local owner = attacker and Harm.master(attacker)
		if foe and victim == bot and owner == foe.Character then
			activeAt = os.clock() -- only the opponent's side counts: the bot goes on striking somebody who left the keyboard
		end
		if not owner or owner:GetAttribute("SparHurts") == nil then
			return damage
		end
		local person = Players:GetPlayerFromCharacter(victim)
		if person and person ~= foe then
			return 0 -- a passer-by, or a shot still in the air after Stop
		end
		return damage * Rules.share(hurts and owner == bot)
	end)
	Net.on("SparringBot.Set", {
		check = function(_player: Player, ...: any): boolean
			return Rules.valid(...)
		end,
		perSecond = 4,
	}, set)
	home = findHome()
	while true do
		-- one bad cast, or a body Roblox could not make, must not end the bot
		local ok, problem = pcall(function()
			if not bot or not bot.Parent then
				local model = spawnBot()
				bot = model
				arm(model)
			end
			step(bot :: Model)
		end)
		if not ok then
			warn(`[SparringBot] {problem}`)
			task.wait(1)
		end
		task.wait(TICK)
	end
end

return SparringBot

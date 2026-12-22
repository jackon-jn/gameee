--!strict
-- Weapon combat, server half: owns every hit. A Tool with a `Weapon` attribute naming an entry in Shared.Weapons is a
-- weapon. Its click (Tool.Activated, no remote) runs the combo rule; the character attribute `Attack`
-- ("weapon|step|seq") tells every client which clip to play, and at the hit time the server checks the hit box itself.
-- With no Tool in its hands a character fights with Weapons.DEFAULT (bare hands): the client sends Combat.Punch for
-- each click. Bare hands can block: the client sends Combat.Block(on), the character attributes `Blocking` and `Guard`
-- ("kind|seq": blockHit, guardBreak, hurt) tell every client. Combat.Hit tells every client who was struck (sparks and
-- sound). Recipe-tree weapons have passives and a power every few hits (Powers). All damage goes through Harm, which
-- also holds the player versus player rules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Harm = require(script.Harm)
local Powers = require(script.Powers)
local shove = require(script.Shove)

local SLACK = 0.1 -- seconds of network jitter forgiven between clicks
local LIFT = 18 -- upward speed added to a finisher push

local Combat = {}

local combos: { [Instance]: Weapons.State } = setmetatable({}, { __mode = "k" }) :: any -- by Weapons.held's instance
local hooked: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
local seqs: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- What a character fights with (Weapons.held), and its data.
local function held(character: Model): (Instance?, Weapons.Weapon?, string)
	local key, name = Weapons.held(character)
	if not (key and name) then
		return nil, nil, ""
	end
	return key, Weapons.DATA[name], name
end

local function comboOf(key: Instance): Weapons.State
	local state = combos[key]
	if not state then
		state = Weapons.newState()
		combos[key] = state
	end
	return state
end

local function alive(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and rootOf(character) ~= nil
end

-- Blocking, struck, stunned by an ability or guard broken: no attack starts.
local function heldBack(character: Model): boolean
	return character:GetAttribute("Blocking") == true
		or character:GetAttribute("Stunned") ~= nil
		or os.clock() < Harm.guardOf(character).stunned - SLACK
end

-- Tells every client to play clip `step` of `weapon` on this character.
local function announce(character: Model, weapon: string, step: number)
	local seq = (seqs[character] or 0) + 1
	seqs[character] = seq
	character:SetAttribute("Attack", `{weapon}|{step}|{seq}`)
end

-- Damages one target and tells everyone; `push` (studs/s, along `away`) throws it back. Returns the damage done.
local function strike(
	character: Model,
	target: Model,
	damage: number,
	weapon: string,
	step: number,
	away: Vector3?,
	push: number?
): number
	if not Harm.can(character, target) then
		return 0
	end
	local done = Harm.deal(character, target, damage, "weapon")
	local root = rootOf(target)
	if done > 0 and root and away and push and push > 0 and not root.Anchored then
		local flat = Vector3.new(away.X, 0, away.Z)
		if flat.Magnitude > 1e-3 then
			if Weapons.DATA[weapon].bare or Players:GetPlayerFromCharacter(target) then
				shove(root, flat.Unit * push)
			else
				root.AssemblyLinearVelocity = flat.Unit * push + Vector3.new(0, LIFT, 0)
			end
		end
	end
	Net.fireAll("Combat.Hit", character, target, weapon, step)
	return done
end

-- One combo hit on one target, with the passives of a recipe-tree weapon.
local function blow(
	character: Model,
	target: Model,
	data: Weapons.Weapon,
	weapon: string,
	step: number,
	away: Vector3,
	push: number?
)
	local damage = data.damage[step] * Powers.scale(weapon, target)
	local done = strike(character, target, damage, weapon, step, away, push)
	if done > 0 then
		Powers.struck(character, target, weapon, damage, done, strike)
	end
end

-- One combo hit lands: the box in front of the root, or (Book) the closest target in the aim cone.
local function land(key: Instance, character: Model, data: Weapons.Weapon, weapon: string, step: number)
	local root = rootOf(character)
	if held(character) ~= key or not root or not alive(character) or character:GetAttribute("Stunned") then
		return -- changed weapon, died or was stunned mid-swing
	end
	local push = if step == data.hits then data.push else data.nudge
	local ranged = data.ranged
	if ranged then
		local function can(target: Model): boolean
			return Harm.can(character, target)
		end
		local look = root.CFrame.LookVector
		local target = Weapons.aimed(character, root.Position, look, ranged.range, ranged.cone, true, can)
		if target then
			local distance = (target:GetPivot().Position - root.Position).Magnitude
			task.delay(distance / ranged.speed, function()
				if target.Parent and alive(character) then
					blow(character, target, data, weapon, step, root.CFrame.LookVector, push)
					Powers.count(key, character, weapon, strike)
				end
			end)
		end
		return
	end
	local size, z = Weapons.box(data, step)
	local targets = Harm.only(character, Weapons.inBox(character, root.CFrame * CFrame.new(0, 0, -z), size, true))
	for _, target in targets do
		blow(character, target, data, weapon, step, root.CFrame.LookVector, push)
	end
	if #targets > 0 then
		Powers.count(key, character, weapon, strike)
	end
end

-- One click with `expected` (a Tool, or the character itself for bare hands), if the character still fights with it.
local function swing(character: Model, expected: Instance)
	local key, data, name = held(character)
	if not (key and data) or key ~= expected or not alive(character) or heldBack(character) then
		return
	end
	local step = Weapons.next(comboOf(key), data, os.clock(), SLACK)
	if step then
		announce(character, name, step)
		for _, at in Weapons.strokes(data, step) do
			task.delay(at, land, key, character, data, name, step)
		end
	end
end

local function setBlocking(player: Player, on: boolean)
	local character = player.Character
	if not character then
		return
	end
	local _, data = held(character)
	local can = data ~= nil
		and data.bare == true
		and alive(character)
		and not character:GetAttribute("Stunned")
		and os.clock() >= Harm.guardOf(character).broken - SLACK
	character:SetAttribute("Blocking", if on and can then true else nil)
end

local function hook(child: Instance)
	if not child:IsA("Tool") or hooked[child] or type(child:GetAttribute("Weapon")) ~= "string" then
		return
	end
	hooked[child] = true
	child.Activated:Connect(function()
		local character = child.Parent
		if character and character:IsA("Model") and Players:GetPlayerFromCharacter(character) then
			swing(character, child)
		end
	end)
end

local function watchCharacter(character: Model)
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			character:SetAttribute("Blocking", nil) -- only bare hands block
		end
		hook(child)
	end)
	for _, child in character:GetChildren() do
		hook(child)
	end
end

-- What a weapon with the passive "ward" lets through to the player holding it.
local function ward(_attacker: Model?, target: Model, damage: number, kind: string): number
	if kind ~= "weapon" or not Players:GetPlayerFromCharacter(target) then
		return damage
	end
	local _, _, weapon = held(target)
	return damage * Powers.ward(weapon)
end

function Combat.start()
	Harm.filter(ward)
	Net.declare("Combat.Hit")
	Net.declare("Combat.Cast")
	Net.on("Combat.Punch", {
		check = function(_player: Player, ...: any): boolean
			return select("#", ...) == 0
		end,
		perSecond = 4,
	}, function(player: Player)
		local character = player.Character
		if character then
			swing(character, character)
		end
	end)
	Net.on("Combat.Block", {
		check = function(_player: Player, on: any): boolean
			return type(on) == "boolean"
		end,
		perSecond = 20,
	}, setBlocking)
	local function watch(player: Player)
		player.CharacterAdded:Connect(watchCharacter)
		if player.Character then
			watchCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Combat

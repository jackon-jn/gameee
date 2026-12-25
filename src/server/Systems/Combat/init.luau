--!strict
-- Weapon combat, server half: owns every hit. A Tool with a `Weapon` attribute naming an entry in Shared.Weapons is a
-- weapon. Its click (Tool.Activated, no remote) runs the combo rule; the character attribute `Attack`
-- ("weapon|step|seq") tells every client which clip to play, and at the hit time the server checks the hit box itself.
-- With no Tool in its hands a character fights with Weapons.DEFAULT (bare hands): the client sends Combat.Punch for
-- each click. Every weapon blocks in its own way (Shared.WeaponBlocks): the client sends Combat.Block(on), the character
-- attributes `Blocking` and `Guard` ("kind|seq": parry, blockHit, guardBreak, hurt) tell every client. Combat.Hit tells
-- every client who was struck (sparks and sound). Drawn weapons have passives and a full blow after enough hits (Powers).
-- All damage goes through Harm, which also holds the guard and the player versus player rules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CivilianConfig = require(ReplicatedStorage.Shared.CivilianConfig)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Harm = require(script.Harm)
local PartBreaks = require(script.Parent.PartBreaks)
local Powers = require(script.Powers)
local Status = require(script.Parent.Abilities.Status)
local shove = require(script.Shove)

local SLACK = 0.1 -- seconds of network jitter forgiven between clicks
local LIFT = 18 -- upward speed added to a finisher push
local HOLD_MARGIN = 0.15 -- seconds a drained enemy stays held after the last cut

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

-- Blocking, struck, stunned or guard broken: no attack starts.
local function heldBack(character: Model): boolean
	return character:GetAttribute("Blocking") == true
		or character:GetAttribute("Stunned") ~= nil
		or os.clock() < Harm.guardOf(character).stunned - SLACK
end

-- Holds a struck enemy where it stands: it neither walks nor strikes. Bosses are too strong for it.
local function stun(target: Model, seconds: number)
	if target:HasTag("MiniBoss") or target:GetAttribute("BossId") or not Status.stun(target, seconds) then
		return
	end
	local root = rootOf(target)
	if root and not root.Anchored then -- creatures have none, a script moves them
		shove(root, Vector3.zero, seconds)
	end
end

-- Tells every client to play clip `step` of `weapon` on this character.
local function announce(character: Model, weapon: string, step: number)
	local seq = (seqs[character] or 0) + 1
	seqs[character] = seq
	character:SetAttribute("Attack", `{weapon}|{step}|{seq}`)
end

-- The target's parts inside the box a blow filled: the nearest of its limbs there wears down (PartBreaks).
local function reached(target: Model, frame: CFrame, size: Vector3): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { target }
	return workspace:GetPartBoundsInBox(frame, size, params)
end

-- Damages one target and tells everyone; `parts` are the ones the blow reached, `push` (studs/s, along `away`) throws it back. Returns the damage done.
local function strike(
	character: Model,
	target: Model,
	damage: number,
	weapon: string,
	step: number,
	parts: { BasePart },
	away: Vector3?,
	push: number?
): number
	if not Harm.can(character, target) then
		return 0
	end
	local done = Harm.deal(character, target, damage, "weapon")
	local mine = rootOf(character)
	if done > 0 and mine then
		PartBreaks.hit(target, parts, done, mine.Position)
	end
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

-- One click's hit of the combo: it can strike more than once (Weapons.strokes).
type Blow = { step: number, full: boolean, struck: boolean, hold: number? }

-- One stroke of it lands: the box in front of the root, or the larger one for the last stroke of a full weapon. A drawn
-- weapon adds its passives.
local function land(key: Instance, character: Model, data: Weapons.Weapon, weapon: string, blow: Blow, last: boolean)
	local root = rootOf(character)
	if held(character) ~= key or not root or not alive(character) or character:GetAttribute("Stunned") then
		return -- changed weapon, died or was stunned mid-swing
	end
	local step, burst = blow.step, blow.full and last
	local size, z = Weapons.box(data, step)
	local away = root.CFrame.LookVector
	local push = if step == data.hits and last then data.push else data.nudge
	local frame = root.CFrame * CFrame.new(0, 0, -z)
	local found = Weapons.inBox(character, frame, size, true)
	for _, target in found do
		if target:HasTag(CivilianConfig.TAG) then -- townspeople feel the blow (they flee) but take no damage
			PartBreaks.hit(target, {}, 0, root.Position)
			Net.fireAll("Combat.Hit", character, target, weapon, step)
		end
	end
	local targets = Harm.only(character, found)
	for _, target in targets do
		local damage = data.damage[step] + (if burst then WeaponPowers.burstDamage(weapon) else 0)
		damage *= Powers.scale(weapon, target) * Limbs.weaponMultiplier(character) -- a broken right arm hits softer
		local done = strike(character, target, damage, weapon, step, reached(target, frame, size), away, push)
		if done > 0 then
			Powers.struck(character, target, weapon, damage, done, blow.full and not last)
			if blow.hold then
				stun(target, blow.hold)
			end
		end
	end
	blow.struck, blow.hold = blow.struck or #targets > 0, nil
end

-- One click with `expected` (a Tool, or the character itself for bare hands), if the character still fights with it.
local function swing(character: Model, expected: Instance)
	local key, data, name = held(character)
	if not (key and data) or key ~= expected or not alive(character) or heldBack(character) then
		return
	end
	local full = Powers.full(key, name)
	local speed = Weapons.speed(character, data)
	local step = Weapons.next(comboOf(key), data, os.clock(), SLACK, full, speed)
	if step then
		announce(character, name, step)
		local strokes = Weapons.strokes(data, step, speed)
		local blow: Blow = { step = step, full = full, struck = false }
		if full then
			blow.hold = strokes[#strokes] - strokes[1] + HOLD_MARGIN -- it hangs on the blade until the last cut lands
		end
		for i, at in strokes do
			task.delay(at, function()
				land(key, character, data, name, blow, i == #strokes)
				-- also when the weapon was put away in between: a stab that healed always takes the souls
				if i == #strokes and blow.struck then
					Powers.count(key, name, full)
				end
			end)
		end
	end
end

local function setBlocking(player: Player, on: boolean)
	local character = player.Character
	if not character then
		return
	end
	local _, data = held(character)
	local now = os.clock()
	local can = data ~= nil
		and alive(character)
		and not character:GetAttribute("Stunned")
		and now >= Harm.guardOf(character).broken - SLACK
	if not (on and can) then
		Harm.lower(character)
	elseif not character:GetAttribute("Blocking") then
		character:SetAttribute("Blocking", true)
		Weapons.raise(Harm.guardOf(character), now)
	end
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
			Harm.lower(character) -- another weapon: the block starts again
		end
		hook(child)
	end)
	for _, child in character:GetChildren() do
		hook(child)
	end
end

-- The weapon in the Backpack is worn on the back: clients cannot see each other's Backpacks.
local function watchBack(player: Player)
	local function show()
		local character, bag = player.Character, player:FindFirstChildOfClass("Backpack")
		if not character then
			return
		end
		local id = nil
		local tools: { Instance } = if bag then bag:GetChildren() else {}
		for _, tool in tools do
			id = id or tool:GetAttribute("Weapon")
		end
		character:SetAttribute("BackWeapon", id)
	end
	local function watch(child: Instance)
		if child:IsA("Backpack") then -- a new one after every death
			child.ChildAdded:Connect(show)
			child.ChildRemoved:Connect(show)
			show()
		end
	end
	player.ChildAdded:Connect(watch)
	player.CharacterAdded:Connect(show)
	for _, child in player:GetChildren() do
		watch(child)
	end
end

function Combat.start()
	Net.declare("Combat.Hit")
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
		watchBack(player)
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

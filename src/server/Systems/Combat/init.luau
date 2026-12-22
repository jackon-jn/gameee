--!strict
-- Weapon combat, server half: owns every hit. A Tool with a `Weapon` attribute naming an entry in Shared.Weapons is a
-- weapon. Its click (Tool.Activated, no remote) runs the combo rule; the character attribute `Attack`
-- ("weapon|step|seq", step 0 = the E skill) tells every client which clip to play, and at the hit time the server
-- checks the hit box itself. With no Tool in its hands a character fights with Weapons.DEFAULT (bare hands): the
-- client sends Combat.Punch for each click. E sends Combat.Skill(aim); the server checks the weapon is held and ready,
-- then runs the skill (dash, orb, pages, slam or lunge). Every weapon blocks in its own way (Shared.WeaponBlocks): the
-- client sends Combat.Block(on), the character attributes `Blocking` and `Guard` ("kind|seq": parry, blockHit,
-- guardBreak, hurt) tell every client. Combat.Hit
-- tells every client who was struck (sparks and sound), Combat.Cast where a thrown thing flies. Recipe-tree weapons
-- have no E skill but passives and a power every few hits (Powers). Also answers
-- TrainingYard's Combat.enemyHit (an enemy striking a player).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local WeaponBlocks = require(ReplicatedStorage.Shared.WeaponBlocks)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Powers = require(script.Powers)

local HIT_PLAYERS = false -- PvP off
local SLACK = 0.1 -- seconds of network jitter forgiven between clicks
local LIFT = 18 -- upward speed added to a finisher push
local SHOVE_TIME = 0.2 -- seconds a bare-hand hit keeps pushing its target
local ORB_STEP_MAX = 0.1 -- seconds; a long frame moves the orb in pieces

local Combat = {}

local combos: { [Instance]: Weapons.State } = setmetatable({}, { __mode = "k" }) :: any -- by Weapons.held's instance
local hooked: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
local ready: { [Player]: { [string]: number } } = {} -- weapon -> os.clock() when its skill is ready again
local guards: { [Model]: Weapons.Guard } = setmetatable({}, { __mode = "k" }) :: any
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

local function guardOf(character: Model): Weapons.Guard
	local guard = guards[character]
	if not guard then
		guard = Weapons.newGuard()
		guards[character] = guard
	end
	return guard
end

-- Blocking, struck or guard broken: no attack starts.
local function heldBack(character: Model): boolean
	return character:GetAttribute("Blocking") == true or os.clock() < guardOf(character).stunned - SLACK
end

-- Bare hands push along the floor for a moment instead of throwing the target up.
local function shove(root: BasePart, velocity: Vector3)
	local attachment = Instance.new("Attachment")
	attachment.Name = "Shove"
	local force = Instance.new("LinearVelocity")
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	force.PrimaryTangentAxis, force.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	force.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	force.ForceLimitsEnabled = false
	force.Attachment0 = attachment
	force.Parent = attachment
	attachment.Parent = root
	Debris:AddItem(attachment, SHOVE_TIME)
end

-- Tells every client to play clip `step` (0 = skill) of `weapon` on this character.
local function announce(character: Model, weapon: string, step: number)
	local seq = (seqs[character] or 0) + 1
	seqs[character] = seq
	character:SetAttribute("Attack", `{weapon}|{step}|{seq}`)
end

-- Damages one target and tells everyone; `push` (studs/s, along `away`) throws it back.
local function strike(
	character: Model,
	target: Model,
	damage: number,
	weapon: string,
	step: number,
	away: Vector3?,
	push: number?
)
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	humanoid:TakeDamage(damage)
	local root = rootOf(target)
	if root and away and push and push > 0 and not root.Anchored then
		local flat = Vector3.new(away.X, 0, away.Z)
		if flat.Magnitude > 1e-3 then
			if Weapons.DATA[weapon].bare then
				shove(root, flat.Unit * push)
			else
				root.AssemblyLinearVelocity = flat.Unit * push + Vector3.new(0, LIFT, 0)
			end
		end
	end
	Net.fireAll("Combat.Hit", character, target, weapon, step)
end

local function hitBox(character: Model, frame: CFrame, size: Vector3): { Model }
	return Weapons.inBox(character, frame, size, HIT_PLAYERS)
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
	local damage = data.damage[step]
	if data.skill then
		strike(character, target, damage, weapon, step, away, push)
		return
	end
	damage *= Powers.scale(weapon, target)
	strike(character, target, damage, weapon, step, away, push)
	Powers.struck(character, target, weapon, damage, strike)
end

-- One combo hit lands: the box in front of the root, or (Book) the closest target in the aim cone.
local function land(key: Instance, character: Model, data: Weapons.Weapon, weapon: string, step: number)
	local root = rootOf(character)
	if held(character) ~= key or not root or not alive(character) then
		return -- changed weapon or died mid-swing
	end
	local finisher = data.bare or step == data.hits
	local ranged = data.ranged
	if ranged then
		local target =
			Weapons.aimed(character, root.Position, root.CFrame.LookVector, ranged.range, ranged.cone, HIT_PLAYERS)
		if target then
			local distance = (target:GetPivot().Position - root.Position).Magnitude
			task.delay(distance / ranged.speed, function()
				if target.Parent then
					blow(
						character,
						target,
						data,
						weapon,
						step,
						root.CFrame.LookVector,
						if finisher then data.push else nil
					)
					if not data.skill then
						Powers.count(key, character, weapon, strike)
					end
				end
			end)
		end
		return
	end
	local size, z = Weapons.box(data, step)
	local targets = hitBox(character, root.CFrame * CFrame.new(0, 0, -z), size)
	for _, target in targets do
		blow(character, target, data, weapon, step, root.CFrame.LookVector, if finisher then data.push else nil)
	end
	if #targets > 0 and not data.skill then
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

-- Skills --------------------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

-- Runs `fn` after `delay` only if the character still fights with the same weapon and lives.
local function later(delay: number, key: Instance, character: Model, fn: () -> ())
	task.delay(delay, function()
		if held(character) == key and alive(character) then
			fn()
		end
	end)
end

local SKILLS: { [string]: (Instance, Model, Weapons.Weapon, string, Vector3) -> () } = {}

-- Dash (sword, spear): the client moves itself; the server hits once along the path from where the dash began.
function SKILLS.dash(key, character, data, weapon, aim)
	local skill = data.skill
	local dir = flat(aim)
	local root = rootOf(character) :: BasePart
	later(skill.windup, key, character, function()
		local start = root.Position
		later(skill.active, key, character, function()
			local length = (skill.distance or 10) + 3
			local frame = CFrame.lookAt(start, start + dir) * CFrame.new(0, 0, -length / 2 + 1.5)
			for _, target in hitBox(character, frame, Vector3.new(skill.width or 5, 6, length)) do
				strike(character, target, skill.damage, weapon, 0, dir, 25)
			end
		end)
	end)
end

-- Orb (staff): a slow ball of light, simulated here; it bursts on the first target or wall, or at its range.
function SKILLS.orb(key, character, data, weapon, aim)
	local skill = data.skill
	local root = rootOf(character) :: BasePart
	later(skill.windup, key, character, function()
		local from = root.Position + Vector3.new(0, 1, 0) + flat(aim) * 2
		local dir = aim.Unit
		Net.fireAll("Combat.Cast", character, "Orb", from, dir)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		local radius, range, speed = skill.radius or 6, skill.distance or 60, skill.speed or 40
		task.spawn(function()
			local travelled, at = 0, from
			while travelled < range do
				local dt = math.min(RunService.Heartbeat:Wait(), ORB_STEP_MAX)
				local stepLength = math.min(speed * dt, range - travelled)
				local hit = workspace:Raycast(at, dir * stepLength, params)
				at = if hit then hit.Position else at + dir * stepLength
				travelled += stepLength
				if hit or #Weapons.inRadius(character, at, 1.5, HIT_PLAYERS) > 0 then
					break
				end
			end
			Net.fireAll("Combat.Cast", character, "OrbEnd", at, Vector3.zero)
			for _, target in Weapons.inRadius(character, at, radius, HIT_PLAYERS) do
				strike(character, target, skill.damage, weapon, 0, target:GetPivot().Position - at, 30)
			end
		end)
	end)
end

-- Pages (tome): `count` pages over the active time, each at the closest target in the aim cone, else straight ahead.
function SKILLS.pages(key, character, data, weapon, aim)
	local skill = data.skill
	local root = rootOf(character) :: BasePart
	local count, speed, range = skill.count or 6, skill.speed or 60, skill.distance or 40
	for i = 1, count do
		later(skill.windup + skill.active * (i - 1) / count, key, character, function()
			local from = root.Position + Vector3.new(0, 1.5, 0)
			local target = Weapons.aimed(character, from, aim, range, 35, HIT_PLAYERS)
			local to = if target then target:GetPivot().Position else from + flat(aim) * range
			Net.fireAll("Combat.Cast", character, "Page", from, to)
			if target then
				task.delay((to - from).Magnitude / speed, function()
					if target.Parent then
						strike(character, target, skill.damage, weapon, 0, flat(aim), nil)
					end
				end)
			end
		end)
	end
end

-- Slam (greatsword): a ring of damage round the blade's landing point, pushing out.
function SKILLS.slam(key, character, data, weapon, aim)
	local skill = data.skill
	local root = rootOf(character) :: BasePart
	later(skill.windup, key, character, function()
		local center = root.Position + flat(aim) * 4 + Vector3.new(0, -2.5, 0)
		Net.fireAll("Combat.Cast", character, "Slam", center, Vector3.zero)
		for _, target in Weapons.inRadius(character, center, skill.radius or 10, HIT_PLAYERS) do
			strike(character, target, skill.damage, weapon, 0, target:GetPivot().Position - center, 40)
		end
	end)
end

-- Lunge (bare hands): one heavy blow in the box in front.
function SKILLS.lunge(key, character, data, weapon, _aim)
	local skill = data.skill
	local root = rootOf(character) :: BasePart
	local size, z = Weapons.box(data, 1)
	later(skill.windup, key, character, function()
		for _, target in hitBox(character, root.CFrame * CFrame.new(0, 0, -z), size) do
			strike(character, target, skill.damage, weapon, 0, root.CFrame.LookVector, skill.push)
		end
	end)
end

local function finite(v: Vector3): boolean
	return v.X == v.X
		and v.Y == v.Y
		and v.Z == v.Z
		and math.abs(v.X) < 1e6
		and math.abs(v.Y) < 1e6
		and math.abs(v.Z) < 1e6
end

local function useSkill(player: Player, aim: Vector3)
	local character = player.Character
	if not character or not alive(character) then
		return
	end
	local key, data, name = held(character)
	if not (key and data and data.skill) or heldBack(character) then
		return
	end
	local now = os.clock()
	local combo = comboOf(key)
	if data.bare and Weapons.busy(combo, data, now) > SLACK then
		return
	end
	local mine = ready[player] or {}
	ready[player] = mine
	if now < (mine[name] or 0) - SLACK then
		return
	end
	local run = SKILLS[data.skill.kind]
	if not run then
		return
	end
	mine[name] = now + data.skill.cooldown
	if data.bare then
		Weapons.lock(combo, data, now)
	end
	announce(character, name, 0)
	run(key, character, data, name, aim.Unit)
end

local function lower(character: Model)
	if character:GetAttribute("Blocking") then
		character:SetAttribute("Blocking", nil)
		Weapons.lower(guardOf(character), os.clock())
	end
end

-- Every enemy that strikes a player character calls this: applies the damage.
-- Returns (hit, unused, avoided): `avoided` is "Dodge" or "Parry" when the player escaped it.
function Combat.enemyHit(enemy: Model, character: Model, damage: number): (boolean, nil, string?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or type(damage) ~= "number" or damage <= 0 then
		return false, nil, nil
	end
	local _, data, weapon = held(character)
	if not data then
		humanoid:TakeDamage(damage)
		return true, nil, nil
	end
	if not data.skill then
		damage *= Powers.ward(weapon)
	end
	local block = WeaponBlocks.of(weapon)
	local kind, share =
		Weapons.takeHit(guardOf(character), character:GetAttribute("Blocking") == true, os.clock(), block)
	if kind == "guardBreak" then
		lower(character)
	end
	local seq = (seqs[character] or 0) + 1
	seqs[character] = seq
	character:SetAttribute("Guard", `{kind}|{seq}`)
	local push = if not block
		then 0
		elseif kind == "parry" then WeaponBlocks.PARRY_PUSH
		elseif kind == "blockHit" then block.push
		else 0
	local root, mine = rootOf(enemy), rootOf(character)
	if push > 0 and root and mine and not root.Anchored then
		local away = (root.Position - mine.Position) * Vector3.new(1, 0, 1)
		if away.Magnitude > 1e-3 then
			shove(root, away.Unit * push)
		end
	end
	if share > 0 then
		humanoid:TakeDamage(damage * share)
	end
	return true, nil, if kind == "parry" then "Parry" else nil
end

local function setBlocking(player: Player, on: boolean)
	local character = player.Character
	if not character then
		return
	end
	local _, data = held(character)
	local now = os.clock()
	if not (on and data and alive(character) and now >= guardOf(character).broken - SLACK) then
		lower(character)
	elseif not character:GetAttribute("Blocking") then
		character:SetAttribute("Blocking", true)
		Weapons.raise(guardOf(character), now)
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
			lower(character) -- another weapon: the block starts again
		end
		hook(child)
	end)
	for _, child in character:GetChildren() do
		hook(child)
	end
end

function Combat.start()
	Net.declare("Combat.Hit")
	Net.declare("Combat.Cast")
	Net.on("Combat.Skill", {
		check = function(_player: Player, aim: any): boolean
			return typeof(aim) == "Vector3" and finite(aim) and aim.Magnitude > 0.5 and aim.Magnitude < 1.5
		end,
		perSecond = 4,
	}, useSkill)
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
	Players.PlayerRemoving:Connect(function(player)
		ready[player] = nil
	end)
end

return Combat

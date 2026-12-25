--!strict
-- Weapon combat, server half: owns every hit. A Tool with a `Weapon` attribute naming an entry in Shared.Weapons is a
-- weapon. Its click (Tool.Activated, no remote) runs the combo rule; the character attribute `Attack`
-- ("weapon|step|seq", step 0 = the E skill) tells every client which clip to play, and at the hit time the server
-- checks the hit box itself. With no Tool in its hands a character fights with Weapons.DEFAULT (bare hands): the
-- client sends Combat.Punch for each click. E sends Combat.Skill(aim); the server checks the weapon is held and ready,
-- then runs the skill (lunge). Every weapon blocks in its own way (Shared.WeaponBlocks): the
-- client sends Combat.Block(on), the character attributes `Blocking` and `Guard` ("kind|seq": parry, blockHit,
-- guardBreak, hurt) tell every client. Combat.Hit tells every client who was struck (sparks and sound). Drawn weapons
-- have no E skill but passives and a full blow after enough hits (Powers). A ranged weapon throws shots instead (Shared.Shots):
-- the client sends Combat.Aim(way) just before each one leaves, Combat.Shot shows it to everyone, and the damage is done
-- where the server's own shot ends. Also answers TrainingYard's Combat.enemyHit (an enemy striking a player).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Shots = require(ReplicatedStorage.Shared.Shots)
local StormLift = require(ReplicatedStorage.Shared.StormLift)
local WeaponBlocks = require(ReplicatedStorage.Shared.WeaponBlocks)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Powers = require(script.Powers)
local Ragdoll = require(script.Parent.Surf.Ragdoll)

local HIT_PLAYERS = false -- PvP off
local SLACK = 0.1 -- seconds of network jitter forgiven between clicks
local LIFT = 18 -- upward speed added to a finisher push
local SHOVE_TIME = 0.2 -- seconds a bare-hand hit keeps pushing its target
local AIM_KEEPS = 0.6 -- seconds an aim counts; after that a shot goes where the body faces
local HOLD_MARGIN = 0.15 -- seconds a drained enemy stays held after the last cut
local STORM_TALL = 18 -- studs from the bottom of a storm to its top

local Combat = {}

local combos: { [Instance]: Weapons.State } = setmetatable({}, { __mode = "k" }) :: any -- by Weapons.held's instance
local hooked: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
local ready: { [Player]: { [string]: number } } = {} -- weapon -> os.clock() when its skill is ready again
local guards: { [Model]: Weapons.Guard } = setmetatable({}, { __mode = "k" }) :: any
local aims: { [Player]: { way: Vector3, at: number } } = {}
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
local function shove(root: BasePart, velocity: Vector3, seconds: number?)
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
	Debris:AddItem(attachment, seconds or SHOVE_TIME)
end

-- Holds a struck enemy where it stands: it neither walks nor strikes. Creatures that are moved by a script read the
-- attribute `Stunned` themselves. Bosses are too strong for it. `free`: something else moves its body meanwhile.
local stunned: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function stun(target: Model, seconds: number, free: boolean?)
	if target:HasTag("MiniBoss") or target:GetAttribute("BossId") then
		return
	end
	local mark = os.clock() + seconds
	stunned[target] = mark
	target:SetAttribute("Stunned", true)
	guardOf(target).stunned = math.max(guardOf(target).stunned, mark)
	local root = rootOf(target)
	if root and not root.Anchored and not free then -- creatures have none, a script moves them
		shove(root, Vector3.zero, seconds)
	end
	task.delay(seconds, function()
		if stunned[target] == mark then -- not held again meanwhile
			stunned[target] = nil
			target:SetAttribute("Stunned", nil)
		end
	end)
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

-- One click's hit of the combo: it can strike more than once (Weapons.strokes).
type Blow = { step: number, full: boolean, struck: boolean, hold: number? }

-- One stroke of it strikes `targets`, pushing them along `away`. A drawn weapon adds its passives.
local function wound(
	character: Model,
	data: Weapons.Weapon,
	weapon: string,
	blow: Blow,
	last: boolean,
	targets: { Model },
	away: Vector3
)
	local step, burst = blow.step, blow.full and last
	local push = if data.bare or (step == data.hits and last) then data.push else nil
	for _, target in targets do
		local damage = data.damage[step] + (if burst then WeaponPowers.burstDamage(weapon) else 0)
		if data.skill then
			strike(character, target, damage, weapon, step, away, push)
		else
			damage *= Powers.scale(weapon, target)
			strike(character, target, damage, weapon, step, away, push)
			Powers.struck(character, target, weapon, damage, blow.full and not last)
			if blow.hold then
				stun(target, blow.hold)
			end
		end
	end
	blow.struck, blow.hold = blow.struck or #targets > 0, nil
end

-- The box in front of the root strikes.
local function land(root: BasePart, character: Model, data: Weapons.Weapon, weapon: string, blow: Blow, last: boolean)
	local size, z = Weapons.box(data, blow.step)
	local targets = hitBox(character, root.CFrame * CFrame.new(0, 0, -z), size)
	wound(character, data, weapon, blow, last, targets, root.CFrame.LookVector)
end

-- Drags one caught by a storm to `spot` on the floor, throws it `high` studs up, tumbling, and drives it into the ground
-- when `delay` is over (times: StormLift). A body that a script moves is only told where it ends up.
local lifted: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function lift(target: Model, spot: Vector3, high: number, delay: number)
	if lifted[target] or StormLift.heavy(target) then
		return
	end
	local whole = delay + StormLift.DOWN
	stun(target, whole, true)
	local root = rootOf(target)
	if not root then
		target:SetAttribute("Thrown", spot) -- read by Systems/Ecosystem
		return
	elseif root.Anchored then
		return -- a practice dummy: each client shows it by itself
	end
	lifted[target] = true
	Ragdoll.knock(target, whole)
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = true -- it neither walks nor stands up by itself
	end
	local grip = Instance.new("Attachment")
	grip.Name = "StormLift"
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = grip
	move.MaxForce, move.Responsiveness = math.huge, 200
	move.Position = spot + Vector3.new(0, 3, 0)
	move.MaxVelocity = math.max((move.Position - root.Position).Magnitude / StormLift.PULL, 4)
	move.Parent = grip
	local tumble = Instance.new("AngularVelocity")
	tumble.Attachment0 = grip
	tumble.MaxTorque = math.huge
	tumble.AngularVelocity = Vector3.new(3, -11, 2)
	tumble.Enabled = false
	tumble.Parent = grip
	grip.Parent = root
	task.delay(StormLift.PULL, function()
		move.Position = spot + Vector3.new(0, high, 0)
		move.MaxVelocity = high / StormLift.RISE * 1.3
		tumble.Enabled = true
	end)
	task.delay(delay - StormLift.SLAM, function()
		tumble:Destroy()
		local flat = Instance.new("AlignOrientation") -- onto its back
		flat.Mode = Enum.OrientationAlignmentMode.OneAttachment
		flat.Attachment0 = grip
		flat.MaxTorque, flat.Responsiveness = math.huge, 100
		flat.CFrame = CFrame.Angles(math.pi / 2, 0, 0)
		flat.Parent = grip
		move.Position = spot + Vector3.new(0, 1.1, 0)
		move.MaxVelocity = high / StormLift.SLAM
	end)
	task.delay(whole, function()
		grip:Destroy()
		lifted[target] = nil
		if humanoid and humanoid.Health > 0 then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

-- The storm of a full weapon: whoever stands in it is thrown into the sky, then the blow falls and nails them down.
local function storm(
	character: Model,
	data: Weapons.Weapon,
	weapon: string,
	blow: Blow,
	at: Vector3,
	raised: WeaponPowers.Storm
)
	local size = Vector3.new(raised.radius * 2, STORM_TALL, raised.radius * 2)
	local caught = StormLift.order(hitBox(character, CFrame.new(at), size), at)
	local ground, high = StormLift.room(at, caught)
	for i, target in caught do
		lift(target, ground + StormLift.spot(i, #caught), high, raised.delay)
	end
	task.delay(raised.delay, function()
		if not character.Parent then
			return
		end
		for _, target in hitBox(character, CFrame.new(at), size) do
			if not table.find(caught, target) then
				table.insert(caught, target) -- walked in later
			end
		end
		for _, target in caught do
			blow.hold = nil -- the storm held them
			wound(character, data, weapon, blow, true, { target }, Vector3.zero) -- into the ground, not away
		end
	end)
end

-- A shot leaves; it strikes where it ends.
local function throw(
	key: Instance,
	root: BasePart,
	character: Model,
	data: Weapons.Weapon,
	weapon: string,
	blow: Blow,
	last: boolean
)
	local player = Players:GetPlayerFromCharacter(character)
	local aim = player and aims[player]
	local way = if aim and os.clock() - aim.at < AIM_KEEPS then aim.way else root.CFrame.LookVector
	local shot = (data.shots :: { Weapons.Shot })[blow.step]
	Net.fireAll("Combat.Shot", character, weapon, blow.step, way, blow.full)
	if blow.full then
		Powers.count(key, weapon, true) -- the power is spent when it leaves
	end
	Shots.fly(character, shot, way, HIT_PLAYERS, {
		done = function(at, targets)
			local first = not blow.struck
			local raised = if blow.full and last then WeaponPowers.DATA[weapon].burst.storm else nil
			if raised then
				storm(character, data, weapon, blow, at, raised)
				return
			end
			wound(character, data, weapon, blow, last, targets, way)
			if first and blow.struck and not blow.full then
				Powers.count(key, weapon, false)
			end
		end,
	})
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
				local last, root = i == #strokes, rootOf(character)
				if held(character) == key and root and alive(character) then -- else changed weapon or died mid-swing
					if data.shots then
						throw(key, root, character, data, name, blow, last)
					else
						land(root, character, data, name, blow, last)
					end
				end
				-- also when the weapon was put away in between: a stab that healed always takes the souls
				if last and blow.struck and not data.skill and not data.shots then
					Powers.count(key, name, full)
				end
			end)
		end
	end
end

-- Skills --------------------------------------------------------------------------------------------------------------

-- Runs `fn` after `delay` only if the character still fights with the same weapon and lives.
local function later(delay: number, key: Instance, character: Model, fn: () -> ())
	task.delay(delay, function()
		if held(character) == key and alive(character) then
			fn()
		end
	end)
end

local SKILLS: { [string]: (Instance, Model, Weapons.Weapon, string, Vector3) -> () } = {}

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

local function isWay(_player: Player, aim: any): boolean
	return typeof(aim) == "Vector3" and finite(aim) and aim.Magnitude > 0.5 and aim.Magnitude < 1.5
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
	Net.declare("Combat.Shot")
	Net.on("Combat.Aim", {
		check = isWay,
		perSecond = 20,
	}, function(player: Player, way: Vector3)
		aims[player] = { way = way.Unit, at = os.clock() }
	end)
	Net.on("Combat.Skill", {
		check = isWay,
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
	Players.PlayerRemoving:Connect(function(player)
		ready[player], aims[player] = nil, nil
	end)
end

return Combat

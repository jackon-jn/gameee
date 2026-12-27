--!strict
-- Weapon combat, server half: owns every hit. A Tool with a `Weapon` attribute naming an entry in Shared.Weapons is a
-- weapon. Its click (Tool.Activated, no remote) runs the combo rule; the character attribute `Attack`
-- ("weapon|step|seq") tells every client which clip to play, and at the hit time the server checks the hit box itself.
-- With no Tool in its hands a character fights with Weapons.DEFAULT (bare hands): the client sends Combat.Punch for
-- each click. Every weapon blocks in its own way (Shared.WeaponBlocks): the client sends Combat.Block(on), the character
-- attributes `Blocking` and `Guard` ("kind|seq": parry, blockHit, guardBreak, hurt) tell every client. Combat.Hit tells
-- every client who was struck (sparks and sound). Drawn weapons have passives and a full blow after enough hits (Powers).
-- A ranged weapon throws shots instead (Shared.Shots): the client sends Combat.Aim(way) just before each one leaves,
-- Combat.Shot shows it to everyone, and the damage is done where the server's own shot ends.
-- All damage goes through Harm, which also holds the guard and the player versus player rules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CivilianConfig = require(ReplicatedStorage.Shared.CivilianConfig)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local Shots = require(ReplicatedStorage.Shared.Shots)
local StormLift = require(ReplicatedStorage.Shared.StormLift)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Harm = require(script.Harm)
local PartBreaks = require(script.Parent.PartBreaks)
local Powers = require(script.Powers)
local Ragdoll = require(script.Parent.Surf.Ragdoll)
local Status = require(script.Parent.Abilities.Status)
local shove = require(script.Shove)

local SLACK = 0.1 -- seconds of network jitter forgiven between clicks
local LIFT = 18 -- upward speed added to a finisher push
local PULL_TIME = 0.2 -- seconds a pull lasts
local PULL_ROOM = 4 -- studs a pull leaves between the wielder and what it drags
local AIM_KEEPS = 0.6 -- seconds an aim counts; after that a shot goes where the body faces
local HOLD_MARGIN = 0.15 -- seconds a drained enemy stays held after the last cut
local STORM_TALL = 18 -- studs from the bottom of a storm to its top

local Combat = {}

local combos: { [Instance]: Weapons.State } = setmetatable({}, { __mode = "k" }) :: any -- by Weapons.held's instance
local hooked: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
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

-- Blocking, struck, stunned or guard broken: no attack starts.
local function heldBack(character: Model): boolean
	return character:GetAttribute("Blocking") == true
		or character:GetAttribute("Stunned") ~= nil
		or os.clock() < Harm.guardOf(character).stunned - SLACK
end

-- Holds a struck enemy where it stands: it neither walks nor strikes. Bosses are too strong for it.
-- `free`: a storm has it: that moves its body meanwhile, and holds a player for all of `seconds` too.
local function stun(target: Model, seconds: number, free: boolean?)
	if target:HasTag("MiniBoss") or target:GetAttribute("BossId") or not Status.stun(target, seconds, free) then
		return
	end
	local root = rootOf(target)
	if root and not root.Anchored and not free then -- creatures have none, a script moves them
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
-- `deal`: the damage of the next `wound` in place of the step's own.
type Blow = { step: number, full: boolean, struck: boolean, hold: number?, deal: number? }

-- Who of `found` (Weapons.inBox) a blow of `weapon` may hurt. Townspeople feel it (they flee) but take no damage.
local function hurtable(character: Model, found: { Model }, weapon: string, step: number): { Model }
	for _, target in found do
		if target:HasTag(CivilianConfig.TAG) then
			PartBreaks.hit(target, {}, 0, character:GetPivot().Position)
			Net.fireAll("Combat.Hit", character, target, weapon, step)
		end
	end
	return Harm.only(character, found)
end

-- Drags a struck target along the floor toward the wielder, never into it.
local function drag(character: Model, target: Model, speed: number)
	local mine, root = rootOf(character), rootOf(target)
	if not mine or not root or root.Anchored then
		return
	end
	local way = (mine.Position - root.Position) * Vector3.new(1, 0, 1)
	local room = way.Magnitude - PULL_ROOM
	if room > 0 then
		shove(root, way.Unit * math.min(speed, room / PULL_TIME), PULL_TIME)
	end
end

-- One stroke of it strikes `targets` in the box `frame`, `size`, pushing them along `away`. A drawn weapon adds its
-- passives.
local function wound(
	character: Model,
	data: Weapons.Weapon,
	weapon: string,
	blow: Blow,
	last: boolean,
	targets: { Model },
	away: Vector3,
	frame: CFrame,
	size: Vector3
)
	local step, burst = blow.step, blow.full and last
	local push = if step == data.hits and last then data.push else data.nudge
	local hurt: { [Model]: boolean } = {}
	for _, target in targets do
		hurt[target] = true
	end
	for _, target in targets do
		local damage = blow.deal or (data.damage[step] + (if burst then WeaponPowers.burstDamage(weapon) else 0))
		damage *= Powers.scale(character, weapon, target) * Limbs.weaponMultiplier(character) -- a broken right arm hits softer
		local done = strike(character, target, damage, weapon, step, reached(target, frame, size), away, push)
		if done > 0 then
			Powers.struck(character, target, weapon, damage, done, blow.full and not last, hurt)
			if data.pull and step < data.hits then
				drag(character, target, data.pull)
			end
			if blow.hold then
				stun(target, blow.hold)
			end
		end
	end
	blow.struck, blow.hold = blow.struck or #targets > 0, nil
end

-- Drags one caught by a storm to `spot` on the floor, throws it `high` studs up, tumbling, and drives it into the ground
-- when `delay` is over (times: StormLift). One caught too late for the throw is only held on the spot until then. A body that a script moves is only told where it ends up.
local lifted: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- While `grip` drags it, a body without a player passes through people as players do (Systems/PlayerCollision): several
-- bodies pulled in at once would shove the wielder away.
local function passThrough(target: Model, grip: Instance)
	local solid: { BasePart } = {}
	for _, part in target:GetDescendants() do
		if part:IsA("BasePart") and part.CollisionGroup == "Default" then
			part.CollisionGroup = "PlayerBody"
			table.insert(solid, part)
		end
	end
	grip.Destroying:Once(function()
		for _, part in solid do
			part.CollisionGroup = "Default"
		end
	end)
end

-- The storm that throws nobody up: dragged to `spot` and held there, on its feet, until the last blow falls.
local function hold(target: Model, root: BasePart, spot: Vector3, delay: number)
	local grip = Instance.new("Attachment")
	grip.Name = "StormLift"
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = grip
	move.MaxForce, move.Responsiveness = math.huge, 200
	move.Position = spot + Vector3.new(0, 3, 0)
	move.MaxVelocity = math.max((move.Position - root.Position).Magnitude / StormLift.PULL, StormLift.DRAG)
	move.Parent = grip
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = grip
	turn.MaxTorque, turn.Responsiveness = math.huge, 60
	turn.CFrame = root.CFrame.Rotation
	turn.Parent = grip
	grip.Parent = root
	passThrough(target, grip)
	task.delay(delay - 0.03, function() -- free again just before the blow, which throws it back
		grip:Destroy()
		lifted[target] = nil
	end)
end

local function lift(target: Model, spot: Vector3, high: number, delay: number, how: string?)
	if lifted[target] or StormLift.heavy(target) then
		return
	end
	local whole = delay + StormLift.DOWN
	stun(target, whole + StormLift.UP, true)
	local root = rootOf(target)
	if not root then
		target:SetAttribute("Thrown", spot) -- read by Systems/Ecosystem
		return
	elseif root.Anchored then
		return -- a practice dummy: each client shows it by itself
	end
	lifted[target] = true
	if how then
		hold(target, root, spot, delay)
		return
	end
	Ragdoll.knock(target, whole + StormLift.UP) -- limp until it is upright: stiff legs would push it off the floor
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
	-- never slower than DRAG: it runs on until its own machine hears of the storm, and must be in before the throw
	move.MaxVelocity = math.max(
		(move.Position - root.Position).Magnitude / math.min(StormLift.PULL, delay - StormLift.SLAM),
		StormLift.DRAG
	)
	move.Parent = grip
	local tumble = Instance.new("AngularVelocity")
	tumble.Attachment0 = grip
	tumble.MaxTorque = math.huge
	tumble.AngularVelocity = Vector3.new(3, -11, 2)
	tumble.Enabled = false
	tumble.Parent = grip
	grip.Parent = root
	passThrough(target, grip)
	if delay >= StormLift.PULL + StormLift.RISE + StormLift.SLAM then
		task.delay(StormLift.PULL, function()
			move.Position = spot + Vector3.new(0, high, 0)
			move.MaxVelocity = high / StormLift.RISE * 1.3
			tumble.Enabled = true
		end)
	end
	local _, yaw = root.CFrame:ToOrientation()
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = grip
	turn.MaxTorque, turn.Responsiveness = math.huge, 60
	turn.CFrame = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	turn.Enabled = false
	turn.Parent = grip
	-- laid on its back first, still up there: falling flat its limbs trail above it and do not end up under it
	task.delay(math.max(delay - StormLift.SLAM - StormLift.TURN, 0), function()
		tumble:Destroy()
		turn.Enabled = true
	end)
	task.delay(delay - StormLift.SLAM, function()
		move.Position = spot + Vector3.new(0, 1.1, 0)
		move.MaxVelocity = high / StormLift.SLAM
	end)
	task.delay(delay + 0.05, function()
		move.MaxForce = root.AssemblyMass * workspace.Gravity * 4 -- held down, but not pressed into the floor
	end)
	-- stood up by hand: a body let go while it lies in the floor is shot into the air
	task.delay(whole, function()
		move.Position = spot + Vector3.new(0, 3, 0)
		move.MaxVelocity = 3 / StormLift.UP
		turn.CFrame = CFrame.Angles(0, yaw, 0)
		turn.Responsiveness = 30
	end)
	task.delay(whole + StormLift.UP, function()
		grip:Destroy()
		lifted[target] = nil
		if humanoid and humanoid.Health > 0 then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

-- The storm of a full weapon: whoever stands in it or walks into it, players too, is dragged to its middle and thrown
-- into the sky. Then the blow falls: it nails them down and strikes whoever else is close to the middle.
local function storm(
	character: Model,
	data: Weapons.Weapon,
	weapon: string,
	blow: Blow,
	at: Vector3,
	raised: WeaponPowers.Storm,
	total: number -- damage of all its blows together
)
	local size = Vector3.new(raised.radius * 2, STORM_TALL, raised.radius * 2)
	local frame = CFrame.new(at)
	local ends = os.clock() + raised.delay
	local caught = StormLift.order(Harm.only(character, Weapons.inBox(character, frame, size, true)), at)
	local ground, high = StormLift.room(at, caught)
	local function spotOf(i: number, target: Model): Vector3
		if raised.held == "still" then
			local place = target:GetPivot().Position
			return Vector3.new(place.X, ground.Y, place.Z)
		end
		return ground + StormLift.spot(i, #caught)
	end
	for i, target in caught do
		lift(target, spotOf(i, target), high, raised.delay, raised.held)
	end
	local beats: { number } = raised.beats or {}
	local share = total / (#beats + 1)
	for _, beat in beats do
		task.delay(beat, function()
			for _, target in caught do
				if character.Parent and target.Parent then
					blow.deal = share
					wound(character, data, weapon, blow, false, { target }, Vector3.zero, frame, size)
				end
			end
		end)
	end
	task.spawn(function()
		while ends - os.clock() > StormLift.PULL + 0.1 do -- later than that nobody could be dragged in any more
			task.wait(0.1)
			for _, target in Harm.only(character, Weapons.inBox(character, frame, size, true)) do
				local root = rootOf(target)
				if root and not root.Anchored and not table.find(caught, target) then
					table.insert(caught, target)
					lift(target, spotOf(#caught, target), high, ends - os.clock(), raised.held)
				end
			end
		end
		task.wait(ends - os.clock())
		if not character.Parent then
			return
		end
		local near = Vector3.new(raised.blast * 2, STORM_TALL, raised.blast * 2)
		for _, target in hurtable(character, Weapons.inBox(character, frame, near, true), weapon, blow.step) do
			if not table.find(caught, target) then
				table.insert(caught, target)
			end
		end
		local from = character:GetPivot().Position
		local away = if raised.held then at - from else Vector3.zero -- thrown up: into the ground, not away
		for _, target in caught do
			blow.hold, blow.deal = nil, share -- the storm held them
			wound(character, data, weapon, blow, true, { target }, away, frame, size)
		end
	end)
end

-- The box in front of the root strikes. The last cut of a full blade that struck someone raises its storm round them.
local function land(root: BasePart, character: Model, data: Weapons.Weapon, weapon: string, blow: Blow, last: boolean)
	local size, z = Weapons.box(data, blow.step)
	local frame = root.CFrame * CFrame.new(0, 0, -z)
	local targets = hurtable(character, Weapons.inBox(character, frame, size, true), weapon, blow.step)
	local raised = if blow.full and last then WeaponPowers.DATA[weapon].burst.storm else nil
	if raised then
		blow.deal = data.damage[blow.step]
	end
	wound(character, data, weapon, blow, last and not raised, targets, root.CFrame.LookVector, frame, size)
	if raised and blow.struck then
		local first = StormLift.order(targets, root.Position)[1]
		local at = if first then first:GetPivot().Position else frame.Position
		Net.fireAll("Combat.Storm", character, weapon, at)
		storm(
			character,
			data,
			weapon,
			{ step = blow.step, full = true, struck = true },
			at,
			raised,
			WeaponPowers.burstDamage(weapon)
		)
	end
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
	local from = root.Position
	Shots.fly(character, shot, way, true, {
		done = function(at, targets)
			Harm.landed(character, from, at, targets)
			local first = not blow.struck
			local raised = if blow.full and last then WeaponPowers.DATA[weapon].burst.storm else nil
			if raised then
				local total = data.damage[blow.step] + WeaponPowers.burstDamage(weapon)
				storm(character, data, weapon, blow, at, raised, total)
				return
			end
			local size = Vector3.one * math.max((shot.blast or shot.radius) * 2, 4)
			local hurt = hurtable(character, targets, weapon, blow.step)
			wound(character, data, weapon, blow, last, hurt, way, CFrame.new(at), size)
			if first and blow.struck and not blow.full then
				Powers.count(key, weapon, false)
			end
		end,
	})
end

-- One click with `expected` (a Tool, or the character itself for bare hands), if the character still fights with it.
local queued: { [Instance]: true } = setmetatable({}, { __mode = "k" }) :: any
local function swing(character: Model, expected: Instance)
	local key, data, name = held(character)
	if not (key and data) or key ~= expected or not alive(character) or heldBack(character) then
		return
	end
	local full = Powers.full(key, name)
	local speed = Weapons.speed(character, data)
	local step = Weapons.next(comboOf(key), data, os.clock(), SLACK, full, speed)
	if not step and key ~= character and not queued[key] then
		-- the client holds a Tool's early click until it may strike, and so must the server
		local left = Weapons.busy(comboOf(key), data, os.clock(), speed)
		if left < Weapons.EARLY then
			queued[key] = true
			task.delay(left, function()
				queued[key] = nil
				swing(character, expected)
			end)
		end
	end
	if step then
		announce(character, name, step)
		local strokes = Weapons.strokes(data, step, Weapons.pace(data, full, speed))
		local blow: Blow = { step = step, full = full, struck = false }
		Harm.swung(character, data.shots ~= nil, step, strokes[1])
		if full then
			blow.hold = strokes[#strokes] - strokes[1] + HOLD_MARGIN -- it hangs on the blade until the last cut lands
		end
		for i, at in strokes do
			task.delay(at, function()
				local last, root = i == #strokes, rootOf(character)
				-- else it changed weapon, died or was stunned mid-swing
				if held(character) == key and root and alive(character) and not character:GetAttribute("Stunned") then
					if data.shots then
						throw(key, root, character, data, name, blow, last)
					else
						land(root, character, data, name, blow, last)
					end
				end
				-- also when the weapon was put away in between: a stab that healed always takes the souls
				if last and blow.struck and not data.shots then
					Powers.count(key, name, full)
				end
			end)
		end
	end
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

-- One click with whatever is in its hands, for a body without a player (the sparring bot).
function Combat.swing(character: Model)
	local key = held(character)
	if key then
		swing(character, key)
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
	Net.declare("Combat.Storm")
	Net.declare("Combat.Shot")
	Net.on("Combat.Aim", { check = isWay, perSecond = 20 }, function(player: Player, way: Vector3)
		aims[player] = { way = way.Unit, at = os.clock() }
	end)
	Players.PlayerRemoving:Connect(function(player)
		aims[player] = nil
	end)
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

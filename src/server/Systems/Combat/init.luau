--!strict
-- Weapon combat, server half: owns every hit. A Tool with a `Weapon` attribute naming an entry in Shared.Weapons is a
-- weapon. Its click (Tool.Activated, no remote) runs the combo rule; the character attribute `Attack`
-- ("weapon|step|seq", step 0 = the E skill) tells every client which clip to play, and at the hit time the server
-- checks the hit box itself. E sends Combat.Skill(aim); the server checks the weapon is held and ready, then runs the
-- skill (dash, orb, pages, slam or lunge). Bare hands can block: the client sends Combat.Block(on), the
-- character attributes `Blocking` and `Guard` ("kind|seq": blockHit, guardBreak, hurt) tell every client. Every player
-- spawns holding Weapons.DEFAULT. Combat.Hit tells every client who was struck (sparks and sound), Combat.Cast
-- where a thrown thing flies. Also answers TrainingYard's Combat.enemyHit (an enemy striking a player).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local HIT_PLAYERS = false -- PvP off
local SLACK = 0.1 -- seconds of network jitter forgiven between clicks
local LIFT = 18 -- upward speed added to a finisher push
local SHOVE_TIME = 0.2 -- seconds a bare-hand hit keeps pushing its target
local ORB_STEP_MAX = 0.1 -- seconds; a long frame moves the orb in pieces

local Combat = {}

type ToolState = { combo: Weapons.State }
local tools: { [Tool]: ToolState } = setmetatable({}, { __mode = "k" }) :: any
local ready: { [Player]: { [string]: number } } = {} -- weapon -> os.clock() when its skill is ready again
local guards: { [Model]: Weapons.Guard } = setmetatable({}, { __mode = "k" }) :: any
local seqs: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- The weapon tool a character holds and its data, or nil.
local function held(character: Model): (Tool?, Weapons.Weapon?, string)
	local tool = character:FindFirstChildOfClass("Tool")
	local name = if tool then tool:GetAttribute("Weapon") else nil
	if not (tool and type(name) == "string" and Weapons.DATA[name]) then
		return nil, nil, ""
	end
	return tool, Weapons.DATA[name], name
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

-- One combo hit lands: the box in front of the root, or (Book) the closest target in the aim cone.
local function land(tool: Tool, character: Model, data: Weapons.Weapon, weapon: string, step: number)
	local root = rootOf(character)
	if tool.Parent ~= character or not root or not alive(character) then
		return -- unequipped or died mid-swing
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
					strike(
						character,
						target,
						data.damage[step],
						weapon,
						step,
						root.CFrame.LookVector,
						if finisher then data.push else nil
					)
				end
			end)
		end
		return
	end
	local size, z = Weapons.box(data, step)
	for _, target in hitBox(character, root.CFrame * CFrame.new(0, 0, -z), size) do
		strike(
			character,
			target,
			data.damage[step],
			weapon,
			step,
			root.CFrame.LookVector,
			if finisher then data.push else nil
		)
	end
end

local function swing(tool: Tool)
	local character = tool.Parent
	if
		not (character and character:IsA("Model"))
		or not Players:GetPlayerFromCharacter(character)
		or not alive(character)
	then
		return
	end
	local name = tool:GetAttribute("Weapon")
	local data = if type(name) == "string" then Weapons.DATA[name] else nil
	local state = tools[tool]
	if not (data and state and type(name) == "string") or heldBack(character) then
		return
	end
	local step = Weapons.next(state.combo, data, os.clock(), SLACK)
	if step then
		announce(character, name, step)
		task.delay(data.hitAt[step], land, tool, character, data, name, step)
	end
end

-- Skills --------------------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

-- Runs `fn` after `delay` only if the character still holds that tool and lives.
local function later(delay: number, tool: Tool, character: Model, fn: () -> ())
	task.delay(delay, function()
		if tool.Parent == character and alive(character) then
			fn()
		end
	end)
end

local SKILLS: { [string]: (Tool, Model, Weapons.Weapon, string, Vector3) -> () } = {}

-- Dash (sword, spear): the client moves itself; the server hits once along the path from where the dash began.
function SKILLS.dash(tool, character, data, weapon, aim)
	local skill = data.skill
	local dir = flat(aim)
	local root = rootOf(character) :: BasePart
	later(skill.windup, tool, character, function()
		local start = root.Position
		later(skill.active, tool, character, function()
			local length = (skill.distance or 10) + 3
			local frame = CFrame.lookAt(start, start + dir) * CFrame.new(0, 0, -length / 2 + 1.5)
			for _, target in hitBox(character, frame, Vector3.new(skill.width or 5, 6, length)) do
				strike(character, target, skill.damage, weapon, 0, dir, 25)
			end
		end)
	end)
end

-- Orb (staff): a slow ball of light, simulated here; it bursts on the first target or wall, or at its range.
function SKILLS.orb(tool, character, data, weapon, aim)
	local skill = data.skill
	local root = rootOf(character) :: BasePart
	later(skill.windup, tool, character, function()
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
function SKILLS.pages(tool, character, data, weapon, aim)
	local skill = data.skill
	local root = rootOf(character) :: BasePart
	local count, speed, range = skill.count or 6, skill.speed or 60, skill.distance or 40
	for i = 1, count do
		later(skill.windup + skill.active * (i - 1) / count, tool, character, function()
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
function SKILLS.slam(tool, character, data, weapon, aim)
	local skill = data.skill
	local root = rootOf(character) :: BasePart
	later(skill.windup, tool, character, function()
		local center = root.Position + flat(aim) * 4 + Vector3.new(0, -2.5, 0)
		Net.fireAll("Combat.Cast", character, "Slam", center, Vector3.zero)
		for _, target in Weapons.inRadius(character, center, skill.radius or 10, HIT_PLAYERS) do
			strike(character, target, skill.damage, weapon, 0, target:GetPivot().Position - center, 40)
		end
	end)
end

-- Lunge (bare hands): one heavy blow in the box in front.
function SKILLS.lunge(tool, character, data, weapon, _aim)
	local skill = data.skill
	local root = rootOf(character) :: BasePart
	local size, z = Weapons.box(data, 1)
	later(skill.windup, tool, character, function()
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
	local tool, data, name = held(character)
	if not (tool and data) or heldBack(character) then
		return
	end
	local now = os.clock()
	local state = tools[tool]
	if data.bare and state then
		if Weapons.busy(state.combo, data, now) > SLACK then
			return
		end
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
	if data.bare and state then
		Weapons.lock(state.combo, data, now)
	end
	announce(character, name, 0)
	run(tool, character, data, name, aim.Unit)
end

-- TrainingYard (and later enemies) call this when an enemy strikes a player character: applies the damage.
-- Returns (hit, unused, avoided): `avoided` is "Dodge" or "Parry" when the player escaped it (none yet).
function Combat.enemyHit(_enemy: Model, character: Model, damage: number): (boolean, nil, string?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or type(damage) ~= "number" or damage <= 0 then
		return false, nil, nil
	end
	local _, data = held(character)
	if data and data.bare then
		local guard = guardOf(character)
		local kind, share = Weapons.takeHit(guard, character:GetAttribute("Blocking") == true, os.clock())
		if kind == "guardBreak" then
			character:SetAttribute("Blocking", nil)
		end
		local seq = (seqs[character] or 0) + 1
		seqs[character] = seq
		character:SetAttribute("Guard", `{kind}|{seq}`)
		damage *= share
	end
	humanoid:TakeDamage(damage)
	return true, nil, nil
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
		and os.clock() >= guardOf(character).broken - SLACK
	character:SetAttribute("Blocking", if on and can then true else nil)
end

-- Puts the default weapon in the hands of a character that just spawned.
local function equipDefault(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local backpack = player:WaitForChild("Backpack", 10)
	local tool = backpack and backpack:WaitForChild(Weapons.DEFAULT, 10)
	if
		humanoid
		and humanoid:IsA("Humanoid")
		and tool
		and tool:IsA("Tool")
		and character.Parent
		and not character:FindFirstChildOfClass("Tool")
	then
		humanoid:EquipTool(tool)
	end
end

local function hook(child: Instance)
	if not child:IsA("Tool") or tools[child] or type(child:GetAttribute("Weapon")) ~= "string" then
		return
	end
	tools[child] = { combo = Weapons.newState() }
	child.Activated:Connect(function()
		swing(child)
	end)
end

local function watchCharacter(player: Player, character: Model)
	character.ChildAdded:Connect(hook)
	for _, child in character:GetChildren() do
		hook(child)
	end
	character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			character:SetAttribute("Blocking", nil)
		end
	end)
	task.spawn(equipDefault, player, character)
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
	Net.on("Combat.Block", {
		check = function(_player: Player, on: any): boolean
			return type(on) == "boolean"
		end,
		perSecond = 20,
	}, setBlocking)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			watchCharacter(player, character)
		end)
		if player.Character then
			watchCharacter(player, player.Character)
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

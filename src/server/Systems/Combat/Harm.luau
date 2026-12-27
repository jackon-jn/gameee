--!strict
-- The one door for damage from a fighter (weapon, ability, burn tick, monster): who may hurt whom, the player versus
-- player share, the filters other systems add (shields, wards), the guard (block and parry), then TakeDamage and the listeners.
-- Never requires Combat (Combat requires this). Fall and lava damage do not pass here.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pvp = require(ReplicatedStorage.Shared.Pvp)
local WeaponBlocks = require(ReplicatedStorage.Shared.WeaponBlocks)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local shove = require(script.Parent.Shove)

export type Kind = "weapon" | "ability" | "tick"
export type Filter = (attacker: Model?, target: Model, damage: number, kind: string) -> number
export type Listener = (attacker: Model?, target: Model, damage: number, kind: string) -> ()
export type SwingListener = (character: Model, ranged: boolean, step: number, at: number) -> ()

local Harm = {}

local filters: { Filter } = {}
local lasts: { Filter } = {}
local listeners: { Listener } = {}
local swingers: { SwingListener } = {}
local guards: { [Model]: Weapons.Guard } = setmetatable({}, { __mode = "k" }) :: any
local guardSeqs: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
-- Characters seen with a player: a burn still counts as a player's after its caster has respawned or left.
local people: { [Model]: true } = setmetatable({}, { __mode = "k" }) :: any

local function isPlayer(model: Model): boolean
	if Players:GetPlayerFromCharacter(model) then
		people[model] = true
	end
	return people[model] == true
end
Harm.isPlayer = isPlayer

-- Both are player characters and one stands in a safe zone.
local function sheltered(attacker: Model, target: Model): boolean
	return isPlayer(attacker)
		and isPlayer(target)
		and (Pvp.safe(attacker:GetPivot().Position) or Pvp.safe(target:GetPivot().Position))
end

local function living(target: Model): Humanoid?
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or target:FindFirstChildOfClass("ForceField") then
		return nil
	end
	return humanoid
end

-- The player or monster behind a summon.
function Harm.master(model: Model): Model
	local owner = model:FindFirstChild("Owner")
	return if owner and owner:IsA("ObjectValue") and owner.Value then owner.Value :: Model else model
end

local function sameSide(a: Model, b: Model): boolean
	local side = a:GetAttribute("Side")
	if side ~= nil and side == b:GetAttribute("Side") then
		return true
	end
	local pa, pb = Players:GetPlayerFromCharacter(a), Players:GetPlayerFromCharacter(b)
	if pa and pb then
		return (pa :: any).PartyId ~= "" and (pa :: any).PartyId == (pb :: any).PartyId
	end
	return CollectionService:HasTag(a, "Enemy") and CollectionService:HasTag(b, "Enemy")
end

-- Allies: yourself, your summons, players in your party (or with the same `Side` attribute), villagers tagged `Friend`.
function Harm.ally(a: Model, b: Model): boolean
	local ma, mb = Harm.master(a), Harm.master(b)
	return ma == mb
		or sameSide(ma, mb)
		or CollectionService:HasTag(mb, "Friend") and not CollectionService:HasTag(ma, "Enemy")
end

function Harm.can(attacker: Model, target: Model): boolean
	return living(target) ~= nil and not Harm.ally(attacker, target) and not sheltered(attacker, Harm.master(target))
end

-- The targets of a hit query (Weapons.inBox, inRadius) that `attacker` may hurt.
function Harm.only(attacker: Model, targets: { Model }): { Model }
	local list = {}
	for _, target in targets do
		if Harm.can(attacker, target) then
			table.insert(list, target)
		end
	end
	return list
end

-- The guard of a character (block, stun, guard break).
function Harm.guardOf(character: Model): Weapons.Guard
	local guard = guards[character]
	if not guard then
		guard = Weapons.newGuard()
		guards[character] = guard
	end
	return guard
end

-- Ends a character's block.
function Harm.lower(character: Model)
	if character:GetAttribute("Blocking") then
		character:SetAttribute("Blocking", nil)
		Weapons.lower(Harm.guardOf(character), os.clock())
	end
end

-- Throws the attacker back from a block or a parry.
local function repel(attacker: Model, target: Model, push: number)
	local root, mine = attacker:FindFirstChild("HumanoidRootPart"), target:FindFirstChild("HumanoidRootPart")
	if push > 0 and root and root:IsA("BasePart") and mine and mine:IsA("BasePart") and not root.Anchored then
		local away = (root.Position - mine.Position) * Vector3.new(1, 0, 1)
		if away.Magnitude > 1e-3 then
			shove(root, away.Unit * push)
		end
	end
end

-- A blow at a player: the share that gets through the block of what it fights with (Shared.WeaponBlocks; bare hands have
-- their own). `Guard` ("kind|seq") tells every client.
local function throughGuard(attacker: Model?, target: Model): number
	local _, weapon = Weapons.held(target)
	if not weapon then
		return 1
	end
	local block = WeaponBlocks.of(weapon)
	local kind, share = Weapons.takeHit(
		Harm.guardOf(target),
		target:GetAttribute("Blocking") == true and not target:GetAttribute("Stunned"),
		os.clock(),
		block
	)
	if kind == "guardBreak" then
		Harm.lower(target)
	end
	local seq = (guardSeqs[target] or 0) + 1
	guardSeqs[target] = seq
	target:SetAttribute("Guard", `{kind}|{seq}`)
	if attacker and block then
		repel(
			attacker,
			target,
			if kind == "parry" then WeaponBlocks.PARRY_PUSH elseif kind == "blockHit" then block.push else 0
		)
	end
	return share
end

-- Hurts `target` and returns the damage done (0 when it is dead, shielded or sheltered). `attacker` nil: nobody's.
function Harm.deal(attacker: Model?, target: Model, damage: number, kind: Kind): number
	local humanoid = living(target)
	if not humanoid or damage ~= damage or damage <= 0 then
		return 0
	end
	local person = isPlayer(target)
	if attacker and attacker ~= target and person and isPlayer(attacker) then
		if sheltered(attacker, target) then
			return 0
		end
		damage *= Pvp.SHARE
	end
	for _, filter in filters do
		damage = filter(attacker, target, damage, kind)
	end
	if damage <= 0 then
		return 0
	end
	if person and kind == "weapon" then
		damage *= throughGuard(attacker, target)
	end
	for _, filter in lasts do
		damage = filter(attacker, target, damage, kind)
	end
	if damage <= 0 then
		return 0
	end
	humanoid:TakeDamage(damage)
	for _, listener in listeners do
		task.spawn(listener, attacker, target, damage, kind)
	end
	return damage
end

-- Adds a rule that changes every damage dealt, run in the order added, before the guard. It must not yield.
function Harm.filter(fn: Filter)
	table.insert(filters, fn)
end

-- The same, but run after the guard: for rules about the blow that really lands ("this would kill").
function Harm.last(fn: Filter)
	table.insert(lasts, fn)
end

-- Calls `fn` after every damage dealt.
function Harm.onDealt(fn: Listener)
	table.insert(listeners, fn)
end

-- Calls `fn` for every swing or throw of a weapon, also one that meets nobody. `at`: seconds until its first blow.
function Harm.onSwing(fn: SwingListener)
	table.insert(swingers, fn)
end

-- Combat tells it here.
function Harm.swung(character: Model, ranged: boolean, step: number, at: number)
	for _, fn in swingers do
		task.spawn(fn, character, ranged, step, at)
	end
end

-- Calls `fn` when a weapon's shot ends: where it left, where it ended and whom it struck (often nobody).
type LandListener = (character: Model, from: Vector3, at: Vector3, targets: { Model }) -> ()
local landers: { LandListener } = {}
function Harm.onLand(fn: LandListener)
	table.insert(landers, fn)
end

-- Combat tells it here.
function Harm.landed(character: Model, from: Vector3, at: Vector3, targets: { Model })
	for _, fn in landers do
		task.spawn(fn, character, from, at, targets)
	end
end

return Harm

--!strict
-- Weapon data and the click-combo rule shared by Server.Systems.Combat (which owns every hit) and the client (which
-- plays the clips at once). One entry per weapon Tool (Tool attribute `Weapon`); specs in docs/anims/<weapon>.md.
-- Times in seconds, distances in studs. `box` is the hit box (width, height, depth) whose centre sits `z` studs in
-- front of the root; `boxes[step]` overrides it for one hit. `hitstop` and `shake` are per hit (client feel only).

export type Shot = { -- what one stroke of a ranged weapon throws (Shared.Shots)
	speed: number,
	range: number,
	radius: number, -- how far beside its line it still strikes
	size: number, -- of what is drawn
	blast: number?, -- where it ends it strikes everyone this near
}

export type Weapon = {
	bare: boolean?, -- bare hands: they can block, whole-body clips (Shared.FistClips)
	hits: number,
	gaps: { number },
	endLag: number,
	reset: number,
	hitAt: { number },
	damage: { number },
	box: { number },
	boxes: { [number]: { number } }?,
	push: number, -- finisher knockback speed
	summons: boolean?, -- its full blow raises a storm (Shared.WeaponPowers)
	finale: boolean?, -- the last hit waits until the weapon is full (Shared.WeaponPowers)
	nudge: number?, -- knockback speed of the hits before it
	pull: number?, -- speed at which those hits drag the target closer instead
	lunge: number?, -- studs a bare-hand finisher carries the body (weapons: `step` in Shared.WeaponAnims)
	hitstop: { number },
	shake: { number },
	strokes: { [number]: { number } }?, -- hits after hitAt[step] in the same step, each with damage[step]
	shots: { Shot }?, -- by step: its strokes throw these and the box is not used
}

local StyleMoves = require(script.Parent.StyleMoves)
local WeaponBlocks = require(script.Parent.WeaponBlocks)
local WeaponPowers = require(script.Parent.WeaponPowers)

local Weapons = {}

Weapons.DEFAULT = "Fists" -- how a character with no Tool in its hands fights

-- Attack speed is a stat of the fighter: the server sets the character's `AttackSpeed` (1 = the pace of the clips) and both
-- sides divide every time of a blow by it. Bare hands keep their own pace.
Weapons.SPEED = { min = 0.5, max = 2.5 }
function Weapons.speed(character: Instance, weapon: Weapon): number
	local speed = character:GetAttribute("AttackSpeed")
	if weapon.bare then
		return 1
	end
	local pace = if type(speed) == "number" and speed == speed then speed else 1
	local haste = character:GetAttribute("WeaponHaste") -- WeaponPowers `haste`, set by the server
	return math.clamp(pace * (if type(haste) == "number" then 1 + haste else 1), Weapons.SPEED.min, Weapons.SPEED.max)
end

-- The speed of one blow. A summon keeps its own seconds, so the `full` blow that raises it plays at the pace of its clip:
-- else the summon strikes long before or after the fighter does.
function Weapons.pace(weapon: Weapon, full: boolean?, speed: number): number
	return if full and weapon.summons then 1 else speed
end

-- What a character fights with: the weapon Tool it holds, or with empty hands the character itself and Weapons.DEFAULT.
-- Nothing while it holds any other Tool. The instance is the key its combo is kept under.
function Weapons.held(character: Instance): (Instance?, string?)
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then
		return character, Weapons.DEFAULT
	end
	local name = tool:GetAttribute("Weapon")
	if type(name) == "string" and Weapons.DATA[name] then
		return tool, name
	end
	return nil, nil
end

Weapons.DATA = {
	-- The bare-hand style (Arczi's pack, docs/anims/fists.md): two blows, then the heavy lunge that ends the combo.
	Fists = {
		bare = true,
		hits = 3,
		gaps = { 0.7, 0.7 },
		endLag = 1,
		reset = 1.5,
		hitAt = { 0.15, 0.15, 0.45 }, -- the lunge's fist reaches full length late
		damage = { 8, 8, 20 },
		box = { 5, 6, 5, 3.5 },
		push = 40,
		nudge = 15,
		lunge = 8,
		hitstop = { 0.04, 0.04, 0.07 },
		shake = { 0, 0, 0.3 },
	},
} :: { [string]: Weapon }

for id, data in StyleMoves.DATA do
	local weapon = data :: any
	weapon.summons = WeaponPowers.DATA[id] ~= nil and WeaponPowers.DATA[id].burst.storm ~= nil
	Weapons.DATA[id] = weapon
end

export type State = { step: number, at: number, full: boolean? }

function Weapons.newState(): State
	return { step = 0, at = -math.huge }
end

Weapons.EARLY = 0.25 -- seconds: a Tool's click this much too early strikes as soon as it may, on client and server alike
local LATE = 0.05 -- seconds: a click this little late counts as on time, so that client and server keep the same beat

-- When the next click is allowed.
local function due(state: State, weapon: Weapon, speed: number?): number
	local wait = if state.step >= weapon.hits then weapon.endLag else weapon.gaps[state.step] or 0
	return state.at + wait / Weapons.pace(weapon, state.full, speed or 1)
end

-- Seconds until the next click is allowed.
function Weapons.busy(state: State, weapon: Weapon, now: number, speed: number?): number
	return math.max(due(state, weapon, speed) - now, 0)
end

-- Every hit time of one step, first to last.
function Weapons.strokes(weapon: Weapon, step: number, speed: number?): { number }
	local times = { weapon.hitAt[step] }
	local extra = weapon.strokes and weapon.strokes[step]
	if extra then
		table.move(extra, 1, #extra, 2, times)
	end
	for i, at in times do
		times[i] = at / (speed or 1)
	end
	return times
end

-- The hit a click at `now` starts, or nil while the last one is still recovering. `slack` forgives network jitter
-- on the server. A pause longer than `reset`, or a click after the last hit, starts again at hit 1. A `full` weapon
-- (Shared.WeaponPowers) goes straight to its last hit; one with a `finale` never makes that hit before it is full.
function Weapons.next(state: State, weapon: Weapon, now: number, slack: number, full: boolean?, speed: number?): number?
	local since = now - state.at
	local late = now - due(state, weapon, speed)
	if late < -slack then
		return nil
	end
	state.full = full
	if full then
		state.step = weapon.hits
	elseif since > weapon.reset / (speed or 1) or state.step >= weapon.hits - (if weapon.finale then 1 else 0) then
		state.step = 1
	else
		state.step += 1
	end
	-- A blow counts from the moment it was due, not from its click: else an early click the server forgives brings it
	-- ahead of the client a little more each blow, until the two play different steps.
	state.at = if late <= LATE then now - late else now
	return state.step
end

-- Hit box for one hit: (width, height, depth, centre studs in front of the root).
function Weapons.box(weapon: Weapon, step: number): (Vector3, number)
	local b = if weapon.boxes and weapon.boxes[step] then weapon.boxes[step] else weapon.box
	return Vector3.new(b[1], b[2], b[3]), b[4]
end

-- Block. A blocked hit lets a part of the damage through and costs guard; at none left the guard breaks and the whole
-- hit lands. Guard comes back once no hit has been blocked for a while. A broken guard stops attacks and blocking
-- (`broken`). The numbers here are the bare hands'; a weapon's own come from Shared.WeaponBlocks, and a hit within
-- `perfect` seconds of raising it is parried. Struck with bare hands, attacks stop for a moment (`stun`).
Weapons.GUARD = { full = 100, cost = 25, regen = 15, wait = 1.2, through = 0.2, stun = 0.4, broken = 1.5 }
local AGAIN = 0.5 -- seconds a guard must be down before raising it can parry again: tapping the key is no defence

export type Guard = { left: number, at: number, stunned: number, broken: number, raised: number, lowered: number }

function Weapons.newGuard(): Guard
	local never = -math.huge
	return { left = Weapons.GUARD.full, at = never, stunned = never, broken = never, raised = never, lowered = never }
end

function Weapons.raise(guard: Guard, now: number)
	guard.raised = if now - guard.lowered >= AGAIN then now else -math.huge
end

function Weapons.lower(guard: Guard, now: number)
	guard.lowered = now
end

-- An enemy hit at `now`: what happens ("parry" | "blockHit" | "guardBreak" | "hurt") and the share of the damage that
-- lands. `block` is the weapon's (Shared.WeaponBlocks), nil = bare hands.
function Weapons.takeHit(guard: Guard, blocking: boolean, now: number, block: WeaponBlocks.Block?): (string, number)
	local g = Weapons.GUARD
	if not blocking or now < guard.broken then
		if not block then
			guard.stunned = math.max(guard.stunned, now + g.stun)
		end
		return "hurt", 1
	end
	if block and now - guard.raised <= block.perfect then
		return "parry", 0
	end
	local rested = math.max(now - guard.at - g.wait, 0)
	guard.left = math.min(guard.left + rested * g.regen, g.full) - (if block then block.cost else g.cost)
	guard.at = now
	if guard.left > 0 then
		return "blockHit", if block then block.through else g.through
	end
	guard.left = 0
	guard.stunned, guard.broken = now + g.broken, now + g.broken
	return "guardBreak", 1
end

-- Targets (Roblox only, not in lune specs) ------------------------------------------------------------------------------
-- A target is a Model with a living Humanoid and the `Enemy` tag, a townsperson (CivilianConfig.TAG: they feel the blow
-- but take no damage), or someone else's `Summon` (a wall or creature of an
-- ability, with an `Owner` value); players only when `players` is true: the server then asks Combat.Harm who may be
-- hurt (Shared.Pvp).

local function targetOf(attacker: Model, part: BasePart, players: boolean): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	while model and not model:FindFirstChildOfClass("Humanoid") do
		model = model:FindFirstAncestorOfClass("Model")
	end
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not (model and humanoid and humanoid.Health > 0) then
		return nil
	end
	local isPlayer = game:GetService("Players"):GetPlayerFromCharacter(model) ~= nil
	if isPlayer then
		return if players then model else nil
	end
	if model:HasTag("Summon") then
		local owner = model:FindFirstChild("Owner")
		return if owner and owner:IsA("ObjectValue") and owner.Value == attacker then nil else model
	end
	local civilian = require(script.Parent.CivilianConfig).TAG
	return if model:HasTag("Enemy") or model:HasTag(civilian) then model else nil
end

-- Every target with a part inside the box, once each, never `attacker` itself.
function Weapons.inBox(attacker: Model, frame: CFrame, size: Vector3, players: boolean): { Model }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { attacker }
	local found, seen = {}, {}
	for _, part in workspace:GetPartBoundsInBox(frame, size, params) do
		local model = targetOf(attacker, part, players)
		if model and not seen[model] then
			seen[model] = true
			table.insert(found, model)
		end
	end
	return found
end

-- Every target with a part within `radius` of `center`.
function Weapons.inRadius(attacker: Model, center: Vector3, radius: number, players: boolean): { Model }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { attacker }
	local found, seen = {}, {}
	for _, part in workspace:GetPartBoundsInRadius(center, radius, params) do
		local model = targetOf(attacker, part, players)
		if model and not seen[model] then
			seen[model] = true
			table.insert(found, model)
		end
	end
	return found
end

return Weapons

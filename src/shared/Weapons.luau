--!strict
-- Weapon data and the click-combo rule shared by Server.Systems.Combat (which owns every hit) and the client (which
-- plays the clips at once). One entry per weapon Tool (Tool attribute `Weapon`); specs in docs/anims/<weapon>.md.
-- Times in seconds, distances in studs. `box` is the hit box (width, height, depth) whose centre sits `z` studs in
-- front of the root; `boxes[step]` overrides it for one hit. `hitstop` and `shake` are per hit (client feel only).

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
	nudge: number?, -- knockback speed of the hits before it
	lunge: number?, -- studs a bare-hand finisher carries the body (weapons: `step` in Shared.WeaponAnims)
	hitstop: { number },
	shake: { number },
	ranged: { range: number, cone: number, speed: number }?, -- Book: auto-aimed pages, no box
	strokes: { [number]: { number } }?, -- hits after hitAt[step] in the same step, each with damage[step]
}

local StyleMoves = require(script.Parent.StyleMoves)

local Weapons = {}

Weapons.DEFAULT = "Fists" -- how a character with no Tool in its hands fights
Weapons.ORDER = { "Sword", "Staff", "Book", "Spear", "Greatsword", "Fists" }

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
	Sword = {
		hits = 5,
		gaps = { 0.55, 0.58, 0.4, 0.48 },
		endLag = 0.6,
		reset = 1.0,
		hitAt = { 0.11, 0.12, 0.09, 0.16, 0.27 },
		damage = { 12, 12, 12, 15, 27 },
		box = { 7, 6, 7, 4 },
		push = 45,
		hitstop = { 0.04, 0.04, 0.04, 0.05, 0.1 },
		shake = { 0, 0, 0, 0, 0.25 },
	},
	Staff = {
		hits = 4,
		gaps = { 0.5, 0.5, 0.5 },
		endLag = 0.7,
		reset = 1.1,
		hitAt = { 0.13, 0.14, 0.13, 0.22 },
		damage = { 11, 11, 13, 24 },
		box = { 8, 6, 8, 4.5 },
		boxes = { [4] = { 12, 6, 12, 1 } }, -- the light pulse reaches all round
		push = 30,
		hitstop = { 0.04, 0.04, 0.05, 0.09 },
		shake = { 0, 0, 0, 0.2 },
	},
	Book = {
		hits = 4,
		gaps = { 0.48, 0.48, 0.48 },
		endLag = 0.7,
		reset = 1.2,
		hitAt = { 0.14, 0.14, 0.14, 0.2 }, -- the page leaves the tome; damage lands when it arrives
		damage = { 9, 9, 9, 20 },
		box = { 4, 4, 4, 0 },
		push = 25,
		hitstop = { 0.03, 0.03, 0.03, 0.06 },
		shake = { 0, 0, 0, 0.15 },
		ranged = { range = 30, cone = 40, speed = 70 },
	},
	Spear = {
		hits = 4,
		gaps = { 0.5, 0.5, 0.55 },
		endLag = 0.65,
		reset = 1.0,
		hitAt = { 0.12, 0.12, 0.16, 0.2 },
		damage = { 12, 12, 14, 26 },
		box = { 4, 5, 10, 5.5 },
		boxes = { [3] = { 10, 5, 8, 4 } }, -- the sweep is wide, not long
		push = 50,
		hitstop = { 0.04, 0.04, 0.05, 0.09 },
		shake = { 0, 0, 0, 0.25 },
	},
	Greatsword = {
		hits = 4,
		gaps = { 0.8, 0.85, 0.9 },
		endLag = 1.0,
		reset = 1.4,
		hitAt = { 0.32, 0.32, 0.3, 0.48 },
		damage = { 22, 22, 24, 45 },
		box = { 9, 7, 8, 4.5 },
		push = 60,
		hitstop = { 0.08, 0.08, 0.09, 0.14 },
		shake = { 0.1, 0.1, 0.12, 0.4 },
	},
	-- The bare-hand style (Arczi's pack, docs/anims/fists.md): two blows, then the heavy
	-- lunge that ends the combo.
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
		hitstop = { 0.04, 0.04, 0.08 },
		shake = { 0, 0, 0.3 },
	},
} :: { [string]: Weapon }

for id, data in StyleMoves.DATA do
	Weapons.DATA[id] = data :: any
end

export type State = { step: number, at: number }

function Weapons.newState(): State
	return { step = 0, at = -math.huge }
end

-- Seconds until the next click is allowed.
function Weapons.busy(state: State, weapon: Weapon, now: number): number
	local wait = if state.step >= weapon.hits then weapon.endLag else weapon.gaps[state.step] or 0
	return math.max(state.at + wait - now, 0)
end

-- Every hit time of one step, first to last.
function Weapons.strokes(weapon: Weapon, step: number): { number }
	local times = { weapon.hitAt[step] }
	local extra = weapon.strokes and weapon.strokes[step]
	if extra then
		table.move(extra, 1, #extra, 2, times)
	end
	return times
end

-- The hit a click at `now` starts, or nil while the last one is still recovering. `slack` forgives network jitter
-- on the server. A pause longer than `reset`, or a click after the last hit, starts again at hit 1.
function Weapons.next(state: State, weapon: Weapon, now: number, slack: number): number?
	local since = now - state.at
	if Weapons.busy(state, weapon, now) > slack then
		return nil
	end
	if since > weapon.reset or state.step >= weapon.hits then
		state.step = 1
	else
		state.step += 1
	end
	state.at = now
	return state.step
end

-- Hit box for one hit: (width, height, depth, centre studs in front of the root).
function Weapons.box(weapon: Weapon, step: number): (Vector3, number)
	local b = if weapon.boxes and weapon.boxes[step] then weapon.boxes[step] else weapon.box
	return Vector3.new(b[1], b[2], b[3]), b[4]
end

-- Block (bare hands). A blocked hit lets a fifth of the damage through and costs guard; at none left the guard breaks and
-- the whole hit lands. Guard comes back once no hit has been blocked for a while. Being struck stops attacks for a
-- moment (`stun`); a broken guard stops attacks and blocking (`broken`).
Weapons.GUARD = { full = 100, cost = 25, regen = 15, wait = 1.2, through = 0.2, stun = 0.4, broken = 1.5 }

export type Guard = { left: number, at: number, stunned: number, broken: number }

function Weapons.newGuard(): Guard
	return { left = Weapons.GUARD.full, at = -math.huge, stunned = -math.huge, broken = -math.huge }
end

-- A hit at `now`: what happens ("blockHit" | "guardBreak" | "hurt") and the share of the damage that lands.
function Weapons.takeHit(guard: Guard, blocking: boolean, now: number): (string, number)
	local g = Weapons.GUARD
	if not blocking or now < guard.broken then
		guard.stunned = math.max(guard.stunned, now + g.stun)
		return "hurt", 1
	end
	local rested = math.max(now - guard.at - g.wait, 0)
	guard.left = math.min(guard.left + rested * g.regen, g.full) - g.cost
	guard.at = now
	if guard.left > 0 then
		return "blockHit", g.through
	end
	guard.left = 0
	guard.stunned, guard.broken = now + g.broken, now + g.broken
	return "guardBreak", 1
end

-- Targets (Roblox only, not in lune specs) ------------------------------------------------------------------------------
-- A target is a Model with a living Humanoid and the `Enemy` tag, or someone else's `Summon` (a wall or creature of an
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
	return if model:HasTag("Enemy") then model else nil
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

-- The closest target within `range` and `cone` degrees of `direction` (flat), for auto-aimed bolts and pages. `can`
-- leaves out targets that may not be hurt.
function Weapons.aimed(
	attacker: Model,
	origin: Vector3,
	direction: Vector3,
	range: number,
	cone: number,
	players: boolean,
	can: ((Model) -> boolean)?
): Model?
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	flat = flat.Unit
	local best, bestDistance = nil, math.huge
	for _, model in Weapons.inRadius(attacker, origin, range, players) do
		local pivot = model:GetPivot().Position
		local offset = Vector3.new(pivot.X - origin.X, 0, pivot.Z - origin.Z)
		local distance = offset.Magnitude
		local angle = if distance < 1e-3 then 0 else math.deg(math.acos(math.clamp(offset.Unit:Dot(flat), -1, 1)))
		if angle <= cone and distance < bestDistance and (not can or can(model)) then
			best, bestDistance = model, distance
		end
	end
	return best
end

return Weapons

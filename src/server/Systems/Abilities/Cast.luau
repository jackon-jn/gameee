--!strict
-- The toolkit every ability is written with. An ability is a function that gets one Cast `c` and calls these methods.
-- Each method does the rules on the server and tells clients to draw it: `look` names the picture (default: the
-- method's own name), so an ability always has something to see.
-- Methods that take time (dash, wait) yield. When the caster dies, waiting stops for good.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)
local Harm = require(script.Parent.Parent.Combat.Harm)
local Pvp = require(ReplicatedStorage.Shared.Pvp)
local Status = require(script.Parent.Status)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local World = require(script.Parent.World)

export type Thing = World.Thing

-- What a hit does besides damage. `push`: studs a second away from `from` (a number) or exactly this way (a vector).
export type Hit = {
	layers: number?, -- of the ability's own type (default 1, 0 = none)
	push: (number | Vector3)?,
	lift: number?, -- studs a second upward
	slow: number?, -- share of speed kept, for slowTime (default 1.5 s)
	slowTime: number?,
	root: number?,
	stun: number?,
	hidden: boolean?, -- counts as a hit from hiding (Shadow: +50 %)
	pierce: boolean?, -- ignores guards and shields
	look: string?, -- picture on the target (default "hit"); "" = none. For shapes: the shape's own picture
}
export type Area =
	Hit
	& { at: Vector3?, radius: number, damage: number?, side: string?, each: ((target: Model) -> ())? }
export type Cone =
	Hit
	& { range: number, angle: number?, damage: number?, dir: Vector3?, each: ((target: Model) -> ())? }
export type Line = Hit & {
	from: Vector3?,
	to: Vector3,
	width: number?,
	damage: number?,
	each: ((target: Model) -> ())?,
}
export type Shot = {
	id: number,
	caster: Model,
	at: Vector3,
	velocity: Vector3,
	alive: boolean,
	damage: number,
	hits: number, -- bodies hit so far
	bounced: number, -- walls and mirrors so far
	home: Model?,
	seen: { [any]: boolean },
	cast: any,
}
export type ShotSpec = Hit & {
	from: Vector3?,
	dir: Vector3?, -- default: at the aim point
	speed: number?, -- 80
	range: number?, -- 90
	radius: number?, -- 1.2
	gravity: number?, -- 0; 60 = a lob
	damage: number?,
	through: number?, -- bodies it passes through before it ends
	bounces: number?, -- off walls and floor
	home: (Model | boolean)?, -- turns after this target (true: the one aimed at)
	turn: number?, -- how hard it homes (default 5)
	size: number?, -- for the picture
	onHit: ((target: Model, shot: Shot) -> ())?,
	onEnd: ((at: Vector3, shot: Shot, target: Model?) -> ())?, -- wall, last body or end of range
}
export type ZoneSpec = Hit & {
	at: Vector3?,
	host: (Model | Thing)?, -- moves with this body or thing
	radius: number,
	time: number,
	tag: string?, -- "zone"; "fuel" burns, "plant", "ink", "mirror" ... (see World.Thing)
	every: number?, -- seconds between ticks (0.5)
	damage: number?, -- to every enemy inside, each tick
	heal: number?, -- to every ally inside, each tick
	onTick: ((target: Model, zone: Thing) -> ())?, -- enemies
	onAlly: ((target: Model, zone: Thing) -> ())?,
	onEnter: ((target: Model, zone: Thing) -> ())?,
	onLeave: ((target: Model, zone: Thing) -> ())?,
	onBeat: ((zone: Thing) -> ())?, -- once each tick, whoever is inside
	onShot: ((shot: Shot, zone: Thing) -> ())?,
	onEnd: ((zone: Thing) -> ())?,
	to: Vector3?, -- a long zone: a line from `at` to `to`, `radius` wide to each side
	height: number?, -- 8
}
export type TrapSpec = Hit & {
	at: Vector3?,
	radius: number?, -- 5
	arm: number?, -- 0.6 s before it works
	time: number?, -- 20
	damage: number?,
	tag: string?,
	host: (Model | Thing)?,
	onTrigger: ((target: Model, trap: Thing) -> ())?,
}
export type WallSpec = {
	at: Vector3?, -- middle of its foot
	dir: Vector3?, -- the way it faces
	length: number?, -- 12
	height: number?, -- 8
	thick: number?, -- 1.5
	time: number?, -- 6
	health: number?, -- 80
	solid: boolean?, -- true
	tag: string?, -- "wall"
	look: string?,
	onShot: ((shot: Shot, wall: Thing) -> ())?,
	onBreak: ((wall: Thing) -> ())?, -- broken by force, not by time
	onEnd: ((wall: Thing) -> ())?,
}
export type DashSpec = Hit & {
	dir: Vector3?, -- default: toward the aim point, flat
	distance: number?, -- 18
	time: number?, -- 0.22
	up: number?, -- studs a second upward at the start (a leap)
	ghost: boolean?, -- nothing can touch you on the way
	radius: number?, -- 4
	damage: number?, -- to everyone you pass
	stopOnHit: boolean?,
	onHit: ((target: Model) -> ())?,
}
export type GuardSpec = {
	time: number,
	target: Model?, -- default: yourself
	melee: boolean?, -- true
	ranged: boolean?, -- true
	front: boolean?, -- only what comes from in front
	keep: number?, -- share of the damage that still gets through (0)
	pool: number?, -- breaks after soaking this much
	reflect: boolean?, -- shots turn around
	once: boolean?, -- ends with the first blow it catches (a counter)
	onBlock: ((attacker: Model?, damage: number, ranged: boolean) -> ())?,
	onEnd: ((broken: boolean, soaked: number) -> ())?,
	look: string?,
}
export type Guard = { spec: GuardSpec, target: Model, soaked: number, alive: boolean, stop: (broken: boolean?) -> () }
export type BuffSpec = {
	time: number,
	target: Model?,
	speed: number?, -- 1.2 = 20 % faster
	power: number?, -- damage dealt, 1.2 = 20 % more
	armour: number?, -- damage taken, 0.8 = 20 % less
	jump: number?, -- 1.5 = half as high again
	every: number?, -- 0.5
	onHit: ((target: Model, damage: number, kind: string) -> ())?, -- after each blow you land ("weapon" or "ability")
	onHurt: ((attacker: Model?, damage: number) -> ())?,
	lethal: (() -> ())?, -- runs instead of the blow that would have ended this body; that blow does nothing
	onTick: (() -> ())?,
	onEnd: (() -> ())?,
	look: string?,
}
export type Buff = { name: string, spec: BuffSpec, target: Model, ends: number, alive: boolean, stop: () -> () }
export type MinionSpec = {
	at: Vector3?,
	time: number, -- seconds it stays
	health: number?, -- 30
	proof: string?, -- a type that cannot hurt it, like "Fire"
	speed: number?, -- 14 studs a second; 0 = stands
	fly: number?, -- height above the ground
	size: number?, -- 3
	act: ((minion: Thing, target: Model?) -> ())?, -- every `every` seconds; target: nearest enemy within `sight`
	every: number?, -- 1
	sight: number?, -- 40
	goal: string?, -- "enemy" walks to enemies, "caster" keeps near you (default), "stay"
	tag: string?, -- "minion"
	look: string?,
	onEnd: ((minion: Thing) -> ())?,
}
export type LinkSpec = {
	a: Model | Thing | Vector3,
	b: Model | Thing | Vector3,
	time: number,
	length: number?, -- snaps when longer (40)
	every: number?, -- 0.5
	onTick: (() -> ())?,
	onEnd: ((snapped: boolean) -> ())?,
	look: string?,
}

type Fields = {
	caster: Model,
	player: Player?,
	root: BasePart,
	kind: string,
	name: string,
	id: number,
	aim: Vector3, -- the point aimed at; follows the mouse while channelling
	charge: number, -- 0..1 (1 for abilities without a charge)
	power: number, -- every damage of this cast is multiplied by it
	slot: number,
	held: boolean, -- the key is still down
	how: string?, -- "throw" or "lob", for an ability that was in hand
	weapon: string, -- what the caster held when it started (see Shared.Abilities.Casting)
	mem: { [string]: any }, -- kept between casts, for each caster and type
}

local Cast = {}
Cast.__index = Cast

export type Cast = typeof(setmetatable({} :: Fields, Cast))

-- True while a shot lands: its blast counts as ranged too, so what stops the shot stops the blast.
local landing = false
-- What the damage being dealt right now is; read by guards.
local context: { ranged: boolean, pierce: boolean, from: Vector3? }? = nil
local guards: { [Model]: { Guard } } = {}
local buffs: { [Model]: { Buff } } = {}
local memory: { [Model]: { [string]: { [string]: any } } } = setmetatable({}, { __mode = "k" }) :: any

-- Runs a guard's or buff's answer. While a body is answering, a blow that comes back does not make it answer again:
-- two counters facing each other would otherwise strike each other without end.
local answering: { [Model]: boolean } = {}
local function answer(owner: Model, fn: any, ...: any)
	if answering[owner] then
		return
	end
	answering[owner] = true
	task.spawn(fn, ...)
	answering[owner] = nil
end

Cast.onRecast = nil :: ((c: any, time: number, fn: (c: any) -> ()) -> ())?
Cast.onSooner = nil :: ((player: Player, kind: string, seconds: number) -> ())? -- every cooldown of a type gets shorter
Cast.onFan = nil :: ((player: Player, kind: string, seconds: number) -> ())? -- the weapon burns at full strength
Cast.onCooldown = nil :: ((c: any, seconds: number) -> ())?
Cast.onMana = nil :: ((player: Player, amount: number) -> ())?
Cast.onCount = nil :: ((c: any, text: string?) -> ())?
-- Damage multipliers and extras of a type: rule(c, target, damage, hit) -> damage. Types may set their own.
Cast.rules = {} :: { [string]: (c: any, target: Model, damage: number, hit: Hit) -> number }

-- A type's own meter: casting[kind](c) runs before each of its abilities, ticking[kind](c) four times a second for each
-- player who has one equipped (rings of Flow, Footing, the beat). Keep state in c.mem, show it with c:count.
Cast.casting = {} :: { [string]: (c: any) -> () }
Cast.ticking = {} :: { [string]: (c: any) -> () }

function Cast.new(caster: Model, name: string, aim: Vector3): Cast
	local ability = Abilities.BY_NAME[name]
	local kind = if ability then ability.type else name
	local all = memory[caster]
	if not all then
		all = {}
		memory[caster] = all
		if not Players:GetPlayerFromCharacter(caster) then -- players are forgotten when their character goes
			caster.Destroying:Once(function()
				Cast.forget(caster)
			end)
		end
	end
	all[kind] = all[kind] or {}
	return setmetatable(
		{
			caster = caster,
			player = Players:GetPlayerFromCharacter(caster),
			root = World.root(caster) :: BasePart,
			kind = kind,
			name = name,
			id = World.id(),
			aim = aim,
			charge = 1,
			power = 1,
			slot = 0,
			held = false,
			weapon = select(2, Weapons.held(caster)) or Weapons.DEFAULT,
			mem = all[kind],
		} :: Fields,
		Cast
	)
end

-- The same caster and power as another ability name (reactions, copied casts).
function Cast.like(c: Cast, name: string): Cast
	local other = Cast.new(c.caster, name, c.aim)
	other.power = c.power
	return other
end

-- Time and place --------------------------------------------------------------------------------------------------------

function Cast.alive(c: Cast): boolean
	return World.living(c.caster) ~= nil and c.root.Parent ~= nil
end

-- Waits; if the caster is gone by then, the ability simply never goes on.
function Cast.wait(c: Cast, seconds: number)
	task.wait(seconds)
	if not c:alive() then
		coroutine.yield()
	end
end

function Cast.after(c: Cast, seconds: number, fn: () -> ())
	task.delay(seconds, function()
		if c:alive() then
			fn()
		end
	end)
end

-- Runs `fn(i)` now and every `seconds`, `times` times; fn returning false ends it. Does not yield.
function Cast.every(c: Cast, seconds: number, times: number, fn: (i: number) -> any)
	task.spawn(function()
		for i = 1, times do
			if not c:alive() or fn(i) == false then
				return
			end
			task.wait(seconds)
		end
	end)
end

-- From your chest to the aim point.
function Cast.dir(c: Cast): Vector3
	local move = c.aim - c.root.Position
	return if move.Magnitude > 0.5 then move.Unit else c.root.CFrame.LookVector
end

-- The same along the ground.
function Cast.flat(c: Cast): Vector3
	local move = (c.aim - c.root.Position) * Vector3.new(1, 0, 1)
	local look = c.root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return if move.Magnitude > 1 then move.Unit elseif look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
end

-- Where the ability gathers on the weapon in hand; a step back when that is inside a wall.
function Cast.hand(c: Cast): Vector3
	local from = c.root.Position
	return World.short(from, c.root.CFrame:PointToWorldSpace(Casting.style(c.weapon).offset) - from)
end

-- A point `ahead` studs in front (to the right: `side`), on the ground.
function Cast.front(c: Cast, ahead: number, side: number?): Vector3
	local dir = c:flat()
	return World.floor(c.root.Position + dir * ahead + dir:Cross(Vector3.yAxis) * (side or 0))
end

-- The aim point on the ground, at most `range` studs away.
function Cast.spot(c: Cast, range: number?): Vector3
	local move = (c.aim - c.root.Position) * Vector3.new(1, 0, 1)
	local far = math.min(move.Magnitude, range or 45)
	local at = c.root.Position + (if move.Magnitude > 0.1 then move.Unit else Vector3.zero) * far
	return World.floor(Vector3.new(at.X, math.max(c.aim.Y, c.root.Position.Y), at.Z), 6)
end

function Cast.floor(_c: Cast, at: Vector3): Vector3
	return World.floor(at)
end

-- True while your feet are on the ground.
function Cast.grounded(c: Cast): boolean
	local humanoid = World.living(c.caster)
	return humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
end

-- Who -------------------------------------------------------------------------------------------------------------------

function Cast.enemies(c: Cast, at: Vector3, radius: number): { Model }
	return World.around(c.caster, at, radius)
end

-- Allies within the radius, you included.
function Cast.allies(c: Cast, at: Vector3, radius: number): { Model }
	return World.around(c.caster, at, radius, "ally")
end

local function aimed(c: Cast, range: number, side: string): Model?
	local best, score = nil, 0.35 -- widest angle off the line, in radians, that still counts
	local dir = c:dir()
	for _, model in World.around(c.caster, c.root.Position, range, side) do
		local root = World.root(model) :: BasePart
		if model ~= c.caster and (side ~= "enemy" or not model:GetAttribute("Hidden")) then
			local move = root.Position - c.root.Position
			local off = if move.Magnitude < 5 then 0.3 else math.acos(math.clamp(move.Unit:Dot(dir), -1, 1))
			if (c.aim - root.Position).Magnitude < 6 then
				off = math.min(off, 0.05)
			end
			-- Thrown into the air above the aim: the pointer is often still on the ground below, so only the direction counts.
			local flat, ahead = move * Vector3.new(1, 0, 1), dir * Vector3.new(1, 0, 1)
			if move.Y > 4 and move.Y < 16 and flat.Magnitude > 0.5 and ahead.Magnitude > 0.1 then
				off = math.min(off, math.acos(math.clamp(flat.Unit:Dot(ahead.Unit), -1, 1)))
			end
			if off < score and (side ~= "enemy" or World.sees(c.root.Position, model, 1.5)) then
				best, score = model, off
			end
		end
	end
	return best
end

-- The enemy you aim at (nil: nobody near the line).
function Cast.target(c: Cast, range: number?): Model?
	return aimed(c, range or 60, "enemy")
end

-- The ally you aim at, or yourself.
function Cast.friend(c: Cast, range: number?): Model
	return aimed(c, range or 50, "ally") or c.caster
end

-- Where a body is, or was last seen when it is gone.
local lastAt: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
function Cast.at(c: Cast, model: Model): Vector3
	local root = World.root(model)
	if root then
		lastAt[model] = root.Position
	end
	return lastAt[model] or c.root.Position
end

-- True when `target` can not see you coming: you are behind it or hidden.
function Cast.unseen(c: Cast, target: Model, from: Vector3?): boolean
	local root = World.root(target)
	if not root then
		return false
	end
	local move = (from or c.root.Position) - root.Position
	return c.caster:GetAttribute("Hidden") == true
		or move.Magnitude > 0.1 and root.CFrame.LookVector:Dot(move.Unit) < -0.2
end

-- Drawing -----------------------------------------------------------------------------------------------------------------

-- Draws `look` on every client. `data` may hold numbers, vectors, instances: at, to, radius, time, target ...
function Cast.tell(c: Cast, look: string, data: { [string]: any }?)
	if look == "" then -- asked for nothing to see
		return
	end
	World.tell(c.caster, c.name, look, c.id, data or {})
end

-- Bodies: hits, pushes, healing -------------------------------------------------------------------------------------------

-- How far this body flies compared to others: light when Adrift or Soaked, heavy with Footing.
local function weight(target: Model): number
	return (1 + 0.15 * Status.layers(target, "Wind") + 0.08 * Status.layers(target, "Water"))
		* (1 - 0.08 * Status.layers(target, "Earth"))
		* (target:GetAttribute("Braced") and 0.4 or 1)
end

-- Moves a body: `velocity` studs a second for `time` seconds (default 0.18).
function Cast.push(_c: Cast, target: Model, velocity: Vector3, time: number?)
	local root = World.root(target)
	if not root or root.Anchored then
		return
	end
	local person = Players:GetPlayerFromCharacter(target) ~= nil
	local move = velocity * weight(target)
	local most = if person then 70 else 110
	if move.Magnitude > most then
		move = move.Unit * most
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local force = Instance.new("LinearVelocity")
	force.Attachment0 = attachment
	force.Name = "AbilityPush"
	force.VectorVelocity = move
	force.MaxForce = math.huge
	force.Parent = root
	task.delay(time or 0.18, function()
		force:Destroy()
		attachment:Destroy()
	end)
end

local UP = Vector3.yAxis
local BODY_ROOM = 4 -- studs a pulled body stays away from the caster

-- Draws a body toward a point; it stops about there.
function Cast.pull(c: Cast, target: Model, to: Vector3, speed: number?, time: number?)
	local at, mine = c:at(target), c:at(c.caster)
	local flat = Vector3.new(1, 0, 1)
	if target ~= c.caster and ((to - mine) * flat).Magnitude < BODY_ROOM then -- two bodies in one spot throw each other away
		local out = (at - mine) * flat
		if out.Magnitude <= BODY_ROOM then
			return
		end
		to = Vector3.new(mine.X, to.Y, mine.Z) + out.Unit * BODY_ROOM
	end
	local move = to - at
	local pace = math.min(speed or 45, move.Magnitude / (time or 0.25))
	if move.Magnitude > 2 then
		c:push(target, move.Unit * pace + Vector3.new(0, 4, 0), time or 0.25)
	end
end

local function guardOf(target: Model, ranged: boolean, from: Vector3?): Guard?
	for _, guard in guards[target] or ({} :: { Guard }) do
		local spec = guard.spec
		if if ranged then spec.ranged ~= false else spec.melee ~= false then
			local root = World.root(target)
			if spec.front and root and from then
				local move = (from - root.Position) * Vector3.new(1, 0, 1)
				if move.Magnitude > 0.1 and root.CFrame.LookVector:Dot(move.Unit) < 0 then
					continue
				end
			end
			return guard
		end
	end
	return nil
end

-- Breaks the shields and stances of a body. True when there was one.
function Cast.breakGuard(_c: Cast, target: Model): boolean
	local any = false
	for _, guard in table.clone(guards[target] or {} :: { Guard }) do
		any = true
		guard.stop(true)
	end
	return any
end

-- Hurts one body and leaves this type's status on it. Returns the damage done (0: it was blocked or is not an enemy).
function Cast.hit(c: Cast, target: Model, damage: number, hit: Hit?, from: Vector3?, ranged: boolean?): number
	local spec: Hit = hit or {}
	if not World.hostile(c.caster, target) or World.clearing == c.caster or target:GetAttribute("Proof") == c.kind then
		return 0
	end
	local origin = from or c.root.Position
	local amount = damage * c.power
	if spec.hidden then
		amount *= 1.5 + 0.1 * Status.layers(target, "Shadow")
	end
	local rule = Cast.rules[c.kind]
	if rule then
		amount = rule(c, target, amount, spec)
	end
	local outer = context
	context = { ranged = ranged == true or landing, pierce = spec.pierce == true, from = origin }
	local ok, done = pcall(Harm.deal :: any, World.master(c.caster), target, math.max(amount, 0.01), "ability")
	context = outer
	if not ok then
		warn(`[Abilities] {c.name}: {done}`)
		return 0
	end
	if done <= 0 then
		return 0
	end
	if spec.look ~= "" then
		c:tell(spec.look or "hit", { base = "hit", target = target, from = origin, damage = done })
	end
	local layers = spec.layers or 1
	if layers > 0 then
		Status.add(target, c.kind, c.caster, layers)
	end
	local push, lift = spec.push, spec.lift
	if push or lift then
		local way = Vector3.zero
		if typeof(push) == "Vector3" then
			way = push
		elseif type(push) == "number" then
			local move = (c:at(target) - origin) * Vector3.new(1, 0, 1)
			way = (if move.Magnitude > 0.1 then move.Unit else c:flat()) * push
		end
		c:push(target, way + Vector3.new(0, lift or 0, 0))
	end
	if spec.slow then
		Status.speed(target, c.name, spec.slow, spec.slowTime or 1.5, c.caster)
	end
	if spec.root then
		Status.root(target, spec.root)
	end
	if spec.stun then
		Status.stun(target, spec.stun)
	end
	return done
end

function Cast.layers(c: Cast, target: Model, kind: string?): number
	return Status.layers(target, kind or c.kind)
end

function Cast.add(c: Cast, target: Model, n: number?, kind: string?): number
	return Status.add(target, kind or c.kind, c.caster, n)
end

function Cast.take(c: Cast, target: Model, n: number?, kind: string?): number
	return Status.take(target, kind or c.kind, n)
end

function Cast.cleanse(_c: Cast, target: Model)
	Status.cleanse(target)
end

function Cast.slow(c: Cast, target: Model, share: number, time: number)
	Status.speed(target, c.name, share, time, c.caster)
end

function Cast.rooted(_c: Cast, target: Model, time: number): boolean
	return Status.root(target, time)
end

function Cast.stun(_c: Cast, target: Model, time: number): boolean
	return Status.stun(target, time)
end

-- Remembers something about a body for a while ("dry": no mana comes back, "dear": casts cost double, or your own word).
function Cast.mark(_c: Cast, target: Model, name: string, time: number)
	Status.mark(target, name, time)
end

function Cast.marked(_c: Cast, target: Model, name: string): boolean
	return Status.has(target, name)
end

function Cast.silence(_c: Cast, target: Model, time: number)
	Status.silence(target, time)
end

function Cast.unsilence(_c: Cast, target: Model)
	Status.unsilence(target)
end

-- For `time` seconds pushes move this body far less. Call it again to go on; the longest one counts.
local braced: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
function Cast.brace(_c: Cast, target: Model, time: number)
	braced[target] = math.max(braced[target] or 0, os.clock() + time)
	target:SetAttribute("Braced", true)
	task.delay(time + 0.02, function()
		if (braced[target] or 0) <= os.clock() then
			braced[target] = nil
			target:SetAttribute("Braced", nil)
		end
	end)
end

function Cast.hide(c: Cast, time: number, target: Model?)
	Status.hide(target or c.caster, time)
end

function Cast.reveal(_c: Cast, target: Model)
	Status.reveal(target)
end

function Cast.heal(c: Cast, target: Model, amount: number, look: string?): number
	local humanoid = World.living(target)
	if not humanoid then
		return 0
	end
	local before = humanoid.Health
	humanoid.Health = math.min(humanoid.MaxHealth, before + amount)
	local done = humanoid.Health - before
	if look ~= "" and done > 0.5 then
		c:tell(look or "heal", { base = "heal", target = target, amount = done })
	end
	return done
end

-- Heals bit by bit over `time` seconds.
function Cast.mend(c: Cast, target: Model, amount: number, time: number)
	local steps = math.max(1, math.floor(time / 0.5))
	c:tell("mend", { target = target, time = time })
	c:every(time / steps, steps, function()
		c:heal(target, amount / steps, "")
		return nil
	end)
end

-- Pays with your own health, never the last point. Returns what was paid.
function Cast.pay(c: Cast, amount: number): number
	local humanoid = World.living(c.caster)
	if not humanoid then
		return 0
	end
	local paid = math.clamp(humanoid.Health - 1, 0, amount)
	humanoid.Health -= paid
	return paid
end

function Cast.mana(c: Cast, amount: number, target: Model?)
	local player = Players:GetPlayerFromCharacter(target or c.caster)
	if player and Cast.onMana then
		Cast.onMana(player, amount)
	end
end

-- Shapes ------------------------------------------------------------------------------------------------------------------

-- Everyone within a circle whom no wall hides from its middle. Returns who was hit.
function Cast.burst(c: Cast, spec: Area): { Model }
	local at = spec.at or c.root.Position
	c:tell(spec.look or "burst", { base = "burst", at = at, radius = spec.radius })
	local list = {}
	for _, target in World.around(c.caster, at, spec.radius, spec.side) do
		if (spec.side or "enemy") == "enemy" and not World.sees(at, target) then
			continue
		end
		local hit = table.clone(spec :: any)
		hit.look = nil
		if not spec.damage or c:hit(target, spec.damage, hit, at) > 0 then
			table.insert(list, target)
			if spec.each then
				spec.each(target)
			end
		end
	end
	return list
end

-- Everyone in front: `angle` is the whole width in degrees (90).
function Cast.cone(c: Cast, spec: Cone): { Model }
	local dir = ((spec.dir or c:flat()) * Vector3.new(1, 0, 1)).Unit
	local from = c.root.Position
	c:tell(spec.look or "cone", { base = "cone", at = from, dir = dir, radius = spec.range, angle = spec.angle or 90 })
	local list = {}
	local least = math.cos(math.rad((spec.angle or 90) / 2))
	for _, target in World.around(c.caster, from, spec.range) do
		local move = (c:at(target) - from) * Vector3.new(1, 0, 1)
		if (move.Magnitude < 3 or move.Unit:Dot(dir) >= least) and World.sees(from, target, 1.5) then
			local hit = table.clone(spec :: any)
			hit.look = nil
			if not spec.damage or c:hit(target, spec.damage, hit, from) > 0 then
				table.insert(list, target)
				if spec.each then
					spec.each(target)
				end
			end
		end
	end
	return list
end

local MAX_SHOTS = 60 -- flying at once, for one caster

local function near(a: Vector3, b: Vector3, p: Vector3): Vector3
	local ab = b - a
	local k = if ab.Magnitude > 0.01 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
	return a + ab * k
end

-- Everyone along a straight line (a beam, a wave). Stops at walls. Returns who was hit, nearest first.
function Cast.line(c: Cast, spec: Line): { Model }
	local from = spec.from or c.root.Position
	local wall = World.ray(from, spec.to - from)
	local to = if wall then wall.Position else spec.to
	local width = spec.width or 2
	c:tell(spec.look or "line", { base = "line", from = from, to = to, radius = width })
	local list = {}
	for _, target in World.around(c.caster, (from + to) / 2, (to - from).Magnitude / 2 + width) do
		if World.gap(target, near(from, to, c:at(target))) <= width then
			local hit = table.clone(spec :: any)
			hit.look = nil
			if not spec.damage or c:hit(target, spec.damage, hit, from, true) > 0 then
				table.insert(list, target)
				if spec.each then
					spec.each(target)
				end
			end
		end
	end
	return list
end

-- Shots -------------------------------------------------------------------------------------------------------------------

local TURNS = 3 -- times one shot can be reflected before it just hits
local shots: { { shot: Shot, spec: ShotSpec, left: number, turns: number } } = {}

local function endShot(entry: any, target: Model?)
	local shot, spec = entry.shot :: Shot, entry.spec :: ShotSpec
	if not shot.alive then
		return
	end
	shot.alive = false
	shot.cast:tell("shotEnd", { at = shot.at, shot = shot.id, target = target, of = spec.look })
	if spec.onEnd then
		local outer = landing
		landing = true
		task.spawn(spec.onEnd, shot.at, shot, target)
		landing = outer
	end
end

-- Throws something. It hits enemies on its way; `onEnd` runs where it stops.
function Cast.shot(c: Cast, spec: ShotSpec): Shot
	local from = spec.from or (c.root.Position + Vector3.new(0, 0.8, 0) + c:dir() * 2)
	local dir = (spec.dir or (c.aim - from))
	dir = if dir.Magnitude > 0.1 then dir.Unit else c:dir()
	local home = if spec.home == true then c:target(spec.range or 90) elseif spec.home then spec.home :: Model else nil
	local shot: Shot = {
		id = World.id(),
		caster = c.caster,
		at = from,
		velocity = dir * (spec.speed or 80),
		alive = true,
		damage = spec.damage or 0,
		hits = 0,
		bounced = 0,
		home = home,
		seen = {},
		cast = c,
	}
	local own = 0
	for i = #shots, 1, -1 do
		if shots[i].shot.caster == c.caster then
			own += 1
			if own >= MAX_SHOTS then
				shots[i].left = 0 -- the oldest one makes room
				break
			end
		end
	end
	table.insert(shots, { shot = shot, spec = spec, left = (spec.range or 90) / (spec.speed or 80), turns = 0 })
	c:tell(spec.look or "shot", {
		base = "shot",
		shot = shot.id,
		at = from,
		velocity = shot.velocity,
		gravity = spec.gravity or 0,
		time = (spec.range or 90) / (spec.speed or 80),
		radius = spec.radius or 1.2,
		size = spec.size or 1,
		target = home,
		turn = spec.turn or 5,
	})
	return shot
end

-- Sends a flying shot another way (a mirror, a gust, a parry). `owner`: whose shot it is from now on.
function Cast.turn(_c: Cast, shot: Shot, velocity: Vector3, owner: Model?)
	shot.velocity = velocity
	shot.bounced += 1
	if owner then
		shot.caster = owner
		shot.home = nil
		shot.seen = {}
		local cast = Cast.new(owner, shot.cast.name, shot.at + velocity)
		cast.power = shot.cast.power
		shot.cast = cast
	end
	shot.cast:tell("turn", { shot = shot.id, at = shot.at, velocity = velocity, target = shot.home })
end

local function stepShot(entry: { shot: Shot, spec: ShotSpec, left: number, turns: number }, dt: number)
	local shot, spec = entry.shot, entry.spec
	local c = shot.cast :: Cast
	entry.left -= dt
	if entry.left <= 0 or not c.root.Parent then
		return endShot(entry)
	end
	if shot.home and World.living(shot.home) then
		local want = c:at(shot.home) - shot.at
		if want.Magnitude > 0.5 then
			local speed = shot.velocity.Magnitude
			local way = shot.velocity.Unit:Lerp(want.Unit, math.min(1, dt * (spec.turn or 5)))
			shot.velocity = (if way.Magnitude > 0.01 then way.Unit else want.Unit) * speed
		end
	end
	shot.velocity -= Vector3.new(0, (spec.gravity or 0) * dt, 0)
	local move = shot.velocity * dt
	local radius = spec.radius or 1.2
	for _, thing in table.clone(World.things) do
		if thing.alive and thing.onShot and not shot.seen[thing] then
			local a, b = thing.at, (thing.data.to or thing.at) :: Vector3
			local spot = near(a, b, shot.at + move)
			if (spot - shot.at - move).Magnitude <= thing.radius + radius + move.Magnitude / 2 then
				shot.seen[thing] = true
				thing.onShot(shot, thing)
				if not shot.alive then -- swallowed: it stops without its burst
					shot.cast:tell("shotEnd", { at = shot.at, shot = shot.id })
					return
				end
				move = shot.velocity * dt
			end
		end
	end
	c = shot.cast :: Cast -- something on the way may have turned it to a new owner
	local wall = World.ray(shot.at, move + move.Unit * radius * 0.5)
	local stop = if wall then wall.Position + wall.Normal * 0.3 else shot.at + move -- in front of it, so a burst is not inside
	for _, target in World.around(shot.caster, (shot.at + stop) / 2, move.Magnitude / 2 + radius) do
		if not shot.seen[target] and World.gap(target, near(shot.at, stop, c:at(target))) <= radius then
			shot.seen[target] = true
			local guard = guardOf(target, true, shot.at)
			if guard and guard.spec.reflect and not spec.pierce and entry.turns < TURNS then
				entry.turns += 1
				local back = c:at(c.caster) - shot.at
				guard.soaked += shot.damage
				Cast.turn(
					c,
					shot,
					(if back.Magnitude > 1 then back.Unit else -move.Unit) * shot.velocity.Magnitude,
					target
				)
				entry.left = math.max(entry.left, 1)
				if guard.spec.onBlock then
					answer(target, guard.spec.onBlock, c.caster, shot.damage, true)
				end
				if guard.spec.once then
					task.defer(guard.stop)
				elseif guard.spec.pool and guard.soaked >= guard.spec.pool - 0.01 then
					task.defer(guard.stop, true)
				end
				return
			end
			shot.at = near(shot.at, stop, c:at(target))
			local before = shot.damage <= 0
			local hit = table.clone(spec :: any)
			hit.look = nil
			local landed = before or c:hit(target, shot.damage, hit, shot.at - move, true) > 0
			shot.hits += 1
			if landed and spec.onHit then
				task.spawn(spec.onHit, target, shot)
			end
			if shot.hits > (spec.through or 0) or not landed then
				return endShot(entry, target)
			end
		end
	end
	if not shot.alive then
		return endShot(entry)
	end
	shot.at = stop
	if wall then
		if shot.bounced < (spec.bounces or 0) then
			local n = wall.Normal
			shot.at += n * 0.3
			Cast.turn(c, shot, shot.velocity - 2 * shot.velocity:Dot(n) * n)
			return
		end
		return endShot(entry)
	end
end

-- Several shots at once or one after another: count, spread (degrees between), gap (seconds between).
function Cast.volley(
	c: Cast,
	count: number,
	spread: number,
	gap: number,
	spec: ShotSpec,
	each: ((i: number, spec: ShotSpec) -> ())?
)
	local function throw(i: number)
		local one = table.clone(spec :: any) :: ShotSpec
		local dir = one.dir or c:dir()
		one.dir = CFrame.fromAxisAngle(Vector3.yAxis, math.rad((i - (count + 1) / 2) * spread)):VectorToWorldSpace(dir)
		if each then
			each(i, one)
		end
		c:shot(one)
		return nil
	end
	if gap > 0 then
		c:every(gap, count, throw)
	else
		for i = 1, count do
			throw(i)
		end
	end
end

-- Places ------------------------------------------------------------------------------------------------------------------

local function placeOf(where: any): Vector3?
	if typeof(where) == "Vector3" then
		return where
	elseif typeof(where) == "Instance" then
		local root = World.root(where :: any)
		return root and root.Position
	elseif type(where) == "table" then
		return if where.alive then where.at else nil
	end
	return nil
end

-- A place that works for a while: burning ground, mist, a circle, an aura (`host`). Does not yield.
function Cast.zone(c: Cast, spec: ZoneSpec): Thing
	local at = spec.at or placeOf(spec.host) or c:spot()
	local every = spec.every or 0.5
	local zone = World.add(c.caster, c.kind, c.name, spec.tag or "zone", at, spec.radius, spec.time)
	zone.onShot = spec.onShot :: any
	zone.host = if typeof(spec.host) == "Instance" then spec.host :: any else nil
	zone.data.to = spec.to
	if spec.onEnd then
		table.insert(zone.onStop, spec.onEnd)
	end
	c:tell(spec.look or "zone", {
		base = "zone",
		thing = zone.id,
		at = at,
		to = spec.to,
		radius = spec.radius,
		time = spec.time,
		target = zone.host,
		host = if type(spec.host) == "table" then (spec.host :: any).id else nil,
		tag = zone.tag,
	})
	local inside: { [Model]: boolean } = {}
	local hit: any = table.clone(spec :: any)
	hit.look = hit.look and "hit"
	local height = spec.height or 8
	local function within(target: Model): boolean
		local p = c:at(target)
		local spot = if spec.to then near(zone.at, spec.to, p) else zone.at
		return math.abs(p.Y - spot.Y) <= height and World.gap(target, Vector3.new(spot.X, p.Y, spot.Z)) <= zone.radius
	end
	task.spawn(function()
		while zone.alive do
			if zone.ends <= os.clock() or not c.root.Parent then
				World.stop(zone)
				break
			end
			if spec.host then
				local now = placeOf(spec.host)
				if not now then
					World.stop(zone)
					break
				end
				zone.at = now
			end
			local reach = zone.radius + (if spec.to then (spec.to - zone.at).Magnitude else 0)
			local present = {}
			for _, target in World.around(c.caster, zone.at, reach + height) do
				if within(target) then
					present[target] = true
					if not inside[target] and spec.onEnter then
						task.spawn(spec.onEnter, target, zone)
					end
					if spec.damage then
						c:hit(target, spec.damage, hit, zone.at)
					end
					if spec.onTick then
						task.spawn(spec.onTick, target, zone)
					end
				end
			end
			for target in inside do
				if not present[target] and spec.onLeave then
					task.spawn(spec.onLeave, target, zone)
				end
			end
			inside = present
			if spec.heal or spec.onAlly then
				for _, target in c:allies(zone.at, reach + height) do
					if within(target) then
						if spec.heal then
							c:heal(target, spec.heal, "")
						end
						if spec.onAlly then
							task.spawn(spec.onAlly, target, zone)
						end
					end
				end
			end
			if spec.onBeat then
				task.spawn(spec.onBeat, zone)
			end
			task.wait(every)
		end
		for target in inside do
			if spec.onLeave then
				task.spawn(spec.onLeave, target, zone)
			end
		end
	end)
	return zone
end

-- Waits for the first enemy to come near, then goes off once.
function Cast.trap(c: Cast, spec: TrapSpec): Thing
	local at = spec.at or c:spot()
	local radius = spec.radius or 5
	local trap = World.add(c.caster, c.kind, c.name, spec.tag or "trap", at, radius, spec.time or 20)
	trap.host = if typeof(spec.host) == "Instance" then spec.host :: any else nil
	c:tell(spec.look or "trap", {
		base = "trap",
		thing = trap.id,
		at = at,
		radius = radius,
		time = spec.time or 20,
		arm = spec.arm or 0.6,
		target = trap.host,
	})
	task.spawn(function()
		task.wait(spec.arm or 0.6)
		while trap.alive do
			if trap.ends <= os.clock() or not c.root.Parent then
				World.stop(trap)
				break
			end
			trap.at = placeOf(spec.host) or trap.at
			local caught = {}
			for _, body in c:enemies(trap.at, radius) do
				if World.sees(trap.at, body) then
					table.insert(caught, body)
				end
			end
			local target = caught[1]
			if target then
				World.stop(trap, "go")
				local hit = table.clone(spec :: any)
				hit.look = nil
				if spec.damage then
					for _, other in caught do
						c:hit(other, spec.damage, hit, trap.at)
					end
				end
				if spec.onTrigger then
					task.spawn(spec.onTrigger, target, trap)
				end
				break
			end
			task.wait(0.1)
		end
	end)
	return trap
end

-- A body in the world that can be hit: walls and summons.
local function body(c: Cast, thing: Thing, size: Vector3, frame: CFrame, health: number, solid: boolean): Model
	local model = Instance.new("Model")
	model.Name = c.name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = size
	root.CFrame = frame
	root.Anchored = true
	root.CanCollide = solid
	root.CastShadow = false
	root.Transparency = 1
	root.Parent = model
	local humanoid = Instance.new("Humanoid")
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.MaxHealth = health
	humanoid.Health = health
	humanoid.Parent = model
	local owner = Instance.new("ObjectValue")
	owner.Name = "Owner"
	owner.Value = c.caster
	owner.Parent = model
	model:SetAttribute("Solid", solid or nil)
	model:SetAttribute("Thing", thing.id)
	model.PrimaryPart = root
	model.Parent = World.folder
	model:AddTag("Summon")
	thing.model = model
	return model
end

-- A wall that can be broken. Shots and feet stop at it when it is solid (players' walls in a safe zone never are).
function Cast.wall(c: Cast, spec: WallSpec): Thing
	local at = spec.at or c:spot(30)
	local dir = ((spec.dir or c:flat()) * Vector3.new(1, 0, 1)).Unit
	local length, height, thick = spec.length or 12, spec.height or 8, spec.thick or 1.5
	local health = spec.health or 80
	local wall = World.add(c.caster, c.kind, c.name, spec.tag or "wall", at, length / 2, spec.time or 6)
	wall.onShot = spec.onShot :: any
	wall.data.dir = dir
	wall.data.size = Vector3.new(length, height, thick)
	local frame = CFrame.lookAlong(at + Vector3.new(0, height / 2, 0), dir)
	local side = dir:Cross(Vector3.yAxis) * (length / 2)
	local solid = spec.solid ~= false
		and not (c.player and (Pvp.safe(at) or Pvp.safe(at + side) or Pvp.safe(at - side)))
	local model = body(c, wall, Vector3.new(length, height, thick), frame, health, solid)
	if spec.onEnd then
		table.insert(wall.onStop, spec.onEnd)
	end
	c:tell(spec.look or "wall", {
		base = "wall",
		thing = wall.id,
		at = at,
		dir = dir,
		size = wall.data.size,
		time = spec.time or 6,
		radius = length / 2,
		part = model.PrimaryPart,
	})
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.HealthChanged:Connect(function(now)
		if now <= 0 and wall.alive then
			World.stop(wall, "break")
			if spec.onBreak then
				spec.onBreak(wall)
			end
		end
	end)
	task.delay(spec.time or 6, World.stop, wall)
	return wall
end

-- A helper: hound, clone, totem, drone. The picture is drawn by clients around `part`.
function Cast.minion(c: Cast, spec: MinionSpec): Thing
	local size, fly = spec.size or 3, spec.fly or 0
	local at = World.floor(spec.at or c:front(4))
	local minion = World.add(c.caster, c.kind, c.name, spec.tag or "minion", at, size, spec.time)
	local up = Vector3.new(0, size / 2 + fly, 0)
	local frame = CFrame.lookAlong(at + up, c:flat())
	local model = body(c, minion, Vector3.one * size, frame, spec.health or 30, false)
	model:SetAttribute("Proof", spec.proof)
	local root = model.PrimaryPart :: BasePart
	if spec.onEnd then
		table.insert(minion.onStop, spec.onEnd)
	end
	c:tell(
		spec.look or "minion",
		{ base = "minion", thing = minion.id, at = at, time = spec.time, radius = size, part = root }
	)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.HealthChanged:Connect(function(now)
		if now <= 0 then
			World.stop(minion, "break")
		end
	end)
	local speed, sight = spec.speed or 14, spec.sight or 40
	task.spawn(function()
		local due = os.clock() + 0.3
		while minion.alive do
			if minion.ends <= os.clock() or not c.root.Parent then
				World.stop(minion)
				break
			end
			local target = c:enemies(root.Position, sight)[1]
			local goal = minion.data.goal :: Vector3? -- an ability may send it somewhere itself
			if not goal and spec.goal == "enemy" and target then
				goal = c:at(target)
			elseif not goal and spec.goal ~= "stay" then
				goal = (c.root.CFrame * CFrame.new(3.5, 0, 3)).Position
			end
			if goal and speed > 0 then
				local move = (goal - root.Position) * Vector3.new(1, 0, 1)
				local near_ = if minion.data.goal then 0.5 elseif spec.goal == "enemy" then size / 2 + 2.5 else 1
				if move.Magnitude > near_ then
					local next_ = root.Position + move.Unit * math.min(speed * 0.1, move.Magnitude)
					local floor = World.floor(next_)
					root.CFrame = CFrame.lookAlong(floor + up, move.Unit)
				elseif target and spec.goal == "enemy" then
					local look = (c:at(target) - root.Position) * Vector3.new(1, 0, 1)
					if look.Magnitude > 0.1 then
						root.CFrame = CFrame.lookAlong(root.Position, look.Unit)
					end
				end
			end
			minion.at = root.Position
			if spec.act and os.clock() >= due then
				due = os.clock() + (spec.every or 1)
				task.spawn(spec.act, minion, target)
			end
			task.wait(0.1)
		end
	end)
	return minion
end

-- A visible tie between two ends (bodies, things or points). Ends when either is gone or it gets too long.
function Cast.link(c: Cast, spec: LinkSpec): Thing
	local a0 = placeOf(spec.a) or c.root.Position
	local link = World.add(c.caster, c.kind, c.name, "link", a0, 1, spec.time)
	local function name(where: any): any
		return if type(where) == "table" then where.id else where
	end
	link.data.a, link.data.b = spec.a, spec.b
	c:tell(
		spec.look or "link",
		{ base = "link", thing = link.id, a = name(spec.a), b = name(spec.b), time = spec.time, at = a0 }
	)
	task.spawn(function()
		local snapped = false
		while link.alive and link.ends > os.clock() and c.root.Parent do
			local a, b = placeOf(link.data.a), placeOf(link.data.b)
			if not (a and b) or (a - b).Magnitude > (spec.length or 40) then
				snapped = true
				break
			end
			link.at = (a + b) / 2
			link.data.to = b
			if spec.onTick then
				task.spawn(spec.onTick)
			end
			task.wait(spec.every or 0.5)
		end
		World.stop(link, if snapped then "break" else nil)
		if spec.onEnd then
			spec.onEnd(snapped)
		end
	end)
	return link
end

function Cast.stop(_c: Cast, thing: Thing, look: string?)
	World.stop(thing, look)
end

-- Things on the field with this tag, nearest first: c:find("fuel", at, 20). `mine`: only your own.
function Cast.find(c: Cast, tag: string?, at: Vector3?, radius: number?, mine: boolean?): { Thing }
	return World.find(tag, at, radius, if mine then c.caster else nil)
end

-- Moving yourself ---------------------------------------------------------------------------------------------------------

-- High up, a short look to choose a place, then straight down onto it (Shared.Abilities.Casting has the numbers). A
-- player's own client moves the body: it finds the force by name. The server clamps the place to `reach` studs from the
-- start, and decides when it is over. Yields. Returns the landing and the studs fallen; nil when a stun ended it.
local GRACE = 0.5 -- seconds a player's body may arrive late
type Dive = { cast: Cast, origin: Vector3, reach: number, goal: Vector3? }
local dives: { [Model]: Dive } = {}

local function ray(from: Vector3, move: Vector3): (Vector3?, Vector3?)
	local hit = World.ray(from, move)
	if hit then
		return hit.Position, hit.Normal
	end
	return nil, nil
end

-- The place is chosen: down.
local function plunge(dive: Dive, aim: Vector3)
	local at = dive.cast.root.Position
	local goal = Casting.divePlace(at, dive.origin, aim, dive.reach, ray)
	dive.goal = goal
	dive.cast:tell("ignite", { at = goal, time = Casting.diveTime(at, goal) })
end

function Cast.dive(c: Cast, reach: number): (Vector3?, number)
	if dives[c.caster] then
		return nil, 0
	end
	local origin = c.root.Position
	local roof = World.ray(origin, UP * (Casting.HEIGHT + 4))
	local height = if roof then math.max(3, roof.Distance - 4) else Casting.HEIGHT
	reach = if height < Casting.LOW then math.min(reach, Casting.LEAP) else reach
	local dive: Dive = { cast = c, origin = origin, reach = reach, goal = nil }
	dives[c.caster] = dive
	c.caster:SetAttribute("Diving", true) -- no fall damage from it
	c:tell("dive", { at = origin, height = height, time = Casting.RISE + Casting.HOVER + 1.5 })
	local attachment = Instance.new("Attachment")
	attachment.Parent = c.root
	local force = Instance.new("LinearVelocity")
	force.Name = Casting.FORCE
	force.Attachment0 = attachment
	force.MaxForce = math.huge
	force.VectorVelocity = Casting.riseSpeed(0, height)
	force:SetAttribute("Height", height)
	force:SetAttribute("Reach", reach)
	force:SetAttribute("Origin", origin)
	force.Parent = c.root
	local age, top, ending, speed = 0, origin.Y, math.huge, 0
	local landed: Vector3? = nil
	while c:alive() and not c.caster:GetAttribute("Stunned") and force.Parent do
		local dt = task.wait()
		age += dt
		local at = c.root.Position
		top = math.max(top, math.min(at.Y, origin.Y + height))
		if not dive.goal and age > Casting.RISE + (if c.player then Casting.HOVER + GRACE else 0.35) then
			plunge(dive, c.aim)
		end
		local goal = dive.goal
		if goal and age >= Casting.RISE then
			local stand = goal + UP * Casting.STAND
			if ending == math.huge then
				local time = Casting.diveTime(at, stand)
				ending = age + time + (if c.player then GRACE else 0.1)
				speed = (stand - at).Magnitude / time
			end
			if not c.player then
				force.VectorVelocity = Casting.diveStep(stand - at, speed, dt)
			end
			if (at - stand).Magnitude < math.max(8, speed * 0.06) then -- a player's body is seen a moment late
				landed = goal
				break
			elseif age > ending then -- something stood in the way
				local ground = World.ray(at, UP * -400)
				landed = if ground then ground.Position else at
				break
			end
		elseif not c.player then
			force.VectorVelocity = Casting.riseSpeed(age, height)
		end
	end
	force:Destroy()
	attachment:Destroy()
	dives[c.caster] = nil
	local caster = c.caster
	task.delay(if landed then 0.6 else 3, function()
		if not dives[caster] then
			caster:SetAttribute("Diving", nil)
		end
	end)
	if not c:alive() then
		coroutine.yield()
	end
	if landed then -- a body far outside its circle does no damage out there
		local over = Casting.diveOver(origin, landed, reach + 6)
		landed = Vector3.new(over.X, landed.Y, over.Z)
	end
	c:tell("diveEnd", { at = landed or c.root.Position })
	return landed, if landed then math.max(0, top - landed.Y) else 0
end

-- The diver chose a place. False when there is no dive to steer.
function Cast.ignite(caster: Model, aim: Vector3): boolean
	local dive = dives[caster]
	if not dive then
		return false
	end
	if not dive.goal then
		plunge(dive, aim)
	end
	return true
end

-- Moves you fast in a straight line and waits until you are there. Returns everyone you passed.
function Cast.dash(c: Cast, spec: DashSpec): { Model }
	local dir = (spec.dir or c:flat()).Unit
	local distance, time = spec.distance or 18, spec.time or 0.22
	local wall = World.ray(c.root.Position, dir * (distance + 1.5))
	if wall then
		distance = math.max(0, (wall.Position - c.root.Position).Magnitude - 1.5)
	end
	c:tell(spec.look or "dash", { base = "dash", at = c.root.Position, dir = dir, time = time, radius = distance })
	local ghost = if spec.ghost then c:guard({ time = time + 0.05, look = "" }) else nil
	local attachment = Instance.new("Attachment")
	attachment.Parent = c.root
	local up = spec.up or 0
	local start = c.root.Position
	local force: Constraint
	if up == 0 then
		-- A push with an end point: the player's own machine moves the body and hears late that the dash is over.
		-- With a plain speed it flew on for up to 12 studs.
		local pull = Instance.new("AlignPosition")
		pull.Mode = Enum.PositionAlignmentMode.OneAttachment
		pull.Position = start + dir * distance
		pull.MaxForce = math.huge
		pull.MaxVelocity = distance / time
		pull.Responsiveness = 200
		force = pull
	else
		local push = Instance.new("LinearVelocity")
		push.MaxForce = math.huge
		push.VectorVelocity = dir * (distance / time) + Vector3.new(0, up, 0)
		force = push
	end
	force.Attachment0 = attachment
	force.Parent = c.root
	local hits, seen = {}, {}
	local t = 0
	while t < time and c:alive() and not c.caster:GetAttribute("Stunned") do
		if spec.damage or spec.onHit then
			local reached = c:enemies(c.root.Position, spec.radius or 4)
			-- The server sees a player's body late, so it also looks where the dash should be by now.
			local due = start + dir * distance * math.min(1, t / time + 0.2)
			for _, target in c:enemies(due, spec.radius or 4) do
				table.insert(reached, target)
			end
			for _, target in reached do
				if not seen[target] and World.sees(c.root.Position, target, 1) then
					seen[target] = true
					local hit = table.clone(spec :: any)
					hit.look = nil
					if not spec.damage or c:hit(target, spec.damage, hit) > 0 then
						table.insert(hits, target)
						if spec.onHit then
							task.spawn(spec.onHit, target) -- an error in it must not leave the push on
						end
					end
				end
			end
		end
		if spec.stopOnHit and #hits > 0 then
			break
		end
		t += task.wait()
		if force:IsA("LinearVelocity") and force.Parent then
			force.VectorVelocity = dir * (distance / time) + Vector3.new(0, up * (1 - 2 * t / time), 0)
		end
	end
	-- The server sees a player's body late. What follows a full dash must happen where it ended, so wait for it to arrive.
	local late = 0
	while t >= time and late < 0.15 and c:alive() and (c.root.Position - start):Dot(dir) < distance - 2 do
		late += task.wait()
	end
	force:Destroy()
	attachment:Destroy()
	if ghost then
		ghost.stop()
	end
	if not c:alive() then
		coroutine.yield()
	end
	if up == 0 then
		c.root.AssemblyLinearVelocity = dir * 16 -- keeps a running speed, so the next move flows on
	end
	return hits
end

-- Puts you somewhere at once (never through a wall). Returns where you ended.
function Cast.blink(c: Cast, to: Vector3, look: string?): Vector3
	local from = c.root.Position
	local goal = World.floor(to, 5) + Vector3.new(0, 3, 0)
	local wall = World.ray(from, goal - from)
	if wall then
		goal = wall.Position - (goal - from).Unit * 2
	end
	c:tell(look or "blink", { base = "blink", from = from, at = goal })
	local flat = c.root.CFrame.LookVector * Vector3.new(1, 0, 1)
	c.caster:PivotTo(CFrame.lookAlong(goal, if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis))
	return goal
end

function Cast.face(c: Cast, at: Vector3)
	local move = (at - c.root.Position) * Vector3.new(1, 0, 1)
	if move.Magnitude > 0.1 then
		c.caster:PivotTo(CFrame.lookAlong(c.root.Position, move.Unit))
	end
end

-- Guards and buffs --------------------------------------------------------------------------------------------------------

local function drop(list: { any }, item: any)
	local i = table.find(list, item)
	if i then
		table.remove(list, i)
	end
end

-- Takes blows for a while: a counter (`once`), a shield (`pool`), a parry (`reflect`), a hard skin (`keep`).
function Cast.guard(c: Cast, spec: GuardSpec): Guard
	local target = spec.target or c.caster
	local list = guards[target] or {}
	guards[target] = list
	local guard: Guard
	local id = World.id()
	guard = {
		spec = spec,
		target = target,
		soaked = 0,
		alive = true,
		stop = function(broken: boolean?)
			if not guard.alive then
				return
			end
			guard.alive = false
			drop(list, guard)
			if #list == 0 and guards[target] == list then
				guards[target] = nil
			end
			if spec.look ~= "" then
				World.tell(c.caster, c.name, "end", id, { target = target, how = if broken then "break" else nil })
			end
			if spec.onEnd then
				task.spawn(spec.onEnd, broken == true, guard.soaked)
			end
		end,
	}
	table.insert(list, guard)
	if spec.look ~= "" then
		c:tell(
			spec.look or "guard",
			{ base = "guard", thing = id, target = target, time = spec.time, pool = spec.pool, once = spec.once }
		)
	end
	task.delay(spec.time, function()
		guard.stop()
	end)
	return guard
end

-- Changes a body for a while: speed, power, armour, something each blow or each beat.
function Cast.buff(c: Cast, spec: BuffSpec): Buff
	local target = spec.target or c.caster
	local list: { Buff } = buffs[target] or {}
	buffs[target] = list
	local buff: Buff
	local id = World.id()
	buff = {
		name = c.name,
		spec = spec,
		target = target,
		ends = os.clock() + spec.time,
		alive = true,
		stop = function()
			if not buff.alive then
				return
			end
			buff.alive = false
			drop(list, buff)
			if #list == 0 and buffs[target] == list then
				buffs[target] = nil
			end
			if spec.jump then
				Status.jump(target, `buff{id}`, 1, 0)
			end
			if spec.speed then
				local more: boolean = false
				for _, other in list do
					more = more or other.name == c.name and other.spec.speed ~= nil
				end
				if not more then
					Status.unspeed(target, c.name)
				end
			end
			if spec.look ~= "" then
				World.tell(c.caster, c.name, "end", id, { target = target })
			end
			if spec.onEnd then
				task.spawn(spec.onEnd)
			end
		end,
	}
	table.insert(list, buff)
	if spec.jump then
		Status.jump(target, `buff{id}`, spec.jump, spec.time)
	end
	if spec.look ~= "" then
		c:tell(spec.look or "buff", { base = "buff", thing = id, target = target, time = spec.time })
	end
	if spec.speed then
		Status.speed(target, c.name, spec.speed, spec.time, c.caster)
	end
	task.spawn(function()
		while buff.alive and buff.ends > os.clock() and World.living(target) do
			if spec.onTick then
				task.spawn(spec.onTick)
			end
			task.wait(math.min(spec.every or 0.5, math.max(0.03, buff.ends - os.clock())))
		end
		buff.stop()
	end)
	return buff
end

-- Casting again -----------------------------------------------------------------------------------------------------------

-- For `time` seconds pressing the same key runs `fn` (free of charge) instead of casting anew. `fn` gets a fresh cast
-- with the new aim point. Used: the cooldown starts then. Not used: it has been running since the first cast.
function Cast.recast(c: Cast, time: number, fn: (again: Cast) -> ())
	if Cast.onRecast then
		Cast.onRecast(c, time, fn :: any)
	end
end

-- Changes this ability's cooldown for this one time (seconds from now).
function Cast.cooldown(c: Cast, seconds: number)
	if Cast.onCooldown then
		Cast.onCooldown(c, seconds)
	end
end

-- A small text on the key: charges, rings of Flow, stored blows. nil clears it.
function Cast.count(c: Cast, text: string?)
	if Cast.onCount then
		Cast.onCount(c, text)
	end
end

-- Forgets a character that is gone.
function Cast.forget(caster: Model)
	guards[caster] = nil
	buffs[caster] = nil
	memory[caster] = nil
	World.clear(caster)
end

function Cast.start()
	Harm.filter(function(attacker, target, damage, kind)
		if kind == "tick" then
			return damage
		end
		local now = context
		for _, buff in (attacker and buffs[attacker]) or ({} :: { Buff }) do
			damage *= buff.spec.power or 1
		end
		for _, buff in buffs[target] or ({} :: { Buff }) do
			damage *= buff.spec.armour or 1
		end
		if now and now.pierce then
			return damage
		end
		local root = attacker and World.root(attacker)
		local from = if now then now.from elseif root then root.Position else nil
		local ranged = if now
			then now.ranged
			else from ~= nil
				and World.root(target) ~= nil
				and (from - (World.root(target) :: BasePart).Position).Magnitude > 16
		local guard = guardOf(target, ranged, from)
		if not guard then
			return damage
		end
		local spec = guard.spec
		local soak = damage * (1 - (spec.keep or 0))
		if spec.pool then
			soak = math.min(soak, spec.pool - guard.soaked)
		end
		guard.soaked += soak
		if spec.look ~= "" then
			World.tell(target, "Guard", "blocked", 0, { target = target, from = from })
		end
		if spec.onBlock then
			answer(target, spec.onBlock, attacker, damage, ranged)
		end
		if spec.once then
			task.defer(guard.stop)
		elseif spec.pool and guard.soaked >= spec.pool - 0.01 then
			task.defer(guard.stop, true)
		end
		return damage - soak
	end)
	Harm.last(function(_, target, damage)
		local humanoid = World.living(target)
		if humanoid and damage >= humanoid.Health then
			for _, buff in table.clone(buffs[target] or {} :: { Buff }) do
				if buff.spec.lethal then
					task.spawn(buff.spec.lethal)
					return 0
				end
			end
		end
		return damage
	end)
	Harm.onDealt(function(attacker, target, damage, kind)
		if kind == "tick" then
			return
		end
		for _, buff in table.clone((attacker and buffs[attacker]) or {} :: { Buff }) do
			if buff.spec.onHit then
				task.spawn(buff.spec.onHit, target, damage, kind)
			end
		end
		for _, buff in table.clone(buffs[target] or {} :: { Buff }) do
			if buff.spec.onHurt then
				answer(target, buff.spec.onHurt, attacker, damage)
			end
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		for i = #shots, 1, -1 do
			local entry = shots[i]
			if entry.shot.alive then
				local ok, err = pcall(stepShot :: any, entry, math.min(dt, 0.1))
				if not ok then
					warn(`[Abilities] {entry.shot.cast.name}: {err}`)
					entry.shot.alive = false
				end
			end
			if not entry.shot.alive then
				table.remove(shots, i)
			end
		end
	end)
end

return Cast

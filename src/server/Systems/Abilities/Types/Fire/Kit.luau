--!strict
-- What the fire abilities share: damage counted in weapon blows, moves past bodies, and lists of what happens in a fight
-- (a blow that meets somebody, damage done, a swing, a shot that lands, a player's own dash).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local Cast = require(script.Parent.Parent.Parent.Cast)
local Harm = require(script.Parent.Parent.Parent.Parent.Combat.Harm)
local Loop = require(ReplicatedStorage.Shared.Abilities.Loop)
local Status = require(script.Parent.Parent.Parent.Status)
local World = require(script.Parent.Parent.Parent.World)

type Cast = Cast.Cast

local Kit = {}

Kit.BLOW = Abilities.BLOW
Kit.UP = Vector3.yAxis
Kit.FLAT = Vector3.new(1, 0, 1)
local BIG = 3200 -- health of the weakest boss (Shared.Bosses)
local DASH = 50 -- studs a second: faster than a sprint (23), slower than the player's dash (72)
local STROKE = 0.25 -- seconds: hits of one swing on several bodies count as one

-- ---------------------------------------------------------------- damage

-- `blows` weapon blows of damage. `burn` nil: sets the body on fire.
function Kit.blow(
	c: Cast,
	target: Model,
	blows: number,
	burn: boolean?,
	from: Vector3?,
	look: string?,
	push: number?
): number
	local layers = if burn == false then 0 else 1
	return c:hit(
		target,
		blows * Status.blow(target),
		{ layers = layers, look = look or "lit", push = push },
		from,
		true
	)
end

function Kit.isBig(target: Model): boolean
	local humanoid = World.living(target)
	return humanoid ~= nil and humanoid.MaxHealth >= BIG
end

-- On fire, or lying in it as glowing coal (Down to the Coals).
function Kit.burning(target: Model): boolean
	return Status.layers(target, "Fire") > 0 or target:GetAttribute("Glow") ~= nil
end

-- ---------------------------------------------------------------- what happens in a fight

export type List = { [any]: (...any) -> () }
Kit.blows = {} :: List -- (attacker, target, kind): a weapon or an ability meets a body, also one that blocks
Kit.hurts = {} :: List -- (attacker?, target, damage, kind): damage that got through
Kit.wounds = {} :: List -- (target, damage): every damage, also of fire that burns on
Kit.swings = {} :: List -- (character, ranged): a weapon is swung or thrown
Kit.lands = {} :: List -- (character, from, at, targets): a weapon's shot ends
Kit.dashes = {} :: List -- (character): a player's own dash

Kit.power = setmetatable({}, { __mode = "k" }) :: any -- [character]: all its damage times this (Burn With Me)

Kit.camps = {} :: { [Model]: { save: (friend: Model) -> boolean } } -- the burning campfires, by their caster
Harm.last(function(_, target, damage)
	local humanoid = World.living(target)
	if humanoid and damage >= humanoid.Health then
		for _, camp in Kit.camps do
			if camp.save(target) then
				return math.max(0, humanoid.Health - 1)
			end
		end
	end
	return damage
end)

-- Adds `fn` to a list until the returned function is called.
function Kit.on(list: List, fn: (...any) -> ()): () -> ()
	list[fn] = fn
	return function()
		list[fn] = nil
	end
end

local function fire(list: List, ...: any)
	for _, fn in table.clone(list) do
		task.spawn(fn, ...)
	end
end

-- Lets only one blow through every STROKE seconds.
function Kit.stroke(): () -> boolean
	local last = 0
	return function()
		local now = os.clock()
		if now - last < STROKE then
			return false
		end
		last = now
		return true
	end
end

Harm.filter(function(attacker, target, damage, kind)
	if kind == "tick" or not attacker or attacker == target or damage <= 0 then
		return damage
	end
	fire(Kit.blows, attacker, target, kind)
	return damage * (Kit.power[attacker] or 1)
end)
Harm.onDealt(function(attacker, target, damage, kind)
	fire(Kit.wounds, target, damage)
	if kind ~= "tick" then
		fire(Kit.hurts, attacker, target, damage, kind)
	end
end)
Harm.onSwing(function(character, ranged, _, at)
	task.wait(at)
	fire(Kit.swings, character, ranged)
end)
Harm.onLand(function(character, from, at, targets)
	fire(Kit.lands, character, from, at, targets)
end)

-- The dash belongs to the player's machine; the server sees it as speed that no push explains.
local dashed: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
task.spawn(function()
	while task.wait(0.05) do
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and World.root(character)
			if character and root and (root.AssemblyLinearVelocity * Kit.FLAT).Magnitude > DASH then
				local carried = root:FindFirstChildOfClass("AlignPosition")
					or root:FindFirstChildOfClass("LinearVelocity")
				local now = os.clock()
				if carried then
					dashed[character] = now -- the rest of a push is no dash either
				elseif now - (dashed[character] or 0) > 0.4 then
					Status.take(character, "Fire")
					fire(Kit.dashes, character)
					dashed[character] = now
				end
			end
		end
	end
end)

-- ---------------------------------------------------------------- time

-- Runs `fn(gone, dt)` every `every` seconds until it returns true, `time` is over or the caster is gone. Yields.
-- Returns true when `fn` ended it.
function Kit.loop(c: Cast, time: number, every: number, fn: (gone: number, dt: number) -> ...any): boolean
	local start, last = os.clock(), os.clock()
	local set = c.caster:GetAttribute("KitNumber") -- another set of abilities ends what still lasts
	while c:alive() and os.clock() - start < time and c.caster:GetAttribute("KitNumber") == set do
		local now = os.clock()
		if fn(now - start, now - last) then
			return true
		end
		last = now
		task.wait(every)
	end
	return false
end

-- A state everyone can see on a body: attribute `name`, gone after `time` unless it is set again.
local shown: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
function Kit.show(target: Model, name: string, value: any, time: number)
	local mine = shown[target] or {}
	shown[target] = mine
	local mark = (mine[name] or 0) + 1
	mine[name] = mark
	target:SetAttribute(name, value)
	task.delay(time, function()
		if mine[name] == mark then
			target:SetAttribute(name, nil)
		end
	end)
end

-- ---------------------------------------------------------------- moves

-- Something thrown at the ground under the pointer. Waits until it lands and returns where.
function Kit.toss(c: Cast, look: string, range: number, speed: number): Vector3
	local to = c:spot(range)
	local time = math.clamp((to - c.root.Position).Magnitude / speed, 0.15, 0.8)
	c:tell(look, { at = to, time = time })
	c:wait(time)
	return to
end

-- For `time` seconds the caster does not bump into the enemies on the way.
function Kit.slip(c: Cast, move: Vector3, time: number)
	local from = c.root.Position
	for _, enemy in c:enemies(from, move.Magnitude + 8) do
		if Loop.near(from, from + move, c:at(enemy)) < 7 then
			for _, theirs in enemy:GetDescendants() do
				if theirs:IsA("BasePart") and theirs.CanCollide then
					for _, name in { "HumanoidRootPart", "Torso", "Head" } do
						local apart = Instance.new("NoCollisionConstraint")
						apart.Part0, apart.Part1 = c.caster:FindFirstChild(name) :: any, theirs
						apart.Parent = c.root
						Debris:AddItem(apart, time)
					end
				end
			end
		end
	end
end

-- The place on the far side of `prey`, or the caster's own place when there is no room.
function Kit.behind(c: Cast, prey: Model): Vector3
	local at, size = c:at(prey), prey:GetExtentsSize()
	local way = (at - c.root.Position) * Kit.FLAT
	way = if way.Magnitude > 0.1 then way.Unit else c:flat()
	local spot = World.short(at, way * 5)
	if math.max(size.X, size.Z) < 12 and (spot - at).Magnitude >= 3.5 then
		return Vector3.new(spot.X, math.max(at.Y, c.root.Position.Y), spot.Z)
	end
	return c.root.Position
end

function Kit.nearest(c: Cast, at: Vector3, radius: number, fits: ((Model) -> boolean)?): Model?
	local best, gap = nil :: Model?, math.huge
	for _, enemy in c:enemies(at, radius) do
		local away = (c:at(enemy) - at).Magnitude
		if away < gap and (not fits or fits(enemy)) then
			best, gap = enemy, away
		end
	end
	return best
end

-- The enemy under the pointer, else the one closest to it, else the one closest to the caster.
function Kit.prey(c: Cast, range: number): Model?
	return c:target(range) or Kit.nearest(c, c:spot(range), 12) or Kit.nearest(c, c.root.Position, range)
end

-- The way the caster runs; zero while standing.
function Kit.running(c: Cast): Vector3
	local move = c.root.AssemblyLinearVelocity * Kit.FLAT
	return if move.Magnitude > 3 then move.Unit else Vector3.zero
end

-- ---------------------------------------------------------------- burning ground

-- A round patch of ground that a mage set on fire. Several patches of one mage never hurt a body twice in one beat.
export type Patch = { at: Vector3, radius: number, ends: number }
local grounds: { [Model]: { Patch } } = {}

-- The patches of this mage that still burn.
function Kit.patches(caster: Model): { Patch }
	local now, left = os.clock(), {}
	for _, patch in (grounds[caster] or {}) :: { Patch } do
		if patch.ends > now then
			table.insert(left, patch)
		end
	end
	return left
end

local function onPatch(patch: Patch, at: Vector3): boolean
	return ((at - patch.at) * Kit.FLAT).Magnitude <= patch.radius and math.abs(at.Y - patch.at.Y) < 9
end

-- Does this mage stand on ground that they set on fire?
function Kit.onOwnFire(caster: Model): boolean
	local root = World.root(caster)
	for _, patch in Kit.patches(caster) do
		if root and onPatch(patch, root.Position) then
			return true
		end
	end
	return false
end

-- Sets a round patch of ground on fire: a quarter of a blow each half second, and everyone in it burns.
function Kit.scorch(c: Cast, at: Vector3, radius: number, time: number)
	local caster = c.caster
	local list, now = Kit.patches(caster), os.clock()
	local running = #list > 0
	for _, patch in list do
		local gap = ((at - patch.at) * Kit.FLAT).Magnitude
		if gap < radius * 0.4 and patch.radius >= radius * 0.8 then -- burns here already: it burns longer
			if patch.ends < now + time - 1 then
				patch.ends = now + time
				c:tell("ground", { at = patch.at, radius = patch.radius, time = time })
			end
			return
		end
	end
	table.insert(list, { at = at, radius = radius, ends = now + time })
	grounds[caster] = list
	c:tell("ground", { at = at, radius = radius, time = time })
	if running then
		return
	end
	task.spawn(function()
		while caster.Parent do
			task.wait(0.5)
			local left = Kit.patches(caster)
			grounds[caster] = left
			if #left == 0 then
				break
			end
			local met: { [Model]: boolean } = {}
			for _, patch in left do
				for _, enemy in c:enemies(patch.at, patch.radius + 3) do
					if not met[enemy] and onPatch(patch, c:at(enemy) - Kit.UP * 3) then
						met[enemy] = true
						Kit.blow(c, enemy, 0.25, true, nil, "")
					end
				end
			end
		end
		grounds[caster] = nil
	end)
end

-- Takes the fire out of the ground of this mage near `at`; returns where it burned.
function Kit.lift(c: Cast, at: Vector3, radius: number): { Patch }
	local taken = {}
	for _, patch in Kit.patches(c.caster) do
		if ((patch.at - at) * Kit.FLAT).Magnitude < radius + patch.radius then
			patch.ends = 0
			table.insert(taken, patch)
		end
	end
	if #taken > 0 then
		c:tell("out", { at = at, radius = radius })
	end
	return taken
end

-- Each body at most once every `gap` seconds.
function Kit.pace(gap: number): (Model) -> boolean
	local last: { [Model]: number } = {}
	return function(body)
		local now = os.clock()
		if now - (last[body] or -9) < gap then
			return false
		end
		last[body] = now
		return true
	end
end

return Kit

--!strict
-- What each Fire ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Burning ground is a zone with the tag "fuel": other Fire abilities eat it and grow.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cast = require(script.Parent.Parent.Cast)
local Harm = require(script.Parent.Parent.Parent.Combat.Harm)
local Loop = require(ReplicatedStorage.Shared.Abilities.Loop)
local Status = require(script.Parent.Parent.Status)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast
type Thing = Cast.Thing

local Fire: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- The loop of the type: fuel, flames, flares ------------------------------------------------------------------------------

-- Ground that burns whoever stands on it; with `to` a line.
local function ground(c: Cast, at: Vector3, radius: number, time: number, to: Vector3?): Thing
	return c:zone({
		at = c:floor(at + UP),
		to = to and c:floor(to + UP),
		radius = radius,
		time = time,
		tag = "fuel",
		look = "fuel",
		onTick = function(target)
			c:hit(target, 2, { look = "" })
		end,
	})
end

local function touches(thing: Thing, at: Vector3, radius: number): boolean
	local far = Loop.near(thing.at, thing.data.to or thing.at, at)
	return if thing.tag == "ring" then math.abs(far - thing.radius) <= radius + 1 else far <= radius + thing.radius
end

local function fuels(c: Cast, at: Vector3, radius: number): { Thing }
	local list = {}
	for _, thing in c:find("fuel", nil, nil, true) do
		if touches(thing, at, radius) then
			table.insert(list, thing)
		end
	end
	return list
end

-- Eats at most `most` pieces of your own burning ground; returns how many.
local function eat(c: Cast, at: Vector3, radius: number, most: number?): number
	local n = 0
	for _, thing in fuels(c, at, radius) do
		if n >= (most or 99) then
			break
		end
		n += 1
		c:stop(thing, "eaten")
	end
	return n
end

-- An enemy that burns to death throws a last flare back; so does a boss or a player each 3 s of burning.
local BIG = 3200 -- health of the weakest boss (Shared.Bosses)
local burningSince: { [Model]: { from: number, last: number } } = setmetatable({}, { __mode = "k" }) :: any
local sooner: { [Model]: { from: number, n: number } } = setmetatable({}, { __mode = "k" }) :: any -- at most 3 s at once

Harm.onDealt(function(attacker, target)
	if not attacker then
		return
	end
	local now = os.clock()
	local body = World.root(target)
	if Status.layers(target, "Fire") <= 0 or not World.root(attacker) or not body then
		return
	end
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	local known = burningSince[target]
	local burn: { from: number, last: number } = { from = now, last = now }
	if known and now - known.last <= 1.2 then
		burn = known
	end
	burningSince[target] = burn
	burn.last = now
	local dead = humanoid ~= nil and humanoid.Health <= 0
	local big = humanoid ~= nil and (humanoid.MaxHealth >= BIG or Players:GetPlayerFromCharacter(target) ~= nil)
	if burn.from > now or not (dead or big and now - burn.from >= 3) then
		return
	end
	burn.from = if dead then now + 2 else now -- a body dies once, though more blows may still land on it
	local c = Cast.new(attacker, "Flicked Sun", body.Position)
	c:tell("flare", { from = body.Position, target = attacker })
	c:after(0.45, function()
		c:heal(attacker, 6)
		local player = Players:GetPlayerFromCharacter(attacker)
		local last = sooner[attacker]
		local gain: { from: number, n: number } = if last and os.clock() - last.from <= 1.5
			then last
			else { from = os.clock(), n = 0 }
		sooner[attacker] = gain
		gain.n += 1
		if player and Cast.onSooner and gain.n <= 3 then
			Cast.onSooner(player, "Fire", 1)
		end
	end)
end)

-- What both Fire mages share ----------------------------------------------------------------------------------------------

local PVP = 0.25 -- players have far less health than the monsters these numbers are for

-- A fire takes hold of a body: damage and layers of burn.
local function burn(c: Cast, target: Model, damage: number, layers: number, from: Vector3, look: string?)
	local share = if Players:GetPlayerFromCharacter(target) then PVP else 1
	c:hit(target, damage * share, { layers = layers, look = look or "lit" }, from, true)
end

local function isBig(target: Model): boolean
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.MaxHealth >= BIG
end

-- Smoke is fuel in the air: a flame that touches it sets all of it alight.
local function lightSmoke(c: Cast, at: Vector3, radius: number)
	for _, thing in c:find("smoke", nil, nil, true) do
		if touches(thing, at, radius) then
			c:stop(thing, "lit")
		end
	end
end

-- The far mage, any far weapon -----------------------------------------------------------------------------------------------
-- Everything leaves the caster or the weapon and lands far away.

-- A small sun that spills on the ground: the fire runs from body to body and grows with each one.
Fire["Flicked Sun"] = function(c)
	local JUMP = 14
	c:shot({
		speed = 160,
		range = 110,
		radius = 1.5,
		look = "sun",
		onEnd = function(at: Vector3, shot, first: Model?)
			local cast = (shot :: any).cast or c
			local from = cast:floor(at + UP)
			ground(cast, from, 6, 4)
			lightSmoke(cast, from, 6)
			local seen: { [Model]: boolean } = {}
			for i = 1, 10 do
				local nearest: Model?, best = if i == 1 then first else nil, math.huge
				if not nearest then
					for _, target in cast:enemies(from, JUMP) do
						local far = (cast:at(target) - from).Magnitude
						if not seen[target] and far < best and World.sees(from + UP * 2, target) then
							nearest, best = target, far
						end
					end
				end
				if not nearest then
					return
				end
				seen[nearest] = true
				local to = cast:floor(cast:at(nearest))
				local time = math.max(0.03, 0.09 - 0.01 * i)
				cast:tell("run", { from = from, at = to, time = time, radius = 1 + i * 0.3 })
				cast:wait(time)
				burn(cast, nearest, 150, 3, from)
				from = to
			end
		end,
	})
end

-- Something thrown is on its way; waits until it lands and returns where.
local function toss(c: Cast, look: string, range: number, speed: number): Vector3
	local to = c:spot(range)
	local time = math.clamp((to - c.root.Position).Magnitude / speed, 0.15, 0.8)
	c:tell(look, { at = to, time = time })
	c:wait(time)
	return to
end

-- A ball of fire lands far away. For a second its fire draws in the air and everyone in it, then flares up.
Fire["Gathering Flame"] = function(c)
	local WIND, TIME = 20, 1
	local at = toss(c, "toss", 100, 130)
	local caught: { [Model]: boolean } = {}
	c:zone({
		at = at,
		radius = 6,
		time = TIME,
		every = 0.1,
		tag = "gather",
		look = "gather",
		height = 12,
		onBeat = function(zone)
			zone.data.fires = (zone.data.fires or 0) + eat(c, at, WIND)
			for _, target in c:enemies(at, WIND) do
				if not caught[target] and (c:at(target) - at).Magnitude < 9 then
					caught[target] = true
					zone.data.fires += 1
					burn(c, target, 80, 3, at)
				end
				if not isBig(target) then
					c:pull(target, at, if Players:GetPlayerFromCharacter(target) then 22 else 60, 0.12)
				end
			end
			zone.radius = math.min(12, 6 + 0.6 * zone.data.fires)
			c:tell("steer", { thing = zone.id, at = at, size = zone.radius })
		end,
		onEnd = function(zone)
			local r = (zone.radius :: number) + 4
			c:tell("flareup", { at = at, radius = zone.radius })
			for _, target in c:enemies(at, r) do
				burn(c, target, 150, 3, at)
			end
			ground(c, at, 8, 3)
			lightSmoke(c, at, r)
		end,
	})
end

-- A ball of smoke rolls out over a wide piece of ground, then all of it catches in the same instant.
Fire["Flashover"] = function(c)
	local R = 28
	local at = toss(c, "smoke", 100, 150)
	c:zone({
		at = at,
		radius = R,
		time = 0.6,
		every = 0.1,
		tag = "smoke",
		look = "cloud",
		onBeat = function(zone)
			if #fuels(c, at, R) > 0 and os.clock() - (zone.data.born or 0) > 0.3 then
				if zone.data.born then
					c:stop(zone, "lit")
				else
					zone.data.born = os.clock()
				end
			end
		end,
		onEnd = function()
			local fires = eat(c, at, R)
			for _, flame in c:find("gather", at, R, true) do
				fires += flame.data.fires or 0
			end
			local inside = c:enemies(at, R)
			for _, target in inside do
				fires += if c:layers(target) > 0 then 1 else 0
			end
			c:tell("flash", { at = at, radius = R, fires = fires })
			for _, target in inside do
				if World.sees(at + UP * 4, target) then
					burn(c, target, 250 + math.min(300, 37.5 * fires), 5, at)
				end
			end
		end,
	})
end

-- A wide front of fire leaves the caster's feet and runs away over the ground. Monsters flee ahead of it, burning.
Fire["Wildfire"] = function(c)
	local FAR, HALF, STEP = 60, 22, 4.5
	local dir = c:flat()
	local side = dir:Cross(UP)
	local from = c:floor(c.root.Position)
	c:tell("wildfire", { at = from, dir = dir, radius = HALF, far = FAR, time = FAR / STEP * 0.1 })
	local lit: { [Model]: boolean } = {}
	for i = 1, math.ceil(FAR / STEP) do
		local front = i * STEP
		for _, target in c:enemies(from + dir * front, HALF + 6) do
			local off = c:at(target) - from
			local ahead = off:Dot(dir) - front
			if math.abs(off:Dot(side)) <= HALF and ahead > -8 and ahead < 6 then
				if
					not lit[target]
					and ahead < 2
					and World.sees(from + dir * math.max(0, front - 6) + UP * 4, target)
				then
					lit[target] = true
					burn(c, target, 160, 3, from)
				end
				if not isBig(target) and not Players:GetPlayerFromCharacter(target) then
					c:push(target, dir * 42, 0.12)
				end
			end
		end
		for x = -1, 1 do
			lightSmoke(c, from + dir * front + side * (HALF * 0.7 * x), 8)
		end
		if i % 4 == 0 then
			local mid = from + dir * front
			ground(c, mid - side * HALF, 4, 4, mid + side * HALF)
		end
		c:wait(0.1)
	end
end

-- The close mage, any close weapon ----------------------------------------------------------------------------------------------
-- He is the fire himself. Heat (0 to 5, attribute "Heat") rises with what he lands; while it is above 0 his body burns
-- everyone near him and his weapon throws wider fire. Without a new victim for 3 s it falls by one each second.

local HOTTEST = 5
local heats: { [Model]: { n: number, fed: number } } = setmetatable({}, { __mode = "k" }) :: any

local function heatOf(body: Model): number
	local heat = heats[body]
	return if heat then heat.n else 0
end

local function stoke(c: Cast, more: number)
	local me = c.caster
	local known = heats[me]
	if known then
		known.n, known.fed = math.min(HOTTEST, known.n + more), os.clock()
		me:SetAttribute("Heat", known.n)
		return
	end
	local heat = { n = math.min(HOTTEST, more), fed = os.clock() }
	heats[me] = heat
	me:SetAttribute("Heat", heat.n)
	local body
	body = c:buff({
		time = 600,
		armour = 0.75,
		look = "body",
		onTick = function()
			if os.clock() - heat.fed > 3 then
				heat.fed += 1
				heat.n -= 1
				me:SetAttribute("Heat", heat.n)
				if heat.n <= 0 then
					body.stop()
					return
				end
			end
			for _, target in c:enemies(c.root.Position, 7 + heat.n) do
				burn(c, target, 6 + 3 * heat.n, 1, c.root.Position, "")
			end
		end,
		onEnd = function()
			if heats[me] == heat then
				heats[me] = nil
				me:SetAttribute("Heat", nil)
			end
		end,
	})
end

-- For a moment you slip through the enemies on this way. A body at this speed would ram them many studs along.
local function slip(c: Cast, move: Vector3, time: number)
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

-- One leap to the mouse, over their heads: all below catch fire, and where he lands the fire runs out.
Fire["Leaping Fire"] = function(c)
	local from = c.root.Position
	local far = math.clamp(((c:spot(36) - from) * FLAT).Magnitude, 10, 36)
	local way = c:flat() * far
	slip(c, way, 0.7)
	c:dash({ dir = way.Unit, distance = far, time = 0.2 + far / 140, up = 45, look = "leap" })
	local to = c:floor(c.root.Position)
	c:tell("landed", { at = to, radius = 14 })
	local caught = 0
	for _, target in c:enemies(from:Lerp(to, 0.5), far / 2 + 16) do
		local body = c:at(target)
		if (body - to).Magnitude <= 14 or Loop.near(from * FLAT, to * FLAT, body * FLAT) <= 6 then
			caught += 1
			burn(c, target, 180, 2, to)
		end
	end
	stoke(c, math.min(2, caught))
	lightSmoke(c, to, 14)
end

-- One press: the dragon on the free hand breathes where the mouse points for two seconds and grows on what it burns,
-- while he swings his weapon and casts; then its jaws snap shut by themselves.
Fire["Hand Dragon"] = function(c)
	local head = c:buff({ time = 2.6, look = "dragon" })
	local grow = 0
	for i = 1, 10 do
		local hits = c:cone({ range = 26 + 10 * grow, angle = 40, look = "breath" })
		for _, target in hits do
			burn(c, target, 20 + 22 * grow, 1, c.root.Position, "")
		end
		grow = math.min(1, grow + 0.04 * math.min(#hits, 5))
		if #hits > 0 then
			stoke(c, if i % 5 == 1 then 1 else 0)
		end
		c:wait(0.2)
	end
	head.stop()
	local bitten = c:cone({ range = 26 + 10 * grow, angle = 50, look = "jaws" })
	local burning = 0
	for _, target in bitten do
		burning += if c:layers(target) > 0 then 1 else 0
	end
	for _, target in bitten do
		burn(c, target, 120 + 40 * math.min(5, burning), 1, c.root.Position)
	end
end

-- Two full turns with the weapon. The wind behind the fire drops everyone in front of it.
Fire["Fire Whirl"] = function(c)
	local R, TURN = 18, 0.36
	c:tell("whirl", { at = c.root.Position, radius = R, time = TURN * 2, dir = c:flat() })
	for _ = 1, 2 do
		c:wait(TURN * 0.5)
		local at = c.root.Position
		local hits = c:enemies(at, R)
		for i, target in hits do
			if World.sees(at, target) then
				burn(c, target, 140, 2, at)
				if not isBig(target) then
					local spread = (i / (#hits + 1) - 0.5) * 1.6
					local spot = at + CFrame.Angles(0, spread, 0):VectorToWorldSpace(c:flat()) * 7
					c:pull(target, spot, if Players:GetPlayerFromCharacter(target) then 25 else 70, 0.25)
				end
			end
		end
		if #hits > 0 then
			stoke(c, 1)
		end
		c:wait(TURN * 0.5)
	end
end

-- All fire on the bodies around comes home: it hurts them, heals him and fills his Heat. His next swing
-- lets it out again as one great wave.
local swallowed: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
Fire["Devour"] = function(c)
	local at = c.root.Position
	local eaten = 0
	for _, target in c:enemies(at, 18) do
		if World.sees(at, target) then
			local n = c:take(target, 5)
			eaten += 1
			c:tell("devour", { from = c:at(target), target = c.caster, time = 0.3, layers = n })
			burn(c, target, 100 + 30 * n, 0, at)
			c:heal(c.caster, math.max(0, math.min(5 * n, 55 - 10 * eaten)))
		end
	end
	if eaten == 0 then
		return
	end
	stoke(c, HOTTEST)
	swallowed[c.caster] = eaten
	local player = Players:GetPlayerFromCharacter(c.caster)
	if player and Cast.onSooner then
		Cast.onSooner(player, "Fire", math.min(4, eaten))
	end
end

-- The assassin, any close weapon --------------------------------------------------------------------------------------------------
-- He jumps like fire does. A weapon blow on someone who burns makes the next jump ready.

local JUMPS = 3 -- in a row
local sparks: { [Model]: { n: number, at: number, ready: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local preys: { [Model]: Model? } = setmetatable({}, { __mode = "k" }) :: any -- the enemy each assassin is after
local cuts: { [Model]: { by: Model, ends: number } } = setmetatable({}, { __mode = "k" }) :: any -- bodies with a glowing cut

-- Turns up behind a body and looks at it. A very large body or a wall keeps you in front.
local function behind(c: Cast, prey: Model, way: Vector3)
	local at, size = c:at(prey), prey:GetExtentsSize()
	way *= FLAT
	way = if way.Magnitude > 0.1 then way.Unit else c:flat()
	local spot = World.short(at, way * 5)
	if math.max(size.X, size.Z) < 12 and (spot - at).Magnitude >= 3.5 then
		local goal = Vector3.new(spot.X, math.max(at.Y, c.root.Position.Y), spot.Z)
		c.caster:PivotTo(CFrame.lookAlong(goal, -way))
		c.root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- A flat jump through everyone on the way. With an enemy under the mouse it ends right in front of it:
-- behind it the camera would look away from the fight.
Fire["Spark Jump"] = function(c)
	local RANGE = 26
	local known = sparks[c.caster]
	sparks[c.caster] = { n = if known and known.ready then known.n + 1 else 1, at = os.clock(), ready = false }
	local target = c:target(RANGE)
	local to = if target then c:at(target) else c:spot(RANGE)
	local way = (to - c.root.Position) * FLAT
	local dir = if way.Magnitude > 0.5 then way.Unit else c:flat()
	local far = if target then math.clamp(way.Magnitude - 3.5, 1, RANGE) else math.clamp(way.Magnitude, 12, RANGE)
	slip(c, dir * far, 0.5)
	preys[c.caster] = target
	local hits = c:dash({
		dir = dir,
		distance = far,
		time = math.max(0.05, far / 150),
		radius = 4.5,
		look = "spark",
		onHit = function(prey: Model)
			burn(c, prey, 90, 2, c.root.Position)
		end,
	})
	if target and not table.find(hits, target) and (c:at(target) - c.root.Position).Magnitude < 9 then
		burn(c, target, 90, 2, c.root.Position)
	end
end

-- One narrow cut, white hot. The first one in line takes it, and for 4 s no fire goes out in that cut.
Fire["White Cut"] = function(c)
	local LONG = 16
	local target = c:target(LONG + 4)
	if target then
		c:face(c:at(target))
	end
	local gap = if target then ((c:at(target) - c.root.Position) * FLAT).Magnitude else LONG
	if gap > 6 then
		c:dash({ dir = c.root.CFrame.LookVector, distance = math.min(6, gap - 4), time = 0.07, look = "" })
	end
	local from, dir = c.root.Position, c.root.CFrame.LookVector
	local prey, near = nil :: Model?, math.huge
	for _, enemy in c:line({ to = from + dir * LONG, width = 2, look = "whiteCut" }) do
		local away = (c:at(enemy) - from).Magnitude
		if enemy == target then
			away = 0
		end
		if away < near then
			prey, near = enemy, away
		end
	end
	if not prey then
		return
	end
	local hurt = prey
	preys[c.caster] = hurt
	burn(c, hurt, 320, 1, from, "deepCut")
	cuts[hurt] = { by = c.caster, ends = os.clock() + 4 }
	c:every(1, 4, function()
		if Status.layers(hurt, "Fire") > 0 then
			Status.add(hurt, "Fire", c.caster, 0) -- only starts its time again
		end
		return nil
	end)
end

-- His flame goes out: he stands far away from the mouse, and a thread of smoke still ties him to the one who burns.
-- Pressed again he runs down the thread as a flame.
Fire["Relight"] = function(c)
	local AWAY, TIME = 34, 3
	local old = c.root.Position
	local tied, near = nil :: Model?, 40
	for _, enemy in c:enemies(old, near) do
		local away = if enemy == preys[c.caster] then 0 else (c:at(enemy) - old).Magnitude
		if c:layers(enemy, "Fire") > 0 and away < near then
			tied, near = enemy, away
		end
	end
	local way = (c.aim - old) * FLAT
	way = if way.Magnitude > 0.5 then -way.Unit else -c:flat()
	c:blink(old + way * AWAY, "out")
	c:face(old)
	c:hide(0.7)
	c:tell("thread", { at = old, target = tied, time = TIME })
	c:recast(TIME, function(again)
		local prey = if tied and World.living(tied) then tied else nil
		local to = if prey then again:at(prey) else old
		local move = (to - again.root.Position) * FLAT
		local far = move.Magnitude
		if far < 2 then
			return
		end
		local dir = move.Unit
		again:tell("threadEnd")
		slip(again, dir * far, 0.6)
		again:dash({
			dir = dir,
			distance = math.min(far - (if prey then 3.5 else 0), 90),
			time = math.clamp(far / 190, 0.12, 0.4),
			radius = 5,
			look = "relight",
			onHit = function(target: Model)
				burn(again, target, 220, 1, again.root.Position)
			end,
		})
	end)
end

-- A lunge through the one who burns: the blow takes the whole flame out of it at once.
Fire["Snuffed Out"] = function(c)
	local target = c:target(30)
	local move = if target then c:at(target) - c.root.Position else c:flat() * 20
	if move.Y < 4 then
		move *= FLAT -- only a thrown enemy is worth leaving the ground for
	end
	local dir = if move.Magnitude > 0.5 then move.Unit else c:flat()
	local distance = math.clamp(move.Magnitude - 1, 6, 30)
	slip(c, dir * distance, 0.6)
	local hits = c:dash({
		dir = dir,
		distance = distance,
		time = distance / 130,
		radius = 4.5,
		stopOnHit = target == nil,
		onHit = function() end,
		look = "lunge",
	})
	local prey = if target and table.find(hits, target) then target else hits[1]
	if not prey then
		return
	end
	behind(c, prey, dir)
	local layers = c:layers(prey, "Fire")
	local damage = 120 + 100 * layers
	c:tell("snuff", { base = "hit", target = prey, from = c.root.Position, layers = layers })
	c:after(0.18, function()
		burn(c, prey, damage, 0, c.root.Position, "")
		c:take(prey, layers, "Fire")
		if not World.living(prey) then
			c:cooldown(0)
			Cast.new(c.caster, "Spark Jump", c.aim):cooldown(0)
		end
	end)
end

-- The trickster, any weapon ---------------------------------------------------------------------------------------------------------
-- What he lights comes back to his weapon, and he hands it to someone else.

type Coal = { holder: Model?, pass: (to: Model?) -> (), drop: () -> () }
local coals: { [Model]: Coal } = setmetatable({}, { __mode = "k" }) :: any
local feet: { [Model]: { by: Model, hop: () -> () } } = setmetatable({}, { __mode = "k" }) :: any
local stolen: { [Model]: { n: number, ends: number } } = setmetatable({}, { __mode = "k" }) :: any
local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- his last weapon hit
local hazes: { [Model]: Thing } = setmetatable({}, { __mode = "k" }) :: any

local function nearest(c: Cast, at: Vector3, radius: number, but: Model?, also: Model?): Model?
	local best, gap = nil :: Model?, math.huge
	for _, enemy in c:enemies(at, radius) do
		local away = (c:at(enemy) - at).Magnitude
		if enemy ~= but and enemy ~= also and away < gap then
			best, gap = enemy, away
		end
	end
	return best
end

-- A coal sticks to the one it hits. Nobody can hold it: whoever is touched, or hit by the weapon, hands it on.
Fire["Hot Coal"] = function(c)
	local me = c.caster
	local old = coals[me]
	if old then
		old.drop()
	end
	local passes, ends = 0, 0
	local coal = {} :: Coal
	coal.pass = function() end
	coal.drop = function() end

	local function carry(holder: Model, from: Model?)
		local got = os.clock()
		local gone = false
		coal.holder = holder
		coals[me] = coal
		local zone: Thing
		local function leave()
			gone = true
			coal.holder = nil
			c:stop(zone, "passed")
		end
		coal.drop = function()
			leave()
			coals[me] = nil
		end
		coal.pass = function(to: Model?)
			local now = os.clock()
			if gone or now - got < 0.4 or now >= ends then -- its time is up: it cracks here
				return
			end
			-- Alone it has nowhere to go: it jumps up and falls back into the same hands.
			local other = to or nearest(c, c:at(holder), 24, holder) or holder
			leave()
			passes += 1
			c:tell("coalHop", { from = c:at(holder), target = other, time = 0.2 })
			c:after(0.2, function()
				local next = if World.living(other) then other else nearest(c, c:at(other), 24, other)
				if next then
					carry(next, holder)
				else
					coals[me] = nil
				end
			end)
		end
		burn(c, holder, 120, 1, me:GetPivot().Position, "coalHit")
		zone = c:zone({
			host = holder,
			radius = 3,
			time = math.max(0.5, ends - got),
			every = 0.1,
			tag = "coal",
			look = "coalOn",
			onBeat = function(thing: Thing)
				local age = os.clock() - got
				if not gone and age >= 0.4 then
					local other = nearest(c, thing.at, 5, holder, if age < 1 then from else nil)
					if other then
						coal.pass(other)
					end
				end
			end,
			onEnd = function()
				if gone then
					return
				end
				gone = true
				if World.living(holder) then
					c:tell("crack", { target = holder })
					burn(c, holder, math.min(420, 120 + 60 * passes), 2, c:at(holder), "")
				elseif os.clock() < ends then -- the dead hold nothing
					local other = nearest(c, c:at(holder), 24, holder)
					if other then
						passes += 1
						c:tell("coalHop", { from = c:at(holder), target = other, time = 0.2 })
						c:after(0.2, function()
							carry(other)
						end)
						return
					end
				end
				coals[me] = nil
			end,
		})
	end

	c:shot({
		speed = 130,
		range = 70,
		radius = 1.8,
		look = "coal",
		onEnd = function(at: Vector3, _, target: Model?)
			ends = os.clock() + 5
			if target and World.living(target) then
				carry(target)
				return
			end
			local taken = false
			c:zone({ -- it missed: it lies there until someone steps on it
				at = c:floor(at),
				radius = 4,
				time = 4,
				every = 0.1,
				tag = "coal",
				look = "coalLies",
				onEnter = function(who: Model, thing: Thing)
					if not taken then
						taken = true
						c:stop(thing, "passed")
						carry(who)
					end
				end,
			})
		end,
	})
end

-- Low flames skip over the ground and take hold of their feet. Every step fans them, standing still puts them out.
Fire["Hotfoot"] = function(c)
	local LONG, HALF, SPEED = 50, 5, 130
	local from, dir = c.root.Position, c:flat()
	c:tell("skip", { at = c:floor(from), dir = dir, radius = HALF, far = LONG, time = LONG / SPEED })
	local function light(target: Model)
		burn(c, target, 90, 1, from)
		local last, walked, still, owed = c:at(target), 0, 0, 0
		local climbed, over = false, false
		local mine = {
			by = c.caster,
			hop = function()
				walked += 5
				owed += 5
				still = 0
				c:push(target, UP * 22, 0.1)
			end,
		}
		feet[target] = mine
		c:tell("feet", { target = target, time = 4 })
		c:every(0.1, 40, function(i)
			if over or feet[target] ~= mine or not World.living(target) then
				return false
			end
			local now = c:at(target)
			local step = math.min(3, ((now - last) * FLAT).Magnitude) -- a jump through space is no walk
			last = now
			walked += step
			owed += step
			still = if step < 0.15 then still + 0.1 else 0
			if i % 4 == 0 and owed > 0.5 then
				burn(c, target, 4 * owed, 0, now, "step")
				owed = 0
			end
			if walked >= 20 and not climbed then
				climbed = true
				c:tell("climb", { target = target })
				burn(c, target, 220, 2, now, "")
			end
			if still >= 0.8 or i == 40 then
				over = true
				feet[target] = nil
				c:tell("feetOut", { target = target })
			end
			return nil
		end)
	end
	for _, target in c:enemies(from + dir * LONG / 2, LONG / 2 + HALF) do
		local off = c:at(target) - from
		local ahead = off:Dot(dir)
		if ahead > -2 and ahead < LONG and math.abs(off:Dot(dir:Cross(UP))) <= HALF and World.sees(from, target) then
			c:after(math.max(0, ahead / SPEED), function()
				light(target)
			end)
		end
	end
end

-- He runs right through them with the weapon held out and takes every flame along. His next hit puts it all on one enemy.
Fire["Stolen Fire"] = function(c)
	local me = c.caster
	local way = (c.aim - c.root.Position) * FLAT
	local dir = if way.Magnitude > 0.5 then way.Unit else c:flat()
	local far = math.clamp(way.Magnitude + 4, 14, 28)
	local flames = 0
	slip(c, dir * far, 0.6)
	c:dash({
		dir = dir,
		distance = far,
		time = far / 110,
		radius = 5.5,
		look = "thief",
		onHit = function(target: Model)
			local n = c:take(target, nil, "Fire")
			flames += math.max(1, n)
			c:tell("snatch", { from = c:at(target), target = me, layers = n })
			burn(c, target, 120, 0, c.root.Position, "")
			local coal = coals[me]
			if coal and coal.holder == target then
				coal.drop()
				flames += 1
				Cast.new(me, "Hot Coal", c.aim):cooldown(0)
			end
			local player = Players:GetPlayerFromCharacter(target)
			if player then
				player:SetAttribute("Element", nil)
				player:SetAttribute("ElementPower", nil)
			end
			local mine = { n = math.min(10, flames), ends = os.clock() + 5 }
			stolen[me] = mine
			me:SetAttribute("StolenFire", mine.n)
			c:after(5, function()
				if stolen[me] == mine then
					stolen[me] = nil
					me:SetAttribute("StolenFire", nil)
				end
			end)
		end,
	})
end

-- Wet smoke that does not catch fire (so not the tag "smoke"). Nobody can aim at him in it while he does not strike.
Fire["Smoke in Their Eyes"] = function(c)
	local RADIUS, TIME = 18, 3
	local me = c.caster
	local beat = 0
	local zone: Thing
	zone = c:zone({
		at = c:floor(c.root.Position),
		radius = RADIUS,
		time = TIME,
		every = 0.3,
		tag = "haze",
		look = "haze",
		onBeat = function(thing: Thing)
			beat += 1
			local caught: { Model } = if beat % 3 == 1 and beat < 9 then c:enemies(thing.at, RADIUS) else {}
			for _, target in caught do
				burn(c, target, 60, 0, thing.at, "choke")
				if not Players:GetPlayerFromCharacter(target) then
					local other = nearest(c, c:at(target), 9, target)
					if other then
						c:tell("astray", { from = c:at(target), target = other })
						burn(c, other, 50, 0, c:at(target), "")
					end
				end
			end
			-- After the damage: that was the smoke, not he. His own weapon gives him away for a second.
			if ((c.root.Position - thing.at) * FLAT).Magnitude <= RADIUS and os.clock() - (struck[me] or 0) > 1 then
				c:hide(0.45)
			end
		end,
		onEnd = function()
			if hazes[me] == zone then
				hazes[me] = nil
			end
		end,
	})
	hazes[me] = zone
end

-- A blow struck in the smoke at someone who can not be seen lands on the friend next to him.
Harm.filter(function(attacker, target, damage, kind)
	local zone = hazes[target]
	local root = attacker and World.root(attacker)
	if kind ~= "weapon" or not (zone and zone.alive and root and target:GetAttribute("Hidden")) then
		return damage
	end
	if ((root.Position - zone.at) * FLAT).Magnitude > 18 then
		return damage
	end
	local c = Cast.new(target, "Smoke in Their Eyes", root.Position)
	local other = nearest(c, c.root.Position, 10, attacker)
	if other then
		task.defer(function()
			c:tell("astray", { from = root.Position, target = other })
			c:hit(other, damage, { layers = 0, look = "" })
		end)
	end
	return 0
end)

-- What his weapon does to those marked by one of these abilities.
Harm.onDealt(function(attacker, target, _, kind)
	local body = World.root(target)
	if kind ~= "weapon" or not attacker or not body or not World.root(attacker) then
		return
	end
	struck[attacker] = os.clock()
	local spark, cut = sparks[attacker], cuts[target]
	if
		spark
		and not spark.ready
		and spark.n < JUMPS
		and os.clock() - spark.at < 6
		and Status.layers(target, "Fire") > 0
	then
		spark.ready = true
		Cast.new(attacker, "Spark Jump", body.Position):cooldown(0)
	end
	if cut and cut.by == attacker and cut.ends > os.clock() then
		Status.add(target, "Fire", attacker, 2)
	end
	local foot = feet[target]
	if foot and foot.by == attacker then
		foot.hop()
	end
	local coal, load = coals[attacker], stolen[attacker]
	if coal and coal.holder == target then
		coal.pass()
	end
	if load and load.ends > os.clock() then
		stolen[attacker] = nil
		attacker:SetAttribute("StolenFire", nil)
		local c = Cast.new(attacker, "Stolen Fire", body.Position)
		c:tell("handOver", { from = c.root.Position, target = target, layers = load.n })
		burn(c, target, math.min(500, 100 + 40 * load.n), math.min(5, load.n), c.root.Position, "")
	end
end)

-- The weapon burns too --------------------------------------------------------------------------------------------------
-- For some seconds after a Fire ability (attribute "Element", set by the cast): each swing of a near weapon throws a sweep of fire
-- past the blade, and whatever a far weapon throws sets fire to all around the one it hits.

local far: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- its last swing was a throw

-- How hard the fire in this weapon burns: nil without fire, 1 after one Fire ability, up to 1.5 after three in a row.
local function fireIn(character: Model): number?
	local player = Players:GetPlayerFromCharacter(character)
	if not player or player:GetAttribute("Element") ~= "Fire" then
		return nil
	end
	return 0.75 + 0.25 * ((player:GetAttribute("ElementPower") :: number?) or 1)
end

local function wave(c: Cast, bodies: number)
	local LONG, HALF, SPEED = 40, 12, 110
	local from, dir = c.root.Position, c.root.CFrame.LookVector
	c:tell("wave", { at = c:floor(from), dir = dir, radius = HALF, far = LONG, time = LONG / SPEED })
	for _, target in c:enemies(from + dir * LONG / 2, LONG / 2 + HALF) do
		local off = c:at(target) - from
		local ahead = off:Dot(dir)
		if ahead > -3 and ahead < LONG and math.abs(off:Dot(dir:Cross(UP))) <= HALF and World.sees(from, target) then
			c:after(math.max(0, ahead / SPEED), function()
				burn(c, target, 200 + 40 * math.min(6, bodies), 3, from)
			end)
		end
	end
end

Harm.onSwing(function(character, ranged, step, at)
	far[character] = ranged
	local power = fireIn(character)
	if ranged or not (power or swallowed[character]) then
		return
	end
	task.wait(at)
	local root = World.root(character)
	if not root or not World.living(character) or character:GetAttribute("Stunned") then
		return
	end
	local c = Cast.new(character, "Leaping Fire", root.Position + root.CFrame.LookVector * 20)
	local bodies = swallowed[character]
	if bodies then
		swallowed[character] = nil
		wave(c, bodies)
		return
	end
	if not power then
		return
	end
	local heat = heatOf(character)
	local arc = 100 + 48 * heat
	c:tell(
		"sweep",
		{ at = root.Position, dir = root.CFrame.LookVector, radius = 14, arc = arc, step = step, heat = heat }
	)
	local hits = c:cone({ range = 14, angle = arc, look = "" })
	for _, target in hits do
		burn(c, target, (45 + 6 * heat) * power, 1, root.Position)
	end
	if #hits > 0 then
		stoke(c, 1)
	end
end)

Harm.onDealt(function(attacker, target, _, kind)
	local body = World.root(target)
	if kind ~= "weapon" or not attacker or not far[attacker] or not body then
		return
	end
	local power = fireIn(attacker)
	if not power then
		return
	end
	local c = Cast.new(attacker, "Flicked Sun", body.Position)
	local at = body.Position
	local radius = 8 * power
	c:tell("shot", { at = at, radius = radius })
	for _, other in c:enemies(at, radius) do
		burn(c, other, 30 * power, 1, at)
	end
	lightSmoke(c, at, radius)
end)

return Fire

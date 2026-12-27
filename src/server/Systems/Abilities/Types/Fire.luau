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

-- The mage with the book -----------------------------------------------------------------------------------------------
-- Everything leaves the book and lands far away.

-- A page becomes a small sun that spills on the ground: the fire runs from body to body and grows with each one.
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

-- Something thrown out of the book is on its way; waits until it lands and returns where.
local function toss(c: Cast, look: string, range: number, speed: number): Vector3
	local to = c:spot(range)
	local time = math.clamp((to - c.root.Position).Magnitude / speed, 0.15, 0.8)
	c:tell(look, { at = to, time = time })
	c:wait(time)
	return to
end

-- A burning page lands far away. For a second its fire draws in the air and everyone in it, then flares up.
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

-- Smoke pours out of the book over a wide piece of ground, then all of it catches in the same instant.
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

-- The mage with the sword ----------------------------------------------------------------------------------------------
-- He is the fire himself. Heat (0 to 5, attribute "Heat") rises with what he lands; while it is above 0 his body burns
-- everyone near him and his sword throws wider fire. Without a new victim for 3 s it falls by one each second.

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
-- while he swings his sword and casts; then its jaws snap shut by themselves.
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

-- Two full turns with the sword. The wind behind the fire drops everyone in front of the blade.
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
	c:tell("page", { at = at, radius = radius })
	for _, other in c:enemies(at, radius) do
		burn(c, other, 30 * power, 1, at)
	end
	lightSmoke(c, at, radius)
end)

return Fire

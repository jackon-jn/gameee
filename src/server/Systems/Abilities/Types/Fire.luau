--!strict
-- What each Fire ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Burning ground is a zone with the tag "fuel": other Fire abilities eat it and grow.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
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

-- The mage ------------------------------------------------------------------------------------------------------------

local PVP = 0.25 -- players have far less health than the monsters these numbers are for

-- A fire takes hold of a body: damage and layers of burn.
local function burn(c: Cast, target: Model, damage: number, layers: number, from: Vector3)
	local share = if Players:GetPlayerFromCharacter(target) then PVP else 1
	c:hit(target, damage * share, { layers = layers, look = "lit" }, from, true)
end

local function isBig(target: Model): boolean
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.MaxHealth >= BIG
end

-- A small sun that spills on the ground: the fire runs from body to body and grows with each one.
Fire["Flicked Sun"] = function(c)
	local JUMP = 14
	c:shot({
		speed = 140,
		range = 100,
		radius = 1.5,
		look = "sun",
		onEnd = function(at: Vector3, shot, first: Model?)
			local cast = (shot :: any).cast or c
			local from = cast:floor(at + UP)
			ground(cast, from, 6, 4)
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

-- A flame that follows the mouse, eats the fire of all it touches and drags them along in its wind.
Fire["Gathering Flame"] = function(c)
	local LEAD, STAND, SPEED, WIND = 1.2, 2, 45, 8
	local started = os.clock()
	local caught: { [Model]: boolean } = {}
	local ended = false
	c:zone({
		at = c:spot(70),
		radius = 6,
		time = LEAD + STAND,
		every = 0.1,
		tag = "gather",
		look = "gather",
		height = 12,
		onBeat = function(zone)
			local leading = os.clock() - started < LEAD
			zone.data.fires = zone.data.fires or 0
			if leading then
				local way = c:spot(70) - zone.at
				zone.at += if way.Magnitude > SPEED * 0.1 then way.Unit * SPEED * 0.1 else way
			end
			zone.data.fires += eat(c, zone.at, zone.radius)
			for _, target in c:enemies(zone.at, zone.radius + 1) do
				if not caught[target] then
					caught[target] = true
					zone.data.fires += 1
					burn(c, target, 100, 3, zone.at)
				end
			end
			zone.radius = math.min(12, 6 + 0.6 * zone.data.fires)
			for _, target in c:enemies(zone.at, zone.radius + WIND) do
				if not isBig(target) then
					local pace = if Players:GetPlayerFromCharacter(target) then 20 elseif leading then 60 else 25
					c:pull(target, zone.at, pace, 0.12)
				end
			end
			c:tell("steer", { thing = zone.id, at = zone.at, size = zone.radius })
			if not leading and not ended then
				ended = true
				c:tell("flareup", { at = zone.at, radius = zone.radius })
				for _, target in c:enemies(zone.at, zone.radius + 4) do
					burn(c, target, 150, 3, zone.at)
				end
			end
		end,
		onEnd = function(zone)
			ground(c, zone.at, 8, 3)
		end,
	})
end

-- Everything in the circle gets so hot that all of it catches in the same instant. Every fire inside makes it hotter.
Fire["Flashover"] = function(c)
	local move = Abilities.BY_NAME["Flashover"].move
	local r = (move.area or 22) + (move.grow or 0) * c.charge
	local at = c:floor(c.aim + UP)
	local inside = {}
	local fires = eat(c, at, r)
	for _, flame in c:find("gather", at, r, true) do
		fires += flame.data.fires or 0
		c:stop(flame, "eaten")
	end
	for _, target in c:enemies(at, r) do
		if World.sees(at + UP * 4, target) then
			table.insert(inside, target)
			if c:layers(target) > 0 then
				fires += 1
			end
		end
	end
	c:tell("flash", { at = at, radius = r, fires = fires })
	for _, target in inside do
		burn(c, target, 250 + math.min(300, 37.5 * fires), 5, at)
	end
	c:zone({
		at = at,
		radius = r,
		time = 5,
		tag = "ring",
		look = "rim",
		onBeat = function(zone)
			for _, target in c:enemies(at, r + 3) do
				local far = ((c:at(target) - zone.at) * FLAT).Magnitude
				if math.abs(far - r) <= 3 then
					c:hit(target, 10, { layers = 1, look = "" })
				end
			end
		end,
	})
end

-- The caster goes out like a candle and stands up out of their own fire near the mouse.
Fire["Rekindle"] = function(c)
	local REACH, NEAR = 70, 15
	local best, goal: Vector3?, source: Thing? = NEAR, nil, nil
	local function offer(at: Vector3, thing: Thing?)
		local far = ((at - c.aim) * FLAT).Magnitude
		if far <= best and (at - c.root.Position).Magnitude <= REACH then
			best, goal, source = far, at, thing
		end
	end
	for _, thing in c:find("fuel", nil, nil, true) do
		offer(thing.at, thing)
	end
	for _, thing in c:find("gather", nil, nil, true) do
		offer(thing.at, thing)
	end
	for _, thing in c:find("ring", nil, nil, true) do
		local out = (c.aim - thing.at) * FLAT
		offer(thing.at + (if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis) * thing.radius, thing)
	end
	for _, target in c:enemies(c.aim, NEAR) do
		if c:layers(target) > 0 then
			local body = c:at(target)
			local back = (c.root.Position - body) * FLAT
			offer(body + (if back.Magnitude > 0.1 then back.Unit else Vector3.xAxis) * 4)
		end
	end
	local to = c:floor((goal or c:spot(30)) + UP)
	c:tell("kindle", { at = to, time = 0.3 })
	c:hide(0.35)
	c:wait(0.3)
	if not c:alive() then
		return
	end
	to = c:blink(to, "rekindle")
	if source then
		c:stop(source, "eaten")
	end
	if goal then
		c:heal(c.caster, 25)
	end
	for _, target in c:enemies(to, 14) do
		burn(c, target, 120, 3, to)
	end
end

return Fire

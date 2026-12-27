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

local passive = false -- true while something burns by itself: that is no "hit by the player"
local lastHit: { [Model]: { target: Model, at: number } } = setmetatable({}, { __mode = "k" }) :: any

-- Damage by something that burns on its own.
local function singe(c: Cast, target: Model, damage: number, hit: Cast.Hit?): number
	local outer = passive
	passive = true
	local done = c:hit(target, damage, hit or { look = "" })
	passive = outer
	return done
end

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
			singe(c, target, 2)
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

-- A flame of yours touches this place: your smoke there lights.
local function kindle(c: Cast, at: Vector3, radius: number)
	for _, thing in c:find("smoke", at, radius, true) do
		thing.data.lit = true
	end
end

local function blast(c: Cast, spec: Cast.Area): { Model }
	kindle(c, spec.at or c.root.Position, spec.radius)
	return c:burst(spec)
end

-- An enemy that burns to death throws a last flare back; so does a boss or a player each 3 s of burning.
local BIG = 3200 -- health of the weakest boss (Shared.Bosses)
local burningSince: { [Model]: { from: number, last: number } } = setmetatable({}, { __mode = "k" }) :: any

Harm.onDealt(function(attacker, target, _, kind)
	if not attacker then
		return
	end
	local now = os.clock()
	if kind ~= "tick" and not passive then
		lastHit[attacker] = { target = target, at = now }
	end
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
	local c = Cast.new(attacker, "Hand Dragon", body.Position)
	c:tell("flare", { from = body.Position, target = attacker })
	c:after(0.45, function()
		c:heal(attacker, 6)
		local player = Players:GetPlayerFromCharacter(attacker)
		if player and Cast.onSooner then
			Cast.onSooner(player, "Fire", 1)
		end
	end)
end)

-- Area ----------------------------------------------------------------------------------------------------------------

-- A breath that turns as slowly as a head turns; it grows on what it burns.
Fire["Hand Dragon"] = function(c)
	local started = os.clock()
	local head = c:buff({ time = 4.4, look = "dragon" })
	local dir, grow, sprayed = c:flat(), 0, 0
	repeat
		local want = c:flat()
		local angle = math.atan2(dir:Cross(want).Y, dir:Dot(want))
		dir = CFrame.Angles(0, math.clamp(angle, -0.45, 0.45), 0):VectorToWorldSpace(dir)
		local reach = 22 + 18 * grow
		local middle = c.root.Position + dir * reach * 0.55
		local hits = c:cone({ range = reach, angle = 50, dir = dir, damage = 3 + 3 * grow, look = "breath" })
		local eaten = eat(c, middle, reach * 0.35, 1)
		grow = math.min(1, grow + 0.02 * math.min(#hits, 4) + 0.12 * eaten)
		kindle(c, middle, reach * 0.4)
		for _, whirl in c:find("whirl", middle, reach * 0.45) do
			if os.clock() - sprayed > 0.4 and not World.hostile(c.caster, whirl.owner) then
				sprayed = os.clock()
				blast(c, { at = whirl.at + UP * 3, radius = 16, damage = 8, look = "spray" })
			end
		end
		c:wait(0.2)
	until not c.held and os.clock() - started >= 0.5 or os.clock() - started >= 4
	head.stop()
	c:cooldown(8 + 1.5 * (os.clock() - started))
end

-- Runs by itself; what you hit is where it goes.
Fire["One Spark"] = function(c)
	local at = c:spot(45)
	local spark = c:minion({
		at = at,
		time = 3.3,
		health = 15,
		proof = "Fire",
		speed = 22,
		size = 3,
		goal = "stay",
		tag = "spark",
		look = "spark",
	})
	local tall, burned = 1, {} :: { [Model]: boolean }
	local started, bitten = os.clock(), 0
	c:every(0.1, 30, function(i)
		if not spark.alive then
			return false
		end
		local last = lastHit[c.caster]
		local prey = if last and last.at > started and World.living(last.target) then last.target else nil
		if not prey then
			local near = c:enemies(spark.at, 50)
			prey = near[1]
			for _, target in near do
				if c:layers(target, "Fire") > 0 and not burned[target] then
					prey = target
					break
				end
			end
		end
		local food = fuels(c, spark.at, 14)[1]
		local goal = if prey then c:at(prey) else nil
		if food and tall < 6 then
			goal = food.at
		end
		spark.data.goal = goal or spark.at
		local eaten = eat(c, spark.at, 3)
		if eaten > 0 then
			tall = math.min(6, tall + eaten)
			c:tell("steer", { thing = spark.id, at = Vector3.new(tall, 0, 0) })
		end
		if os.clock() - bitten >= 0.4 then
			for _, target in c:enemies(spark.at, 3 + tall) do
				bitten = os.clock()
				burned[target] = true
				singe(c, target, 5 + 2 * tall, { look = "hit" })
			end
		end
		if i == 30 then
			local middle = c:floor(spark.at + UP)
			c:stop(spark)
			local beats = 0
			c:zone({
				at = middle,
				radius = 5 + tall,
				time = 5,
				every = 0.25,
				height = 14,
				tag = "whirl",
				look = "whirl",
				onTick = function(target)
					singe(c, target, 4)
				end,
				onBeat = function()
					beats += 1
					kindle(c, middle, 5 + tall)
					for target in burned do
						-- a player is dragged for less than a second
						if World.living(target) and (beats <= 3 or not Players:GetPlayerFromCharacter(target)) then
							if (c:at(target) - middle).Magnitude < 45 then
								c:pull(target, middle + UP * 2, 45, 0.25)
							end
						end
					end
				end,
			})
		end
		return true
	end)
end

-- Smoke that hides you, and lights all at once.
Fire["Flashover"] = function(c)
	local at = c:spot(35)
	local born = os.clock()
	local smoke: Thing
	local function light(share: number)
		if not smoke.alive then
			return
		end
		c:stop(smoke, "lit")
		c:burst({ at = at + UP * 3, radius = 14, damage = 45 * share, layers = 2, lift = 22 * share, look = "flash" })
	end
	smoke = c:zone({
		at = at,
		radius = 12,
		time = 6,
		every = 0.2,
		tag = "smoke",
		look = "smoke",
		onAlly = function(ally)
			c:hide(0.5, ally)
		end,
		onShot = function(shot: any)
			if World.hostile(c.caster, shot.caster) then
				shot.home = nil
				if shot.cast.kind == "Fire" then
					light(math.clamp((os.clock() - born) / 1.5, 0.3, 1))
				end
			end
		end,
		onBeat = function(zone)
			local thick = math.clamp((os.clock() - born) / 1.5, 0.3, 1)
			for _, tag in { "fuel", "whirl", "ring", "spark", "cinder" } do
				for _, flame in c:find(tag) do
					if touches(flame, at, 10) then
						if flame.owner == c.caster then
							zone.data.lit = true
						elseif World.hostile(c.caster, flame.owner) then
							light(thick) -- a stranger's fire does not wait until it is thick
							return
						end
					end
				end
			end
			if zone.data.lit and thick >= 1 then
				light(1)
			end
		end,
	})
	c:recast(6, function()
		smoke.data.lit = true
	end)
end

-- Every step burns; a closed loop burns shut.
Fire["Running Fire"] = function(c)
	c:buff({ time = 2, speed = 1.6, look = "run" })
	local points, trail = { c:floor(c.root.Position) }, {} :: { Thing }
	local function shut(loop: { Vector3 })
		local middle, around = Loop.measure(loop)
		local caught = {}
		for _, target in c:enemies(middle, around / 2) do
			if Loop.inside(loop, c:at(target)) then
				caught[target] = true
				c:pull(target, middle + UP * 2, 60, 0.4)
			end
		end
		for _, piece in trail do
			c:stop(piece, "eaten")
		end
		c:tell("race", { at = middle, points = loop, time = 0.45, radius = around / 6 })
		c:after(0.45, function()
			local damage = 50 - 25 * math.clamp((around - 25) / 40, 0, 1) -- small and hot, or large and cooler
			for target in caught do
				c:hit(target, damage, { layers = 2, lift = 18 }, middle)
			end
			c:tell("meet", { at = middle, radius = 9 })
			kindle(c, middle, 9)
			ground(c, middle, 8, 6)
		end)
	end
	c:every(0.05, 40, function(i)
		local now = c:floor(c.root.Position)
		local last = points[#points]
		if ((now - last) * FLAT).Magnitude >= 3.5 then
			table.insert(points, now)
			table.insert(trail, ground(c, last, 1.6, 5, now))
			local loop = Loop.closed(points, 2.5, 4)
			if loop then
				shut(loop)
				return false
			end
		end
		if i == 40 and #points >= 6 and ((now - points[1]) * FLAT).Magnitude <= 15 then
			shut(points)
		end
		return true
	end)
end

-- Brawler -------------------------------------------------------------------------------------------------------------

Fire["Fan the Flames"] = function(c)
	c:dash({ distance = 15, time = 0.28, up = 26, radius = 5, damage = 8, look = "leap" })
	local blows = 0
	c:buff({
		time = 8, -- five blows take the slowest weapon 3.6 s
		look = "fan",
		onHit = function(target, _, kind)
			if kind ~= "weapon" then
				return
			end
			blows += 1
			local blue = blows >= 4
			local at = c:at(target)
			local move = (at - c.root.Position) * FLAT
			local dir = if move.Magnitude > 0.5 then move.Unit else c:flat()
			local far, damage = 10 + 5 * math.min(blows, 6), 10 + 4 * math.min(blows, 6)
			local look = if blue then "tongueBlue" else "tongue"
			local function lick(from: Vector3, to: Vector3)
				for _, other in c:line({ from = from, to = to, width = 4, look = look }) do
					singe(c, other, if other == target then damage * 0.35 else damage, { look = "hit" })
				end
				kindle(c, (from + to) / 2, (to - from).Magnitude / 2)
			end
			local wall = World.ray(at, dir * far)
			lick(at, at + dir * far)
			if wall then
				local side = dir:Cross(UP)
				local foot = wall.Position - dir
				lick(foot, foot + side * 10)
				lick(foot, foot - side * 10)
			end
			if blue then
				local stop = World.ray(at, dir * 40)
				ground(c, at, 2.5, 5, if stop then stop.Position - dir else at + dir * 40)
			end
		end,
	})
end

Fire["Backdraft"] = function(c)
	local from: { Vector3 } = {}
	for _, tag in { "fuel", "ring" } do
		for _, thing in c:find(tag, c.root.Position, 90, true) do
			if #from < 12 then
				table.insert(from, (thing.at + (thing.data.to or thing.at)) / 2)
				c:stop(thing, "eaten")
			end
		end
	end
	for _, ally in c:allies(c.root.Position, 60) do
		if #from < 12 and c:take(ally, 5, "Fire") > 0 then
			table.insert(from, c:at(ally))
		end
	end
	local struck: { [Model]: number } = {}
	for _, at in from do
		for _, target in c:line({ from = at + UP * 2.5, to = c.root.Position, width = 2.5, look = "home" }) do
			struck[target] = (struck[target] or 0) + 1
			if struck[target] <= 4 then
				c:hit(target, 8)
			end
		end
	end
	c:after(0.4, function()
		if #from > 0 then
			c:heal(c.caster, 4 * #from)
		end
		blast(c, {
			radius = 10 + 0.8 * #from,
			damage = 15 + 5 * #from,
			layers = 2,
			lift = 34,
			push = 10,
			look = "updraft",
			each = function(target) -- they hang near the top: time to see it and follow with the next ability
				local humanoid = target:FindFirstChildOfClass("Humanoid")
				local tough = Players:GetPlayerFromCharacter(target) or (humanoid and humanoid.MaxHealth >= BIG)
				local hang = if tough then 0.4 else 1.2
				c:after(0.3, function()
					c:push(target, Vector3.zero, hang)
				end)
			end,
		})
	end)
end

-- Ranged --------------------------------------------------------------------------------------------------------------

Fire["Flicked Sun"] = function(c)
	c:shot({
		speed = 140,
		range = 100,
		radius = 1.5,
		damage = 8,
		look = "sun",
		onEnd = function(at, shot)
			blast(shot.cast, { at = at, radius = 10, damage = 35, layers = 2, push = 26, lift = 16, look = "sunburst" })
		end,
	})
end

Fire["Ash Phoenix"] = function(c)
	local burned: { [Model]: boolean } = {}
	local count = 0
	c:shot({
		from = c.root.Position + c:flat() * 2,
		dir = c:flat(),
		speed = 70,
		range = 60,
		radius = 3,
		damage = 14,
		layers = 2,
		through = 99,
		look = "bird",
		onHit = function(target)
			if not burned[target] then
				burned[target] = true
				count += 1
			end
		end,
		onEnd = function(at)
			local ash = c:floor(at)
			ground(c, ash, 5, 6)
			local here: { [Model]: boolean } = {}
			for _, target in c:enemies(ash, 3) do
				here[target] = true
			end
			local size = 1 + 0.25 * math.min(count, 6)
			c:every(0.1, 11, function(i)
				for _, target in c:enemies(ash, 3) do
					if not here[target] then -- stepped on it: it stays dead
						c:tell("trodden", { at = ash })
						return false
					end
				end
				if i == 11 then
					local from = ash + UP * 3
					local move = c.root.Position - from
					c:shot({
						from = from,
						dir = if move.Magnitude > 1 then move.Unit else UP,
						speed = 75,
						range = math.max(move.Magnitude, 4),
						radius = 3 * size,
						damage = 14 * size,
						layers = 2,
						through = 99,
						size = size,
						look = "bird",
					})
				end
				return true
			end)
		end,
	})
end

-- Assassin ------------------------------------------------------------------------------------------------------------

-- For a moment you slip through the enemies on this way. A body at lunge speed would ram them many studs along.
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

Fire["Snuffed Out"] = function(c)
	local target = c:target(30)
	local move = if target then c:at(target) - c.root.Position else c:flat() * 20
	if move.Y < 4 then -- only a thrown enemy is worth leaving the ground for (Backdraft lifts them 8)
		move *= FLAT
	end
	local dir = if move.Magnitude > 0.5 then move.Unit else c:flat()
	local distance = math.clamp(move.Magnitude - 1, 6, 30)
	slip(c, dir * distance, 0.6)
	local hits = c:dash({
		dir = dir,
		distance = distance,
		time = distance / 130,
		radius = 4.5,
		stopOnHit = target == nil, -- others on the way do not stop a lunge at the enemy you aim at
		onHit = function() end,
		look = "lunge",
	})
	local prey = if target and table.find(hits, target) then target else hits[1]
	if not prey then
		return
	end
	-- Through them and out behind, turned to face them; a very large body or a wall at their back keeps you in front.
	local at, size = c:at(prey), prey:GetExtentsSize()
	local way = dir * FLAT
	way = if way.Magnitude > 0.1 then way.Unit else c:flat()
	local behind = World.short(at, way * 5)
	if math.max(size.X, size.Z) < 12 and (behind - at).Magnitude >= 3.5 then
		local goal = Vector3.new(behind.X, math.max(at.Y, c.root.Position.Y), behind.Z)
		c.caster:PivotTo(CFrame.lookAlong(goal, -way))
		c.root.AssemblyLinearVelocity = Vector3.zero
	end
	local layers = c:layers(prey, "Fire")
	if layers > 0 then
		local damage = 20 * layers
		c:tell("snuff", { base = "hit", target = prey, from = c.root.Position, damage = damage })
		c:after(0.18, function() -- the flames go dark first, then the burst
			if c:hit(prey, damage, { layers = 0, look = "" }) > 0 then
				c:take(prey, layers, "Fire")
				if not World.living(prey) then
					c:cooldown(0) -- a kill makes it ready for the next one
				end
			end
		end)
	elseif c:hit(prey, 8, { layers = 3 }) > 0 then
		c:cooldown(1)
	end
end

-- Tank ----------------------------------------------------------------------------------------------------------------

Fire["Too Hot to Touch"] = function(c)
	local started = os.clock()
	local last = c:floor(c.root.Position)
	local function stage(): number
		return math.min(3, 1 + math.floor((os.clock() - started) / 1.67))
	end
	c:zone({
		host = c.caster,
		radius = 11,
		time = 5,
		every = 0.25,
		tag = "aura",
		look = "heat",
		onTick = function(target)
			local move = (c:at(target) - c.root.Position) * FLAT
			local close = 1 - math.min(move.Magnitude / 13, 0.85)
			singe(c, target, (2 + 2 * stage()) * close)
			local going = c.root.AssemblyLinearVelocity * FLAT
			if move.Magnitude > 0.5 and move.Magnitude < 8 and going.Magnitude > 4 and going:Dot(move) > 0 then
				c:push(target, move.Unit * 24, 0.2)
			end
		end,
		onShot = function(shot)
			if shot.alive and World.hostile(c.caster, shot.caster) then
				shot.alive = false
				c:tell("shotEnd", { at = shot.at, shot = shot.id })
				c:tell("ash", { at = shot.at })
			end
		end,
		onBeat = function()
			local now = c:floor(c.root.Position)
			kindle(c, now, 6)
			if stage() == 3 and ((now - last) * FLAT).Magnitude > 4 then
				ground(c, last, 2.5, 9 - (os.clock() - started), now)
				last = now
			elseif stage() < 3 then
				last = now
			end
		end,
	})
end

-- Support -------------------------------------------------------------------------------------------------------------

Fire["Pass the Torch"] = function(c)
	local seen: { [Model]: boolean } = { [c.caster] = true }
	local chain, last = 0, c.caster
	local function carry(who: Model)
		c:buff({ target = who, time = 6, power = 1.25 + 0.05 * chain, look = "torch" })
	end
	local function ready()
		local held = c:zone({ host = last, radius = 2, time = 8, tag = "torch", look = "waiting" })
		c:recast(8, function(again)
			local from = if World.living(last) then again:at(last) else again.root.Position
			c:stop(held)
			local prey = again:target(80) or again:enemies(again.aim, 12)[1]
			local at = if prey then again:at(prey) else again:spot(60)
			again:tell("strike", { from = from, at = at, time = 0.25 })
			again:after(0.25, function()
				if prey and World.living(prey) then
					again:hit(prey, 20 + 10 * chain, { layers = 3, lift = 14 })
				end
				blast(again, { at = at, radius = 6, damage = 8, look = "spray" })
			end)
		end)
	end
	carry(c.caster)
	c:every(0.35, 12, function(i)
		local next_
		for _, ally in c:allies(c.root.Position, 60) do
			if not seen[ally] and World.sees(c.root.Position, ally, 1.5) then
				next_ = ally
				break
			end
		end
		if next_ then
			seen[next_] = true
			chain += 1
			c:tell("leapOn", { from = c:at(last), at = c:at(next_), time = 0.3 })
			last = next_
			carry(next_)
			return true
		end
		if i > 1 then
			ready()
			return false
		end
		-- alone: weapon, enemy, back, three times
		local prey = c:target(60) or c:enemies(c.root.Position, 40)[1]
		if not prey then
			ready()
			return false
		end
		c:every(0.4, 4, function(round)
			if round == 4 or not World.living(prey) then
				ready()
				return false
			end
			chain += 1
			c:tell("leapOn", { from = c.root.Position, at = c:at(prey), time = 0.18, back = true })
			c:after(0.18, function()
				c:hit(prey, 8 + 2 * round)
			end)
			return true
		end)
		return false
	end)
end

-- Controller ----------------------------------------------------------------------------------------------------------

Fire["One Way Out"] = function(c)
	local at = c:spot(45)
	local radius, gap = 16, math.cos(math.rad(26))
	local was: { [Model]: number } = {}
	local burnt: { [Model]: number } = {}
	local open = Vector3.zero -- the first beat sets it
	c:zone({
		at = at,
		radius = radius,
		time = 6,
		every = 0.1,
		tag = "ring",
		look = "ring",
		onBeat = function(zone)
			local want = (c.aim - at) * FLAT
			if want.Magnitude > 1.5 and want.Unit:Dot(open) < 0.999 then
				open = want.Unit
				c:tell("steer", { thing = zone.id, at = open })
			end
			for _, target in c:enemies(at, radius + 6) do
				local move = (c:at(target) - at) * FLAT
				local far, before = move.Magnitude, was[target]
				was[target] = far
				local through = before ~= nil and (before < radius) ~= (far < radius)
				if math.abs(far - radius) > 1.8 and not through or far < 0.1 or move.Unit:Dot(open) > gap then
					continue
				end
				if os.clock() - (burnt[target] or 0) > 0.7 then
					burnt[target] = os.clock()
					c:hit(target, 18, { layers = 2 })
				end
			end
		end,
	})
end

-- Trickster -----------------------------------------------------------------------------------------------------------

Fire["Hot Coal"] = function(c)
	local function flick(by: Cast, force: number)
		local left = 4
		local carry: (holder: Model, from: Model?) -> ()
		local function pop(at: Vector3)
			blast(by, {
				at = at,
				radius = 9 + 2 * force,
				damage = 30 * force,
				layers = 3,
				lift = 34,
				look = "fountain",
			})
		end
		function carry(holder, from)
			local got, passed = os.clock(), false
			by:zone({
				host = holder,
				radius = 3,
				time = left,
				every = 0.1,
				tag = "coal",
				look = "coalOn",
				onBeat = function(zone)
					local age = os.clock() - got
					if passed or age < 0.4 then
						return
					end
					local function pass(to: Model)
						passed = true
						left -= age
						c:stop(zone, "passed")
						if to ~= c.caster then
							carry(to, holder)
							return
						end
						-- home again: safe, and once more, larger
						if force > 1 then
							c:heal(c.caster, 10)
							return
						end
						local kept = c:buff({ time = 8, look = "coalKept" })
						c:recast(8, function(again)
							kept.stop()
							flick(again, 1.5)
						end)
					end
					for _, other in by:enemies(zone.at, 4.5) do
						if other ~= holder and (other ~= from or age > 1) then
							pass(other)
							return
						end
					end
					if age > 1 and (c.root.Position - zone.at).Magnitude < 5 then
						pass(c.caster)
					end
				end,
				onEnd = function(zone)
					if not passed then
						pop(zone.at)
					end
				end,
			})
		end
		by:shot({
			speed = 90,
			range = 55,
			radius = 1.8,
			damage = 5,
			size = force,
			look = "coal",
			onEnd = function(at, _, target)
				if target and World.living(target) then
					carry(target)
					return
				end
				-- it lies there: the first to touch it has it
				by:zone({
					at = by:floor(at),
					radius = 3,
					time = 4,
					every = 0.1,
					tag = "coal",
					look = "coalLies",
					onEnter = function(who, zone)
						if zone.alive then
							by:stop(zone, "passed")
							carry(who)
						end
					end,
				})
			end,
		})
	end
	flick(c, 1)
end

-- Summoner ------------------------------------------------------------------------------------------------------------

Fire["Cinderlings"] = function(c)
	local all: { Thing } = {}
	local lit: { [Model]: boolean } = {}
	local ending = false
	local function alive(): { Thing }
		local list = {}
		for _, one in all do
			if one.alive then
				table.insert(list, one)
			end
		end
		return list
	end
	local function hatch(at: Vector3)
		table.insert(
			all,
			c:minion({
				at = at,
				time = 13,
				health = 8,
				proof = "Fire",
				speed = 24,
				size = 2.4,
				goal = "enemy",
				sight = 55,
				every = 0.7,
				tag = "cinder",
				look = "cinder",
				act = function(minion, target)
					if ending or not target or (c:at(target) - minion.at).Magnitude > 7 then
						return
					end
					local cold = c:layers(target, "Fire") == 0
					c:tell("hop", { thing = minion.id, at = c:at(target) })
					if singe(c, target, 5, { look = "hit" }) > 0 and cold and not lit[target] and #alive() < 8 then
						lit[target] = true
						hatch(c:at(target))
					end
				end,
			})
		)
	end
	local at = c:spot(40)
	c:tell("sow", { at = at, time = 0.35 })
	c:after(0.35, function()
		for i = 1, 3 do
			hatch(at + CFrame.Angles(0, i * math.pi * 2 / 3, 0).LookVector * 4)
		end
	end)
	c:after(10, function()
		ending = true
		c:every(0.1, 14, function(i)
			local list = alive()
			if #list == 0 then
				return false
			end
			local middle = c:spot(60)
			for k, one in list do
				one.data.goal = middle + CFrame.Angles(0, k * math.pi * 2 / #list + i * 0.15, 0).LookVector * 6
			end
			if i == 14 then
				local sum = Vector3.zero
				for _, one in list do
					sum += one.at
					c:stop(one, "burnt")
				end
				local spot = c:floor(sum / #list + UP)
				blast(
					c,
					{ at = spot + UP, radius = 11, damage = 10 + 4 * #list, layers = 2, lift = 20, look = "fountain" }
				)
				ground(c, spot, 10, 6)
			end
			return true
		end)
	end)
end

-- Counter -------------------------------------------------------------------------------------------------------------

Fire["Short Fuse"] = function(c)
	local struck = 0
	local function fuse(at: Vector3, damage: number)
		local from, to = c:floor(c.root.Position), c:floor(at + UP)
		c:tell("hiss", { from = from, at = to, time = 0.4 })
		c:after(0.4, function()
			ground(c, from, 1.6, 4, to)
			blast(c, { at = to + UP * 1.5, radius = 5, damage = damage, layers = 2, lift = 18, look = "crack" })
		end)
	end
	c:guard({
		time = 1.5,
		keep = 0.5,
		look = "fuse",
		onBlock = function(attacker, damage)
			struck += 1
			if attacker and struck <= 8 then
				fuse(c:at(attacker), damage)
			end
		end,
	})
	c:after(1.5, function()
		if struck == 0 then
			c:tell("stamp", { at = c:floor(c.root.Position), radius = 5 })
			fuse(c:spot(45), 20)
		end
	end)
end

-- Utility -------------------------------------------------------------------------------------------------------------

Fire["Kettle Kick"] = function(c)
	for left = 2, 0, -1 do
		blast(c, { at = c.root.Position - UP * 2, radius = 7, damage = 8, push = 16, look = "stamp" })
		local at, fallen = c:dive(500)
		if not at then
			return
		end
		local far = math.clamp(fallen / 70, 0.15, 1)
		local radius = 10 + 4 * far
		local thrown = left > 0 and eat(c, at, radius * 0.4) > 0 -- burning ground throws you up again
		blast(c, {
			at = at + UP,
			radius = radius,
			damage = 15 + 16 * far,
			lift = 14 + 14 * far,
			push = 14,
			layers = 2,
			look = "meteor",
		})
		if not thrown then
			ground(c, at, radius * 0.6, 4)
			return
		end
	end
end

return Fire

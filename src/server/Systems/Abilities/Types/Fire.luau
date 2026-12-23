--!strict
-- What each Fire ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Burning ground is a zone with the tag "fuel": Kiln, Smother, the hound and Ash Double look for it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Casting = require(ReplicatedStorage.Shared.Abilities.Casting)
local Cast = require(script.Parent.Parent.Cast)

type Cast = Cast.Cast

local Fire: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis

-- Ground that burns whoever stands on it.
local function burning(c: Cast, at: Vector3, radius: number, time: number, look: string?): Cast.Thing
	return c:zone({ at = at, radius = radius, time = time, tag = "fuel", every = 0.6, damage = 3, look = look })
end

-- Burning places and burning bodies near a point: where a flame can be taken from.
local function flames(c: Cast, at: Vector3, radius: number): ({ Cast.Thing }, { Model })
	local bodies = {}
	for _, target in c:enemies(at, radius) do
		if c:layers(target, "Fire") > 0 then
			table.insert(bodies, target)
		end
	end
	return c:find("fuel", at, radius), bodies
end

-- In hand it grows. Thrown: a comet, and a big one bursts. Lobbed: always bursts, and leaves the ground burning.
Fire["Ember Bolt"] = function(c)
	local big, style = c.charge, Casting.style(c.weapon)
	local lob = c.how == "lob"
	local from = c:hand()
	local function land(at: Vector3, shot: Cast.Shot) -- the shot's own cast: a reflected one belongs to someone else
		if lob or big > 0.35 then
			local radius = (if lob then 5 + 6 * big else 4 + 7 * big) * style.size
			shot.cast:burst({ at = at, radius = radius, damage = 10 + 16 * big, push = 26 * big, lift = 14 * big })
			if lob then
				burning(shot.cast, c:floor(at), radius * 0.7, 5, "crater")
			end
		end
	end
	if lob then
		local spot = c:spot(Casting.LOB * style.range)
		local time = 0.6 + (spot - from).Magnitude / 90
		local throw = Casting.lobSpeed(from, spot, time, 90)
		c:shot({
			from = from,
			dir = throw,
			speed = throw.Magnitude,
			gravity = 90,
			range = throw.Magnitude * (time + 0.6),
			radius = 1.4,
			size = 1 + 1.6 * big,
			damage = 8,
			look = "bolt",
			onEnd = land,
		})
	else
		c:shot({
			from = from,
			speed = (135 - 35 * big) * style.speed,
			range = 130 * style.range,
			radius = (1.1 + big) * style.size,
			size = (1 + 1.6 * big) * style.size,
			damage = 11 + 5 * big,
			push = 10,
			through = if big > 0.35 then 0 else style.pierce, -- a big one bursts on the first body instead
			look = "bolt",
			onEnd = land,
		})
	end
end

-- Sticks to the first body or wall; grows brighter; bursts when told, or by itself.
Fire["Clinging Coal"] = function(c)
	c:shot({
		speed = 95,
		range = 70,
		damage = 3,
		layers = 0,
		look = "coal",
		onEnd = function(at: Vector3, _: Cast.Shot, target: Model?)
			local born = os.clock()
			local coal: Cast.Thing
			local done = false
			local function bloom()
				if done then
					return
				end
				done = true
				local age = math.clamp((os.clock() - born) / 6, 0, 1)
				c:burst({
					at = coal.at,
					radius = 5 + 6 * age,
					damage = 12 + 20 * age,
					layers = 1 + math.floor(age * 2.5),
					push = 20,
					look = "bloom",
				})
			end
			local fast = 0
			coal = c:zone({
				at = at,
				host = target,
				radius = 2,
				time = 6,
				every = 0.1,
				look = "stuck",
				onBeat = function(zone: Cast.Thing)
					-- Whoever carries it can shake it off: a roll or a dash is faster than any run.
					local root = target and target.PrimaryPart
					local speed = if root then (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude else 0
					fast = if speed > 45 then fast + 1 else 0
					if fast >= 2 and os.clock() - born > 0.4 and not done then
						done = true
						c:stop(zone, "break")
					end
				end,
				onEnd = bloom,
			})
			c:recast(6, function()
				c:stop(coal, "go")
			end)
		end,
	})
end

-- A burning line across your aim. Fire of your own that flies through it grows.
Fire["Ploughed Flame"] = function(c)
	local dir = c:flat()
	local side = dir:Cross(UP)
	local middle = c:spot(16)
	if (middle - c.root.Position).Magnitude < 6 then
		middle = c:front(6)
	end
	local a, b = c:floor(middle - side * 11), c:floor(middle + side * 11)
	c:wait(0.2)
	c:zone({
		at = a,
		to = b,
		radius = 1.8,
		time = 5,
		tag = "fuel",
		every = 0.45,
		damage = 6,
		height = 5,
		look = "curtain",
		onShot = function(shot: Cast.Shot)
			if shot.caster == c.caster and shot.cast.kind == "Fire" then
				shot.damage *= 1.5
				shot.cast:tell("stoked", { at = shot.at })
			end
		end,
	})
end

-- A blast under the feet, a look down from high above, a fall onto the chosen place that hits harder from higher up. On an enemy's head: once more.
Fire["Kettle Kick"] = function(c)
	local left = 3
	local function leap(again: Cast)
		left -= 1
		again:burst({ at = again.root.Position - UP * 2, radius = 7, damage = 8, push = 16, look = "stamp" })
		again:count(nil)
		local at, fallen = again:dive(60)
		if not at then
			return
		end
		local far = math.clamp(fallen / 70, 0.15, 1)
		local radius = 10 + 4 * far
		local under = again:enemies(at, 5)
		again:burst({
			at = at,
			radius = radius,
			damage = 15 + 16 * far,
			lift = 14 + 14 * far,
			push = 14,
			layers = 2,
			look = "meteor",
		})
		burning(again, at, radius * 0.7, 4, "crater")
		if #under > 0 and left > 0 then
			again:count(tostring(left))
			c:recast(1.6, leap)
		end
	end
	leap(c)
end

-- Half a second of open arms: the first thing thrown at you goes in, and comes out again as breath.
Fire["Swallowed Blaze"] = function(c)
	local eaten = 0
	c:guard({
		time = 0.5,
		melee = false,
		ranged = true,
		look = "inhale",
		onBlock = function(_, damage)
			eaten += math.max(damage, 6)
			c:tell("swallow", { target = c.caster })
		end,
	})
	c:wait(0.52)
	if eaten > 0 then
		local size = math.min(eaten / 25, 1)
		for i = 1, 4 do
			c:cone({
				range = 16 + 12 * size,
				angle = 62,
				damage = 5 + 5 * size,
				push = 12,
				look = if i == 1 then "breath" else "",
			})
			c:wait(0.14)
		end
	else
		c:cooldown(20)
	end
end

-- A glint like loot. Monsters come to look; whoever steps on it burns.
Fire["False Treasure"] = function(c)
	local old = c.mem.treasure
	if old and old.alive then
		c:stop(old)
	end
	local at = c:floor(c.root.Position - c:flat() * 3)
	local trap = c:trap({
		at = at,
		radius = 5,
		arm = 0.7,
		time = 25,
		damage = 20,
		layers = 3,
		lift = 24,
		look = "treasure",
		onTrigger = function()
			burning(c, at, 5, 3)
		end,
	})
	c.mem.treasure = trap
	c:every(0.5, 50, function()
		if not trap.alive then
			return false
		end
		for _, target in c:enemies(at, 32) do
			if not Players:GetPlayerFromCharacter(target) then
				local humanoid = target:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid:MoveTo(at)
				end
			end
		end
		return nil
	end)
end

-- Runs to burning ground, eats the flame and brings its warmth back as mana.
Fire["Lantern Hound"] = function(c)
	local carrying, prey = 0, nil :: Cast.Thing?
	c:minion({
		at = c:front(4),
		time = 12,
		health = 5,
		proof = "Fire", -- it runs through flames to eat them
		speed = 26,
		size = 2.6,
		every = 0.2,
		look = "hound",
		act = function(hound)
			if carrying > 0 then
				hound.data.goal = c.root.Position
				if (hound.at - c.root.Position).Magnitude < 6 then
					for _, friend in c:allies(hound.at, 12) do
						c:mana(carrying, friend)
						c:tell("fed", { target = friend, from = hound.at })
					end
					carrying = 0
					hound.data.goal = nil
				end
				return
			end
			if not prey or not prey.alive then
				prey = c:find("fuel", hound.at, 45)[1]
			end
			if prey then
				hound.data.goal = c:floor(prey.at)
				if ((hound.at - prey.at) * Vector3.new(1, 0, 1)).Magnitude < 3.5 then
					c:tell("eat", { at = prey.at, radius = prey.radius })
					c:stop(prey)
					prey = nil
					carrying = 18
				end
			else
				hound.data.goal = nil
			end
		end,
	})
end

-- Every flame near you goes out and becomes smoke. More flames, more smoke.
Fire["Smother"] = function(c)
	local at = c:floor(c.root.Position)
	local places, bodies = flames(c, at, 30)
	c:tell("clap", { at = c.root.Position, radius = 30 })
	for _, thing in places do
		c:tell("snuff", { from = thing.at, at = at })
		c:stop(thing)
	end
	for _, target in bodies do
		c:tell("snuff", { from = c:at(target), at = at })
		c:take(target, 5, "Fire")
	end
	local fed = math.min(#places + #bodies, 6)
	c:zone({
		at = at,
		radius = 11 + 1.5 * fed,
		time = 5 + 0.4 * fed,
		every = 0.4,
		look = "smoke",
		onTick = function(target)
			c:mark(target, "dear", 0.6)
			c:slow(target, 0.75, 0.6)
		end,
		onAlly = function(target)
			c:hide(0.6, target)
		end,
	})
end

-- Your heart beats out loud. Weapon hits drive it; silence stops it.
Fire["Drumming Heart"] = function(c)
	local speed, last, nextBeat = 0, os.clock(), 0
	local buff
	buff = c:buff({
		time = 10,
		every = 0.05,
		speed = 1.1,
		look = "heart",
		onHit = function(_, _, kind)
			last = os.clock()
			if kind == "weapon" then
				speed = math.min(speed + 1, 6)
			end
		end,
		onTick = function()
			local now = os.clock()
			if now - last > 2.6 then
				buff.stop()
			elseif now >= nextBeat then
				nextBeat = now + 0.95 - 0.1 * speed
				c:burst({
					at = c.root.Position,
					radius = 7 + 0.5 * speed,
					damage = 4 + 0.5 * speed,
					look = "beat",
				})
			end
		end,
	})
end

-- A shell of cooled lava. What it soaks goes out again when it breaks or you break it.
Fire["Obsidian Crust"] = function(c)
	local guard = c:guard({
		time = 5,
		pool = 70,
		look = "crust",
		onEnd = function(_, soaked)
			if soaked > 0 and c:alive() then
				c:burst({
					at = c.root.Position,
					radius = 11,
					damage = 8 + math.min(soaked, 70) * 0.4,
					push = 34,
					lift = 12,
					layers = 2,
					look = "shell",
				})
			end
		end,
	})
	c:slow(c.caster, 0.75, 5)
	c:recast(5, function()
		guard.stop(true)
	end)
end

-- Hurts first, heals after; poison and bleeding burn away. A blow in between ends the rest.
Fire["Cautery"] = function(c)
	local friend = c:friend(25)
	if friend == c.caster then
		c:pay(6)
	end
	c:cleanse(friend)
	c:tell("palm", { target = friend })
	local buff
	local born = os.clock()
	buff = c:buff({
		target = friend,
		time = 6,
		every = 1,
		look = "seal",
		onTick = function()
			c:heal(friend, 6.5, "warm")
		end,
		onHurt = function()
			if os.clock() - born > 0.3 then
				buff.stop()
			end
		end,
	})
end

-- Eight seconds of white fire; afterwards the well is dry.
Fire["White Heat"] = function(c)
	c:burst({ at = c.root.Position, radius = 9, damage = 12, push = 30, look = "ignite" })
	c:buff({
		time = 8,
		speed = 1.2,
		power = 1.15,
		every = 0.45,
		look = "white",
		onHit = function(target, _, kind)
			if kind == "weapon" then
				c:add(target, 1)
				c:tell("sear", { target = target })
			end
		end,
		onTick = function()
			if c:grounded() and c.root.AssemblyLinearVelocity.Magnitude > 6 then
				burning(c, c:floor(c.root.Position), 2.6, 1.6, "step")
			end
		end,
		onEnd = function()
			c:mark(c.caster, "dry", 4)
			c:tell("spent", { target = c.caster })
		end,
	})
end

-- A burning ring in the sky. Held: small stones fall inside its circle, which follows the aim. Let go: the ring itself
-- comes down. Every flame around makes that one bigger.
Fire["Kiln of the Sky"] = function(c)
	local style = Casting.style(c.weapon)
	local reach = Casting.PLACE_REACH * style.range
	local at, ring = c:spot(reach), 11 * style.size
	local sky = UP * Casting.SKY
	local id = c.id
	c:tell("kiln", { thing = id, at = at, radius = ring, sky = at + sky, time = 6 })
	local since, fell = os.clock(), 0
	while c.held and c:alive() and not c.caster:GetAttribute("Stunned") do
		local dt = task.wait()
		local move = c:spot(reach) - at
		local far = Casting.PLACE_SPEED * dt
		at += if move.Magnitude > far then move.Unit * far else move
		if os.clock() - since > 0.45 + 0.34 * fell then
			fell += 1
			c:tell("steer", { thing = id, at = at, radius = ring, sky = at + sky })
			local turn, out = math.random() * math.pi * 2, math.sqrt(math.random()) * (ring - 3)
			local spot = c:floor(at + Vector3.new(math.cos(turn) * out, 0, math.sin(turn) * out))
			c:tell("stone", { from = at + sky, at = spot, radius = 5, time = 0.6 })
			c:after(0.6, function()
				c:burst({ at = spot, radius = 5, damage = 7, layers = 1, look = "stoneHit" })
			end)
		end
	end
	if not c:alive() or c.caster:GetAttribute("Stunned") then
		c:tell("kilnEnd", { thing = id, at = at })
		return
	end
	at = c:floor(at)
	local places, bodies = flames(c, at, 55)
	for _, thing in places do
		c:tell("rise", { from = thing.at, at = at + sky })
		c:stop(thing)
	end
	for _, target in bodies do
		c:tell("rise", { from = c:at(target), at = at + sky })
		c:take(target, 5, "Fire")
	end
	local fed = math.min(#places + 0.6 * #bodies, 6)
	local held = math.min((os.clock() - since) / 3, 1)
	local radius = (9 + 3 * held + 1.6 * fed) * style.size
	c:tell("fall", { thing = id, from = at + sky, at = at, radius = radius, time = 1.05 })
	c:wait(1.05)
	c:burst({
		at = at,
		radius = radius,
		damage = 22 + 6 * held + 5 * fed,
		layers = 2,
		lift = 18,
		slow = 0.6,
		look = "pour",
	})
	burning(c, at, radius * 0.7, 4, "molten")
end

-- Leaps to one enemy and strikes it like iron. The third blow on the same one cracks its armour.
Fire["Anvil Drop"] = function(c)
	local target = c:target(30)
	local goal = if target then c:at(target) else c:front(16)
	local move = (goal - c.root.Position) * Vector3.new(1, 0, 1)
	c:dash({
		dir = if move.Magnitude > 1 then move else nil,
		distance = math.clamp(move.Magnitude - 3, 1, 28),
		time = 0.34,
		up = 60,
		look = "leap",
	})
	local at = c:front(3)
	local landed = c:enemies(at, 6)
	local victim = if target and table.find(landed, target) then target else landed[1]
	c:tell("anvil", { at = if victim then c:at(victim) else at, target = victim, radius = 9 })
	if not victim then
		return
	end
	local count = if c.mem.anvil == victim then (c.mem.blows or 0) + 1 else 1
	c.mem.anvil, c.mem.blows = victim, count
	c:count(if count < 3 then tostring(count) else nil)
	if count >= 3 then
		c.mem.blows = 0
		c:breakGuard(victim)
		c:hit(victim, 42, { layers = 2, slow = 0.5, slowTime = 2, look = "crack" })
	else
		c:hit(victim, 26, { layers = 1, lift = -10, slow = 0.6, slowTime = 0.8 })
	end
end

-- A pool of slow flame. While you stay in it blows are softer and your own burns heal you.
Fire["Salamander's Bath"] = function(c)
	local buffs: { [Model]: Cast.Buff } = {}
	c:zone({
		at = c:floor(c.root.Position),
		radius = 8,
		time = 6,
		tag = "fuel",
		every = 0.5,
		damage = 2,
		look = "bath",
		onAlly = function(target)
			local buff = buffs[target]
			if buff and buff.alive then
				buff.ends = os.clock() + 0.7
			else
				buffs[target] = c:buff({ target = target, time = 0.7, armour = 0.65, look = "" })
			end
			local burns = c:layers(target, "Fire")
			c:heal(target, if burns > 0 then 2 + burns else 1.2, "warm")
			if burns > 0 then
				c:take(target, 1, "Fire")
			end
		end,
	})
end

-- A feather waits over an ally. If they would fall, it pays instead; a third of your life is the price.
Fire["Phoenix Debt"] = function(c)
	local friend = c:friend(50)
	local humanoid = friend:FindFirstChildOfClass("Humanoid")
	if not humanoid or c:marked(friend, "reborn") then
		c:tell("fizzle", { target = c.caster })
		c:cooldown(4)
		return
	end
	local saved = false
	local buff
	local function rise()
		if saved or not humanoid.Parent then
			return
		end
		saved = true
		c:mark(friend, "reborn", 60)
		humanoid.Health = math.max(humanoid.Health, 1)
		c:tell("wings", { target = friend, at = c:at(friend) })
		c:heal(friend, 30, "warm")
		if friend ~= c.caster then
			c:pay(humanoid.MaxHealth / 3)
		end
		c:guard({ target = friend, time = 1, look = "" })
		c:burst({ at = c:at(friend), radius = 9, damage = 10, push = 40, look = "" })
		buff.stop()
	end
	buff = c:buff({ target = friend, time = 8, look = "feather", lethal = rise })
end

-- Falls apart as ash and stands up again in the nearest flame.
Fire["Ash Double"] = function(c)
	local from = c.root.Position
	local best: Vector3?, score = nil, math.huge
	local places, bodies = flames(c, c.aim, 45)
	local function try(at: Vector3)
		local off = (at - c.aim).Magnitude
		if off < score and (at - from).Magnitude < 60 and (at - from).Magnitude > 5 then
			best, score = at, off
		end
	end
	for _, thing in places do
		try(thing.at)
	end
	for _, target in bodies do
		local away = (c:at(target) - from) * Vector3.new(1, 0, 1)
		try(c:at(target) + (if away.Magnitude > 0.1 then away.Unit else c:flat()) * 4)
	end
	local to = best or (from - c:flat() * 14)
	c:tell("flare", { at = c:floor(to), radius = 4 })
	c:zone({
		at = c:floor(from),
		radius = 4,
		time = 1.6,
		every = 0.3,
		look = "ash",
		onEnter = function(target)
			c:hit(target, 8, { slow = 0.55, slowTime = 1.5 })
			c:silence(target, 1)
		end,
	})
	c:hide(0.4)
	c:wait(0.16)
	c:blink(to, "ashstep")
end

-- Two weights on cords. Press as they cross to swing them wider.
Fire["Poi Storm"] = function(c)
	local wide, born = 0, os.clock()
	local crossing = 0.28
	local zone = c:zone({
		host = c.caster,
		radius = 11,
		time = 1.7,
		every = crossing,
		look = "poi",
		onBeat = function(ring: Cast.Thing)
			for _, target in c:enemies(ring.at, 11 + 2 * wide) do
				-- The weights fly in a ring: nobody is hit who stands right against you.
				if ((c:at(target) - ring.at) * Vector3.new(1, 0, 1)).Magnitude > 3 then
					c:hit(target, 6 + wide, { push = 5 })
				end
			end
		end,
	})
	local function listen()
		c:recast(1.6 - (os.clock() - born), function()
			local beat = ((os.clock() - born) % crossing) / crossing
			if zone.alive and (beat < 0.35 or beat > 0.65) and wide < 3 then
				wide += 1
				c:tell("wider", { target = c.caster, radius = 11 + 2 * wide })
			end
			if zone.alive and os.clock() - born < 1.4 then
				listen()
			end
		end)
	end
	listen()
end

-- Cracks that say nothing, then a column of fire.
Fire["Sleeping Vent"] = function(c)
	local at = c:spot(55)
	c:tell("cracks", { at = at, radius = 7, time = 1.5 })
	c:wait(1.5)
	local burnt = {}
	for _, target in c:enemies(at, 7) do
		burnt[target] = c:layers(target, "Fire")
	end
	c:burst({
		at = at,
		radius = 7,
		damage = 32,
		layers = 2,
		lift = 62,
		look = "vent",
		each = function(target)
			if (burnt[target] or 0) > 0 then
				c:push(target, UP * (20 + 8 * burnt[target]), 0.3)
			end
		end,
	})
	burning(c, at, 5, 3, "step")
end

-- A red bundle that hops from one to the next, cracking.
Fire["Nian's Bane"] = function(c)
	local people = 0
	local hopped = 0
	local seen: { [Model]: number } = {}
	local function hop(from: Vector3, at: Vector3, victim: Model?)
		local time = 0.36
		local throw = (at - from) / time + UP * (90 * time / 2)
		c:tell("bundle", { from = from, at = at, time = time, velocity = throw })
		c:wait(time)
		if victim then
			at = c:at(victim)
		end
		c:burst({ at = at, radius = 5, damage = if hopped == 0 then 11 else 8, lift = 12, look = "cracker" })
		hopped += 1
		local body = victim and victim:FindFirstChildOfClass("Humanoid")
		if victim and body then
			seen[victim] = (seen[victim] or 0) + 1
			if Players:GetPlayerFromCharacter(victim) then
				people += 1
			elseif body.MaxHealth <= 150 then
				c:push(victim, (at - c.root.Position).Unit * 40, 0.3)
			end
		end
		if hopped >= 6 or people >= 2 then
			return
		end
		local next_, fewest = nil, 3
		for _, target in c:enemies(at, 26) do
			local times = seen[target] or 0
			if target ~= victim and times < fewest then
				next_, fewest = target, times
			end
		end
		if next_ then
			hop(at, c:at(next_), next_)
		end
	end
	local target = c:target(50)
	hop(c.root.Position + UP, if target then c:at(target) else c:spot(30), target)
end

return Fire

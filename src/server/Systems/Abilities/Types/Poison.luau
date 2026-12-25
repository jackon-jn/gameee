--!strict
-- What each Poison ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)

local Poison: { [string]: (Cast.Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local FULL = 5 -- Dose at which the slow death starts; "poisoned" stands for it afterwards

local function isPlayer(target: Model): boolean
	return Players:GetPlayerFromCharacter(target) ~= nil
end

-- Dose on a body: one that is already dying of it counts as full.
local function dose(c: Cast.Cast, target: Model): number
	return if c:marked(target, "poisoned") then FULL else c:layers(target)
end

-- Sends monsters somewhere. Players walk where they want.
local function lure(target: Model, to: Vector3)
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if humanoid and not isPlayer(target) then
		humanoid:MoveTo(to)
	end
end

-- One dart, no sound to speak of. From hiding the tip goes in deeper.
Poison["Reed Dart"] = function(c)
	local hidden = c.caster:GetAttribute("Hidden") ~= nil
	c:shot({
		from = c.root.Position + UP * 1.6,
		speed = 170,
		range = 130,
		radius = 0.9,
		damage = 4,
		layers = if hidden then 2 else 1,
		look = "dart",
	})
end

-- Two stinging slaps. A friend in the way is woken up instead.
Poison["Nettle Slap"] = function(c)
	for i = 1, 2 do
		c:cone({ range = 9, angle = 120, damage = 6, look = if i == 1 then "slap" else "slapback" })
		if i == 1 then
			for _, ally in c:allies(c:front(4), 6) do
				if ally == c.caster then
					continue
				end
				c:cleanse(ally)
				c:buff({ target = ally, time = 2, speed = 1.25, look = "awake" })
			end
			c:wait(0.18)
		end
	end
end

-- Four fat balls that wait. A shot sets them off as well.
Poison["Puffball Patch"] = function(c)
	local across = c:flat():Cross(UP)
	local middle = c:spot(16)
	for i = 1, 4 do
		local at = c:floor(middle + across * ((i - 2.5) * 6) + c:flat() * (if i % 2 == 0 then 3 else -1))
		local function smoke()
			c:zone({
				at = at,
				radius = 6,
				time = 2,
				look = "spores",
				onEnter = function(target)
					c:hit(target, 3, { look = "" })
				end,
				onTick = function(target)
					c:slow(target, 0.8, 0.7)
				end,
			})
		end
		local ball = c:trap({
			at = at,
			radius = 3.5,
			arm = 0.6,
			time = 20,
			look = "puffball",
			onTrigger = function()
				smoke()
			end,
		})
		ball.onShot = function(_, thing)
			c:stop(thing, "go")
			smoke()
		end
	end
end

-- A long wet jump. The skin stays poisonous for a moment.
Poison["Frog Leap"] = function(c)
	c:buff({
		time = 2.4,
		look = "skin",
		onHurt = function(attacker)
			if attacker then
				c:tell("sting", { target = attacker })
				c:add(attacker, 1)
			end
		end,
	})
	c:dash({ distance = 30, time = 0.45, up = 44, look = "leap" })
end

-- Loud on purpose: monsters come for you, and hitting you is a mistake.
Poison["Warning Colours"] = function(c)
	c:buff({
		time = 5,
		armour = 0.6,
		look = "bands",
		onTick = function()
			for _, target in c:enemies(c.root.Position, 35) do
				lure(target, c.root.Position)
			end
		end,
		onHurt = function(attacker)
			if attacker and (c:at(attacker) - c.root.Position).Magnitude < 16 then
				c:tell("sting", { target = attacker })
				c:add(attacker, 1)
			end
		end,
	})
end

-- Two thin jets at eye height.
Poison["Spitting Hood"] = function(c)
	c:volley(2, 3, 0.05, {
		from = c.root.Position + UP * 1.8,
		speed = 110,
		range = 34,
		radius = 1.4,
		damage = 9,
		look = "jet",
		onHit = function(target)
			if not c:marked(target, "spat") then
				c:mark(target, "spat", 1)
				c:tell("blur", { target = target, time = 1 })
				c:slow(target, 0.7, 1)
			end
		end,
	})
end

-- The snake drinks what is wrong with a friend and leaves health behind.
Poison["Healing Serpent"] = function(c)
	local friend = c:friend(50)
	local drunk = c:take(friend, FULL) + c:take(friend, FULL, "Fire")
	if c:marked(friend, "poisoned") then
		drunk += 3
	end
	c:cleanse(friend)
	c:tell("serpent", { target = friend, from = c.root.Position, time = 1.6, scale = drunk })
	c:wait(0.7)
	c:heal(friend, 6, "")
	c:mend(friend, 4 + 6 * drunk, 2)
end

-- A little more each time. The fifth is one too many.
Poison["Little Doses"] = function(c)
	local old: Cast.Buff? = c.mem.doses
	local count = (if old and old.alive then c.mem.taken else 0) + 1
	if count > 4 then
		c:pay(18)
		c:tell("toomuch", { target = c.caster })
		count = 4
	end
	if old then
		old.spec.onEnd = nil
		old.stop()
	end
	c.mem.taken = count
	c:count(tostring(count))
	c.mem.doses = c:buff({
		time = 20,
		armour = 1 - 0.09 * count,
		speed = 1 + 0.03 * count,
		look = "beads" .. count,
		onEnd = function()
			c:count(nil)
		end,
	})
end

-- Fog that crawls over the floor and sinks into every hollow.
Poison["Creeping Miasma"] = function(c)
	local time, speed = 8, 3.5
	local function roll(at: Vector3, dir: Vector3, left: number)
		local inside: { [Model]: number } = {}
		c:tell("drift", { at = at, dir = dir * speed, time = left })
		local wind = false
		c:zone({
			at = at,
			radius = 9,
			time = left,
			height = 5,
			look = "miasma",
			onTick = function(target)
				local beats = inside[target] or 0
				inside[target] = beats + 1
				if beats % 4 == 0 then
					c:hit(target, 5, { look = "seep" })
				end
			end,
			onLeave = function(target)
				inside[target] = nil
			end,
			onBeat = function(zone: Cast.Thing)
				zone.at = c:floor(zone.at + UP + dir * speed * 0.5)
			end,
			onShot = function(shot: Cast.Shot, zone: Cast.Thing)
				local rest = zone.ends - os.clock()
				if shot.cast.kind == "Wind" and not wind and rest > 1 then
					wind = true
					c:stop(zone, "blown")
					roll(zone.at, (shot.velocity * FLAT).Unit * 2, rest)
				end
			end,
		})
	end
	local to = c:spot(26)
	local at = c:floor(c:front(8))
	local way = (to - at) * FLAT
	roll(at, if way.Magnitude > 1 then way.Unit else c:flat(), time)
end

-- Catches what is thrown at a friend, until it runs over.
Poison["Venom Bowl"] = function(c)
	local friend = c:friend(40)
	local caught, tipped = 0, false
	local bowl: Cast.Guard
	local function tip()
		if tipped then
			return
		end
		tipped = true
		local from = c:at(friend)
		local enemy = c:enemies(from, 40)[1]
		local way = if enemy then (c:at(enemy) - from) * FLAT else c:flat()
		local dir = if way.Magnitude > 0.1 then way.Unit else c:flat()
		c:line({
			from = c:floor(from) + UP,
			to = c:floor(from) + UP + dir * 20,
			width = 8,
			damage = 6 + 5 * caught,
			layers = math.max(1, caught),
			look = "spill",
		})
	end
	bowl = c:guard({
		target = friend,
		time = 5,
		melee = false,
		look = "bowl",
		onBlock = function()
			caught += 1
			c:tell("drip", { target = friend, scale = caught })
			if caught >= 5 then
				task.defer(function()
					bowl.stop()
				end)
			end
		end,
		onEnd = tip,
	})
	c:recast(4.8, function()
		bowl.stop()
	end)
end

-- The tail is quicker than the blow.
Poison["Stinging Guard"] = function(c)
	c:guard({
		time = 0.6,
		ranged = false,
		once = true,
		look = "tail",
		onBlock = function(attacker)
			if attacker then
				c:face(c:at(attacker))
				c:tell("jab", { target = attacker, from = c.root.Position })
				c:hit(attacker, 12, { layers = 2, look = "" })
				c:stun(attacker, if isPlayer(attacker) then 0.5 else 1)
			end
		end,
	})
end

-- They drink Dose out of friends and carry it to enemies.
Poison["Leech Jar"] = function(c)
	for i = 1, 3 do
		c:minion({
			at = c:front(5, (i - 2) * 4),
			time = 9,
			health = 10,
			speed = 16,
			size = 2,
			goal = "enemy",
			every = 0.8,
			look = "leech",
			act = function(leech, target)
				local load: number = leech.data.load or 0
				leech.data.goal = nil
				if load == 0 then
					for _, ally in c:allies(leech.at, 30) do
						if c:layers(ally) == 0 then
							continue
						end
						if (c:at(ally) - leech.at).Magnitude < 6 then
							leech.data.load = c:take(ally, 2)
							c:cleanse(ally)
							c:tell("suck", { target = ally, at = leech.at })
							c:heal(ally, 3, "")
						else
							leech.data.goal = c:at(ally)
						end
						return
					end
				end
				if target and (c:at(target) - leech.at).Magnitude < 7 then
					local bites = (leech.data.bites or 0) + 1
					leech.data.bites = bites
					-- Every second bite leaves a Dose, plus whatever it carried here.
					c:hit(target, 2, { layers = bites % 2 + load, look = "suck" }, leech.at)
					leech.data.load = 0
				end
			end,
		})
	end
end

-- A beautiful cloak nobody lost.
Poison["Tainted Gift"] = function(c)
	c:trap({
		at = c:spot(20),
		radius = 4,
		arm = 0.8,
		time = 20,
		look = "gift",
		onTrigger = function(target)
			c:zone({
				host = target,
				radius = 1,
				time = 5.6,
				every = 1,
				look = "cloak",
				onBeat = function()
					c:hit(target, 2, { look = "seep" })
				end,
			})
		end,
	})
end

-- For ten seconds nothing sticks, and what fails to stick turns into a shield.
Poison["Bezoar Stone"] = function(c)
	local friend = c:friend(50)
	c:buff({
		target = friend,
		time = 10,
		every = 0.25,
		look = "bezoar",
		onTick = function()
			local gone = c:take(friend, FULL) + c:take(friend, FULL, "Fire")
			if gone > 0 then
				c:tell("absorb", { target = friend })
				c:guard({ target = friend, time = 5, pool = 7 * gone, look = "shell" })
			end
			if c:marked(friend, "poisoned") then
				c:heal(friend, 1, "") -- what the poison takes in the same moment
			end
		end,
	})
end

-- Swallows every cloud and pool in reach, holds it in the throat, and breathes it out.
Poison["Blue Throat"] = function(c)
	local here = c.root.Position
	local drunk = 0
	for _, tag in { "zone", "fuel", "ink" } do
		for _, thing in c:find(tag, here, 24) do
			drunk += 2
			c:tell("swallow", { from = thing.at })
			c:stop(thing, "drunk")
		end
	end
	local bodies = c:allies(here, 24)
	table.move(c:enemies(here, 24), 1, 99, #bodies + 1, bodies)
	for _, body in bodies do
		local gone = c:take(body, FULL)
		if gone > 0 then
			drunk += gone
			c:tell("swallow", { from = c:at(body) })
		end
	end
	drunk = math.min(drunk, 6)
	local out = false
	local throat: Cast.Buff
	local function breathe(share: number)
		if out or not c:alive() then
			return
		end
		out = true
		c:face(c.root.Position + c:flat() * 10)
		c:cone({
			range = 26,
			angle = 75,
			damage = (15 + 4 * drunk) * share,
			layers = 1 + math.floor(drunk / 3),
			push = 24,
			look = "exhale",
		})
	end
	throat = c:buff({
		time = 5,
		armour = 0.75 - 0.05 * drunk,
		speed = 0.7,
		look = "throat",
		onHurt = function(_, damage)
			if damage >= 18 and not out then
				breathe(0.5)
				task.defer(function()
					throat.stop()
				end)
			end
		end,
		onEnd = function()
			breathe(1)
		end,
	})
	c:recast(4.6, function(again)
		c.aim = again.aim
		throat.stop()
	end)
end

-- Everything in the jar eats everything else. What is left comes out.
Poison["Jar of Many"] = function(c)
	local fed = 0
	for _, target in c:enemies(c.root.Position, 40) do
		local gone = c:take(target, FULL)
		if gone > 0 then
			fed += gone
			c:tell("feed", { from = c:at(target), at = c:front(6) })
		end
	end
	fed = math.min(fed, 10)
	local at = c:front(7)
	c:minion({
		at = at,
		time = 2,
		health = 30,
		speed = 0,
		size = 3,
		goal = "stay",
		look = "jar",
		onEnd = function(jar)
			if os.clock() < jar.ends - 0.05 then
				return -- broken before it was done
			end
			c:minion({
				at = at,
				time = 12,
				health = 45 + 6 * fed,
				speed = 20,
				size = 4,
				goal = "enemy",
				every = 1,
				look = if fed >= 5 then "beastbig" else "beast",
				act = function(beast, target)
					if target and (c:at(target) - beast.at).Magnitude < 9 then
						c:hit(target, 5 + 0.7 * fed, { push = 10, look = "maul" }, beast.at)
					end
				end,
			})
		end,
	})
end

-- Three heads that bite where you strike. Cutting one off is no help at all.
Poison["Many Necks"] = function(c)
	local heads = 3
	local lastCut = 0
	c:burst({ at = c.root.Position, radius = 9, damage = 12, push = 26, look = "roar" })
	c:tell("heads", { target = c.caster, scale = heads })
	c:buff({
		time = 8,
		armour = 0.9,
		look = "necks",
		onHit = function(target, _, kind)
			if kind ~= "weapon" or c:marked(target, "bitten") then
				return
			end
			c:mark(target, "bitten", 0.45)
			c:tell("bite", { target = target, from = c.root.Position, scale = heads })
			c:hit(target, 2 + heads, { look = "" })
		end,
		onHurt = function(_, damage)
			-- Fire seals the neck, everything else makes two.
			if damage < 8 or c:layers(c.caster, "Fire") > 0 or os.clock() - lastCut < 0.6 or heads >= 7 then
				return
			end
			lastCut = os.clock()
			heads += 1
			c:tell("heads", { target = c.caster, scale = heads })
		end,
	})
end

-- Only for the dying: nine steps, and not one more.
Poison["Ninth Step"] = function(c)
	local target = c:target(45)
	if not target or dose(c, target) < FULL then
		if target then
			c:hit(target, 6, { layers = 2, look = "seep" })
		end
		c:tell("fizzle", { target = target or c.caster })
		c:cooldown(4)
		return
	end
	local last, walked, steps = c:at(target), 0, 0
	c:zone({
		host = target,
		radius = 4,
		time = 12,
		every = 0.1,
		look = "sentence",
		onBeat = function(zone: Cast.Thing)
			local now = c:at(target)
			walked += math.min(6, ((now - last) * FLAT).Magnitude) -- a blink is one step, not ten
			last = now
			if walked < 4 or not zone.alive then
				return
			end
			walked -= 4
			steps += 1
			c:tell("step", { target = target, at = c:floor(now), scale = steps })
			if steps == 9 then
				c:stop(zone, "fall")
				c:tell("fall", { target = target, at = c:floor(now), radius = 6 })
				c:hit(target, 40, { layers = 0, look = "" })
				c:stun(target, 1)
			end
		end,
	})
end

-- Every Dose in reach, on friend or foe, was medicine all along.
Poison["Cure for All"] = function(c)
	local here = c.root.Position
	local friends = c:allies(here, 26)
	local total = 0
	local function gather(target: Model)
		local gone = c:take(target, FULL)
		if c:marked(target, "poisoned") then
			gone += 3
		end
		if gone > 0 then
			total += gone
			c:tell("rise", { from = c:at(target) })
		end
	end
	for _, target in c:enemies(here, 26) do
		gather(target)
	end
	for _, friend in friends do
		gather(friend)
	end
	c:tell("rain", { at = c:floor(here), radius = 26, time = 2.4, scale = total })
	for _, friend in friends do
		c:heal(friend, 10, "")
		c:mend(friend, math.min(45, 5 * total), 2.2)
	end
end

-- The more you carry, the heavier the feet. It gives no Dose itself.
Poison["Bitter Cup"] = function(c)
	c:zone({
		at = c:spot(38),
		radius = 11,
		time = 6,
		look = "hemlock",
		onTick = function(target)
			local carried = dose(c, target)
			c:slow(target, 0.95 - 0.09 * carried, 0.8)
			c:hit(target, 1.4 + 0.5 * carried, { layers = 0, look = "seep" })
		end,
	})
end

return Poison

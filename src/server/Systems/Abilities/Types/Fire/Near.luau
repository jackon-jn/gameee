--!strict
-- Fire abilities at arm's reach: assassin, duelist, bruiser, tank, summoner, and the battle mage's and support's near half.
-- Damage counts in weapon blows. Simple prototype of `references/fire.md` in the skill ability-design.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cast = require(script.Parent.Parent.Parent.Cast)
local Harm = require(script.Parent.Parent.Parent.Parent.Combat.Harm)
local Kit = require(script.Parent.Kit)
local Loop = require(ReplicatedStorage.Shared.Abilities.Loop)
local Status = require(script.Parent.Parent.Parent.Status)
local World = require(script.Parent.Parent.Parent.World)

type Cast = Cast.Cast

local UP, FLAT = Kit.UP, Kit.FLAT
local blow, burning = Kit.blow, Kit.burning
local Fire: { [string]: (c: Cast) -> () } = {}

-- Battle mage ---------------------------------------------------------------------------------------------------------

-- Their weapon glows in their hand: it lights whatever it touches, then burns them, then falls.
Fire["White Hot"] = function(c)
	c:tell("clap", { at = c:floor(c.root.Position), dir = c:flat(), radius = 35 })
	local heat: { [Model]: number } = {}
	local count = 0
	for _, enemy in c:enemies(c.root.Position, 35) do
		local to = (c:at(enemy) - c.root.Position) * FLAT
		if to.Magnitude < 5 or to.Unit:Dot(c:flat()) > 0.3 then
			count += 1
			heat[enemy] = 1
			Kit.show(enemy, "Hot", 1, 7)
			blow(c, enemy, 2, false)
		end
	end
	c:mana(math.min(15, count * 5))
	if count == 0 then
		return
	end
	local stroke: { [Model]: () -> boolean } = {}
	local scorched: { [Model]: boolean } = {} -- once per cast: in a crowd every weapon would burn everybody
	local offs = {
		Kit.on(Kit.blows, function(attacker, target, kind)
			if kind ~= "weapon" then
				return
			end
			if heat[attacker] then
				Status.add(target, "Fire", c.caster)
			end
			if attacker ~= c.caster or not heat[target] then
				return
			end
			stroke[target] = stroke[target] or Kit.stroke()
			if not stroke[target]() then
				return
			end
			heat[target] += 1
			if heat[target] == 2 then
				Kit.show(target, "Hot", 2, 6)
				return
			end
			heat[target] = nil
			target:SetAttribute("Hot", nil)
			local time = if Kit.isBig(target) then 0.7 else 1.5
			Kit.show(target, "Disarmed", true, time)
			Harm.lower(target)
			local at = c:floor(c:at(target))
			c:tell("drop", { at = at, radius = 5, target = target })
			for _, near in c:enemies(at, 5) do
				if not scorched[near] then
					scorched[near] = true
					blow(c, near, 3)
				end
			end
		end),
		Kit.on(Kit.swings, function(character)
			if heat[character] == 2 then
				Harm.deal(c.caster, character, 0.5 * Kit.BLOW, "tick")
			end
		end),
		Kit.on(Kit.dashes, function(character)
			if heat[character] then
				heat[character] -= 1
				if heat[character] <= 0 then
					heat[character] = nil
				end
				character:SetAttribute("Hot", heat[character])
			end
		end),
	}
	c:wait(7)
	for _, off in offs do
		off()
	end
end

-- Assassin ------------------------------------------------------------------------------------------------------------

-- A shell of fire shuts around the two of you. It eats the air, and all that it ate comes out at the end.
Fire["Locked In"] = function(c)
	local prey = Kit.prey(c, 25)
	if not prey then
		c:tell("puff", { at = c.root.Position })
		c:cooldown(2)
		return
	end
	local move = (c:at(prey) - c.root.Position) * FLAT
	if move.Magnitude > 6 then
		Kit.slip(c, move, 0.4)
		c:dash({ dir = move, distance = move.Magnitude - 4, time = move.Magnitude / 130, look = "slip" })
	end
	blow(c, prey, 3, false)
	local at = c:floor(c:at(prey))
	local radius, time = 12, 2.5
	for _, enemy in c:enemies(at, radius + 1) do
		if enemy ~= prey and not Kit.isBig(enemy) then
			local out = (c:at(enemy) - at) * FLAT
			local way = if out.Magnitude > 0.5 then out.Unit else c:flat()
			c:push(enemy, way * (radius + 4 - out.Magnitude) / 0.2, 0.2)
		end
	end
	Status.silence(prey, time)
	Status.silence(c.caster, time)
	-- their blows make the end hotter, yours bring it sooner
	local eaten, hits, open = 0, 0, true
	local theirs, mine = Kit.stroke(), Kit.stroke()
	local off = Kit.on(Kit.blows, function(attacker, target, kind)
		if not open then
			return
		end
		if attacker == prey and target == c.caster and theirs() then
			eaten = math.min(4, eaten + 1)
		elseif attacker == c.caster and target == prey and kind == "weapon" and mine() then
			hits += 1
		end
	end)
	local shell = c:zone({
		at = at,
		radius = radius,
		time = time,
		every = 9,
		height = 14,
		look = "shell",
		onShot = function(shot)
			if World.hostile(c.caster, shot.caster) then
				shot.alive = false
			end
		end,
	})
	local fled = false
	Kit.loop(c, time, 0.1, function(gone)
		if not World.living(prey) then
			return true
		end
		fled = (c:at(prey) - at).Magnitude > radius + 1.5
		return fled or gone >= math.max(1.2, time - 0.3 * hits)
	end)
	open = false
	off()
	c:stop(shell)
	Status.unsilence(c.caster)
	if World.living(prey) then
		if fled then
			blow(c, prey, 3)
			Status.silence(prey, 2)
			c:slow(prey, 0.6, 2)
		else
			c:tell("burst", { base = "burst", at = at, radius = radius })
			blow(c, prey, 8 + eaten, true, nil, "lit")
		end
	end
	if not c:alive() then
		return
	end
	-- out as smoke, unseen until you stand still
	local run = Kit.running(c)
	c:hide(4)
	Kit.slip(c, run * 20, 0.4)
	c:dash({
		dir = if run.Magnitude > 0 then run else -c:flat(),
		distance = 20,
		time = 0.2,
		ghost = true,
		look = "slip",
	})
	Kit.loop(c, 3.5, 0.1, function(gone)
		return gone > 0.4 and Kit.running(c).Magnitude == 0
	end)
	c:reveal(c.caster)
end

-- Duelist -------------------------------------------------------------------------------------------------------------

-- Past them, and a white flame climbs from their heels to their head. Strike where it is.
local PLACE = { 2, 4, 8 }
Fire["Up in Flames"] = function(c)
	local prey = Kit.prey(c, 18)
	if not prey then
		c:dash({ distance = 12, time = 0.12, ghost = true, look = "slip" })
		c:cooldown(2)
		return
	end
	local cast = os.clock()
	local goal = Kit.behind(c, prey)
	local move = (goal - c.root.Position) * FLAT
	Kit.slip(c, move, 0.35)
	c:guard({ time = 0.25, look = "" })
	if move.Magnitude > 2 then
		c:dash({ dir = move, distance = move.Magnitude, time = 0.12, look = "slip" })
	end
	c:face(c:at(prey))
	blow(c, prey, 1)
	local climb, step, done = 0, 1, false
	-- a blow of theirs lights your ghost, and the flame jumps a step
	local ghost = c:guard({
		time = 6,
		look = "",
		once = true,
		onBlock = function(attacker)
			if attacker == prey then
				climb = if step == 1 then 0.4 else math.max(climb, 1)
			end
			c:tell("puff", { at = c.root.Position })
		end,
	})
	local offDash = Kit.on(Kit.dashes, function(character)
		if character == prey then
			climb = if step == 3 then 0.4 else 0
		end
	end)
	local off = Kit.on(Kit.hurts, function(attacker, target, _, kind)
		if done or attacker ~= c.caster or target ~= prey or kind ~= "weapon" then
			return
		end
		done = true
		c:tell("spot", { at = c:at(prey) + UP * (step - 2) * 1.6, step = step, target = prey })
		blow(c, prey, PLACE[step], true, nil, "")
		if step == 3 then
			c:cooldown(math.max(0.5, 4 - (os.clock() - cast)))
			c:mana(12)
		end
	end)
	Kit.loop(c, 6, 0.1, function(_, dt)
		local root = World.root(prey)
		if done or not root or not World.living(prey) then
			return true
		end
		local fast = (root.AssemblyLinearVelocity * FLAT).Magnitude > 20
		climb += dt / (if fast then 1.5 else 2.5)
		step = if climb >= 1 then 3 elseif climb >= 0.4 then 2 else 1
		Kit.show(prey, "Climb", step, 0.4)
		-- 0.9 s at the head, then it has burned out
		return climb >= 1 + 0.9 / (if fast then 1.5 else 2.5)
	end)
	done = true
	off()
	offDash()
	ghost.stop()
	prey:SetAttribute("Climb", nil)
end

-- Bruiser -------------------------------------------------------------------------------------------------------------

-- You burn, and everybody near burns with you. Every fire around you feeds you.
Fire["Burn With Me"] = function(c)
	if c.mem.burning then -- pressed again: out
		c.mem.burning = nil
		return
	end
	local mine = {}
	c.mem.burning = mine
	c:tell("burst", { base = "burst", at = c.root.Position, radius = 7 })
	for _, enemy in c:enemies(c.root.Position, 7) do
		blow(c, enemy, 2)
	end
	local out = false
	local off = Kit.on(Kit.dashes, function(character)
		out = out or character == c.caster
	end)
	Kit.loop(c, 120, 0.5, function()
		if out or c.mem.burning ~= mine then
			return true
		end
		Kit.show(c.caster, "Aflame", true, 0.8)
		c:pay(0.25 * Kit.BLOW)
		local fires = 0
		for _, enemy in c:enemies(c.root.Position, 25) do
			if burning(enemy) then
				fires += 1
				for _, near in c:enemies(c:at(enemy), 4) do
					if not burning(near) then
						Status.add(near, "Fire", c.caster)
					end
				end
			end
		end
		fires = math.min(4, fires)
		Kit.power[c.caster] = 1 + fires * 0.1
		if fires > 0 then
			c:heal(c.caster, fires * 0.125 * Kit.BLOW, "")
		end
		return nil
	end)
	off()
	Kit.power[c.caster] = nil
	c.caster:SetAttribute("Aflame", nil)
	if c.mem.burning == mine then
		c.mem.burning = nil
	end
	c:cooldown(12)
end

-- Your flames sink into the bodies and wait there: each swing breathes on every coal near you.
Fire["Down to the Coals"] = function(c)
	local at = c:floor(c.root.Position)
	c:tell("stamp", { at = at, radius = 15 })
	local coals: { [Model]: number } = {} -- breaths left in each
	for _, enemy in c:enemies(at, 25) do
		local mine = Status.layers(enemy, "Fire") > 0 and Status.by(enemy, "Fire") == c.caster
		if mine or World.gap(enemy, at) <= 15 then
			blow(c, enemy, 2, false)
			if mine then
				Status.take(enemy, "Fire", 99)
			end
			coals[enemy] = 10
		end
	end
	local last, stroke = os.clock(), Kit.stroke()
	local off = Kit.on(Kit.blows, function(attacker, _, kind)
		if attacker ~= c.caster or kind ~= "weapon" or not stroke() then
			return
		end
		last = os.clock()
		local fed = 0
		for enemy, left in table.clone(coals) do
			if World.living(enemy) then
				blow(c, enemy, 1, false, nil, "lit")
				fed += 0.3
				coals[enemy] = if left > 1 then left - 1 else nil :: any
			end
		end
		c:heal(c.caster, math.min(1, fed) * Kit.BLOW)
	end)
	Kit.loop(c, 40, 0.2, function()
		for enemy in table.clone(coals) do
			local cold = os.clock() - last > 2 or World.gap(enemy, c.root.Position) > 25
			if cold or not World.living(enemy) then
				coals[enemy] = nil
				enemy:SetAttribute("Glow", nil)
			else
				Kit.show(enemy, "Glow", true, 0.6)
			end
		end
		return next(coals) == nil
	end)
	off()
	c:cooldown(14)
end

-- Tank ----------------------------------------------------------------------------------------------------------------

-- The hearth: fed it reaches further and burns whiter, struck it shrinks. White for a second, then all of it goes.
Fire["Put Me Out"] = function(c)
	local fed = 0
	local stroke, sting = Kit.stroke(), Kit.stroke()
	local offs = {
		Kit.on(Kit.blows, function(attacker, _, kind)
			if attacker == c.caster and kind == "weapon" and stroke() then
				fed += 0.5
			end
		end),
		Kit.on(Kit.hurts, function(attacker, target)
			if target == c.caster and attacker and attacker ~= c.caster and sting() then
				fed = math.max(0, fed - if Players:GetPlayerFromCharacter(attacker) then 1 else 0.5)
			end
		end),
	}
	local count = 0
	Kit.loop(c, 10, 0.25, function(_, dt)
		fed = math.min(6, fed + dt)
		local heat = math.clamp(fed / 5, 0, 1)
		local radius = 7.5 + 22.5 * heat
		Kit.show(c.caster, "Heated", if heat >= 1 then 3 elseif heat > 0.5 then 2 else 1, 0.6)
		count += 1
		if count % 4 == 1 then
			c:tell("heat", { at = c.root.Position, radius = radius })
		end
		for _, enemy in c:enemies(c.root.Position, radius) do
			local near = 1 - math.clamp(World.gap(enemy, c.root.Position) / radius, 0, 1)
			blow(c, enemy, (0.3 + 1.2 * near * heat) * dt, false, nil, "")
		end
		return fed >= 6
	end)
	for _, off in offs do
		off()
	end
	c.caster:SetAttribute("Heated", nil)
	if fed >= 5 and c:alive() then
		local at = c.root.Position
		c:tell("roar", { at = c:floor(at), radius = 30 })
		for _, enemy in c:enemies(at, 30) do
			local near = 1 - math.clamp((World.gap(enemy, at) - 5) / 25, 0, 1)
			blow(c, enemy, 2 + 2 * near, true, at, "", 30)
		end
	else
		c:tell("puff", { at = c.root.Position })
	end
end

-- Support -------------------------------------------------------------------------------------------------------------

-- Everyone fights in its light, every blow is another log.
local saved: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
Fire["Campfire"] = function(c)
	local at = c:floor(c:front(4))
	local radius = 15
	local start = os.clock()
	local ends = start + 3
	local fire = c:zone({ at = at, radius = radius, time = 8, every = 9, height = 10, look = "campfire" })
	local function around(share: number)
		for _, friend in c:allies(at, radius) do
			c:heal(friend, share * Kit.BLOW)
		end
	end
	around(1.5)
	local healed = 0
	local stroke = Kit.stroke()
	local off = Kit.on(Kit.blows, function(attacker, target, kind)
		local ours = kind ~= "tick" and World.ally(c.caster, attacker) and World.gap(attacker, at) <= radius
		if not fire.alive or not ours or not World.hostile(c.caster, target) or not stroke() then
			return
		end
		ends = math.min(start + 8, ends + 0.5)
		if os.clock() - healed >= 0.4 then -- at most one blow of health a second
			healed = os.clock()
			around(0.4)
		end
	end)
	Kit.camps[c.caster] = {
		save = function(friend: Model): boolean
			local again = os.clock() - (saved[friend] or -99) > 30
			local inside = fire.alive and World.ally(c.caster, friend) and World.gap(friend, at) <= radius
			if friend == c.caster or not again or not inside then
				return false
			end
			saved[friend] = os.clock()
			Kit.show(friend, "Ash", true, 30)
			c:tell("glow", { at = c:floor(c:at(friend)), radius = 4 })
			return true
		end,
	}
	Kit.loop(c, 8, 0.1, function()
		return os.clock() > ends
	end)
	off()
	Kit.camps[c.caster] = nil
	c:stop(fire)
end

-- Summoner ------------------------------------------------------------------------------------------------------------

-- A bird that dies into ash; fight on top of the ash and it rises bigger, as often as you wake it in time.
Fire["Out of the Ash"] = function(c)
	local prey = Kit.prey(c, 40)
	local goal = if prey then c:at(prey) else c:spot(40)
	local bird: Vector3 = c:hand()
	-- flies the bird from where it is to `to`; follows `after` when it is given
	local function fly(to: Vector3, speed: number, size: number, after: Model?)
		local from = bird
		local time = math.max(0.12, (to - from).Magnitude / speed)
		c:tell("bird", { from = from, at = to, time = time, size = size, target = after })
		c:wait(time)
		bird = if after and World.living(after) then c:at(after) else to
	end
	local ember: Vector3? = nil -- where the warm ash lies
	local woken = false
	local mark: Vector3? = nil -- the next blow of the caster lands here
	local offs = {
		Kit.on(Kit.swings, function(character, ranged)
			if character == c.caster and ember and not ranged then
				if ((c.root.Position + c:flat() * 3 - ember) * FLAT).Magnitude < 8 then
					woken = true
				end
			end
		end),
		Kit.on(Kit.lands, function(character, from, at)
			if character == c.caster then
				mark = at
				if ember and Loop.near(from * FLAT, at * FLAT, ember * FLAT) < 5 then
					woken = true
				end
			end
		end),
		Kit.on(Kit.blows, function(attacker, target, kind)
			if attacker == c.caster and kind == "weapon" then
				mark = c:at(target)
				if ember and ((c:at(target) - ember) * FLAT).Magnitude < 6 then
					woken = true
				end
			end
		end),
	}
	-- ash with an ember in it; true when the caster woke it before it was cold or trodden out
	local function ash(size: number, warm: number): boolean
		local at = c:floor(bird)
		ember, woken = at, false
		local pile = c:zone({ at = at, radius = 3 + size, time = warm, every = 9, look = "ash" })
		Kit.loop(c, warm, 0.05, function()
			for _, enemy in c:enemies(at, 3 + size) do
				if Players:GetPlayerFromCharacter(enemy) then
					return true
				end
			end
			return woken == true
		end)
		ember = nil
		c:stop(pile)
		bird = at + UP * 3
		return woken == true
	end
	local function strike(at: Vector3, radius: number, blows: number)
		c:tell("burst", { base = "burst", at = c:floor(at), radius = radius })
		for _, enemy in c:enemies(at, radius) do
			blow(c, enemy, blows)
		end
	end

	fly(goal, 90, 1, prey)
	strike(bird, 4, 2)
	local falls = 0
	-- the ash cools faster each time: 4 s, 3.5 s ... and after the seventh it stays cold
	while c:alive() and falls < 7 and ash(math.min(falls, 2), 4 - 0.5 * falls) do
		falls += 1
		c:wait(0.2)
		if falls == 1 then
			mark = nil
			local rose, peck = os.clock(), 0
			while c:alive() and os.clock() - rose < 3 and not (mark and os.clock() - rose > 0.4) do
				local near = Kit.nearest(c, bird, 25)
				if near then
					fly(c:at(near) + UP * 2, 60, 1.6, near)
					if os.clock() - peck >= 1 then
						peck = os.clock()
						blow(c, near, 0.5)
					end
				end
				c:wait(0.2)
			end
			local last = Kit.nearest(c, bird, 40)
			fly(mark or (if last then c:at(last) else bird), 110, 1.8)
			strike(bird, 6, 4)
		else
			local far = Kit.nearest(c, bird, 60)
			local way = if far then (c:at(far) - bird) * FLAT else c:flat()
			way = if way.Magnitude > 1 then way.Unit else c:flat()
			local from = bird - way * 6
			c:tell("phoenix", { from = from, at = from + way * 60, time = 0.6 })
			local met: { [Model]: boolean } = {}
			Kit.loop(c, 0.65, 0, function(gone)
				local head = from + way * math.min(60, gone * 100)
				for _, enemy in c:enemies(head, 11) do
					if not met[enemy] then
						met[enemy] = true
						blow(c, enemy, 6, true, head, "lit", 25)
					end
				end
				return nil
			end)
			-- it falls where you still fight, not at the far end
			bird = mark or bird
		end
	end
	for _, off in offs do
		off()
	end
	c:cooldown(20)
end

return Fire

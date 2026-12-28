--!strict
-- Fire abilities up close: bruiser, assassin, duelist and tank.
-- Damage counts in weapon blows. Simple prototype of `references/fire-v12.md` in the skill ability-design.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cast = require(script.Parent.Parent.Parent.Cast)
local Kit = require(script.Parent.Kit)
local Loop = require(ReplicatedStorage.Shared.Abilities.Loop)
local Status = require(script.Parent.Parent.Parent.Status)
local World = require(script.Parent.Parent.Parent.World)

type Cast = Cast.Cast

local UP, FLAT = Kit.UP, Kit.FLAT
local blow = Kit.blow
local Fire: { [string]: (c: Cast) -> () } = {}

-- Runs up to a body, and stops an arm's length before it.
local function rush(c: Cast, prey: Model, speed: number, gap: number)
	local way = (c:at(prey) - c.root.Position) * FLAT
	if way.Magnitude > gap + 2 then
		Kit.slip(c, way, 0.4)
		c:dash({ dir = way, distance = way.Magnitude - gap, time = way.Magnitude / speed, look = "slip" })
	end
	c:face(c:at(prey))
end

-- Bruiser -------------------------------------------------------------------------------------------------------------

-- By the throat: one goes up in flames, and they leap to everyone near.
Fire["Dry Wood"] = function(c)
	local prey = Kit.prey(c, 22)
	if not prey then
		c:tell("lit", { at = c:front(5) })
		c:cooldown(1)
		c:mana(20)
		return
	end
	rush(c, prey, 120, 4)
	if not Kit.isBig(prey) then
		c:stun(prey, 0.45)
	end
	c:tell("throat", { at = c:at(prey), time = 0.3 })
	c:wait(0.3)
	if not c:alive() then
		return
	end
	local at = c:at(prey)
	c:tell("burst", { at = c:floor(at), radius = 9 })
	blow(c, prey, 6, true, nil, "climb", 20)
	for _, enemy in c:enemies(at, 22) do
		if enemy ~= prey then
			c:tell("hop", { from = at, at = c:at(enemy), time = 0.18 })
			c:after(0.18, function()
				blow(c, enemy, 4, true, nil, "lit", 10)
			end)
		end
	end
end

-- Straight through all of them; the mane of fire behind you falls on those you passed.
Fire["Run Them Down"] = function(c)
	local from, dir = c.root.Position, c:flat()
	local time = 0.5
	Kit.slip(c, dir * 55, time + 0.2)
	c:tell("mane", { dir = dir, time = time })
	c:dash({ dir = dir, distance = 55, time = time, ghost = true, look = "slip" })
	local to = c.root.Position
	local function passed(): { Model }
		local list = {}
		for _, enemy in c:enemies((from + to) / 2, (to - from).Magnitude / 2 + 18) do
			if Loop.near(from, to, c:at(enemy)) <= 18 then
				table.insert(list, enemy)
			end
		end
		return list
	end
	for _, enemy in passed() do
		blow(c, enemy, 3, true, nil, "lit", 12)
	end
	c:tell("manefall", { from = c:floor(from), at = c:floor(to), radius = 18 })
	c:after(0.35, function()
		for _, enemy in passed() do
			blow(c, enemy, 3, true, nil, "lit")
		end
	end)
end

-- Every flame around flies into your mouth, and comes back as a roar.
Fire["Eat the Fire"] = function(c)
	local eaten = 0
	for _, enemy in c:enemies(c.root.Position, 45) do
		if Status.layers(enemy, "Fire") > 0 and Status.by(enemy, "Fire") == c.caster then
			eaten += 1
			Status.take(enemy, "Fire", 99)
			c:tell("eaten", { from = c:at(enemy), time = 0.4 })
		end
	end
	for _, patch in Kit.lift(c, c.root.Position, 45) do
		eaten += 1
		c:tell("eaten", { from = patch.at, time = 0.4 })
	end
	c:heal(c.caster, eaten * 4, "")
	c:wait(0.5)
	if not c:alive() then
		return
	end
	local radius = if eaten >= 5 then 45 else 30
	c:tell("roar", { at = c:floor(c.root.Position), radius = radius })
	for _, enemy in c:enemies(c.root.Position, radius) do
		blow(c, enemy, 5, true, nil, "lit", 22)
	end
end

-- A giant of flame stands over you and strikes where you strike.
Fire["The Giant"] = function(c)
	c:tell("giant", { time = 8 })
	local ready = Kit.pace(1)
	local off = Kit.on(Kit.swings, function(character: Model)
		if character ~= c.caster or not c:alive() or not ready(character) then
			return
		end
		local at = c:floor(c.root.Position + c:flat() * 20 + UP * 3)
		c:tell("fist", { at = at, radius = 17, time = 0.35 })
		task.wait(0.35)
		for _, enemy in c:enemies(at, 17) do
			blow(c, enemy, 2, true, nil, "lit", 10)
		end
	end)
	Kit.loop(c, 8, 0.1, function() end)
	off()
end

-- Assassin ------------------------------------------------------------------------------------------------------------

-- You suck the air out of one body: dark and silent, and then it bursts out of his back.
Fire["Take His Breath"] = function(c)
	local prey = Kit.prey(c, 45)
	if not prey then
		c:cooldown(1)
		c:mana(30)
		return
	end
	rush(c, prey, 150, 3.5)
	local at = c:at(prey)
	c:tell("snuff", { at = at, radius = 14, time = 0.5 })
	if not Kit.isBig(prey) then
		c:stun(prey, 0.5)
	end
	for _, enemy in c:enemies(at, 14) do
		Status.silence(enemy, 0.5)
	end
	c:wait(0.5)
	if not c:alive() then
		return
	end
	at = c:at(prey)
	local way = (at - c.root.Position) * FLAT
	local dir = if way.Magnitude > 0.5 then way.Unit else c:flat()
	c:tell("backburst", { at = at, dir = dir, range = 18 })
	for _, enemy in c:enemies(at + dir * 7, 14) do
		if enemy ~= prey then
			blow(c, enemy, 3, true, nil, "lit", 15)
		end
	end
	blow(c, prey, 8, true, nil, "climb", 12)
	c:tell("puff", { at = c.root.Position })
	c:hide(1.5)
end

-- Duelist -------------------------------------------------------------------------------------------------------------

-- For 1 s you are only flame: a blow goes through you, and you flare up behind whoever struck.
Fire["Flicker"] = function(c)
	c:tell("flicker", { time = 1 })
	local times = 0
	local fresh = Kit.pace(0.2)
	local function flare(prey: Model?, to: Vector3)
		c:tell("lit", { at = c.root.Position })
		c:blink(to, "slip")
		if prey then
			c:face(c:at(prey))
		end
		c:tell("burst", { at = c:floor(c.root.Position), radius = 10 })
		for _, enemy in c:enemies(c.root.Position, 10) do
			if enemy ~= prey then
				blow(c, enemy, 3, true, nil, "lit", 10)
			end
		end
		if prey then
			blow(c, prey, 6)
		end
	end
	local guard = c:guard({
		time = 1,
		look = "",
		onBlock = function(attacker)
			if attacker and times < 3 and fresh(attacker) then
				times += 1
				task.defer(function()
					if c:alive() and World.living(attacker) then
						flare(attacker, Kit.behind(c, attacker))
					end
				end)
			end
		end,
	})
	c:wait(1)
	guard.stop()
	if times == 0 and c:alive() then
		local dir = c:flat()
		local wall = World.ray(c.root.Position, dir * 22)
		local far = if wall then math.max(0, (wall.Position - c.root.Position).Magnitude - 2) else 20
		flare(nil, c.root.Position + dir * far)
	end
end

-- Tank ----------------------------------------------------------------------------------------------------------------

-- White heat around you: the ground goes soft, shots melt, and all of them come for you.
Fire["Everything Melts"] = function(c)
	local time, radius = 6, 22
	c:tell("melt", { radius = radius, time = time })
	c:buff({ time = time, armour = 0.5, look = "" })
	for _, enemy in c:enemies(c.root.Position, radius) do
		blow(c, enemy, 3, true, nil, "lit")
	end
	c:zone({
		host = c.caster,
		radius = radius,
		time = time,
		every = 0.5,
		height = 14,
		look = "",
		onTick = function(target)
			c:slow(target, 0.5, 0.7)
			if not Kit.isBig(target) then
				Kit.show(target, "Lure", c.root.Position, 0.7)
			end
			blow(c, target, 0.5, true, nil, "")
		end,
		onShot = function(shot)
			if World.hostile(c.caster, shot.caster) then
				shot.alive = false
				c:tell("lit", { at = shot.at })
			end
		end,
	})
	Kit.loop(c, time, 0.2, function() end)
end

return Fire

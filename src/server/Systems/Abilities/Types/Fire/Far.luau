--!strict
-- Fire abilities that reach out: burst mage, battle mage, shooter, controller, trickster and the reaching half of support.
-- Damage counts in weapon blows. Simple prototype of `references/fire.md` in the skill ability-design.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cast = require(script.Parent.Parent.Parent.Cast)
local Kit = require(script.Parent.Kit)
local Loop = require(ReplicatedStorage.Shared.Abilities.Loop)
local Status = require(script.Parent.Parent.Parent.Status)
local World = require(script.Parent.Parent.Parent.World)

type Cast = Cast.Cast
type Thing = Cast.Thing

local UP, FLAT = Kit.UP, Kit.FLAT
local blow, burning = Kit.blow, Kit.burning
local Fire: { [string]: (c: Cast) -> () } = {}

-- Burst mage ----------------------------------------------------------------------------------------------------------

-- A spark, then a ring of grass fire that runs outwards and grows from ankle to house.
Fire["Everything Burns"] = function(c)
	local at = Kit.toss(c, "toss", 80, 160)
	c:wait(0.4)
	c:tell("ring", { at = at, radius = 50, time = 1 })
	local met: { [Model]: boolean } = {}
	Kit.loop(c, 1.1, 0, function(gone)
		local r = math.min(50, gone * 50)
		for _, enemy in c:enemies(at, r) do
			local humanoid = World.living(enemy)
			if met[enemy] or not humanoid or World.gap(enemy, at) < r - 9 then
				continue
			end
			local feet = World.gap(enemy, c:floor(c:at(enemy)))
			if humanoid.FloorMaterial == Enum.Material.Air and feet > 2 + r / 5 then
				continue -- jumped over it; it gets higher the farther it runs
			end
			met[enemy] = true
			if World.sees(at, enemy) then
				blow(c, enemy, math.min(8, 2 + math.floor(r / 5)))
			end
		end
		return gone >= 1.05
	end)
end

-- The fires you lit fly back into your palm; the more, the hotter the sun you flick.
local HEAT = { 7, 9, 11, 13, 15 }
Fire["Flicked Sun"] = function(c)
	local prey = c:target(100)
	local fires, from = 0, {}
	for _, enemy in c:enemies(c.root.Position, 50) do
		local mine = Status.layers(enemy, "Fire") > 0 and Status.by(enemy, "Fire") == c.caster
		if mine and (c:at(enemy) - c.root.Position):Dot(c:flat()) > -4 then
			fires += 1
			table.insert(from, c:at(enemy))
			Status.take(enemy, "Fire")
		end
	end
	fires = math.min(fires, 4)
	c:tell("drink", { from = from, heat = fires, time = 0.5 })
	c:wait(0.5)
	if not c:alive() then
		return
	end
	local start = c:hand()
	local dir = c:dir()
	local root = prey and World.root(prey)
	if prey and root and World.living(prey) then
		local lead = root.AssemblyLinearVelocity * FLAT * ((root.Position - start).Magnitude / 200)
		dir = (root.Position + lead - start).Unit
	end
	c:shot({
		from = start,
		dir = dir,
		speed = 200,
		range = 100,
		radius = 1.5,
		look = "sun",
		size = 1 + fires * 0.25,
		onHit = function(target)
			if fires >= 4 then
				c:breakGuard(target)
				require(script.Parent.Parent.Parent.Parent.Combat.Harm).lower(target)
			end
			c:tell("sunhit", { at = c:at(target), heat = fires })
			blow(c, target, HEAT[fires + 1], true, nil, "", 25)
		end,
	})
end

-- Battle mage ---------------------------------------------------------------------------------------------------------

-- A fire front that hunts whatever does not burn yet; when everything burns it comes for you.
Fire["Let It Loose"] = function(c)
	local dir, met = c:flat(), {} :: { [Model]: number }
	local pace, turn = 23, math.rad(110)
	local beast = c:zone({
		at = c:floor(c:front(4)),
		radius = 6,
		time = 7,
		every = 9,
		height = 9,
		look = "beast",
	})
	Kit.loop(c, 7, 0.1, function(gone, dt)
		if not beast.alive then
			return true
		end
		local fresh = Kit.nearest(c, beast.at, 60, function(enemy)
			return not burning(enemy)
		end)
		local home = not fresh and gone > 1 and #c:enemies(beast.at, 60) > 0
		local goal = if fresh then c:at(fresh) elseif home then c.root.Position else nil
		if goal and gone > 0.4 then
			local want = (goal - beast.at) * FLAT
			if want.Magnitude > 1 then
				dir = Loop.turn(dir, want.Unit, turn * dt)
			end
		end
		local move = dir * pace * dt
		if World.ray(beast.at + UP * 3, dir * (3 + move.Magnitude)) then
			c:stop(beast)
			return true
		end
		beast.at = c:floor(beast.at + move)
		c:tell("steer", { thing = beast.id, at = beast.at, size = 6 })
		for _, enemy in c:enemies(beast.at, 6) do
			if gone - (met[enemy] or -9) > 2 then
				met[enemy] = gone
				blow(c, enemy, 3)
			end
		end
		if home and (c.root.Position - beast.at).Magnitude < 6 then
			c:pay(3 * Kit.BLOW)
			Status.add(c.caster, "Fire", c.caster)
			c:tell("burst", { base = "burst", at = beast.at, radius = 6 })
			c:stop(beast)
			return true
		end
		return nil
	end)
end

-- Shooter -------------------------------------------------------------------------------------------------------------

-- Spring aside and shoot; embers wait on whoever was near, and only a shot that goes past wakes them.
Fire["Close Shave"] = function(c)
	local embers: { [Model]: number } = {}
	local function plant(target: Model)
		embers[target] = os.clock() + 8
		Kit.show(target, "Ember", true, 8)
	end
	local function lit(target: Model): boolean
		return (embers[target] or 0) > os.clock() and World.living(target) ~= nil
	end
	local paid = false
	c:shot({
		speed = 170,
		range = 90,
		radius = 1.5,
		look = "spark",
		onEnd = function(at)
			c:tell("burst", { base = "burst", at = at, radius = 12 })
			for _, enemy in c:enemies(at, 12) do
				if blow(c, enemy, 2, false) > 0 then
					plant(enemy)
					if not paid then
						paid = true
						c:mana(8)
					end
				end
			end
		end,
	})
	local run = Kit.running(c)
	local side = c:flat():Cross(UP)
	local away = run:Dot(side)
	local dir = if math.abs(away) > 0.3 then side * math.sign(away) else -c:flat()
	task.spawn(function()
		c:dash({ dir = dir, distance = 15, time = 0.15, look = "slip" })
	end)

	Kit.show(c.caster, "Shaving", true, 8) -- the weapon plants embers now and lights nobody
	local offs = {
		Kit.on(Kit.blows, function(attacker, target, kind)
			if attacker == c.caster and kind == "weapon" then
				plant(target)
			end
		end),
		Kit.on(Kit.lands, function(character, from: Vector3, at: Vector3, targets: { Model })
			if character ~= c.caster then
				return
			end
			local way = (at - from).Unit
			local woken = {}
			for enemy in embers do
				local on = table.find(targets, enemy) ~= nil
				if lit(enemy) and not on and Loop.near(from, at, c:at(enemy)) < 7 then
					table.insert(woken, enemy)
				end
			end
			for _, enemy in woken do
				embers[enemy] = nil
				enemy:SetAttribute("Ember", nil)
				blow(c, enemy, 2)
				local here = c:at(enemy)
				local next_ = Kit.nearest(c, here, 20, function(other)
					return other ~= enemy and not lit(other) and (c:at(other) - here):Dot(way) > 0
				end)
				if next_ then
					c:tell("hop", { from = here, at = c:at(next_), time = 0.25 })
					plant(next_)
				end
			end
		end),
	}
	c:wait(8)
	for _, off in offs do
		off()
	end
end

-- Controller ----------------------------------------------------------------------------------------------------------

-- Smoke from the chest up: who stands in it chokes and sees nothing, who crouches breathes.
Fire["Get Low"] = function(c)
	local at = c:spot(60)
	local low: { [Model]: number } = {}
	local off = Kit.on(Kit.dashes, function(character)
		low[character] = os.clock() + 1 -- a dash takes a deep breath
	end)
	c:zone({
		at = at,
		radius = 22.5,
		time = 6,
		every = 0.5,
		height = 10,
		look = "smoke",
		onTick = function(target)
			local crouched = target:GetAttribute("Crouching") or target:GetAttribute("Crawling")
			if crouched and (low[target] or 0) < os.clock() then
				return
			end
			Kit.show(target, "Smoked", true, 0.7)
			if not Kit.isBig(target) then
				Status.blind(target, 0.7)
				c:slow(target, if target:GetAttribute("Crouching") == nil then 0.5 else 0.7, 0.7)
			end
			blow(c, target, 0.5, false, nil, "")
		end,
	})
	c:wait(6)
	off()
end

-- Trickster -----------------------------------------------------------------------------------------------------------

-- Gone, and only a thread of smoke behind you. When you strike, the flame races along it.
Fire["Candle Trick"] = function(c)
	local points = { c.root.Position }
	local loop: { Vector3 }? = nil
	local struck = false
	c:hide(3.1)
	c:tell("thread", { at = c:floor(c.root.Position), time = 3.2 })
	local offs = {
		Kit.on(Kit.swings, function(character)
			struck = struck or character == c.caster
		end),
		Kit.on(Kit.blows, function(attacker)
			struck = struck or attacker == c.caster
		end),
	}
	Kit.loop(c, 3, 0.1, function(gone)
		local here = c.root.Position
		if (here - points[#points]).Magnitude > 1.5 then
			table.insert(points, here)
			c:tell("thread", { at = c:floor(here), time = 3.2 - gone })
			loop = Loop.closed(points, 8, 14) -- 14 points of about 2 studs: the stretch right behind you always touches
		end
		for _, enemy in c:enemies(here, 40) do -- monsters walk along the smoke
			if not enemy:GetAttribute("Lure") then
				Kit.show(enemy, "Lure", points[math.max(1, #points - 8)], 0.5)
			end
		end
		return struck or loop ~= nil or (gone > 0.2 and not c.caster:GetAttribute("Hidden"))
	end)
	for _, off in offs do
		off()
	end
	c:reveal(c.caster)
	table.insert(points, c.root.Position)
	local met: { [Model]: boolean } = {}
	local function scorch(enemy: Model)
		if not met[enemy] then
			met[enemy] = true
			blow(c, enemy, 4)
			Status.blind(enemy, 1.5)
		end
	end
	local ring = loop
	if ring then
		local middle, radius = Loop.measure(ring)
		c:tell("burst", { base = "burst", at = middle, radius = radius })
		for _, enemy in c:enemies(middle, radius + 6) do
			if Loop.inside(ring, c:at(enemy)) then
				scorch(enemy)
			end
		end
	end
	for i = #points, 2, -1 do -- from you back to where you vanished
		local a, b = points[i], points[i - 1]
		c:tell("fuse", { at = c:floor(b), i = i })
		for _, enemy in c:enemies((a + b) / 2, 8) do
			if Loop.near(a, b, c:at(enemy)) < 4.5 then
				scorch(enemy)
			end
		end
		task.wait((a - b).Magnitude / 100)
	end
end

-- Looks like a wall of stone. It is only ash, and it is still hot.
Fire["Only Ash"] = function(c)
	local at, dir = c:spot(40), c:flat()
	local side = dir:Cross(UP)
	local a, b = at - side * 12, at + side * 12
	local swallowed, fallen = 0, false
	local wall: Thing = nil :: any
	for _, enemy in c:enemies(at, 14) do
		if Loop.near(a, b, c:at(enemy) * FLAT + UP * a.Y) < 3.5 then
			blow(c, enemy, 3)
			local out = ((c:at(enemy) - at):Dot(dir) >= 0 and dir or -dir) * 45
			c:push(enemy, out + UP * 5, 0.2)
		end
	end
	wall = c:wall({
		at = at,
		dir = dir,
		length = 24,
		height = 12,
		thick = 2,
		time = 7,
		health = 1e6,
		solid = false,
		look = "ashwall",
		onShot = function(shot)
			if World.hostile(c.caster, shot.caster) and shot.alive then
				shot.alive = false
				swallowed += 1
				c:tell("puff", { at = shot.at })
				if swallowed >= 3 then
					fallen = true
					c:stop(wall)
				end
			end
		end,
	})
	Kit.loop(c, 7, 0.1, function(gone)
		if fallen or not wall.alive then
			return true
		end
		if gone < 0.6 then
			return nil
		end
		for _, enemy in c:enemies(at, 15) do
			if Loop.near(a, b, c:at(enemy) * FLAT + UP * a.Y) < 3 then
				c:stop(wall)
				local here = c:floor(c:at(enemy))
				c:tell("ashfall", { at = here, radius = 12 })
				for _, near in c:enemies(here, 12) do
					blow(c, near, 5)
					Status.blind(near, 1)
				end
				return true
			end
		end
		return nil
	end)
end

-- Support -------------------------------------------------------------------------------------------------------------

-- Whoever burns is a torch: friends in its light heal, and it cannot see past its own flames.
Fire["Living Torches"] = function(c)
	local at = Kit.toss(c, "toss", 45, 140)
	c:tell("burst", { base = "burst", at = at, radius = 10 })
	for _, enemy in c:enemies(at, 10) do
		blow(c, enemy, 2)
	end
	local width: { [Model]: number } = {}
	local function out(torch: Model)
		local wide = width[torch]
		width[torch] = nil
		torch:SetAttribute("Torch", nil)
		c:tell("glow", { at = c:floor(c:at(torch)), radius = wide / 2 })
		for _, friend in c:allies(c:at(torch), wide / 2) do
			c:heal(friend, (if wide >= 45 then 2.5 else 1) * Kit.BLOW)
		end
	end
	local off = Kit.on(Kit.blows, function(attacker, target, kind)
		if width[target] and kind == "weapon" and World.ally(c.caster, attacker) then
			width[target] = math.min(45, width[target] + 3)
		end
	end)
	Kit.loop(c, 6, 0.25, function()
		for _, enemy in c:enemies(c.root.Position, 60) do
			if burning(enemy) and not width[enemy] then
				width[enemy] = if Kit.isBig(enemy) then 45 else 25
			end
		end
		local healed: { [Model]: number } = {}
		for torch, wide in table.clone(width) do
			if not World.living(torch) or not burning(torch) then
				out(torch)
				continue
			end
			Kit.show(torch, "Torch", wide, 0.6)
			if not Kit.isBig(torch) then
				Status.blind(torch, 0.5)
			end
			for _, friend in c:allies(c:at(torch), wide / 2) do
				if (healed[friend] or 0) < 2 then
					healed[friend] = (healed[friend] or 0) + 1
					c:heal(friend, 0.1 * Kit.BLOW, "")
				end
			end
		end
		return nil
	end)
	off()
	for torch in table.clone(width) do
		out(torch)
	end
end

-- Hot wax pulls them into one lump that slides along with you until the wick is down.
Fire["One Candle"] = function(c)
	local prey = Kit.prey(c, 35)
	if not prey then
		c:tell("lick", { from = c:hand(), at = c:spot(35), time = 0.2 })
		c:cooldown(2)
		return
	end
	c:tell("lick", { from = c:hand(), at = c:at(prey), time = 0.2 })
	c:wait(0.15)
	if blow(c, prey, 2, false) <= 0 then
		return
	end
	if Kit.isBig(prey) then -- too heavy: it is you who flies
		local move = c:at(prey) - c.root.Position
		if move.Magnitude > 10 then
			c:dash({ dir = move, distance = move.Magnitude - 7, time = 0.25, look = "slip" })
		end
	end
	local start = c:at(prey)
	local lump = { prey }
	local function stick(enemy: Model)
		if #lump < 4 and not table.find(lump, enemy) then
			table.insert(lump, enemy)
			Kit.show(enemy, "Waxed", true, 3)
		end
	end
	Kit.show(prey, "Waxed", true, 3)
	c:pull(prey, c:front(6), 90, 0.35)
	local free: { [Model]: boolean } = {}
	local wick, sped, started = 3, false, os.clock()
	local offs = {
		Kit.on(Kit.dashes, function(character)
			if table.find(lump, character) and os.clock() - started > 1 then
				free[character] = true
				character:SetAttribute("Waxed", nil)
			end
		end),
		Kit.on(Kit.blows, function(attacker, target, kind)
			local fire = kind == "ability" and os.clock() - started > 0.4
			if fire and attacker == c.caster and not sped and table.find(lump, target) then
				sped = true
				wick -= 1
			end
		end),
	}
	Kit.loop(c, 3, 0.1, function(gone)
		if gone < 0.5 then
			for _, enemy in c:enemies(start, 10) do -- who stood around it goes along
				if not Kit.isBig(enemy) then
					stick(enemy)
				end
			end
		end
		local slide = Kit.running(c) * 8
		for _, enemy in lump do
			if not free[enemy] and not Kit.isBig(enemy) and World.living(enemy) and gone > 0.35 then
				c:slow(enemy, 0, 0.25)
				local gap = (c:at(prey) - c:at(enemy)) * FLAT
				local close = if gap.Magnitude > 5 then gap.Unit * 14 else Vector3.zero
				if slide.Magnitude > 0 or close.Magnitude > 0 then
					c:push(enemy, slide + close, 0.12)
				end
			end
		end
		return gone >= wick
	end)
	for _, off in offs do
		off()
	end
	for _, enemy in lump do
		enemy:SetAttribute("Waxed", nil)
		if not free[enemy] and World.living(enemy) then
			blow(c, enemy, 5)
		end
	end
	c:tell("burst", { base = "burst", at = c:floor(c:at(prey)), radius = 7 })
end

return Fire

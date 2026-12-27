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
				blow(c, enemy, math.min(8, 4 + math.floor(r / 7.5)))
			end
		end
		return gone >= 1.05
	end)
end

-- All fires you lit fly back into your palm. The longer they have burned, added up, the hotter the sun you flick; where it
-- lands the flames go home, and everyone they came from stands in fire.
local HEAT = { 6, 7.5, 9, 10.5, 12 }
Fire["Flicked Sun"] = function(c)
	local prey = c:target(100)
	local drunk: { Model }, from, burned = {}, {}, 0
	for _, enemy in c:enemies(c.root.Position, 50) do
		local mine = Status.layers(enemy, "Fire") > 0 and Status.by(enemy, "Fire") == c.caster
		if mine and (c:at(enemy) - c.root.Position):Dot(c:flat()) > -4 then
			table.insert(drunk, enemy)
			table.insert(from, c:at(enemy))
			burned += Status.age(enemy, "Fire")
			Status.take(enemy, "Fire", 99)
			Kit.show(enemy, "Ember", true, 1.6)
		end
	end
	local heat = math.min(4, math.floor(burned / 2)) -- blue from 8 s of burning on
	c:tell("drink", { from = from, heat = heat, time = 0.5 })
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
	local struck = false
	c:shot({
		from = start,
		dir = dir,
		speed = 200,
		range = 100,
		radius = 1.5,
		look = "sun",
		size = 1 + heat * 0.25,
		onHit = function(target)
			struck = true
			if heat >= 4 then
				c:breakGuard(target)
				require(script.Parent.Parent.Parent.Parent.Combat.Harm).lower(target)
			end
			local at = c:at(target)
			c:tell("sunhit", { at = at, heat = heat })
			blow(c, target, HEAT[heat + 1], true, nil, "", 25)
			for _, enemy in drunk do
				enemy:SetAttribute("Ember", nil)
				if enemy ~= target and World.living(enemy) then
					c:tell("hop", { from = at, at = c:at(enemy), time = 0.15 })
					blow(c, enemy, HEAT[heat + 1] / 2)
				end
			end
		end,
		onEnd = function(at)
			if struck then
				return
			end
			for _, enemy in drunk do
				enemy:SetAttribute("Ember", nil)
				c:tell("hop", { from = at, at = c:at(enemy), time = 0.3 })
				Status.add(enemy, "Fire", c.caster)
			end
		end,
	})
end

-- Battle mage ---------------------------------------------------------------------------------------------------------

-- A strip of ground you set on fire: burning until `out`, black until `black`.
type Strip = { a: Vector3, b: Vector3, half: number, out: number, black: number }
type Field = { strips: { Strip }, link: number }
local fields: { [Model]: Field } = setmetatable({}, { __mode = "k" }) :: any

local function flat(at: Vector3): Vector3
	return at * FLAT
end

-- Your own burned ground: nothing is left there for your fires to eat.
local function black(caster: Model, at: Vector3): boolean
	local field = fields[caster]
	local now = os.clock()
	for _, strip in (if field then field.strips else {}) :: { Strip } do
		local gap = Loop.near(flat(strip.a), flat(strip.b), flat(at))
		if now >= strip.out and now < strip.black and gap <= strip.half and math.abs(at.Y - strip.a.Y) < 9 then
			return true
		end
	end
	return false
end

-- Strip after strip of burning ground. Strips that touch are one fire, and from the third on it creeps by itself.
Fire["Burn the Field"] = function(c)
	local now = os.clock()
	local field: Field = fields[c.caster] or { strips = {}, link = 0 }
	fields[c.caster] = field
	for i = #field.strips, 1, -1 do
		if field.strips[i].black < now then
			table.remove(field.strips, i)
		end
	end
	local feet = c:floor(c.root.Position)
	local a = feet + c:flat() * 9 -- the ends are round, so the strip begins 2 studs before you
	local new: Strip =
		{ a = a, b = c:floor(World.short(a + UP * 2, c:flat() * 10)), half = 7, out = now + 3, black = now + 8 }

	-- everything that burns and touches is one fire
	local joined, seen = { new }, { [new] = true }
	local i = 1
	while i <= #joined do
		local one = joined[i]
		for _, other in field.strips do
			local gap = math.huge
			for _, share in { 0, 0.5, 1 } do
				gap = math.min(gap, Loop.near(flat(other.a), flat(other.b), flat(one.a:Lerp(one.b, share))))
			end
			if not seen[other] and other.out > now and gap <= one.half + other.half + 1 then
				seen[other] = true
				table.insert(joined, other)
			end
		end
		i += 1
	end
	field.link = if #joined > 1 then field.link + 1 else 1
	table.insert(field.strips, new)
	local grow = if field.link >= 3 then 6 else 0
	c:tell("strip", { at = new.a, to = new.b, radius = new.half, time = 3, grow = grow })

	local function standing(strip: Strip): { Model }
		local list = {}
		for _, enemy in c:enemies((strip.a + strip.b) / 2, strip.half + 9) do
			local at = c:at(enemy)
			local on = Loop.near(flat(strip.a), flat(strip.b), flat(at)) <= strip.half + 1
			if on and at.Y - strip.a.Y < 9 and not black(c.caster, at) then
				table.insert(list, enemy)
			end
		end
		return list
	end
	c:wait(0.15)
	local met: { [Model]: boolean } = {}
	for k, strip in joined do
		if k > 1 then
			c:tell("strip", { at = strip.a, to = strip.b, radius = strip.half, time = 0.5, flare = true })
		end
		for _, enemy in standing(strip) do
			if not met[enemy] then
				met[enemy] = true
				blow(c, enemy, 1)
			end
		end
	end
	Kit.loop(c, 2.85, 0.25, function(_, dt)
		new.half += grow * dt
		for _, enemy in standing(new) do
			if not burning(enemy) then
				Status.add(enemy, "Fire", c.caster)
			end
		end
		local here = c.root.Position
		local inside = Loop.near(flat(new.a), flat(new.b), flat(here)) <= new.half and here.Y - new.a.Y < 6
		if grow > 0 and inside and not black(c.caster, here) then
			c:pay(0.5 * Kit.BLOW * dt)
		end
	end)
	c:tell("char", { at = new.a, to = new.b, radius = new.half, time = 5 })
end

-- A fire nobody commands: it runs after whoever it has not eaten, grows with each one, and in the end comes for you.
Fire["Let It Loose"] = function(c)
	local dir = c:flat()
	local met: { [Model]: boolean } = {}
	local eaten = 0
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
		local size = math.min(16, 6 + 2 * eaten)
		beast.radius = size
		local fresh = Kit.nearest(c, beast.at, 60, function(enemy)
			return not met[enemy]
		end)
		local home = not fresh and eaten > 0 and gone > 1
		local goal = if fresh then c:at(fresh) elseif home then c.root.Position else nil
		if goal and gone > 0.4 then
			local want = (goal - beast.at) * FLAT
			if want.Magnitude > 1 then
				dir = Loop.turn(dir, want.Unit, math.rad(110) * dt)
			end
		end
		local move = dir * (23 + eaten) * dt
		-- it may leave the black ground it was born on, never enter it: it runs round it
		local function blocked(way: Vector3): boolean
			return black(c.caster, beast.at + way * size * 0.6)
		end
		if blocked(dir) and not black(c.caster, beast.at) then
			local round: Vector3? = nil
			for _, turn in { 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
				local way = CFrame.Angles(0, math.rad(turn), 0) * dir
				if not blocked(way) then
					round = way
					break
				end
			end
			if not round then
				c:stop(beast)
				return true
			end
			dir = round
			move = dir * move.Magnitude
		end
		if World.ray(beast.at + UP * 3, dir * (3 + move.Magnitude)) then
			c:stop(beast)
			return true
		end
		beast.at = c:floor(beast.at + move)
		c:tell("steer", { thing = beast.id, at = beast.at, size = size })
		for _, enemy in c:enemies(beast.at, size) do
			if not met[enemy] and not black(c.caster, c:at(enemy)) then
				met[enemy] = true
				eaten += 1
				blow(c, enemy, 3)
			end
		end
		if home and (c.root.Position - beast.at).Magnitude < size and not black(c.caster, c.root.Position) then
			c:pay(3 * Kit.BLOW)
			Status.add(c.caster, "Fire", c.caster)
			c:tell("burst", { base = "burst", at = beast.at, radius = size })
			c:stop(beast)
			return true
		end
		return nil
	end)
end

-- Shooter -------------------------------------------------------------------------------------------------------------

-- Spring aside and shoot. Every hit knocks sparks out of the back of the body, and where they land you may spring again.
Fire["Sparks Fly"] = function(c)
	local sprung = 0
	local function spring(who: Cast)
		sprung = os.clock()
		local side = who:flat():Cross(UP)
		local away = Kit.running(who):Dot(side)
		local dir = if math.abs(away) > 0.3 then side * math.sign(away) else -who:flat()
		task.spawn(function()
			who:dash({ dir = dir, distance = 15, time = 0.15, look = "slip" })
		end)
	end
	local ends = os.clock() + 7
	local offered = false
	local function offer() -- a spark has landed: the same key springs again, free
		if offered or os.clock() > ends then
			return
		end
		offered = true
		task.delay(math.max(0, sprung + 1.5 - os.clock()), function()
			local left = ends - os.clock()
			if left > 0.2 and c:alive() then
				c:recast(left, function(again)
					offered = false
					spring(again)
				end)
			end
		end)
	end
	local stroke = Kit.stroke()
	local met: { [Model]: boolean } = {}
	local function fan(target: Model, way: Vector3)
		if way.Magnitude < 0.1 then
			return
		end
		if stroke() then
			met = {} -- a weapon that hits several at once throws one lot of sparks at each body
		end
		local at, dir = c:at(target), way.Unit
		c:tell("fan", { at = at, dir = dir, radius = 20 })
		for _, enemy in c:enemies(at, 21) do
			local off = (c:at(enemy) - at) * FLAT
			if enemy ~= target and not met[enemy] and off.Magnitude > 0.1 and off.Unit:Dot(dir) > 0.8 then
				met[enemy] = true
				blow(c, enemy, 1)
				offer()
			end
		end
		local wall = World.ray(at, dir * 20)
		local spot = c:floor(if wall then wall.Position - dir else at + dir * 12)
		if wall then
			offer()
		end
		c:zone({
			at = spot,
			radius = 3,
			time = 2,
			every = 0.5,
			look = "patch",
			onTick = function(enemy)
				if not burning(enemy) then
					Status.add(enemy, "Fire", c.caster)
				end
			end,
		})
	end
	c:shot({
		speed = 170,
		range = 90,
		radius = 1.5,
		look = "spark",
		onHit = function(target)
			blow(c, target, 2)
			fan(target, (c:at(target) - c.root.Position) * FLAT)
		end,
	})
	spring(c)
	local off = Kit.on(Kit.blows, function(attacker, target, kind)
		if attacker == c.caster and kind == "weapon" then
			fan(target, (c:at(target) - c.root.Position) * FLAT)
		end
	end)
	c:wait(7)
	off()
end

-- Controller ----------------------------------------------------------------------------------------------------------

-- A burning house: smoke that sinks from the chest to the knee, clean air on the floor, and flames in every door.
Fire["Get Low"] = function(c)
	local at = c:spot(60)
	local start = os.clock()
	local dashed: { [Model]: number } = {}
	local off = Kit.on(Kit.dashes, function(character)
		dashed[character] = os.clock() + 0.6
	end)
	local house = c:zone({
		at = at,
		radius = 22.5,
		time = 6,
		every = 0.5,
		height = 10,
		look = "smoke",
		onTick = function(target)
			Kit.show(target, "Outlined", c.caster.Name, 0.8)
			local low = target:GetAttribute("Crawling") or (os.clock() - start < 3 and target:GetAttribute("Crouching"))
			if low then
				return
			end
			Kit.show(target, "Smoked", true, 0.7)
			if not Kit.isBig(target) then
				Status.blind(target, 0.7)
				c:slow(target, if target:GetAttribute("Crouching") == nil then 0.5 else 0.7, 0.7)
			end
			blow(c, target, 0.25, false, nil, "")
		end,
	})
	local inside: { [Model]: boolean } = {}
	Kit.loop(c, 6, 0.1, function()
		for enemy in table.clone(inside) do
			if World.living(enemy) and World.gap(enemy, at) > 22.5 then
				inside[enemy] = nil
				if (dashed[enemy] or 0) < os.clock() then
					blow(c, enemy, 3) -- out through the flames
				end
			end
		end
		for _, enemy in c:enemies(at, 21.5) do
			inside[enemy] = true
		end
		return not house.alive
	end)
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
					blow(c, near, 3)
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
			blow(c, enemy, 3)
		end
	end
	c:tell("burst", { base = "burst", at = c:floor(c:at(prey)), radius = 7 })
end

return Fire

--!strict
-- What each Shadow ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- A blow from behind, from hiding or from the shadow counts as hidden (see the rule below). A Loose Shadow standing
-- somewhere is a second body: `source` says where the next ability starts.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Shadow: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local BRIGHT = { "lit", "fuel", "sun", "dial" } -- places where shadow is weak
local BURNS = { Light = true, Fire = true, Lightning = true } -- magic that lights the dark up

local function flatUnit(way: Vector3, otherwise: Vector3): Vector3
	local flat = way * FLAT
	return if flat.Magnitude > 0.1 then flat.Unit else otherwise
end

local function bright(c: Cast, at: Vector3): boolean
	for _, tag in BRIGHT do
		if c:find(tag, at, 1)[1] then
			return true
		end
	end
	return false
end

local function facing(target: Model): Vector3
	local root = World.root(target)
	return if root then flatUnit(root.CFrame.LookVector, Vector3.zAxis) else Vector3.zAxis
end

-- Unseen: stronger from behind or hiding. Weaker on somebody who looks straight at you, and in bright places.
Cast.rules.Shadow = function(c: Cast, target: Model, damage: number, hit: Cast.Hit): number
	local amount = damage
	local hidden = hit.hidden == true
	local way = c.root.Position - c:at(target)
	if not hidden and c:unseen(target) then
		hidden = true
		amount *= 1.5 + 0.1 * c:layers(target)
	elseif not hidden and way.Magnitude > 0.1 and facing(target):Dot(way.Unit) > 0.9 then
		amount *= 0.85
	end
	if bright(c, c:at(target)) then
		amount *= 0.75
	end
	local coat = c.mem.coat
	if hidden and coat and coat.alive and coat.ends < c.mem.coatMost then
		coat.ends = math.min(coat.ends + 2, c.mem.coatMost)
	end
	return amount
end

-- Where the next ability starts: your loose shadow while it stands, else you.
local function source(c: Cast): (Vector3, boolean)
	local shade = c.mem.shade
	if shade and shade.alive then
		c:tell("lend", { at = shade.at })
		return shade.at, true
	end
	return c.root.Position, false
end

-- Slides along the ground, bends toward one enemy and slips round one corner. Jumping clears it.
Shadow["Long Reach"] = function(c)
	local from, loose = source(c)
	local dir = flatUnit(c.aim - from, c:flat())
	local prey = c:target(48)
	local shot = c:shot({
		from = c:floor(from + dir * 2) + UP * 0.9,
		dir = dir,
		speed = 72,
		range = 54,
		radius = 1.5,
		damage = 13,
		bounces = 1,
		slow = 0.5,
		slowTime = 1,
		hidden = loose or nil,
		look = "arm",
		onHit = function(target: Model)
			c:tell("grab", { target = target })
		end,
	})
	c:every(0.05, 20, function()
		if not shot.alive then
			return false
		end
		shot.at = Vector3.new(shot.at.X, c:floor(shot.at).Y + 0.9, shot.at.Z)
		local way = flatUnit(shot.velocity, dir)
		if prey then
			local turn = if shot.bounced > 0 then 0.6 else 0.16
			way = flatUnit(way:Lerp(flatUnit(c:at(prey) - shot.at, way), turn), way)
		end
		shot.velocity = way * 72
		return nil
	end)
end

-- The lower the sun, the longer the shadow and the easier the needle finds it.
Shadow["Heel Pin"] = function(c)
	local prey = c:target(42)
	local at = if prey then c:floor(c:at(prey)) else c:spot(38)
	local reach = 3.5 + 2.5 * (1 - math.clamp(Lighting:GetSunDirection().Y, 0, 1))
	if bright(c, at) then
		reach *= 0.55
	end
	c:tell("needle", { at = at, time = 0.25, radius = reach })
	c:wait(0.25)
	c:burst({
		at = at,
		radius = reach,
		damage = 11,
		layers = 2,
		root = 0.8,
		look = "nail",
		each = function(target: Model)
			c:tell("strain", { target = target, at = at, time = 0.8 })
		end,
	})
end

-- Under the floor for 1.5 s. Little of a blow gets through; press again to come up early.
Shadow["Dusk Dive"] = function(c)
	local up = false
	local guard = c:guard({ time = 1.6, keep = 0.2, look = "" })
	c:hide(1.6)
	local buff: Cast.Buff
	buff = c:buff({
		time = 1.5,
		speed = 1.6,
		look = "under",
		onHit = function()
			buff.stop()
		end,
		onEnd = function()
			if up then
				return
			end
			up = true
			guard.stop()
			c:burst({ radius = 6, damage = 15, hidden = true, lift = 14, look = "surface" })
			c:reveal(c.caster)
		end,
	})
	c:recast(1.4, function()
		buff.stop()
	end)
	c:dash({ distance = 12, time = 0.2, look = "quiet" })
end

Shadow["Loose Shadow"] = function(c)
	if c.mem.shade then
		c:stop(c.mem.shade)
	end
	local shade: Cast.Thing
	shade = c:minion({
		at = c:front(3, 5),
		time = 10,
		health = 40,
		speed = 0,
		size = 5,
		goal = "stay",
		tag = "shade",
		look = "shade",
		onEnd = function(thing: Cast.Thing)
			local body = thing.model and thing.model:FindFirstChildOfClass("Humanoid")
			local own = World.living(c.caster)
			if body and body.Health <= 0 and own then
				own.Health = math.max(1, own.Health - 8) -- it is still a part of you
				c:tell("ache", { target = c.caster })
			end
		end,
	})
	c.mem.shade = shade
end

Shadow["Lampblack"] = function(c)
	local from = source(c)
	local at = c:spot(32)
	c:tell("throw", { from = from, to = at, time = 0.25 })
	c:wait(0.25)
	c:zone({
		at = at,
		radius = 10,
		time = 6,
		tag = "soot",
		look = "soot",
		onEnter = function(target: Model)
			c:hit(target, 6, { slow = 0.7, slowTime = 1 })
		end,
		onTick = function(target: Model, zone: Cast.Thing)
			c:hide(0.7, target) -- nobody can be picked out in here
			if (os.clock() - zone.born) % 1.5 < 0.5 then
				c:add(target, 1)
			end
		end,
		onAlly = function(target: Model)
			c:hide(0.7, target)
		end,
		onBeat = function(zone: Cast.Thing)
			if bright(c, zone.at) then
				c:stop(zone, "break")
			end
		end,
		onShot = function(shot: Cast.Shot, zone: Cast.Thing)
			if BURNS[shot.cast.kind] then
				c:stop(zone, "break")
			end
		end,
	})
end

Shadow["Swallowing Cloak"] = function(c)
	c:guard({
		time = 1.4,
		melee = false,
		once = true,
		look = "cloak",
		onBlock = function(_: Model?, damage: number)
			local kept = math.clamp(damage * 1.2, 14, 36)
			local bulge = c:buff({ time = 8, look = "bulge" })
			c:count("1")
			c:recast(8, function(again: Cast)
				bulge.stop()
				again:count(nil)
				again:shot({ damage = kept, speed = 80, radius = 1.8, size = 1.4, layers = 2, look = "spit" })
			end)
			c:after(8, function()
				c:count(nil)
			end)
		end,
	})
end

-- Is this place out of the sun?
local function shaded(at: Vector3): boolean
	local sun = Lighting:GetSunDirection()
	return sun.Y <= 0.02 or World.ray(at + UP * 0.3, sun * 70) ~= nil
end

-- Lies in the nearest real shadow around the aimed spot; with none there, in your own shadow at your feet.
Shadow["Waiting Shade"] = function(c)
	local spot = c:spot(28)
	local at: Vector3? = if shaded(spot) then spot else nil
	for i = 0, 15 do
		if at then
			break
		end
		local angle, far = i * math.pi / 4, if i < 8 then 4 else 8
		local place = c:floor(spot + Vector3.new(math.cos(angle), 0, math.sin(angle)) * far)
		at = if shaded(place) then place else nil
	end
	local foot = at or c:floor(c.root.Position)
	c:trap({
		at = foot,
		radius = 5,
		arm = 0.8,
		time = 20,
		look = "waiting",
		onTrigger = function(target: Model)
			c:rooted(target, 0.5)
			c:zone({
				at = foot,
				radius = 6,
				time = 1.5,
				damage = 7,
				hidden = true,
				slow = 0.5,
				slowTime = 0.6,
				look = "hands",
			})
		end,
	})
end

Shadow["Night Parasol"] = function(c)
	local left = 120
	local zone: Cast.Thing
	zone = c:zone({
		host = c.caster,
		radius = 7,
		time = 5,
		look = "parasol",
		onAlly = function(target: Model)
			c:guard({
				target = target,
				time = 0.55,
				melee = false,
				front = true,
				look = "",
				onBlock = function(attacker: Model?, damage: number)
					left -= damage
					c:tell("drum", { at = c:at(target), from = if attacker then c:at(attacker) else nil })
					if left <= 0 then
						c:stop(zone, "break")
					end
				end,
			})
		end,
	})
end

local PUPPETS = 6

Shadow["Puppet Screen"] = function(c)
	local screen = c:buff({ time = 4.2, look = "screen" })
	for i = 1, PUPPETS do
		if not c.held and i > 1 then
			break
		end
		c:slow(c.caster, 0.4, 0.8)
		local at = c:spot(30)
		if flatUnit(at - c.root.Position, c:flat()):Dot(facing(c.caster)) > 0.2 then
			c:tell(`beast{(i - 1) % 3 + 1}`, { from = c:front(4) + UP * 3, to = at + UP * 2, time = 0.3 })
			c:after(0.3, function()
				c:burst({ at = at + UP * 2, radius = 5.5, damage = 9, hidden = i % 3 == 0, look = "bite" })
			end)
		end
		c:wait(0.65)
	end
	screen.stop()
end

Shadow["Borrowed Shade"] = function(c)
	local prey = c:target(45)
	if prey then
		c:hit(prey, 8, { look = "" })
		c:tell("tear", { target = prey })
		c:mark(prey, "Shadeless", 6)
	end
	c:buff({
		time = 6,
		speed = 1.3,
		look = "borrowed",
		every = 0.25,
		onTick = function()
			c:reveal(c.caster)
			if prey then
				c:reveal(prey)
			end
		end,
	})
end

local COAT, COAT_MOST = 10, 18 -- seconds, and the most with hidden hits

Shadow["Starless Armour"] = function(c)
	local struck = 0
	local coat: Cast.Buff
	c.mem.coatMost = os.clock() + COAT_MOST
	coat = c:buff({
		time = COAT_MOST,
		armour = 0.85,
		speed = 1.1,
		every = 0.25,
		look = "coat",
		onHit = function()
			struck = os.clock()
		end,
		onTick = function()
			local still = (c.root.AssemblyLinearVelocity * FLAT).Magnitude < 1.5
			if bright(c, c.root.Position) then
				c:reveal(c.caster)
			elseif still and os.clock() - struck > 1 then
				c:hide(0.5)
			end
		end,
	})
	coat.ends = os.clock() + COAT
	c.mem.coat = coat
end

Shadow["Sun Eater"] = function(c)
	local at = c:spot(36)
	c:zone({ at = at, radius = 11, time = 1.5, look = "jaws", slow = 0.7 })
	c:wait(1.5)
	for _, target in c:enemies(at, 11) do
		local blind = c:unseen(target)
		c:hit(target, if blind then 30 else 26, { layers = 2, hidden = blind, push = (at - c:at(target)) * 2 }, at)
	end
	c:tell("snap", { at = at, radius = 11 })
end

Shadow["Behind You"] = function(c)
	local prey = c:target(30)
	local goal = if prey then nil else c:floor(c:front(14))
	c:tell("sink", { target = prey, at = goal })
	c:wait(0.35)
	local at = goal or c.root.Position
	if prey and World.living(prey) then
		at = c:at(prey) - facing(prey) * 4
	end
	c:blink(at, "rise")
	if prey then
		c:face(c:at(prey))
	end
	c:hide(1.5)
	local ready: Cast.Buff
	ready = c:buff({
		time = 1.5,
		power = 1.25,
		look = "ready",
		onHit = function()
			ready.stop()
		end,
	})
end

Shadow["Two Against One"] = function(c)
	for blow = 1, 2 do
		local at = c:front(4)
		local side = if blow == 1 then -1 else 1
		c:tell("punch", { at = at, side = side })
		for _, target in c:enemies(at, 4) do
			c:hit(target, 5, { layers = 0 })
			local far = c:at(target) + flatUnit(c:at(target) - c.root.Position, c:flat()) * 3.4
			c:tell("answer", { target = target, from = far, side = side })
			c:after(0.09, function()
				c:hit(target, 5.5, { hidden = true, push = 3 }, far)
			end)
		end
		c:wait(0.15)
	end
end

Shadow["Black Dog"] = function(c)
	local ward = c:friend(50)
	local bitten = false
	c:minion({
		at = c:at(ward) + c:flat() * 4,
		time = 15,
		health = 70,
		speed = 30,
		size = 3.4,
		every = 0.3,
		sight = 24,
		look = "dog",
		act = function(dog: Cast.Thing)
			local home = c:at(ward)
			local prey: Model? = nil
			for _, target in c:enemies(home, 20) do
				if target:GetAttribute("Hidden") then
					c:reveal(target)
					c:tell("bark", { at = dog.at, to = c:at(target) })
				end
				prey = prey or target
			end
			local root = World.root(ward)
			dog.data.goal = if prey
				then c:at(prey)
				else home + (if root then root.CFrame.RightVector * 4 else Vector3.xAxis * 4)
			local due = dog.data.due or 0
			if prey and (c:at(prey) - dog.at).Magnitude < 7 and os.clock() > due then
				dog.data.due = os.clock() + 1.5
				c:hit(prey, if bitten then 8 else 16, { slow = 0.6, slowTime = 1, look = "fangs" }, dog.at)
				bitten = true
			end
		end,
	})
end

-- The ally is dragged along inside your shadow. A hit on you throws them out. Alone, you fold into your own.
Shadow["Under My Coat"] = function(c)
	local friend = c:friend(30)
	local own = friend == c.caster
	local time = if own then 1.2 else 3
	local root = World.root(friend)
	if not root then
		return
	end
	local parts: { Instance } = {}
	local guard = c:guard({ target = friend, time = time, look = "" })
	c:hide(time, friend)
	c:silence(friend, time)
	if not own then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent = root
		b.Position = Vector3.new(0, 0, 2.5)
		b.Parent = c.root
		local pull = Instance.new("AlignPosition")
		pull.Attachment0, pull.Attachment1 = a, b
		pull.MaxForce, pull.MaxVelocity, pull.Responsiveness = 1e6, 90, 60
		pull.Parent = root
		parts = { a, b, pull }
	end
	local coat: Cast.Buff
	coat = c:buff({
		time = time,
		look = "pocket",
		onHurt = if own
			then nil
			else function()
				coat.stop()
			end,
		onEnd = function()
			for _, part in parts do
				part:Destroy()
			end
			guard.stop()
			c:reveal(friend)
			if not own then
				c:unsilence(friend)
			end
			c:tell("unfold", { target = friend })
		end,
	})
end

local function watched(c: Cast, friend: Model): boolean
	local at = c:at(friend)
	for _, target in c:enemies(at, 45) do
		local eye = c:at(target)
		local way = at - eye
		if way.Magnitude > 0.1 and facing(target):Dot(way.Unit) > 0.6 and not World.ray(eye, way) then
			return true
		end
	end
	return false
end

Shadow["Night Dew"] = function(c)
	c:zone({
		host = c:friend(45),
		radius = 9,
		time = 6,
		every = 0.75,
		look = "dew",
		onAlly = function(target: Model)
			if watched(c, target) and not target:GetAttribute("Hidden") then
				c:tell("dry", { target = target })
			else
				c:heal(target, 5, "drop")
			end
		end,
	})
end

local BATS = 9

-- They leave behind your back, sweep wide round the enemy and come at it from the far side.
Shadow["Bat Cloud"] = function(c)
	local from = source(c)
	local prey = c:target(55)
	local goal = if prey then c:at(prey) else c:spot(35) + UP * 2
	local way = flatUnit(goal - from, c:flat())
	local side = way:Cross(UP)
	for i = 1, BATS do
		local lean = (i - (BATS + 1) / 2) / (BATS / 2)
		local wide = side * (if lean < 0 then -1 else 1) * (9 + 7 * math.abs(lean))
		local shot = c:shot({
			from = from + UP * (1 + i % 3),
			dir = way * 0.2 + side * lean * 1.6 + UP * 0.6,
			speed = 62,
			range = 190,
			radius = 1.6,
			damage = 3.2,
			layers = if i % 3 == 0 then 1 else 0,
			hidden = true,
			look = "bat",
		})
		local step = 0
		c:every(0.05, 60, function()
			if not shot.alive then
				return false
			end
			if prey and World.living(prey) then
				goal = c:at(prey)
			end
			local points = { (from + goal) / 2 + wide + UP * 5, goal + way * 12 + wide * 0.4 + UP * 4, goal }
			local to = points[math.min(step + 1, 3)] - shot.at
			if step < 2 and to.Magnitude < 7 then
				step += 1
			end
			local dir = shot.velocity.Unit:Lerp(to.Unit, 0.3)
			shot.velocity = (if dir.Magnitude > 0.05 then dir.Unit else to.Unit) * 62
			return nil
		end)
		if i % 3 == 0 then
			c:wait(0.08)
		end
	end
end

Shadow["Blind Wall"] = function(c)
	local at = c:floor(c:front(10))
	local dir = c:flat()
	local wall: Cast.Thing
	wall = c:wall({
		at = at,
		dir = dir,
		length = 18,
		height = 10,
		thick = 1.6,
		time = 5,
		health = 120,
		look = "plaster",
		onShot = function(shot: Cast.Shot, thing: Cast.Thing)
			if BURNS[shot.cast.kind] and World.hostile(shot.caster, c.caster) then
				c:stop(thing, "melt")
			end
		end,
	})
	c:every(0.5, 10, function(i: number)
		if not wall.alive then
			return false
		end
		if bright(c, wall.at) then
			c:stop(wall, "melt")
			return false
		end
		for _, target in c:enemies(at + dir * 10, 16) do
			local humanoid = World.living(target)
			if (c:at(target) - at):Dot(dir) > 0 and humanoid then
				if i == 1 then
					c:add(target, 1)
				end
				if not Players:GetPlayerFromCharacter(target) then
					humanoid:MoveTo(c:at(target)) -- it has lost you
					c:slow(target, 0.5, 0.6)
				end
			end
		end
		return nil
	end)
end

Shadow["Empty Coat"] = function(c)
	c:guard({
		time = 0.4,
		once = true,
		look = "flinch",
		onBlock = function(attacker: Model?)
			c:tell("husk", { at = c.root.Position })
			if attacker and World.root(attacker) and (c:at(attacker) - c.root.Position).Magnitude < 60 then
				c:blink(c:at(attacker) - facing(attacker) * 4, "rise")
				c:face(c:at(attacker))
				c:add(attacker, 1)
			end
			c:cooldown(4)
		end,
	})
end

return Shadow

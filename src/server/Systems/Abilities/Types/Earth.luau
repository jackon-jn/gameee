--!strict
-- What each Earth ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Footing: each second with both feet on the ground gives a ring (up to 3). Rings make every earth ability larger and
-- stronger and the caster harder to move; leaving the ground loses them all.
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local Status = require(script.Parent.Parent.Status)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Earth: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local AIR = Enum.Material.Air
-- Floors nobody can dig through.
local HARD: { [Enum.Material]: true } = {
	[Enum.Material.Metal] = true,
	[Enum.Material.DiamondPlate] = true,
	[Enum.Material.Marble] = true,
	[Enum.Material.Concrete] = true,
	[Enum.Material.Pavement] = true,
	[Enum.Material.Cobblestone] = true,
	[Enum.Material.Brick] = true,
	[Enum.Material.WoodPlanks] = true,
}

-- Footing and weight ------------------------------------------------------------------------------------------------------

local function rings(c: Cast): number
	return c.mem.rings or 0
end

-- How much larger things are with Footing.
local function grow(c: Cast): number
	return 1 + 0.1 * rings(c)
end

local function standing(target: Model): boolean
	local humanoid = World.living(target)
	return humanoid ~= nil and humanoid.FloorMaterial ~= AIR
end

-- For `time` seconds pushes move this body far less (the push code reads `Braced`).
local braced: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function brace(target: Model, time: number)
	local ends = os.clock() + time
	braced[target] = math.max(braced[target] or 0, ends)
	target:SetAttribute("Braced", true)
	task.delay(time + 0.02, function()
		if (braced[target] or 0) <= os.clock() then
			braced[target] = nil
			target:SetAttribute("Braced", nil)
		end
	end)
end

local function unbrace(target: Model)
	braced[target] = nil
	target:SetAttribute("Braced", nil)
end

-- Heavy bodies jump lower while the weight is on them.
local function weigh(c: Cast, target: Model)
	Status.jump(target, "Earth", 1 - 0.1 * math.min(5, c:layers(target) + 1), 4)
end

Cast.ticking.Earth = function(c: Cast)
	local mem = c.mem
	local now = os.clock()
	mem.beat = now
	if c:grounded() or now < (mem.keep or 0) then
		mem.since = mem.since or now
	else
		mem.since = nil
	end
	local count = if mem.since then math.min(3, math.floor(now - mem.since)) else 0
	if count ~= mem.rings then
		mem.rings = count
		c:count(if count > 0 then string.rep("•", count) else nil)
	end
end

Cast.casting.Earth = function(c: Cast)
	-- Casters without a meter (monsters, rivals) count as well planted while they stand.
	if os.clock() - (c.mem.beat or -9) > 1 then
		c.mem.rings = if c:grounded() then 3 else 0
	end
	c.power *= 1 + 0.06 * rings(c)
	if rings(c) >= 2 then
		brace(c.caster, 0.8)
	end
end

Cast.rules.Earth = function(c: Cast, target: Model, damage: number, hit: Cast.Hit): number
	if (hit.layers or 1) > 0 then
		weigh(c, target)
	end
	-- The two abilities that flatten stone work.
	local crushes = c.name == "Quarry Maul" or c.name == "Gathered Knuckles"
	return if crushes and target:GetAttribute("Solid") then damage * 5 else damage
end

-- Carries the caster along the ground at `speed`, turning toward the aim by at most `turn` radians a second, for as
-- long as the key is held. `step` returning false ends it. Returns the last direction and whether a wall ended it.
local function glide(
	c: Cast,
	speed: number,
	turn: number,
	time: number,
	step: (dir: Vector3) -> boolean?
): (Vector3, boolean)
	local dir = c:flat()
	local attachment = Instance.new("Attachment")
	attachment.Parent = c.root
	local force = Instance.new("LinearVelocity")
	force.Attachment0 = attachment
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	force.PrimaryTangentAxis = Vector3.xAxis
	force.SecondaryTangentAxis = Vector3.zAxis
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.MaxForce = math.huge
	force.PlaneVelocity = Vector2.new(dir.X, dir.Z) * speed
	force.Parent = c.root
	local born, blocked = os.clock(), false
	while c:alive() and c.held and os.clock() - born < time do
		local dt = task.wait()
		local want = c:flat()
		local off = math.atan2(dir:Cross(want).Y, dir:Dot(want))
		dir = (CFrame.Angles(0, math.clamp(off, -turn * dt, turn * dt), 0) * dir).Unit
		force.PlaneVelocity = Vector2.new(dir.X, dir.Z) * speed
		if World.ray(c.root.Position - UP, dir * 4.5) then
			blocked = true
			break
		end
		if step(dir) == false then
			break
		end
	end
	force:Destroy()
	attachment:Destroy()
	if not c:alive() then
		coroutine.yield()
	end
	return dir, blocked
end

-- The abilities -----------------------------------------------------------------------------------------------------------

-- The rock pops up, hangs a blink, and is punched. With Footing it is larger and breaks into chunks.
Earth["Lofted Boulder"] = function(c)
	local size = grow(c)
	local chunks = rings(c)
	local from = c:front(4.5) + UP * 3.4
	c:tell("rise", { at = c:floor(from), radius = 1.7 * size, time = 0.32 })
	c:wait(0.32)
	c:shot({
		from = from,
		dir = c.aim - from,
		speed = 95,
		gravity = 8,
		radius = 1.9 * size,
		size = 1.7 * size,
		damage = 15,
		push = 38,
		lift = 12,
		look = "boulder",
		onEnd = function(at: Vector3, shot: Cast.Shot, target: Model?)
			local by = shot.cast -- a reflected boulder breaks for whoever sent it back
			by:burst({ at = at, radius = 5 * size, damage = 8, push = 16, layers = 0, look = "break" })
			for i = 1, chunks + 1 do
				local angle = i / (chunks + 1) * math.pi * 2 + 0.5
				local chunk = by:shot({
					from = at + UP * 1.2,
					dir = Vector3.new(math.cos(angle) * 26, 30, math.sin(angle) * 26),
					speed = 40,
					gravity = 70,
					range = 45,
					radius = 1,
					size = 0.6,
					damage = 6,
					layers = 0,
					look = "chunk",
				})
				if target then
					(chunk :: any).seen[target] = true
				end
			end
		end,
	})
end

-- Three seconds on a slab that ploughs people aside. A wall throws you off.
Earth["Slab Rider"] = function(c)
	local struck: { [Model]: number } = {}
	local size = grow(c)
	local buff = c:buff({ time = 3.1, look = "ride" })
	c:count("ride")
	local last, blocked = glide(c, 42, 1.3, 3, function(dir: Vector3)
		c.mem.keep = os.clock() + 0.5
		for _, target in c:enemies(c.root.Position + dir * 3, 4 * size) do
			if os.clock() - (struck[target] or -9) > 1 then
				struck[target] = os.clock()
				local side = dir:Cross(UP)
				local way = if (c:at(target) - c.root.Position):Dot(side) >= 0 then side else -side
				c:hit(target, 14, { push = way * 46 + dir * 18, lift = 24 })
			end
		end
		return nil
	end)
	c:count(nil)
	buff.stop()
	if blocked then
		c:burst({ at = c:front(3), radius = 6, damage = 12, push = 24, look = "crash" })
		c:push(c.caster, -last * 26 + UP * 34, 0.2)
	else
		c:push(c.caster, last * 24 + UP * 14, 0.14)
	end
end

-- Blocks stacked in rows. Pressing again kicks the whole wall forward.
Earth["Kickstone Wall"] = function(c)
	local size = grow(c)
	local wall = c:wall({ at = c:spot(12), length = 12 * size, height = 8, thick = 2, time = 6, health = 110 })
	c:recast(6, function(again)
		if not wall.alive then
			return
		end
		local dir: Vector3 = again:flat()
		local front: Vector3 = wall.data.dir
		if dir:Dot(front) < 0.3 then
			dir = front
		end
		local side = front:Cross(UP)
		again:tell("kick", { at = wall.at, dir = dir })
		again:stop(wall, "kick")
		for i = -2, 2 do
			again:shot({
				from = wall.at + side * i * 2.4 * size + UP * (2.6 + (i % 2) * 2) + dir * 1.5,
				dir = dir + UP * 0.06,
				speed = 78,
				range = 48,
				gravity = 16,
				radius = 1.7,
				size = 1.2,
				damage = 11,
				push = 42,
				lift = 12,
				look = "block",
			})
		end
	end)
end

-- Rooted for a moment: half the blow goes down through the feet and comes up behind the one who struck.
Earth["Through the Soles"] = function(c)
	local blows = 0
	brace(c.caster, 0.65)
	local guard
	guard = c:guard({
		time = 0.6,
		keep = 0.5,
		look = "rooted",
		onBlock = function(attacker, damage)
			blows += 1
			if blows >= 2 then
				guard.stop(true)
				return
			end
			local root = attacker and World.root(attacker)
			if not root then
				return
			end
			local away = (root.Position - c.root.Position) * FLAT
			local way = if away.Magnitude > 0.1 then away.Unit else c:flat()
			local at = c:floor(root.Position + way * 3.5)
			c:tell("ripple", { from = c:floor(c.root.Position), to = at, time = 0.28 })
			c:after(0.28, function()
				c:burst({
					at = at,
					radius = 4.2 * grow(c),
					damage = math.clamp(12 + damage * 0.5, 14, 28),
					push = -way * 30,
					lift = 32,
					layers = 2,
					look = "erupt",
				})
			end)
		end,
	})
end

-- Twenty seconds of ground that only looks solid. Runners cross it; whoever stands goes in to the hips.
Earth["Soft Ground"] = function(c)
	local stood: { [Model]: number } = {}
	local free: { [Model]: number } = {}
	c:wait(0.35)
	c:zone({
		at = c:spot(40),
		radius = 5.5 * grow(c),
		time = 20,
		tag = "trap",
		every = 0.2,
		height = 5,
		look = "soft",
		onTick = function(target: Model)
			local root = World.root(target)
			if not root or os.clock() < (free[target] or 0) then
				return
			end
			local still = standing(target) and (root.AssemblyLinearVelocity * FLAT).Magnitude < 9
			stood[target] = if still then (stood[target] or 0) + 1 else 0
			if stood[target] >= 3 then
				stood[target] = 0
				free[target] = os.clock() + 4
				c:hit(target, 10, { layers = 2, root = 1, look = "sink" })
			end
		end,
	})
end

-- One giant, one order at a time. Aim at an ally to guard, at an enemy to break, at the ground to carry.
Earth["One Word Giant"] = function(c)
	local order, ward = "guard", c.caster :: Model
	local cargo: Model? = nil
	local shield: Cast.Buff? = nil
	local giant: Cast.Thing
	local function word(from: Cast)
		local enemy, friend = from:target(60), from:friend(60)
		cargo = nil
		if enemy then
			order, ward = "break", enemy
		elseif friend ~= from.caster or (from.aim - from.root.Position).Magnitude < 8 then
			order, ward = "guard", friend
			giant.data.goal = nil
		else
			order = "carry"
			giant.data.goal = from:spot(45)
			-- To the letter: it takes along whoever stands next to it, friend or not.
			cargo = from:allies(giant.at, 9)[1]
		end
		from:tell("order", { at = giant.at, radius = 5, order = order })
	end
	giant = c:minion({
		at = c:front(6),
		time = 12,
		health = 90,
		speed = 13,
		size = 5,
		every = 0.25,
		goal = "stay",
		look = "golem",
		act = function(self: Cast.Thing)
			local root = self.model and self.model.PrimaryPart
			if not root then
				return
			end
			if order == "break" then
				if not World.living(ward) then
					order, ward = "guard", c.caster
					return
				end
				self.data.goal = c:at(ward) - (c:at(ward) - self.at).Unit * 4
				if (c:at(ward) - self.at).Magnitude < 9 and os.clock() - (self.data.blow or 0) > 1.4 then
					self.data.blow = os.clock()
					local at = c:floor(self.at + (c:at(ward) - self.at) * FLAT * 0.7)
					c:tell("fist", { at = at, from = self.at, time = 0.25 })
					c:after(0.25, function()
						if self.alive then
							c:burst({ at = at, radius = 4.5, damage = 11, push = 24, lift = 16, look = "pound" })
						end
					end)
				end
			elseif order == "guard" then
				self.data.goal = c:at(ward) + (ward:GetPivot().LookVector * FLAT) * 4
				if (c:at(ward) - self.at).Magnitude < 9 then
					if shield and shield.alive and shield.target == ward then
						shield.ends = os.clock() + 0.6
					else
						shield = c:buff({ target = ward, time = 0.6, armour = 0.6, look = "" })
					end
				end
			elseif cargo and World.living(cargo) then
				local goal = self.data.goal :: Vector3
				if ((goal - self.at) * FLAT).Magnitude < 2 then
					cargo = nil
				else
					c:pull(cargo, self.at + UP * 4, 30, 0.25)
				end
			end
		end,
	})
	word(c)
	local function listen()
		c:recast(giant.ends - os.clock(), function(again)
			if giant.alive then
				word(again)
				listen()
			end
		end)
	end
	listen()
end

-- A square glows, then lifts whoever is on it 15 studs. Pressing again, or breaking it, drops them hard.
Earth["Rising Seat"] = function(c)
	local victim = c:target(60)
	local at = if victim then c:floor(c:at(victim)) else c:spot(60)
	c:tell("square", { at = at, radius = 3.4, time = 0.62 })
	c:wait(0.62)
	local riders = c:enemies(at, 3.4)
	for _, friend in c:allies(at, 3.2) do
		table.insert(riders, friend)
	end
	local rise = 0.34
	c:tell("lift", { at = at, radius = 3.4, time = rise })
	for _, target in riders do
		c:hit(target, 12, { layers = 1 })
		-- Heavy bodies are pushed less; the stone does not care.
		local share = (1 - 0.08 * c:layers(target)) * (if target:GetAttribute("Braced") then 0.4 else 1)
		local person = Players:GetPlayerFromCharacter(target) ~= nil
		local speed = math.min(if person then 70 else 110, 19 / rise / share)
		c:push(target, UP * speed, 19 / (speed * share))
	end
	c:wait(rise)
	local dropped = false
	local seat
	seat = c:wall({
		at = at,
		length = 6.4,
		height = 15,
		thick = 6.4,
		time = 3,
		health = 60,
		look = "seat",
		onEnd = function()
			if not dropped and seat.ends > os.clock() + 0.1 then
				dropped = true
				local top = at + UP * 17
				for _, target in c:enemies(top, 9) do
					c:push(target, UP * -70, 0.3)
					c:after(0.34, function()
						c:hit(target, 20, { layers = 1, slow = 0.5, slowTime = 1.5, look = "thud" })
					end)
				end
			end
		end,
	})
	c:recast(2.9, function(again)
		again:stop(seat, "break")
	end)
end

-- Fists of gathered pebbles: wider, heavier blows that break walls and guards, until the stone is used up.
Earth["Gathered Knuckles"] = function(c)
	local left = 8
	local buff
	c:count(tostring(left))
	buff = c:buff({
		time = 10,
		speed = 0.94,
		look = "fists",
		onHit = function(target, _, kind)
			if kind ~= "weapon" or left <= 0 then
				return
			end
			left -= 1
			c:count(if left > 0 then tostring(left) else nil)
			c:breakGuard(target)
			c:burst({ at = c:at(target), radius = 5 * grow(c), damage = 7, push = 20, look = "knuckle" })
			c:tell("shed", { target = c.caster, amount = left / 8 })
			if left <= 0 then
				buff.stop()
			end
		end,
		onEnd = function()
			c:count(nil)
		end,
	})
end

-- For six seconds every step on the ground can be felt by you and your group.
Earth["Ear to the Ground"] = function(c)
	local reach = 60 + 10 * rings(c)
	c:slow(c.caster, 0.6, 1)
	c:tell("listen", { at = c:floor(c.root.Position), radius = reach, time = 6 })
	c:every(0.75, 8, function()
		local group = c:allies(c.root.Position, 80)
		for _, target in c:enemies(c.root.Position, reach) do
			if standing(target) then
				local root = World.root(target) :: BasePart
				local speed = root.AssemblyLinearVelocity * FLAT
				c:reveal(target)
				c:tell("step", {
					target = target,
					at = c:floor(root.Position),
					dir = if speed.Magnitude > 3 then speed.Unit else nil,
					time = 0.8,
					group = group,
				})
			end
		end
		return nil
	end)
end

-- Two stone dogs beside a friend. Each throws itself before one heavy blow.
Earth["Gate Lions"] = function(c)
	local friend = c:friend(60)
	local left, chipped = 2, 0
	local guard: Cast.Guard
	guard = c:guard({
		target = friend,
		time = 10,
		look = "lions",
		onBlock = function(attacker, damage)
			chipped += damage
			if damage < 9 and chipped < 30 then
				return
			end
			chipped = 0
			left -= 1
			c:tell("crumble", { target = friend, side = left, from = attacker and c:at(attacker) or nil })
			if attacker then
				c:hit(attacker, 6, { layers = 1, push = 16 })
			end
			if left <= 0 then
				guard.stop(true)
			end
		end,
	})
	c:every(0.25, 40, function()
		if not guard.alive then
			return false
		end
		-- Lifted off the ground, the friend leaves the dogs behind.
		local at = c:at(friend)
		if (at - c:floor(at)).Magnitude > 11 then
			guard.stop()
			return false
		end
		return nil
	end)
end

-- Stone as long as the key is held. Nothing moves you; whoever strikes takes some of the weight home.
Earth["Weeping Statue"] = function(c)
	local guard = c:guard({
		time = 4.1,
		keep = 0.15,
		look = "statue",
		onBlock = function(attacker)
			if attacker then
				c:add(attacker, 1)
				if (c:at(attacker) - c.root.Position).Magnitude < 14 then
					c:hit(attacker, 5, { layers = 0, slow = 0.7, slowTime = 1, look = "sorrow" })
				end
			end
		end,
	})
	local born = os.clock()
	while c.held and guard.alive and os.clock() - born < 4 do
		brace(c.caster, 0.4)
		c:slow(c.caster, 0.01, 0.3)
		c:silence(c.caster, 0.2)
		c:wait(0.1)
	end
	guard.stop()
	unbrace(c.caster)
	c:slow(c.caster, 1, 0.05)
end

-- Something with whiskers turns over below. Everybody on the ground but you slides downhill.
Earth["Shrug of the Catfish"] = function(c)
	local at = c:floor(c.root.Position)
	local dir = c:flat()
	local radius = 20 * grow(c)
	c:tell("under", { at = at, radius = radius, dir = dir, time = 1 })
	c:wait(1)
	c:tell("tilt", { at = at, radius = radius, dir = dir, time = 4 })
	c:every(0.2, 20, function(i: number)
		for _, target in c:enemies(at, radius) do
			if standing(target) then
				c:push(target, dir * 15 - UP * 6, 0.22)
				if i % 4 == 1 then
					c:hit(target, 5, { slow = 0.7, slowTime = 0.8, look = if i == 1 then nil else "slide" })
				end
			end
		end
		return nil
	end)
end

-- Clay on a wound: heals as long as the ally keeps touching the earth.
Earth["Mother's Clay"] = function(c)
	local friend = c:friend(50)
	local up = 0
	local buff
	local each = 3.8 + 0.4 * rings(c)
	buff = c:buff({
		target = friend,
		time = 5,
		every = 0.5,
		look = "clay",
		onTick = function()
			if standing(friend) then
				up = 0
				brace(friend, 0.6)
				c:heal(friend, each, "")
			else
				up += 1
				if up >= 2 then
					buff.stop()
				end
			end
		end,
	})
end

-- Dives into the earth and swims. Empty ridges run off to both sides. Stone floors do not open.
Earth["Mole Road"] = function(c)
	local under = World.ray(c.root.Position, UP * -8)
	if not under or HARD[under.Material] then
		c:tell("fizzle", { target = c.caster })
		c:cooldown(2)
		c:dash({ distance = 14, time = 0.3 })
		return
	end
	local floor = c:floor(c.root.Position)
	local size = grow(c)
	c:hide(3.3)
	for i = 1, rings(c) do
		local angle = (if i % 2 == 1 then 0.8 else -0.8) * math.ceil(i / 2)
		local way = CFrame.Angles(0, angle, 0) * c:flat()
		c:tell("empty", { from = floor, to = c:floor(floor + way * 62), time = 2.2 })
	end
	local skin = c:guard({ time = 3.3, keep = 0.5, look = "ridge" })
	glide(c, 36, 4, 2.9, function()
		c.mem.keep = os.clock() + 0.5
		local ground = World.ray(c.root.Position, UP * -8)
		if ground and HARD[ground.Material] then
			return false
		end
		c:hide(0.3)
		return nil
	end)
	skin.stop()
	c:reveal(c.caster)
	c:burst({
		at = c:floor(c.root.Position),
		radius = 6.5 * size,
		damage = 18,
		push = 14,
		lift = 38,
		look = "burstout",
	})
end

-- A handful of pebbles that run on like feet. Beasts go and look.
Earth["Chattering Pebbles"] = function(c)
	c:volley(4 + rings(c), 26, 0.06, {
		from = c.root.Position - UP * 1.4 + c:flat() * 2,
		speed = 52,
		gravity = 60,
		range = 75,
		radius = 1.2,
		bounces = 7,
		size = 0.5,
		damage = 6,
		push = 6,
		slow = 0.8,
		slowTime = 1,
		look = "pebble",
		onEnd = function(at: Vector3, shot: Cast.Shot)
			for _, target in shot.cast:enemies(at, 16) do
				local humanoid = World.living(target)
				if humanoid and not Players:GetPlayerFromCharacter(target) and not target:HasTag("Summon") then
					humanoid:MoveTo(at)
				end
			end
		end,
	})
end

-- A crack runs forward, holds open for a second, and shuts.
Earth["Splitting Heel"] = function(c)
	local from = c:front(4)
	local to = c:floor(from + c:flat() * 32 * grow(c))
	c:zone({
		at = from,
		to = to,
		radius = 2.6,
		time = 1.35,
		every = 0.15,
		height = 5,
		look = "crack",
		onEnter = function(target: Model)
			c:hit(target, 8, { slow = 0.5, slowTime = 1 })
		end,
	})
	c:wait(1.35)
	c:line({ from = from, to = to, width = 3, damage = 28, layers = 2, lift = 26, root = 0.4, look = "shut" })
end

-- A block of raw stone, swung once. It does not care about guards or walls.
Earth["Quarry Maul"] = function(c)
	brace(c.caster, 1)
	local at = c:front(7)
	local radius = 6.5 * grow(c)
	for _, wall in c:find("wall", at, radius, true) do
		c:stop(wall, "break") -- enemy walls fall to the damage (see the rule above)
	end
	for _, target in c:enemies(at, radius) do
		c:breakGuard(target)
	end
	c:burst({
		at = at,
		radius = radius,
		damage = 36,
		push = 44,
		lift = 22,
		layers = 2,
		pierce = true,
		slow = 0.5,
		slowTime = 1.2,
		look = "maul",
	})
end

-- Four stones lean in and hum. Nobody inside can be moved, and what fights inside grows heavy.
Earth["Standing Stones"] = function(c)
	local middle = c:floor(c.root.Position)
	local radius = 9 * grow(c)
	local stones: { Cast.Thing } = {}
	local ring: Cast.Thing
	ring = c:zone({
		at = middle,
		radius = radius,
		time = 8,
		every = 0.5,
		look = "circle",
		onAlly = function(target: Model)
			brace(target, 0.7)
			for _, item in (World.root(target) :: BasePart):GetChildren() do
				if item:IsA("LinearVelocity") and target ~= c.caster then
					item:Destroy()
				end
			end
		end,
		onBeat = function(zone: Cast.Thing)
			zone.data.beat = (zone.data.beat or 0) + 1
			if zone.data.beat % 2 == 0 then
				for _, target in c:enemies(middle, radius) do
					if not target:HasTag("Summon") then
						c:hit(target, 5, { slow = 0.75, slowTime = 1, look = "hum" })
					end
				end
			end
		end,
		onEnd = function()
			for _, stone in stones do
				c:stop(stone)
			end
		end,
	})
	local dir = c:flat()
	for i = 1, 4 do
		local way = CFrame.Angles(0, math.rad(i * 90 - 45), 0) * dir
		table.insert(
			stones,
			c:wall({
				at = c:floor(middle + way * radius),
				dir = way,
				length = 3,
				height = 9,
				thick = 2,
				time = 8,
				health = 45,
				look = "stone",
				onBreak = function()
					c:stop(ring, "break")
				end,
			})
		)
	end
end

-- A small mountain on somebody's back. It grows with every step they take.
Earth["Borrowed Mountain"] = function(c)
	local victim = c:target(60)
	if not victim then
		c:tell("fizzle", { target = c.caster })
		c:cooldown(3)
		return
	end
	c:hit(victim, 12, { layers = 2 })
	local walked, told, last, air = 0, 0, c:at(victim), false
	c:buff({
		target = victim,
		time = 6,
		every = 0.2,
		look = "mountain",
		onTick = function()
			local at = c:at(victim)
			walked += math.min(8, ((at - last) * FLAT).Magnitude)
			last = at
			local size = math.clamp(0.25 + walked / 55, 0, 1)
			c:slow(victim, 1 - 0.5 * size, 0.5)
			if size - told > 0.12 or size == 1 and told < 1 then
				told = size
				c:tell("heavier", { target = victim, amount = size })
				c:hit(victim, 5, { look = "" })
			end
			local down = standing(victim)
			if down and air then
				c:hit(victim, 6 + 14 * size, { look = "thud" })
			end
			air = not down
		end,
	})
end

-- The shadow of a hand, two seconds, then five columns out of the clouds. They stay as walls.
Earth["Five Finger Mountain"] = function(c)
	local at = c:spot(65)
	local dir = c:flat()
	local side = dir:Cross(UP)
	c:tell("shadow", { at = at, dir = dir, radius = 17, time = 2 })
	c:wait(1.72)
	-- thumb, index, middle, ring, little finger: right and forward of the palm
	local fingers = { { -11, -9 }, { -6.6, -0.5 }, { 0, 1.5 }, { 6.6, 0 }, { 12.4, -4.5 } }
	c:tell("fingers", { at = at, dir = dir, radius = 17, time = 0.28 })
	c:wait(0.28)
	local hurt: { [Model]: boolean } = {}
	c:tell("slam", { at = at, dir = dir, radius = 17 })
	for i, finger in fingers do
		local spot = c:floor(at + side * finger[1] + dir * finger[2])
		for _, target in c:enemies(spot, 4.2) do
			if not hurt[target] then
				hurt[target] = true
				local away = (c:at(target) - spot) * FLAT
				local way = if away.Magnitude > 0.3 then away.Unit else -dir
				c:hit(target, 40, { layers = 3, push = way * 52, lift = 12, slow = 0.5, slowTime = 2 })
			end
		end
		c:after(0.16, function()
			c:wall({
				at = spot,
				dir = dir,
				length = 5,
				height = if i == 1 then 11 else 15,
				thick = 5,
				time = 6,
				health = 90,
				look = "finger",
			})
		end)
	end
end

return Earth

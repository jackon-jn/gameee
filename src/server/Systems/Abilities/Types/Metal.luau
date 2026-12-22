--!strict
-- What each Metal ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Salvage: scrap is a small zone with the tag "scrap" that anybody's metal can pick up. Thrown and broken metal lands as
-- scrap again, badly dented enemies drop some, and with none near a dent itself is torn off. Nothing here heals.
-- Plates: the caster wears three. Some abilities spend or lend them for a while.
local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)
local Harm = require(script.Parent.Parent.Parent.Combat.Harm)

type Cast = Cast.Cast

local Metal: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local PLATES = 3
local LOOSE = 24 -- pieces of scrap one caster can leave lying about

-- Scrap -------------------------------------------------------------------------------------------------------------------

-- Leaves pieces of metal on the ground around a point.
local function scrap(c: Cast, at: Vector3, count: number?)
	local mine = c:find("scrap", nil, nil, true)
	table.sort(mine, function(a, b)
		return a.born < b.born
	end)
	local amount = count or 1
	for i = 1, #mine + amount - LOOSE do
		if mine[i] and not mine[i].data.many then
			c:stop(mine[i])
		end
	end
	for i = 1, amount do
		local angle = math.random() * math.pi * 2
		local far = if amount > 1 then 1.2 + i * 0.5 else 0.6
		local spot = c:floor(at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * far)
		c:zone({ at = spot, radius = 0.6, time = 30, every = 6, tag = "scrap", look = "scrap" })
	end
end

-- Picks up to `max` pieces near a point: loose scrap first, then dents torn off enemies. Returns where they lay.
local function gather(c: Cast, at: Vector3, radius: number, max: number): { Vector3 }
	local list: { Vector3 } = {}
	for _, piece in c:find("scrap", at, radius) do
		for _ = 1, piece.data.many or 1 do
			if #list < max then
				table.insert(list, piece.at)
			end
		end
		c:stop(piece, "go")
		if #list >= max then
			return list
		end
	end
	for _, target in c:enemies(at, radius) do
		while #list < max and c:layers(target) > 0 do
			c:take(target, 1)
			table.insert(list, c:at(target))
		end
	end
	return list
end

-- Shows pieces flying from where they lay to a body.
local function drawIn(c: Cast, list: { Vector3 }, target: Model, time: number)
	for i, at in list do
		if i <= 8 then
			c:tell("fetch", { from = at, target = target, time = time + i * 0.03 })
		end
	end
end

Cast.rules.Metal = function(c: Cast, target: Model, damage: number, hit: Cast.Hit): number
	-- A badly dented enemy loses a piece to every new cast that hits it.
	if (hit.layers or 1) > 0 and c:layers(target) >= 2 and c.mem.dropped ~= c.id then
		c.mem.dropped = c.id
		scrap(c, c:at(target), 1)
	end
	return damage
end

-- The caster's own plates -------------------------------------------------------------------------------------------------

local function plates(c: Cast): number
	local gone = 0
	for _, back in c.mem.gone or {} do
		if back > os.clock() then
			gone += 1
		end
	end
	return math.max(0, PLATES - gone)
end

-- Takes `count` plates off for `time` seconds; each one missing means 8 % more damage taken.
local function strip(c: Cast, count: number, time: number)
	local gone = {}
	for _, back in c.mem.gone or {} do
		if back > os.clock() then
			table.insert(gone, back)
		end
	end
	for _ = 1, math.min(count, PLATES - #gone) do
		table.insert(gone, os.clock() + time)
	end
	c.mem.gone = gone
	c:buff({ time = time, armour = 1 + 0.08 * count, look = "" })
end

-- The abilities -----------------------------------------------------------------------------------------------------------

-- The nearest scrap in one throw. It lies on the ground again where it lands.
Metal["Scrap Shot"] = function(c)
	local list = gather(c, c.root.Position, 16, 6)
	local count = #list
	drawIn(c, list, c.caster, 0.05)
	c:shot({
		from = c.root.Position + UP * 1.6 + c:dir() * 1.5,
		speed = 110,
		gravity = 6,
		radius = 1 + 0.16 * count,
		size = 0.35 + 0.2 * count,
		damage = 8 + 3.4 * count,
		push = 6 + 6 * count,
		layers = if count >= 3 then 2 else 1,
		look = "ball",
		onEnd = function(at: Vector3)
			c:tell("scatter", { at = at, amount = math.max(1, count) })
			scrap(c, at, math.max(1, count))
		end,
	})
end

-- The weapon goes first, the body follows it.
Metal["Hilt Hop"] = function(c)
	local victim = c:target(30)
	local goal = if victim then c:at(victim) else c.aim
	local move = goal - c.root.Position
	local far = math.min(30, move.Magnitude)
	local dir = if move.Magnitude > 1 then move.Unit else c:flat()
	local wall = World.ray(c.root.Position, dir * far)
	if wall then
		far = math.max(2, (wall.Position - c.root.Position).Magnitude - 1)
	end
	local to = c.root.Position + dir * far
	c:tell("hurl", { from = c.root.Position + UP, to = to, time = 0.16 })
	c:wait(0.16)
	if victim then
		c:hit(victim, 6, nil, c.root.Position, true)
	end
	c:tell("caught", { at = to, time = 0.2 })
	c:wait(0.06)
	c:dash({
		dir = dir,
		distance = math.max(1, far - 2.5),
		time = math.clamp(far / 110, 0.1, 0.28),
		look = "fly",
	})
	c:burst({ at = to, radius = 4.5, damage = 15, push = 18, look = "grab" })
end

-- Every plate slides into one fist. What it gains, the body lacks for a while.
Metal["Plate Fist"] = function(c)
	local worn = plates(c)
	c:dash({ distance = 5, time = 0.08, look = "lunge" })
	c:cone({
		range = 8 + worn,
		angle = 80,
		damage = 12 + 6 * worn,
		push = 26 + 14 * worn,
		lift = 8 + 3 * worn,
		layers = 1 + math.floor(worn / 2),
		look = "punch",
	})
	if worn > 0 then
		strip(c, worn, 2)
		c:tell("bare", { target = c.caster, time = 2 })
	end
end

-- Jacks behind you. Runners pay, walkers do not. Metal can pick them up as scrap.
Metal["Caltrop Scatter"] = function(c)
	local back = -c:flat()
	local at = c:floor(c.root.Position + back * 6)
	local free: { [Model]: number } = {}
	local patch = c:zone({
		at = at,
		radius = 7,
		time = 12,
		every = 0.2,
		tag = "scrap",
		height = 5,
		look = "jacks",
		onTick = function(target: Model)
			local root = World.root(target)
			if root and (root.AssemblyLinearVelocity * FLAT).Magnitude > 9 and os.clock() > (free[target] or 0) then
				free[target] = os.clock() + 0.7
				c:hit(target, 6, { slow = 0.55, slowTime = 1.5, look = "prick" })
			end
		end,
	})
	patch.data.many = 3
end

-- An iron ox on a chain. Whoever the chain sweeps over goes down; you stand like a post while you hold it.
Metal["Iron Ox"] = function(c)
	local from = c.root.Position + c:flat() * 2
	local spot = c:spot(32)
	local time = 0.45
	local throw = (spot + UP - from) / time + UP * (70 * time / 2)
	c:shot({
		from = from,
		dir = throw,
		speed = throw.Magnitude,
		gravity = 70,
		range = throw.Magnitude * 1.3,
		radius = 2.2,
		size = 1.8,
		through = 5,
		damage = 6,
		look = "ox",
		onEnd = function(at: Vector3, shot: Cast.Shot)
			local rest = c:floor(at)
			local by = shot.cast
			by:burst({ at = rest, radius = 6, damage = 14, push = 20, lift = 14, layers = 2, look = "land" })
			if by.caster ~= c.caster then
				return -- sent back: the chain is off
			end
			local ox = c:minion({
				at = rest,
				time = 5,
				health = 40,
				speed = 0,
				size = 3.4,
				goal = "stay",
				look = "anchored",
			})
			local tripped: { [Model]: number } = {}
			c.caster:SetAttribute("Braced", true)
			c:link({
				a = c.caster,
				b = ox,
				time = 5,
				length = 44,
				every = 0.12,
				look = "chain",
				onTick = function()
					c:slow(c.caster, 0.75, 0.3)
					local a, b = c.root.Position - UP, ox.at
					local along = b - a
					for _, target in c:enemies((a + b) / 2, along.Magnitude / 2 + 2) do
						local p = c:at(target) - UP
						local k = math.clamp((p - a):Dot(along) / math.max(along:Dot(along), 0.01), 0, 1)
						local gap = p - (a + along * k)
						if
							(gap * FLAT).Magnitude < 2.2
							and math.abs(gap.Y) < 3
							and k > 0.05
							and os.clock() > (tripped[target] or 0)
						then
							tripped[target] = os.clock() + 1.6
							c:hit(target, 8, { root = 0.5, lift = 10, look = "trip" })
						end
					end
				end,
				onEnd = function()
					c.caster:SetAttribute("Braced", nil)
					c:stop(ox)
				end,
			})
		end,
	})
end

-- A line, then a yank: their weapon will not swing. Loose metal flies to your hand and makes your blows heavier.
Metal["Magnet Thief"] = function(c)
	local victim = c:target(38)
	local pile = c:find("scrap", c.aim, 12)[1]
	local at = if victim then c:at(victim) elseif pile then pile.at else c.aim
	c:tell("pull", { from = c.root.Position, to = at, target = victim, time = 0.36 })
	c:wait(0.36)
	local caught = 0
	if victim and (c:at(victim) - c.root.Position).Magnitude < 44 then
		if c:hit(victim, 12, { layers = 2, look = "yank" }) > 0 then
			-- Weapons stay down for a second (the same rest a broken guard gives); spells still work.
			local guard = Harm.guardOf(victim)
			guard.stunned = math.max(guard.stunned, os.clock() + 1)
			c:pull(victim, c.root.Position, 26, 0.16)
			c:tell("disarmed", { target = victim, time = 1 })
			caught += 1
		end
	end
	local list = gather(c, at, 12, 3)
	drawIn(c, list, c.caster, 0.25)
	caught += #list
	if caught > 0 then
		c:buff({ time = 5, power = 1.1 + 0.05 * caught, look = "borrowed" })
	end
end

-- Your plates clamp on to a friend, one by one. You stand there without.
Metal["Borrowed Armour"] = function(c)
	local friend = c:friend(50)
	local worn = plates(c)
	c:tell("harness", { from = c.root.Position, target = friend, time = 0.35, amount = worn })
	c:wait(0.35)
	if friend == c.caster then
		c:buff({ time = 8, armour = 0.8, look = "lent" }) -- nobody to give it to: buckled tighter
		return
	end
	strip(c, worn, 8)
	c:guard({ target = friend, time = 8, pool = 25 + 20 * worn, keep = 0.35, look = "lent" })
end

-- A roof of plates over you and whoever keeps close. Shots from the front and from above end on it.
Metal["Shield Roof"] = function(c)
	local list = gather(c, c.root.Position, 18, 6)
	drawIn(c, list, c.caster, 0.2)
	local radius = 6 + 0.7 * #list
	c:slow(c.caster, 0.6, 5)
	local shelters: { [Model]: Cast.Guard } = {}
	c:zone({
		host = c.caster,
		radius = radius,
		time = 5,
		every = 0.2,
		look = "roof",
		onShot = function(shot: Cast.Shot, zone: Cast.Thing)
			if not World.hostile(shot.caster, c.caster) then
				return
			end
			local way = (shot.at - zone.at) * FLAT
			local behind = way.Magnitude > 1.5 and way.Unit:Dot(c.root.CFrame.LookVector) < -0.35
			if not behind or shot.velocity.Unit.Y < -0.6 then
				shot.alive = false
				c:tell("tink", { at = shot.at, dir = -shot.velocity.Unit })
				scrap(c, shot.at, if math.random() < 0.34 then 1 else 0)
			end
		end,
		onAlly = function(target: Model)
			local shelter = shelters[target]
			if not shelter or not shelter.alive then
				shelters[target] =
					c:guard({ target = target, time = 0.4, melee = false, front = true, keep = 0.1, look = "" })
			end
		end,
	})
end

-- Two crossed forearms wait for a blade. It comes away shorter.
Metal["Blade Catcher"] = function(c)
	c:guard({
		time = 0.45,
		melee = true,
		ranged = false,
		once = true,
		look = "scissors",
		onBlock = function(attacker)
			if not attacker then
				return
			end
			c:tell("snapped", { target = attacker, from = c.root.Position })
			c:hit(attacker, 12, { layers = 2, stun = 0.4, look = "" })
			c:buff({ target = attacker, time = 4, power = 0.6, look = "chipped" })
			scrap(c, c:at(attacker), 2)
		end,
	})
end

-- Dust that clings to whoever is really there.
Metal["Iron Filings"] = function(c)
	local at = c:spot(45)
	local fast: { [Model]: number } = {}
	local clean: { [Model]: boolean } = {}
	c:zone({
		at = at,
		radius = 9,
		time = 4,
		every = 0.4,
		height = 10,
		look = "dust",
		onTick = function(target: Model)
			local root = World.root(target)
			local speed = if root then (root.AssemblyLinearVelocity * FLAT).Magnitude else 0
			fast[target] = if speed > 40 then (fast[target] or 0) + 1 else 0
			if fast[target] >= 1 then
				clean[target] = true -- a roll shakes it off
			end
			if clean[target] then
				return
			end
			c:reveal(target)
			if not c:marked(target, "filings") then
				c:mark(target, "filings", 1.6)
				c:hit(target, 4, { slow = 0.7, slowTime = 1.7, look = "cling" })
				-- Weapons rest a little between swings.
				local guard = Harm.guardOf(target)
				guard.stunned = math.max(guard.stunned, os.clock() + 0.3)
			end
		end,
	})
end

-- Everything loose hangs for a second, then goes to the target, one piece after the other.
Metal["Sword Hunt"] = function(c)
	local list = gather(c, c.root.Position, 45, 12)
	if #list == 0 then
		list = { c.root.Position - UP * 2, c.root.Position - UP * 2 } -- two nails out of your own boots
	end
	local count = #list
	for i, from in list do
		c:tell("hang", { from = from, i = i, amount = count, target = c.caster, time = 0.95 + i * 0.07 })
	end
	c:wait(0.95)
	c:every(0.07, count, function(i: number)
		local angle = (i - 1) / count * math.pi - math.pi / 2
		local side = c:flat():Cross(UP)
		local from = c.root.Position + UP * (4.5 + 2.4 * math.cos(angle)) + side * math.sin(angle) * 6
		local victim = c:target(80)
		c:shot({
			from = from,
			dir = (if victim then c:at(victim) else c.aim) - from,
			speed = 130,
			range = 95,
			radius = 1,
			damage = 7,
			home = victim,
			turn = 4,
			look = "blade",
			onEnd = function(at: Vector3)
				if i % 2 == 0 then
					scrap(c, at, 1)
				end
			end,
		})
		return nil
	end)
end

-- Long loose steel that finds its way round every shield. Once it runs it runs.
Metal["Ribbon Blade"] = function(c)
	c:zone({
		host = c.caster,
		radius = 12,
		time = 2.9,
		every = 0.42,
		look = "bands",
		onBeat = function(zone: Cast.Thing)
			c:slow(c.caster, 0.6, 0.6)
			local beat = (zone.data.beat or 0) + 1
			zone.data.beat = beat
			for _, target in c:enemies(zone.at, 12) do
				c:hit(target, 7, { pierce = true, push = 4, layers = beat % 2 })
			end
		end,
	})
end

-- One plate takes the blow and carries it back.
Metal["Shed Plate"] = function(c)
	if plates(c) == 0 then
		c:tell("fizzle", { target = c.caster })
		c:cooldown(2)
		return
	end
	c:guard({
		time = 0.55,
		once = true,
		look = "ready",
		onBlock = function(attacker, damage)
			strip(c, 1, 10)
			local at = if attacker then c:at(attacker) else c.aim
			c:shot({
				from = c.root.Position + (at - c.root.Position).Unit * 2,
				dir = at - c.root.Position,
				speed = 100,
				radius = 1.6,
				size = 1.4,
				damage = math.clamp(10 + damage, 14, 30),
				push = 34,
				layers = 2,
				home = attacker,
				look = "plate",
				onEnd = function(spot: Vector3)
					scrap(c, spot, 1)
				end,
			})
		end,
	})
end

-- A clockwork doll that picks up scrap and buckles it on to whoever is hurt.
Metal["Karakuri Smith"] = function(c)
	local carried: Vector3? = nil
	c:minion({
		at = c:front(5, 5),
		time = 12,
		health = 10,
		speed = 15,
		size = 2.6,
		every = 0.25,
		goal = "stay",
		look = "doll",
		act = function(self: Cast.Thing)
			if not carried then
				local piece = c:find("scrap", self.at, 45)[1]
				self.data.goal = if piece then piece.at else nil
				if piece and ((piece.at - self.at) * FLAT).Magnitude < 2.5 then
					c:stop(piece, "go")
					carried = piece.at
					c:tell("hammer", { at = self.at })
				end
				return
			end
			local friend, worst = c.caster, 2
			for _, ally in c:allies(self.at, 60) do
				local humanoid = World.living(ally)
				local share = if humanoid then humanoid.Health / humanoid.MaxHealth else 2
				if share < worst and not c:marked(ally, "plated") then
					friend, worst = ally, share
				end
			end
			self.data.goal = c:at(friend)
			if ((c:at(friend) - self.at) * FLAT).Magnitude < 4 then
				carried = nil
				c:mark(friend, "plated", 1.5)
				c:guard({ target = friend, time = 9, pool = 18, look = "plated" })
			end
		end,
	})
	if #c:find("scrap", c.root.Position, 45) == 0 and plates(c) > 0 then
		-- It is wound up with one plate of your own, so it has something to begin with.
		strip(c, 1, 10)
		scrap(c, c:front(8), 1)
	end
end

-- The suit goes on without you. Lighter, you run; pressing again calls it back.
Metal["Hollow Suit"] = function(c)
	local dir = c:flat()
	local start = c.root.Position
	c:push(c.caster, -dir * 34, 0.16)
	local suit = c:minion({
		at = start + dir * 3 + dir:Cross(UP) * 4, -- beside the caster, so the caster can see it
		time = 8,
		health = 45,
		speed = 11,
		size = 4.6,
		goal = "stay",
		look = "suit",
		onEnd = function(self: Cast.Thing)
			scrap(c, self.at, 2)
		end,
	})
	suit.data.goal = c:floor(start + dir * 60 + dir:Cross(UP) * 4)
	strip(c, 1, 8)
	local light = c:buff({ time = 8, speed = 1.35, look = "light" })
	c:hide(0.7)
	c:recast(8, function(again)
		if suit.alive then
			table.clear(suit.onStop) -- it comes back whole
			again:tell("recall", { from = suit.at, target = again.caster, time = 0.35 })
			c:stop(suit, "go")
			light.stop()
			c:after(0.35, function()
				c:guard({ time = 4, pool = 20, look = "plated" })
			end)
		end
	end)
end

-- Scrap closes round the body as bronze. Slow, almost untouchable, and one seam that is not.
Metal["Walking Bronze"] = function(c)
	local list = gather(c, c.root.Position, 30, 8)
	drawIn(c, list, c.caster, 0.3)
	local size = #list / 8
	local step = 0
	c:tell("shell", { target = c.caster, time = 10, amount = size })
	c:burst({ at = c:front(3), radius = 7, damage = 16, push = 26, lift = 10, look = "stomp" })
	local last = c.root.Position
	c:buff({
		time = 10,
		speed = 0.8,
		armour = 0.5 - 0.1 * size,
		jump = 0,
		every = 0.15,
		look = "bronze",
		onHurt = function(attacker, damage)
			-- The seam is at the heel: from behind it lets twice as much in.
			local root = attacker and World.root(attacker)
			if root then
				local way = (root.Position - c.root.Position) * FLAT
				local body = World.living(c.caster)
				if body and way.Magnitude > 0.1 and c.root.CFrame.LookVector:Dot(way.Unit) < -0.5 then
					body:TakeDamage(math.min(damage, body.Health - 1))
					c:tell("leak", { target = c.caster })
				end
			end
		end,
		onTick = function()
			local at = c.root.Position
			step += ((at - last) * FLAT).Magnitude
			last = at
			if step > 9 and c:grounded() then
				step = 0
				c:burst({
					at = c:floor(at),
					radius = 7 + 3 * size,
					damage = 7 + 3 * size,
					push = 10,
					slow = 0.7,
					slowTime = 0.8,
					look = "tread",
				})
			end
		end,
	})
end

-- Worn blades come down and stand in the ground. Each swing inside takes one: it hits hard and breaks.
Metal["Field of Swords"] = function(c)
	local at = c:spot(28)
	local list = gather(c, at, 24, 6)
	drawIn(c, list, c.caster, 0.2)
	local left = 9 + #list
	local radius = 11
	c:tell("sky", { at = at, radius = radius, time = 0.7 })
	c:wait(0.7)
	c:burst({ at = at, radius = radius, damage = 20, layers = 2, slow = 0.6, slowTime = 1, look = "rain" })
	local field: Cast.Thing
	local swings: Cast.Buff
	local function spend(target: Vector3)
		left -= 1
		c:tell("grab", { at = target, radius = left })
		c:count(tostring(left))
		scrap(c, target, 1)
		if left <= 0 then
			c:stop(field)
		end
	end
	field = c:zone({
		at = at,
		radius = radius,
		time = 10,
		every = 0.5,
		look = "field",
		onTick = function(target: Model)
			-- Whoever fights among the blades cuts themselves on them.
			local root = World.root(target)
			if root and (root.AssemblyLinearVelocity * FLAT).Magnitude > 6 then
				c:hit(target, 4, { layers = 0, look = "nick" })
			end
		end,
		onEnd = function()
			swings.stop()
			c:count(nil)
		end,
	})
	c:count(tostring(left))
	swings = c:buff({
		time = 10,
		look = "",
		onHit = function(target, _, kind)
			if kind == "weapon" and field.alive and ((c.root.Position - at) * FLAT).Magnitude < radius + 2 then
				c:hit(target, 13, { push = 12, look = "break" })
				spend(c:at(target))
			end
		end,
	})
end

-- Up and away on plates. What falls off them cuts, and stays as scrap.
Metal["Forged Wings"] = function(c)
	local buff = c:buff({
		time = 5.6,
		look = "wings",
		onHurt = function(_, damage)
			if damage >= 14 then
				c.held = false
				c:push(c.caster, UP * -40, 0.25)
			end
		end,
	})
	c:burst({ at = c:floor(c.root.Position), radius = 6, damage = 8, push = 22, look = "gust" })
	c:dash({ dir = c:flat(), distance = 14, time = 0.42, up = 62, look = "spring" })
	local dir = c:flat()
	local attachment = Instance.new("Attachment")
	attachment.Parent = c.root
	local force = Instance.new("LinearVelocity")
	force.Attachment0 = attachment
	force.MaxForce = math.huge
	force.VectorVelocity = dir * 44 - UP * 3
	force.Parent = c.root
	local born, due, shed = os.clock(), 0, 0
	while c:alive() and c.held and os.clock() - born < 4.8 do
		local dt = task.wait()
		local want = c:flat()
		local off = math.atan2(dir:Cross(want).Y, dir:Dot(want))
		dir = (CFrame.Angles(0, math.clamp(off, -1.1 * dt, 1.1 * dt), 0) * dir).Unit
		force.VectorVelocity = dir * 44 - UP * (3 + 2 * (os.clock() - born))
		if World.ray(c.root.Position, dir * 4) or World.ray(c.root.Position, UP * -3.6) then
			break
		end
		if os.clock() > due then
			due = os.clock() + 0.24
			shed += 1
			local side = dir:Cross(UP) * (if shed % 2 == 0 then 3 else -3)
			local keep = shed % 3 == 0
			local prey = c:enemies(c:floor(c.root.Position), 14)[1]
			local from = c.root.Position + side
			local down = if prey then c:at(prey) - from else UP * -30 + dir * 6
			c:shot({
				from = from,
				dir = down,
				speed = 62,
				range = 60,
				radius = 1.4,
				damage = 9,
				look = "feather",
				onEnd = function(at: Vector3)
					if keep then
						scrap(c, at, 1)
					end
				end,
			})
		end
	end
	force:Destroy()
	attachment:Destroy()
	buff.stop()
end

-- A pale and a dark sword go where you point. Called together, they cut everything between them.
Metal["Twin Swords"] = function(c)
	local side = c:flat():Cross(UP)
	local spots = { c:front(8, -9) + UP * 3, c:front(8, 9) + UP * 3 }
	local swords: { Cast.Thing } = {}
	for i, spot in spots do
		c:tell("send", { from = c.root.Position + side * (if i == 1 then -2 else 2), to = spot, i = i, time = 0.3 })
		swords[i] = c:zone({
			at = spot,
			radius = 4,
			time = 8,
			every = 0.5,
			damage = 3,
			height = 9,
			look = if i == 1 then "pale" else "dark",
		})
	end
	local done, next_ = false, 1
	local function reunite()
		if done or not swords[1].alive or not swords[2].alive then
			return
		end
		done = true
		local a, b = swords[1].at, swords[2].at
		c:tell("line", { from = a, to = b, time = 0.6 })
		c:wait(0.6)
		c:stop(swords[1], "go")
		c:stop(swords[2], "go")
		c:line({ from = a, to = b, width = 3, damage = 36, layers = 2, look = "reunion" })
		scrap(c, (a + b) / 2, 1)
	end
	local first = c:target(60)
	if first then
		-- Opens round the one you aim at, so the line already runs through somebody.
		c:after(0.5, function()
			for i, sword in swords do
				local to = c:at(first) + side * (if i == 1 then -9 else 9)
				c:tell("send", { from = sword.at, to = to, i = i, time = 0.3 })
				sword.at = to
			end
		end)
	end
	local function listen()
		c:recast(6.8, function(again)
			if done or not swords[1].alive then
				return
			end
			if next_ <= 2 then
				local sword = swords[next_]
				local to = again:spot(60) + UP * 3
				again:tell("send", { from = sword.at, to = to, i = next_, time = 0.3 })
				sword.at = to
				next_ += 1
				listen()
			else
				reunite()
			end
		end)
	end
	listen()
	c:after(7.2, reunite)
end

-- A mill that grinds iron out of nothing much. Friends near it buckle the pieces on; so may thieves.
Metal["Endless Mill"] = function(c)
	local at = c:spot(20)
	local mill = c:minion({
		at = at,
		time = 10,
		health = 70,
		speed = 0,
		size = 5,
		goal = "stay",
		every = 0.8,
		look = "mill",
		act = function(self: Cast.Thing)
			local count = (self.data.count or 0) + 1
			self.data.count = count
			scrap(c, self.at + Vector3.new(math.cos(count * 2.4), 0, math.sin(count * 2.4)) * (4 + count % 3 * 2), 1)
			-- It throws the pieces out: whoever stands against the lid is hit.
			c:burst({ at = self.at, radius = 7, damage = 5, push = 8, layers = count % 2, look = "spill" })
			if count % 3 == 0 then
				for _, ally in c:allies(self.at, 16) do
					c:guard({ target = ally, time = 5, pool = 10, look = "plated" })
				end
			end
		end,
	})
	c:burst({ at = mill.at, radius = 7, damage = 10, push = 22, look = "set" })
end

return Metal

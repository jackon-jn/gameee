--!strict
-- What each Light ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Rays (`ray`) and light shots bend at mirrors, still water and a raised Polished Guard, 20 % stronger each time;
-- they split in a jewel and set off sundials and falling suns. Solid walls always stop them.
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Light: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local BOUNCE = 1.2 -- damage for each bend
local MOST_BENDS = 5
local GLARE_BENT = 0.06 -- more from bent light, for each layer of Glare
local CROW = "SunCrow" -- mark: light bends toward this body
local POLISH = "Polish" -- mark: this body is a mirror right now

local function near(a: Vector3, b: Vector3, p: Vector3): Vector3
	local way = b - a
	local long = way:Dot(way)
	return if long < 0.01 then a else a + way * math.clamp((p - a):Dot(way) / long, 0, 1)
end

local function sees(from: Vector3, to: Vector3): boolean
	return World.ray(from, to - from) == nil
end

local function friendly(c: Cast, owner: Model): boolean
	return not World.hostile(owner, c.caster)
end

local function middle(thing: Cast.Thing): Vector3
	local part = thing.model and thing.model.PrimaryPart
	return if part then part.Position else thing.at
end

local function turned(dir: Vector3, degrees: number): Vector3
	return CFrame.fromAxisAngle(UP, math.rad(degrees)):VectorToWorldSpace(dir)
end

-- Where light goes from a mirror at `at`: the next mirror it has not seen, else the nearest enemy, else nil.
local function nextFrom(c: Cast, at: Vector3, seen: { [any]: boolean }): Vector3?
	for _, thing in c:find("mirror", at, 45) do
		local there = middle(thing)
		if not seen[thing] and friendly(c, thing.owner) and (there - at).Magnitude > 1 and sees(at, there) then
			return there
		end
	end
	for _, target in c:enemies(at, 45) do
		if not seen[target] and sees(at, c:at(target)) then
			return c:at(target)
		end
	end
	return nil
end

-- The enemy a Sun Crow circles, when it is roughly where you aim.
local function crowPrey(c: Cast, from: Vector3, dir: Vector3): Model?
	for _, target in c:enemies(from, 70) do
		if c:marked(target, CROW) and (c:at(target) - from).Unit:Dot(dir) > 0.86 then
			return target
		end
	end
	return nil
end

type Ray = {
	damage: number,
	length: number?, -- 50
	width: number?, -- 1.8
	look: string?, -- "ray"
	hit: Cast.Hit?,
	bent: number?, -- bends so far
	seen: { [any]: boolean }?,
	struck: { [Model]: boolean }?, -- enemies already hit, when several rays share one blow
}

local ray: (c: Cast, from: Vector3, dir: Vector3, spec: Ray) -> ()

-- Seven colours in a fan; each one is weaker than the ray that went in.
local function fan(c: Cast, jewel: Cast.Thing, dir: Vector3, damage: number, seen: { [any]: boolean })
	local at = middle(jewel)
	c:stop(jewel, "split")
	seen[jewel] = true
	local struck = {}
	for i = -3, 3 do
		local own = table.clone(seen)
		ray(c, at, turned(dir, i * 11), {
			damage = math.clamp(damage * 0.8, 8, 20),
			length = 38,
			width = 1.6,
			look = `colour{i + 4}`,
			bent = 1,
			seen = own,
			struck = struck,
		})
	end
end

ray = function(c, from, dir, spec)
	local seen: { [any]: boolean } = spec.seen or {}
	local struck: { [any]: boolean } = spec.struck or seen
	local width, length = spec.width or 1.8, spec.length or 50
	local first = spec.bent or 0
	local way = dir.Unit
	local prey = if first == 0 then crowPrey(c, from, way) else nil
	if prey then
		way = (c:at(prey) - from).Unit
	end
	for bent = first, MOST_BENDS do
		local wall = World.ray(from, way * length)
		local stop = if wall then wall.Position else from + way * length
		local bender: Cast.Thing? = nil
		local mirror: Vector3? = nil
		local nearest = (stop - from).Magnitude + 1.5
		for _, tag in { "mirror", "jewel" } do
			for _, thing in c:find(tag, from, length) do
				local at = middle(thing)
				local far = (at - from).Magnitude
				local reach = if tag == "mirror" then 3 else 2.5
				local off = (near(from, stop, at) - at).Magnitude
				if not seen[thing] and friendly(c, thing.owner) and off < reach and far < nearest then
					bender, mirror, nearest = thing, at, far
				end
			end
		end
		for _, ally in c:allies(from, length) do
			local at = c:at(ally)
			local far = (at - from).Magnitude
			if ally ~= c.caster and not seen[ally] and c:marked(ally, POLISH) and far < nearest then
				if (near(from, stop, at) - at).Magnitude < 3 then
					bender, mirror, nearest = nil, at, far
					seen[ally] = true
				end
			end
		end
		if not mirror and wall and c:find("puddle", stop, 0.5)[1] and wall.Normal.Y > 0.7 then
			mirror = stop + UP * 0.4
		end
		stop = mirror or stop
		for _, tag in { "dial", "sun" } do
			for _, thing in c:find(tag, from, length) do
				local gap = near(from, stop, thing.at) - thing.at
				if friendly(c, thing.owner) and gap.Magnitude < thing.radius and thing.data.fire then
					thing.data.fire(bent > 0)
				end
			end
		end
		local gain = BOUNCE ^ bent
		c:line({
			from = from,
			to = stop,
			width = width,
			look = spec.look or "ray",
			each = function(target: Model)
				if not struck[target] then
					struck[target] = true
					local more = if bent > 0 then 1 + GLARE_BENT * c:layers(target) else 1
					c:hit(target, spec.damage * gain * more, spec.hit, from, true)
				end
			end,
		})
		if not mirror then
			return
		end
		if bender then
			seen[bender] = true
			if bender.tag == "jewel" then
				return fan(c, bender, way, spec.damage * gain, seen)
			end
		end
		c:tell("flash", { at = mirror })
		local goal = nextFrom(c, mirror, seen)
		from = mirror
		way = if goal then (goal - mirror).Unit else Vector3.new(way.X, math.abs(way.Y), way.Z).Unit
		if not goal and bender and bender.data.dir then
			way = bender.data.dir
		end
	end
end

-- Ends a flying shot and draws its end.
local function endShot(c: Cast, shot: Cast.Shot, look: string)
	c:tell("shotEnd", { at = shot.at, shot = shot.id, of = look })
	shot.alive = false
end

-- What a Light mirror does with a friend's shot.
local function bendShot(c: Cast, shot: Cast.Shot, mirror: Cast.Thing)
	if not friendly(c, shot.caster) then
		return
	end
	local goal = nextFrom(c, middle(mirror), shot.seen)
	local dir = if goal then (goal - middle(mirror)).Unit else mirror.data.dir :: Vector3
	shot.at = middle(mirror)
	shot.damage *= BOUNCE
	shot.home = nil
	c:turn(shot, dir * shot.velocity.Magnitude)
	c:tell("flash", { at = shot.at })
end

-- True when the caster stands in light of their own side: a dawn, a sundial, a halo.
local function lit(c: Cast): boolean
	for _, tag in { "lit", "dial", "sun" } do
		for _, thing in c:find(tag, c.root.Position, 1) do
			if friendly(c, thing.owner) then
				return true
			end
		end
	end
	return c.mem.halo ~= nil and c.mem.halo.alive
end

-- Light costs less in the dawn.
Cast.casting.Light = function(c: Cast)
	for _, thing in c:find("lit", c.root.Position, 1) do
		if friendly(c, thing.owner) then
			return c:mana(6)
		end
	end
end

Light["Sunbow"] = function(c)
	local full = c.charge > 0.9
	local dir = c:dir()
	c:shot({
		dir = dir,
		speed = 110 + 90 * c.charge,
		range = 60 + 50 * c.charge,
		radius = 1.1 + 0.5 * c.charge,
		damage = 10 + 18 * c.charge,
		through = if full then 2 else 0,
		layers = if full then 2 else 1,
		home = crowPrey(c, c.root.Position, dir),
		size = 0.6 + c.charge,
		look = "arrow",
	})
end

-- The ribbon jumps to whoever you aim at; a mirror near either of you sends a second one on.
Light["Lent Daylight"] = function(c)
	local ties: { Cast.Thing } = {}
	local fed: Model? = nil
	local function let()
		for _, tie in ties do
			c:stop(tie)
		end
		table.clear(ties)
	end
	local beats = 0
	while c.held and beats < 16 do
		beats += 1
		c:slow(c.caster, 0.5, 0.4)
		local friend = c:friend(50)
		local clear = friend == c.caster or sees(c.root.Position, c:at(friend))
		if friend ~= fed or not clear then
			let()
			fed = if clear then friend else nil
			if clear and friend ~= c.caster then
				table.insert(ties, c:link({ a = c.caster, b = friend, time = 5, length = 60, look = "ribbon" }))
				local mirror = c:find("mirror", c:at(friend), 30)[1]
				local near_: { Model } = if mirror then c:allies(middle(mirror), 30) else {}
				for _, other in near_ do
					if other ~= friend and other ~= c.caster and sees(middle(mirror), c:at(other)) then
						table.insert(ties, c:link({ a = mirror, b = other, time = 5, length = 60, look = "ribbon" }))
						c.mem.second = other
						break
					end
				end
			end
		end
		if clear then
			c:heal(friend, if friend == c.caster then 1.3 else 2.6, if beats % 4 == 1 then "warm" else "")
			if #ties == 2 then
				c:heal(c.mem.second, 1.6, if beats % 4 == 1 then "warm" else "")
			end
		end
		c:wait(0.25)
	end
	let()
end

-- Shots and beams leave along the forearm as a ray of yours; blades lose most of their weight.
Light["Polished Guard"] = function(c)
	c:mark(c.caster, POLISH, 0.6)
	c:guard({
		time = 0.6,
		front = true,
		melee = false,
		look = "polish",
		onBlock = function(_: Model?, damage: number)
			c:tell("flash", { at = c:front(2) + UP })
			ray(c, c:front(2) + UP, c:dir(), { damage = math.clamp(damage * BOUNCE, 10, 32), bent = 1 })
		end,
	})
	c:guard({
		time = 0.6,
		front = true,
		ranged = false,
		keep = 0.4,
		look = "",
		onBlock = function(attacker: Model?)
			c:tell("flash", { at = c:front(2) + UP })
			if attacker then
				c:add(attacker, 1)
			end
		end,
	})
end

local MIRRORS = { Vector3.new(-11, 0, 13), Vector3.new(0, 0, 24), Vector3.new(11, 0, 13) }

Light["Three Mirrors"] = function(c)
	for _, old in c.mem.mirrors or {} do
		c:stop(old)
	end
	local mirrors: { Cast.Thing } = {}
	c.mem.mirrors = mirrors
	local heart = c:front(15)
	for i, place in MIRRORS do
		local at = c:floor(c:front(place.Z, place.X)) + UP * 1.2
		local mirror = c:wall({
			at = at,
			dir = heart - at,
			length = 5,
			height = 5.4,
			thick = 0.6,
			time = 12,
			health = 24,
			solid = false,
			tag = "mirror",
			look = "disc",
			onShot = function(shot: Cast.Shot, thing: Cast.Thing)
				bendShot(c, shot, thing)
			end,
		})
		mirror.at = middle(mirror) -- shots fly at chest height
		for _, other in mirrors do
			c:link({ a = other, b = mirror, time = 12, length = 60, every = 1, look = "thread" })
		end
		table.insert(mirrors, mirror)
		if i < 3 then
			c:wait(0.13)
		end
	end
end

Light["Bridge Step"] = function(c)
	local function zip(cast: Cast)
		local way = cast.aim - cast.root.Position
		local flat = Vector3.new(way.X, 0, way.Z)
		local far = math.clamp(flat.Magnitude, 10, 30)
		local dir = cast:flat()
		cast:tell("path", { from = cast.root.Position, to = cast.root.Position + dir * far, time = 0.2 })
		cast:wait(0.12)
		cast:dash({ dir = dir, distance = far, time = 0.18, ghost = true, radius = 3.5, damage = 8 })
	end
	zip(c)
	-- Wide, because a fast body slides a few studs past its mark.
	for _, mirror in c:find("mirror", c.root.Position, 11) do
		if friendly(c, mirror.owner) then
			c:tell("flash", { at = middle(mirror) })
			c:recast(2, zip)
			break
		end
	end
end

-- Held longer, the finger of shade has further to creep (1 to 5 s) and the column is stronger.
Light["Creeping Shade"] = function(c)
	local fuse = 1 + 4 * c.charge
	local at = c:spot(34)
	local fired = false
	local bright = 1
	local dial: Cast.Thing
	dial = c:zone({
		at = at,
		radius = 7,
		time = fuse,
		tag = "dial",
		look = "dial",
		onShot = function(shot: Cast.Shot, thing: Cast.Thing)
			if friendly(c, shot.caster) and thing.data.fire then
				thing.data.fire(true)
			end
		end,
		onEnd = function()
			if fired then
				return
			end
			fired = true
			c:burst({ at = at, radius = 7, damage = (18 + 3 * fuse) * bright, layers = 2, lift = 34, look = "column" })
			c:zone({ at = at, radius = 7, time = 4, tag = "lit", look = "warmth" })
		end,
	})
	dial.data.fire = function(bent: boolean?)
		if dial.alive then
			bright = if bent then BOUNCE else 1
			c:stop(dial, "go")
		end
	end
end

Light["Open Palm"] = function(c)
	c:cone({
		range = 28,
		angle = 110,
		look = "palm",
		each = function(target: Model)
			local root = World.root(target)
			if not root or not sees(c.root.Position, root.Position) then
				return
			end
			local way = (c.root.Position - root.Position).Unit
			if root.CFrame.LookVector:Dot(way) > 0.35 then
				c:hit(target, 8, { layers = 2, stun = 0.5, slow = 0.6, slowTime = 1, look = "dazzle" })
				c:mark(target, "Dazzled", 1)
			end
		end,
	})
end

Light["Sun Crow"] = function(c)
	local first = c:target(60)
	c:minion({
		time = 10,
		at = c:front(3),
		health = 30,
		speed = 26,
		fly = 9,
		size = 3,
		every = 0.4,
		sight = 60,
		look = "crow",
		act = function(crow: Cast.Thing, target: Model?)
			local prey = if first and World.living(first) then first else target
			crow.data.beat = (crow.data.beat or 0) + 1
			local angle = crow.data.beat * 0.5
			local host = if prey then c:at(prey) else c.root.Position
			crow.data.goal = host + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 6
			if not prey or (crow.at - host).Magnitude > 22 then
				return
			end
			c:mark(prey, CROW, 0.9)
			c:reveal(prey)
			if crow.data.beat % 4 == 0 then
				local from = crow.at - UP
				c:shot({
					from = from,
					dir = c:at(prey) - from,
					speed = 30,
					range = 30,
					damage = 8,
					size = 0.6,
					look = "feather",
				})
			end
		end,
	})
end

Light["Cave Dance"] = function(c)
	local stopped = false
	local watch = c:buff({
		time = 3.2,
		look = "dance",
		onHurt = function()
			stopped = true
		end,
	})
	for beat = 1, 4 do
		if not c.held and beat > 1 or stopped then
			break
		end
		c:slow(c.caster, 0.6, 0.8)
		c:tell("rings", { at = c.root.Position, radius = 15, beat = beat })
		for _, ally in c:allies(c.root.Position, 15) do
			if beat <= 2 then
				c:cleanse(ally)
				c:tell("peel", { target = ally })
			end
			c:heal(ally, 5, "")
		end
		c:wait(0.75)
	end
	watch.stop()
end

local HULL = 140 -- damage the boat takes for everybody on board

Light["Day Boat"] = function(c)
	local left = HULL
	local guards: { Cast.Guard } = {}
	local boat: Cast.Thing
	boat = c:zone({
		host = c.caster,
		radius = 7,
		time = 5,
		tag = "lit",
		every = 0.25,
		look = "boat",
		onTick = function(target: Model)
			local way = (c:at(target) - c.root.Position) * Vector3.new(1, 0, 1)
			if way.Magnitude > 0.1 and way.Unit:Dot(c.root.CFrame.LookVector) > 0.3 then
				c:push(target, way.Unit * 22) -- the bow shoves aside what is in the way
			end
		end,
		onBeat = function()
			c:slow(c.caster, 0.65, 0.4)
		end,
		onEnd = function()
			for _, guard in guards do
				guard.stop()
			end
		end,
	})
	for i, rider in c:allies(c.root.Position, 9) do
		if i > 3 then
			break
		end
		table.insert(
			guards,
			c:guard({
				target = rider,
				time = 5,
				front = true,
				look = "",
				onBlock = function(attacker: Model?, damage: number)
					left -= damage
					c:tell("hull", { at = c:at(rider), from = if attacker then c:at(attacker) else nil })
					if left <= 0 then
						c:stop(boat, "break")
					end
				end,
			})
		)
	end
end

Light["Carried Dawn"] = function(c)
	local tired: { [Model]: Cast.Buff } = {}
	c:zone({
		at = c:floor(c.root.Position),
		radius = 16,
		time = 8,
		tag = "lit",
		look = "dawn",
		onEnter = function(target: Model)
			if not Players:GetPlayerFromCharacter(target) then
				tired[target] = c:buff({ target = target, time = 8, power = 0.7, look = "" })
				c:add(target, 1)
			end
		end,
		onLeave = function(target: Model)
			if tired[target] then
				tired[target].stop()
			end
		end,
		onTick = function(target: Model, zone: Cast.Thing)
			c:reveal(target)
			local humanoid = World.living(target)
			if humanoid and not Players:GetPlayerFromCharacter(target) then
				local away = (c:at(target) - zone.at) * Vector3.new(1, 0, 1)
				humanoid:MoveTo(c:at(target) + (if away.Magnitude > 0.1 then away.Unit else c:flat()) * 14)
				c:slow(target, 0.7, 0.7)
			end
		end,
	})
end

-- A quarter lights with each blow that lands and one goes out after 3 s without one. Full, the next blow looses it.
Light["Turning Halo"] = function(c)
	local quarters, last = 0, os.clock()
	local loosing = false
	local function show()
		c:count(if quarters > 0 then `{quarters}/4` else nil)
		c:tell("quarters", { amount = quarters })
	end
	c.mem.halo = c:buff({
		time = 12,
		look = "halo",
		every = 0.25,
		onHit = function(target: Model)
			if loosing or os.clock() - last < 0.12 then
				return
			end
			last = os.clock()
			quarters += 1
			if quarters <= 4 then
				return show()
			end
			loosing = true
			quarters = 0
			show()
			local way = (c:at(target) - c.root.Position) * Vector3.new(1, 0, 1)
			c:shot({
				dir = if way.Magnitude > 0.5 then way else c:flat(),
				speed = 72,
				range = 40,
				radius = 5,
				damage = 30,
				through = 9,
				layers = 2,
				push = 26,
				look = "crescent",
			})
			c:after(0.7, function()
				loosing = false
			end)
		end,
		onTick = function()
			if quarters > 0 and os.clock() - last > 3 then
				last = os.clock()
				quarters -= 1
				show()
			end
		end,
		onEnd = function()
			c:count(nil)
		end,
	})
end

Light["Long Spear of Noon"] = function(c)
	local bright = lit(c)
	ray(c, c.root.Position + UP * 0.6, c:dir(), {
		damage = if bright then 24 else 20,
		length = if bright then 32 else 16,
		width = 2.4,
		look = "spear",
		hit = { push = 14 },
	})
end

-- Out, off whatever it meets, and home. Each bounce makes it hit harder and lets it cut everybody once more.
Light["Returning Disc"] = function(c)
	local dir = c:dir()
	local shot = c:shot({
		dir = Vector3.new(dir.X, math.clamp(dir.Y, -0.06, 0.2), dir.Z),
		speed = 64,
		range = 230,
		radius = 1.8,
		damage = 13,
		through = 40,
		bounces = 4,
		turn = 7,
		size = 1,
		look = "wheel",
	})
	local bounced, homing = 0, false
	local born = os.clock()
	c:every(0.05, 76, function()
		if not shot.alive then
			return false
		end
		if shot.bounced > bounced and not homing then
			shot.damage *= BOUNCE ^ (shot.bounced - bounced)
			table.clear(shot.seen)
		end
		bounced = shot.bounced
		local far = (shot.at - c.root.Position).Magnitude
		if not homing and (os.clock() - born > 1.3 or far > 48 or bounced >= 4) then
			homing = true
			shot.home = c.caster
			table.clear(shot.seen)
		elseif homing and far < 5 then
			endShot(c, shot, "wheel")
			c:tell("catch", {})
			c:mana(7)
			c:cooldown(2.5)
			return false
		end
		return nil
	end)
end

Light["Splitting Jewel"] = function(c)
	local at = c:spot(22) + UP * 3.6
	c:tell("toss", { from = c.root.Position, to = at, time = 0.35 })
	c:wait(0.35)
	local jewel = c:minion({
		at = at,
		time = 10,
		health = 1,
		speed = 0,
		fly = 2.6,
		size = 2.4,
		goal = "stay",
		tag = "jewel",
		look = "jewel",
	})
	jewel.onShot = function(shot: Cast.Shot, thing: Cast.Thing)
		if friendly(c, shot.caster) then
			endShot(shot.cast, shot, "arrow")
			fan(c, thing, shot.velocity.Unit, shot.damage, {})
		end
	end
end

local SWEEP = 34 -- degrees to each side

Light["Harbour Flame"] = function(c)
	local guard = c:buff({ time = 3, armour = 0.55, look = "lamp" })
	c.root.AssemblyLinearVelocity = Vector3.zero
	for beat = 0, 19 do
		if not c.held then
			break
		end
		c:slow(c.caster, 0.05, 0.25)
		local dir = turned(c:flat(), math.sin(beat * 0.42) * SWEEP)
		c:tell("sweep", { dir = dir })
		c:cone({
			dir = dir,
			range = 34,
			angle = 26,
			look = "quiet",
			each = function(target: Model)
				if (c:at(target).Y - c.root.Position.Y) > 5 then
					return
				end
				local layers = if beat % 4 == 0 then 1 else 0
				c:hit(target, 3, { layers = layers, push = dir * 24, slow = 0.6, slowTime = 0.5, look = "" })
				c:tell("dazzle", { target = target })
			end,
		})
		c:wait(0.15)
	end
	guard.stop()
end

-- Enemy shots that come near bend to the image, and monsters walk after it. You stay in plain sight.
Light["Far Mirage"] = function(c)
	local side = if c.mem.side == 1 then -1 else 1
	c.mem.side = side
	local right = c.root.CFrame.RightVector * Vector3.new(1, 0, 1)
	local way = (right.Unit * -side * 0.8 + c:flat() * 0.6).Unit
	local start = c.root.Position
	local image = c:minion({
		at = start,
		time = 4,
		health = 60,
		speed = 5,
		size = 4,
		every = 0.3,
		look = "image",
		act = function(thing: Cast.Thing)
			thing.data.goal = start + way * 24
			for _, target in c:enemies(thing.at, 45) do
				local humanoid = World.living(target)
				if humanoid and not Players:GetPlayerFromCharacter(target) then
					humanoid:MoveTo(thing.at)
				end
			end
		end,
	})
	c:zone({
		host = c.caster,
		radius = 6,
		time = 4,
		look = "shimmer",
		onShot = function(shot: Cast.Shot)
			if image.alive and World.hostile(shot.caster, c.caster) then
				shot.home = nil
				c:turn(shot, (image.at - shot.at).Unit * shot.velocity.Magnitude)
			end
		end,
	})
	c:dash({ dir = right.Unit * side, distance = 9, time = 0.16, look = "quiet" })
end

Light["Born Armed"] = function(c)
	local at = c:front(3.5)
	c:tell("rise", { at = at })
	local target = c:enemies(at, 4.5)[1]
	if target then
		c:hit(target, 20, { layers = 2, lift = 52, push = 5, look = "launch" })
	else
		c:slow(c.caster, 0.5, 0.5)
	end
end

Light["Stored Noon"] = function(c)
	local friend = c:friend(40)
	local left, busy = 3, false
	c:tell("pour", { target = friend })
	local buff: Cast.Buff
	buff = c:buff({
		target = friend,
		time = 10,
		look = "noon",
		onHit = function(target: Model)
			if busy or left <= 0 then
				return
			end
			busy = true
			left -= 1
			local from = c:at(friend) + UP * 0.6
			ray(c, from, c:at(target) - from, { damage = 11, length = 45, look = "noonRay" })
			c:count(if left > 0 then tostring(left) else nil)
			c:after(0.25, function()
				busy = false
			end)
			if left == 0 then
				buff.stop()
			end
		end,
		onEnd = function()
			c:count(nil)
		end,
	})
	c:count("3")
end

-- Each sun takes the next enemy with Glare, or falls where you aim.
Light["Ten Suns"] = function(c)
	c:tell("row", { time = 3.2 })
	local taken: { [Model]: number } = {}
	c:every(0.4, 5, function(i: number)
		local at: Vector3 = c:spot(45)
		local best, fewest = nil :: Model?, math.huge
		for _, target in c:enemies(at, 40) do
			if c:layers(target) > 0 and (taken[target] or 0) < fewest then
				best, fewest = target, taken[target] or 0
			end
		end
		if best then
			taken[best] = fewest + 1
			at = c:floor(c:at(best))
		else
			at = c:floor(at + turned(Vector3.zAxis, i * 144) * (if i == 1 then 0 else 7))
		end
		local wide = false
		local sun = c:zone({
			at = at,
			radius = 6,
			time = 1,
			tag = "sun",
			every = 0.1,
			look = `sun{i}`,
			onShot = function(shot: Cast.Shot, thing: Cast.Thing)
				if friendly(c, shot.caster) and thing.data.fire then
					thing.data.fire()
				end
			end,
			onEnd = function()
				c:burst({
					at = at,
					radius = if wide then 9 else 6,
					damage = if wide then 17 else 13,
					push = 12,
					look = "sunburst",
				})
			end,
		})
		sun.data.fire = function()
			if sun.alive then
				wide = true
				c:stop(sun, "go")
			end
		end
		return nil
	end)
end

return Light

--!strict
-- What each Water ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Flow: casting on the move gains a ring, up to three; each ring makes water wider and longer. Standing still loses them.
-- Water left on the ground is a zone with the tag "puddle": Puddle Step dives through it, Ice can seal it.
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Water: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local SOFT = 14 -- water never bursts: no single hit is bigger than this
local PUDDLES = 5
local GOURD = "Gourd of Springs"

-- Flow ----------------------------------------------------------------------------------------------------------------------

local function running(c: Cast): boolean
	return (c.root.AssemblyLinearVelocity * FLAT).Magnitude > 5
end

local function setFlow(c: Cast, rings: number)
	rings = math.clamp(rings, 0, 3)
	if rings ~= (c.mem.flow or 0) then
		c.mem.flow = rings
		if c.mem.rings then
			c:stop(c.mem.rings)
		end
		-- The radius carries the number of rings to the picture.
		c.mem.rings = if rings > 0
			then c:zone({ host = c.caster, radius = rings, time = 60, every = 2, tag = "flow", look = "flow" })
			else nil
	end
	if c.name ~= GOURD then
		c:count(if rings > 0 then tostring(rings) else nil)
	end
end

-- How much wider and longer water is now.
local function flow(c: Cast): number
	return 1 + 0.15 * (c.mem.flow or 0)
end

Cast.casting.Water = function(c)
	local now = os.clock()
	if running(c) then
		if now - (c.mem.last or 0) < 3 then
			setFlow(c, (c.mem.flow or 0) + 1)
		end
		c.mem.moved = now
	end
	c.mem.last = now
end

Cast.ticking.Water = function(c)
	if running(c) then
		c.mem.moved = os.clock()
	elseif (c.mem.flow or 0) > 0 and os.clock() - (c.mem.moved or 0) > 2 then
		setFlow(c, 0)
	end
end

Cast.rules.Water = function(c, _, damage)
	local drops = math.min((c.mem.drops or 0) + 1, 10)
	c.mem.drops = drops
	c:like(GOURD):count(tostring(drops))
	return math.min(damage, SOFT)
end

-- Shared --------------------------------------------------------------------------------------------------------------------

local function puddle(c: Cast, at: Vector3, radius: number?): Cast.Thing
	local small = {}
	for _, other in c:find("puddle", nil, nil, true) do
		if other.radius < 6 then -- never dries out a flood
			table.insert(small, other)
		end
	end
	if #small >= PUDDLES then
		c:stop(small[1])
	end
	return c:zone({
		at = c:floor(at),
		radius = radius or 3.5,
		time = 8,
		every = 1,
		tag = "puddle",
		look = "puddle",
	})
end

local function foreign(c: Cast, shot: Cast.Shot): boolean
	return shot.caster ~= c.caster and World.hostile(c.caster, shot.caster)
end

-- 1-5 -----------------------------------------------------------------------------------------------------------------------

-- A flat disc of water that skips off the ground, wider with every skip.
Water["River Skipper"] = function(c)
	local from = c.root.Position - UP * 0.8 + c:flat() * 2
	local aim = c.aim - from
	local spec: Cast.ShotSpec = {
		from = from,
		dir = (aim * FLAT + UP * math.max(aim.Y, 0)).Unit - UP * 0.04,
		speed = 74,
		range = 78 * flow(c),
		gravity = 46,
		radius = 1.6,
		damage = 9,
		push = 8,
		bounces = 4,
		through = 2,
		look = "disc",
		onEnd = function(at: Vector3)
			puddle(c, at)
		end,
	}
	local shot = c:shot(spec)
	local skips = 0
	c:every(0.03, 80, function()
		if shot.bounced > skips then
			skips = shot.bounced
			spec.radius = (1.6 + 0.7 * skips) * flow(c)
			spec.layers = 1 + skips // 2
			c:tell("skip", { at = shot.at, radius = spec.radius })
		end
		return if shot.alive then nil else false
	end)
end

-- Into the water here, out of the water there.
Water["Puddle Step"] = function(c)
	local here = c.root.Position
	local entry = c:find("puddle", here, 4, true)[1] or puddle(c, here)
	local exit: Cast.Thing? = nil
	local best = math.huge
	for _, other in c:find("puddle", here, 30, true) do
		local gap = (other.at - c.aim).Magnitude
		if other ~= entry and gap < best then
			exit, best = other, gap
		end
	end
	local out = exit or puddle(c, c:spot(14))
	c:tell("dive", { at = entry.at })
	c:tell("bubbles", { at = out.at, time = 0.5 })
	c:guard({ time = 0.65, look = "" })
	c:hide(0.55)
	c:slow(c.caster, 0.1, 0.5)
	c:wait(0.5)
	if not out.alive then -- sealed by ice while you were under
		c:reveal(c.caster)
		c:tell("rise", { at = entry.at })
		return
	end
	c:blink(out.at, "")
	c:reveal(c.caster)
	c:burst({ at = out.at, radius = 5 * flow(c), damage = 6, look = "rise" })
end

-- Three pulls on the water under one enemy. Whoever is in the air has no water under the feet.
Water["Undertow"] = function(c)
	local target = c:target(34)
	if not target then
		c:tell("slack", { at = c:front(10) })
		c:cooldown(1)
		return
	end
	local prey: Model = target
	local left = 3
	local function heave(again: Cast)
		left -= 1
		again:count(if left > 0 then tostring(left) else nil)
		local at = again:at(prey)
		local gap = (at - again.root.Position) * FLAT
		local humanoid = World.living(prey)
		if not humanoid or gap.Magnitude > 44 or humanoid.FloorMaterial == Enum.Material.Air then
			again:count(nil)
			again:tell("slack", { at = at })
			return
		end
		again:tell("pull", { target = prey, at = at, time = 0.3 })
		if again:hit(prey, 5, { slow = 0.7, slowTime = 0.8 }) > 0 and gap.Magnitude > 5 then
			local slide = (6 + 0.8 * again:layers(prey)) * flow(again)
			again:pull(prey, again.root.Position + gap.Unit * 3.5, slide / 0.2, 0.2)
		end
		if left > 0 then
			c:recast(3, heave)
		end
	end
	heave(c)
end

-- A ring of water round the chest: what is shot at you goes round with it until it is tired.
Water["Whirling Moat"] = function(c)
	local radius = 6.5 * flow(c)
	c:guard({ time = 4, melee = false, look = "" }) -- shots that are not magic
	c:zone({
		host = c.caster,
		radius = radius,
		time = 4,
		every = 0.1,
		look = "moat",
		onShot = function(shot)
			if foreign(c, shot) then
				shot.alive = false
				shot.cast:tell("shotEnd", { at = shot.at, shot = shot.id })
				c:tell("caught", { target = c.caster, at = shot.at, radius = radius })
			end
		end,
		onEnd = function()
			if c:alive() then
				puddle(c, c.root.Position)
			end
		end,
	})
end

-- Hangs loose; the blow goes through, and you are behind it.
Water["Slack Water"] = function(c)
	local caught = false
	c:guard({
		time = 0.4,
		once = true,
		ranged = false,
		look = "loose",
		onBlock = function(attacker)
			local root = attacker and World.root(attacker)
			if not (attacker and root) then
				return
			end
			caught = true
			c:tell("fold", { at = c.root.Position, to = root.Position })
			puddle(c, c.root.Position)
			c:blink(root.Position - root.CFrame.LookVector * FLAT * 4, "")
			c:face(root.Position)
			c:tell("form", { at = c.root.Position })
			c:hit(attacker, 7, { layers = 2, slow = 0.6 })
			c.mem.moved = os.clock()
			setFlow(c, (c.mem.flow or 0) + 1)
		end,
	})
	c:wait(0.45)
	if not caught then
		c:cooldown(6)
	end
end

-- 6-10 ----------------------------------------------------------------------------------------------------------------------

-- A pool so still that it shows the sky, and hands under it.
Water["Sky Mirror"] = function(c)
	local old = c.mem.mirror
	if old and old.alive then
		c:stop(old)
	end
	c.mem.mirror = c:trap({
		at = c:spot(26),
		radius = 5 * flow(c),
		arm = 0.6,
		time = 15,
		damage = 6,
		layers = 3,
		look = "mirror",
		onTrigger = function(target, trap)
			c:rooted(target, 1)
			c:tell("hands", { at = trap.at, target = target, radius = trap.radius, time = 1 })
			puddle(c, trap.at, 4.5)
		end,
	})
end

-- A horse of surf under you or a friend. Whoever touches it sticks; three blows and it is a puddle.
Water["Tide Horse"] = function(c)
	local rider = c:friend(20)
	local humanoid = World.living(rider)
	if not humanoid then
		return
	end
	local blows = 0
	local tall = humanoid.HipHeight
	local buff
	local skin = c:zone({
		host = rider,
		radius = 5,
		time = 10,
		every = 0.15,
		look = "horse",
		onEnter = function(target)
			c:hit(target, 6, { root = 1 })
		end,
	})
	humanoid.HipHeight = tall + 2.6
	buff = c:buff({
		target = rider,
		time = 10,
		speed = 1.75,
		look = "",
		onHurt = function()
			blows += 1
			if blows >= 3 then
				buff.stop()
			end
		end,
		onEnd = function()
			humanoid.HipHeight = tall
			c:stop(skin, if blows >= 3 then "break" else nil)
			puddle(c, skin.at, 4.5)
		end,
	})
end

-- Knee high water over a wide place. Friends know how to walk in it.
Water["High Water"] = function(c)
	local at = c:spot(40)
	c:tell("well", { at = at, radius = 17 * flow(c), time = 0.6 })
	c:wait(0.6)
	c:zone({
		at = at,
		radius = 17 * flow(c),
		time = 7,
		every = 0.5,
		height = 4.5, -- a jump or a step up gets out of it
		tag = "puddle",
		look = "flood",
		onTick = function(target)
			c:slow(target, 0.55, 0.7)
		end,
		onEnter = function(target)
			c:hit(target, 8, { layers = 2 })
		end,
	})
end

-- One bright sheet of water, and nothing sticks for three seconds.
Water["Washday"] = function(c)
	local friend = c:friend(30)
	c:cleanse(friend)
	c:buff({
		target = friend,
		time = 3,
		every = 0.1,
		look = "wash",
		onTick = function()
			c:cleanse(friend)
		end,
	})
end

-- Every hit of water left one drop in it. A full gourd is worth far more than ten small ones.
Water[GOURD] = function(c)
	local drops = c.mem.drops or 0
	local friend = c:friend(35)
	if drops == 0 then
		c:tell("empty", { target = c.caster })
		c:cooldown(2)
		return
	end
	c.mem.drops = 0
	c:count(nil)
	c:tell("pour", { target = friend, from = c.root.Position, radius = drops, time = 4 })
	c:mend(friend, 1.6 * drops + 0.2 * drops * drops, 4)
end

-- 11-15 ---------------------------------------------------------------------------------------------------------------------

-- Right, left, both.
Water["River Arms"] = function(c)
	local reach = 15 * flow(c)
	c:cone({ range = reach, angle = 130, damage = 8, push = 6, look = "right" })
	c:wait(0.2)
	c:cone({ range = reach, angle = 130, damage = 8, push = 6, look = "left" })
	c:wait(0.24)
	c:cone({ range = reach + 3, angle = 110, damage = 12, push = 22, look = "both" })
	puddle(c, c:front(reach * 0.6))
end

-- A slow bubble that closes round the first body it meets. Anything that hits the body pops it.
Water["Bubble Cradle"] = function(c)
	local function cradle(target: Model, time: number)
		local buff
		buff = c:buff({
			target = target,
			time = time,
			every = 0.15,
			look = "cradle",
			onTick = function()
				c:slow(target, 0, 0.2)
				c:push(target, UP * 3, 0.12)
			end,
			onHurt = function()
				buff.stop()
			end,
			onEnd = function()
				puddle(c, c:at(target))
			end,
		})
	end
	local friend = c:friend(40)
	if friend ~= c.caster and not c:target(50) then
		c:guard({ target = friend, time = 3, pool = 18, look = "wrap" })
		return
	end
	c:shot({
		speed = 24,
		range = 52,
		radius = 2.4 * flow(c),
		size = flow(c),
		home = true,
		turn = 1.6,
		look = "bubble",
		onHit = function(target)
			c:add(target, 1)
			cradle(target, if Players:GetPlayerFromCharacter(target) then 1 else 3)
		end,
	})
end

-- A small cloud that has taken a dislike to one person.
Water["Private Raincloud"] = function(c)
	local target = c:target(60)
	if not target then
		c:tell("slack", { at = c:spot(30) })
		c:cooldown(1)
		return
	end
	local beats = 0
	c:zone({
		host = target,
		radius = 5 * flow(c),
		time = 8,
		every = 0.5,
		look = "cloud",
		onBeat = function(zone: Cast.Thing)
			beats += 1
			-- A roof keeps the rain off; a gust carries the cloud away.
			if World.ray(zone.at + UP * 3, UP * 14) or c:layers(target, "Wind") > 0 then
				c:stop(zone)
			elseif beats % 4 == 0 then
				for _, other in c:enemies(zone.at, zone.radius) do
					c:hit(other, 4)
				end
			end
		end,
		onEnd = function(zone)
			puddle(c, zone.at)
		end,
	})
end

-- The one in the water climbs out and does everything the other way round.
Water["Looking Glass Twin"] = function(c)
	local glass = c:front(4)
	local normal = c:flat()
	local function mirror(v: Vector3): Vector3
		return v - 2 * v:Dot(normal) * normal
	end
	local twin: Cast.Thing
	local function swing()
		if twin.alive then
			c:tell("lap", { at = twin.at })
			for _, target in c:enemies(twin.at, 6) do
				c:hit(target, 1, { layers = 1, look = "wet" })
			end
		end
	end
	local buff = c:buff({
		time = 8,
		look = "",
		onHit = function(_, _, kind)
			if kind == "weapon" then
				swing()
			end
		end,
	})
	twin = c:minion({
		at = glass + (glass - c.root.Position) * FLAT,
		time = 8,
		health = 1,
		speed = 0,
		size = 3,
		goal = "stay",
		every = 0.1,
		look = "twin",
		act = function(minion)
			local model = minion.model
			if model then
				local at = c:floor(glass + mirror(c.root.Position - glass)) + UP * 3
				model:PivotTo(CFrame.lookAlong(at, mirror(c.root.CFrame.LookVector * FLAT).Unit))
			end
		end,
		onEnd = function(minion)
			buff.stop()
			c:burst({ at = minion.at, radius = 7, damage = 5, look = "spill" })
			puddle(c, minion.at)
		end,
	})
	c:every(1, 7, swing)
end

-- A river in the air for five seconds. It carries whoever is in it, friend or not.
Water["Borrowed Aqueduct"] = function(c)
	local a = c:front(3) - UP
	local span = (c:spot(26) - a) * FLAT
	local b = c:floor(a + span.Unit * math.max(span.Magnitude, 14) * flow(c)) + UP * 3
	local bend = span.Unit:Cross(UP) * 4
	local function river(k: number): Vector3
		return a:Lerp(b, k) + (UP * 7 + bend * math.cos(k * math.pi)) * math.sin(k * math.pi)
	end
	local along = (b - a) * FLAT
	local function carry(body: Model)
		local at = c:at(body)
		local k = (at - a):Dot(along.Unit) / along.Magnitude
		if k > -0.1 and k < 0.92 then
			local way = river(math.min(k + 0.2, 1)) - at
			c:push(body, way.Unit * 46, 0.14)
		end
	end
	c:tell("river", { at = a, to = b, bend = bend, time = 5 })
	c:zone({
		at = a,
		to = b,
		radius = 3.5,
		time = 5,
		every = 0.1,
		height = 7,
		look = "",
		onTick = carry,
		onAlly = carry,
		onEnter = function(target)
			c:hit(target, 5)
		end,
		onShot = function(shot)
			c:turn(shot, along.Unit * shot.velocity.Magnitude * 1.2)
		end,
	})
end

-- 16-20 ---------------------------------------------------------------------------------------------------------------------

-- Blades pass through water. Cold and lightning do not (see Ice).
Water["Glass Body"] = function(c)
	c:mark(c.caster, "glass", 7)
	c:buff({
		time = 7,
		armour = 0.35,
		speed = 1.1,
		look = "glass",
		onHurt = function(attacker)
			if attacker then
				c:add(attacker, 1)
				c:tell("through", { target = c.caster, from = c:at(attacker) })
			end
		end,
	})
end

-- One drop does nothing. The same drop on the same spot wears a hole in stone.
Water["Patient Drop"] = function(c)
	local mem = c.mem
	c:shot({
		from = c.root.Position + UP * 0.9 + c:dir() * 2.2,
		speed = 130,
		radius = 0.8,
		damage = 5,
		size = 0.5,
		look = "drop",
		onHit = function(target)
			local same = mem.stone == target and os.clock() - (mem.tapped or 0) < 2
			local steps = if same then math.min(mem.steps + 1, 5) else 1
			if same and mem.worn then
				mem.worn.stop()
			end
			mem.stone, mem.tapped, mem.steps = target, os.clock(), steps
			mem.worn = c:buff({ target = target, time = 6, armour = 1 + 0.05 * steps, look = "" })
			c:tell("worn", { target = target, radius = steps, time = 2 })
		end,
	})
end

-- Water that stands. Every blow fills it; let go and it falls the other way.
Water["Held Dam"] = function(c)
	local dir = c:flat()
	local at = c:floor(c:front(6))
	local length = 14 * flow(c)
	local blows = 0
	local dam =
		c:wall({ at = at, dir = dir, length = length, height = 9, thick = 2, time = 5, health = 220, look = "dam" })
	local humanoid = dam.model and World.living(dam.model)
	if humanoid then
		humanoid.HealthChanged:Connect(function()
			if blows < 6 then
				blows += 1
				c:tell("fill", { at = at, dir = dir, radius = blows, size = dam.data.size, time = 5 })
			end
		end)
	end
	c:recast(5, function(again)
		if not dam.alive then
			return
		end
		c:stop(dam, "go")
		local reach = 14 + 5 * blows
		local time = reach / 42
		local swept = {}
		again:tell("wave", { at = at, to = at + dir * reach, radius = length / 2, time = time })
		again:every(0.06, math.ceil(time / 0.06), function(i)
			local front = at + dir * math.min(i * 0.06 * 42, reach)
			for _, target in again:enemies(front, length / 2) do
				local ahead = (again:at(target) - front):Dot(dir)
				if not swept[target] and math.abs(ahead) < 4 then
					swept[target] = true
					again:hit(target, 8 + blows, { push = dir * 46, lift = 10, layers = 2 }, front)
				end
			end
			return nil
		end)
		again:after(time, function()
			puddle(again, at + dir * reach, 4.5)
		end)
	end)
end

-- Something very large turns over under the floor, and comes up.
Water["Breaching Whale"] = function(c)
	local radius = 9 * flow(c)
	c:hide(1)
	c:guard({ time = 1.2, look = "" })
	c:buff({ time = 1, speed = 1.6, look = "" })
	c:zone({ host = c.caster, radius = radius, time = 1, look = "deep" })
	c:wait(1)
	c:reveal(c.caster)
	c:burst({
		at = c:floor(c.root.Position),
		radius = radius,
		damage = 14,
		layers = 3,
		lift = 52,
		push = 10,
		look = "breach",
	})
	c:push(c.caster, UP * 62, 0.2)
	puddle(c, c.root.Position, 5)
end

-- The low tide takes everyone in, the high tide takes everyone out.
Water["Jewels of Ebb and Flood"] = function(c)
	local radius = 25 * flow(c)
	c:tell("drain", { target = c.caster, at = c.root.Position, radius = radius, time = 1 })
	c:wait(1)
	c:burst({
		at = c.root.Position,
		radius = radius,
		damage = 6,
		look = "ebb",
		each = function(target)
			local gap = c:at(target) - c.root.Position
			if gap.Magnitude > 7 then
				c:pull(target, c.root.Position + gap.Unit * 6, 65, math.min(gap.Magnitude / 65, 0.4))
			end
		end,
	})
	c:recast(4, function(again)
		again:burst({
			at = again.root.Position,
			radius = radius,
			damage = 13,
			layers = 2,
			push = 68,
			lift = 16,
			look = "swell",
		})
		puddle(again, again.root.Position, 5)
	end)
end

return Water

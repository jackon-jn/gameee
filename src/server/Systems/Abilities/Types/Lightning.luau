--!strict
-- What each Lightning ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Marks are what lightning jumps to: enemies struck in the last 8 s ("static") and things with the tag "mark" or "metal"
-- (the Sky Axe, the claw marks). `arc` is the small spark that jumps between them.
local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Lightning: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MARK_TIME = 8
local AXE_REACH = 14

local function static(c: Cast, target: Model): boolean
	return c:layers(target, "Lightning") > 0 or c:marked(target, "static")
end

-- How far a spark jumps to this body: more layers, further.
local function reach(c: Cast, target: Model): number
	return 16 + 4 * c:layers(target, "Lightning")
end

local function markedBodies(c: Cast, at: Vector3, radius: number): { Model }
	local list = {}
	for _, target in c:enemies(at, radius) do
		if static(c, target) then
			table.insert(list, target)
		end
	end
	return list
end

local function markedThings(c: Cast, at: Vector3, radius: number): { Cast.Thing }
	local list = c:find("mark", at, radius, true)
	for _, thing in c:find("metal", at, radius) do
		table.insert(list, thing)
	end
	return list
end

-- A small spark from a place to a body.
local function arc(c: Cast, from: Vector3, target: Model, damage: number)
	c:tell("arc", { from = from, target = target })
	c:hit(target, damage, { look = "" }, from)
end

-- Every hit leaves a mark for 8 s, and a standing Sky Axe answers each one with a spark of its own.
Cast.rules.Lightning = function(c: Cast, target, damage, hit)
	if hit.layers ~= 0 then
		task.defer(function()
			if c:layers(target, "Lightning") > 0 then -- not when it was blocked
				c:mark(target, "static", MARK_TIME)
			end
		end)
	end
	local axe = c.mem.axe
	if axe and axe.thing.alive and os.clock() > axe.due then
		axe.due = os.clock() + 0.6
		local near = c:enemies(axe.thing.at, AXE_REACH)
		for i = 1, math.min(#near, 3) do
			arc(axe.cast, axe.thing.at + UP * 2, near[i], 5)
		end
	end
	return damage
end

-- Keeps the health of nearby friends for three seconds, for Heart Restart.
Cast.ticking.Lightning = function(c: Cast)
	local log = c.mem.health or {}
	c.mem.health = log
	local now = os.clock()
	for _, friend in c:allies(c.root.Position, 40) do
		local humanoid = friend:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local list = log[friend] or {}
			log[friend] = list
			table.insert(list, { time = now, health = humanoid.Health })
			while list[1] and now - list[1].time > 3 do
				table.remove(list, 1)
			end
		end
	end
	for friend in log do
		if not friend.Parent then
			log[friend] = nil
		end
	end
end

-- Sinks into the ground and stays as a mark. Enemies can knock it loose.
Lightning["Sky Axe"] = function(c)
	local from = c.root.Position + UP * 2.2 + c:flat() * 1.5
	local spot = c:spot(45)
	local time = math.clamp((spot - from).Magnitude / 62, 0.3, 0.8)
	local throw = (spot + UP * 0.6 - from) / time + UP * (70 * time / 2)
	c:shot({
		from = from,
		dir = throw,
		speed = throw.Magnitude,
		gravity = 70,
		range = throw.Magnitude * 1.6,
		radius = 1.8,
		damage = 20,
		layers = 2,
		look = "axe",
		onEnd = function(at: Vector3, _: Cast.Shot, target: Model?)
			local old = c.mem.axe
			if old and old.thing.alive then
				c:stop(old.thing)
			end
			local place = c:floor(if target then at + c:flat() * 2.5 else at)
			local thing = c:minion({
				at = place,
				time = 10,
				speed = 0,
				health = 30,
				goal = "stay",
				tag = "mark",
				look = "planted",
			})
			c.mem.axe = { thing = thing, cast = c, due = os.clock() + 0.3 }
			c:burst({ at = place, radius = 5, damage = 8, look = "bite" })
		end,
	})
end

-- One straight bolt, then a branch to every mark near its end.
Lightning["Forked Finger"] = function(c)
	local from = c.root.Position + UP * 1.4 + c:dir() * 1.8
	local target = c:target(90)
	local wall = World.ray(from, c:dir() * 90)
	local to = if target then c:at(target) elseif wall then wall.Position else from + c:dir() * 90
	c:tell("bolt", { from = from, at = to })
	if target then
		c:hit(target, 13, { push = 8 }, from, true)
	end
	c:wait(0.07)
	local left = 4
	for _, other in markedBodies(c, to, if target then reach(c, target) else 20) do
		if other ~= target and left > 0 then
			left -= 1
			arc(c, to, other, 9)
		end
	end
	for _, thing in markedThings(c, to, 24) do
		local near = c:enemies(thing.at, 9)[1]
		if near and left > 0 then
			left -= 1
			c:tell("arc", { from = to, at = thing.at + UP * 2 })
			arc(c, thing.at + UP * 2, near, 9)
		end
	end
end

-- Not a run: here, then there. The body needs a moment to catch up.
Lightning["Straight Line"] = function(c)
	-- Placed, not pushed: a push this short is over before the server has seen the body move.
	local from = c.root.Position
	c:guard({ time = 0.15, look = "" })
	local at = c:blink(from + c:flat() * 25, "line")
	c:line({ from = from, to = at, width = 4.5, damage = 15, look = "" })
	c:tell("arrive", { at = at })
	c:slow(c.caster, 0.5, 0.3)
end

-- The sparks are counted on the arm; at five they all leap.
Lightning["Fifth Spark"] = function(c)
	for i, pause in { 0.02, 0.18, 0.15, 0.12, 0.15 } do
		c:wait(pause)
		if os.clock() - (c.mem.punched or 0) > 2 then
			c.mem.sparks = 0
		end
		local hits = c:cone({ range = 9, angle = 85, damage = if i == 5 then 7 else 4, layers = 0, look = "punch" })
		if #hits > 0 then
			c.mem.sparks += 1
			c.mem.punched = os.clock()
			c:tell("bead", { target = c.caster, amount = c.mem.sparks, at = c:at(hits[1]) })
		end
		if c.mem.sparks >= 5 then
			c.mem.sparks = 0
			local at = c:front(3) + UP * 0.5
			c:tell("leap", { at = at })
			for n, target in c:enemies(at, 22) do
				if n > 3 then
					break
				end
				arc(c, at, target, 10)
				c:push(target, c:flat() * 26 + UP * 8)
			end
		end
	end
end

-- Whatever is thrown near you comes to your fist, and leaves with your next blow.
Lightning["Lightning Rod"] = function(c)
	local stored = 0
	c:zone({
		host = c.caster,
		radius = 18,
		time = 0.6,
		every = 0.1,
		height = 14,
		look = "",
		onShot = function(shot: Cast.Shot)
			if stored == 0 and World.hostile(c.caster, shot.caster) then
				c:tell("drawn", { from = shot.at })
				c:turn(shot, (c.root.Position + UP * 1.5 - shot.at).Unit * math.max(shot.velocity.Magnitude, 90))
			end
		end,
	})
	c:guard({
		time = 0.6,
		melee = false,
		ranged = true,
		once = true,
		look = "rod",
		onBlock = function(_, damage)
			stored = math.clamp(damage, 8, 30)
			c:tell("stored", { target = c.caster })
			local buff
			buff = c:buff({
				time = 6,
				look = "loaded",
				onHit = function(target)
					buff.stop()
					arc(c, c.root.Position + UP, target, stored)
				end,
			})
		end,
	})
end

-- Two pins and a wire you only hear. Can be jumped, and a shot cuts it.
Lightning["Humming Line"] = function(c)
	local dir = c:flat()
	local side = dir:Cross(UP)
	local middle = c:spot(30)
	if (middle - c.root.Position).Magnitude < 6 then
		middle = c:front(6)
	end
	local a, b = c:floor(middle - side * 9), c:floor(middle + side * 9)
	local struck = false
	local born = os.clock()
	c:zone({
		at = a,
		to = b,
		radius = 1.4,
		time = 15,
		tag = "wire",
		every = 0.1,
		height = 4.5,
		look = "wire",
		onTick = function(target, zone)
			if struck or os.clock() - born < 0.5 then
				return
			end
			struck = true
			c:hit(target, 22, { layers = 2, slow = 0.55, slowTime = 1.2 }, zone.at)
			c:stop(zone, "go")
		end,
		onShot = function(shot: Cast.Shot, zone: Cast.Thing)
			if World.hostile(c.caster, shot.caster) then
				c:stop(zone, "break")
			end
		end,
	})
end

-- Bobs along at a walk to the nearest marked thing. Bursts on touch, when told, or in the end.
Lightning["Wandering Lamp"] = function(c)
	local lamp: Cast.Thing
	lamp = c:minion({
		at = c:front(4, 3.5),
		time = 7,
		health = 25,
		speed = 11,
		fly = 2.6,
		size = 2.4,
		every = 0.1,
		look = "lamp",
		act = function(minion: Cast.Thing, nearest: Model?)
			local prey = markedBodies(c, minion.at, 50)[1] or nearest
			if prey then
				minion.data.goal = c:at(prey)
				if (c:at(prey) - minion.at).Magnitude < 4.2 then
					c:stop(minion, "go")
				end
			else
				minion.data.goal = c.aim
			end
		end,
		onEnd = function(minion: Cast.Thing)
			c:burst({ at = minion.at, radius = 9, damage = 25, layers = 2, push = 24, lift = 10, look = "burst" })
		end,
	})
	c:recast(7, function()
		c:stop(lamp, "go")
	end)
end

-- The body answers half a second late.
Lightning["Late Hand"] = function(c)
	local target = c:target(60)
	if not target then
		c:cooldown(3)
		return
	end
	local time = if static(c, target) then 0.8 else 0.5
	c:tell("stutter", { target = target, time = time + 0.6 })
	c:hit(target, 8, { slow = 0.6, slowTime = time + 0.4, look = "" }, nil, true)
	c:silence(target, time)
end

-- Marks call each other. With fewer than two there is nothing to call, so it only leaves the first marks.
Lightning["Lodestone Call"] = function(c)
	local at = c:spot(45)
	local bodies = markedBodies(c, at, 30)
	local things = markedThings(c, at, 30)
	if #bodies + #things < 2 or #bodies == 0 then
		for i, target in c:enemies(at, 16) do
			if i > 2 then
				break
			end
			arc(c, c.root.Position + UP, target, 6)
		end
		c:cooldown(3)
		return
	end
	local middle = Vector3.zero
	for _, target in bodies do
		middle += c:at(target)
	end
	for _, thing in things do
		middle += thing.at + UP * 2
	end
	middle /= #bodies + #things
	for _, target in bodies do
		c:tell("thread", { target = target, at = middle })
	end
	for _, thing in things do
		c:tell("thread", { from = thing.at + UP * 2, at = middle })
	end
	c:wait(0.45)
	c:tell("clash", { at = middle })
	for _, target in bodies do
		local humanoid = target:FindFirstChildOfClass("Humanoid")
		local jumped = humanoid ~= nil and humanoid.FloorMaterial == Enum.Material.Air
		if not jumped then
			c:pull(target, middle, 95, 0.3)
		end
	end
	c:wait(0.32)
	for _, target in c:enemies(middle, 8) do
		c:hit(target, 20, { stun = 0.5, layers = 0 }, middle)
	end
end

-- Leaps from surface to surface and claws each one. In the open it finds nothing to jump off and tires quickly.
Lightning["Clawed Visitor"] = function(c)
	local at = c:front(3) + UP
	local ends = os.clock() + 8
	local open = 0
	local first = true
	c:tell("wake", { at = c:floor(at) })
	while os.clock() < ends and open < 4 do
		local prey = c:enemies(at, 40)[1]
		local way = if first
			then c:dir()
			elseif prey then (c:at(prey) - at)
			else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
		first = false
		way = if way.Magnitude > 0.5 then way.Unit else c:flat()
		local wall = World.ray(at, way * 60)
		if not prey and (not wall or wall.Normal.Y > 0.7) then
			-- Nobody to hunt: look for a wall to the sides before landing in the grass.
			for turn = 1, 6 do
				local other = CFrame.Angles(0, turn * math.pi / 3.5, 0):VectorToWorldSpace((way * FLAT).Unit)
				local try = World.ray(at, other * 40)
				if try and try.Normal.Y < 0.7 then
					wall = try
					break
				end
			end
		end
		local to, solid = at + way * 14, false
		if wall and wall.Normal.Y < 0.7 then
			to, solid = wall.Position + wall.Normal * 1.2, true
		elseif prey then
			to = c:at(prey) + way * 5
		end
		if not solid then
			to = c:floor(to) + UP * 1.4
			open += 1
		end
		local time = math.clamp((to - at).Magnitude / 110, 0.12, 0.4)
		c:tell("pounce", { from = at, at = to, time = time })
		c:wait(time)
		c:line({ from = at, to = to, width = 3, damage = if solid then 9 else 7, push = 10 })
		c:zone({
			at = to,
			radius = 2,
			time = MARK_TIME,
			every = 1,
			tag = "mark",
			look = "claws",
		})
		at = to
		c:wait(0.3)
	end
	c:tell("gone", { at = at })
end

-- The false ones run beside you and break at a touch; whoever broke one is marked.
Lightning["Three of Me"] = function(c)
	c:tell("split", { at = c.root.Position })
	for i, side in { -6, 6 } do
		c:minion({
			at = c:front(0, side),
			time = 5,
			health = 1,
			speed = 26,
			size = 4,
			every = 0.15,
			look = "copy",
			act = function(minion: Cast.Thing)
				minion.data.goal = c:front(if i == 1 then 2 else -2, side)
			end,
			onEnd = function(minion: Cast.Thing)
				local body = minion.model and minion.model:FindFirstChildOfClass("Humanoid")
				local near = c:enemies(minion.at, 18)[1]
				if body and body.Health <= 0 and near then
					arc(c, minion.at + UP, near, 10)
				end
			end,
		})
	end
end

-- The next three blows find you one step to the side.
Lightning["Quick Skin"] = function(c)
	local left = 3
	local guard: Cast.Guard
	guard = c:guard({
		time = 6,
		look = "bristle",
		onBlock = function(attacker)
			left -= 1
			local side = if left % 2 == 0 then 1 else -1
			local way = c.root.CFrame.RightVector * side
			c:tell("jerk", { at = c.root.Position, dir = way })
			c:push(c.caster, way * 60, 0.1)
			if attacker then
				arc(c, c.root.Position + UP, attacker, 5)
			end
			if left <= 0 then
				guard.stop()
			end
		end,
	})
end

-- Bars of light that walk with you. What flies in from outside runs down them into the ground.
Lightning["Iron Birdcage"] = function(c)
	local radius = 9
	c:zone({
		host = c.caster,
		radius = radius,
		time = 5,
		every = 0.4,
		tag = "metal",
		height = 12,
		look = "cage",
		onAlly = function(friend)
			-- Also stops what is no flying shot: rays, bolts.
			c:guard({ target = friend, time = 0.45, melee = false, ranged = true, look = "" })
		end,
		onShot = function(shot: Cast.Shot, zone: Cast.Thing)
			local inside = shot.caster.PrimaryPart
			if World.hostile(c.caster, shot.caster) and inside and (inside.Position - zone.at).Magnitude > radius then
				shot.alive = false
				c:tell("earthed", { at = shot.at, from = zone.at })
			end
		end,
	})
end

-- Three beats at a steady time; the third throws them furthest.
Lightning["Back Drums"] = function(c)
	for i, pause in { 0, 0.36, 0.36 } do
		c:wait(pause)
		local last = i == 3
		local hits = c:burst({
			radius = if last then 18 else 12,
			at = c.root.Position,
			damage = if last then 13 else 6,
			push = if last then 70 else 34,
			lift = if last then 16 else 6,
			look = if last then "lastbeat" else "beat",
		})
		for _, target in hits do
			c:silence(target, 0.4)
		end
	end
end

-- Everybody can read the hour. Few can stand there when it comes.
Lightning["Appointed Hour"] = function(c)
	local at = c:spot(80)
	c:tell("hour", { at = at, radius = 9, time = 2 })
	c:wait(2)
	c:burst({ at = at, radius = 9, damage = 44, layers = 3, push = 20, lift = 26, look = "strike" })
end

-- Gives back half of what the last three seconds took, and for a moment the heart will not stop.
Lightning["Heart Restart"] = function(c)
	local friend = c:friend(14)
	local humanoid = friend:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local most = humanoid.Health
	for _, entry in (c.mem.health and c.mem.health[friend]) or {} do
		most = math.max(most, entry.health)
	end
	c:heal(friend, math.max(14, (most - humanoid.Health) / 2), "restart")
	local again = false
	c:buff({
		target = friend,
		time = 3,
		look = "",
		lethal = function()
			if not again then
				again = true
				c:heal(friend, 20, "restart")
			end
		end,
	})
end

-- Moving charges both ends; standing drains them; too far apart and it snaps.
Lightning["Jumper Cord"] = function(c)
	local friend = c:friend(40)
	local alone = friend == c.caster
	local charge = 0
	local buffs: { Cast.Buff } = {}
	local ends: { Model } = if alone then { c.caster } else { c.caster, friend }
	for _, body in ends do
		table.insert(
			buffs,
			c:buff({
				target = body,
				time = 10,
				look = if alone then "loop" else "",
				onHit = function(target, _, kind)
					if kind == "weapon" and charge > 0.25 then
						arc(c, c:at(body), target, 3 + 5 * charge)
					end
				end,
			})
		)
	end
	local function flow()
		local moving = 0
		for _, body in ends do
			local root = body.PrimaryPart
			if root and (root.AssemblyLinearVelocity * FLAT).Magnitude > 8 then
				moving += 1 / #ends
			end
		end
		charge = math.clamp(charge + (if moving > 0 then 0.14 * moving else -0.1), 0, 1)
		for _, body in ends do
			c:slow(body, 1 + 0.35 * charge, 0.6)
		end
	end
	if alone then
		c:every(0.25, 40, flow)
	else
		c:link({
			a = c.caster,
			b = friend,
			time = 10,
			length = 38,
			every = 0.25,
			look = "cord",
			onTick = flow,
			onEnd = function()
				for _, buff in buffs do
					buff.stop()
				end
			end,
		})
	end
end

-- The air knows where everybody is.
Lightning["Prickling Air"] = function(c)
	c:tell("ripple", { at = c.root.Position, radius = 45 })
	for _, target in c:enemies(c.root.Position, 45) do
		local far = (c:at(target) - c.root.Position).Magnitude
		c:after(far / 110, function()
			c:reveal(target)
			c:tell("outline", { target = target, time = 3 })
			if far < 26 then
				c:hit(target, 4, { look = "" })
			end
		end)
	end
end

-- Wings of sparks: short crooked hops, and every blow claps.
Lightning["Thunderbird's Mantle"] = function(c)
	local ends = os.clock() + 7
	c:burst({ at = c.root.Position, radius = 10, damage = 12, push = 28, lift = 12, look = "unfold" })
	c:buff({
		time = 7,
		speed = 1.2,
		jump = 1.4,
		armour = 0.85,
		look = "wings",
		onHit = function(target, _, kind)
			if kind == "weapon" then
				arc(c, c:at(target) + UP * 8, target, 6)
			end
		end,
	})
	local side = 1
	local function ready()
		local left = ends - os.clock()
		if left <= 0.3 then
			return
		end
		c:recast(left, function(again)
			side = -side
			local way = CFrame.Angles(0, math.rad(28 * side), 0):VectorToWorldSpace(again:flat())
			again:dash({ dir = way, distance = 17, time = 0.12, radius = 5, damage = 7, look = "hop" })
			again:burst({ at = again.root.Position, radius = 7, damage = 7, push = 16, look = "clap" })
			ready()
		end)
	end
	ready()
end

-- Visits every marked enemy under the open sky, then judges them all at once.
Lightning["Judge of Thunder"] = function(c)
	local accused = {}
	local function exposed(target: Model): boolean
		return World.ray(c:at(target) + UP * 3, UP * 70) == nil
	end
	for _, target in markedBodies(c, c.root.Position, 70) do
		if exposed(target) and #accused < 8 then
			table.insert(accused, target)
		end
	end
	if #accused == 0 then
		local target = c:target(60)
		if target and exposed(target) then
			accused = { target }
		end
	end
	for _, target in accused do
		c:tell("visit", { target = target, time = 0.12 * #accused + 0.5 })
		c:wait(0.12)
	end
	c:wait(0.35)
	for _, target in accused do
		if World.living(target) then
			local damage = 16 + 4 * math.min(#accused, 5) + 2 * c:layers(target, "Lightning")
			c:tell("sentence", { target = target })
			c:hit(target, damage, { push = 12, look = "" }, c:at(target) + UP * 20)
		end
	end
	c:tell("thunder", { at = c.root.Position })
end

return Lightning

--!strict
-- What each Wind ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Height is the rule: a body off the ground is thrown much further (`blow`) and hurt more, and your own wind is stronger
-- while you are in the air. Wind never roots or stuns.
local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Wind: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local function aloft(target: Model): boolean
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	local root = target.PrimaryPart
	return humanoid ~= nil
		and root ~= nil
		and not root.Anchored
		and humanoid.FloorMaterial == Enum.Material.Air
		and humanoid:GetState() ~= Enum.HumanoidStateType.Swimming
end

local function flatWay(from: Vector3, to: Vector3): Vector3
	local move = (to - from) * FLAT
	return if move.Magnitude > 0.1 then move.Unit else Vector3.zero
end

-- Every throw goes through here: further when the target or the caster is off the ground.
local function blow(c: Cast, target: Model, velocity: Vector3, time: number?)
	local more = (if aloft(target) then 1.6 else 1) * (if c:grounded() then 1 else 1.2)
	c:push(target, velocity * more, time)
end

Cast.rules.Wind = function(c: Cast, target, damage)
	if not c:grounded() then
		damage *= 1.25
		c.mem.steps = 2 -- a hit from the air gives Treading Air its jumps back
	end
	return if aloft(target) then damage * 1.25 else damage
end

-- Wind takes along what floats: Seed Clocks in the way fly off as seeds.
local function sweep(c: Cast, from: Vector3, dir: Vector3, range: number)
	for _, thing in c:find("seed", from, range, true) do
		if flatWay(from, thing.at):Dot(dir) > 0.4 then
			c:stop(thing, "swept")
			c:shot({
				from = thing.at,
				dir = dir,
				speed = 60,
				range = 40,
				radius = 1.6,
				damage = 9,
				look = "seed",
				onHit = function(target)
					blow(c, target, dir * 20 + UP * 28)
				end,
			})
		end
	end
end

-- A place that drifts: the server moves it, the client moves its picture along the same line.
local function drift(c: Cast, spec: Cast.ZoneSpec, to: Vector3, look: string): Cast.Thing
	spec.look = ""
	local from = spec.at :: Vector3
	local zone = c:zone(spec)
	c:tell(look, { base = "zone", thing = zone.id, at = from, to = to, radius = spec.radius, time = spec.time })
	task.spawn(function()
		while zone.alive do
			local k = math.clamp((os.clock() - zone.born) / spec.time, 0, 1)
			zone.at = c:floor(from:Lerp(to, k))
			task.wait(0.1)
		end
	end)
	return zone
end

-- Holds the falling speed of a body down (or lifts it, when `speed` is positive). `set(nil)` lets go for now, `drop()` for good.
local function floating(root: BasePart): ((speed: number?) -> (), () -> ())
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local force = Instance.new("LinearVelocity")
	force.Attachment0 = attachment
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	force.LineDirection = UP
	force.MaxForce = math.huge
	force.Enabled = false
	force.Parent = root
	return function(speed)
		force.LineVelocity = speed or 0
		force.Enabled = speed ~= nil
	end, function()
		force:Destroy()
		attachment:Destroy()
	end
end

-- The cut has already happened; the body just has not noticed.
Wind["Late Cut"] = function(c)
	local from = c.root.Position + UP * 0.6
	local to = from + c:dir() * 42
	c:tell("cut", { from = from, to = to, time = 0.8 })
	sweep(c, from, c:flat(), 42)
	local cut = c:line({ from = from, to = to, width = 4 })
	for _, target in cut do
		c:tell("thread", { target = target, from = from, time = 0.8 })
	end
	c:wait(0.8)
	for _, target in cut do
		if World.living(target) then
			c:hit(target, if aloft(target) then 26 else 19, { look = "part", layers = 2 }, from, true)
		end
	end
end

-- Air holds if you kick it hard enough. Two more steps while you stay up.
Wind["Treading Air"] = function(c)
	c.mem.steps = 2
	local function step(again: Cast)
		local way = again:dir()
		local flat = Vector3.new(way.X, 0, way.Z)
		again:tell("drum", { at = again.root.Position - UP * 2.8, radius = 6 })
		again:burst({
			at = again.root.Position - UP * 2,
			radius = 6,
			damage = 7,
			look = "",
			each = function(target)
				blow(again, target, flatWay(again.root.Position, again:at(target)) * 26 + UP * 14)
			end,
		})
		again:push(again.caster, flat * 46 + UP * math.clamp(34 + way.Y * 26, 24, 56), 0.2)
		c:wait(0.25)
		c:recast(2.5, function(next_)
			if c.mem.steps > 0 and not next_:grounded() then
				c.mem.steps -= 1
				step(next_)
			end
		end)
	end
	step(c)
end

-- A long fall that takes its time. Heat from below lifts it, a hit folds it.
Wind["Feather Robe"] = function(c)
	c:push(c.caster, UP * 52 + c:flat() * 18, 0.28)
	c:wait(0.3)
	local set, drop = floating(c.root)
	local on = true
	local buff = c:buff({
		time = 5,
		speed = 1.45,
		look = "robe",
		onHurt = function()
			on = false
		end,
	})
	c:recast(5, function()
		on = false
	end)
	while on and buff.alive and c:alive() and not c:grounded() do
		local warm = false
		for _, tag in { "fuel", "cloud" } do
			for _, thing in c:find(tag, c.root.Position, 30) do
				warm = warm or ((thing.at - c.root.Position) * FLAT).Magnitude < thing.radius + 3
			end
		end
		set(if warm then 16 else -6)
		task.wait(0.1)
	end
	drop()
	buff.stop()
end

-- What comes from in front is led round your face and sent home.
Wind["Return Post"] = function(c)
	c:zone({
		host = c.caster,
		radius = 8,
		time = 0.5,
		every = 0.1,
		look = "",
		onShot = function(shot: Cast.Shot)
			local sender = shot.caster
			local ahead = flatWay(c.root.Position, shot.at):Dot(c:flat()) > 0
			if ahead and World.hostile(c.caster, sender) then
				c:tell("loop", { at = shot.at, target = sender })
				local back = c:at(sender) - shot.at
				if back.Magnitude > 1 then
					c:turn(shot, back.Unit * shot.velocity.Magnitude * 1.25, c.caster)
				end
			end
		end,
	})
	c:guard({ time = 0.5, melee = false, ranged = true, front = true, reflect = true, look = "brush" })
end

-- Walks slowly ahead and puts on whatever it passes: fire, water, poison.
Wind["Dust Dancer"] = function(c)
	local at = c:spot(45)
	local worn: string? = nil
	local dancer: Cast.Thing
	dancer = drift(c, {
		at = at,
		radius = 6,
		time = 6,
		every = 0.4,
		damage = 4,
		height = 16,
		onTick = function(target: Model, zone: Cast.Thing)
			local inward = flatWay(c:at(target), zone.at)
			local side = inward:Cross(UP)
			blow(c, target, inward * 14 + side * 20 + UP * 24, 0.25)
			if worn then
				c:add(target, 1, worn)
			end
		end,
		onBeat = function(zone)
			if worn then
				return
			end
			for _, thing in c:find(nil, zone.at, 9) do
				if thing.kind ~= "Wind" and not thing.model then
					worn = thing.kind
					c:tell("wear", { host = zone.id, at = zone.at, worn = worn, time = dancer.ends - os.clock() })
					break
				end
			end
		end,
	}, at + c:flat() * 24, "dancer")
end

-- A second of warning, then everything in front leaves, and you a little too.
Wind["Knotted Bag"] = function(c)
	c:tell("bag", { time = 0.55, dir = c:flat() })
	c:wait(0.55)
	local dir = c:flat()
	c:tell("rush", { at = c:front(3), dir = dir, radius = 34, angle = 80 })
	sweep(c, c.root.Position, dir, 34)
	c:cone({
		range = 34,
		angle = 80,
		damage = 18,
		layers = 2,
		look = "",
		each = function(target)
			local way = flatWay(c.root.Position, c:at(target))
			blow(c, target, way * 72 + UP * 34, 0.34)
		end,
	})
	c:push(c.caster, -dir * 34 + UP * 10, 0.16)
end

-- A pinch of emptiness. The first body or shot to touch it lets everything fall in.
Wind["Held Nothing"] = function(c)
	local at = c:spot(45)
	local function snap()
		c:tell("fallin", { at = at + UP * 3, radius = 12 })
		for _, target in c:enemies(at, 12) do
			c:pull(target, at + UP * 2, 80, 0.22)
		end
		c:wait(0.26)
		c:burst({
			at = at,
			radius = 8,
			damage = 18,
			layers = 2,
			look = "pop",
			each = function(target)
				blow(c, target, UP * 46, 0.2)
			end,
		})
	end
	local trap = c:trap({ at = at, radius = 4.5, time = 15, look = "nothing", onTrigger = snap })
	trap.onShot = function(_, thing)
		c:stop(thing, "go")
		snap()
	end
end

-- Three in a row: one trips, one cuts, one brings salve. On a friend only the third has work to do.
Wind["Sickle Weasels"] = function(c)
	local friend = c:friend(50)
	local foe = c:target(50)
	local helps = friend ~= c.caster and (not foe or (c:at(friend) - c.aim).Magnitude < (c:at(foe) - c.aim).Magnitude)
	local from = c.root.Position + c:flat() * 2 - UP * 1.6
	if helps or not foe then
		local who = if helps then friend else c.caster
		c:tell("visit", { from = from, target = who })
		c:wait(math.clamp((c:at(who) - from).Magnitude / 60, 0.1, 0.8) + 0.3)
		c:heal(who, 16, "salve")
		c:guard({
			target = who,
			time = 6,
			once = true,
			look = "numb",
			onBlock = function(_, damage)
				task.delay(3, function()
					local humanoid = World.living(who)
					if humanoid then
						humanoid.Health = math.max(1, humanoid.Health - damage * 0.8)
					end
				end)
			end,
		})
		return
	end
	local dir = flatWay(from, c:at(foe))
	for i = 1, 3 do
		c:shot({
			from = from,
			dir = dir,
			speed = 62,
			range = 50,
			radius = 2,
			size = i,
			damage = if i == 1 then 5 elseif i == 2 then 13 else 1,
			layers = if i == 3 then 0 else 1,
			look = "weasel",
			onHit = function(target)
				if i == 1 then
					blow(c, target, dir * 10 + UP * 30)
				elseif i == 2 then
					c:tell("slice", { target = target, from = from })
				end
			end,
			onEnd = function()
				if i == 3 then
					c:heal(c.caster, 6, "salve")
				end
			end,
		})
		c:wait(0.17)
	end
end

-- A road with the wind at its back. It carries whoever goes the right way.
Wind["West Road"] = function(c)
	local dir = c:flat()
	local a = c:floor(c.root.Position + dir)
	local b = c:floor(a + dir * 38)
	local jumpers: { [Model]: number } = {}
	c:zone({
		at = a,
		to = b,
		radius = 5,
		time = 6,
		every = 0.25,
		look = "road",
		onAlly = function(friend: Model)
			c:slow(friend, 1.5, 0.5)
			if os.clock() > (jumpers[friend] or 0) then
				jumpers[friend] = os.clock() + 1
				c:buff({ target = friend, time = 1.2, jump = 1.8, look = "" })
			end
		end,
		onTick = function(target: Model)
			local root = target.PrimaryPart
			local along = if root then root.AssemblyLinearVelocity:Dot(dir) else 0
			c:slow(target, if along > 4 then 1.3 elseif along < -2 then 0.6 else 1, 0.5)
		end,
		onShot = function(shot: Cast.Shot)
			if shot.velocity.Unit:Dot(dir) < -0.3 and World.hostile(c.caster, shot.caster) then
				c:turn(shot, shot.velocity * 0.45)
			elseif shot.caster == c.caster then
				c:turn(shot, shot.velocity * 1.4)
			end
		end,
	})
end

-- Weapons go through leaves. Fire and spells do not.
Wind["Body of Leaves"] = function(c)
	local time = 4
	local set, drop = floating(c.root)
	c:guard({ time = time, melee = true, ranged = false, look = "" })
	c:buff({ time = time, speed = 0.9, look = "leaves" })
	local ends = os.clock() + time
	while os.clock() < ends and c:alive() do
		c:silence(c.caster, 0.3)
		set(if not c:grounded() and c.root.AssemblyLinearVelocity.Y < -2 then -7 else nil)
		task.wait(0.15)
	end
	drop()
	c:tell("gather", { target = c.caster })
end

-- One swing of a fan taller than you. It hardly hurts, unless there is a wall behind.
Wind["Banana Leaf Fan"] = function(c)
	local dir = c:flat()
	c:tell("fold", { at = c:front(2), dir = dir, radius = 20 })
	sweep(c, c.root.Position, dir, 20)
	c:cone({
		range = 20,
		angle = 140,
		damage = 11,
		look = "",
		each = function(target)
			local way = flatWay(c.root.Position, c:at(target))
			blow(c, target, way * 78 + UP * 22, 0.3)
			c:every(0.05, 12, function()
				if World.ray(c:at(target), way * 4) then
					c:hit(target, 16, { look = "slam", layers = 0 }, c:at(target) + way * 3)
					return false
				end
				return nil
			end)
		end,
	})
end

-- The higher the start, the harder the heel.
Wind["Falling Kite Heel"] = function(c)
	if c:grounded() then
		c:push(c.caster, UP * 44 + c:flat() * 12, 0.16)
		c:wait(0.26)
	end
	local height = math.max(0, c.root.Position.Y - c:floor(c.root.Position).Y - 3)
	local spot = c:floor(c.root.Position + c:flat() * math.clamp(height * 0.9, 5, 24)) + UP * 3
	local move = spot - c.root.Position
	c:dash({ dir = move, distance = move.Magnitude, time = math.clamp(move.Magnitude / 110, 0.1, 0.35), look = "dive" })
	local size = math.clamp(height / 30, 0, 1)
	c:burst({
		at = c.root.Position - UP * 2.5,
		radius = 7 + 6 * size,
		damage = 14 + 24 * size,
		look = "heel",
		each = function(target)
			blow(c, target, flatWay(c.root.Position, c:at(target)) * 14 + UP * (32 + 14 * size))
		end,
	})
end

-- For four seconds nothing around you leaves the ground. What was up comes down.
Wind["Heavy Sky"] = function(c)
	local dropped: { [Model]: number } = {}
	c:buff({ time = 4, jump = 0.05, look = "" })
	c:zone({
		host = c.caster,
		radius = 17,
		time = 4,
		every = 0.12,
		height = 40,
		look = "press",
		onTick = function(target: Model)
			if aloft(target) then
				c:push(target, UP * -75, 0.14)
				if os.clock() > (dropped[target] or 0) then
					dropped[target] = os.clock() + 1.2
					c:hit(target, 18, { look = "dropped" })
				end
			else
				c:slow(target, 0.8, 0.3)
			end
		end,
		onShot = function(shot: Cast.Shot)
			if World.hostile(c.caster, shot.caster) then
				c:turn(shot, shot.velocity * 0.4 - UP * 60)
			end
		end,
	})
end

-- Air piles up before your shoulder as long as you can pay for it.
Wind["Leaning Wall"] = function(c)
	local guard = c:guard({ time = 5.2, melee = false, ranged = true, front = true, look = "lean" })
	c:zone({
		host = c.caster,
		radius = 9,
		time = 5.2,
		every = 0.2,
		look = "",
		onShot = function(shot: Cast.Shot)
			local ahead = flatWay(c.root.Position, shot.at):Dot(c:flat()) > 0.2
			if guard.alive and ahead and World.hostile(c.caster, shot.caster) then
				c:turn(shot, shot.velocity * 0.25 - UP * 34)
			end
		end,
	})
	local beats = 0
	while c.held and c:alive() and guard.alive do
		beats += 1
		c:mana(-1.2)
		sweep(c, c.root.Position, c:flat(), 14)
		c:cone({
			range = 14,
			angle = 80,
			damage = if beats % 3 == 1 then 3 else nil,
			layers = if beats % 3 == 1 then 1 else 0,
			look = "",
			each = function(target)
				blow(c, target, c:flat() * 20, 0.16)
			end,
		})
		task.wait(0.15)
	end
	guard.stop()
	c:tell("shove", { at = c:front(3), dir = c:flat(), radius = 16 })
	c:cone({
		range = 16,
		angle = 90,
		damage = 12,
		look = "",
		each = function(target)
			blow(c, target, flatWay(c.root.Position, c:at(target)) * 60 + UP * 18, 0.22)
		end,
	})
end

-- One breath for the body, and more for whoever keeps moving.
Wind["Second Wind"] = function(c)
	local friend = c:friend(50)
	c:tell("breath", { from = c.root.Position + UP * 1.4, target = friend })
	c:heal(friend, 10, "")
	c:buff({
		target = friend,
		time = 5,
		speed = 1.2,
		jump = 1.25,
		look = "breeze",
		onTick = function()
			local root = friend.PrimaryPart
			if root and (root.AssemblyLinearVelocity * FLAT).Magnitude > 6 then
				c:heal(friend, 2.5, "petal")
			end
		end,
	})
	c.mem.steps = 2
end

-- Five floating heads. Your own wind sends them on.
Wind["Seed Clocks"] = function(c)
	local middle = c:spot(30)
	for i = 1, 5 do
		local turn = i / 5 * math.pi * 2
		local far = if i % 2 == 0 then 4.5 else 7
		local at = c:floor(middle + Vector3.new(math.cos(turn) * far, 0, math.sin(turn) * far)) + UP * 3.4
		local function pop()
			c:burst({
				at = at,
				radius = 4.5,
				damage = 11,
				look = "scatter",
				each = function(target)
					blow(c, target, flatWay(at, c:at(target)) * 16 + UP * 34)
				end,
			})
		end
		local trap =
			c:trap({ at = at, radius = 3, arm = 0.5, time = 10, tag = "seed", look = "clock", onTrigger = pop })
		trap.onShot = function(_, thing)
			c:stop(thing, "swept")
			c:tell("scatter", { at = at, radius = 4 })
		end
		c:wait(0.05)
	end
end

-- Two seconds of leaning toward you, then up.
Wind["Windmill Arms"] = function(c)
	c:buff({ time = 2, armour = 0.6, look = "mill" })
	for i = 1, 20 do
		for _, target in c:enemies(c.root.Position, 20) do
			local way = flatWay(c:at(target), c.root.Position)
			local gap = ((c:at(target) - c.root.Position) * FLAT).Magnitude
			if gap > 5 then
				blow(c, target, way * 24 + way:Cross(UP) * 9, 0.12)
			end
			if i % 6 == 0 then
				c:hit(target, 3, { look = "" })
			end
		end
		c:wait(0.095)
	end
	c:burst({
		at = c.root.Position,
		radius = 10,
		damage = 17,
		look = "hurl",
		each = function(target)
			blow(c, target, flatWay(c.root.Position, c:at(target)) * 12 + UP * 62, 0.22)
		end,
	})
end

-- Sees from above, and once it will carry you.
Wind["Paper Kite"] = function(c)
	local kite: Cast.Thing
	kite = c:minion({
		at = c:front(12),
		time = 12,
		health = 10,
		speed = 16,
		fly = 9,
		size = 3,
		look = "kite",
		act = function(minion: Cast.Thing)
			minion.data.goal = c.root.Position + c.root.CFrame.LookVector * 14 -- ahead of you, where you can see it
			for _, target in c:enemies(minion.at - UP * 9, 45) do
				c:reveal(target)
				c:tell("seen", { target = target, from = minion.at, time = 1.1 })
			end
		end,
	})
	c:recast(12, function(again)
		if kite.alive then
			local move = kite.at + UP * 3 - again.root.Position
			again:dash({ dir = move, distance = move.Magnitude, time = 0.35, look = "ride" })
			again:push(again.caster, again:flat() * 24 + UP * 20, 0.2)
			c:stop(kite, "go")
		end
	end)
end

-- The harder they strike, the further you fly.
Wind["Willow Answer"] = function(c)
	local touched = false
	c:guard({
		time = 0.45,
		melee = true,
		ranged = false,
		once = true,
		look = "sway",
		onBlock = function(attacker)
			touched = true
			local away = if attacker then flatWay(c:at(attacker), c.root.Position) else -c:flat()
			c:tell("tossed", { at = c.root.Position, dir = away })
			c:push(c.caster, away * 40 + UP * 62, 0.24)
			local buff
			buff = c:buff({
				time = 4,
				power = 2,
				look = "lightfoot",
				onHit = function()
					buff.stop()
				end,
			})
		end,
	})
	c:wait(0.46)
	if not touched then
		c:cooldown(4)
	end
end

-- The shadow comes first. Then the wing.
Wind["Wing of the Roc"] = function(c)
	local at = c:spot(60)
	local dir = -c:flat():Cross(UP)
	local radius = 19
	c:tell("shadow", { at = at, dir = dir, radius = radius, time = 1 })
	c:wait(1)
	c:tell("wing", { at = at, dir = dir, radius = radius })
	c:wait(0.12)
	sweep(c, at - dir * radius, dir, radius * 2)
	for _, target in c:enemies(at, radius) do
		local here = c:at(target)
		local covered = World.ray(here, -dir * 14) or World.ray(here, UP * 16)
		if not covered then
			c:hit(target, if aloft(target) then 44 else 31, { layers = 2 }, at - dir * 30)
			blow(c, target, dir * 74 + UP * 40, 0.36)
		end
	end
end

return Wind

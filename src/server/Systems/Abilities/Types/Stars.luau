--!strict
-- What each Stars ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- A hung star is a small zone with the tag "star", always made as "Pin a Star". Other abilities join, ride or spend them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mana = require(ReplicatedStorage.Shared.Mana)
local Cast = require(script.Parent.Parent.Cast)

type Cast = Cast.Cast
type Thing = Cast.Thing
type Buff = Cast.Buff

local Stars: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local STARS = 5 -- hung at once
local STAY = 10 -- seconds
local STEPS = 7
local OMENS = { "still", "jump", "cast" }

local function mine(c: Cast, at: Vector3?, radius: number?): { Thing }
	return c:find("star", at, radius, true)
end

local function isNight(c: Cast, at: Vector3): boolean
	local night = c.mem.night
	return night ~= nil and night.ends > os.clock() and (at - night.at).Magnitude <= night.radius + 4
end

local function counted(c: Cast)
	local n = #mine(c)
	c:like("Pin a Star"):count(if n > 0 then tostring(n) else nil)
end

-- Hangs a star in the air, or on a body. It stings whoever touches it; arrows of Three Star Belt grow in it.
local function hang(c: Cast, at: Vector3, host: Model?): Thing
	local list = mine(c)
	if #list >= STARS then
		c:stop(list[1])
	end
	local floor = c:floor(at)
	local spot = Vector3.new(at.X, math.max(at.Y, floor.Y + 3), at.Z)
	local pin = c:like("Pin a Star")
	local star = pin:zone({
		at = spot,
		host = host,
		radius = 2.4,
		height = 5,
		time = if isNight(c, spot) then STAY * 2 else STAY,
		every = 0.2,
		tag = "star",
		look = "star",
		onEnter = function(target: Model)
			if target ~= host then
				pin:hit(target, 5, { look = "sting" }, spot)
			end
		end,
		onShot = function(shot: Cast.Shot)
			if shot.caster == c.caster and shot.cast.name == "Three Star Belt" and shot.damage < 60 then
				shot.damage *= 1.3
				shot.cast:tell("grown", { shot = shot.id, at = shot.at, dir = shot.velocity.Unit })
			end
		end,
		onEnd = function()
			task.defer(counted, c)
		end,
	})
	counted(c)
	return star
end

-- Enemies near a point, the one with the most Omen first: falling stars lean to it.
local function fated(c: Cast, at: Vector3, radius: number): { Model }
	local list = c:enemies(at, radius)
	local worth: { [Model]: number } = {}
	for _, target in list do
		worth[target] = c:layers(target) * 100 - (c:at(target) - at).Magnitude
	end
	table.sort(list, function(a, b)
		return worth[a] > worth[b]
	end)
	return list
end

-- The answer from above: one star comes down on a place (or leans after a body) and bursts.
local function fall(c: Cast, at: Vector3, damage: number, radius: number, size: number, home: Model?)
	local pin = c:like("Pin a Star")
	pin.power = c.power
	local from = at + Vector3.new(-7, 34, 5)
	pin:shot({
		from = from,
		dir = at - from,
		speed = 85,
		range = 44,
		radius = 0.8,
		size = size,
		home = home or false,
		turn = 7,
		look = "fall",
		onEnd = function(place: Vector3)
			pin:burst({
				at = place,
				radius = radius,
				damage = damage,
				push = 18 + 10 * size,
				lift = 10 * size,
				look = "landed",
			})
		end,
	})
end

-- 1 A star flies out and stays where it stops: in mid air, on a wall, or on the body it hit.
Stars["Pin a Star"] = function(c)
	local from = c.root.Position + UP * 1.5 + c:dir() * 2
	c:shot({
		from = from,
		speed = 100,
		range = math.clamp((c.aim - from).Magnitude, 8, 42),
		damage = 9,
		radius = 1.4,
		look = "pin",
		onEnd = function(at: Vector3, _, target: Model?)
			hang(c, at, target)
		end,
	})
end

-- 2 A close swipe, then every hung star is joined into one cutting line.
Stars["Join the Lines"] = function(c)
	c:cone({ range = 9, angle = 140, damage = 11, push = 14, look = "swipe" })
	local left = mine(c)
	if #left == 0 then
		return
	end
	local points = { c.root.Position + UP * 0.5 + c:flat() * 2 }
	while #left > 0 do
		local last, best, gap = points[#points], 1, math.huge
		for i, star in left do
			local d = (star.at - last).Magnitude
			if d < gap then
				best, gap = i, d
			end
		end
		table.insert(points, (table.remove(left, best) :: Thing).at)
	end
	if #points > 3 then
		table.insert(points, points[2]) -- the shape closes
	end
	c:tell("guide", { points = points, at = points[2], time = 0.35 })
	c:wait(0.35)
	c:tell("web", { points = points, at = points[2], time = 1 })
	c:every(0.25, 4, function()
		local cut: { [Model]: Vector3 } = {}
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			for _, target in c:enemies((a + b) / 2, (b - a).Magnitude / 2 + 3) do
				local p = c:at(target)
				local way = b - a
				local k = math.clamp((p - a):Dot(way) / math.max(way:Dot(way), 0.01), 0, 1)
				local near = a + way * k
				if ((p - near) * FLAT).Magnitude <= 3 and math.abs(p.Y - near.Y) < 6 then
					cut[target] = near
				end
			end
		end
		for target, near in cut do
			c:hit(target, 5, { layers = 0, look = "cut" }, near, true)
		end
		return nil
	end)
	c:burst({
		at = points[#points],
		radius = 3,
		look = "sealed",
		each = function(target: Model)
			c:add(target, 1)
		end,
	})
end

-- 3 The number is shown before the stars fly. A low roll helps the next one.
Stars["Loaded Die"] = function(c)
	local roll = math.clamp(math.random(1, 6) + (c.mem.luck or 0), 1, 6)
	c.mem.luck = if roll <= 2 then 3 elseif roll == 3 then 1 else 0
	local at = c:floor(c:front(7)) + UP * 1.4
	c:tell("die", { at = at, number = roll, time = 1.3, dir = c:flat() })
	c:wait(0.7)
	local seek = fated(c, c:spot(30), 16)
	c:volley(roll, 16, 0.06, {
		from = at + UP * 1.2,
		dir = c:flat() + UP * 0.35,
		speed = 62,
		range = 60,
		damage = 6,
		radius = 1,
		turn = 4,
		look = "dot",
	}, function(i, spec)
		if #seek > 0 then
			spec.home = seek[(i - 1) % #seek + 1]
		end
	end)
end

-- 4 Speed, a shield or mana for a friend. The next press takes the next card instead.
Stars["Three Cards"] = function(c)
	local friend = c:friend(45)
	local stop: (() -> ())? = nil
	local function deal(card: number, last: boolean)
		if stop then
			stop()
		end
		c:tell("cards", { target = friend, card = card, time = 6 })
		if card == 1 then
			stop = c:buff({ target = friend, time = 6, speed = 1.35, look = "" }).stop
		elseif card == 2 then
			stop = c:guard({ target = friend, time = 6, pool = 45, look = "shield" }).stop
		else
			stop = c:buff({
				target = friend,
				time = 6,
				every = 0.5,
				look = "",
				onTick = function()
					c:mana(3, friend)
				end,
			}).stop
		end
		if not last then
			c:recast(2, function()
				deal(card % 3 + 1, (c.mem.dealt or 0) >= 2)
				c.mem.dealt = (c.mem.dealt or 0) + 1
			end)
		end
	end
	c.mem.dealt = 1
	deal(math.random(3), false)
end

-- 5 The caster runs over first, then the bridge is solid for everyone. Its middle can be knocked out.
Stars["Magpie Bridge"] = function(c)
	local friend = c:friend(45)
	local from = c:floor(c.root.Position)
	local to = if friend ~= c.caster then c:floor(c:at(friend)) else c:floor(c:spot(34))
	local way = (to - from) * FLAT
	if way.Magnitude < 8 then
		to = c:floor(from + c:flat() * 24)
		way = (to - from) * FLAT
	end
	local length = math.min(way.Magnitude, 46)
	local dir = way.Unit
	to = from + dir * length + UP * (to.Y - from.Y)
	c:tell("bridge", { from = from, to = to, at = from, time = 4.6 })
	c:dash({ dir = dir, distance = math.max(length - 4, 6), time = 0.3 + length / 90, up = 22, look = "run" })
	local parts: { Thing } = {}
	local count = math.max(3, math.round(length / 6))
	for i = 1, count do
		local k = (i - 0.5) / count
		local high = 3.4 * math.sin(k * math.pi) + 0.2
		local part = c:wall({
			at = from:Lerp(to, k) + UP * (high - 0.6),
			dir = dir:Cross(UP),
			length = length / count + 0.4,
			height = 0.6,
			thick = 5,
			time = 4,
			health = 30,
			tag = "bridge",
			look = "",
			onBreak = function()
				c:tell("broken", { at = (from + to) / 2 + UP * 3 })
				for _, other in parts do
					c:stop(other)
				end
			end,
		})
		table.insert(parts, part)
	end
	c:zone({
		at = from,
		to = to,
		radius = 4,
		height = 14,
		time = 4,
		every = 0.4,
		look = "",
		onAlly = function(ally: Model)
			c:buff({ target = ally, time = 0.7, speed = 1.4, look = "" })
		end,
	})
end

-- 6 Two enemies on one string, or one enemy on a star. The knot in the middle can be cut.
Stars["Red Thread"] = function(c)
	local first = c:target(36)
	if not first then
		c:tell("miss", { at = c:front(8) })
		return
	end
	local second: Model? = nil
	for _, other in c:enemies(c:at(first), 22) do
		if other ~= first then
			second = other
			break
		end
	end
	local place = c:at(first)
	local star: Thing? = nil
	if not second then
		star = mine(c, place, 18)[1] or hang(c, place + c:flat():Cross(UP) * 6 + UP * 2)
	end
	local function other(): Vector3
		return if second then c:at(second) else (star :: Thing).at
	end
	c:hit(first, 9)
	if second then
		c:hit(second, 9)
	end
	local rest = math.max(6, ((other() - place) * FLAT).Magnitude * 0.75)
	local hurt = 0
	local link = c:link({
		a = first,
		b = (second or star) :: any,
		time = 4,
		length = 70,
		every = 0.12,
		look = "thread",
		onTick = function()
			local a, b = c:at(first), other()
			if ((a - b) * FLAT).Magnitude <= rest then
				return
			end
			local tug = os.clock() - hurt > 0.6
			if tug then
				hurt = os.clock()
			end
			for i, target in { first, second :: Model } do
				c:pull(target, if i == 1 then b else a, 26, 0.12)
				c:slow(target, 0.5, 0.5)
				if tug then
					c:hit(target, 3, { layers = 0, look = "tug" })
				end
			end
		end,
	})
	c:minion({
		at = (place + other()) / 2,
		time = 4,
		health = 1,
		size = 1.6,
		fly = 1.2,
		speed = 60,
		goal = "stay",
		look = "knot",
		tag = "knot",
		every = 0.1,
		act = function(minion: Thing)
			minion.data.goal = (c:at(first) + other()) / 2
			if not link.alive then
				c:stop(minion)
			end
		end,
		onEnd = function()
			c:stop(link, "break")
		end,
	})
end

-- 7 The hunter runs in bursts, faster the longer it takes, and the wolf bites when it gets there.
Stars["Running Wolf"] = function(c)
	local prey = c:target(55) or c:enemies(c.root.Position, 55)[1]
	if not prey then
		c:tell("miss", { at = c:front(8) })
		return
	end
	local stop = os.clock() + 5
	c:tell("sun", { target = prey, time = 5 })
	local run = c:buff({ time = 5, speed = 1.35, look = "wolf" })
	local bursts = 0
	while os.clock() < stop and c:alive() and prey.Parent and c:at(prey) ~= Vector3.zero do
		local move = (c:at(prey) - c.root.Position) * FLAT
		if move.Magnitude < 7 then
			c:tell("bite", { target = prey, at = c:at(prey), from = c.root.Position })
			c:hit(prey, 28 + 2 * bursts, { push = 24, lift = 14, layers = 2 })
			break
		end
		c:face(c:at(prey))
		c:dash({
			dir = move,
			distance = math.min(14 + 3 * bursts, move.Magnitude - 4),
			time = 0.2,
			look = "burst",
		})
		bursts += 1
		c:wait(math.max(0.5 - bursts * 0.08, 0.15))
	end
	run.stop()
	c:tell("caught", { target = prey })
end

-- 8 A charged arrow. Each hung star it passes makes it stronger (see `hang`).
Stars["Three Star Belt"] = function(c)
	c:shot({
		from = c.root.Position + UP * 1.3 + c:dir() * 2.5,
		speed = 120 + 70 * c.charge,
		range = 60 + 70 * c.charge,
		damage = 12 + 18 * c.charge,
		radius = 1.4,
		through = if c.charge > 0.8 then 2 else 0,
		size = 0.7 + 0.6 * c.charge,
		push = 12 + 24 * c.charge,
		look = "arrow",
	})
end

-- 9 Blocks from the front. Every blocked blow is a star in the shield; lowering it throws them all.
Stars["Sky Shield"] = function(c)
	local caught = 0
	local from: Model? = nil
	local guard = c:guard({
		time = 4,
		front = true,
		look = "shield",
		onBlock = function(attacker: Model?)
			caught = math.min(caught + 1, 8)
			from = attacker or from
			c:count(tostring(caught))
			c:tell("painted", { number = caught, target = c.caster })
		end,
		onEnd = function()
			c:count(nil)
			if caught == 0 or not c:alive() then
				return
			end
			local seek = fated(c, c.root.Position + c:flat() * 14, 24)
			c:volley(caught, 14, 0.05, {
				from = c.root.Position + UP + c:flat() * 3,
				dir = c:flat() + UP * 0.2,
				speed = 75,
				range = 70,
				damage = 9,
				radius = 1.2,
				turn = 5,
				look = "dot",
			}, function(i, spec)
				spec.home = seek[(i - 1) % math.max(#seek, 1) + 1] or from
			end)
		end,
	})
	c:recast(4, function()
		guard.stop()
	end)
end

-- 10 Nothing moves the pole star, until it moves itself.
Stars["Fixed Star"] = function(c)
	local place = c.root.Position
	local own = c:buff({
		time = 6,
		armour = 0.55,
		look = "pole",
		every = 0.2,
		onTick = function()
			c:brace(c.caster, 0.3)
		end,
	})
	c:zone({
		host = c.caster,
		radius = 12,
		time = 6,
		every = 0.5,
		look = "wheel",
		onAlly = function(ally: Model)
			if ally ~= c.caster then
				c:buff({ target = ally, time = 0.8, armour = 0.8, look = "" })
			end
		end,
		onTick = function(target: Model)
			c:slow(target, 0.8, 0.6)
		end,
		onBeat = function(zone: Thing)
			if not own.alive or (c.root.Position - place).Magnitude > 4 then
				own.stop()
				c:stop(zone)
			end
		end,
	})
end

-- 11 Name a side with the way you walk (standing: the side you aim at). Blows from there miss.
Stars["Told You So"] = function(c)
	local humanoid = c.caster:FindFirstChildOfClass("Humanoid")
	local walk = if humanoid then humanoid.MoveDirection else Vector3.zero
	local side = if walk.Magnitude > 0.3 then (walk * FLAT).Unit else c:flat()
	c:tell("arrow", { target = c.caster, dir = side, time = 2 })
	c:guard({
		time = 2,
		look = "",
		onBlock = function(attacker: Model?, damage: number)
			if not attacker then
				return
			end
			local move = (c:at(attacker) - c.root.Position) * FLAT
			if move.Magnitude < 0.5 or move.Unit:Dot(side) > 0.6 then
				c:tell("missed", { target = attacker, dir = side, at = c.root.Position })
				hang(c, c:at(attacker), attacker)
				c:add(attacker, 1)
			else
				-- Another side: the blow lands after all.
				Cast.new(attacker, c.name, c.root.Position):hit(c.caster, damage, { pierce = true, layers = 0 })
			end
		end,
	})
end

-- 12 A heavy star over one head. The circle it shows is the way out.
Stars["Hanging Star"] = function(c)
	local target = c:target(45)
	if not target then
		c:tell("miss", { at = c:front(8) })
		return
	end
	local turn = math.random() * math.pi * 2
	local safe = c:floor(c:at(target) + Vector3.new(math.cos(turn), 0, math.sin(turn)) * 17)
	c:add(target, 1)
	c:tell("weight", { target = target, time = 4 })
	c:tell("refuge", { at = safe, radius = 5, time = 4, target = target })
	c:every(0.1, 41, function(i)
		if not target.Parent or ((c:at(target) - safe) * FLAT).Magnitude < 5 then
			c:tell("harmless", { at = safe, target = target })
			return false
		end
		if i == 40 then
			local at = c:floor(c:at(target))
			c:burst({ at = at, radius = 6, damage = 36, push = 26, lift = 26, layers = 2, look = "crash" })
			return false
		end
		return nil
	end)
end

-- 13 Twelve slices, one lit at a time. The client draws the same turn from the same start.
Stars["Turning Sky"] = function(c)
	local at = c:floor(c.root.Position + c:flat() * math.min((c:spot(24) - c.root.Position).Magnitude, 24))
	local start = math.random(0, 11)
	local born = os.clock()
	local function lit(model: Model): boolean
		local move = (c:at(model) - at) * FLAT
		if move.Magnitude < 3 then
			return true
		end
		local slice = (start + math.floor(os.clock() - born)) % 12
		local middle = math.rad(slice * 30 + 15)
		-- Three studs of grace, so the narrow end of a slice is no trap.
		return move.Unit:Dot(Vector3.new(math.cos(middle), 0, math.sin(middle)))
			> math.cos(math.rad(15) + math.atan(2 / move.Magnitude))
	end
	c:tell("wheel", { at = at, radius = 16, time = 8, start = start })
	c:zone({
		at = at,
		radius = 16,
		time = 8,
		every = 0.5,
		look = "",
		onTick = function(target: Model)
			if lit(target) then
				c:hit(target, 5)
				c:slow(target, 0.5, 0.9)
			end
		end,
		onAlly = function(ally: Model)
			if lit(ally) then
				c:heal(ally, 5)
				c:buff({ target = ally, time = 0.9, speed = 1.3, look = "" })
			end
		end,
	})
end

-- 14 The ladle on the ground: each star stepped on is power, the last one calls a star down with the next hit.
Stars["Seven Steps"] = function(c)
	local dir = c:flat()
	local right = dir:Cross(UP)
	local plan = { { 4, -2 }, { 9, 1.5 }, { 14, 0 }, { 19, 3 }, { 24, 1.5 }, { 26, 7 }, { 20, 8.5 } }
	local points = {}
	for i, spot in plan do
		points[i] = c:floor(c.root.Position + dir * spot[1] + right * spot[2])
	end
	c:tell("steps", { at = points[1], points = points, time = 6 })
	local nextStep = 1
	local power: Buff? = nil
	c:count(`0/{STEPS}`)
	c:every(0.05, 120, function(i)
		local at = points[nextStep]
		if ((c.root.Position - at) * FLAT).Magnitude < 3.2 then
			for _, target in c:enemies(at, 2) do
				if target.Parent then
					return nil -- somebody stands on it
				end
			end
			c:tell("step", { at = at, number = nextStep })
			if power then
				power.stop()
			end
			power = c:buff({ time = 8, power = 1 + 0.05 * nextStep, look = "" })
			c:count(`{nextStep}/{STEPS}`)
			nextStep += 1
		end
		if nextStep > STEPS then
			c:count("!")
			c:tell("drawn", { points = points, at = points[4] })
			local ready: Buff
			ready = c:buff({
				time = 8,
				look = "ready",
				onHit = function(target: Model)
					ready.stop()
					fall(c, c:floor(c:at(target)), 26, 6, 1.5, target)
				end,
				onEnd = function()
					c:count(nil)
				end,
			})
			return false
		end
		if i == 120 then
			c:count(nil)
			c:tell("lost", { at = at })
		end
		return nil
	end)
end

-- 15 Both pans come level: the same share of health for both, and a little more.
Stars["Even Scales"] = function(c)
	local friend = c:friend(45)
	c:tell("scales", { target = friend, time = 1.5 })
	c:wait(0.6)
	local a = c.caster:FindFirstChildOfClass("Humanoid")
	local b = friend:FindFirstChildOfClass("Humanoid")
	if not (a and b) or a.Health <= 0 or b.Health <= 0 then
		return
	end
	-- Nobody to share with. A player's health is never poured out by someone else's press.
	local richer = b.Health / b.MaxHealth > a.Health / a.MaxHealth
	if a == b or (richer and Players:GetPlayerFromCharacter(friend)) then
		c:heal(c.caster, 12)
		return
	end
	local share = (a.Health / a.MaxHealth + b.Health / b.MaxHealth) / 2 + 0.08
	for model, humanoid in { [c.caster] = a, [friend] = b } do
		local want = math.clamp(share, 0.02, 1) * humanoid.MaxHealth
		if want < humanoid.Health then
			humanoid.Health = want
			c:tell("poured", { target = model })
		else
			c:heal(model, want - humanoid.Health)
		end
	end
end

-- 16 At least three stars become a lion.
Stars["Drawn Beast"] = function(c)
	local list = mine(c)
	local count = #list
	if count < 3 then
		c:tell("few", { at = c:front(4) + UP * 2, number = count })
		c:cooldown(1)
		c:mana(25)
		return
	end
	local points, middle = {}, Vector3.zero
	for i, star in list do
		points[i] = star.at
		middle += star.at / count
		c:stop(star, "spent")
	end
	local at = c:floor(if (middle - c.root.Position).Magnitude < 40 then middle else c:front(8))
	c:tell("drawing", { points = points, at = at, time = 0.6 })
	c:wait(0.6)
	c:minion({
		at = at,
		time = 10,
		health = 40 + 30 * count,
		speed = 20,
		size = 3 + 0.5 * count,
		goal = "enemy",
		every = 1.1,
		look = "lion",
		act = function(lion: Thing, target: Model?)
			if target and (c:at(target) - lion.at).Magnitude < 9 then
				c:tell("maul", { at = c:at(target), from = lion.at, target = target })
				c:hit(target, 7 + 3 * count, { push = 16 }, lion.at)
			end
		end,
	})
end

-- 17 Weapon hits leave stars. While in the air, another press steps to the next star, or onto one made underfoot.
Stars["Robe of Night"] = function(c)
	local ends = os.clock() + 10
	c:buff({
		time = 10,
		jump = 1.4,
		speed = 1.1,
		look = "robe",
		onHit = function(target: Model, _, kind: string)
			if kind == "weapon" then
				c:add(target, 1)
				hang(c, c:at(target) + Vector3.new(math.random(-4, 4), 3, math.random(-4, 4)))
			end
		end,
	})
	local function step(again: Cast)
		local left = ends - os.clock()
		if left <= 0.3 then
			return
		end
		c:recast(left, step)
		local way = again:flat()
		local near: Thing? = nil
		for _, star in mine(c, c.root.Position, 24) do
			local move = star.at - c.root.Position
			if move.Magnitude > 5 and move.Unit:Dot(again:dir()) > 0.6 then
				near = star
				break
			end
		end
		c:tell("tread", { at = c.root.Position - UP * 3 })
		if near then
			way = (near.at - c.root.Position) * FLAT
			c:dash({ dir = way, distance = math.max(way.Magnitude, 4), time = 0.25, up = 26, look = "stride" })
		else
			c:dash({ dir = way, distance = 11, time = 0.25, up = 24, look = "stride" })
		end
	end
	c:recast(10, step)
end

-- 18 The shears open in plain sight for half a second. All Omen on the target goes into the cut.
Stars["Cut Thread"] = function(c)
	local target = c:target(14)
	local at = if target and (c:at(target) - c.root.Position).Magnitude < 15
		then c:at(target)
		else c.root.Position + c:flat() * 7
	c:tell("shears", { at = at, dir = (at - c.root.Position) * FLAT, time = 0.5 })
	c:wait(0.5)
	c:burst({
		at = at,
		radius = 5,
		look = "snip",
		each = function(body: Model)
			local layers = c:take(body, 5)
			c:hit(body, 20 + 7 * layers, { layers = 0, push = 12, look = if layers >= 3 then "severed" else nil })
		end,
	})
end

-- True when a body does what the sign warns of.
local function sinned(omen: string, body: Model, seen: any): boolean
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local root = body.PrimaryPart or (humanoid and humanoid.RootPart)
	if not (humanoid and root) then
		return false
	end
	if omen == "jump" then
		return root.AssemblyLinearVelocity.Y > 12
	elseif omen == "cast" then
		local player = Players:GetPlayerFromCharacter(body)
		local mana = if player then Mana.of(player) else nil
		local attack = body:GetAttribute("Attack")
		local did = seen.attack ~= attack or (mana ~= nil and seen.mana ~= nil and mana < seen.mana - 4)
		seen.attack, seen.mana = attack, mana
		return did
	end
	local still = seen.at ~= nil and ((root.Position - seen.at) * FLAT).Magnitude < 0.25
	seen.at = root.Position
	seen.still = if still then (seen.still or 0) + 0.1 else 0
	return seen.still >= 1.2
end

-- 19 The sign says what is forbidden. Press again within 2.5 s to write the next sign instead.
Stars["Written Ending"] = function(c)
	local at = c:floor(c:spot(45))
	local index = 1
	local seen: { [Model]: any } = {}
	local open = true
	c:tell("sign", { at = at, radius = 14, time = 10, omen = OMENS[index] })
	local function rewrite()
		if open then
			index = index % #OMENS + 1
			seen = {}
			c:tell("rewritten", { at = at, radius = 14, omen = OMENS[index] })
			c:recast(2.5, rewrite)
		end
	end
	c:recast(2.5, rewrite)
	c:zone({
		at = at,
		radius = 14,
		time = 10,
		every = 0.1,
		look = "law",
		onTick = function(target: Model, zone: Thing)
			if not seen[target] then
				seen[target] = { attack = target:GetAttribute("Attack") }
				return
			end
			if open and sinned(OMENS[index], target, seen[target]) then
				open = false
				local place = c:floor(c:at(target))
				c:tell("comet", { at = place, radius = 10, time = 0.8 })
				c:stop(zone, "spoken")
				c:after(0.8, function()
					c:burst({ at = place, radius = 10, damage = 46, push = 42, lift = 34, layers = 3, look = "ending" })
				end)
			end
		end,
	})
end

-- 20 Night: stars stay twice as long and each one shoots at whoever is under it.
Stars["Swallowed Sun"] = function(c)
	local at = c:floor(c.root.Position)
	c:tell("eclipse", { at = at, radius = 30, time = 0.6 })
	c:wait(0.6)
	c.mem.night = { at = at, radius = 30, ends = os.clock() + 8 }
	for _, star in mine(c, at, 30) do
		local spot, host = star.at, star.host
		c:stop(star, "spent")
		hang(c, spot, host)
	end
	-- The night brings two stars of its own.
	for _, side in { -9, 9 } do
		if #mine(c) < STARS then
			hang(c, c:front(10, side) + UP * 6)
		end
	end
	c:zone({
		at = at,
		radius = 30,
		height = 40,
		time = 8,
		every = 0.8,
		look = "night",
		onBeat = function()
			for i, star in mine(c, at, 30) do
				local prey = fated(c, star.at, 26)[1]
				if prey then
					c:after(i * 0.09, function()
						c:shot({
							from = star.at,
							dir = c:at(prey) - star.at,
							speed = 70,
							range = 34,
							damage = 5,
							radius = 1,
							home = prey,
							look = "rain",
						})
					end)
				end
			end
		end,
	})
end

return Stars

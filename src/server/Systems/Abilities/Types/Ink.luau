--!strict
-- What each Ink ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Paint first, then call: wet ink is a zone with the tag "ink" that waits, and wakes when another ability lands on it.
-- Nothing here ever pushes, pulls or lifts anyone.
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast
type Thing = Cast.Thing

local Ink: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local WET = 0.4 -- seconds before fresh ink can be woken, so a cast never wakes what it has just painted
local TRAPS = { "trap", "zone", "fuel" } -- things a stroke or a seal can end

local function isPlayer(target: Model): boolean
	return Players:GetPlayerFromCharacter(target) ~= nil
end

local function blot(c: Cast, at: Vector3, radius: number?, time: number?): Thing
	return c:zone({ at = c:floor(at), radius = radius or 2.4, time = time or 8, tag = "ink", every = 1, look = "blot" })
end

local function lane(c: Cast, from: Vector3, to: Vector3, width: number?, time: number?): Thing
	return c:zone({
		at = c:floor(from),
		to = c:floor(to),
		radius = width or 1.5,
		time = time or 8,
		tag = "ink",
		every = 1,
		look = "lane",
	})
end

-- One piece of wet ink stands up and strikes whoever is over it: harder with every Stain on them.
local function wake(c: Cast, ink: Thing, damage: number, struck: { [Model]: number }?)
	if not ink.alive then
		return
	end
	local own = ink.data.wake :: (() -> ())?
	local at, to = ink.at, ink.data.to :: Vector3?
	c:stop(ink, "wake")
	if own then
		return own()
	end
	c:tell("wake", { at = at, to = to, radius = ink.radius })
	local function strike(target: Model)
		local before = if struck then struck[target] or 0 else 0
		if before < 3 then
			c:hit(target, damage + 2 * c:layers(target), { look = "wakeHit" }, at)
			if struck then
				struck[target] = before + 1
			end
		end
	end
	if to then
		c:line({ from = at + UP * 2, to = to + UP * 2, width = ink.radius + 1.5, look = "", each = strike })
	else
		c:burst({ at = at, radius = ink.radius + 1.5, look = "", each = strike })
	end
end

local function wet(c: Cast, at: Vector3, radius: number): { Thing }
	local list = {}
	for _, ink in c:find("ink", at, radius, true) do
		if os.clock() - ink.born > WET then
			table.insert(list, ink)
		end
	end
	return list
end

-- Ink landing on ink wakes it.
local function stir(c: Cast, at: Vector3, radius: number)
	for i, ink in wet(c, at, radius) do
		if i > 3 then
			break
		end
		c:after(0.08 * i, function()
			wake(c, ink, 7)
		end)
	end
end

-- The enemy a drawing goes for: the most stained one, then the nearest.
local function prey(c: Cast, at: Vector3, radius: number): Model?
	local best: Model?, most = nil, -1
	for _, target in c:enemies(at, radius) do
		local stains = if target:HasTag("Summon") then -1 else c:layers(target)
		if stains > most then
			best, most = target, stains
		end
	end
	return best
end

-- A short lunge up to the target, for moves that need to touch.
local function lunge(c: Cast, reach: number)
	local target = c:target(reach + 16)
	if target then
		c:face(c:at(target))
		local gap = (c:at(target) - c.root.Position).Magnitude - reach
		if gap > 1 then
			c:dash({ dir = c:at(target) - c.root.Position, distance = math.min(gap, 14), time = 0.12, look = "lunge" })
		end
	end
end

Ink["Flicked Brush"] = function(c)
	c:volley(5, 30, 0.015, {
		speed = 80,
		range = 46,
		gravity = 26,
		radius = 1.1,
		damage = 5,
		look = "drop",
		onEnd = function(at: Vector3, shot: Cast.Shot, target: Model?)
			-- A thrown-back drop wakes and leaves ink for whoever threw it back.
			local owner = shot.cast
			stir(owner, owner:floor(at), 2)
			if not target then
				blot(owner, at)
			end
		end,
	})
end

Ink["Broad Stroke"] = function(c)
	lunge(c, 8)
	c:cone({ range = 14, angle = 120, damage = 17, look = "sweep" })
	stir(c, c:floor(c:front(8)), 5)
	local left, middle, right = c:front(7, -8), c:front(10.5), c:front(7, 8)
	lane(c, left, middle)
	lane(c, middle, right)
end

-- From wet ink of your own the glide is twice as long and ends in the first enemy.
Ink["Ink Skate"] = function(c)
	local from = c.root.Position
	local slick = #wet(c, c:floor(from), 3) > 0
	c:dash({
		distance = if slick then 38 else 19,
		time = if slick then 0.4 else 0.24,
		radius = 3.5,
		damage = if slick then 17 else 8,
		stopOnHit = slick,
		look = if slick then "skateLong" else "skate",
	})
	-- Where the body is on the server lags a moment behind the glide.
	c:after(0.15, function()
		if (c.root.Position - from).Magnitude > 3 then
			lane(c, from, c.root.Position)
		end
	end)
end

-- Waits until ink touches it: a drop of yours, a stained enemy, or feet that stood on it long enough to get wet.
Ink["Faint Letters"] = function(c)
	local at = c:spot(26)
	local function open()
		c:tell("spell", { at = at, radius = 5 })
		c:burst({ at = at, radius = 5, damage = 16, root = 0.8, layers = 2, look = "" })
	end
	local letters = c:zone({
		at = at,
		radius = 4,
		time = 20,
		tag = "ink",
		every = 0.5,
		look = "letters",
		onTick = function(target: Model, zone: Thing)
			if os.clock() - zone.born > 0.6 then
				if c:layers(target) > 0 then
					wake(c, zone, 0)
				else
					c:add(target, 1)
				end
			end
		end,
	})
	letters.data.wake = open
end

-- One slash across what is coming: a shot, or a spell that lies on the ground in front.
Ink["Strike Through"] = function(c)
	local ahead = c:front(8)
	local crossed = false
	local function cross(at: Vector3)
		if not crossed then
			crossed = true
			c:tell("crossed", { at = at, dir = c:flat() })
			blot(c, at, 4.5)
		end
	end
	c:guard({
		time = 0.45,
		front = true,
		melee = false,
		once = true,
		look = "",
		onBlock = function()
			cross(c:front(4))
		end,
	})
	c:cone({ range = 11, angle = 100, damage = 10, look = "strike" })
	for _, tag in TRAPS do
		for _, thing in World.find(tag, ahead, 8) do
			if not crossed and World.hostile(c.caster, thing.owner) then
				World.stop(thing, "break")
				cross(thing.at)
			end
		end
	end
	stir(c, c:floor(ahead), 4)
end

Ink["Paper Seal"] = function(c)
	lunge(c, 5)
	local sealed = false
	c:cone({
		range = 11,
		angle = 80,
		look = "slap",
		each = function(target)
			if sealed then
				return
			end
			sealed = true
			local thing = World.things[target:GetAttribute("Thing") :: any]
			if target:HasTag("Summon") and thing then
				World.stop(thing, "break")
			elseif c:hit(target, 10, { layers = 2 }) > 0 then
				c:silence(target, 2)
				if not isPlayer(target) then
					c:slow(target, 0.5, 2)
				end
				c:tell("sealed", { target = target, time = 2 })
			end
		end,
	})
	if not sealed then
		for _, trap in World.find("trap", c:front(5), 7) do
			if World.hostile(c.caster, trap.owner) then
				World.stop(trap, "break")
				break
			end
		end
	end
	stir(c, c:floor(c:front(5)), 4)
end

-- Swims from ink to ink, then jumps at the first enemy: the longer the way, the harder the bite.
Ink["Leaping Carp"] = function(c)
	local target = c:target(50) or prey(c, c:spot(40), 14)
	local at = c:floor(c:front(3))
	local far = 0
	local function swim(to: Vector3)
		local time = math.clamp((to - at).Magnitude / 55, 0.1, 0.7)
		far += (to - at).Magnitude
		c:tell("swim", { from = at, at = to, time = time })
		c:wait(time)
		at = to
	end
	local path = wet(c, at, 40)
	for i, ink in path do
		if i > 4 then
			break
		end
		swim(ink.at)
		if ink.data.to then
			swim(ink.data.to)
		end
	end
	local goal = if target then c:at(target) else c:spot(40)
	local near = goal + (at - goal).Unit * math.min(11, (at - goal).Magnitude * 0.7)
	swim(c:floor(near))
	goal = if target then c:at(target) else goal
	c:tell("jump", { from = at, at = goal, time = 0.36 })
	c:wait(0.32)
	c:burst({ at = goal, radius = 4, damage = math.min(15 + far * 0.22, 32), look = "bite" })
	stir(c, c:floor(goal), 2)
	blot(c, goal, 3)
end

-- Three cats sit where you drew them. Each one jumps once; any blow washes it off.
Ink["Night Cats"] = function(c)
	for _, old in c:find("cat", nil, nil, true) do
		c:stop(old)
	end
	local at = c:spot(18)
	local side = c:flat():Cross(UP)
	for i = -1, 1 do
		local jumped = false
		c:minion({
			at = c:floor(at + side * i * 5 - c:flat() * math.abs(i) * 2),
			time = 14,
			health = 1,
			speed = 0,
			size = 3,
			goal = "stay",
			tag = "cat",
			every = 0.35 + 0.1 * i,
			look = "cat",
			act = function(cat)
				local target = prey(c, cat.at, 17)
				if jumped or not target or os.clock() - cat.born < 0.9 then
					return
				end
				jumped = true
				c:tell("pounce", { from = cat.at, at = c:at(target), time = 0.3 })
				c:stop(cat, "jumped")
				c:after(0.27, function()
					c:hit(target, 8 + c:layers(target), { look = "claws" }, cat.at)
					blot(c, c:at(target))
				end)
			end,
		})
	end
end

-- One brush stroke all around, open at your back: shots that cross the line lose half, those through the gap do not.
Ink["Open Circle"] = function(c)
	c:zone({
		host = c.caster,
		radius = 8,
		time = 5,
		every = 0.1,
		tag = "circle",
		look = "enso",
		onShot = function(shot: Cast.Shot, zone: Thing)
			if not World.hostile(c.caster, shot.caster) then
				return
			end
			local from = (shot.at - zone.at) * Vector3.new(1, 0, 1)
			if from.Magnitude > 0.1 and from.Unit:Dot(c.root.CFrame.LookVector) > -0.85 then
				shot.damage *= 0.5
				c:tell("thinned", { at = shot.at, dir = from.Unit })
			end
		end,
	})
end

Ink["Doorstep Pattern"] = function(c)
	local stood: { [Model]: number } = {}
	c:zone({
		at = c:floor(c:front(4)),
		radius = 8,
		time = 8,
		tag = "ink",
		every = 0.5,
		look = "pattern",
		onAlly = function(ally: Model)
			c:buff({ time = 0.7, target = ally, speed = 1.22, look = "" })
			c:mana(1.5, ally)
		end,
		onTick = function(enemy, zone)
			stood[enemy] = (stood[enemy] or 0) + 1
			if stood[enemy] > 2 then
				c:add(enemy, 1)
				c:stop(zone, "scuff")
			end
		end,
	})
end

-- Words over arm and chest: unseen until the first blow, which lands harder; the writing takes one spell with it.
Ink["Written Skin"] = function(c)
	local friend = c:friend(30)
	local open = true
	c:hide(6, friend)
	c:guard({ time = 6, target = friend, melee = false, once = true, look = "" })
	local words: Cast.Buff
	words = c:buff({
		time = 6,
		target = friend,
		look = "words",
		onHit = function(target)
			if open then
				open = false
				c:reveal(friend)
				c:hit(target, 14, { layers = 2, look = "wordHit" })
				words.stop()
			end
		end,
	})
end

-- Winds around the wounded one and drinks the Stains of enemies near; a heavy blow tears it.
Ink["Healing Scroll"] = function(c)
	local friend = c:friend(40)
	local scroll: Cast.Buff
	scroll = c:buff({
		time = 4,
		target = friend,
		every = 0.5,
		look = "scroll",
		onTick = function()
			local amount = 3
			for _, enemy in c:enemies(c:at(friend), 16) do
				if c:layers(enemy) > 0 and c:take(enemy, 1) > 0 then
					amount += 3
					c:tell("drink", { from = c:at(enemy), target = friend })
					break
				end
			end
			c:heal(friend, amount, "scrollHeal")
		end,
		onHurt = function(_: Model?, damage: number)
			if damage >= 18 then
				c:tell("torn", { target = friend })
				scroll.stop()
			end
		end,
	})
end

-- Two strokes a press; the eighth finishes the word. Two seconds without one and it is wiped.
Ink["Eight Strokes"] = function(c)
	lunge(c, 6)
	local mem = c.mem
	local target = c:target(16)
	if os.clock() - (mem.strokeAt or 0) > 2.3 or mem.strokeOn ~= target then
		mem.strokes = 0
	end
	mem.strokeAt, mem.strokeOn = os.clock(), target
	for i = 1, 2 do
		c:after((i - 1) * 0.13, function()
			local n = (mem.strokes or 0) + 1
			local hits = c:cone({ range = 13, angle = 90, look = if i == 1 then "cut" else "cutBack" })
			if #hits == 0 then
				return
			end
			mem.strokes = n
			local on = if target and table.find(hits, target) then target else hits[1]
			if n < 8 then
				c:hit(on, 5, { layers = if i == 1 then 1 else 0 })
				c:tell("stroke", { target = on, n = n })
			else
				mem.strokes = 0
				c:tell("word", { target = on })
				c:hit(on, 26, { layers = 5, look = "" })
				stir(c, c:floor(c:at(on)), 4)
			end
		end)
	end
	c:recast(2, Ink["Eight Strokes"])
end

-- Every third blow they land closes the band; it closes once more before it falls off.
Ink["Tightening Band"] = function(c)
	local target = c:target(45)
	if not target or c:hit(target, 6) <= 0 then
		return
	end
	local blows = 0
	local function squeeze(damage: number)
		c:tell("squeeze", { target = target })
		c:hit(target, damage, { stun = 0.5, look = "" })
	end
	c:buff({
		time = 6,
		target = target,
		look = "band",
		onHit = function()
			blows += 1
			c:tell("tick", { target = target, n = blows % 3 })
			if blows % 3 == 0 then
				squeeze(8)
			end
		end,
		onEnd = function()
			if World.living(target) then
				squeeze(12)
			end
		end,
	})
end

Ink["Beast Sleeve"] = function(c)
	lunge(c, 7)
	local clawing = false
	c:cone({ range = 14, angle = 80, damage = 13, look = "tiger" })
	c:buff({
		time = 10,
		look = "sleeve",
		onHit = function(target, _: number, kind: string)
			if kind ~= "weapon" or clawing then
				return
			end
			clawing = true
			if c:layers(target) >= 3 then
				c:heal(c.caster, 4)
			end
			c:cone({ range = 14, angle = 80, damage = 6, look = "paw" })
			clawing = false
		end,
	})
end

-- Two strokes make a door; the second press steps back out of it.
Ink["Painted Door"] = function(c)
	local at, dir = c:floor(c:front(4)), c:flat()
	for _, old in c:find("door", nil, nil, true) do
		c:stop(old)
	end
	local door = c:wall({
		at = at,
		dir = -dir,
		length = 5,
		height = 8,
		thick = 0.6,
		time = 15,
		health = 20,
		solid = false,
		tag = "door",
		look = "door",
	})
	blot(c, at, 2.6, 15)
	c:recast(15, function(again)
		if door.alive and (again.root.Position - at).Magnitude <= 60 then
			again:blink(at - dir * 3 + UP * 3, "through")
			c:after(0.2, function()
				c:stop(door, "used")
			end)
		end
	end)
end

-- A tortoise with a stone slab: walks ahead, stops shots, and can be toppled into a long black pool.
Ink["Stone Carrier"] = function(c)
	local walker = c:minion({
		at = c:floor(c:front(8)),
		time = 10,
		health = 90,
		speed = 5,
		size = 7,
		goal = "enemy",
		tag = "carrier",
		every = 1.4,
		look = "carrier",
		act = function(minion: Thing)
			if not minion.data.goal then
				c:burst({ at = c:floor(minion.at), radius = 8, damage = 6, look = "step" })
			end
		end,
	})
	local body = walker.model
	local humanoid = World.living(body)
	if not body or not humanoid then
		return
	end
	walker.radius = 5
	walker.onShot = function(shot: any)
		if World.hostile(c.caster, shot.caster) then
			shot.alive = false
			c:tell("chip", { at = shot.at })
		end
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(now)
		if now < last and now > 0 then
			local stop = walker.at
			walker.data.goal = stop
			c:after(2, function()
				if walker.data.goal == stop then
					walker.data.goal = nil
				end
			end)
		end
		last = now
	end)
	c:recast(10, function(again)
		local root = body.PrimaryPart
		if not walker.alive or not root then
			return
		end
		local way = again:flat()
		local from = c:floor(root.Position - way * 2)
		local to = c:floor(from + way * 26)
		c:stop(walker, "topple")
		c:tell("topple", { from = from, at = to, dir = way })
		c:after(0.35, function()
			c:line({ from = from + UP * 2, to = to + UP * 2, width = 5, damage = 28, layers = 2, look = "slam" })
			lane(c, from, to, 4)
		end)
	end)
end

Ink["Splashed Mountain"] = function(c)
	local at, radius = c:spot(42), 13
	c:tell("ringwarn", { at = at, radius = radius, time = 1 })
	c:wait(1)
	local below = wet(c, at, radius)
	c:burst({ at = at, radius = radius, damage = 24, layers = 2, look = "mountain" })
	for i, ink in below do
		c:after(0.15 + 0.08 * i, function()
			wake(c, ink, 8)
		end)
	end
	c:zone({
		at = at,
		radius = radius,
		time = 7,
		every = 1,
		damage = 3,
		slow = 0.7,
		slowTime = 1.1,
		tag = "mist",
		look = "mist",
	})
end

-- Body first, then the second eye 1.5 s later. A heavy blow before that and it is only a puddle.
Ink["Dot the Eyes"] = function(c)
	local start = c:front(12) + UP * 8
	local hurt = 0
	local watch = c:buff({
		time = 1.5,
		look = "",
		onHurt = function(_: Model?, damage: number)
			hurt += damage
		end,
	})
	c:tell("draw", { at = start, dir = c:flat(), time = 1.5 })
	c:wait(1.5)
	watch.stop()
	if hurt >= 20 or c.caster:GetAttribute("Stunned") then
		c:tell("spoiled", { at = start })
		blot(c, start, 4.5)
		return
	end
	c:tell("open", { at = start })
	local at, size = start, 1
	c:every(1.05, 7, function(i)
		local target = prey(c, at, 60)
		local drink = if size < 6 then wet(c, at, 34)[1] else nil
		if drink then
			size += 1
			c:stop(drink, "drunk")
		end
		local goal = if target then c:at(target) else c:front(12) + UP * 2
		local high = goal + CFrame.Angles(0, i * 2.2, 0).LookVector * 15 + UP * 11
		c:tell("dive", {
			from = at,
			over = goal,
			at = high,
			time = 0.95,
			size = size,
			drink = if drink then drink.at else nil,
		})
		at = high
		if target then
			c:after(0.42, function()
				c:burst({ at = goal, radius = 4.5, damage = 8 + 1.5 * size, look = "gore" })
			end)
		end
		return true
	end)
end

-- The word hangs for two seconds; then all the ink you have out stands up at once.
Ink["Word in the Sky"] = function(c)
	local at = c:spot(34)
	c:tell("skyword", { at = at + UP * 14, time = 2 })
	c:wait(2)
	local all = wet(c, at, 80)
	local amount = math.min(#all, 10)
	c:tell("rain", { at = at, size = amount })
	c:burst({ at = at, radius = 9, damage = 14 + 2.5 * amount, layers = 2, look = "drench" })
	local struck: { [Model]: number } = {}
	for i, ink in all do
		c:after(0.12 + 0.07 * math.min(i, 12), function()
			wake(c, ink, 6 + 0.5 * amount, struck)
		end)
	end
end

return Ink

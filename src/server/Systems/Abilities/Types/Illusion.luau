--!strict
-- What each Illusion ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Fakes never hurt: they only add Doubt. Every hurt comes from one real thing, which looks a little different. The more
-- an enemy doubts, the longer the fakes hold them (`belief`) and the fainter the tells look on their screen (the Looks).
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local Pace = require(script.Parent.Parent.Parent.Combat.Pace)
local Status = require(script.Parent.Parent.Status)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Illusion: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- Shared pieces -----------------------------------------------------------------------------------------------------------

local function isPlayer(target: Model): boolean
	return Players:GetPlayerFromCharacter(target) ~= nil
end

local function belief(c: Cast, target: Model): number
	return 1 + 0.1 * c:layers(target)
end

-- An enemy fell for a fake: no damage, only Doubt.
local function fool(c: Cast, target: Model, layers: number)
	c:add(target, layers)
	c:tell("fooled", { target = target })
end

local function lure(target: Model, at: Vector3)
	local humanoid = World.living(target)
	if humanoid and not isPlayer(target) and not target:HasTag("Summon") then
		humanoid:MoveTo(at)
	end
end

local function outline(c: Cast, target: Model, time: number)
	c:reveal(target)
	c:buff({ target = target, time = time, look = "stained" })
end

-- Sleep: like a stun, but any blow ends it.
local function nap(c: Cast, target: Model, monster: number, person: number)
	local time = if isPlayer(target) then person else monster * belief(c, target)
	if not c:stun(target, time) then
		return
	end
	local buff: Cast.Buff
	buff = c:buff({
		target = target,
		time = time,
		look = "asleep",
		onHurt = function()
			target:SetAttribute("Stunned", nil)
			Pace.set(target, "stun")
			buff.stop()
		end,
	})
end

local function offLine(a: Vector3, b: Vector3, p: Vector3): (number, Vector3)
	local line, to = (b - a) * FLAT, (p - a) * FLAT
	local k = if line.Magnitude > 0.1 then math.clamp(to:Dot(line) / line:Dot(line), 0, 1) else 0
	local away = to - line * k
	return away.Magnitude, away
end

-- Which side the feet are going: 1 right, -1 left, 0 neither.
local function lean(c: Cast): number
	local humanoid = c.caster:FindFirstChildOfClass("Humanoid")
	local side = if humanoid then humanoid.MoveDirection:Dot(c:flat():Cross(UP)) else 0
	return if side > 0.35 then 1 elseif side < -0.35 then -1 else 0
end

-- Low ----------------------------------------------------------------------------------------------------------------------

-- You go one way, your copy the other. Whoever is near the copy when it pops is left doubting.
Illusion["Split Step"] = function(c)
	local side = if lean(c) == 0 then 1 else lean(c)
	local right = c:flat():Cross(UP)
	local ahead = c:flat()
	local copy = c:minion({
		at = c.root.Position - right * side * 2,
		time = 2,
		health = 1,
		size = 4.6,
		speed = 24,
		every = 5,
		look = "copy",
		tag = "copy",
		onEnd = function(minion: Cast.Thing)
			for _, target in c:enemies(minion.at, 9) do
				fool(c, target, 1)
			end
		end,
	})
	copy.data.goal = c.root.Position - right * side * 16 + ahead * 6
	c:after(0.6, function()
		copy.data.goal = copy.at + ahead * 60
	end)
	for _, target in c:enemies(c.root.Position, 30) do
		lure(target, copy.data.goal)
	end
	c:dash({ dir = right * side + ahead * 0.35, distance = 17, time = 0.24, look = "tear" })
end

-- Seven orbs, one of them real.
Illusion["One True Orb"] = function(c)
	local real = math.random(2, 6)
	c:volley(7, 5, 0.04, { speed = 46, range = 62, radius = 1.7, look = "fakeOrb" }, function(i, spec)
		if i == real then
			-- The real one always goes where you look.
			spec.dir = c.aim - (c.root.Position + UP * 0.8)
			spec.damage = 24
			spec.push = 12
			spec.look = "trueOrb"
		else
			spec.onHit = function(target: Model)
				fool(c, target, 1)
			end
		end
	end)
end

-- Into one cloud, out of another. The second one swells first, so it can be read.
Illusion["Soft Landing"] = function(c)
	local to = c:spot(28)
	c:tell("cloud", { at = c.root.Position, time = 0.5 })
	c:tell("swell", { at = to, time = 0.5 })
	c:dash({ distance = 0.2, time = 0.5, ghost = true, look = "none" }) -- held in the cloud, even in mid air
	c:blink(to, "pop")
	c:buff({ time = 2, power = 1.3, look = "" })
	c:burst({
		radius = 6.5,
		damage = 12,
		push = 22,
		look = "feathers",
	})
end

-- For 8 s you lean out of the way of one blow every 3 s, and your own blows leave doubt behind.
Illusion["Drunken Sway"] = function(c)
	local ends = os.clock() + 8
	local function ready()
		local left = ends - os.clock()
		if left <= 0.1 or not c:alive() then
			return
		end
		c:guard({
			time = left,
			once = true,
			look = "",
			onBlock = function(attacker: Model?)
				c:tell("dodge", { at = c.root.Position })
				if attacker and World.hostile(c.caster, attacker) then
					fool(c, attacker, 1)
				end
				c:after(3, ready)
			end,
		})
	end
	ready()
	c:buff({
		time = 8,
		speed = 1.1,
		power = 1.15,
		look = "sway",
		onHit = function(target: Model, _: number, kind: string)
			if kind == "weapon" then
				c:add(target, 1)
				c:tell("odd", { target = target })
			end
		end,
	})
end

-- A painted hole. The fall is only in the head; water washes the paint away.
Illusion["Painted Floor"] = function(c)
	local at = c:spot(26)
	local trap = c:trap({
		at = at,
		radius = 5.5,
		time = 25,
		look = "hole",
		onTrigger = function(target: Model)
			c:stun(target, math.min(1, if isPlayer(target) then 1 else 1.2))
			c:tell("falling", { target = target, at = at, time = 1 })
			fool(c, target, 2)
		end,
	})
	trap.onShot = function(shot: any)
		if shot.cast.kind == "Water" then
			c:stop(trap, "washed")
		end
	end
	c:every(0.5, 50, function()
		if not trap.alive then
			return false
		end
		for _, thing in World.things do
			if thing.kind == "Water" and (thing.at - at).Magnitude < thing.radius + 5 then
				c:stop(trap, "washed")
				return false
			end
		end
		return nil
	end)
end

-- The next blow lands on smoke. Whoever struck it wears the stain.
Illusion["Smoke Laugh"] = function(c)
	c:guard({
		time = 0.5,
		once = true,
		look = "smoke",
		onBlock = function(attacker: Model?)
			c:tell("laugh", { at = c.root.Position })
			c:hide(1.2)
			c:buff({ time = 1.5, speed = 1.3, look = "" })
			if attacker and World.hostile(c.caster, attacker) then
				fool(c, attacker, 2)
				outline(c, attacker, 4)
			end
		end,
	})
end

-- Middle --------------------------------------------------------------------------------------------------------------------

-- A slow soft moth. It can be swatted on the way and shaken off with a dash; left alone it brings sleep.
Illusion["Drowsy Moth"] = function(c)
	local target = c:target(55)
	local moth = c:minion({
		at = c:front(3),
		time = 7,
		health = 1,
		size = 2.2,
		fly = 3,
		speed = 21,
		every = 9,
		goal = "stay",
		look = "moth",
	})
	if not target then
		moth.data.goal = c:spot(45)
		return
	end
	while moth.alive and World.living(target) do
		local to = c:at(target)
		moth.data.goal = to
		if ((moth.at - to) * FLAT).Magnitude < 2.6 then
			break
		end
		c:wait(0.1)
	end
	if not moth.alive or not World.living(target) then
		return
	end
	c:stop(moth, "land")
	c:add(target, 2)
	c:slow(target, 0.55, 4)
	local shaken = false
	local rider: Cast.Buff
	rider = c:buff({
		target = target,
		time = 4,
		every = 0.1,
		look = "settled",
		onTick = function()
			local root = World.root(target)
			if root and (root.AssemblyLinearVelocity * FLAT).Magnitude > 42 then
				shaken = true
				c:slow(target, 1, 0.05)
				rider.stop()
			end
		end,
	})
	c:wait(4)
	if not shaken then
		nap(c, target, 2, 1)
	end
end

-- Names a player wore before the masks went on; two swaps at once must not lose them.
local ownNames: { [Humanoid]: string } = {}

local function swapNames(friends: { Model }, time: number)
	local bodies: { Humanoid } = {}
	for _, friend in friends do
		local humanoid = World.living(friend)
		if humanoid and isPlayer(friend) and not ownNames[humanoid] then
			table.insert(bodies, humanoid)
		end
	end
	if #bodies < 2 then
		return
	end
	for _, humanoid in bodies do
		ownNames[humanoid] = humanoid.DisplayName
	end
	for i, humanoid in bodies do
		humanoid.DisplayName = ownNames[bodies[i % #bodies + 1]]
	end
	task.delay(time, function()
		for _, humanoid in bodies do
			humanoid.DisplayName = ownNames[humanoid]
			ownNames[humanoid] = nil
		end
	end)
end

-- Everyone on your side wears somebody else's face. Alone, an empty mask stands in for the others.
Illusion["Swapped Masks"] = function(c)
	local time = 6
	local friends: { Model } = {}
	for _, friend in c:allies(c.root.Position, 35) do
		if not friend:HasTag("Summon") then
			table.insert(friends, friend)
			c:buff({ target = friend, time = time, speed = 1.1, look = "mask" })
		end
	end
	swapNames(friends, time)
	local spots: { () -> Vector3 } = {}
	for _, friend in friends do
		if friend ~= c.caster then
			table.insert(spots, function()
				return c:at(friend)
			end)
		end
	end
	if #spots == 0 then
		local double = c:minion({
			at = c:front(4, 6),
			time = time,
			health = 25,
			size = 4.6,
			speed = 0,
			every = 9,
			look = "copy",
			tag = "copy",
		})
		table.insert(spots, function()
			return double.at
		end)
	end
	local wrong: { [Model]: number } = {}
	c:every(0.5, time * 2, function()
		for _, target in c:enemies(c.root.Position, 40) do
			if not wrong[target] then
				wrong[target] = math.random(#spots)
				fool(c, target, 1)
			end
			lure(target, spots[wrong[target]]())
		end
		return nil
	end)
end

-- A short dream mends more than a long rest. A blow ends it with half.
Illusion["Borrowed Sleep"] = function(c)
	local friend = c:friend(45)
	local woken = false
	local dream: Cast.Buff
	dream = c:buff({
		target = friend,
		time = 1.5,
		speed = 0,
		look = "dream",
		onHurt = function()
			woken = true
			dream.stop()
		end,
		onEnd = function()
			c:slow(friend, 1, 0.05)
			if World.living(friend) then
				c:tell("wake", { target = friend })
				c:heal(friend, if woken then 20 else 45, "")
			end
		end,
	})
end

-- A round beast that eats what is meant for you, and guards better the fuller it is. Overfed, it bursts.
Illusion["Dream Eater"] = function(c)
	local FULL = 6
	local meals = 0
	local beast: Cast.Thing
	local spec: Cast.GuardSpec = { time = 8, keep = 0.8, look = "" }
	local guard = c:guard(spec)
	local function eat(at: Vector3)
		meals += 1
		spec.keep = 0.8 - 0.1 * meals
		c:tell("meal", { target = c.caster, at = at, amount = meals })
		c:heal(c.caster, 3, "")
		if meals >= FULL then
			guard.stop()
			c:stop(beast, "full")
		end
	end
	beast = c:zone({
		host = c.caster,
		radius = 6,
		time = 8,
		every = 0.3,
		look = "eater",
		onAlly = function(friend: Model)
			if friend == c.caster and next(Status.all(friend)) ~= nil then
				c:cleanse(friend)
				eat(c.root.Position + UP * 2)
			end
		end,
		onShot = function(shot: Cast.Shot)
			if shot.damage <= 15 and World.hostile(c.caster, shot.caster) then
				shot.alive = false
				eat(shot.at)
			end
		end,
	})
end

-- A thing with a leaf on top. The first blow out of it staggers; the first blow against it ends it.
Illusion["Borrowed Shape"] = function(c)
	local shapes = { "barrel", "lantern", "bush" }
	local sprung = false
	local shape: Cast.Buff
	shape = c:buff({
		time = 8,
		speed = 0.9,
		look = shapes[math.random(#shapes)],
		onHit = function(target: Model)
			if sprung then
				return
			end
			sprung = true
			shape.stop()
			c:hit(target, 16, { layers = 2, stun = if isPlayer(target) then 0.6 else 1, look = "surprise" })
		end,
		onHurt = function()
			sprung = true
			shape.stop()
		end,
	})
end

-- High ----------------------------------------------------------------------------------------------------------------------

-- Rings of the same door. Enemies who step into one come out of another, turned about.
Illusion["Hall of Doors"] = function(c)
	local middle, time = c:spot(34), 6
	local doors: { Cast.Thing } = {}
	local function ring(count: number, radius: number, turn: number)
		for i = 1, count do
			local way = CFrame.fromAxisAngle(UP, (i + turn) / count * math.pi * 2).LookVector
			table.insert(
				doors,
				c:wall({
					at = c:floor(middle + way * radius + UP * 3),
					dir = way,
					length = 5,
					height = 9,
					thick = 1,
					time = time,
					health = 25,
					solid = false,
					tag = "door",
					look = "door",
				})
			)
		end
	end
	ring(3, 6, 0)
	ring(6, 14, 0.5)
	local rest: { [Model]: number } = {}
	c:every(0.08, math.floor(time / 0.08), function()
		for _, target in c:enemies(middle, 20) do
			if (rest[target] or 0) > os.clock() or target:HasTag("Summon") then
				continue
			end
			for i, door in doors do
				local dir = door.data.dir :: Vector3
				local half = dir:Cross(UP) * 2.5
				local at = c:at(target)
				if door.alive and at.Y - door.at.Y < 7 and offLine(door.at - half, door.at + half, at) < 1.8 then
					local others = {}
					for j, other in doors do
						if j ~= i and other.alive then
							table.insert(others, other)
						end
					end
					local out = others[math.random(math.max(1, #others))]
					if out then
						rest[target] = os.clock() + 0.9
						local way = CFrame.fromAxisAngle(UP, math.random() * math.pi * 2).LookVector
						local to = World.floor(World.short(out.at + UP * 3, way * 3)) + UP * 3
						c:tell("through", { from = at, at = to })
						target:PivotTo(CFrame.lookAlong(to, way))
						fool(c, target, 1)
					end
					break
				end
			end
		end
		return nil
	end)
	for _, target in c:enemies(middle, 18) do
		-- Monsters look for the way out and meet a door.
		lure(target, doors[math.random(4, 9)].at)
	end
end

-- Rubber arms: every swing also lands three times farther out, a moment later. Close in, only the real blade counts.
Illusion["Long Arm Dream"] = function(c)
	local last = 0
	local function swing()
		if os.clock() - last < 0.3 then
			return
		end
		last = os.clock()
		local dir = c:flat()
		c:tell("stretch", { dir = dir, radius = 18, time = 0.3 })
		c:after(0.24, function()
			for _, target in c:enemies(c.root.Position, 19) do
				local to = (c:at(target) - c.root.Position) * FLAT
				if to.Magnitude > 7 and to.Unit:Dot(dir) > 0.8 then
					c:hit(target, 13, { push = -10, look = "slap" })
				end
			end
		end)
	end
	local link = c.caster:GetAttributeChangedSignal("Attack"):Connect(swing)
	c:buff({
		time = 7,
		look = "arms",
		onEnd = function()
			link:Disconnect()
		end,
	})
	swing()
end

-- Three ropes, one snake: step left or right while you throw to choose, otherwise it is any of them.
Illusion["Rope or Snake"] = function(c)
	local dir, middle = c:flat(), c:spot(28)
	local right = dir:Cross(UP)
	local side = lean(c)
	local real = if side == 0 then math.random(3) else side + 2
	for i = 1, 3 do
		local at = c:floor(middle + right * (i - 2) * 7 + UP * 3)
		local rope = c:wall({
			at = at,
			dir = dir,
			length = 4,
			height = 1.4,
			thick = 3,
			time = 20,
			health = 1,
			solid = false,
			tag = "rope",
			look = if i == real then "snake" else "rope",
		})
		task.delay(0.6, function()
			while rope.alive and c:alive() do
				local target = c:enemies(at, 4)[1]
				if target and math.abs(c:at(target).Y - at.Y) < 5 then
					if i == real then
						c:stop(rope, "bite")
						c:hit(target, 28, { layers = 3, slow = 0.6, look = "bitten" }, at)
					else
						c:stop(rope, "nothing")
						c:push(target, (c:at(target) - at) * FLAT * 5 + UP * 12, 0.12)
						fool(c, target, 1)
					end
					return
				end
				task.wait(0.1)
			end
		end)
	end
end

-- The city stands open and quiet. Whoever strikes first meets an army that is not there.
Illusion["Empty Gate"] = function(c)
	c:buff({ time = 3, speed = 0, look = "" })
	local guard = c:guard({
		time = 3,
		once = true,
		look = "gate",
		onBlock = function(attacker: Model?)
			c:tell("army", { at = c.root.Position, target = attacker })
			if attacker and World.hostile(c.caster, attacker) then
				c:push(attacker, ((c:at(attacker) - c.root.Position) * FLAT + c:flat() * 0.1).Unit * 75 + UP * 26, 0.25)
				fool(c, attacker, 3)
				outline(c, attacker, 4)
			end
		end,
	})
	while c.held and guard.alive do
		c:wait(0.05)
	end
	guard.stop()
	c:slow(c.caster, 1, 0.05)
end

-- A wall that only monsters believe in. Shots that cross it lose their way.
Illusion["Castle in the Air"] = function(c)
	local dir, at = c:flat(), c:spot(26)
	local half = dir:Cross(UP) * 15
	local a, b = at - half, at + half
	c:zone({
		at = a,
		to = b,
		radius = 2.5,
		time = 8,
		every = 0.1,
		look = "castle",
		onTick = function(target: Model)
			if isPlayer(target) or target:HasTag("Summon") then
				return
			end
			local off, away = offLine(a, b, c:at(target))
			local way = if off > 0.1 then away.Unit else dir
			c:push(target, way * 20, 0.1)
			-- Around the nearer end of the wall.
			local p = c:at(target)
			local side = if (p - a).Magnitude < (p - b).Magnitude then a - half * 0.3 else b + half * 0.3
			lure(target, side + way * 5)
		end,
		onEnter = function(target: Model)
			fool(c, target, 1)
		end,
		onShot = function(shot: Cast.Shot)
			if World.hostile(c.caster, shot.caster) then
				local turn = math.rad(math.random(28, 60)) * (if math.random() < 0.5 then -1 else 1)
				shot.home = nil
				local way = CFrame.fromAxisAngle(UP, turn):VectorToWorldSpace(shot.velocity)
				c:turn(shot, way)
				c:tell("bent", { at = shot.at })
			end
		end,
	})
end

-- Six straw soldiers take the arrows and give them back as mana.
Illusion["Straw Army"] = function(c)
	local time = 10
	local places = { { 5, -5 }, { 6.5, 0 }, { 5, 5 }, { 9, -8 }, { 10.5, 0 }, { 9, 8 } }
	local decoys: { Cast.Thing } = {}
	for _, place in places do
		local caught = 0
		local guard: Cast.Guard?
		local decoy = c:minion({
			at = c:front(place[1], place[2]),
			time = time,
			health = 22,
			size = 4.6,
			speed = 0,
			every = 99,
			tag = "copy",
			look = "straw",
			onEnd = function(minion: Cast.Thing)
				if guard then
					guard.stop()
				end
				if caught > 0 then
					c:tell("harvest", { at = minion.at, amount = caught })
					for _, friend in c:allies(minion.at, 30) do
						if not friend:HasTag("Summon") then
							c:mana(math.min(15, 3 + caught * 0.25), friend)
						end
					end
				end
			end,
		})
		if decoy.model then
			guard = c:guard({
				target = decoy.model,
				time = time,
				melee = false,
				pool = 60,
				look = "",
				onBlock = function(_: Model?, damage: number)
					caught += damage
					c:tell("caught", { at = decoy.at })
				end,
				onEnd = function(broken: boolean)
					if broken then
						c:stop(decoy, "break")
					end
				end,
			})
		end
		table.insert(decoys, decoy)
	end
	local seen: { [Model]: boolean } = {}
	c:every(1, time, function()
		for _, target in c:enemies(c.root.Position, 35) do
			for _, decoy in decoys do
				if decoy.alive then
					if not seen[target] then
						seen[target] = true
						fool(c, target, 1)
					end
					lure(target, decoy.at)
					break
				end
			end
		end
		return nil
	end)
end

-- The bright cut is nothing. The real one comes from the other side, past a guard that was already up.
Illusion["Late Blade"] = function(c)
	local early: { [Model]: boolean } = {}
	c:tell("falseCut", { at = c.root.Position, dir = c:flat(), radius = 9 })
	for _, target in c:enemies(c.root.Position, 14) do
		early[target] = target:GetAttribute("Blocking") == true
	end
	c:wait(0.4)
	c:cone({
		range = 11,
		angle = 130,
		look = "trueCut",
		each = function(target: Model)
			c:hit(target, 30, { layers = 2, push = 24, pierce = early[target], look = "cut" })
		end,
	})
end

-- You are the cloud of wings. Arrows find nothing; fire still does. Press again to be yourself.
Illusion["Butterfly Dream"] = function(c)
	local attachment = Instance.new("Attachment")
	attachment.Parent = c.root
	local rise = Instance.new("LinearVelocity")
	rise.Attachment0 = attachment
	rise.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	rise.LineDirection = UP
	rise.MaxForce = 1e5
	rise.Parent = c.root
	local arrows = c:guard({ time = 5, melee = false, look = "" })
	local swarm = c:buff({
		time = 5,
		speed = 1.6,
		look = "swarm",
		onEnd = function()
			attachment:Destroy()
			rise:Destroy()
			arrows.stop()
			if c:alive() then
				c:burst({ radius = 9, damage = 20, push = 20, layers = 2, look = "reform" })
			end
		end,
	})
	c:recast(4.8, function()
		swarm.stop()
	end)
	local passed: { [Model]: boolean } = {}
	while swarm.alive and c:alive() do
		local height = c.root.Position.Y - World.floor(c.root.Position).Y
		rise.LineVelocity = math.clamp((9 - height) * 4, -14, 26)
		for _, target in c:enemies(c.root.Position, 11) do
			if not passed[target] then
				passed[target] = true
				fool(c, target, 1)
			end
		end
		task.wait(0.05)
	end
end

-- The night sky comes down. Copies of you strike and strike and do nothing, and then one of them does.
Illusion["Veil of Maya"] = function(c)
	local at, radius = c:spot(30), 15
	local veil = c:zone({ at = at, radius = radius, time = 5, every = 1, look = "veil" })
	c:wait(1)
	for i = 1, 4 do
		for _, target in c:enemies(at, radius) do
			c:tell("feint", { target = target, amount = i, time = 1 })
			c:add(target, 1)
		end
		c:wait(1)
	end
	c:stop(veil)
	local caught = c:enemies(at, radius)
	table.sort(caught, function(a, b)
		return c:layers(a) > c:layers(b)
	end)
	local first = caught[1]
	if not first then
		return
	end
	if (c:at(first) - c.root.Position).Magnitude < 70 then
		c:blink(c:at(first) - (c:at(first) - c.root.Position).Unit * 5, "step")
		c:face(c:at(first))
	end
	c:tell("snap", { at = at, radius = radius })
	for _, target in caught do
		local doubt = c:layers(target)
		c:take(target)
		c:hit(target, 18 + 6 * doubt, { layers = 0, lift = 18, look = "truth" })
	end
end

return Illusion

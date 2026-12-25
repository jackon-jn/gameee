--!strict
-- What each Space ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Weight and place: bodies are made light or heavy, pulled, lifted and dropped.
local Cast = require(script.Parent.Parent.Cast)
local Harm = require(script.Parent.Parent.Parent.Combat.Harm)
local Status = require(script.Parent.Parent.Status)
local World = require(script.Parent.Parent.World)

local Space: { [string]: (Cast.Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- Weight ------------------------------------------------------------------------------------------------------------------

-- Takes a share of a body's weight away for a while: it falls slowly.
local floats: { [Model]: VectorForce } = setmetatable({}, { __mode = "k" }) :: any
local function float(target: Model, share: number, time: number): () -> ()
	local root = World.root(target)
	if not root or root.Anchored then
		return function() end
	end
	local old = floats[target]
	if old then
		old:Destroy()
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local force = Instance.new("VectorForce")
	force.Attachment0 = attachment
	force.ApplyAtCenterOfMass = true
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.Force = UP * root.AssemblyMass * workspace.Gravity * share
	force.Parent = root
	floats[target] = force
	force.Destroying:Once(function()
		attachment:Destroy()
	end)
	local function stop()
		if floats[target] == force then
			floats[target] = nil
		end
		force:Destroy()
	end
	task.delay(time, stop)
	return stop
end

-- Light bodies are thrown further by every blow, whoever strikes.
local light: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local pusher: Cast.Cast?

local function lighten(target: Model, time: number)
	light[target] = math.max(light[target] or 0, os.clock() + time)
	Status.jump(target, "light", 2.2, time)
	float(target, 0.7, time)
end

Harm.onDealt(function(attacker, target, damage, kind)
	local root = attacker and World.root(attacker)
	if (light[target] or 0) < os.clock() or not root or kind == "tick" or damage < 2 or not pusher then
		return
	end
	local move = (pusher:at(target) - root.Position) * FLAT
	if move.Magnitude > 0.1 then
		pusher:push(target, move.Unit * 42 + UP * 26, 0.24)
	end
end)

local function height(target: Model): number
	local root = World.root(target)
	return if root then root.Position.Y - World.floor(root.Position, 0).Y else 0
end

-- Heavy: lower jumps, and whoever is struck in the air lands harder with every layer.
Cast.rules.Space = function(_, target, damage)
	local n = Status.layers(target, "Space")
	Status.jump(target, "heavy", 1 - 0.1 * math.min(n + 1, 5), 6)
	return if height(target) > 7 then damage * (1 + 0.1 * n) else damage
end

Cast.casting.Space = function(c)
	pusher = c
end

-- Pressing again; rivals have no key, so theirs goes by itself after `auto` seconds.
local function again(c: Cast.Cast, time: number, auto: number, fn: (now: Cast.Cast) -> ())
	if c.slot == 0 then
		c:after(auto, function()
			fn(c)
		end)
	else
		c:recast(time, fn)
	end
end

-- Abilities --------------------------------------------------------------------------------------------------------------

Space["Weight Stamp"] = function(c)
	local target = c:target(40)
	if not target then
		c:burst({ at = c:spot(40), radius = 5, damage = 9, slow = 0.5, slowTime = 1.5, look = "stamp" })
		return
	end
	local up = height(target) > 6
	c:tell("stamp", { target = target, at = c:floor(c:at(target)), radius = 5, high = up })
	c:wait(0.1)
	Status.jump(target, "stamp", 0.02, 1.5)
	if up then
		c:push(target, -UP * 100, 0.3)
		c:wait(0.15)
	end
	c:hit(target, if up then 22 else 11, { layers = 2, slow = 0.5, slowTime = 1.5 })
end

Space["Slingstone Moon"] = function(c)
	local side = c:flat():Cross(UP)
	c:shot({
		from = c.root.Position + side * 3 + UP * 0.6,
		dir = side * 0.5 + c:flat() + UP * 0.1,
		speed = 62 + 22 * c.charge,
		range = 85,
		radius = 1.7,
		damage = 10 + 18 * c.charge,
		push = 14 + 26 * c.charge,
		size = 1 + 0.5 * c.charge,
		home = true,
		turn = 9,
		look = "moon",
	})
end

Space["Fold Step"] = function(c)
	local move = (c.aim - c.root.Position) * FLAT
	local way = if move.Magnitude > 1 then move.Unit else c:flat()
	local from = c.root.Position
	local far = 17
	local wall = World.ray(from, way * (far + 1))
	if wall then
		far = math.max(1, (wall.Position - from).Magnitude - 2)
	end
	local to = c:floor(from + way * far) + UP * 3
	c:tell("crease", { at = to, from = from, dir = way, time = 0.5 })
	local safe = c:guard({ time = 0.45, look = "" })
	c:wait(0.24)
	c:blink(to, "fold")
	c:wait(0.1)
	safe.stop()
end

local STONES = 6

Space["Rubble Ring"] = function(c)
	local left = STONES
	local bumped: { [Model]: number } = {}
	local ring
	local function spend(at: Vector3)
		left -= 1
		c:count(tostring(left))
		c.caster:SetAttribute("SpaceStones", left) -- the look takes a stone away
		c:tell("spent", { at = at, left = left })
		if left <= 0 then
			c:stop(ring)
		end
	end
	c:count(tostring(left))
	c.caster:SetAttribute("SpaceStones", left)
	ring = c:zone({
		host = c.caster,
		radius = 6.5,
		time = 10,
		every = 0.2,
		look = "ring",
		onShot = function(shot: Cast.Shot)
			if left > 0 and World.hostile(c.caster, shot.caster) then
				shot.alive = false
				spend(shot.at)
			end
		end,
		onTick = function(target: Model)
			if (bumped[target] or 0) < os.clock() then
				bumped[target] = os.clock() + 1.2
				c:hit(target, 6, { push = 26, lift = 6, look = "bump" })
			end
		end,
		onEnd = function()
			c:count(nil)
		end,
	})
end

Space["Featherfall"] = function(c)
	local at = c:spot(35)
	c:zone({
		at = at,
		radius = 16,
		time = 5,
		every = 0.25,
		height = 40,
		look = "feather",
		onBeat = function()
			for _, body in World.around(c.caster, at, 30, "all") do
				if ((c:at(body) - at) * FLAT).Magnitude <= 16 then
					if (light[body] or 0) < os.clock() then
						c:push(body, UP * 26, 0.2) -- the ground lets go of it
					end
					lighten(body, 0.6)
				end
			end
		end,
	})
end

local DOOR_REST = 1.2

Space["Paired Rings"] = function(c)
	local rested: { [any]: number } = {}
	local pair: { Cast.Thing } = {}
	local function close()
		for _, door in pair do
			World.stop(door, "break")
		end
	end
	local function step(self: Cast.Thing)
		local other = if self == pair[1] then pair[2] else pair[1]
		if not other then
			return
		end
		for _, body in World.around(c.caster, self.at, 4, "all") do
			if not body:HasTag("Summon") and (rested[body] or 0) < os.clock() then
				rested[body] = os.clock() + DOOR_REST
				local root = World.root(body) :: BasePart
				local out = (other.data.dir :: Vector3) * 5
				c:tell("pass", { from = self.at, at = other.at, target = body })
				body:PivotTo(
					CFrame.lookAlong(
						World.floor(World.short(other.at + UP * 3, out)) + UP * 3,
						root.CFrame.LookVector * FLAT
					)
				)
			end
		end
	end
	local dir = c:flat()
	local places = { c:front(7), c:spot(45) }
	if (places[1] - places[2]).Magnitude < 14 then
		places[2] = c:front(24)
	end
	for i, at in places do
		local door = c:minion({
			at = at,
			time = 10,
			health = 40,
			speed = 0,
			size = 6,
			every = 0.1,
			goal = "stay",
			tag = "door",
			look = "door",
			act = step,
			onEnd = close,
		})
		door.radius = 3.5
		-- What goes in at the near ring comes out behind the far one, and the other way round.
		door.data.dir = if i == 1 then -dir else dir
		door.onShot = function(shot, self)
			local other = if self == pair[1] then pair[2] else pair[1]
			if other and other.alive then
				shot.seen[other] = true
				local gone = shot.at
				shot.at = other.at + shot.velocity.Unit * 2
				c:tell("pass", { from = gone, at = shot.at })
				c:turn(shot, shot.velocity)
			end
		end
		table.insert(pair, door)
	end
end

Space["Heavy Air"] = function(c)
	Status.jump(c.caster, "air", 0.02, 1.2)
	c:slow(c.caster, 0.5, 1.2)
	local function dent(at: Vector3)
		c:zone({
			at = at,
			radius = 4,
			time = 7,
			every = 0.2,
			look = "dent",
			onEnter = function(target: Model, hole: Cast.Thing)
				c:slow(target, 0.6, 2)
				c:add(target, 1)
				c:tell("sink", { target = target, at = at })
				c:stop(hole)
			end,
		})
	end
	c:zone({
		host = c.caster,
		radius = 15,
		time = 1.2,
		every = 0.2,
		look = "air",
		onShot = function(shot: Cast.Shot)
			if World.hostile(c.caster, shot.caster) then
				shot.alive = false
				local floor = c:floor(shot.at)
				c:tell("thud", { from = shot.at, at = floor })
				dent(floor)
			end
		end,
		onEnter = function(target: Model)
			c:hit(target, 5, { slow = 0.65, slowTime = 1.2 })
		end,
	})
	dent(c:front(9)) -- the palms leave the first one
end

Space["Gathering Point"] = function(c)
	local at = c:spot(50)
	c:tell("gather", { at = at, radius = 15, time = 1.15 })
	c:wait(0.5)
	c:zone({
		at = at,
		radius = 15,
		time = 0.6,
		every = 0.1,
		height = 14,
		look = "",
		onTick = function(target: Model)
			c:pull(target, at + UP * 2.5, 42, 0.12)
		end,
		onShot = function(shot: Cast.Shot)
			local move = at + UP * 2.5 - shot.at
			if move.Magnitude > 1 then
				c:turn(shot, move.Unit * math.min(shot.velocity.Magnitude, 60))
			end
		end,
	})
	c:wait(0.65)
	c:burst({ at = at, radius = 7, damage = 24, layers = 2, look = "close" })
end

Space["Glass Cube"] = function(c)
	local target = c:target(45)
	if not target then
		c:tell("frame", { at = c:spot(45) + UP * 3, time = 0.4 })
		return
	end
	c:tell("frame", { target = target, at = c:at(target), time = 0.4 })
	c:wait(0.4)
	if not World.living(target) then
		return
	end
	local n = c:layers(target)
	local at = c:at(target)
	if not c:stun(target, 1) then
		c:hit(target, 12)
		return
	end
	-- Nothing gets in either.
	local glass = c:guard({ target = target, time = 1.05, look = "" })
	c:tell("cube", { target = target, at = at, time = 1, layers = n, thing = World.id() })
	if n >= 2 then
		c:push(target, UP * 26, 0.45)
		c:after(0.75, function()
			c:push(target, -UP * 90, 0.25)
		end)
	end
	c:wait(1)
	glass.stop()
	local fall = if n >= 2 then c:take(target) else 0
	c:tell("shards", { at = c:at(target), radius = 5, heavy = n >= 2 })
	c:hit(target, 14 + 6 * fall, { layers = 1, push = 10 })
end

Space["Sideways Down"] = function(c)
	local dir = c:flat()
	local wall = World.ray(c.root.Position, dir * 16)
	local face = if wall then (wall.Normal * FLAT) else -dir
	c:tell("trail", { target = c.caster, time = 4, thing = World.id() })
	if wall then
		c:dash({ dir = dir, distance = (wall.Position - c.root.Position).Magnitude, time = 0.16, look = "" })
	end
	local running = true
	local attachment = Instance.new("Attachment")
	attachment.Parent = c.root
	local force = Instance.new("LinearVelocity")
	force.Attachment0 = attachment
	force.MaxForce = math.huge
	force.VectorVelocity = if wall then UP * 28 else dir * 20 + UP * 20
	force.Parent = c.root
	local function letGo()
		running = false
		force:Destroy()
		attachment:Destroy()
	end
	local grip = c:buff({ time = 4, look = "", onHurt = letGo, onEnd = letGo })
	local function kick(now: Cast.Cast)
		if not grip.alive then
			return
		end
		local high = math.clamp(height(c.caster) - 3, 0, 24)
		letGo()
		grip.stop()
		local target = now:target(45)
		local goal = if target then now:at(target) else now:spot(30) + UP * 2
		local move = goal - c.root.Position
		if move.Magnitude < 2 then
			return
		end
		now:dash({
			dir = move,
			distance = math.min(move.Magnitude + 2, 42),
			time = 0.26,
			damage = 16 + high * 0.6,
			push = 40,
			lift = 14,
			radius = 5,
			stopOnHit = true,
			look = "kick",
		})
		now:tell("land", { at = now:floor(c.root.Position), radius = 7 })
	end
	again(c, 4, 0.55, kick)
	if not wall then
		-- No wall: a few steps up the empty air, then it has to be the kick or a fall.
		c:after(0.6, function()
			if running then
				force.VectorVelocity = dir * 8 - UP * 6
			end
		end)
		c:after(1.3, function()
			grip.stop()
		end)
		return
	end
	c:every(0.05, 78, function()
		if not running then
			return false
		end
		-- Up along the wall and sideways where you look; over the top edge it ends.
		local look = c.root.CFrame.LookVector * FLAT
		local along = look - face * look:Dot(face)
		if not World.ray(c.root.Position, -face * 6) then
			grip.stop()
			c:push(c.caster, -face * 20 + UP * 26, 0.15)
			return false
		end
		local lift = if height(c.caster) > 26 then 0 else 22
		force.VectorVelocity = along * 24 + UP * lift - face * 4
		return nil
	end)
end

Space["Falling Star Fist"] = function(c)
	local target = c:target(16)
	local gap = if target then math.clamp((c:at(target) - c.root.Position).Magnitude - 3, 0, 10) else 7
	if gap > 1 then
		c:dash({ distance = gap, time = 0.1, look = "drag" })
	end
	local hit = c:enemies(c.root.Position + c:flat() * 4, 5)[1]
	local at = if hit then c:at(hit) else c:front(5) + UP * 2
	local n = if hit then c:take(hit) else 0
	c:tell("crash", { at = at, target = hit, dir = c:flat(), layers = n, radius = 5 + n })
	if hit then
		c:hit(hit, 15 + 8 * n, { layers = 0, push = 18 + 8 * n, lift = -20 })
	end
end

local LONG_RUN = 36

Space["Sun Chaser"] = function(c)
	local ran = 0
	local last = c.root.Position
	local spent = false
	c:buff({
		time = 8,
		speed = 1.6,
		every = 0.1,
		look = "stride",
		onTick = function()
			local move = (c.root.Position - last) * FLAT
			last = c.root.Position
			ran = if move.Magnitude > 1.6 then ran + move.Magnitude else math.max(0, ran - 6)
			if ran > LONG_RUN and World.ray(c.root.Position, c:flat() * 0.1 + move.Unit * 3) then
				ran = 0
				c:pay(8)
				c:push(c.caster, -move.Unit * 40 + UP * 12)
				c:tell("wall", { base = "burst", at = c.root.Position, radius = 4 })
			end
		end,
		onHit = function(target: Model)
			if not spent and ran > LONG_RUN then
				spent = true
				local way = c.root.CFrame.LookVector * FLAT
				c:tell("throw", { target = target, at = c:at(target), dir = way })
				c:push(target, way.Unit * 90 + UP * 30, 0.3)
				c:hit(target, 18, { look = "" })
			end
		end,
	})
	c:dash({ distance = 26, time = 0.42, damage = 10, push = 30, look = "bolt" })
end

Space["Sky Parting"] = function(c)
	local at = c.root.Position
	c:slow(c.caster, 0.02, 4)
	Status.jump(c.caster, "sky", 0.02, 4)
	local sky
	local hold = c:buff({
		time = 4,
		look = "",
		armour = 0.7,
		onHurt = function(_, damage: number)
			if damage >= 25 then
				c:stop(sky, "break")
			end
		end,
	})
	sky = c:zone({
		at = at,
		radius = 13,
		time = 4,
		every = 0.15,
		height = 40,
		look = "sky",
		onEnter = function(target: Model)
			c:hit(target, 9, { push = 30 })
		end,
		onTick = function(target: Model)
			local move = (c:at(target) - at) * FLAT
			local way = if move.Magnitude > 0.5 then move.Unit else c:flat()
			c:push(target, way * (14 + 30 * math.max(0, 1 - move.Magnitude / 13)), 0.16)
		end,
		onShot = function(shot: Cast.Shot)
			if World.hostile(c.caster, shot.caster) and (shot.velocity.Y < -8 or shot.at.Y > at.Y + 8) then
				shot.alive = false
				c:tell("stopped", { at = shot.at })
			end
		end,
		onEnd = function()
			hold.stop()
			c:slow(c.caster, 1, 0.1)
			Status.jump(c.caster, "sky", 1, 0)
		end,
	})
end

local MANTLE_TIME = 10

Space["Comet Mantle"] = function(c)
	local ends = os.clock() + MANTLE_TIME
	local slams = 0
	c:push(c.caster, UP * 52, 0.32)
	Status.jump(c.caster, "mantle", 2.4, MANTLE_TIME)
	local drift = float(c.caster, 0.88, MANTLE_TIME)
	local cloak = c:buff({ time = MANTLE_TIME, speed = 1.15, look = "mantle" })
	local function drop(now: Cast.Cast)
		if not cloak.alive then
			return
		end
		slams += 1
		drift()
		local high = height(c.caster)
		now:tell("heavy", { target = c.caster, at = c:floor(c.root.Position), radius = 11 })
		now:push(c.caster, -UP * 110, math.clamp(high / 100, 0.08, 0.6))
		now:wait(math.clamp(high / 100, 0.08, 0.6))
		now:burst({
			at = now:floor(c.root.Position),
			radius = 11,
			damage = 18 + math.min(high, 20) * 0.7,
			push = 16,
			lift = 30,
			slow = 0.6,
			slowTime = 1,
			look = "ring",
		})
		local left = ends - os.clock()
		if slams < 3 and left > 1.5 then
			drift = float(c.caster, 0.88, left)
			if c.slot ~= 0 then
				now:recast(left, drop)
			end
		else
			cloak.stop()
			Status.jump(c.caster, "mantle", 1, 0)
		end
	end
	again(c, MANTLE_TIME, 1, drop)
end

Space["Heaven's Ladle"] = function(c)
	local at = c:spot(50)
	c:tell("ladle", { at = at, radius = 9, time = 2.2, dir = c:flat() })
	c:wait(0.7)
	local lifted = c:enemies(at, 9)
	for _, target in lifted do
		c:push(target, UP * 34, 0.45)
		c:after(0.5, function()
			float(target, 0.92, 0.9)
		end)
	end
	c:wait(1.45)
	for _, target in lifted do
		c:push(target, -UP * 100, 0.16)
	end
	c:wait(0.14)
	c:burst({ at = at, radius = 11, damage = 38, layers = 2, slow = 0.6, slowTime = 1, look = "pour" })
end

local LEASH = 8

Space["Tether Star"] = function(c)
	local target = c:target(50)
	if not target then
		c:tell("miss", { at = c:spot(50) })
		return
	end
	local at = c:at(target)
	local other: Model?
	for _, near in c:enemies(at, 18) do
		if near ~= target then
			other = near
			break
		end
	end
	local middle = if other then (at + c:at(other)) / 2 else at + c:flat() * 5
	c:hit(target, 10)
	if other then
		c:hit(other, 8)
	end
	local bonds: { Cast.Thing } = {}
	-- The star can be struck down: that is how the line is cut.
	local star = c:minion({
		at = middle,
		time = 4,
		health = 6,
		speed = 0,
		size = 1.6,
		fly = 2,
		goal = "stay",
		tag = "star",
		look = "star",
		onEnd = function()
			for _, bond in bonds do
				World.stop(bond, "break")
			end
		end,
	})
	local function tie(body: Model)
		local bond = c:link({
			a = body,
			b = star,
			time = 4,
			length = 60,
			every = 0.1,
			look = "line",
			onTick = function()
				local move = star.at - c:at(body)
				if move.Magnitude > LEASH then
					c:push(body, move.Unit * math.min(38, (move.Magnitude - LEASH) * 8 + 8), 0.1)
				end
			end,
		})
		table.insert(bonds, bond)
		local bound = c:buff({ target = body, time = 4, look = "bound" })
		table.insert(bond.onStop, function()
			bound.stop()
		end)
	end
	tie(target)
	if other then
		tie(other)
	end
end

local GIFT_REST = 4

Space["Pocket Sleeve"] = function(c)
	local due = os.clock() + 0.6
	c:minion({
		at = c:front(3, 3),
		time = 15,
		health = 25,
		speed = 18,
		size = 2.6,
		every = 0.2,
		look = "porter",
		act = function(self: Cast.Thing)
			-- To whoever needs it most, through a door of its own when that is far.
			local needy, least = c.caster, 1.1
			for _, ally in c:allies(c.root.Position, 60) do
				local humanoid = World.living(ally)
				if humanoid and not ally:HasTag("Summon") and humanoid.Health / humanoid.MaxHealth < least then
					needy, least = ally, humanoid.Health / humanoid.MaxHealth
				end
			end
			local move = (c:at(needy) - self.at) * FLAT
			self.data.goal = if move.Magnitude > 4 then c:at(needy) else self.at
			local root = self.model and World.root(self.model)
			if move.Magnitude > 22 and root and os.clock() > (self.data.door or 0) then
				self.data.door = os.clock() + 2
				local to = c:floor(c:at(needy) - move.Unit * 5) + UP * 1.3
				c:tell("hop", { from = self.at, at = to })
				root.CFrame = CFrame.lookAlong(to, move.Unit)
			elseif move.Magnitude < 7 and os.clock() > due then
				due = os.clock() + GIFT_REST
				c:tell("gift", { from = self.at, target = needy, time = 0.4 })
				c:wait(0.4)
				c:mana(14, needy)
				c:guard({ target = needy, time = 4, pool = 18, look = "parcel" })
			end
		end,
	})
end

Space["Lighten Load"] = function(c)
	local friend = c:friend(50)
	c:tell("peel", { target = friend, at = c:at(friend), from = c.root.Position, time = 0.9 })
	c:cleanse(friend)
	lighten(friend, 6)
	c:buff({ target = friend, time = 6, speed = 1.12, look = "light" })
	c:after(0.3, function()
		c:push(friend, UP * 30, 0.2)
		-- the load has to land somewhere
		c:burst({ at = c:floor(c:at(friend) - c:flat() * 4), radius = 5, damage = 10, layers = 2, look = "load" })
	end)
end

Space["Swap Places"] = function(c)
	local friend = c:friend(60)
	if friend == c.caster then
		c:guard({ time = 2, pool = 25, look = "shell" })
		return
	end
	c:tell("cross", { from = c.root.Position, target = friend, at = c:at(friend), time = 0.35 })
	c:wait(0.3)
	local theirs = World.root(friend)
	if not theirs or not World.living(friend) then
		return
	end
	local mine, their = c.root.CFrame, theirs.CFrame
	c.caster:PivotTo(CFrame.new(their.Position) * mine.Rotation)
	friend:PivotTo(CFrame.new(mine.Position) * their.Rotation)
	c:tell("swapped", { from = mine.Position, at = their.Position })
	for _, body in { c.caster, friend } do
		c:guard({ target = body, time = 2.5, pool = 30, look = "shell" })
	end
end

Space["Black Well"] = function(c)
	c:trap({
		at = c:spot(45),
		radius = 6,
		arm = 0.8,
		time = 20,
		look = "disc",
		onTrigger = function(_, trap: Cast.Thing)
			local at = trap.at
			c:zone({
				at = at,
				radius = 13,
				time = 2,
				every = 0.25,
				height = 14,
				look = "well",
				onTick = function(target: Model)
					local move = (c:at(target) - at) * FLAT
					local near = math.clamp(1 - move.Magnitude / 13, 0, 1)
					c:hit(target, 2 + 4 * near, { layers = 0, look = "drain" })
					c:pull(target, at + UP * 2, 16 + 14 * near, 0.25)
				end,
				onEnd = function()
					c:burst({ at = at, radius = 6, damage = 12, layers = 2, lift = 26, look = "shut" })
				end,
			})
		end,
	})
end

return Space

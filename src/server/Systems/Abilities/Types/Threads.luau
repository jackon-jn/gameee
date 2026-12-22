--!strict
-- What each Threads ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Every thread joins two ends and carries a golden bead: the bead can be struck by a weapon, a shot or a blast, and then
-- the thread is cut. Layers of Snag on a tied body make its bead tougher and the pull on it stronger.
local Players = game:GetService("Players")

local Harm = require(script.Parent.Parent.Parent.Combat.Harm)
local Cast = require(script.Parent.Parent.Cast)
local Status = require(script.Parent.Parent.Status)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Threads: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- Shared pieces -------------------------------------------------------------------------------------------------------------

type Tie = {
	a: any, -- Model, Thing or point
	b: any,
	time: number,
	length: number?,
	target: Model?, -- the foe at one end; its Snag makes the thread tougher
	health: number?, -- of the bead (8)
	bead: number?, -- where on the thread the bead sits, 0..1 (0.5)
	look: string?,
	onTick: (() -> ())?, -- ten times a second
	onCut: (() -> ())?, -- somebody cut it, or it was pulled too far
}

local function tie(c: Cast, spec: Tie): Cast.Thing
	local link: Cast.Thing? = nil -- its first tick comes while it is still being made
	local bead: Cast.Thing? = nil
	local cut = false
	local snags = if spec.target then c:layers(spec.target) else 0
	local function place(): Vector3?
		local to = if link then link.data.to :: Vector3? else nil
		-- Cast keeps the middle and the far end up to date.
		return if link and to then to + (link.at - to) * 2 * (1 - (spec.bead or 0.5)) else nil
	end
	local made = c:link({
		a = spec.a,
		b = spec.b,
		time = spec.time,
		length = spec.length or 50,
		every = 0.1,
		look = spec.look or "thread",
		onTick = function()
			local at = place()
			local root = if bead and bead.model then bead.model.PrimaryPart else nil
			if at and root then
				root.CFrame = CFrame.new(at)
			end
			if link and spec.onTick then
				spec.onTick()
			end
		end,
		onEnd = function(snapped: boolean)
			if bead then
				World.stop(bead)
			end
			if (cut or snapped) and spec.onCut then
				spec.onCut()
			end
		end,
	})
	link = made
	bead = c:minion({
		at = c.root.Position,
		time = spec.time + 0.2,
		health = (spec.health or 8) * (1 + 0.5 * snags),
		speed = 0,
		size = 1.8,
		goal = "stay",
		tag = "bead",
		look = "bead",
		onEnd = function(minion: Cast.Thing)
			local humanoid = minion.model and minion.model:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health <= 0 then
				cut = true
				World.stop(made, "break")
			end
		end,
	})
	return made
end

-- Draws a body along a thread; every Snag on it makes the pull stronger.
local function tug(c: Cast, target: Model, to: Vector3, speed: number, time: number)
	local strong = 1 + 0.12 * c:layers(target)
	c:pull(target, to, speed * strong, time)
end

-- The first solid thing the aim meets: something to tie to.
local function anchor(c: Cast, range: number): Vector3?
	local hit = World.ray(c.root.Position + UP, c:dir() * range)
	return if hit then hit.Position else nil
end

local function person(model: Model): boolean
	return Players:GetPlayerFromCharacter(model) ~= nil
end

-- Nothing to tie to: a loose end drops from the hand and the key is ready again at once.
local function loose(c: Cast)
	c:tell("loose", { target = c.caster })
	c:cooldown(1)
end

local wrapped: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- weapons with a thread round them hit weaker, until when

Harm.filter(function(attacker, _, damage)
	if attacker and (wrapped[attacker] or 0) > os.clock() then
		damage *= 0.6
	end
	return damage
end)

-- 1-7 ------------------------------------------------------------------------------------------------------------------------------

Threads["Stitching Needle"] = function(c)
	local strung: { Model } = {}
	c:shot({
		speed = 125,
		range = 80,
		radius = 1.2,
		damage = 12,
		through = 2,
		look = "needle",
		onHit = function(target: Model)
			table.insert(strung, target)
			tie(c, {
				a = if #strung > 1 then strung[#strung - 1] else c.caster,
				b = target,
				time = 3,
				length = 90,
				target = target,
			})
		end,
		onEnd = function()
			if #strung == 0 then
				return
			end
			c:recast(3, function(again)
				-- Two or more are sewn together; one alone comes to the needle.
				local sum, n = Vector3.zero, 0
				for _, target in strung do
					if World.living(target) then
						sum += again:at(target)
						n += 1
					end
				end
				if n == 0 then
					return
				end
				local middle = if n > 1 then sum / n else again:front(5)
				again:tell("tug", { target = again.caster, at = middle })
				for _, target in strung do
					if World.living(target) then
						tug(again, target, middle, 80, 0.25)
						again:hit(target, 9, { slow = 0.6, slowTime = 1 })
					end
				end
			end)
		end,
	})
end

-- A swing in two halves, so that a cut line can drop you in the middle of it.
Threads["Wall Line"] = function(c)
	local point = anchor(c, 48)
	if not point then
		return loose(c)
	end
	local move = (point - c.root.Position) * FLAT
	local far = math.clamp(move.Magnitude - 2, 6, 34)
	local dir = if move.Magnitude > 0.5 then move.Unit else c:flat()
	local cut = false
	tie(c, {
		a = c.caster,
		b = point,
		time = 0.62,
		length = 70,
		onCut = function()
			cut = true
		end,
	})
	c:dash({ dir = dir, distance = far * 0.45, time = 0.22, up = 16, look = "swing" })
	if cut then
		return
	end
	c:dash({
		dir = dir,
		distance = far * 0.55,
		time = 0.24,
		up = 12,
		damage = 20,
		push = 42,
		lift = 12,
		radius = 4.5,
		stopOnHit = true,
		look = "kick",
	})
end

local HIGH = 15 -- how high the load hangs

Threads["Hanging Load"] = function(c)
	local spot = c:spot(40)
	local dir = c:flat()
	local link: Cast.Thing
	local done = false
	c:tell("load", { at = spot, dir = dir, time = 0.35, radius = 5 })
	link = tie(c, {
		a = spot + UP * (HIGH + 12),
		b = spot + UP * HIGH,
		time = 20,
		health = 12,
		bead = 0.8,
		look = "hang",
		onCut = function()
			-- Cut by somebody else: it just drops where it hangs.
			if not done then
				done = true
				c:tell("drop", { at = spot, radius = 5, dir = dir })
				c:wait(0.3)
				c:burst({ at = spot, radius = 5, damage = 12, look = "crash" })
			end
		end,
	})
	c:recast(20, function(again)
		if done or not link.alive then
			return
		end
		done = true
		World.stop(link)
		again:tell("swing", { at = spot, dir = dir, time = 0.5, radius = HIGH })
		again:wait(0.38)
		again:burst({
			at = spot + UP * 2,
			radius = 6,
			damage = 34,
			layers = 2,
			push = dir * 46 + UP * 14,
			look = "crash",
		})
	end)
end

local ROUNDS = {
	{ at = 0, radius = 8, damage = 7 },
	{ at = 0.42, radius = 11, damage = 9 },
	{ at = 0.86, radius = 14.5, damage = 14 },
}

-- Three circles, each wider. Too close to the middle nothing hits.
Threads["Spinning Weight"] = function(c)
	for i, round in ROUNDS do
		c:after(round.at, function()
			c:tell("round", { target = c.caster, radius = round.radius, time = 0.4, amount = i })
			local tied = 0
			for _, target in c:enemies(c.root.Position, round.radius) do
				if
					((c:at(target) - c.root.Position) * FLAT).Magnitude > 4
					and c:hit(target, round.damage, { push = 8 }) > 0
				then
					if i == 3 and tied < 3 then
						tied += 1
						wrapped[target] = os.clock() + 1
						c:tell("wrap", { target = target, time = 1 })
						tie(c, { a = c.caster, b = target, time = 1, target = target })
					end
				end
			end
		end)
	end
end

Threads["Fisher's Cast"] = function(c)
	local spot = c:spot(38)
	local from = c.root.Position + UP * 2
	local time = 0.85
	c:tell("net", { from = from, at = spot, time = time, radius = 8 })
	c:wait(time)
	local caught = 0
	for _, target in c:enemies(spot + UP * 2, 8) do
		if caught >= 5 then
			break
		end
		if c:hit(target, 10, { slow = 0.55, slowTime = 3 }) > 0 then
			caught += 1
			c:tell("netted", { target = target, time = 3 })
			local heavy = person(target)
			tie(c, {
				a = c.caster,
				b = target,
				time = 3,
				length = 70,
				target = target,
				onTick = function()
					-- Beasts are hauled in; fighters are only slowed, and a dash dies in the net.
					local root = World.root(target)
					if not root then
						return
					elseif heavy then
						local pace = root.AssemblyLinearVelocity * FLAT
						if pace.Magnitude > 26 then
							c:push(target, pace.Unit * 8, 0.12)
						end
					elseif (c.root.Position - root.Position).Magnitude > 9 then
						tug(c, target, c.root.Position, 11, 0.12)
					end
				end,
				onCut = function()
					Status.speed(target, c.name, 1, 0.1)
				end,
			})
		end
	end
end

local BOW = { half = 5.5, wait = 0.4, away = 28 }

-- A taut line across your back. Whoever leans into it is thrown the way it points: you first, then anybody.
Threads["Bowstring Leap"] = function(c)
	local dir = c:flat()
	local side = dir:Cross(UP)
	local middle = c.root.Position - dir * 2.2
	local floor = c:floor(middle)
	local a, b = floor + side * BOW.half + UP * 2.6, floor - side * BOW.half + UP * 2.6
	local line: Cast.Thing
	local rest: { [Model]: number } = { [c.caster] = os.clock() + 1.6 }
	line = tie(c, {
		a = a,
		b = b,
		time = 7,
		bead = 0.24,
		look = "bow",
		onTick = function()
			for _, body in World.around(c.caster, middle, BOW.half + 1, "all") do
				local move = c:at(body) - middle
				if
					math.abs(move:Dot(dir)) < 1.7
					and math.abs(move:Dot(side)) < BOW.half
					and (rest[body] or 0) < os.clock()
					and not body:HasTag("Summon")
				then
					rest[body] = os.clock() + 1.8
					c:tell("draw", { at = middle, dir = dir, time = 0.3, radius = BOW.half })
					c:after(0.3, function()
						if line.alive then
							c:tell("loosed", { at = middle, dir = dir, target = body, radius = BOW.half })
							if World.hostile(c.caster, body) then
								c:hit(body, 12, { look = "hit" })
							end
							c:push(body, dir * 70 + UP * 30, 0.28)
						end
					end)
				end
			end
		end,
	})
	c:tell("draw", { at = middle, dir = dir, time = BOW.wait, radius = BOW.half })
	c:wait(BOW.wait)
	if not line.alive then
		c:tell("loose", { target = c.caster }) -- cut while leaning: only a stumble
		return
	end
	c:tell("loosed", { at = middle, dir = dir, target = c.caster, radius = BOW.half })
	c:dash({ dir = dir, distance = BOW.away, time = 0.4, up = 30, damage = 15, push = 26, radius = 4, look = "leap" })
end

Threads["Cat's Cradle"] = function(c)
	c:guard({
		time = 0.5,
		ranged = false,
		front = true,
		once = true,
		look = "cradle",
		onBlock = function(attacker: Model?)
			if attacker and World.living(attacker) then
				c:tell("caught", { target = attacker, time = 1, from = c.caster })
				c:hit(attacker, 12, { layers = 2, stun = 1, look = "" })
				tie(c, { a = c.caster, b = attacker, time = 1, target = attacker })
			end
		end,
	})
end

-- 8-14 ----------------------------------------------------------------------------------------------------------------------------

Threads["Silk Cocoon"] = function(c)
	Status.speed(c.caster, c.name, 0.03, 3)
	local guard = c:guard({ time = 3, keep = 0.25, look = "cocoon" })
	c:recast(2.9, function(again)
		if not guard.alive then
			return
		end
		guard.stop(true)
		Status.speed(again.caster, again.name, 1, 0.1)
		local foe = again:enemies(again.root.Position, 16)[1]
		if foe then
			again:tell("wrapping", { from = again.caster, to = foe, target = foe, time = 1.2 })
			if again:hit(foe, 16, { layers = 2, root = 1, slow = 0.6, slowTime = 2 }) > 0 then
				tie(again, { a = again.caster, b = foe, time = 2, target = foe })
			end
		end
	end)
end

-- Three stitches over six seconds. The thread runs to the friend, or to a pin in the floor when you mend yourself.
Threads["Healing Stitch"] = function(c)
	local friend = c:friend(30)
	local alone = friend == c.caster
	local link = tie(c, {
		a = if alone then c:floor(c:front(3)) + UP * 0.4 else c.caster,
		b = friend,
		time = 6.2,
		length = 30,
		health = 12,
	})
	c:every(2, 3, function(i)
		if not link.alive then
			return false
		end
		c:tell("stitch", { target = friend, amount = i })
		c:heal(friend, if alone then 7 else 10)
		return nil
	end)
end

Threads["Fighting Kite"] = function(c)
	local ends = os.clock() + 8
	local kite = c:minion({ at = c:front(5), time = 8, health = 24, speed = 15, fly = 8, size = 3.4, look = "kite" })
	local diving = false
	c:every(0.2, 40, function()
		if not kite.alive then
			return false
		end
		-- It rides ahead of you, where you can see it: a helper left alone would hang behind your back.
		if not diving then
			kite.data.goal = (c.root.CFrame * CFrame.new(5, 0, -13)).Position
		end
		return nil
	end)
	tie(c, {
		a = c.caster,
		b = kite,
		time = 8,
		length = 90,
		bead = 0.4,
		onCut = function()
			World.stop(kite, "break")
		end,
	})
	local function dive(again: Cast)
		local root = kite.model and kite.model.PrimaryPart
		if not (kite.alive and root) then
			return
		end
		local to = again:spot(45)
		local from = root.Position
		diving = true
		again:tell("dive", { from = from, at = to, time = 0.5, radius = 5 })
		again:after(1.1, function()
			if kite.alive and ends - os.clock() > 0.6 then
				again:recast(ends - os.clock(), dive)
			end
		end)
		again:every(0.05, 11, function(i)
			if not kite.alive then
				return false
			end
			local k = (i - 1) / 10
			local at = from:Lerp(to + UP * 1.5, k * k)
			root.CFrame = CFrame.lookAlong(at, (to - from).Unit)
			kite.data.goal = at -- holds the helper's own walk still
			if k >= 1 then
				again:burst({ at = to, radius = 5, damage = 13, look = "peck" })
				local floor = again:floor(again.root.Position)
				-- The string that whipped down leaves a cold line.
				again:zone({
					at = floor,
					to = to,
					radius = 1.4,
					time = 2.4,
					every = 0.5,
					damage = 3,
					layers = 0,
					look = "scar",
				})
				diving = false
			end
			return nil
		end)
	end
	c:recast(8, dive)
end

local LIMBS = 8

-- Eight long limbs: every blow of yours is echoed by three of them. Each blow you take cuts one off and slows you.
Threads["Eight Loom Arms"] = function(c)
	local limbs, ready = LIMBS, 0
	c:count(tostring(limbs))
	c:buff({
		time = 10,
		every = 0.1,
		look = "limbs",
		onHit = function(target: Model, _: number, kind: string)
			if kind ~= "weapon" or ready > os.clock() then
				return
			end
			ready = os.clock() + 0.3
			local n = 0
			for _, other in c:enemies(c:at(target), 11) do
				if n < 3 and n < limbs then
					n += 1
					c:tell("limb", { to = other, target = c.caster, amount = n })
					c:hit(other, 6, { look = "hit" })
				end
			end
		end,
		onHurt = function()
			if limbs > 0 then
				limbs -= 1
				c:count(tostring(limbs))
				c:tell("lost", { target = c.caster, amount = limbs })
			end
		end,
		onTick = function()
			Status.speed(c.caster, c.name, 0.8 + 0.05 * limbs, 0.3)
			-- Limbs find holds: walking into a wall climbs it.
			local humanoid = World.living(c.caster)
			local way = if humanoid then humanoid.MoveDirection else Vector3.zero
			if limbs > 2 and way.Magnitude > 0.1 and World.ray(c.root.Position, way.Unit * 3) then
				c:push(c.caster, UP * 24 + way.Unit * 4, 0.14)
			end
		end,
		onEnd = function()
			c:count(nil)
		end,
	})
end

Threads["Grandmother's Weave"] = function(c)
	local dir = c:flat()
	local at = c:floor(c:front(6))
	local rest: { [Model]: number } = {}
	local wall = c:wall({
		at = at,
		dir = dir,
		length = 15,
		height = 9,
		thick = 1.2,
		time = 6,
		health = 45,
		look = "weave",
		onShot = function(shot: Cast.Shot)
			if World.hostile(shot.caster, c.caster) then
				c:tell("soft", { thing = nil, at = shot.at, dir = dir })
				c:turn(shot, -shot.velocity * 0.6, c.caster)
			end
		end,
	})
	c:every(0.1, 60, function()
		if not wall.alive then
			return false
		end
		-- A friend who jumps into the cloth is thrown up by it.
		for _, friend in c:allies(at + UP * 3, 9) do
			local humanoid, move = World.living(friend), c:at(friend) - at
			local near = math.abs(move:Dot(dir)) < 3 and math.abs(move:Dot(dir:Cross(UP))) < 8
			if
				humanoid
				and near
				and humanoid.FloorMaterial == Enum.Material.Air
				and (rest[friend] or 0) < os.clock()
			then
				rest[friend] = os.clock() + 1.2
				c:tell("soft", { at = c:at(friend), dir = dir })
				c:push(friend, UP * 62, 0.24)
			end
		end
		return nil
	end)
end

local MOST_KNOTS = 6

-- Each blow given or taken ties a knot. Untie the cord (press again) and the next ability carries them all.
Threads["Knot Record"] = function(c)
	local knots = 0
	local function knot()
		if knots < MOST_KNOTS then
			knots += 1
			c:count(tostring(knots))
			c:tell("knot", { target = c.caster, amount = knots })
		end
	end
	local buff = c:buff({
		time = 10,
		look = "cord",
		onHit = function()
			knot()
		end,
		onHurt = function()
			knot()
		end,
		onEnd = function()
			c:count(nil)
		end,
	})
	c:recast(10, function(again)
		buff.stop()
		if knots == 0 then
			return
		end
		again:tell("untie", { target = again.caster, amount = knots })
		again:mana(knots * 4)
		local ready: Cast.Buff
		ready = again:buff({
			time = 6,
			power = 1 + 0.12 * knots,
			look = "ready",
			onHit = function(_: Model, _: number, kind: string)
				if kind == "ability" then
					again:after(0.3, ready.stop)
				end
			end,
		})
	end)
end

local ROPE = 11

-- A ring of straw rope. Monsters cannot cross it at all; people step over it and are only held up a moment.
Threads["Sacred Rope"] = function(c)
	local at = c:floor(c.root.Position)
	local beat = 0
	c:zone({
		at = at,
		radius = ROPE + 2,
		time = 6,
		every = 0.12,
		look = "rope",
		onEnter = function(target: Model)
			if person(target) then
				c:slow(target, 0.6, 1)
				c:add(target, 1)
			end
		end,
		onTick = function(target: Model)
			if not person(target) and not target:HasTag("Summon") then
				local way = (c:at(target) - at) * FLAT
				local out = if way.Magnitude > 0.1 then way.Unit else c:flat()
				c:push(target, out * (if way.Magnitude < ROPE - 1 then 46 else 26), 0.14)
			end
		end,
		onBeat = function()
			beat += 1
			if beat % 8 == 1 then
				for _, friend in c:allies(at, ROPE) do
					c:cleanse(friend)
				end
			end
		end,
	})
end

-- Pulls on what somebody else made: a guard first, then whatever stands near the aim. Its yarn becomes your mana.
Threads["Loose End"] = function(c)
	local target = c:target(42)
	local made: Cast.Thing? = nil
	for _, thing in c:find(nil, c.aim, 9) do
		if World.hostile(c.caster, thing.owner) and thing.tag ~= "bead" then
			made = thing
			break
		end
	end
	local source: any = target or (made and made.at)
	if not source then
		return loose(c)
	end
	c:tell("unravel", { from = source, target = c.caster, time = 0.4 })
	c:wait(0.4)
	local opened = false
	if target and not c:unseen(target) then
		opened = c:breakGuard(target)
		c:hit(target, 10, { slow = 0.7, slowTime = 1 })
	end
	if not opened and made and made.alive then
		World.stop(made, "break")
		opened = true
	end
	c:mana(if opened then 30 else 10)
	c:tell("yarn", { target = c.caster, amount = if opened then 2 else 1 })
end

-- 15-20 -------------------------------------------------------------------------------------------------------------------------

Threads["Listening Web"] = function(c)
	local at = c:floor(c.root.Position)
	c:zone({
		at = at,
		radius = 17,
		time = 12,
		every = 0.4,
		height = 4,
		look = "web",
		onEnter = function(target: Model)
			c:add(target, 1)
			c:tell("twitch", { target = target, at = at })
		end,
		onTick = function(target: Model)
			c:reveal(target)
		end,
		onAlly = function(target: Model)
			if target == c.caster then
				Status.speed(c.caster, c.name, 1.45, 0.6)
			end
		end,
	})
end

-- Floats after one foe. Whoever stays calm slips out of it; every leap or dash draws the bow tighter.
Threads["Soft Ribbon"] = function(c)
	c:shot({
		speed = 26,
		range = 75,
		radius = 1.8,
		home = c:target(60) or true,
		turn = 2,
		damage = 8,
		look = "silk",
		onHit = function(target: Model)
			local pulls, wild = 0, false
			c:tell("bow", { target = target, time = 3 })
			tie(c, {
				a = c:floor(c:at(target)) + UP * 0.3,
				b = target,
				time = 3,
				length = 60,
				target = target,
				onTick = function()
					local root = World.root(target)
					local pace = if root then root.AssemblyLinearVelocity else Vector3.zero
					local now = pace.Y > 14 or (pace * FLAT).Magnitude > 30
					if now and not wild and pulls < 4 then
						pulls += 1
						c:tell("tighten", { target = target, amount = pulls })
					end
					wild = now
				end,
			})
			c:after(3, function()
				if pulls > 0 and World.living(target) then
					c:tell("tighten", { target = target, amount = 4 })
					c:rooted(target, math.min(1, 0.3 * pulls))
				end
			end)
		end,
	})
end

-- A wooden doll that swings when you swing. The threads are the weak spot, and so are your slow feet.
Threads["Puppet Hands"] = function(c)
	local at = c:spot(25)
	local doll = c:minion({ at = at, time = 12, health = 45, speed = 0, size = 4, goal = "stay", look = "puppet" })
	local ready = 0
	local swings = c.caster:GetAttributeChangedSignal("Attack"):Connect(function()
		if doll.alive and ready < os.clock() then
			ready = os.clock() + 0.25
			local foe = c:enemies(doll.at, 9)[1]
			c:tell("mimic", { at = doll.at, to = foe, thing = nil, dir = c:flat() })
			if foe then
				c:hit(foe, 9, { push = 8, look = "hit" }, doll.at)
			end
		end
	end)
	table.insert(doll.onStop, function()
		swings:Disconnect()
		Status.speed(c.caster, c.name, 1, 0.1)
	end)
	Status.speed(c.caster, c.name, 0.75, 12)
	tie(c, {
		a = c.caster,
		b = doll,
		time = 12,
		length = 42,
		bead = 0.6,
		look = "strings",
		onCut = function()
			World.stop(doll, "break")
		end,
	})
	c:tell("mimic", { at = at, dir = c:flat() })
	c:burst({ at = at + UP * 2, radius = 6, damage = 10, look = "" })
end

-- One stroke through every thread you own. The longer it was tied, the harder both ends whip back.
Threads["Knot Breaker"] = function(c)
	local ties = c:find("link", nil, nil, true)
	local snagged = {}
	for _, target in c:enemies(c.root.Position, 40) do
		if c:layers(target) > 0 and not c:unseen(target) then
			table.insert(snagged, target)
		end
	end
	c:tell("glow", { target = c.caster, time = 0.8 })
	for _, link in ties do
		c:tell("warn", { at = link.at, time = 0.8 })
	end
	c:wait(0.8)
	c:tell("chop", { target = c.caster })
	local struck: { [Model]: boolean } = {}
	for _, link in ties do
		if link.alive then
			local age = os.clock() - link.born
			c:tell("lash", { from = link.at, to = link.data.to })
			World.stop(link, "break")
			for _, tip in { link.data.a, link.data.b } :: { any } do
				if typeof(tip) == "Instance" and not struck[tip :: Model] then
					struck[tip :: Model] = true
					c:hit(
						tip :: Model,
						math.min(34, 14 + 5 * age),
						{ layers = 0, lift = 14, slow = 0.6, look = "whip" }
					)
				end
			end
		end
	end
	-- Snag alone leaves short ends on a body: they lash too, weaker.
	for _, target in snagged do
		if not struck[target] then
			local layers = c:take(target)
			if layers > 0 then
				c:hit(target, 5 + 4 * layers, { layers = 0, look = "whip" })
			end
		end
	end
end

-- A thread hangs by the friend for eight seconds. They take it by jumping into it; then it lifts them to you.
Threads["Thread From Heaven"] = function(c)
	local friend = c:friend(60)
	local own = friend == c.caster
	local foot =
		c:floor(c:at(friend) + (if own then c:flat() * 2 else (c.root.Position - c:at(friend)).Unit * FLAT * 2.5))
	local link: Cast.Thing
	local taken = false
	local function grab()
		taken = true
		c:cleanse(friend)
		c:tell("lifted", { target = friend, time = 0.6 })
		if own then
			c:push(friend, UP * 52, 0.3)
		else
			local from, to = c:at(friend), c:front(4) + UP * 0.5
			c:every(0.03, 21, function(i)
				local k = (i - 1) / 20
				if World.living(friend) then
					local way = c.root.CFrame.LookVector * FLAT
					local at = from:Lerp(to, k) + UP * 9 * math.sin(k * math.pi)
					local here = c:at(friend)
					if World.ray(here, at - here) then
						return false -- a wall or roof is in the way: they drop here
					end
					friend:PivotTo(CFrame.lookAlong(at, way.Unit))
				end
				return nil
			end)
		end
		c:guard({ target = friend, time = 4, pool = 30, look = "veil" })
		c:after(0.7, function()
			World.stop(link, "go")
		end)
	end
	link = tie(c, {
		a = foot + UP * 46,
		b = foot + UP * 2,
		time = 8,
		health = 14,
		bead = 0.86,
		look = "heaven",
		onTick = function()
			local humanoid = World.living(friend)
			if taken or not humanoid or os.clock() - link.born < 0.5 then
				return
			end
			local near = ((c:at(friend) - foot) * FLAT).Magnitude < 5
			-- Who is not a player has no jump key: they simply take it.
			if near and (own or not person(friend) or humanoid.FloorMaterial == Enum.Material.Air) then
				grab()
			end
		end,
	})
end

return Threads

--!strict
-- What each Mirrors ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- Every mirror is a wall with the tag "mirror": its bright front turns shots and blows, one hit on the dull back breaks it.
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

type Cast = Cast.Cast

local Mirrors: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MOST_BOUNCES = 3 -- bounces that still add damage to an own shot
local BOUNCE_GAIN = 1.35

type Pane = {
	length: number?,
	height: number?,
	time: number?,
	solid: boolean?,
	look: string?,
	raised: number?, -- studs above the ground
}

local function flatUnit(move: Vector3, other: Vector3): Vector3
	local flat = move * FLAT
	return if flat.Magnitude > 0.1 then flat.Unit else other
end

local function isPlayer(target: Model): boolean
	return Players:GetPlayerFromCharacter(target) ~= nil
end

-- What a mirror does with a shot. Friends' shots pass its back and leave its face toward the nearest enemy, stronger;
-- enemy shots that meet the face come back as yours, those that meet the back go on and break it.
local function reflect(c: Cast, shot: Cast.Shot, wall: Cast.Thing)
	local dir = wall.data.dir :: Vector3
	local friend = not World.hostile(shot.caster, c.caster)
	local speed = shot.velocity.Magnitude
	if shot.velocity:Dot(dir) >= 0 then
		if friend then
			shot.at += shot.velocity.Unit * 2.5 -- one-way glass, also when it is solid
		end
		return
	end
	local way = shot.velocity - 2 * shot.velocity:Dot(dir) * dir
	if friend then
		for _, target in World.around(c.caster, wall.at, 45) do
			local to = c:at(target) - shot.at
			if not target:HasTag("Summon") and to:Dot(dir) > 0 then
				way = to
				break
			end
		end
		if shot.bounced < MOST_BOUNCES then
			shot.damage *= BOUNCE_GAIN
		end
	end
	shot.home = nil
	c:turn(shot, way.Unit * speed, if friend then nil else c.caster)
	c:tell("flash", { at = shot.at, dir = dir, radius = wall.radius })
end

-- Raises a mirror with its foot at `at`, its bright face toward `dir`.
local function mirror(c: Cast, at: Vector3, dir: Vector3, pane: Pane): Cast.Thing
	local length, height, time = pane.length or 4, pane.height or 6.5, pane.time or 3
	local wall = c:wall({
		at = at + UP * (pane.raised or 0),
		dir = dir,
		length = length,
		height = height,
		thick = 0.8,
		time = time,
		health = 1,
		solid = pane.solid == true,
		tag = "mirror",
		look = pane.look or "pane",
		onShot = function(shot: Cast.Shot, met: Cast.Thing)
			reflect(c, shot, met)
		end,
	})
	wall.at += UP * height / 2
	wall.radius = math.max(length, height) / 2
	if wall.model then
		-- Blows on the bright side do nothing to it.
		c:guard({ time = time, target = wall.model, front = true, look = "" })
	end
	-- An enemy with a Glint shines in every mirror, hidden or not.
	c:every(1, math.floor(time), function()
		if not wall.alive then
			return false
		end
		for _, target in c:enemies(wall.at, 35) do
			if target:GetAttribute("Hidden") and c:layers(target) > 0 then
				c:reveal(target)
			end
		end
		return true
	end)
	return wall
end

local function own(c: Cast, at: Vector3, radius: number): { Cast.Thing }
	return c:find("mirror", at, radius, true)
end

local function face(wall: Cast.Thing): Vector3
	return wall.data.dir :: Vector3
end

-- Nothing solid between two points.
local function clear(from: Vector3, to: Vector3): boolean
	return World.ray(from, to - from) == nil
end

-- Light in the eyes: monsters stand lost, players are slowed (and their own screen whitens).
local function dazzle(c: Cast, target: Model, time: number)
	c:slow(target, 0.5, time)
	if not isPlayer(target) then
		c:stun(target, math.min(time, 1.2))
	end
	c:tell("dazzle", { target = target, time = time })
end

Mirrors["Skipping Glint"] = function(c)
	c:shot({ from = c:front(2) - UP * 0.6, speed = 95, range = 120, radius = 1.3, damage = 11, look = "glint" })
end

Mirrors["Standing Glass"] = function(c)
	local ends = os.clock() + 8
	local spec: Pane = { length = 13, height = 10, time = 8, solid = true, look = "standing" }
	local wall = mirror(c, c:floor(c:front(8)), c:flat(), spec)
	c:recast(7.5, function(again)
		if wall.alive then
			c:stop(wall, "moved")
			spec.time = math.max(1, ends - os.clock())
			mirror(c, again:spot(28), again:flat(), spec)
		end
	end)
end

-- Out of the own mirror nearest to where you look; without one, a second pane opens there.
Mirrors["Through the Glass"] = function(c)
	local goal = c:spot(25)
	local out: Cast.Thing? = nil
	for _, wall in own(c, goal, 9) do
		if (wall.at - c.root.Position).Magnitude < 32 then
			out = wall
			break
		end
	end
	local way = c:flat()
	mirror(c, c:floor(c:front(2.5)), -way, { time = 1.1, look = "door" })
	local exit = out or mirror(c, goal, way, { time = 1.6, look = "door" })
	c:guard({ time = 0.35, melee = false, look = "" })
	c:hide(0.25)
	c:wait(0.12)
	local to = exit.at + face(exit) * 2.5
	c:blink(c:floor(to) + UP * 3, "step")
	c:burst({ at = to, radius = 5, damage = 8, look = "" })
end

-- The fist comes out of the mirror nearest to the enemy; without one a small pane opens at their blind side.
Mirrors["Round the Corner"] = function(c)
	local target = c:target(45)
	local at = if target then c:at(target) else c:spot(18) + UP * 3
	local from: Vector3
	local wall = own(c, at, 16)[1]
	if wall then
		from = wall.at
	else
		local side = c:flat():Cross(UP)
		from = at + side * 6.5
		mirror(c, c:floor(from), -side, { length = 3.4, height = 6, time = 1.2 })
	end
	c:tell("ready", { from = c:front(0.5, 2.4), at = from, dir = (at - from).Unit })
	c:wait(0.16)
	local way = flatUnit(at - from, c:flat())
	c:line({
		from = from,
		to = at + way * 3,
		width = 2.6,
		damage = if wall then 19 else 15,
		push = way * 34,
		look = "fist",
	})
end

Mirrors["Ground Flash"] = function(c)
	local target = c:target(50)
	local hand = c:front(1.5)
	local eyes = if target then c:at(target) + UP * 1.5 else c:spot(30) + UP * 3
	-- Straight, or over a mirror that sees both of you.
	local over: Vector3? = nil
	for _, wall in own(c, eyes, 35) do
		if clear(hand, wall.at) and clear(wall.at, eyes) and (eyes - wall.at):Dot(face(wall)) > 0 then
			over = wall.at
			break
		end
	end
	c:tell("stripe", { from = hand, over = over, at = eyes })
	if target and (over or clear(hand, eyes)) then
		c:hit(target, if over then 14 else 9)
		dazzle(c, target, 2)
	end
end

-- Four plates, one shot each. Blades pass.
Mirrors["Heart Guard"] = function(c)
	local friend = c:friend(40)
	local left = 4
	local guard: Cast.Guard
	guard = c:guard({
		time = 8,
		target = friend,
		melee = false,
		reflect = true,
		look = "plates",
		onBlock = function(attacker)
			left -= 1
			c:tell("plate", { target = friend, from = if attacker then c:at(attacker) else nil, left = left })
			if left <= 0 then
				guard.stop()
			end
		end,
	})
end

Mirrors["Show It Itself"] = function(c)
	c:guard({
		time = 0.6,
		front = true,
		once = true,
		reflect = true,
		look = "handmirror",
		onBlock = function(attacker)
			if attacker then
				c:hit(attacker, 14, { layers = 2, stun = 0.8, look = "froze" })
			end
		end,
	})
end

-- Three pieces of bad luck: the next dash stumbles, the next blow is dull, the next heal is halved.
Mirrors["Cracked Luck"] = function(c)
	local target = c:target(45)
	if not target then
		return
	end
	local root = World.root(target)
	local humanoid = World.living(target)
	if not root or not humanoid or c:hit(target, 10, { look = "crack" }) <= 0 then
		return
	end
	c:mark(target, "CrackedLuck", 7)
	c:tell("luck", { target = target, time = 7 })
	local function spent(what: string)
		c:tell("unlucky", { target = target, what = what })
	end
	local dull: Cast.Buff
	dull = c:buff({
		time = 7,
		target = target,
		power = 0.5,
		look = "",
		onHit = function()
			dull.stop()
			spent("blow")
		end,
	})
	local tripped, soured, last = false, false, humanoid.Health
	c:every(0.1, 70, function()
		if not root.Parent or humanoid.Health <= 0 then
			return false
		end
		if not tripped and (root.AssemblyLinearVelocity * FLAT).Magnitude > 42 then
			tripped = true
			c:slow(target, 0.5, 1.2)
			c:rooted(target, 0.4)
			c:hit(target, 8, { look = "" })
			spent("dash")
		end
		local gain = humanoid.Health - last
		if not soured and gain >= 3 and World.hostile(c.caster, target) then
			soured = true
			humanoid.Health = math.max(1, humanoid.Health - gain / 2)
			spent("heal")
		end
		last = humanoid.Health
		return not (tripped and soured)
	end)
end

-- A kick off a pane, up to three in a row; every one lands harder.
Mirrors["Springing Pane"] = function(c)
	local function spring(now: Cast, step: number)
		local way = now:flat()
		mirror(
			now,
			now:floor(now.root.Position - way * 1.5),
			way,
			{ length = 4, height = 4.5, time = 2.5, look = "spring" }
		)
		now:dash({ dir = way, distance = 20, time = 0.38, up = 24, radius = 3, look = "leap" })
		now:burst({
			at = now:front(2),
			radius = 4.5 + step,
			damage = 9 + 5 * step,
			push = 16 + 8 * step,
			lift = 8 + 4 * step,
			look = if step >= 3 then "kickBig" else "kick",
		})
		if step < 3 then
			now:recast(1.8, function(again)
				spring(again, step + 1)
			end)
		end
	end
	spring(c, 1)
end

-- Every mirror that sees the spot sends its ray there; so does the one between your palms.
Mirrors["Gathered Sun"] = function(c)
	local at = c:spot(48)
	local eyes = at + UP * 1.5
	if #own(c, eyes, 45) == 0 then
		local side = c:flat():Cross(UP)
		for _, k in { -1, 1 } do
			local foot = c:floor(c.root.Position + side * k * 9 + c:flat() * 3)
			mirror(c, foot, flatUnit(at - foot, c:flat()), { time = 4.5 })
		end
	end
	local from: { Vector3 } = {}
	for _, wall in own(c, eyes, 45) do
		if #from < 6 and clear(wall.at + (eyes - wall.at).Unit * 1.5, eyes) then
			table.insert(from, wall.at)
		end
	end
	local rays = 1 + #from
	c:tell("rays", { at = at, from = from, time = 3.4 })
	c:wait(0.4)
	c:zone({ at = at, radius = 6.5, time = 3, every = 0.3, damage = math.min(1.4 + rays * 0.8, 5), look = "sunspot" })
end

-- A slow lantern beam from left to right. What it finds stays unmasked; copies and summons crack.
Mirrors["Demon Glass"] = function(c)
	local ahead = c:flat()
	local found: { [Model]: boolean } = {}
	c:tell("sweep", { dir = ahead, time = 1.6, angle = 90, radius = 42 })
	c:every(0.1, 16, function(i)
		local dir = CFrame.Angles(0, math.rad(45 - 90 * i / 16), 0):VectorToWorldSpace(ahead)
		c:cone({
			range = 42,
			angle = 16,
			dir = dir,
			look = "",
			each = function(target: Model)
				if found[target] then
					return
				end
				found[target] = true
				c:reveal(target)
				if target:HasTag("Summon") then
					c:hit(target, 30, { look = "crack" })
					return
				end
				c:hit(target, 8, { layers = 2, look = "" })
				c:silence(target, if isPlayer(target) then 0.8 else 1.5)
				c:mark(target, "Unmasked", 6)
				c:tell("unmasked", { target = target, time = 6 })
				c:every(0.5, 12, function()
					c:reveal(target)
					return true
				end)
			end,
		})
		return true
	end)
end

-- Mercy passed from glass to glass: it grows with every mirror, and everyone on its way takes a little.
Mirrors["Passed Mercy"] = function(c)
	local friend = c:friend(60)
	local to = c:at(friend)
	local start = c:front(2)
	local stops: { Vector3 } = {}
	for _, wall in own(c, start, 45) do
		if #stops < 4 then
			table.insert(stops, wall.at)
		end
	end
	if #stops == 0 then
		local middle = (start + to) / 2 + c:flat():Cross(UP) * 9 + c:flat() * 5
		local wall = mirror(c, c:floor(middle), flatUnit((start + to) / 2 - middle, c:flat()), { time = 3 })
		table.insert(stops, wall.at)
	end
	table.insert(stops, to)
	local amount = 14
	local healed: { [Model]: boolean } = { [friend] = true }
	local from = start
	for i, stop in stops do
		local last = i == #stops
		local goal = if last then c:at(friend) else stop
		local time = math.clamp((goal - from).Magnitude / 65, 0.12, 0.6)
		c:tell("mercy", { from = from, at = goal, time = time, size = i })
		c:wait(time)
		local a, b = from, goal
		local way = b - a
		local function near(model: Model, gap: number): boolean
			local p = c:at(model)
			local t = math.clamp((p - a):Dot(way) / math.max(way:Dot(way), 0.01), 0, 1)
			return (a + way * t - p).Magnitude < gap
		end
		for _, ally in c:allies((a + b) / 2, way.Magnitude / 2 + 4) do
			if not healed[ally] and near(ally, 5) then
				healed[ally] = true
				c:heal(ally, amount * 0.5, "mercyHeal")
			end
		end
		for _, enemy in c:enemies((a + b) / 2, way.Magnitude / 2 + 3) do
			if not enemy:HasTag("Summon") and near(enemy, 3) then
				amount *= 0.75
				c:tell("soak", { target = enemy })
				break
			end
		end
		if not last then
			amount += 7
			c:tell("flash", { at = goal, radius = 3 })
		end
		from = goal
	end
	c:heal(friend, amount, "mercyHeal")
end

Mirrors["Honest Answer"] = function(c)
	local strong: Model?, weak: Model? = nil, nil
	local most, least = -1, math.huge
	for _, target in c:enemies(c.root.Position, 70) do
		local humanoid = World.living(target)
		if humanoid and not target:HasTag("Summon") then
			if humanoid.Health > most then
				strong, most = target, humanoid.Health
			end
			if humanoid.Health < least then
				weak, least = target, humanoid.Health
			end
		end
	end
	for _, ally in c:allies(c.root.Position, 40) do
		c:buff({ time = 8, target = ally, power = 1.1, look = "answered" })
	end
	c:tell("question", { at = c:front(4) })
	local seen: { [string]: Model? } = { strongest = strong, weakest = if weak ~= strong then weak else nil }
	for what, target in seen do
		if target then
			c:reveal(target)
			c:add(target, 1)
			c:slow(target, 0.7, 1.5)
			c:tell(what, { target = target, time = 8 })
			c:every(0.5, 16, function()
				c:reveal(target)
				return true
			end)
		end
	end
end

-- A pool with the moon in it. Monsters come to look; whoever steps in sinks, then is thrown out.
Mirrors["Grasp the Moon"] = function(c)
	local at = c:spot(24)
	local pool = c:trap({
		at = at,
		radius = 5.5,
		arm = 0.6,
		time = 16,
		look = "moonpool",
		onTrigger = function()
			for _, target in c:enemies(at, 6.5) do
				local time = if isPlayer(target) then 1 else 1.8
				c:stun(target, time)
				c:tell("sink", { target = target, at = at, time = time })
				c:after(time, function()
					c:hit(target, 20, { layers = 2, lift = 34, look = "" }, at)
				end)
			end
			c:after(1.8, function()
				c:tell("moonrise", { at = at, radius = 6 })
			end)
		end,
	})
	c:every(0.5, 32, function()
		if not pool.alive then
			return false
		end
		for _, target in c:enemies(at, 24) do
			local humanoid = World.living(target)
			if humanoid and not isPlayer(target) and not target:HasTag("Summon") then
				humanoid:MoveTo(at)
			end
		end
		return true
	end)
end

Mirrors["Mirror of Deeds"] = function(c)
	c:guard({
		time = 2,
		front = true,
		look = "deeds",
		onBlock = function()
			c:tell("deed", { at = c:front(3) })
		end,
		onEnd = function(_: boolean, soaked: number)
			c:cone({
				range = 24,
				angle = 80,
				damage = math.clamp(10 + soaked, 10, 45),
				push = 20 + math.min(soaked, 30),
				layers = if soaked > 0 then 2 else 1,
				look = if soaked > 0 then "answerBig" else "answer",
			})
		end,
	})
end

Mirrors["Hall of Panes"] = function(c)
	local at = c:spot(26)
	c:tell("hall", { at = at, radius = 15, time = 8 })
	for i = 1, 8 do
		c:after((i - 1) * 0.06, function()
			local out = CFrame.Angles(0, math.rad(45 * i), 0).LookVector
			mirror(c, c:floor(at + out * 15), -out, { length = 6, height = 9.5, time = 8 })
		end)
	end
	-- One glint wanders between the panes for as long as two of them stand.
	c:every(0.8, 9, function(i)
		local panes = own(c, at, 18)
		if #panes < 2 then
			return false
		end
		local a = panes[i * 3 % #panes + 1]
		local b = panes[(i * 3 + math.ceil(#panes / 2)) % #panes + 1]
		if a ~= b then
			c:line({ from = a.at, to = b.at, width = 3, damage = 6, look = "wander" })
		end
		return true
	end)
end

-- The enemy's own reflection, pulled out of the glass. It lives on their Glints, and they break it easily.
Mirrors["Other Self"] = function(c)
	local target = c:target(45)
	if not target then
		return
	end
	local glints = c:layers(target)
	local at = c:at(target)
	local foot = c:floor(at:Lerp(c.root.Position, 0.45))
	c:hit(target, 10, { look = "pulled" })
	local copy = c:minion({
		at = foot,
		time = 10,
		health = 30 + 12 * glints,
		speed = 16,
		size = 4,
		goal = "enemy",
		tag = "copy",
		every = 0.9,
		look = "copy",
		act = function(minion: Cast.Thing, near: Model?)
			if near and (c:at(near) - minion.at).Magnitude < 8 then
				c:hit(near, 9, { push = 12, look = "copyHit" }, minion.at)
			end
		end,
	})
	local body = copy.model
	if not body then
		return
	end
	c:tell("other", { target = target, part = body.PrimaryPart, time = 10, from = at })
	local humanoid = World.living(body)
	c:buff({
		time = 10,
		target = body,
		look = "",
		onHurt = function(attacker, damage)
			if attacker == target and humanoid and humanoid.Health > 0 then
				humanoid.Health -= damage
			end
		end,
	})
end

-- The front throws shots back and every weapon hit lands twice; from behind you are only glass.
Mirrors["Mirror Stance"] = function(c)
	c:guard({ time = 8, front = true, melee = false, reflect = true, look = "" })
	local humanoid = World.living(c.caster)
	c:buff({
		time = 8,
		look = "stance",
		onHit = function(target, damage, kind)
			if kind == "weapon" then
				c:after(0.14, function()
					c:hit(target, math.clamp(damage * 0.4, 4, 12), { look = "second" })
				end)
			end
		end,
		onHurt = function(attacker, damage)
			local to = if attacker then c:at(attacker) - c.root.Position else Vector3.zero
			if to:Dot(c.root.CFrame.LookVector) < 0 and humanoid and humanoid.Health > damage + 1 then
				humanoid.Health -= damage
				c:tell("back", { at = c.root.Position - c.root.CFrame.LookVector })
			end
		end,
	})
end

-- Jewels on a net, each one holding all the others: a hit on one enemy below is a weaker hit on every other.
Mirrors["Endless Jewels"] = function(c)
	local at, radius = c:spot(40), 14
	local jewels: { Cast.Thing } = {}
	local net = c:zone({ at = at, radius = radius, time = 8, every = 1, damage = 3, height = 18, look = "net" })
	for i = 1, 6 do
		local out = CFrame.Angles(0, math.rad(60 * i), 0).LookVector
		table.insert(
			jewels,
			c:minion({
				at = at + out * radius * 0.85,
				time = 8,
				health = 14,
				speed = 0,
				fly = 10,
				size = 2,
				goal = "stay",
				tag = "jewel",
				look = "jewel",
				onEnd = function()
					for _, jewel in jewels do
						if jewel.alive then
							return
						end
					end
					c:stop(net)
				end,
			})
		)
	end
	c:burst({ at = at, radius = radius, damage = 10, look = "netfall" })
	local echoing = false
	c:buff({
		time = 8,
		look = "",
		onHit = function(target, damage)
			if echoing or not net.alive or (c:at(target) - at).Magnitude > radius + 3 then
				return
			end
			local lit = 0
			for _, jewel in jewels do
				lit += if jewel.alive then 1 else 0
			end
			echoing = true
			for _, other in c:enemies(at, radius) do
				if other ~= target then
					c:hit(other, math.clamp(damage * 0.08 * lit, 2, 12), { layers = 0, look = "echo" })
				end
			end
			echoing = false
			c:tell("echoes", { at = at, from = c:at(target), radius = radius })
		end,
	})
end

-- A place turned the wrong way round: what flies out on one side flies in on the other, and it is yours now.
Mirrors["Backward World"] = function(c)
	local at, radius = c:spot(42), 14
	c:tell("invert", { at = at, radius = radius, time = 1.4 })
	c:wait(1.4)
	local center = at + UP * 3
	c:zone({
		at = center,
		radius = radius,
		time = 4,
		every = 0.5,
		damage = 3,
		slow = 0.6,
		slowTime = 0.8,
		look = "backward",
		onShot = function(shot: Cast.Shot, zone: Cast.Thing)
			shot.seen[zone] = nil
			local out = (shot.at - center) * FLAT
			if out.Magnitude > radius * 0.8 and out:Dot(shot.velocity) > 0 and shot.bounced < 5 then
				local hostile = World.hostile(shot.caster, c.caster)
				c:tell("wrap", { from = shot.at, at = shot.at - out * 1.9 })
				shot.at -= out * 1.9
				c:turn(shot, shot.velocity, if hostile then c.caster else nil)
			end
		end,
		onEnd = function()
			c:burst({ at = at, radius = radius, damage = 22, layers = 2, lift = 18, look = "rightway" })
		end,
	})
end

return Mirrors

--!strict
-- What each Spirit ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
-- The companion is a small zone made as "Paper Crane": it follows the caster, or waits where it was sent.
-- Most abilities happen where it is (`where`).
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)

type Cast = Cast.Cast
type Thing = Cast.Thing
type Buff = Cast.Buff
type Guard = Cast.Guard

local Spirit: { [string]: (Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local CANDLES = 7
-- What the understudy can play again from its own place.
local REPEATS = {
	["Borrowed Fist"] = true,
	["Offering Bowl"] = true,
	["Noisy Guest"] = true,
	["Lantern Mouth"] = true,
	["Drowned Hands"] = true,
	["Clay Watchman"] = true,
	["Door Guards"] = true,
	["Unwanted Lodger"] = true,
	["Night Parade"] = true,
}

local echoes: { [any]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any -- casts played again, and from where

-- The companion -----------------------------------------------------------------------------------------------------------

local function beside(c: Cast): Vector3
	return (c.root.CFrame * CFrame.new(3.6, 0, 1.5)).Position
end

local function out(c: Cast): Thing?
	local friend = c.mem.friend :: Thing?
	return if friend and friend.alive and not friend.host then friend else nil
end

-- Where the companion is, on the ground.
local function where(c: Cast): Vector3
	local away = out(c)
	return c:floor(echoes[c] or (away and away.at + UP) or beside(c))
end

local function gone(c: Cast): boolean
	return (c.mem.gone or 0) > os.clock()
end

-- Whoever carries Haunt near the companion gets touched, harder for each layer.
local function haunt(c: Cast)
	local at = where(c)
	for _, target in c:enemies(at, 15) do
		local layers = c:layers(target)
		if layers > 0 then
			c:tell("reach", { from = at + UP * 2.5, at = c:at(target), target = target })
			c:hit(target, 2 + layers, { layers = 0, look = "touch" }, at)
			return
		end
	end
end

-- A wisp stays where something the caster beat went down.
local function watch(c: Cast, time: number): Buff
	return c:buff({
		time = time,
		look = "",
		onHit = function(target: Model)
			local humanoid = target:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				return
			end
			local fare = c:like("Ferryman's Fare")
			fare:zone({ at = fare:floor(c:at(target)) + UP * 2, radius = 1, time = 25, tag = "wisp", look = "wisp" })
		end,
	})
end

local function comeHome(c: Cast)
	if gone(c) then
		return
	end
	local old = c.mem.friend :: Thing?
	if old and old.alive then
		if old.host then
			return
		end
		c.mem.friend = nil
		c:stop(old, "left")
	end
	local crane = c:like("Paper Crane")
	local seen = c.mem.seen :: Buff?
	if seen then
		seen.stop()
	end
	c.mem.seen = watch(crane, 120)
	c.mem.friend = crane:zone({
		host = c.caster,
		radius = 1.5,
		time = 120,
		every = 1.2,
		tag = "companion",
		look = "companion",
		onBeat = function()
			haunt(crane)
		end,
	})
end

-- Leaves the companion at a place for a while; it comes home by itself.
local function leave(c: Cast, at: Vector3, time: number)
	local old = c.mem.friend :: Thing?
	c.mem.friend = nil
	if old then
		c:stop(old, "left")
	end
	local crane = c:like("Paper Crane")
	local friend: Thing
	friend = crane:zone({
		at = c:floor(at),
		radius = 1.5,
		time = time,
		every = 1.2,
		tag = "companion",
		look = "waiting",
		onBeat = function()
			haunt(crane)
		end,
		onEnd = function()
			if c.mem.friend == friend and c.root.Parent then
				comeHome(c)
			end
		end,
	})
	c.mem.friend = friend
end

-- The companion is inside something else for a while: no swaps, no far casts.
local function away(c: Cast, time: number)
	local old = c.mem.friend :: Thing?
	c.mem.friend = nil
	c.mem.gone = os.clock() + time
	if old then
		c:stop(old, "left")
	end
	c:after(time + 0.05, function()
		comeHome(c)
	end)
end

Cast.ticking.Spirit = function(c)
	if not c.mem.friend or not c.mem.friend.alive then
		comeHome(c)
	end
end

Cast.casting.Spirit = function(c)
	if not c.mem.friend or not c.mem.friend.alive then
		comeHome(c)
	end
	local study = c.mem.study :: Thing?
	if study and study.alive and REPEATS[c.name] then
		c.mem.study = nil
		local at, dir = study.at, c:flat()
		c:after(1.5, function()
			c:stop(study, "played")
			local stand = Instance.new("Part")
			stand.Size = Vector3.one
			stand.Transparency = 1
			stand.Anchored = true
			stand.CanCollide = false
			stand.CanQuery = false
			stand.CFrame = CFrame.lookAlong(at + UP * 3, dir)
			stand.Parent = workspace
			task.delay(16, stand.Destroy, stand)
			local again = c:like(c.name)
			again.root = stand
			again.power = c.power * 0.5
			echoes[again] = at + UP
			Spirit[c.name](again)
		end)
	end
end

-- Haunt makes every spirit blow land harder, and every blow lights a candle.
Cast.rules.Spirit = function(c, target, damage, hit)
	if hit.look ~= "touch" and os.clock() - (c.mem.lit or 0) > 0.25 and (c.mem.candles or 0) < CANDLES then
		c.mem.lit = os.clock()
		c.mem.candles = (c.mem.candles or 0) + 1
		local last = c:like("Last Candle")
		last:tell("candle", { number = c.mem.candles, target = c.caster })
		last:count(`{c.mem.candles}/{CANDLES}`)
	end
	return damage * (1 + 0.05 * c:layers(target))
end

-- Enemies along a line, through walls.
local function along(c: Cast, a: Vector3, b: Vector3, width: number): { Model }
	local way, list = b - a, {}
	for _, target in c:enemies((a + b) / 2, way.Magnitude / 2 + width) do
		local p = c:at(target)
		local k = math.clamp((p - a):Dot(way) / math.max(way:Dot(way), 0.01), 0, 1)
		if ((p - a - way * k) * FLAT).Magnitude <= width + 1 and math.abs(p.Y - (a + way * k).Y) < 7 then
			table.insert(list, target)
		end
	end
	return list
end

local function airborne(body: Model): boolean
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local root = body.PrimaryPart
	return humanoid ~= nil and root ~= nil and not root.Anchored and math.abs(root.AssemblyLinearVelocity.Y) > 8
end

-- Abilities ---------------------------------------------------------------------------------------------------------------

-- 1 A paper bird that can be swatted. Where it lands the companion waits; the next press calls it back.
Spirit["Paper Crane"] = function(c)
	local from = c:floor(c.root.Position + c:flat() * 3)
	local goal = c:floor(c:spot(45))
	local old = c.mem.friend :: Thing?
	c.mem.friend = nil
	c.mem.gone = os.clock() + 3
	if old then
		c:stop(old, "left")
	end
	local function fly(start: Vector3, to: () -> Vector3, all: boolean, done: () -> ())
		local cut: { [Model]: boolean } = {}
		local any = false
		c:minion({
			at = start,
			time = 3,
			health = 1,
			size = 2.4,
			fly = 2,
			speed = 42,
			goal = "stay",
			tag = "crane",
			look = "crane",
			every = 0.1,
			act = function(bird: Thing)
				local at = to()
				bird.data.goal = at
				for _, target in c:enemies(bird.at, 4) do
					if not cut[target] and (all or not any) then
						cut[target], any = true, true
						c:hit(target, 11, { look = "cut" }, bird.at)
					end
				end
				if ((bird.at - at) * FLAT).Magnitude < 2 then
					bird.data.landed = true
					c:stop(bird, "landed")
				end
			end,
			onEnd = function(bird: Thing)
				c.mem.gone = 0
				if bird.data.landed or bird.ends <= os.clock() then
					done()
				else
					comeHome(c) -- swatted down
					c:cooldown(4)
				end
			end,
		})
	end
	fly(
		from,
		function()
			return goal
		end,
		false,
		function()
			leave(c, goal, 8)
			c:recast(8, function()
				local friend = out(c)
				if friend then
					local at = friend.at
					c.mem.friend = nil
					c.mem.gone = os.clock() + 3
					c:stop(friend, "left")
					fly(
						at,
						function()
							return c.root.Position
						end,
						true,
						function()
							comeHome(c)
						end
					)
				end
			end)
		end
	)
end

-- 2 Your fist, then a great arm from where the companion stands, at the same enemy.
Spirit["Borrowed Fist"] = function(c)
	c:cone({ range = 8.5, angle = 80, damage = 10, push = 10, look = "punch" })
	local at = where(c) + UP * 3
	local target = c:target(26)
	local move = if target and not echoes[c] then (c:at(target) - at) * FLAT else c:flat()
	local dir = if move.Magnitude > 1 then move.Unit else c:flat()
	c:tell("rear", { at = at, dir = dir, time = 0.4 })
	c:wait(0.4)
	c:line({ from = at, to = at + dir * 17, width = 3.4, damage = 15, push = 48, lift = 16, look = "arm" })
end

-- 3 One helping for each guest, two when the companion sits with them. One kick ends it.
Spirit["Offering Bowl"] = function(c)
	local fed: { [Model]: boolean } = {}
	c:minion({
		at = c:floor(c:front(4.5)),
		time = 10,
		health = 1,
		size = 2,
		speed = 0,
		goal = "stay",
		tag = "bowl",
		look = "bowl",
		every = 0.3,
		act = function(bowl: Thing)
			for _, ally in c:allies(bowl.at, 7) do
				if not fed[ally] then
					fed[ally] = true
					local twice = (where(c) - bowl.at).Magnitude < 12 and not gone(c)
					c:tell("share", { from = bowl.at, target = ally })
					c:heal(ally, 20)
					if twice then
						c:after(0.7, function()
							c:tell("share", { from = bowl.at, target = ally })
							c:heal(ally, 20)
						end)
					end
				end
			end
		end,
	})
end

-- 4 A rattle first, then everything loose flies. Real small parts near by make it faster.
Spirit["Noisy Guest"] = function(c)
	local at = where(c)
	c:tell("rattle", { at = at, radius = 10, time = 0.5 })
	c:wait(0.5)
	local loose = 0
	for _, part in workspace:GetPartBoundsInRadius(at, 14) do
		if part.Size.Magnitude < 6 and part.Transparency < 1 and not part:FindFirstAncestorWhichIsA("Model") then
			loose += 1
		end
	end
	c:zone({ at = at, radius = 10, time = 4, every = if loose >= 5 then 0.35 else 0.5, damage = 5, look = "racket" })
end

-- 5 You and the companion change places. When it is at your side it runs ahead first.
Spirit["Trade Places"] = function(c)
	local friend = out(c)
	local from = c:floor(c.root.Position)
	local to = if friend then c:floor(friend.at + UP) else c:floor(c:spot(20))
	c:tell("swap", { from = from + UP * 3, to = to + UP * 3, at = to, time = 0.3 })
	c:wait(0.3)
	from = c:floor(c.root.Position)
	to = c:blink(to, "crossed")
	leave(c, from, 6)
	for _, at in { from, c:floor(to) } do
		c:burst({ at = at, radius = 7, damage = 11, push = 16, layers = 2, look = "ringing" })
	end
end

-- 6 Half a second in which one blow, on you or on friends beside the companion, is caught.
Spirit["Catching Hand"] = function(c)
	local list = { c.caster }
	for _, ally in c:allies(where(c), 9) do
		if ally ~= c.caster then
			table.insert(list, ally)
		end
	end
	local open: { Guard } = {}
	for _, body in list do
		table.insert(
			open,
			c:guard({
				target = body,
				time = 0.5,
				once = true,
				look = "ready",
				onBlock = function(attacker: Model?, _, ranged: boolean)
					for _, guard in open do
						guard.stop()
					end
					c:tell("caught", { target = body, at = c:at(body), from = attacker and c:at(attacker) })
					if attacker then
						c:hit(attacker, 14, { layers = 2, look = "crumpled" })
						if not ranged then
							c:stun(attacker, 0.8)
						end
					end
				end,
			})
		)
	end
end

-- 7 Five seconds on its back. Another press: you hop off and the beast runs on, straight ahead.
Spirit["Painted Beast"] = function(c)
	away(c, 5)
	local ride: Buff
	ride = c:buff({
		time = 5,
		speed = 1.9,
		jump = 1.4,
		look = "mount",
		onHurt = function()
			ride.stop()
			c:tell("thrown", { at = c.root.Position })
		end,
	})
	c:recast(5, function(again: Cast)
		if not ride.alive then
			return
		end
		ride.stop()
		local dir = again:flat()
		c:push(c.caster, dir * -14 + UP * 34, 0.16)
		c:shot({
			from = c.root.Position + dir * 4,
			dir = dir,
			speed = 58,
			range = 60,
			radius = 3.4,
			damage = 26,
			through = 9,
			push = 44,
			lift = 26,
			layers = 2,
			look = "stampede",
		})
	end)
end

-- 8 Up to three wisps go into the coin; what it buys goes to one friend.
Spirit["Ferryman's Fare"] = function(c)
	local friend = c:friend(45)
	local wisps = 0
	local coin = c.root.Position + UP * 5
	for _, wisp in c:find("wisp", c.root.Position, 80, true) do
		if wisps < 3 then
			wisps += 1
			c:tell("drift", { from = wisp.at, at = coin })
			c:stop(wisp, "taken")
		end
	end
	c:tell("coin", { at = coin, target = friend, number = wisps, time = 0.7 })
	c:wait(0.7)
	-- ponytail: mana instead of a shorter cooldown; the engine can not read another player's cooldowns.
	c:mana(10 + 15 * wisps, friend)
	c:tell("paid", { target = friend, number = wisps })
end

-- 9 A lantern that waits. The companion can carry it to another place once.
Spirit["Lantern Mouth"] = function(c)
	local lantern: Thing
	local function put(at: Vector3)
		local armed = os.clock() + 0.6
		local fresh = true
		lantern = c:minion({
			at = at,
			time = 18,
			health = 1,
			size = 2.4,
			fly = 3.4,
			speed = 0,
			goal = "stay",
			tag = "lantern",
			look = "lantern",
			every = 0.15,
			act = function(mouth: Thing)
				local target = c:enemies(mouth.at - UP * 3, 5.5)[1]
				if fresh and target and os.clock() >= armed then
					fresh = false
					c:tell("lick", { from = mouth.at, target = target, at = c:at(target), time = 0.8 })
					c:hit(target, 14, { layers = 2 }, mouth.at)
					c:stun(target, 0.8)
					c:after(0.85, function()
						c:stop(mouth, "fed")
					end)
				end
			end,
		})
	end
	put(c:floor(c:spot(26)))
	c:recast(12, function(again: Cast)
		if lantern.alive then
			c:stop(lantern, "moved")
			put(again:floor(again:spot(40)))
		end
	end)
end

-- 10 Still water with hands in it. In the air nobody can hold you.
Spirit["Drowned Hands"] = function(c)
	local at = where(c)
	c:tell("ripples", { at = at, radius = 10, time = 0.5 })
	c:wait(0.5)
	local held: { [Model]: boolean } = {}
	c:zone({
		at = at,
		radius = 10,
		time = 3,
		every = 0.3,
		look = "water",
		onTick = function(target: Model)
			if airborne(target) then
				return
			end
			c:slow(target, 0.5, 0.5)
			local haunted = c:layers(target) > 0
			c:hit(target, 2.5, { layers = if haunted then 0 else 1, look = "" })
			if haunted and not held[target] then
				held[target] = true
				c:rooted(target, 0.6)
				c:tell("held", { target = target, at = c:floor(c:at(target)), time = 0.6 })
			end
		end,
	})
end

-- 11 A giant that stands in the way.
Spirit["Clay Watchman"] = function(c)
	local at = where(c)
	c:tell("heave", { at = at, radius = 6 })
	c:burst({ at = at, radius = 7, damage = 14, push = 30, lift = 18, look = "" })
	c:wait(0.15)
	c:wall({
		at = at,
		dir = c:flat(),
		length = 6,
		thick = 4,
		height = 12,
		time = 12,
		health = 140,
		tag = "watchman",
		look = "watchman",
		onBreak = function()
			c:tell("crumble", { at = at })
		end,
	})
end

-- 12 A straight gate: friends pass and are armoured, enemies are thrown back to the side they came from.
Spirit["Door Guards"] = function(c)
	local at = c:floor(c.root.Position + c:flat() * 11)
	local dir = c:flat()
	local side = dir:Cross(UP) * 8
	local last: { [Model]: number } = {}
	c:tell("gate", { at = at, dir = dir, from = at - side, to = at + side, time = 6 })
	c:zone({
		at = at - side,
		to = at + side,
		radius = 2.6,
		height = 12,
		time = 6,
		every = 0.1,
		look = "",
		onTick = function(target: Model)
			if os.clock() - (last[target] or 0) < 0.8 then
				return
			end
			last[target] = os.clock()
			local way = if (c:at(target) - at):Dot(dir) >= 0 then dir else -dir
			c:tell("cross", { at = c:at(target), dir = way })
			c:hit(target, 10, { push = way * 52 + UP * 16 }, c:at(target) - way * 3)
		end,
		onAlly = function(ally: Model)
			if os.clock() - (last[ally] or 0) > 1 then
				last[ally] = os.clock()
				c:buff({ target = ally, time = 4, armour = 0.7, look = "blessed" })
			end
		end,
	})
end

-- 13 The companion waits in your pose; the next spirit ability it knows is played again from there (see `casting`).
Spirit["Understudy"] = function(c)
	local old = c.mem.study :: Thing?
	if old then
		c:stop(old)
	end
	c.mem.study = c:zone({ at = where(c), radius = 1.5, time = 10, tag = "study", look = "study" })
end

-- 14 A monster strikes its own side; a player is only watched.
Spirit["Unwanted Lodger"] = function(c)
	local target = c:target(24) or c:enemies(where(c), 12)[1]
	if not target then
		c:tell("miss", { at = c:front(6) })
		return
	end
	if not echoes[c] then
		away(c, 5)
	end
	c:tell("enter", { from = beside(c), target = target, at = c:at(target) })
	c:hit(target, 10, { layers = 2 })
	c:mark(target, "Lodger", 5)
	c:tell("eyes", { target = target, time = 5 })
	if Players:GetPlayerFromCharacter(target) then
		c:every(0.5, 10, function()
			c:reveal(target)
			return nil
		end)
		return
	end
	c:every(0.9, 5, function()
		if not target.Parent or c:layers(target) == 0 then
			return false
		end
		for _, other in c:enemies(c:at(target), 24) do
			if other ~= target then
				c:tell("betray", { from = c:at(target), at = c:at(other), target = other })
				c:hit(other, 10, { push = 18 }, c:at(target))
				break
			end
		end
		return nil
	end)
end

-- 15 A third of the hurt goes to the one behind you; three blows and it fades.
Spirit["Follower at the Back"] = function(c)
	local friend = c:friend(45)
	local blows = 0
	local guardian: Buff
	guardian = c:buff({
		target = friend,
		time = 6,
		armour = 0.67,
		look = "follower",
		onHurt = function(attacker: Model?)
			blows += 1
			if attacker then
				local root = friend.PrimaryPart
				local move = (c:at(attacker) - c:at(friend)) * FLAT
				local behind = root ~= nil and move.Magnitude > 0.1 and root.CFrame.LookVector:Dot(move.Unit) < 0
				c:tell("warned", { target = friend, from = c:at(attacker), behind = behind })
			end
			if blows >= 3 then
				guardian.stop()
			end
		end,
	})
end

-- 16 One body for ten seconds. Weapon blows reach further, every third sends its ghost ahead; a press steps in the air.
Spirit["Masked Dancer"] = function(c)
	away(c, 10)
	local ends, blows = os.clock() + 10, 0
	c:buff({
		time = 10,
		speed = 1.12,
		look = "dancer",
		onHit = function(target: Model, damage: number, kind: string)
			if kind ~= "weapon" then
				return
			end
			blows += 1
			for _, other in c:enemies(c.root.Position, 13) do
				local move = (c:at(other) - c.root.Position) * FLAT
				if other ~= target and move.Magnitude > 0.1 and move.Unit:Dot(c.root.CFrame.LookVector) > 0.2 then
					c:hit(other, math.min(damage * 0.5, 12), { look = "cut" })
				end
			end
			if blows % 3 == 0 then
				local dir = (c.root.CFrame.LookVector * FLAT).Unit
				c:shot({
					from = c.root.Position + dir * 3,
					dir = dir,
					speed = 70,
					range = 38,
					radius = 3,
					damage = 16,
					through = 5,
					push = 18,
					look = "swing",
				})
			end
		end,
	})
	local function step(again: Cast)
		local left = ends - os.clock()
		if left > 0.3 then
			c:recast(left, step)
			c:dash({ dir = again:flat(), distance = 13, time = 0.22, up = 16, ghost = true, look = "step" })
		end
	end
	c:recast(10, step)
end

-- 17 The body sits, you float off. One hit on the body and you are back in it, hurt.
Spirit["Empty Seat"] = function(c)
	local humanoid = c.caster:FindFirstChildOfClass("Humanoid")
	if not humanoid or c.mem.seated then
		return
	end
	c.mem.seated = true
	local home = c.root.CFrame
	local hip = humanoid.HipHeight
	local run = c:buff({ time = 6, speed = 1.45, jump = 1.4, look = "soul" })
	local safe = c:guard({ time = 6, look = "" })
	humanoid.HipHeight = hip + 2.2
	c:minion({
		at = c:floor(home.Position),
		time = 6,
		health = 1,
		size = 3,
		speed = 0,
		goal = "stay",
		tag = "seat",
		look = "seat",
		onEnd = function(seat: Thing)
			c.mem.seated = nil
			run.stop()
			safe.stop()
			if humanoid.Parent then
				humanoid.HipHeight = hip
			end
			if not c:alive() then
				return
			end
			c:tell("snap", { from = c.root.Position, at = home.Position })
			c.caster:PivotTo(home + UP * 0.3)
			if seat.ends > os.clock() + 0.1 and humanoid.Health > 0 then
				humanoid.Health = math.max(1, humanoid.Health - 15)
			end
		end,
	})
	-- Another press slips through a thin wall.
	local function slip(again: Cast)
		if not c.mem.seated then
			return
		end
		c:recast(6, slip)
		local dir = again:flat()
		local from = c.root.Position
		local rays = RaycastParams.new()
		rays.FilterDescendantsInstances = { c.caster }
		rays.RespectCanCollide = true
		local wall = workspace:Raycast(from, dir * 14, rays)
		local far = from + dir * 14
		if wall then
			local back = workspace:Raycast(wall.Position + dir * 8, -dir * 8, rays)
			if not back or back.Instance ~= wall.Instance then
				far = wall.Position - dir * 2 -- too thick
			else
				far = back.Position + dir * 2.5
			end
		end
		c:tell("slip", { from = from, at = far })
		c.caster:PivotTo(CFrame.lookAlong(far, dir))
	end
	c:recast(6, slip)
end

-- 18 The way home, drawn first, then burned. Longer is stronger.
Spirit["Long Way Home"] = function(c)
	local from = if out(c) then where(c) + UP * 3 else c:floor(c:spot(30)) + UP * 3
	c:tell("thread", { from = from, target = c.caster, at = from, time = 0.6 })
	c:wait(0.6)
	local to = c.root.Position
	local far = math.min((to - from).Magnitude, 60)
	c:tell("spear", { from = from, to = to, at = from, time = 0.25 })
	for _, target in along(c, from, to, 3.2) do
		c:hit(target, 13 + 0.35 * far + 3 * c:layers(target), { push = 26, lift = 12 }, from, true)
	end
	comeHome(c)
end

-- 19 The road is announced, then walked. It reaches further each second and never turns.
Spirit["Night Parade"] = function(c)
	local from = where(c)
	local move = (c.aim - from) * FLAT
	local dir = if move.Magnitude > 4 and not echoes[c] then move.Unit else c:flat()
	local to = c:floor(from + dir * 48)
	c:tell("announce", { from = from, to = to, at = from, radius = 5.5, time = 0.8 })
	c:wait(0.8)
	local born = os.clock()
	c:tell("parade", { from = from, to = to, at = from, radius = 5.5, time = 5 })
	c:zone({
		at = from,
		to = to,
		radius = 5.5,
		time = 5,
		every = 0.45,
		look = "",
		onTick = function(target: Model)
			if (c:at(target) - from):Dot(dir) < (os.clock() - born) * 26 + 3 then
				c:hit(target, 6, { push = dir * 24 + UP * 8, layers = 1 }, c:at(target) - dir)
			end
		end,
		onAlly = function(ally: Model)
			c:buff({ target = ally, time = 0.7, speed = 1.3, look = "" })
		end,
	})
end

-- 20 Seven candles, blown out one by one, then both arms of something enormous.
Spirit["Last Candle"] = function(c)
	if (c.mem.candles or 0) < CANDLES then
		c:tell("few", { target = c.caster, number = c.mem.candles or 0 })
		c:cooldown(1)
		c:mana(25)
		return
	end
	c.mem.candles = 0
	c:count(nil)
	c:tell("snuff", { target = c.caster, time = 0.9 })
	c:wait(0.9)
	local at = where(c)
	local dir = c:flat()
	c:tell("matron", { at = at, dir = dir, radius = 20, time = 2.2 })
	for i, side in { 1, -1 } do
		c:wait(if i == 1 then 0.55 else 0.5)
		c:burst({
			at = at,
			radius = 20,
			damage = 25,
			push = dir:Cross(UP) * 34 * side + UP * 16,
			layers = 2,
			look = if i == 1 then "sweepRight" else "sweepLeft",
		})
	end
end

return Spirit

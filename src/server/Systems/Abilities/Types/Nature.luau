--!strict
-- What each Nature ability does. One function per ability, run when the cast leaves the hands (see ../Cast).
local Players = game:GetService("Players")

local Cast = require(script.Parent.Parent.Cast)
local World = require(script.Parent.Parent.World)

local Nature: { [string]: (Cast.Cast) -> () } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local STAGE = 3 -- seconds from sprout to bush, and from bush to tree
local BRUSH_OFF = 45 -- studs a second: a dash or roll shakes a sprout off

local function isPlayer(target: Model): boolean
	return Players:GetPlayerFromCharacter(target) ~= nil
end

-- 1 sprout, 2 bush, 3 tree.
local function stage(plant: Cast.Thing): number
	return if plant.data.grown then 3 else math.min(3, 1 + math.floor((os.clock() - plant.born) / STAGE))
end

-- Fire on the ground next to a plant eats it.
local function burns(c: Cast.Cast, plant: Cast.Thing): boolean
	for _, thing in c:find("fuel", plant.at, plant.radius + 3) do
		if thing.kind == "Fire" then
			c:stop(plant, "burn")
			return true
		end
	end
	return false
end

local function scorch(c: Cast.Cast): (Cast.Shot, Cast.Thing) -> ()
	return function(shot, plant)
		if shot.cast.kind == "Fire" then
			c:stop(plant, "burn")
		end
	end
end

-- Leaves a plant that grows by itself. Everything Reaping, Moss Stag, Forest Lord and the others feed on is one of these.
local function sprout(c: Cast.Cast, at: Vector3, time: number, look: string, prick: number?): Cast.Thing
	return c:zone({
		at = c:floor(at),
		radius = 3.5,
		time = time,
		tag = "plant",
		every = 1,
		look = look,
		onShot = scorch(c),
		onTick = function(target, plant)
			if prick then
				c:hit(target, prick * stage(plant), { layers = 0, look = "prick" }, plant.at)
			end
		end,
		onBeat = function(plant)
			burns(c, plant)
		end,
	})
end

-- The throw that lands on `to` after `time` seconds under `gravity`.
local function lob(from: Vector3, to: Vector3, time: number, gravity: number): Vector3
	return (to - from) / time + UP * (gravity * time / 2)
end

-- Sends monsters somewhere. Players walk where they want.
local function lure(target: Model, to: Vector3)
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if humanoid and not isPlayer(target) then
		humanoid:MoveTo(to)
	end
end

-- A seed on a lazy curve. It takes root where it lands, even on a shoulder.
Nature["Seed Sling"] = function(c)
	local from = c.root.Position + UP * 2
	local aimed = c:target(75)
	local to = if aimed then c:at(aimed) else c.aim
	local throw = lob(from, to, math.clamp((to - from).Magnitude / 70, 0.25, 1), 50)
	c:shot({
		from = from,
		dir = throw.Unit,
		speed = throw.Magnitude,
		gravity = 50,
		radius = 1.5,
		range = 110,
		damage = 9,
		look = "seed",
		onEnd = function(at, _: Cast.Shot, target: Model?)
			if not target then
				sprout(c, at, 14, "sprout", 1)
				return
			end
			c:zone({
				host = target,
				radius = 5,
				time = 7,
				tag = "plant",
				every = 1,
				look = "shoulder",
				onShot = scorch(c),
				onBeat = function(plant)
					local body = target.PrimaryPart
					if body and (body.AssemblyLinearVelocity * FLAT).Magnitude > BRUSH_OFF then
						c:stop(plant, "shake")
						return
					end
					if burns(c, plant) then
						return
					end
					for _, other in c:enemies(plant.at, plant.radius) do
						c:hit(other, stage(plant), { layers = 0, look = "prick" })
					end
				end,
			})
		end,
	})
end

-- A rope from the wrist to the best thing overhead. A tall plant or a wall gives a long swing, open ground a hop.
Nature["Vine Swing"] = function(c)
	local dir = c:flat()
	local ahead = c.root.Position + dir * 18
	local anchor, distance = c.root.Position + dir * 9 + UP * 14, 16
	local rule = RaycastParams.new()
	rule.FilterDescendantsInstances = { c.caster }
	local wall = workspace:Raycast(c.root.Position + UP * 5, dir * 45, rule)
	local plant = c:find("plant", ahead, 24)[1]
	if plant then
		local size = stage(plant)
		anchor, distance = plant.at + UP * (6 + 4 * size), 22 + 5 * size
	elseif wall then
		anchor, distance = wall.Position + UP * 8, math.min(34, wall.Distance + 6)
	end
	c:tell("rope", { target = c.caster, at = anchor, time = 0.5 })
	c:dash({ dir = dir, distance = distance, time = 0.25 + distance / 110, up = 38, look = "swing" })
end

-- One round fruit on a stalk. The longer it hangs, the more it gives.
Nature["Sweet Bloom"] = function(c)
	local fruits: { Cast.Thing } = c.mem.fruits or {}
	c.mem.fruits = fruits
	if #fruits >= 2 then
		c:stop(table.remove(fruits, 1) :: Cast.Thing, "wither")
	end
	local at = c:spot(22)
	local fruit
	fruit = c:minion({
		at = at,
		time = 16,
		health = 12,
		speed = 0,
		size = 3,
		goal = "stay",
		tag = "plant",
		look = "fruit",
		every = 0.25,
		act = function(stalk)
			local age = os.clock() - stalk.born
			if burns(c, stalk) or age < 1 then
				return
			end
			for _, ally in c:allies(stalk.at, 5) do
				local humanoid = ally:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health < humanoid.MaxHealth - 1 then
					local ripe = if stalk.data.grown then 1 else math.min(1, age / 8)
					c:stop(stalk, "pick")
					c:tell("juice", { at = stalk.at, target = ally, scale = ripe })
					c:heal(ally, 14 + 24 * ripe, "")
					return
				end
			end
		end,
		onEnd = function()
			local i = table.find(fruits, fruit)
			if i then
				table.remove(fruits, i)
			end
		end,
	})
	table.insert(fruits, fruit)
end

-- The stalk bends like a bow and throws the body over whoever stands in front.
Nature["Bamboo Vault"] = function(c)
	local foot = c:front(3)
	sprout(c, foot, 8, "bamboo")
	c:dash({ distance = 22, time = 0.42, up = 52, ghost = true, look = "vault" })
	for _ = 1, 12 do
		if c:grounded() then
			break
		end
		c:wait(0.05)
	end
	c:burst({
		at = c:floor(c.root.Position + c:flat() * 2),
		radius = 7,
		damage = 18,
		push = 34,
		lift = 14,
		look = "kick",
	})
end

-- Pretty until somebody steps on it.
Nature["Jaw Flower"] = function(c)
	local flower = c:trap({
		at = c:spot(26),
		radius = 5,
		arm = 0.8,
		time = 25,
		tag = "plant",
		look = "patch",
		onTrigger = function(target, trap)
			local grown = trap.data.grown or os.clock() - trap.born > 10
			c:tell("jaws", { at = trap.at, target = target, radius = if grown then 7 else 5 })
			c:wait(0.12)
			c:hit(target, if grown then 28 else 17, { layers = 2, look = "bite" }, trap.at)
			local held = if grown then 0.8 else 0.5
			c:rooted(target, if isPlayer(target) then held else held * 2)
		end,
	})
	flower.onShot = scorch(c) :: any
end

-- Nothing happens for three seconds. Then the arms get heavy.
Nature["Sleep Pollen"] = function(c)
	local inside: { [Model]: number } = {}
	c:zone({
		at = c:spot(40),
		radius = 11,
		time = 6,
		look = "haze",
		onShot = function(shot, zone)
			if shot.cast.kind == "Wind" or shot.cast.kind == "Fire" then
				c:stop(zone, "clear")
			end
		end,
		onTick = function(target)
			local since = inside[target] or os.clock()
			inside[target] = since
			local time = os.clock() - since
			if time >= 3 then
				if not c:marked(target, "drowsy") then
					c:tell("drowsy", { target = target, time = 1.2 })
				end
				c:mark(target, "drowsy", 1.1)
				c:slow(target, 0.6, 0.8)
				c:hit(target, 3, { look = "" })
			elseif time < 0.1 then
				c:hit(target, 3, { look = "" })
			end
		end,
		onLeave = function(target)
			inside[target] = nil
		end,
		onBeat = function(zone)
			burns(c, zone)
		end,
	})
end

-- Sap holds the blade that struck the bark.
Nature["Sticky Bark"] = function(c)
	c:guard({
		time = 1,
		ranged = false,
		once = true,
		look = "bark",
		onBlock = function(attacker)
			if attacker then
				c:tell("sap", { target = attacker, from = c.root.Position })
				c:hit(attacker, 9, { layers = 2, look = "" })
				c:stun(attacker, if isPlayer(attacker) then 0.8 else 1.4)
			end
		end,
	})
end

-- A shrub with a smile. It stays one as long as you do not move.
Nature["Leaf Face"] = function(c)
	local spot = c.root.Position
	c:hide(8)
	local shrub: Cast.Buff
	shrub = c:buff({
		time = 8,
		every = 0.25,
		look = "shrub",
		onTick = function()
			local moved = ((c.root.Position - spot) * FLAT).Magnitude > 1.5
			if moved or not c.caster:GetAttribute("Hidden") then
				task.defer(function()
					shrub.stop()
				end)
				return
			end
			c:heal(c.caster, 0.8, "")
		end,
		onEnd = function()
			c:reveal(c.caster)
		end,
	})
end

-- A thorned cable goes out empty and comes back with somebody.
Nature["Bramble Reel"] = function(c)
	local target = c:target(42)
	if not target then
		c:tell("lash", { from = c.root.Position, at = c:spot(34), time = 0.35 })
		return
	end
	c:tell("lash", { from = c.root.Position, at = c:at(target), target = target, time = 0.75 })
	c:wait(0.14)
	if c:hit(target, 11, { layers = 2 }) == 0 then
		return
	end
	c:wait(0.12)
	if isPlayer(target) then
		local home = (c.root.Position - c:at(target)) * FLAT
		c:pull(target, c:at(target) + home.Unit * math.min(9, home.Magnitude), 40, 0.25)
	else
		c:pull(target, c:front(5), 75, 0.5)
	end
end

-- Light feet, and a garden behind them.
Nature["Flower Crown"] = function(c)
	local friend = c:friend(50)
	local crown: Cast.Buff
	crown = c:buff({
		target = friend,
		time = 10,
		speed = 1.15,
		every = 2,
		look = "crown",
		onTick = function()
			sprout(c, c:at(friend), 8, "flowers")
		end,
		onHurt = function(_, damage)
			if damage >= 15 then
				crown.stop()
			end
		end,
	})
end

-- The prints point away from where you went, and simple minds believe them.
Nature["Wrong Way Prints"] = function(c)
	local away = c:flat()
	local at = c:floor(c.root.Position)
	c:tell("prints", { at = at, dir = away, time = 8 })
	c:zone({
		at = at,
		radius = 32,
		time = 8,
		look = "misled",
		onEnter = function(target)
			c:tell("lost", { target = target, time = 2 })
			c:add(target, 1)
		end,
		onTick = function(target)
			lure(target, at + away * 60)
			c:mark(target, "misled", 0.8)
			c:slow(target, 0.85, 0.8)
		end,
	})
	c:push(c.caster, away * -46, 0.2)
end

-- Pulled from the plant nearest to the aim, or from under your own feet.
Nature["Screaming Root"] = function(c)
	local at = c:floor(c:front(4))
	local plant = c:find("plant", c:spot(45), 12, true)[1]
	if plant then
		at = c:floor(plant.at)
		c:stop(plant, "pull")
	end
	c:tell("mandrake", { at = at, radius = 14, time = 1.3 })
	c:wait(0.22)
	c:burst({
		at = at,
		radius = 14,
		damage = 16,
		look = "scream",
		each = function(target)
			c:silence(target, 1.5)
			c:stun(target, if isPlayer(target) then 0.6 else 1)
		end,
	})
end

-- It does not fight. It goes to whoever is worst off and walks them out.
Nature["Moss Stag"] = function(c)
	-- Beside its caller, not between them and the camera.
	local home, best = c.root.Position + c:flat() * 3 + c:flat():Cross(Vector3.yAxis) * 7, 0
	for _, plant in c:find("plant", c.root.Position, 50, true) do
		if stage(plant) > best then
			home, best = plant.at, stage(plant)
		end
	end
	local carried: Model? = nil
	c:minion({
		at = home,
		time = 15,
		health = 40,
		speed = 20,
		size = 4,
		every = 0.5,
		look = "stag",
		act = function(stag)
			local worst, share = nil, 0.95
			for _, ally in c:allies(stag.at, 50) do
				local humanoid = ally:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health / humanoid.MaxHealth < share then
					worst, share = ally, humanoid.Health / humanoid.MaxHealth
				end
			end
			if not worst then
				stag.data.goal = nil
				carried = nil
				return
			end
			local there = c:at(worst)
			if ((there - stag.at) * FLAT).Magnitude > 8 then
				stag.data.goal = there
				return
			end
			c:heal(worst, 2.5, if carried == worst then "" else "warm")
			carried = worst
			-- Badly hurt and hunted: the stag turns away from the danger and takes its rider along.
			local danger = c:enemies(there, 18)[1]
			if danger and share < 0.5 then
				local off = (there - c:at(danger)) * FLAT
				local away = if off.Magnitude > 0.1 then off.Unit else -c:flat()
				stag.data.goal = there + away * 16
				c:pull(worst, there + away * 11, 24, 0.45)
			else
				stag.data.goal = nil
			end
		end,
	})
end

-- The whole garden pays at once. One sprout is worth little.
Nature["Reaping"] = function(c)
	local taken: { [Model]: number } = {}
	local function cut(target: Model, damage: number, at: Vector3)
		local room = math.min(damage, 50 - (taken[target] or 0))
		if room > 0 then
			taken[target] = (taken[target] or 0) + room
			c:hit(target, room, { push = 14 }, at)
		end
	end
	c:cone({
		range = 11,
		angle = 170,
		look = "scythe",
		each = function(target)
			cut(target, 12, c.root.Position)
		end,
	})
	for i, plant in c:find("plant", c.root.Position, 75, true) do
		if i > 12 then
			break
		end
		c:wait(0.06)
		local size = stage(plant)
		local at = plant.at
		c:tell("husks", { at = at, radius = 5 + 2 * size, scale = size })
		c:stop(plant, "reap")
		for _, target in c:enemies(at, 5 + 2 * size) do
			cut(target, 5 + 6 * size, at)
		end
	end
end

-- Barely there at first. A weapon blow that lands cuts it, fire eats it.
Nature["Patient Strangler"] = function(c)
	local target = c:target(45)
	if not target then
		c:tell("fizzle", { target = c.caster })
		c:cooldown(2)
		return
	end
	local second = 0
	local watch: Cast.Buff
	local plant = c:zone({
		host = target,
		radius = 3,
		time = 8.6,
		tag = "plant",
		every = 1,
		look = "strangler",
		onShot = scorch(c),
		onBeat = function(vine)
			if c:layers(target, "Fire") > 0 then
				c:stop(vine, "burn")
				return
			end
			second += 1
			c:hit(target, 0.8 * second, { layers = second % 2, look = "squeeze" })
			if second == 8 then
				c:tell("grip", { target = target, time = 0.9 })
				c:rooted(target, 0.8)
			end
		end,
		onEnd = function()
			watch.stop()
		end,
	})
	watch = c:buff({
		target = target,
		time = 9,
		look = "",
		onHit = function(_, _, kind)
			if kind == "weapon" and plant.alive then
				c:stop(plant, "cut")
			end
		end,
	})
end

-- Knee high, then too tall to jump. Each stretch can be cut down.
Nature["Briar Hedge"] = function(c)
	local at = c:spot(42)
	local ring, count = 11, 10
	local walls: { Cast.Thing } = {}
	for i = 1, count do
		local out = CFrame.Angles(0, i / count * math.pi * 2, 0).LookVector
		walls[i] = c:wall({
			at = c:floor(at + out * ring),
			dir = out,
			length = 7.4,
			height = 11,
			thick = 1.5,
			time = 8,
			health = 25,
			solid = false,
			tag = "plant",
			look = "briar",
		})
		walls[i].onShot = scorch(c) :: any
	end
	c:every(0.4, 19, function(i): any
		for _, wall in walls do
			if not wall.alive then
				continue
			end
			local body = wall.model and wall.model.PrimaryPart
			if body and i == 7 then
				body.CanCollide = true
			end
			for _, target in c:enemies(wall.at, 4.5) do
				local off = body and body.CFrame:PointToObjectSpace(c:at(target)) or Vector3.zero
				if math.abs(off.Z) < 2 and not c:marked(target, "briar") then
					c:mark(target, "briar", 0.8)
					c:hit(target, 5, { look = "prick" }, wall.at)
				end
			end
		end
		return nil
	end)
end

-- Geese out of pods. Fell the tree and no more come.
Nature["Goose Tree"] = function(c)
	local at = c:spot(34)
	c:minion({
		at = at,
		time = 12.4,
		health = 45,
		speed = 0,
		size = 4,
		goal = "stay",
		tag = "plant",
		every = 3,
		look = "podtree",
		act = function(tree)
			if burns(c, tree) then
				return
			end
			c:tell("hatch", { at = tree.at + UP * 7 })
			c:minion({
				at = tree.at + c:flat() * -3,
				time = 8,
				health = 12,
				speed = 24,
				size = 2,
				goal = "enemy",
				every = 0.9,
				look = "goose",
				act = function(goose, target)
					if target and (c:at(target) - goose.at).Magnitude < 7 then
						c:tell("peck", { at = goose.at, target = target })
						c:hit(target, 3, { layers = 0, look = "" }, goose.at)
						c:silence(target, 0.4)
					end
				end,
			})
		end,
	})
end

-- Buds with each blow that lands. The last blow, in full bloom, becomes a tree.
Nature["Blooming Staff"] = function(c)
	local bloom = 0
	local function swing(now: Cast.Cast)
		local last = bloom >= 4
		local reach = 8 + 1.6 * bloom
		local landed = false
		if last then
			local at = now:floor(now:front(7))
			now:burst({ at = at, radius = 9, damage = 24, lift = 34, layers = 2, look = "fullbloom" })
			sprout(c, at, 12, "tree").data.grown = true
			return
		end
		now:cone({
			range = reach,
			angle = 110 + 15 * bloom,
			damage = 10 + 2 * bloom,
			push = 8,
			look = "staff" .. bloom,
			each = function()
				landed = true
			end,
		})
		if landed then
			bloom += 1
		end
		c:recast(3, swing)
	end
	swing(c)
end

-- As big as the garden round it.
Nature["Forest Lord"] = function(c)
	for i = 1, 3 do
		local out = CFrame.Angles(0, i * math.pi * 2 / 3, 0).LookVector
		sprout(c, c.root.Position + out * 7, 13, "sprout")
	end
	local size = -1
	local lord: Cast.Buff
	lord = c:buff({
		time = 12,
		every = 0.5,
		speed = 1.1,
		look = "lord",
		onTick = function()
			if not lord then -- the first tick runs before c:buff returns
				return
			end
			local count = 0
			for _, plant in c:find("plant", c.root.Position, 32, true) do
				count += stage(plant)
			end
			local now = math.clamp(math.floor(count / 3), 0, 3)
			if now ~= size then
				size = now
				lord.spec.power = 1.1 + 0.15 * size
				lord.spec.armour = 1 - 0.12 * size
				c:slow(c.caster, 1.2 - 0.1 * size, 12)
				c:tell("size", { target = c.caster, scale = size })
			end
		end,
		-- Each weapon blow carries the wood behind it.
		onHit = function(target, _, kind)
			if kind == "weapon" and size > 0 and not c:marked(target, "trodden") then
				c:mark(target, "trodden", 0.7)
				c:burst({ at = c:floor(c:at(target)), radius = 4 + 2 * size, damage = 4 * size, look = "tread" })
			end
		end,
	})
	c:burst({ at = c:floor(c.root.Position), radius = 9, damage = 14, push = 30, look = "rise" })
end

-- The crown catches what falls from above. You are the trunk, so you cannot move.
Nature["World Shade"] = function(c)
	local at = c:floor(c.root.Position)
	local ash = c:zone({
		at = at,
		radius = 17,
		time = 8,
		tag = "plant",
		height = 16,
		look = "ash",
		heal = 1.6,
		onShot = function(shot)
			if shot.velocity.Unit.Y < -0.3 and World.hostile(shot.caster, c.caster) then
				c:tell("caught", { at = shot.at })
				shot.alive = false
			end
		end,
	})
	local struck = false
	local trunk = c:buff({
		time = 8,
		look = "",
		armour = 0.8,
		onHurt = function(_, damage)
			struck = struck or damage >= 3
		end,
	})
	c:slow(c.caster, 0.02, 8)
	while c.held and c:alive() and ash.alive and not struck do
		c:wait(0.1)
	end
	c:slow(c.caster, 1, 0.05)
	trunk.stop()
	c:stop(ash, if struck then "break" else nil)
end

return Nature

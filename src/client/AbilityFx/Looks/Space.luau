--!strict
-- How the Space abilities look: dark violet windows with stars in them, folded edges, and bodies, dust and stones that
-- are drawn toward one point or let go of the ground.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Space: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local WHITE = Paint.WHITE
local NIGHT = Color3.fromRGB(26, 16, 58)
local DUSK = Color3.fromRGB(74, 48, 150)
local VIOLET = Color3.fromRGB(112, 70, 255)
local PALE = Color3.fromRGB(176, 150, 255)
local ROSE = Color3.fromRGB(255, 96, 214)
local MOON = Color3.fromRGB(186, 176, 226)
local STONE = Color3.fromRGB(104, 90, 142)

-- Shared pieces -----------------------------------------------------------------------------------------------------------

local function flatWay(v: Vector3): Vector3
	local level = v * Vector3.new(1, 0, 1)
	return if level.Magnitude > 0.05 then level.Unit else Vector3.zAxis
end

local function around(middle: Vector3, a: number, r: number, high: number?): Vector3
	return middle + Vector3.new(math.cos(a) * r, high or 0, math.sin(a) * r)
end

-- An invisible part the look moves itself, for other pieces to ride on.
local function carrier(fx: Fx, at: Vector3): BasePart
	local part: BasePart = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency, part.Size, part.Position = 1, Vector3.one * 0.2, at
	part.Parent = fx.part.Parent
	return part
end

type Window = {
	at: Vector3?,
	on: BasePart?,
	offset: Vector3?,
	dir: Vector3?,
	face: boolean?,
	size: number,
	time: number?,
	from: number?,
	spin: number?,
	rim: Color3?,
}

-- A hole into the night: a dark disc, stars turning in it, a thin bright rim.
local function window(fx: Fx, o: Window)
	local rim = o.rim or VIOLET
	local layers: { { any } } = {
		{ "glow", 1.5, NIGHT, 0.3, 0 },
		{ "bubble", 0.98, NIGHT, 0.5, 0.05 },
		{ "markStars", 0.86, PALE, 2, 0.1 },
		{ "ringThin", 1.12, rim, 1.8, 0.05 },
	}
	for i, layer in layers do
		fx:flat(layer[1], {
			at = o.at,
			on = o.on,
			offset = (o.offset or Vector3.zero) + (o.dir or Vector3.zero) * 0.03 * i,
			dir = o.dir,
			face = o.face,
			size = o.size * layer[2],
			from = o.from,
			time = o.time,
			color = layer[3],
			glow = layer[4],
			alpha = layer[5],
			spin = if i == 3 then o.spin or 40 elseif i == 4 then -(o.spin or 40) else 0,
			double = true,
		})
	end
end

-- Threads of dust and small stones slide in to one point.
local function drawIn(fx: Fx, at: Vector3, radius: number, amount: number, time: number)
	for i = 1, amount do
		local a = i * 2.4 + math.random() * 0.5
		local start = around(at, a, radius * (0.6 + math.random() * 0.4), math.random() * 2 - 1)
		fx:after(math.random() * time * 0.3, function()
			fx:ribbon(function(k)
				local left = 1 - k * k
				local turn = a + k * 1.6
				return around(at, turn, (start - at).Magnitude * left, (start.Y - at.Y) * left)
			end, {
				time = time * 0.7,
				width = 0.5,
				life = 0.2,
				color = if i % 3 == 0 then ROSE else VIOLET,
			})
		end)
	end
	fx:puff("star", { at = at, amount = amount * 2, area = radius * 0.7, speed = { 0, 1 }, scale = 0.6, color = PALE })
end

-- Weight arrives: a flat ring presses the ground, dust jumps, the floor cracks.
local function press(fx: Fx, at: Vector3, radius: number, power: number)
	local floor = Paint.ground(at)
	fx:puff("glow", { at = floor + UP, amount = 1, scale = radius * 0.3, color = DUSK })
	fx:ring({ at = floor + UP * 0.4, from = radius * 0.3, to = radius * 1.25, time = 0.3, color = VIOLET, thick = 0.4 })
	fx:mark("crack", { at = floor, size = radius * 2, color = VIOLET, glow = 1.1, time = 2 })
	fx:puff("dust", { at = floor + UP * 0.4, amount = math.ceil(5 + 7 * power), area = radius * 0.7, color = STONE })
	fx:puff("streak", { at = floor + UP, amount = math.ceil(5 + 10 * power), dir = UP, spread = 80, color = VIOLET })
	fx:shatter({
		at = floor + UP * 0.4,
		amount = math.ceil(4 + 6 * power),
		size = 0.4 + 0.5 * power,
		color = STONE,
		area = radius * 0.6,
		dir = UP,
		speed = 12 + 10 * power,
	})
	fx:shake(0.12 + 0.35 * power, floor)
end

-- Stones that lift off the ground and hang.
local function rubble(fx: Fx, at: Vector3, radius: number, amount: number, high: number, time: number)
	for i = 1, amount do
		local floor = Paint.ground(around(at, i * 2.4, radius * (0.4 + math.random() * 0.6)))
		local holder = carrier(fx, floor)
		local size = 0.4 + math.random() * 0.7
		local rate = 0.6 + math.random() * 0.6
		fx:each(time, function(k, _, age)
			local up = high
				* rate
				* math.sin(math.min(1, k * 1.6) * math.pi * 0.5)
				* (if k > 0.85 then (1 - k) / 0.15 else 1)
			holder.CFrame = CFrame.new(floor + UP * up) * CFrame.Angles(age * rate, age * 1.3, i)
			return nil
		end, function()
			holder:Destroy()
		end)
		fx:solid({
			cf = CFrame.new(),
			on = holder,
			size = Vector3.new(1, 0.75, 0.85) * size,
			color = STONE,
			material = M.Slate,
			time = time,
			rise = 0.05,
		})
	end
end

local function windUp(size: number, sound: string?): (Fx) -> ()
	return function(fx)
		local hand = fx:hand(0) + fx.dir * 0.8
		window(fx, { at = hand, dir = fx.dir, size = size, time = 0.35, from = 0.2, spin = 200 })
		drawIn(fx, hand, size, 4, 0.3)
		fx:sound(sound or "space_cast", { volume = 0.7 })
	end
end

local function tap(fx: Fx)
	fx:puff("glow", { amount = 1, scale = 1.2, color = PALE })
	fx:ring({ from = 3, to = 0.4, time = 0.16, color = VIOLET, thick = 0.2 })
	fx:puff("streak", { amount = 7, dir = -UP, spread = 70, color = PALE })
	fx:puff("star", { amount = 5, scale = 0.7, color = ROSE })
	fx:sound("space_hit", { volume = 0.6 })
end

-- 1-5 --------------------------------------------------------------------------------------------------------------------

Space["Weight Stamp"] = {
	cast = function(fx)
		window(fx, { at = fx:hand(1) + UP * 0.8, dir = UP, size = 1.8, time = 0.3 })
		fx:sound("space_cast", { volume = 0.5 })
	end,
	stamp = function(fx)
		-- A flat ring presses down from above, like a seal on wax.
		local r = math.max(fx.radius, 4)
		local floor = Paint.ground(fx.at)
		local seal = carrier(fx, floor + UP * 11)
		fx:each(0.65, function(_, _, age)
			local k = math.min(1, age / 0.13)
			seal.Position = floor + UP * (11 - 10.7 * k * k)
			return nil
		end, function()
			seal:Destroy()
		end)
		window(fx, { on = seal, dir = UP, size = r * 2, time = 0.6, from = 0.8, spin = 120 })
		for i = 1, 5 do
			local spot = around(floor, i * 1.257, r * 0.7)
			fx:beam(spot + UP * 11, spot, { width = 0.4, time = 0.26, color = DUSK, alpha = 0.35 })
		end
		fx:after(0.13, function()
			press(fx, floor, r, if fx.data.high then 0.8 else 0.4)
			fx:sound("stomp", { at = floor, volume = 0.7 })
		end)
	end,
	hit = function(fx)
		local on = fx.target
		if on then
			fx:ghost({ of = on, time = 0.35, color = VIOLET, drift = -UP * 5, alpha = 0.5 })
		end
		fx:sound("space_hit", { volume = 0.6 })
	end,
}

local function moon(fx: Fx, on: BasePart, size: number)
	fx:solid({
		cf = CFrame.new(),
		on = on,
		round = true,
		size = Vector3.one * size,
		color = MOON,
		material = M.Slate,
		rise = 0.05,
	})
	for i, spot in { Vector3.new(0.3, 0.25, 0.2), Vector3.new(-0.3, 0.05, 0.27), Vector3.new(0.05, -0.32, -0.26) } do
		fx:solid({
			cf = CFrame.new(spot * size),
			on = on,
			round = true,
			size = Vector3.one * size * (0.34 - i * 0.04),
			color = STONE,
			material = M.Slate,
			rise = 0.05,
		})
	end
	fx:flat("glow", { on = on, face = true, size = size * 2.4, color = VIOLET, glow = 1.6, alpha = 0.45 })
end

Space["Slingstone Moon"] = {
	charge = function(fx)
		-- The moon circles the head, faster and faster.
		local stone = carrier(fx, fx.at + UP * 4)
		local a = 0
		fx:each(nil, function(_, dt, age)
			a += dt * (5 + math.min(age, 1.2) * 9)
			local middle = Paint.where(fx.caster) or fx.at
			stone.CFrame = CFrame.new(around(middle, a, 4.2, 3.4)) * CFrame.Angles(0, -a, 0)
			return nil
		end, function()
			stone:Destroy()
		end)
		moon(fx, stone, 1.6)
		fx:beam(fx.caster, stone, { width = 0.35, color = PALE, strip = "thread", taper = false })
		fx:ribbon(function()
			return if stone.Parent then stone.Position else fx.at
		end, { time = 4, width = 0.9, life = 0.2, color = VIOLET })
		fx:every(0.35, nil, function(i)
			fx:sound("wing", { volume = 0.3, pitch = math.min(1.5, 0.8 + i * 0.1) })
		end)
	end,
	cast = function(fx)
		fx:ribbon(function(k)
			return around(fx.at, k * 7, 3.8, 3)
		end, { time = 0.25, width = 0.9, life = 0.2, color = VIOLET })
		fx:sound("dash", { volume = 0.5 })
	end,
	moon = function(fx)
		moon(fx, fx.part, 2.2 * math.clamp(fx.scale or 1, 1, 1.6))
		local on = fx.part
		fx:ribbon(function()
			return if on.Parent then on.Position else fx.at
		end, { time = 3, width = 2, life = 0.32, color = VIOLET, puff = "dust" })
		fx:stream("star", { on = on, rate = 14, area = 1, scale = 0.6, color = PALE })
	end,
	moonEnd = function(fx)
		tap(fx)
		fx:shatter({ amount = 10, size = 0.8, color = MOON, material = M.Slate, speed = 20 })
		fx:puff("dust", { amount = 8, area = 1.4, color = MOON })
		fx:shake(0.3, fx.at)
		fx:sound("stomp", { volume = 0.7 })
	end,
	hit = tap,
}

-- Cloth-like creases that run together to one line.
local function crease(fx: Fx, at: Vector3, dir: Vector3, time: number, opening: boolean)
	local side = dir:Cross(UP)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	for i = -3, 3 do
		local out = side * i * 1.1
		fx:after(math.abs(i) * 0.02, function()
			fx:ribbon(function(k)
				local pinch = if opening then k else 1 - k
				local high = (k - 0.5) * 7
				return at
					+ UP * high
					+ out * (0.25 + 0.75 * math.abs(math.sin(k * math.pi * 1.5 + i))) * (0.4 + pinch * 0.6)
			end, {
				time = time * 0.6,
				width = 0.8 - math.abs(i) * 0.12,
				life = time * 0.6,
				color = if i % 2 == 0 then VIOLET else ROSE,
			})
		end)
	end
	fx:beam(at - UP * 3.4, at + UP * 3.6, { width = 0.35, time = time, color = PALE, grow = 0.1 })
end

Space["Fold Step"] = {
	cast = function(fx)
		fx:sound("space_cast", { volume = 0.6 })
	end,
	crease = function(fx)
		local from = Paint.where(fx.data.from) or fx.caster:GetPivot().Position
		local dir = flatWay(fx.dir)
		crease(fx, from + dir * 1.5, dir, 0.3, false)
		-- The exit is shown before they arrive.
		crease(fx, fx.at, dir, 0.5, true)
		fx:mark("stars", { at = fx.at, size = 5, time = 0.5, color = VIOLET, glow = 2 })
		-- One pressed-flat outline stays behind in the crease.
		fx:ghost({ at = CFrame.lookAlong(from, dir), time = 0.2, color = DUSK, alpha = 0.8 })
		fx:sound("paper", { volume = 0.6 })
	end,
	fold = function(fx)
		local dir = flatWay(fx.dir)
		fx:puff("star", { amount = 10, area = 1.5, color = PALE })
		fx:ring({ dir = dir, from = 0.4, to = 4, time = 0.2, color = PALE, thick = 0.18 })
		fx:sound("appear", { volume = 0.6 })
	end,
}

Space["Rubble Ring"] = {
	cast = function(fx)
		press(fx, fx.at, 4, 0.2)
		fx:sound("space_cast", { volume = 0.5 })
	end,
	ring = function(fx)
		-- Six stones tear loose, rise and circle the waist. A spent stone goes out for good.
		local shown: { [number]: BasePart } = {}
		for i = 1, 6 do
			local floor = Paint.ground(around(fx.at, i * 1.047, 5))
			local holder = carrier(fx, floor)
			shown[i] = holder
			fx:each(nil, function(_, _, age)
				local left = fx.caster:GetAttribute("SpaceStones")
				if type(left) == "number" and left < i then
					return true
				end
				local middle = Paint.where(fx.caster) or fx.at
				local k = math.clamp((age - i * 0.04) / 0.4, 0, 1)
				local orbit = around(middle, i * 1.047 + age * 2.1, 5.2, math.sin(age * 2 + i) * 0.4 - 0.3)
				holder.CFrame = CFrame.new(floor:Lerp(orbit, k * k * (3 - 2 * k)))
					* CFrame.Angles(age, i + age * 0.7, i)
				return nil
			end, function()
				holder:Destroy()
			end)
			fx:solid({
				cf = CFrame.new(),
				on = holder,
				size = Vector3.new(1.7, 1.3, 1.4) * (0.85 + (i % 3) * 0.12),
				color = STONE,
				material = M.Slate,
			})
			fx:flat("glow", { on = holder, face = true, size = 2.8, color = VIOLET, glow = 1.4, alpha = 0.55 })
		end
		fx:flat("ringBroken", {
			on = fx.part,
			offset = Vector3.new(0, -2.75, 0),
			dir = UP,
			size = 11,
			color = VIOLET,
			glow = 1.5,
			alpha = 0.45,
			spin = 60,
		})
		fx:sound("rumble", { volume = 0.6 })
		fx:hum("space_loop", 0.25)
		fx:onEnd(function()
			fx:sound("land", { volume = 0.5 })
		end)
	end,
	spent = function(fx)
		fx:shatter({ amount = 9, size = 0.7, color = STONE, material = M.Slate, speed = 18 })
		fx:puff("dust", { amount = 5, color = STONE })
		fx:ring({ from = 0.5, to = 3, time = 0.2, color = PALE, thick = 0.2 })
		fx:sound("guard_hit", { volume = 0.7 })
	end,
	bump = function(fx)
		tap(fx)
		fx:puff("dust", { amount = 5, color = STONE })
		fx:sound("stomp", { volume = 0.4, pitch = 1.3 })
	end,
}

Space["Featherfall"] = {
	cast = function(fx)
		windUp(3)(fx)
		fx:flutter("feather", { at = fx:hand(0), amount = 5, size = 0.7, up = 7, fall = -2, color = PALE })
	end,
	feather = function(fx)
		-- The ground lets go: a wide pale ring, leaves and dust going up, a feather robe drifting over it.
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:flat(
			"circleSpace",
			{ at = floor + UP * 0.15, dir = UP, size = r * 2, color = PALE, glow = 1.4, alpha = 0.4, spin = 8 }
		)
		fx:flat(
			"ringThin",
			{ at = floor + UP * 0.25, dir = UP, size = r * 2.04, color = PALE, glow = 1.3, alpha = 0.1 }
		)
		fx:every(0.8, nil, function()
			fx:ring({
				at = floor + UP * 0.4,
				from = r * 0.98,
				to = r * 0.9,
				time = 1.2,
				color = PALE,
				drift = UP * 9,
				thick = 0.12,
			} :: any)
		end)
		fx:every(0.16, nil, function(i)
			local picture = if i % 3 == 0 then "leaf" elseif i % 3 == 1 then "feather" else "petal"
			fx:flutter(picture, {
				at = around(floor, math.random() * 6.28, math.random() * r * 0.9, 0.5),
				amount = 1,
				size = 0.9,
				speed = 1.5,
				up = 5,
				fall = -1.5,
				time = 2,
				color = if i % 2 == 0 then PALE else VIOLET,
			})
		end)
		fx:stream(
			"mote",
			{ rate = 18, area = r * 0.9, dir = UP, spread = 6, speed = { 3, 9 }, life = { 1, 1.8 }, color = PALE }
		)
		for i = 0, 1 do
			fx:ribbon(function(k)
				local a = k * 9 + i * math.pi
				return around(floor, a, r * (0.75 - k * 0.35), 1 + k * 16 + math.sin(k * 14) * 0.8)
			end, {
				time = 2.6,
				width = 1.6,
				life = 1,
				color = if i == 0 then PALE else ROSE,
				strip = "ribbon",
				core = false,
			})
		end
		rubble(fx, floor, r * 0.8, 7, 5, math.max(fx.time, 1))
		fx:sound("wing", { volume = 0.5 })
		fx:hum("space_loop", 0.3)
		fx:onEnd(function()
			fx:puff("dust", { at = floor + UP * 0.5, amount = 14, area = r * 0.7, color = PALE })
			fx:sound("land", { volume = 0.5 })
		end)
	end,
}

-- 6-10 -------------------------------------------------------------------------------------------------------------------

Space["Paired Rings"] = {
	cast = windUp(3.4, "space_big"),
	door = function(fx)
		-- A standing window; through it you see another sky.
		local dir = flatWay(fx.dir)
		local at = Paint.ground(fx.at) + UP * 3.7
		local r = 3.5
		for i, layer in
			{
				{ "bubble", 2 * r, NIGHT, 0.5, 0.08 },
				{ "glow", 1.6 * r, DUSK, 0.8, 0.5 },
				{ "markStars", 1.75 * r, PALE, 1.6, 0.1 },
				{ "ringThin", 2.2 * r, VIOLET, 1.3, 0.05 },
				{ "ringBroken", 2.35 * r, ROSE, 1, 0.5 },
			} :: { { any } }
		do
			fx:flat(layer[1], {
				at = at + dir * 0.03 * i,
				dir = dir,
				size = layer[2],
				color = layer[3],
				glow = layer[4],
				alpha = layer[5],
				spin = if i == 5 then 60 elseif i == 3 then 10 else 0,
				double = true,
			})
		end
		fx:every(0.3, nil, function()
			local a = math.random() * 6.28
			local side = dir:Cross(UP)
			local rim = at + (side * math.cos(a) + UP * math.sin(a)) * r
			fx:ribbon(function(k)
				return rim:Lerp(at, k * k)
			end, { time = 0.4, width = 0.35, life = 0.2, color = PALE })
		end)
		fx:ring({ at = at, dir = dir, from = 0.4, to = r + 1, time = 0.3, color = PALE })
		fx:light({ at = at + dir * 2, range = 12, color = VIOLET })
		fx:sound("appear", { volume = 0.6 })
		fx:hum("space_loop", 0.25)
		fx:onEnd(function(how)
			fx:ring({ at = at, dir = dir, from = r, to = 0.2, time = 0.22, color = ROSE })
			fx:shatter({ at = at, amount = 12, size = 0.6, color = DUSK, material = M.Glass, area = 2, speed = 14 })
			fx:sound(if how == "break" then "glass_small" else "vanish", { volume = 0.6 })
		end)
	end,
	pass = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		for _, spot in { from, fx.at } do
			fx:flat(
				"ringThin",
				{ at = spot, face = true, size = 5, from = 0.3, time = 0.25, color = VIOLET, glow = 1.4 }
			)
			fx:puff("star", { at = spot, amount = 8, area = 1, color = ROSE })
		end
		fx:sound("dash", { volume = 0.5, pitch = 1.2 })
	end,
}

Space["Heavy Air"] = {
	cast = function(fx)
		press(fx, fx.at, 5, 0.3)
		fx:sound("space_big", { volume = 0.5 })
	end,
	air = function(fx)
		-- The air sags like a wet sheet hung from the rim: strands bow down over the caster's head.
		local r = fx.radius
		local floor = Paint.ground(fx.at)
		for i = 1, 5 do
			local a = i / 5 * math.pi
			local start, stop = around(floor, a, r, 12), around(floor, a + math.pi, r, 12)
			fx:beam(start, stop, {
				width = 0.5,
				time = 1.25,
				color = if i % 2 == 0 then VIOLET else DUSK,
				sag = 4.5,
				wave = 0.5,
				alpha = 0.7,
				grow = 0.2,
			})
		end
		fx:flat("ringThin", { at = floor + UP * 0.25, dir = UP, size = r * 2, color = VIOLET, glow = 1.3, alpha = 0.2 })
		fx:every(0.25, 5, function()
			fx:ring({
				at = floor + UP * 6,
				from = r,
				to = r * 0.85,
				time = 0.5,
				color = VIOLET,
				drift = -UP * 11,
				thick = 0.14,
			} :: any)
		end)
		fx:puff("mist", { at = floor + UP, amount = 10, area = r * 0.8, color = DUSK, scale = 1.3 })
		fx:sound("rumble", { volume = 0.6 })
	end,
	thud = function(fx)
		local from = Paint.where(fx.data.from) or fx.at + UP * 4
		fx:beam(from, fx.at, { width = 0.8, time = 0.25, color = PALE })
		press(fx, fx.at, 3, 0.2)
		fx:sound("land", { volume = 0.6 })
	end,
	dent = function(fx)
		-- The ground is pressed in like a thumb in clay.
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:flat("markShadow", { at = floor + UP * 0.08, dir = UP, size = r * 2.2, color = NIGHT, glow = 0.4 })
		for i = 0, 2 do
			fx:flat("ringThin", {
				at = floor + UP * (0.1 + i * 0.03),
				dir = UP,
				size = r * (2 - i * 0.55),
				color = VIOLET,
				glow = 1.7 - i * 0.3,
				alpha = 0.3 + i * 0.15,
			})
		end
		fx:mark("crack", { at = floor, size = r * 1.7, color = DUSK, glow = 1.4 })
	end,
	sink = function(fx)
		local on = fx.target or fx.caster
		fx:ghost({ of = on, time = 0.35, color = VIOLET, drift = -UP * 6 })
		fx:ring({ at = Paint.ground(fx.at) + UP * 0.3, from = 4, to = 0.5, time = 0.25, color = PALE })
		fx:sound("space_hit", { volume = 0.5 })
	end,
	hit = tap,
}

Space["Gathering Point"] = {
	cast = windUp(3, "space_big"),
	gather = function(fx)
		local r, time = fx.radius, math.max(fx.time, 0.6)
		local floor = Paint.ground(fx.at)
		local heart = floor + UP * 2.5
		-- The warning: a thin ring, with everything loose already leaning in.
		fx:flat(
			"ringThin",
			{ at = floor + UP * 0.2, dir = UP, size = r * 2, from = 1, time = time, color = VIOLET, glow = 2.2 }
		)
		fx:flat("markRipple", {
			at = floor + UP * 0.12,
			dir = UP,
			size = r * 1.9,
			time = time,
			color = DUSK,
			glow = 1.4,
			alpha = 0.4,
			spin = 90,
			double = true,
		})
		-- The bead: dark, with a bright bent rim.
		window(fx, { at = heart, face = true, size = 2.4, time = time, from = 0.1, spin = 240 })
		fx:flat("ringDouble", {
			at = heart,
			dir = (UP + Vector3.new(0.35, 0, 0.2)).Unit,
			size = 6,
			time = time,
			color = ROSE,
			glow = 2.2,
			spin = 300,
			double = true,
		})
		fx:after(0.45, function()
			drawIn(fx, heart, r, 12, 0.65)
			fx:puff("dust", { at = floor + UP * 0.6, amount = 14, area = r * 0.8, speed = { 0, 1 }, color = STONE })
			for i = 1, 8 do
				local start = around(floor, i * 0.785, r * 0.9, 0.5)
				local stone = carrier(fx, start)
				fx:each(0.65, function(k, _, age)
					stone.CFrame = CFrame.new(start:Lerp(heart, k * k)) * CFrame.Angles(age * 9, i, age * 6)
					return nil
				end, function()
					stone:Destroy()
				end)
				fx:solid({
					cf = CFrame.new(),
					on = stone,
					size = Vector3.new(0.9, 0.7, 0.8),
					color = STONE,
					time = 0.65,
					rise = 0.05,
					sink = 0.05,
				})
			end
			fx:sound("space_loop", { at = heart, volume = 0.6 })
		end)
	end,
	close = function(fx)
		local heart = Paint.ground(fx.at) + UP * 2.5
		fx:flat("impactBurst", {
			at = heart,
			face = true,
			size = 13,
			from = 0.4,
			time = 0.14,
			color = VIOLET,
			glow = 2,
			turn = math.random(360),
		})
		press(fx, fx.at, fx.radius * 0.8, 0.7)
		fx:ring({
			at = heart,
			dir = (UP + Vector3.new(0.3, 0, 0.2)).Unit,
			from = 1,
			to = 11,
			time = 0.35,
			color = ROSE,
			thick = 0.3,
		})
		fx:puff("star", { at = heart, amount = 20, color = PALE })
		fx:light({ at = heart, range = 22, color = VIOLET })
		fx:lens(5, 0.08, 5)
		fx:sound("space_big", { volume = 0.9 })
	end,
	hit = tap,
}

-- The twelve edges of a box.
local function frame(fx: Fx, at: Vector3, half: number, time: number, color: Color3)
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local u, v = Vector3.new(axis.Y, axis.Z, axis.X), Vector3.new(axis.Z, axis.X, axis.Y)
		for _, corner in { u + v, u - v, v - u, -u - v } do
			local middle = at + corner * half
			fx:beam(
				middle - axis * half,
				middle + axis * half,
				{ width = 0.45, time = time, color = color, taper = false, grow = 0.2 }
			)
		end
	end
end

Space["Glass Cube"] = {
	cast = windUp(3),
	frame = function(fx)
		frame(fx, fx.at, 3.4, math.max(fx.time, 0.3) + 0.05, VIOLET)
		fx:puff("star", { amount = 10, area = 3, color = VIOLET })
		fx:sound("space_cast", { volume = 0.6 })
	end,
	cube = function(fx)
		-- Mirrored walls, with small copies of the prisoner deep inside them.
		local on, time = fx.target or fx.caster, math.max(fx.time, 0.5)
		local box = carrier(fx, fx.at)
		fx:each(time, function()
			box.Position = Paint.where(on) or fx.at
			return nil
		end, function()
			box:Destroy()
		end)
		for i, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis, Vector3.yAxis, -Vector3.yAxis } do
			fx:solid({
				cf = CFrame.new(side * 3.4),
				on = box,
				size = Vector3.new(6.8, 6.8, 6.8)
					- Vector3.new(math.abs(side.X), math.abs(side.Y), math.abs(side.Z)) * 6.7,
				color = if i % 2 == 0 then VIOLET else PALE,
				material = M.Glass,
				alpha = 0.72,
				time = time,
				rise = 0.05,
				sink = 0.05,
			})
			if i <= 4 then
				local face = CFrame.lookAlong(fx.at + side * 2.3, -side)
				fx:ghost({ of = on, at = face, time = time, color = if i % 2 == 0 then VIOLET else ROSE, alpha = 0.72 })
			end
		end
		frame(fx, fx.at, 3.4, math.min(time, 0.9), VIOLET)
		fx:sound("glass_small", { volume = 0.7 })
	end,
	shards = function(fx)
		fx:shatter({ amount = 12, size = 1.1, color = PALE, material = M.Glass, alpha = 0.35, area = 2.4, speed = 22 })
		fx:puff("glow", { amount = 1, scale = 1.4, color = VIOLET })
		fx:puff("streak", { amount = 14, color = VIOLET })
		if fx.data.heavy then
			press(fx, fx.at, 6, 0.8)
		else
			fx:shake(0.25, fx.at)
		end
		fx:sound("glass_small", { volume = 0.9, pitch = 0.75 })
	end,
	hit = tap,
}

Space["Sideways Down"] = {
	cast = function(fx)
		-- "Down" turns over: the ring under the feet stands up in front.
		fx:ring({ at = fx.at + fx.dir * 2, dir = fx.dir, from = 0.5, to = 4, time = 0.25, color = VIOLET })
		fx:puff("dust", { at = fx.at - UP * 2, amount = 6, dir = fx.dir, spread = 30, color = VIOLET })
		fx:sound("space_cast", { volume = 0.5 })
	end,
	trail = function(fx)
		local on = fx.target or fx.caster
		local last = Paint.where(on) or fx.at
		fx:every(0.13, nil, function(i)
			local now = Paint.where(on) or last
			if (now - last).Magnitude > 0.8 then
				local way = (now - last).Unit
				fx:ring({
					at = now - way * 1.5,
					dir = way,
					from = 0.4,
					to = 2,
					time = 0.3,
					color = if i % 2 == 0 then ROSE else VIOLET,
					thick = 0.16,
				})
				fx:puff(
					"dust",
					{ at = now - way * 2, amount = 3, scale = 0.7, dir = -way, spread = 35, color = VIOLET }
				)
			end
			last = now
		end)
		fx:ribbon(function()
			return Paint.where(on) or fx.at
		end, { time = math.max(fx.time, 0.5), width = 0.9, life = 0.5, color = VIOLET, puff = "star", rate = 12 })
	end,
	kick = function(fx)
		local time = math.max(fx.time, 0.2)
		fx:rush({ time = time, color = DUSK, ghosts = 2, width = 1.4, puff = "star" })
		local body = fx.caster
		for i = 0, 1 do
			fx:ribbon(function(k)
				local at = Paint.where(body) or fx.at
				local a = k * 9 + i * math.pi
				return at + Vector3.new(math.cos(a), math.sin(a), math.sin(a)) * 1.8
			end, { time = time, width = 0.7, life = 0.24, color = ROSE })
		end
		fx:sound("leap", { volume = 0.6 })
	end,
	land = function(fx)
		press(fx, fx.at, fx.radius, 0.7)
		fx:sound("stomp", { volume = 0.8 })
	end,
	hit = function(fx)
		tap(fx)
		fx:flat("impactBurst", { face = true, size = 7, time = 0.12, color = PALE, glow = 3, turn = math.random(360) })
		fx:freeze(0.06)
	end,
}

-- 11-15 ------------------------------------------------------------------------------------------------------------------

Space["Falling Star Fist"] = {
	cast = function(fx)
		-- The fist grows dense: a dark shine that air and dust fall into.
		local fist = carrier(fx, fx:hand(1))
		fx:each(0.45, function()
			fist.Position = Paint.hand(fx.caster, 1) or fist.Position
			return nil
		end, function()
			fist:Destroy()
		end)
		window(fx, { on = fist, face = true, size = 4.4, time = 0.4, from = 0.2, spin = 300 })
		drawIn(fx, fist.Position, 5, 6, 0.35)
		fx:sound("space_cast", { volume = 0.6 })
	end,
	drag = function(fx)
		fx:rush({ time = fx.time, color = DUSK, ghosts = 2, width = 1.6, puff = "star" })
	end,
	crash = function(fx)
		local layers = (tonumber(fx.data.layers) or 0) :: number
		local power = math.clamp(0.35 + layers * 0.13, 0.35, 1)
		local at = fx.at
		-- A falling star drives in at a slant from above.
		local sky = at - flatWay(fx.dir) * 5 + UP * (13 + layers * 1.5)
		fx:beam(sky, at, { width = 1.4 + power * 1.6, time = 0.25, color = VIOLET, grow = 0.05 })
		fx:beam(sky, at, { width = 0.6, time = 0.3, color = WHITE, grow = 0.05 })
		fx:flat("impactBurst", {
			at = at,
			face = true,
			size = 6 + 7 * power,
			time = 0.13,
			color = VIOLET,
			glow = 2.2,
			turn = math.random(360),
		})
		press(fx, at, 3.5 + layers, power)
		fx:ring({ at = at, dir = fx.dir, from = 0.5, to = 4 + layers, time = 0.25, color = ROSE })
		for i = 1, layers do
			-- one star for each layer of weight used up
			fx:after(i * 0.03, function()
				fx:puff("star", { at = around(at, i * 1.257, 3), amount = 5, scale = 1.2, color = ROSE })
			end)
		end
		fx:light({ at = at, range = 14 + layers * 2, color = VIOLET })
		fx:freeze(0.05 + 0.05 * power)
		if layers >= 4 then
			fx:impact()
		end
		fx:sound(if layers >= 3 then "space_big" else "space_hit", { volume = 0.9 })
		fx:sound("stomp", { volume = 0.6 })
	end,
	hit = function() end,
}

Space["Sun Chaser"] = {
	cast = function(fx)
		fx:figure("sun", {
			at = fx.at + fx.dir * 9 + UP * 6,
			size = 5,
			time = 0.6,
			color = Color3.fromRGB(255, 190, 120),
			glow = 2.2,
		})
		fx:sound("space_cast", { volume = 0.6 })
	end,
	bolt = function(fx)
		fx:rush({ time = fx.time, color = DUSK, ghosts = 2, width = 1.6, puff = "dust" })
		fx:sound("dash", { volume = 0.7 })
	end,
	stride = function(fx)
		-- Each stride leaves a dent hanging in the air.
		local on = fx.target or fx.caster
		local last, side = Paint.where(on) or fx.at, 1
		fx:every(0.1, nil, function()
			local now = Paint.where(on) or last
			local move = now - last
			if move.Magnitude > 4.5 then
				side = -side
				local way = move.Unit
				local foot = now - way * 1.5 + way:Cross(UP) * side * 0.9 - UP * 1.6
				fx:flat("glow", {
					at = foot,
					dir = way,
					size = 2.6,
					time = 0.6,
					color = NIGHT,
					glow = 0.4,
					alpha = 0.2,
					double = true,
				})
				fx:ring({
					at = foot,
					dir = way,
					from = 0.5,
					to = 2.3,
					time = 0.5,
					color = if side > 0 then VIOLET else ROSE,
					thick = 0.18,
				})
				fx:puff("dust", {
					at = Paint.ground(now) + UP * 0.3,
					amount = 3,
					scale = 0.7,
					dir = -way,
					spread = 30,
					color = STONE,
				})
				last = now
			end
		end)
		fx:aura({ target = on, color = VIOLET, edge = ROSE, fill = 0.94, line = 0.4 })
		fx:sound("buff", { volume = 0.5 })
	end,
	throw = function(fx)
		local way = flatWay(fx.dir)
		fx:flat("impactBurst", { face = true, size = 10, time = 0.14, color = PALE, glow = 3, turn = math.random(360) })
		for i = 0, 2 do
			fx:after(i * 0.05, function()
				fx:ring({
					at = fx.at + way * i * 3.5,
					dir = way,
					from = 1,
					to = 5 - i,
					time = 0.25,
					color = if i == 1 then ROSE else VIOLET,
				})
			end)
		end
		fx:puff("streak", { amount = 16, dir = way, spread = 30, color = PALE })
		fx:freeze(0.07)
		fx:shake(0.5, fx.at)
		fx:sound("space_big", { volume = 0.8 })
	end,
	wall = function(fx)
		press(fx, fx.at, 4, 0.4)
		fx:sound("stomp", { volume = 0.7 })
	end,
	hit = tap,
}

Space["Sky Parting"] = {
	cast = function(fx)
		-- Both palms push: one to the earth, one to the sky.
		fx:beam(fx.at - UP * 2, fx.at + UP * 14, { width = 0.9, time = 0.4, color = VIOLET, grow = 0.2 })
		fx:sound("space_big", { volume = 0.7 })
	end,
	sky = function(fx)
		-- Earth and sky are pushed apart: a floor of force under foot, a window of night held up above, strain between.
		local r, floor = fx.radius, Paint.ground(fx.at)
		local top = 11
		local lid = carrier(fx, floor + UP * 3)
		fx:each(nil, function(_, _, age)
			local k = math.min(1, age / 0.45)
			lid.Position = floor + UP * (3 + (top - 3) * (1 - (1 - k) ^ 3) + math.sin(age * 7) * 0.12)
			return nil
		end, function()
			lid:Destroy()
		end)
		fx:flat("bubble", { on = lid, dir = UP, size = r * 2, color = NIGHT, glow = 0.5, alpha = 0.45, double = true })
		fx:flat("markStars", {
			on = lid,
			offset = -UP * 0.1,
			dir = UP,
			size = r * 1.8,
			color = PALE,
			glow = 2.2,
			alpha = 0.15,
			spin = 14,
			double = true,
		})
		fx:flat(
			"ringThin",
			{ on = lid, offset = -UP * 0.15, dir = UP, size = r * 2.1, color = VIOLET, glow = 1.6, double = true }
		)
		fx:flat(
			"circleSpace",
			{ at = floor + UP * 0.15, dir = UP, size = r * 2, color = VIOLET, glow = 0.9, alpha = 0.5, spin = -20 }
		)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			fx:beam(around(floor, a, r * 0.98), function()
				return if lid.Parent then around(lid.Position, a + 0.35, r * 0.98) else nil
			end, { width = 0.5, color = if i % 2 == 0 then VIOLET else ROSE, alpha = 0.5, wave = 0.3, flow = 2 })
		end
		fx:every(0.6, nil, function()
			fx:ring({ at = floor + UP * 0.4, from = r * 0.7, to = r, time = 0.4, color = VIOLET, thick = 0.2 })
		end)
		press(fx, floor, r * 0.5, 0.3)
		fx:light({ at = floor + UP * 8, range = 24, color = VIOLET })
		fx:hum("space_loop", 0.45)
		fx:onEnd(function(how)
			fx:ring({ at = floor + UP * top, from = r, to = 1, time = 0.35, color = PALE })
			fx:puff(
				"star",
				{ at = floor + UP * top * 0.7, amount = 24, area = r * 0.7, dir = -UP, spread = 40, color = PALE }
			)
			fx:sound(if how == "break" then "guard_break" else "vanish", { volume = 0.7 })
		end)
	end,
	stopped = function(fx)
		fx:ring({ dir = UP, from = 0.4, to = 4, time = 0.3, color = PALE })
		fx:puff("star", { amount = 8, color = ROSE })
		fx:sound("guard_hit", { volume = 0.6 })
	end,
	hit = tap,
}

Space["Comet Mantle"] = {
	cast = function(fx)
		press(fx, fx.at, 5, 0.3)
		fx:pillar({ at = Paint.ground(fx.at), tall = 14, width = 1, time = 0.35, color = DUSK })
		fx:sound("space_big", { volume = 0.7 })
	end,
	mantle = function(fx)
		-- A cloak of night with slow lights in it, hung from the shoulders and always drifting behind.
		local on = fx.target or fx.caster
		for i = -1, 1 do
			for row = 0, 2 do
				-- Three strips of three cloth pieces; each lower piece swings a little later.
				local panel = carrier(fx, fx.at)
				fx:each(nil, function()
					local t = os.clock() * 2.2 - row * 0.7 + i * 0.5
					local lean = 0.3 + row * 0.22 + math.sin(t) * 0.1
					panel.CFrame = on:GetPivot()
						* CFrame.new(
							i * (0.62 + row * 0.2),
							0.45 - row * 1.12,
							0.72 + row * 0.42 + math.sin(t) * 0.08 * row
						)
						* CFrame.Angles(-lean, i * -0.16, i * 0.1)
					return nil
				end, function()
					panel:Destroy()
				end)
				fx:solid({
					cf = CFrame.new(),
					on = panel,
					size = Vector3.new(0.78 + row * 0.22, 1.32, 0.08),
					color = if row == 2 then DUSK else NIGHT,
					material = M.Fabric,
					alpha = 0.12,
				})
				fx:flat(
					"star",
					{
						on = panel,
						face = true,
						offset = Vector3.new(0, (i + row) * 0.12, 0),
						size = 0.45,
						color = PALE,
						glow = 1.4,
					} :: any
				)
			end
		end
		fx:stream("star", {
			on = on,
			rate = 16,
			offset = CFrame.new(0, -1, 2),
			area = 1.6,
			scale = 0.7,
			life = { 0.8, 1.6 },
			speed = { 0.3, 1.5 },
			color = PALE,
		})
		fx:flat("ringThin", {
			on = fx.part,
			offset = Vector3.new(0, -3, 0),
			dir = UP,
			size = 4,
			color = ROSE,
			glow = 1.1,
			alpha = 0.3,
			spin = 60,
			double = true,
		})
		-- The ground shows where they would come down.
		local shade = carrier(fx, Paint.ground(fx.at))
		fx:each(nil, function()
			shade.Position = Paint.ground(Paint.where(on) or fx.at) + UP * 0.12
			return nil
		end, function()
			shade:Destroy()
		end)
		fx:flat("markShadow", { on = shade, dir = UP, size = 7, color = NIGHT, glow = 0.5, alpha = 0.3 })
		fx:flat("ringThin", { on = shade, dir = UP, size = 7, color = VIOLET, glow = 1.6, alpha = 0.45 })
		fx:aura({ target = on, color = DUSK, edge = VIOLET, fill = 0.96, line = 0.4 })
		fx:hum("space_loop", 0.3)
	end,
	heavy = function(fx)
		local r = fx.radius
		fx:flat("ringThin", {
			at = Paint.ground(fx.at) + UP * 0.2,
			dir = UP,
			size = r * 2,
			from = 1.2,
			time = 0.5,
			color = ROSE,
			glow = 1.6,
		})
		fx:rush({ time = 0.3, color = DUSK, ghosts = 2, width = 1.8, puff = "star" })
		fx:sound("wing", { volume = 0.6, pitch = 0.7 })
	end,
	ring = function(fx)
		press(fx, fx.at, fx.radius * 0.8, 0.8)
		local floor = Paint.ground(fx.at)
		fx:ring({ at = floor + UP * 0.8, from = 2, to = fx.radius * 1.3, time = 0.35, color = ROSE, thick = 0.5 })
		fx:flat("impactBurst", {
			at = floor + UP * 2,
			face = true,
			size = 11,
			time = 0.13,
			color = VIOLET,
			glow = 2.2,
			turn = math.random(360),
		})
		fx:light({ at = floor + UP * 3, range = 20, color = VIOLET })
		fx:sound("stomp", { volume = 0.9 })
		fx:sound("space_big", { volume = 0.6 })
	end,
	hit = tap,
}

-- The seven stars of the Dipper on the slab: four round the bowl, three up the handle.
local DIPPER = {
	Vector3.new(-3, 0, -3),
	Vector3.new(3, 0, -3),
	Vector3.new(3, 0, 3),
	Vector3.new(-3, 0, 3),
	Vector3.new(-7, 1.2, 4),
	Vector3.new(-11, 2.6, 4.4),
	Vector3.new(-15, 3.4, 6),
}

Space["Heaven's Ladle"] = {
	cast = windUp(4.5, "space_big"),
	ladle = function(fx)
		local r, time = fx.radius, math.max(fx.time, 1.6)
		local floor = Paint.ground(fx.at)
		local face = CFrame.lookAlong(floor, flatWay(fx.dir))
		-- Warning: the edge of the slab glows before it moves.
		fx:flat(
			"ringThin",
			{ at = floor + UP * 0.2, dir = UP, size = r * 2.1, from = 1, time = time, color = ROSE, glow = 2.6 }
		)
		fx:mark("crack", { at = floor, size = r * 2, time = time, color = VIOLET, glow = 1.3 })
		local slab = carrier(fx, floor)
		local start = os.clock()
		local function lift(age: number): (number, number)
			if age < 0.7 then
				return math.sin(age * 60) * 0.06, 0
			elseif age < time - 0.12 then
				local k = math.min(1, (age - 0.7) / 0.6)
				local tip = math.clamp((age - (time - 0.65)) / 0.5, 0, 1)
				return 13 * (1 - (1 - k) ^ 3), tip * 0.7
			end
			return 13 * (1 - math.clamp((age - (time - 0.12)) / 0.12, 0, 1)), 0.7
		end
		fx:each(time, function(_, _, age)
			local up, tip = lift(age)
			slab.CFrame = (face + UP * up) * CFrame.Angles(0, 0, tip)
			return nil
		end, function()
			slab:Destroy()
		end)
		-- The bowl: flagstones with raised sides, and a long handle.
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			fx:solid({
				cf = CFrame.new(math.cos(a) * r * 0.68, 0.5, math.sin(a) * r * 0.68) * CFrame.Angles(0, -a, 0.45),
				on = slab,
				size = Vector3.new(r * 0.62, 1.3, r * 0.56),
				color = STONE,
				material = M.Slate,
				time = time,
			})
		end
		fx:solid({
			cf = CFrame.new(0, -0.6, 0),
			on = slab,
			column = true,
			size = Vector3.new(r * 1.05, 1.5, r * 1.05),
			color = STONE,
			material = M.Slate,
			time = time,
		})
		for i = 1, 3 do
			fx:solid({
				cf = CFrame.new(-r - (i - 0.6) * 2.6, 0.7 + i * 0.7, 2.5 + i * 0.6) * CFrame.Angles(0, 0.15, -0.25),
				on = slab,
				size = Vector3.new(2.9, 1, 1.7 - i * 0.15),
				color = STONE,
				material = M.Slate,
				time = time,
			})
		end
		-- Its stars, joined up.
		local function starAt(i: number): () -> Vector3?
			return function()
				return if slab.Parent then slab.CFrame * (DIPPER[i] * (r / 9) + UP * 2.2) else nil
			end
		end
		for i = 1, 7 do
			local light, place = carrier(fx, floor), starAt(i)
			fx:each(time, function()
				light.Position = place() or light.Position
				return nil
			end, function()
				light:Destroy()
			end)
			fx:flat("star", {
				on = light,
				face = true,
				size = 2.6,
				time = time - 0.6,
				color = PALE,
				glow = 3,
			})
			local nextStar = if i == 4 then 1 else i + 1
			if i < 7 then
				fx:beam(starAt(i), starAt(nextStar), { width = 0.35, time = time - 0.1, color = PALE, taper = false })
			end
		end
		fx:beam(starAt(4), starAt(5), { width = 0.35, time = time - 0.1, color = PALE, taper = false })
		fx:after(0.7, function()
			fx:puff("dust", { at = floor + UP, amount = 14, area = r * 0.8, dir = UP, spread = 40, color = STONE })
			fx:shake(0.4, floor)
			fx:sound("rumble", { at = floor, volume = 0.8 })
			for i = 1, 4 do
				fx:beam(
					around(floor, i * 1.57, r * 0.6),
					slab,
					{ width = 1.3, time = 0.9, color = VIOLET, alpha = 0.5, flow = 3 }
				)
			end
		end)
		-- It tips and pours.
		fx:after(time - 0.5, function()
			if os.clock() - start > time then
				return
			end
			for i = 1, 7 do
				fx:after(i * 0.04, function()
					local from = slab.Position + face.RightVector * (3 - i * 0.7) - UP
					fx:shatter({
						at = from,
						amount = 2,
						size = 1.3,
						color = STONE,
						material = M.Slate,
						dir = -UP,
						speed = 26,
						area = 2,
					})
				end)
			end
			fx:puff("dust", {
				at = slab.Position - UP * 2,
				amount = 12,
				area = 5,
				dir = -UP,
				spread = 20,
				speed = { 14, 24 },
				color = STONE,
			})
		end)
	end,
	pour = function(fx)
		local floor = Paint.ground(fx.at)
		press(fx, floor, fx.radius, 1)
		fx:crater({ at = floor, radius = fx.radius * 0.8, amount = 9, time = 1.6 })
		fx:flat("impactBurst", {
			at = floor + UP * 2,
			face = true,
			size = 15,
			time = 0.14,
			color = PALE,
			glow = 3,
			turn = math.random(360),
		})
		fx:puff("dust", { at = floor + UP, amount = 14, area = fx.radius * 0.8, scale = 1.3, color = STONE })
		fx:light({ at = floor + UP * 4, range = 26, color = VIOLET })
		fx:lens(6, 0.1, 6)
		fx:sound("space_big", { volume = 1 })
		fx:sound("stomp", { volume = 0.8 })
	end,
	hit = tap,
}

-- 16-20 ------------------------------------------------------------------------------------------------------------------

Space["Tether Star"] = {
	cast = windUp(2),
	miss = function(fx)
		fx:puff("star", { amount = 10, color = PALE })
		fx:sound("space_hit", { volume = 0.4 })
	end,
	star = function(fx)
		-- One tiny star that will not move.
		local on = fx.part
		fx:flat("star", { on = on, face = true, size = 5.4, color = PALE, glow = 3.4, bob = 0.12 })
		fx:flat("glow", { on = on, face = true, size = 4.2, color = VIOLET, glow = 2, alpha = 0.35, bob = 0.12 })
		fx:flat("ringDouble", {
			on = on,
			dir = (UP + Vector3.new(0.4, 0, 0.1)).Unit,
			size = 4.6,
			color = ROSE,
			glow = 2.2,
			spin = 90,
			double = true,
		})
		fx:beam(fx:hand(1), on, { width = 0.4, time = 0.35, color = PALE, strip = "thread" })
		fx:light({ on = on, range = 12, color = VIOLET })
		fx:sound("chime_soft", { volume = 0.6 })
		fx:hum("space_loop", 0.3)
		fx:onEnd(function(how)
			fx:puff("star", { at = on.Position, amount = 14, color = PALE })
			fx:ring({ at = on.Position, from = 0.3, to = 4, time = 0.25, color = ROSE })
			fx:sound(if how == "break" then "snap" else "vanish", { at = on.Position, volume = 0.6 })
		end)
	end,
	line = function(fx)
		local a, b = fx.data.a, fx.data.b
		fx:beam(a, b, { width = 0.9, color = VIOLET, strip = "thread", wave = 0.15, flow = 2, taper = false })
		fx:beam(a, b, { width = 0.2, color = WHITE, taper = false })
	end,
	bound = function(fx)
		fx:flat(
			"ringThin",
			{ on = fx.part, dir = UP, size = 5.4, color = VIOLET, glow = 1.6, double = true, spin = 80 }
		)
		fx:aura({ target = fx.target or fx.caster, color = VIOLET, edge = PALE, fill = 0.92, line = 0.35 })
	end,
	hit = tap,
}

Space["Pocket Sleeve"] = {
	cast = function(fx)
		window(fx, { at = fx:hand(-1) + fx.dir, dir = fx.dir, size = 3, time = 0.6, spin = 120 })
		fx:sound("space_cast", { volume = 0.5 })
	end,
	porter = function(fx)
		-- A round little star creature with a sack as big as itself.
		local on = fx.part
		local body = carrier(fx, on.Position)
		fx:each(nil, function(_, _, age)
			local hop = math.abs(math.sin(age * 8)) * 0.6
			body.CFrame = CFrame.lookAlong(on.Position + UP * hop, flatWay(on.CFrame.LookVector))
				* CFrame.Angles(0, 0, math.sin(age * 8) * 0.14)
			return nil
		end, function()
			body:Destroy()
		end)
		local function piece(at: Vector3, size: Vector3, color: Color3, material: Enum.Material)
			fx:solid({
				cf = CFrame.new(at * 1.25),
				on = body,
				round = true,
				size = size * 1.25,
				color = color,
				material = material,
			})
		end
		piece(Vector3.zero, Vector3.new(2, 1.9, 1.9), DUSK, M.SmoothPlastic)
		piece(Vector3.new(0, -0.15, -0.3), Vector3.new(1.5, 1.4, 1.5), VIOLET, M.SmoothPlastic)
		for _, s in { -1, 1 } do
			piece(Vector3.new(s * 0.34, 0.28, -0.88), Vector3.new(0.3, 0.42, 0.2), WHITE, M.Neon)
			piece(Vector3.new(s * 0.45, -0.98, -0.1), Vector3.new(0.6, 0.4, 0.8), DUSK, M.SmoothPlastic)
			piece(Vector3.new(s * 1.02, 0.1, -0.2), Vector3.new(0.45, 0.45, 0.6), DUSK, M.SmoothPlastic)
		end
		piece(Vector3.new(0.35, 0.75, 1.15), Vector3.new(1.9, 2, 1.8), Color3.fromRGB(196, 170, 126), M.Fabric)
		piece(Vector3.new(0.25, 1.75, 0.85), Vector3.new(0.7, 0.6, 0.7), Color3.fromRGB(150, 122, 84), M.Fabric)
		fx:flat("star", { on = body, offset = UP * 2.3, face = true, size = 1.4, color = PALE, glow = 1.6, bob = 0.1 })
		fx:stream("star", { on = on, rate = 5, area = 1, scale = 0.5, color = PALE })
		fx:sound("summon", { volume = 0.6 })
		fx:onEnd(function()
			window(fx, { at = on.Position, face = true, size = 3.4, time = 0.4 })
			fx:puff("star", { at = on.Position, amount = 14, color = PALE })
			fx:sound("vanish", { volume = 0.5 })
		end)
	end,
	hop = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		for _, spot in { from, fx.at } do
			window(fx, { at = spot, face = true, size = 3.6, time = 0.45, spin = 160 })
		end
		fx:sound("appear", { volume = 0.5 })
	end,
	gift = function(fx)
		-- A pear or a bottle is tossed across.
		local from = Paint.where(fx.data.from) or fx.at
		local on, time = fx.target or fx.caster, math.max(fx.time, 0.2)
		local gift = carrier(fx, from)
		fx:each(time, function(k)
			local goal = (Paint.where(on) or fx.at) + UP * 0.5
			gift.CFrame = CFrame.new(from:Lerp(goal, k) + UP * math.sin(k * math.pi) * 3)
				* CFrame.Angles(k * 6, 0, k * 3)
			return nil
		end, function()
			gift:Destroy()
		end)
		fx:solid({
			cf = CFrame.new(),
			on = gift,
			round = true,
			size = Vector3.new(0.9, 0.9, 0.9),
			color = ROSE,
			material = M.Glass,
			time = time,
			rise = 0.02,
			sink = 0.02,
		})
		fx:solid({
			cf = CFrame.new(0, 0.55, 0),
			on = gift,
			column = true,
			size = Vector3.new(0.35, 0.5, 0.35),
			color = PALE,
			material = M.Glass,
			time = time,
			rise = 0.02,
			sink = 0.02,
		})
		fx:flat("glow", { on = gift, face = true, size = 2.4, time = time, color = ROSE, glow = 1.8, alpha = 0.4 })
		fx:after(time, function()
			fx:puff("star", { at = Paint.where(on), amount = 12, area = 1.4, dir = UP, spread = 50, color = ROSE })
			fx:sound("chime_soft", { at = Paint.where(on), volume = 0.6 })
		end)
	end,
	parcel = function(fx)
		fx:aura({ target = fx.target or fx.caster, color = VIOLET, edge = PALE, fill = 0.95, line = 0.4 })
	end,
}

Space["Lighten Load"] = {
	cast = function(fx)
		window(fx, { at = fx:hand(0) + fx.dir, dir = fx.dir, size = 2.4, time = 0.35 })
		fx:sound("space_cast", { volume = 0.5 })
	end,
	peel = function(fx)
		-- A grey stone shape of them peels off, tips over backwards and falls.
		local on = fx.target or fx.caster
		local cf = on:GetPivot()
		for i = 0, 7 do
			fx:after(i * 0.05, function()
				local k = i / 7
				local lean = CFrame.new(0, -3 * k, k * 2.6) * CFrame.Angles(-k * k * 1.4, 0, 0)
				fx:ghost({
					of = on,
					at = cf * lean,
					time = if i == 7 then 1.2 else 0.16,
					color = STONE,
					material = M.Slate,
					alpha = 0.05,
				})
			end)
		end
		fx:shatter({ at = fx.at + UP, amount = 9, size = 0.8, speed = 9, color = STONE, material = M.Slate, time = 1 })
		fx:puff("dust", { amount = 8, area = 1.4, color = STONE })
		fx:sound("rumble", { volume = 0.4 })
	end,
	load = function(fx)
		press(fx, fx.at, fx.radius, 0.5)
		fx:sound("stomp", { volume = 0.7 })
	end,
	light = function(fx)
		local on = fx.target or fx.caster
		fx:spiral({ on = on, from = 2.6, to = 1.2, up = 7, turns = 2, time = 0.45, width = 1.7, color = VIOLET })
		fx:pillar({ at = Paint.ground(Paint.where(on) or fx.at), tall = 13, width = 2.6, time = 0.5, color = VIOLET })
		fx:aura({ target = on, color = PALE, edge = WHITE, fill = 0.65, line = 0.25, pulse = 1 })
		fx:stream("mote", { on = on, rate = 8, area = 1.2, dir = UP, spread = 10, speed = { 2, 5 }, color = PALE })
		fx:every(0.7, nil, function()
			fx:flutter(
				"feather",
				{ at = Paint.where(on), amount = 2, size = 1.4, speed = 2, up = 3, fall = -1, color = PALE }
			)
		end)
		fx:sound("wing", { volume = 0.5, pitch = 1.2 })
	end,
	hit = tap,
}

Space["Swap Places"] = {
	cast = function(fx)
		window(fx, { at = fx:hand(0) + fx.dir * 0.6, dir = fx.dir, size = 4.4, time = 0.5 })
		fx:sound("space_cast", { volume = 0.5 })
	end,
	cross = function(fx)
		-- Two threads of light twist round each other between them.
		local on, time = fx.target or fx.caster, math.max(fx.time, 0.3)
		local from = fx.caster
		for i = 0, 1 do
			fx:ribbon(function(k)
				local a, b = Paint.where(from) or fx.at, Paint.where(on) or fx.at
				local start, stop = if i == 0 then a else b, if i == 0 then b else a
				local side = flatWay(b - a):Cross(UP)
				local t = math.sin(k * math.pi)
				return start:Lerp(stop, k) + (side * math.sin(k * 9) + UP * math.cos(k * 9)) * 2.2 * t
			end, { time = time, width = 1.9, life = 0.4, color = if i == 0 then VIOLET else ROSE })
		end
		fx:beam(from, on, { width = 0.3, time = time, color = WHITE, taper = false })
		for _, body in { from, on } do
			local floor = Paint.ground(Paint.where(body) or fx.at) + UP * 0.15
			window(fx, { at = floor, dir = UP, size = 7.5, time = time + 0.5, from = 0.2, spin = 300, rim = ROSE })
		end
	end,
	swapped = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		for i, spot in { from, fx.at } do
			local color = if i == 1 then ROSE else VIOLET
			fx:flat(
				"ringThin",
				{ at = spot, face = true, size = 10, from = 0.2, time = 0.35, color = color, glow = 1.6 }
			)
			fx:pillar({ at = Paint.ground(spot), tall = 14, width = 3.6, time = 0.5, color = color })
			fx:puff("star", { at = spot, amount = 12, area = 1.6, color = PALE })
		end
		fx:sound("appear", { volume = 0.8 })
		fx:sound("space_hit", { volume = 0.5 })
	end,
	shell = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = VIOLET, edge = PALE, fill = 0.95, line = 0.1 })
		local floor = Paint.ground(Paint.where(on) or fx.at) + UP * 0.15
		window(fx, { at = floor, dir = UP, size = 7.5, time = 0.9, from = 0.2, spin = 300, rim = ROSE })
		for i = 0, 1 do
			fx:spiral({
				on = on,
				from = 3.4,
				to = 1.6,
				up = 6,
				turns = 1.5,
				phase = i / 2,
				time = 0.55,
				width = 1.4,
				color = if i == 0 then ROSE else VIOLET,
			})
			fx:flat("ringThin", {
				on = fx.part,
				dir = (UP + Vector3.new(if i == 0 then 0.35 else -0.35, 0, 0.3)).Unit,
				size = 6.4,
				color = if i == 0 then ROSE else VIOLET,
				glow = 1.2,
				alpha = 0.2,
				spin = 160,
				double = true,
			})
		end
		fx:sound("guard_up", { volume = 0.5 })
	end,
}

Space["Black Well"] = {
	cast = windUp(3.6, "space_cast"),
	disc = function(fx)
		-- A small black disc, with the light bent round its rim.
		local floor = Paint.ground(fx.at)
		window(fx, { at = floor + UP * 0.12, dir = UP, size = 5.6, spin = 20 })
		fx:flat("ringSoft", { at = floor + UP * 0.3, dir = UP, size = 8, color = DUSK, glow = 1.6, alpha = 0.5 })
		-- The dark hangs over it, light bent round its rim.
		window(fx, { at = floor + UP * 3.6, face = true, size = 5, spin = 60, rim = ROSE })
		fx:flat("ringDouble", {
			at = floor + UP * 3.6,
			dir = (UP + Vector3.new(0.3, 0, 0.2)).Unit,
			size = 9,
			color = ROSE,
			glow = 1.6,
			spin = 90,
			double = true,
		})
		fx:every(0.9, nil, function()
			fx:ring({ at = floor + UP * 0.25, from = 6.5, to = 2.5, time = 0.7, color = VIOLET, thick = 0.25 })
		end)
		fx:sound("trap_set", { volume = 0.5 })
	end,
	well = function(fx)
		-- It opens: night widens over the ground, and everything turns down into it.
		local r, floor = fx.radius, Paint.ground(fx.at)
		local time = math.max(fx.time, 1)
		window(fx, { at = floor + UP * 0.15, dir = UP, size = r * 1.25, from = 0.2, spin = 160, rim = ROSE })
		fx:flat(
			"markRipple",
			{ at = floor + UP * 0.1, dir = UP, size = r * 2, color = DUSK, glow = 1.5, alpha = 0.3, spin = 120 }
		)
		-- Light bends over the top of it.
		for i = 0, 2 do
			fx:flat("ringThin", {
				at = floor + UP * 2.4,
				dir = (UP + Vector3.new(math.cos(i * 2.1), 0, math.sin(i * 2.1)) * 0.45).Unit,
				size = r * 0.95,
				color = if i == 1 then ROSE else VIOLET,
				glow = 1.3,
				alpha = 0.2,
				spin = 200,
				double = true,
			})
		end
		fx:every(0.12, math.floor(time / 0.12), function(i)
			local a = i * 2.4
			fx:ribbon(function(k)
				local left = (1 - k) ^ 1.5
				return around(floor, a + k * 4, r * left, 0.3 + 2.4 * left)
			end, { time = 0.55, width = 0.8, life = 0.25, color = if i % 3 == 0 then ROSE else VIOLET })
		end)
		for i = 1, 6 do
			local stone = carrier(fx, around(floor, i, r))
			fx:each(time, function(k, _, age)
				local left = 1 - ((k + i / 6) % 1)
				stone.CFrame = CFrame.new(around(floor, i + age * (2 + (1 - left) * 4), r * left, 0.5 + left * 1.5))
					* CFrame.Angles(age * 4, i, age * 3)
				return nil
			end, function()
				stone:Destroy()
			end)
			fx:solid({ cf = CFrame.new(), on = stone, size = Vector3.new(0.9, 0.7, 0.8), color = STONE, time = time })
		end
		fx:shake(0.35, floor)
		fx:sound("space_big", { volume = 0.8 })
		fx:hum("space_loop", 0.6)
	end,
	drain = function(fx)
		fx:puff("streak", { amount = 3, scale = 0.6, dir = -UP, spread = 40, color = VIOLET })
	end,
	shut = function(fx)
		local floor = Paint.ground(fx.at)
		fx:pillar({ at = floor, tall = 16, width = 1.6, time = 0.3, color = VIOLET })
		fx:flat("impactBurst", {
			at = floor + UP * 2,
			face = true,
			size = 12,
			time = 0.13,
			color = VIOLET,
			glow = 2.2,
			turn = math.random(360),
		})
		press(fx, floor, fx.radius, 0.9)
		fx:light({ at = floor + UP * 3, range = 20, color = VIOLET })
		fx:sound("space_hit", { volume = 0.9 })
	end,
	hit = tap,
}

return Space

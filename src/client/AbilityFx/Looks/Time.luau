--!strict
-- How the Time abilities look: old gold clock faces with moving hands, afterimages that come late, and things that
-- hang still and then all happen at once.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Time: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local WHITE = Paint.WHITE
local GOLD = Color3.fromRGB(240, 170, 40)
local PALE = Color3.fromRGB(255, 214, 110)
local BRONZE = Color3.fromRGB(150, 104, 40)
local RUST = Color3.fromRGB(150, 78, 36)
local GREY = Color3.fromRGB(150, 146, 136)
local STONE = Color3.fromRGB(186, 176, 152)

-- Shared pieces -----------------------------------------------------------------------------------------------------------

-- Two directions that lie in the plane facing `dir`: up the dial, and to its right.
local function plane(dir: Vector3): (Vector3, Vector3)
	if math.abs(dir.Y) > 0.9 then
		return Vector3.zAxis, Vector3.xAxis
	end
	local right = dir:Cross(UP).Unit
	return right:Cross(dir).Unit, right
end

type Dial = { size: number, time: number, dir: Vector3?, turns: number?, from: number?, color: Color3?, soft: boolean? }

-- An old clock face with two hands that sweep `turns` times and stop at twelve.
local function dial(fx: Fx, place: Paint.Place, o: Dial)
	local dir = o.dir or UP
	local up, right = plane(dir)
	local turns, reach, start = o.turns or 1, o.size * 0.5, os.clock()
	local first = Paint.where(place) or fx.at
	local color = o.color or GOLD
	fx:flat("circleTime", {
		at = first,
		on = if typeof(place) == "Instance" and place:IsA("BasePart") then place else nil,
		dir = dir,
		size = o.size,
		from = o.from or 0.5,
		time = o.time,
		color = color,
		glow = if o.soft then 1.1 else 2,
		alpha = if o.soft then 0.4 else 0.1,
		spin = 12,
		double = true,
	})
	for i, long in { 0.8, 0.5 } do
		fx:beam(
			place,
			function()
				local k = math.clamp((os.clock() - start) / o.time, 0, 1)
				local a = (k - 1) * turns * math.pi * 2 / (if i == 1 then 1 else 6)
				local middle = Paint.where(place) or first
				return middle + (up * math.cos(a) + right * math.sin(a)) * reach * long
			end,
			{ time = o.time, width = 0.16 + o.size * 0.025 * i, color = if i == 1 then PALE else color, strip = "ray" }
		)
	end
end

-- A bell stroke you can see: thin rings leave one after the other.
local function toll(fx: Fx, at: Vector3, size: number, dir: Vector3?)
	for i = 0, 2 do
		fx:after(i * 0.07, function()
			fx:ring({
				at = at,
				dir = dir,
				from = size * 0.2,
				to = size * (0.75 + i * 0.25),
				time = 0.34,
				color = if i == 0 then PALE else GOLD,
				thick = 0.16,
			})
		end)
	end
end

-- The moment held back lets go.
local function release(fx: Fx, at: Vector3, power: number)
	local r = 2 + 4 * power
	fx:puff("glow", { at = at, amount = 1, scale = r * 0.4, color = GOLD })
	fx:flat("impactBurst", {
		at = at,
		face = true,
		size = r * 1.9,
		from = 0.5,
		time = 0.12,
		turn = math.random(360),
		color = GOLD,
		glow = 2.2,
	})
	fx:puff("streak", { at = at, amount = 6 + 12 * power, scale = 0.7 + 0.4 * power, color = GOLD })
	fx:puff("mote", { at = at, amount = 6 + 10 * power, speed = { 1, 5 }, life = { 0.6, 1.3 }, color = GOLD })
	fx:shake(0.12 + 0.3 * power, at)
end

-- Falling sand.
local function sand(fx: Fx, at: Vector3, amount: number, area: number)
	fx:puff("dust", { at = at, amount = math.ceil(amount * 0.3), area = area, color = GOLD, scale = 0.6 })
	fx:puff("ember", {
		at = at,
		amount = amount,
		area = area,
		dir = UP,
		spread = 60,
		speed = { 3, 9 },
		accel = -UP * 18,
		color = GOLD,
	})
end

-- A piece of time that others can ride on: moved by the look itself.
local function carrier(fx: Fx, at: Vector3): BasePart
	local part: BasePart = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency, part.Size, part.Position = 1, Vector3.one * 0.2, at
	part.Parent = fx.part.Parent
	return part
end

-- A cast: a small dial closes in the hand.
local function windUp(size: number, sound: string?): (Fx) -> ()
	return function(fx)
		local hand = fx:hand(0)
		dial(fx, hand + fx.dir * 0.8, { size = size, time = 0.4, dir = fx.dir, turns = 1, from = 1.5 })
		fx:gather({ at = hand, radius = 2.2, time = 0.25, color = GOLD })
		fx:sound(sound or "time_cast", { volume = 0.7 })
	end
end

local function tap(fx: Fx)
	fx:strike({ size = 1.6, puff = "mote" })
	toll(fx, fx.at, 2.6, fx.dir)
	fx:sound("time_hit", { volume = 0.6 })
end

-- 1-5 --------------------------------------------------------------------------------------------------------------------

Time["Second Knock"] = {
	cast = function(fx)
		fx:puff("mote", { at = fx:hand(1), amount = 6, color = GOLD })
		fx:sound("wing", { volume = 0.4 })
	end,
	punch = function(fx)
		local at = fx:hand(1) + fx.dir * 2
		fx:puff("streak", { at = at, amount = 8, dir = fx.dir, spread = 25, color = PALE })
		fx:ring({ at = at + fx.dir, dir = fx.dir, from = 0.4, to = 2.6, time = 0.2, color = PALE, thick = 0.2 })
		-- The same arm, again, late.
		for i = 1, 3 do
			fx:after(i * 0.09, function()
				fx:ghost({ time = 0.5, color = GOLD, alpha = 0.6 + i * 0.08, drift = fx.dir * 2 })
			end)
		end
	end,
	wait = function(fx)
		-- A pale fist hangs where the blow went, and a dial counts one second round it.
		fx:figure("fist", { at = fx.at, size = 3.4, time = 1, from = 0.7, color = PALE, glow = 2.2, bob = 0.1 })
		dial(fx, fx.at - fx.dir * 0.3, { size = 6, time = 1, dir = fx.dir, turns = 1 })
		fx:every(0.25, 4, function(i)
			fx:sound("tick", { at = fx.at, volume = 0.35 + i * 0.05 })
		end)
	end,
	knock = function(fx)
		release(fx, fx.at, 0.8)
		toll(fx, fx.at, 11, fx.dir)
		fx:figure("fist", { at = fx.at, size = 6.5, from = 0.4, time = 0.28, color = PALE, glow = 3 })
		fx:light({ range = 18, color = GOLD })
		fx:sound("bell_low", { volume = 0.9 })
	end,
	hit = tap,
}

local function splinter(fx: Fx, still: boolean)
	local on = fx.part
	local dir = fx.dir
	-- A long arrow: gold shaft, bright head, two feathers.
	local function along(far: number): () -> Vector3?
		return function()
			return if on.Parent then on.Position + dir * far else nil
		end
	end
	fx:beam(along(-3.4), along(1.6), { width = 0.5, color = GOLD, taper = false, grow = 0.02 })
	fx:flat("glint", { on = on, offset = dir * 1.7, face = true, size = 3, color = PALE, glow = 2.6 })
	for side = -1, 1, 2 do
		fx:flat("feather", {
			on = on,
			offset = dir * -3 + UP * side * 0.55,
			face = true,
			size = 1.7,
			turn = side * 35,
			color = GOLD,
			glow = 2,
		})
	end
	if not still then
		fx:ribbon(function()
			return if on.Parent then on.Position else fx.at
		end, { time = 3, width = 1.3, life = 0.3, color = GOLD })
	end
end

Time["Hung Arrow"] = {
	cast = windUp(2.4),
	shot = function(fx)
		splinter(fx, false)
	end,
	shotEnd = function() end,
	hung = function(fx)
		splinter(fx, true)
		toll(fx, fx.at, 8, fx.dir)
		local on = fx.part
		fx:flat(
			"circleTime",
			{ on = on, face = true, size = 7.5, from = 0.2, color = GOLD, glow = 1.8, alpha = 0.1, spin = -90 }
		)
		fx:sound("tick", { volume = 0.6 })
		fx:hum("time_loop", 0.2)
		fx:onEnd(function(how)
			if how == "break" then
				fx:shatter({ amount = 8, size = 0.4, color = GOLD, material = M.Glass, speed = 12 })
				fx:sound("glass_small", { volume = 0.5 })
			end
		end)
	end,
	clap = function(fx)
		local at = fx:hand(0)
		fx:puff("glow", { at = at, amount = 1, scale = 1.4, color = WHITE })
		toll(fx, at, 8, fx.dir)
		fx:sound("clap", { volume = 0.7 })
	end,
	loose = function(fx)
		splinter(fx, false)
		fx:puff("streak", { amount = 7, dir = fx.dir, spread = 16, color = PALE })
		fx:sound("time_cast", { volume = 0.5, pitch = 1.3 })
	end,
	looseEnd = function(fx)
		release(fx, fx.at, 0.7)
		fx:shatter({ amount = 6, size = 0.35, color = GOLD, material = M.Glass, speed = 14 })
		fx:sound("time_hit", { volume = 0.6 })
	end,
	hit = tap,
}

-- A thread laid along recorded steps; `draw` is the time it takes to run along it.
local function thread(fx: Fx, path: any, draw: number, life: number, width: number)
	if type(path) ~= "table" or #path < 2 then
		return
	end
	local n = #path
	fx:ribbon(function(k)
		local f = 1 + k * (n - 1)
		local i = math.clamp(math.floor(f), 1, n - 1)
		return (path[i] :: Vector3):Lerp(path[i + 1], f - i)
	end, { time = draw, width = width, life = life, color = GOLD, strip = "thread", puff = "mote", rate = 40 })
end

-- Pale outlines left standing along a path, the oldest fading last.
local function outlines(fx: Fx, body: Model, path: any, amount: number, time: number)
	if type(path) ~= "table" or #path < 2 then
		return
	end
	local turn, here = body:GetPivot().Rotation, body:GetPivot().Position
	for i = 1, amount do
		local spot = path[math.clamp(math.floor(1 + (#path - 1) * i / amount), 1, #path)] :: Vector3
		fx:after(time * i / amount, function()
			-- not on top of the body itself, or it turns into one bright block
			if (spot - here).Magnitude > 2.5 then
				fx:ghost({ of = body, at = CFrame.new(spot) * turn, time = 0.8, color = GOLD, alpha = 0.5 })
			end
		end)
	end
end

Time["Thread Back"] = {
	cast = function(fx)
		fx:sound("time_cast", { volume = 0.6 })
	end,
	thread = function(fx)
		thread(fx, fx.data.path, 0.4, 0.9, 1.2)
		outlines(fx, fx.caster, fx.data.path, 5, 0.45)
		dial(fx, Paint.ground(fx.to) + UP * 0.2, { size = 7, time = 0.7, turns = -2 })
		fx:sound("time_loop", { volume = 0.5, pitch = 1.4 })
	end,
	back = function(fx)
		local at = fx.at
		fx:gather({ at = at, radius = 5, time = 0.12, color = GOLD })
		-- A clock stands round the body and runs backwards, and the thread winds in with it.
		dial(fx, at, { size = 10, time = 0.7, dir = fx.dir, turns = -3 })
		fx:spiral({
			on = fx.caster,
			from = 5,
			to = 1.2,
			up = 5,
			turns = -2,
			time = 0.45,
			width = 1.1,
			color = GOLD,
			strip = "thread",
		} :: any)
		toll(fx, Paint.ground(at) + UP * 0.4, 8)
		sand(fx, Paint.ground(at) + UP, 14, 2)
		fx:sound("chime_soft", { volume = 0.7 })
	end,
}

Time["Pay Later"] = {
	cast = windUp(3.4),
	guard = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = GOLD, edge = PALE, fill = 0.9, line = 0.2 })
		-- The ring the unpaid blows will hang on.
		fx:flat("circleTime", {
			on = fx.part,
			offset = Vector3.new(0, -0.6, 0),
			dir = UP,
			size = 7,
			color = GOLD,
			glow = 1.6,
			alpha = 0.3,
			spin = 70,
			double = true,
		})
		fx:sound("guard_up", { volume = 0.6 })
	end,
	bead = function(fx)
		-- A blow becomes a bead of light circling the waist.
		local on = fx.target or fx.caster
		local bead, phase = carrier(fx, fx.at), math.random() * 6.28
		fx:each(3.2, function(k, _, age)
			local middle = Paint.where(on) or fx.at
			local a, r = phase + age * 3.4, 3 + 1.5 * math.max(0, 0.25 - age) * 4
			bead.Position = middle + Vector3.new(math.cos(a) * r, -0.5 + math.sin(a * 2) * 0.25, math.sin(a) * r)
			return if k > 0.98 then false else nil
		end, function()
			bead:Destroy()
		end)
		fx:flat("glow", { on = bead, face = true, size = 1.5, time = 3.2, color = PALE, glow = 3 })
		fx:flat("coin", { on = bead, face = true, size = 0.75, time = 3.2, color = GOLD, glow = 2 })
		fx:ribbon(function()
			return if bead.Parent then bead.Position else fx.at
		end, { time = 3.1, width = 0.4, life = 0.3, color = GOLD })
		fx:sound("guard_hit", { volume = 0.5, pitch = 1.3 })
	end,
	owing = function(fx)
		local on = fx.target or fx.caster
		fx:flat("circleTime", {
			on = fx.part,
			offset = Vector3.new(0, -2.8, 0),
			dir = UP,
			size = 6,
			color = BRONZE,
			glow = 1.4,
			alpha = 0.3,
			spin = -50,
			double = true,
		})
		fx:aura({ target = on, color = BRONZE, fill = 0.95, line = 0.5, pulse = 2 })
		fx:every(0.5, nil, function()
			fx:sound("tick", { volume = 0.3 })
		end)
	end,
	forgiven = function(fx)
		fx:flutter("coin", { amount = 10, size = 0.5, speed = 9, up = 11, color = PALE, glow = 2.4 })
		toll(fx, fx.at, 6)
		fx:sound("chime_soft", { volume = 0.7 })
	end,
	paid = function(fx)
		fx:gather({ at = fx.at, radius = 4, time = 0.1, color = BRONZE })
		fx:strike({ size = 2.4, puff = "mote" })
		toll(fx, fx.at, 5)
		fx:sound("bell_low", { volume = 0.5, pitch = 1.2 })
	end,
	hit = tap,
}

Time["Turned Glass"] = {
	cast = function(fx)
		windUp(3)(fx)
		-- The glass is turned over in the hands.
		fx:figure("jar", { at = fx:hand(0) + UP * 1.2, size = 2.6, time = 0.5, color = GOLD, spin = 360 })
	end,
	sand = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		dial(fx, floor + UP * 0.15, { size = r * 2, time = math.max(fx.time, 0.5), turns = 1, soft = true })
		fx:flat("ringThin", { at = floor + UP * 0.2, dir = UP, size = r * 2, color = GOLD, glow = 1.8, alpha = 0.2 })
		-- Sand pours down from high up in threads and spreads over the ground.
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2
			local spot = floor + Vector3.new(math.cos(a), 0, math.sin(a)) * r * 0.62
			fx:beam(spot + UP * 15, spot, { width = 0.5, color = GOLD, strip = "water", flow = -3, alpha = 0.25 })
		end
		fx:stream("ember", {
			offset = CFrame.new(0, 12, 0),
			rate = 40,
			area = r * 0.9,
			dir = -UP,
			spread = 4,
			speed = { 9, 14 },
			life = { 0.8, 1.1 },
			color = GOLD,
		})
		fx:stream("dust", { rate = 6, area = r * 0.8, color = GOLD, scale = 0.7 })
		fx:sound("time_cast", { volume = 0.5 })
		fx:hum("time_loop", 0.35)
	end,
	leap = function(fx)
		-- Turned over: every grain leaps back up at once.
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:puff("ember", {
			at = floor + UP * 0.4,
			amount = 60,
			area = r * 0.9,
			dir = UP,
			spread = 6,
			speed = { 16, 34 },
			life = { 0.5, 0.9 },
			color = PALE,
		})
		toll(fx, floor + UP * 0.4, r)
		dial(fx, floor + UP * 0.15, { size = r * 2, time = math.max(fx.time, 0.5), turns = -3, soft = true })
		fx:stream("ember", { rate = 22, area = r * 0.9, dir = UP, spread = 5, speed = { 8, 16 }, color = GOLD })
		fx:shake(0.25, floor)
		fx:sound("time_big", { volume = 0.6 })
	end,
	turn = function(fx)
		fx:flat("circleTime", { face = true, size = 2.6, time = 0.3, color = PALE, spin = 400 })
	end,
	hit = tap,
}

-- 6-10 -------------------------------------------------------------------------------------------------------------------

Time["Rust Touch"] = {
	cast = function(fx)
		fx:puff("dust", { at = fx:hand(1), amount = 4, scale = 0.5, color = RUST })
		fx:sound("breath", { volume = 0.4 })
	end,
	twist = function(fx)
		-- The palm turns like a key: brown flakes come off in a screw.
		local at = fx:hand(1)
		fx:spiral({
			at = at,
			axis = fx.dir,
			from = 0.4,
			to = 3,
			up = 8,
			turns = 1.5,
			time = 0.22,
			width = 0.8,
			color = RUST,
		} :: any)
		fx:flutter(
			"leaf",
			{ at = at + fx.dir * 3, amount = 16, size = 0.65, dir = fx.dir * 14, color = RUST, glow = 1.2 }
		)
		fx:sound("time_cast", { volume = 0.6, pitch = 0.8 })
	end,
	rust = function(fx)
		-- A small cracked dial over the head: its hand shows how long it lasts.
		local on = fx.target or fx.caster
		local over = carrier(fx, fx.at + UP * 5)
		fx:each(nil, function()
			over.Position = (Paint.where(on) or fx.at) + UP * 5
			return nil
		end, function()
			over:Destroy()
		end)
		fx:flat("figureClock", { on = over, face = true, size = 4.4, color = Color3.fromRGB(214, 112, 48), glow = 1.8 })
		fx:flat("markCrack", { on = over, face = true, size = 3.4, color = PALE, glow = 1.2, alpha = 0.3 })
		fx:aura({ target = on, color = RUST, edge = BRONZE, fill = 0.55, line = 0.3 })
		fx:stream("dust", { on = on, rate = 6, area = 1.2, height = 3, scale = 0.45, color = RUST })
		fx:every(0.7, nil, function()
			fx:flutter(
				"leaf",
				{ at = Paint.where(on), amount = 3, size = 0.5, speed = 3, up = 2, color = RUST, glow = 0.7 }
			)
		end)
		fx:sound("tick", { volume = 0.6, pitch = 0.7 })
	end,
	hit = function(fx)
		fx:strike({ size = 1.8, puff = "dust" })
		fx:flutter("leaf", { amount = 10, size = 0.38, speed = 9, color = RUST, glow = 0.8 })
		fx:sound("time_hit", { volume = 0.6, pitch = 0.8 })
	end,
}

Time["Golden Seam"] = {
	cast = windUp(3.4),
	mended = function(fx)
		dial(fx, Paint.ground(fx.at) + UP * 0.2, { size = 8, time = 0.6, turns = -2 })
		fx:sound("chime_soft", { volume = 0.6 })
	end,
	seam = function(fx)
		-- Broken stones fly back to their places, then gold runs through the joints.
		local size = fx.data.size
		local length, tall = 12, 3.6
		if typeof(size) == "Vector3" then
			length, tall = math.max(size.X, size.Z), size.Y
		end
		local along = fx.dir:Cross(UP)
		along = if along.Magnitude > 0.1 then along.Unit else Vector3.xAxis
		local floor = Paint.ground(fx.at)
		local face = CFrame.lookAlong(floor, fx.dir)
		local count = math.floor(length / 2.4)
		local gap = length / count
		local seams: { { Vector3 } } = {}
		for row = 0, 1 do
			local slide = if row == 0 then 0 else gap * 0.35
			for i = 1, count do
				local x = (i - (count + 1) / 2) * gap + slide * (if i == count then 0 else 1)
				local home = face * CFrame.new(x, tall * (0.25 + row * 0.5), 0)
				local away = home
					* CFrame.new((math.random() - 0.5) * 9, math.random() * 5, (math.random() - 0.5) * 8)
					* CFrame.Angles(math.random() * 3, math.random() * 3, math.random() * 3)
				local holder = carrier(fx, away.Position)
				local delay = (i + row * 2) * 0.025
				fx:each(nil, function(_, _, age)
					local k = math.clamp((age - delay) / 0.3, 0, 1)
					holder.CFrame = away:Lerp(home, k * k)
					return nil
				end, function()
					holder:Destroy()
				end)
				fx:solid({
					cf = CFrame.new(),
					on = holder,
					size = Vector3.new(gap * 0.95, tall * 0.48, 1.3 + (i % 2) * 0.25),
					color = BRONZE:Lerp(GREY, 0.45 + (i * 7 % 5) * 0.08),
					material = M.Limestone,
					rise = 0.02,
				})
				if i < count then
					local top = home.Position + along * gap * 0.5 * (if along:Dot(face.RightVector) > 0 then 1 else -1)
					table.insert(seams, { top - UP * tall * 0.26, top + UP * tall * 0.26 })
				end
			end
		end
		fx:after(0.36, function()
			for _, line in seams do
				for _, side in { -1, 1 } do
					local out = fx.dir * side * 0.85
					local bend = along * (math.random() - 0.5) * 1.1
					fx:beam(line[1] + out, line[2] + out + bend, { width = 0.6, color = GOLD, taper = false })
				end
			end
			for _, side in { -1, 1 } do
				local out = fx.dir * side * 0.85 + UP * tall * 0.5
				fx:beam(
					floor - along * length * 0.48 + out,
					floor + along * length * 0.48 + out,
					{ width = 0.6, color = GOLD, taper = false, grow = 0.25 }
				)
			end
			fx:puff("mote", { at = floor + UP * 2, amount = 18, area = length * 0.4, dir = UP, color = GOLD })
			fx:light({ at = floor + UP * 3 + fx.dir * 2, range = 14, color = GOLD, time = 0.5 })
			fx:sound("bell_low", { volume = 0.5, pitch = 1.5 })
		end)
		fx:sound("rumble", { volume = 0.5 })
		fx:onEnd(function(how)
			fx:shatter({ at = floor + UP * 2, amount = 14, size = 1, color = STONE, area = length * 0.35, speed = 12 })
			fx:puff("mote", { at = floor + UP * 2, amount = 14, area = length * 0.35, color = GOLD })
			if how then
				fx:sound("stomp", { volume = 0.6 })
			end
		end)
	end,
	hit = tap,
}

-- A see-through body of old light standing on a moving part.
local function standing(fx: Fx, color: Color3, gap: number)
	fx:every(gap, nil, function()
		local cf = CFrame.lookAlong(fx.part.Position, fx.part.CFrame.LookVector)
		fx:ghost({ at = cf, time = gap * 2.6, color = color, alpha = 0.78 })
	end)
end

Time["Yesterday's Self"] = {
	cast = windUp(4),
	yesterday = function(fx)
		standing(fx, BRONZE:Lerp(GOLD, 0.5), 0.09)
		dial(fx, Paint.ground(fx.at) + UP * 0.2, { size = 8, time = 0.8, turns = -3 })
		fx:flat("circleTime", {
			on = fx.part,
			offset = Vector3.new(0, 0, 0.9),
			face = true,
			size = 4.6,
			color = GOLD,
			glow = 1.2,
			alpha = 0.5,
			spin = -60,
		})
		fx:sound("summon", { volume = 0.6 })
		fx:onEnd(function()
			sand(fx, fx.part.Position, 22, 1.4)
			fx:sound("vanish", { volume = 0.5 })
		end)
	end,
	late = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		fx:slash({ at = from + UP, dir = fx.at - from, radius = 5, tilt = 40, time = 0.13, width = 1.4, color = GOLD })
		toll(fx, fx.at, 3.5)
		fx:sound("tick", { volume = 0.6 })
	end,
	hit = tap,
}

Time["Forerunner"] = {
	cast = function(fx)
		fx:puff("mist", { amount = 6, area = 1.4, color = PALE })
		fx:sound("time_cast", { volume = 0.6 })
	end,
	double = function(fx)
		-- Pale, a moment ahead of itself, and no dust under its feet.
		standing(fx, PALE, 0.09)
		fx:stream("mist", { rate = 5, scale = 0.6, color = PALE })
		toll(fx, fx.at, 5)
		fx:sound("appear", { volume = 0.6 })
		fx:onEnd(function()
			fx:puff("mist", { amount = 10, area = 1.5, color = PALE })
			fx:puff("mote", { amount = 14, area = 1.5, color = WHITE })
			fx:sound("vanish", { volume = 0.5 })
		end)
	end,
	bluff = function(fx)
		local dir = (fx.to - fx.at) * Vector3.new(1, 0, 1)
		dir = if dir.Magnitude > 0.1 then dir.Unit else fx.dir
		local front = fx.at + dir * 2.4
		dial(fx, front, { size = 6, time = 0.9, dir = dir, turns = 1, color = PALE })
		fx:gather({ at = front, radius = 5, time = 0.8, color = PALE })
		-- Raised arms, then nothing comes.
		for _, side in { -1, 1 } do
			local out = dir:Cross(UP).Unit * side
			fx:ribbon(function(k)
				return fx.at + out * (1.4 + math.sin(k * 3.1) * 1.3) + UP * (k * 4 - 0.6)
			end, { time = 0.5, width = 0.8, life = 0.5, color = WHITE })
		end
		fx:after(0.95, function()
			fx:puff("mist", { at = front, amount = 6, color = PALE })
		end)
		fx:sound("time_cast", { volume = 0.6 })
	end,
}

Time["Hurried Heart"] = {
	cast = function(fx)
		fx:figure("heart", { at = fx.at + UP * 0.6 + fx.dir * 1.3, size = 1.8, time = 0.4, color = GOLD, from = 1.6 })
		fx:sound("heartbeat", { volume = 0.7 })
	end,
	beat = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.4
		for i = 0, 1 do
			fx:after(i * 0.16, function()
				fx:ring({ at = floor, from = 1, to = 9 + i * 5, time = 0.35, color = GOLD, thick = 0.3 })
				fx:figure(
					"heart",
					{ at = fx.at + UP * 0.5, size = 4 + i * 2, from = 0.5, time = 0.24, color = GOLD, glow = 2.4 }
				)
				fx:sound("heartbeat", { volume = 0.7, pitch = 1 + i * 0.15 })
			end)
		end
		dial(fx, floor - UP * 0.2, { size = 12, time = 1, turns = 5 })
		fx:shake(0.15, fx.at)
	end,
	hurried = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = GOLD, edge = PALE, fill = 0.92, line = 0.35, pulse = 3 })
		local last = Paint.where(on) or fx.at
		fx:every(0.14, nil, function(i)
			local now = Paint.where(on) or last
			if (now - last).Magnitude > 1.2 then
				fx:ghost({ of = on, time = 0.35, color = if i % 2 == 0 then GOLD else PALE, alpha = 0.6 })
			end
			last = now
		end)
		fx:stream("streak", { on = on, rate = 5, area = 1.4, dir = UP, spread = 10, scale = 0.6, color = GOLD })
		fx:every(0.25, nil, function(i)
			fx:sound("tick", { volume = 0.16, pitch = if i % 2 == 0 then 1.4 else 1.2 })
		end)
	end,
	second = function(fx)
		fx:slash({ at = fx.at, dir = fx.dir, radius = 2.4, tilt = 60, time = 0.1, width = 0.8, color = PALE })
		fx:sound("tick", { volume = 0.5, pitch = 1.3 })
	end,
	spent = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = GREY, fill = 0.85, line = 0.6 })
		fx:stream("mist", { on = on, rate = 5, area = 1, scale = 0.5, color = GREY })
		fx:sound("breath", { volume = 0.5 })
	end,
	hit = tap,
}

-- 11-15 ------------------------------------------------------------------------------------------------------------------

Time["Sun Noose"] = {
	cast = function(fx)
		-- The noose is swung overhead once.
		fx:ribbon(function(k)
			local a = k * math.pi * 4
			return fx.at + Vector3.new(math.cos(a) * 3.4, 4 + k, math.sin(a) * 3.4)
		end, { time = 0.36, width = 0.7, life = 0.2, color = GOLD, strip = "rope" })
		fx:sound("wing", { volume = 0.6 })
	end,
	miss = function(fx)
		local from = fx:hand(1)
		fx:beam(from, fx.at, { width = 0.6, time = 0.4, color = GOLD, strip = "rope", sag = 2 })
		fx:sound("wing", { volume = 0.4 })
	end,
	caught = function(fx)
		release(fx, fx.at, 0.35)
		fx:ring({ from = 4, to = 1.5, time = 0.18, color = PALE, thick = 0.3 })
		fx:sound("snap", { volume = 0.7 })
	end,
	rope = function(fx)
		-- Three strands of daylight plaited together.
		local a, b = fx.data.a, fx.data.b
		for i = 1, 3 do
			local phase = i / 3 * math.pi * 2
			local function strand(place: any, wide: number): () -> Vector3?
				return function()
					local at = Paint.where(place)
					local t = os.clock() * 5 + phase
					return at and at + Vector3.new(math.cos(t), math.sin(t), math.sin(t + 1)) * wide
				end
			end
			fx:beam(strand(a, 0.12), strand(b, 0.4), {
				width = if i == 1 then 1.3 else 0.9,
				color = if i == 1 then PALE else GOLD,
				strip = "rope",
				sag = 0.8,
				wave = 0.35,
				flow = 1.5,
				taper = false,
			})
		end
		fx:hum("time_loop", 0.3)
		fx:onEnd(function(how)
			fx:puff("mote", { at = Paint.where(b), amount = 14, area = 1.5, color = GOLD })
			if how then
				fx:sound("snap", { at = Paint.where(b), volume = 0.7 })
			end
		end)
	end,
	bound = function(fx)
		-- A sun caught in the loop.
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = GOLD, edge = PALE, fill = 0.85, line = 0.2 })
		for i = 0, 1 do
			fx:flat("ringDouble", {
				on = fx.part,
				offset = Vector3.new(0, -0.9 + i * 1.3, 0),
				dir = (UP + Vector3.new(0.25 - i * 0.5, 0, 0.15)).Unit,
				size = 6,
				color = GOLD,
				glow = 1.8,
				spin = 140 - i * 280,
				double = true,
			})
		end
		-- Every move they make smears.
		fx:every(0.2, nil, function()
			fx:ghost({ of = on, time = 0.5, color = GOLD, alpha = 0.85 })
		end)
	end,
	hit = tap,
}

local function smoke(fx: Fx)
	fx:puff("smoke", { amount = 9, area = 1.6, scale = 1, color = STONE, speed = { 2, 7 } })
	fx:puff("mist", { amount = 8, area = 2, scale = 1.2, color = PALE })
end

Time["Keeper's Box"] = {
	cast = function(fx)
		local box = fx:hand(0) + fx.dir * 0.6
		fx:solid({
			cf = CFrame.lookAlong(box, fx.dir),
			size = Vector3.new(1.3, 0.8, 0.9),
			color = Color3.fromRGB(60, 26, 22),
			material = M.Wood,
			time = 0.5,
			rise = 0.05,
		})
		fx:beam(
			box - fx.dir * 0.2 + UP * 0.45,
			box + UP * 3,
			{ width = 1.2, time = 0.5, color = WHITE, strip = "smoke" }
		)
		fx:sound("time_cast", { volume = 0.5 })
	end,
	smoke = function(fx)
		smoke(fx)
		if fx.data.old then
			dial(fx, Paint.ground(fx.at) + UP * 0.2, { size = 7, time = 0.6, turns = 3 })
		else
			dial(fx, Paint.ground(fx.at) + UP * 0.2, { size = 7, time = 0.6, turns = -3 })
		end
		fx:sound("breath", { volume = 0.6 })
	end,
	old = function(fx)
		-- The old master: a long pale mane that hangs and trails.
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = STONE, edge = PALE, fill = 0.94, line = 0.4 })
		for i = -2, 2 do
			fx:beam(function()
				local head = on:FindFirstChild("Head") :: BasePart?
				return head and head.CFrame * Vector3.new(i * 0.22, 0.35, 0.5)
			end, function()
				local head = on:FindFirstChild("Head") :: BasePart?
				local t = os.clock() * 1.6 + i
				return head
					and head.CFrame
						* Vector3.new(i * 0.5 + math.sin(t) * 0.25, -3.1 + math.abs(i) * 0.4, 1.5 + math.cos(t) * 0.3)
			end, { width = 0.35, color = GREY, strip = "thread", alpha = 0.4, sag = 0.4, wave = 0.2 })
		end
		fx:stream("mist", { on = on, rate = 3, area = 1.5, scale = 0.6, color = PALE })
	end,
	young = function(fx)
		-- The light youth: bright quick trails from both hands and heels.
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = GOLD, edge = WHITE, fill = 0.94, line = 0.15 })
		local time = math.max(fx.time, 0.5)
		for _, name in { "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
			fx:ribbon(function()
				local limb = on:FindFirstChild(name) :: BasePart?
				return if limb and fx.alive then limb.CFrame * Vector3.new(0, -0.9, 0) else fx.at
			end, { time = time, width = 0.45, life = 0.22, color = GOLD })
		end
		fx:stream("mote", { on = on, rate = 6, area = 1.2, color = GOLD })
	end,
	heavy = function(fx)
		release(fx, fx.at, 0.5)
		fx:ring({ at = Paint.ground(fx.at) + UP * 0.4, from = 1, to = 7, time = 0.3, color = PALE, thick = 0.4 })
		fx:mark("crack", { at = fx.at, size = 7, color = GOLD })
		fx:sound("bell_low", { volume = 0.6 })
	end,
	dart = function(fx)
		fx:rush({ time = fx.time, color = PALE, ghosts = 4, width = 1.6, puff = "mote" })
		fx:sound("dash", { volume = 0.6 })
	end,
	hit = tap,
}

Time["Still Hour"] = {
	cast = windUp(5, "time_big"),
	still = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		local time = math.max(fx.time, 0.5)
		fx:dome({ at = floor, from = 2, to = r, time = 0.4, glass = true, color = PALE, alpha = { 0.2, 0.6, 1 } })
		fx:flat(
			"circleTime",
			{ at = floor + UP * 0.15, dir = UP, size = r * 2, color = GOLD, glow = 1.6, alpha = 0.25, spin = 0 }
		)
		fx:flat(
			"ringThin",
			{ at = floor + UP * 0.25, dir = UP, size = r * 2.04, color = PALE, glow = 2.4, alpha = 0.1 }
		)
		-- The hands stand still, tremble, and only move when the hour is over.
		local start = os.clock()
		for i, long in { 0.85, 0.55 } do
			fx:beam(floor + UP * 0.35, function()
				local age = os.clock() - start
				local shiver = math.sin(age * 40) * 0.012
				local a = i * 2 + shiver + math.max(0, age - time + 0.35) * 14
				return floor + UP * 0.35 + Vector3.new(math.cos(a), 0, math.sin(a)) * r * long
			end, { width = 0.8, color = PALE })
		end
		-- Dust hangs in the air.
		fx:puff("mote", {
			at = floor + UP * 5,
			amount = 50,
			area = r * 0.8,
			speed = { 0, 0.4 },
			life = { time * 0.8, time },
			accel = Vector3.zero,
			scale = 0.8,
			color = PALE,
		})
		-- Only whoever stands inside sees the world go grey.
		local viewer = workspace.CurrentCamera
		if viewer and (viewer.Focus.Position - floor).Magnitude < r + 6 then
			fx:tint(Color3.fromRGB(196, 192, 178), 0.3)
		end
		fx:sound("time_big", { volume = 0.8 })
		fx:hum("time_loop", 0.3)
		fx:onEnd(function()
			toll(fx, floor + UP * 0.5, r)
			fx:puff("ember", { at = floor + UP * 2, amount = 30, area = r * 0.7, dir = UP, spread = 40, color = GOLD })
			fx:sound("bell_low", { volume = 1 })
			fx:shake(0.45, floor)
		end)
	end,
	spark = function(fx)
		-- A blow that has not happened yet: it hangs on the body until the hour ends.
		local on = fx.target
		local from = Paint.where(fx.data.from) or fx.at - fx.dir
		local way = if (from - fx.at).Magnitude > 0.1 then (from - fx.at).Unit else -fx.dir
		local at = fx.at + way * 1.6 + Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * 2
		local time = math.clamp(fx.time, 0.2, 4)
		fx:flat("impactBurst", {
			at = at,
			face = true,
			size = 2.6,
			time = time,
			turn = math.random(360),
			color = PALE,
			glow = 2.4,
			fadeOut = 0.1,
		})
		fx:flat("glow", { at = at, face = true, size = 2, time = time, color = GOLD, glow = 1.6, alpha = 0.4 })
		if on then
			fx:ghost({ of = on, time = 0.5, color = PALE, alpha = 0.7 })
		end
		fx:sound("tick", { volume = 0.5 })
	end,
	all = function(fx)
		release(fx, fx.at, 0.9)
		for i = 1, 4 do
			fx:after(i * 0.03, function()
				local side = Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5)
				fx:slash({
					at = fx.at,
					dir = side,
					radius = 3.2,
					tilt = i * 47,
					time = 0.08,
					width = 1,
					color = if i % 2 == 0 then GOLD else PALE,
				})
			end)
		end
		fx:freeze(0.05)
		fx:sound("time_hit", { volume = 0.9 })
	end,
	hit = tap,
}

Time["Buried Moment"] = {
	cast = windUp(2.6),
	marble = function(fx)
		-- A glass marble of light sinks into the ground and goes on ticking there.
		local floor = Paint.ground(fx.at)
		local ball = carrier(fx, floor + UP * 2.4)
		fx:each(nil, function(_, _, age)
			ball.Position = floor + UP * (2.4 - 2.2 * math.clamp((age - 0.1) / 0.4, 0, 1))
			return nil
		end, function()
			ball:Destroy()
		end)
		fx:flat("glow", { on = ball, face = true, size = 2.6, color = GOLD, glow = 2 })
		fx:flat("bubble", { on = ball, face = true, size = 1.5, color = PALE, glow = 2.2 })
		fx:after(0.5, function()
			fx:ring({ at = floor + UP * 0.3, from = 0.4, to = 4, time = 0.4, color = GOLD, thick = 0.14 })
		end)
		fx:flat(
			"circleTime",
			{ at = floor + UP * 0.12, dir = UP, size = 6, color = GOLD, glow = 1.3, alpha = 0.2, spin = 30 }
		)
		fx:every(1, nil, function()
			fx:ring({ at = floor + UP * 0.2, from = 0.4, to = 3.4, time = 0.6, color = GOLD, thick = 0.12 })
			fx:sound("tick", { at = floor, volume = 0.22 })
		end)
		fx:sound("trap_set", { volume = 0.5 })
	end,
	rise = function(fx)
		local floor = Paint.ground(fx.at)
		dial(fx, floor + UP * 0.2, { size = fx.radius * 2, time = 0.35, turns = -3 })
		fx:gather({ at = floor + UP * 2, radius = fx.radius, time = 0.32, color = GOLD })
		fx:ghost({
			at = CFrame.lookAlong(floor + UP * 3, fx.dir),
			time = 0.7,
			color = GOLD,
			alpha = 0.4,
			drift = UP * 5,
			grow = 1.3,
		})
		fx:sound("trap_go", { volume = 0.7 })
	end,
	deed = function(fx)
		local floor = Paint.ground(fx.at)
		release(fx, floor + UP * 2, 1)
		fx:pillar({ at = floor, tall = 15, width = 4, time = 0.35, color = GOLD })
		toll(fx, floor + UP * 0.4, fx.radius * 1.2)
		fx:mark("crack", { at = floor, size = fx.radius * 2, color = GOLD, glow = 2 })
		fx:shatter({ at = floor + UP, amount = 10, size = 0.9, color = STONE, dir = UP, speed = 22 })
		fx:light({ at = floor + UP * 3, range = 20, color = GOLD })
		fx:sound("time_big", { volume = 0.9 })
	end,
	hit = tap,
}

Time["Borrowed Morning"] = {
	cast = function(fx)
		fx:puff("mote", { at = fx:hand(1), amount = 8, color = GOLD })
		fx:sound("time_cast", { volume = 0.5, pitch = 1.2 })
	end,
	apple = function(fx)
		local from = Paint.where(fx.data.from) or fx:hand(1)
		local on, time = fx.target or fx.caster, math.max(fx.time, 0.2)
		local apple = carrier(fx, from)
		fx:each(time, function(k)
			local goal = (Paint.where(on) or fx.at) + UP
			apple.CFrame = CFrame.new(from:Lerp(goal, k) + UP * math.sin(k * math.pi) * 4)
				* CFrame.Angles(k * 5, k * 4, 0)
			return nil
		end, function()
			apple:Destroy()
		end)
		fx:solid({
			cf = CFrame.new(),
			on = apple,
			round = true,
			size = Vector3.new(1.7, 1.6, 1.7),
			color = Color3.fromRGB(255, 196, 70),
			material = M.Neon,
			time = time,
			rise = 0.02,
			sink = 0.02,
		})
		fx:solid({
			cf = CFrame.new(0, 0.6, 0),
			on = apple,
			column = true,
			size = Vector3.new(0.14, 0.4, 0.14),
			color = BRONZE,
			material = M.Wood,
			time = time,
			rise = 0.02,
			sink = 0.02,
		})
		fx:flat("leaf", {
			on = apple,
			offset = Vector3.new(0.25, 0.75, 0),
			face = true,
			size = 0.6,
			time = time,
			color = Color3.fromRGB(190, 230, 120),
			glow = 1.4,
		})
		fx:flat("glow", { on = apple, face = true, size = 3.4, time = time, color = GOLD, glow = 2, alpha = 0.3 })
		fx:ribbon(function()
			return if apple.Parent then apple.Position else fx.at
		end, { time = time, width = 1.5, life = 0.5, color = GOLD, puff = "mote" })
		fx:sound("wing", { volume = 0.35 })
	end,
	morning = function(fx)
		-- The body as it was this morning steps into the body as it is now.
		local on = fx.target or fx.caster
		local floor = Paint.ground(fx.at)
		local cf = on:GetPivot()
		for i = 1, 3 do
			fx:after((3 - i) * 0.07, function()
				fx:ghost({
					of = on,
					at = cf + cf.LookVector * -i * 1.1,
					time = 0.45,
					color = PALE,
					alpha = 0.55,
					drift = cf.LookVector * i * 2.4,
				})
			end)
		end
		dial(fx, floor + UP * 0.2, { size = 8, time = 0.9, turns = -2 })
		-- The sun of that morning rises again behind the body.
		local sun = carrier(fx, floor)
		fx:each(1.1, function(k)
			sun.Position = floor + cf.LookVector * 3 + UP * (1 + 6 * (1 - (1 - k) ^ 3))
			return nil
		end, function()
			sun:Destroy()
		end)
		fx:figure("sun", { on = sun, size = 9, from = 0.5, time = 1.1, color = GOLD, glow = 2, spin = 25 })
		for i = -2, 2 do
			local a = i * 0.45
			fx:beam(
				fx.at + UP * 0.4,
				fx.at + Vector3.new(math.sin(a) * 9, 9 * math.cos(a), 0),
				{ width = 1.6, time = 0.7, color = GOLD, alpha = 0.2 }
			)
		end
		fx:puff("mote", { amount = 18, area = 2, dir = UP, spread = 25, color = GOLD, life = { 0.8, 1.5 } })
		fx:aura({ target = on, time = 0.9, color = GOLD, edge = PALE, fill = 0.6 })
		fx:sound("heal", { volume = 0.7 })
	end,
}

-- 16-20 ------------------------------------------------------------------------------------------------------------------

Time["Lifeline"] = {
	cast = windUp(3),
	line = function(fx)
		local on = fx.target or fx.caster
		thread(fx, fx.data.path, 0.5, 0.9, 1.3)
		outlines(fx, on, fx.data.path, 6, 0.75)
		-- The hand of the Fate holds the end.
		fx:beam(
			fx:hand(1),
			on,
			{ width = 0.8, time = math.max(fx.time, 0.3), color = GOLD, strip = "thread", sag = 1, taper = false }
		)
		dial(fx, Paint.ground(fx.to) + UP * 0.2, { size = 10, time = math.max(fx.time, 0.3), turns = -2 })
		fx:sound("time_cast", { volume = 0.6 })
	end,
	refused = function(fx)
		fx:flutter("star", { amount = 6, size = 0.4, color = GOLD, glow = 2 })
		fx:sound("snap", { volume = 0.6 })
	end,
	safe = function(fx)
		local on = fx.target or fx.caster
		fx:gather({ at = fx.at, radius = 5, time = 0.1, color = GOLD })
		-- The hand of the Fate closes over the head and holds the thread up.
		fx:figure("hand", { on = on, offset = UP * 7.5, size = 6.5, from = 1.5, time = 0.9, color = GOLD, glow = 2 })
		fx:beam(on, fx.at + UP * 6.5, { width = 0.7, time = 0.9, color = GOLD, strip = "thread", taper = false })
		toll(fx, Paint.ground(fx.at) + UP * 0.4, 10)
		fx:spiral({
			on = on,
			from = 3,
			to = 1.4,
			up = 5,
			turns = 2.5,
			time = 0.5,
			width = 1.2,
			color = GOLD,
			strip = "thread",
		} :: any)
		fx:aura({ target = on, time = 0.6, color = GOLD, edge = PALE, fill = 0.92 })
		fx:sound("chime_soft", { volume = 0.8 })
	end,
}

Time["Dry Rot"] = {
	cast = function(fx)
		fx:puff("dust", { at = fx:hand(0), amount = 6, scale = 0.6, color = GREY })
		fx:sound("breath", { volume = 0.6 })
	end,
	drift = function(fx)
		-- Grey seeds on a slow wind.
		local on, r = fx.part, fx.radius
		fx:stream("mist", { on = on, rate = 18, area = r * 0.7, scale = 1.5, color = STONE })
		fx:stream("star", { on = on, rate = 16, area = r * 0.8, scale = 0.5, speed = { 0.5, 3 }, color = PALE })
		fx:every(0.14, nil, function()
			fx:flutter("feather", {
				at = on.Position,
				amount = 2,
				size = 1,
				area = r * 0.7,
				speed = 3,
				up = 1.5,
				fall = 3,
				dir = fx.dir * 9,
				color = PALE,
				glow = 1.2,
			})
		end)
		fx:hum("time_loop", 0.25)
	end,
	driftEnd = function(fx)
		fx:puff("mist", { amount = 10, area = 2.5, scale = 1.2, color = GREY })
		fx:flutter(
			"feather",
			{ amount = 8, size = 0.6, area = 2, speed = 6, up = 4, fall = 3, color = STONE, glow = 0.8 }
		)
	end,
	rot = function(fx)
		-- What it touches goes grey, cracks, and falls to yellow flakes.
		local r, floor = fx.radius, Paint.ground(fx.at)
		local time = math.clamp(fx.time, 0.5, 3)
		fx:flat("markScorch", { at = floor + UP * 0.08, size = r * 2.4, time = time + 1, color = GREY, glow = 0.5 })
		fx:mark("crack", { at = floor, size = r * 2, time = time + 0.8, color = GOLD, glow = 1.4 })
		fx:every(0.18, math.ceil(time / 0.18), function()
			fx:flutter("leaf", {
				at = fx.at + UP * math.random() * 2,
				amount = 3,
				size = 0.7,
				area = r * 0.7,
				speed = 3,
				up = 2,
				fall = 8,
				color = Color3.fromRGB(214, 184, 96),
				glow = 0.9,
			})
		end)
		fx:puff("dust", { at = floor + UP, amount = 7, area = r * 0.6, scale = 0.8, color = GREY })
		fx:sound("paper", { volume = 0.5, pitch = 0.7 })
	end,
	hit = function(fx)
		fx:strike({ size = 1.8, puff = "dust" })
		fx:flutter("leaf", { amount = 8, size = 0.4, speed = 7, color = GREY, glow = 0.7 })
		fx:sound("time_hit", { volume = 0.5, pitch = 0.75 })
	end,
}

Time["Great Pendulum"] = {
	cast = windUp(5, "time_big"),
	weight = function(fx)
		-- A bright weight on a cord hung from nowhere. It is over the middle at 0.75 s, then every 1.5 s.
		local reach, time = fx.radius, math.max(fx.time, 1)
		local floor = Paint.ground(fx.at)
		local hook = floor + UP * 34
		local cord = 31
		local widest = math.asin(math.clamp(reach / cord, 0, 0.9))
		local bob = carrier(fx, floor)
		local start = os.clock()
		local function place(age: number): Vector3
			local a = -widest * math.cos(age / 1.5 * math.pi)
			return hook + fx.dir * math.sin(a) * cord - UP * math.cos(a) * cord
		end
		bob.Position = place(0)
		fx:each(time, function(_, _, age)
			bob.CFrame = CFrame.lookAt(place(age), hook)
			return nil
		end, function()
			bob:Destroy()
		end)
		local face = fx.dir:Cross(UP).Unit
		dial(fx, hook, { size = 13, time = time, dir = face, turns = time / 1.5 })
		for i = 0, 1 do
			fx:beam(hook, bob, {
				width = 0.9 - i * 0.55,
				time = time,
				color = if i == 0 then GOLD else WHITE,
				taper = false,
				grow = 0.25,
			})
		end
		-- The weight: a bronze disc with a dial on both faces and light behind it.
		fx:solid({
			cf = CFrame.fromMatrix(Vector3.zero, UP, -Vector3.xAxis),
			on = bob,
			round = true,
			size = Vector3.one * 3.6,
			color = BRONZE,
			material = M.Metal,
			time = time,
		})
		fx:flat("figureClock", { on = bob, face = true, size = 8, time = time, color = GOLD, glow = 2.2 })
		fx:flat("glow", { on = bob, face = true, size = 12, time = time, color = GOLD, glow = 1.3, alpha = 0.5 })
		fx:ribbon(function()
			return if bob.Parent then bob.Position else fx.at
		end, { time = time, width = 4.4, life = 0.3, color = GOLD, core = false })
		fx:light({ on = bob, range = 16, time = time, color = GOLD })
		-- The lane it sweeps, shown before the first pass.
		fx:beam(
			floor - fx.dir * reach + UP * 0.3,
			floor + fx.dir * reach + UP * 0.3,
			{ width = 1.4, time = time, color = GOLD, alpha = 0.55 }
		)
		fx:every(1.5, math.max(1, math.floor(time / 1.5)), function()
			if os.clock() - start < time then
				fx:sound("wing", { at = floor, volume = 0.8, pitch = 0.6 })
			end
		end)
	end,
	pass = function(fx)
		local middle = Paint.ground((fx.at + fx.to) / 2)
		fx:puff(
			"dust",
			{ at = middle + UP, amount = 10, area = 4, scale = 1, dir = fx.to - fx.at, spread = 40, color = STONE }
		)
		fx:mark("crack", { at = middle, size = 8, color = GOLD, time = 1.2 })
		fx:shake(0.35, middle)
		fx:sound("bell_low", { at = middle, volume = 0.6, pitch = 0.8 })
	end,
	hit = function(fx)
		release(fx, fx.at, 0.6)
		fx:sound("time_hit", { volume = 0.8 })
	end,
}

Time["Send It Back"] = {
	cast = function(fx)
		fx:sound("time_cast", { volume = 0.5 })
	end,
	palm = function(fx)
		-- A dial stands before the open palm with its hands running backwards.
		local on = fx.target or fx.caster
		local front = carrier(fx, fx.at)
		fx:each(nil, function()
			local cf = on:GetPivot()
			front.CFrame = cf * CFrame.new(0, 0.6, -2.8)
			return nil
		end, function()
			front:Destroy()
		end)
		dial(fx, front, { size = 5.5, time = math.max(fx.time, 0.4), dir = fx.dir, turns = -2 })
		fx:stream("mote", { on = front, rate = 12, area = 2, color = GOLD })
		fx:sound("guard_up", { volume = 0.5 })
	end,
	caught = function(fx)
		fx:flat(
			"impactBurst",
			{ face = true, size = 3.6, time = 0.36, color = PALE, glow = 3, turn = math.random(360), fadeOut = 0.05 }
		)
		for i = 0, 2 do
			fx:after(i * 0.08, function()
				fx:ring({ dir = fx.dir, from = 3.6 - i, to = 0.6, time = 0.2, color = GOLD, thick = 0.16 })
			end)
		end
		fx:sound("time_hit", { volume = 0.7 })
	end,
	back = function(fx)
		local on = fx.part
		fx:flat("glow", { on = on, face = true, size = 3.2, color = WHITE, glow = 2.4 })
		fx:flat("circleTime", { on = on, face = true, size = 3.4, color = GOLD, glow = 2.2, spin = -500 })
		fx:ribbon(function()
			return if on.Parent then on.Position else fx.at
		end, { time = 3, width = 1.3, life = 0.35, color = GOLD, puff = "mote" })
		fx:sound("counter", { volume = 0.7 })
	end,
	backEnd = function(fx)
		release(fx, fx.at, 0.55)
		toll(fx, fx.at, 5)
		fx:sound("time_hit", { volume = 0.7 })
	end,
	hit = tap,
}

Time["The Ripe Moment"] = {
	cast = windUp(3),
	ripe = function(fx)
		-- A ring closes round the weapon every two seconds. When it shuts, the blade flashes.
		local on = fx.target or fx.caster
		local hand = carrier(fx, fx.at)
		fx:each(nil, function()
			hand.Position = Paint.hand(on, 1) or fx.at
			return nil
		end, function()
			hand:Destroy()
		end)
		local age0 = os.clock()
		local function close()
			fx:flat(
				"ringThin",
				{ on = hand, face = true, size = 2.6, from = 4, time = 1.7, color = GOLD, glow = 2.2, alpha = 0.1 }
			)
		end
		fx:after(0.3, close)
		fx:every(2, nil, function()
			if os.clock() - age0 < 1 then
				return
			end
			fx:flat("impactBurst", { on = hand, face = true, size = 6, time = 0.25, color = GOLD, glow = 2, turn = 20 })
			fx:puff("streak", { at = hand.Position, amount = 6, scale = 0.6, color = PALE })
			fx:aura({ target = on, time = 0.35, color = GOLD, edge = PALE, fill = 0.88 })
			fx:sound("chime_soft", { volume = 0.7 })
			fx:after(0.3, close)
		end)
		-- The hour opens as a great clock behind the body, then closes into the hand.
		fx:flat("circleTime", {
			at = fx.at + fx.dir * 3 + UP * 3,
			face = true,
			size = 11,
			from = 1.2,
			time = 0.7,
			color = GOLD,
			glow = 2,
			spin = 90,
		})
		fx:spiral({ on = on, from = 4, to = 1, up = 5, turns = 1.5, time = 0.5, width = 1.1, color = GOLD })
		fx:flat(
			"circleTime",
			{ on = hand, face = true, size = 3.2, color = GOLD, glow = 1.6, alpha = 0.15, spin = 180 }
		)
		fx:sound("buff", { volume = 0.5 })
	end,
	cut = function(fx)
		-- One white line, and only then the world notices.
		local side = fx.dir:Cross(UP)
		side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
		local far = side * 7 + UP * 2.6
		fx:beam(fx.at - far, fx.at + far, { width = 1.7, time = 0.4, color = PALE, grow = 0.05 })
		fx:flat("circleTime", { face = true, size = 13, from = 0.5, time = 0.5, color = GOLD, glow = 2, spin = 0 })
		fx:freeze(0.08)
		fx:lens(-6, 0.05, 0.2)
		fx:after(0.12, function()
			release(fx, fx.at, 0.9)
		end)
		fx:sound("time_big", { volume = 0.9 })
	end,
	twice = function(fx)
		fx:slash({ dir = fx.dir, radius = 5.5, tilt = -40, time = 0.12, width = 1.9, color = GOLD })
		fx:sound("time_hit", { volume = 0.6 })
	end,
	hit = tap,
}

return Time

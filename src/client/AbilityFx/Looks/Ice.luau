--!strict
-- How each Ice ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
-- Ice is quiet: clean cut blocks, thin lines that draw themselves, light that hangs still and fades slowly.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Ice: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = math.pi * 2
local M = Enum.Material
local WHITE = Color3.fromHex("b4e4ff") -- tinted: pure white vanishes in daylight
local PALE = Color3.fromHex("cdeeff")
local OLD = Color3.fromHex("4f8fd6")
local LILAC = Color3.fromHex("d9c9ff")
local HEART = Color3.fromHex("fff0d8")

-- Shared pieces -------------------------------------------------------------------------------------------------------------

local function round(a: number, radius: number): Vector3
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

local function flatOf(dir: Vector3): Vector3
	local way = dir * FLAT
	return if way.Magnitude > 0.05 then way.Unit else Vector3.zAxis
end

-- A few points of light that stand still, turn a little and go out slowly.
local function glimmer(fx: Fx, at: Vector3, area: number, amount: number, size: number)
	for i = 1, amount do
		fx:after(0.07 * (i - 1), function()
			fx:flat("glint", {
				at = at + Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * 2 * area,
				face = true,
				size = size * (0.6 + math.random() * 0.7),
				time = 0.75,
				spin = 25,
				color = WHITE,
				glow = 2.4,
				fadeOut = 0.5,
			})
		end)
	end
end

-- Flakes that hang in the air and sink.
local function snow(fx: Fx, at: Vector3, area: number, amount: number, speed: number?)
	fx:flutter("snow", {
		at = at,
		amount = amount,
		size = 0.45,
		area = area,
		speed = speed or 1.5,
		up = 1,
		fall = 1.6,
		time = 1.8,
		color = WHITE,
	})
end

-- Frost flowers that grow over the ground.
local function frost(fx: Fx, at: Vector3, radius: number, time: number?)
	fx:mark("frost", {
		at = Paint.ground(at),
		size = radius * 2,
		time = time or 2,
		from = 0.15,
		fadeIn = 0.35,
		fadeOut = 0.9,
		color = PALE,
		glow = 1.2,
		alpha = 0.15,
	})
end

-- Ice that comes apart into small clear chips, without a bang.
local function chips(fx: Fx, at: Vector3, amount: number, size: number, speed: number?)
	fx:shatter({
		at = at,
		amount = amount,
		size = size,
		speed = speed or 9,
		material = M.Glass,
		alpha = 0.25,
		area = size * 1.6,
		color = PALE,
		time = 1,
	})
	snow(fx, at, size * 2, math.ceil(amount * 0.6), 3)
end

-- A thin clean ring that opens, or closes when `from` is bigger.
local function halo(fx: Fx, o: { at: Vector3?, dir: Vector3?, from: number, to: number, time: number, color: Color3? })
	local most = math.max(o.from, o.to)
	fx:flat("ringThin", {
		at = o.at,
		dir = o.dir,
		double = o.dir ~= nil,
		size = o.to * 2,
		from = o.from / o.to,
		time = o.time + 0.15,
		fadeIn = math.min(0.18, 0.05 + most * 0.012),
		fadeOut = o.time * 0.6,
		color = o.color or WHITE,
		-- a big ring is a wide band too, so it has to be fainter
		glow = if most > 4 then 1.2 else 2.2,
		alpha = if most > 4 then 0.5 else 0,
	})
end

-- Keeps a look on the body the server moves. The message can come before the body does, so it is looked up by its number.
local function follow(fx: Fx, fn: ((root: BasePart, dt: number, age: number) -> ())?, done: (() -> ())?)
	local root: BasePart? = fx.data.part
	fx:each(nil, function(_, dt, age)
		if not root then
			local all = workspace:FindFirstChild("AbilityThings")
			for _, model in if all then all:GetChildren() else {} do
				if model:IsA("Model") and model:GetAttribute("Thing") == fx.id then
					root = model.PrimaryPart
				end
			end
		end
		local found = root
		if found and found.Parent then
			fx.part.CFrame = found.CFrame
			if fn then
				fn(found, dt, age)
			end
		end
		return nil
	end, done)
end

local function hush(fx: Fx, at: Vector3, radius: number)
	fx:puff("mist", { at = at, amount = 5, area = radius, scale = 0.7, speed = { 0.4, 1.4 }, color = WHITE })
end

-- A cut block: a clear outside, a second one turned inside it, and one bright line down an edge.
local function block(fx: Fx, frame: CFrame, size: Vector3, color: Color3, rise: number, time: number?)
	fx:solid({ cf = frame, size = size, color = color, material = M.Glass, alpha = 0.3, rise = rise, time = time })
	fx:solid({
		cf = frame * CFrame.Angles(0, math.pi / 4, 0),
		size = Vector3.new(size.X * 0.74, size.Y * 1.04, size.Z * 0.74),
		color = WHITE,
		material = M.Glacier,
		alpha = 0.35,
		rise = rise * 1.3,
		time = time,
	})
end

-- A thin line that draws itself: `points` in order.
local function trace(fx: Fx, points: { Vector3 }, time: number, width: number, life: number, color: Color3?)
	fx:ribbon(function(k)
		local at = k * (#points - 1) + 1
		local i = math.min(math.floor(at), #points - 1)
		return points[i]:Lerp(points[i + 1], at - i)
	end, {
		time = time,
		width = width,
		life = life,
		strip = "ray",
		color = color or WHITE,
		tail = fx.c.main,
		ease = false,
	})
end

-- A crooked line from a to b that keeps to the ground.
local function crooked(a: Vector3, b: Vector3, steps: number, bend: number): { Vector3 }
	local side = flatOf(b - a):Cross(UP)
	local points = { a }
	for i = 1, steps - 1 do
		local at = a:Lerp(b, i / steps) + side * (if i % 2 == 0 then 1 else -1) * bend * (0.4 + math.random())
		table.insert(points, Paint.ground(at) + UP * 0.2)
	end
	table.insert(points, b)
	return points
end

-- Looks every Ice ability shares; an ability may write its own.
local SHARED: { [string]: (Fx) -> () } = {
	cast = function(fx)
		local hand = fx:hand()
		fx:flat(
			"circleIce",
			{ at = hand + fx.dir * 0.8, dir = fx.dir, size = 2.6, time = 0.4, turn = 15, color = PALE, double = true }
		)
		fx:flat("glint", { at = hand, face = true, size = 2, time = 0.5, color = WHITE, glow = 2.4 })
		hush(fx, hand, 0.3)
		fx:voice("cast", { volume = 0.5 })
	end,
	hit = function(fx)
		-- One frost flower opens on the spot and hangs there.
		local at = fx.at - fx.dir * 0.6
		fx:flat("snow", {
			at = at,
			face = true,
			size = 4.6,
			time = 0.7,
			from = 0.2,
			spin = 12,
			color = fx.c.main,
			glow = 1.8,
			fadeOut = 0.45,
		})
		halo(fx, { at = at, dir = fx.dir, from = 0.5, to = 3, time = 0.5, color = fx.c.main })
		chips(fx, at, 6, 0.45, 9)
		glimmer(fx, at, 1.4, 2, 1.6)
		fx:voice("hit", { volume = 0.55 })
	end,
	hem = function(fx)
		-- A hem of ice round the feet.
		local body = fx.target
		local feet = Paint.ground(Paint.where(body or fx.at) or fx.at)
		for i = 1, 6 do
			local out = round(i / 6 * TAU, 1.35)
			fx:solid({
				cf = CFrame.lookAlong(feet + out + UP * 0.45, out) * CFrame.Angles(0.22, 0, 0),
				size = Vector3.new(1.5, 0.9 + (i % 3) * 0.3, 0.5),
				color = PALE,
				material = M.Glass,
				alpha = 0.25,
				rise = 0.2,
				time = 1,
			})
		end
		frost(fx, feet, 3.4, 1.6)
		snow(fx, feet + UP * 2, 1.6, 5)
		fx:voice("hit", { volume = 0.5 })
	end,
	floor = function(fx)
		-- A puddle that has set.
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:solid({
			cf = CFrame.new(floor + UP * 0.08),
			column = true,
			size = Vector3.new(r * 2, 0.18, r * 2),
			color = PALE,
			material = M.Glacier,
			alpha = 0.2,
			rise = 0.4,
		})
		fx:flat(
			"markFrost",
			{ at = floor + UP * 0.2, size = r * 1.9, color = WHITE, glow = 1.1, alpha = 0.2, from = 0.1, fadeIn = 0.5 }
		)
		glimmer(fx, floor + UP, r * 0.6, 3, 1.8)
		fx:sound("glass_small", { volume = 0.35, pitch = 1.3 })
	end,
	slide = function(fx)
		local body = fx.target or fx.caster
		fx:stream(
			"star",
			{ on = body, time = 0.9, rate = 16, area = 0.8, offset = CFrame.new(0, -2.6, 0), scale = 0.7 }
		)
		for side = -1, 1, 2 do
			fx:ribbon(function()
				local cf = body:GetPivot()
				return (cf * CFrame.new(side * 0.6, -2.85, 0)).Position
			end, { time = 0.9, width = 0.22, life = 0.6, strip = "ray", flat = UP, color = WHITE })
		end
	end,
}

-- The freeze itself: a clear block closes round the body, hangs still and falls off.
Ice["Ice"] = {
	frozen = function(fx)
		local body = fx.target or fx.caster
		local at = Paint.where(body) or fx.at
		local time = math.max(fx.time, 0.6)
		block(fx, body:GetPivot() * CFrame.new(0, -0.2, 0), Vector3.new(4.8, 6.2, 3.8), PALE, 0.12, time)
		frost(fx, at, 5, time + 1)
		glimmer(fx, at, 2.2, 5, 2.4)
		hush(fx, at, 2)
		fx:voice("big", { volume = 0.6 })
		fx:after(time, function()
			chips(fx, Paint.where(body) or at, 14, 0.7)
			fx:sound("glass_small", { at = at, volume = 0.6 })
		end)
	end,
}

-- 1 Needle Fan ----------------------------------------------------------------------------------------------------------------

-- A slim glass rod with a thread of light in it.
local function needle(fx: Fx, frame: CFrame?, on: BasePart?, time: number?)
	local lie = CFrame.Angles(math.pi / 2, 0, 0)
	for i, wide in { 0.46, 0.2 } do
		fx:solid({
			cf = (frame or CFrame.new()) * lie,
			on = on,
			column = true,
			size = Vector3.new(wide, 4.2 - i * 0.2, wide),
			color = if i == 1 then fx.c.main else WHITE,
			material = if i == 1 then M.Glass else M.Neon,
			alpha = if i == 1 then 0.2 else 0,
			rise = 0.05,
			time = time,
		})
	end
end

local function needleShot(fx: Fx)
	local part = fx.part
	needle(fx, nil, part)
	fx:ribbon(function()
		return part.Position
	end, { time = math.max(fx.time, 0.2), width = 1.1, life = 0.26, strip = "ray", color = fx.c.main, core = false })
end

local function needleEnd(fx: Fx)
	if fx.target then
		return
	end
	-- It stays where it struck.
	needle(fx, CFrame.lookAlong(fx.at - fx.dir * 0.7, fx.dir), nil, 3)
	fx:flat("snow", { face = true, size = 3, time = 0.8, from = 0.2, spin = 20, color = fx.c.main, glow = 1.6 })
	fx:sound("glass_small", { volume = 0.25, pitch = 1.6 })
end

Ice["Needle Fan"] = {
	cast = function(fx)
		local hand, dir = fx:hand(), flatOf(fx.dir)
		-- The fan is there for a blink before it flies.
		for i = -2, 2 do
			local way = CFrame.fromAxisAngle(UP, math.rad(i * 13)):VectorToWorldSpace(dir)
			trace(fx, { hand, hand + way * 5 }, 0.08, 0.9, 0.3, fx.c.main)
		end
		fx:flat("snow", {
			at = hand + dir,
			face = true,
			size = 5,
			time = 0.45,
			from = 0.2,
			spin = 40,
			color = fx.c.main,
			glow = 1.6,
		})
		fx:voice("cast", { volume = 0.6 })
	end,
	needle = needleShot,
	needleEnd = needleEnd,
	stuck = function(fx)
		local body = fx.target or fx.caster
		local part = fx.part
		local a = math.random() * TAU
		local out = round(a, 1)
		local tilt =
			CFrame.lookAlong(out * 1.5 + UP * (math.random() * 2 - 0.8), -out + UP * (math.random() - 0.5) * 0.5)
		needle(fx, tilt, part)
		fx:flat("glint", { on = body, offset = out * 2.4, face = true, size = 1.1, color = WHITE, glow = 2, spin = 20 })
		fx:onEnd(function()
			local at = (Paint.where(body) or fx.at) + out * 1.6
			chips(fx, at, 3, 0.25, 5)
			fx:sound("glass_small", { at = at, volume = 0.2, pitch = 1.5 })
		end)
	end,
}

-- 2 Rink Rail -----------------------------------------------------------------------------------------------------------------

Ice["Rink Rail"] = {
	skate = function(fx)
		local body = fx.caster
		for side = -1, 1, 2 do
			fx:ribbon(function(k)
				local cf = body:GetPivot()
				return (cf * CFrame.new(side * 0.55 + math.sin(k * 30) * 0.3, -2.75, 0.4)).Position
			end, { time = 3, width = 0.25, life = 0.7, strip = "ray", flat = UP, color = WHITE })
		end
		fx:stream("star", { on = body, time = 3, rate = 14, area = 0.6, offset = CFrame.new(0, -2.6, 1), scale = 0.8 })
		fx:sound("dash", { volume = 0.4, pitch = 1.2 })
	end,
	rail = function(fx)
		local size: Vector3 = fx.data.size or Vector3.new(3, 0.3, 6)
		local frame = CFrame.lookAlong(fx.at, fx.dir)
		fx:solid({
			cf = frame * CFrame.new(0, 0.17, 0),
			size = Vector3.new(size.X, 0.34, size.Z),
			color = WHITE,
			material = M.Glacier,
			alpha = 0.1,
			rise = 0.12,
		})
		-- Two bright edges run ahead of the feet.
		for side = -1, 1, 2 do
			fx:solid({
				cf = frame * CFrame.new(side * size.X / 2, 0.38, 0),
				size = Vector3.new(0.14, 0.2, size.Z),
				color = fx.c.main,
				material = M.Neon,
				alpha = 0.2,
				rise = 0.12,
			})
		end
		snow(fx, fx.at + UP * 0.6, 1.4, 2)
		fx:onEnd(function()
			chips(fx, fx.at + UP * 0.3, 4, 0.45, 5)
		end)
	end,
}

-- 3 Winter Stair --------------------------------------------------------------------------------------------------------------

local function square(fx: Fx)
	local dir = flatOf(fx.dir)
	local side = dir:Cross(UP)
	local floor, r = Paint.ground(fx.at) + UP * 0.2, fx.radius
	local a, b = dir * r, side * r
	trace(fx, { floor + a + b, floor + a - b, floor - a - b, floor - a + b, floor + a + b }, 0.2, 0.4, 0.35)
	frost(fx, floor, r * 1.2, 0.8)
	fx:sound("tick", { volume = 0.3, pitch = 1.4 })
end

local function iceBlock(fx: Fx)
	local size: Vector3 = fx.data.size or Vector3.new(5, 4, 5)
	local frame = CFrame.lookAlong(fx.at + UP * size.Y / 2, fx.dir)
	fx:solid({ cf = frame, size = size, color = fx.c.main, material = M.Glass, alpha = 0.28, rise = 0.16 })
	fx:solid({
		cf = frame * CFrame.new(0, -0.1, 0),
		size = Vector3.new(size.X * 0.62, size.Y - 0.6, size.Z * 0.62),
		color = OLD,
		material = M.Glacier,
		alpha = 0.35,
		rise = 0.2,
	})
	-- A cap of snow to stand on.
	fx:solid({
		cf = frame * CFrame.new(0, size.Y / 2 + 0.05, 0),
		size = Vector3.new(size.X + 0.15, 0.3, size.Z + 0.15),
		color = WHITE,
		material = M.Snow,
		rise = 0.16,
	})
	frost(fx, fx.at, size.X, 3)
	hush(fx, fx.at + UP * 0.5, size.X * 0.5)
	glimmer(fx, frame.Position + UP * size.Y / 2, size.X * 0.4, 2, 2.2)
	fx:sound("stomp", { volume = 0.45, pitch = 1.5 - size.Y * 0.05 })
	fx:sound("glass_small", { volume = 0.35, pitch = 0.8 })
	fx:shake(0.12, fx.at)
	fx:onEnd(function(how)
		if how == "break" then
			chips(fx, frame.Position, 12, 1.1, 12)
			fx:sound("glass_small", { at = fx.at, volume = 0.6, pitch = 0.8 })
		end
	end)
end

Ice["Winter Stair"] = { square = square, block = iceBlock }

-- 4 Rime Catch ----------------------------------------------------------------------------------------------------------------

Ice["Rime Catch"] = {
	arm = function(fx)
		local body = fx.caster
		local arm = body:FindFirstChild("Right Arm")
		if arm and arm:IsA("BasePart") then
			local limb: BasePart = arm
			fx:solid({
				on = limb,
				cf = CFrame.new(0, -0.4, 0),
				size = Vector3.new(1.35, 1.5, 1.35),
				color = PALE,
				material = M.Glass,
				alpha = 0.25,
				rise = 0.06,
			})
			fx:solid({
				on = limb,
				cf = CFrame.new(0, -0.4, 0) * CFrame.Angles(0, math.pi / 4, 0),
				size = Vector3.new(1.25, 1.2, 1.25),
				color = WHITE,
				material = M.Glacier,
				alpha = 0.3,
				rise = 0.06,
			})
			fx:flat("glint", { on = limb, face = true, size = 3, color = WHITE, glow = 2.4, spin = 30 })
			-- A frost flower opens before the raised arm: here is where the blade will stop.
			fx:flat("snow", {
				on = limb,
				offset = flatOf(fx.dir) * 1.6,
				face = true,
				size = 5.5,
				from = 0.2,
				spin = 25,
				color = fx.c.main,
				glow = 1.6,
			})
		end
		fx:sound("guard_up", { volume = 0.4, pitch = 1.3 })
	end,
	rime = function(fx)
		-- Crystals climb from the arm over the blade to the hands that hold it.
		local from = fx:hand()
		local body = fx.target
		local to = Paint.where(body or fx.at) or fx.at
		for i = 0, 2 do
			fx:after(0.05 * i, function()
				trace(fx, {
					from,
					from:Lerp(to, 0.35) + UP * (0.5 - i * 0.4),
					from:Lerp(to, 0.7) - UP * 0.3,
					to + UP * 0.4 * i,
				}, 0.22, 1.1, 0.8, fx.c.main)
			end)
		end
		for i = 1, 5 do
			local k = i / 5
			fx:after(0.05 * i, function()
				fx:solid({
					cf = CFrame.lookAlong(from:Lerp(to, k * 0.85), to - from) * CFrame.Angles(0, 0, i * 0.8),
					size = Vector3.one * (0.9 + 0.7 * k),
					color = if i % 2 == 0 then PALE else fx.c.main,
					material = M.Glass,
					alpha = 0.2,
					rise = 0.12,
					time = 0.95,
				})
			end)
		end
		fx:aura({ target = body, time = 1, color = fx.c.main, edge = WHITE, fill = 0.6 })
		frost(fx, to, 3.5)
		fx:flat("snow", {
			at = from:Lerp(to, 0.5) + UP,
			face = true,
			size = 9,
			time = 0.9,
			from = 0.2,
			spin = 10,
			color = fx.c.main,
			glow = 1.8,
		})
		fx:sound("counter", { volume = 0.5 })
		fx:voice("hit")
		fx:freeze(0.07)
	end,
}

-- 5 Black Ice -----------------------------------------------------------------------------------------------------------------

Ice["Black Ice"] = {
	black = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:solid({
			cf = CFrame.new(floor + UP * 0.04),
			column = true,
			size = Vector3.new(r * 2, 0.1, r * 2),
			color = OLD,
			material = M.Glass,
			alpha = 0.72,
			rise = 0.5,
		})
		-- One thin glint wanders over it now and then. That is all there is to see.
		fx:every(2.2, 6, function(i)
			if not fx.alive then
				return
			end
			local way = round(i * 2.4, r * 0.75)
			trace(fx, { floor + way + UP * 0.15, floor - way + UP * 0.15 }, 0.5, 0.3, 0.35)
		end)
		fx:sound("trap_set", { volume = 0.3, pitch = 1.2 })
	end,
}

-- 6 Snow Maiden ---------------------------------------------------------------------------------------------------------------

local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

Ice["Snow Maiden"] = {
	maiden = function(fx)
		local body, part = fx.caster, fx.part
		local root = body:GetPivot()
		local stand = CFrame.new(Paint.ground(fx.at) + UP * 3) * root.Rotation
		for _, name in LIMBS do
			local limb = body:FindFirstChild(name)
			if limb and limb:IsA("BasePart") then
				local head = name == "Head"
				fx:solid({
					cf = stand * root:ToObjectSpace(limb.CFrame),
					size = if head then Vector3.one * 1.35 else limb.Size * 1.03,
					round = head,
					color = if name == "Torso" then PALE else WHITE,
					material = M.Snow,
					rise = 0.05,
				})
			end
		end
		-- A wide hem of snow and a crown of frost: she is not just a copy.
		for i, wide in { 3.6, 2.9, 2.3 } do
			fx:solid({
				cf = CFrame.new(Paint.ground(fx.at) + UP * (0.35 + 0.75 * (i - 1))),
				column = true,
				size = Vector3.new(wide, 0.8, wide),
				color = WHITE,
				material = M.Snow,
				rise = 0.25,
			})
		end
		fx:flat("snow", { on = part, offset = UP * 3.2, face = true, size = 3, color = PALE, glow = 1.8, spin = 8 })
		fx:every(1.4, nil, function()
			fx:puff("mist", {
				at = stand.Position + UP * 1.4 + stand.LookVector,
				amount = 3,
				dir = stand.LookVector,
				spread = 15,
				speed = { 1, 3 },
				scale = 0.5,
				color = WHITE,
			})
		end)
		fx:flat(
			"markFrost",
			{ at = Paint.ground(fx.at) + UP * 0.15, size = 12, color = PALE, glow = 1, alpha = 0.35, fadeIn = 1 }
		)
		fx:stream("star", { rate = 4, area = 3, height = 5, scale = 0.7 })
		fx:sound("vanish", { volume = 0.35 })
	end,
	flakes = function(fx)
		local at = fx.at + UP * 0.5
		snow(fx, at, 1.6, 26, 9)
		snow(fx, at, 3, 12, 3)
		halo(fx, { at = Paint.ground(at) + UP * 0.3, from = 1, to = fx.radius, time = 0.7, color = PALE })
		fx:puff("mist", { at = at, amount = 12, area = 2, color = WHITE })
		frost(fx, at, fx.radius, 2.2)
		glimmer(fx, at, 3, 4, 2.4)
		fx:voice("big", { volume = 0.5 })
	end,
}

-- 7 Breath of the White Lady --------------------------------------------------------------------------------------------------

Ice["Breath of the White Lady"] = {
	breath = function(fx)
		local body, dir = fx.caster, flatOf(fx.dir)
		local wide, reach, time = math.rad(fx.data.angle or 130), fx.radius, fx.time
		fx:every(time / 9, 9, function(i)
			local from = body:GetPivot().Position
			local way = CFrame.fromAxisAngle(UP, wide * (0.5 - (i - 0.5) / 9)):VectorToWorldSpace(dir)
			local side = way:Cross(UP)
			local mouth = from + UP * 1.5 + way * 1.2
			-- Two long soft strokes that sink to the ground and run out along it.
			for s = -1, 1, 2 do
				fx:ribbon(function(k)
					return mouth
						+ way * reach * k
						+ side * s * (0.3 + 2 * k) * math.sin(k * 4 + i)
						- UP * 3.9 * math.min(1, k * 2.4)
				end, {
					time = 0.4,
					width = 1.5,
					life = 0.6,
					strip = "wind",
					color = WHITE,
					tail = fx.c.main,
					core = false,
					bright = 1.6,
				})
			end
			fx:puff(
				"mist",
				{ at = mouth, amount = 5, dir = way - UP * 0.2, spread = 12, speed = { 16, 34 }, color = WHITE }
			)
			fx:after(0.22, function()
				frost(fx, from + way * reach * 0.45, 4.4, 2)
				frost(fx, from + way * reach * 0.82, 5, 2)
				snow(fx, from + way * reach * 0.6, 3, 2)
			end)
		end)
		fx:sound("breath", { volume = 0.7 })
		fx:voice("cast", { volume = 0.4, pitch = 0.8 })
	end,
}

-- 8 Hairline Crack ------------------------------------------------------------------------------------------------------------

Ice["Hairline Crack"] = {
	crack = function(fx)
		local a = Paint.ground(fx.at + fx.dir * 1.5) + UP * 0.2
		local b = Paint.ground(fx.to) + UP * 0.2
		local line = crooked(a, b, 9, 0.8)
		trace(fx, line, 0.36, 1, 0.8, fx.c.main)
		-- Short side cracks.
		for i = 3, #line - 1, 2 do
			fx:after(0.04 * i, function()
				local out = flatOf(line[i] - line[i - 1]):Cross(UP) * (if i % 4 == 1 then 1.6 else -1.6)
				trace(fx, { line[i], line[i] + out * 1.4 }, 0.1, 0.5, 0.6, fx.c.main)
			end)
		end
		local target = fx.target
		if target then
			-- It goes up the body and waits.
			fx:after(0.34, function()
				local at = Paint.where(target) or b
				trace(fx, {
					at - UP * 2.6 + fx.dir * -1.2,
					at - UP + fx.dir * -1.3 + UP * 0.2,
					at + UP * 0.4 - fx.dir * 1.2,
					at + UP * 1.6 - fx.dir,
				}, 0.14, 0.8, 0.5, WHITE)
				fx:flat("markCrack", {
					on = target,
					offset = -fx.dir * 1.2,
					face = true,
					size = 6.5,
					time = 0.4,
					from = 0.2,
					color = fx.c.main,
					glow = 2.4,
				})
			end)
		end
		fx:sound("tick", { volume = 0.5, pitch = 1.3 })
	end,
	shatter = function(fx)
		local chill, at = fx.radius, fx.at
		local big = 0.85 + chill * 0.23
		chips(fx, at, 10 + 4 * math.floor(chill), 0.6 + 0.1 * chill, 12 + 3 * chill)
		-- The two halves of the frozen body slide apart along the line.
		for side = -1, 1, 2 do
			fx:slash({
				at = at,
				dir = fx.dir,
				radius = 3.4 * big,
				arc = 130,
				tilt = 65 * side,
				strip = "ray",
				width = 1.4 * big,
				time = 0.12,
				life = 0.45,
				color = fx.c.main,
				core = false,
			})
		end
		snow(fx, at, 1.4, 8 + 4 * math.floor(chill), 6 * big)
		for i = 1, 2 do
			halo(fx, {
				at = at,
				dir = if i == 1 then UP else fx.dir,
				from = 0.5,
				to = 5 * big,
				time = 0.55,
				color = WHITE,
			})
		end
		fx:flat("snow", {
			at = at,
			face = true,
			size = 7 * big,
			time = 0.8,
			from = 0.25,
			spin = 8,
			color = fx.c.main,
			glow = 2,
			fadeOut = 0.5,
		})
		frost(fx, at, 5 * big)
		glimmer(fx, at, 2.6 * big, 2 + math.floor(chill), 2.6)
		if chill >= 3 then
			fx:voice("big", { volume = 0.7 })
			fx:shake(0.25, at)
		else
			fx:voice("hit")
		end
	end,
}

-- 9 Plate on Plate ------------------------------------------------------------------------------------------------------------

-- Where each plate sits on the body, in the order they come.
local PLATES: { { place: CFrame, size: Vector3 } } = {
	{ place = CFrame.new(0, 0.1, -1.05), size = Vector3.new(2.1, 2, 0.35) },
	{ place = CFrame.new(0, 0.1, 1.05), size = Vector3.new(2.1, 2, 0.35) },
	{ place = CFrame.new(-1.75, 0.75, 0) * CFrame.Angles(0, 0, 0.35), size = Vector3.new(1.5, 0.35, 1.6) },
	{ place = CFrame.new(1.75, 0.75, 0) * CFrame.Angles(0, 0, -0.35), size = Vector3.new(1.5, 0.35, 1.6) },
	{ place = CFrame.new(0, -1.7, -0.9) * CFrame.Angles(-0.15, 0, 0), size = Vector3.new(2, 1.6, 0.35) },
}
local worn: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

Ice["Plate on Plate"] = {
	still = function(fx)
		local at = Paint.ground(fx.at)
		halo(fx, { at = at + UP * 0.2, from = 6, to = 2, time = 0.9, color = fx.c.main })
		frost(fx, at, 4)
		snow(fx, fx.at + UP * 2, 2.5, 8, 0.5)
		-- The cold stands round the body as one frost flower, then waits.
		fx:flat("snow", {
			at = fx.at + fx.dir * 2.5 + UP * 1.5,
			face = true,
			size = 7,
			time = 0.9,
			from = 1.4,
			fadeIn = 0.1,
			spin = 40,
			color = fx.c.main,
			glow = 1.8,
		})
	end,
	plate = function(fx)
		local body = fx.caster
		local n = (worn[body] or 0) + 1
		worn[body] = n
		local spot = PLATES[math.min(n, #PLATES)]
		local place, size = spot.place, spot.size
		local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local on: BasePart = root
		fx:solid({ on = on, cf = place, size = size, color = fx.c.main, material = M.Glass, alpha = 0.2, rise = 0.12 })
		fx:solid({
			on = on,
			cf = place,
			size = size * Vector3.new(0.75, 0.75, 1.25),
			color = WHITE,
			material = M.Glacier,
			alpha = 0.15,
			rise = 0.12,
		})
		local at = (on.CFrame * place).Position
		-- Each knock stamps a frost flower on the air, bigger with every plate.
		fx:flat("snow", {
			at = at,
			face = true,
			size = 4 + n,
			time = 0.7,
			from = 1.6,
			fadeIn = 0.08,
			turn = n * 12,
			color = fx.c.main,
			glow = 1.8,
		})
		halo(
			fx,
			{ at = at, dir = on.CFrame.LookVector, from = 0.6, to = 2.4 + 0.3 * n, time = 0.35, color = fx.c.main }
		)
		snow(fx, at, 0.8, 6)
		fx:sound("guard_up", { volume = 0.45, pitch = 0.9 + 0.08 * n })
		fx:onEnd(function()
			worn[body] = math.max(0, (worn[body] or 1) - 1)
		end)
	end,
	shed = function(fx)
		local at, r = fx.at, fx.radius
		for i = 1, 8 do
			local out = round(i / 8 * TAU, 1)
			fx:ribbon(function(k)
				return at + out * (1.4 + (r - 1.4) * k) + UP * (0.6 * math.sin(k * math.pi))
			end, { time = 0.25, width = 1.6, life = 0.4, strip = "ray", color = fx.c.main, core = false })
		end
		chips(fx, at, 16, 0.8, 18)
		halo(fx, { at = at, from = 1.5, to = r, time = 0.45, color = fx.c.main })
		fx:voice("hit")
	end,
}

-- 10 Curling Stone ------------------------------------------------------------------------------------------------------------

Ice["Curling Stone"] = {
	stone = function(fx)
		local part = fx.part
		follow(fx)
		fx:solid({
			on = part,
			column = true,
			size = Vector3.new(5.4, 2.2, 5.4),
			cf = CFrame.new(0, -0.5, 0),
			color = OLD,
			material = M.Glacier,
			alpha = 0.05,
			rise = 0.15,
			spin = 100,
		})
		fx:solid({
			on = part,
			column = true,
			size = Vector3.new(5.6, 0.5, 5.6),
			cf = CFrame.new(0, -0.5, 0),
			color = WHITE,
			material = M.Snow,
			rise = 0.15,
		})
		fx:solid({
			on = part,
			column = true,
			size = Vector3.new(4.4, 0.6, 4.4),
			cf = CFrame.new(0, 0.85, 0),
			color = PALE,
			material = M.Glass,
			alpha = 0.2,
			rise = 0.15,
		})
		-- The handle shows how it turns.
		fx:solid({
			on = part,
			size = Vector3.new(2.6, 0.45, 0.6),
			cf = CFrame.new(0, 1.75, 0),
			color = LILAC,
			material = M.Glass,
			alpha = 0.05,
			rise = 0.2,
			spin = 100,
		})
		fx:solid({
			on = part,
			column = true,
			size = Vector3.new(0.6, 0.8, 0.6),
			cf = CFrame.new(0, 1.3, 0),
			color = LILAC,
			material = M.Glass,
			alpha = 0.05,
			rise = 0.2,
		})
		fx:every(0.13, 46, function()
			if not fx.alive then
				return
			end
			frost(fx, part.Position, 3.4, 2.4)
		end)
		for side = -1, 1, 2 do
			fx:ribbon(function()
				return (part.CFrame * CFrame.new(side * 2.5, -1.5, 0)).Position
			end, { time = 6, width = 0.4, life = 0.9, strip = "ray", flat = UP, color = WHITE })
		end
		fx:stream("mist", { rate = 8, area = 2, offset = CFrame.new(0, -1.4, 0), scale = 0.6, color = WHITE })
		fx:sound("rumble", { volume = 0.35, pitch = 1.6 })
		fx:onEnd(function()
			chips(fx, part.Position, 10, 0.9)
			fx:sound("glass_small", { at = part.Position, volume = 0.5, pitch = 0.8 })
		end)
	end,
	knock = function(fx)
		halo(fx, { dir = fx.dir, from = 0.6, to = 4, time = 0.4, color = WHITE })
		chips(fx, fx.at, 6, 0.5)
		fx:sound("stomp", { volume = 0.5, pitch = 1.3 })
		fx:shake(0.15, fx.at)
	end,
}

-- 11 Snowfield Hares ----------------------------------------------------------------------------------------------------------

Ice["Snowfield Hares"] = {
	hare = function(fx)
		local part = fx.part
		local ears = {}
		-- Snow body, head, two long ears, tail: hops as long as it runs.
		local pieces: { { shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3 } } = {
			{ shape = Enum.PartType.Ball, size = Vector3.one * 1.5, at = CFrame.new(0, 0, 0.25), color = WHITE },
			{ shape = Enum.PartType.Ball, size = Vector3.one * 1.25, at = CFrame.new(0, 0.05, -0.35), color = WHITE },
			{ shape = Enum.PartType.Ball, size = Vector3.one * 0.95, at = CFrame.new(0, 0.65, -0.95), color = WHITE },
			{ shape = Enum.PartType.Ball, size = Vector3.one * 0.5, at = CFrame.new(0, 0.3, 1.05), color = PALE },
			{
				shape = Enum.PartType.Cylinder,
				size = Vector3.new(1.2, 0.3, 0.3),
				at = CFrame.new(-0.22, 1.45, -0.75) * CFrame.Angles(0.35, 0, 1.45),
				color = WHITE,
			},
			{
				shape = Enum.PartType.Cylinder,
				size = Vector3.new(1.2, 0.3, 0.3),
				at = CFrame.new(0.22, 1.45, -0.75) * CFrame.Angles(0.35, 0, 1.7),
				color = WHITE,
			},
		}
		for _, one in pieces do
			local bit = Instance.new("Part")
			bit.Anchored, bit.CanCollide, bit.CanQuery, bit.CanTouch, bit.CastShadow = true, false, false, false, false
			bit.Shape, bit.Size, bit.Color, bit.Material = one.shape, one.size, one.color, M.Snow
			bit.CFrame = part.CFrame * one.at
			bit.Parent = part
			table.insert(ears, bit)
		end
		local last, smooth = part.Position, part.CFrame
		local step = 0
		follow(fx, function(_, dt, age)
			smooth = smooth:Lerp(part.CFrame, math.min(1, dt * 12))
			local moving = (smooth.Position - last).Magnitude / math.max(dt, 0.001) > 4
			last = smooth.Position
			local hop = if moving then math.abs(math.sin(age * 11)) * 1.3 else 0
			local tilt = if moving then math.cos(age * 11) * 0.35 else 0
			for i, bit in ears do
				bit.CFrame = smooth * CFrame.new(0, hop - 0.05, 0) * CFrame.Angles(tilt, 0, 0) * pieces[i].at
			end
			-- Glowing prints that stay behind it.
			if moving and age > step then
				step = age + 0.28
				fx:flat("glow", {
					at = Paint.ground(last) + UP * 0.15,
					size = 1.3,
					time = 2.2,
					color = fx.c.main,
					glow = 2,
					fadeOut = 1.2,
				})
				fx:flat(
					"markFrost",
					{ at = Paint.ground(last) + UP * 0.18, size = 1.8, time = 2.2, color = WHITE, fadeOut = 1.2 }
				)
			end
		end, function()
			for _, bit in ears do
				bit:Destroy()
			end
			snow(fx, last, 0.6, 9, 4)
			hush(fx, last, 0.6)
			fx:sound("splash_small", { at = last, volume = 0.15, pitch = 1.8 })
		end)
		fx:sound("summon", { volume = 0.25, pitch = 1.3 })
	end,
	found = function(fx)
		-- Friends see who is there: an eye of frost over the head and light round the body.
		fx:aura({ target = fx.target, time = fx.time, color = fx.c.main, edge = WHITE, fill = 0.75 })
		fx:flat("snow", {
			on = fx.target,
			offset = UP * 4.4,
			face = true,
			size = 2.2,
			time = fx.time,
			color = WHITE,
			glow = 2.4,
			spin = 30,
			bob = 0.2,
		})
		halo(fx, { at = Paint.ground(fx.at) + UP * 0.2, from = 0.5, to = 4, time = 0.8, color = PALE })
		fx:sound("chime_soft", { volume = 0.25, pitch = 1.4 })
	end,
}

-- 12 Whiteout -----------------------------------------------------------------------------------------------------------------

Ice["Whiteout"] = {
	whiteout = function(fx)
		local at, r = Paint.ground(fx.at), fx.radius
		-- Low threads of drifting snow; what hides you is mist and flakes, so the ground stays readable from behind.
		for i = 1, 4 do
			local a, far = i * 1.6, r * (0.5 + 0.12 * i)
			fx:ribbon(function(k)
				return at + round(a + k * 15, far) + UP * (0.5 + 0.35 * i + 0.3 * math.sin(k * 40 + i))
			end, {
				time = 6,
				width = 0.4,
				life = 0.7,
				strip = "wind",
				color = WHITE,
				tail = PALE,
				core = false,
				bright = 0.6,
			})
		end
		fx:stream("mist", { rate = 34, area = r * 0.9, height = 5, scale = 1.9, color = WHITE })
		fx:every(0.3, 20, function(i)
			if not fx.alive then
				return
			end
			fx:flutter("snow", {
				at = at + UP * 5,
				amount = 11,
				size = 0.5,
				area = r * 0.85,
				speed = 9,
				dir = round(i, 1),
				up = 0,
				fall = 4,
				swirl = 2,
				time = 1.5,
				color = WHITE,
			})
		end)
		fx:mark("frost", { at = at, size = r * 2, color = PALE, glow = 0.8, alpha = 0.6, fadeIn = 0.6 })
		halo(fx, { at = at + UP, from = 2, to = r, time = 0.8, color = WHITE })
		fx:hum(nil, 0.7)
		fx:voice("big", { volume = 0.5 })
	end,
	print = function(fx)
		-- Left foot, right foot.
		local dir = flatOf(fx.dir)
		local side = dir:Cross(UP)
		for s = -1, 1, 2 do
			fx:flat("glow", {
				at = Paint.ground(fx.at) + side * s * 0.5 + dir * s * 0.6 + UP * 0.22,
				size = 1.1,
				tall = 1.7,
				time = 1.6,
				color = OLD,
				glow = 1.6,
				fadeOut = 0.9,
			})
		end
	end,
}

-- 13 Clear Pane ---------------------------------------------------------------------------------------------------------------

Ice["Clear Pane"] = {
	pane = function(fx)
		local size: Vector3 = fx.data.size or Vector3.new(10, 8, 0.5)
		local dir = fx.dir
		local frame = CFrame.lookAlong(fx.at + UP * size.Y / 2, dir)
		fx:solid({
			cf = frame,
			size = Vector3.new(size.X, size.Y, 0.18),
			color = WHITE,
			material = M.Glass,
			alpha = 0.82,
			rise = 0.18,
		})
		-- Its edge is drawn once, as the hands drew it, and then only a glint wanders over it.
		local x, y = size.X / 2, size.Y / 2
		local function corner(sx: number, sy: number): Vector3
			return (frame * CFrame.new(x * sx, y * sy, -0.1)).Position
		end
		trace(fx, { corner(-1, 1), corner(1, 1), corner(1, -1), corner(-1, -1), corner(-1, 1) }, 0.35, 0.28, 0.9)
		fx:flat(
			"circleIce",
			{ at = frame.Position, dir = dir, size = 7, time = 1, alpha = 0.3, color = PALE, double = true }
		)
		fx:every(1.8, 6, function(i)
			if i > 1 and fx.alive then
				trace(fx, { corner(-1 + i * 0.2, 1), corner(-0.6 + i * 0.2, -1) }, 0.6, 0.35, 0.3)
			end
		end)
		fx:sound("guard_up", { volume = 0.35, pitch = 1.4 })
		fx:onEnd(function(how)
			if how == "break" then
				chips(fx, frame.Position, 22, 0.8, 7)
				glimmer(fx, frame.Position, 3.5, 5, 2.4)
				fx:sound("glass_small", { at = fx.at, volume = 0.7 })
			end
		end)
	end,
	web = function(fx)
		-- A spider web of light where the shot met the sheet.
		local at, dir = fx.at, fx.dir
		local side = flatOf(dir):Cross(UP)
		for i = 1, 8 do
			local out = side * math.cos(i / 8 * TAU) + UP * math.sin(i / 8 * TAU)
			trace(fx, { at, at + out * 1.8 + UP * 0.2, at + out * 4 }, 0.1, 0.24, 0.6)
		end
		for i = 1, 3 do
			halo(fx, { at = at, dir = dir, from = i, to = 1.3 * i, time = 0.6, color = WHITE })
		end
		fx:flat("glint", { face = true, size = 6, time = 0.6, color = WHITE, glow = 2.8 })
		fx:sound("counter", { volume = 0.5, pitch = 1.2 })
	end,
}

-- 14 Hush Cocoon --------------------------------------------------------------------------------------------------------------

Ice["Hush Cocoon"] = {
	cocoon = function(fx)
		local body, part = fx.target or fx.caster, fx.part
		-- A cut egg: eight tall facets that lean out to the middle, eight that close over the head.
		for i = 1, 8 do
			local turn = CFrame.Angles(0, i / 8 * TAU, 0)
			fx:solid({
				on = part,
				cf = turn * CFrame.new(0, -1, -2) * CFrame.Angles(-0.2, 0, 0),
				size = Vector3.new(1.8, 4.2, 0.18),
				color = if i % 2 == 0 then WHITE else PALE,
				material = M.Glass,
				alpha = 0.45,
				rise = 0.12 + 0.03 * i,
			})
			fx:solid({
				on = part,
				cf = turn * CFrame.new(0, 2.5, -1.55) * CFrame.Angles(0.5, 0, 0),
				size = Vector3.new(1.5, 3.4, 0.18),
				color = if i % 2 == 0 then PALE else WHITE,
				material = M.Glass,
				alpha = 0.4,
				rise = 0.3 + 0.03 * i,
			})
		end
		-- The one warm thing in it beats like a heart.
		fx:every(0.8, nil, function()
			fx:flat(
				"glow",
				{ on = body, face = true, size = 4.2, time = 0.7, from = 0.5, color = HEART, glow = 2.2, fadeOut = 0.5 }
			)
			halo(fx, {
				at = Paint.ground(part.Position) + UP * 0.2,
				from = 2,
				to = 5,
				time = 0.8,
				color = HEART,
			})
			fx:sound("heartbeat", { at = part.Position, volume = 0.45 })
		end)
		fx:light({ on = part, range = 12, color = HEART, power = 0.5 })
		frost(fx, fx.at, 5, 3)
		fx:stream("star", { rate = 5, area = 2.6, height = 6, scale = 0.7 })
		fx:sound("guard_up", { volume = 0.45, pitch = 0.8 })
		fx:onEnd(function(how)
			local at = Paint.where(body) or fx.at
			chips(fx, at, if how == "break" then 18 else 10, 0.8, if how == "break" then 13 else 5)
			fx:sound("glass_small", { at = at, volume = 0.5 })
		end)
	end,
}

-- 15 Numbing Frost ------------------------------------------------------------------------------------------------------------

Ice["Numbing Frost"] = {
	numb = function(fx)
		local body, part = fx.target or fx.caster, fx.part
		-- Frost feathers lie down over the shoulders, one after another.
		for i = 1, 6 do
			local side = if i % 2 == 0 then 1 else -1
			fx:after(0.07 * i, function()
				fx:flat("feather", {
					on = part,
					offset = Vector3.new(side * (0.9 + 0.25 * i), 1.9 - 0.4 * i, 0),
					face = true,
					size = 2.6 - 0.15 * i,
					turn = side * (60 + 12 * i),
					mirror = side < 0,
					color = PALE,
					glow = 1.5,
					alpha = 0.15,
					bob = 0.06,
				})
			end)
		end
		fx:aura({ target = body, color = fx.c.main, edge = WHITE, fill = 0.8 })
		fx:stream("mist", { rate = 5, area = 1.2, height = 3, scale = 0.5, color = WHITE })
		snow(fx, fx.at + UP * 2, 1.6, 8)
		frost(fx, fx.at, 3.5)
		fx:sound("buff", { volume = 0.4 })
		fx:sound("breath", { volume = 0.4 })
	end,
	owe = function(fx)
		-- A small grey mark: this is still to come.
		local out = round(math.random() * TAU, 1.3)
		fx:flat("markCrack", {
			on = fx.target,
			offset = out + UP * (math.random() * 2 - 0.5),
			face = true,
			size = 1.5,
			time = 5,
			color = Color3.fromHex("9aa6b8"),
			glow = 1,
		})
		fx:sound("tick", { volume = 0.3, pitch = 0.8 })
	end,
	thaw = function(fx)
		local body = fx.target or fx.caster
		fx:every(0.5, 12, function()
			local at = Paint.where(body)
			if at then
				fx:puff("drop", {
					at = at + UP,
					amount = 3,
					dir = -UP,
					speed = { 1, 3 },
					scale = 0.7,
					color = Color3.fromHex("9aa6b8"),
				})
			end
		end)
		chips(fx, Paint.where(body) or fx.at, 8, 0.4, 5)
		fx:sound("glass_small", { volume = 0.3, pitch = 1.3 })
	end,
}

-- 16 Brittle Blade ------------------------------------------------------------------------------------------------------------

Ice["Brittle Blade"] = {
	swing = function(fx)
		local body = fx.caster
		local grown: number = fx.data.grown or 0
		local long = 5.2 + 1.1 * grown
		local arm = body:FindFirstChild("Right Arm")
		if arm and arm:IsA("BasePart") then
			local limb: BasePart = arm
			-- Rough blocks along one edge, one more for every blow that landed.
			for i = 0, 2 + grown do
				local k = i / (2 + grown)
				fx:solid({
					on = limb,
					cf = CFrame.new(0, -1.1, -0.8 - long * k * 0.85)
						* CFrame.Angles(0.12 * (i % 3 - 1), 0, 0.3 * (i % 2)),
					size = Vector3.new(0.5, 2.2 - 1.1 * k, long / (2 + grown)),
					color = if i % 2 == 0 then PALE else fx.c.main,
					material = M.Glass,
					alpha = 0.05,
					rise = 0.03,
					sink = 0.2,
					time = 0.65,
				})
			end
		end
		fx:slash({
			dir = fx.dir,
			radius = fx.radius * 0.78,
			arc = 150,
			tilt = 22,
			strip = "ray",
			width = 1.8 + 0.3 * grown,
			time = 0.16,
			life = 0.45,
			color = fx.c.main,
			core = false,
		})
		fx:slash({
			dir = fx.dir,
			radius = fx.radius * 0.62,
			arc = 130,
			tilt = 22,
			strip = "ray",
			width = 0.7,
			time = 0.18,
			life = 0.45,
			color = fx.c.accent,
			core = false,
		})
		snow(fx, fx.at + fx.dir * 5, 2, 4, 3)
		fx:voice("cast", { volume = 0.5, pitch = 1.15 - 0.06 * grown })
	end,
	snap = function(fx)
		chips(fx, fx.at, 20, 0.8, 18)
		fx:flat("snow", { face = true, size = 10, time = 0.7, from = 0.2, color = fx.c.main, glow = 2, spin = 20 })
		for i = 1, 7 do
			local out = (round(i / 7 * TAU, 1) + UP * 0.35).Unit
			trace(fx, { fx.at, fx.at + out * fx.radius * 0.8 }, 0.18, 1.2, 0.45, fx.c.main)
		end
		halo(fx, { from = 1, to = fx.radius, time = 0.5, color = WHITE })
		frost(fx, fx.at, fx.radius * 0.7)
		-- The ringing note.
		fx:sound("chime_soft", { volume = 0.7, pitch = 1.5 })
		fx:sound("glass_small", { volume = 0.7 })
		fx:shake(0.25, fx.at)
	end,
	chip = function(fx)
		chips(fx, fx.at, 6, 0.45, 9)
		fx:sound("glass_small", { volume = 0.5, pitch = 1.3 })
	end,
}

-- 17 Calving ------------------------------------------------------------------------------------------------------------------

Ice["Calving"] = {
	groan = function(fx)
		local floor, r = Paint.ground(fx.at), math.max(fx.radius, 1.5)
		local tall: number = fx.data.tall or 1
		-- White lines run up through the ice.
		for i = 1, 3 do
			local out = round(i * 2.1, r * 0.6)
			local points = { floor + out + UP * 0.2 }
			for step = 1, 4 do
				table.insert(
					points,
					floor + out * (1 - 0.1 * step) + round(step * 2.6 + i, r * 0.25) + UP * (0.2 + tall * step / 4)
				)
			end
			fx:after(0.12 * i, function()
				trace(fx, points, 0.5, 0.8, 0.7, fx.c.main)
			end)
		end
		fx:mark(
			"crack",
			{ at = floor, size = r * 2.4, time = 1.1, color = fx.c.main, glow = 1.8, from = 0.2, fadeIn = 0.7 }
		)
		snow(fx, floor + UP * tall, r * 0.6, 4)
		fx:sound("rumble", { volume = 0.5, pitch = 0.9 })
	end,
	calve = function(fx)
		local at, r = fx.at + UP, fx.radius
		-- Slabs lean out and slide off.
		for i = 1, 4 do
			local out = round(i / 4 * TAU + fx.at.X, 1)
			local slab = fx:solid({
				cf = CFrame.new(at),
				size = Vector3.new(3.4, 4.6, 1.3),
				color = if i == 1 then WHITE else fx.c.main,
				material = M.Glacier,
				alpha = 0.1,
				rise = 0.02,
				time = 0.75,
				sink = 0.2,
			})
			if slab then
				local stone: BasePart = slab
				fx:each(0.75, function(k)
					stone.CFrame = CFrame.lookAlong(at + out * (0.8 + r * 0.6 * k) + UP * (2 - 3.4 * k * k), out)
						* CFrame.Angles(-1.4 * k, 0, 0)
					return nil
				end)
			end
		end
		chips(fx, at, 8, 0.8, 13)
		halo(fx, { at = Paint.ground(at) + UP * 0.3, from = 1, to = r, time = 0.5, color = fx.c.main })
		fx:pillar({ at = Paint.ground(at), tall = 14, width = 2.4, time = 0.35, color = fx.c.main })
		-- The slabs crash and throw up a white wake.
		fx:after(0.5, function()
			for i = 1, 4 do
				local spot = Paint.ground(at + round(i / 4 * TAU + fx.at.X, 0.8 + r * 0.6))
				fx:puff("mist", { at = spot + UP, amount = 4, scale = 1.2, area = 1, color = fx.c.main })
				frost(fx, spot, 2.4, 1.2)
			end
		end)
		fx:voice("big", { volume = 0.6 })
		fx:shake(0.25, at)
	end,
	nothing = function(fx)
		snow(fx, fx:hand(), 0.8, 8)
		fx:flat("snow", { at = fx:hand(), face = true, size = 3.4, time = 0.4, color = fx.c.main, glow = 1.6 })
		fx:sound("denied", { volume = 0.4 })
	end,
}

-- 18 First Giant --------------------------------------------------------------------------------------------------------------

Ice["First Giant"] = {
	rise = function(fx)
		local floor = Paint.ground(fx.at)
		frost(fx, floor, 10, 3)
		for i = 1, 8 do
			local out = round(i / 8 * TAU, 1)
			trace(fx, crooked(floor + out * 9 + UP * 0.2, floor + out * 1.5 + UP * 0.2, 4, 0.7), 0.35, 0.45, 0.5)
		end
		fx:gather({ at = fx.at, radius = 7, time = 0.45, color = WHITE, puff = "mist" })
		fx:sound("rumble", { volume = 0.5 })
	end,
	giant = function(fx)
		local body = fx.target or fx.caster
		-- Thick old ice on every limb. The fists are whole blocks.
		local shell: { { name: string, size: Vector3, place: CFrame, color: Color3 } } = {
			{ name = "Torso", size = Vector3.new(3.4, 2.9, 2.4), place = CFrame.new(0, 0.25, 0), color = OLD },
			{ name = "Torso", size = Vector3.new(4.6, 1.1, 2), place = CFrame.new(0, 1.35, 0.1), color = PALE },
			{ name = "Head", size = Vector3.new(1.9, 1, 1.9), place = CFrame.new(0, 0.55, 0), color = OLD },
			{ name = "Head", size = Vector3.new(1.7, 0.9, 0.6), place = CFrame.new(0, -0.7, -0.6), color = WHITE },
			{ name = "Left Arm", size = Vector3.new(1.7, 1.6, 1.7), place = CFrame.new(-0.2, 0.4, 0), color = OLD },
			{ name = "Right Arm", size = Vector3.new(1.7, 1.6, 1.7), place = CFrame.new(0.2, 0.4, 0), color = OLD },
			{ name = "Left Arm", size = Vector3.new(2.3, 2, 2.3), place = CFrame.new(-0.2, -1.4, 0), color = PALE },
			{ name = "Right Arm", size = Vector3.new(2.3, 2, 2.3), place = CFrame.new(0.2, -1.4, 0), color = PALE },
			{ name = "Left Leg", size = Vector3.new(1.5, 1.7, 1.6), place = CFrame.new(-0.1, -0.4, 0), color = OLD },
			{ name = "Right Leg", size = Vector3.new(1.5, 1.7, 1.6), place = CFrame.new(0.1, -0.4, 0), color = OLD },
		}
		for i, one in shell do
			local limb = body:FindFirstChild(one.name)
			if limb and limb:IsA("BasePart") then
				fx:solid({
					on = limb,
					cf = one.place * CFrame.Angles(0, 0.08 * (i % 3 - 1), 0.06 * (i % 2)),
					size = one.size,
					color = one.color,
					material = M.Glacier,
					alpha = 0.12,
					rise = 0.15 + 0.04 * i,
				})
			end
		end
		fx:stream("mist", { rate = 7, area = 2, height = 5, color = WHITE })
		fx:every(0.7, 12, function()
			if fx.alive then
				snow(fx, fx.part.Position + UP * 4.5, 3, 4, 0.5)
			end
		end)
		fx:voice("big", { volume = 0.8 })
		fx:shake(0.4, fx.at)
		fx:onEnd(function()
			chips(fx, fx.part.Position, 20, 1.1, 10)
			fx:sound("glass_small", { at = fx.part.Position, volume = 0.7, pitch = 0.8 })
		end)
	end,
	block = iceBlock,
}

-- 19 The Held Breath ----------------------------------------------------------------------------------------------------------

Ice["The Held Breath"] = {
	breathe = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.25
		-- The white ring that warns: it closes in with the breath.
		halo(fx, { at = floor, from = fx.radius, to = fx.radius * 0.97, time = 0.55, color = WHITE })
		halo(fx, { at = floor, from = fx.radius, to = 2, time = 0.5, color = PALE })
		fx:sound("breath", { volume = 0.7, pitch = 0.9 })
	end,
	silence = function(fx)
		local at, r = fx.at, fx.radius
		local floor = Paint.ground(at)
		halo(fx, { at = floor + UP * 0.3, from = 2, to = r, time = 0.9, color = WHITE })
		fx:flat(
			"ringThin",
			{ at = floor + UP * 0.2, size = r * 2, color = WHITE, glow = 1.1, alpha = 0.55, from = 0.9 }
		)
		-- Snow that has stopped in the air. It only drops when the breath is let go.
		for i = 1, 36 do
			local spot = at + round(i * 2.4, r * math.sqrt((i + 4) / 40)) + UP * (0.5 + (i * 37 % 70) / 10)
			fx:flat(if i % 4 == 0 then "glint" else "snow", {
				at = spot,
				face = true,
				size = 0.7 + (i % 4) * 0.2,
				turn = i * 25,
				color = WHITE,
				glow = 1.8,
				fadeOut = 0.8,
			})
		end
		fx:tint(PALE, 0.35)
		fx:onEnd(function()
			snow(fx, at + UP * 4, r * 0.6, 16)
			fx:sound("breath", { at = at, volume = 0.4, pitch = 1.2 })
		end)
	end,
	hang = function(fx)
		local size: Vector3 = fx.data.size or Vector3.new(3, 1.2, 3)
		local frame = CFrame.lookAlong(fx.at + UP * size.Y / 2, flatOf(fx.dir))
		block(fx, frame, size, WHITE, 0.12)
		fx:flat("snow", { at = frame.Position, face = true, size = 4.6, color = WHITE, glow = 2, spin = 5 })
		fx:sound("glass_small", { volume = 0.4, pitch = 1.4 })
		fx:onEnd(function()
			chips(fx, frame.Position, 7, 0.5)
		end)
	end,
	needle = needleShot,
	needleEnd = needleEnd,
}

-- 20 Rolling Snow -------------------------------------------------------------------------------------------------------------

Ice["Rolling Snow"] = {
	ball = function(fx)
		local part = fx.part
		local lumps = {}
		-- One big ball and patches that stick out of it, so it can be seen to roll.
		for i = 0, 7 do
			local bit = Instance.new("Part")
			bit.Anchored, bit.CanCollide, bit.CanQuery, bit.CanTouch = true, false, false, false
			bit.Shape, bit.Material = Enum.PartType.Ball, M.Snow
			bit.Color = if i == 0 or i % 2 == 0 then WHITE else PALE
			bit.CastShadow = i == 0
			bit.Parent = part
			table.insert(lumps, bit)
		end
		local last, turn, ground = part.Position, 0, 0
		local size = 1
		follow(fx, function(root, dt, age)
			local at = root.Position
			size += (root.Size.X - size) * math.min(1, dt * 14)
			turn += ((at - last) * FLAT).Magnitude / math.max(size / 2, 0.5)
			last = at
			local spin = root.CFrame * CFrame.Angles(-turn, 0, 0)
			lumps[1].Size = Vector3.one * size
			lumps[1].CFrame = spin
			for i = 2, 8 do
				local a = i * 2.4
				local out = Vector3.new(math.cos(a) * 0.8, (i - 5) * 0.28, math.sin(a) * 0.8).Unit
				lumps[i].Size = Vector3.one * size * (0.42 + 0.05 * (i % 3))
				lumps[i].CFrame = spin * CFrame.new(out * size * 0.36)
			end
			if age > ground then
				ground = age + 0.12
				fx:puff("mist", {
					at = at - UP * size * 0.45,
					amount = 3,
					area = size * 0.4,
					scale = 0.4 + size * 0.1,
					color = WHITE,
				})
				frost(fx, at, size * 0.55, 1.8)
			end
		end, function()
			for _, bit in lumps do
				bit:Destroy()
			end
		end)
		fx:sound("rumble", { volume = 0.25, pitch = 1.7 })
	end,
	off = function(fx)
		halo(fx, {
			at = Paint.ground(fx.at) + UP * 0.3,
			from = 1,
			to = 2 + fx.radius,
			time = 0.4,
			color = WHITE,
		})
		fx:sound("stomp", { volume = 0.4 })
		fx:voice("cast", { volume = 0.6, pitch = 0.8 })
	end,
	burstSnow = function(fx)
		local r = fx.radius
		fx:shatter({
			at = fx.at,
			amount = 16,
			size = 0.35 * r ^ 0.6,
			speed = 14,
			material = M.Snow,
			color = WHITE,
			area = r * 0.3,
		})
		snow(fx, fx.at, r * 0.4, 18, 8)
		fx:puff("mist", { amount = 14, area = r * 0.4, scale = 1.4, color = WHITE })
		halo(fx, { at = Paint.ground(fx.at) + UP * 0.3, from = 1, to = r, time = 0.5, color = PALE })
		frost(fx, fx.at, r, 2.4)
		fx:voice("hit")
		fx:shake(0.25, fx.at)
	end,
}

for name, looks in Ice do
	for look, draw in SHARED do
		if name ~= "Ice" then
			looks[look] = looks[look] or draw
		end
	end
end

return Ice

--!strict
-- How each Ink ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Ink here is a brush at work: broad black strokes that paint themselves in the air and on the floor, paper-white where
-- the brush runs dry, one small vermilion seal, and then the drawing gets up and moves.
-- Nothing of it shines, so strokes are flat pictures and black trails; Paint's own ribbons are light and cannot be black.
local Lighting = game:GetService("Lighting")

local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx
-- One brush stroke of a written word: x and y of its start and its end, -1 to 1, and how broad it is.
type Stroke = { number }

local Ink: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local INK = Color3.fromHex("14111c")
local WASH = Color3.fromHex("4b4858")
local PAPER = Color3.fromHex("f4efe2")
local SEAL = Color3.fromHex("d8412f")
local GOLD = Color3.fromHex("f0c35a")

-- The word whose eight strokes are every stroke there is, and the word for rain.
local EIGHT: { Stroke } = {
	{ -0.08, 0.95, 0.14, 0.68, 0.34 },
	{ -0.32, 0.45, 0.1, 0.46, 0.22 },
	{ 0.05, 0.5, 0.05, -0.85, 0.28 },
	{ 0.05, -0.85, -0.24, -0.62, 0.24 },
	{ -0.8, 0.12, -0.25, 0.16, 0.22 },
	{ -0.25, 0.16, -0.85, -0.65, 0.26 },
	{ 0.72, 0.42, 0.12, 0.12, 0.22 },
	{ 0.12, 0.12, 0.95, -0.7, 0.34 },
}
local RAIN: { Stroke } = {
	{ -0.9, 0.85, 0.9, 0.85, 0.24 },
	{ -0.8, 0.42, -0.82, -0.8, 0.24 },
	{ -0.8, 0.42, 0.8, 0.42, 0.24 },
	{ 0.8, 0.42, 0.8, -0.85, 0.28 },
	{ 0, 0.85, 0, -0.85, 0.28 },
	{ -0.52, 0.18, -0.24, -0.02, 0.28 },
	{ -0.52, -0.25, -0.24, -0.45, 0.28 },
	{ 0.26, 0.18, 0.54, -0.02, 0.28 },
	{ 0.26, -0.25, 0.54, -0.45, 0.28 },
}

-- Shared pieces -------------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

local function from(fx: Fx): Vector3
	return if typeof(fx.data.from) == "Vector3" then fx.data.from else fx.at
end

local function toEye(at: Vector3): Vector3
	local camera = workspace.CurrentCamera
	local way = if camera then camera.CFrame.Position - at else Vector3.zAxis
	return if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
end

type Brush = {
	width: number?,
	time: number?,
	color: Color3?,
	alpha: number?,
	floor: boolean?,
	on: BasePart?,
	fadeOut: number?,
	bare: boolean?, -- no rim of paper
}

-- One dry brush stroke from a to b, on the floor or turned to the camera, on a rim of paper so it reads on dark ground. With `on`, a and b are offsets from it.
local function stroke(fx: Fx, a: Vector3, b: Vector3, o: Brush?)
	local options: Brush = o or {}
	local long = (b - a).Magnitude
	if long < 0.05 then
		return
	end
	local along, middle = (b - a) / long, (a + b) / 2
	local world = if options.on then options.on.Position + middle else middle
	local face = if options.floor then UP else toEye(world)
	face -= along * face:Dot(along)
	face = if face.Magnitude > 0.05 then face.Unit else UP
	local cf = CFrame.lookAlong(Vector3.zero, face, if math.abs(face.Y) > 0.95 then Vector3.zAxis else UP)
	local flat = cf:VectorToObjectSpace(along)
	local color = options.color or INK
	for pass = 1, if options.bare then 1 else 2 do
		local rim = pass == 2
		local size = long * (if rim then 1.17 else 1.12)
		local place = middle - (if rim then face * (if options.floor then 0.04 else 0.15) else Vector3.zero)
		fx:flat("brush", {
			at = if options.on then nil else place,
			on = options.on,
			offset = if options.on then place else nil,
			dir = face,
			double = true,
			size = size,
			-- The painted band fills about a quarter of the height of its picture.
			tall = (options.width or 1) * (if rim then 5.4 else 3.8) / size,
			turn = math.deg(math.atan2(flat.Y, flat.X)),
			from = 0.15,
			time = options.time,
			fadeIn = 0.07,
			fadeOut = options.fadeOut or 0.4,
			color = if rim then PAPER else color,
			glow = 1,
			alpha = if rim then math.max(0.12, options.alpha or 0) else options.alpha or 0,
		})
	end
end

type Tip = { time: number?, width: number?, life: number?, color: Color3?, flat: Vector3? }

-- A wet brush tip pulled along `path`: a black trail on a rim of paper that dries out behind it.
local function pull(fx: Fx, path: (k: number, age: number) -> Vector3, o: Tip)
	local width, life = o.width or 1, (o.life or 0.35) * 1.4
	local tips: { BasePart } = {}
	for pass = 1, if o.color then 1 else 2 do
		local rim = pass == 2
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency, part.Size, part.Position = 1, Vector3.one * 0.1, path(0, 0)
		local a, b, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		local half = width / 2 + (if rim then math.min(0.22, width * 0.2) else 0)
		a.Position, b.Position = UP * half, UP * -half
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Color = ColorSequence.new(if rim then PAPER else o.color or INK)
		trail.LightEmission, trail.LightInfluence = 0, 0
		-- Black vanishes at night, so the paper rim shines then.
		local clock = Lighting.ClockTime
		trail.Brightness = if rim and (clock < 6 or clock > 18.5) then 4 else 1
		trail.Lifetime, trail.MinLength = life, 0.05
		trail.FaceCamera = o.flat == nil
		trail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), -- closes to a point at both ends
			NumberSequenceKeypoint.new(0.25, 1),
			NumberSequenceKeypoint.new(0.6, 0.7),
			NumberSequenceKeypoint.new(1, 0),
		})
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if rim then 0.3 else 0),
			NumberSequenceKeypoint.new(0.75, if rim then 0.4 else 0.05),
			NumberSequenceKeypoint.new(1, 1),
		})
		a.Parent, b.Parent, trail.Parent, part.Parent = part, part, part, fx.part
		table.insert(tips, part)
	end
	local last = tips[1].Position
	fx:each(o.time, function(k, _, age)
		if not tips[1].Parent then
			return true
		end
		local at = path(k, age)
		local move = at - last
		for i, part in tips do
			if o.flat then
				local place = at - o.flat * (i - 1) * 0.06
				if move.Magnitude > 0.01 then
					part.CFrame = CFrame.lookAt(place, place + move, move:Cross(o.flat))
				end
			else
				part.Position = at - toEye(at) * (i - 1) * 0.3
			end
		end
		last = at
		return nil
	end, function()
		for _, part in tips do
			for _, child in part:GetChildren() do
				if child:IsA("Trail") then
					child.Enabled = false
				end
			end
		end
	end)
end

type Swing = {
	at: Vector3,
	dir: Vector3,
	radius: number,
	tilt: number?,
	back: boolean?,
	broad: boolean?, -- the full brush: a wider stroke
	time: number?,
}

-- A black crescent on a rim of paper, swept across the front.
local function swing(fx: Fx, o: Swing)
	local side, time = if o.back then -1 else 1, o.time or 0.42
	local cf = CFrame.lookAlong(o.at, o.dir, if math.abs(o.dir.Y) > 0.95 then Vector3.zAxis else UP)
		* CFrame.Angles(0, 0, math.rad(o.tilt or 50) * side)
	pull(fx, function(k)
		local a = (k - 0.5) * (if o.broad then 1.7 else 2.6) * side -- a wide sweep of the broad brush leaves the screen
		return (cf * CFrame.new(math.sin(a) * o.radius, 0, -math.cos(a) * o.radius)).Position
	end, { time = time * 0.4, width = o.radius * (if o.broad then 0.36 else 0.26), life = time * 0.8 })
end

-- Wet drops thrown off the brush.
local function drops(fx: Fx, at: Vector3, amount: number, size: number?, dir: Vector3?)
	fx:flutter("drop", {
		at = at,
		amount = amount,
		size = (size or 0.6) * 1.4,
		speed = 11,
		up = 10,
		dir = dir,
		fall = 42,
		time = 0.7,
		color = INK,
		glow = 1,
	})
end

local function wash(fx: Fx, at: Vector3, amount: number, scale: number?)
	fx:puff("dust", { at = at, amount = amount, scale = scale or 1, color = WASH })
end

-- The square red stamp that signs the work: cut in stone, two bars of bare paper across it.
local function seal(fx: Fx, cf: CFrame, size: number, time: number?, on: BasePart?)
	local function piece(offset: CFrame, block: Vector3, color: Color3)
		fx:solid({
			on = on,
			cf = cf * offset,
			size = block,
			color = color,
			material = M.SmoothPlastic,
			time = time,
			rise = 0.08,
		})
	end
	piece(CFrame.new(), Vector3.new(size, size, 0.1), SEAL)
	piece(CFrame.new(-size * 0.16, 0, 0), Vector3.new(size * 0.1, size * 0.66, 0.14), PAPER)
	piece(CFrame.new(size * 0.17, size * 0.12, 0), Vector3.new(size * 0.34, size * 0.1, 0.14), PAPER)
	piece(CFrame.new(size * 0.17, -size * 0.18, 0), Vector3.new(size * 0.34, size * 0.1, 0.14), PAPER)
end

local function floorSeal(fx: Fx, at: Vector3, size: number, time: number?)
	seal(fx, CFrame.new(Paint.ground(at) + UP * 0.14) * CFrame.Angles(math.rad(-90), 0, 0.2), size, time)
end

type Beast = {
	on: BasePart?,
	at: Vector3?,
	offset: Vector3?,
	size: number,
	time: number?,
	bob: number?,
	turn: number?,
	mirror: boolean?,
	from: number?,
	alpha: number?,
}

-- A drawn animal: black, with a rim of paper behind it so it reads on dark ground too.
local function beast(fx: Fx, name: string, o: Beast)
	local camera = workspace.CurrentCamera
	local behind = if camera then camera.CFrame.LookVector * 0.25 else Vector3.zero
	for pass = 1, 2 do
		local rim = pass == 1
		fx:figure(name, {
			on = o.on,
			at = o.at,
			offset = (o.offset or Vector3.zero) + (if rim then behind else Vector3.zero),
			size = o.size * (if rim then 1.09 else 1),
			time = o.time,
			bob = o.bob,
			turn = o.turn,
			mirror = o.mirror,
			from = o.from or 0.5,
			fadeIn = 0.1,
			fadeOut = 0.25,
			color = if rim then PAPER else INK,
			glow = if rim then 1.1 else 1.3,
			alpha = if rim then 0.25 else (o.alpha or 0),
		})
	end
end

-- Does it run to the left as the camera sees it?
local function leftward(way: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and way:Dot(camera.CFrame.RightVector) < 0
end

-- A word written stroke by stroke, `gap` seconds apart, turned to the camera.
local function write(fx: Fx, word: { Stroke }, middle: Vector3, size: number, gap: number, time: number, on: BasePart?)
	local world = if on then on.Position + middle else middle
	local cf = CFrame.lookAlong(Vector3.zero, -toEye(world) * Vector3.new(1, 0.4, 1))
	for i, s in word do
		fx:after((i - 1) * gap, function()
			local a = cf:VectorToWorldSpace(Vector3.new(s[1], s[2], 0) * size)
			local b = cf:VectorToWorldSpace(Vector3.new(s[3], s[4], 0) * size)
			stroke(fx, middle + a, middle + b, { width = s[5] * size, time = time - (i - 1) * gap, on = on })
		end)
	end
end

local function bodyOf(target: Model?): BasePart?
	local root = if target then target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function splat(fx: Fx, at: Vector3, power: number)
	fx:flat(
		"impactInk",
		{ at = at, face = true, size = 4 + 3 * power, from = 0.4, time = 0.26, fadeIn = 0.03, color = INK, glow = 1 }
	)
	drops(fx, at, math.ceil(3 + 4 * power), 0.4 + 0.2 * power)
end

-- The first dip of the brush, at the hand.
local function dip(fx: Fx, side: number?)
	drops(fx, fx:hand(side), 3, 0.35)
	fx:voice("cast", { volume = 0.6 })
end

-- Looks every Ink ability shares: ink on the floor, and what happens when it gets up.
local function common(own: { [string]: (Fx) -> () }): { [string]: (Fx) -> () }
	own.blot = own.blot
		or function(fx: Fx)
			fx:flat("markInk", {
				at = Paint.ground(fx.at) + UP * (0.08 + math.random() * 0.06),
				size = fx.radius * 2.5,
				turn = math.random(0, 359),
				from = 0.35,
				color = INK,
				glow = 1,
				alpha = 0.04,
				fadeOut = 0.7,
			})
		end
	own.lane = own.lane
		or function(fx: Fx)
			local lift = UP * (0.1 + math.random() * 0.06)
			local a, b = Paint.ground(fx.at) + lift, Paint.ground(fx.to) + lift
			stroke(fx, a, b, { width = fx.radius * 2.6, floor = true, fadeOut = 0.7 })
			-- Pools where the brush pressed hard: the dry stroke alone is lost when seen from low down.
			for i = 0, 2 do
				fx:flat("markInk", {
					at = Paint.ground(a:Lerp(b, 0.12 + i * 0.38)) + lift,
					size = fx.radius * (2.8 - i * 0.5),
					turn = math.random(0, 359),
					from = 0.35,
					color = INK,
					glow = 1,
					alpha = 0.04,
					fadeOut = 0.7,
				})
			end
		end
	-- The ink stands up: broad strokes shoot out of the floor and fall back as drops.
	own.wake = own.wake
		or function(fx: Fx)
			local a = Paint.ground(fx.at)
			local b = if typeof(fx.data.to) == "Vector3" then Paint.ground(fx.data.to) else nil
			for i = 1, 5 do
				local base = if b then a:Lerp(b, (i - 0.5) / 5) else a + round(i, 5, fx.radius * 0.55, 0.4)
				local lean = if b then UP:Cross(b - a).Unit * (if i % 2 == 0 then 1 else -1) * 1.4 else (base - a) * 0.7
				fx:after(if b then i * 0.025 else 0, function()
					stroke(
						fx,
						base,
						base + UP * (5 + (i % 3) * 1.6) + lean,
						{ width = 1.5, time = 0.42, fadeOut = 0.2 }
					)
				end)
			end
			local middle = if b then a:Lerp(b, 0.5) else a
			drops(fx, middle + UP * 2, 7)
			fx:puff("streak", { at = middle + UP, amount = 4, dir = UP, spread = 30, color = SEAL, scale = 0.8 })
			fx:sound("splash_small", { at = middle, volume = 0.7, pitch = 0.85 + math.random() * 0.2 })
		end
	own.wakeHit = own.wakeHit or function(fx: Fx)
		splat(fx, fx.at, 0.5)
		fx:voice("hit", { volume = 0.5 })
	end
	own.hit = own.hit or function(fx: Fx)
		splat(fx, fx.at, 0.6)
		fx:voice("hit", { volume = 0.6 })
	end
	own.lunge = own.lunge
		or function(fx: Fx)
			local a, b = from(fx), fx.to
			local side = fx.dir:Cross(UP)
			for i = -1, 1, 2 do
				pull(fx, function(k)
					return a:Lerp(b, k) + side * i * 0.9 - UP * 1.4
				end, { time = 0.12, width = 0.7, life = 0.25 })
			end
			fx:sound("dash", { volume = 0.5 })
		end
	return own
end

-- 1 Flicked Brush -----------------------------------------------------------------------------------------------------------

Ink["Flicked Brush"] = common({
	cast = function(fx)
		dip(fx)
		swing(fx, { at = fx:hand(), dir = fx.dir, radius = 2.6, tilt = 60 })
	end,
	-- A fat drop with a long wet tail.
	drop = function(fx)
		local part = fx.part
		fx:solid({
			on = part,
			round = true,
			size = Vector3.one * 1.6,
			color = INK,
			material = M.Glass,
			rise = 0.03,
			sink = 0.03,
		})
		fx:flat(
			"glint",
			{ on = part, offset = UP * 0.35, face = true, size = 0.9, color = PAPER, glow = 2, alpha = 0.2 }
		)
		local last = part.Position
		pull(fx, function()
			if part.Parent then
				last = part.Position
			end
			return last
		end, { width = 1.6, life = 0.36 })
	end,
	dropEnd = function(fx)
		splat(fx, fx.at, 1.3)
		fx:sound("splash_small", { volume = 0.8, pitch = 1.1 })
	end,
})

-- 2 Broad Stroke ------------------------------------------------------------------------------------------------------------

Ink["Broad Stroke"] = common({
	cast = function(fx)
		dip(fx, 0)
	end,
	sweep = function(fx)
		local at = fx.at + UP * 0.4
		-- ahead of the hand, so the whole stroke stays in view
		swing(fx, { at = at + fx.dir * 4, dir = fx.dir, radius = 6.5, broad = true, tilt = 30, time = 0.65 })
		drops(fx, at + fx.dir * 9, 12, 1, fx.dir * 6)
		fx:sound("breath", { volume = 0.5 })
		fx:shake(0.15, fx.at)
	end,
})

-- 3 Ink Skate ---------------------------------------------------------------------------------------------------------------

local function skate(fx: Fx, power: number)
	local a, b = from(fx), fx.to
	local side = fx.dir:Cross(UP)
	-- The brush is under the feet: one long S on the floor.
	for i = 0, 1 do
		pull(fx, function(k)
			return Paint.ground(a:Lerp(b, k)) + UP * 0.25 + side * math.sin(k * math.pi * 2 + i * math.pi) * 0.9
		end, { time = fx.time, width = 1.8 * power, life = 0.6, flat = UP })
	end
	fx:every(0.05, math.ceil(5 * power), function(i)
		drops(fx, Paint.ground(a:Lerp(b, i / (5 * power))) + UP * 0.4, 2, 0.4)
	end)
	fx:sound("dash", { volume = 0.7 })
	fx:sound("splash_small", { volume = 0.4 * power, pitch = 1.2 })
end

Ink["Ink Skate"] = common({
	skate = function(fx)
		skate(fx, 1)
	end,
	skateLong = function(fx)
		skate(fx, 1.5)
		fx:ring({ at = Paint.ground(from(fx)) + UP * 0.2, from = 0.5, to = 5, time = 0.25, color = PAPER, thick = 0.1 })
	end,
})

-- 4 Faint Letters -----------------------------------------------------------------------------------------------------------

Ink["Faint Letters"] = common({
	cast = function(fx)
		dip(fx)
		fx:sound("paper", { volume = 0.5 })
	end,
	-- Watered-down writing: you have to look for it.
	letters = function(fx)
		local floor, r = Paint.ground(fx.at) + UP * 0.1, fx.radius
		for i, s in EIGHT do
			fx:after(i * 0.05, function()
				stroke(
					fx,
					floor + Vector3.new(s[1], 0, -s[2]) * r * 0.8,
					floor + Vector3.new(s[3], 0, -s[4]) * r * 0.8,
					{ width = s[5] * r * 0.6, floor = true, alpha = 0 }
				)
			end)
		end
		floorSeal(fx, floor + Vector3.new(r * 0.75, 0, r * 0.75), 0.7)
	end,
	spell = function(fx)
		local floor = Paint.ground(fx.at)
		write(fx, EIGHT, floor + UP * 5.5, 5.5, 0.02, 0.85)
		fx:flat("impactInk", { at = floor + UP * 0.15, size = fx.radius * 2.6, time = 0.6, color = INK, glow = 1 })
		fx:ring({ at = floor + UP * 0.3, from = 1, to = fx.radius * 1.4, time = 0.28, color = SEAL, thick = 0.15 })
		drops(fx, floor + UP * 2, 9)
		fx:voice("hit")
		fx:sound("trap_go", { volume = 0.6 })
		fx:shake(0.25, fx.at)
	end,
})

-- 5 Strike Through ----------------------------------------------------------------------------------------------------------

Ink["Strike Through"] = common({
	-- One dead straight line, the way a clerk crosses out a word.
	strike = function(fx)
		local side = fx.dir:Cross(UP)
		local at = fx.at + fx.dir * 6 + UP * 0.6
		stroke(fx, at - side * 7 + UP * 0.8, at + side * 7 - UP * 0.4, { width = 2.4, time = 0.5, fadeOut = 0.22 })
		drops(fx, at + side * 7, 4, 0.5, side * 8)
		fx:voice("cast", { volume = 0.7 })
	end,
	crossed = function(fx)
		local side = fx.dir:Cross(UP)
		stroke(fx, fx.at - side * 3 + UP * 2.4, fx.at + side * 3 - UP * 2.4, { width = 1, time = 0.55 })
		stroke(fx, fx.at + side * 3 + UP * 2.4, fx.at - side * 3 - UP * 2.4, { width = 1, time = 0.55 })
		seal(fx, CFrame.lookAlong(fx.at, toEye(fx.at)), 1.1, 0.5)
		fx:sound("denied", { volume = 0.7 })
		fx:sound("paper", { volume = 0.6 })
	end,
})

-- 6 Paper Seal --------------------------------------------------------------------------------------------------------------

local function strip(fx: Fx, cf: CFrame, time: number?, on: BasePart?)
	fx:solid({
		on = on,
		cf = cf,
		size = Vector3.new(1.9, 4.2, 0.07),
		color = PAPER,
		material = M.SmoothPlastic,
		time = time,
		rise = 0.06,
	})
	for i = 0, 2 do
		fx:solid({
			on = on,
			cf = cf * CFrame.new((i % 2 - 0.5) * 0.3, 1.4 - i * 0.75, 0) * CFrame.Angles(0, 0, 0.5 - i * 0.5),
			size = Vector3.new(1.2, 0.26, 0.12),
			color = INK,
			material = M.SmoothPlastic,
			time = time,
			rise = 0.12,
		})
	end
	seal(fx, cf * CFrame.new(0, -1.3, 0), 1, time, on)
end

Ink["Paper Seal"] = common({
	cast = function(fx)
		fx:sound("paper", { volume = 0.7, pitch = 1.1 })
	end,
	slap = function(fx)
		local hand = fx:hand()
		pull(fx, function(k)
			return hand + fx.dir * k * 5
		end, { time = 0.1, width = 2.4, life = 0.3, color = PAPER })
		-- The slip itself flies out of the hand, square to the eye.
		local slip = hand + fx.dir * 5
		strip(fx, CFrame.lookAlong(slip, -fx.dir), 0.4)
		fx:ring({ at = slip, dir = fx.dir, from = 0.6, to = 5, time = 0.28, color = SEAL, thick = 0.2 })
		fx:sound("clap", { volume = 0.6 })
	end,
	sealed = function(fx)
		local body = bodyOf(fx.target)
		if body then
			-- On the breast, square and flat, and a second one on the back.
			strip(fx, CFrame.new(0, 0.2, -0.75), fx.time, body)
			strip(fx, CFrame.new(0, 0.2, 0.75) * CFrame.Angles(0, math.pi, 0), fx.time, body)
			for i = 0, 1 do
				fx:flat("ringBroken", {
					on = body,
					offset = UP * (i * 2.2 - 1),
					size = 5.4,
					double = true,
					spin = if i == 0 then 90 else -90,
					time = fx.time,
					color = INK,
					glow = 1,
				})
			end
		end
		-- The red stamp comes down over the head.
		fx:after(0.08, function()
			local eye = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
			seal(
				fx,
				CFrame.lookAlong(fx.at + UP * 6, if eye.Magnitude > 0.1 then eye.Unit else Vector3.zAxis),
				3.4,
				0.9
			)
		end)
		fx:ring({ at = fx.at, dir = fx.dir, from = 0.5, to = 7, time = 0.24, color = SEAL, thick = 0.15 })
		fx:sound("denied", { volume = 0.8 })
		fx:shake(0.15, fx.at)
	end,
})

-- 7 Leaping Carp ------------------------------------------------------------------------------------------------------------

Ink["Leaping Carp"] = common({
	cast = function(fx)
		dip(fx)
		fx:sound("splash_small", { volume = 0.5 })
	end,
	-- It swims in the floor: a black back, a wake on both sides.
	swim = function(fx)
		local a, b = Paint.ground(from(fx)), Paint.ground(fx.at)
		local way = (b - a) * Vector3.new(1, 0, 1)
		way = if way.Magnitude > 0.1 then way.Unit else fx.dir
		local side = way:Cross(UP)
		fx:each(fx.time, function(k, _, age)
			fx.part.Position = Paint.ground(a:Lerp(b, k)) + UP * 0.25 + side * math.sin(age * 13) * 0.7
			return nil
		end)
		fx:flat("figureFish", {
			on = fx.part,
			dir = UP,
			size = 8,
			turn = math.deg(math.atan2(way.Z, way.X)),
			time = fx.time,
			color = INK,
			glow = 1.2,
		})
		for i = -1, 1, 2 do
			pull(fx, function(_, age)
				return fx.part.Position + side * i * (1.2 + math.sin(age * 20) * 0.2) - way * 1.5
			end, { time = fx.time, width = 0.5, life = 0.35, flat = UP })
		end
		pull(fx, function()
			return fx.part.Position - way * 2
		end, { time = fx.time, width = 1.6, life = 0.5, flat = UP })
		fx:every(0.12, math.max(1, math.floor(fx.time / 0.12)), function()
			drops(fx, fx.part.Position, 2, 0.35)
		end)
	end,
	jump = function(fx)
		local a, b = from(fx), fx.at
		local left = leftward(b - a)
		drops(fx, Paint.ground(a) + UP * 0.5, 9, 0.6)
		fx:each(fx.time, function(k)
			fx.part.Position = a:Lerp(b, k) + UP * math.sin(k * math.pi) * 6
			return nil
		end)
		beast(
			fx,
			"fish",
			{ on = fx.part, size = 11, time = fx.time + 0.15, turn = if left then 30 else -30, mirror = left }
		)
		pull(fx, function()
			return fx.part.Position
		end, { time = fx.time, width = 1.8, life = 0.3 })
		fx:sound("leap", { volume = 0.7 })
	end,
	bite = function(fx)
		local floor = Paint.ground(fx.at)
		splat(fx, fx.at, 1.4)
		for i = 1, 5 do
			local out = round(i, 5, fx.radius)
			stroke(fx, floor + out * 0.3, floor + out * 1.1 + UP * 4, { width = 1.1, time = 0.4, fadeOut = 0.2 })
		end
		fx:sound("splash_small")
		fx:voice("hit", { volume = 0.8 })
		fx:shake(0.25, fx.at)
	end,
	hit = function() end,
})

-- 8 Night Cats --------------------------------------------------------------------------------------------------------------

Ink["Night Cats"] = common({
	cast = function(fx)
		dip(fx)
		fx:sound("paper", { volume = 0.4 })
	end,
	cat = function(fx)
		beast(fx, "cat", { on = fx.part, offset = UP * 0.4, size = 6, bob = 0.18, mirror = leftward(fx.dir) })
		fx:flat("markInk", { on = fx.part, offset = UP * -1.3, size = 5, color = INK, glow = 1, alpha = 0.3 })
		fx:sound("summon", { volume = 0.4, pitch = 1.3 })
		fx:onEnd(function(how)
			if how ~= "jumped" then
				drops(fx, fx.part.Position, 6, 0.5)
				wash(fx, fx.part.Position, 5)
			end
		end)
	end,
	pounce = function(fx)
		local a, b = from(fx), fx.at
		fx:each(fx.time, function(k)
			fx.part.Position = a:Lerp(b, k) + UP * math.sin(k * math.pi) * 4
			return nil
		end)
		beast(fx, "cat", {
			on = fx.part,
			size = 7.5,
			time = fx.time + 0.1,
			turn = if leftward(b - a) then 18 else -18,
			mirror = leftward(b - a),
		})
		pull(fx, function()
			return fx.part.Position
		end, { time = fx.time, width = 1.2, life = 0.25 })
	end,
	claws = function(fx)
		for i = -1, 1 do
			local side = fx.dir:Cross(UP) * i * 1.1
			stroke(
				fx,
				fx.at + side + UP * 2 + fx.dir:Cross(UP),
				fx.at + side - UP * 2,
				{ width = 0.55, time = 0.3, fadeOut = 0.15 }
			)
		end
		drops(fx, fx.at, 4, 0.4)
		fx:voice("hit", { volume = 0.6, pitch = 1.2 })
	end,
})

-- 9 Open Circle -------------------------------------------------------------------------------------------------------------

Ink["Open Circle"] = common({
	-- Two brush tips keep running round the circle; they never close it behind the back.
	enso = function(fx)
		local r, body = fx.radius, bodyOf(fx.caster)
		if not body then
			return
		end
		for i = 0, 1 do
			local height = if i == 0 then -2.6 else 1.2
			pull(fx, function(_, age)
				local t = (age * 1.5 + i * 0.5) % 2
				local a = (if t < 1 then t else 2 - t) * 2 - 1 -- there and back
				local way = CFrame.Angles(0, a * math.rad(145), 0)
					:VectorToWorldSpace(body.CFrame.LookVector * Vector3.new(1, 0, 1))
				local at = body.Position + way.Unit * r
				return if i == 0 then Paint.ground(at) + UP * 0.25 else at + UP * height
			end, {
				width = if i == 0 then 2.2 else 0.9,
				life = if i == 0 then 0.95 else 0.5,
				flat = if i == 0 then UP else nil,
			})
		end
		fx:flat(
			"ringBroken",
			{ on = body, offset = UP * -2.75, size = r * 2, color = WASH, glow = 1, alpha = 0.55, spin = 15 }
		)
		fx:sound("guard_up", { volume = 0.6, pitch = 0.9 })
	end,
	thinned = function(fx)
		stroke(fx, fx.at - UP * 1.8, fx.at + UP * 1.8, { width = 1.4, time = 0.35, fadeOut = 0.2 })
		drops(fx, fx.at, 5, 0.5, fx.dir * 6)
		fx:sound("guard_hit", { volume = 0.5, pitch = 0.8 })
	end,
})

-- 10 Doorstep Pattern -------------------------------------------------------------------------------------------------------

Ink["Doorstep Pattern"] = common({
	cast = function(fx)
		dip(fx, 0)
	end,
	pattern = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.14
		-- A band round the whole step, drawn in one breath, and four knots on it.
		fx:flat("ringBroken", { at = floor - UP * 0.04, size = r * 2.12, color = PAPER, glow = 1, alpha = 0.3 })
		fx:flat("ringBroken", { at = floor, size = r * 2, color = INK, glow = 1 })
		pull(fx, function(k)
			return floor + UP * 0.1 + round(k, 1, r * 0.9)
		end, { time = 0.4, width = 1.4, life = 0.8, flat = UP })
		for i = 1, 4 do
			fx:after(i * 0.09, function()
				local at = floor + round(i, 4, r * 0.7, math.pi / 4)
				local turn = i * 90 + 45
				fx:flat(
					"knot",
					{ at = at - UP * 0.03, size = r * 0.6, turn = turn, color = PAPER, glow = 1, alpha = 0.3 }
				)
				fx:flat("knot", { at = at, size = r * 0.5, turn = turn, color = INK, glow = 1 })
			end)
		end
		fx:flat("knot", { at = floor, size = r * 0.95, color = INK, glow = 1, spin = 8 })
		floorSeal(fx, floor + fx.dir * -r * 0.62, 1.1)
		fx:sound("trap_set", { volume = 0.6 })
		fx:onEnd(function(how)
			if how == "scuff" then
				for i = 1, 4 do
					local at = floor + round(i, 4, r * 0.6)
					stroke(
						fx,
						at - fx.dir * 3,
						at + fx.dir * 3,
						{ width = 2.4, floor = true, time = 0.7, color = WASH, alpha = 0.4 }
					)
				end
				wash(fx, floor + UP, 8)
				fx:sound("paper", { at = floor, volume = 0.6 })
			end
		end)
	end,
})

-- 11 Written Skin -----------------------------------------------------------------------------------------------------------

Ink["Written Skin"] = common({
	-- Columns of small writing run down breast and back.
	words = function(fx)
		local body = bodyOf(fx.target or fx.caster)
		if not body then
			return
		end
		for i = 0, 11 do
			local back = if i >= 6 then 1 else -1
			local n = i % 6
			fx:after(i * 0.04, function()
				fx:solid({
					on = body,
					cf = CFrame.new((n // 3 - 0.5) * 0.85, 0.65 - (n % 3) * 0.62, back * 0.56)
						* CFrame.Angles(0, 0, 0.5 * ((n + i // 6) % 3 - 1)),
					size = Vector3.new(0.6, 0.15, 0.06),
					color = if n == 5 then SEAL else INK,
					material = M.SmoothPlastic,
				})
			end)
		end
		write(fx, EIGHT, UP * 4.6, 1.3, 0.04, 1, body)
		fx:sound("buff", { volume = 0.7, pitch = 0.85 })
		fx:onEnd(function()
			drops(fx, body.Position, 6, 0.4)
		end)
	end,
	wordHit = function(fx)
		splat(fx, fx.at, 0.8)
		write(fx, EIGHT, fx.at, 1.8, 0.015, 0.5)
		fx:voice("hit", { volume = 0.7 })
	end,
})

-- 12 Healing Scroll ---------------------------------------------------------------------------------------------------------

Ink["Healing Scroll"] = common({
	cast = function(fx)
		fx:sound("paper", { volume = 0.8 })
	end,
	-- A long scroll winds round the body, wide of it, and turns.
	scroll = function(fx)
		local target = fx.target or fx.caster
		local hub = Instance.new("Part")
		hub.Anchored, hub.CanCollide, hub.CanQuery, hub.CanTouch, hub.Transparency = true, false, false, false, 1
		hub.Size, hub.Position, hub.Parent = Vector3.one, fx.at, fx.part
		fx:each(nil, function(_, _, age)
			local at = Paint.where(target)
			if at then
				hub.CFrame = CFrame.new(at) * CFrame.Angles(0, age * 1.3, 0)
			end
			return nil
		end)
		for i = 0, 11 do
			fx:after(i * 0.035, function()
				local cf = CFrame.Angles(0, math.rad(i * 30), 0)
					* CFrame.new(0, -2.5 + i * 0.1, -4.2)
					* CFrame.Angles(0, 0, math.rad(3))
				fx:solid({
					on = hub,
					cf = cf,
					size = Vector3.new(2.3, 1.1, 0.06),
					color = PAPER,
					material = M.SmoothPlastic,
				})
				fx:solid({
					on = hub,
					cf = cf * CFrame.Angles(0, 0, (i % 3 - 1) * 0.6),
					size = Vector3.new(0.75, 0.15, 0.12),
					color = if i % 4 == 3 then SEAL else INK,
					material = M.SmoothPlastic,
				})
			end)
		end
		fx:sound("buff", { volume = 0.5 })
	end,
	scrollHeal = function(fx)
		fx:puff("mote", { amount = 6, area = 1.6, dir = UP, color = GOLD })
		fx:sound("heal", { volume = 0.35 })
	end,
	drink = function(fx)
		local a, target = from(fx), fx.target
		pull(fx, function(k)
			local b = Paint.where(target) or fx.at
			return a:Lerp(b, k) + UP * math.sin(k * math.pi) * 3
		end, { time = 0.35, width = 0.9, life = 0.3 })
		drops(fx, a, 3, 0.4)
	end,
	torn = function(fx)
		fx:flutter("page", { amount = 9, size = 1.1, speed = 9, color = PAPER, glow = 1.1 })
		fx:sound("paper", { pitch = 0.8 })
	end,
})

-- 13 Eight Strokes ----------------------------------------------------------------------------------------------------------

Ink["Eight Strokes"] = common({
	cut = function(fx)
		swing(fx, { at = fx.at + UP * 0.4, dir = fx.dir, radius = 7.5, broad = true, tilt = 38 })
		fx:voice("cast", { volume = 0.5, pitch = 1.1 })
	end,
	cutBack = function(fx)
		swing(fx, { at = fx.at + UP * 0.6, dir = fx.dir, radius = 7.9, broad = true, tilt = 52, back = true })
		fx:sound("breath", { volume = 0.35, pitch = 1.3 })
	end,
	-- Each cut leaves its own stroke of the word on the enemy.
	stroke = function(fx)
		local n = math.clamp(tonumber(fx.data.n) or 1, 1, 8)
		local body = bodyOf(fx.target)
		if body then
			write(fx, { EIGHT[n] }, UP * 0.6, 3.2, 0, 2.2, body)
		end
		fx:sound("tick", { at = fx.at, volume = 0.5, pitch = 0.9 + n * 0.06 })
	end,
	word = function(fx)
		local body = bodyOf(fx.target)
		if body then
			write(fx, EIGHT, UP * 0.6, 4.4, 0, 0.9, body)
			seal(
				fx,
				CFrame.lookAlong(body.Position + UP * -3.2 + fx.dir:Cross(UP) * 3.4, toEye(body.Position)),
				1.5,
				0.9
			)
		end
		fx:flat(
			"impactInk",
			{ at = fx.at, face = true, size = 15, from = 0.4, time = 0.22, fadeIn = 0.03, color = SEAL, glow = 1.4 }
		)
		drops(fx, fx.at, 10, 0.8)
		fx:light({ at = fx.at, range = 16, color = SEAL })
		fx:voice("big", { volume = 0.9 })
		fx:shake(0.4, fx.at)
		fx:freeze(0.07)
	end,
})

-- 14 Tightening Band --------------------------------------------------------------------------------------------------------

Ink["Tightening Band"] = common({
	cast = function(fx)
		dip(fx)
	end,
	-- A brush line round the brow that turns to gold.
	band = function(fx)
		local body = bodyOf(fx.target)
		if not body then
			return
		end
		pull(fx, function(k)
			return body.Position + UP * 1.75 + round(k, 1, 3.2 - 1.6 * k)
		end, { time = 0.35, width = 0.7, life = 0.3 })
		local brow = UP * 1.75
		fx:flat(
			"ringDouble",
			{ on = body, offset = brow, size = 4.2, double = true, spin = 60, color = GOLD, glow = 2.2 }
		)
		fx:flat(
			"ringThin",
			{ on = body, offset = brow + UP * 0.22, size = 3.6, double = true, color = GOLD, glow = 1.6 }
		)
		fx:flat(
			"ringBroken",
			{ on = body, offset = brow + UP * 0.1, size = 4.6, double = true, spin = -80, color = INK, glow = 1 }
		)
		fx:sound("trap_set", { volume = 0.5, pitch = 1.3 })
	end,
	tick = function(fx)
		local body = bodyOf(fx.target)
		if body then
			fx:ring({ at = body.Position + UP * 1.75, from = 3.4, to = 1.6, time = 0.2, color = GOLD, thick = 0.1 })
		end
		fx:sound("tick", { at = fx.at, volume = 0.6, pitch = 1 + 0.15 * (tonumber(fx.data.n) or 0) })
	end,
	squeeze = function(fx)
		local body = bodyOf(fx.target)
		local at = if body then body.Position + UP * 1.75 else fx.at
		for i = 0, 2 do
			fx:after(i * 0.05, function()
				fx:ring({ at = at, from = 6 - i, to = 0.7, time = 0.18, color = GOLD, thick = 0.18 })
			end)
		end
		fx:after(0.2, function()
			fx:flat(
				"impactInk",
				{ at = at, face = true, size = 9, from = 0.4, time = 0.28, fadeIn = 0.03, color = INK, glow = 1 }
			)
			fx:puff("streak", { at = at, amount = 10, color = GOLD })
			drops(fx, at, 6)
			fx:voice("hit", { at = at })
			fx:shake(0.25, at)
		end)
	end,
})

-- 15 Beast Sleeve -----------------------------------------------------------------------------------------------------------

local function rake(fx: Fx, radius: number)
	for i = -1, 1 do
		swing(fx, {
			at = fx.at + UP * (0.5 + i * 1.1),
			dir = fx.dir,
			radius = radius + i * 0.5,
			tilt = 46,
		})
	end
end

Ink["Beast Sleeve"] = common({
	cast = function(fx)
		dip(fx)
	end,
	-- The tiger leaves the sleeve whole, strikes, and is a sleeve again.
	tiger = function(fx)
		local a = fx.at + UP * 1.6 + fx.dir * 5
		fx:each(0.3, function(k)
			fx.part.Position = a + fx.dir * 8 * (1 - (1 - k) ^ 2)
			return nil
		end)
		beast(fx, "tiger", { on = fx.part, size = 11, time = 0.6, from = 0.6, mirror = leftward(fx.dir) })
		rake(fx, 9)
		drops(fx, a + fx.dir * 7, 6, 0.6, fx.dir * 5)
		fx:voice("cast", { volume = 0.9, pitch = 0.8 })
		fx:shake(0.2, fx.at)
	end,
	sleeve = function(fx)
		local arm = fx.caster:FindFirstChild("Right Arm") or fx.caster:FindFirstChild("RightLowerArm")
		if not arm or not arm:IsA("BasePart") then
			return
		end
		local size = arm.Size
		for i = 0, 3 do
			fx:solid({
				on = arm,
				cf = CFrame.new(0, size.Y * (0.34 - i * 0.24), 0)
					* CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 12 else -12)),
				size = Vector3.new(size.X * 1.1, size.Y * 0.11, size.Z * 1.1),
				color = INK,
				material = M.SmoothPlastic,
			})
		end
		pull(fx, function(_, age)
			return arm.Position
				+ arm.CFrame:VectorToWorldSpace(round(age * 1.4, 1, 0.95) + UP * math.sin(age * 5) * 0.8)
		end, { width = 0.35, life = 0.3 })
		fx:sound("buff", { volume = 0.5, pitch = 0.8 })
	end,
	paw = function(fx)
		rake(fx, 8)
		fx:sound("breath", { volume = 0.4 })
	end,
})

-- 16 Painted Door -----------------------------------------------------------------------------------------------------------

Ink["Painted Door"] = common({
	cast = function(fx)
		dip(fx)
	end,
	-- Two posts, a lintel, a sill; the inside is the black of a page nobody has looked behind.
	door = function(fx)
		local size = if typeof(fx.data.size) == "Vector3" then fx.data.size else Vector3.new(5, 8, 0.6)
		local on, middle = fx.part, fx.part.Position
		local right = on.CFrame.RightVector * size.X / 2
		local top = UP * size.Y / 2
		stroke(fx, middle - right + top * 1.08, middle - right - top, { width = 1.6 })
		fx:after(0.08, function()
			stroke(fx, middle + right + top * 1.08, middle + right - top, { width = 1.6 })
		end)
		fx:after(0.16, function()
			stroke(fx, middle - right * 1.5 + top * 1.02, middle + right * 1.5 + top * 1.1, { width = 2 })
		end)
		fx:solid({
			on = on,
			cf = CFrame.new(),
			size = Vector3.new(size.X * 0.94, size.Y * 0.98, 0.1),
			color = INK,
			material = M.SmoothPlastic,
			alpha = 0.12,
			rise = 0.4,
		})
		fx:flat(
			"moon",
			{ at = middle + UP * 1.6 - fx.dir * 0.2, face = true, size = 1.7, color = PAPER, glow = 1.4, fadeIn = 0.5 }
		)
		seal(fx, CFrame.new(size.X * 0.3, -size.Y * 0.32, -0.12), 0.8, nil, on)
		fx:sound("appear", { volume = 0.6, pitch = 0.8 })
		fx:onEnd(function(how)
			drops(fx, middle, if how == "break" then 10 else 5)
			fx:sound("paper", { at = middle, volume = 0.6 })
		end)
	end,
	through = function(fx)
		local a = from(fx)
		for _, at in { a, fx.at } do
			stroke(fx, at + UP * 3.4, at - UP * 3, { width = 3, time = 0.35, fadeOut = 0.25 })
			drops(fx, at, 5, 0.5)
		end
		fx:sound("vanish", { volume = 0.6 })
	end,
})

-- 17 Stone Carrier ----------------------------------------------------------------------------------------------------------

-- A standing stone with writing on it, riding `on`.
local function slab(fx: Fx, on: BasePart, base: CFrame, time: number?)
	fx:solid({
		on = on,
		cf = base,
		size = Vector3.new(4.2, 8, 1.1),
		color = WASH,
		material = M.Slate,
		time = time,
		rise = 0.35,
	})
	fx:solid({
		on = on,
		cf = base * CFrame.new(0, 4.3, 0),
		size = Vector3.new(5, 1.1, 1.6),
		color = INK,
		material = M.Slate,
		time = time,
	})
	for i = 0, 7 do
		fx:solid({
			on = on,
			cf = base
				* CFrame.new((i // 4 - 0.5) * 1.7, 2.6 - (i % 4) * 1.5, 0)
				* CFrame.Angles(0, 0, 0.5 * (i % 3 - 1)),
			size = Vector3.new(1.05, 0.24, 1.24),
			color = if i == 7 then SEAL else PAPER,
			material = M.SmoothPlastic,
			time = time,
		})
	end
end

Ink["Stone Carrier"] = common({
	cast = function(fx)
		dip(fx, 0)
	end,
	carrier = function(fx)
		beast(
			fx,
			"turtle",
			{ on = fx.part, offset = UP * 0.4 + toEye(fx.at) * 2.6, size = 14, bob = 0.15, mirror = leftward(fx.dir) }
		)
		slab(fx, fx.part, CFrame.new(0, 6.6, 0))
		fx:sound("summon", { volume = 0.7, pitch = 0.7 })
		fx:sound("rumble", { volume = 0.4 })
	end,
	step = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.15
		fx:flat("impactInk", { at = floor, size = fx.radius * 2.2, time = 0.5, color = INK, glow = 1, alpha = 0.25 })
		fx:ring({ at = floor, from = 2, to = fx.radius, time = 0.35, color = PAPER, thick = 0.1 })
		fx:sound("stomp", { volume = 0.5 })
	end,
	chip = function(fx)
		fx:shatter({ amount = 5, size = 0.5, color = WASH, material = M.Slate })
		fx:sound("guard_hit", { volume = 0.5, pitch = 0.75 })
	end,
	topple = function(fx)
		local base = Paint.ground(from(fx))
		local stand = CFrame.lookAlong(base, fx.dir)
		fx:each(0.8, function(k)
			local fall = math.min(1, k * 0.8 / 0.35) ^ 2
			fx.part.CFrame = stand * CFrame.Angles(math.rad(-90 * fall), 0, 0)
			return nil
		end)
		slab(fx, fx.part, CFrame.new(0, 4.6, 0), 1.1)
		fx:sound("rumble", { at = base, volume = 0.5 })
	end,
	-- Where it lands the ink goes on without it, in one great stroke.
	slam = function(fx)
		local a, b = Paint.ground(from(fx)) + UP * 0.3, Paint.ground(fx.to) + UP * 0.3
		local way = (b - a).Unit
		local side = way:Cross(UP)
		pull(fx, function(k)
			return a:Lerp(b, k)
		end, { time = 0.16, width = 8, life = 0.6, flat = UP })
		for i = 1, 6 do
			fx:after(i * 0.025, function()
				local at = a:Lerp(b, i / 6)
				local out = side * (if i % 2 == 0 then 1 else -1)
				stroke(fx, at + out, at + out * 4.5 + UP * 5, { width = 1.7, time = 0.45, fadeOut = 0.22 })
				drops(fx, at + UP, 3)
			end)
		end
		fx:voice("big", { at = b })
		fx:shake(0.5, a)
		fx:freeze(0.05)
	end,
})

-- 18 Splashed Mountain ------------------------------------------------------------------------------------------------------

Ink["Splashed Mountain"] = common({
	cast = function(fx)
		dip(fx, 0)
		fx:sound("splash_small", { volume = 0.5, pitch = 0.7 })
	end,
	ringwarn = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.25
		pull(fx, function(k)
			return floor + round(k, 1, r)
		end, { time = 0.4, width = 1.8, life = 1.2, flat = UP })
		fx:flat("ringBroken", { at = floor, size = r * 2.1, time = fx.time + 0.1, color = INK, glow = 1, spin = 20 })
		-- The first drops of what is coming.
		fx:every(0.1, 9, function(i)
			local at = floor + round(i * 5, 13, r * (0.25 + (i % 4) * 0.2))
			pull(fx, function(k)
				return at + UP * 30 * (1 - k)
			end, { time = 0.28, width = 0.7, life = 0.16 })
			fx:after(0.28, function()
				fx:flat("markInk", { at = at, size = 3, turn = i * 40, time = 0.8, color = INK, glow = 1 })
			end)
		end)
	end,
	mountain = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		local eye = toEye(floor + UP * 6) * Vector3.new(1, 0, 1)
		local right = UP:Cross(eye).Unit
		-- Three peaks thrown down with a full brush: a dark flank, a dry flank.
		for i, peak in { { 0, 17, 9 }, { -8.5, 11, 6 }, { 8, 12.5, 6.5 } } do
			fx:after((i - 1) * 0.05, function()
				local foot = floor + right * peak[1] - eye.Unit * (if i == 1 then 3 else 0)
				local top = foot + UP * peak[2]
				stroke(fx, foot - right * peak[3], top, { width = 4.4, time = 0.95, fadeOut = 0.5 })
				stroke(
					fx,
					top,
					foot + right * peak[3],
					{ width = 3, time = 0.95, fadeOut = 0.5, color = if i == 1 then INK else WASH }
				)
				stroke(
					fx,
					foot - right * peak[3] * 0.4,
					top - UP * peak[2] * 0.25,
					{ width = 1.6, time = 0.9, fadeOut = 0.5, color = WASH }
				)
			end)
		end
		fx:flat("impactInk", { at = floor + UP * 0.2, size = r * 2.5, time = 0.9, color = INK, glow = 1 })
		fx:ring({ at = floor + UP * 0.4, from = 2, to = r * 1.6, time = 0.32, color = PAPER, thick = 0.15 })
		seal(fx, CFrame.lookAlong(floor + right * 11 + UP * 3, eye), 1.8, 0.9)
		drops(fx, floor + UP * 4, 14, 1.1)
		fx:voice("big")
		fx:sound("splash_small", { pitch = 0.7 })
		fx:shake(0.55, fx.at)
		if fx.mine then
			fx:impact()
		end
	end,
	-- What is left hangs as thin grey wash.
	mist = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:flat(
			"markInk",
			{ at = floor + UP * 0.1, size = r * 2.1, color = INK, glow = 1, alpha = 0.15, fadeOut = 0.8 }
		)
		for i = 1, 5 do
			fx:flat("cloud", {
				at = floor + round(i, 5, r * 0.55) + UP * (1.6 + (i % 2)),
				face = true,
				size = r * 0.95,
				tall = 0.5,
				bob = 0.6,
				color = WASH,
				glow = 1.2,
				alpha = 0.55,
				fadeIn = 0.7,
				fadeOut = 0.9,
			})
		end
		fx:stream("dust", { rate = 8, area = r * 0.8, color = WASH, scale = 1.6 })
	end,
	hit = function(fx)
		splat(fx, fx.at, 0.4)
	end,
})

-- 19 Dot the Eyes -----------------------------------------------------------------------------------------------------------

Ink["Dot the Eyes"] = common({
	cast = function(fx)
		dip(fx)
	end,
	-- A dragon drawn whole, but blind: the body first, in one long line, then claws and horns.
	draw = function(fx)
		local at = fx.at
		local side = fx.dir:Cross(UP)
		pull(fx, function(k)
			local a = k * math.pi * 3.5
			return at + side * (k * 14 - 7) + UP * math.sin(a) * 2.6
		end, { time = 0.7, width = 1.8, life = 0.8 })
		fx:after(0.45, function()
			beast(
				fx,
				"dragon",
				{ at = at, size = 13, time = fx.time - 0.4, from = 0.8, bob = 0.2, mirror = leftward(fx.dir) }
			)
		end)
		fx:every(0.3, 4, function(i)
			drops(fx, at + side * (i * 3 - 7), 3, 0.5)
		end)
		fx:sound("paper", { at = at, volume = 0.5 })
	end,
	spoiled = function(fx)
		stroke(fx, fx.at + Vector3.new(-5, 3, 0), fx.at + Vector3.new(5, -3, 0), { width = 3, time = 0.6 })
		drops(fx, fx.at, 14, 0.9)
		wash(fx, fx.at, 10, 1.6)
		fx:sound("splash_small")
		fx:sound("denied", { volume = 0.6 })
	end,
	-- The dot. Red, and it looks at you.
	open = function(fx)
		fx:flat(
			"glint",
			{ at = fx.at + UP * 2.5, face = true, size = 8, from = 0.2, time = 0.4, color = SEAL, glow = 3 }
		)
		fx:flat("eye", { at = fx.at + UP * 2.5, face = true, size = 3.4, time = 0.5, color = SEAL, glow = 2.4 })
		fx:ring({ dir = toEye(fx.at), from = 1, to = 6, time = 0.3, color = PAPER, thick = 0.12 })
		drops(fx, fx.at, 12, 0.9)
		fx:light({ at = fx.at, range = 11, color = SEAL })
		fx:voice("big", { volume = 0.8 })
		fx:shake(0.35, fx.at)
		fx:lens(-4, 0.05, 0.3)
	end,
	dive = function(fx)
		local a, over, b = from(fx), fx.data.over, fx.at
		if typeof(over) ~= "Vector3" then
			return
		end
		local size = tonumber(fx.data.size) or 1
		-- Down through the prey at 0.42 s, and up again on the other side.
		local function path(t: number): Vector3
			if t < 0.44 then
				local k = t / 0.44
				return a:Lerp(over, k * k) + UP * math.sin(k * math.pi) * 6
			end
			local k = (t - 0.44) / 0.56
			return over:Lerp(b, 1 - (1 - k) ^ 2)
		end
		local width = 1.7 + size * 0.35
		fx:each(fx.time, function(k)
			fx.part.Position = path(k)
			return nil
		end)
		beast(
			fx,
			"dragon",
			{ on = fx.part, size = 7 + size * 1.3, time = fx.time + 0.12, from = 0.9, mirror = leftward(b - a) }
		)
		fx:flat("glint", { on = fx.part, offset = UP, face = true, size = 1.8, time = fx.time, color = SEAL, glow = 3 })
		pull(fx, function(k, age)
			return path(k) + UP * math.sin(age * 14) * 0.9
		end, { time = fx.time, width = width, life = 0.6 })
		pull(fx, function(k, age)
			return path(k) + UP * (math.sin(age * 14) * 0.9 + width * 0.55)
		end, { time = fx.time, width = 0.3, life = 0.5, color = PAPER })
		local drink = fx.data.drink
		if typeof(drink) == "Vector3" then
			pull(fx, function(k)
				return drink:Lerp(fx.part.Position, k)
			end, { time = 0.35, width = 1.2, life = 0.3 })
		end
		fx:sound("wing", { volume = 0.5, at = a })
	end,
	gore = function(fx)
		splat(fx, fx.at, 1.3)
		fx:puff("streak", { amount = 6, color = SEAL })
		fx:ring({ at = Paint.ground(fx.at) + UP * 0.3, from = 1, to = 7, time = 0.26, color = PAPER, thick = 0.12 })
		fx:voice("hit", { volume = 0.8, pitch = 0.85 })
		fx:shake(0.25, fx.at)
	end,
	hit = function() end,
})

-- 20 Word in the Sky --------------------------------------------------------------------------------------------------------

Ink["Word in the Sky"] = common({
	cast = function(fx)
		dip(fx)
		local hand = fx:hand()
		pull(fx, function(k)
			return hand + UP * k * 16 + fx.dir * k * 5
		end, { time = 0.3, width = 0.9, life = 0.4 })
	end,
	-- The word for rain, as broad as a roof, one stroke at a time; then the seal.
	skyword = function(fx)
		local at = fx.at
		write(fx, RAIN, at, 7, 0.15, fx.time + 0.35)
		fx:every(0.15, 9, function(i)
			fx:sound("tick", { at = at, volume = 0.4, pitch = 0.7 + i * 0.05 })
			drops(fx, at + round(i, 9, 6), 2, 0.6)
		end)
		fx:after(1.45, function()
			local right = UP:Cross(toEye(at)).Unit
			seal(fx, CFrame.lookAlong(at + right * 9 - UP * 6, toEye(at)), 2.6, 0.9)
			fx:sound("clap", { at = at, volume = 0.6 })
		end)
		local floor = Paint.ground(at)
		fx:flat("ringBroken", { at = floor + UP * 0.2, size = 19, time = fx.time, color = INK, glow = 1, spin = 30 })
	end,
	rain = function(fx)
		local floor = Paint.ground(fx.at)
		local amount = 9 + math.min(fx.data.size or 0, 10)
		for i = 1, amount do
			fx:after(i * 0.02, function()
				local at = floor + round(i * 7, 17, 1 + (i % 5) * 2)
				pull(fx, function(k)
					return at + UP * 14 * (1 - k)
				end, { time = 0.14, width = 1.5, life = 0.2 })
			end)
		end
	end,
	drench = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:after(0.1, function()
			fx:flat("impactInk", { at = floor + UP * 0.2, size = r * 2.8, time = 1, color = INK, glow = 1 })
			fx:ring({ at = floor + UP * 0.4, from = 1, to = r * 1.8, time = 0.32, color = SEAL, thick = 0.18 })
			for i = 1, 7 do
				local out = round(i, 7, r)
				stroke(fx, floor + out * 0.4, floor + out * 1.05 + UP * 7, { width = 2.2, time = 0.55, fadeOut = 0.28 })
			end
			drops(fx, floor + UP * 2, 14, 1)
			fx:voice("big")
			fx:shake(0.6, fx.at)
			if fx.mine then
				fx:impact()
			end
		end)
	end,
	hit = function(fx)
		splat(fx, fx.at, 0.5)
	end,
})

return Ink

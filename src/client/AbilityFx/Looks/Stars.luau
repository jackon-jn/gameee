--!strict
-- How each Stars ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
-- The language: night blue, thin lines drawn from star to star, then a bright answer from above.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Stars: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local NIGHT = Color3.fromHex("18215c")
local PALE = Color3.fromHex("9db6ff") -- starlight that does not vanish by day
local RED = Color3.fromHex("ff5a72")
local TAU = math.pi * 2

-- Shapes as points (right, up); a constellation is one line through them.
local WOLF = {
	{ -1, 0.3 },
	{ -0.55, 0.05 },
	{ -0.75, -0.6 },
	{ -0.35, -0.1 },
	{ 0.25, 0 },
	{ 0.6, -0.55 },
	{ 0.5, 0.3 },
	{ 0.75, 0.6 },
	{ 1.05, 0.3 },
}
local LION = {
	{ -1.15, 0.45 },
	{ -0.85, 0.05 },
	{ -0.8, -0.7 },
	{ -0.5, -0.1 },
	{ 0.2, -0.05 },
	{ 0.35, -0.7 },
	{ 0.45, 0.2 },
	{ 0.6, 0.75 },
	{ 1.05, 0.55 },
	{ 0.9, 0.05 },
	{ 0.45, 0.2 },
}
local BOW = { { 0, 1.15 }, { 0.45, 0.6 }, { 0.6, 0 }, { 0.45, -0.6 }, { 0, -1.15 } }

local function nothing() end

local function right(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.RightVector else Vector3.xAxis
end

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = i / amount * TAU + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

-- One star: a cross of light with a soft halo.
local function star(fx: Fx, at: Vector3, size: number, time: number, color: Color3?)
	fx:flat("star", {
		at = at,
		face = true,
		size = size,
		time = time,
		color = color or PALE,
		glow = 2.6,
		from = 2,
		fadeIn = 0.08,
		fadeOut = math.min(0.4, time * 0.6),
		turn = math.random(0, 40),
	})
end

-- A line drawn from star to star. `stay`: how long the line is seen after it is drawn.
local function trace(
	fx: Fx,
	points: { Vector3 },
	time: number,
	stay: number,
	width: number,
	color: Color3?,
	size: number?
)
	local total, reach = 0, { 0 }
	for i = 2, #points do
		total += (points[i] - points[i - 1]).Magnitude
		reach[i] = total
	end
	if total < 0.1 then
		return
	end
	fx:ribbon(function(k)
		local far = k * total
		for i = 2, #points do
			if far <= reach[i] then
				return points[i - 1]:Lerp(points[i], (far - reach[i - 1]) / math.max(reach[i] - reach[i - 1], 0.01))
			end
		end
		return points[#points]
	end, { time = time, width = width, life = stay, color = color or fx.c.main, bright = 2.6, core = false })
	for i, point in points do
		fx:after(reach[i] / total * time, function()
			star(fx, point, size or 1.3, stay + 0.1, if i % 3 == 1 then fx.c.accent else nil)
		end)
	end
end

-- A shape standing in front of the camera.
local function shape(at: Vector3, list: { { number } }, size: number, mirror: boolean?): { Vector3 }
	local side = right() * (if mirror then -1 else 1)
	local points = {}
	for i, p in list do
		points[i] = at + side * p[1] * size + UP * p[2] * size
	end
	return points
end

-- A living constellation: its lines ride a part until the look ends.
local function living(
	fx: Fx,
	part: BasePart,
	list: { { number } },
	size: number,
	offset: Vector3,
	mirror: boolean,
	time: number?
)
	local last = part.Position
	local function point(p: { number }): () -> Vector3?
		return function()
			if part.Parent then
				last = part.Position
			end
			local side = right() * (if mirror then -1 else 1)
			local swing = if p[2] < -0.4 then math.sin(os.clock() * 11 + p[1] * 4) * 0.16 else 0
			return last + offset + (side * (p[1] + swing) + UP * p[2]) * size
		end
	end
	for i = 2, #list do
		fx:beam(point(list[i - 1]), point(list[i]), {
			width = 0.6,
			time = time,
			color = if i % 3 == 0 then fx.c.accent else fx.c.main,
			grow = 0.1 + i * 0.05,
		})
	end
end

local function facesLeft(dir: Vector3): boolean
	return dir:Dot(right()) < 0
end

-- The answer from above: a line of light falls, then the ground lights up.
local function answer(fx: Fx, at: Vector3, r: number, power: number)
	local floor = Paint.ground(at)
	fx:pillar({ at = floor, tall = 34, width = 0.8 + r * 0.22, time = 0.32, color = fx.c.main })
	fx:flat("impactBurst", {
		at = floor + UP * 2,
		face = true,
		size = r * 1.7,
		from = 0.5,
		time = 0.13,
		turn = math.random(360),
		color = fx.c.accent,
		glow = 3,
	})
	fx:ring({ at = floor + UP * 0.4, from = r * 0.25, to = r * 1.1, time = 0.34, color = fx.c.main, thick = 0.3 })
	fx:puff(
		"star",
		{ at = floor + UP, amount = 8 + 10 * power, area = r * 0.4, dir = UP, spread = 60, color = fx.c.core }
	)
	fx:puff("streak", { at = floor + UP, amount = 6 + 8 * power, scale = 0.6 + r * 0.05, color = fx.c.accent })
	fx:mark("stars", { at = floor, size = r * 2, time = 1.4, color = fx.c.main, glow = 1.6 })
	fx:light({ at = floor + UP * 3, range = 12 + r, color = fx.c.main })
	fx:shake(0.12 + 0.2 * power, floor)
end

-- A little of the night leaves the hand.
local function spark(fx: Fx)
	local hand = fx:hand()
	fx:gather({ at = hand, radius = 3.5, time = 0.18, color = fx.c.main, puff = "star" })
	star(fx, hand, 3.2, 0.3, fx.c.accent)
	fx:puff("star", { at = hand, amount = 5, scale = 0.6, color = fx.c.core })
	fx:voice("cast")
end

local function miss(fx: Fx)
	fx:puff("mote", { amount = 6, area = 1, color = fx.c.deep })
	fx:sound("denied", { volume = 0.4 })
end

local function follow(fx: Fx, o: any)
	local part, last = fx.part, fx.part.Position
	o.time, o.life = o.time or math.min(fx.time, 6), o.life or 0.3
	fx:ribbon(function()
		if part.Parent then
			last = part.Position
		end
		return last
	end, o)
end

-- 1 Pin a Star ------------------------------------------------------------------------------------------------------------

Stars["Pin a Star"] = {
	cast = spark,
	pin = function(fx)
		fx:flat("star", { on = fx.part, face = true, size = 3.4, spin = 300, color = fx.c.accent, glow = 2.6 })
		follow(fx, { width = 1.3, color = fx.c.main, core = false })
	end,
	pinEnd = function(fx)
		star(fx, fx.at, 5.5, 0.35, fx.c.accent)
		fx:ring({ dir = fx.dir, from = 0.6, to = 3.2, time = 0.3, color = fx.c.main, thick = 0.16 })
		fx:puff("star", { amount = 10, color = fx.c.accent })
		fx:sound("chime_soft", { volume = 0.45, pitch = 1.1 + math.random() * 0.2 })
	end,
	star = function(fx)
		fx:flat("ringSoft", { on = fx.part, face = true, size = 4.4, color = fx.c.main, glow = 1, alpha = 0.4 })
		fx:flat("star", { on = fx.part, face = true, size = 3, spin = 25, bob = 0.2, color = fx.c.accent, glow = 2.6 })
		fx:mark("stars", { at = fx.at, size = 3.6, color = fx.c.main, glow = 1.3, alpha = 0.35 })
		fx:stream("star", { rate = 2.5, area = 1, scale = 0.5, speed = { 0.5, 1.5 }, color = fx.c.main })
		fx:onEnd(function(how)
			local at = fx.part.Position
			if how == "spent" then
				star(fx, at, 3.4, 0.3, fx.c.accent)
				fx:puff("streak", { at = at, amount = 5, dir = UP, spread = 20, color = fx.c.accent })
			else
				fx:puff("mote", { at = at, amount = 5, color = fx.c.main })
			end
		end)
	end,
	sting = function(fx)
		local from = fx.data.from
		if typeof(from) == "Vector3" then
			fx:beam(from, fx.at, { width = 1, time = 0.25, color = fx.c.main })
		end
		star(fx, fx.at, 3.4, 0.25, fx.c.accent)
		fx:voice("hit")
	end,
	fall = function(fx)
		local size = math.clamp(fx.data.size or 1, 0.6, 3)
		fx:flat("star", { on = fx.part, face = true, size = 2 + size * 1.2, spin = 200, color = fx.c.accent, glow = 3 })
		follow(fx, { width = 0.7 + size * 0.7, life = 0.4, color = fx.c.main, tail = NIGHT, puff = "star", rate = 18 })
		fx:sound("stars_cast", { volume = 0.3, pitch = 1.3 })
	end,
	fallEnd = function(fx)
		star(fx, fx.at, 3.4, 0.22, fx.c.accent)
	end,
	landed = function(fx)
		answer(fx, fx.at, math.max(fx.radius, 3), 0.4)
		fx:voice("hit")
	end,
}

-- 2 Join the Lines --------------------------------------------------------------------------------------------------------

Stars["Join the Lines"] = {
	swipe = function(fx)
		fx:slash({
			at = fx.at + UP * 0.5,
			radius = 7,
			arc = 140,
			tilt = 45,
			width = 2,
			color = fx.c.accent,
			core = false,
			puff = "star",
		})
		fx:voice("cast")
	end,
	guide = function(fx)
		local points = fx.data.points
		for i = 2, #points do
			fx:beam(points[i - 1], points[i], { width = 0.2, time = fx.time + 0.1, color = fx.c.deep, grow = 0.25 })
		end
	end,
	web = function(fx)
		local points = fx.data.points
		trace(fx, points, 0.22, 0.75, 1.3, fx.c.accent, 4)
		for i = 2, #points do
			fx:beam(points[i - 1], points[i], {
				width = 1.3,
				time = fx.time,
				color = fx.c.main,
				strip = "stars",
				flow = 3,
				grow = 0.12,
				taper = false,
			})
		end
		fx:sound("chime_soft", { volume = 0.6, pitch = 0.9 })
	end,
	cut = function(fx)
		star(fx, fx.at, 4, 0.25, fx.c.accent)
		fx:puff("streak", { amount = 5, color = fx.c.accent })
		fx:voice("hit")
	end,
	sealed = function(fx)
		answer(fx, fx.at, math.max(fx.radius, 5), 0.8)
		fx:voice("big")
	end,
}

-- 3 Loaded Die ------------------------------------------------------------------------------------------------------------

local PIPS: { { { number } } } = {
	{ { 0, 0 } },
	{ { -1, -1 }, { 1, 1 } },
	{ { -1, -1 }, { 0, 0 }, { 1, 1 } },
	{ { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } },
	{ { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { 0, 0 } },
	{ { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, 0 }, { 1, 0 } },
}

Stars["Loaded Die"] = {
	cast = spark,
	die = function(fx)
		local number = math.clamp(fx.data.number or 1, 1, 6)
		local part, floor = fx.part, Paint.ground(fx.at)
		local top = floor + UP * 4.4
		local start = fx:hand()
		part.CFrame = CFrame.new(start)
		fx:solid({
			on = part,
			cf = CFrame.new(),
			size = Vector3.one * 2.2,
			color = fx.c.deep,
			material = Enum.Material.Glass,
			alpha = 0.15,
			rise = 0.06,
			time = fx.time,
		})
		fx:flat(
			"glow",
			{ on = part, face = true, size = 6, time = fx.time, color = fx.c.main, glow = 1.3, alpha = 0.3 }
		)
		fx:each(0.7, function(k)
			local hop = math.abs(math.cos(k * math.pi * 2.5)) * (1 - k) * 4
			local at = start:Lerp(floor + UP * 1.2, k) * FLAT + UP * (math.max(floor.Y + 1, floor.Y + 1 + hop))
			part.CFrame = CFrame.new(at) * CFrame.Angles((1 - k) * 11, (1 - k) * 8, (1 - k) * 5)
			return nil
		end)
		for i = 1, 2 do
			fx:after(0.12 + i * 0.24, function()
				fx:sound("tick", { volume = 0.5, pitch = 0.8 + i * 0.1 })
			end)
		end
		fx:after(0.7, function()
			-- The face it shows, large on the air.
			fx:flat(
				"page",
				{ at = top + UP * 0.8, face = true, size = 5.4, time = 0.85, color = fx.c.deep, glow = 1.2 }
			)
			for _, pip in PIPS[number] do
				star(fx, top + right() * pip[1] * 1.5 + UP * (pip[2] * 1.5 + 0.8), 3, 0.8, fx.c.accent)
			end
			fx:ring({ at = floor + UP * 0.3, from = 0.5, to = 2 + number * 0.6, time = 0.3, thick = 0.2 })
			fx:sound("chime_soft", { volume = 0.6, pitch = 0.8 + number * 0.1 })
		end)
	end,
	dot = function(fx)
		fx:flat("star", { on = fx.part, face = true, size = 2.6, spin = 240, color = fx.c.accent, glow = 2.8 })
		follow(fx, { width = 1, color = fx.c.main, core = false })
	end,
	dotEnd = function(fx)
		star(fx, fx.at, 4, 0.3, fx.c.accent)
		fx:puff("star", { amount = 5, scale = 0.7 })
	end,
}

-- 4 Three Cards -----------------------------------------------------------------------------------------------------------

local CARD = { "feather", "ringDouble", "drop" }

Stars["Three Cards"] = {
	cards = function(fx)
		local on = fx.target or fx.caster
		local card = math.clamp(fx.data.card or 1, 1, 3)
		for i = 1, 3 do
			local chosen = i == card
			fx:flat("page", {
				on = on,
				offset = UP * 5.4 + right() * (i - 2) * 3.2,
				face = true,
				size = if chosen then 3 else 2.5,
				tall = 1.5,
				time = if chosen then 1.6 else 0.6,
				turn = (2 - i) * 9,
				color = if chosen then fx.c.main:Lerp(fx.c.deep, 0.45) else fx.c.deep,
				glow = if chosen then 1.1 else 1,
			})
		end
		fx:after(0.45, function()
			fx:flat(CARD[card], {
				on = on,
				offset = UP * 5.4 + right() * (card - 2) * 3.2,
				face = true,
				size = 2.2,
				time = 1.1,
				color = fx.c.accent,
				glow = 3,
			})
			fx:spiral({
				on = on,
				from = 2,
				to = 1.4,
				up = 4,
				turns = 1.5,
				time = 0.5,
				width = 0.9,
				color = fx.c.accent,
				core = false,
			})
			fx:sound("buff", { volume = 0.5 })
		end)
		fx:aura({ target = on, time = fx.time, color = fx.c.main, edge = fx.c.accent, fill = 0.95, line = 0.45 })
		fx:sound("paper", { volume = 0.6 })
	end,
}

-- 5 Magpie Bridge ---------------------------------------------------------------------------------------------------------

Stars["Magpie Bridge"] = {
	[""] = nothing,
	cast = spark,
	bridge = function(fx)
		local a, b = fx.data.from, fx.data.to
		local side = (b - a):Cross(UP).Unit * 1.9
		local function along(k: number): Vector3
			return a:Lerp(b, k) + UP * 3.4 * math.sin(k * math.pi)
		end
		for _, s in { -1, 1 } do
			local points = {}
			for i = 0, 6 do
				points[i + 1] = along(i / 6) + side * s
			end
			trace(fx, points, 0.35, fx.time - 0.4, 0.45, fx.c.main, 1.1)
		end
		for i = 1, 11 do
			fx:after(i * 0.03, function()
				fx:figure("bird", {
					at = along((i - 0.5) / 11) - UP * 0.2 + side * (if i % 2 == 0 then 0.4 else -0.4),
					size = 3.4,
					time = fx.time - i * 0.03,
					bob = 0.25,
					color = if i % 3 == 0 then fx.c.main else fx.c.deep,
					mirror = facesLeft(b - a),
				})
			end)
		end
		fx:flutter("feather", { at = a + UP * 2, amount = 6, dir = (b - a).Unit * 8, color = fx.c.main })
		fx:sound("wing", { volume = 0.7 })
		fx:voice("cast")
	end,
	run = function(fx)
		fx:rush({ time = fx.time, color = fx.c.main, ghosts = 3, width = 0.8, puff = "star" })
	end,
	broken = function(fx)
		fx:flutter("feather", { amount = 14, area = 5, color = fx.c.main, up = 8 })
		fx:sound("wing", { volume = 0.6, pitch = 0.8 })
	end,
}

-- 6 Red Thread ------------------------------------------------------------------------------------------------------------

Stars["Red Thread"] = {
	cast = function(fx)
		fx:puff("mote", { at = fx:hand(), amount = 5, color = RED })
		fx:voice("cast")
	end,
	miss = miss,
	thread = function(fx)
		local a, b = fx.data.a, fx.data.b
		fx:beam(a, b, { width = 0.9, color = RED, strip = "thread", sag = 1.2, wave = 0.4, taper = false, grow = 0.2 })
		fx:beam(a, b, { width = 0.25, color = fx.c.accent, sag = 1.2, wave = 0.4, grow = 0.3 })
		for _, place in { a, b } do
			local at = Paint.where(place)
			if at then
				star(fx, at, 4, 0.4, RED)
			end
		end
		-- The knot is tied in the middle.
		local one, two = Paint.where(a), Paint.where(b)
		if one and two then
			local mid = (one + two) / 2 + UP * 0.5
			fx:flat("knot", { at = mid, face = true, size = 5, time = 0.9, from = 2, color = RED, glow = 2 })
			fx:puff("star", { at = mid, amount = 8, color = fx.c.accent })
		end
		fx:onEnd(function(how)
			local p, q = Paint.where(a), Paint.where(b)
			if p and q then
				fx:puff("streak", { at = (p + q) / 2, amount = 8, color = RED })
			end
			fx:sound(if how == "break" then "snap" else "chime_soft", { volume = 0.5 })
		end)
	end,
	tug = function(fx)
		fx:puff("streak", { amount = 4, color = RED, scale = 0.7 })
		fx:voice("hit")
	end,
	knot = function(fx)
		fx:flat("knot", { on = fx.part, face = true, size = 3.2, bob = 0.2, color = RED, glow = 2 })
		fx:flat("glow", { on = fx.part, face = true, size = 3.6, color = RED, glow = 0.8, alpha = 0.6 })
	end,
}

-- 7 Running Wolf ----------------------------------------------------------------------------------------------------------

Stars["Running Wolf"] = {
	cast = spark,
	miss = miss,
	sun = function(fx)
		local on = fx.target or fx.caster
		fx:figure(
			"sun",
			{ on = on, offset = UP * 4.6, size = 2.6, time = fx.time, spin = 40, color = fx.c.accent, bob = 0.2 }
		)
		fx:sound("chime_soft", { volume = 0.5, pitch = 0.8 })
	end,
	wolf = function(fx)
		local on = fx.target or fx.caster
		local root = on:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			-- It leaps out of the dark first, then only its stars run on.
			fx:figure("wolf", {
				at = root.Position + root.CFrame.LookVector * 7 + root.CFrame.RightVector * 3 + UP * 2.5,
				size = 9,
				time = 0.9,
				from = 0.4,
				color = fx.c.main,
				glow = 1.6,
				mirror = facesLeft(root.CFrame.LookVector),
			})
			living(
				fx,
				root,
				WOLF,
				3,
				root.CFrame.RightVector * 5 + UP * 0.3,
				facesLeft(root.CFrame.LookVector),
				fx.time
			)
		end
		fx:stream("star", { on = on, rate = 8, time = fx.time, scale = 0.6, area = 1, color = fx.c.main })
		fx:voice("cast")
	end,
	burst = function(fx)
		fx:rush({ time = fx.time, color = fx.c.main, ghosts = 2, width = 0.9, puff = "star" })
		fx:sound("dash", { volume = 0.5 })
	end,
	bite = function(fx)
		local from = fx.data.from or fx.at
		local dir = fx.at - from
		fx:figure("wolf", {
			at = fx.at + UP * 1.4 - dir * 0.15,
			size = 7,
			time = 0.5,
			from = 0.7,
			color = fx.c.deep,
			glow = 2,
			mirror = facesLeft(dir),
		})
		trace(fx, shape(fx.at + UP * 1.4, WOLF, 3.1, facesLeft(dir)), 0.12, 0.35, 0.5, fx.c.main, 1.2)
		for _, tilt in { 62, 118 } do
			fx:slash({
				at = fx.at,
				dir = fx.dir,
				radius = 2.6,
				arc = 130,
				tilt = tilt,
				width = 0.8,
				color = fx.c.accent,
			})
		end
		fx:sound("stars_hit", { volume = 0.6, pitch = 0.8 })
	end,
	caught = function(fx)
		local at = Paint.where(fx.target) or fx.at
		fx:figure("sun", { at = at + UP * 4.6, size = 4, time = 0.3, color = fx.c.accent })
		fx:puff("ember", { at = at + UP * 4.6, amount = 10, color = fx.c.accent })
		answer(fx, at, 5, 0.5)
		fx:voice("big")
	end,
}

-- 8 Three Star Belt -------------------------------------------------------------------------------------------------------

Stars["Three Star Belt"] = {
	charge = function(fx)
		local body = fx.caster
		local function place(p: { number }): () -> Vector3?
			return function()
				local root = body.PrimaryPart
				return root
					and (root.CFrame * CFrame.new(-0.9 + p[2] * 0.4, 0.7 + p[2] * 2.1, -1.2 - p[1] * 2)).Position
			end
		end
		for i = 2, #BOW do
			fx:beam(place(BOW[i - 1]), place(BOW[i]), { width = 0.7, color = fx.c.main, grow = 0.15 * i })
		end
		fx:beam(place(BOW[1]), function()
			return fx:hand()
		end, { width = 0.12, color = fx.c.accent })
		fx:beam(place(BOW[5]), function()
			return fx:hand()
		end, { width = 0.12, color = fx.c.accent })
		for i = 1, 3 do
			fx:after(i * 0.28, function()
				if fx.alive then
					local at = place(BOW[i + 1])()
					if at then
						star(fx, at, 2.2, 0.4, fx.c.accent)
					end
					fx:sound("tick", { volume = 0.4, pitch = 0.9 + i * 0.15 })
				end
			end)
		end
		fx:hum(nil, 0.35)
	end,
	release = function(fx)
		local hand = fx:hand(-1)
		fx:puff("streak", { at = hand, amount = 8, dir = fx.dir, spread = 18, color = fx.c.accent })
		fx:ring({ at = hand + fx.dir * 2, dir = fx.dir, from = 0.6, to = 3, time = 0.22, thick = 0.12 })
		fx:sound("snap", { volume = 0.4, pitch = 1.2 })
		fx:voice("cast")
	end,
	arrow = function(fx)
		local size = math.clamp(fx.data.size or 1, 0.6, 3)
		local part, last = fx.part, fx.part.Position
		follow(fx, {
			width = 1.1 + size * 0.5,
			life = 0.5,
			core = false,
			color = fx.c.main,
			tail = NIGHT,
			puff = "star",
			rate = 24,
		})
		fx:flat("star", { on = part, face = true, size = 1.6 + size, color = fx.c.accent, glow = 3 })
		for i = 1, 2 do
			fx:flat("star", { on = part, offset = -fx.dir * i * 1.8, face = true, size = 1.1 + size * 0.4, glow = 2.6 })
		end
		fx:onEnd(function()
			last = part.Position
			fx:puff("streak", { at = last, amount = 6, dir = -fx.dir, spread = 40, color = fx.c.accent })
		end)
	end,
	arrowEnd = function(fx)
		star(fx, fx.at, 7, 0.35, fx.c.accent)
		fx:ring({ dir = fx.dir, from = 1, to = 5, time = 0.35, color = fx.c.main, thick = 0.18 })
		fx:puff("star", { amount = 14, color = fx.c.accent })
		fx:voice("hit")
	end,
	grown = function(fx)
		fx:ring({ dir = fx.dir, from = 1, to = 3.6, time = 0.25, color = fx.c.accent, thick = 0.14 })
		star(fx, fx.at, 3.6, 0.2, fx.c.accent)
		fx:sound("chime_soft", { volume = 0.5, pitch = 1.3 })
	end,
}

-- 9 Sky Shield ------------------------------------------------------------------------------------------------------------

Stars["Sky Shield"] = {
	shield = function(fx)
		local on = fx.target or fx.caster
		local look = on:GetPivot().LookVector
		fx:flat("glow", {
			on = on,
			offset = look * 2.6,
			dir = look,
			double = true,
			size = 7.4,
			color = fx.c.deep,
			glow = 1.6,
			alpha = 0.2,
		})
		fx:flat("ringDouble", {
			on = on,
			offset = look * 2.6,
			dir = look,
			double = true,
			size = 7.6,
			spin = 20,
			color = fx.c.accent,
			glow = 1.8,
		})
		fx:flat("markStars", {
			on = on,
			offset = look * 2.7,
			dir = look,
			double = true,
			size = 6.4,
			spin = -12,
			color = PALE,
			glow = 1.6,
		})
		-- The sun in the middle.
		fx:flat("star", {
			on = on,
			offset = look * 2.8,
			dir = look,
			double = true,
			size = 3,
			spin = 40,
			color = fx.c.accent,
			glow = 2.4,
		})
		fx:sound("guard_up", { volume = 0.5 })
		fx:onEnd(function(how)
			fx:puff("star", { at = (Paint.where(on) or fx.at) + look * 2.6, amount = 10, area = 2 })
			if how == "break" then
				fx:sound("guard_break", { volume = 0.6 })
			end
		end)
	end,
	painted = function(fx)
		local on = fx.target or fx.caster
		local pivot = on:GetPivot()
		local n = fx.data.number or 1
		star(
			fx,
			(pivot * CFrame.new(math.cos(n * 1.9) * 1.5, math.sin(n * 1.9) * 1.5, -2.8)).Position,
			2.4,
			0.9,
			fx.c.accent
		)
		fx:sound("chime_soft", { volume = 0.5, pitch = 0.9 + n * 0.12 })
	end,
}
Stars["Sky Shield"].dot = Stars["Loaded Die"].dot
Stars["Sky Shield"].dotEnd = Stars["Loaded Die"].dotEnd

-- 10 Fixed Star -----------------------------------------------------------------------------------------------------------

Stars["Fixed Star"] = {
	pole = function(fx)
		local on = fx.target or fx.caster
		fx:flat("star", {
			on = on,
			offset = UP * 8,
			face = true,
			size = 4.4,
			time = fx.time,
			color = fx.c.accent,
			glow = 3,
			bob = 0.15,
		})
		fx:beam(function()
			local at = Paint.where(on)
			return at and at + UP * 8
		end, function()
			local at = Paint.where(on)
			return at and at + UP * 2.6
		end, { width = 0.3, time = fx.time, color = fx.c.accent, alpha = 0.3 })
		fx:voice("cast")
	end,
	wheel = function(fx)
		local r = fx.radius
		fx:flat(
			"ringThin",
			{ on = fx.part, offset = -UP * 2.6, size = r * 2, spin = 14, color = fx.c.main, alpha = 0.2 }
		)
		fx:flat(
			"markStars",
			{ on = fx.part, offset = -UP * 2.65, size = r * 1.7, spin = 22, color = fx.c.main, glow = 1.4, alpha = 0.3 }
		)
		-- star trails turning round the pole
		for i = 1, 4 do
			local far, part, last = r * (0.4 + i * 0.15), fx.part, fx.part.Position
			local time = math.min(math.max(fx.time, 1), 8)
			fx:ribbon(function(k)
				if part.Parent then
					last = part.Position
				end
				return last + round(k * time * 0.45, 1, far, i * 1.7) + UP * (-1.6 + i * 0.7)
			end, { time = time, width = 0.35, life = 0.7, color = if i % 2 == 0 then fx.c.accent else fx.c.main })
		end
		fx:hum(nil, 0.3)
	end,
}

-- 11 Told You So ----------------------------------------------------------------------------------------------------------

Stars["Told You So"] = {
	arrow = function(fx)
		local on = fx.target or fx.caster
		local at = Paint.where(on) or fx.at
		local far = at + fx.dir * 5
		local side = fx.dir:Cross(UP)
		trace(
			fx,
			{ at + fx.dir * 1.8, far, far - fx.dir * 1.3 + side * 1.2, far, far - fx.dir * 1.3 - side * 1.2 },
			0.3,
			1.5,
			0.4,
			fx.c.accent,
			1.2
		)
		fx:flat(
			"eye",
			{ on = on, offset = UP * 4.2, face = true, size = 2.2, time = fx.time, color = fx.c.main, glow = 2 }
		)
		fx:sound("ready", { volume = 0.45 })
	end,
	missed = function(fx)
		local on = fx.target or fx.caster
		fx:ghost({ of = on, time = 0.5, color = fx.c.main, drift = fx.dir * 9 })
		star(fx, fx.at + UP * 4.2, 4, 0.4, fx.c.accent)
		fx:puff("star", { amount = 10, area = 1.5 })
		fx:sound("counter", { volume = 0.6 })
	end,
}

-- 12 Hanging Star ---------------------------------------------------------------------------------------------------------

Stars["Hanging Star"] = {
	cast = spark,
	miss = miss,
	weight = function(fx)
		local on = fx.target or fx.caster
		local function high(): Vector3?
			local at = Paint.where(on)
			return at and at + UP * 11
		end
		fx:beam(high, function()
			local at = Paint.where(on)
			return at and at + UP * 2
		end, { width = 0.4, time = fx.time, color = fx.c.accent, strip = "thread", taper = false })
		fx:flat("glow", {
			on = on,
			offset = UP * 11,
			face = true,
			size = 9,
			time = fx.time,
			color = fx.c.main,
			glow = 1,
			alpha = 0.4,
		})
		fx:flat("star", {
			on = on,
			offset = UP * 11,
			face = true,
			size = 8,
			time = fx.time,
			bob = 0.35,
			spin = 12,
			color = fx.c.accent,
			glow = 3,
		})
		fx:every(0.5, math.floor(fx.time / 0.5), function(i)
			fx:sound("tick", { volume = 0.2 + i * 0.05, pitch = 0.8 + i * 0.05 })
			-- Every creak draws a ring in toward the star.
			local at = high()
			if at then
				fx:flat(
					"ringThin",
					{ at = at, face = true, size = 3, from = 4, time = 0.45, color = fx.c.main, glow = 1.6 }
				)
			end
		end)
		fx:voice("cast")
	end,
	refuge = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.12
		fx:flat(
			"ringBroken",
			{ at = floor, size = fx.radius * 2, time = fx.time, spin = 30, color = fx.c.accent, glow = 2 }
		)
		fx:flat(
			"glow",
			{ at = floor, size = fx.radius * 1.8, time = fx.time, color = fx.c.accent, glow = 0.6, alpha = 0.6 }
		)
	end,
	harmless = function(fx)
		fx:puff("star", { at = fx.at + UP * 6, amount = 16, area = 3, dir = -UP, spread = 30, color = fx.c.accent })
		fx:sound("chime_soft", { volume = 0.6, pitch = 1.4 })
	end,
	crash = function(fx)
		answer(fx, fx.at, fx.radius * 1.2, 1)
		fx:crater({ at = fx.at, radius = fx.radius * 0.6, amount = 7, time = 1.6 })
		fx:sound("rumble", { volume = 0.4 })
		fx:voice("big")
	end,
}

-- 13 Turning Sky ----------------------------------------------------------------------------------------------------------

Stars["Turning Sky"] = {
	[""] = nothing,
	wheel = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.14
		local start = fx.data.start or 0
		fx:flat("ringDouble", { at = floor, size = r * 2, time = fx.time, color = fx.c.main, glow = 1.6 })
		fx:flat(
			"markStars",
			{ at = floor, size = r * 1.6, time = fx.time, spin = 4, color = fx.c.deep, glow = 2, alpha = 0.2 }
		)
		for i = 0, 11 do
			fx:after(i * 0.035, function()
				star(fx, floor + round(i + 0.5, 12, r) + UP * 0.8, 1.7, fx.time - i * 0.035)
			end)
		end
		fx:every(1, math.ceil(fx.time), function(i)
			local slice = start + i - 1
			local way = round(slice + 0.5, 12, 1)
			local rim = floor + way * r
			fx:flat("glow", {
				at = floor + way * r * 0.62 + UP * 0.05,
				size = r * 0.72,
				time = 1.1,
				color = fx.c.accent,
				glow = 1.6,
				alpha = 0.15,
			})
			for _, edge in { 0, 1 } do
				fx:beam(
					floor + UP * 0.4,
					floor + UP * 0.4 + round(slice + edge, 12, r),
					{ width = 0.5, time = 1.05, color = fx.c.accent }
				)
			end
			fx:pillar({ at = rim, tall = 16, width = 1.4, time = 0.7, color = fx.c.main })
			star(fx, rim + UP * 1, 4, 1, fx.c.accent)
			fx:sound("tick", { at = rim, volume = 0.5, pitch = 0.8 + i * 0.05 })
		end)
		fx:voice("big")
	end,
}

-- 14 Seven Steps ----------------------------------------------------------------------------------------------------------

Stars["Seven Steps"] = {
	cast = spark,
	steps = function(fx)
		for i, point in fx.data.points do
			fx:after(i * 0.05, function()
				local at = Paint.ground(point) + UP * 0.12
				fx:flat("ringThin", { at = at, size = 2.8, time = fx.time, color = fx.c.main, alpha = 0.25 })
				fx:flat("star", { at = at + UP * 0.03, size = 1.7, time = fx.time, color = fx.c.main, glow = 1.8 })
			end)
		end
	end,
	step = function(fx)
		local n = fx.data.number or 1
		local at = Paint.ground(fx.at)
		star(fx, at + UP * 0.8, 3.2, 0.5, fx.c.accent)
		fx:ring({ at = at + UP * 0.3, from = 0.4, to = 2.4, time = 0.25, color = fx.c.accent, thick = 0.15 })
		fx:puff("star", { at = at, amount = 6, dir = UP, spread = 25 })
		fx:sound("chime_soft", { volume = 0.6, pitch = 0.75 + n * 0.09 })
	end,
	drawn = function(fx)
		local points = {}
		for i, point in fx.data.points do
			points[i] = Paint.ground(point) + UP * 0.6
		end
		trace(fx, points, 0.3, 1.1, 0.8, fx.c.accent, 2.4)
		fx:after(0.3, function()
			answer(fx, Paint.where(fx.caster) or fx.at, 6, 0.4)
			fx:voice("big")
		end)
	end,
	ready = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = fx.c.main, edge = fx.c.accent, fill = 0.9, line = 0.1, pulse = 1 })
		for i = 0, 2 do
			fx:flat(
				"star",
				{ on = on, offset = round(i, 3, 2.4) + UP * 2, face = true, size = 1.2, bob = 0.4, color = fx.c.accent }
			)
		end
	end,
	lost = function(fx)
		fx:puff("mote", { amount = 8, area = 1.5, color = fx.c.deep })
	end,
}

-- 15 Even Scales ----------------------------------------------------------------------------------------------------------

Stars["Even Scales"] = {
	scales = function(fx)
		local on = fx.target or fx.caster
		local a, b = Paint.where(fx.caster) or fx.at, Paint.where(on) or fx.at
		local middle = (a + b) / 2 + UP * 8
		local side = right() * 4
		local born = os.clock()
		local function arm(s: number, down: number): () -> Vector3?
			return function()
				local age = os.clock() - born
				local tilt = math.sin(age * 9) * math.max(0, 0.6 - age) * 2.4
				return middle + side * s + UP * (tilt * s - down)
			end
		end
		fx:beam(arm(-1, 0), arm(1, 0), { width = 0.6, time = fx.time, color = fx.c.main, taper = false })
		fx:beam(middle + UP * 1.4, middle - UP * 4, { width = 0.4, time = fx.time, color = fx.c.main })
		for _, s in { -1, 1 } do
			for _, edge in { -0.4, 0.4 } do
				fx:beam(arm(s, 0), function()
					local at = arm(s, 2.6)()
					return at and at + side * edge * 0.8
				end, { width = 0.22, time = fx.time, color = fx.c.main })
			end
			fx:beam(function()
				local at = arm(s, 2.6)()
				return at and at - side * 0.36
			end, function()
				local at = arm(s, 2.6)()
				return at and at + side * 0.36
			end, { width = 0.9, time = fx.time, color = fx.c.accent, sag = 0.5 })
		end
		star(fx, middle + UP * 1.4, 2.6, fx.time, fx.c.accent)
		fx:sound("bell_low", { volume = 0.35, pitch = 1.3 })
		fx:voice("cast")
	end,
	poured = function(fx)
		local on = fx.target or fx.caster
		local at = Paint.where(on) or fx.at
		fx:beam(at + UP * 9, at, { width = 1, time = 0.4, color = fx.c.accent, strip = "stars", flow = 3 })
		fx:puff("star", { at = at, amount = 10, area = 1.6, dir = UP, spread = 25, color = fx.c.accent })
		fx:sound("heal", { volume = 0.4 })
	end,
}

-- 16 Drawn Beast ----------------------------------------------------------------------------------------------------------

Stars["Drawn Beast"] = {
	cast = spark,
	few = function(fx)
		trace(fx, shape(fx.at, { LION[1], LION[2], LION[4], LION[5] }, 2), 0.3, 0.3, 0.3, fx.c.deep, 1)
		fx:sound("denied", { volume = 0.4 })
	end,
	drawing = function(fx)
		local points: { Vector3 } = fx.data.points
		for i, point in points do
			fx:beam(point, fx.at + UP * 3, { width = 0.4, time = fx.time, color = fx.c.main, grow = 0.1 * i })
		end
		trace(
			fx,
			shape(fx.at + UP * 3, LION, 3.4, facesLeft(fx.at - (Paint.where(fx.caster) or fx.at))),
			fx.time,
			0.4,
			0.55,
			fx.c.accent,
			1.5
		)
		fx:sound("chime_soft", { volume = 0.6, pitch = 0.8 })
	end,
	lion = function(fx)
		local size = math.max(fx.radius, 3)
		local left = facesLeft(fx.part.Position - (Paint.where(fx.caster) or fx.at))
		fx:figure("lion", {
			on = fx.part,
			offset = UP * 0.6,
			size = size * 2,
			color = fx.c.deep,
			glow = 2.2,
			alpha = 0.35,
			mirror = left,
		})
		living(fx, fx.part, LION, size * 0.85, UP * 0.6, left)
		fx:stream("star", { rate = 10, area = size * 0.5, height = size, scale = 0.7, color = fx.c.core })
		fx:light({ on = fx.part, range = 14 })
		fx:voice("big")
		fx:onEnd(function()
			local at = fx.part.Position
			trace(fx, shape(at, LION, size * 0.85, left), 0.05, 0.5, 0.3, fx.c.main, 1.4)
			fx:puff("star", { at = at, amount = 16, area = size * 0.6, dir = UP, spread = 30 })
		end)
	end,
	maul = function(fx)
		local from = fx.data.from or fx.at
		local dir = (fx.at - from) * FLAT
		local way = if dir.Magnitude > 0.1 then dir.Unit else fx.dir
		for i = -1, 1 do
			fx:slash({
				at = fx.at + UP * i * 0.9,
				dir = way,
				radius = 3.2,
				arc = 120,
				tilt = 50,
				width = 0.7,
				color = if i == 0 then fx.c.accent else fx.c.main,
			})
		end
		fx:puff("star", { amount = 8 })
		fx:sound("stars_hit", { volume = 0.6, pitch = 0.75 })
	end,
}

-- 17 Robe of Night --------------------------------------------------------------------------------------------------------

Stars["Robe of Night"] = {
	robe = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = NIGHT, edge = fx.c.main, fill = 0.35, line = 0.05 })
		fx:figure("moon", {
			at = (Paint.where(on) or fx.at) + UP * 3.5,
			size = 8,
			time = 0.8,
			from = 0.4,
			color = fx.c.main,
			glow = 1.6,
		})
		local body = on
		for _, s in { -1, 0, 1 } do
			fx:beam(function()
				return (body:GetPivot() * CFrame.new(s * 0.7, 1.2, 0.6)).Position
			end, function()
				return (body:GetPivot() * CFrame.new(s * 1.6, -2.2 + math.sin(os.clock() * 3 + s) * 0.25, 2.3)).Position
			end, { width = 1.5, color = NIGHT, strip = "stars", wave = 0.2, alpha = 0.05, taper = false })
		end
		fx:stream("star", { on = on, rate = 7, area = 1.4, height = 3, scale = 0.8, color = fx.c.accent })
		fx:voice("cast")
	end,
	tread = function(fx)
		fx:flat("star", { at = fx.at + UP * 0.1, size = 2.4, time = 0.7, color = fx.c.accent, glow = 2.4 })
		fx:flat("ringThin", { at = fx.at + UP * 0.12, size = 3.4, time = 0.4, color = fx.c.main })
		fx:sound("chime_soft", { volume = 0.35, pitch = 1.2 + math.random() * 0.3 })
	end,
	stride = function(fx)
		fx:rush({ time = fx.time, color = fx.c.deep, ghosts = 2, width = 1, puff = "star" })
		fx:sound("leap", { volume = 0.4 })
	end,
}

-- 18 Cut Thread -----------------------------------------------------------------------------------------------------------

Stars["Cut Thread"] = {
	cast = spark,
	shears = function(fx)
		local at = fx.at + UP * 2
		local born = os.clock()
		local side = right()
		local pivot = at - UP * 1.6
		for _, s in { -1, 1 } do
			local function blade(length: number): () -> Vector3?
				return function()
					local k = math.clamp((os.clock() - born) / fx.time, 0, 1)
					local open = (0.75 - 0.7 * k ^ 4) * s * (if length < 0 then -1 else 1)
					return pivot
						+ (side * math.sin(open) * (if length < 0 then -1 else 1) + UP * math.cos(open)) * length
				end
			end
			fx:beam(pivot, blade(8), { width = 2, time = fx.time + 0.12, color = fx.c.main:Lerp(fx.c.deep, 0.5) })
			fx:beam(pivot, blade(-3), { width = 0.9, time = fx.time + 0.12, color = fx.c.accent })
			local grip = blade(-3)()
			if grip then
				fx:flat(
					"ringThin",
					{ at = grip, face = true, size = 2.6, time = fx.time, color = fx.c.accent, glow = 2 }
				)
			end
			local tip = blade(8)()
			if tip then
				star(fx, tip, 2, 0.35, fx.c.accent)
			end
		end
		star(fx, pivot, 2, fx.time, nil)
		fx:sound("tick", { volume = 0.4 })
	end,
	snip = function(fx)
		local at = fx.at + UP * 1.5
		fx:flat(
			"slashClean",
			{ at = at, face = true, size = 15, tall = 0.35, time = 0.22, color = fx.c.accent, glow = 2.4 }
		)
		answer(fx, fx.at, math.max(fx.radius, 4), 0.6)
		fx:freeze(0.05)
		fx:sound("snap", { volume = 0.6 })
		fx:voice("big")
	end,
	severed = function(fx)
		local at = fx.at
		for _, s in { -1, 1 } do
			fx:beam(at, at + right() * s * 5 + UP * 2 * s, { width = 0.3, time = 0.3, color = RED, strip = "thread" })
		end
		fx:puff("star", { amount = 12, color = fx.c.accent })
		fx:sound("counter", { volume = 0.6 })
	end,
}

-- 19 Written Ending -------------------------------------------------------------------------------------------------------

local OMEN: { [string]: string } = { still = "eye", jump = "feather", cast = "note" }

local function written(fx: Fx)
	local floor = Paint.ground(fx.at)
	local points = {}
	for i = 0, 5 do -- the comet's sign: a curved tail with a bright head
		points[i + 1] = floor + UP * (9 + math.sin(i / 5 * math.pi) * 2.4) + right() * (i - 2.5) * 1.8
	end
	trace(fx, points, 0.5, 1.4, 0.5, fx.c.accent, 1.6)
	fx:flat(OMEN[fx.data.omen] or "eye", {
		at = floor + UP * 7,
		face = true,
		size = 3.4,
		time = 2.4,
		color = fx.c.core,
		glow = 2.4,
		fadeIn = 0.4,
	})
	fx:sound("bell_low", { volume = 0.4 })
end

Stars["Written Ending"] = {
	sign = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.12
		fx:flat("ringDouble", { at = floor, size = fx.radius * 2, time = 1, color = fx.c.accent, glow = 2.4 })
		written(fx)
		fx:voice("cast")
	end,
	rewritten = written,
	law = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.14
		fx:flat("ringDouble", { at = floor, size = fx.radius * 2, spin = 5, color = fx.c.main })
		fx:flat(
			"markStars",
			{ at = floor, size = fx.radius * 1.7, spin = -4, color = fx.c.deep, glow = 2, alpha = 0.25 }
		)
		fx:stream("star", { rate = 7, area = fx.radius, scale = 0.7, dir = UP, spread = 12, speed = { 1, 3 } })
		fx:onEnd(function(how)
			if how ~= "spoken" then
				fx:puff("mote", { at = floor, amount = 14, area = fx.radius, color = fx.c.main })
			end
		end)
	end,
	comet = function(fx)
		local floor = Paint.ground(fx.at)
		local from = floor + UP * 62 - right() * 34
		fx:flat(
			"ringThin",
			{ at = floor + UP * 0.2, size = fx.radius * 2, time = fx.time, from = 1.6, color = RED, glow = 2 }
		)
		fx:flat("glow", {
			at = floor + UP * 0.2,
			size = fx.radius * 1.8,
			time = fx.time,
			color = fx.c.accent,
			glow = 0.8,
			alpha = 0.5,
		})
		for i = 1, 3 do
			local shift = right() * (i - 2) * 1.6
			fx:ribbon(function(k)
				return from:Lerp(floor, k ^ 1.6) + shift * (1 - k)
			end, {
				time = fx.time,
				width = if i == 2 then 6 else 2.4,
				life = 0.45,
				color = if i == 2 then fx.c.accent else fx.c.main,
				tail = NIGHT,
				puff = if i == 2 then "star" else nil,
			})
		end
		local head = fx.part
		fx:each(fx.time, function(k)
			head.CFrame = CFrame.new(from:Lerp(floor, k ^ 1.6))
			return nil
		end)
		fx:flat("star", { on = head, face = true, size = 11, time = fx.time, spin = 90, color = fx.c.core, glow = 3 })
		fx:sound("stars_big", { volume = 0.45, pitch = 0.7 })
		fx:lens(-6, 0.3, 14)
	end,
	ending = function(fx)
		fx:impact()
		answer(fx, fx.at, fx.radius * 1.2, 1.4)
		fx:crater({ at = fx.at, radius = fx.radius * 0.7, amount = 10, time = 2.2 })
		fx:dome({ at = Paint.ground(fx.at), from = 2, to = fx.radius, time = 0.4, color = fx.c.main })
		fx:shake(0.7, fx.at)
		fx:sound("rumble", { volume = 0.5 })
		fx:voice("big")
	end,
}

-- 20 Swallowed Sun --------------------------------------------------------------------------------------------------------

Stars["Swallowed Sun"] = {
	eclipse = function(fx)
		local floor = Paint.ground(fx.at)
		local sky = floor + UP * 30
		fx:figure("sun", { at = sky, size = 30, time = 3, spin = 10, color = fx.c.accent, glow = 2.4, fadeOut = 1.2 })
		fx:solid({
			cf = CFrame.new(sky),
			size = Vector3.one * 13,
			round = true,
			color = Color3.new(0, 0, 0.03),
			material = Enum.Material.SmoothPlastic,
			time = 3,
			rise = 0.6,
		})
		fx:ring({ at = floor + UP * 0.5, from = 2, to = fx.radius, time = 0.6, color = fx.c.deep, thick = 0.8 })
		fx:tint(fx.c.main, 0.25)
		fx:lens(8, 0.4, 0)
		fx:sound("bell_low", { volume = 0.5, pitch = 0.7 })
		fx:voice("big")
	end,
	night = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.12
		local r = fx.radius
		fx:flat("markShadow", { at = floor, size = r * 2.1, color = NIGHT, glow = 0.6, alpha = 0.2, fadeOut = 1 })
		fx:flat(
			"markStars",
			{ at = floor + UP * 0.06, size = r * 1.8, spin = 3, color = fx.c.main, glow = 1.8, fadeOut = 1 }
		)
		fx:flat("ringBroken", { at = floor + UP * 0.1, size = r * 2, spin = 6, color = fx.c.main, glow = 1.6 })
		fx:stream("star", { rate = 14, area = r * 0.9, height = 10, scale = 0.8, speed = { 0.5, 2 }, life = { 1, 2 } })
		fx:hum(nil, 0.5)
	end,
	rain = function(fx)
		fx:flat("star", { on = fx.part, face = true, size = 2.6, spin = 240, color = fx.c.accent, glow = 2.8 })
		follow(fx, { width = 1, life = 0.35, color = fx.c.main, tail = NIGHT })
	end,
	rainEnd = function(fx)
		answer(fx, fx.at, 3.4, 0.15)
		fx:voice("hit")
	end,
}

return Stars
